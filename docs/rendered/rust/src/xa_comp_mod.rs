// [Alien pure view (rust) | 1114 fns, 0 structs | 123 effectful]
// effects: sys-exec=2, xa-jit-call=3, io=5
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// List of strings used across compiler-driver symbol, export, and path tables.
pub type XaCompStrList = Vec<String>;

/// Pair of strings used for compiler-driver name/label mappings.
pub type XaCompStrPair = (String, String);

/// Map from string labels or symbols to 64-bit offsets or indices.
pub type XaCompU64Map = HashMap<String, i64>;

/// Generic association list mapping keys of type `k` to values of type `v`.
pub type XaCompAlist<K, V> = Vec<(K, V)>;

/// String-keyed association list alias for compiler-driver tables.
pub type XaCompStrAlist<V> = Vec<(String, V)>;

/// Fixnum-keyed association list alias for compiler-driver tables.
pub type XaCompFxAlist<V> = Vec<(i64, V)>;

/// Checked unary predicate function type used by compiler-driver filters.
pub type XaCompPred<A> = Box<dyn Fn(A) -> bool>;

/// Escape a string for embedding in a JSON literal (delegating to `xa-std-jx-loop`).
pub fn xa_json_esc_str(s: Val) -> Val {
    xa_std_jx_loop(s, 0, s.len(), None)
}

/// Generate synthetic `__xa_tr_pN` parameter names so `--trace` instrumentation never collides with user parameter names.
pub fn xa_trace_fresh_params(params: Val, idx: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        xa_trace_fresh_params(tail(params), (idx + 1), cons(string_to_symbol(concat("__xa_tr_p", idx.to_string())), acc))
    }
}

/// Build `((orig-param __xa_tr_pN) ...)` `let` bindings restoring user parameter names inside a traced wrapper body.
pub fn xa_trace_param_bnds(params: Val, tparams: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        xa_trace_param_bnds(tail(params), tail(tparams), cons(vec![head(params), head(tparams)], acc))
    }
}

/// Reuse AIR's return-arity analysis on the uninstrumented functions. A
/// dynamic tail call reserves all result slots so its caller can still bind
/// any of the values, including the nils supplied for unavailable slots.
pub fn xa_trace_retcnt_defs(names: Val, funs: Val, declarations: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let name = head(names);
        let fn_ = xa_sb_get_val(name, funs);
        let body = nth(3, fn_);
        let extern_p = body.is_none();
        let params = xa_param_names_list(nth(2, fn_), None);
        let scalar_p = (xa_sb_get_val(name, declarations) == 1);
        let arity = (if (al_truthy(&(extern_p)) && (!al_truthy(&(scalar_p)))) { -1 } else { 1 });
        let item = vec![
            name,
            None,
            arity,
            0,
            body,
            None,
            None,
            None,
            (if al_truthy(&(extern_p)) { extern_p } else { scalar_p }),
            params
        ];
        xa_trace_retcnt_defs(tail(names), funs, declarations, cons(item, acc))
    }
}

/// Run AIR's return-arity fixed-point analysis across the module so `--trace` wrappers preserve multi-value returns.
pub fn xa_trace_retcounts(mod_: Val) -> Val {
    let funs = xa_cmod_xcmfuns(mod_);
    let declarations = xa_nth_safe(5, xa_cmod_cflags(mod_));
    let defs = xa_trace_retcnt_defs((if funs.is_none() { None } else { map_keys(funs) }), funs, declarations, None);
    let seed = xa_air_l_fnsigs_to_retmap_defs(defs, HashMap::new());
    xa_air_l_retcnt_fp_loop(defs, seed, al_wrap((xa_list_len(defs) + 2)))
}

/// Test whether a compiler runtime flag consumes the following argv element as its value.
pub fn xa_cli_val_flag_p(a: Val) -> Val {
    xa_str_in(
        a,
        "--call",
        "--args",
        "--arg",
        "--int-arg",
        "--file-arg",
        "--file-arg2",
        "--aln-file-arg",
        "--aln-manifest",
        "--out",
        "--out-elf",
        "--out-elf-hex",
        "--out-elf-raw",
        "--jit-aln",
        "--gc-size",
        "--gc-thresh",
        "-s",
        "--bench",
        "--repl-init",
        "--repl-step",
        "--repl-reply",
        "--turn-sep",
        "--script-file"
    )
}

/// Scan an argv tail (excluding `argv[0]`) before `--` for `--no-typecheck`, skipping values of value-taking flags.
pub fn xa_cli_no_typecheck_loop(argv: Val) -> Val {
    if pairp(argv).is_none() {
        None
    } else {
        let a = head(argv);
        if (a == "--") {
            None
        } else if (a == "--no-typecheck") {
            true
        } else if al_truthy(&(xa_cli_val_flag_p(a))) {
            let rest = tail(argv);
            if pairp(rest) {
                xa_cli_no_typecheck_loop(tail(rest))
            } else {
                None
            }
        } else {
            xa_cli_no_typecheck_loop(tail(argv))
        }
    }
}

/// Check the live compiler process argv (skipping `argv[0]`) for `--no-typecheck` directly (safe inside sandbox compile mode 1).
// !caps: !io
pub fn xa_cli_no_typecheck_direct_p() -> Val {
    let av = sys_argv();
    if pairp(av) {
        xa_cli_no_typecheck_loop(tail(av))
    } else {
        None
    }
}

/// Check the compiler process argv (skipping `argv[0]`) for `--no-typecheck`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
// !caps: (!io !try)
pub fn xa_cli_no_typecheck_p() -> Val {
    let r = xa_try(
        (|| {
            sys_argv()
        })
    );
    if (al_eq(r[0], sym("ok")) && pairp(r[1])) {
        xa_cli_no_typecheck_loop(tail(r[1]))
    } else {
        None
    }
}

/// Scan an argv tail (excluding `argv[0]`) before `--` for `--strict-types`, skipping values of value-taking flags.
pub fn xa_cli_strict_types_loop(argv: Val) -> Val {
    if pairp(argv).is_none() {
        None
    } else {
        let a = head(argv);
        if (a == "--") {
            None
        } else if (a == "--strict-types") {
            true
        } else if al_truthy(&(xa_cli_val_flag_p(a))) {
            let rest = tail(argv);
            if pairp(rest) {
                xa_cli_strict_types_loop(tail(rest))
            } else {
                None
            }
        } else {
            xa_cli_strict_types_loop(tail(argv))
        }
    }
}

/// Check the live compiler process argv (skipping `argv[0]`) for `--strict-types` directly (safe inside sandbox compile mode 1).
// !caps: !io
pub fn xa_cli_strict_types_direct_p() -> Val {
    let av = sys_argv();
    if pairp(av) {
        xa_cli_strict_types_loop(tail(av))
    } else {
        None
    }
}

/// Check the compiler process argv (skipping `argv[0]`) for `--strict-types`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
// !caps: (!io !try)
pub fn xa_cli_strict_types_p() -> Val {
    let r = xa_try(
        (|| {
            sys_argv()
        })
    );
    if (al_eq(r[0], sym("ok")) && pairp(r[1])) {
        xa_cli_strict_types_loop(tail(r[1]))
    } else {
        None
    }
}

/// Return `cflags` with slot 6 (`no-tc`) and slot 8 (`strict-tc`) set, preserving slots 0..5, slot 7 (`pend`), and slot 9 (`mt-opts`).
pub fn xa_cflags_with_tc(cflags: Val, no_tc: Val, strict_tc: Val) -> Val {
    let pend = xa_nth_safe(7, cflags);
    let mt = xa_nth_safe(9, cflags);
    if (no_tc.is_none() && strict_tc.is_none()) {
        cflags
    } else if (!mt.is_none()) {
        vec![
            xa_nth_safe(0, cflags),
            xa_nth_safe(1, cflags),
            xa_nth_safe(2, cflags),
            xa_nth_safe(3, cflags),
            xa_nth_safe(4, cflags),
            xa_nth_safe(5, cflags),
            (!no_tc.is_none()),
            pend,
            (!strict_tc.is_none()),
            mt
        ]
    } else if strict_tc.is_none() {
        if pend.is_none() {
            vec![
                xa_nth_safe(0, cflags),
                xa_nth_safe(1, cflags),
                xa_nth_safe(2, cflags),
                xa_nth_safe(3, cflags),
                xa_nth_safe(4, cflags),
                xa_nth_safe(5, cflags),
                true
            ]
        } else {
            vec![
                xa_nth_safe(0, cflags),
                xa_nth_safe(1, cflags),
                xa_nth_safe(2, cflags),
                xa_nth_safe(3, cflags),
                xa_nth_safe(4, cflags),
                xa_nth_safe(5, cflags),
                true,
                pend
            ]
        }
    } else {
        vec![
            xa_nth_safe(0, cflags),
            xa_nth_safe(1, cflags),
            xa_nth_safe(2, cflags),
            xa_nth_safe(3, cflags),
            xa_nth_safe(4, cflags),
            xa_nth_safe(5, cflags),
            (!no_tc.is_none()),
            pend,
            true
        ]
    }
}

/// Report whether static type checking is disabled on `mod` (`cflags` slot 6 = `no-tc`).
pub fn xa_cmod_no_typecheck_p(mod_: Val) -> Val {
    (!(xa_nth_safe(6, xa_cmod_cflags(mod_))).is_none())
}

/// Report whether strict static type checking is enabled on `mod` (`cflags` slot 8 = `strict-tc`, unless `no-tc` is set).
pub fn xa_cmod_strict_types_p(mod_: Val) -> Val {
    let cf = xa_cmod_cflags(mod_);
    ((xa_nth_safe(6, cf)).is_none() && (!(xa_nth_safe(8, cf)).is_none()))
}

/// Construct a frozen multi-target/object-mode options record stored in `cflags` slot 9.
pub fn xa_mt_opts_mk(tgt_desc: Val, out_obj_p: Val, lib_mode_p: Val, lib_prefix: Val, minos: Val, sdk_ver: Val) -> Val {
    vec![tgt_desc, out_obj_p, lib_mode_p, lib_prefix, minos, sdk_ver]
}

/// Return the optional multi-target options record from `mod` (`cflags` slot 9), or nil for stock static ELF64.
pub fn xa_cmod_mt_opts(mod_: Val) -> Val {
    xa_nth_safe(9, xa_cmod_cflags(mod_))
}

/// Return the active target descriptor for `mod` (defaulting to x86-64-linux when unset).
pub fn xa_cmod_target_desc(mod_: Val) -> Val {
    let mo = xa_cmod_mt_opts(mod_);
    if (pairp(mo) && (!(nth(0, mo)).is_none())) {
        nth(0, mo)
    } else {
        xa_tgt_lookup("x86-64-linux")
    }
}

/// Return non-nil when `mod` is compiling to a relocatable object file (--out-obj).
pub fn xa_cmod_out_obj_p(mod_: Val) -> Val {
    let mo = xa_cmod_mt_opts(mod_);
    (pairp(mo) && (!(nth(1, mo)).is_none()))
}

/// Return non-nil when `mod` is compiling in C-callable library mode (--lib).
pub fn xa_cmod_lib_mode_p(mod_: Val) -> Val {
    let mo = xa_cmod_mt_opts(mod_);
    (pairp(mo) && (!(nth(2, mo)).is_none()))
}

/// Return the --lib-prefix identifier string for `mod` (default "").
pub fn xa_cmod_lib_prefix(mod_: Val) -> Val {
    let mo = xa_cmod_mt_opts(mod_);
    if (pairp(mo) && stringp(nth(3, mo))) {
        nth(3, mo)
    } else {
        ""
    }
}

/// Return the packed Apple LC_BUILD_VERSION minos value for `mod` (0 if unset).
pub fn xa_cmod_minos(mod_: Val) -> Val {
    let mo = xa_cmod_mt_opts(mod_);
    if (pairp(mo) && numberp(nth(4, mo))) {
        nth(4, mo)
    } else {
        0
    }
}

/// Return the packed Apple LC_BUILD_VERSION sdk value for `mod` (0 = n/a if unset).
pub fn xa_cmod_sdk_ver(mod_: Val) -> Val {
    let mo = xa_cmod_mt_opts(mod_);
    if (pairp(mo) && numberp(nth(5, mo))) {
        nth(5, mo)
    } else {
        0
    }
}

/// Return `cflags` with slot 9 (`mt-opts`) attached while preserving slots 0..8.
pub fn xa_cflags_with_mt(cflags: Val, mt_opts: Val) -> Val {
    if mt_opts.is_none() {
        cflags
    } else {
        vec![
            xa_nth_safe(0, cflags),
            xa_nth_safe(1, cflags),
            xa_nth_safe(2, cflags),
            xa_nth_safe(3, cflags),
            xa_nth_safe(4, cflags),
            xa_nth_safe(5, cflags),
            xa_nth_safe(6, cflags),
            xa_nth_safe(7, cflags),
            xa_nth_safe(8, cflags),
            mt_opts
        ]
    }
}

/// Compute and cache per-function return-value counts in `cflags` once when `--trace` is active.
pub fn xa_trace_cache_retcounts(mod_: Val) -> Val {
    if xa_cmod_trace_fn(mod_).is_none() {
        mod_
    } else {
        let cf = xa_cmod_cflags(mod_);
        xa_cmod_set_cflags(
            mod_,
            xa_cflags_with_tc(vec![
                nth(0, cf),
                nth(1, cf),
                nth(2, cf),
                nth(3, cf),
                xa_trace_retcounts(mod_),
                xa_nth_safe(5, cf),
                None,
                xa_nth_safe(7, cf)
            ], xa_nth_safe(6, cf), xa_nth_safe(8, cf))
        )
    }
}

/// Query the number of return value lanes a traced function can produce (1 for scalar, or inferred MV capacity).
pub fn xa_trace_retcnt(name: Val, params: Val, body: Val, mod_: Val) -> Val {
    if (xa_cmod_declared_retcnt(name, mod_) == 1) {
        1
    } else {
        let cached = xa_nth_safe(4, xa_cmod_cflags(mod_));
        let counts = (if cached.is_none() { xa_trace_retcounts(mod_) } else { cached });
        xa_air_l_retcnt_capacity(xa_air_l_infer_fn_retcnt(body, xa_param_names_list(params, None), counts))
    }
}

/// Generate synthetic `__xa_tr_rN` local variable names to capture all return lanes of a traced function.
pub fn xa_trace_result_names(n: Val, idx: Val, acc: Val) -> Val {
    if (idx >= n) {
        reverse(acc)
    } else {
        xa_trace_result_names(n, al_wrap((idx + 1)), cons(string_to_symbol(concat("__xa_tr_r", idx.to_string())), acc))
    }
}

/// Rewrite a function body into a `--trace` wrapper that times execution and logs JSON `TRACE {...}` to stderr while preserving MV returns.
pub fn xa_wrap_trace_body(fname: Val, params: Val, tparams: Val, body: Val, retcnt: Val) -> Val {
    let pbnds = xa_trace_param_bnds(params, tparams, None);
    let body_expr = (if pbnds.is_none() { (if body.is_none() { None } else { (if tail(body).is_none() { head(body) } else { cons(sym("let"), cons(None, body)) }) }) } else { (if body.is_none() { vec![sym("let"), pbnds, None] } else { cons(sym("let"), cons(pbnds, body)) }) });
    let efn = xa_json_esc_str(fname);
    let results = xa_trace_result_names(retcnt, 0, None);
    let primary = head(results);
    let emit = vec![
        sym("print-err"),
        vec![
            sym("cat"),
            concat("TRACE {\"fn\":\"", concat(efn, "\",\"args\":")),
            vec![
                sym("cat"),
                sym("__xa_tr_args"),
                vec![
                    sym("cat"),
                    ",\"ret\":",
                    vec![
                        sym("cat"),
                        vec![sym("xa-std-json-str"), vec![sym("format-sexp"), primary]],
                        vec![
                            sym("cat"),
                            ",\"ns\":",
                            vec![sym("cat"), vec![sym("str"), vec![sym("-"), vec![sym("sys-time-ns")], sym("__xa_tr_t0")]], "}"]
                        ]
                    ]
                ]
            ]
        ]
    ];
    let result_expr = if (retcnt == 1) {
        vec![sym("let"), vec![vec![primary, body_expr]], emit, primary]
    } else {
        vec![sym("mv-let"), results, body_expr, emit, cons(sym("values"), results)]
    };
    vec![
        vec![
            sym("let"),
            vec![
                vec![
                    sym("__xa_tr_args"),
                    vec![sym("xa-std-json-str"), vec![sym("format-sexp"), cons(sym("list"), tparams)]]
                ]
            ],
            vec![sym("let"), vec![vec![sym("__xa_tr_t0"), vec![sym("sys-time-ns")]]], result_expr]
        ]
    ]
}

/// Wrap a function's parameters and body with `--trace` logging if its name matches the active trace filter.
pub fn xa_maybe_trace_fn(fname: Val, params: Val, body: Val, mod_: Val) -> Val {
    if al_truthy(&(xa_trace_matches_p(xa_cmod_trace_fn(mod_), fname))) {
        let tparams = xa_trace_fresh_params(params, 0, None);
        let retcnt = xa_trace_retcnt(fname, params, body, mod_);
        cons(tparams, xa_wrap_trace_body(fname, params, tparams, body, retcnt))
    } else {
        cons(params, body)
    }
}

/// Build a module-scoped or XAO-prefixed internal symbol label for literals, strings, symbols, or quotes.
pub fn xa_obj_sym(pfx: Val, id: Val, mod_: Val) -> Val {
    let op = xa_cmod_xcmobjpfx(mod_);
    if (op.len() == 0) {
        concat(pfx, id.to_string())
    } else {
        xa_cat3(op, pfx, id.to_string())
    }
}

/// Check whether a function name is module-private (`defun-local`/`def-`) in the current compilation unit.
pub fn xa_is_local_fn_p(fname: Val, mod_: Val) -> Val {
    let hit = xa_sb_get(fname, xa_cmod_xcmlocals(mod_));
    if hit.is_none() {
        None
    } else {
        tail(hit)
    }
}

/// Resolve the assembly/link label for a function entry point in standalone or XAO object-module mode.
pub fn xa_fn_lbl_of(fid: Val, fname: Val, mod_: Val) -> Val {
    let op = xa_cmod_xcmobjpfx(mod_);
    if (op.len() == 0) {
        concat("xfn_", fid.to_string())
    } else if al_truthy(&(xa_is_local_fn_p(fname, mod_))) {
        xa_cat3(op, "xfn:", fname)
    } else {
        concat("xfn:", fname)
    }
}

/// Resolve the static closure-object label for a top-level function in standalone or XAO object-module mode.
pub fn xa_clo_lbl_of(fid: Val, fname: Val, mod_: Val) -> Val {
    let op = xa_cmod_xcmobjpfx(mod_);
    if (op.len() == 0) {
        concat("xclo_", fid.to_string())
    } else if al_truthy(&(xa_is_local_fn_p(fname, mod_))) {
        xa_cat3(op, "xclo:", fname)
    } else {
        concat("xclo:", fname)
    }
}

/// Reserve one stack spill slot in the function context and advance the high-water max-slot watermark.
pub fn xa_ctx_alloc_slot(ctx: Val) -> Val {
    let s = xa_fnctx_xfcslot(ctx);
    let ns = (s + 1);
    let mx = xa_max2(xa_fnctx_xfcmaxslot(ctx), ns);
    let nctx = xa_fnctx_upd(ctx, _slot, ns, _maxslot, mx);
    cons(s, nctx)
}

/// Reserve a contiguous run of stack spill slots in the function context and update the max-slot watermark.
pub fn xa_ctx_alloc_slots(cnt: Val, ctx: Val) -> Val {
    let s = xa_fnctx_xfcslot(ctx);
    let ns = (s + cnt);
    let mx = xa_max2(xa_fnctx_xfcmaxslot(ctx), ns);
    let nctx = xa_fnctx_upd(ctx, _slot, ns, _maxslot, mx);
    cons(s, nctx)
}

/// Rewind the active stack-slot cursor after a scoped subexpression while preserving the max-slot watermark.
pub fn xa_ctx_restore_slot(saved: Val, ctx: Val) -> Val {
    xa_fnctx_upd(ctx, _slot, saved)
}

/// Materialize an integer literal into a target register, using a tagged fixnum immediate or an interned bignum load.
pub fn xa_cg_int_into(n: Val, reg: Val, mod_: Val) -> Val {
    if al_truthy(&(xa_fixnum_fits(n))) {
        xa_cg_int_fix_into(n, reg, mod_)
    } else {
        let pair = xa_cmod_intern_big(n.to_string(), mod_);
        let bid = head(pair);
        let mod2 = tail(pair);
        let lbl = xa_obj_sym("xbig_", bid, mod2);
        xa_emit(mod2, mov_rrip(reg, lbl))
    }
}

/// Load a small integer literal as a shifted tagged fixnum (n * 8) directly into a register.
pub fn xa_cg_int_fix_into(n: Val, reg: Val, mod_: Val) -> Val {
    let n8 = (n * 8);
    xa_emit(mod_, mov_ri(reg, n8))
}

/// Materialize an integer literal into the primary result register rax.
pub fn xa_cg_int(n: Val, mod_: Val) -> Val {
    xa_cg_int_into(n, 0, mod_)
}

/// Materialize a string literal into a register, loading the static empty-string singleton or an interned tagged string pointer.
pub fn xa_cg_str_into(s: Val, reg: Val, mod_: Val) -> Val {
    if (s.len() == 0) {
        xa_emit(mod_, mov_rrip(reg, "rt_val_empty_str"))
    } else {
        let pair = xa_cmod_intern_str(s, mod_);
        let sid = head(pair);
        let mod2 = tail(pair);
        let lbl = xa_obj_sym("xstr_", sid, mod2);
        let mod3 = xa_emit(mod2, lea_rip(reg, lbl));
        xa_emit(mod3, add_ri(reg, 2))
    }
}

/// Materialize a string literal into rax.
pub fn xa_cg_str(s: Val, mod_: Val) -> Val {
    xa_cg_str_into(s, 0, mod_)
}

/// Materialize a case-folded symbol literal into a register from the interned symbol table or rt_val_t.
pub fn xa_cg_sym_lit_into(sname: Val, reg: Val, mod_: Val) -> Val {
    let low = string_downcase(sname);
    if (low == "t") {
        xa_emit(mod_, mov_rrip(reg, "rt_val_t"))
    } else {
        let pair = xa_cmod_intern_sym(low, mod_);
        let sid = head(pair);
        let mod2 = tail(pair);
        let lbl = xa_obj_sym("xsym_", sid, mod2);
        xa_emit(mod2, mov_rrip(reg, lbl))
    }
}

/// Materialize a symbol literal into rax.
pub fn xa_cg_sym_lit(sname: Val, mod_: Val) -> Val {
    xa_cg_sym_lit_into(sname, 0, mod_)
}

/// Emit startup code interning every module symbol literal directly onto a reverse IR accumulator without copying `mod`.
pub fn xa_init_syms_buf(symord: Val, objpfx: Val, buf: Val) -> Val {
    if symord.is_none() {
        buf
    } else {
        let ent = head(symord);
        let sid = head(ent);
        let nm = tail(ent);
        let idstr = sid.to_string();
        let slbl = (if (objpfx.len() == 0) { concat("xsym_", idstr) } else { xa_cat3(objpfx, "xsym_", idstr) });
        let nlbl = (if (objpfx.len() == 0) { concat("xsymn_", idstr) } else { xa_cat3(objpfx, "xsymn_", idstr) });
        let b1 = xa_asm(buf, lea_rip(7, nlbl), mov_ri(6, nm.len()), call("rt_intern_buf"), mov_ripr(slbl, 0));
        xa_init_syms_buf(tail(symord), objpfx, b1)
    }
}

/// Emit startup code parsing every module bignum literal directly onto a reverse IR accumulator without copying `mod`.
pub fn xa_init_bigs_buf(bigord: Val, objpfx: Val, buf: Val) -> Val {
    if bigord.is_none() {
        buf
    } else {
        let ent = head(bigord);
        let bid = head(ent);
        let dec = tail(ent);
        let idstr = bid.to_string();
        let blbl = (if (objpfx.len() == 0) { concat("xbig_", idstr) } else { xa_cat3(objpfx, "xbig_", idstr) });
        let nlbl = (if (objpfx.len() == 0) { concat("xbign_", idstr) } else { xa_cat3(objpfx, "xbign_", idstr) });
        let b1 = xa_asm(buf, lea_rip(7, nlbl), mov_ri(6, dec.len()), call("rt_cstr_to_num"), mov_ripr(blbl, 0));
        xa_init_bigs_buf(tail(bigord), objpfx, b1)
    }
}

/// Format a quote/literal data label from prefix, numeric id, and optional XAO object prefix.
pub fn xa_init_qenv_lbl(pfx: Val, id: Val, objpfx: Val) -> Val {
    if (objpfx.len() == 0) {
        concat(pfx, id.to_string())
    } else {
        xa_cat3(objpfx, pfx, id.to_string())
    }
}

/// Pre-intern literals inside elements of a quoted list or vector while tracking max spill slot and node weight.
pub fn xa_init_preintern_qelems(xs: Val, slot: Val, maxs: Val, w: Val, mod_: Val) -> Val {
    if xs.is_none() {
        vec![maxs, w, mod_]
    } else {
        let r = xa_init_preintern_qval(head(xs), slot, maxs, w, mod_);
        xa_init_preintern_qelems(tail(xs), slot, nth(0, r), nth(1, r), nth(2, r))
    }
}

/// Pre-intern a quoted map literal's key-value pair list in exact `xa-init-build-qmap` order.
pub fn xa_init_preintern_qmap(pairs: Val, slot: Val, maxs: Val, w: Val, mod_: Val) -> Val {
    xa_init_preintern_qval(pairs, slot, maxs, al_wrap((w + 2)), mod_)
}

/// Pre-intern a quoted vector literal's elements and compute exact stack-slot watermark: a staged literal
/// (`xa-init-qvec-staged-p`) holds its `n` elements in slots `slot..slot+n-1`, an in-place one only its heap vector in
/// `slot`, and its elements build above those slots.
pub fn xa_init_preintern_qvec(elems: Val, slot: Val, maxs: Val, w: Val, mod_: Val) -> Val {
    if (xa_chk_plen(elems, 0) < 0) {
        panic!("{}", "Malformed vector literal: improper argument list");
    } else {
        let n = xa_list_len(elems);
        if (n == 0) {
            vec![maxs, al_wrap((w + 3)), mod_]
        } else {
            let slot1 = if al_truthy(&(xa_init_qvec_staged_p(slot, n))) {
                al_wrap((slot + n))
            } else {
                al_wrap((slot + 1))
            };
            let max1 = (if (slot1 > maxs) { slot1 } else { maxs });
            xa_init_preintern_qelems(elems, slot1, max1, al_wrap((w + 3)), mod_)
        }
    }
}

/// Pre-intern a quoted list spine (tail first, then elements right-to-left) matching `xa-init-build-qlist-spine` exactly.
pub fn xa_init_preintern_qlist(qv: Val, slot: Val, maxs: Val, w: Val, mod_: Val) -> Val {
    let sp = xa_qpair_split(qv, None);
    let revs = head(sp);
    let tail_2 = tail(sp);
    let slot1 = al_wrap((slot + 1));
    let max1 = (if (slot1 > maxs) { slot1 } else { maxs });
    let rt = xa_init_preintern_qval(tail_2, slot1, max1, al_wrap((w + 1)), mod_);
    xa_init_preintern_qelems(revs, slot1, nth(0, rt), nth(1, rt), nth(2, rt))
}

/// Pre-intern every symbol, string, and bignum inside a quoted datum and return `(maxs weight mod)` without emitting IR.
pub fn xa_init_preintern_qval(qv: Val, slot: Val, maxs: Val, w: Val, mod_: Val) -> Val {
    if qv.is_none() {
        vec![maxs, al_wrap((w + 1)), mod_]
    } else if numberp(qv) {
        vec![
            maxs,
            al_wrap((w + 1)),
            if al_truthy(&(xa_fixnum_fits(qv))) {
                mod_
            } else {
                tail(xa_cmod_intern_big(qv.to_string(), mod_))
            }
        ]
    } else if stringp(qv) {
        vec![
            maxs,
            al_wrap((w + 1)),
            (if (qv.len() == 0) { mod_ } else { tail(xa_cmod_intern_str(qv, mod_)) })
        ]
    } else if symbolp(qv) {
        let low = string_downcase(qv.to_string());
        vec![
            maxs,
            al_wrap((w + 1)),
            (if (low == "t") { mod_ } else { tail(xa_cmod_intern_sym(low, mod_)) })
        ]
    } else if f64p(qv) {
        let fs = f64_to_str(qv);
        vec![
            maxs,
            al_wrap((w + 2)),
            (if (fs.len() == 0) { mod_ } else { tail(xa_cmod_intern_str(fs, mod_)) })
        ]
    } else if pairp(qv).is_none() {
        panic!("{}", concat("Unsupported quoted literal value: ", format_sexp(qv)));
    } else if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_vec_lit")) {
        xa_init_preintern_qvec(tail(qv), slot, maxs, w, mod_)
    } else if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_map_lit")) {
        xa_init_preintern_qmap(tail(qv), slot, maxs, w, mod_)
    } else {
        xa_init_preintern_qlist(qv, slot, maxs, w, mod_)
    }
}

/// Pre-intern all module quotes in emission order, returning `(maxs total-weight weighted-quos mod)`.
pub fn xa_init_preintern_quotes(quos: Val, slot: Val, maxs: Val, totw: Val, wacc: Val, mod_: Val) -> Val {
    if quos.is_none() {
        vec![maxs, totw, reverse(wacc), mod_]
    } else {
        let ent = head(quos);
        let r = xa_init_preintern_qval(tail(ent), slot, maxs, 0, mod_);
        let nmax = nth(0, r);
        let qw = nth(1, r);
        let nmod = nth(2, r);
        xa_init_preintern_quotes(tail(quos), slot, nmax, al_wrap((totw + qw)), cons(cons(qw, ent), wacc), nmod)
    }
}

/// Emit a pre-interned string literal load into register `reg` as pre-normalized numeric IR onto a reverse accumulator.
pub fn xa_init_emit_str_buf(s: Val, reg: Val, qenv: Val, acc: Val) -> Val {
    if (s.len() == 0) {
        cons(vec![16, reg, "rt_val_empty_str"], acc)
    } else {
        let lbl = xa_init_qenv_lbl("xstr_", (al_at(qenv, 1)).get(s), al_at(qenv, 3));
        cons(vec![11, reg, 2], cons(vec![15, reg, lbl], acc))
    }
}

/// Test whether a quoted datum can load directly into any GPR without runtime calls, GC, or clobbering rax/rsi.
pub fn xa_init_qval_atom_p(qv: Val) -> Val {
    (qv.is_none() || ((numberp(qv) && (!f64p(qv))) || (stringp(qv) || symbolp(qv))))
}

/// Emit a quoted map literal into rax as pre-normalized numeric IR onto a reverse accumulator.
pub fn xa_init_emit_qmap_buf(pairs: Val, slot: Val, qenv: Val, acc: Val) -> Val {
    let a1 = xa_init_emit_qval_dst(pairs, 7, slot, qenv, acc);
    cons(vec![9, "rt_b_map_from_pairs"], a1)
}

/// Emit quoted vector elements into descending stack slots as pre-normalized numeric IR onto a reverse accumulator.
pub fn xa_init_emit_qvec_loop_buf(elems: Val, sl: Val, slot1: Val, qenv: Val, acc: Val) -> Val {
    if elems.is_none() {
        acc
    } else {
        let __th_1 = acc;
        let __th_2 = xa_init_emit_qval_dst(head(elems), 0, slot1, qenv, __th_1);
        let __th_3 = cons(vec![3, 5, xa_slot_off(sl), 0], __th_2);
        xa_init_emit_qvec_loop_buf(tail(elems), al_wrap((sl - 1)), slot1, qenv, __th_3)
    }
}

/// Emit a quoted vector literal `#(...)` into rax as pre-normalized numeric IR onto a reverse accumulator. A literal too
/// wide for init-frame staging (`xa-init-qvec-staged-p`) is built in place by `xa-init-emit-qvec-heap-buf`.
pub fn xa_init_emit_qvec_buf(elems: Val, slot: Val, qenv: Val, acc: Val) -> Val {
    let n = xa_list_len(elems);
    if (n == 0) {
        cons(vec![9, "rt_b_vec"], cons(vec![4, 6, 0], cons(vec![4, 7, 0], acc)))
    } else if al_truthy(&(xa_init_qvec_staged_p(slot, n))) {
        let slot1 = al_wrap((slot + n));
        let topsl = al_wrap((slot1 - 1));
        let a1 = xa_init_emit_qvec_loop_buf(elems, topsl, slot1, qenv, acc);
        cons(vec![9, "rt_b_vec"], cons(vec![14, 6, 5, xa_slot_off(topsl)], cons(vec![4, 7, n], a1)))
    } else {
        xa_init_emit_qvec_heap_buf(elems, n, slot, qenv, acc)
    }
}

/// Emit an in-place quoted vector build as pre-normalized numeric IR: `rt_w2p_alloc_vec_nil` allocates the nil-filled
/// `n`-element vector (from the old generation when it outgrows the nursery) into GC slot `slot`, then every element,
/// built above that slot, is stored through the `rt_rem_slot` write barrier at the vector's current address, reloaded
/// from the slot after each build since a collection may move it. Leaves the vector in rax.
pub fn xa_init_emit_qvec_heap_buf(elems: Val, n: Val, slot: Val, qenv: Val, acc: Val) -> Val {
    let voff = xa_slot_off(slot);
    let __th_1 = acc;
    let __th_2 = cons(vec![4, 7, n], __th_1);
    let __th_3 = cons(vec![9, "rt_w2p_alloc_vec_nil"], __th_2);
    let __th_4 = cons(vec![3, 5, voff, 0], __th_3);
    let __th_5 = xa_init_emit_qvec_heap_loop_buf(elems, 0, voff, al_wrap((slot + 1)), qenv, __th_4);
    cons(vec![2, 0, 5, voff], __th_5)
}

/// Store quoted vector elements `i..` into the heap vector rooted at `[rbp+voff]`: build the element into rsi (nested
/// data uses slots from `slot1`), load the vector, point rdi at its element `i` (tagged address + 16 - 5 + 8i) and
/// call `rt_rem_slot`, which stores and records the slot when an old-generation vector receives a nursery object.
pub fn xa_init_emit_qvec_heap_loop_buf(elems: Val, i: Val, voff: Val, slot1: Val, qenv: Val, acc: Val) -> Val {
    if elems.is_none() {
        acc
    } else {
        let __th_1 = acc;
        let __th_2 = xa_init_emit_qval_dst(head(elems), 6, slot1, qenv, __th_1);
        let __th_3 = cons(vec![2, 7, 5, voff], __th_2);
        let __th_4 = cons(vec![11, 7, al_wrap((11 + al_wrap((8 * i))))], __th_3);
        let __th_5 = cons(vec![9, "rt_rem_slot"], __th_4);
        xa_init_emit_qvec_heap_loop_buf(tail(elems), al_wrap((i + 1)), voff, slot1, qenv, __th_5)
    }
}

/// Emit a quoted list's right-to-left `rt_b_cons` loop directly as pre-normalized numeric IR, keeping atom-car
/// steps in registers (`mov rsi, rax`) and spilling to GC-rooted `[rbp+toff]` only before compound-car calls.
pub fn xa_init_emit_qlist_cons_buf(revs: Val, toff: Val, slot1: Val, qenv: Val, acc: Val) -> Val {
    if revs.is_none() {
        acc
    } else {
        let el = head(revs);
        if al_truthy(&(xa_init_qval_atom_p(el))) {
            let __th_1 = acc;
            let __th_2 = cons(vec![1, 6, 0], __th_1);
            let __th_3 = xa_init_emit_qval_dst(el, 7, slot1, qenv, __th_2);
            let __th_4 = cons(vec![9, "rt_b_cons"], __th_3);
            xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, __th_4)
        } else {
            let a1 = cons(vec![3, 5, toff, 0], acc);
            let a2 = xa_init_emit_qval_dst(el, 7, slot1, qenv, a1);
            let a3 = cons(vec![9, "rt_b_cons"], cons(vec![2, 6, 5, toff], a2));
            xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, a3)
        }
    }
}

/// Emit a quoted list spine into rax as pre-normalized numeric IR without `xa-cmod` or `xa-fnctx` allocations.
pub fn xa_init_emit_qlist_buf(qv: Val, slot: Val, qenv: Val, acc: Val) -> Val {
    let sp = xa_qpair_split(qv, None);
    let revs = head(sp);
    let tail_2 = tail(sp);
    let toff = xa_slot_off(slot);
    let slot1 = al_wrap((slot + 1));
    let el0 = head(revs);
    if al_truthy(&(xa_init_qval_atom_p(el0))) {
        let __th_1 = acc;
        let __th_2 = xa_init_emit_qval_dst(tail_2, 6, slot1, qenv, __th_1);
        let __th_3 = xa_init_emit_qval_dst(el0, 7, slot1, qenv, __th_2);
        let __th_4 = cons(vec![9, "rt_b_cons"], __th_3);
        xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, __th_4)
    } else {
        let a1 = xa_init_emit_qval_dst(tail_2, 0, slot1, qenv, acc);
        let a2 = cons(vec![3, 5, toff, 0], a1);
        let a3 = xa_init_emit_qval_dst(el0, 7, slot1, qenv, a2);
        let a4 = cons(vec![9, "rt_b_cons"], cons(vec![2, 6, 5, toff], a3));
        xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, a4)
    }
}

/// Emit pre-normalized numeric IR materializing a pre-interned quoted datum into GPR `dst` (0=rax, 6=rsi, 7=rdi).
pub fn xa_init_emit_qval_dst(qv: Val, dst: Val, slot: Val, qenv: Val, acc: Val) -> Val {
    if qv.is_none() {
        cons(vec![4, dst, 7], acc)
    } else if (numberp(qv) && (!f64p(qv))) {
        if al_truthy(&(xa_fixnum_fits(qv))) {
            cons(vec![4, dst, (qv * 8)], acc)
        } else {
            let lbl = xa_init_qenv_lbl("xbig_", (al_at(qenv, 2)).get(qv.to_string()), al_at(qenv, 3));
            cons(vec![16, dst, lbl], acc)
        }
    } else if stringp(qv) {
        xa_init_emit_str_buf(qv, dst, qenv, acc)
    } else if symbolp(qv) {
        let low = string_downcase(qv.to_string());
        if (low == "t") {
            cons(vec![16, dst, "rt_val_t"], acc)
        } else {
            let lbl = xa_init_qenv_lbl("xsym_", (al_at(qenv, 0)).get(low), al_at(qenv, 3));
            cons(vec![16, dst, lbl], acc)
        }
    } else if f64p(qv) {
        let a1 = cons(vec![9, "rt_b_f64"], xa_init_emit_str_buf(f64_to_str(qv), 7, qenv, acc));
        if (dst == 0) {
            a1
        } else {
            cons(vec![1, dst, 0], a1)
        }
    } else if pairp(qv).is_none() {
        panic!("{}", concat("Unsupported quoted literal value: ", format_sexp(qv)));
    } else if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_vec_lit")) {
        let a1 = xa_init_emit_qvec_buf(tail(qv), slot, qenv, acc);
        if (dst == 0) {
            a1
        } else {
            cons(vec![1, dst, 0], a1)
        }
    } else if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_map_lit")) {
        let a1 = xa_init_emit_qmap_buf(tail(qv), slot, qenv, acc);
        if (dst == 0) {
            a1
        } else {
            cons(vec![1, dst, 0], a1)
        }
    } else {
        let a1 = xa_init_emit_qlist_buf(qv, slot, qenv, acc);
        if (dst == 0) {
            a1
        } else {
            cons(vec![1, dst, 0], a1)
        }
    }
}

/// Emit IR materializing a pre-interned quoted datum into `rax` directly onto a reverse IR accumulator.
pub fn xa_init_emit_qval_buf(qv: Val, slot: Val, qenv: Val, acc: Val) -> Val {
    xa_init_emit_qval_dst(qv, 0, slot, qenv, acc)
}

/// Stream-compile a slice of quotes one quote at a time directly from pre-normalized label-free IR into `csst`.
pub fn xa_init_par_quotes_loop(quos: Val, slot: Val, o2p: Val, qenv: Val, csst: Val) -> Val {
    if quos.is_none() {
        csst
    } else {
        let ent = head(quos);
        let qid = head(ent);
        let qv = tail(ent);
        let qlbl = xa_init_qenv_lbl("xq_", qid, al_at(qenv, 3));
        let a1 = xa_init_emit_qval_dst(qv, 0, slot, qenv, None);
        let a2 = cons(vec![17, qlbl, 0], a1);
        let ir = reverse(a2);
        let nsst = xa_stream_add_fn_ir_norm(ir, head(csst), 0, nth(1, csst), nth(2, csst));
        xa_init_par_quotes_loop(tail(quos), slot, o2p, qenv, nsst)
    }
}

/// `pmap-vec` worker compiling one contiguous weight-balanced quote chunk into packed `(cpos plen pvec rels)` bytes.
pub fn xa_init_par_quote_chunk(task: Val) -> Val {
    let quos = nth(0, task);
    let slot = nth(1, task);
    let o2p = nth(2, task);
    let qenv = nth(3, task);
    let csst = xa_init_par_quotes_loop(quos, slot, o2p, qenv, xa_stream_new(0, None));
    let cpos = head(csst);
    let packed = xa_par_pack_cacc(nth(2, csst), 0, None, None);
    vec![cpos, nth(0, packed), nth(1, packed), nth(2, packed)]
}

/// Partition weighted quotes into up to `remk` contiguous order-preserving chunks balanced by node weight.
pub fn xa_init_split_wquos(wquos: Val, remk: Val, target: Val, cur: Val, curw: Val, acc: Val) -> Val {
    if wquos.is_none() {
        reverse((if cur.is_none() { acc } else { cons(reverse(cur), acc) }))
    } else if (remk <= 1) {
        xa_init_split_wquos(tail(wquos), 1, target, cons(tail(head(wquos)), cur), curw, acc)
    } else {
        let it = head(wquos);
        let w = head(it);
        let ent = tail(it);
        let nw = al_wrap((curw + w));
        if ((!cur.is_none()) && (nw >= target)) {
            xa_init_split_wquos(tail(wquos), al_wrap((remk - 1)), target, vec![ent], w, cons(reverse(cur), acc))
        } else {
            xa_init_split_wquos(tail(wquos), remk, target, cons(ent, cur), nw, acc)
        }
    }
}

/// Build a vector of parallel quote-worker tasks from partitioned quote chunks.
pub fn xa_init_mk_qtasks(chunks: Val, slot: Val, o2p: Val, qenv: Val, acc: Val) -> Val {
    if chunks.is_none() {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_init_mk_qtasks(tail(chunks), slot, o2p, qenv, cons(vec![head(chunks), slot, o2p, qenv], acc))
    }
}

/// Append packed quote chunks onto streaming assembler state `sst` in exact order without unpacking into cons cells.
pub fn xa_init_merge_qchunks(res_vec: Val, idx: Val, n: Val, vbase: Val, pos: Val, gtbl: Val, acc: Val) -> Val {
    if (idx >= n) {
        vec![pos, gtbl, acc]
    } else {
        let ch = al_at(res_vec, idx);
        let cpos = nth(0, ch);
        let plen = nth(1, ch);
        let pvec = nth(2, ch);
        let rels = nth(3, ch);
        let cvbase = al_wrap((vbase + pos));
        let nacc = (if (plen == 0) { acc } else { cons(vec![pvec, plen, rels, cvbase], acc) });
        xa_init_merge_qchunks(res_vec, al_wrap((idx + 1)), n, vbase, al_wrap((pos + cpos)), gtbl, nacc)
    }
}

/// Stream pre-interned quotes sequentially on the main thread when total quote weight is small (avoids a pmap-vec barrier).
pub fn xa_init_stream_seq_quotes(quos: Val, slot: Val, qenv: Val, vbase: Val, sst: Val) -> Val {
    if quos.is_none() {
        sst
    } else {
        let ent = head(quos);
        let qlbl = xa_init_qenv_lbl("xq_", head(ent), al_at(qenv, 3));
        let a1 = xa_init_emit_qval_dst(tail(ent), 0, slot, qenv, None);
        let ir = reverse(cons(vec![17, qlbl, 0], a1));
        let nsst = xa_stream_add_fn_ir_norm(ir, head(sst), vbase, nth(1, sst), nth(2, sst));
        xa_init_stream_seq_quotes(tail(quos), slot, qenv, vbase, nsst)
    }
}

/// Compile pre-interned weighted quotes in parallel chunks when total weight justifies thread-pool dispatch, else sequentially.
pub fn xa_init_stream_par_quotes(wquos: Val, rquos: Val, totw: Val, slot: Val, o2p: Val, mod_: Val, vbase: Val, sst: Val) -> Val {
    let qenv = vec![xa_cmod_xcmsyms(mod_), xa_cmod_xcmstrs(mod_), xa_cmod_xcmbigs(mod_), xa_cmod_xcmobjpfx(mod_)];
    if (totw < 800) {
        xa_init_stream_seq_quotes(rquos, slot, qenv, vbase, sst)
    } else {
        let nw = (if (totw >= 4000) { 8 } else { 4 });
        let target = {
            let t0 = al_wrap(al_div(al_wrap((totw + al_wrap((nw - 1)))), nw));
            if (t0 < 1) {
                1
            } else {
                t0
            }
        };
        let chunks = xa_init_split_wquos(wquos, nw, target, None, 0, None);
        let tasks = xa_init_mk_qtasks(chunks, slot, o2p, qenv, None);
        let res_vec = pmap_vec(xa_init_par_quote_chunk, tasks);
        xa_init_merge_qchunks(res_vec, 0, res_vec.len(), vbase, head(sst), nth(1, sst), nth(2, sst))
    }
}

/// Emit startup initialization code materializing an arbitrary quoted datum (atoms, f64, vectors, maps, and lists) into rax.
/// An f64 is rebuilt from its shortest decimal text by `rt_b_f64` (string in rdi), exactly like `xa-init-emit-qval-buf`.
pub fn xa_init_build_qval(qv: Val, ctx: Val, mod_: Val) -> Val {
    if qv.is_none() {
        cons(ctx, xa_emit(mod_, mov_ri(0, 7)))
    } else if numberp(qv) {
        cons(ctx, xa_cg_int(qv, mod_))
    } else if stringp(qv) {
        cons(ctx, xa_cg_str(qv, mod_))
    } else if symbolp(qv) {
        cons(ctx, xa_cg_sym_lit(qv.to_string(), mod_))
    } else if f64p(qv) {
        cons(ctx, xa_emit(xa_cg_str_into(f64_to_str(qv), 7, mod_), call("rt_b_f64")))
    } else if pairp(qv).is_none() {
        panic!("{}", concat("Unsupported quoted literal value: ", format_sexp(qv)));
    } else if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_vec_lit")) {
        xa_init_build_qvec(tail(qv), ctx, mod_)
    } else if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_map_lit")) {
        xa_init_build_qmap(tail(qv), ctx, mod_)
    } else {
        xa_init_build_qlist_spine(qv, ctx, mod_)
    }
}

/// Emit startup code constructing a quoted map literal by building its key-value pair list and calling `rt_b_map_from_pairs`.
pub fn xa_init_build_qmap(pairs: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let rr = xa_init_build_qval(pairs, ctx, mod_);
    let ctx1 = xa_ctx_restore_slot(saved, head(rr));
    let m1 = xa_emit(tail(rr), mov_rr(7, 0), call("rt_b_map_from_pairs"));
    cons(ctx1, m1)
}

/// Emit startup code evaluating quoted vector elements into descending stack slots for `rt_b_vec`.
pub fn xa_init_build_qvec_loop(elems: Val, sl: Val, ctx: Val, mod_: Val) -> Val {
    if elems.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let rr = xa_init_build_qval(head(elems), ctx, mod_);
        let ctx1 = xa_ctx_restore_slot(saved, head(rr));
        let m1 = xa_emit(tail(rr), mov_mr(5, xa_slot_off(sl), 0));
        xa_init_build_qvec_loop(tail(elems), (sl - 1), ctx1, m1)
    }
}

/// Emit startup code constructing a quoted `#(...)` vector literal via `rt_b_vec`, or in place
/// (`xa-init-build-qvec-heap`) when its elements would overrun the init-frame staging budget.
pub fn xa_init_build_qvec(elems: Val, ctx: Val, mod_: Val) -> Val {
    if (xa_chk_plen(elems, 0) < 0) {
        panic!("{}", "Malformed vector literal: improper argument list");
    } else {
        let n = xa_list_len(elems);
        if (n == 0) {
            xa_init_build_qvec0_in(ctx, mod_)
        } else if (!(al_truthy(&(xa_init_qvec_staged_p(xa_fnctx_xfcslot(ctx), n))))) {
            xa_init_build_qvec_heap(elems, n, ctx, mod_)
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let sp = xa_ctx_alloc_slots(n, ctx);
            let base = head(sp);
            let ctx1 = tail(sp);
            let topsl = ((base + n) - 1);
            let ev = xa_init_build_qvec_loop(elems, topsl, ctx1, mod_);
            let ctx2 = xa_ctx_restore_slot(saved, head(ev));
            cons(
                ctx2,
                xa_emit(xa_emit(tail(ev), mov_ri(7, n)), lea_rm(6, 5, xa_slot_off(topsl)), call("rt_b_vec"))
            )
        }
    }
}

/// Emit startup code building a quoted vector literal too wide for init-frame staging (`xa-init-qvec-staged-p`) in
/// place: `rt_w2p_alloc_vec_nil` allocates it nil-filled into one reserved GC slot, then each element, built above that
/// slot, is stored through the `rt_rem_slot` barrier at the vector's current (reloaded) address. Leaves it in rax.
pub fn xa_init_build_qvec_heap(elems: Val, n: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let sp = xa_ctx_alloc_slot(ctx);
    let voff = xa_slot_off(head(sp));
    let m1 = xa_emit(mod_, mov_ri(7, n), call("rt_w2p_alloc_vec_nil"), mov_mr(5, voff, 0));
    let ev = xa_init_build_qvec_heap_loop(elems, 0, voff, tail(sp), m1);
    let ctx2 = xa_ctx_restore_slot(saved, head(ev));
    cons(ctx2, xa_emit(tail(ev), mov_rm(0, 5, voff)))
}

/// Emit startup code storing quoted vector elements `i..` into the heap vector rooted at `[rbp+voff]`: build the
/// element into rax, move it to rsi, point rdi at element `i` of the reloaded vector (tagged address + 16 - 5 + 8i)
/// and call `rt_rem_slot`, which stores it and records the slot when an old-generation vector gets a nursery object.
pub fn xa_init_build_qvec_heap_loop(elems: Val, i: Val, voff: Val, ctx: Val, mod_: Val) -> Val {
    if elems.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let rr = xa_init_build_qval(head(elems), ctx, mod_);
        let ctx1 = xa_ctx_restore_slot(saved, head(rr));
        let m1 = xa_emit(
            tail(rr),
            mov_rr(6, 0),
            mov_rm(7, 5, voff),
            add_ri(7, al_wrap((11 + al_wrap((8 * i))))),
            call("rt_rem_slot")
        );
        xa_init_build_qvec_heap_loop(tail(elems), al_wrap((i + 1)), voff, ctx1, m1)
    }
}

/// Fast path emitting startup construction of an empty quoted vector `#()`.
pub fn xa_init_build_qvec0_in(ctx: Val, mod_: Val) -> Val {
    cons(ctx, xa_emit(mod_, mov_ri(7, 0), mov_ri(6, 0), call("rt_b_vec")))
}

/// Iteratively split a quoted list spine into reversed elements and final tail, stopping before embedded `__xa_vec_lit`/`__xa_map_lit`.
pub fn xa_qpair_split(xs: Val, acc: Val) -> Val {
    if pairp(xs).is_none() {
        cons(acc, xs)
    } else if (symbolp(head(xs)) &&
        ((head(xs).to_string() == "__xa_vec_lit") || (head(xs).to_string() == "__xa_map_lit"))) {
        cons(acc, xs)
    } else {
        xa_qpair_split(tail(xs), cons(head(xs), acc))
    }
}

/// Build a quoted list spine right-to-left from reversed elements using `rt_b_cons` against a spilled tail slot.
pub fn xa_init_qlist_cons_loop(revs: Val, stail: Val, ctx: Val, mod_: Val) -> Val {
    if revs.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_init_build_qval(head(revs), ctx, mod_);
        let ctx1 = xa_ctx_restore_slot(saved, head(r1));
        let m1 = xa_emit(tail(r1), mov_rr(7, 0));
        let m2 = xa_emit(m1, mov_rm(6, 5, xa_slot_off(stail)));
        let m3 = xa_emit(m2, call("rt_b_cons"));
        if tail(revs).is_none() {
            cons(ctx1, m3)
        } else {
            let m4 = xa_emit(m3, mov_mr(5, xa_slot_off(stail), 0));
            xa_init_qlist_cons_loop(tail(revs), stail, ctx1, m4)
        }
    }
}

/// Emit iterative startup code constructing a quoted proper or dotted list without deep recursion.
pub fn xa_init_build_qlist_spine(qv: Val, ctx: Val, mod_: Val) -> Val {
    let sp = xa_qpair_split(qv, None);
    let revs = head(sp);
    let tail_2 = tail(sp);
    let saved = xa_fnctx_xfcslot(ctx);
    let slp = xa_ctx_alloc_slot(ctx);
    let stail = head(slp);
    let ctx1 = tail(slp);
    let rt = xa_init_build_qval(tail_2, ctx1, mod_);
    let ctx2 = xa_ctx_restore_slot(xa_fnctx_xfcslot(ctx1), head(rt));
    let m1 = xa_emit(tail(rt), mov_mr(5, xa_slot_off(stail), 0));
    let rl = xa_init_qlist_cons_loop(revs, stail, ctx2, m1);
    cons(xa_ctx_restore_slot(saved, head(rl)), tail(rl))
}

/// Emit startup code populating every `xq_*` quoted-aggregate global slot in the module.
pub fn xa_init_quotes_loop(quos: Val, ctx: Val, mod_: Val) -> Val {
    if quos.is_none() {
        cons(ctx, mod_)
    } else {
        let ent = head(quos);
        let qid = head(ent);
        let qv = tail(ent);
        let saved = xa_fnctx_xfcslot(ctx);
        let rr = xa_init_build_qval(qv, ctx, mod_);
        let ctx1 = xa_ctx_restore_slot(saved, head(rr));
        let qlbl = xa_obj_sym("xq_", qid, tail(rr));
        let m1 = xa_emit(tail(rr), mov_ripr(qlbl, 0));
        xa_init_quotes_loop(tail(quos), ctx1, m1)
    }
}

/// Append top-level expression code to the init function, skipping it in sandbox-worker child processes when `rt_opt_sbworker != 0`.
pub fn xa_emit_init_topcode(topcode: Val, allowskip: Val, mod_: Val, buf: Val) -> Val {
    if topcode.is_none() {
        cons(buf, mod_)
    } else if allowskip.is_none() {
        cons(xa_rev_prepend(topcode, buf), mod_)
    } else {
        let lp = xa_cmod_label(".Lst", mod_);
        let skiplbl = head(lp);
        let mod2 = tail(lp);
        let b1 = cons(vec![16, 0, "rt_opt_sbworker"], buf);
        let b2 = cons(vec![10, 0, 0], b1);
        let b3 = cons(vec![5, "ne", skiplbl], b2);
        let b4 = xa_rev_prepend(topcode, b3);
        cons(cons(vec![0, skiplbl], b4), mod2)
    }
}

/// Reject any mutable top-level globals at data-emission time under Alien's strict purity guarantee.
pub fn xa_emit_data_globs(globord: Val, mod_: Val, acc: Val) -> Val {
    if globord.is_none() {
        acc
    } else {
        panic!("{}", concat("Pure error: mutable globals are not supported: ", tail(head(globord))));
    }
}

/// Emit zero-initialized 8-byte data slots (`xbig_*`) for interned bignum literals.
pub fn xa_emit_data_bigslots(bigord: Val, mod_: Val, acc: Val) -> Val {
    if bigord.is_none() {
        acc
    } else {
        let bid = head(head(bigord));
        let lbl = xa_obj_sym("xbig_", bid, mod_);
        xa_asm(acc, label(lbl), quad_data(0), xa_emit_data_bigslots(tail(bigord), mod_))
    }
}

/// Emit nil-initialized (7) 8-byte data slots (`xq_*`) for startup-built quoted aggregates.
pub fn xa_emit_data_quoslots(quos: Val, mod_: Val, acc: Val) -> Val {
    if quos.is_none() {
        acc
    } else {
        let qid = head(head(quos));
        let lbl = xa_obj_sym("xq_", qid, mod_);
        xa_asm(acc, label(lbl), quad_data(7), xa_emit_data_quoslots(tail(quos), mod_))
    }
}

/// Emit nil-initialized (7) 8-byte data slots (`xsym_*`) for interned module symbols.
pub fn xa_emit_data_symslots(symord: Val, mod_: Val, acc: Val) -> Val {
    if symord.is_none() {
        acc
    } else {
        let ent = head(symord);
        let sid = head(ent);
        let slbl = xa_obj_sym("xsym_", sid, mod_);
        xa_asm(acc, label(slbl), quad_data(7), xa_emit_data_symslots(tail(symord), mod_))
    }
}

/// Emit NUL-terminated C-string name buffers (`xsymn_*`) passed to `rt_intern_buf` at startup.
pub fn xa_emit_data_symstrs(symord: Val, mod_: Val, acc: Val) -> Val {
    if symord.is_none() {
        acc
    } else {
        let ent = head(symord);
        let sid = head(ent);
        let nm = tail(ent);
        let nlbl = xa_obj_sym("xsymn_", sid, mod_);
        let buf = xa_rt_data_cstr(nlbl, nm, acc);
        xa_emit_data_symstrs(tail(symord), mod_, buf)
    }
}

/// Emit NUL-terminated decimal C-string buffers (`xbign_*`) passed to `rt_cstr_to_num` at startup.
pub fn xa_emit_data_bigstrs(bigord: Val, mod_: Val, acc: Val) -> Val {
    if bigord.is_none() {
        acc
    } else {
        let ent = head(bigord);
        let bid = head(ent);
        let dec = tail(ent);
        let nlbl = xa_obj_sym("xbign_", bid, mod_);
        let buf = xa_rt_data_cstr(nlbl, dec, acc);
        xa_emit_data_bigstrs(tail(bigord), mod_, buf)
    }
}

/// Emit 8-byte-aligned tagged static heap string objects (`xstr_*`, header tag 16) directly in `.data`.
pub fn xa_emit_data_strs(strord: Val, mod_: Val, acc: Val) -> Val {
    if strord.is_none() {
        acc
    } else {
        let ent = head(strord);
        let sid = head(ent);
        let sval = tail(ent);
        let slen = sval.len();
        let rawlen = (17 + slen);
        let pad8 = xa_align8_pad(rawlen);
        let aligned = (rawlen + pad8);
        let hshift = (aligned * 256);
        let hdr = (hshift + 16);
        let zpad = (1 + pad8);
        let lbl = xa_obj_sym("xstr_", sid, mod_);
        xa_asm(
            acc,
            label(lbl),
            quad_data(hdr),
            quad_data(slen),
            ascii(sval),
            zero_bytes(zpad),
            xa_emit_data_strs(tail(strord), mod_)
        )
    }
}

/// Emit static top-level function name C-strings (`xen_*`) and static closure objects (`xclo_*`) for all module functions.
pub fn xa_emit_data_fnclos(names: Val, mod_: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let arity = nth(1, frec);
        let flbl = xa_fn_lbl_of(fid, fname, mod_);
        let clbl = xa_clo_lbl_of(fid, fname, mod_);
        let elbl = xa_obj_sym("xen_", fid, mod_);
        let __th_1 = acc;
        let __th_2 = xa_rt_data_cstr(elbl, fname, __th_1);
        let __th_3 = xa_rt_data_bclo(clbl, flbl, arity, __th_2);
        xa_emit_data_fnclos(tail(names), mod_, __th_3)
    }
}

/// Convert a list of exported function names into an AVL string set for O(log n) filtering.
pub fn xa_build_name_set(names: Val, tbl: Val) -> Val {
    if names.is_none() {
        tbl
    } else {
        xa_build_name_set(tail(names), xa_sb_put(head(names), true, tbl))
    }
}

/// Filter the module's function order down to names present in the explicit `(export ...)` set.
pub fn xa_filter_export_names(names: Val, eset: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let nm = head(names);
        if (xa_sb_get(nm, eset)).is_none().is_none() {
            xa_filter_export_names(tail(names), eset, cons(nm, acc))
        } else {
            xa_filter_export_names(tail(names), eset, acc)
        }
    }
}

/// Determine the list of externally visible exported function names (explicit exports, or all non-private functions).
pub fn xa_export_names_for(mod_: Val) -> Val {
    let exps = xa_cmod_xcmexports(mod_);
    if exps.is_none().is_none() {
        xa_filter_export_names(xa_cmod_xcmfunord(mod_), xa_build_name_set(exps, None), None)
    } else {
        xa_shake_collect_pub(xa_cmod_xcmfunord(mod_), xa_cmod_xcmlocals(mod_), None)
    }
}

/// Reject any JIT/sandbox host-callable exported function that declares a unique (`!`) parameter.
pub fn xa_jit_export_uniq_loop(names: Val, utbl: Val) -> Val {
    if names.is_none() {
        true
    } else {
        let uhit = xa_uq_utbl_get(head(names), utbl);
        if ((!uhit.is_none()) &&
            (!tail(uhit).is_none()) &&
            al_truthy(&(xa_uq_any_nonnull_p(head(tail(uhit)))))) {
            panic!("{}", concat("Uniqueness error: function callable by name from the host cannot declare unique (!) parameters: ", concat(head(names), " (host-provided arguments are shared; use def- for helpers that take unique parameters)")));
        } else {
            xa_jit_export_uniq_loop(tail(names), utbl)
        }
    }
}

/// JIT / sandbox units are entered by NAME (xa-jit-call, xa-jit-sandbox*), which bypasses the first-class-use
/// check of the uniqueness checker. Entry functions receive host-owned (shared) arguments, so FBIP in-place
/// updates on a "!" entry parameter would write into host objects. The resolvable names are exactly
/// xa-export-names-for (the (export ...) set, else every non-def- function), so reject unique params there.
pub fn xa_check_jit_export_uniq(mod_: Val) -> Val {
    let _ok = xa_jit_export_uniq_loop(xa_export_names_for(mod_), xa_cmod_utbl(mod_));
    mod_
}

/// Emit `(name-ptr, closure-ptr, arity)` triples for `xa_exports_table` without a trailing terminator.
pub fn xa_emit_data_exports_body(names: Val, mod_: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let arity = nth(1, frec);
        let clbl = xa_clo_lbl_of(fid, fname, mod_);
        let elbl = xa_obj_sym("xen_", fid, mod_);
        xa_asm(
            acc,
            quad_label(elbl),
            quad_label(clbl),
            quad_data(arity),
            xa_emit_data_exports_body(tail(names), mod_)
        )
    }
}

/// Emit the three-qword zero terminator closing an exports or profiling table.
pub fn xa_emit_exports_term_onto(acc: Val) -> Val {
    xa_asm(acc, quad_data(0), quad_data(0), quad_data(0))
}

/// Emit the 24-byte exports terminator carrying the in-bounds `BTBL` sentinel (`1112817986`) in its second qword.
pub fn xa_emit_exports_btbl_term_onto(acc: Val) -> Val {
    xa_asm(acc, quad_data(0), quad_data(1112817986), quad_data(0))
}

/// Parse an unsigned decimal integer from `s` starting at `i` until delimiter byte `end-ch`, returning `nil` on mismatch.
pub fn xa_parse_uint_until(s: Val, i: Val, n: Val, end_ch: Val, acc: Val, got_p: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let c = al_at(s, i);
        if (c == end_ch) {
            if al_truthy(&(got_p)) {
                acc
            } else {
                None
            }
        } else if ((c >= 48) && (c <= 57)) {
            xa_parse_uint_until(s, al_wrap((i + 1)), n, end_ch, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))), true)
        } else {
            None
        }
    }
}

/// Extract the owning function id encoded in a lifted-lambda closure label (`<objpfx>xclo_lam_f<fid>_*`), or `nil`.
pub fn xa_parse_lam_btbl_fid(lbl: Val, objpfx: Val) -> Val {
    let pl = objpfx.len();
    let n = lbl.len();
    if ((n >= al_wrap((pl + 12))) &&
        ((pl == 0) || al_truthy(&(string_eq_at(lbl, 0, objpfx)))) &&
        al_truthy(&(string_eq_at(lbl, pl, "xclo_lam_f")))) {
        xa_parse_uint_until(lbl, al_wrap((pl + 10)), n, 95, 0, None)
    } else {
        None
    }
}

/// Emit `BTBL` entries mapping lifted-lambda closure labels to their owning function's name symbol,
/// plus a `name = 0` barrier entry before trailing top-level lambdas in non-XAO builds.
pub fn xa_emit_data_lam_btbl_loop(items: Val, mod_: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let it = head(items);
        if (pairp(it) && (head(it) == 0) && pairp(tail(it)) && stringp(nth(1, it))) {
            let clbl = nth(1, it);
            if (clbl == "xa_bt_top_bar_mark") {
                xa_asm(
                    acc,
                    quad_data(1),
                    quad_data(0),
                    quad_label("xa_bt_top_bar"),
                    xa_emit_data_lam_btbl_loop(tail(items), mod_)
                )
            } else {
                let fid = xa_parse_lam_btbl_fid(clbl, xa_cmod_xcmobjpfx(mod_));
                if fid.is_none() {
                    xa_emit_data_lam_btbl_loop(tail(items), mod_, acc)
                } else {
                    let elbl = xa_obj_sym("xen_", fid, mod_);
                    xa_asm(
                        acc,
                        quad_label(elbl),
                        quad_label(clbl),
                        quad_data(0),
                        xa_emit_data_lam_btbl_loop(tail(items), mod_)
                    )
                }
            }
        } else {
            xa_emit_data_lam_btbl_loop(tail(items), mod_, acc)
        }
    }
}

/// Emit `(name-ptr, call-count, cycle-total)` profiling table entries (`xpc_*_c`/`xpc_*_t`) for every module function.
pub fn xa_emit_data_prof_loop(names: Val, mod_: Val, acc: Val) -> Val {
    if names.is_none() {
        xa_emit_exports_term_onto(acc)
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let elbl = xa_obj_sym("xen_", fid, mod_);
        let clbl = xa_cat3("xpc_", fid.to_string(), "_c");
        let tlbl = xa_cat3("xpc_", fid.to_string(), "_t");
        xa_asm(
            acc,
            quad_label(elbl),
            label(clbl),
            quad_data(0),
            label(tlbl),
            quad_data(0),
            xa_emit_data_prof_loop(tail(names), mod_)
        )
    }
}

/// Emit the aligned `xa_prof_table` symbol (empty single-zero word when `--profile` is disabled).
pub fn xa_emit_data_prof_table(mod_: Val, acc: Val) -> Val {
    let b0 = xa_asm(acc, align8());
    let b1 = xa_asm(b0, label("xa_prof_table"));
    if xa_cmod_xcmprof(mod_).is_none() {
        xa_asm(b1, quad_data(0))
    } else {
        xa_emit_data_prof_loop(xa_cmod_xcmfunord(mod_), mod_, b1)
    }
}

/// Read whole literal qword records; a relocation or any other directive ends the run.
pub fn xa_air_pool_qwords(xs: Val, words: Val) -> Val {
    if (pairp(xs) && al_eq(caar(xs), 46) && numberp(head(tail(head(xs))))) {
        xa_air_pool_qwords(tail(xs), cons(head(tail(head(xs))), words))
    } else {
        cons(words, xs)
    }
}

/// Compare full payloads after the first-word lookup: distinct tables can share the same first word.
pub fn xa_air_pool_qwords_find(words: Val, bucket: Val) -> Val {
    if bucket.is_none() {
        None
    } else if (words == caar(bucket)) {
        cdar(bucket)
    } else {
        xa_air_pool_qwords_find(words, tail(bucket))
    }
}

/// Move one already-validated literal run onto the reversed output.
pub fn xa_air_pool_qwords_copy(xs: Val, end: Val, acc: Val) -> Val {
    if al_eq(xs, end) {
        acc
    } else {
        xa_air_pool_qwords_copy(tail(xs), end, cons(head(xs), acc))
    }
}

/// Pool large backend-generated numeric constants, leaving addresses, strings, boxed data and mutable globals alone.
/// Both native backends emit an align8/xb*_dr_ label/qword run for an address of an immutable raw data literal.
pub fn xa_air_pool_raw_data_loop(xs: Val, table: Val, aliases: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(aliases, acc)
    } else {
        let f = head(xs);
        let lab = head(tail(xs));
        let nm = (if al_eq(head(lab), 0) { head(tail(lab)) } else { None });
        let body = tail(tail(xs));
        if (al_eq(head(f), 50) &&
            stringp(nm) &&
            (al_truthy(&(string_eq_at(nm, 0, "xbx_dr_"))) || al_truthy(&(string_eq_at(nm, 0, "xba_dr_")))) &&
            al_eq(caar(body), 46)) {
            let run = xa_air_pool_qwords(body, None);
            let words = head(run);
            let rest = tail(run);
            let acc1 = cons(lab, cons(f, acc));
            if ((xa_list_len(words) >= 16) &&
                (rest.is_none() || al_eq(caar(rest), 50) || al_eq(caar(rest), 0))) {
                let key = head(tail(head(body)));
                let bucket = table.get(key);
                let canon = xa_air_pool_qwords_find(words, bucket);
                if canon.is_none() {
                    xa_air_pool_raw_data_loop(rest, map_put(table, key, cons(cons(words, nm), bucket)), aliases, xa_air_pool_qwords_copy(body, rest, acc1))
                } else {
                    xa_air_pool_raw_data_loop(rest, table, map_put(aliases, canon, cons(lab, aliases.get(canon))), cons(f, acc))
                }
            } else {
                xa_air_pool_raw_data_loop(rest, table, aliases, xa_air_pool_qwords_copy(body, rest, acc1))
            }
        } else {
            xa_air_pool_raw_data_loop(tail(xs), table, aliases, cons(f, acc))
        }
    }
}

/// Bind every original relocation target at its canonical payload. Put aliases before the canonical label so the
/// canonical symbol still spans the full record in object symbol tables.
pub fn xa_air_pool_raw_data_aliases(xs: Val, aliases: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let f = head(xs);
        let more = (if al_eq(head(f), 0) { aliases.get(head(tail(f))) } else { None });
        xa_air_pool_raw_data_aliases(tail(xs), aliases, xa_rev_prepend(more, cons(f, acc)))
    }
}

/// Convert reversed data IR to forward order, sharing raw runtime constants without changing code or relocations.
pub fn xa_air_pool_raw_data(xs: Val) -> Val {
    let r = xa_air_pool_raw_data_loop(reverse(xs), HashMap::new(), HashMap::new(), None);
    let aliases = head(r);
    if (aliases.len() == 0) {
        reverse(xs)
    } else {
        xa_air_pool_raw_data_aliases(tail(r), aliases, None)
    }
}

/// Assemble user data, optionally pooling native AOT runtime constants before relocation layout.
pub fn xa_build_user_data_opts(mod_: Val, pool_p: Val) -> Val {
    let rbigs = reverse(xa_cmod_xcmbigord(mod_));
    let rsyms = reverse(xa_cmod_xcmsymord(mod_));
    let d0 = xa_asm(None, label("xa_user_globals_start"));
    let d1 = xa_asm(d0, label("xa_const_globals_start"));
    let d2 = xa_emit_data_bigslots(rbigs, mod_, d1);
    let d3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod_)), mod_, d2);
    let d4 = xa_emit_data_symslots(rsyms, mod_, d3);
    let d4b = xa_asm(d4, label("xa_const_globals_end"));
    let d4c = xa_asm(d4b, label("xa_mut_globals_start"));
    let d4d = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod_)), mod_, d4c);
    let d4e = xa_asm(d4d, label("xa_mut_globals_end"));
    let d5 = xa_asm(d4e, label("xa_user_globals_end"));
    let d6 = xa_emit_data_symstrs(rsyms, mod_, d5);
    let d7 = xa_emit_data_bigstrs(rbigs, mod_, d6);
    let d8 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(mod_)), mod_, d7);
    let d8b = xa_rev_prepend(
        if al_truthy(&(pool_p)) {
            xa_air_pool_raw_data(xa_cmod_xcmdata(mod_))
        } else {
            reverse(xa_cmod_xcmdata(mod_))
        },
        d8
    );
    let d9 = xa_emit_data_fnclos(xa_cmod_xcmfunord(mod_), mod_, d8b);
    let d10 = xa_asm(d9, label("xa_exports_table"));
    let expnames = xa_export_names_for(mod_);
    let __th_1 = d10;
    let __th_2 = xa_emit_data_exports_body(expnames, mod_, __th_1);
    let __th_3 = xa_emit_exports_btbl_term_onto(__th_2);
    let __th_4 = xa_emit_data_exports_body(xa_cmod_xcmfunord(mod_), mod_, __th_3);
    let __th_5 = xa_emit_data_lam_btbl_loop(xa_cmod_xcmdata(mod_), mod_, __th_4);
    let __th_6 = xa_emit_exports_term_onto(__th_5);
    let __th_7 = xa_emit_data_prof_table(mod_, __th_6);
    reverse(__th_7)
}

/// Preserve the original data layout for JIT and other emitters not using the portable AOT constant pool.
pub fn xa_build_user_data(mod_: Val) -> Val {
    xa_build_user_data_opts(mod_, None)
}

/// Select pooling only for native AOT finalization; code and labels have all been collected at this point.
pub fn xa_build_user_data_pooled(mod_: Val) -> Val {
    xa_build_user_data_opts(mod_, true)
}

/// Run either `-O2` or standard `-O1` IR peephole optimization on a function's instruction list.
pub fn xa_peephole_for_mod(insts: Val, mod_: Val) -> Val {
    if al_truthy(&(xa_cmod_o2_p(mod_))) {
        xa_peephole_o2(insts)
    } else {
        xa_peephole(insts)
    }
}

/// Split a list into its first `k` elements and remaining tail for parallel chunk partitioning.
pub fn xa_take_drop(xs: Val, k: Val, acc: Val) -> Val {
    if ((k <= 0) || xs.is_none()) {
        cons(reverse(acc), xs)
    } else {
        xa_take_drop(tail(xs), (k - 1), cons(head(xs), acc))
    }
}

/// Fast-clear the module's code buffer (`car`) without rebuilding the outer `cmod` tuple during parallel chunk compilation.
pub fn xa_par_reset_code(mod_: Val) -> Val {
    cons(None, tail(mod_))
}

/// Extract string-named label definitions and chunk-relative offsets from a compiled instruction sequence.
pub fn xa_par_collect_str_defs(insts: Val, tbl: Val, acc: Val) -> Val {
    if insts.is_none() {
        acc
    } else {
        let ins = head(insts);
        if (head(ins) == 0) {
            let lbl = nth(1, ins);
            if stringp(lbl) {
                let addr = xa_sb_get_val(lbl, tbl);
                if addr.is_none() {
                    xa_par_collect_str_defs(tail(insts), tbl, acc)
                } else {
                    xa_par_collect_str_defs(tail(insts), tbl, cons(cons(lbl, addr), acc))
                }
            } else {
                xa_par_collect_str_defs(tail(insts), tbl, acc)
            }
        } else {
            xa_par_collect_str_defs(tail(insts), tbl, acc)
        }
    }
}

/// Stream one numeric worker function and collect named definitions from its layout events, not a third IR walk.
pub fn xa_par_stream_fn(insts0: Val, sst: Val, sdefs: Val) -> Val {
    let insts = xa_x64_compact_tc_stores(insts0);
    let pos = head(sst);
    let gtbl = nth(1, sst);
    let acc = nth(2, sst);
    let p1 = xa_stream_pass1_align_fn(insts, pos, 0, None, 0);
    if p1.is_none() {
        let out = xa_stream_add_fn_ir(insts, 0, sst);
        cons(out, xa_par_collect_str_defs(insts, nth(1, out), sdefs))
    } else {
        let nlbls = nth(3, p1);
        if (nlbls == 0) {
            cons(vec![head(p1), gtbl, xa_stream_fn_pass2_loop(insts, pos, gtbl, None, None, acc)], sdefs)
        } else {
            let evts = reverse(nth(2, p1));
            let usemap = (nlbls > 8);
            let ltbl = (if al_truthy(&(usemap)) { HashMap::new() } else { None });
            let lay = if al_truthy(&(nth(4, p1))) {
                {
                    let tbla = if al_truthy(&(usemap)) {
                        xa_build_tbla_map(evts, HashMap::new())
                    } else {
                        xa_build_tbla_alist(evts, None)
                    };
                    let rel = xa_relax_fn_events(evts, pos, 0, tbla, usemap, gtbl, ltbl, None);
                    cons(al_wrap((head(rel) + nth(1, p1))), tail(rel))
                }
            } else {
                {
                    let tp = xa_apply_evts_nobr(evts, 0, usemap, gtbl, ltbl);
                    vec![head(p1), head(tp), tail(tp), None]
                }
            };
            let g1 = nth(1, lay);
            let a1 = xa_stream_fn_pass2_loop(insts, pos, g1, nth(2, lay), nth(3, lay), acc);
            cons(vec![head(lay), g1, a1], xa_par_add_event_defs(evts, g1, sdefs))
        }
    }
}

/// Export only named labels, in reverse definition order matching the worker's original IR walk.
pub fn xa_par_add_event_defs(evts: Val, tbl: Val, acc: Val) -> Val {
    if evts.is_none() {
        acc
    } else {
        let ev = head(evts);
        if (pairp(ev) && ((head(ev) & 63) == 0)) {
            let lbl = tail(tail(ev));
            if stringp(lbl) {
                xa_par_add_event_defs(tail(evts), tbl, cons(cons(lbl, tbl.get(lbl)), acc))
            } else {
                xa_par_add_event_defs(tail(evts), tbl, acc)
            }
        } else {
            xa_par_add_event_defs(tail(evts), tbl, acc)
        }
    }
}

/// Pack a chunk's mixed byte-word/relocation accumulator into a compact `i64-vec` plus an indexed relocation list for fast worker transfer.
pub fn xa_par_pack_cacc(cacc: Val, rev_idx: Val, pk_fwd: Val, rels_fwd: Val) -> Val {
    if cacc.is_none() {
        vec![rev_idx, pk_fwd.clone(), rels_fwd]
    } else {
        let el = head(cacc);
        if pairp(el) {
            xa_par_pack_cacc(tail(cacc), al_wrap((rev_idx + 1)), cons(0, pk_fwd), cons(cons(rev_idx, el), rels_fwd))
        } else {
            xa_par_pack_cacc(tail(cacc), al_wrap((rev_idx + 1)), cons(el, pk_fwd), rels_fwd)
        }
    }
}

/// Prepend `n` single-byte `nop` (0x90) instructions to 16-byte-align a parallel code chunk.
pub fn xa_push_nops(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_push_nops(al_wrap((n - 1)), cons(xa_pk1(144), acc))
    }
}

/// Relocate a worker chunk's label definitions by adding `chunk-vbase` into the global assembler label table.
pub fn xa_par_shift_defs(sdefs: Val, chunk_vbase: Val, gtbl: Val) -> Val {
    if sdefs.is_none() {
        gtbl
    } else {
        let d = head(sdefs);
        xa_par_shift_defs(tail(sdefs), chunk_vbase, xa_lbl_put(head(d), al_wrap((chunk_vbase + tail(d))), gtbl))
    }
}

/// Unpack a worker's packed `i64-vec` and shift its relocations by `chunk-vbase` back into the master code accumulator.
pub fn xa_par_unpack_pvec(pvec: Val, idx: Val, plen: Val, last: Val, rels: Val, chunk_vbase: Val, acc: Val) -> Val {
    if (idx >= plen) {
        acc
    } else if ((!rels.is_none()) && (idx == al_wrap((last - head(head(rels)))))) {
        let el = tail(head(rels));
        let ref_ = cons(head(el), al_wrap((chunk_vbase + tail(el))));
        xa_par_unpack_pvec(pvec, al_wrap((idx + 1)), plen, last, tail(rels), chunk_vbase, cons(ref_, acc))
    } else {
        xa_par_unpack_pvec(pvec, al_wrap((idx + 1)), plen, last, rels, chunk_vbase, cons(al_vec_ref(pvec, idx), acc))
    }
}

/// Merge a worker's newly interned symbol/string/bignum entries into the master module intern table.
pub fn xa_par_merge_intern_map(ord: Val, tbl: Val) -> Val {
    if ord.is_none() {
        tbl
    } else {
        let it = head(ord);
        if (xa_sb_get(tail(it), tbl)).is_none() {
            xa_par_merge_intern_map(tail(ord), xa_sb_put(tail(it), head(it), tbl))
        } else {
            xa_par_merge_intern_map(tail(ord), tbl)
        }
    }
}

/// Push all elements of a vector onto the pre-interning traversal stack.
pub fn xa_par_push_vec(v: Val, idx: Val, acc: Val) -> Val {
    if (idx < 0) {
        acc
    } else {
        xa_par_push_vec(v, (idx - 1), cons(al_at(v, idx), acc))
    }
}

/// Pre-intern a `case` datum (string, bignum, or non-keyword symbol) into the master module before forking parallel workers.
pub fn xa_par_preintern_case_key(k: Val, mod_: Val) -> Val {
    if k.is_none() {
        mod_
    } else if stringp(k) {
        tail(xa_cmod_intern_str(k, mod_))
    } else if numberp(k) {
        if al_truthy(&(xa_fixnum_fits(k))) {
            mod_
        } else {
            tail(xa_cmod_intern_big(k.to_string(), mod_))
        }
    } else if symbolp(k) {
        let low = string_downcase(k.to_string());
        if (al_eq(k, true) || (low == "else") || (low == "otherwise") || (low == "default")) {
            mod_
        } else {
            tail(xa_cmod_intern_sym(low, mod_))
        }
    } else {
        mod_
    }
}

/// Pre-intern a list of `case` datums before parallel compilation.
pub fn xa_par_preintern_case_keys(ks: Val, mod_: Val) -> Val {
    if pairp(ks).is_none() {
        mod_
    } else {
        xa_par_preintern_case_keys(tail(ks), xa_par_preintern_case_key(head(ks), mod_))
    }
}

/// Pre-intern all datum keys of `case` clauses and push their clause bodies onto the pre-intern traversal stack.
pub fn xa_par_preintern_case_cls(cls: Val, mod_: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        cons(mod_, stk)
    } else {
        let cl = head(cls);
        if pairp(cl) {
            let kh = head(cl);
            let m1 = if pairp(kh) {
                xa_par_preintern_case_keys(kh, mod_)
            } else {
                xa_par_preintern_case_key(kh, mod_)
            };
            xa_par_preintern_case_cls(tail(cls), m1, cons(tail(cl), stk))
        } else {
            xa_par_preintern_case_cls(tail(cls), mod_, stk)
        }
    }
}

/// Classify a pair head for pre-interning: 1 for `quote`, 2 for `case`, else 0 (symbols are interned lowercased,
/// so comparing the head symbol with `eq` matches the downcased-name test without building strings).
pub fn xa_par_preintern_head(hd: Val) -> Val {
    if al_eq(hd, sym("quote")) {
        1
    } else if al_eq(hd, sym("case")) {
        2
    } else {
        0
    }
}

/// Pre-intern one node; descend into its left child without consing it onto the traversal stack.
pub fn xa_par_preintern_node(cur: Val, rem: Val, mod_: Val) -> Val {
    if stringp(cur) {
        xa_par_preintern_loop(rem, tail(xa_cmod_intern_str(cur, mod_)))
    } else if numberp(cur) {
        if al_truthy(&(xa_fixnum_fits(cur))) {
            xa_par_preintern_loop(rem, mod_)
        } else {
            xa_par_preintern_loop(rem, tail(xa_cmod_intern_big(cur.to_string(), mod_)))
        }
    } else if pairp(cur) {
        let hd = head(cur);
        let tl = tail(cur);
        let name = xa_par_preintern_head(hd);
        if (name == 1) {
            xa_par_preintern_loop(rem, if pairp(tl) {
                {
                    let qv = head(tl);
                    if stringp(qv) {
                        tail(xa_cmod_intern_str(qv, mod_))
                    } else if numberp(qv) {
                        if al_truthy(&(xa_fixnum_fits(qv))) {
                            mod_
                        } else {
                            tail(xa_cmod_intern_big(qv.to_string(), mod_))
                        }
                    } else if (symbolp(qv) && (!qv.is_none()) && (!(al_eq(qv, true)))) {
                        tail(xa_cmod_intern_sym(qv.to_string(), mod_))
                    } else {
                        mod_
                    }
                }
            } else {
                mod_
            })
        } else if ((name == 2) && pairp(tl)) {
            let pr = xa_par_preintern_case_cls(tail(tl), mod_, cons(head(tl), rem));
            xa_par_preintern_loop(tail(pr), head(pr))
        } else {
            xa_par_preintern_node(hd, cons(tl, rem), mod_)
        }
    } else if vecp(cur) {
        xa_par_preintern_loop(xa_par_push_vec(cur, (cur.len() - 1), rem), mod_)
    } else {
        xa_par_preintern_loop(rem, mod_)
    }
}

/// Visit literals in source order so parallel workers share the same pre-assigned IDs.
pub fn xa_par_preintern_loop(stk: Val, mod_: Val) -> Val {
    if stk.is_none() {
        mod_
    } else {
        xa_par_preintern_node(head(stk), tail(stk), mod_)
    }
}

/// Pre-intern literals across all module functions (including `--trace` wrappers) prior to 4-way parallel codegen.
pub fn xa_par_preintern_defuns(names: Val, mod_: Val) -> Val {
    if names.is_none() {
        mod_
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let tr = xa_maybe_trace_fn(fname, nth(2, frec), nth(3, frec), mod_);
        xa_par_preintern_defuns(tail(names), xa_par_preintern_loop(vec![tail(tr)], mod_))
    }
}

/// Merge parallel worker chunk outputs in `[idx, end-idx)` (relocated code/vecs, labels, cold IR, interned literals, data) into the master module.
pub fn xa_par_merge_chunks_range(res_vec: Val, idx: Val, end_idx: Val, mod1b: Val, vbase: Val, pos: Val, gtbl: Val, acc: Val, cold: Val, syms: Val, symord: Val, strs: Val, strord: Val, bigs: Val, bigord: Val, quos: Val, data: Val, keep_vec_p: Val) -> Val {
    if (idx >= end_idx) {
        let mod2 = xa_cmod_upd(
            mod1b,
            _code,
            None,
            _cold,
            cold,
            _id,
            (xa_cmod_xcmid(mod1b) + ((end_idx + 1) * 10000000)),
            _lams,
            None,
            _syms,
            syms,
            _symord,
            symord,
            _strs,
            strs,
            _strord,
            strord,
            _bigs,
            bigs,
            _bigord,
            bigord,
            _quos,
            quos,
            _data,
            data
        );
        cons(mod2, vec![pos, gtbl, acc])
    } else {
        let cres = al_at(res_vec, idx);
        let cpos = nth(0, cres);
        let plen = nth(1, cres);
        let pvec = nth(2, cres);
        let rels = nth(3, cres);
        let sdefs = nth(4, cres);
        let cvbase = al_wrap((vbase + pos));
        let gtbl1 = xa_par_shift_defs(sdefs, cvbase, gtbl);
        let acc1 = if al_truthy(&(keep_vec_p)) {
            (if (plen == 0) { acc } else { cons(vec![pvec, plen, rels, cvbase], acc) })
        } else {
            xa_par_unpack_pvec(pvec, 0, plen, al_wrap((plen - 1)), rels, cvbase, acc)
        };
        let cold1 = xa_append_fast(nth(5, cres), cold);
        let csyms = nth(6, cres);
        let cstrs = nth(7, cres);
        let cbigs = nth(8, cres);
        let syms1 = xa_par_merge_intern_map(csyms, syms);
        let symord1 = xa_append_fast(csyms, symord);
        let strs1 = xa_par_merge_intern_map(cstrs, strs);
        let strord1 = xa_append_fast(cstrs, strord);
        let bigs1 = xa_par_merge_intern_map(cbigs, bigs);
        let bigord1 = xa_append_fast(cbigs, bigord);
        let quos1 = xa_append_fast(nth(9, cres), quos);
        let data1 = xa_append_fast(nth(10, cres), data);
        xa_par_merge_chunks_range(res_vec, al_wrap((idx + 1)), end_idx, mod1b, vbase, al_wrap((pos + cpos)), gtbl1, acc1, cold1, syms1, symord1, strs1, strord1, bigs1, bigord1, quos1, data1, keep_vec_p)
    }
}

/// Merge all parallel worker chunk outputs in `res-vec` into the master module.
pub fn xa_par_merge_chunks_opts(res_vec: Val, idx: Val, mod1b: Val, vbase: Val, pos: Val, gtbl: Val, acc: Val, cold: Val, syms: Val, symord: Val, strs: Val, strord: Val, bigs: Val, bigord: Val, quos: Val, data: Val, keep_vec_p: Val) -> Val {
    xa_par_merge_chunks_range(res_vec, idx, res_vec.len(), mod1b, vbase, pos, gtbl, acc, cold, syms, symord, strs, strord, bigs, bigord, quos, data, keep_vec_p)
}

/// Whether `xa-o2-precheck-types-with` checks anything (it returns non-nil exactly then).
pub fn xa_o2_precheck_applies_p(mod_: Val) -> Val {
    (!(al_truthy(&(xa_cmod_no_typecheck_p(mod_))) ||
        al_truthy(&(xa_typ_table_empty_p(xa_cmod_typtbl(mod_))))))
}

/// Run a deferred frontend type check: `(o2pre mod mres)` (the `-O2` declared-type precheck) or `(gtyp names funs tops
/// ft2 st0 msets wlim)` (the generic checker over the pre-strip bodies). Both only validate, raising on a type error, so
/// this returns `t`.
pub fn xa_air_run_deferred_chk(chk: Val) -> Val {
    if chk.is_none() {
        true
    } else if al_eq(head(chk), sym("o2pre")) {
        let _m = xa_o2_precheck_types_with(nth(1, chk), nth(2, chk));
        true
    } else {
        let _g = xa_gtyp_check_mod_lim(
            nth(1, chk),
            nth(2, chk),
            nth(3, chk),
            nth(4, chk),
            nth(5, chk),
            nth(6, chk),
            nth(7, chk)
        );
        true
    }
}

/// Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away,
/// reusing precomputed `mres-tbl` entries during fixparam inference.
pub fn xa_o2_precheck_types_with(mod_: Val, mres_tbl: Val) -> Val {
    if (al_truthy(&(xa_cmod_no_typecheck_p(mod_))) ||
        al_truthy(&(xa_typ_table_empty_p(xa_cmod_typtbl(mod_))))) {
        None
    } else {
        xa_infer_types_mod_opts(xa_infer_fixparams_with(mod_, mres_tbl), true, None)
    }
}

/// Dispatch AArch64 W^X JIT compilation to the AIR AArch64 backend.
// !caps: (!jit !io !try)
pub fn xa_compile_air_a64_to_jit(forms: Val, symalist: Val, jitvbase: Val) -> Val {
    xa_be_a64_compile_jit(forms, symalist, jitvbase)
}

/// Dispatch sandboxed AArch64 W^X JIT compilation to the AIR AArch64 backend.
// !caps: !io
pub fn xa_compile_air_a64_to_jit_sandbox(forms0: Val, symalist: Val, jitvbase: Val, caps: Val) -> Val {
    xa_be_a64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)
}

/// Dispatch x86-64 W^X JIT compilation to the AIR x86-64 backend.
// !caps: (!jit !io !try)
pub fn xa_compile_air_x64_to_jit(forms: Val, symalist: Val, jitvbase: Val) -> Val {
    xa_be_x64_compile_jit(forms, symalist, jitvbase)
}

/// Dispatch sandboxed x86-64 W^X JIT compilation to the AIR x86-64 backend.
// !caps: !io
pub fn xa_compile_air_x64_to_jit_sandbox(forms0: Val, symalist: Val, jitvbase: Val, caps: Val) -> Val {
    xa_be_x64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)
}

/// Find the JIT host's runtime architecture marker in its `rt_jit_symtab` alist: `air-a64` (AArch64 takes precedence
/// if both markers are present), `air-x64`, or nil when the table carries neither marker. `xa-jit-sym-skip` with the
/// marker lengths 13 and 17 (mask 139264) jumps between the only entries a marker name could match.
pub fn xa_jit_host_kind(symalist: Val, air_x64_p: Val) -> Val {
    let c = xa_jit_sym_skip(symalist, 139264);
    if c.is_none() {
        if al_truthy(&(air_x64_p)) {
            sym("air-x64")
        } else {
            None
        }
    } else if (head(head(c)) == "__xa_arch_a64") {
        sym("air-a64")
    } else if (head(head(c)) == "__xa_arch_x64_air") {
        xa_jit_host_kind(tail(c), true)
    } else {
        xa_jit_host_kind(tail(c), air_x64_p)
    }
}

/// Embedded-stdlib functions a demand-compiled `--jit-aln` unit keeps as roots: every hook the whole-program JIT
/// shake keeps (`xa-shake-mod`), the variadic `apply` proper-list guard, and the AIR builds' hook-mask roots
/// (`xa-air-std-roots`), since lowering may call them by label; a root the program does not define is ignored.
pub fn xa_jit_aln_std_roots(mod_: Val, uforms: Val) -> Val {
    let aot = xa_air_std_roots(None, xa_air_needed_hook_mask(uforms, None, None), xa_cmod_trace_fn(mod_));
    cons(
        "xa-std-proper-list-p",
        cons(
            "xa-std-parse-lisp",
            cons(
                "xa-std-format-sexp",
                cons("xa-std-format-program", cons("xa-std-sort-keys", cons("xa-std-f64-parse", aot)))
            )
        )
    )
}

/// Restrict a fully checked JIT module to the functions reachable from `entry`, the top-level forms and the stdlib
/// roots (BFS over the call graph, as AIR builds shake); lowering and codegen then see only the kept functions.
pub fn xa_jit_aln_demand_shake(mod_: Val, uforms: Val, entry: Val) -> Val {
    let r0 = xa_shake_seed_names(xa_jit_aln_std_roots(mod_, uforms), xa_cmod_xcmfuns(mod_), None, None);
    xa_shake_mod_finish(mod_, vec![entry], r0)
}

/// True when the module declares an `extern-c` or `export-c` binding. The x86-64 JIT host links no FFI runtime, so such
/// a unit keeps the whole-program compile and fails exactly as it does, unreachable FFI calls included.
pub fn xa_jit_aln_ffi_p(mod_: Val) -> Val {
    let ffi = xa_cmod_ffi(mod_);
    (pairp(ffi) && ((!head(ffi).is_none()) || (!tail(ffi).is_none())))
}

/// Scan instructions `i..n-1` of one AIR block: nil on a `call.ext`/`call.ext.raw` (an FFI call the JIT cannot link),
/// else `need` extended with the name of every `call.rt` runtime target.
pub fn xa_jit_aln_scan_insts(insts: Val, i: Val, n: Val, need: Val) -> Val {
    if (i >= n) {
        need
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins);
        if ((op == "call.ext") || (op == "call.ext.raw")) {
            None
        } else if (op == "call.rt") {
            let a0 = head(xa_air_inst_args(ins));
            let nm = (if (pairp(a0) && al_eq(head(a0), sym("imm-sym"))) { nth(1, a0) } else { None });
            xa_jit_aln_scan_insts(insts, al_wrap((i + 1)), n, (if (stringp(nm) && (!need.contains_key(nm))) { map_put(need, nm, true) } else { need }))
        } else {
            xa_jit_aln_scan_insts(insts, al_wrap((i + 1)), n, need)
        }
    }
}

/// Scan blocks `i..n-1` of one AIR function with `xa-jit-aln-scan-insts` (nil stays nil).
pub fn xa_jit_aln_scan_blks(blks: Val, i: Val, n: Val, need: Val) -> Val {
    if need.is_none() {
        None
    } else if (i >= n) {
        need
    } else {
        let insts = xa_air_blk_insts(xa_air_v_blk_at(blks, i));
        xa_jit_aln_scan_blks(blks, al_wrap((i + 1)), n, xa_jit_aln_scan_insts(insts, 0, xa_air_v_ninsts(insts), need))
    }
}

/// Scan every function of a lowered AIR module: the set of `call.rt` target names, or nil on an FFI call.
pub fn xa_jit_aln_scan_fns(fns: Val, need: Val) -> Val {
    if need.is_none() {
        None
    } else if fns.is_none() {
        need
    } else {
        let blks = xa_air_fn_blocks(head(fns));
        xa_jit_aln_scan_fns(tail(fns), xa_jit_aln_scan_blks(blks, 0, xa_air_v_nblks(blks), need))
    }
}

/// `vec` or `map` when quoted datum `qv` is a cons headed by the `__xa_vec_lit` / `__xa_map_lit` literal tag that
/// `xa-init-build-qval` decodes, else nil.
pub fn xa_jit_aln_qtag(qv: Val) -> Val {
    if (pairp(qv) && symbolp(head(qv))) {
        let s = head(qv).to_string();
        if (s == "__xa_vec_lit") {
            sym("vec")
        } else if (s == "__xa_map_lit") {
            sym("map")
        } else {
            None
        }
    } else {
        None
    }
}

/// Push the elements of a quoted list spine and its tail onto `stk`, stopping like `xa-qpair-split` at a cell headed
/// by a literal tag (the init builder decodes that tail as a vector or map literal).
pub fn xa_jit_aln_qspine(xs: Val, stk: Val) -> Val {
    if (!pairp(xs)) {
        cons(xs, stk)
    } else if (!xa_jit_aln_qtag(xs).is_none()) {
        cons(xs, stk)
    } else {
        xa_jit_aln_qspine(tail(xs), cons(head(xs), stk))
    }
}

/// Push the entries of a quoted map literal's pair list onto `stk`, or `bad` unless it is a proper list whose every
/// entry builds a cons (`rt_b_map_from_pairs` raises "Expected pair" at JIT init on anything else; conservative).
pub fn xa_jit_aln_qmap_entries(pairs: Val, stk: Val) -> Val {
    if pairs.is_none() {
        stk
    } else if (!pairp(pairs)) {
        sym("bad")
    } else if ((!pairp(head(pairs))) || (!xa_jit_aln_qtag(head(pairs)).is_none())) {
        sym("bad")
    } else {
        xa_jit_aln_qmap_entries(tail(pairs), cons(head(pairs), stk))
    }
}

/// True when every quoted datum on `stk` (normalized as `xa-cmod-add-quote` receives it) builds at JIT init without
/// error: the atoms `xa-init-build-qval` accepts, proper `__xa_vec_lit` element lists, list spines and map literals
/// whose entries are conses. Anything else is reported unsafe.
pub fn xa_jit_aln_qv_ok_p(stk: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let qv = head(stk);
        let rest = tail(stk);
        if (qv.is_none() || numberp(qv) || stringp(qv) || symbolp(qv) || f64p(qv)) {
            xa_jit_aln_qv_ok_p(rest)
        } else if (!pairp(qv)) {
            None
        } else {
            let __xar_case_k = xa_jit_aln_qtag(qv);
            if __xar_case_k == sym("vec") {
                if (xa_chk_plen(tail(qv), 0) < 0) {
                    None
                } else {
                    xa_jit_aln_qv_ok_p(xa_append_fast(tail(qv), rest))
                }
            } else if __xar_case_k == sym("map") {
                let s2 = xa_jit_aln_qmap_entries(tail(qv), rest);
                if al_eq(s2, sym("bad")) {
                    None
                } else {
                    xa_jit_aln_qv_ok_p(s2)
                }
            } else {
                xa_jit_aln_qv_ok_p(xa_jit_aln_qspine(qv, rest))
            }
        }
    }
}

/// True when elements `i..n-1` of a typed-vector data payload are all fixnums.
pub fn xa_jit_aln_tvec_loop(v: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        true
    } else if al_truthy(&({
        let x = al_vec_ref(v, i);
        (if numberp(x) { xa_fixnum_fits(x) } else { None })
    })) {
        xa_jit_aln_tvec_loop(v, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// True when every data item of a lowered module (`(label kind payload)`) is one the x86-64 backend emits and the JIT
/// init builds without error: quoted pair/vector/map literals pass `xa-jit-aln-qv-ok-p`, typed-vector payloads are nil
/// or vectors of fixnums, and other kinds never fail.
pub fn xa_jit_aln_data_ok_p(items: Val) -> Val {
    if items.is_none() {
        true
    } else {
        let it = head(items);
        let kind = nth(1, it);
        let payload = nth(2, it);
        let ok = (if ((kind == "pair") || (kind == "vec") || (kind == "map")) { xa_jit_aln_qv_ok_p(vec![xa_be_x64_norm_qval(payload)]) } else { (if ((kind == "u8-vec") || (kind == "i32-vec") || (kind == "i64-vec")) { if payload.is_none() {
            true
        } else {
            (if vecp(payload) { xa_jit_aln_tvec_loop(payload, 0, payload.len()) } else { None })
        } } else { true }) });
        if al_truthy(&(ok)) {
            xa_jit_aln_data_ok_p(tail(items))
        } else {
            None
        }
    }
}

/// True when the whole module, lowered for diagnostics, holds something whose codegen, linking or init could fail:
/// an FFI call, a `call.rt` target missing from the host JIT symbol table, or quoted/typed-vector data the init could
/// reject. Such a unit keeps the whole-program compile, so unreachable code fails exactly as it does there.
pub fn xa_jit_aln_whole_p(hmod: Val, symalist: Val) -> Val {
    let need = xa_jit_aln_scan_fns(xa_air_mod_funcs(hmod), HashMap::new());
    if need.is_none() {
        true
    } else if (!al_truthy(&(xa_jit_aln_data_ok_p(xa_air_mod_data(hmod))))) {
        true
    } else if (need.len() == 0) {
        None
    } else {
        (!((xa_jit_ext_table(symalist, need)).len() == need.len()))
    }
}

/// Demand-driven x86-64 compile of the top-level `--jit-aln <file> --call <entry>` unit: every front-end, lowering,
/// codegen, link and init diagnostic of the whole program fires as in the whole-program compile (`xa-jit-aln-canon`).
/// After user macro expansion the overlapped pipeline (`xa-jit-aln-overlap`) runs; if it raises anything, the
/// backend's whole-program JIT front end and the canonical demand compile run instead, outside the trap, so every
/// error (and which error wins) is exactly the canonical one. User macros are pure (sandboxed expanders), so the
/// fallback may expand them again.
// !caps: (!jit !io !try)
pub fn xa_jit_aln_compile_x64(forms: Val, symalist: Val, jitvbase: Val, entry: Val) -> Val {
    let upm = xa_expand_user_macros_pm(forms, None, None);
    let uforms = head(upm);
    let pm = tail(upm);
    let embed = al_or(xa_forms_use_std_p(vec![uforms]), || xa_air_rest_apply_plp_p(uforms));
    let r = xa_try(
        (|| {
            xa_jit_aln_overlap(uforms, embed, symalist, jitvbase, entry, pm)
        })
    );
    if (al_at(r, 0) == sym("ok")) {
        al_at(r, 1)
    } else {
        let fr = xa_be_x64_jit_frontend(forms);
        xa_jit_aln_canon(head(fr), tail(fr), symalist, jitvbase, entry)
    }
}

/// Function count from which `xa-jit-x64-from-cmod` fans its optimizer and codegen out over the worker pool
/// (`xa-air-opt-hl-fns`, `xa-be-x64-jit-compile-irs`). A parallel map nested in a pool task runs inline, so a module
/// this large compiles on the calling thread after the overlapped checks rather than inside one of their tasks (the
/// checks themselves, and the diagnostics lowering, are single-threaded).
pub fn xa_jit_aln_par_min() -> Val {
    24
}

/// W^X JIT entry the runtime looks up by name: compile user forms into a relocatable code/data payload at `jitvbase`
/// with the AIR backend matching the host runtime's architecture marker; raises when the host carries no marker.
// !caps: (!jit !io !try)
pub fn xa_jit_compile(forms: Val, symalist: Val, jitvbase: Val) -> Val {
    let __xar_case_k = xa_jit_host_kind(symalist, None);
    if __xar_case_k == sym("air-a64") {
        xa_be_a64_compile_jit(forms, symalist, jitvbase)
    } else if __xar_case_k == sym("air-x64") {
        xa_jit_x64_compile(forms, symalist, jitvbase)
    } else {
        panic!("{}", "xa-jit-compile: the JIT host runtime carries no architecture marker");
    }
}

/// W^X JIT entry `rt_w2s_jit_cli_exec` alone calls (out of band, by export name) for the top-level
/// `--jit-aln <file> --call <entry>` unit; nested `xa-jit-call` compiles and source forms cannot reach it. The x86-64
/// backend compiles only what `entry` and the top-level forms reach (`xa-jit-aln-compile-x64`); AArch64 compiles the
/// whole program.
// !caps: (!jit !io !try)
pub fn xa_jit_compile_demand(forms: Val, symalist: Val, jitvbase: Val, entry: Val) -> Val {
    let __xar_case_k = xa_jit_host_kind(symalist, None);
    if __xar_case_k == sym("air-a64") {
        xa_be_a64_compile_jit(forms, symalist, jitvbase)
    } else if __xar_case_k == sym("air-x64") {
        if (stringp(entry) && (entry.len() > 0)) {
            xa_jit_aln_compile_x64(forms, symalist, jitvbase, entry)
        } else {
            xa_jit_x64_compile(forms, symalist, jitvbase)
        }
    } else {
        panic!("{}", "xa-jit-compile: the JIT host runtime carries no architecture marker");
    }
}

/// Sandbox source shape/cost guard. Compilation runs before fuel applies and the compiler recurses over the
/// source shape, so hostile sources could (a) overflow the native stack of the host/daemon (nested ~10^5
/// deep, one list ~10^5 wide, or a few hundred wide levels whose pending cdr frames add up) or (b) burn
/// minutes of compile CPU in super-linear paths: n-ary + - * (quadratic desugaring, ~0.6 s at 1024 args),
/// nested lambdas (closure conversion ~cubic in the nesting depth, ~20 s at depth 250) and lambdas that
/// capture many variables (~0.14 ms per captured reference per enclosing lambda, ~10 s at 2000 x 24).
/// Iterative walk (explicit stack of (form depth lambda-ctx)); every list element sits one level below its
/// list (quoted data counts too). Limits: nesting depth 256, 2048 elements per list, 10000 list elements in
/// total, lambda nesting depth 24, sum over (+ - *) forms of (argument count)^2 <= 131072 (one 362-argument
/// form), and a lambda-capture budget of 1500 (every symbol element inside a lambda, call heads included --
/// captured variables can be called, `(v0) (v1) ...` --, counts once per enclosing lambda: an upper bound on
/// the captured references). Worst-case compile time at the limits is
/// ~0.5 s (many distinct quoted symbols dominate). The loop returns t or the error text.
pub fn xa_sbx_push_kids(x: Val, d: Val, ld: Val, inq: Val, wlim: Val, n: Val, syms: Val, stk: Val) -> Val {
    if pairp(x) {
        if (n >= wlim) {
            "wide"
        } else {
            let stk1 = (if pairp(head(x)) { cons(vec![head(x), d, ld, inq], stk) } else { stk });
            let syms1 = (if symbolp(head(x)) { (syms + 1) } else { syms });
            xa_sbx_push_kids(tail(x), d, ld, inq, wlim, (n + 1), syms1, stk1)
        }
    } else {
        vec![stk, n, syms]
    }
}

/// Check whether a list form's head is a symbol matching `nm` for sandbox source shape/cost guards.
pub fn xa_sbx_head_is(form: Val, nm: Val) -> Val {
    if pairp(form) {
        let hd = head(form);
        if symbolp(hd) {
            (hd.to_string() == nm)
        } else {
            None
        }
    } else {
        None
    }
}

/// Check whether a form is an n-ary `+`, `-`, or `*` expression subject to the quadratic argument budget.
pub fn xa_sbx_arith_head_p(form: Val) -> Val {
    if al_truthy(&(xa_sbx_head_is(form, "+"))) {
        true
    } else if al_truthy(&(xa_sbx_head_is(form, "-"))) {
        true
    } else {
        xa_sbx_head_is(form, "*")
    }
}

/// Return the canonical error message for sandbox sources exceeding nesting depth or list-element size limits.
pub fn xa_sbx_msg_shape() -> Val {
    "Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)"
}

/// Return the canonical error message for sandbox sources exceeding arithmetic, lambda-depth, or capture-budget limits.
pub fn xa_sbx_msg_cost() -> Val {
    "Sandbox source too expensive to compile (n-ary + - * argument budget, lambda nesting > 24 or lambda capture budget exceeded)"
}

/// Update total element count, quadratic arithmetic weight, and lambda-capture budget after expanding one list node.
pub fn xa_sbx_step(r: Val, form: Val, ld: Val, tot: Val, wtot: Val, lw: Val, maxd: Val) -> Val {
    let tot2 = (tot + nth(1, r));
    if (tot2 > 10000) {
        xa_sbx_msg_shape()
    } else {
        let argc = (nth(1, r) - 1);
        let w2 = (if al_truthy(&(xa_sbx_arith_head_p(form))) { (wtot + (argc * argc)) } else { wtot });
        let lw2 = (lw + (ld * nth(2, r)));
        if (w2 > 131072) {
            xa_sbx_msg_cost()
        } else if (lw2 > 1500) {
            xa_sbx_msg_cost()
        } else {
            xa_sbx_depth_loop(head(r), maxd, tot2, w2, lw2)
        }
    }
}

/// Iterative worklist checker enforcing nesting depth, list width, total size, lambda depth, and compile-cost budgets on sandbox input.
pub fn xa_sbx_depth_loop(stk: Val, maxd: Val, tot: Val, wtot: Val, lw: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let top = head(stk);
        let form = head(top);
        let d = nth(1, top);
        let ld = (nth(2, top) + (if al_truthy(&(xa_sbx_head_is(form, "lambda"))) { 1 } else { 0 }));
        let inq = al_or(nth(3, top), || xa_sbx_head_is(form, "quote"));
        if (d > maxd) {
            xa_sbx_msg_shape()
        } else if (ld > 24) {
            xa_sbx_msg_cost()
        } else {
            let r = xa_sbx_push_kids(form, (d + 1), ld, inq, (if al_truthy(&(inq)) { 4096 } else { 2048 }), 0, 0, tail(stk));
            if stringp(r) {
                xa_sbx_msg_shape()
            } else {
                xa_sbx_step(r, form, ld, tot, wtot, lw, maxd)
            }
        }
    }
}

/// Validate sandbox source shape and compile-cost limits before running macro expansion or codegen.
pub fn xa_sbx_check_depth(forms: Val) -> Val {
    let r = xa_sbx_depth_loop(vec![vec![forms, 0, 0, None]], 256, 0, 0, 0);
    if stringp(r) {
        panic!("{}", r);
    } else {
        true
    }
}

/// Sandbox JIT entry the runtime looks up by name: the hardened AIR sandbox compile (AST shape/cost limits, purity,
/// capability isolation, fuel checks, no defmacro) for the host runtime's architecture, routed like `xa-jit-compile`.
// !caps: !io
pub fn xa_jit_compile_sandbox(forms0: Val, symalist: Val, jitvbase: Val, caps: Val) -> Val {
    let __xar_case_k = xa_jit_host_kind(symalist, None);
    if __xar_case_k == sym("air-a64") {
        xa_be_a64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)
    } else if __xar_case_k == sym("air-x64") {
        xa_be_x64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)
    } else {
        panic!("{}", "xa-jit-compile-sandbox: the JIT host runtime carries no architecture marker");
    }
}

/// Encode a 5-byte relative `jmp`/`call` in an XAO `.text` stream, emitting a 32-bit relocation when `lbl` is external.
pub fn xa_xao_text_rel5(opc: Val, lbl: Val, pos: Val, rem: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    if (!(al_truthy(&(xa_sb_has_p(lbl, tbl))))) {
        xa_xao_text_loop(rem, (pos + 5), tbl, cons(xa_pk1_u32(opc, 0), chs), defs, cons(cons((pos + 1), lbl), rels))
    } else {
        xa_xao_text_loop(rem, (pos + 5), tbl, xa_enc_rel5_raw(opc, lbl, pos, tbl, chs), defs, rels)
    }
}

/// Encode a 6-byte conditional `jcc` in an XAO `.text` stream, deferring unresolved external labels to relocations.
pub fn xa_xao_text_jcc(cc: Val, lbl: Val, pos: Val, rem: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    if (!(al_truthy(&(xa_sb_has_p(lbl, tbl))))) {
        xa_xao_text_jcc_ext(cc, lbl, pos, rem, tbl, chs, defs, rels)
    } else {
        xa_xao_text_loop(rem, (pos + 6), tbl, xa_enc_jcc_raw(cc, lbl, pos, tbl, chs), defs, rels)
    }
}

/// Emit a placeholder 6-byte `jcc rel32` instruction with an external `TEXT_REL32` relocation entry.
pub fn xa_xao_text_jcc_ext(cc: Val, lbl: Val, pos: Val, rem: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    let ccnum = xa_cc_code(cc);
    let opc2 = (128 + ccnum);
    let pk = xa_pk2_u32(15, opc2, 0);
    xa_xao_text_loop(rem, (pos + 6), tbl, cons(pk, chs), defs, cons(cons((pos + 2), lbl), rels))
}

/// Encode a 7-byte RIP-relative `lea`/`mov` in an XAO `.text` stream, emitting a relocation when `lbl` is external.
pub fn xa_xao_text_ripop(opc: Val, r: Val, lbl: Val, pos: Val, rem: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    if (!(al_truthy(&(xa_sb_has_p(lbl, tbl))))) {
        xa_xao_text_ripop_ext(opc, r, lbl, pos, rem, tbl, chs, defs, rels)
    } else {
        xa_xao_text_loop(rem, (pos + 7), tbl, xa_enc_ripop_raw(opc, r, lbl, pos, tbl, chs), defs, rels)
    }
}

/// Emit a placeholder 7-byte RIP-relative instruction with an external `TEXT_REL32` relocation entry.
pub fn xa_xao_text_ripop_ext(opc: Val, r: Val, lbl: Val, pos: Val, rem: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    let rex = xa_rex(1, xa_reg_hi(r), 0, 0);
    let mrm = xa_modrm(0, xa_reg_lo(r), 5);
    let pk = xa_pk3_u32(rex, opc, mrm, 0);
    xa_xao_text_loop(rem, (pos + 7), tbl, cons(pk, chs), defs, cons(cons((pos + 3), lbl), rels))
}

/// Encode an 8/9-byte RIP-relative `movdqu` (op 180) in XAO `.text`, emitting a relocation when `lbl` is external.
pub fn xa_xao_text_movdqu_xrip(xmm: Val, lbl: Val, pos: Val, rem: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    let sz = (if (xa_reg_hi(xa_chk_reg16(xmm, "movdqu-xrip")) == 1) { 9 } else { 8 });
    if (!(al_truthy(&(xa_sb_has_p(lbl, tbl))))) {
        xa_xao_text_loop(rem, (pos + sz), tbl, xa_enc_movdqu_xrip_ext(xmm, chs), defs, cons(cons((pos + (sz - 4)), lbl), rels))
    } else {
        xa_xao_text_loop(rem, (pos + sz), tbl, xa_enc_movdqu_xrip_raw(xmm, lbl, pos, tbl, chs), defs, rels)
    }
}

/// Assemble relaxed code IR into an XAO `.text` chunk list, recording local symbol definitions and external 32-bit relocations.
pub fn xa_xao_text_loop(insts: Val, pos: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    if insts.is_none() {
        vec![pos, reverse(chs), reverse(defs), reverse(rels)]
    } else {
        let ins = head(insts);
        let rem = tail(insts);
        let op = head(ins);
        if (op == 0) {
            xa_xao_text_lbl(nth(1, ins), pos, rem, tbl, chs, defs, rels)
        } else if (op == 7) {
            xa_xao_text_rel5(233, nth(1, ins), pos, rem, tbl, chs, defs, rels)
        } else if (op == 9) {
            xa_xao_text_rel5(232, nth(1, ins), pos, rem, tbl, chs, defs, rels)
        } else if (op == 5) {
            xa_xao_text_jcc(nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
        } else if (op == 15) {
            xa_xao_text_ripop(141, nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
        } else if (op == 16) {
            xa_xao_text_ripop(139, nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
        } else if (op == 17) {
            xa_xao_text_ripop(137, nth(2, ins), nth(1, ins), pos, rem, tbl, chs, defs, rels)
        } else if (op == 180) {
            xa_xao_text_movdqu_xrip(nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
        } else {
            let sz = xa_inst_size(ins, pos);
            let nchs = xa_enc_inst_raw(ins, pos, tbl, chs);
            xa_xao_text_loop(rem, (pos + sz), tbl, nchs, defs, rels)
        }
    }
}

/// Record a string-named label's `.text` byte offset into the XAO symbol-definition list.
pub fn xa_xao_text_lbl(lbl: Val, pos: Val, rem: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    if stringp(lbl) {
        xa_xao_text_loop(rem, pos, tbl, chs, cons(cons(lbl, pos), defs), rels)
    } else {
        xa_xao_text_loop(rem, pos, tbl, chs, defs, rels)
    }
}

/// Relax code IR at offset 0 and encode it into XAO `.text` chunks, definitions, and relocations.
pub fn xa_xao_enc_text_chs(codeinsts: Val) -> Val {
    let rel = xa_relax_code_chunk(codeinsts, 0, 0, None);
    let tbl = nth(1, rel);
    let rcode = nth(2, rel);
    xa_xao_text_loop(rcode, 0, tbl, None, None, None)
}

/// Encode XAO `.text` IR into `(length hex-string defs rels)` for text-format `XAO1` objects.
pub fn xa_xao_enc_text(codeinsts: Val) -> Val {
    let r = xa_xao_enc_text_chs(codeinsts);
    vec![nth(0, r), xa_chunks_to_hex_loop(nth(1, r), None), nth(2, r), nth(3, r)]
}

/// Encode XAO `.text` IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects.
pub fn xa_xao_enc_text_bin(codeinsts: Val) -> Val {
    let r = xa_xao_enc_text_chs(codeinsts);
    vec![nth(0, r), xa_chunks_to_bytes(nth(1, r)), nth(2, r), nth(3, r)]
}

/// Assemble normalized data IR into XAO section chunks, recording label definitions and 64-bit pointer relocations.
pub fn xa_xao_data_loop(insts: Val, pos: Val, chs: Val, defs: Val, rels: Val) -> Val {
    if insts.is_none() {
        vec![pos, reverse(chs), reverse(defs), reverse(rels)]
    } else {
        let ins = head(insts);
        let rem = tail(insts);
        let op = head(ins);
        if (op == 0) {
            xa_xao_data_lbl(nth(1, ins), pos, rem, chs, defs, rels)
        } else if (op == 47) {
            xa_xao_data_loop(rem, (pos + 8), cons(-8, chs), defs, cons(cons(pos, nth(1, ins)), rels))
        } else {
            let sz = xa_inst_size(ins, pos);
            let nchs = xa_enc_inst_raw(ins, pos, None, chs);
            xa_xao_data_loop(rem, (pos + sz), nchs, defs, rels)
        }
    }
}

/// Record a string-named label's data-section byte offset into the XAO symbol-definition list.
pub fn xa_xao_data_lbl(lbl: Val, pos: Val, rem: Val, chs: Val, defs: Val, rels: Val) -> Val {
    if stringp(lbl) {
        xa_xao_data_loop(rem, pos, chs, cons(cons(lbl, pos), defs), rels)
    } else {
        xa_xao_data_loop(rem, pos, chs, defs, rels)
    }
}

/// Normalize data IR and encode it into XAO data chunks, definitions, and 64-bit relocations.
pub fn xa_xao_enc_data_chs(datainsts: Val) -> Val {
    let dnorm = xa_norm_insts(datainsts);
    xa_xao_data_loop(dnorm, 0, None, None, None)
}

/// Encode XAO data IR into `(length hex-string defs rels)` for text-format `XAO1` objects.
pub fn xa_xao_enc_data(datainsts: Val) -> Val {
    let r = xa_xao_enc_data_chs(datainsts);
    vec![nth(0, r), xa_chunks_to_hex_loop(nth(1, r), None), nth(2, r), nth(3, r)]
}

/// Encode XAO data IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects.
pub fn xa_xao_enc_data_bin(datainsts: Val) -> Val {
    let r = xa_xao_enc_data_chs(datainsts);
    vec![nth(0, r), xa_chunks_to_bytes(nth(1, r)), nth(2, r), nth(3, r)]
}

/// XAO1 names are whitespace-delimited tokens: escape backslash, space, tab, LF, CR as \\ \s \t \n \r and the empty name as \e
/// (tools/xa_xao_linker.aln xal-unesc-slice reverses it). Names without those characters are emitted unchanged.
pub fn xa_xao_esc_rep(c: Val) -> Val {
    if (c == 92) {
        "\\\\"
    } else if (c == 32) {
        "\\s"
    } else if (c == 9) {
        "\\t"
    } else if (c == 10) {
        "\\n"
    } else if (c == 13) {
        "\\r"
    } else {
        None
    }
}

/// Iteratively escape whitespace/backslash characters in an XAO1 symbol token.
pub fn xa_xao_esc_loop(s: Val, i: Val, n: Val, start: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_join_rev(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else {
        let r = xa_xao_esc_rep(al_at(s, i));
        if r.is_none() {
            xa_xao_esc_loop(s, (i + 1), n, start, acc)
        } else {
            xa_xao_esc_loop(s, (i + 1), n, (i + 1), cons(r, cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
        }
    }
}

/// Escape a symbol name for whitespace-delimited `XAO1` records (encoding empty strings as `\e`).
pub fn xa_xao_esc(s: Val) -> Val {
    if (s.len() == 0) {
        "\\e"
    } else {
        xa_xao_esc_loop(s, 0, s.len(), 0, None)
    }
}

/// Format `(sym . offset)` section definitions as `TEXT_DEF`/`GDATA_DEF`/`MDATA_DEF`/`CDATA_DEF` XAO1 lines.
pub fn xa_xao_fmt_defs(tag: Val, defs: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        let d = head(defs);
        let ln = xa_cat5(tag, " ", xa_xao_esc(head(d)), " ", concat(tail(d).to_string(), "\n"));
        xa_xao_fmt_defs(tag, tail(defs), cons(ln, acc))
    }
}

/// Format `(offset . sym)` relocations as `TEXT_REL32` or `CDATA_REL64` XAO1 lines.
pub fn xa_xao_fmt_rels(tag: Val, rels: Val, acc: Val) -> Val {
    if rels.is_none() {
        acc
    } else {
        let r = head(rels);
        let ln = xa_cat5(tag, " ", head(r).to_string(), " ", concat(xa_xao_esc(tail(r)), "\n"));
        xa_xao_fmt_rels(tag, tail(rels), cons(ln, acc))
    }
}

/// Format module exports as `EXPORT <name> <clbl> <elbl> <arity>` XAO1 lines.
pub fn xa_xao_fmt_exports(names: Val, mod_: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let arity = nth(1, frec);
        let clbl = xa_clo_lbl_of(fid, fname, mod_);
        let elbl = xa_obj_sym("xen_", fid, mod_);
        let p1 = xa_cat4("EXPORT ", xa_xao_esc(fname), " ", xa_xao_esc(clbl));
        let p2 = xa_cat5(" ", xa_xao_esc(elbl), " ", arity.to_string(), "\n");
        xa_xao_fmt_exports(tail(names), mod_, cons(concat(p1, p2), acc))
    }
}

/// Extract the byte offset of the synthetic `xbt_end` boundary label from `tdefs` and strip it from exported defs.
pub fn xa_xao_extract_user_text_end(defs: Val, lbl: Val, acc: Val) -> Val {
    if defs.is_none() {
        cons(None, reverse(acc))
    } else {
        let d = head(defs);
        if (head(d) == lbl) {
            cons(tail(d), xa_rev_prepend(acc, tail(defs)))
        } else {
            xa_xao_extract_user_text_end(tail(defs), lbl, cons(d, acc))
        }
    }
}

/// Format `BTBL <clbl> <elbl>` XAO1 lines for every module function (public and private `def-`).
pub fn xa_xao_fmt_btbl_funs(names: Val, mod_: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let clbl = xa_clo_lbl_of(fid, fname, mod_);
        let elbl = xa_obj_sym("xen_", fid, mod_);
        let ln = xa_cat5("BTBL ", xa_xao_esc(clbl), " ", xa_xao_esc(elbl), "\n");
        xa_xao_fmt_btbl_funs(tail(names), mod_, cons(ln, acc))
    }
}

/// Format `BTBL <clbl> <elbl>` XAO1 lines for lifted-lambda closure labels owned by module functions.
pub fn xa_xao_fmt_btbl_lams(items: Val, mod_: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let it = head(items);
        if (pairp(it) && (head(it) == 0) && pairp(tail(it)) && stringp(nth(1, it))) {
            let clbl = nth(1, it);
            let fid = xa_parse_lam_btbl_fid(clbl, xa_cmod_xcmobjpfx(mod_));
            if fid.is_none() {
                xa_xao_fmt_btbl_lams(tail(items), mod_, acc)
            } else {
                let elbl = xa_obj_sym("xen_", fid, mod_);
                let ln = xa_cat5("BTBL ", xa_xao_esc(clbl), " ", xa_xao_esc(elbl), "\n");
                xa_xao_fmt_btbl_lams(tail(items), mod_, cons(ln, acc))
            }
        } else {
            xa_xao_fmt_btbl_lams(tail(items), mod_, acc)
        }
    }
}

/// Conditionally format a `USER_TEXT_END <off>` XAO1 directive when a non-user tail boundary is recorded.
pub fn xa_xao_fmt_user_text_end(ute: Val, acc: Val) -> Val {
    if ute.is_none() {
        acc
    } else {
        cons(xa_cat3("USER_TEXT_END ", ute.to_string(), "\n"), acc)
    }
}

/// Pack a function's per-parameter uniqueness flags into a 60-bit fixnum bitmask for cross-module XAO metadata.
pub fn xa_xao_pu_mask(pu: Val, idx: Val, acc: Val) -> Val {
    if pu.is_none() {
        acc
    } else {
        let nacc = (if ((idx < 60) && (!head(pu).is_none())) { (acc | al_wrap((1 << (idx & 63)))) } else { acc });
        xa_xao_pu_mask(tail(pu), (idx + 1), nacc)
    }
}

/// Emit `UNIQ_EXPORT` XAO1 lines advertising exported functions that require unique (`!`) parameters.
pub fn xa_xao_fmt_uniq_exports(names: Val, utbl: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let uhit = if utbl.is_none() {
            None
        } else {
            {
                let h1 = xa_sb_get(fname, utbl);
                if h1.is_none() {
                    xa_sb_get(string_downcase(fname), utbl)
                } else {
                    h1
                }
            }
        };
        if (uhit.is_none() || tail(uhit).is_none()) {
            xa_xao_fmt_uniq_exports(tail(names), utbl, acc)
        } else {
            let umask = xa_xao_pu_mask(head(tail(uhit)), 0, 0);
            if (umask > 0) {
                let ln = xa_cat5("UNIQ_EXPORT ", xa_xao_esc(string_downcase(fname)), " ", umask.to_string(), "\n");
                xa_xao_fmt_uniq_exports(tail(names), utbl, cons(ln, acc))
            } else {
                xa_xao_fmt_uniq_exports(tail(names), utbl, acc)
            }
        }
    }
}

/// Insertion-sort helper placing a `(key . val)` pair in lexicographical key order.
pub fn xa_xao_ins_pair_loop<V>(p: (String, V), xs: XaCompStrAlist<V>, revpfx: XaCompStrAlist<V>) -> XaCompStrAlist<V> {
    if (xs.is_none() || (xa_str_cmp(head(p), head(head(xs))) <= 0)) {
        xa_rev_prepend(revpfx, cons(p, xs))
    } else {
        xa_xao_ins_pair_loop(p, tail(xs), cons(head(xs), revpfx))
    }
}

/// Sort `(key . val)` pairs deterministically by key name so XAO metadata output is reproducible.
pub fn xa_xao_sort_pairs<V>(xs: XaCompStrAlist<V>, acc: XaCompStrAlist<V>) -> XaCompStrAlist<V> {
    if xs.is_none() {
        acc
    } else {
        xa_xao_sort_pairs(tail(xs), xa_xao_ins_pair_loop(head(xs), acc, None))
    }
}

/// Collect `?xu <name>` cross-module checked uniqueness masks stored in the module's globals map.
pub fn xa_xao_collect_checked_uniq(ks: Val, globs: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        if ((k.len() >= 6) &&
            ((&k[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == " ?xu ")) {
            let vhit = xa_sb_get(k, globs);
            let umask = (if vhit.is_none() { 0 } else { tail(vhit) });
            if (numberp(umask) && (umask > 0)) {
                xa_xao_collect_checked_uniq(tail(ks), globs, cons(
                    cons((&k[5..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), umask),
                    acc
                ))
            } else {
                xa_xao_collect_checked_uniq(tail(ks), globs, acc)
            }
        } else {
            xa_xao_collect_checked_uniq(tail(ks), globs, acc)
        }
    }
}

/// Format sorted `(name . umask)` entries as `UNIQ_CHECKED` XAO1 lines.
pub fn xa_xao_emit_uniq_checked(pairs: Val, acc: Val) -> Val {
    if pairs.is_none() {
        acc
    } else {
        let p = head(pairs);
        let ln = xa_cat5("UNIQ_CHECKED ", xa_xao_esc(head(p)), " ", tail(p).to_string(), "\n");
        xa_xao_emit_uniq_checked(tail(pairs), cons(ln, acc))
    }
}

/// Emit all `UNIQ_CHECKED` XAO1 lines recording caller-verified unique-parameter masks for externs.
pub fn xa_xao_fmt_uniq_checked(mod_: Val, acc: Val) -> Val {
    let globs = xa_cmod_xcmglobs(mod_);
    if globs.is_none() {
        acc
    } else {
        let pairs = xa_xao_collect_checked_uniq(map_keys(globs), globs, None);
        if pairs.is_none() {
            acc
        } else {
            xa_xao_emit_uniq_checked(xa_xao_sort_pairs(pairs, None), acc)
        }
    }
}

/// Emit `CAP_EXPORT` XAO1 lines recording each exported function's required capability bitmask.
pub fn xa_xao_fmt_cap_exports(names: Val, mod_: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let low = string_downcase(fname);
        let globs = xa_cmod_xcmglobs(mod_);
        let xhit = (if globs.is_none() { None } else { xa_sb_get(concat(" ?xf ", low), globs) });
        let xmask = (if xhit.is_none() { 0 } else { tail(xhit) });
        let fchit = xa_sb_get(fname, xa_cmod_fncaps(mod_));
        let dcaps = (if (fchit.is_none() || tail(fchit).is_none()) { None } else { head(tail(fchit)) });
        let cmask = (xmask | xa_caps_to_mask(dcaps));
        if (cmask > 0) {
            let ln = xa_cat5("CAP_EXPORT ", xa_xao_esc(low), " ", cmask.to_string(), "\n");
            xa_xao_fmt_cap_exports(tail(names), mod_, cons(ln, acc))
        } else {
            xa_xao_fmt_cap_exports(tail(names), mod_, acc)
        }
    }
}

/// Collect `?xc <name>` and `?xcok <name>` (setting bit 65536 for compiler-verified effect-poly/typed closure args) into a map.
pub fn xa_xao_collect_checked_caps_map(ks: Val, globs: Val, mp: Val) -> Val {
    if ks.is_none() {
        mp
    } else {
        let k = head(ks);
        if ((k.len() >= 6) &&
            ((&k[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == " ?xc ")) {
            let vhit = xa_sb_get(k, globs);
            let cmask = (if vhit.is_none() { 0 } else { tail(vhit) });
            if (numberp(cmask) && (cmask > 0)) {
                let nm = (&k[5..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let prev = mp.get(nm);
                let nv = (if prev.is_none() { cmask } else { (prev | cmask) });
                xa_xao_collect_checked_caps_map(tail(ks), globs, map_put(mp, nm, nv))
            } else {
                xa_xao_collect_checked_caps_map(tail(ks), globs, mp)
            }
        } else if ((k.len() >= 8) &&
            ((&k[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == " ?xcok ")) {
            let vhit = xa_sb_get(k, globs);
            let cmask = (if vhit.is_none() { 0 } else { tail(vhit) });
            if (numberp(cmask) && (cmask > 0)) {
                let nm = (&k[7..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let prev = mp.get(nm);
                let nv = (65536 | (if prev.is_none() { cmask } else { (prev | cmask) }));
                xa_xao_collect_checked_caps_map(tail(ks), globs, map_put(mp, nm, nv))
            } else {
                xa_xao_collect_checked_caps_map(tail(ks), globs, mp)
            }
        } else {
            xa_xao_collect_checked_caps_map(tail(ks), globs, mp)
        }
    }
}

/// Convert a checked-cap map back into `(name . mask)` pairs for `XAO1` serialization.
pub fn xa_xao_map_to_pairs(ks: Val, mp: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        xa_xao_map_to_pairs(tail(ks), mp, cons(cons(k, mp.get(k)), acc))
    }
}

/// Collect `?xc <name>` and `?xcok <name>` cross-module capability masks into `(name . mask)` pairs.
pub fn xa_xao_collect_checked_caps(ks: Val, globs: Val, acc: Val) -> Val {
    let mp = xa_xao_collect_checked_caps_map(ks, globs, HashMap::new());
    xa_xao_map_to_pairs(map_keys(mp), mp, acc)
}

/// Format sorted `(name . cmask)` entries as `CAP_CHECKED` XAO1 lines.
pub fn xa_xao_emit_cap_checked(pairs: Val, acc: Val) -> Val {
    if pairs.is_none() {
        acc
    } else {
        let p = head(pairs);
        let ln = xa_cat5("CAP_CHECKED ", xa_xao_esc(head(p)), " ", tail(p).to_string(), "\n");
        xa_xao_emit_cap_checked(tail(pairs), cons(ln, acc))
    }
}

/// Emit all `CAP_CHECKED` XAO1 lines recording capability requirements assumed for external callees.
pub fn xa_xao_fmt_cap_checked(mod_: Val, acc: Val) -> Val {
    let globs = xa_cmod_xcmglobs(mod_);
    if globs.is_none() {
        acc
    } else {
        let pairs = xa_xao_collect_checked_caps(map_keys(globs), globs, None);
        if pairs.is_none() {
            acc
        } else {
            xa_xao_emit_cap_checked(xa_xao_sort_pairs(pairs, None), acc)
        }
    }
}

/// Conditionally emit a boolean XAO1 header flag line (`EFF_ESCAPE` / `PURE_IND_CALL`) when marked in globals.
pub fn xa_xao_fmt_glob_flag(mod_: Val, key: Val, line: Val, acc: Val) -> Val {
    let globs = xa_cmod_xcmglobs(mod_);
    let hit = (if globs.is_none() { None } else { xa_sb_get(key, globs) });
    if ((!hit.is_none()) && (tail(hit) == 1)) {
        cons(line, acc)
    } else {
        acc
    }
}

/// Serialize x86-64 compiled text, data, relocations, exports, backtrace table, uniqueness, and capability metadata into `XAO1`.
pub fn xa_xao_format(objid: Val, initsym: Val, tres: Val, gres: Val, mres: Val, cres: Val, expnames: Val, mod_: Val, user_text_end: Val) -> Val {
    let a0 = cons(xa_cat3("XAO1 ", objid, "\n"), None);
    let a1 = cons(xa_cat3("INIT ", initsym, "\n"), a0);
    let a2 = cons(xa_cat3("TEXT_LEN ", head(tres).to_string(), "\n"), a1);
    let a3 = cons(xa_cat3("TEXT_HEX ", nth(1, tres), "\n"), a2);
    let a4 = xa_xao_fmt_defs("TEXT_DEF", nth(2, tres), a3);
    let a5 = xa_xao_fmt_rels("TEXT_REL32", nth(3, tres), a4);
    let a6 = cons(xa_cat3("GDATA_LEN ", head(gres).to_string(), "\n"), a5);
    let a7 = cons(xa_cat3("GDATA_HEX ", nth(1, gres), "\n"), a6);
    let a8 = xa_xao_fmt_defs("GDATA_DEF", nth(2, gres), a7);
    let a8b = cons(xa_cat3("MDATA_LEN ", head(mres).to_string(), "\n"), a8);
    let a8c = cons(xa_cat3("MDATA_HEX ", nth(1, mres), "\n"), a8b);
    let a8d = xa_xao_fmt_defs("MDATA_DEF", nth(2, mres), a8c);
    let a9 = cons(xa_cat3("CDATA_LEN ", head(cres).to_string(), "\n"), a8d);
    let a10 = cons(xa_cat3("CDATA_HEX ", nth(1, cres), "\n"), a9);
    let a11 = xa_xao_fmt_defs("CDATA_DEF", nth(2, cres), a10);
    let a12 = xa_xao_fmt_rels("CDATA_REL64", nth(3, cres), a11);
    let a13 = xa_xao_fmt_exports(expnames, mod_, a12);
    let a13b = xa_xao_fmt_btbl_funs(xa_cmod_xcmfunord(mod_), mod_, a13);
    let a13c = xa_xao_fmt_btbl_lams(xa_cmod_xcmdata(mod_), mod_, a13b);
    let a13d = xa_xao_fmt_user_text_end(user_text_end, a13c);
    let pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(mod_), xa_cmod_xcmlocals(mod_), None);
    let __th_1 = a13d;
    let __th_2 = xa_xao_fmt_uniq_exports(pubs, xa_cmod_utbl(mod_), __th_1);
    let __th_3 = xa_xao_fmt_uniq_checked(mod_, __th_2);
    let __th_4 = xa_xao_fmt_cap_exports(pubs, mod_, __th_3);
    let __th_5 = xa_xao_fmt_cap_checked(mod_, __th_4);
    let __th_6 = xa_xao_fmt_glob_flag(mod_, " ?xe ", "EFF_ESCAPE 1\n", __th_5);
    let __th_7 = xa_xao_fmt_glob_flag(mod_, " ?xi ", "PURE_IND_CALL 1\n", __th_6);
    let __th_8 = cons("END\n", __th_7);
    xa_join_rev(__th_8)
}

/// Pre-populate the module's function and metadata tables with external sibling-module symbols, arities, uniqueness, and cap masks.
pub fn xa_xao_seed_externs(extlist: Val, mod_: Val) -> Val {
    if extlist.is_none() {
        mod_
    } else {
        let ent = head(extlist);
        let sym_2 = head(ent);
        let raw = tail(ent);
        let ar = (if pairp(raw) { head(raw) } else { raw });
        let rest = (if pairp(raw) { tail(raw) } else { 0 });
        let umask = (if pairp(rest) { head(rest) } else { rest });
        let cmask0 = (if pairp(rest) { tail(rest) } else { 0 });
        let cmask = (if numberp(cmask0) { cmask0 } else { 0 });
        let nm = xa_xao_ext_name(sym_2);
        if (ar == -2) {
            panic!("{}", concat("Pure error: extern mutable globals are not supported: ", nm));
        } else {
            let rec = vec![0, ar, None, None];
            let nfuns = xa_sb_put(nm, rec, xa_cmod_xcmfuns(mod_));
            let nglobs0 = if ((ar > 0) && numberp(umask) && (umask > 0)) {
                xa_sb_put(concat(" ?xu ", nm), umask, xa_cmod_xcmglobs(mod_))
            } else {
                xa_cmod_xcmglobs(mod_)
            };
            let nglobs = xa_sb_put(concat(" ?xc ", nm), cmask, nglobs0);
            let mod2 = xa_cmod_upd(mod_, _funs, nfuns, _globs, nglobs);
            xa_xao_seed_externs(tail(extlist), mod2)
        }
    }
}

/// Normalize an external symbol or string name to lowercase for XAO extern table lookup.
pub fn xa_xao_ext_name(sym_2: Val) -> Val {
    if symbolp(sym_2) {
        string_downcase(sym_2.to_string())
    } else {
        string_downcase(sym_2)
    }
}

/// Emit `n` zero bytes using 8-byte, 4-byte, and 1-byte chunks for binary `XAO7` payloads.
pub fn xa_zero_bytes_loop(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else if (n >= 8) {
        xa_zero_bytes_loop(al_wrap((n - 8)), cons(bytes_u64(0), acc))
    } else if (n >= 4) {
        xa_zero_bytes_loop(al_wrap((n - 4)), cons(bytes_u32(0), acc))
    } else {
        xa_zero_bytes_loop(al_wrap((n - 1)), cons(bytes_byte(0), acc))
    }
}

/// Unpack a little-endian packed machine-code integer word (`cnt` bytes) into raw byte chunks.
pub fn xa_pk_bytes_loop(val: Val, cnt: Val, acc: Val) -> Val {
    if (cnt <= 0) {
        acc
    } else if (cnt >= 4) {
        xa_pk_bytes_loop((val >> 32), al_wrap((cnt - 4)), cons(bytes_u32((val & 4294967295)), acc))
    } else {
        xa_pk_bytes_loop((val >> 8), al_wrap((cnt - 1)), cons(bytes_byte((val & 255)), acc))
    }
}

/// Convert mixed string, negative zero-run, and packed-word assembler chunks into a flat raw byte string.
pub fn xa_chunks_to_bytes_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        if acc.is_none() {
            ""
        } else {
            bytes_concat(reverse(acc))
        }
    } else {
        let ch = head(xs);
        if stringp(ch) {
            xa_chunks_to_bytes_loop(tail(xs), cons(ch, acc))
        } else if (ch < 0) {
            xa_chunks_to_bytes_loop(tail(xs), xa_zero_bytes_loop((0 - ch), acc))
        } else {
            let cnt = (ch >> 56);
            if (cnt == 4) {
                xa_chunks_to_bytes_loop(tail(xs), cons(bytes_u32((ch & 4294967295)), acc))
            } else {
                xa_chunks_to_bytes_loop(tail(xs), xa_pk_bytes_loop(ch, cnt, acc))
            }
        }
    }
}

/// Entry point materializing an assembler chunk list into a contiguous raw binary string.
pub fn xa_chunks_to_bytes(xs: Val) -> Val {
    xa_chunks_to_bytes_loop(xs, None)
}

/// Lexicographically compare two strings byte-by-byte up to `lim`.
pub fn xa_xao6_str_cmp_loop(a: Val, b: Val, i: Val, lim: Val) -> Val {
    if (i >= lim) {
        0
    } else {
        let ca = al_at(a, i);
        let cb = al_at(b, i);
        if (ca == cb) {
            xa_xao6_str_cmp_loop(a, b, al_wrap((i + 1)), lim)
        } else if (ca < cb) {
            -1
        } else {
            1
        }
    }
}

/// Strict lexicographical `<` predicate on strings for deterministic `XAO7` table sorting.
pub fn xa_xao6_str_lt_(a: Val, b: Val) -> Val {
    let la = a.len();
    let lb = b.len();
    let lim = (if (la < lb) { la } else { lb });
    let c = xa_xao6_str_cmp_loop(a, b, 0, lim);
    if (c == 0) {
        (la < lb)
    } else {
        (c < 0)
    }
}

/// Merge two sorted lists of strings in ascending lexicographical order.
pub fn xa_xao6_merge_str(a: XaCompStrList, b: XaCompStrList, acc: XaCompStrList) -> XaCompStrList {
    if a.is_none() {
        xa_rev_prepend(acc, b)
    } else if b.is_none() {
        xa_rev_prepend(acc, a)
    } else if al_truthy(&(xa_xao6_str_lt_(head(b), head(a)))) {
        xa_xao6_merge_str(a, tail(b), cons(head(b), acc))
    } else {
        xa_xao6_merge_str(tail(a), b, cons(head(a), acc))
    }
}

/// Perform one bottom-up natural merge-sort pass over sorted string runs.
pub fn xa_xao6_merge_str_pass(runs: Vec<XaCompStrList>, acc: Vec<XaCompStrList>) -> Vec<XaCompStrList> {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xa_xao6_merge_str_pass(tail(tail(runs)), cons(xa_xao6_merge_str(head(runs), head(tail(runs)), None), acc))
    }
}

/// Partition a string list into ascending runs for bottom-up natural merge sort.
pub fn xa_xao6_runs_str(xs: XaCompStrList, cur_rev: XaCompStrList, runs: Vec<XaCompStrList>) -> Vec<XaCompStrList> {
    if xs.is_none() {
        reverse((if cur_rev.is_none() { runs } else { cons(reverse(cur_rev), runs) }))
    } else {
        let x = head(xs);
        if (cur_rev.is_none() || (!(al_truthy(&(xa_xao6_str_lt_(x, head(cur_rev))))))) {
            xa_xao6_runs_str(tail(xs), cons(x, cur_rev), runs)
        } else {
            xa_xao6_runs_str(tail(xs), vec![x], cons(reverse(cur_rev), runs))
        }
    }
}

/// Repeatedly merge string runs until a single sorted list remains.
pub fn xa_xao6_msort_str_runs(runs: Vec<XaCompStrList>) -> XaCompStrList {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xa_xao6_msort_str_runs(xa_xao6_merge_str_pass(runs, None))
    }
}

/// Deterministically sort a list of strings via natural merge sort for `XAO7` binary maps.
pub fn xa_xao6_sort_str_list(xs: XaCompStrList) -> XaCompStrList {
    if (xs.is_none() || tail(xs).is_none()) {
        xs
    } else {
        xa_xao6_msort_str_runs(xa_xao6_runs_str(xs, None, None))
    }
}

/// Merge two lists of `(fixnum-key . val)` pairs sorted ascending by `car`.
pub fn xa_xao6_merge_fx<V>(a: XaCompFxAlist<V>, b: XaCompFxAlist<V>, acc: XaCompFxAlist<V>) -> XaCompFxAlist<V> {
    if a.is_none() {
        xa_rev_prepend(acc, b)
    } else if b.is_none() {
        xa_rev_prepend(acc, a)
    } else if (head(head(b)) < head(head(a))) {
        xa_xao6_merge_fx(a, tail(b), cons(head(b), acc))
    } else {
        xa_xao6_merge_fx(tail(a), b, cons(head(a), acc))
    }
}

/// Perform one pairwise merge pass over sorted fixnum-keyed runs.
pub fn xa_xao6_merge_fx_pass<V>(runs: Vec<XaCompFxAlist<V>>, acc: Vec<XaCompFxAlist<V>>) -> Vec<XaCompFxAlist<V>> {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xa_xao6_merge_fx_pass(tail(tail(runs)), cons(xa_xao6_merge_fx(head(runs), head(tail(runs)), None), acc))
    }
}

/// Split a fixnum-keyed pair list into ascending runs for natural merge sort.
pub fn xa_xao6_runs_fx<V>(xs: XaCompFxAlist<V>, cur_rev: XaCompFxAlist<V>, runs: Vec<XaCompFxAlist<V>>) -> Vec<XaCompFxAlist<V>> {
    if xs.is_none() {
        reverse((if cur_rev.is_none() { runs } else { cons(reverse(cur_rev), runs) }))
    } else {
        let x = head(xs);
        if (cur_rev.is_none() || (head(x) >= head(head(cur_rev)))) {
            xa_xao6_runs_fx(tail(xs), cons(x, cur_rev), runs)
        } else {
            xa_xao6_runs_fx(tail(xs), vec![x], cons(reverse(cur_rev), runs))
        }
    }
}

/// Iteratively merge fixnum-keyed runs until one sorted list remains.
pub fn xa_xao6_msort_fx_runs<V>(runs: Vec<XaCompFxAlist<V>>) -> XaCompFxAlist<V> {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xa_xao6_msort_fx_runs(xa_xao6_merge_fx_pass(runs, None))
    }
}

/// Sort relocation pairs ascending by byte offset via natural merge sort.
pub fn xa_xao6_sort_by_car_fx<V>(xs: XaCompFxAlist<V>) -> XaCompFxAlist<V> {
    if (xs.is_none() || tail(xs).is_none()) {
        xs
    } else {
        xa_xao6_msort_fx_runs(xa_xao6_runs_fx(xs, None, None))
    }
}

/// Detect whether a `.text` symbol table defines `_start` (identifying the runtime object).
pub fn xa_xao6_has_start_def(defs: Val) -> Val {
    if defs.is_none() {
        None
    } else if (head(head(defs)) == "_start") {
        true
    } else {
        xa_xao6_has_start_def(tail(defs))
    }
}

/// Check whether an object ID has the `o*_` prefix used to distinguish module-private symbols in `XAO7`.
pub fn xa_xao6_obj_has_local_pfx(obj_id: Val) -> Val {
    let n = obj_id.len();
    (
        (n >= 3) &&
        (
            (!(obj_id == "_runtime")) &&
            ((al_at(obj_id, 0) == 111) && (al_at(obj_id, al_wrap((n - 1))) == 95))
        )
    )
}

/// Check whether a symbol is internal to the current object (prefixed by `obj-id` or a text `xbody:` label).
pub fn xa_xao6_is_private_sym(sym_2: Val, obj_id: Val, has_pfx: Val, is_text: Val) -> Val {
    al_or(
        (if al_truthy(&(has_pfx)) { string_eq_at(sym_2, 0, obj_id) } else { None }),
        || (if al_truthy(&(is_text)) { string_eq_at(sym_2, 0, "xbody:") } else { None })
    )
}

/// Split section definitions into binary public entries and an internal local-offset map (`bit31 | sec<<29 | off`) for `XAO7`.
pub fn xa_xao6_split_defs_loop(defs: Val, obj_id: Val, has_pfx: Val, sec: Val, sec_len: Val, loc_map: Val, gacc: Val) -> Val {
    if defs.is_none() {
        cons((if gacc.is_none() { "" } else { bytes_concat(reverse(gacc)) }), loc_map)
    } else {
        let d = head(defs);
        let sym_2 = head(d);
        let off = tail(d);
        if ((off < 0) ||
            (off > sec_len) ||
            (off >= 536870912) ||
            (((sec == 1) || (sec == 2)) && (sec_len == 0))) {
            panic!("{}", concat("Object ", concat(obj_id, concat(": def ", concat(sym_2, concat(" offset ", concat(off.to_string(), " out of range")))))));
        } else if al_truthy(&(xa_xao6_is_private_sym(sym_2, obj_id, has_pfx, (sec == 0)))) {
            let code = (2147483648 | (al_wrap((sec << 29)) | off));
            xa_xao6_split_defs_loop(tail(defs), obj_id, has_pfx, sec, sec_len, map_put(loc_map, sym_2, code), gacc)
        } else {
            xa_xao6_split_defs_loop(tail(defs), obj_id, has_pfx, sec, sec_len, loc_map, cons(sym_2, cons(bytes_u32(sym_2.len()), cons(bytes_u32(off), gacc))))
        }
    }
}

/// Split `.cdata` definitions into private locals, separate `xclo:` closure exports, and ordinary global data defs.
pub fn xa_xao6_split_cdata_defs_loop(defs: Val, obj_id: Val, has_pfx: Val, clen: Val, loc_map: Val, xclo_map: Val, gacc: Val, xacc: Val) -> Val {
    if defs.is_none() {
        vec![
            (if gacc.is_none() { "" } else { bytes_concat(reverse(gacc)) }),
            (if xacc.is_none() { "" } else { bytes_concat(reverse(xacc)) }),
            loc_map,
            xclo_map
        ]
    } else {
        let d = head(defs);
        let sym_2 = head(d);
        let off = tail(d);
        if ((off < 0) || (off > clen) || (off >= 536870912) || (clen == 0)) {
            panic!("{}", concat("Object ", concat(obj_id, concat(": CDATA_DEF ", concat(sym_2, concat(" offset ", concat(off.to_string(), " out of range")))))));
        } else if al_truthy(&(xa_xao6_is_private_sym(sym_2, obj_id, has_pfx, None))) {
            let code = (2147483648 | (1610612736 | off));
            xa_xao6_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, map_put(loc_map, sym_2, code), xclo_map, gacc, xacc)
        } else if ((sym_2.len() >= 5) && al_truthy(&(string_eq_at(sym_2, 0, "xclo:")))) {
            xa_xao6_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, loc_map, map_put(xclo_map, sym_2, off), gacc, cons(sym_2, cons(bytes_u32(sym_2.len()), cons(bytes_u32(off), xacc))))
        } else {
            xa_xao6_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, loc_map, xclo_map, cons(sym_2, cons(bytes_u32(sym_2.len()), cons(bytes_u32(off), gacc))), xacc)
        }
    }
}

/// Map AArch64 relocation tag strings (`CALL26`/`JUMP26`/`ADR21`/`ABS64`) to their 2-bit `XAO7` kind codes (0..3).
pub fn xa_xao6_a64_rel_kind(tag: Val) -> Val {
    if (tag == "TEXT_REL_A64_CALL26") {
        0
    } else if (tag == "TEXT_REL_A64_JUMP26") {
        1
    } else if (tag == "TEXT_REL_A64_ADR21") {
        2
    } else if (tag == "TEXT_REL_A64_ABS64") {
        3
    } else {
        panic!("{}", concat("Unknown AArch64 reloc tag: ", tag));
    }
}

/// Pack AArch64 relocation kind and 29-bit byte offset into a single 32-bit word `(kind<<29 | off)` for `XAO7`.
pub fn xa_xao6_pack_a64_trels(rels: Val, acc: Val) -> Val {
    if rels.is_none() {
        reverse(acc)
    } else {
        let r = head(rels);
        let kind = xa_xao6_a64_rel_kind(nth(0, r));
        let off = nth(1, r);
        let sym_2 = nth(2, r);
        if ((off >= 0) && (off < 536870912) && ((kind == 3) || ((off & 3) == 0))) {
            xa_xao6_pack_a64_trels(tail(rels), cons(cons((al_wrap((kind << 29)) | off), sym_2), acc))
        } else {
            panic!("{}", concat("Malformed AArch64 XAO7 text reloc offset: ", off.to_string()));
        }
    }
}

/// Resolve relocations against local definitions or intern external symbol names into a compact index table for `XAO7`.
pub fn xa_xao6_intern_rels_loop(rels: Val, loc_map: Val, smap: Val, srev: Val, cnt: Val, out: Val) -> Val {
    if rels.is_none() {
        vec![reverse(out), smap, srev, cnt]
    } else {
        let r = head(rels);
        let off = head(r);
        let sym_2 = tail(r);
        let lv = loc_map.get(sym_2);
        if al_truthy(&(lv)) {
            xa_xao6_intern_rels_loop(tail(rels), loc_map, smap, srev, cnt, cons(cons(off, lv), out))
        } else {
            let sv = smap.get(sym_2);
            if al_truthy(&(sv)) {
                xa_xao6_intern_rels_loop(tail(rels), loc_map, smap, srev, cnt, cons(cons(off, sv), out))
            } else {
                xa_xao6_intern_rels_loop(tail(rels), loc_map, map_put(smap, sym_2, cnt), cons(sym_2, srev), al_wrap((cnt + 1)), cons(cons(off, cnt), out))
            }
        }
    }
}

/// Serialize `(offset . sym-or-local-code)` relocation pairs as packed little-endian `(u32, u32)` records.
pub fn xa_xao6_pack_rel_pairs_loop(rps: Val, acc: Val) -> Val {
    if rps.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let p = head(rps);
        xa_xao6_pack_rel_pairs_loop(tail(rps), cons(bytes_u32(tail(p)), cons(bytes_u32(head(p)), acc)))
    }
}

/// Sort x86-64 relocations by offset and serialize them into `XAO7` binary format.
pub fn xa_xao6_pack_rel_pairs(rps: Val) -> Val {
    if rps.is_none() {
        ""
    } else {
        xa_xao6_pack_rel_pairs_loop(xa_xao6_sort_by_car_fx(rps), None)
    }
}

/// Extract the 29-bit byte offset from packed AArch64 relocation words as a sort key.
pub fn xa_xao6_tag_off29(rps: Val, acc: Val) -> Val {
    if rps.is_none() {
        reverse(acc)
    } else {
        let p = head(rps);
        xa_xao6_tag_off29(tail(rps), cons(cons((head(p) & 536870911), p), acc))
    }
}

/// Strip the temporary 29-bit sort-key wrapper after sorting AArch64 relocations.
pub fn xa_xao6_untag_rel_pairs(tagged: Val, acc: Val) -> Val {
    if tagged.is_none() {
        reverse(acc)
    } else {
        xa_xao6_untag_rel_pairs(tail(tagged), cons(tail(head(tagged)), acc))
    }
}

/// Sort AArch64 relocations by their 29-bit byte offset and pack them into `XAO7` binary format.
pub fn xa_xao6_pack_rel_pairs_a64(rps: Val) -> Val {
    if rps.is_none() {
        ""
    } else {
        xa_xao6_pack_rel_pairs_loop(xa_xao6_untag_rel_pairs(xa_xao6_sort_by_car_fx(xa_xao6_tag_off29(rps, None)), None), None)
    }
}

/// Serialize the deduplicated external relocation symbol table as length-prefixed binary strings.
pub fn xa_xao6_pack_syms_loop(syms: Val, acc: Val) -> Val {
    if syms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let s = head(syms);
        xa_xao6_pack_syms_loop(tail(syms), cons(s, cons(bytes_u32(s.len()), acc)))
    }
}

/// Serialize exported function records into `XAO7` binary format, replacing local closure/name refs with direct offsets when possible.
pub fn xa_xao6_pack_exports_loop(names: Val, mod_: Val, loc_map: Val, xclo_map: Val, acc: Val) -> Val {
    if names.is_none() {
        if acc.is_none() {
            ""
        } else {
            bytes_concat(reverse(acc))
        }
    } else {
        let fn_ = head(names);
        let frec = tail(xa_sb_get(fn_, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let ar = nth(1, frec);
        let clo = xa_clo_lbl_of(fid, fn_, mod_);
        let cstr = xa_obj_sym("xen_", fid, mod_);
        let a0 = cons(fn_, cons(bytes_u32(fn_.len()), acc));
        let xoff = xclo_map.get(clo);
        let a1 = if al_truthy(&(xoff)) {
            cons(bytes_u32(xoff), a0)
        } else {
            cons(clo, cons(bytes_u32(clo.len()), cons(bytes_u32(4294967295), a0)))
        };
        let lv = loc_map.get(cstr);
        if (al_truthy(&(lv)) && (((lv >> 29) & 3) == 3)) {
            let coff = (lv & 536870911);
            xa_xao6_pack_exports_loop(tail(names), mod_, loc_map, xclo_map, cons(bytes_u32(ar), cons(bytes_u32(coff), a1)))
        } else {
            xa_xao6_pack_exports_loop(tail(names), mod_, loc_map, xclo_map, cons(bytes_u32(ar), cons(cstr, cons(bytes_u32(cstr.len()), cons(bytes_u32(4294967295), a1)))))
        }
    }
}

/// Serialize sorted `(string-key -> u64-mask)` map entries into length-prefixed binary records.
pub fn xa_xao6_pack_u64_map_loop(keys: XaCompStrList, mp: XaCompU64Map, acc: XaCompStrList) -> String {
    if keys.is_none() {
        if acc.is_none() {
            ""
        } else {
            bytes_concat(reverse(acc))
        }
    } else {
        let k = head(keys);
        xa_xao6_pack_u64_map_loop(tail(keys), mp, cons(bytes_u64(mp.get(k)), cons(k, cons(bytes_u32(k.len()), acc))))
    }
}

/// Sort and serialize a string-to-u64 metadata map for `XAO7` uniqueness/capability sections.
pub fn xa_xao6_pack_u64_map(mp: XaCompU64Map) -> String {
    let keys = map_keys(mp);
    if keys.is_none() {
        ""
    } else {
        xa_xao6_pack_u64_map_loop(xa_xao6_sort_str_list(keys), mp, None)
    }
}

/// Collect exported functions' unique-parameter bitmasks into a map for `XAO7`.
pub fn xa_xao6_collect_uexp(names: Val, utbl: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let uhit = if utbl.is_none() {
            None
        } else {
            {
                let h1 = xa_sb_get(fname, utbl);
                if h1.is_none() {
                    xa_sb_get(string_downcase(fname), utbl)
                } else {
                    h1
                }
            }
        };
        if (uhit.is_none() || tail(uhit).is_none()) {
            xa_xao6_collect_uexp(tail(names), utbl, acc)
        } else {
            let umask = xa_xao_pu_mask(head(tail(uhit)), 0, 0);
            xa_xao6_collect_uexp(tail(names), utbl, (if (umask > 0) { map_put(acc, string_downcase(fname), umask) } else { acc }))
        }
    }
}

/// Convert `(name . mask)` pairs into a lowercased map for `XAO7` serialization.
pub fn xa_xao6_pairs_to_map<V>(pairs: XaCompStrAlist<V>, mp: HashMap<String, V>) -> HashMap<String, V> {
    if pairs.is_none() {
        mp
    } else {
        let p = head(pairs);
        xa_xao6_pairs_to_map(tail(pairs), map_put(mp, string_downcase(head(p)), tail(p)))
    }
}

/// Collect caller-checked extern uniqueness bitmasks into a map for `XAO7`.
pub fn xa_xao6_collect_uchk(mod_: Val) -> Val {
    let globs = xa_cmod_xcmglobs(mod_);
    if globs.is_none() {
        HashMap::new()
    } else {
        xa_xao6_pairs_to_map(xa_xao_collect_checked_uniq(map_keys(globs), globs, None), HashMap::new())
    }
}

/// Collect exported functions' required capability bitmasks into a map for `XAO7`.
pub fn xa_xao6_collect_cexp(names: Val, mod_: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let low = string_downcase(fname);
        let globs = xa_cmod_xcmglobs(mod_);
        let xhit = (if globs.is_none() { None } else { xa_sb_get(concat(" ?xf ", low), globs) });
        let xmask = (if xhit.is_none() { 0 } else { tail(xhit) });
        let fchit = xa_sb_get(fname, xa_cmod_fncaps(mod_));
        let dcaps = (if (fchit.is_none() || tail(fchit).is_none()) { None } else { head(tail(fchit)) });
        let cmask = (xmask | xa_caps_to_mask(dcaps));
        xa_xao6_collect_cexp(tail(names), mod_, (if (cmask > 0) { map_put(acc, low, cmask) } else { acc }))
    }
}

/// Collect caller-checked extern capability bitmasks into a map for `XAO7`.
pub fn xa_xao6_collect_cchk(mod_: Val) -> Val {
    let globs = xa_cmod_xcmglobs(mod_);
    if globs.is_none() {
        HashMap::new()
    } else {
        xa_xao6_pairs_to_map(xa_xao_collect_checked_caps(map_keys(globs), globs, None), HashMap::new())
    }
}

/// Query whether an integer flag key (`?xe` or `?xi`) is set to 1 in the module's globals map.
pub fn xa_xao6_glob_flag_p(mod_: Val, key: Val) -> Val {
    let globs = xa_cmod_xcmglobs(mod_);
    let hit = (if globs.is_none() { None } else { xa_sb_get(key, globs) });
    ((!hit.is_none()) && (tail(hit) == 1))
}

/// Build a lookup map from every `.cdata` label to its local byte offset for compact `XAO7` `btbl` packing.
pub fn xa_xao7_build_cdata_map(defs: Val, mp: Val) -> Val {
    if defs.is_none() {
        mp
    } else {
        let d = head(defs);
        xa_xao7_build_cdata_map(tail(defs), map_put(mp, head(d), tail(d)))
    }
}

/// Pack one `BTBL` symbol field as a direct `.cdata` offset when local (rejecting out-of-bounds local defs), else as an external symbol name.
pub fn xa_xao7_pack_btbl_field(sym_2: Val, cmap: Val, clen: Val, need: Val, acc: Val) -> Val {
    let off = cmap.get(sym_2);
    if (!off.is_none()) {
        if ((off >= 0) && (al_wrap((off + need)) <= clen)) {
            cons(bytes_u32(off), acc)
        } else {
            panic!("{}", concat("Malformed XAO7 BTBL local .cdata offset: ", sym_2));
        }
    } else {
        cons(sym_2, cons(bytes_u32(sym_2.len()), cons(bytes_u32(4294967295), acc)))
    }
}

/// Pack `BTBL` `(clo, cstr)` records for all module functions (public and private `def-`) into `XAO7` binary chunks.
pub fn xa_xao7_pack_btbl_funs(names: Val, mod_: Val, cmap: Val, clen: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let clbl = xa_clo_lbl_of(fid, fname, mod_);
        let elbl = xa_obj_sym("xen_", fid, mod_);
        let __th_1 = acc;
        let __th_2 = xa_xao7_pack_btbl_field(clbl, cmap, clen, 16, __th_1);
        let __th_3 = xa_xao7_pack_btbl_field(elbl, cmap, clen, 1, __th_2);
        xa_xao7_pack_btbl_funs(tail(names), mod_, cmap, clen, __th_3)
    }
}

/// Pack `BTBL` `(clo, cstr)` records for lifted-lambda closure labels owned by module functions into `XAO7` binary chunks.
pub fn xa_xao7_pack_btbl_lams(items: Val, mod_: Val, cmap: Val, clen: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let it = head(items);
        if (pairp(it) && (head(it) == 0) && pairp(tail(it)) && stringp(nth(1, it))) {
            let clbl = nth(1, it);
            let fid = xa_parse_lam_btbl_fid(clbl, xa_cmod_xcmobjpfx(mod_));
            if fid.is_none() {
                xa_xao7_pack_btbl_lams(tail(items), mod_, cmap, clen, acc)
            } else {
                let elbl = xa_obj_sym("xen_", fid, mod_);
                let __th_1 = acc;
                let __th_2 = xa_xao7_pack_btbl_field(clbl, cmap, clen, 16, __th_1);
                let __th_3 = xa_xao7_pack_btbl_field(elbl, cmap, clen, 1, __th_2);
                xa_xao7_pack_btbl_lams(tail(items), mod_, cmap, clen, __th_3)
            }
        } else {
            xa_xao7_pack_btbl_lams(tail(items), mod_, cmap, clen, acc)
        }
    }
}

/// Assemble the complete binary `XAO7` object container (header, flags, section bytes, defs, relocs, exports, btbl, and uniq/cap maps).
pub fn xa_xao7_format(objid: Val, initsym: Val, is_rt: Val, tres: Val, gres: Val, mres: Val, cres: Val, expnames: Val, mod_: Val, is_a64: Val, user_text_end: Val) -> Val {
    let tb = nth(1, tres);
    let tdefs = nth(2, tres);
    let trels0 = nth(3, tres);
    let gb = nth(1, gres);
    let gdefs = nth(2, gres);
    let mb = nth(1, mres);
    let mdefs = nth(2, mres);
    let cb = nth(1, cres);
    let cdefs = nth(2, cres);
    let crels = nth(3, cres);
    let rt = if al_truthy(&(is_rt)) {
        is_rt
    } else {
        if (objid == "_runtime") {
            true
        } else {
            if (objid == "rt") {
                true
            } else {
                (if (objid == "runtime") { true } else { xa_xao6_has_start_def(tdefs) })
            }
        }
    };
    let has_pfx = (if (!al_truthy(&(rt))) { xa_xao6_obj_has_local_pfx(objid) } else { None });
    let td_pr = xa_xao6_split_defs_loop(tdefs, objid, has_pfx, 0, tb.len(), HashMap::new(), None);
    let gd_pr = xa_xao6_split_defs_loop(gdefs, objid, has_pfx, 1, gb.len(), tail(td_pr), None);
    let md_pr = xa_xao6_split_defs_loop(mdefs, objid, has_pfx, 2, mb.len(), tail(gd_pr), None);
    let cd_res = xa_xao6_split_cdata_defs_loop(cdefs, objid, has_pfx, cb.len(), tail(md_pr), HashMap::new(), None, None);
    let lm4 = nth(2, cd_res);
    let xclo_map = nth(3, cd_res);
    let trels = (if al_truthy(&(is_a64)) { xa_xao6_pack_a64_trels(trels0, None) } else { trels0 });
    let ir1 = xa_xao6_intern_rels_loop(trels, lm4, HashMap::new(), None, 0, None);
    let ir2 = xa_xao6_intern_rels_loop(crels, lm4, nth(1, ir1), nth(2, ir1), nth(3, ir1), None);
    let tr_bin = if al_truthy(&(is_a64)) {
        xa_xao6_pack_rel_pairs_a64(nth(0, ir1))
    } else {
        xa_xao6_pack_rel_pairs(nth(0, ir1))
    };
    let cr_bin = xa_xao6_pack_rel_pairs(nth(0, ir2));
    let srev2 = nth(2, ir2);
    let rs_bin = (if srev2.is_none() { "" } else { xa_xao6_pack_syms_loop(reverse(srev2), None) });
    let ex_bin = if expnames.is_none() {
        ""
    } else {
        xa_xao6_pack_exports_loop(expnames, mod_, lm4, xclo_map, None)
    };
    let cmap = xa_xao7_build_cdata_map(cdefs, HashMap::new());
    let bt_acc0 = xa_xao7_pack_btbl_funs(xa_cmod_xcmfunord(mod_), mod_, cmap, cb.len(), None);
    let bt_acc1 = xa_xao7_pack_btbl_lams(xa_cmod_xcmdata(mod_), mod_, cmap, cb.len(), bt_acc0);
    let bt_bin = (if bt_acc1.is_none() { "" } else { bytes_concat(reverse(bt_acc1)) });
    let ute_u32 = (if user_text_end.is_none() { 4294967295 } else { user_text_end });
    let td_bin = head(td_pr);
    let gd_bin = head(gd_pr);
    let md_bin = head(md_pr);
    let cd_bin = nth(0, cd_res);
    let xc_bin = nth(1, cd_res);
    let pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(mod_), xa_cmod_xcmlocals(mod_), None);
    let ue_bin = xa_xao6_pack_u64_map(xa_xao6_collect_uexp(pubs, xa_cmod_utbl(mod_), HashMap::new()));
    let uc_bin = xa_xao6_pack_u64_map(xa_xao6_collect_uchk(mod_));
    let ce_bin = xa_xao6_pack_u64_map(xa_xao6_collect_cexp(pubs, mod_, HashMap::new()));
    let cc_bin = xa_xao6_pack_u64_map(xa_xao6_collect_cchk(mod_));
    let eff_esc = xa_xao6_glob_flag_p(mod_, " ?xe ");
    let pure_ind = xa_xao6_glob_flag_p(mod_, " ?xi ");
    let init_s = (if al_truthy(&(initsym)) { initsym } else { "" });
    let flags = ((if al_truthy(&(rt)) { 1 } else { 0 }) | ((if al_truthy(&(initsym)) { 2 } else { 0 }) | ((if al_truthy(&(eff_esc)) { 4 } else { 0 }) | ((if al_truthy(&(pure_ind)) { 8 } else { 0 }) | (if al_truthy(&(is_a64)) { 16 } else { 0 })))));
    bytes_concat(
        vec![
            "XAO7",
            bytes_u32(flags),
            bytes_u32(objid.len()),
            bytes_u32(init_s.len()),
            bytes_u32(tb.len()),
            bytes_u32(gb.len()),
            bytes_u32(mb.len()),
            bytes_u32(cb.len()),
            bytes_u32(td_bin.len()),
            bytes_u32(gd_bin.len()),
            bytes_u32(md_bin.len()),
            bytes_u32(cd_bin.len()),
            bytes_u32(tr_bin.len()),
            bytes_u32(cr_bin.len()),
            bytes_u32(rs_bin.len()),
            bytes_u32(ex_bin.len()),
            bytes_u32(xc_bin.len()),
            bytes_u32(ue_bin.len()),
            bytes_u32(uc_bin.len()),
            bytes_u32(ce_bin.len()),
            bytes_u32(cc_bin.len()),
            bytes_u32(bt_bin.len()),
            bytes_u32(ute_u32),
            objid,
            init_s,
            tb,
            gb,
            mb,
            cb,
            td_bin,
            gd_bin,
            md_bin,
            cd_bin,
            tr_bin,
            cr_bin,
            rs_bin,
            ex_bin,
            xc_bin,
            ue_bin,
            uc_bin,
            ce_bin,
            cc_bin,
            bt_bin
        ]
    )
}

/// Extracts variable symbols from a `mv-let`/`bind` binder list (supporting bare `x` and typed `(x T)` binders).
pub fn xa_xao_mv_bnd_names(bnds: Val, acc: Val) -> Val {
    if bnds.is_none() {
        reverse(acc)
    } else {
        let b = head(bnds);
        if (symbolp(b) && (!b.is_none())) {
            xa_xao_mv_bnd_names(tail(bnds), cons(b, acc))
        } else if (pairp(b) && symbolp(head(b)) && (!head(b).is_none())) {
            xa_xao_mv_bnd_names(tail(bnds), cons(head(b), acc))
        } else {
            xa_xao_mv_bnd_names(tail(bnds), acc)
        }
    }
}

/// Builds `(list __xa_ep0 ... __xa_ep{n-1})` parameter symbols for XAO effect-poly eta-wrapping.
pub fn xa_xao_mk_eta_params(idx: Val, n: Val, acc: Val) -> Val {
    if (idx >= n) {
        reverse(acc)
    } else {
        xa_xao_mk_eta_params((idx + 1), n, cons(string_to_symbol(concat("__xa_ep", idx.to_string())), acc))
    }
}

/// Returns a parallel boolean mask marking parameter slots typed as effectful or effect-polymorphic `(fn ... !cap/!e)`, or `nil` if none.
pub fn xa_xao_effpoly_param_mask(rawps: Val, anyp: Val, acc: Val) -> Val {
    if rawps.is_none() {
        if al_truthy(&(anyp)) {
            reverse(acc)
        } else {
            None
        }
    } else {
        let ef = xa_fncap_rawt_fn_eff(head(rawps));
        let isep = ((!ef.is_none()) && ((nth(1, ef) > 0) || (!(nth(2, ef)).is_none())));
        xa_xao_effpoly_param_mask(tail(rawps), (if al_truthy(&(anyp)) { anyp } else { isep }), cons(isep, acc))
    }
}

/// Looks up a function's capability mask from XAO module `globs` (` ?xf ` local or ` ?xc ` extern).
pub fn xa_xao_fn_cap_mask(nm: Val, globs: Val) -> Val {
    let low = string_downcase(nm);
    let lh = xa_sb_get(concat(" ?xf ", low), globs);
    if (!lh.is_none()) {
        tail(lh)
    } else {
        let xh = xa_fncap_ext_lookup(nm, globs);
        if xh.is_none() {
            0
        } else {
            tail(xh)
        }
    }
}

/// Returns the arity (`>= 0`) of an unshadowed effectful user/external function symbol, or `-1` if not eligible.
pub fn xa_xao_eff_fn_arity(arg: Val, shad: Val, funs: Val, globs: Val) -> Val {
    if (symbolp(arg).is_none() || arg.is_none() || al_eq(arg, true)) {
        -1
    } else {
        let nm = arg.to_string();
        let low = string_downcase(nm);
        if (al_truthy(&(xa_sb_has_p(nm, shad))) || al_truthy(&(xa_sb_has_p(low, shad)))) {
            -1
        } else {
            let frec = {
                let h = xa_sb_get_val(nm, funs);
                if h.is_none() {
                    xa_sb_get_val(low, funs)
                } else {
                    h
                }
            };
            if (frec.is_none() || (numberp(nth(1, frec))).is_none() || (nth(1, frec) < 0)) {
                -1
            } else if (xa_xao_fn_cap_mask(nm, globs) > 0) {
                nth(1, frec)
            } else {
                -1
            }
        }
    }
}

/// Builds a local eta-lambda `(lambda (__xa_ep0 ...) (fn __xa_ep0 ...))` for an eligible effectful function symbol, else returns `arg`.
pub fn xa_xao_eta_wrap_fn(arg: Val, shad: Val, funs: Val, globs: Val) -> Val {
    let ar = xa_xao_eff_fn_arity(arg, shad, funs, globs);
    if (ar >= 0) {
        let ps = xa_xao_mk_eta_params(0, ar, None);
        vec![sym("lambda"), ps, cons(arg, ps)]
    } else {
        arg
    }
}

/// Wraps any direct effectful function symbol in an effect-typed or effect-polymorphic argument slot with a local eta-lambda so XAO emits `xfn:` instead of `xclo:`.
pub fn xa_xao_eta_wrap_call_args(args: Val, epmask: Val, shad: Val, funs: Val, globs: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        let a = head(args);
        let isep = (if pairp(epmask) { head(epmask) } else { None });
        let na = (if al_truthy(&(isep)) { xa_xao_eta_wrap_fn(a, shad, funs, globs) } else { a });
        xa_xao_eta_wrap_call_args(tail(args), (if pairp(epmask) { tail(epmask) } else { None }), shad, funs, globs, cons(na, acc))
    }
}

/// Wraps only the leading `npos` positional arguments of an `apply` call (leaving the trailing list argument untouched).
pub fn xa_xao_eta_wrap_apply_args(args: Val, npos: Val, epmask: Val, shad: Val, funs: Val, globs: Val, acc: Val) -> Val {
    if (args.is_none() || (npos <= 0)) {
        xa_rev_prepend(acc, args)
    } else {
        let a = head(args);
        let isep = (if pairp(epmask) { head(epmask) } else { None });
        let na = (if al_truthy(&(isep)) { xa_xao_eta_wrap_fn(a, shad, funs, globs) } else { a });
        xa_xao_eta_wrap_apply_args(tail(args), (npos - 1), (if pairp(epmask) { tail(epmask) } else { None }), shad, funs, globs, cons(na, acc))
    }
}

/// Looks up the effect-parameter boolean mask for an unshadowed callee `cname` when `nargs` matches (or is <= arity for `apply`).
pub fn xa_xao_callee_eff_mask(cname: Val, nargs: Val, is_apply: Val, shad: Val, stypes: Val) -> Val {
    let low = string_downcase(cname);
    if (al_truthy(&(xa_sb_has_p(cname, shad))) ||
        al_truthy(&(xa_sb_has_p(low, shad))) ||
        stypes.is_none()) {
        None
    } else {
        let gh = xa_sb_get_val(concat(" ?gfn:", low), stypes);
        if ((!gh.is_none()) &&
            al_truthy(&(if al_truthy(&(is_apply)) {
                (nargs <= xa_list_len(head(gh)))
            } else {
                (nargs == xa_list_len(head(gh)))
            }))) {
            xa_xao_effpoly_param_mask(head(gh), None, None)
        } else {
            None
        }
    }
}

/// Explicit-stack AST rewriter eta-wrapping direct effectful function args passed to effect-polymorphic callees in XAO units.
pub fn xa_xao_eta_eval(expr: Val, shad: Val, funs: Val, globs: Val, stypes: Val, kstk: Val) -> Val {
    if pairp(expr).is_none() {
        xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        if symbolp(hd).is_none() {
            xa_xao_eta_eval(hd, shad, funs, globs, stypes, cons(vec![0, shad, None, args, None], kstk))
        } else {
            let hn = hd.to_string();
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
            } else if ((hn == "let") || (hn == "par-let")) {
                if (pairp(args).is_none() || pairp(tail(args)).is_none() || xa_proper_list_p(head(args)).is_none()) {
                    xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                } else {
                    let bnds = head(args);
                    let bnames = xa_o2_let_bnd_names(bnds, None);
                    let nshad = xa_sym_set_add_list(bnames, shad);
                    if bnds.is_none() {
                        xa_xao_eta_eval(head(tail(args)), nshad, funs, globs, stypes, cons(vec![2, hd, None, nshad, None, tail(tail(args))], kstk))
                    } else {
                        let b0 = head(bnds);
                        if (pairp(b0) && pairp(tail(b0))) {
                            xa_xao_eta_eval(nth(1, b0), shad, funs, globs, stypes, cons(vec![1, hd, None, head(b0), tail(bnds), shad, nshad, tail(args), None], kstk))
                        } else {
                            xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                        }
                    }
                }
            } else if (hn == "let*") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none() || xa_proper_list_p(head(args)).is_none()) {
                    xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                } else {
                    let bnds = head(args);
                    if bnds.is_none() {
                        xa_xao_eta_eval(head(tail(args)), shad, funs, globs, stypes, cons(vec![2, hd, None, shad, None, tail(tail(args))], kstk))
                    } else {
                        let b0 = head(bnds);
                        if (pairp(b0) && pairp(tail(b0))) {
                            xa_xao_eta_eval(nth(1, b0), shad, funs, globs, stypes, cons(vec![1, hd, None, head(b0), tail(bnds), shad, shad, tail(args), true], kstk))
                        } else {
                            xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                        }
                    }
                }
            } else if ((hn == "mv-let") || (hn == "bind")) {
                if (pairp(args).is_none() || pairp(tail(args)).is_none() || pairp(tail(tail(args))).is_none()) {
                    xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                } else {
                    let bvars = head(args);
                    let bnames = (if al_truthy(&(xa_proper_list_p(bvars))) { xa_xao_mv_bnd_names(bvars, None) } else { None });
                    let nshad = xa_sym_set_add_list(bnames, shad);
                    xa_xao_eta_eval(nth(1, args), shad, funs, globs, stypes, cons(vec![3, hd, bvars, nshad, tail(tail(args))], kstk))
                }
            } else if (hn == "lambda") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                } else {
                    let lh = xa_parse_lambda_hdr(args);
                    let nshad = xa_sym_set_add_list(nth(1, lh), shad);
                    let body = nth(4, lh);
                    let pfx = if al_truthy(&(nth(2, lh))) {
                        vec![hd, head(args), sym("->"), nth(3, lh)]
                    } else {
                        vec![hd, head(args)]
                    };
                    if body.is_none() {
                        xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                    } else {
                        xa_xao_eta_eval(head(body), nshad, funs, globs, stypes, cons(vec![4, pfx, nshad, None, tail(body)], kstk))
                    }
                }
            } else if (hn == "cond") {
                if args.is_none() {
                    xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                } else {
                    xa_xao_eta_cond_start(args, shad, None, funs, globs, stypes, kstk)
                }
            } else if (hn == "case") {
                if (pairp(args).is_none() || pairp(tail(args)).is_none()) {
                    xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                } else {
                    xa_xao_eta_eval(head(args), shad, funs, globs, stypes, cons(vec![6, hd, shad, tail(args)], kstk))
                }
            } else {
                let lowhn = string_downcase(hn);
                let args1 = (if (((lowhn == "funcall") || (lowhn == "__xa_b_funcall")) &&
                    (xa_sb_has_p(hn, shad)).is_none() &&
                    (xa_sb_has_p(lowhn, shad)).is_none() &&
                    pairp(args) &&
                    symbolp(head(args)) &&
                    (!head(args).is_none())) { {
                    let callee = head(args);
                    let cargs = tail(args);
                    let epmask = xa_xao_callee_eff_mask(callee.to_string(), xa_list_len(cargs), None, shad, stypes);
                    let wcallee = xa_xao_eta_wrap_fn(callee, shad, funs, globs);
                    let wcargs = if epmask.is_none() {
                        cargs
                    } else {
                        xa_xao_eta_wrap_call_args(cargs, epmask, shad, funs, globs, None)
                    };
                    cons(wcallee, wcargs)
                } } else { (if (((lowhn == "apply") || (lowhn == "__xa_b_apply")) &&
                    (xa_sb_has_p(hn, shad)).is_none() &&
                    (xa_sb_has_p(lowhn, shad)).is_none() &&
                    pairp(args) &&
                    pairp(tail(args)) &&
                    symbolp(head(args)) &&
                    (!head(args).is_none())) { {
                    let callee = head(args);
                    let cargs = tail(args);
                    let npos = (xa_list_len(cargs) - 1);
                    let epmask = if (npos > 0) {
                        xa_xao_callee_eff_mask(callee.to_string(), npos, true, shad, stypes)
                    } else {
                        None
                    };
                    let wcallee = xa_xao_eta_wrap_fn(callee, shad, funs, globs);
                    let wcargs = if epmask.is_none() {
                        cargs
                    } else {
                        xa_xao_eta_wrap_apply_args(cargs, npos, epmask, shad, funs, globs, None)
                    };
                    cons(wcallee, wcargs)
                } } else { {
                    let epmask = xa_xao_callee_eff_mask(hn, xa_list_len(args), None, shad, stypes);
                    if epmask.is_none() {
                        args
                    } else {
                        xa_xao_eta_wrap_call_args(args, epmask, shad, funs, globs, None)
                    }
                } }) });
                if args1.is_none() {
                    xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                } else {
                    xa_xao_eta_eval(head(args1), shad, funs, globs, stypes, cons(vec![0, shad, vec![hd], tail(args1), true], kstk))
                }
            }
        }
    }
}

/// Starts rewriting the next `cond` clause in `xa-xao-eta-eval`.
pub fn xa_xao_eta_cond_start(cls: Val, shad: Val, done: Val, funs: Val, globs: Val, stypes: Val, kstk: Val) -> Val {
    if cls.is_none() {
        xa_xao_eta_cont(cons(sym("cond"), reverse(done)), funs, globs, stypes, kstk)
    } else {
        let cl = head(cls);
        if (pairp(cl) && al_truthy(&(xa_proper_list_p(cl)))) {
            xa_xao_eta_eval(head(cl), shad, funs, globs, stypes, cons(vec![5, shad, done, tail(cls), None, tail(cl)], kstk))
        } else {
            xa_xao_eta_cond_start(tail(cls), shad, cons(cl, done), funs, globs, stypes, kstk)
        }
    }
}

/// Starts rewriting the next `case` clause body while leaving its datum keys untouched.
pub fn xa_xao_eta_case_start(hd: Val, scrut: Val, cls: Val, shad: Val, done: Val, funs: Val, globs: Val, stypes: Val, kstk: Val) -> Val {
    if cls.is_none() {
        xa_xao_eta_cont(cons(hd, cons(scrut, reverse(done))), funs, globs, stypes, kstk)
    } else {
        let cl = head(cls);
        if (pairp(cl) && pairp(tail(cl))) {
            xa_xao_eta_eval(nth(1, cl), shad, funs, globs, stypes, cons(vec![7, hd, scrut, shad, done, tail(cls), head(cl), None, tail(tail(cl))], kstk))
        } else {
            xa_xao_eta_case_start(hd, scrut, tail(cls), shad, cons(cl, done), funs, globs, stypes, kstk)
        }
    }
}

/// Continuation step for `xa-xao-eta-eval` rebuilding transformed expressions bottom-up.
pub fn xa_xao_eta_cont(val: Val, funs: Val, globs: Val, stypes: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let k = head(fr);
        if (k == 0) {
            let shad = nth(1, fr);
            let ndone = cons(val, nth(2, fr));
            let todo = nth(3, fr);
            if todo.is_none() {
                xa_xao_eta_cont(reverse(ndone), funs, globs, stypes, rem)
            } else {
                xa_xao_eta_eval(head(todo), shad, funs, globs, stypes, cons(vec![0, shad, ndone, tail(todo), nth(4, fr)], rem))
            }
        } else if (k == 1) {
            let hd = nth(1, fr);
            let bdone = cons(vec![nth(3, fr), val], nth(2, fr));
            let btodo = nth(4, fr);
            let isstar = nth(8, fr);
            let evalshad = if al_truthy(&(isstar)) {
                xa_sym_set_add_list(xa_o2_let_bnd_names(vec![vec![nth(3, fr), None]], None), nth(5, fr))
            } else {
                nth(5, fr)
            };
            let nshad = (if al_truthy(&(isstar)) { evalshad } else { nth(6, fr) });
            let body = nth(7, fr);
            if btodo.is_none() {
                xa_xao_eta_eval(head(body), nshad, funs, globs, stypes, cons(vec![2, hd, reverse(bdone), nshad, None, tail(body)], rem))
            } else {
                let b0 = head(btodo);
                if (pairp(b0) && pairp(tail(b0))) {
                    xa_xao_eta_eval(nth(1, b0), evalshad, funs, globs, stypes, cons(vec![1, hd, bdone, head(b0), tail(btodo), evalshad, nshad, body, isstar], rem))
                } else {
                    xa_xao_eta_cont(cons(hd, cons(reverse(bdone), body)), funs, globs, stypes, rem)
                }
            }
        } else if (k == 2) {
            let ndone = cons(val, nth(4, fr));
            let todo = nth(5, fr);
            if todo.is_none() {
                xa_xao_eta_cont(cons(nth(1, fr), cons(nth(2, fr), reverse(ndone))), funs, globs, stypes, rem)
            } else {
                xa_xao_eta_eval(head(todo), nth(3, fr), funs, globs, stypes, cons(vec![2, nth(1, fr), nth(2, fr), nth(3, fr), ndone, tail(todo)], rem))
            }
        } else if (k == 3) {
            let body = nth(4, fr);
            xa_xao_eta_eval(head(body), nth(3, fr), funs, globs, stypes, cons(vec![4, vec![nth(1, fr), nth(2, fr), val], nth(3, fr), None, tail(body)], rem))
        } else if (k == 4) {
            let ndone = cons(val, nth(3, fr));
            let todo = nth(4, fr);
            if todo.is_none() {
                xa_xao_eta_cont(xa_append_fast(nth(1, fr), reverse(ndone)), funs, globs, stypes, rem)
            } else {
                xa_xao_eta_eval(head(todo), nth(2, fr), funs, globs, stypes, cons(vec![4, nth(1, fr), nth(2, fr), ndone, tail(todo)], rem))
            }
        } else if (k == 5) {
            let ndone = cons(val, nth(4, fr));
            let todo = nth(5, fr);
            if todo.is_none() {
                xa_xao_eta_cond_start(nth(3, fr), nth(1, fr), cons(reverse(ndone), nth(2, fr)), funs, globs, stypes, rem)
            } else {
                xa_xao_eta_eval(head(todo), nth(1, fr), funs, globs, stypes, cons(vec![5, nth(1, fr), nth(2, fr), nth(3, fr), ndone, tail(todo)], rem))
            }
        } else if (k == 6) {
            xa_xao_eta_case_start(nth(1, fr), val, nth(3, fr), nth(2, fr), None, funs, globs, stypes, rem)
        } else {
            let ndone = cons(val, nth(7, fr));
            let todo = nth(8, fr);
            if todo.is_none() {
                xa_xao_eta_case_start(nth(1, fr), nth(2, fr), nth(5, fr), nth(3, fr), cons(cons(nth(6, fr), reverse(ndone)), nth(4, fr)), funs, globs, stypes, rem)
            } else {
                xa_xao_eta_eval(head(todo), nth(3, fr), funs, globs, stypes, cons(
                    vec![7, nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), nth(5, fr), nth(6, fr), ndone, tail(todo)],
                    rem
                ))
            }
        }
    }
}

/// Rewrites a list of expressions under lexical shadow set `shad` via `xa-xao-eta-eval`.
pub fn xa_xao_eta_expr_list(exprs: Val, shad: Val, funs: Val, globs: Val, stypes: Val, acc: Val) -> Val {
    if exprs.is_none() {
        reverse(acc)
    } else {
        xa_xao_eta_expr_list(tail(exprs), shad, funs, globs, stypes, cons(xa_xao_eta_eval(head(exprs), shad, funs, globs, stypes, None), acc))
    }
}

/// Applies `xa-xao-eta-expr-list` across every local function body in `names`.
pub fn xa_xao_eta_funs_loop(names: Val, funs: Val, globs: Val, stypes: Val, nfuns: Val) -> Val {
    if names.is_none() {
        nfuns
    } else {
        let fn_ = head(names);
        let frec = xa_sb_get_val(fn_, funs);
        if (frec.is_none() || (nth(3, frec)).is_none()) {
            xa_xao_eta_funs_loop(tail(names), funs, globs, stypes, nfuns)
        } else {
            let shad = xa_sym_set_add_list(nth(2, frec), None);
            let nbody = xa_xao_eta_expr_list(nth(3, frec), shad, funs, globs, stypes, None);
            let nrec = vec![nth(0, frec), nth(1, frec), nth(2, frec), nbody];
            xa_xao_eta_funs_loop(tail(names), funs, globs, stypes, xa_sb_put(fn_, nrec, nfuns))
        }
    }
}

/// Eta-wraps direct effectful function arguments passed to effect-polymorphic callees in an XAO module so cross-unit linking emits `xfn:` instead of `xclo:`.
pub fn xa_xao_eta_wrap_effpoly_mod(mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let stypes = (if tt.is_none() { None } else { head(tail(tt)) });
    if stypes.is_none() {
        mod_
    } else {
        let funs = xa_cmod_xcmfuns(mod_);
        let globs = xa_cmod_xcmglobs(mod_);
        let nfuns = xa_xao_eta_funs_loop(xa_cmod_xcmfunord(mod_), funs, globs, stypes, funs);
        let ntops = xa_xao_eta_expr_list(xa_cmod_xcmtops(mod_), None, funs, globs, stypes, None);
        xa_cmod_upd(mod_, _funs, nfuns, _tops, ntops)
    }
}

/// Find a user definition owned by the embedded parser/stdlib, not merely a name sharing its prefix.
pub fn xa_xao_std_conflict(std: Val, defs: Val) -> Val {
    if std.is_none() {
        None
    } else {
        let f = head(std);
        if (pairp(f) && pairp(tail(f)) && symbolp(nth(1, f))) {
            let nm = string_downcase((nth(1, f)).to_string());
            if (al_truthy(&(xa_prep_std_name_p(nm))) && al_truthy(&(xa_sb_has_p(nm, defs)))) {
                nm
            } else {
                xa_xao_std_conflict(tail(std), defs)
            }
        } else {
            xa_xao_std_conflict(tail(std), defs)
        }
    }
}

/// Reject private embedded helpers in user units (after struct/data expansion). A unit that carries the complete
/// self-hosted stdlib may supply its xa-std-* names; other compiler modules can still use unrelated xa-std-* names.
pub fn xa_xao_chk_reserved_defs(forms: Val) -> Val {
    if xa_xao_has_xa_def_p(forms).is_none() {
        true
    } else {
        let defs = xa_prep_user_std_defs(forms, None);
        let std = xa_std_embedded_forms();
        let pdef = xa_prep_first_private_def(forms, xa_prep_std_private_names(std, None));
        let conflict = (if defs.is_none() { None } else { xa_xao_std_conflict(std, defs) });
        if al_truthy(&(pdef)) {
            panic!("{}", concat("Reserved internal name: ", pdef));
        } else if (al_truthy(&(conflict)) && al_truthy(&(xa_prep_std_missing(std, defs)))) {
            panic!("{}", concat("Reserved internal name: ", conflict));
        } else {
            true
        }
    }
}

/// Cheap pre-filter for `xa-xao-chk-reserved-defs`: does any top-level definition name start with `xa-`?
pub fn xa_xao_has_xa_def_p(forms: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let f = head(forms);
        let nm = if (pairp(f) &&
                symbolp(head(f)) &&
                pairp(tail(f)) &&
                al_truthy(&(xa_prep_def_head_p(string_downcase(head(f).to_string()))))) {
            xa_def_hdr_name(nth(1, f))
        } else {
            None
        };
        let ns = (if nm.is_none() { "" } else { string_downcase(nm.to_string()) });
        if ((ns.len() >= 3) &&
            ((&ns[0..3] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-")) {
            true
        } else {
            xa_xao_has_xa_def_p(tail(forms))
        }
    }
}

/// Validate that every entry of an XAO externs alist is a well-formed `(name . arity|mask-spec)` pair.
pub fn xa_xao_chk_extalist(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        panic!("{}", "Malformed XAO externs list");
    } else {
        let e = head(xs);
        if (!pairp(e)) {
            panic!("{}", "Malformed XAO externs entry");
        } else {
            let k = head(e);
            let v = tail(e);
            let kok = ((symbolp(k) && (!k.is_none())) || stringp(k));
            let vok = (if numberp(v) { true } else { (if (pairp(v) && numberp(head(v))) { {
                let r = tail(v);
                (numberp(r) || (pairp(r) && (numberp(head(r)) && numberp(tail(r)))))
            } } else { None }) });
            if (al_truthy(&(kok)) && al_truthy(&(vok))) {
                xa_xao_chk_extalist(tail(xs))
            } else {
                panic!("{}", "Malformed XAO externs entry");
            }
        }
    }
}

/// Validate a linker `(__xa_data_base "name" base)` pin: a nonempty type name and a fixnum base on the ADT tag grid
/// (1000 + 64 * h, 0 <= h < 100000) that `xa-data-alloc-base-loop` could have produced.
pub fn xa_xao_dbase_pin_ok_p(m: Val) -> Val {
    if pairp(tail(m)) {
        if pairp(tail(tail(m))) {
            if tail(tail(tail(m))).is_none() {
                if stringp(nth(1, m)) {
                    if ((nth(1, m)).len() > 0) {
                        if numberp(nth(2, m)) {
                            if al_truthy(&(xa_fixnum_fits(nth(2, m)))) {
                                ((nth(2, m) >= 1000) && ((nth(2, m) < 6401000) && (al_mod((nth(2, m) - 1000), 64) == 0)))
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

/// Validate that every XAO interface item is a well-formed `(xif-meta ...)`, `(xif-sig ...)`, or `(xif-ustd "name")` tuple.
pub fn xa_xao_chk_ifitems(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        panic!("{}", "Malformed XAO interface items");
    } else {
        let it = head(xs);
        if al_truthy(&(xa_xif_item_kind_p(it, "xif-meta"))) {
            if (pairp(tail(it)) &&
                tail(tail(it)).is_none() &&
                al_truthy(&({
                    let m = nth(1, it);
                    if pairp(m) {
                        if symbolp(head(m)) {
                            {
                                let mh = string_downcase(head(m).to_string());
                                if (mh == "__xa_struct_meta") {
                                    true
                                } else {
                                    if (mh == "__xa_data_meta") {
                                        true
                                    } else {
                                        al_or(
                                            (if (mh == "__xa_data_base") { xa_xao_dbase_pin_ok_p(m) } else { None }),
                                            || al_or(
                                                (if (mh == "__xa_type_meta") { xa_ta_valid_meta_p(m) } else { None }),
                                                || al_or(
                                                    (if (mh == "__xa_mod_meta") { xa_mod_valid_meta_p(m) } else { None }),
                                                    || if al_truthy(&(xa_str_in(mh, "__xa_trait_meta", "__xa_impl_meta"))) {
                                                        xa_tr_valid_meta_p(m)
                                                    } else {
                                                        None
                                                    }
                                                )
                                            )
                                        )
                                    }
                                }
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }))) {
                xa_xao_chk_ifitems(tail(xs))
            } else {
                panic!("{}", "Malformed XAO interface meta item");
            }
        } else if al_truthy(&(xa_xif_item_kind_p(it, "xif-sig"))) {
            if (pairp(tail(it)) &&
                pairp(tail(tail(it))) &&
                pairp(tail(tail(tail(it)))) &&
                tail(tail(tail(tail(it)))).is_none() &&
                stringp(nth(1, it)) &&
                numberp(nth(2, it)) &&
                al_truthy(&({
                    let st = nth(3, it);
                    if pairp(st) {
                        if symbolp(head(st)) {
                            if al_truthy(&({
                                    let sh = string_downcase(head(st).to_string());
                                    ((sh == "def") || (sh == "defun"))
                                })) {
                                if pairp(tail(st)) {
                                    if pairp(tail(tail(st))) {
                                        {
                                            let hdn = xa_def_hdr_name(nth(1, st));
                                            (symbolp(hdn) && (string_downcase(hdn.to_string()) == string_downcase(nth(1, it))))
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
                }))) {
                xa_xao_chk_ifitems(tail(xs))
            } else {
                panic!("{}", "Malformed XAO interface sig item");
            }
        } else if al_truthy(&(xa_xif_item_kind_p(it, "xif-ustd"))) {
            if (pairp(tail(it)) && tail(tail(it)).is_none() && stringp(nth(1, it)) && ((nth(1, it)).len() > 0)) {
                xa_xao_chk_ifitems(tail(xs))
            } else {
                panic!("{}", "Malformed XAO interface ustd item");
            }
        } else {
            panic!("{}", "Unknown XAO interface item");
        }
    }
}

/// Validate and unpack `(externs-alist [interface-items])`, failing closed on trailing forms or malformed items.
pub fn xa_xao_unpack_extforms(extforms: Val) -> Val {
    if extforms.is_none() {
        cons(None, None)
    } else if (!pairp(extforms)) {
        panic!("{}", "Malformed XAO extforms");
    } else if tail(extforms).is_none() {
        let _ok = xa_xao_chk_extalist(head(extforms));
        cons(head(extforms), None)
    } else if (pairp(tail(extforms)) && tail(tail(extforms)).is_none()) {
        let _ok1 = xa_xao_chk_extalist(head(extforms));
        let _ok2 = xa_xao_chk_ifitems(head(tail(extforms)));
        cons(head(extforms), head(tail(extforms)))
    } else {
        panic!("{}", "Malformed XAO extforms: unexpected trailing forms");
    }
}

/// Format AArch64 `(tag offset sym)` relocations as `XAO1` text lines.
pub fn xa_xao_fmt_rels_a64(rels: Val, acc: Val) -> Val {
    if rels.is_none() {
        acc
    } else {
        let r = head(rels);
        let ln = xa_cat5(nth(0, r), " ", (nth(1, r)).to_string(), " ", concat(xa_xao_esc(nth(2, r)), "\n"));
        xa_xao_fmt_rels_a64(tail(rels), cons(ln, acc))
    }
}

/// Serialize an AArch64 compiled object (with `ARCH aarch64` header) into `XAO1` text format.
pub fn xa_xao_format_a64(objid: Val, initsym: Val, tres: Val, gres: Val, mres: Val, cres: Val, expnames: Val, mod_: Val, user_text_end: Val) -> Val {
    let a0 = cons(xa_cat3("XAO1 ", objid, "\n"), None);
    let a0a = cons("ARCH aarch64\n", a0);
    let a1 = cons(xa_cat3("INIT ", initsym, "\n"), a0a);
    let a2 = cons(xa_cat3("TEXT_LEN ", head(tres).to_string(), "\n"), a1);
    let a3 = cons(xa_cat3("TEXT_HEX ", nth(1, tres), "\n"), a2);
    let a4 = xa_xao_fmt_defs("TEXT_DEF", nth(2, tres), a3);
    let a5 = xa_xao_fmt_rels_a64(nth(3, tres), a4);
    let a6 = cons(xa_cat3("GDATA_LEN ", head(gres).to_string(), "\n"), a5);
    let a7 = cons(xa_cat3("GDATA_HEX ", nth(1, gres), "\n"), a6);
    let a8 = xa_xao_fmt_defs("GDATA_DEF", nth(2, gres), a7);
    let a8b = cons(xa_cat3("MDATA_LEN ", head(mres).to_string(), "\n"), a8);
    let a8c = cons(xa_cat3("MDATA_HEX ", nth(1, mres), "\n"), a8b);
    let a8d = xa_xao_fmt_defs("MDATA_DEF", nth(2, mres), a8c);
    let a9 = cons(xa_cat3("CDATA_LEN ", head(cres).to_string(), "\n"), a8d);
    let a10 = cons(xa_cat3("CDATA_HEX ", nth(1, cres), "\n"), a9);
    let a11 = xa_xao_fmt_defs("CDATA_DEF", nth(2, cres), a10);
    let a12 = xa_xao_fmt_rels("CDATA_REL64", nth(3, cres), a11);
    let a13 = xa_xao_fmt_exports(expnames, mod_, a12);
    let a13b = xa_xao_fmt_btbl_funs(xa_cmod_xcmfunord(mod_), mod_, a13);
    let a13c = xa_xao_fmt_btbl_lams(xa_cmod_xcmdata(mod_), mod_, a13b);
    let a13d = xa_xao_fmt_user_text_end(user_text_end, a13c);
    let pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(mod_), xa_cmod_xcmlocals(mod_), None);
    let __th_1 = a13d;
    let __th_2 = xa_xao_fmt_uniq_exports(pubs, xa_cmod_utbl(mod_), __th_1);
    let __th_3 = xa_xao_fmt_uniq_checked(mod_, __th_2);
    let __th_4 = xa_xao_fmt_cap_exports(pubs, mod_, __th_3);
    let __th_5 = xa_xao_fmt_cap_checked(mod_, __th_4);
    let __th_6 = xa_xao_fmt_glob_flag(mod_, " ?xe ", "EFF_ESCAPE 1\n", __th_5);
    let __th_7 = xa_xao_fmt_glob_flag(mod_, " ?xi ", "PURE_IND_CALL 1\n", __th_6);
    let __th_8 = cons("END\n", __th_7);
    xa_join_rev(__th_8)
}

/// Extract the declared return counts (including single-value `-> T`) from sibling `xif-sig` interface stubs (expanding
/// `alias-metas` first) so AIR lowering knows extern arities; a stub without `->` records nothing (its count stays unknown).
pub fn xa_xao_a64_mv_ret_map(items: Val, alias_metas: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let it = head(items);
        if al_truthy(&(xa_xif_item_kind_p(it, "xif-sig"))) {
            let nm = string_downcase(nth(1, it));
            let stub0 = nth(3, it);
            let stub = if alias_metas.is_none() {
                stub0
            } else {
                {
                    let ex = xa_expand_type_aliases_if(vec![stub0], alias_metas);
                    if pairp(ex) {
                        head(ex)
                    } else {
                        stub0
                    }
                }
            };
            let sig = xa_split_defun_sig(tail(tail(tail(stub))));
            let rawret = (if al_truthy(&(head(sig))) { nth(1, sig) } else { None });
            let rc = (if al_truthy(&(head(sig))) { xa_air_l_ret_count_from_type(rawret) } else { 1 });
            let sname = if (pairp(tail(stub)) && symbolp(nth(1, stub))) {
                string_downcase((nth(1, stub)).to_string())
            } else {
                nm
            };
            let acc1 = (if al_truthy(&(head(sig))) { xa_sb_put(nm, rc, acc) } else { acc });
            let acc2 = (if (al_truthy(&(head(sig))) && (!(sname == nm))) { xa_sb_put(sname, rc, acc1) } else { acc1 });
            xa_xao_a64_mv_ret_map(tail(items), alias_metas, acc2)
        } else {
            xa_xao_a64_mv_ret_map(tail(items), alias_metas, acc)
        }
    }
}

/// Build the extern `(arity retcnt capmask)` signature table consumed by AIR lowering. An extern without a declared
/// return count (an untyped sibling whose inferred `values` arity is not exported) is dynamic (-1): its callers receive
/// through the MV marker exactly as for `funcall`, so a cross-unit `bind` sees every value a whole-program build does.
pub fn xa_xao_a64_ext_sigs_loop(extlist: Val, local_set: Val, mv_ret_map: Val, acc: Val) -> Val {
    if extlist.is_none() {
        acc
    } else {
        let ent = head(extlist);
        let sym_2 = head(ent);
        let raw = tail(ent);
        let ar = (if pairp(raw) { head(raw) } else { raw });
        let rest = (if pairp(raw) { tail(raw) } else { 0 });
        let cmask0 = (if pairp(rest) { tail(rest) } else { 0 });
        let cmask = (if numberp(cmask0) { cmask0 } else { 0 });
        let nm = xa_xao_ext_name(sym_2);
        if (!(xa_sb_get(nm, local_set)).is_none()) {
            xa_xao_a64_ext_sigs_loop(tail(extlist), local_set, mv_ret_map, acc)
        } else {
            let mvh = xa_sb_get(nm, mv_ret_map);
            let rc = (if mvh.is_none() { -1 } else { tail(mvh) });
            xa_xao_a64_ext_sigs_loop(tail(extlist), local_set, mv_ret_map, xa_sb_put(nm, vec![ar, rc, cmask], acc))
        }
    }
}

/// Map external sibling function names to their cross-object `xfn:<name>` and `xclo:<name>` labels.
pub fn xa_xao_a64_ext_lbls_loop(extlist: Val, local_set: Val, acc: Val) -> Val {
    if extlist.is_none() {
        acc
    } else {
        let ent = head(extlist);
        let sym_2 = head(ent);
        let raw = tail(ent);
        let ar = (if pairp(raw) { head(raw) } else { raw });
        let nm = xa_xao_ext_name(sym_2);
        if (!(xa_sb_get(nm, local_set)).is_none()) {
            xa_xao_a64_ext_lbls_loop(tail(extlist), local_set, acc)
        } else {
            xa_xao_a64_ext_lbls_loop(tail(extlist), local_set, xa_sb_put(nm, vec![concat("xfn:", nm), concat("xclo:", nm), ar], acc))
        }
    }
}

/// Overlay local module function labels on top of the extern label map so local definitions shadow externs.
pub fn xa_xao_a64_overlay_map<Tk, Tv>(keys: Vec<Tk>, src: HashMap<Tk, Tv>, dst: HashMap<Tk, Tv>) -> HashMap<Tk, Tv> {
    if keys.is_none() {
        dst
    } else {
        let k = head(keys);
        let h = xa_sb_get(k, src);
        xa_xao_a64_overlay_map(tail(keys), src, (if h.is_none() { dst } else { xa_sb_put(k, tail(h), dst) }))
    }
}

/// Emit AArch64 branch trampolines for the five runtime-to-stdlib hooks when building the stdlib object.
pub fn xa_xao_opt_hooks_a64(local_set: Val, force_2: Val) -> Val {
    if (!(al_truthy(&(force_2)) || (!(xa_sb_get("xa-std-parse-lisp", local_set)).is_none()))) {
        None
    } else {
        vec![
            vec![sym("lbl"), "xfn___xa_parse_lisp"],
            vec![sym("b"), "xfn:xa-std-parse-lisp"],
            vec![sym("lbl"), "xfn___xa_format_sexp"],
            vec![sym("b"), "xfn:xa-std-format-sexp"],
            vec![sym("lbl"), "xfn___xa_format_program"],
            vec![sym("b"), "xfn:xa-std-format-program"],
            vec![sym("lbl"), "xfn___xa_sort_keys"],
            vec![sym("b"), "xfn:xa-std-sort-keys"],
            vec![sym("lbl"), "xfn___xa_f64_parse"],
            vec![sym("b"), "xfn:xa-std-f64-parse"]
        ]
    }
}

/// Compile one AArch64 incremental module through AIR lowering and AArch64 codegen into `XAO1` or `XAO7`.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_a64_core_fmt(forms0: Val, objid: Val, extalist: Val, forcehooks: Val, ifitems: Val, xao7_p: Val, xme_p: Val) -> Val {
    let ifm = xa_xif_pick_item_metas(ifitems, None);
    let unit = (if al_truthy(&(xme_p)) { xa_mod_xao_privmeta(forms0) } else { cons(forms0, None) });
    let mforms = xa_expand_program_if(head(unit), ifm);
    let privmap = xa_mod_unit_privmap(head(unit), ifm, tail(unit));
    let _pchk = xa_check_pure_syntax(mforms);
    let no_tc = xa_cli_no_typecheck_p();
    let strict_tc = (if (objid == "std_") { None } else { xa_cli_strict_types_p() });
    let mod0a = xa_cmod_new();
    let mod0b = if (al_truthy(&(no_tc)) || al_truthy(&(strict_tc))) {
        xa_cmod_upd(mod0a, _o2, vec![None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
    } else {
        mod0a
    };
    let mod0 = xa_cmod_upd(mod0b, _objpfx, objid);
    let mod0e = xa_xao_seed_externs(extalist, mod0);
    let mod1a = xa_xif_scan_unit(mforms, objid, ifitems, ifm, privmap, mod0e);
    let mod1 = xa_rstl_lower_cmod(
        if (!(xa_sb_get("xa-std-proper-list-p", xa_cmod_xcmfuns(mod1a))).is_none()) {
            mod1a
        } else {
            xa_xao_seed_externs(vec![cons("xa-std-proper-list-p", 1)], mod1a)
        }
    );
    let mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, None));
    let mod1s0 = xa_shake_mod(xa_trm_keep_impls(mod1u), None);
    let mod1s = if al_eq(xa_cmod_xcmfunord(mod1s0), xa_cmod_xcmfunord(mod1u)) {
        mod1s0
    } else {
        xa_check_fn_caps_mod(mod1s0, None)
    };
    let mod1f = xa_infer_fixparams(mod1s);
    let mod1ty = xa_xao_eta_wrap_effpoly_mod(xa_infer_types_mod(mod1f));
    let local_set = xa_build_name_set(xa_cmod_xcmfunord(mod1ty), None);
    let extalist1 = if (!(xa_sb_get("xa-std-proper-list-p", local_set)).is_none()) {
        extalist
    } else {
        cons(cons("xa-std-proper-list-p", 1), extalist)
    };
    let alias_metas = xa_append_fast(ifm, xa_ta_own_metas(mforms, ifm));
    let mv_ret_map = xa_xao_a64_mv_ret_map(ifitems, alias_metas, HashMap::new());
    let ext_sigs = xa_xao_a64_ext_sigs_loop(extalist1, local_set, mv_ret_map, HashMap::new());
    let fn_lbl_map_ext = xa_xao_a64_ext_lbls_loop(extalist1, local_set, HashMap::new());
    let top_fn = xa_air_pick_top_fn_pfx(xa_cmod_xcmfuns(mod1ty), fn_lbl_map_ext, concat("xa_top_", objid), 0);
    let lr = xa_air_l_lower_mod_cmod_opts(mod1ty, top_fn, vec![concat("xao_", objid), true, ext_sigs]);
    let hmod = (if al_truthy(&(xa_air_err_p(lr))) { panic!("{}", tail(lr)) } else { tail(lr) });
    let hfuncs0 = xa_air_mod_funcs(hmod);
    let mod_data = xa_air_mod_data(hmod);
    let fn_lbl_map_loc = xa_air_build_fn_lbl_map(mod1ty, top_fn);
    let fn_lbl_map0 = xa_xao_a64_overlay_map(map_keys(fn_lbl_map_loc), fn_lbl_map_loc, fn_lbl_map_ext);
    let fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs0, fn_lbl_map0, objid, 0);
    let lam_dacc = xa_air_emit_lam_clos_loop(hfuncs0, fn_lbl_map, top_fn, xa_cmod_xcmfuns(mod1ty), xa_cmod_xcmdata(mod1ty));
    let cmod0b = xa_be_a64_cmod_set_data(mod1ty, lam_dacc);
    let data_map = xa_be_a64_build_data_map_loop(mod_data, HashMap::new());
    let lmod = xa_air_opt_compile_hmod(None, hmod);
    let lfuncs = xa_air_mod_funcs(lmod);
    let f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None);
    let u_res = xa_be_a64_compile_mod_loop_opts(head(f_sp), fn_lbl_map, data_map, cmod0b, None, None, None);
    let u_pl = (if al_truthy(&(xa_air_err_p(u_res))) { panic!("{}", tail(u_res)) } else { tail(u_res) });
    let u_irs = nth(0, u_pl);
    let cmod0c1 = xa_be_a64_cmod_reset_code(nth(1, u_pl));
    let t_res = if tail(f_sp).is_none() {
        xa_air_ok(vec![None, cmod0c1])
    } else {
        xa_be_a64_compile_mod_loop_opts(tail(f_sp), fn_lbl_map, data_map, cmod0c1, None, None, None)
    };
    let t_pl = (if al_truthy(&(xa_air_err_p(t_res))) { panic!("{}", tail(t_res)) } else { tail(t_res) });
    let t_irs = nth(0, t_pl);
    let cmod0c = xa_be_a64_cmod_reset_code(nth(1, t_pl));
    let hook_ir = xa_xao_opt_hooks_a64(local_set, forcehooks);
    let initlbl = concat("xa_init_", objid);
    let ipr = xa_be_a64_init_program_ir_as(initlbl, true, cmod0c, top_fn, fn_lbl_map);
    let mod5 = head(ipr);
    let init_ir = tail(ipr);
    let bt_end_lbl = concat(objid, "xbt_end");
    let code_forms = reverse(
        xa_rev_prepend(
            init_ir,
            xa_rev_prepend(
                hook_ir,
                xa_be_a64_flatten_irs(t_irs, cons(vec![sym("lbl"), bt_end_lbl], xa_be_a64_flatten_irs(u_irs, None)))
            )
        )
    );
    let tres0 = if al_truthy(&(xao7_p)) {
        xa_be_a64_enc_text_xao_bin(code_forms)
    } else {
        xa_be_a64_enc_text_xao(code_forms)
    };
    let ute_pr = xa_xao_extract_user_text_end(nth(2, tres0), bt_end_lbl, None);
    let user_text_end = head(ute_pr);
    let tres = vec![nth(0, tres0), nth(1, tres0), tail(ute_pr), nth(3, tres0)];
    let g2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(mod5)), mod5, None);
    let g3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod5)), mod5, g2);
    let g4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(mod5)), mod5, g3);
    let ga = xa_be_a64_x86data_to_a64_loop(reverse(g4), None);
    let gres = (if al_truthy(&(xao7_p)) { xa_be_a64_enc_data_xao_bin(ga) } else { xa_be_a64_enc_data_xao(ga) });
    let m1 = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod5)), mod5, None);
    let ma = xa_be_a64_x86data_to_a64_loop(reverse(m1), None);
    let mres = (if al_truthy(&(xao7_p)) { xa_be_a64_enc_data_xao_bin(ma) } else { xa_be_a64_enc_data_xao(ma) });
    let c1 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(mod5)), mod5, None);
    let c2 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(mod5)), mod5, c1);
    let c3 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(mod5)), mod5, c2);
    let c4 = xa_rev_prepend(reverse(xa_cmod_xcmdata(mod5)), c3);
    let c5 = xa_emit_data_fnclos(xa_cmod_xcmfunord(mod5), mod5, c4);
    let ca = xa_be_a64_x86data_to_a64_loop(reverse(c5), None);
    let cres = (if al_truthy(&(xao7_p)) { xa_be_a64_enc_data_xao_bin(ca) } else { xa_be_a64_enc_data_xao(ca) });
    let expnames = xa_export_names_for(mod5);
    if al_truthy(&(xao7_p)) {
        xa_xao7_format(objid, initlbl, None, tres, gres, mres, cres, expnames, mod5, true, user_text_end)
    } else {
        xa_xao_format_a64(objid, initlbl, tres, gres, mres, cres, expnames, mod5, user_text_end)
    }
}

/// Compile one AArch64 module into `XAO1` text format.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_a64_core(forms0: Val, objid: Val, extalist: Val, forcehooks: Val, ifitems: Val) -> Val {
    xa_compile_xao_a64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, None, None)
}

/// Compile one AArch64 module into `XAO7` binary format.
// !caps: (!jit !io !try)
pub fn xa_compile_xao7_a64_core(forms0: Val, objid: Val, extalist: Val, forcehooks: Val, ifitems: Val) -> Val {
    xa_compile_xao_a64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, true, None)
}

/// Compile the AIR-based AArch64 runtime (with trampolines and JIT symtab) into `_runtime` `XAO1` or `XAO7`.
pub fn xa_compile_rt_xao_a64_fmt(xao7_p: Val) -> Val {
    let rt_pr = xa_air_rt_full_mod_and_lbl_map("aarch64");
    let rt_mod = head(rt_pr);
    let rt_fn_lbl_map = tail(rt_pr);
    let cmod0 = xa_cmod_upd(xa_cmod_new(), _objpfx, "_rt_");
    let rt_res = xa_be_a64_compile_mod_par_opts(rt_mod, rt_fn_lbl_map, cmod0, None, true, None, None);
    let rt_pl = (if al_truthy(&(xa_air_err_p(rt_res))) { panic!("{}", tail(rt_res)) } else { tail(rt_res) });
    let rt_irs = nth(0, rt_pl);
    let cmod1 = xa_be_a64_cmod_reset_code(nth(1, rt_pl));
    let rt_code = reverse(xa_be_a64_flatten_irs(rt_irs, xa_rev_prepend(xa_be_a64_trampoline_ir(), None)));
    let bclo_refs = map_keys(xa_air_rt_bclo_table());
    let extra_c = xa_be_a64_x86data_to_a64_loop(
        reverse(
            xa_rev_prepend(
                reverse(xa_cmod_xcmdata(cmod1)),
                xa_emit_data_strs(reverse(xa_cmod_xcmstrord(cmod1)), cmod1, None)
            )
        ),
        None
    );
    let rt_data0 = xa_append_fast(xa_be_a64_rt_data_for_opts(bclo_refs, None), extra_c);
    let def_lbls = {
        let __th_1 = xa_sb_put("xa_bss_base", true, HashMap::new());
        let __th_2 = xa_be_a64_collect_lbls_into(rt_code, __th_1);
        xa_be_a64_collect_lbls_into(rt_data0, __th_2)
    };
    let jit_syms = xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_fn_lbl_map), def_lbls, None);
    let rt_data = xa_append_fast(xa_be_a64_rt_data_for_opts(bclo_refs, jit_syms), extra_c);
    let tres = if al_truthy(&(xao7_p)) {
        xa_be_a64_enc_text_xao_bin(rt_code)
    } else {
        xa_be_a64_enc_text_xao(rt_code)
    };
    let gres = vec![0, "", None, None];
    let mres = vec![0, "", None, None];
    let cres = if al_truthy(&(xao7_p)) {
        xa_be_a64_enc_data_xao_bin(rt_data)
    } else {
        xa_be_a64_enc_data_xao(rt_data)
    };
    if al_truthy(&(xao7_p)) {
        xa_xao7_format("_runtime", None, true, tres, gres, mres, cres, None, xa_cmod_new(), true, 0)
    } else {
        xa_xao_format_a64("_runtime", "NONE", tres, gres, mres, cres, None, xa_cmod_new(), 0)
    }
}

/// Compile the AArch64 runtime into `XAO1` text format.
pub fn xa_compile_rt_xao_a64() -> Val {
    xa_compile_rt_xao_a64_fmt(None)
}

/// Compile the AArch64 runtime into `XAO7` binary format.
pub fn xa_compile_rt_xao7_a64() -> Val {
    xa_compile_rt_xao_a64_fmt(true)
}

/// Compile the embedded standard library for AArch64 into a `std_` `XAO1` object.
// !caps: (!jit !io !try)
pub fn xa_compile_stdlib_xao_a64() -> Val {
    xa_compile_xao_a64_core(xa_std_embedded_forms(), "std_", None, true, None)
}

/// Compile the embedded standard library for AArch64 into a `std_` `XAO7` object.
// !caps: (!jit !io !try)
pub fn xa_compile_stdlib_xao7_a64() -> Val {
    xa_compile_xao7_a64_core(xa_std_embedded_forms(), "std_", None, true, None)
}

/// Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO1` object.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_a64(forms: Val, objid: Val, extforms: Val) -> Val {
    let u = xa_xao_unpack_extforms(extforms);
    xa_compile_xao_a64_core(forms, objid, head(u), None, tail(u))
}

/// Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO7` object.
// !caps: (!jit !io !try)
pub fn xa_compile_xao7_a64(forms: Val, objid: Val, extforms: Val) -> Val {
    let u = xa_xao_unpack_extforms(extforms);
    xa_compile_xao7_a64_core(forms, objid, head(u), None, tail(u))
}

/// Emit the stdlib runtime-bridge hook trampolines (`xfn___xa_*` -> `xfn:xa-std-*`) for an x86-64 AIR XAO unit
/// when forced (the `std_` module) or when the unit itself defines `xa-std-parse-lisp`.
pub fn xa_xao_opt_hooks_air_x64(local_set: Val, force_2: Val) -> Val {
    if (!(al_truthy(&(force_2)) || (!(xa_sb_get("xa-std-parse-lisp", local_set)).is_none()))) {
        None
    } else {
        reverse(
            xa_asm(
                None,
                label("xfn___xa_parse_lisp"),
                jmp("xfn:xa-std-parse-lisp"),
                label("xfn___xa_format_sexp"),
                jmp("xfn:xa-std-format-sexp"),
                label("xfn___xa_format_program"),
                jmp("xfn:xa-std-format-program"),
                label("xfn___xa_sort_keys"),
                jmp("xfn:xa-std-sort-keys"),
                label("xfn___xa_f64_parse"),
                jmp("xfn:xa-std-f64-parse")
            )
        )
    }
}

/// Peephole each per-function x86-64 IR list and prepend it (reversed) onto one flat XAO text accumulator.
pub fn xa_air_xao_x64_flatten_irs(irs: Val, mod_: Val, acc: Val) -> Val {
    if irs.is_none() {
        acc
    } else {
        let opt = xa_peephole_for_mod(head(irs), mod_);
        xa_air_xao_x64_flatten_irs(tail(irs), mod_, xa_rev_prepend(opt, acc))
    }
}

/// Emit pre-interned `(weight qid . datum)` quotes in order as straight-line `xq_*` slot stores onto a reverse IR
/// accumulator, using M4b's buffer-based quote emitter for AIR XAO7 init.
pub fn xa_air_xao_x64_quotes_buf(wquos: Val, qenv: Val, acc: Val) -> Val {
    if wquos.is_none() {
        acc
    } else {
        let ent = tail(head(wquos));
        let qlbl = xa_init_qenv_lbl("xq_", head(ent), al_at(qenv, 3));
        let a1 = xa_init_emit_qval_buf(tail(ent), 0, qenv, acc);
        xa_air_xao_x64_quotes_buf(tail(wquos), qenv, xa_asm(a1, mov_ripr(qlbl, 0)))
    }
}

/// Build an XAO unit's `initlbl` routine (symbol/bignum interning and quoted data) and, when top-level forms exist,
/// a separate `xa_top_<objpfx>` routine calling the synthetic top-level function (skipped under `--sandbox-worker`), so
/// the linker runs every unit's init, then `rt_freeze_const_globals`, then every `xa_top_*` (constants freeze before
/// any top-level form runs). Returns `(cmod . ir)` as one peepholed IR list; slot counts stay odd so calls are
/// 16-byte aligned. Sandboxed units keep the top-level call inside `initlbl`.
pub fn xa_air_xao_x64_init_ir_as(initlbl: Val, allowskip: Val, cmod: Val, top_fn: Val, fn_lbl_map: Val) -> Val {
    let qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None);
    let pi = xa_init_preintern_quotes(reverse(xa_cmod_xcmquos(qmod0)), 0, 0, 0, None, qmod0);
    let smod2 = nth(3, pi);
    let objpfx = xa_cmod_xcmobjpfx(smod2);
    let qenv = vec![xa_cmod_xcmsyms(smod2), xa_cmod_xcmstrs(smod2), xa_cmod_xcmbigs(smod2), objpfx];
    let nslots0 = (3 + nth(0, pi));
    let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
    let buf = xa_asm(None, label(initlbl));
    let buf_2 = xa_rt_pro_with(nslots, 0, buf);
    let buf_3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, buf_2);
    let buf_4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_3);
    let buf_5 = xa_air_xao_x64_quotes_buf(nth(2, pi), qenv, buf_4);
    let has_top = (if (!xa_cmod_xcmtops(smod2).is_none()) { true } else { xa_sb_has_p(top_fn, fn_lbl_map) });
    let topcode = if al_truthy(&(has_top)) {
        xa_asm(None, call(xa_be_x64_fn_lbl(top_fn, fn_lbl_map)))
    } else {
        None
    };
    let split_p = (if al_truthy(&(allowskip)) { xa_cmod_sandbox_p(smod2).is_none() } else { None });
    let tpr = (if (!al_truthy(&(split_p))) { xa_emit_init_topcode(topcode, allowskip, smod2, buf_5) } else { (if topcode.is_none() { cons(buf_5, smod2) } else { xa_emit_init_topcode(topcode, true, smod2, xa_rt_pro_with(nslots, 0, xa_asm(xa_rt_epi_onto(buf_5), label(concat("xa_top_", objpfx))))) }) });
    let smod2b = tail(tpr);
    let buf_6 = xa_rt_epi_onto(head(tpr));
    let opt = xa_peephole_for_mod(reverse(buf_6), smod2b);
    let smod3 = xa_cmod_upd(smod2b, _code, None);
    cons(smod3, opt)
}

/// Parallel XAO codegen worker: compile one slice of AIR-L functions to x86-64 IR lists on a code-reset copy of
/// the pre-interned module with a disjoint label-id base; returns the `xa-be-x64-compile-mod-loop-opts` result.
pub fn xa_air_xao_x64_par_chunk(task: Val) -> Val {
    let base_id = nth(0, task);
    let chunk_funcs = nth(1, task);
    let cmod = nth(2, task);
    let fn_lbl_map = nth(3, task);
    let data_map = nth(4, task);
    let m0 = xa_cmod_upd(
        cmod,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    );
    xa_be_x64_compile_mod_loop_opts(chunk_funcs, fn_lbl_map, data_map, m0, None, None, None)
}

/// Merge parallel XAO worker results in chunk order: concatenate IR lists and fold each worker's new
/// symbol/string/bignum/quote/data interns back into the master module; propagates the first worker error.
pub fn xa_air_xao_x64_par_merge(res_vec: Val, idx: Val, nchunks: Val, cmod: Val, new_id: Val, irs_rev: Val, syms: Val, symord: Val, strs: Val, strord: Val, bigs: Val, bigord: Val, quos: Val, data: Val) -> Val {
    if (idx >= nchunks) {
        xa_air_ok(
            vec![
                reverse(irs_rev),
                xa_cmod_upd(
                    cmod,
                    _code,
                    None,
                    _cold,
                    None,
                    _id,
                    new_id,
                    _syms,
                    syms,
                    _symord,
                    symord,
                    _strs,
                    strs,
                    _strord,
                    strord,
                    _bigs,
                    bigs,
                    _bigord,
                    bigord,
                    _quos,
                    quos,
                    _data,
                    data
                )
            ]
        )
    } else {
        let cr = al_at(res_vec, idx);
        if al_truthy(&(xa_air_err_p(cr))) {
            cr
        } else {
            let pl = tail(cr);
            let cirs = nth(0, pl);
            let cm = nth(1, pl);
            let csymord = xa_cmod_xcmsymord(cm);
            let cstrord = xa_cmod_xcmstrord(cm);
            let cbigord = xa_cmod_xcmbigord(cm);
            xa_air_xao_x64_par_merge(res_vec, al_wrap((idx + 1)), nchunks, cmod, new_id, xa_rev_prepend(cirs, irs_rev), xa_par_merge_intern_map(csymord, syms), xa_append_fast(csymord, symord), xa_par_merge_intern_map(cstrord, strs), xa_append_fast(cstrord, strord), xa_par_merge_intern_map(cbigord, bigs), xa_append_fast(cbigord, bigord), xa_append_fast(xa_cmod_xcmquos(cm), quos), xa_append_fast(xa_cmod_xcmdata(cm), data))
        }
    }
}

/// Compile AIR-L functions to per-function x86-64 IR lists for an XAO object: sequentially below 32 functions,
/// else in 8 `pmap-vec` workers over a pre-interned module (label ids stay disjoint per worker).
pub fn xa_air_xao_x64_compile_par(funcs: Val, mod_data: Val, fn_lbl_map: Val, data_map: Val, cmod: Val) -> Val {
    let nfuncs = xa_list_len(funcs);
    if (nfuncs < 32) {
        xa_be_x64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, None, None, None)
    } else {
        let cmodp = (if mod_data.is_none() { cmod } else { xa_air_preintern_data_loop(mod_data, cmod) });
        let nworkers = 8;
        let q = al_div(nfuncs, nworkers);
        let r = al_mod(nfuncs, nworkers);
        let id0 = xa_cmod_xcmid(cmodp);
        let tasks = xa_air_split_chunks_loop(funcs, 0, nworkers, q, r, id0, 10000000, cmodp, fn_lbl_map, data_map, None, None, None);
        let res_vec = pmap_vec(xa_air_xao_x64_par_chunk, tasks);
        let new_id = (id0 + ((nworkers + 1) * 10000000));
        xa_air_xao_x64_par_merge(res_vec, 0, nworkers, cmodp, new_id, None, xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp))
    }
}

/// Compile one x86-64 incremental module through the AIR pipeline (shared XAO frontend, AIR lowering/opt, AIR
/// x86-64 codegen for the portable runtime) into `XAO1` text or `XAO7` binary, with externs and interface items.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_air_x64_core_fmt(forms0: Val, objid: Val, extalist: Val, forcehooks: Val, ifitems: Val, xao7_p: Val, xme_p: Val) -> Val {
    let ifm = xa_xif_pick_item_metas(ifitems, None);
    let unit = (if al_truthy(&(xme_p)) { xa_mod_xao_privmeta(forms0) } else { cons(forms0, None) });
    let mforms = xa_expand_program_if(head(unit), ifm);
    let privmap = xa_mod_unit_privmap(head(unit), ifm, tail(unit));
    let _pchk = xa_check_pure_syntax(mforms);
    let no_tc = xa_cli_no_typecheck_p();
    let strict_tc = (if (objid == "std_") { None } else { xa_cli_strict_types_p() });
    let mod0a = xa_cmod_new();
    let mod0b = if (al_truthy(&(no_tc)) || al_truthy(&(strict_tc))) {
        xa_cmod_upd(mod0a, _o2, vec![None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
    } else {
        mod0a
    };
    let mod0 = xa_cmod_upd(mod0b, _objpfx, objid);
    let mod0e = xa_xao_seed_externs(extalist, mod0);
    let mod1a = xa_xif_scan_unit(mforms, objid, ifitems, ifm, privmap, mod0e);
    let mod1 = xa_rstl_lower_cmod(
        if (!(xa_sb_get("xa-std-proper-list-p", xa_cmod_xcmfuns(mod1a))).is_none()) {
            mod1a
        } else {
            xa_xao_seed_externs(vec![cons("xa-std-proper-list-p", 1)], mod1a)
        }
    );
    let mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, None));
    let mod1s0 = xa_shake_mod(xa_trm_keep_impls(mod1u), None);
    let mod1s = if al_eq(xa_cmod_xcmfunord(mod1s0), xa_cmod_xcmfunord(mod1u)) {
        mod1s0
    } else {
        xa_check_fn_caps_mod(mod1s0, None)
    };
    let mod1f = xa_infer_fixparams(mod1s);
    let mod1ty = xa_xao_eta_wrap_effpoly_mod(xa_infer_types_mod(mod1f));
    let local_set = xa_build_name_set(xa_cmod_xcmfunord(mod1ty), None);
    let extalist1 = if (!(xa_sb_get("xa-std-proper-list-p", local_set)).is_none()) {
        extalist
    } else {
        cons(cons("xa-std-proper-list-p", 1), extalist)
    };
    let alias_metas = xa_append_fast(ifm, xa_ta_own_metas(mforms, ifm));
    let mv_ret_map = xa_xao_a64_mv_ret_map(ifitems, alias_metas, HashMap::new());
    let ext_sigs = xa_xao_a64_ext_sigs_loop(extalist1, local_set, mv_ret_map, HashMap::new());
    let fn_lbl_map_ext = xa_xao_a64_ext_lbls_loop(extalist1, local_set, HashMap::new());
    let top_fn = xa_air_pick_top_fn_pfx(xa_cmod_xcmfuns(mod1ty), fn_lbl_map_ext, concat("xa_top_", objid), 0);
    let lr = xa_air_l_lower_mod_cmod_opts(mod1ty, top_fn, vec![concat("xao_", objid), true, ext_sigs]);
    let hmod = (if al_truthy(&(xa_air_err_p(lr))) { panic!("{}", tail(lr)) } else { tail(lr) });
    let hfuncs0 = xa_air_mod_funcs(hmod);
    let mod_data = xa_air_mod_data(hmod);
    let fn_lbl_map_loc = xa_air_build_fn_lbl_map(mod1ty, top_fn);
    let fn_lbl_map0 = xa_xao_a64_overlay_map(map_keys(fn_lbl_map_loc), fn_lbl_map_loc, fn_lbl_map_ext);
    let fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs0, fn_lbl_map0, objid, 0);
    let cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, mod1ty);
    let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
    let lmod = xa_air_opt_compile_hmod(None, hmod);
    let lfuncs = xa_air_mod_funcs(lmod);
    let f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None);
    let u_res = xa_air_xao_x64_compile_par(head(f_sp), mod_data, fn_lbl_map, data_map, cmod0b);
    let u_pl = (if al_truthy(&(xa_air_err_p(u_res))) { panic!("{}", tail(u_res)) } else { tail(u_res) });
    let u_irs = nth(0, u_pl);
    let cmod0c1 = xa_cmod_upd(nth(1, u_pl), _code, None);
    let t_res = if tail(f_sp).is_none() {
        xa_air_ok(vec![None, cmod0c1])
    } else {
        xa_air_xao_x64_compile_par(tail(f_sp), mod_data, fn_lbl_map, data_map, cmod0c1)
    };
    let t_pl = (if al_truthy(&(xa_air_err_p(t_res))) { panic!("{}", tail(t_res)) } else { tail(t_res) });
    let t_irs = nth(0, t_pl);
    let cmod0c = xa_cmod_upd(nth(1, t_pl), _code, None);
    let hook_ir = xa_xao_opt_hooks_air_x64(local_set, forcehooks);
    let initlbl = concat("xa_init_", objid);
    let ipr = xa_air_xao_x64_init_ir_as(initlbl, true, cmod0c, top_fn, fn_lbl_map);
    let mod5 = head(ipr);
    let init_ir = tail(ipr);
    let bt_end_lbl = concat(objid, "xbt_end");
    let code_forms = reverse(
        xa_rev_prepend(
            init_ir,
            xa_rev_prepend(
                hook_ir,
                xa_air_xao_x64_flatten_irs(t_irs, mod5, xa_asm(xa_air_xao_x64_flatten_irs(u_irs, mod5, None), label(bt_end_lbl)))
            )
        )
    );
    let tres0 = if al_truthy(&(xao7_p)) {
        xa_xao_enc_text_bin(code_forms)
    } else {
        xa_xao_enc_text(code_forms)
    };
    let ute_pr = xa_xao_extract_user_text_end(nth(2, tres0), bt_end_lbl, None);
    let user_text_end = head(ute_pr);
    let tres = vec![nth(0, tres0), nth(1, tres0), tail(ute_pr), nth(3, tres0)];
    let g2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(mod5)), mod5, None);
    let g3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod5)), mod5, g2);
    let g4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(mod5)), mod5, g3);
    let gres = if al_truthy(&(xao7_p)) {
        xa_xao_enc_data_bin(reverse(g4))
    } else {
        xa_xao_enc_data(reverse(g4))
    };
    let m1 = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod5)), mod5, None);
    let mres = if al_truthy(&(xao7_p)) {
        xa_xao_enc_data_bin(reverse(m1))
    } else {
        xa_xao_enc_data(reverse(m1))
    };
    let c1 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(mod5)), mod5, None);
    let c2 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(mod5)), mod5, c1);
    let c3 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(mod5)), mod5, c2);
    let c4 = xa_rev_prepend(reverse(xa_cmod_xcmdata(mod5)), c3);
    let c5 = xa_emit_data_fnclos(xa_cmod_xcmfunord(mod5), mod5, c4);
    let cres = if al_truthy(&(xao7_p)) {
        xa_xao_enc_data_bin(reverse(c5))
    } else {
        xa_xao_enc_data(reverse(c5))
    };
    let expnames = xa_export_names_for(mod5);
    if al_truthy(&(xao7_p)) {
        xa_xao7_format(objid, initlbl, None, tres, gres, mres, cres, expnames, mod5, None, user_text_end)
    } else {
        xa_xao_format(objid, initlbl, tres, gres, mres, cres, expnames, mod5, user_text_end)
    }
}

/// Compile one x86-64 AIR module into text-format `XAO1`.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_air_x64_core(forms0: Val, objid: Val, extalist: Val, forcehooks: Val, ifitems: Val) -> Val {
    xa_compile_xao_air_x64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, None, None)
}

/// Compile one x86-64 AIR module into binary `XAO7`.
// !caps: (!jit !io !try)
pub fn xa_compile_xao7_air_x64_core(forms0: Val, objid: Val, extalist: Val, forcehooks: Val, ifitems: Val) -> Val {
    xa_compile_xao_air_x64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, true, None)
}

/// Compile the full (unshaken) portable runtime with the M4b trampolines, JIT compat bridges, and JIT symtab into
/// a linkable x86-64 `_runtime` `XAO1`/`XAO7` object (plus an `xa_init__rt_` routine if it interns literals).
pub fn xa_compile_rt_xao_air_x64_fmt(xao7_p: Val) -> Val {
    let rt_pr = xa_air_rt_full_mod_and_lbl_map("x86-64");
    let rt_mod = head(rt_pr);
    let rt_fn_lbl_map = tail(rt_pr);
    let cmod0 = xa_cmod_upd(xa_cmod_new(), _objpfx, "_rt_");
    let rt_dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(rt_mod), HashMap::new());
    let rt_res = xa_air_xao_x64_compile_par(xa_air_mod_funcs(rt_mod), xa_air_mod_data(rt_mod), rt_fn_lbl_map, rt_dm, cmod0);
    let rt_pl = (if al_truthy(&(xa_air_err_p(rt_res))) { panic!("{}", tail(rt_res)) } else { tail(rt_res) });
    let rt_irs = nth(0, rt_pl);
    let cmod1 = xa_cmod_upd(nth(1, rt_pl), _code, None);
    let need_init = (
        (!xa_cmod_xcmquos(cmod1).is_none()) ||
        ((!xa_cmod_xcmsymord(cmod1).is_none()) || (!xa_cmod_xcmbigord(cmod1).is_none()))
    );
    let ipr = if al_truthy(&(need_init)) {
        xa_air_xao_x64_init_ir_as("xa_init__rt_", None, cmod1, "", HashMap::new())
    } else {
        cons(cmod1, None)
    };
    let cmod2 = head(ipr);
    let init_ir = tail(ipr);
    let tramp_code = xa_append_fast(xa_air_m4b_trampoline_ir(), xa_air_m4b_jit_compat_ir());
    let rt_code0 = xa_air_xao_x64_flatten_irs(rt_irs, cmod2, xa_rev_prepend(tramp_code, None));
    let rt_code = reverse((if al_truthy(&(need_init)) { xa_rev_prepend(init_ir, rt_code0) } else { rt_code0 }));
    let bclo_refs = map_keys(xa_air_rt_bclo_table());
    let g2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(cmod2)), cmod2, None);
    let g3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(cmod2)), cmod2, g2);
    let g4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(cmod2)), cmod2, g3);
    let ec1 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(cmod2)), cmod2, None);
    let ec2 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(cmod2)), cmod2, ec1);
    let ec3 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(cmod2)), cmod2, ec2);
    let extra_c = reverse(xa_rev_prepend(reverse(xa_cmod_xcmdata(cmod2)), ec3));
    let rt_data0 = xa_append_fast(xa_air_m4b_rt_data_opts(bclo_refs, None), extra_c);
    let def_lbls = xa_air_m4b_collect_data_lbls(rt_code, xa_air_m4b_collect_data_lbls(rt_data0, xa_lbl_put("xa_bss_base", true, None)));
    let jit_syms = xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_fn_lbl_map), def_lbls, None);
    let rt_data = xa_append_fast(xa_air_m4b_rt_data_opts(bclo_refs, jit_syms), extra_c);
    let tres = (if al_truthy(&(xao7_p)) { xa_xao_enc_text_bin(rt_code) } else { xa_xao_enc_text(rt_code) });
    let gres = (if g4.is_none() { vec![0, "", None, None] } else { (if al_truthy(&(xao7_p)) { xa_xao_enc_data_bin(reverse(g4)) } else { xa_xao_enc_data(reverse(g4)) }) });
    let mres = vec![0, "", None, None];
    let cres = (if al_truthy(&(xao7_p)) { xa_xao_enc_data_bin(rt_data) } else { xa_xao_enc_data(rt_data) });
    if al_truthy(&(xao7_p)) {
        xa_xao7_format("_runtime", (if al_truthy(&(need_init)) { "xa_init__rt_" } else { None }), true, tres, gres, mres, cres, None, xa_cmod_new(), None, 0)
    } else {
        xa_xao_format("_runtime", (if al_truthy(&(need_init)) { "xa_init__rt_" } else { "NONE" }), tres, gres, mres, cres, None, xa_cmod_new(), 0)
    }
}

/// Compile the x86-64 portable runtime into a `_runtime` `XAO1` text object.
pub fn xa_compile_rt_xao_air_x64() -> Val {
    xa_compile_rt_xao_air_x64_fmt(None)
}

/// Compile the x86-64 portable runtime into a `_runtime` `XAO7` binary object.
pub fn xa_compile_rt_xao7_air_x64() -> Val {
    xa_compile_rt_xao_air_x64_fmt(true)
}

/// Compile the embedded standard library into an x86-64 AIR `std_` `XAO1` object with stdlib hooks enabled.
// !caps: (!jit !io !try)
pub fn xa_compile_stdlib_xao_air_x64() -> Val {
    xa_compile_xao_air_x64_core(xa_std_embedded_forms(), "std_", None, true, None)
}

/// Compile the embedded standard library into an x86-64 AIR `std_` `XAO7` object with stdlib hooks enabled.
// !caps: (!jit !io !try)
pub fn xa_compile_stdlib_xao7_air_x64() -> Val {
    xa_compile_xao7_air_x64_core(xa_std_embedded_forms(), "std_", None, true, None)
}

/// Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO1`.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_air_x64(forms: Val, objid: Val, extforms: Val) -> Val {
    let u = xa_xao_unpack_extforms(extforms);
    xa_compile_xao_air_x64_core(forms, objid, head(u), None, tail(u))
}

/// Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO7`.
// !caps: (!jit !io !try)
pub fn xa_compile_xao7_air_x64(forms: Val, objid: Val, extforms: Val) -> Val {
    let u = xa_xao_unpack_extforms(extforms);
    xa_compile_xao7_air_x64_core(forms, objid, head(u), None, tail(u))
}

/// Extract the bare type-parameter symbol of a generic header entry: the entry itself for a plain parameter or an
/// `!e` effect variable, and `a` for a constrained pair `(a Ord ...)` whose tail names the traits it implements.
pub fn xa_trm_hdr_tp(p: Val) -> Val {
    if (pairp(p) && symbolp(head(p)) && (!head(p).is_none())) {
        head(p)
    } else {
        p
    }
}

/// Drop the trait constraints from a generic header tail, keeping the bare type and effect parameters in order.
pub fn xa_trm_hdr_bare_tail(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        reverse(acc)
    } else {
        xa_trm_hdr_bare_tail(tail(ps), cons(xa_trm_hdr_tp(head(ps)), acc))
    }
}

/// Rebuild a `def` header without its trait constraints, so a walker that only needs `(name a b !e)` reads the
/// same shape whether or not the source constrained the parameters.
pub fn xa_trm_hdr_bare(hdr: Val) -> Val {
    if (pairp(hdr) && symbolp(head(hdr)) && al_truthy(&(xa_proper_list_p(hdr)))) {
        cons(head(hdr), xa_trm_hdr_bare_tail(tail(hdr), None))
    } else {
        hdr
    }
}

/// Test whether a top-level form head names a function definition that can appear as an impl method.
pub fn xa_trm_def_head_p(hn: Val) -> Val {
    ((hn == "def") || ((hn == "defun") || ((hn == "def-") || (hn == "defun-local"))))
}

/// Test whether a top-level form is a `(trait ...)` declaration.
pub fn xa_trm_trait_form_p(f: Val) -> Val {
    (pairp(f) && (symbolp(head(f)) && (string_downcase(head(f).to_string()) == "trait")))
}

/// Test whether a top-level form is an `(impl ...)` block.
pub fn xa_trm_impl_form_p(f: Val) -> Val {
    (pairp(f) && (symbolp(head(f)) && (string_downcase(head(f).to_string()) == "impl")))
}

/// Test whether an `(impl ...)` block is the Wave-T11 parameterized spelling `(impl ((a Ord)) (Ord (list a)) ...)`,
/// whose first form is a constraint list rather than the `(Trait Type)` header: a constraint list's first entry is
/// itself a pair `(a Ord)`, while an unparameterized header `(Ord i64)` starts with the bare trait symbol.
pub fn xa_trm_impl_constrained_p(f: Val) -> Val {
    (pairp(f) && (pairp(tail(f)) && (pairp(nth(1, f)) && pairp(head(nth(1, f))))))
}

/// The `(Trait Type)` header form of an `(impl ...)` block, skipping a Wave-T11 leading constraint list, or nil
/// when the block carries none.
pub fn xa_trm_impl_hdr_form(f: Val) -> Val {
    if al_truthy(&(xa_trm_impl_constrained_p(f))) {
        if pairp(tail(tail(f))) {
            nth(2, f)
        } else {
            None
        }
    } else if pairp(tail(f)) {
        nth(1, f)
    } else {
        None
    }
}

/// The method forms of an `(impl ...)` block, skipping its header and any Wave-T11 leading constraint list, so a
/// parameterized impl lowers exactly the same methods an unparameterized one does.
pub fn xa_trm_impl_method_forms(f: Val) -> Val {
    if al_truthy(&(xa_trm_impl_constrained_p(f))) {
        if pairp(tail(tail(f))) {
            tail(tail(tail(f)))
        } else {
            None
        }
    } else if pairp(tail(f)) {
        tail(tail(f))
    } else {
        None
    }
}

/// Test whether a trait body entry is the Wave-T11 `:super` keyword introducing a supertrait specification.
pub fn xa_trm_super_kw_p(x: Val) -> Val {
    (symbolp(x) && ((!x.is_none()) && (string_downcase(x.to_string()) == ":super")))
}

/// Trait body entries with every `:super <spec>` pair removed, so method collection never reads a supertrait
/// specification as a method signature.
pub fn xa_trm_trait_members(ms: Val, acc: Val) -> Val {
    if pairp(ms).is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_trm_super_kw_p(head(ms)))) {
        xa_trm_trait_members((if pairp(tail(ms)) { tail(tail(ms)) } else { None }), acc)
    } else {
        xa_trm_trait_members(tail(ms), cons(head(ms), acc))
    }
}

/// Supertrait names declared by the `:super <spec>` entries of a trait body (`(Eq a)` contributes `eq`), which a
/// sibling unit using the trait needs the interface of just as much as the trait's own name.
pub fn xa_trm_trait_super_names(ms: Val, acc: Val) -> Val {
    if pairp(ms).is_none() {
        acc
    } else if al_truthy(&(xa_trm_super_kw_p(head(ms)))) {
        let sp = (if pairp(tail(ms)) { nth(1, ms) } else { None });
        let sn = (if (symbolp(sp) && (!sp.is_none())) { sp } else { (if (pairp(sp) && symbolp(head(sp)) && (!head(sp).is_none())) { head(sp) } else { None }) });
        xa_trm_trait_super_names((if pairp(tail(ms)) { tail(tail(ms)) } else { None }), (if sn.is_none() { acc } else { cons(string_downcase(sn.to_string()), acc) }))
    } else {
        xa_trm_trait_super_names(tail(ms), acc)
    }
}

/// The method name one trait body entry introduces: a bare signature `(cmp ((x a)) -> i64)` or generic
/// `((cmp b) ...)` names it directly, and a Wave-T11 default method `(def lt ((x a)) -> bool ...)` names it
/// through its definition header, never through the `def` keyword itself. A trait body may not use the private
/// `def-` or `defun-local` heads (`xa-tr-trait-def-head-p`), so such an entry is not read as a default method
/// here either: the trait validator rejects the whole declaration.
pub fn xa_trm_trait_member_name(m: Val) -> Val {
    if pairp(m).is_none() {
        None
    } else if symbolp(head(m)).is_none() {
        if (pairp(head(m)) && symbolp(head(head(m))) && (!head(head(m)).is_none())) {
            head(head(m))
        } else {
            None
        }
    } else if head(m).is_none() {
        None
    } else if (al_truthy(&(xa_tr_trait_def_head_p(string_downcase(head(m).to_string())))) && pairp(tail(m))) {
        let h = nth(1, m);
        if (symbolp(h) && (!h.is_none())) {
            h
        } else if (pairp(h) && symbolp(head(h)) && (!head(h).is_none())) {
            head(h)
        } else {
            None
        }
    } else {
        head(m)
    }
}

/// Build the lowered global name `__xat_impl_<trait>_<type>_<method>` of one impl method: exactly the name Pass A
/// gives the helper (`xa-tr-impl-name`, z-encoded components), so the interface stub a sibling unit links against
/// is the very symbol the unit defines and the `__xa_impl_meta` record names.
pub fn xa_trm_impl_fn_name(trait_: Val, type_: Val, method: Val) -> Val {
    xa_tr_impl_name(trait_, type_, method)
}

/// Test whether a name is a lowered impl method, the form tree shaking has to keep reachable from constrained
/// generics and trait calls even when only a dispatch site names it.
pub fn xa_trm_impl_fn_p(nm: Val) -> Val {
    (
        stringp(nm) &&
        (
            (nm.len() >= 11) &&
            ((&nm[0..11] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xat_impl_")
        )
    )
}

/// Lowercased `(trait . type)` names of an `(impl (Ord i64) ...)` header, or nil when the header is malformed;
/// a parameterized impl type `(list a)` contributes its head name, exactly as the lowering contract spells it,
/// and a Wave-T11 leading constraint list `((a Ord))` is skipped before the header is read.
pub fn xa_trm_impl_head(f: Val) -> Val {
    let h = xa_trm_impl_hdr_form(f);
    if (pairp(h) && pairp(tail(h))) {
        let tr = head(h);
        let ty0 = nth(1, h);
        let ty = (if pairp(ty0) { head(ty0) } else { ty0 });
        if (symbolp(tr) && (!tr.is_none()) && symbolp(ty) && (!ty.is_none())) {
            cons(string_downcase(tr.to_string()), string_downcase(ty.to_string()))
        } else {
            None
        }
    } else {
        None
    }
}

/// Rewrite one impl method into a top-level definition of its lowered name, keeping the original definition head
/// (so a `def-` method stays module-private), the generic header tail, parameter list, return type, effects and
/// body; a malformed method yields nil so the unit's own compile diagnoses it.
pub fn xa_trm_lower_method(m: Val, trait_: Val, type_: Val) -> Val {
    if (pairp(m) &&
        symbolp(head(m)) &&
        al_truthy(&(xa_proper_list_p(m))) &&
        pairp(tail(m)) &&
        pairp(tail(tail(m))) &&
        al_truthy(&(xa_trm_def_head_p(string_downcase(head(m).to_string()))))) {
        let hdr = nth(1, m);
        let nm = xa_def_hdr_name(hdr);
        if nm.is_none() {
            None
        } else {
            let lname = string_to_symbol(xa_trm_impl_fn_name(trait_, type_, string_downcase(nm.to_string())));
            let nhdr = (if pairp(hdr) { cons(lname, tail(hdr)) } else { lname });
            cons(head(m), cons(nhdr, tail(tail(m))))
        }
    } else {
        None
    }
}

/// Lower every method of one `(impl ...)` block.
pub fn xa_trm_lower_impl_methods(ms: Val, trait_: Val, type_: Val, acc: Val) -> Val {
    if pairp(ms).is_none() {
        reverse(acc)
    } else {
        let lw = xa_trm_lower_method(head(ms), trait_, type_);
        xa_trm_lower_impl_methods(tail(ms), trait_, type_, (if lw.is_none() { acc } else { cons(lw, acc) }))
    }
}

/// Lower every `(impl ...)` block of a top-level form list to its `def` methods, in source order.
pub fn xa_trm_lower_impls(forms: Val, acc: Val) -> Val {
    if pairp(forms).is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        xa_trm_lower_impls(tail(forms), if al_truthy(&(xa_trm_impl_form_p(f))) {
            {
                let hd = xa_trm_impl_head(f);
                if hd.is_none() {
                    acc
                } else {
                    xa_rev_prepend(
                        xa_trm_lower_impl_methods(xa_trm_impl_method_forms(f), head(hd), tail(hd), None),
                        acc
                    )
                }
            }
        } else {
            acc
        })
    }
}

/// Collect the method names a `(trait ...)` declaration introduces, so they become interface triggers. Wave-T11
/// `:super <spec>` entries contribute no method, and a default `(def lt ...)` method contributes `lt`.
pub fn xa_trm_trait_method_names(ms: Val, acc: Val) -> Val {
    let mems = xa_trm_trait_members(ms, None);
    xa_trm_trait_method_names_loop(mems, acc)
}

/// Fold the method names of already `:super`-filtered trait body entries onto `acc`.
pub fn xa_trm_trait_method_names_loop(ms: Val, acc: Val) -> Val {
    if pairp(ms).is_none() {
        acc
    } else {
        let nm = xa_trm_trait_member_name(head(ms));
        xa_trm_trait_method_names_loop(tail(ms), (if nm.is_none() { acc } else { cons(string_downcase(nm.to_string()), acc) }))
    }
}

/// Collect XIF1 trigger names from every `(trait ...)` and `(impl ...)` form of a unit: the trait name, each
/// Wave-T11 `:super` supertrait name, each trait method name (default methods included) and each impl's trait
/// and type name, so a sibling unit that mentions any of them pulls this module's interface and its lowered
/// impl signatures.
pub fn xa_trm_form_triggers(forms: Val, acc: Val) -> Val {
    if pairp(forms).is_none() {
        acc
    } else {
        let f = head(forms);
        if al_truthy(&(xa_trm_trait_form_p(f))) {
            let hdr = (if pairp(tail(f)) { nth(1, f) } else { None });
            let tn = (if (symbolp(hdr) && (!hdr.is_none())) { hdr } else { (if (pairp(hdr) && symbolp(head(hdr)) && (!head(hdr).is_none())) { head(hdr) } else { None }) });
            let acc1 = (if tn.is_none() { acc } else { cons(string_downcase(tn.to_string()), acc) });
            let acc2 = xa_trm_trait_super_names(tail(tail(f)), acc1);
            xa_trm_form_triggers(tail(forms), xa_trm_trait_method_names(tail(tail(f)), acc2))
        } else if al_truthy(&(xa_trm_impl_form_p(f))) {
            let hd = xa_trm_impl_head(f);
            xa_trm_form_triggers(tail(forms), (if hd.is_none() { acc } else { cons(head(hd), cons(tail(hd), acc)) }))
        } else {
            xa_trm_form_triggers(tail(forms), acc)
        }
    }
}

/// Keep only the lowered impl methods of a name list, the tree-shaking roots a trait call or constrained generic
/// can reach through a dispatch site no reachability scan can name.
pub fn xa_trm_impl_roots(names: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        xa_trm_impl_roots(tail(names), (if al_truthy(&(xa_trm_impl_fn_p(head(names)))) { cons(head(names), acc) } else { acc }))
    }
}

/// Extend a module's explicit `(export ...)` roots with its lowered impl methods, so `--shake` with an export list
/// never drops an impl a constrained generic or trait call still selects. A module without an explicit export list
/// is left alone: its roots are computed from the public (or user) functions, which already cover the impls.
pub fn xa_trm_keep_impls(mod_: Val) -> Val {
    let exps = xa_cmod_xcmexports(mod_);
    if exps.is_none() {
        mod_
    } else {
        let impls = xa_trm_impl_roots(xa_cmod_xcmfunord(mod_), None);
        if impls.is_none() {
            mod_
        } else {
            xa_cmod_with_v(mod_, map_put(tail(tail(tail(mod_))), 16, xa_append_fast(exps, impls)))
        }
    }
}

/// Public shake roots of a module plus every lowered impl method it defines, private (`def-`) impls included.
pub fn xa_trm_pub_impl_roots(mod_: Val) -> Val {
    xa_append_fast(
        xa_shake_collect_pub(xa_cmod_xcmfunord(mod_), xa_cmod_xcmlocals(mod_), None),
        xa_trm_impl_roots(xa_cmod_xcmfunord(mod_), None)
    )
}

/// Check whether a form's head symbol (case-insensitively) matches one of the names in `names`.
pub fn xa_xif_head_in_p(f: Val, names: Val) -> Val {
    if (pairp(f) && symbolp(head(f))) {
        let hn = string_downcase(head(f).to_string());
        xa_xif_name_in_p(hn, names)
    } else {
        None
    }
}

/// Linear membership test for a lowercased string in a list of head names.
pub fn xa_xif_name_in_p(hn: Val, names: Val) -> Val {
    if names.is_none() {
        None
    } else if (hn == head(names)) {
        true
    } else {
        xa_xif_name_in_p(hn, tail(names))
    }
}

/// Filter a list of top-level forms down to those whose head symbol appears in `names`.
pub fn xa_xif_pick(forms: Val, names: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        xa_xif_pick(tail(forms), names, (if al_truthy(&(xa_xif_head_in_p(head(forms), names))) { cons(head(forms), acc) } else { acc }))
    }
}

/// Strip refinement predicates from typed parameter specs, keeping only `(param type)` or bare param names for XIF stubs.
pub fn xa_xif_strip_params(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        xa_xif_strip_params(tail(ps), cons((if (pairp(p) && pairp(tail(p))) { vec![head(p), nth(1, p)] } else { p }), acc))
    }
}

/// Test whether a parameter-list entry is the `&rest` marker, which names no parameter of its own: the spec after
/// it (bare `xs` or typed `(xs (list T))`) is the one bound parameter the tail contributes.
pub fn xa_xif_rest_marker_p(p: Val) -> Val {
    (symbolp(p) && ((!p.is_none()) && (string_downcase(p.to_string()) == "&rest")))
}

/// Count the parameters an XIF1 `S` line declares, skipping `&rest` markers so a typed `&rest (xs (list T))` tail
/// is counted once, as the definition itself binds it.
pub fn xa_xif_param_count(ps: Val, n: Val) -> Val {
    if pairp(ps).is_none() {
        n
    } else if al_truthy(&(xa_xif_rest_marker_p(head(ps)))) {
        xa_xif_param_count(tail(ps), n)
    } else {
        xa_xif_param_count(tail(ps), (n + 1))
    }
}

/// Test syntactically whether any parameter in `ps` carries a type annotation `(param type ...)`.
pub fn xa_xif_params_typed_p(ps: Val) -> Val {
    if pairp(ps).is_none() {
        None
    } else if pairp(head(ps)) {
        true
    } else {
        xa_xif_params_typed_p(tail(ps))
    }
}

/// True for the head of a Wave-T9B length-indexed typed vector type (`(f64-vec N)` .. `(u8-vec N)`), including
/// its `!`-unique spelling. The plain `(vec T N)` form is headed by `vec`, which every caller already treats as
/// a parameterized container.
pub fn xa_xif_lenvec_head_p(hs: Val) -> Val {
    (
        (hs == "f64-vec") ||
        (
            (hs == "i64-vec") ||
            (
                (hs == "f32-vec") ||
                (
                    (hs == "i32-vec") ||
                    (
                        (hs == "u8-vec") ||
                        (
                            (hs == "!f64-vec") ||
                            ((hs == "!i64-vec") || ((hs == "!f32-vec") || ((hs == "!i32-vec") || (hs == "!u8-vec"))))
                        )
                    )
                )
            )
        )
    )
}

/// True for a fixed length index inside a type application: a non-negative integer literal, never a refinement
/// predicate, so `-> (f64-vec 16)` and `-> (vec i64 4)` survive an XIF1 round trip with their length intact.
pub fn xa_xif_len_index_p(x: Val) -> Val {
    (numberp(x) && (f64p(x).is_none() && (x >= 0)))
}

/// Syntactically strip a `(Type (pred ...))` return refinement without validating unknown sibling type names.
/// `(or ...)` joins the compound type heads that are never a refinement, so a union return type survives the
/// round trip; `(pid M)` needs no entry because its module argument is a bare symbol, and adding one would stop
/// a genuine `(pid (not (null result)))` refinement from being stripped. A nested union argument
/// (`(list (or i64 str))`, `(pid (or i64 str))`) is a type too: `or` heads both a union and a refinement
/// predicate, and only the predicate mentions `result`. A length-indexed `(f64-vec 16)` .. `(u8-vec 16)` is a
/// type as well: its argument is a fixed-length integer literal, so it is never read as a refinement, while a
/// genuine refinement on such a return (`((f64-vec 16) (pred result))`) still strips to `(f64-vec 16)`.
pub fn xa_xif_strip_ret_ref(rawret: Val, fntpset: Val) -> Val {
    if (pairp(rawret) &&
        al_truthy(&(xa_proper_list_p(rawret))) &&
        pairp(tail(rawret)) &&
        tail(tail(rawret)).is_none() &&
        pairp(nth(1, rawret)) &&
        (xa_xif_len_index_p(nth(1, rawret))).is_none()) {
        let t0 = head(rawret);
        let p0 = nth(1, rawret);
        let res_is_tp = ((!fntpset.is_none()) && (!(xa_sb_has_p("result", fntpset)).is_none()));
        let ment_res = (if res_is_tp.is_none() { xa_ret_mentions_result_p(p0) } else { None });
        if (symbolp(t0) &&
            ((string_downcase(t0.to_string()) == "values") ||
                (string_downcase(t0.to_string()) == "fn") ||
                (string_downcase(t0.to_string()) == "struct") ||
                (string_downcase(t0.to_string()) == "?") ||
                (string_downcase(t0.to_string()) == "or") ||
                (string_downcase(t0.to_string()) == "tuple") ||
                (string_downcase(t0.to_string()) == "future"))) {
            rawret
        } else if al_truthy(&(xa_xif_union_type_arg_p(p0, ment_res))) {
            rawret
        } else if (al_truthy(&(ment_res)) || al_truthy(&(xa_ret_pred_head_p(p0)))) {
            t0
        } else {
            rawret
        }
    } else {
        rawret
    }
}

/// True when the second item of a 2-element return spec is a closed union type argument rather than a
/// refinement predicate, so `-> (list (or i64 str))` keeps its element type through an XIF1 stub.
pub fn xa_xif_union_type_arg_p(p0: Val, ment_res: Val) -> Val {
    (
        ment_res.is_none() &&
        (pairp(p0) && (symbolp(head(p0)) && (string_downcase(head(p0).to_string()) == "or")))
    )
}

/// Build an AVL set of lowercase type-parameter names from a generic function header tail, skipping `!e` effect
/// vars and reading the bare parameter out of a Wave-T9C constrained pair `(a Ord ...)`.
pub fn xa_xif_hdr_tpset(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        acc
    } else {
        let p = xa_trm_hdr_tp(head(ps));
        if (symbolp(p) && xa_sym_bang_p(p).is_none()) {
            xa_xif_hdr_tpset(tail(ps), xa_avl_put(string_downcase(p.to_string()), true, acc))
        } else {
            xa_xif_hdr_tpset(tail(ps), acc)
        }
    }
}

/// Test whether a generic function header tail declares any `!e` effect variable (a constrained `(a Ord)` pair
/// never is one: effect parameters carry no trait constraints).
pub fn xa_xif_hdr_has_effvar_p(ps: Val) -> Val {
    if pairp(ps).is_none() {
        None
    } else if al_truthy(&(xa_sym_bang_p(xa_trm_hdr_tp(head(ps))))) {
        true
    } else {
        xa_xif_hdr_has_effvar_p(tail(ps))
    }
}

/// Test whether a raw type worklist contains any effect-annotated `(fn (arg...) ret !caps)` form.
pub fn xa_xif_raw_has_fn_eff_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if (pairp(x) &&
            symbolp(head(x)) &&
            (string_downcase(head(x).to_string()) == "fn") &&
            pairp(tail(x)) &&
            pairp(tail(tail(x))) &&
            pairp(tail(tail(tail(x)))) &&
            al_truthy(&({
                let ef = nth(3, x);
                al_or(xa_sym_bang_p(ef), || (if pairp(ef) { xa_sym_bang_p(head(ef)) } else { None }))
            }))) {
            true
        } else if pairp(x) {
            xa_xif_raw_has_fn_eff_p(cons(head(x), cons(tail(x), rem)))
        } else {
            xa_xif_raw_has_fn_eff_p(rem)
        }
    }
}

/// Map backslash, LF, and CR to single-line XIF1 escapes so S-expression payloads never break line framing.
pub fn xa_xif_esc_line_rep(c: Val) -> Val {
    if (c == 92) {
        "\\\\"
    } else if (c == 10) {
        "\\n"
    } else if (c == 13) {
        "\\r"
    } else {
        None
    }
}

/// Iteratively escape backslash, LF, and CR bytes in a formatted XIF1 line payload.
pub fn xa_xif_esc_line_loop(s: Val, i: Val, n: Val, start: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_join_rev(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else {
        let r = xa_xif_esc_line_rep(al_at(s, i));
        if r.is_none() {
            xa_xif_esc_line_loop(s, (i + 1), n, start, acc)
        } else {
            xa_xif_esc_line_loop(s, (i + 1), n, (i + 1), cons(r, cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
        }
    }
}

/// Escape backslash, LF, and CR in an XIF1 `M` or `S` S-expression payload to preserve single-line framing.
pub fn xa_xif_esc_line(s: Val) -> Val {
    xa_xif_esc_line_loop(s, 0, s.len(), 0, None)
}

/// Return the last element of a non-empty list, or `nil` if empty.
pub fn xa_xif_last_form(xs: Val) -> Val {
    if pairp(xs).is_none() {
        None
    } else if tail(xs).is_none() {
        head(xs)
    } else {
        xa_xif_last_form(tail(xs))
    }
}

/// Build a list of `n` `'any` type symbols for synthesizing an untyped `(values any ...)` XIF1 return stub.
pub fn xa_xif_mk_anys(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_xif_mk_anys((n - 1), cons(sym("any"), acc))
    }
}

/// Explicit-stack tail-recursive walker inferring a static multi-value return count (> 1) from tail expressions, or 1.
pub fn xa_xif_body_mv_count_stk(stk: Val) -> Val {
    if stk.is_none() {
        1
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if (pairp(e) && symbolp(head(e))) {
            let hn = string_downcase(head(e).to_string());
            let args = tail(e);
            if (hn == "values") {
                let n = xa_list_len(args);
                if (n > 1) {
                    n
                } else {
                    xa_xif_body_mv_count_stk(rem)
                }
            } else if ((hn == "progn") || (hn == "with-arena")) {
                let laste = xa_xif_last_form(args);
                xa_xif_body_mv_count_stk((if laste.is_none() { rem } else { cons(laste, rem) }))
            } else if ((hn == "let") || (hn == "let*") || (hn == "par-let")) {
                let laste = (if pairp(tail(args)) { xa_xif_last_form(tail(args)) } else { None });
                xa_xif_body_mv_count_stk((if laste.is_none() { rem } else { cons(laste, rem) }))
            } else if ((hn == "bind") || (hn == "mv-let")) {
                let laste = if (pairp(tail(args)) && pairp(tail(tail(args)))) {
                    xa_xif_last_form(tail(tail(args)))
                } else {
                    None
                };
                xa_xif_body_mv_count_stk((if laste.is_none() { rem } else { cons(laste, rem) }))
            } else if (hn == "if") {
                let s1 = (if pairp(tail(tail(args))) { cons(nth(2, args), rem) } else { rem });
                let s2 = (if pairp(tail(args)) { cons(nth(1, args), s1) } else { s1 });
                xa_xif_body_mv_count_stk(s2)
            } else {
                xa_xif_body_mv_count_stk(rem)
            }
        } else {
            xa_xif_body_mv_count_stk(rem)
        }
    }
}

/// Infer a static multi-value return count (> 1) from an untyped function body's tail expression, or 1 if scalar/unknown.
pub fn xa_xif_body_mv_count(body: Val) -> Val {
    let e = xa_xif_last_form(body);
    if e.is_none() {
        1
    } else {
        xa_xif_body_mv_count_stk(vec![e])
    }
}

/// Format a typed, generic, unique-annotated, effect-polymorphic, untyped-MV, variadic, or generated function definition as an `S <name> <arity> <stub>` XIF1 line
/// without validating types against incomplete single-file `stypes` (full validation runs during compilation with all sibling metas).
/// A `&rest` definition always gets a line, typed or not: its `&rest` marker is the only record a sibling unit
/// has that the call `(g 10 20)` has to pack its extra arguments into the one rest slot of the compiled arity.
/// A Wave-T9C constrained header `(f (a Ord) !e)` is published with its constraints stripped (`(f a !e)`): the
/// stub carries the parameter and return types a caller needs, while the trait obligations are checked where the
/// generic is defined, and the interface stays the plain symbol-tail header the linker validates.
pub fn xa_xif_sig_line(f: Val, stypes: Val, isgen: Val) -> Val {
    let hdr = nth(1, f);
    let isgenfn = pairp(hdr);
    let hdn = xa_def_hdr_name(hdr);
    let sthdr = xa_trm_hdr_bare(hdr);
    let fname = (if symbolp(hdn) { string_downcase(hdn.to_string()) } else { string_downcase(hdr.to_string()) });
    let fntpset = (if al_truthy(&(isgenfn)) { xa_xif_hdr_tpset(tail(hdr), None) } else { None });
    let params = nth(2, f);
    let sig = xa_split_defun_sig(tail(tail(tail(f))));
    let hasret = head(sig);
    let rawret = (if al_truthy(&(hasret)) { xa_xif_strip_ret_ref(nth(1, sig), fntpset) } else { None });
    let hascap = nth(2, sig);
    let rawcap = nth(3, sig);
    let mv_cnt = (if al_truthy(&(hasret)) { 1 } else { xa_xif_body_mv_count(nth(4, sig)) });
    if (al_truthy(&(isgen)) ||
        al_truthy(&(isgenfn)) ||
        al_truthy(&(hasret)) ||
        al_truthy(&(xa_xif_params_typed_p(params))) ||
        (xa_rest_marker_idx(params, 0) >= 0)) {
        let sp = xa_xif_strip_params(params, None);
        let pts = xa_xif_param_raw_types(sp, None);
        let rawtypes = (if al_truthy(&(hasret)) { cons(rawret, pts) } else { pts });
        let keep_cap = if al_truthy(&(hascap)) {
            al_or(
                (if al_truthy(&(isgenfn)) { xa_xif_hdr_has_effvar_p(tail(hdr)) } else { None }),
                || xa_xif_raw_has_fn_eff_p(rawtypes)
            )
        } else {
            None
        };
        let stub = (if (al_truthy(&(hasret)) && al_truthy(&(keep_cap))) { vec![sym("def"), sthdr, sp, sym("->"), rawret, rawcap, None] } else { (if al_truthy(&(hasret)) { vec![sym("def"), sthdr, sp, sym("->"), rawret, None] } else { (if ((mv_cnt > 1) && al_truthy(&(keep_cap))) { vec![
            sym("def"),
            sthdr,
            sp,
            sym("->"),
            cons(sym("values"), xa_xif_mk_anys(mv_cnt, None)),
            rawcap,
            None
        ] } else { (if (mv_cnt > 1) { vec![sym("def"), sthdr, sp, sym("->"), cons(sym("values"), xa_xif_mk_anys(mv_cnt, None)), None] } else { (if al_truthy(&(keep_cap)) { vec![sym("def"), sthdr, sp, rawcap, None] } else { vec![sym("def"), sthdr, sp, None] }) }) }) }) });
        xa_cat5(
            "S ",
            xa_xao_esc(fname),
            " ",
            (xa_xif_param_count(params, 0)).to_string(),
            concat(" ", xa_xif_esc_line(xa_std_format_sexp(stub)), "\n")
        )
    } else if (mv_cnt > 1) {
        let sp = xa_xif_strip_params(params, None);
        let stub = vec![sym("def"), sthdr, sp, sym("->"), cons(sym("values"), xa_xif_mk_anys(mv_cnt, None)), None];
        xa_cat5(
            "S ",
            xa_xao_esc(fname),
            " ",
            (xa_xif_param_count(params, 0)).to_string(),
            concat(" ", xa_xif_esc_line(xa_std_format_sexp(stub)), "\n")
        )
    } else {
        None
    }
}

/// Emit deduplicated `S` signature lines for a list of function definitions into an XIF1 accumulator, recording every
/// seen name (even untyped) so later redefinitions shadow earlier typed signatures; a malformed (dotted or too-short)
/// definition is skipped here so the unit's own compile reports it with the frontend diagnostic.
pub fn xa_xif_sig_lines(defs: Val, stypes: Val, isgen: Val, seen: Val, acc: Val) -> Val {
    if defs.is_none() {
        cons(acc, seen)
    } else if xa_xif_def_shape_ok_p(head(defs)).is_none() {
        xa_xif_sig_lines(tail(defs), stypes, isgen, seen, acc)
    } else {
        let f = head(defs);
        let nm = string_downcase((xa_def_hdr_name(nth(1, f))).to_string());
        if al_truthy(&(xa_sb_get(nm, seen))) {
            xa_xif_sig_lines(tail(defs), stypes, isgen, seen, acc)
        } else {
            let ln = xa_xif_sig_line(f, stypes, isgen);
            let seen1 = xa_sb_put(nm, true, seen);
            if ln.is_none() {
                xa_xif_sig_lines(tail(defs), stypes, isgen, seen1, acc)
            } else {
                xa_xif_sig_lines(tail(defs), stypes, isgen, seen1, cons(ln, acc))
            }
        }
    }
}

/// Tests that a `def`/`defun` form is a proper list with a header, a proper parameter list (`()` included), and a body
/// tail, the only shape `xa-xif-sig-line` can stub without walking a dotted list or a bare-symbol parameter list.
pub fn xa_xif_def_shape_ok_p(f: Val) -> Val {
    if al_truthy(&(xa_proper_list_p(f))) {
        if pairp(tail(f)) {
            (if pairp(tail(tail(f))) { xa_proper_list_p(nth(2, f)) } else { None })
        } else {
            None
        }
    } else {
        None
    }
}

/// Collect all lowercase constructor names from an expanded `__xa_data_meta` variant descriptor list.
pub fn xa_xif_variant_names(vmeta: Val, acc: Val) -> Val {
    if vmeta.is_none() {
        acc
    } else {
        xa_xif_variant_names(tail(vmeta), cons(string_downcase(head(head(vmeta)).to_string()), acc))
    }
}

/// Collect type and variant trigger names from `__xa_struct_meta`/`__xa_data_meta` forms for XIF1 `T` lines.
pub fn xa_xif_meta_triggers(metas: Val, acc: Val) -> Val {
    if metas.is_none() {
        acc
    } else {
        let m = head(metas);
        if ((head(m) == sym("__xa_mod_meta")) || (head(m) == sym("__xa_data_base"))) {
            xa_xif_meta_triggers(tail(metas), acc)
        } else if (head(m) == sym("__xa_data_meta")) {
            xa_xif_meta_triggers(tail(metas), xa_xif_variant_names(nth(3, m), cons(string_downcase((nth(1, m)).to_string()), acc)))
        } else {
            xa_xif_meta_triggers(tail(metas), cons(string_downcase((nth(1, m)).to_string()), acc))
        }
    }
}

/// Collect generated function names (constructors, accessors, predicates) as XIF1 `T` trigger names.
pub fn xa_xif_def_triggers(defs: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        xa_xif_def_triggers(tail(defs), cons(string_downcase((xa_def_hdr_name(nth(1, head(defs)))).to_string()), acc))
    }
}

/// Collect `mod:<name>` triggers for top-level `(module <name> ...)` blocks so importers pull their metas.
pub fn xa_xif_mod_triggers(forms: Val, seen: Val, acc: Val) -> Val {
    if forms.is_none() {
        cons(seen, acc)
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "module") &&
            pairp(tail(f))) {
            let mp = string_downcase((nth(1, f)).to_string());
            if (xa_avl_get(mp, seen)).is_none() {
                xa_xif_mod_triggers(tail(forms), xa_avl_put(mp, true, seen), cons(concat("mod:", mp), acc))
            } else {
                xa_xif_mod_triggers(tail(forms), seen, acc)
            }
        } else {
            xa_xif_mod_triggers(tail(forms), seen, acc)
        }
    }
}

/// Derive `mod:<prefix>` triggers from slash-qualified symbol names when definitions were pre-flattened.
pub fn xa_xif_slash_mod_triggers(names: Val, seen: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let nm = head(names);
        let sl = string_find(nm, "/", 0);
        if ((sl > 0) &&
            (xa_avl_get((&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), seen)).is_none()) {
            let mp = (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            xa_xif_slash_mod_triggers(tail(names), xa_avl_put(mp, true, seen), cons(concat("mod:", mp), acc))
        } else {
            xa_xif_slash_mod_triggers(tail(names), seen, acc)
        }
    }
}

/// Format expanded struct/data metadata forms as `M <meta>` XIF1 lines.
pub fn xa_xif_meta_lines(metas: Val, acc: Val) -> Val {
    if metas.is_none() {
        acc
    } else {
        xa_xif_meta_lines(tail(metas), cons(concat("M ", xa_xif_esc_line(xa_std_format_sexp(head(metas))), "\n"), acc))
    }
}

/// Prepend space-separated escaped trigger names onto an accumulator for building the XIF1 `T` line.
pub fn xa_xif_join_names(ns: XaCompStrList, acc: XaCompStrList) -> XaCompStrList {
    if ns.is_none() {
        acc
    } else {
        xa_xif_join_names(tail(ns), cons(concat(" ", xa_xao_esc(head(ns))), acc))
    }
}

/// Strip function bodies across top-level forms and nested `module` blocks to accelerate module expansion during XIF extraction;
/// a dotted form list keeps its tail so the module expander reports the malformed `module` form itself.
pub fn xa_xif_strip_forms(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else if pairp(forms).is_none() {
        xa_rev_prepend(acc, forms)
    } else {
        xa_xif_strip_forms(tail(forms), cons(xa_xif_strip_def(head(forms)), acc))
    }
}

/// Replace a `def`/`defun` body with `nil` while preserving its parameter list, return-type arrow, and capability clause for fast XIF extraction.
pub fn xa_xif_strip_def(f: Val) -> Val {
    if (pairp(f) && symbolp(head(f))) {
        let hn = string_downcase(head(f).to_string());
        if ((hn == "def") || (hn == "defun")) {
            if (pairp(tail(f)) && pairp(tail(tail(f))) && pairp(tail(tail(tail(f))))) {
                let tail_2 = tail(tail(tail(f)));
                let sig = xa_split_defun_sig(tail_2);
                if (al_truthy(&(head(sig))) && al_truthy(&(nth(2, sig)))) {
                    vec![head(f), nth(1, f), nth(2, f), sym("->"), nth(1, sig), nth(3, sig), None]
                } else if al_truthy(&(head(sig))) {
                    vec![head(f), nth(1, f), nth(2, f), sym("->"), nth(1, sig), None]
                } else if al_truthy(&(nth(2, sig))) {
                    vec![head(f), nth(1, f), nth(2, f), nth(3, sig), None]
                } else {
                    vec![head(f), nth(1, f), nth(2, f), None]
                }
            } else {
                f
            }
        } else if ((hn == "module") && pairp(tail(f))) {
            cons(head(f), cons(nth(1, f), xa_xif_strip_forms(tail(tail(f)), None)))
        } else if ((hn == "impl") && pairp(tail(f))) {
            cons(head(f), cons(nth(1, f), xa_xif_strip_forms(tail(tail(f)), None)))
        } else {
            f
        }
    } else {
        f
    }
}

/// Derive a module's `XIF1` cross-module interface (triggers, struct/data/type metas, and typed/unique signature stubs) for incremental XAO linking.
// !caps: !jit
pub fn xa_xao_iface(forms0: Val) -> Val {
    xa_xao_iface_core(forms0, None, None, true, None)
}

/// Interface phase 2: re-derive the interface with the sibling `(xif-meta ...)` items (`extforms` = `(items)`) the
/// unit's own compile will see, so its struct/data metas use cross-unit aliases, type names and the linker's ADT
/// tag-base pins exactly as compiled. Pins alone (no sibling metas) repeat the isolated, provisional derivation.
// !caps: !jit
pub fn xa_xao_iface_with(forms0: Val, extforms: Val) -> Val {
    let _shape = if (extforms.is_none() || (pairp(extforms) && tail(extforms).is_none())) {
        true
    } else {
        panic!("{}", "Malformed XAO extforms")
    };
    let items = (if pairp(extforms) { head(extforms) } else { None });
    let _ok = xa_xao_chk_ifitems(items);
    let ifm = xa_xif_pick_item_metas(items, None);
    xa_xao_iface_core(forms0, ifm, xa_xif_pick_dbase_pins(items, None), ifm.is_none(), None)
}

/// Module-expands a module-using unit's body-stripped forms for its interface, after the whole-program frontend scan
/// (`xa-fe-scan-forms-opts`) so a malformed form such as `(def f x -> i64 1)` inside a module gets the whole-program
/// diagnostic instead of reaching (and crashing) the module rewriter, which trusts the shapes that scan enforces.
pub fn xa_xif_expand_mod_forms(forms0: Val, ifm: Val, partial: Val) -> Val {
    let _fe = xa_fe_scan_forms_opts(forms0, None);
    xa_expand_modules_if_opt(xa_xif_strip_forms(forms0, None), ifm, partial)
}

/// Collects all lowercased symbol names appearing inside a raw type expression tree into an AVL set.
pub fn xa_xif_collect_type_syms(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            xa_xif_collect_type_syms(rem, (if x.is_none() { acc } else { xa_avl_put(string_downcase(x.to_string()), true, acc) }))
        } else if pairp(x) {
            xa_xif_collect_type_syms(cons(head(x), cons(tail(x), rem)), acc)
        } else {
            xa_xif_collect_type_syms(rem, acc)
        }
    }
}

/// Collects all type symbol names referenced in parameter or return annotations of exported `udefs` so opaque private structs/ADTs stay typecheckable.
pub fn xa_xif_udefs_sig_types(defs: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        let f = head(defs);
        if al_truthy(&(xa_xif_def_shape_ok_p(f))) {
            xa_xif_udefs_sig_types(tail(defs), xa_xif_collect_type_syms(xa_xif_stub_raw_types(f), acc))
        } else {
            xa_xif_udefs_sig_types(tail(defs), acc)
        }
    }
}

/// Shared interface derivation; `ifm` (sibling metas, or nil in isolation) seeds alias expansion and the struct table,
/// and `pins` (linker `__xa_data_base` forms) fix the tag bases of the unit's own `data` declarations.
// !caps: !jit
pub fn xa_xao_iface_core(forms0: Val, ifm: Val, pins: Val, partial: Val, xme_p: Val) -> Val {
    let tp0 = (if al_truthy(&(xme_p)) { xa_mod_xao_privmeta(forms0) } else { cons(forms0, None) });
    let forms0b = head(tp0);
    let _pgchk = xa_umac_chk_progn_defmacro_loop(xa_umac_tag_forms(forms0b, None, None));
    let has_mac = xa_umac_has_defmacro_p(forms0b);
    let has_mod = (if al_truthy(&(has_mac)) { None } else { xa_mod_has_forms_p(forms0b) });
    let mforms0 = (if al_truthy(&(has_mac)) { xa_expand_program_if(forms0b, ifm) } else { (if al_truthy(&(has_mod)) { xa_xif_expand_mod_forms(forms0b, ifm, partial) } else { forms0b }) });
    let uif = if al_truthy(&(xa_mod_has_forms_p(forms0b))) {
        xa_mod_unit_iface(forms0b, ifm)
    } else {
        cons(None, None)
    };
    let mod_metas = head(uif);
    let privmap = if tail(tp0).is_none() {
        tail(uif)
    } else {
        xa_mod_priv_union(xa_avl_keys_stk(vec![tail(tp0)], None), tail(tp0), tail(uif))
    };
    let tares = xa_ta_xif_expand_if(mforms0, ifm);
    let mforms = head(tares);
    let tmetas = tail(tares);
    let sd0 = xa_xif_pick(mforms, vec!["struct", "defstruct", "data"], None);
    let sd = (if al_truthy(&(has_mac)) { sd0 } else { xa_norm_vec_lits(sd0) });
    let init = (if al_truthy(&(partial)) { xa_avl_put("__xif_partial_fields", true, None) } else { None });
    let seed = xa_mac_seed_metas(xa_append_fast(ifm, pins), init, None);
    let alltp = tail(xa_avl_get("__all_tparams", seed));
    let stbl = xa_mac_collect_bodies(sd, xa_mac_collect_hdrs(sd, seed, alltp));
    let exp = xa_mac_expand_top_loop(sd, stbl, cons(1, None), None);
    let sdmetas = xa_xif_pick(exp, vec!["__xa_struct_meta", "__xa_data_meta"], None);
    let mod1 = xa_scan_pre_metas(sdmetas, xa_cmod_new());
    let tt = xa_cmod_typtbl(mod1);
    let stypes = (if tt.is_none() { None } else { head(tail(tt)) });
    let gdefs0 = xa_xif_pick(exp, vec!["defun"], None);
    let _rsv = xa_xao_chk_reserved_defs(xa_append_fast(mforms, gdefs0));
    let gpub = xa_mod_filter_pub_defs(gdefs0, privmap, None, None);
    let gdefs = head(gpub);
    let gpub_set = tail(gpub);
    let gpub_keys = (if privmap.is_none() { None } else { xa_avl_keys_stk(vec![gpub_set], None) });
    let udefs0 = xa_xif_pick(mforms, vec!["def", "defun"], None);
    let impl_defs0 = xa_xif_pick(xa_trm_lower_impls(mforms, None), vec!["def", "defun"], None);
    let impl_defs = if privmap.is_none() {
        impl_defs0
    } else {
        head(xa_mod_filter_pub_defs(impl_defs0, privmap, None, None))
    };
    let udefs = (if impl_defs.is_none() { udefs0 } else { xa_append_fast(udefs0, impl_defs) });
    let sig_types = (if privmap.is_none() { None } else { xa_xif_udefs_sig_types(udefs, None) });
    let pub_metas = xa_mod_filter_pub_metas(
        xa_append_fast(tmetas, sdmetas),
        privmap,
        gpub_set,
        gpub_keys,
        sig_types,
        None
    );
    let metas = xa_append_fast(
        mod_metas,
        xa_append_fast(pub_metas, xa_xif_pub_trait_metas(xa_tr_metas(mforms), privmap, sig_types, None))
    );
    let r1 = xa_xif_sig_lines(reverse(udefs), stypes, None, None, None);
    let r2 = xa_xif_sig_lines(reverse(gdefs), stypes, true, tail(r1), head(r1));
    let trigs0 = xa_trm_form_triggers(mforms, xa_xif_def_triggers(gdefs, xa_xif_meta_triggers(pub_metas, None)));
    let mtrig = xa_xif_mod_triggers(forms0b, None, trigs0);
    let trigs = xa_xif_slash_mod_triggers(trigs0, head(mtrig), tail(mtrig));
    let tline = xa_join_rev(cons("\n", xa_xif_join_names(trigs, vec!["T"])));
    let mlines = xa_xif_meta_lines(metas, None);
    xa_join_rev(xa_rev_prepend(reverse(head(r2)), xa_rev_prepend(reverse(mlines), vec![tline, "XIF1\n"])))
}

/// Interface items handed to xa-compile-xao: (xif-meta <meta>) / (xif-sig "<name>" <arity> <stub>)
/// Check whether a parsed XIF interface item tuple has head tag `kind` (`xif-meta` or `xif-sig`).
pub fn xa_xif_item_kind_p(it: Val, kind: Val) -> Val {
    (pairp(it) && (symbolp(head(it)) && (string_downcase(head(it).to_string()) == kind)))
}

/// Extract the list of raw `__xa_struct_meta`/`__xa_data_meta`/`__xa_type_meta` forms from XIF interface items (the
/// linker's `__xa_data_base` tag pins are left to `xa-xif-pick-dbase-pins`).
pub fn xa_xif_pick_item_metas(items: Val, acc: Val) -> Val {
    if items.is_none() {
        reverse(acc)
    } else {
        let it = head(items);
        xa_xif_pick_item_metas(tail(items), if (al_truthy(&(xa_xif_item_kind_p(it, "xif-meta"))) &&
                (!al_truthy(&(xa_xif_dbase_pin_item_p(it))))) {
            cons(nth(1, it), acc)
        } else {
            acc
        })
    }
}

/// Check whether an interface item is a linker `(xif-meta (__xa_data_base ...))` ADT tag-base pin.
pub fn xa_xif_dbase_pin_item_p(it: Val) -> Val {
    let m = nth(1, it);
    (pairp(m) && (symbolp(head(m)) && (string_downcase(head(m).to_string()) == "__xa_data_base")))
}

/// Extract the `(__xa_data_base "name" base)` pins the linker computed so this unit's own `data` declarations take the
/// same tag bases as in a whole-program build of the manifest.
pub fn xa_xif_pick_dbase_pins(items: Val, acc: Val) -> Val {
    if items.is_none() {
        reverse(acc)
    } else {
        let it = head(items);
        xa_xif_pick_dbase_pins(tail(items), if (al_truthy(&(xa_xif_item_kind_p(it, "xif-meta"))) && al_truthy(&(xa_xif_dbase_pin_item_p(it)))) {
            cons(nth(1, it), acc)
        } else {
            acc
        })
    }
}

/// Record an external function's unique-parameter bitmask under `?xu <name>` in the module's globals map.
pub fn xa_xif_record_xu(name: Val, pu: Val, mod_: Val) -> Val {
    let umask = xa_xao_pu_mask(pu, 0, 0);
    if (umask > 0) {
        let k = concat(" ?xu ", string_downcase(name));
        let nglobs = xa_sb_put(k, umask, xa_cmod_xcmglobs(mod_));
        xa_cmod_upd(mod_, _globs, nglobs)
    } else {
        mod_
    }
}

/// Check whether any raw type expression in worklist `stk` uses a parameterized container or generic type.
/// A Wave-T9B length-indexed vector (`(f64-vec 16)` .. `(u8-vec 16)`, and their `!`-unique spellings) counts:
/// its fixed length is part of the signature a sibling unit must see, so the raw form has to be recorded.
/// `(vec T N)` needs no entry of its own, as `vec` is already a parameterized head.
pub fn xa_xif_raw_has_param_p(stk: Val, stypes: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if (pairp(x) && symbolp(head(x)) && pairp(tail(x))) {
            let hs = string_downcase(head(x).to_string());
            if ((hs == "vec") ||
                (hs == "!vec") ||
                (hs == "list") ||
                (hs == "pvec") ||
                (hs == "map") ||
                (hs == "!map") ||
                (hs == "pair") ||
                (hs == "slice") ||
                (hs == "fn") ||
                (hs == "?") ||
                (hs == "tuple") ||
                (hs == "future") ||
                (hs == "values")) {
                true
            } else if al_truthy(&(xa_xif_lenvec_head_p(hs))) {
                true
            } else if (hs == "struct") {
                xa_xif_raw_has_param_p(rem, stypes)
            } else {
                let tm = (if stypes.is_none() { None } else { xa_sb_get_val(concat(" ?typmeta:", hs), stypes) });
                if ((!tm.is_none()) && (nth(0, tm) > 0)) {
                    true
                } else {
                    xa_xif_raw_has_param_p(xa_rev_prepend(tail(x), rem), stypes)
                }
            }
        } else if pairp(x) {
            xa_xif_raw_has_param_p(cons(head(x), cons(tail(x), rem)), stypes)
        } else {
            xa_xif_raw_has_param_p(rem, stypes)
        }
    }
}

/// Record a cross-module function's raw parameterized signature under ` ?gfn:<fname>` and optional ` ?gfntp:<fname>` (enabling ` ?has_gen` when needed).
pub fn xa_xif_record_gfn(fname: Val, rawptypes: Val, rawret: Val, hasret: Val, fntps: Val, need_gen: Val, mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st0 = (if tt.is_none() { None } else { head(tail(tt)) });
    let st1 = if ((al_truthy(&(need_gen)) || (!fntps.is_none())) &&
            (st0.is_none() || (xa_sb_get(" ?has_gen", st0)).is_none())) {
        xa_sb_put(" ?has_gen", true, st0)
    } else {
        st0
    };
    if (st1.is_none() || (xa_sb_get(" ?has_gen", st1)).is_none()) {
        mod_
    } else {
        let st2 = xa_sb_put(
            concat(" ?gfn:", fname),
            cons(rawptypes, (if al_truthy(&(hasret)) { rawret } else { None })),
            st1
        );
        let st3 = (if fntps.is_none() { st2 } else { xa_sb_put(concat(" ?gfntp:", fname), fntps, st2) });
        xa_cmod_set_typtbl(mod_, vec![ft, st3])
    }
}

/// Check whether a raw type expression in a sibling XIF stub references only types known to `stypes` or `fntpset`
/// (strictly: an unknown bare name is not assumed to be a struct).
pub fn xa_xif_type_known_p(rawt: Val, stypes: Val, fntpset: Val) -> Val {
    xa_is_type_expr_loop(vec![cons(rawt, None)], stypes, true, fntpset, true, true)
}

/// Fails closed when a sibling XIF stub type is unknown to this unit (its own and every pulled sibling's
/// struct/data/alias metas are in `stypes` by now), instead of silently erasing it to `any` or misreading
/// an alias name as a struct.
pub fn xa_xif_chk_known_type(rawt: Val, stypes: Val, fntpset: Val, name: Val) -> Val {
    if al_truthy(&(xa_xif_type_known_p(rawt, stypes, fntpset))) {
        true
    } else {
        panic!("{}", concat("Link error: interface of ", concat(name, concat(" references unknown type ", xa_std_format_sexp(rawt)))));
    }
}

/// Checks every typed parameter of a sibling XIF stub with `xa-xif-chk-known-type`; a string-spelled type
/// (`(v "!vec")`) is kept only for the uniqueness mask and drops to an untyped parameter, as before.
pub fn xa_xif_sanitize_params(ps: Val, stypes: Val, fntpset: Val, name: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p))).is_none() {
            xa_xif_sanitize_params(tail(ps), stypes, fntpset, name, cons(p, acc))
        } else if stringp(nth(1, p)) {
            xa_xif_sanitize_params(tail(ps), stypes, fntpset, name, cons(head(p), acc))
        } else {
            let _ok = xa_xif_chk_known_type(nth(1, p), stypes, fntpset, name);
            xa_xif_sanitize_params(tail(ps), stypes, fntpset, name, cons(p, acc))
        }
    }
}

/// Register a sibling module's `xif-sig` stub (expanding any seeded `__xa_type_meta` aliases first) into the current module.
pub fn xa_xif_apply_sig_if(name: Val, stub0: Val, ifm: Val, mod_: Val) -> Val {
    let stub = if ifm.is_none() {
        stub0
    } else {
        {
            let ex = xa_expand_type_aliases_if(vec![stub0], ifm);
            if pairp(ex) {
                head(ex)
            } else {
                stub0
            }
        }
    };
    let tt0 = xa_cmod_typtbl(mod_);
    let stypes = (if tt0.is_none() { None } else { head(tail(tt0)) });
    let hdr = (if pairp(tail(stub)) { nth(1, stub) } else { None });
    let isgenfn = pairp(hdr);
    let hinfo = (if al_truthy(&(isgenfn)) { xa_parse_fn_hdr(hdr, "Function error") } else { None });
    let fntps = (if al_truthy(&(isgenfn)) { nth(2, hinfo) } else { None });
    let fneff = (if al_truthy(&(isgenfn)) { nth(3, hinfo) } else { None });
    let fntpset = (if fntps.is_none() { None } else { xa_str_list_to_avl(fntps, None) });
    let effset = (if fneff.is_none() { None } else { xa_str_list_to_avl(fneff, None) });
    let rawparams = nth(2, stub);
    let pu = xa_parse_param_uniques(rawparams, None, None);
    let params = xa_xif_sanitize_params(rawparams, stypes, fntpset, name, None);
    let pr = xa_parse_typed_params_tp(params, stypes, fntpset, None, None, None, None, None);
    let sig = xa_split_defun_sig(tail(tail(tail(stub))));
    let rawret0 = if al_truthy(&(head(sig))) {
        head(xa_split_ret_refinement_tp(nth(1, sig), stypes, true, fntpset))
    } else {
        None
    };
    let ret_ok = if al_truthy(&(head(sig))) {
        (if (!stringp(rawret0)) { xa_xif_chk_known_type(rawret0, stypes, fntpset, name) } else { None })
    } else {
        None
    };
    let rawret = (if al_truthy(&(ret_ok)) { rawret0 } else { None });
    let rtype = if al_truthy(&(ret_ok)) {
        xa_norm_type_val_in(rawret, stypes, true, fntpset, true)
    } else {
        0
    };
    let runiq = if (al_truthy(&(head(sig))) && al_truthy(&(xa_type_is_unique_p(rawret0)))) {
        xa_type_unique_base(rawret0)
    } else {
        None
    };
    let sname = (if al_truthy(&(isgenfn)) { head(hdr).to_string() } else { (if symbolp(hdr) { hdr.to_string() } else { name }) });
    let rawptypes = nth(4, pr);
    let _effok = xa_validate_fn_type_effs(
        (if al_truthy(&(ret_ok)) { cons(rawret, rawptypes) } else { rawptypes }),
        effset
    );
    let cres = (if al_truthy(&(nth(2, sig))) { xa_parse_fn_cap_spec_in(nth(3, sig), effset) } else { None });
    let fneffdecl = (if cres.is_none() { None } else { nth(1, cres) });
    let need_gen = if al_truthy(&(isgenfn)) {
        isgenfn
    } else {
        if (!fneff.is_none()) {
            true
        } else {
            if (!fneffdecl.is_none()) {
                true
            } else {
                xa_xif_raw_has_param_p((if al_truthy(&(ret_ok)) { cons(rawret, rawptypes) } else { rawptypes }), stypes)
            }
        }
    };
    let mod1 = xa_xif_record_xu(name, head(pu), xa_scan_record_fnmeta(sname, cons(tail(pu), head(pu)), runiq, None, mod_));
    let mod2 = xa_xif_put_extft(name, nth(1, pr), rtype, nth(2, pr), mod1);
    let mod3 = if (sname == name) {
        mod2
    } else {
        xa_xif_put_extft(sname, nth(1, pr), rtype, nth(2, pr), mod2)
    };
    let mod4 = xa_xif_record_gfn(name, rawptypes, rawret, ret_ok, fntps, need_gen, mod3);
    let mod5 = if (sname == name) {
        mod4
    } else {
        xa_xif_record_gfn(sname, rawptypes, rawret, ret_ok, fntps, need_gen, mod4)
    };
    let mod6 = xa_scan_record_fneff(name, fneff, fneffdecl, mod5);
    let ridx = xa_rest_marker_idx(rawparams, 0);
    let mod7 = (if (ridx < 0) { mod6 } else { xa_xif_record_rest(name, ridx, mod6) });
    if (sname == name) {
        mod7
    } else {
        let mod8 = xa_scan_record_fneff(sname, fneff, fneffdecl, mod7);
        if (ridx < 0) {
            mod8
        } else {
            xa_xif_record_rest(sname, ridx, mod8)
        }
    }
}

/// Record an imported sibling's `&rest` arity under `" ?rest:<name>"` and queue the name in `" ?rest_ext"`,
/// the list `xa-rstl-lower-cmod` reads so a cross-unit variadic call packs exactly like a same-file one.
pub fn xa_xif_record_rest(name: Val, ridx: Val, mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    let st1 = xa_sb_put(concat(" ?rest:", name), ridx, st);
    xa_cmod_set_typtbl(
        mod_,
        vec![ft, xa_sb_put(" ?rest_ext", cons(name, xa_sb_get_val(" ?rest_ext", st1)), st1)]
    )
}

/// Append an external function's `(ptypes . rtype)` signature to the `?extft` entry of the module's type table.
pub fn xa_xif_put_extft(name: Val, ptypes: Val, rtype: Val, hastyp: Val, mod_: Val) -> Val {
    if (al_truthy(&(hastyp)) || (!(rtype == 0))) {
        let tt = xa_cmod_typtbl(mod_);
        let ft = (if tt.is_none() { None } else { head(tt) });
        let st = (if tt.is_none() { None } else { head(tail(tt)) });
        let old = {
            let h = xa_sb_get(" ?extft", st);
            if h.is_none() {
                None
            } else {
                tail(h)
            }
        };
        xa_cmod_set_typtbl(
            mod_,
            vec![ft, xa_sb_put(" ?extft", cons(cons(name, cons(ptypes, rtype)), old), st)]
        )
    } else {
        mod_
    }
}

/// Tail-recursive worker applying all `xif-sig` items with seeded sibling `ifm` type-alias metadata, and marking every
/// `xif-ustd` name (a sibling's user definition of a stdlib function) ` ?user_std:` like a same-unit override (U4).
pub fn xa_xif_apply_sigs_loop(items: Val, ifm: Val, mod_: Val) -> Val {
    if items.is_none() {
        mod_
    } else {
        let it = head(items);
        if al_truthy(&(xa_xif_item_kind_p(it, "xif-sig"))) {
            xa_xif_apply_sigs_loop(tail(items), ifm, xa_xif_apply_sig_if(nth(1, it), nth(3, it), ifm, mod_))
        } else if al_truthy(&(xa_xif_item_kind_p(it, "xif-ustd"))) {
            xa_xif_apply_sigs_loop(tail(items), ifm, xa_scan_pre_mark_user_std(nth(1, it), mod_))
        } else {
            xa_xif_apply_sigs_loop(tail(items), ifm, mod_)
        }
    }
}

/// Raw parameter and return type expressions of an (alias-expanded) `xif-sig` stub, skipping string-spelled types.
pub fn xa_xif_stub_raw_types(stub: Val) -> Val {
    let ps = (if pairp(tail(tail(stub))) { nth(2, stub) } else { None });
    let sig = xa_split_defun_sig((if pairp(tail(tail(stub))) { tail(tail(tail(stub))) } else { None }));
    let pts = xa_xif_param_raw_types(ps, None);
    if (al_truthy(&(head(sig))) && (!(stringp(nth(1, sig))))) {
        cons(nth(1, sig), pts)
    } else {
        pts
    }
}

/// Collects the declared raw types of a stub parameter list (non-string annotations only).
pub fn xa_xif_param_raw_types(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        acc
    } else if (pairp(head(ps)) && pairp(tail(head(ps))) && (!(stringp(nth(1, head(ps)))))) {
        xa_xif_param_raw_types(tail(ps), cons(nth(1, head(ps)), acc))
    } else {
        xa_xif_param_raw_types(tail(ps), acc)
    }
}

/// Tests whether any sibling `xif-sig` stub is generic or uses a parameterized type known from the sibling metas, i.e.
/// whether applying the stubs will turn on Wave-2 (`" ?has_gen"`).
pub fn xa_xif_sigs_need_gen_p(items: Val, ifm: Val, stypes: Val) -> Val {
    if items.is_none() {
        None
    } else {
        let it = head(items);
        if al_truthy(&(xa_xif_item_kind_p(it, "xif-sig"))) {
            let stub0 = nth(3, it);
            let stub = if ifm.is_none() {
                stub0
            } else {
                {
                    let ex = xa_expand_type_aliases_if(vec![stub0], ifm);
                    if pairp(ex) {
                        head(ex)
                    } else {
                        stub0
                    }
                }
            };
            let hdr = (if pairp(tail(stub)) { nth(1, stub) } else { None });
            if (pairp(hdr) || al_truthy(&(xa_xif_raw_has_param_p(xa_xif_stub_raw_types(stub), stypes)))) {
                true
            } else {
                xa_xif_sigs_need_gen_p(tail(items), ifm, stypes)
            }
        } else {
            xa_xif_sigs_need_gen_p(tail(items), ifm, stypes)
        }
    }
}

/// Stubs are applied after the unit's own scan, but a generic/parameterized sibling stub must turn on `" ?has_gen"`
/// BEFORE it, so own functions record their raw `" ?gfn:"` signatures (and explicit `-> any` stays `any`).
pub fn xa_xif_pre_mark_gen(items: Val, ifm: Val, mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    if ((!st.is_none()) && al_truthy(&(xa_sb_has_p(" ?has_gen", st)))) {
        mod_
    } else if al_truthy(&(xa_xif_sigs_need_gen_p(items, ifm, st))) {
        xa_scan_pre_mark_gen(mod_)
    } else {
        mod_
    }
}

/// Expand built-in macros (`struct`/`data`/type aliases) against sibling metas and the linker's ADT tag-base pins,
/// localize module-private generated struct/data helpers, enforce reserved stdlib names on expanded defs (unless
/// compiling `std_`), resolve caller and sibling aliases for Wave-2 pre-marking, and scan.
pub fn xa_xif_scan_unit(forms: Val, objid: Val, items: Val, ifm: Val, privmap: Val, mod_: Val) -> Val {
    let _pchk = xa_check_pure_syntax(forms);
    let _nchk = xa_mod_chk_nested_modimp(forms);
    let mforms = (if al_truthy(&(xa_mod_has_forms_p(forms))) { xa_expand_modules_if(forms, ifm) } else { forms });
    let xforms0 = xa_expand_macros_seeded(mforms, xa_append_fast(ifm, xa_xif_pick_dbase_pins(items, None)));
    let xforms = xa_mod_localize_priv_defs(xforms0, privmap, None);
    let _rsv = (if (objid == "std_") { true } else { xa_xao_chk_reserved_defs(xforms) });
    let alias_metas = xa_append_fast(ifm, xa_ta_own_metas(mforms, ifm));
    let __th_1 = mod_;
    let __th_2 = xa_scan_pre_metas(ifm, __th_1);
    let __th_3 = xa_xif_pre_mark_gen(items, alias_metas, __th_2);
    let __th_4 = xa_scan_pre_metas(xforms, __th_3);
    let __th_5 = xa_scan_top_raw(xforms, __th_4);
    xa_xif_apply_sigs_loop(items, alias_metas, __th_5)
}

/// Check whether an ASCII byte is horizontal whitespace (space, tab, or CR) for manifest parsing.
pub fn xa_uxd_ws_p(ch: i64) -> bool {
    ((ch == 32) || ((ch == 9) || (ch == 13)))
}

/// Advance an index past leading horizontal whitespace in a daemon manifest line.
pub fn xa_uxd_skip_ws_l(s: String, i: i64, end: i64) -> i64 {
    if (i >= end) {
        i
    } else if al_truthy(&(xa_uxd_ws_p(al_at(s, i)))) {
        xa_uxd_skip_ws_l(s, (i + 1), end)
    } else {
        i
    }
}

/// Trim trailing horizontal whitespace from a daemon manifest line.
pub fn xa_uxd_trim_ws_r(s: String, l0: i64, i: i64) -> i64 {
    if (i <= l0) {
        i
    } else if al_truthy(&(xa_uxd_ws_p(al_at(s, (i - 1))))) {
        xa_uxd_trim_ws_r(s, l0, (i - 1))
    } else {
        i
    }
}

/// Join a base directory and relative file path for daemon manifest resolution.
pub fn xa_uxd_join_path(dir: String, rel: String) -> String {
    if (dir == ".") {
        rel
    } else if (dir == "/") {
        concat("/", rel)
    } else {
        concat(dir, concat("/", rel))
    }
}

/// Check via `sys-stat` whether a path exists and is a regular non-directory file.
// !caps: !fs-ro
pub fn xa_uxd_regfile_p(p: Val) -> Val {
    let st = sys_stat(p);
    if st.is_none() {
        None
    } else {
        (nth(3, st)).is_none()
    }
}

/// Parse a newline-delimited manifest file (ignoring comments/blanks) and parse all referenced `.aln` source files.
// !caps: !fs-ro
pub fn xa_uxd_man_loop(text: Val, pos: Val, n: Val, mdir: Val, acc: Val) -> Val {
    if (pos >= n) {
        cons(true, reverse(acc))
    } else {
        let nl = string_find(text, "\n", pos);
        let raw_end = (if (nl < 0) { n } else { nl });
        let nxt = (if (nl < 0) { n } else { (nl + 1) });
        let l0 = xa_uxd_skip_ws_l(text, pos, raw_end);
        let l1 = xa_uxd_trim_ws_r(text, l0, raw_end);
        if ((l0 >= l1) || (al_at(text, l0) == 35)) {
            xa_uxd_man_loop(text, nxt, n, mdir, acc)
        } else {
            let entry = (&text[l0..l1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let fpath = (if (al_at(entry, 0) == 47) { entry } else { xa_uxd_join_path(mdir, entry) });
            if xa_uxd_regfile_p(fpath).is_none() {
                cons(None, concat("manifest entry not found: ", entry))
            } else {
                let pforms = xa_std_parse_lisp(read_file(fpath));
                xa_uxd_man_loop(text, nxt, n, mdir, xa_rev_prepend(pforms, acc))
            }
        }
    }
}

/// Load and parse all source files listed in a compiler-daemon manifest file.
// !caps: !fs-ro
pub fn xa_uxd_read_manifest(mpath: Val, cwd: Val) -> Val {
    if xa_uxd_regfile_p(mpath).is_none() {
        cons(None, concat("manifest file not found: ", mpath))
    } else {
        let text = read_file(mpath);
        xa_uxd_man_loop(text, 0, text.len(), cwd, None)
    }
}

/// Replace CR/LF bytes with spaces so daemon protocol replies remain single-line framed.
pub fn xa_uxd_one_line_loop(s: String, i: i64, n: i64, acc: XaCompStrList) -> String {
    if (i >= n) {
        xa_join_rev(acc)
    } else {
        let c = al_at(s, i);
        let p = if ((c == 10) || (c == 13)) {
            " "
        } else {
            (&s[i..(i + 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        };
        xa_uxd_one_line_loop(s, (i + 1), n, cons(p, acc))
    }
}

/// Sanitize an arbitrary message string into a single-line daemon response.
pub fn xa_uxd_one_line(s: String) -> String {
    xa_uxd_one_line_loop(s, 0, s.len(), None)
}

/// Write a bounded-timeout reply to a client Unix socket fd and close it.
// !caps: !net
pub fn xa_uxd_reply_close(cfd: Val, msg: Val) -> Val {
    let _ = unix_write_bounded(cfd, msg, 2000);
    unix_close(cfd)
}

/// Verify a single capability token requested for daemon eval is empty or `none`.
pub fn xa_uxd_eval_cap_safe_p(c: String) -> bool {
    ((c == "") || (c == "none"))
}

/// Verify every comma-separated capability token in a daemon eval request is safe (`none`).
pub fn xa_uxd_eval_caps_list_ok_p(xs: XaCompStrList) -> bool {
    if xs.is_none() {
        true
    } else if al_truthy(&(xa_uxd_eval_cap_safe_p(head(xs)))) {
        xa_uxd_eval_caps_list_ok_p(tail(xs))
    } else {
        None
    }
}

/// Reject any daemon `(eval ...)` request asking for capabilities beyond `none`.
pub fn xa_uxd_eval_caps_ok_p(caps: Val) -> Val {
    if caps.is_none() {
        true
    } else if stringp(caps) {
        if ((caps == "") || (caps == "none")) {
            true
        } else {
            xa_uxd_eval_caps_list_ok_p(xa_split_comma(caps))
        }
    } else {
        None
    }
}

/// Check that a daemon compile request path is a non-empty absolute path starting with `/`.
pub fn xa_uxd_absolute_path_p(path: Val) -> Val {
    (stringp(path) && ((path.len() > 0) && (al_at(path, 0) == 47)))
}

/// Validate a 13- or 14-element `compile-v2` daemon request (compiler binary fingerprint and absolute paths) and
/// read/parse its source or manifest.
// !caps: !fs
pub fn xa_uxd_read_compile_req(req: Val, fingerprint: Val) -> Val {
    let rlen = xa_list_len(req);
    if (((!(rlen == 13)) && (!(rlen == 14))) || (!(nth(11, req) == fingerprint))) {
        cons(None, "bad compile request or compiler identity mismatch")
    } else {
        let src_path = nth(1, req);
        let out_path = nth(2, req);
        let is_man = nth(9, req);
        if (xa_uxd_absolute_path_p(src_path).is_none() ||
            xa_uxd_absolute_path_p(out_path).is_none() ||
            (xa_uxd_absolute_path_p(nth(12, req))).is_none()) {
            cons(None, "bad compile paths")
        } else if al_truthy(&(is_man)) {
            xa_uxd_read_manifest(src_path, nth(12, req))
        } else if xa_uxd_regfile_p(src_path).is_none() {
            cons(None, "file not found")
        } else {
            cons(true, xa_std_parse_lisp(read_file(src_path)))
        }
    }
}

/// Compile the `(forms . privmap)` of `xa-expand-user-macros-try` for a daemon `compile-v2` request through the AIR
/// x86-64 pipeline (request caps, shake, -O2, contracts, trace, and `--no-typecheck`/`--strict-types`, as the cold
/// `alien` build) and write the ELF.
// !caps: (!jit !try !fs)
pub fn xa_uxd_handle_compile_air(fpm: Val, req: Val) -> Val {
    let caps = nth(3, req);
    let trace_fn = nth(8, req);
    let tfn = (if (stringp(trace_fn) && (trace_fn.len() > 0)) { trace_fn } else { None });
    let tc_raw = xa_nth_safe(13, req);
    let tc_mode = (if al_eq(tc_raw, sym("strict")) { sym("strict") } else { (if (!tc_raw.is_none()) { true } else { None }) });
    let cmod = xa_air_prep_cmod_tc(head(fpm), (if caps.is_none() { "all" } else { caps }), nth(4, req), nth(10, req), nth(5, req), nth(6, req), nth(7, req), tfn, true, tc_mode, (if tail(fpm).is_none() { true } else { tail(fpm) }));
    let packed = xa_compile_air_m4b_cmod_elf(cmod, nth(10, req));
    let _ = xa_write_elf_raw(nth(2, req), packed);
    concat("OK ", concat(head(packed).to_string(), "\n"))
}

/// Error payload of a failed `xa-try` (or an error message) as text.
pub fn xa_uxd_err_text(v: Val) -> Val {
    if stringp(v) {
        v
    } else {
        format_sexp(v)
    }
}

/// Single-line `ERR <msg>` daemon reply for an error payload.
pub fn xa_uxd_err_line(v: Val) -> Val {
    concat("ERR ", concat(xa_uxd_one_line(xa_uxd_err_text(v)), "\n"))
}

/// Compile a prepared request inside `xa-try` and return its `OK <bytes>` / `ERR <msg>` reply line.
// !caps: (!jit !try !fs)
pub fn xa_uxd_compile_air_reply(req: Val, fpm: Val) -> Val {
    let res = xa_try(
        (|| {
            xa_uxd_handle_compile_air(fpm, req)
        })
    );
    if (al_at(res, 0) == sym("ok")) {
        al_at(res, 1)
    } else {
        xa_uxd_err_line(al_at(res, 1))
    }
}

/// Parse and clamp a 7- or 8-element daemon `(eval ...)` request (checking capability safety, mem/step caps, and optional typecheck mode `nil`/`t`/`strict`).
pub fn xa_uxd_eval_parse(req: Val) -> Val {
    let rlen = xa_list_len(req);
    if ((!(rlen == 7)) && (!(rlen == 8))) {
        cons(None, "bad eval request")
    } else {
        let forms_raw = nth(1, req);
        let fn_name = nth(2, req);
        let args_raw = nth(3, req);
        let caps = nth(4, req);
        let mb_raw = nth(5, req);
        let ms_raw = nth(6, req);
        let tc_raw = xa_nth_safe(7, req);
        let tc_mode = (if al_eq(tc_raw, sym("strict")) { sym("strict") } else { (if (!tc_raw.is_none()) { true } else { None }) });
        if stringp(fn_name).is_none() {
            cons(None, "bad eval fn name")
        } else if xa_uxd_eval_caps_ok_p(caps).is_none() {
            cons(None, "eval daemon forbids requested capability")
        } else {
            let max_bytes = if (numberp(mb_raw) && (mb_raw > 0)) {
                (if (mb_raw > 67108864) { 67108864 } else { mb_raw })
            } else {
                1048576
            };
            let max_steps = if (numberp(ms_raw) && (ms_raw > 0)) {
                (if (ms_raw > 10000000) { 10000000 } else { ms_raw })
            } else {
                1000000
            };
            let forms = (if stringp(forms_raw) { xa_std_parse_lisp(forms_raw) } else { forms_raw });
            let args = if stringp(args_raw) {
                if ((args_raw == "") || (args_raw == "()")) {
                    None
                } else {
                    {
                        let ap = xa_std_parse_lisp(args_raw);
                        if ap.is_none() {
                            None
                        } else {
                            head(ap)
                        }
                    }
                }
            } else {
                args_raw
            };
            cons(
                true,
                vec![
                    forms,
                    fn_name,
                    args,
                    (if caps.is_none() { "none" } else { caps }),
                    max_bytes,
                    max_steps,
                    tc_mode
                ]
            )
        }
    }
}

/// Worker-side evaluator running a single parsed `(eval ...)` request inside `xa-jit-sandbox` and formatting `OK`/`ERR`.
// !caps: !jit
pub fn xa_uxd_run_eval(line: Val) -> Val {
    let parsed = xa_std_parse_lisp(line);
    if (pairp(head(parsed)).is_none() ||
        al_truthy(&(tail(parsed))) ||
        (!(al_eq(head(head(parsed)), sym("eval"))))) {
        "ERR bad eval request"
    } else {
        let p = xa_uxd_eval_parse(head(parsed));
        if head(p).is_none() {
            concat("ERR ", tail(p))
        } else {
            let spec = tail(p);
            let res = xa_jit_sandbox(nth(0, spec), nth(1, spec), nth(2, spec), nth(3, spec), nth(4, spec), nth(5, spec));
            if (al_at(res, 0) == sym("ok")) {
                concat("OK ", xa_uxd_one_line(format_sexp(al_at(res, 1))))
            } else {
                let value = al_at(res, 1);
                concat("ERR ", xa_uxd_one_line((if stringp(value) { value } else { format_sexp(value) })))
            }
        }
    }
}

/// Entry point invoked in an isolated `prlimit`/`timeout` subprocess (`--call xa-uxd-eval-worker`) to run one eval line from stdin.
// !caps: (!io !jit)
pub fn xa_uxd_eval_worker() -> Val {
    xa_uxd_run_eval(read_line())
}

/// Inspect a raw daemon `(eval ...)` wire line via pure `xa-std-parse-lisp-try` to decode its optional 8th element (`nil`, `t`, or `strict`).
pub fn xa_uxd_eval_tc_mode(line: String) -> Val {
    let pres = xa_std_parse_lisp_try(line);
    if (!(al_eq(al_at(pres, 0), sym("ok")))) {
        None
    } else {
        let parsed = al_at(pres, 1);
        if (pairp(head(parsed)) && tail(parsed).is_none() && al_eq(head(head(parsed)), sym("eval"))) {
            let v = xa_nth_safe(7, head(parsed));
            if al_eq(v, sym("strict")) {
                sym("strict")
            } else if (!v.is_none()) {
                true
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Spawn a CPU/AS/time-bounded child compiler subprocess to execute a daemon `(eval ...)` request safely.
// !caps: (!exec !net)
pub fn xa_uxd_handle_eval(cfd: Val, line: String) -> Val {
    let tcm = xa_uxd_eval_tc_mode(line);
    let cmd = (if al_eq(tcm, sym("strict")) { "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --strict-types --call xa-uxd-eval-worker" } else { (if (!tcm.is_none()) { "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --no-typecheck --call xa-uxd-eval-worker" } else { "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --call xa-uxd-eval-worker" }) });
    let res = sys_exec(vec!["/bin/sh", "-c", cmd], concat(line, "\n"));
    let out = head(tail(res));
    if ((head(res) == 0) && (out.len() > 0) && (out.len() <= 262144)) {
        xa_uxd_reply_close(cfd, concat(xa_uxd_one_line(out), "\n"))
    } else {
        xa_uxd_reply_close(cfd, "ERR eval worker failed or exceeded a resource limit\n")
    }
}

/// Parse one `(compile-v2 ...)` wire line (pure `xa-std-parse-lisp-try`), validate it under `xa-try`, read its sources
/// and expand user macros: `(t req forms . privmap)` or `(nil . err-msg)`.
// !caps: (!try !fs !jit)
pub fn xa_uxd_prep_compile(line: String, fingerprint: Val) -> Val {
    let pres = xa_std_parse_lisp_try(line);
    if (!(al_eq(al_at(pres, 0), sym("ok")))) {
        cons(None, "parse error")
    } else {
        let parsed = al_at(pres, 1);
        if (!(pairp(head(parsed)) && tail(parsed).is_none() && al_eq(head(head(parsed)), sym("compile-v2")))) {
            cons(None, "bad compile request")
        } else {
            let req = head(parsed);
            let rres = xa_try(
                (|| {
                    xa_uxd_read_compile_req(req, fingerprint)
                })
            );
            if (!(al_at(rres, 0) == sym("ok"))) {
                cons(None, xa_uxd_err_text(al_at(rres, 1)))
            } else if (head(al_at(rres, 1))).is_none() {
                cons(None, tail(al_at(rres, 1)))
            } else {
                let ures = xa_expand_user_macros_try(tail(al_at(rres, 1)));
                if head(ures).is_none() {
                    ures
                } else {
                    cons(true, cons(req, tail(ures)))
                }
            }
        }
    }
}

/// Handle the control commands of one request line (`(ping)`, `(identity)`, `(eval ...)`, oversized and unknown
/// requests reply and return t; `(quit)` replies and returns nil); a `(compile-v2 ...)` line returns 'compile.
// !caps: (!exec !net)
pub fn xa_uxd_dispatch_control(cfd: Val, line: Val, fingerprint: Val) -> Val {
    if (line == "(ping)") {
        let _ = xa_uxd_reply_close(cfd, "PONG\n");
        true
    } else if (line == "(identity)") {
        let _ = xa_uxd_reply_close(cfd, concat("PONG ", concat(fingerprint, "\n")));
        true
    } else if (line == "(quit)") {
        let _ = xa_uxd_reply_close(cfd, "BYE\n");
        None
    } else if (line.len() > 65535) {
        let _ = xa_uxd_reply_close(cfd, "ERR daemon request too large\n");
        true
    } else if al_truthy(&(string_eq_at(line, 0, "(eval "))) {
        let _ = xa_uxd_handle_eval(cfd, line);
        true
    } else if al_truthy(&(string_eq_at(line, 0, "(compile-v2 "))) {
        sym("compile")
    } else {
        let _ = xa_uxd_reply_close(cfd, "ERR unknown command\n");
        true
    }
}

/// Route one daemon request: control and eval commands plus compiles; returns nil after `(quit)`.
// !caps: (!exec !net !try !fs !jit)
pub fn xa_uxd_dispatch_air(cfd: Val, line: Val, fingerprint: Val) -> Val {
    let ctl = xa_uxd_dispatch_control(cfd, line, fingerprint);
    if (!(al_eq(ctl, sym("compile")))) {
        ctl
    } else {
        let pr = xa_uxd_prep_compile(line, fingerprint);
        let _ = xa_uxd_reply_close(cfd, if al_truthy(&(head(pr))) {
            xa_uxd_compile_air_reply(head(tail(pr)), tail(tail(pr)))
        } else {
            xa_uxd_err_line(tail(pr))
        });
        true
    }
}

/// Close the daemon's listening socket and unlink its path (after `(quit)` or an accept failure), returning 0.
// !caps: (!net !fs)
pub fn xa_uxd_shutdown(lfd: Val, sock_path: Val) -> Val {
    let _ = unix_close(lfd);
    let _2 = sys_unlink(sock_path);
    0
}

/// Accept loop of the warm compile daemon: serve one bounded request line per connection until `(quit)`.
// !caps: (!exec !net !try !fs !jit)
pub fn xa_uxd_loop_air(lfd: Val, sock_path: Val, fingerprint: Val) -> Val {
    let cfd = unix_accept(lfd);
    if cfd.is_none() {
        xa_uxd_shutdown(lfd, sock_path)
    } else {
        let line = unix_read_line_bounded(cfd, 65535, 2000);
        if (line.is_none() || (line.len() == 0)) {
            let _ = unix_close(cfd);
            xa_uxd_loop_air(lfd, sock_path, fingerprint)
        } else if al_truthy(&(xa_uxd_dispatch_air(cfd, line, fingerprint))) {
            xa_uxd_loop_air(lfd, sock_path, fingerprint)
        } else {
            xa_uxd_shutdown(lfd, sock_path)
        }
    }
}

/// Fingerprint this daemon's own executable (`stat` of `/proc/$PPID/exe` from a child shell) as `dev:ino:size:mtime`.
// !caps: !exec
pub fn xa_uxd_self_fingerprint() -> Val {
    let identity = sys_exec(vec!["/bin/sh", "-c", "exec /usr/bin/stat -Lc '%d:%i:%s:%Y' -- \"/proc/$PPID/exe\""], "");
    if (!(head(identity) == 0)) {
        panic!("{}", "could not fingerprint running compiler");
    } else {
        let fp = head(tail(identity));
        (&fp[0..(fp.len() - 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Warm compiler daemon (`alien --daemon-start`): listens on `sock-path` and serves AIR x86-64 compiles, evals and
/// control requests.
// !caps: (!exec !net !try !fs !jit)
pub fn xa_unix_daemon_serve_air(sock_path: Val) -> Val {
    let fingerprint = xa_uxd_self_fingerprint();
    let lfd = unix_listen(sock_path);
    if lfd.is_none() {
        panic!("{}", concat("unix-listen failed: ", sock_path));
    } else {
        xa_uxd_loop_air(lfd, sock_path, fingerprint)
    }
}

/// Format a non-negative integer as a Lean 4 `Nat` literal (defaulting invalid values to `999` to fail closed).
pub fn xa_lean_nat(n: Val) -> Val {
    if (numberp(n) && (n >= 0)) {
        n.to_string()
    } else {
        "999"
    }
}

/// Format a signed integer as a Lean 4 `Int` literal (parenthesizing negatives; invalid values emit out-of-range sentinel).
pub fn xa_lean_int(n: Val) -> Val {
    if numberp(n).is_none() {
        "18446744073709551616"
    } else if (n < 0) {
        xa_cat3("(", n.to_string(), ")")
    } else {
        n.to_string()
    }
}

/// Emit a `.invalidOp` Lean 4 `RawEncCheck` record so unrecognized/unresolved IR opcodes fail verification closed.
pub fn xa_lean_push_invalid(op: Val, acc: Val) -> Val {
    cons(concat(".invalidOp ", xa_lean_nat(op)), acc)
}

/// Emit a `.branchRel` Lean 4 `RawEncCheck` with the resolved 32-bit PC-relative displacement.
pub fn xa_lean_push_br(op: Val, lbl: Val, nextva: Val, tbl: Val, acc: Val) -> Val {
    let dst = xa_sb_get_val(lbl, tbl);
    if dst.is_none() {
        xa_lean_push_invalid(op, acc)
    } else {
        let rel = (dst - nextva);
        cons(xa_cat4(".branchRel ", xa_lean_nat(op), " ", xa_lean_int(rel)), acc)
    }
}

/// Emit a `.branchRel8` Lean 4 `RawEncCheck` with the resolved 8-bit short-branch displacement.
pub fn xa_lean_push_br8(op: Val, lbl: Val, nextva: Val, tbl: Val, acc: Val) -> Val {
    let dst = xa_sb_get_val(lbl, tbl);
    if dst.is_none() {
        xa_lean_push_invalid(op, acc)
    } else {
        let rel = (dst - nextva);
        cons(xa_cat4(".branchRel8 ", xa_lean_nat(op), " ", xa_lean_int(rel)), acc)
    }
}

/// Emit a `.regReg` Lean 4 `RawEncCheck` recording opcode and register operand indices.
pub fn xa_lean_push_regreg(op: Val, dst: Val, src: Val, acc: Val) -> Val {
    cons(
        xa_cat5(".regReg ", xa_lean_nat(op), " ", xa_lean_nat(dst), concat(" ", xa_lean_nat(src))),
        acc
    )
}

/// Emit a `.regMem` Lean 4 `RawEncCheck` recording opcode, register, base register, and displacement.
pub fn xa_lean_push_regmem(op: Val, reg: Val, base: Val, disp: Val, acc: Val) -> Val {
    let p1 = xa_cat5(".regMem ", xa_lean_nat(op), " ", xa_lean_nat(reg), " ");
    cons(xa_cat4(p1, xa_lean_nat(base), " ", xa_lean_int(disp)), acc)
}

/// Emit a `.memImm32` Lean 4 `RawEncCheck` for a `mov qword [base+disp], imm32` store (opcode 142 `mov-mi64`, e.g. the
/// `-O2` GC slot-count stores and nil fills of `xa-gcd-rewrite`), recording base register, displacement, and immediate.
pub fn xa_lean_push_memimm(op: Val, base: Val, disp: Val, imm: Val, acc: Val) -> Val {
    let p1 = xa_cat5(".memImm32 ", xa_lean_nat(op), " ", xa_lean_nat(base), " ");
    cons(xa_cat4(p1, xa_lean_int(disp), " ", xa_lean_int(imm)), acc)
}

/// Emit a `.sibOp` Lean 4 `RawEncCheck` recording opcode, register, base, index, scale, and displacement.
pub fn xa_lean_push_sib(op: Val, reg: Val, base: Val, idx: Val, scale: Val, disp: Val, acc: Val) -> Val {
    let p1 = xa_cat5(".sibOp ", xa_lean_nat(op), " ", xa_lean_nat(reg), " ");
    let p2 = xa_cat5(xa_lean_nat(base), " ", xa_lean_nat(idx), " ", xa_lean_nat(scale));
    cons(xa_cat4(p1, p2, " ", xa_lean_int(disp)), acc)
}

/// Emit a `.vexOp` Lean 4 `RawEncCheck` recording a 3-register AVX/VEX opcode and operand register indices.
pub fn xa_lean_push_vex(op: Val, dst: Val, src1: Val, src2: Val, acc: Val) -> Val {
    let p1 = xa_cat5(".vexOp ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ");
    cons(xa_cat4(p1, xa_lean_nat(src1), " ", xa_lean_nat(src2)), acc)
}

/// Emit a `.vexImm` Lean 4 `RawEncCheck` recording a VEX opcode with an 8-bit immediate.
pub fn xa_lean_push_veximm(op: Val, dst: Val, src: Val, imm8: Val, acc: Val) -> Val {
    let p1 = xa_cat5(".vexImm ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ");
    cons(xa_cat4(p1, xa_lean_nat(src), " ", xa_lean_nat(imm8)), acc)
}

/// Emit a `.aluImm32` Lean 4 `RawEncCheck` recording an ALU/TLS immediate instruction.
pub fn xa_lean_push_aluimm(op: Val, dst: Val, imm: Val, acc: Val) -> Val {
    let p1 = xa_cat5(".aluImm32 ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ");
    cons(concat(p1, xa_lean_int(imm)), acc)
}

/// Emit a `.shiftImm` Lean 4 `RawEncCheck` recording a shift-by-immediate instruction.
pub fn xa_lean_push_shiftimm(op: Val, dst: Val, imm: Val, acc: Val) -> Val {
    let p1 = xa_cat5(".shiftImm ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ");
    cons(concat(p1, xa_lean_int(imm)), acc)
}

/// Emit a `.movImm64` Lean 4 `RawEncCheck` recording a 64-bit immediate move.
pub fn xa_lean_push_movimm(dst: Val, imm: Val, acc: Val) -> Val {
    cons(xa_cat4(".movImm64 ", xa_lean_nat(dst), " ", xa_lean_int(imm)), acc)
}

/// Translate one x86-64 IR instruction at virtual address `va` into Lean 4 `RawEncCheck` encoding-bounds obligations
/// (`setcc r8` / `movzx r32, r8` / `bswap r32` as one-register `.regReg`; `lea` with base+index*2^scale+disp32 as `.sibOp`;
/// `vmovapd ymm, ymm` as a two-register `.vexOp`; `mov qword gs:[disp32], imm32` as a base-0 `.memImm32`).
pub fn xa_lean_inst_checks(ins: Val, va: Val, tbl: Val, acc: Val) -> Val {
    let op = head(ins);
    match op {
        0 | 21 | 46 | 48 | 49 | 50 | 51 | 52 | 53 | 54 | 55 | 68 | 75 | 103 | 104 | 105 => {
            acc
        }
        47 => {
            if (!(al_truthy(&(xa_sb_has_p(nth(1, ins), tbl))))) {
                xa_lean_push_invalid(47, acc)
            } else {
                acc
            }
        }
        1 | 22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 | 30 | 37 | 56 | 69 | 78 | 139 | 79 | 80 | 82 | 83 | 84 | 85 | 86 | 87 | 88 | 89 | 90 | 91 | 92 | 93 | 94 | 99 | 100 | 101 | 102 | 116 | 117 | 118 | 119 | 132 | 133 | 152 | 153 | 154 | 156 | 158 | 159 | 160 | 163 | 168 => {
            xa_lean_push_regreg(op, nth(1, ins), nth(2, ins), acc)
        }
        2 | 14 | 38 | 81 | 95 | 97 | 106 | 111 | 114 | 121 | 126 | 127 | 134 | 135 | 143 => {
            xa_lean_push_regmem(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        3 | 39 | 72 | 73 | 74 | 96 | 98 | 107 | 115 | 122 | 128 | 136 | 144 | 151 => {
            xa_lean_push_regmem(op, nth(3, ins), nth(1, ins), nth(2, ins), acc)
        }
        4 => {
            xa_lean_push_movimm(nth(1, ins), nth(2, ins), acc)
        }
        142 => {
            xa_lean_push_memimm(142, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        5 => {
            xa_lean_push_br(5, nth(2, ins), (va + 6), tbl, acc)
        }
        6 => {
            xa_lean_push_br8(6, nth(2, ins), (va + 2), tbl, acc)
        }
        7 => {
            xa_lean_push_br(7, nth(1, ins), (va + 5), tbl, acc)
        }
        8 => {
            xa_lean_push_br8(8, nth(1, ins), (va + 2), tbl, acc)
        }
        9 => {
            xa_lean_push_br(9, nth(1, ins), (va + 5), tbl, acc)
        }
        10 | 11 | 12 | 13 | 31 | 32 | 33 | 70 => {
            xa_lean_push_aluimm(op, nth(1, ins), nth(2, ins), acc)
        }
        15 | 16 => {
            let a1 = xa_lean_push_regreg(op, nth(1, ins), nth(1, ins), acc);
            xa_lean_push_br(op, nth(2, ins), (va + 7), tbl, a1)
        }
        17 => {
            let a1 = xa_lean_push_regreg(17, nth(2, ins), nth(2, ins), acc);
            xa_lean_push_br(17, nth(1, ins), (va + 7), tbl, a1)
        }
        18 | 19 | 57 | 58 | 59 | 60 | 61 | 62 | 63 | 64 | 65 | 66 | 67 | 138 => {
            xa_lean_push_regreg(op, nth(1, ins), nth(1, ins), acc)
        }
        20 => {
            xa_lean_push_aluimm(20, 0, nth(1, ins), acc)
        }
        34 | 35 | 36 | 137 => {
            xa_lean_push_shiftimm(op, nth(1, ins), nth(2, ins), acc)
        }
        40 => {
            xa_lean_push_sib(40, nth(1, ins), nth(2, ins), nth(3, ins), 0, xa_idx_disp(ins), acc)
        }
        41 => {
            xa_lean_push_sib(41, nth(3, ins), nth(1, ins), nth(2, ins), 0, xa_idx_disp(ins), acc)
        }
        42 => {
            xa_lean_push_sib(42, nth(1, ins), nth(2, ins), nth(3, ins), 2, xa_idx_disp(ins), acc)
        }
        120 => {
            xa_lean_push_sib(120, nth(1, ins), nth(2, ins), nth(3, ins), 2, xa_idx_disp(ins), acc)
        }
        43 => {
            xa_lean_push_sib(43, nth(3, ins), nth(1, ins), nth(2, ins), 2, xa_idx_disp(ins), acc)
        }
        44 => {
            xa_lean_push_sib(44, nth(1, ins), nth(2, ins), nth(3, ins), 3, xa_idx_disp(ins), acc)
        }
        45 => {
            xa_lean_push_sib(45, nth(3, ins), nth(1, ins), nth(2, ins), 3, xa_idx_disp(ins), acc)
        }
        71 => {
            xa_lean_push_aluimm(71, nth(2, ins), nth(1, ins), acc)
        }
        76 | 145 => {
            xa_lean_push_regreg(op, nth(2, ins), nth(3, ins), acc)
        }
        148 => {
            xa_lean_push_sib(148, nth(1, ins), nth(2, ins), nth(3, ins), nth(4, ins), nth(5, ins), acc)
        }
        77 => {
            let a1 = xa_lean_push_regreg(77, nth(1, ins), nth(2, ins), acc);
            xa_lean_push_aluimm(77, nth(1, ins), nth(3, ins), a1)
        }
        108 | 109 | 110 | 113 | 123 | 124 | 125 | 129 | 130 | 131 | 161 | 162 => {
            xa_lean_push_vex(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        112 | 155 | 157 => {
            xa_lean_push_veximm(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        164 => {
            xa_lean_push_vex(164, nth(1, ins), nth(2, ins), nth(2, ins), acc)
        }
        140 => {
            xa_lean_push_regreg(140, nth(2, ins), nth(2, ins), acc)
        }
        141 => {
            xa_lean_push_regreg(141, nth(1, ins), nth(1, ins), acc)
        }
        150 => {
            xa_lean_push_memimm(150, 0, nth(1, ins), nth(2, ins), acc)
        }
        _ => {
            xa_lean_push_invalid(op, acc)
        }
    }
}

/// Walk relaxed IR instructions tracking byte offsets to accumulate Lean 4 `RawEncCheck` items.
pub fn xa_lean_collect_ir_raw(insts: Val, pos: Val, vbase: Val, tbl: Val, acc: Val) -> Val {
    if insts.is_none() {
        acc
    } else {
        let ins = head(insts);
        let sz = xa_inst_size(ins, pos);
        let va = al_wrap((vbase + pos));
        let nacc = xa_lean_inst_checks(ins, va, tbl, acc);
        xa_lean_collect_ir_raw(tail(insts), al_wrap((pos + sz)), vbase, tbl, nacc)
    }
}

/// Collect Lean 4 `RawEncCheck` items for VEX/SIMD, SHA-NI, SIB, and extended runtime instructions emitted by the shared runtime.
pub fn xa_lean_collect_rt_vex_loop(insts: Val, pos: Val, vbase: Val, tbl: Val, acc: Val) -> Val {
    if insts.is_none() {
        acc
    } else {
        let ins = head(insts);
        let sz = xa_inst_size(ins, pos);
        let op = head(ins);
        if (((op >= 106) && (op <= 135)) ||
            (op == 142) ||
            ((op >= 151) && (op <= 163)) ||
            ((op >= 40) && (op <= 45))) {
            let va = al_wrap((vbase + pos));
            let nacc = xa_lean_inst_checks(ins, va, tbl, acc);
            xa_lean_collect_rt_vex_loop(tail(insts), al_wrap((pos + sz)), vbase, tbl, nacc)
        } else {
            xa_lean_collect_rt_vex_loop(tail(insts), al_wrap((pos + sz)), vbase, tbl, acc)
        }
    }
}

/// Format a non-empty list of Lean 4 check terms as an indented `[ ... ]` list literal.
pub fn xa_lean_fmt_items_loop(items: Val, first: Val, acc: Val) -> Val {
    if items.is_none() {
        xa_join_rev(cons("  ]\n", acc))
    } else {
        let pfx = (if al_truthy(&(first)) { "  [ " } else { "  , " });
        xa_lean_fmt_items_loop(tail(items), None, cons(xa_cat3(pfx, head(items), "\n"), acc))
    }
}

/// Format a list of Lean 4 `RawEncCheck` terms (or `[]` when empty).
pub fn xa_lean_fmt_checks(items: Val) -> Val {
    if items.is_none() {
        "  []\n"
    } else {
        xa_lean_fmt_items_loop(items, true, None)
    }
}

/// Wrap collected `RawEncCheck` items into a complete Lean 4 file proving `verifyRawIRStream` and `allRawEncBoundsOK`.
pub fn xa_lean_format_live_ir(items: Val) -> Val {
    let hdr = "import alien_compiler_proofs\nopen AlienCompilerProofs\n\nnamespace AlienLiveIR\n\nset_option maxRecDepth 65536\nset_option maxHeartbeats 4000000\n\ndef liveIRChecks : List RawEncCheck :=\n";
    let body = xa_lean_fmt_checks(items);
    let ftr = "\ntheorem live_ir_encoding_valid :\n    verifyRawIRStream liveIRChecks = true /\\\n    allRawEncBoundsOK liveIRChecks := by\n  have h : verifyRawIRStream liveIRChecks = true := by decide\n  exact And.intro h (verifyRawIRStream_sound liveIRChecks h)\n\n#print axioms live_ir_encoding_valid\n\nend AlienLiveIR\n";
    xa_cat3(hdr, body, ftr)
}

/// Escape backslashes, quotes, and control characters when serializing IR string operands to S-expressions.
pub fn xa_ir_sexp_esc_loop(s: Val, i: Val, start: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        if acc.is_none() {
            xa_cat3("\"", s, "\"")
        } else {
            let tail_2 = if (start < n) {
                cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            xa_join_rev(cons("\"", tail_2))
        }
    } else {
        let c = al_at(s, i);
        let esc = {
            match c {
                92 => {
                    "\\\\"
                }
                34 => {
                    "\\\""
                }
                10 => {
                    "\\n"
                }
                13 => {
                    "\\r"
                }
                9 => {
                    "\\t"
                }
                _ => {
                    None
                }
            }
        };
        if esc.is_none() {
            xa_ir_sexp_esc_loop(s, al_wrap((i + 1)), start, n, acc)
        } else {
            let a1 = (if acc.is_none() { cons("\"", acc) } else { acc });
            let a2 = if (start < i) {
                cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), a1)
            } else {
                a1
            };
            xa_ir_sexp_esc_loop(s, al_wrap((i + 1)), al_wrap((i + 1)), n, cons(esc, a2))
        }
    }
}

/// Serialize a string as a double-quoted escaped S-expression literal.
pub fn xa_ir_sexp_esc(s: Val) -> Val {
    xa_ir_sexp_esc_loop(s, 0, 0, s.len(), None)
}

/// Format a single IR instruction argument (number, string, bool, or symbol) as S-expression text.
pub fn xa_ir_sexp_arg(v: Val) -> Val {
    if numberp(v) {
        v.to_string()
    } else if stringp(v) {
        xa_ir_sexp_esc(v)
    } else if v.is_none() {
        "nil"
    } else if al_eq(v, true) {
        "t"
    } else if symbolp(v) {
        v.to_string()
    } else {
        xa_ir_sexp_esc(v.to_string())
    }
}

/// Format remaining operands of an instruction with 4+ arguments into an S-expression line.
pub fn xa_ir_sexp_args_loop(args: Val, acc: Val) -> Val {
    if args.is_none() {
        xa_join_rev(cons(")\n", acc))
    } else {
        xa_ir_sexp_args_loop(tail(args), cons(xa_ir_sexp_arg(head(args)), cons(" ", acc)))
    }
}

/// Format one IR instruction tuple as a single-line S-expression (summarizing opcode 48 ASCII blobs by byte length).
pub fn xa_ir_sexp_inst(ins: Val) -> Val {
    let op = head(ins);
    if (op == 48) {
        let arg = nth(1, ins);
        let n = (if stringp(arg) { arg.len() } else { (if numberp(arg) { arg } else { 0 }) });
        xa_cat3("(48 ", n.to_string(), ")\n")
    } else {
        let args = tail(ins);
        if args.is_none() {
            xa_cat3("(", op.to_string(), ")\n")
        } else {
            let a0 = xa_ir_sexp_arg(head(args));
            let r1 = tail(args);
            if r1.is_none() {
                xa_cat5("(", op.to_string(), " ", a0, ")\n")
            } else {
                let a1 = xa_ir_sexp_arg(head(r1));
                let r2 = tail(r1);
                if r2.is_none() {
                    xa_cat4(xa_cat4("(", op.to_string(), " ", a0), " ", a1, ")\n")
                } else {
                    let a2 = xa_ir_sexp_arg(head(r2));
                    let r3 = tail(r2);
                    if r3.is_none() {
                        xa_cat4(xa_cat4("(", op.to_string(), " ", a0), xa_cat3(" ", a1, " "), a2, ")\n")
                    } else {
                        xa_ir_sexp_args_loop(args, cons(op.to_string(), cons("(", None)))
                    }
                }
            }
        }
    }
}

/// Serialize a list of IR instructions into an S-expression list body.
pub fn xa_ir_sexp_list_loop(insts: Val, acc: Val) -> Val {
    if insts.is_none() {
        xa_join_rev(cons(")", acc))
    } else {
        xa_ir_sexp_list_loop(tail(insts), cons(xa_ir_sexp_inst(head(insts)), acc))
    }
}

/// Serialize an IR instruction sequence as a parenthesized S-expression list.
pub fn xa_ir_sexp_list(insts: Val) -> Val {
    if insts.is_none() {
        "()"
    } else {
        xa_ir_sexp_list_loop(insts, cons("(\n", None))
    }
}

/// Assemble a raw code-IR instruction list directly into a minimal packed ELF64 binary (used by encoder/oracle tests).
pub fn xa_assemble_raw_ir_elf(codeinsts: Val) -> Val {
    xa_emit_elf_packed(codeinsts, None, 0)
}

/// Emit GNU assembler (`.s`) text for a raw code-IR instruction list to `out-path`.
// !caps: !fs-rw
pub fn xa_emit_raw_ir_gas_to(codeinsts: Val, out_path: Val) -> Val {
    let txt = xa_emit_gas(codeinsts, None, 0);
    let _ = write_file(out_path, txt);
    "OK"
}

/// Return the byte length represented by one encoded assembler chunk (string, negative zero-fill, or packed word).
pub fn xa_enc_chunk_len(ch: Val) -> Val {
    if stringp(ch) {
        ch.len()
    } else if (ch < 0) {
        (0 - ch)
    } else {
        (ch >> 56)
    }
}

/// Sum the encoded byte lengths of all chunks produced for a single IR instruction.
pub fn xa_enc_chunks_len(chs: Val, acc: Val) -> Val {
    if chs.is_none() {
        acc
    } else {
        xa_enc_chunks_len(tail(chs), (acc + xa_enc_chunk_len(head(chs))))
    }
}

/// Verify every instruction's `xa-inst-size` prediction matches its actual `xa-enc-inst-raw` byte length and final `codeend`.
pub fn xa_check_enc_sizes_loop(insts: Val, pos: Val, codeend: Val, tbl: Val, idx: Val) -> Val {
    if insts.is_none() {
        if (!(pos == codeend)) {
            panic!("{}", xa_cat4("enc-size total mismatch: pos=", pos.to_string(), " codeend=", codeend.to_string()));
        } else {
            concat("OK:", idx.to_string())
        }
    } else {
        let ins = head(insts);
        let sz = xa_inst_size(ins, pos);
        let va = (4194304 + pos);
        let chs = xa_enc_inst_raw(ins, va, tbl, None);
        let actual = xa_enc_chunks_len(chs, 0);
        if (!(actual == sz)) {
            panic!("{}", xa_cat5(
    xa_cat4("enc-size mismatch at idx=", idx.to_string(), " op=", head(ins).to_string()),
    " expected=",
    sz.to_string(),
    " actual=",
    actual.to_string()
));
        } else {
            xa_check_enc_sizes_loop(tail(insts), (pos + sz), codeend, tbl, (idx + 1))
        }
    }
}

/// Self-check that relaxation size predictions match exact emitted machine-code sizes for an IR sequence.
pub fn xa_check_enc_sizes(codeinsts: Val) -> Val {
    let ninsts = xa_norm_insts(codeinsts);
    let rel = xa_relax_code_chunk(ninsts, 176, 4194304, None);
    let codeend = head(rel);
    let tbl1 = nth(1, rel);
    let rcode = nth(2, rel);
    xa_check_enc_sizes_loop(rcode, 176, codeend, tbl1, 0)
}

/// Check whether an S-expression form is a `(defmacro ...)` definition.
pub fn xa_umac_form_is_defmacro_p(f: Val) -> Val {
    (pairp(f) && (symbolp(head(f)) && (string_downcase(head(f).to_string()) == "defmacro")))
}

/// Iteratively scan top-level forms and nested `(module ...)` blocks to detect any `defmacro` definition.
pub fn xa_umac_has_defmacro_loop(stk: Val) -> Val {
    if pairp(stk).is_none() {
        None
    } else {
        let f = head(stk);
        let rem = tail(stk);
        if al_truthy(&(xa_umac_form_is_defmacro_p(f))) {
            true
        } else if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "module") &&
            pairp(tail(f)) &&
            pairp(tail(tail(f)))) {
            xa_umac_has_defmacro_loop(xa_mod_push_any(tail(tail(f)), rem))
        } else {
            xa_umac_has_defmacro_loop(rem)
        }
    }
}

/// Fast check determining whether a program contains any user `defmacro` requiring native sandbox expansion.
pub fn xa_umac_has_defmacro_p(forms: Val) -> Val {
    xa_umac_has_defmacro_loop(forms)
}

/// Push all elements of a vector literal onto a symbol-scanning worklist.
pub fn xa_umac_push_vec(v: Val, i: Val, n: Val, stk: Val) -> Val {
    if (i >= n) {
        stk
    } else {
        xa_umac_push_vec(v, (i + 1), n, cons(al_at(v, i), stk))
    }
}

/// Check whether a symbol name begins with the expander's reserved `__xam_` prefix.
pub fn xa_umac_xam_pfx_p(s: Val) -> Val {
    (
        (s.len() >= 6) &&
        (
            (al_at(s, 0) == 95) &&
            (
                (al_at(s, 1) == 95) &&
                ((&string_downcase(s)[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xam_")
            )
        )
    )
}

/// Verify the digit-and-underscore suffix of a compiler-generated `__xam_p<digits>_<name>` hygienic macro parameter.
pub fn xa_umac_xam_pre_digits_p(low: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let c = al_at(low, i);
        if (c == 95) {
            ((i > 7) && ((i + 1) < n))
        } else if ((c >= 48) && (c <= 57)) {
            xa_umac_xam_pre_digits_p(low, (i + 1), n)
        } else {
            None
        }
    }
}

/// Recognize a valid compiler-synthesized `__xam_p<N>_<name>` pre-pass hygienic symbol.
pub fn xa_umac_xam_pre_p(s: Val) -> Val {
    let low = string_downcase(s);
    let n = low.len();
    if (n >= 10) {
        if ((&low[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xam_p") {
            xa_umac_xam_pre_digits_p(low, 7, n)
        } else {
            None
        }
    } else {
        None
    }
}

/// Check whether a symbol violates the reserved `__xam_` namespace (optionally allowing `__xam_p*` placeholders).
pub fn xa_umac_xam_bad_p(s: Val, allow_pre: Val) -> Val {
    if al_truthy(&(xa_umac_xam_pfx_p(s))) {
        (allow_pre.is_none() || xa_umac_xam_pre_p(s).is_none())
    } else {
        None
    }
}

/// Walk user code (lists and vectors) rejecting any forbidden `__xam_*` symbol.
pub fn xa_umac_chk_no_xam_in(stk: Val, allow_pre: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            if al_truthy(&(xa_umac_xam_bad_p(e.to_string(), allow_pre))) {
                panic!("{}", concat("Forbidden internal macro symbol in user code: ", e.to_string()));
            } else {
                xa_umac_chk_no_xam_in(rem, allow_pre)
            }
        } else if pairp(e) {
            xa_umac_chk_no_xam_in(cons(head(e), cons(tail(e), rem)), allow_pre)
        } else if vecp(e) {
            xa_umac_chk_no_xam_in(xa_umac_push_vec(e, 0, e.len(), rem), allow_pre)
        } else {
            xa_umac_chk_no_xam_in(rem, allow_pre)
        }
    }
}

/// Walk user code rejecting any `__xam_p*` placeholder symbol before hygienic rewriting.
pub fn xa_umac_chk_no_xam_pre_only(stk: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            if al_truthy(&(xa_umac_xam_pre_p(e.to_string()))) {
                panic!("{}", concat("Forbidden internal macro symbol in user code: ", e.to_string()));
            } else {
                xa_umac_chk_no_xam_pre_only(rem)
            }
        } else if pairp(e) {
            xa_umac_chk_no_xam_pre_only(cons(head(e), cons(tail(e), rem)))
        } else if vecp(e) {
            xa_umac_chk_no_xam_pre_only(xa_umac_push_vec(e, 0, e.len(), rem))
        } else {
            xa_umac_chk_no_xam_pre_only(rem)
        }
    }
}

/// Recognize a capability annotation symbol starting with `!` (such as `!fs` or `!net`).
pub fn xa_umac_cap_atom_p(x: Val) -> Val {
    (symbolp(x) && ((x.to_string().len() > 1) && (al_at(x.to_string(), 0) == 33)))
}

/// Recognize a single `!cap` symbol or parenthesized `(!cap ...)` capability list on a function header.
pub fn xa_umac_cap_spec_p(x: Val) -> Val {
    al_or(xa_umac_cap_atom_p(x), || (if pairp(x) { xa_umac_cap_atom_p(head(x)) } else { None }))
}

/// Predicate identifying core special forms, keywords, and internal prefixes that a user `defmacro` is forbidden to redefine.
pub fn xa_umac_reserved_p(hn: Val) -> Val {
    (
        (hn == "nil") ||
        (
            (hn == "t") ||
            (
                (hn == "quote") ||
                (
                    (hn == "quasiquote") ||
                    (
                        (hn == "unquote") ||
                        (
                            (hn == "unquote-splicing") ||
                            (
                                (hn == "if") ||
                                (
                                    (hn == "cond") ||
                                    (
                                        (hn == "case") ||
                                        (
                                            (hn == "match") ||
                                            (
                                                (hn == "recv-match") ||
                                                (
                                                    (hn == "let") ||
                                                    (
                                                        (hn == "let*") ||
                                                        (
                                                            (hn == "par-let") ||
                                                            (
                                                                (hn == "mv-let") ||
                                                                (
                                                                    (hn == "bind") ||
                                                                    (
                                                                        (hn == "lambda") ||
                                                                        (
                                                                            (hn == "progn") ||
                                                                            (
                                                                                (hn == "and") ||
                                                                                (
                                                                                    (hn == "or") ||
                                                                                    (
                                                                                        (hn == "def") ||
                                                                                        (
                                                                                            (hn == "defun") ||
                                                                                            (
                                                                                                (hn == "def-") ||
                                                                                                (
                                                                                                    (hn == "defun-local") ||
                                                                                                    (
                                                                                                        (hn == "defmacro") ||
                                                                                                        (
                                                                                                            (hn == "struct") ||
                                                                                                            (
                                                                                                                (hn == "defstruct") ||
                                                                                                                (
                                                                                                                    (hn == "data") ||
                                                                                                                    (
                                                                                                                        (hn == "type") ||
                                                                                                                        (
                                                                                                                            (hn == "trait") ||
                                                                                                                            (
                                                                                                                                (hn == "impl") ||
                                                                                                                                (
                                                                                                                                    (hn == "module") ||
                                                                                                                                    (
                                                                                                                                        (hn == "import") ||
                                                                                                                                        (
                                                                                                                                            (hn == "export") ||
                                                                                                                                            (
                                                                                                                                                (hn == "law") ||
                                                                                                                                                (
                                                                                                                                                    (hn == "bidi-law") ||
                                                                                                                                                    (
                                                                                                                                                        (hn == "verify-theorem") ||
                                                                                                                                                        (
                                                                                                                                                            (hn == "requires") ||
                                                                                                                                                            (
                                                                                                                                                                (hn == "ensures") ||
                                                                                                                                                                (
                                                                                                                                                                    (hn == "decreases") ||
                                                                                                                                                                    (
                                                                                                                                                                        (hn == "setq") ||
                                                                                                                                                                        (
                                                                                                                                                                            (hn == "defvar") ||
                                                                                                                                                                            (
                                                                                                                                                                                (hn == "while") ||
                                                                                                                                                                                (
                                                                                                                                                                                    (hn == "with-arena") ||
                                                                                                                                                                                    (
                                                                                                                                                                                        (hn == "catch-return") ||
                                                                                                                                                                                        (
                                                                                                                                                                                            (hn == "return-val") ||
                                                                                                                                                                                            (
                                                                                                                                                                                                (hn == "values") ||
                                                                                                                                                                                                (
                                                                                                                                                                                                    (hn == "future") ||
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (hn == "map") ||
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (hn == "->>") ||
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (hn.len() >= 5) &&
                                                                                                                                                                                                                    ((&hn[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")
                                                                                                                                                                                                                ) ||
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (hn.len() >= 6) &&
                                                                                                                                                                                                                        ((&hn[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xam_")
                                                                                                                                                                                                                    ) ||
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            (hn.len() >= 7) &&
                                                                                                                                                                                                                            ((&hn[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-")
                                                                                                                                                                                                                        ) ||
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            (hn.len() >= 8) &&
                                                                                                                                                                                                                            ((&hn[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-pvec-")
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
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Parse and validate a `defmacro` parameter list (fixed params plus optional dotted or `&rest` tail), rejecting duplicates/reserved names.
pub fn xa_umac_parse_params_loop(ps: Val, seen: Val, fixed: Val, mname: Val) -> Val {
    if ps.is_none() {
        cons(reverse(fixed), None)
    } else if symbolp(ps) {
        let pn = string_downcase(ps.to_string());
        if ((pn == "nil") ||
            (pn == "t") ||
            (pn == "&rest") ||
            al_truthy(&(xa_umac_xam_pfx_p(pn))) ||
            al_truthy(&(xa_chk_bad_bind_p(pn, None)))) {
            panic!("{}", concat("Invalid defmacro rest parameter in ", mname));
        } else if (!(xa_avl_get(pn, seen)).is_none()) {
            panic!("{}", concat("Duplicate defmacro parameter ", concat(pn, concat(" in ", mname))));
        } else {
            cons(reverse(fixed), ps)
        }
    } else if pairp(ps) {
        let p = head(ps);
        let tl = tail(ps);
        if (symbolp(p).is_none() || p.is_none() || al_eq(p, true)) {
            panic!("{}", concat("Invalid defmacro parameter in ", mname));
        } else {
            let pn = string_downcase(p.to_string());
            if (pn == "&rest") {
                if (pairp(tl).is_none() ||
                    (!tail(tl).is_none()) ||
                    symbolp(head(tl)).is_none() ||
                    head(tl).is_none() ||
                    al_eq(head(tl), true)) {
                    panic!("{}", concat("Malformed &rest parameter in defmacro ", mname));
                } else {
                    let rn = string_downcase(head(tl).to_string());
                    if ((rn == "&rest") ||
                        al_truthy(&(xa_umac_xam_pfx_p(rn))) ||
                        al_truthy(&(xa_chk_bad_bind_p(rn, None)))) {
                        panic!("{}", concat("Invalid &rest parameter name in defmacro ", mname));
                    } else if (!(xa_avl_get(rn, seen)).is_none()) {
                        panic!("{}", concat("Duplicate defmacro parameter ", concat(rn, concat(" in ", mname))));
                    } else {
                        cons(reverse(fixed), head(tl))
                    }
                }
            } else if (al_truthy(&(xa_umac_xam_pfx_p(pn))) || al_truthy(&(xa_chk_bad_bind_p(pn, None)))) {
                panic!("{}", concat("Invalid defmacro parameter ", concat(pn, concat(" in ", mname))));
            } else if (!(xa_avl_get(pn, seen)).is_none()) {
                panic!("{}", concat("Duplicate defmacro parameter ", concat(pn, concat(" in ", mname))));
            } else {
                xa_umac_parse_params_loop(tl, xa_avl_put(pn, true, seen), cons(p, fixed), mname)
            }
        }
    } else {
        panic!("{}", concat("Malformed parameter list in defmacro ", mname));
    }
}

/// Detect an auto-gensym symbol ending with `#` (e.g., `tmp#`) inside a macro quasiquote and return its stem.
pub fn xa_umac_gs_prefix(s: Val) -> Val {
    if symbolp(s).is_none() {
        None
    } else {
        let st = s.to_string();
        let n = st.len();
        if ((n >= 2) && (al_at(st, (n - 1)) == 35)) {
            (&st[0..(n - 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            None
        }
    }
}

/// Element-by-element auto-gensym/unquote rewriter for `__xa_vec_lit` inside quasiquote templates.
pub fn xa_umac_rw_gs_vec(xs: Val, depth: Val, kstk: Val) -> Val {
    if pairp(xs).is_none() {
        xa_umac_rw_gs_cont(xs, kstk)
    } else {
        xa_umac_rw_gs_eval(head(xs), true, depth, cons(vec![4, tail(xs), depth], kstk))
    }
}

/// CPS-style rewriter lowering `foo#` auto-gensyms in quasiquotes to `,(__xam_mg __xam_mid 'foo')` and wrapping splices in `__xam_spl`.
pub fn xa_umac_rw_gs_eval(expr: Val, qqmode: Val, depth: Val, kstk: Val) -> Val {
    if pairp(expr).is_none() {
        if (al_truthy(&(qqmode)) && (depth == 0)) {
            let pfx = xa_umac_gs_prefix(expr);
            if pfx.is_none() {
                xa_umac_rw_gs_cont(expr, kstk)
            } else {
                xa_umac_rw_gs_cont(vec![sym("unquote"), vec![sym("__xam_mg"), sym("__xam_mid"), pfx]], kstk)
            }
        } else {
            xa_umac_rw_gs_cont(expr, kstk)
        }
    } else if al_truthy(&(qqmode)) {
        let hd = head(expr);
        let tl = tail(expr);
        if (symbolp(hd) && (string_downcase(hd.to_string()) == "__xa_vec_lit")) {
            xa_umac_rw_gs_vec(tl, depth, cons(vec![1, hd], kstk))
        } else if (symbolp(hd) &&
            ((string_downcase(hd.to_string()) == "unquote") ||
                (string_downcase(hd.to_string()) == "unquote-splicing")) &&
            pairp(tl) &&
            tail(tl).is_none()) {
            if (depth == 0) {
                xa_umac_rw_gs_eval(head(tl), None, 0, cons(vec![(if (string_downcase(hd.to_string()) == "unquote-splicing") { 3 } else { 2 }), hd], kstk))
            } else {
                xa_umac_rw_gs_eval(head(tl), true, (depth - 1), cons(vec![2, hd], kstk))
            }
        } else if (symbolp(hd) &&
            (string_downcase(hd.to_string()) == "quasiquote") &&
            pairp(tl) &&
            tail(tl).is_none()) {
            xa_umac_rw_gs_eval(head(tl), true, (depth + 1), cons(vec![2, hd], kstk))
        } else {
            xa_umac_rw_gs_eval(hd, true, depth, cons(vec![0, tl, true, depth], kstk))
        }
    } else {
        let hd = head(expr);
        let tl = tail(expr);
        if (symbolp(hd) &&
            ((string_downcase(hd.to_string()) == "quote") ||
                (string_downcase(hd.to_string()) == "__xa_vec_lit"))) {
            xa_umac_rw_gs_cont(expr, kstk)
        } else if (symbolp(hd) &&
            (string_downcase(hd.to_string()) == "quasiquote") &&
            pairp(tl) &&
            tail(tl).is_none()) {
            xa_umac_rw_gs_eval(head(tl), true, 0, cons(vec![2, hd], kstk))
        } else {
            xa_umac_rw_gs_eval(hd, None, 0, cons(vec![0, tl, None, 0], kstk))
        }
    }
}

/// Continuation dispatcher for the CPS auto-gensym/unquote-splicing macro body rewriter.
pub fn xa_umac_rw_gs_cont(val: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            xa_umac_rw_gs_eval(nth(1, fr), nth(2, fr), nth(3, fr), cons(vec![1, val], rem))
        } else if (kind == 1) {
            xa_umac_rw_gs_cont(cons(nth(1, fr), val), rem)
        } else if (kind == 3) {
            xa_umac_rw_gs_cont(vec![nth(1, fr), vec![sym("__xam_spl"), val]], rem)
        } else if (kind == 4) {
            xa_umac_rw_gs_vec(nth(1, fr), nth(2, fr), cons(vec![1, val], rem))
        } else {
            xa_umac_rw_gs_cont(vec![nth(1, fr), val], rem)
        }
    }
}

/// Parse the numeric expansion id out of a `__mg_<id>_<pfx>` gensym symbol name (returning `-1` on mismatch).
pub fn xa_umac_parse_mg_id_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        -1
    } else {
        let c = al_at(s, i);
        if (c == 95) {
            if (i > 5) {
                acc
            } else {
                -1
            }
        } else if ((c >= 48) && (c <= 57)) {
            xa_umac_parse_mg_id_loop(s, (i + 1), n, ((acc * 10) + (c - 48)))
        } else {
            -1
        }
    }
}

/// Find the highest numeric `__mg_<id>_*` gensym id already present in user source so fresh gensyms never collide.
pub fn xa_umac_max_mg_loop(stk: Val, best: Val) -> Val {
    if stk.is_none() {
        best
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            let raw = x.to_string();
            let n = raw.len();
            if ((n > 6) && (al_at(raw, 0) == 95) && (al_at(raw, 1) == 95)) {
                let s = string_downcase(raw);
                if ((&s[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__mg_") {
                    let v = xa_umac_parse_mg_id_loop(s, 5, n, 0);
                    xa_umac_max_mg_loop(rem, (if (v > best) { v } else { best }))
                } else {
                    xa_umac_max_mg_loop(rem, best)
                }
            } else {
                xa_umac_max_mg_loop(rem, best)
            }
        } else if pairp(x) {
            xa_umac_max_mg_loop(cons(head(x), cons(tail(x), rem)), best)
        } else if vecp(x) {
            xa_umac_max_mg_loop(xa_umac_push_vec(x, 0, x.len(), rem), best)
        } else {
            xa_umac_max_mg_loop(rem, best)
        }
    }
}

/// Collect unique `__mg_<id>_*` symbol names across an AST so cross-wave/batch hygiene checks detect derived collisions.
pub fn xa_umac_mg_uniq_loop(stk: Val, seen: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            let raw = x.to_string();
            let n = raw.len();
            if ((n > 6) && (al_at(raw, 0) == 95) && (al_at(raw, 1) == 95)) {
                let s = string_downcase(raw);
                let v = if ((&s[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__mg_") {
                    xa_umac_parse_mg_id_loop(s, 5, n, 0)
                } else {
                    -1
                };
                if ((v >= 0) && (xa_sb_has_p(s, seen)).is_none()) {
                    xa_umac_mg_uniq_loop(rem, xa_avl_put(s, true, seen), cons(s, acc))
                } else {
                    xa_umac_mg_uniq_loop(rem, seen, acc)
                }
            } else {
                xa_umac_mg_uniq_loop(rem, seen, acc)
            }
        } else if pairp(x) {
            xa_umac_mg_uniq_loop(cons(head(x), cons(tail(x), rem)), seen, acc)
        } else if vecp(x) {
            xa_umac_mg_uniq_loop(xa_umac_push_vec(x, 0, x.len(), rem), seen, acc)
        } else {
            xa_umac_mg_uniq_loop(rem, seen, acc)
        }
    }
}

/// Insert a list of string keys into an AVL set for deduplicating gensym seed lists across batches.
pub fn xa_umac_list_to_avl(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_umac_list_to_avl(tail(xs), xa_avl_put(head(xs), true, acc))
    }
}

/// Collect all literal `__mg_<id>_*` symbol names embedded inside a `defmacro` body so hygiene checks allow them.
pub fn xa_umac_mg_ids_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            let raw = x.to_string();
            let n = raw.len();
            if ((n > 6) && (al_at(raw, 0) == 95) && (al_at(raw, 1) == 95)) {
                let s = string_downcase(raw);
                let v = if ((&s[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__mg_") {
                    xa_umac_parse_mg_id_loop(s, 5, n, 0)
                } else {
                    -1
                };
                xa_umac_mg_ids_loop(rem, (if (v >= 0) { cons(s, acc) } else { acc }))
            } else {
                xa_umac_mg_ids_loop(rem, acc)
            }
        } else if pairp(x) {
            xa_umac_mg_ids_loop(cons(head(x), cons(tail(x), rem)), acc)
        } else if vecp(x) {
            xa_umac_mg_ids_loop(xa_umac_push_vec(x, 0, x.len(), rem), acc)
        } else {
            xa_umac_mg_ids_loop(rem, acc)
        }
    }
}

/// Index generated `<struct>-<field>` and `<struct>-with-<field>` helper names back to their defining `struct` form (a
/// dotted field list stops the walk; `xa-mac-validate-fields` reports it after expansion).
pub fn xa_umac_add_struct_ops(sname: Val, fields: Val, f: Val, hmap: Val) -> Val {
    if (!pairp(fields)) {
        hmap
    } else {
        let fl = head(fields);
        let fn_ = string_downcase((if pairp(fl) { head(fl) } else { fl }).to_string());
        let __th_1 = hmap;
        let __th_2 = xa_avl_put(concat(sname, concat("-", fn_)), f, __th_1);
        let __th_3 = xa_avl_put(concat(sname, concat("-with-", fn_)), f, __th_2);
        xa_umac_add_struct_ops(sname, tail(fields), f, __th_3)
    }
}

/// Index generated ADT constructor variant names back to their defining `data` form.
pub fn xa_umac_add_data_ops(vars: Val, f: Val, hmap: Val) -> Val {
    if vars.is_none() {
        hmap
    } else {
        let v = head(vars);
        let vn = string_downcase((if pairp(v) { head(v) } else { v }).to_string());
        let h1 = xa_avl_put(vn, f, hmap);
        xa_umac_add_data_ops(tail(vars), f, h1)
    }
}

/// Index pure top-level `def`/`struct`/`data` definitions into value and type maps so macro waves pull only needed helpers.
pub fn xa_umac_index_helpers_in(forms: Val, vmap: Val, tmap: Val, allow_pre: Val) -> Val {
    if forms.is_none() {
        cons(vmap, tmap)
    } else {
        let f = head(forms);
        if (pairp(f) && al_truthy(&(xa_proper_list_p(f))) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                (xa_list_len(f) >= 4) &&
                (!(xa_def_hdr_name(nth(1, f))).is_none())) {
                let sig = xa_split_defun_sig(tail(tail(tail(f))));
                let nm = string_downcase((xa_def_hdr_name(nth(1, f))).to_string());
                if (al_truthy(&(nth(2, sig))) || al_truthy(&(xa_umac_xam_bad_p(nm, allow_pre)))) {
                    xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                } else {
                    xa_umac_index_helpers_in(tail(forms), xa_avl_put(nm, f, vmap), tmap, allow_pre)
                }
            } else if ((hn == "type") &&
                (xa_list_len(f) == 3) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Type error");
                let tn = nth(0, hinfo);
                if al_truthy(&(xa_umac_xam_bad_p(tn, allow_pre))) {
                    xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                } else {
                    xa_umac_index_helpers_in(tail(forms), vmap, xa_avl_put(tn, f, tmap), allow_pre)
                }
            } else if (((hn == "struct") || (hn == "defstruct")) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Struct error");
                let sn = nth(0, hinfo);
                if al_truthy(&(xa_umac_xam_bad_p(sn, allow_pre))) {
                    xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                } else {
                    let tpset = xa_str_list_to_avl(nth(2, hinfo), None);
                    let fields = xa_mac_struct_fields_in_with(f, None, tpset);
                    let v1 = xa_avl_put(concat("make-", sn), f, xa_avl_put(concat(sn, "-p"), f, vmap));
                    let v2 = xa_umac_add_struct_ops(sn, fields, f, v1);
                    let t1 = xa_avl_put(sn, f, tmap);
                    xa_umac_index_helpers_in(tail(forms), v2, t1, allow_pre)
                }
            } else if ((hn == "data") &&
                (xa_list_len(f) >= 3) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Data error");
                let tn = nth(0, hinfo);
                if al_truthy(&(xa_umac_xam_bad_p(tn, allow_pre))) {
                    xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                } else {
                    let v1 = xa_avl_put(concat(tn, "-p"), f, vmap);
                    let v2 = xa_umac_add_data_ops(tail(tail(f)), f, v1);
                    let t1 = xa_avl_put(tn, f, tmap);
                    xa_umac_index_helpers_in(tail(forms), v2, t1, allow_pre)
                }
            } else {
                xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
            }
        } else {
            xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
        }
    }
}

/// Add one parameter or binding symbol (ignoring `&rest`) into a lexical-shadowing AVL set for macro dependency analysis.
pub fn xa_umac_bind_one_avl(p: Val, lex: Val) -> Val {
    let s = (if pairp(p) { head(p) } else { p });
    if (symbolp(s) && (!s.is_none())) {
        let sn = string_downcase(s.to_string());
        if (sn == "&rest") {
            lex
        } else {
            xa_avl_put(sn, true, lex)
        }
    } else {
        lex
    }
}

/// Add all parameters from a proper or dotted parameter list into a lexical-shadowing AVL set.
pub fn xa_umac_bind_ps_avl(ps: Val, lex: Val) -> Val {
    if ps.is_none() {
        lex
    } else if pairp(ps) {
        xa_umac_bind_ps_avl(tail(ps), xa_umac_bind_one_avl(head(ps), lex))
    } else {
        xa_umac_bind_one_avl(ps, lex)
    }
}

/// Extract pattern-bound variable names (excluding `_`) from `match`/`recv-match` patterns into a shadowing AVL set;
/// a nested `else` binds like any name (a bare top-level `else` head is handled by `xa-umac-clause-pat-lex-avl`).
pub fn xa_umac_pat_lex_avl(stk: Val, lex: Val) -> Val {
    if stk.is_none() {
        lex
    } else {
        let p = head(stk);
        let rem = tail(stk);
        if (p.is_none() || al_eq(p, true) || numberp(p) || stringp(p)) {
            xa_umac_pat_lex_avl(rem, lex)
        } else if symbolp(p) {
            let sn = string_downcase(p.to_string());
            if (sn == "_") {
                xa_umac_pat_lex_avl(rem, lex)
            } else {
                xa_umac_pat_lex_avl(rem, xa_avl_put(sn, true, lex))
            }
        } else if pairp(p) {
            if (symbolp(head(p)) &&
                ((string_downcase(head(p).to_string()) == "quote") ||
                    (string_downcase(head(p).to_string()) == "__xa_vec_lit"))) {
                xa_umac_pat_lex_avl(rem, lex)
            } else {
                xa_umac_pat_lex_avl(xa_mod_push_any(tail(p), rem), lex)
            }
        } else {
            xa_umac_pat_lex_avl(rem, lex)
        }
    }
}

/// Shadowing set of one clause pattern: a bare top-level `else` catch-all binds nothing (matching
/// `xa-mac-norm-top-else`); any other pattern contributes every variable it binds, nested `else` included.
pub fn xa_umac_clause_pat_lex_avl(pat: Val, lex: Val) -> Val {
    if (symbolp(pat) && (!pat.is_none()) && (string_downcase(pat.to_string()) == "else")) {
        lex
    } else {
        xa_umac_pat_lex_avl(vec![pat], lex)
    }
}

/// Push a proper or dotted list of expressions paired with a lexical-shadowing set onto the symbol-scanner worklist.
pub fn xa_umac_push_lex_list(xs: Val, lex: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if pairp(xs) {
        xa_umac_push_lex_list(tail(xs), lex, cons(cons(head(xs), lex), stk))
    } else {
        cons(cons(xs, lex), stk)
    }
}

/// Walk a `quasiquote` template tracking nesting depth and queue only evaluated `unquote`/`unquote-splicing` expressions.
pub fn xa_umac_push_qq_unq(stk: Val, lex: Val, out: Val) -> Val {
    if stk.is_none() {
        out
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let e = head(it);
        let d = tail(it);
        if pairp(e).is_none() {
            xa_umac_push_qq_unq(rem, lex, out)
        } else {
            let hd = head(e);
            let tl = tail(e);
            if (symbolp(hd) && (string_downcase(hd.to_string()) == "__xa_vec_lit")) {
                xa_umac_push_qq_unq(xa_chk_push_qq_list(tl, d, rem), lex, out)
            } else if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "unquote") ||
                    (string_downcase(hd.to_string()) == "unquote-splicing")) &&
                pairp(tl) &&
                tail(tl).is_none()) {
                if (d == 0) {
                    xa_umac_push_qq_unq(rem, lex, cons(cons(head(tl), lex), out))
                } else {
                    xa_umac_push_qq_unq(cons(cons(head(tl), (d - 1)), rem), lex, out)
                }
            } else if (symbolp(hd) &&
                (string_downcase(hd.to_string()) == "quasiquote") &&
                pairp(tl) &&
                tail(tl).is_none()) {
                xa_umac_push_qq_unq(cons(cons(head(tl), (d + 1)), rem), lex, out)
            } else {
                xa_umac_push_qq_unq(cons(cons(hd, d), cons(cons(tl, d), rem)), lex, out)
            }
        }
    }
}

/// Queue `let`/`let*`/`par-let` binding RHSs with appropriate shadowing and return the extended body lexical set.
pub fn xa_umac_scan_let_bnds(bnds: Val, lex: Val, blex: Val, is_st: Val, stk: Val) -> Val {
    if pairp(bnds).is_none() {
        cons(stk, blex)
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b)) && tail(tail(b)).is_none()) {
            let s1 = cons(cons(nth(1, b), (if al_truthy(&(is_st)) { blex } else { lex })), stk);
            let nb = xa_umac_bind_one_avl(head(b), blex);
            xa_umac_scan_let_bnds(tail(bnds), lex, nb, is_st, s1)
        } else {
            let nb = (if pairp(b) { xa_umac_bind_one_avl(head(b), blex) } else { xa_umac_bind_one_avl(b, blex) });
            xa_umac_scan_let_bnds(tail(bnds), lex, nb, is_st, stk)
        }
    }
}

/// Queue all `case` clause bodies (skipping datum heads) for macro-helper reachability scanning.
pub fn xa_umac_scan_case_cls(cls: Val, lex: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_umac_scan_case_cls(tail(cls), lex, xa_umac_push_lex_list(tail(cl), lex, stk))
        } else {
            xa_umac_scan_case_cls(tail(cls), lex, stk)
        }
    }
}

/// Queue non-builtin constructor heads appearing inside `match` patterns so their defining `data`/`struct` forms are pulled in.
pub fn xa_umac_push_pat_ctors(pstk: Val, lex: Val, stk: Val) -> Val {
    if pstk.is_none() {
        stk
    } else {
        let p = head(pstk);
        let rem = tail(pstk);
        if pairp(p).is_none() {
            xa_umac_push_pat_ctors(rem, lex, stk)
        } else {
            let hd = head(p);
            if symbolp(hd).is_none() {
                xa_umac_push_pat_ctors(rem, lex, stk)
            } else {
                let hn = string_downcase(hd.to_string());
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_umac_push_pat_ctors(rem, lex, stk)
                } else if ((hn == "or") ||
                    (hn == "cons") ||
                    (hn == "list") ||
                    (hn == "vec") ||
                    (hn == "and") ||
                    (hn == "as")) {
                    xa_umac_push_pat_ctors(xa_mod_push_any(tail(p), rem), lex, stk)
                } else {
                    xa_umac_push_pat_ctors(xa_mod_push_any(tail(p), rem), lex, cons(cons(hd, lex), stk))
                }
            }
        }
    }
}

/// Queue `match`/`recv-match` clause patterns, `:after` timeouts, and bodies with pattern-bound variables shadowed.
pub fn xa_umac_scan_match_cls(cls: Val, isrecv: Val, lex: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            xa_umac_scan_match_cls(tail(cls), isrecv, lex, stk)
        } else {
            let pat = head(cl);
            let crem = tail(cl);
            if (al_truthy(&(isrecv)) &&
                pairp(pat) &&
                symbolp(head(pat)) &&
                (string_downcase(head(pat).to_string()) == ":after") &&
                pairp(tail(pat))) {
                xa_umac_scan_match_cls(tail(cls), isrecv, lex, cons(cons(nth(1, pat), lex), xa_umac_push_lex_list(crem, lex, stk)))
            } else {
                let nlex = xa_umac_clause_pat_lex_avl(pat, lex);
                let stk1 = xa_umac_push_pat_ctors(vec![pat], lex, xa_umac_push_lex_list(crem, nlex, stk));
                xa_umac_scan_match_cls(tail(cls), isrecv, lex, stk1)
            }
        }
    }
}

/// Collect free symbols referenced in evaluated positions (respecting quotes, quasiquotes, `let`, `lambda`, `match`) for helper reachability.
pub fn xa_umac_scan_eval_syms(stk: Val, out: Val) -> Val {
    if stk.is_none() {
        out
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let e = head(it);
        let lex = tail(it);
        if symbolp(e) {
            let sn = string_downcase(e.to_string());
            if (!(xa_avl_get(sn, lex)).is_none()) {
                xa_umac_scan_eval_syms(rem, out)
            } else {
                xa_umac_scan_eval_syms(rem, cons(sn, out))
            }
        } else if pairp(e).is_none() {
            xa_umac_scan_eval_syms(rem, out)
        } else if symbolp(head(e)).is_none() {
            xa_umac_scan_eval_syms(xa_umac_push_lex_list(e, lex, rem), out)
        } else {
            let hd = head(e);
            let args = tail(e);
            let hn = string_downcase(head(e).to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_umac_scan_eval_syms(rem, out)
            } else if ((hn == "quasiquote") && pairp(args) && tail(args).is_none()) {
                xa_umac_scan_eval_syms(xa_umac_push_qq_unq(vec![cons(head(args), 0)], lex, rem), out)
            } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) && pairp(args)) {
                let pr = xa_umac_scan_let_bnds(head(args), lex, lex, (hn == "let*"), rem);
                xa_umac_scan_eval_syms(xa_umac_push_lex_list(tail(args), tail(pr), head(pr)), out)
            } else if (((hn == "mv-let") || (hn == "bind")) && pairp(args) && pairp(tail(args))) {
                let nlex = xa_umac_bind_ps_avl(head(args), lex);
                xa_umac_scan_eval_syms(cons(cons(nth(1, args), lex), xa_umac_push_lex_list(tail(tail(args)), nlex, rem)), out)
            } else if ((hn == "lambda") && pairp(args)) {
                let nlex = xa_umac_bind_ps_avl(head(args), lex);
                xa_umac_scan_eval_syms(xa_umac_push_lex_list(tail(args), nlex, rem), out)
            } else if ((hn == "case") && pairp(args)) {
                xa_umac_scan_eval_syms(cons(cons(head(args), lex), xa_umac_scan_case_cls(tail(args), lex, rem)), out)
            } else if ((hn == "match") && pairp(args)) {
                xa_umac_scan_eval_syms(cons(cons(head(args), lex), xa_umac_scan_match_cls(tail(args), None, lex, rem)), out)
            } else if (hn == "recv-match") {
                xa_umac_scan_eval_syms(xa_umac_scan_match_cls(args, true, lex, rem), out)
            } else {
                xa_umac_scan_eval_syms(cons(cons(hd, lex), xa_umac_push_lex_list(args, lex, rem)), out)
            }
        }
    }
}

/// Collect all symbols appearing anywhere (including inside quotes/types/vectors) in an AST subtree.
pub fn xa_umac_all_syms_loop(stk: Val, out: Val) -> Val {
    if stk.is_none() {
        out
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            xa_umac_all_syms_loop(rem, cons(string_downcase(e.to_string()), out))
        } else if pairp(e) {
            xa_umac_all_syms_loop(cons(head(e), cons(tail(e), rem)), out)
        } else if vecp(e) {
            xa_umac_all_syms_loop(xa_umac_push_vec(e, 0, e.len(), rem), out)
        } else {
            xa_umac_all_syms_loop(rem, out)
        }
    }
}

/// Tag symbol names with `t` (type-namespace lookup) for the macro helper reachability worklist.
pub fn xa_umac_tag_type_syms(syms: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        xa_umac_tag_type_syms(tail(syms), cons(cons(true, head(syms)), acc))
    }
}

/// Tag symbol names with `nil` (value-namespace lookup) for the macro helper reachability worklist.
pub fn xa_umac_tag_val_syms(syms: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        xa_umac_tag_val_syms(tail(syms), cons(cons(None, head(syms)), acc))
    }
}

/// Collect type-namespace symbols referenced in a `struct` definition's field annotations.
pub fn xa_umac_struct_field_type_syms(fields: Val, acc: Val) -> Val {
    if pairp(fields).is_none() {
        acc
    } else {
        let fl = head(fields);
        if (pairp(fl) && pairp(tail(fl))) {
            xa_umac_struct_field_type_syms(tail(fields), xa_umac_tag_type_syms(xa_umac_all_syms_loop(vec![nth(1, fl)], None), acc))
        } else {
            xa_umac_struct_field_type_syms(tail(fields), acc)
        }
    }
}

/// Collect type-namespace symbols referenced in a `data` ADT's variant field annotations.
pub fn xa_umac_data_var_type_syms(vars: Val, acc: Val) -> Val {
    if pairp(vars).is_none() {
        acc
    } else {
        let v = head(vars);
        if (pairp(v) && pairp(tail(v))) {
            xa_umac_data_var_type_syms(tail(vars), xa_umac_struct_field_type_syms(tail(v), acc))
        } else {
            xa_umac_data_var_type_syms(tail(vars), acc)
        }
    }
}

/// Collect type-namespace symbols referenced in a function's parameter type annotations.
pub fn xa_umac_param_type_syms(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        acc
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p))) {
            xa_umac_param_type_syms(tail(ps), xa_umac_tag_type_syms(xa_umac_all_syms_loop(vec![nth(1, p)], None), acc))
        } else {
            xa_umac_param_type_syms(tail(ps), acc)
        }
    }
}

/// Queue parameter refinement-predicate expressions so helpers they invoke are pulled into the macro sandbox.
pub fn xa_umac_param_ref_evals(ps: Val, lex: Val, stk: Val) -> Val {
    if pairp(ps).is_none() {
        stk
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) {
            xa_umac_param_ref_evals(tail(ps), lex, cons(cons(nth(2, p), lex), stk))
        } else {
            xa_umac_param_ref_evals(tail(ps), lex, stk)
        }
    }
}

/// Check whether a return type annotation carries a refinement predicate.
pub fn xa_umac_ret_ref_p(rt: Val) -> Val {
    (!(tail(xa_split_ret_refinement_in(rt, None, None))).is_none())
}

/// Collect type-namespace symbols referenced inside a return-type annotation.
pub fn xa_umac_ret_type_syms(rt: Val, acc: Val) -> Val {
    xa_umac_tag_type_syms(xa_umac_all_syms_loop(vec![rt], None), acc)
}

/// Queue a return-type refinement predicate (with `result` shadowed) for macro helper reachability.
pub fn xa_umac_ret_ref_evals(rt: Val, lex: Val, stk: Val) -> Val {
    if al_truthy(&(xa_umac_ret_ref_p(rt))) {
        cons(cons(nth(1, rt), xa_avl_put("result", true, lex)), stk)
    } else {
        stk
    }
}

/// Filter symbols down to ADT constructors so `data` definitions referenced in macro/helper bodies are pulled in.
pub fn xa_umac_filter_data_syms(syms: Val, vmap: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        let nm = head(syms);
        let hit = xa_avl_get(nm, vmap);
        if ((!hit.is_none()) &&
            pairp(tail(hit)) &&
            symbolp(head(tail(hit))) &&
            (string_downcase(head(tail(hit)).to_string()) == "data")) {
            xa_umac_filter_data_syms(tail(syms), vmap, cons(cons(None, nm), acc))
        } else {
            xa_umac_filter_data_syms(tail(syms), vmap, acc)
        }
    }
}

/// Gather type-annotation, refinement-predicate, and ADT-constructor dependencies of a reachable macro helper form.
pub fn xa_umac_helper_extra_syms(hf: Val, vmap: Val) -> Val {
    let hhd = string_downcase(head(hf).to_string());
    if ((hhd == "struct") || (hhd == "defstruct")) {
        xa_umac_struct_field_type_syms(tail(tail(hf)), None)
    } else if (hhd == "data") {
        xa_umac_data_var_type_syms(tail(tail(hf)), None)
    } else if (hhd == "type") {
        xa_umac_tag_type_syms(xa_umac_all_syms_loop(vec![nth(2, hf)], None), None)
    } else if ((hhd == "def") || (hhd == "defun") || (hhd == "def-") || (hhd == "defun-local")) {
        let sig = xa_split_defun_sig(tail(tail(tail(hf))));
        let hlex = xa_umac_bind_ps_avl(nth(2, hf), None);
        let ts1 = xa_umac_param_type_syms(nth(2, hf), None);
        let ts2 = (if al_truthy(&(head(sig))) { xa_umac_ret_type_syms(nth(1, sig), ts1) } else { ts1 });
        let rstk0 = xa_umac_param_ref_evals(nth(2, hf), hlex, None);
        let rstk = (if al_truthy(&(head(sig))) { xa_umac_ret_ref_evals(nth(1, sig), hlex, rstk0) } else { rstk0 });
        let rsyms = xa_umac_tag_val_syms(xa_umac_scan_eval_syms(rstk, None), ts2);
        let hbody = nth(4, sig);
        xa_umac_filter_data_syms(xa_umac_all_syms_loop(vec![hbody], None), vmap, rsyms)
    } else {
        None
    }
}

/// Transitive reachability closure finding all pure `def`/`struct`/`data` helpers needed by a macro (failing if it depends on an unexpanded macro).
pub fn xa_umac_reach_loop(todo: Val, vmap: Val, tmap: Val, all_mset: Val, vseen: Val, tseen: Val, forms_acc: Val) -> Val {
    if todo.is_none() {
        cons(true, forms_acc)
    } else {
        let it = head(todo);
        let is_treq = head(it);
        let nm = tail(it);
        let rem = tail(todo);
        if al_truthy(&(is_treq)) {
            if (!(xa_avl_get(nm, tseen)).is_none()) {
                xa_umac_reach_loop(rem, vmap, tmap, all_mset, vseen, tseen, forms_acc)
            } else {
                let hit = xa_avl_get(nm, tmap);
                if hit.is_none() {
                    xa_umac_reach_loop(rem, vmap, tmap, all_mset, vseen, xa_avl_put(nm, true, tseen), forms_acc)
                } else {
                    let hf = tail(hit);
                    let hnm0 = string_downcase((if pairp(nth(1, hf)) { head(nth(1, hf)) } else { nth(1, hf) }).to_string());
                    let already = (!(xa_avl_get(hnm0, tseen)).is_none());
                    let tseen1 = xa_avl_put(nm, true, xa_avl_put(hnm0, true, tseen));
                    let facc1 = (if al_truthy(&(already)) { forms_acc } else { cons(hf, forms_acc) });
                    let hsyms = (if al_truthy(&(already)) { None } else { xa_umac_helper_extra_syms(hf, vmap) });
                    xa_umac_reach_loop(xa_rev_prepend(hsyms, rem), vmap, tmap, all_mset, vseen, tseen1, facc1)
                }
            }
        } else if (!(xa_avl_get(nm, all_mset)).is_none()) {
            cons(None, None)
        } else if (!(xa_avl_get(nm, vseen)).is_none()) {
            xa_umac_reach_loop(rem, vmap, tmap, all_mset, vseen, tseen, forms_acc)
        } else {
            let hit = xa_avl_get(nm, vmap);
            if hit.is_none() {
                xa_umac_reach_loop(rem, vmap, tmap, all_mset, xa_avl_put(nm, true, vseen), tseen, forms_acc)
            } else {
                let hf = tail(hit);
                let hhd = string_downcase(head(hf).to_string());
                let is_type = ((hhd == "struct") || ((hhd == "defstruct") || ((hhd == "data") || (hhd == "type"))));
                let hnm0 = string_downcase((if pairp(nth(1, hf)) { head(nth(1, hf)) } else { nth(1, hf) }).to_string());
                let vseen1 = if al_truthy(&(is_type)) {
                    xa_avl_put(nm, true, vseen)
                } else {
                    xa_avl_put(nm, true, xa_avl_put(hnm0, true, vseen))
                };
                let tseen1 = (if al_truthy(&(is_type)) { xa_avl_put(hnm0, true, tseen) } else { tseen });
                let already = if al_truthy(&(is_type)) {
                    (!(xa_avl_get(hnm0, tseen)).is_none())
                } else {
                    (!(xa_avl_get(hnm0, vseen)).is_none())
                };
                let facc1 = (if al_truthy(&(already)) { forms_acc } else { cons(hf, forms_acc) });
                let is_def = ((hhd == "def") || ((hhd == "defun") || ((hhd == "def-") || (hhd == "defun-local"))));
                let hbody = if (al_truthy(&(is_def)) && already.is_none()) {
                    nth(4, xa_split_defun_sig(tail(tail(tail(hf)))))
                } else {
                    None
                };
                let hlex = if (al_truthy(&(is_def)) && already.is_none()) {
                    xa_umac_bind_ps_avl(nth(2, hf), None)
                } else {
                    None
                };
                let hsyms0 = if al_truthy(&(already)) {
                    None
                } else {
                    xa_umac_tag_val_syms(xa_umac_scan_eval_syms(xa_umac_push_lex_list(hbody, hlex, None), None), None)
                };
                let hsyms1 = if (al_truthy(&(is_def)) && already.is_none()) {
                    xa_umac_filter_type_syms(xa_umac_all_syms_loop(vec![hbody], None), tmap, hsyms0)
                } else {
                    hsyms0
                };
                let hsyms = if al_truthy(&(already)) {
                    None
                } else {
                    xa_rev_prepend(xa_umac_helper_extra_syms(hf, vmap), hsyms1)
                };
                xa_umac_reach_loop(xa_rev_prepend(hsyms, rem), vmap, tmap, all_mset, vseen1, tseen1, facc1)
            }
        }
    }
}

/// Deduplicate reachable helper forms across multiple ready macros in the same expansion wave.
pub fn xa_umac_merge_helpers(hfs: Val, hseen: Val, acc: Val) -> Val {
    if hfs.is_none() {
        cons(hseen, acc)
    } else {
        let hf = head(hfs);
        let hhd = string_downcase(head(hf).to_string());
        let is_type = ((hhd == "struct") || ((hhd == "defstruct") || ((hhd == "data") || (hhd == "type"))));
        let hnm0 = string_downcase((if pairp(nth(1, hf)) { head(nth(1, hf)) } else { nth(1, hf) }).to_string());
        let vs = head(hseen);
        let ts = tail(hseen);
        if al_truthy(&(is_type)) {
            if (!(xa_avl_get(hnm0, ts)).is_none()) {
                xa_umac_merge_helpers(tail(hfs), hseen, acc)
            } else {
                xa_umac_merge_helpers(tail(hfs), cons(vs, xa_avl_put(hnm0, true, ts)), cons(hf, acc))
            }
        } else if (!(xa_avl_get(hnm0, vs)).is_none()) {
            xa_umac_merge_helpers(tail(hfs), hseen, acc)
        } else {
            xa_umac_merge_helpers(tail(hfs), cons(xa_avl_put(hnm0, true, vs), ts), cons(hf, acc))
        }
    }
}

/// Validate and collect all top-level `defmacro` definitions, rejecting reserved names, duplicates, capability annotations, and bad params.
pub fn xa_umac_collect_macros(forms: Val, mset: Val, macs: Val) -> Val {
    if forms.is_none() {
        cons(mset, reverse(macs))
    } else {
        let f = head(forms);
        if al_truthy(&(xa_umac_form_is_defmacro_p(f))) {
            if (xa_proper_list_p(f).is_none() || (xa_list_len(f) < 4) || (symbolp(nth(1, f))).is_none()) {
                panic!("{}", "Malformed defmacro: expected (defmacro name (params...) body...)");
            } else {
                let mnm = string_downcase((nth(1, f)).to_string());
                let body = tail(tail(tail(f)));
                if al_truthy(&(xa_umac_reserved_p(mnm))) {
                    panic!("{}", concat("Cannot define defmacro with reserved name: ", mnm));
                } else if (!(xa_avl_get(mnm, mset)).is_none()) {
                    panic!("{}", concat("Duplicate defmacro: ", mnm));
                } else if (pairp(tail(body)) && al_truthy(&(xa_umac_cap_spec_p(head(body))))) {
                    panic!("{}", concat("defmacro must be pure; capability annotations are not allowed on ", mnm));
                } else {
                    let _pchk = xa_umac_parse_params_loop(nth(2, f), None, None, mnm);
                    xa_umac_collect_macros(tail(forms), xa_avl_put(mnm, true, mset), cons(f, macs))
                }
            }
        } else {
            xa_umac_collect_macros(tail(forms), mset, macs)
        }
    }
}

/// Filter symbol names against `tmap` so type aliases and structs referenced in `defmacro`/helper `let` bindings are pulled into the sandbox.
pub fn xa_umac_filter_type_syms(syms: Val, tmap: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        let nm = head(syms);
        if (!(xa_avl_get(nm, tmap)).is_none()) {
            xa_umac_filter_type_syms(tail(syms), tmap, cons(cons(true, nm), acc))
        } else {
            xa_umac_filter_type_syms(tail(syms), tmap, acc)
        }
    }
}

/// Partition active macros into those ready to compile now (no dependencies on unexpanded macros) and those deferred to later waves.
pub fn xa_umac_split_ready(macs: Val, all_mset: Val, vmap: Val, tmap: Val, ready: Val, defer: Val, hseen: Val, hacc: Val) -> Val {
    if macs.is_none() {
        vec![reverse(ready), reverse(defer), reverse(hacc)]
    } else {
        let mf = head(macs);
        let body = tail(tail(tail(mf)));
        let mlex = xa_umac_bind_ps_avl(nth(2, mf), None);
        let all_s = xa_umac_all_syms_loop(vec![body], None);
        let bsyms0 = xa_umac_tag_val_syms(xa_umac_scan_eval_syms(xa_umac_push_lex_list(body, mlex, None), None), None);
        let bsyms1 = xa_umac_filter_data_syms(all_s, vmap, bsyms0);
        let bsyms = xa_umac_filter_type_syms(all_s, tmap, bsyms1);
        let rr = xa_umac_reach_loop(bsyms, vmap, tmap, all_mset, None, None, None);
        if head(rr).is_none() {
            xa_umac_split_ready(tail(macs), all_mset, vmap, tmap, ready, cons(mf, defer), hseen, hacc)
        } else {
            let mg = xa_umac_merge_helpers(tail(rr), hseen, hacc);
            xa_umac_split_ready(tail(macs), all_mset, vmap, tmap, cons(mf, ready), defer, head(mg), tail(mg))
        }
    }
}

/// Generate `let` bindings extracting fixed and `&rest` macro arguments from `__xam_args` inside a compiled macro function.
pub fn xa_umac_build_bnds(fixed: Val, rest_sym: Val, idx: Val, acc: Val) -> Val {
    if fixed.is_none() {
        reverse(
            if rest_sym.is_none() {
                acc
            } else {
                cons(vec![rest_sym, vec![sym("__xam_drop"), idx, sym("__xam_args")]], acc)
            }
        )
    } else {
        xa_umac_build_bnds(tail(fixed), rest_sym, (idx + 1), cons(vec![head(fixed), vec![sym("nth"), idx, sym("__xam_args")]], acc))
    }
}

/// Lower one `defmacro` form into a sandbox-runnable `(def __xam_m<idx> (__xam_args __xam_mid) ...)` with arity check and gensym rewrite.
pub fn xa_umac_compile_one(idx: Val, mf: Val) -> Val {
    let mname = string_downcase((nth(1, mf)).to_string());
    let ps = xa_umac_parse_params_loop(nth(2, mf), None, None, mname);
    let fixed = head(ps);
    let rest_sym = tail(ps);
    let nfix = xa_list_len(fixed);
    let raw_body = tail(tail(tail(mf)));
    let body0 = (if tail(raw_body).is_none() { head(raw_body) } else { cons(sym("progn"), raw_body) });
    let body1 = xa_umac_rw_gs_eval(body0, None, 0, None);
    let bnds = xa_umac_build_bnds(fixed, rest_sym, 0, None);
    let inner = (if bnds.is_none() { body1 } else { vec![sym("let"), bnds, body1] });
    let chk = if rest_sym.is_none() {
        vec![
            sym("if"),
            vec![sym("not"), vec![sym("fx="), vec![sym("__xam_len"), sym("__xam_args"), 0], nfix]],
            vec![
                sym("error"),
                concat("Macro ", concat(mname, concat(" expects ", concat(nfix.to_string(), " arg(s)"))))
            ],
            inner
        ]
    } else {
        vec![
            sym("if"),
            vec![sym("fx<"), vec![sym("__xam_len"), sym("__xam_args"), 0], nfix],
            vec![
                sym("error"),
                concat("Macro ", concat(mname, concat(" expects at least ", concat(nfix.to_string(), " arg(s)"))))
            ],
            inner
        ]
    };
    let fn_sym = string_to_symbol(concat("__xam_m", idx.to_string()));
    vec![sym("def"), fn_sym, vec![sym("__xam_args"), sym("__xam_mid")], chk]
}

/// Pack every private module symbol in `privmap` into one `"\n<sym>\t<mod>\n..."` lookup string (O(1) sandbox AST size).
pub fn xa_umac_priv_pack(ks: Val, privmap: Val, acc: Val) -> Val {
    if ks.is_none() {
        if acc.is_none() {
            ""
        } else {
            xa_join_rev(cons("\n", acc))
        }
    } else {
        let k = head(ks);
        let vh = xa_avl_get(k, privmap);
        xa_umac_priv_pack(tail(ks), privmap, if ((!vh.is_none()) && stringp(tail(vh))) {
            cons(tail(vh), cons("\t", cons(k, cons("\n", acc))))
        } else {
            acc
        })
    }
}

/// Collect lowercase names of `defmacro` forms appearing before `__xa_xao_unit_sep__` in an XAO prelude-prefixed wave.
pub fn xa_xao_before_sep_macs(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let f = head(forms);
        if (pairp(f) && (head(f) == sym("__xa_xao_unit_sep__"))) {
            acc
        } else if (al_truthy(&(xa_umac_form_is_defmacro_p(f))) && pairp(tail(f)) && symbolp(nth(1, f))) {
            xa_xao_before_sep_macs(tail(forms), xa_avl_put(string_downcase((nth(1, f)).to_string()), true, acc))
        } else {
            xa_xao_before_sep_macs(tail(forms), acc)
        }
    }
}

/// Replace the `authcounts` slot of the first `__xa_mod_priv_meta` record in `forms` after ready macros consume their slots.
pub fn xa_mod_update_privmeta(forms: Val, authcounts: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "__xa_mod_priv_meta") &&
            pairp(tail(f)) &&
            pairp(tail(tail(f)))) {
            xa_append_fast(
                reverse(cons(vec![sym("__xa_mod_priv_meta"), nth(1, f), authcounts], acc)),
                tail(forms)
            )
        } else {
            xa_mod_update_privmeta(tail(forms), authcounts, cons(f, acc))
        }
    }
}

/// Compile a wave of ready macros plus the generated `__xam_is`, `__xam_call`, `__xam_defids`, `__xam_priv_mod`, and
/// `__xam_mac_mod` dispatchers, consuming `mac:` authcounts and returning `(compiled-fns . updated-authcounts)`.
pub fn xa_umac_compile_ready(ready: Val, idx: Val, fns_acc: Val, disp_acc: Val, is_acc: Val, ids_acc: Val, privmap: Val, hasauth: Val, authcounts: Val, pre_mset: Val, mmod_acc: Val) -> Val {
    if ready.is_none() {
        let is_fn = vec![sym("def"), sym("__xam_is"), vec![sym("h")], cons(sym("or"), reverse(is_acc))];
        let disp_fn = vec![
            sym("def"),
            sym("__xam_call"),
            vec![sym("h"), sym("a"), sym("m")],
            cons(
                sym("cond"),
                reverse(cons(vec![true, vec![sym("error"), vec![sym("cat"), "Unknown macro: ", sym("h")]]], disp_acc))
            )
        ];
        let ids_fn = vec![
            sym("def"),
            sym("__xam_defids"),
            vec![sym("h")],
            cons(sym("cond"), reverse(cons(vec![true, None], ids_acc)))
        ];
        let pks = (if privmap.is_none() { None } else { xa_avl_keys_stk(vec![privmap], None) });
        let pstr = (if pks.is_none() { "" } else { xa_umac_priv_pack(pks, privmap, None) });
        let mstr = (if mmod_acc.is_none() { "" } else { xa_join_rev(cons("\n", mmod_acc)) });
        let pmod_fn = vec![
            sym("def"),
            sym("__xam_priv_mod"),
            vec![sym("s")],
            (if (pstr.len() == 0) { None } else { vec![sym("__xam_tbl_get"), pstr, sym("s")] })
        ];
        let mmod_fn = vec![
            sym("def"),
            sym("__xam_mac_mod"),
            vec![sym("h")],
            (if (mstr.len() == 0) { None } else { vec![sym("__xam_tbl_get"), mstr, sym("h")] })
        ];
        cons(xa_append_fast(reverse(fns_acc), vec![is_fn, disp_fn, ids_fn, pmod_fn, mmod_fn]), authcounts)
    } else {
        let mf = head(ready);
        let mname = string_downcase((nth(1, mf)).to_string());
        let fn_sym = string_to_symbol(concat("__xam_m", idx.to_string()));
        let fdef = xa_umac_compile_one(idx, mf);
        let dcl = vec![vec![sym("equal"), sym("h"), mname], vec![fn_sym, sym("a"), sym("m")]];
        let icl = vec![sym("equal"), sym("h"), mname];
        let mids = xa_umac_mg_ids_loop(vec![tail(tail(tail(mf)))], None);
        let idcl = vec![vec![sym("equal"), sym("h"), mname], vec![sym("quote"), mids]];
        let is_pre = ((!pre_mset.is_none()) && (!(xa_avl_get(mname, pre_mset)).is_none()));
        let is_xamp = xa_mod_xam_mangled_p(mname);
        let ownm0 = (if (al_truthy(&(is_pre)) || al_truthy(&(is_xamp))) { None } else { xa_mod_priv_of_fn(mname) });
        let mkey = (if ((!ownm0.is_none()) && al_truthy(&(hasauth))) { concat("mac:", mname) } else { None });
        let mhit = (if mkey.is_none() { None } else { xa_avl_get(mkey, authcounts) });
        let _redef = if ((!mhit.is_none()) && (tail(mhit) <= 0)) {
            panic!("{}", concat("Module error: identifier cannot contain '/': ", (nth(1, mf)).to_string()))
        } else {
            true
        };
        let ownm = (if ((!mhit.is_none()) && (tail(mhit) > 0)) { ownm0 } else { None });
        let ac2 = (if ownm.is_none() { authcounts } else { xa_avl_put(mkey, (tail(mhit) - 1), authcounts) });
        let nmmod = if ownm.is_none() {
            mmod_acc
        } else {
            cons(ownm, cons("\t", cons(mname, cons("\n", mmod_acc))))
        };
        xa_umac_compile_ready(tail(ready), (idx + 1), cons(fdef, fns_acc), cons(dcl, disp_acc), cons(icl, is_acc), cons(idcl, ids_acc), privmap, hasauth, ac2, pre_mset, nmmod)
    }
}

/// Return the embedded Stage-0 source string of the sandboxed CPS macro-expansion walker (`__xam_ev`, `__xam_co`, hygiene checks).
pub fn xa_umac_walker_src() -> Val {
    xa_join_rev(
        {
            let __th_1 = None;
            let __th_2 = cons("(def __xam_mg (mid pfx) (sym (cat \"__mg_\" (str mid) \"_\" pfx)))\n", __th_1);
            let __th_3 = cons(
                "(def __xam_len (xs acc) (if (null xs) acc (if (pairp xs) (__xam_len (cdr xs) (fx+ acc 1)) -1)))\n",
                __th_2
            );
            let __th_4 = cons(
                "(def __xam_spl (x) (if (fx< (__xam_len x 0) 0) (error (cat \"unquote-splicing: expected proper list, got \" (format-sexp x))) x))\n",
                __th_3
            );
            let __th_5 = cons(
                "(def __xam_drop (n xs) (if (or (fx<= n 0) (null xs)) xs (__xam_drop (fx- n 1) (cdr xs))))\n",
                __th_4
            );
            let __th_6 = cons(
                "(def __xam_push_vec (v i n stk) (if (fx>= i n) stk (__xam_push_vec v (fx+ i 1) n (cons (at v i) stk))))\n",
                __th_5
            );
            let __th_7 = cons(
                "(def __xam_mgid_l (s i n acc) (if (fx>= i n) -1 (let ((c (at s i))) (cond ((fx= c 95) (if (fx> i 5) acc -1)) ((and (fx>= c 48) (fx<= c 57)) (__xam_mgid_l s (fx+ i 1) n (+ (* acc 10) (fx- c 48)))) (t -1)))))\n",
                __th_6
            );
            let __th_8 = cons(
                "(def __xam_mg_collect (stk am) (if (null stk) am (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (if (and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\") (>= (__xam_mgid_l s 5 (len s) 0) 0)) (__xam_mg_collect rem (map-put am s t)) (__xam_mg_collect rem am)))) ((pairp x) (__xam_mg_collect (cons (car x) (cons (cdr x) rem)) am)) ((vecp x) (__xam_mg_collect (__xam_push_vec x 0 (len x) rem) am)) (t (__xam_mg_collect rem am))))))\n",
                __th_7
            );
            let __th_9 = cons(
                "(def __xam_ids_put (ids am) (if (null ids) am (__xam_ids_put (cdr ids) (map-put am (car ids) t))))\n",
                __th_8
            );
            let __th_10 = cons(
                "(def __xam_derived (s am i n) (cond ((fx>= i n) nil) ((let ((c (at s i))) (not (or (and (fx>= c 48) (fx<= c 57)) (and (fx>= c 97) (fx<= c 122)) (and (fx>= c 65) (fx<= c 90))))) (if (map-has am (sub s 0 i)) t (__xam_derived s am (fx+ i 1) n))) (t (__xam_derived s am (fx+ i 1) n))))\n",
                __th_9
            );
            let __th_11 = cons(
                "(def __xam_ok_bi (sh) (and (fx> (len sh) 7) (equal (sub sh 0 7) \"__xa_b_\") (let ((bn (sub sh 7 (len sh)))) (and (fx< (string-find bn \"|\" 0) 0) (fx>= (string-find \"|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|shm-ring-attach|shm-ring-call|shm-ring-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|\" (cat \"|\" (cat bn \"|\")) 0) 0)))))\n",
                __th_10
            );
            let __th_12 = cons(
                "(def __xam_tbl_get (tbl k) (let* ((pat (cat \"\\n\" (cat k \"\\t\"))) (pos (string-find tbl pat 0))) (if (fx< pos 0) nil (let* ((vs (fx+ pos (len pat))) (ve (string-find tbl \"\\n\" vs))) (if (fx< ve 0) nil (sub tbl vs ve))))))\n",
                __th_11
            );
            let __th_13 = cons(
                "(def __xam_sym_in_l (stk target) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (equal (string-downcase (str x)) target) t (__xam_sym_in_l rem target))) ((pairp x) (__xam_sym_in_l (cons (car x) (cons (cdr x) rem)) target)) ((vecp x) (__xam_sym_in_l (__xam_push_vec x 0 (len x) rem) target)) (t (__xam_sym_in_l rem target))))))\n",
                __th_12
            );
            let __th_14 = cons(
                "(def __xam_chk_out_l (stk args mid am hn gm) (if (null stk) gm (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (cond ((or (and (fx>= (len s) 5) (equal (sub s 0 5) \"__xa_\")) (and (fx>= (len s) 6) (equal (sub s 0 6) \"__xam_\"))) (error (cat \"Macro output cannot emit internal symbol \" (str x)))) ((let ((pm (__xam_priv_mod s))) (and (not (null pm)) (not (equal pm (__xam_mac_mod hn))) (null (__xam_sym_in_l (list args) s)))) (let ((pm (__xam_priv_mod s))) (error (cat \"Module error: symbol \" (cat (sub s (fx+ (len pm) 1) (len s)) (cat \" is not exported by module \" pm)))))) ((and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\")) (let ((id (__xam_mgid_l s 5 (len s) 0))) (cond ((< id 0) (__xam_chk_out_l rem args mid am hn gm)) ((= id mid) (__xam_chk_out_l rem args mid am hn (map-put gm s mid))) (t (let ((am2 (if (numberp am) (__xam_ids_put (__xam_defids hn) (__xam_mg_collect (list args) (make-map))) am))) (cond ((map-has am2 s) (__xam_chk_out_l rem args mid am2 hn gm)) ((and (__xam_derived s am2 7 (len s)) (let ((ow (map-get gm s))) (or (null ow) (equal ow mid)))) (__xam_chk_out_l rem args mid am2 hn (map-put gm s mid))) (t (error (cat \"Macro output cannot emit reserved gensym symbol \" (str x)))))))))) (t (__xam_chk_out_l rem args mid am hn gm))))) ((pairp x) (if (and (symbolp (car x)) (let ((sh (string-downcase (str (car x))))) (or (equal sh \"__xa_vec_lit\") (__xam_ok_bi sh)))) (__xam_chk_out_l (cons (cdr x) rem) args mid am hn gm) (__xam_chk_out_l (cons (car x) (cons (cdr x) rem)) args mid am hn gm))) ((vecp x) (__xam_chk_out_l (__xam_push_vec x 0 (len x) rem) args mid am hn gm)) ((or (null x) (numberp x) (f64p x) (stringp x)) (__xam_chk_out_l rem args mid am hn gm)) (t (error (cat \"Macro output cannot contain a value with no source syntax: \" (format-sexp x))))))))\n",
                __th_13
            );
            let __th_15 = cons(
                "(def __xam_chk_out (ex args mid hn gm) (cons ex (__xam_chk_out_l (list ex) args mid 0 hn gm)))\n",
                __th_14
            );
            let __th_16 = cons(
                "(def __xam_has_loop (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (__xam_is (string-downcase (str x))) t (__xam_has_loop rem))) ((pairp x) (__xam_has_loop (cons (car x) (cons (cdr x) rem)))) (t (__xam_has_loop rem))))))\n",
                __th_15
            );
            let __th_17 = cons("(def __xam_has_mac (x) (__xam_has_loop (list x)))\n", __th_16);
            let __th_18 = cons(
                "(def __xam_bind_one (p lex) (let ((s (if (pairp p) (car p) p))) (if (and (symbolp s) (not (null s))) (let ((sn (string-downcase (str s)))) (if (equal sn \"&rest\") lex (map-put lex sn t))) lex)))\n",
                __th_17
            );
            let __th_19 = cons(
                "(def __xam_bind_ps (ps lex) (if (null ps) lex (if (pairp ps) (__xam_bind_ps (cdr ps) (__xam_bind_one (car ps) lex)) (__xam_bind_one ps lex))))\n",
                __th_18
            );
            let __th_20 = cons(
                "(def __xam_push_all (xs stk) (cond ((null xs) stk) ((pairp xs) (__xam_push_all (cdr xs) (cons (car xs) stk))) (t (cons xs stk))))\n",
                __th_19
            );
            let __th_21 = cons(
                "(def __xam_pat_lex_l (stk lex) (if (null stk) lex (let ((p (car stk)) (rem (cdr stk))) (cond ((or (null p) (eq p t) (numberp p) (stringp p)) (__xam_pat_lex_l rem lex)) ((symbolp p) (let ((s (string-downcase (str p)))) (if (equal s \"_\") (__xam_pat_lex_l rem lex) (__xam_pat_lex_l rem (map-put lex s t))))) ((pairp p) (let ((hd (car p))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_pat_lex_l rem lex) (__xam_pat_lex_l (__xam_push_all (cdr p) rem) lex)))) (t (__xam_pat_lex_l rem lex))))))\n",
                __th_20
            );
            let __th_22 = cons(
                "(def __xam_pat_lex (pat lex) (if (and (symbolp pat) (equal (string-downcase (str pat)) \"else\")) lex (__xam_pat_lex_l (list pat) lex)))\n",
                __th_21
            );
            let __th_23 = cons(
                "(def __xam_cap_p (x) (or (and (symbolp x) (fx> (len (str x)) 1) (fx= (at (str x) 0) 33)) (and (pairp x) (symbolp (car x)) (fx> (len (str (car x))) 1) (fx= (at (str (car x)) 0) 33))))\n",
                __th_22
            );
            let __th_24 = cons(
                "(def __xam_qq_vec (xs depth lex mid tot kstk) (if (null (pairp xs)) (__xam_co xs mid tot kstk) (__xam_qq_ev (car xs) depth lex mid tot (cons (list 17 (cdr xs) depth lex) kstk))))\n",
                __th_23
            );
            let __th_25 = cons(
                "(def __xam_qq_ev (form depth lex mid tot kstk) (if (null (pairp form)) (__xam_co form mid tot kstk) (let ((hd (car form)) (tl (cdr form))) (cond ((and (symbolp hd) (equal (string-downcase (str hd)) \"__xa_vec_lit\")) (__xam_qq_vec tl depth lex mid tot (cons (list 14 hd) kstk))) ((and (symbolp hd) (or (equal (string-downcase (str hd)) \"unquote\") (equal (string-downcase (str hd)) \"unquote-splicing\")) (pairp tl) (null (cdr tl))) (if (fx= depth 0) (__xam_ev (car tl) lex 0 mid tot (cons (list 15 hd) kstk)) (__xam_qq_ev (car tl) (fx- depth 1) lex mid tot (cons (list 15 hd) kstk)))) ((and (symbolp hd) (equal (string-downcase (str hd)) \"quasiquote\") (pairp tl) (null (cdr tl))) (__xam_qq_ev (car tl) (fx+ depth 1) lex mid tot (cons (list 15 hd) kstk))) (t (__xam_qq_ev hd depth lex mid tot (cons (list 13 tl depth lex) kstk)))))))\n",
                __th_24
            );
            let __th_26 = cons(
                "(def __xam_ev_list (xs lex mid tot kstk) (if (null xs) (__xam_co nil mid tot kstk) (__xam_ev (car xs) lex 0 mid tot (cons (list 0 nil (cdr xs) lex) kstk))))\n",
                __th_25
            );
            let __th_27 = cons(
                "(def __xam_ev_let_step (hd nd td body blex is-st olex mid tot kstk) (if (null td) (__xam_ev_list body blex mid tot (cons (list 1 (list hd (reverse nd))) kstk)) (let ((b0 (car td)) (nlex (if is-st blex olex))) (cond ((and (pairp b0) (fx= (__xam_len b0 0) 2)) (__xam_ev (nth 1 b0) nlex 0 mid tot (cons (list 2 hd nd (cdr td) body (car b0) (__xam_bind_one (car b0) blex) is-st olex) kstk))) ((and (pairp b0) (fx= (__xam_len b0 0) 1)) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one (car b0) blex) is-st olex mid tot kstk)) ((symbolp b0) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one b0 blex) is-st olex mid tot kstk)) (t (__xam_ev_list body blex mid tot (cons (list 1 (list hd (append (reverse nd) td))) kstk)))))))\n",
                __th_26
            );
            let __th_28 = cons(
                "(def __xam_ev_let (hd bnds body lex is-star mid tot kstk) (if (or (null bnds) (null (pairp bnds))) (__xam_ev_list body lex mid tot (cons (list 1 (list hd bnds)) kstk)) (__xam_ev_let_step hd nil bnds body lex is-star lex mid tot kstk)))\n",
                __th_27
            );
            let __th_29 = cons(
                "(def __xam_ev_cond (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl lex mid tot (cons (list 5 nil (cdr cls) lex) kstk)) (__xam_co cls mid tot kstk)))))\n",
                __th_28
            );
            let __th_30 = cons(
                "(def __xam_ev_case (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) lex mid tot (cons (list 6 nil (cdr cls) (car cl) lex) kstk)) (__xam_co cls mid tot kstk)))))\n",
                __th_29
            );
            let __th_31 = cons(
                "(def __xam_ev_match_cl (cl done rest isrecv lex mid tot kstk) (if (or (null (pairp cl)) (fx< (__xam_len cl 0) 2)) (__xam_co cl mid tot (cons (list 16 done rest isrecv lex) kstk)) (let ((pat (car cl)) (crem (cdr cl))) (cond ((and isrecv (pairp pat) (symbolp (car pat)) (equal (string-downcase (str (car pat))) \":after\") (pairp (cdr pat))) (__xam_ev (nth 1 pat) lex 0 mid tot (cons (list 10 done rest (car pat) crem isrecv lex) kstk))) (t (let ((nlex (__xam_pat_lex pat lex))) (if (and (symbolp (car crem)) (equal (string-downcase (str (car crem))) \":when\") (pairp (cdr crem)) (pairp (cdr (cdr crem)))) (__xam_ev (nth 1 crem) nlex 0 mid tot (cons (list 8 done rest pat (car crem) (cdr (cdr crem)) isrecv lex nlex) kstk)) (__xam_ev_list crem nlex mid tot (cons (list 9 done rest pat nil isrecv lex) kstk)))))))))\n",
                __th_30
            );
            let __th_32 = cons(
                "(def __xam_ev_match (cls isrecv lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (__xam_ev_match_cl (car cls) nil (cdr cls) isrecv lex mid tot kstk)))\n",
                __th_31
            );
            let __th_33 = cons(
                "(def __xam_ev_tstep (st done rest lex mid tot kstk) (if (and (pairp st) (fx>= (__xam_len st 0) 1)) (if (symbolp (car st)) (__xam_ev_list (cdr st) lex mid tot (cons (list 12 done rest (car st) t lex) kstk)) (__xam_ev_list st lex mid tot (cons (list 12 done rest nil nil lex) kstk))) (__xam_co st mid tot (cons (list 12 done rest nil nil lex) kstk))))\n",
                __th_32
            );
            let __th_34 = cons(
                "(def __xam_ev (expr lex step mid tot kstk) (cond ((null (pairp expr)) (__xam_co expr mid tot kstk)) ((and (fx= step 0) (null (__xam_has_mac expr))) (__xam_co expr mid tot kstk)) ((fx< (__xam_len expr 0) 0) (if (and (symbolp (car expr)) (__xam_is (string-downcase (str (car expr)))) (null (map-has lex (string-downcase (str (car expr)))))) (error (cat \"Malformed macro call: improper argument list in \" (str (car expr)))) (__xam_co expr mid tot kstk))) (t (let ((hd (car expr)) (args (cdr expr))) (if (null (symbolp hd)) (__xam_ev_list expr lex mid tot kstk) (let ((hn (string-downcase (str hd)))) (cond ((or (equal hn \"quote\") (equal hn \"__xa_vec_lit\")) (__xam_co expr mid tot kstk)) ((and (equal hn \"quasiquote\") (pairp args) (null (cdr args))) (__xam_qq_ev (car args) 0 lex mid tot (cons (list 15 hd) kstk))) ((and (__xam_is hn) (null (map-has lex hn))) (cond ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" hn))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call hn args mid) args mid hn (cdr tot)))) (__xam_ev (car cr) lex (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)) kstk))))) ((or (equal hn \"let\") (equal hn \"par-let\")) (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex nil mid tot kstk) (__xam_co expr mid tot kstk))) ((equal hn \"let*\") (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex t mid tot kstk) (__xam_co expr mid tot kstk))) ((or (equal hn \"bind\") (equal hn \"mv-let\")) (if (and (pairp args) (pairp (cdr args))) (__xam_ev (nth 1 args) lex 0 mid tot (cons (list 3 hd (car args) (cdr (cdr args)) (__xam_bind_ps (car args) lex)) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"lambda\") (if (pairp args) (let ((aft (cdr args)) (blex (__xam_bind_ps (car args) lex))) (if (and (pairp aft) (symbolp (car aft)) (equal (str (car aft)) \"->\") (pairp (cdr aft))) (__xam_ev_list (cdr (cdr aft)) blex mid tot (cons (list 1 (list hd (car args) (car aft) (nth 1 aft))) kstk)) (__xam_ev_list aft blex mid tot (cons (list 1 (list hd (car args))) kstk)))) (__xam_co expr mid tot kstk))) ((equal hn \"cond\") (__xam_ev_cond args lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"case\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 4 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"match\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 7 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"recv-match\") (__xam_ev_match args t lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"->>\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 11 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) (t (__xam_ev_list args lex mid tot (cons (list 1 (list hd)) kstk))))))))))\n",
                __th_33
            );
            let __th_35 = cons(
                "(def __xam_co (val mid tot kstk) (if (null kstk) (list val mid tot) (let* ((fr (car kstk)) (rem (cdr kstk)) (k (car fr))) (cond ((fx= k 0) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev (car td) (nth 3 fr) 0 mid tot (cons (list 0 nd (cdr td) (nth 3 fr)) rem))))) ((fx= k 1) (__xam_co (append (nth 1 fr) val) mid tot rem)) ((fx= k 2) (__xam_ev_let_step (nth 1 fr) (cons (list (nth 5 fr) val) (nth 2 fr)) (nth 3 fr) (nth 4 fr) (nth 6 fr) (nth 7 fr) (nth 8 fr) mid tot rem)) ((fx= k 3) (__xam_ev_list (nth 3 fr) (nth 4 fr) mid tot (cons (list 1 (list (nth 1 fr) (nth 2 fr) val)) rem))) ((fx= k 4) (__xam_ev_case (nth 2 fr) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 5) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl (nth 3 fr) mid tot (cons (list 5 nd (cdr td) (nth 3 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 6) (let ((nd (cons (cons (nth 3 fr) val) (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) (nth 4 fr) mid tot (cons (list 6 nd (cdr td) (car cl) (nth 4 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 7) (__xam_ev_match (nth 2 fr) nil (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 8) (__xam_ev_list (nth 5 fr) (nth 8 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (nth 3 fr) (list (nth 4 fr) val) (nth 6 fr) (nth 7 fr)) rem))) ((fx= k 9) (let* ((cl (cons (nth 3 fr) (append (nth 4 fr) val))) (nd (cons cl (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 5 fr) (nth 6 fr) mid tot rem)))) ((fx= k 10) (__xam_ev_list (nth 4 fr) (nth 6 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (list (nth 3 fr) val) nil (nth 5 fr) (nth 6 fr)) rem))) ((fx= k 11) (let ((td (nth 2 fr))) (if (null td) (__xam_co (list (nth 1 fr) val) mid tot rem) (__xam_ev_tstep (car td) nil (cdr td) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))))) ((fx= k 12) (let* ((st (if (nth 4 fr) (cons (nth 3 fr) val) val)) (nd (cons st (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_tstep (car td) nd (cdr td) (nth 5 fr) mid tot rem)))) ((fx= k 13) (__xam_qq_ev (nth 1 fr) (nth 2 fr) (nth 3 fr) mid tot (cons (list 14 val) rem))) ((fx= k 14) (__xam_co (cons (nth 1 fr) val) mid tot rem)) ((fx= k 15) (__xam_co (list (nth 1 fr) val) mid tot rem)) ((fx= k 17) (__xam_qq_vec (nth 1 fr) (nth 2 fr) (nth 3 fr) mid tot (cons (list 14 val) rem))) (t (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 3 fr) (nth 4 fr) mid tot rem))))))))\n",
                __th_34
            );
            let __th_36 = cons(
                "(def __xam_exp_top_mac (f step mid tot) (if (and (pairp f) (symbolp (car f)) (__xam_is (string-downcase (str (car f))))) (cond ((fx< (__xam_len f 0) 0) (error (cat \"Malformed macro call: improper argument list in \" (str (car f))))) ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" (str (car f))))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call (string-downcase (str (car f))) (cdr f) mid) (cdr f) mid (string-downcase (str (car f))) (cdr tot)))) (__xam_exp_top_mac (car cr) (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)))))) (list f mid tot)))\n",
                __th_35
            );
            let __th_37 = cons(
                "(def __xam_wrap_mtop_onto (own xs acc) (if (null xs) acc (__xam_wrap_mtop_onto own (cdr xs) (cons (list '__xa_mod_top own (car xs)) acc))))\n",
                __th_36
            );
            let __th_38 = cons(
                "(def __xam_exp_ps (ps lex mid tot acc) (if (null ps) (list (reverse acc) mid tot) (let ((p (car ps))) (if (and (pairp p) (fx= (__xam_len p 0) 3)) (let ((r (__xam_ev (nth 2 p) lex 0 mid tot nil))) (__xam_exp_ps (cdr ps) lex (nth 1 r) (nth 2 r) (cons (list (car p) (nth 1 p) (car r)) acc))) (__xam_exp_ps (cdr ps) lex mid tot (cons p acc))))))\n",
                __th_37
            );
            let __th_39 = cons(
                "(def __xam_has_res_l (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (equal (string-downcase (str x)) \"result\") t (__xam_has_res_l rem))) ((pairp x) (let ((hd (car x))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_has_res_l rem) (__xam_has_res_l (cons (car x) (cons (cdr x) rem)))))) (t (__xam_has_res_l rem))))))\n",
                __th_38
            );
            let __th_40 = cons(
                "(def __xam_pred_head_p (p0) (and (pairp p0) (symbolp (car p0)) (let ((s (string-downcase (str (car p0))))) (or (equal s \"=\") (equal s \"<\") (equal s \">\") (equal s \"<=\") (equal s \">=\") (equal s \"fx=\") (equal s \"fx<\") (equal s \"fx>\") (equal s \"fx<=\") (equal s \"fx>=\") (equal s \"f64=\") (equal s \"f64<\") (equal s \"f64>\") (equal s \"f64<=\") (equal s \"f64>=\") (equal s \"and\") (equal s \"or\") (equal s \"not\") (equal s \"eq\") (equal s \"equal\") (equal s \"null\") (equal s \"pairp\") (equal s \"vecp\") (equal s \"pvecp\") (equal s \"mapp\") (equal s \"numberp\") (equal s \"stringp\") (equal s \"symbolp\") (equal s \"futurep\")))))\n",
                __th_39
            );
            let __th_41 = cons(
                "(def __xam_ret_ref_p (rt) (if (and (pairp rt) (fx= (__xam_len rt 0) 2) (pairp (nth 1 rt))) (let ((t0 (car rt)) (p0 (nth 1 rt))) (if (and (symbolp t0) (not (null t0))) (let ((ts (string-downcase (str t0)))) (cond ((or (equal ts \"values\") (equal ts \"fn\") (equal ts \"function\") (equal ts \"struct\") (equal ts \"?\") (equal ts \"tuple\")) nil) ((or (equal ts \"list\") (equal ts \"vec\") (equal ts \"pvec\") (equal ts \"!vec\") (equal ts \"map\") (equal ts \"!map\") (equal ts \"pair\") (equal ts \"future\")) (or (__xam_has_res_l (list p0)) (__xam_pred_head_p p0))) (t t))) t)) nil))\n",
                __th_40
            );
            let __th_42 = cons(
                "(def __xam_exp_rest (rest lex mid tot) (cond ((and (pairp rest) (symbolp (car rest)) (equal (str (car rest)) \"->\") (pairp (cdr rest)) (pairp (cdr (cdr rest)))) (let* ((rt (nth 1 rest)) (aft (cdr (cdr rest))) (rt2 (if (__xam_ret_ref_p rt) (let ((r0 (__xam_ev (nth 1 rt) (map-put lex \"result\" t) 0 mid tot nil))) (list (list (car rt) (car r0)) (nth 1 r0) (nth 2 r0))) (list rt mid tot))) (rtv (car rt2)) (m1 (nth 1 rt2)) (t1 (nth 2 rt2))) (if (and (pairp aft) (__xam_cap_p (car aft)) (pairp (cdr aft))) (let ((r1 (__xam_ev_list (cdr aft) lex m1 t1 nil))) (list (cons (car rest) (cons rtv (cons (car aft) (car r1)))) (nth 1 r1) (nth 2 r1))) (let ((r1 (__xam_ev_list aft lex m1 t1 nil))) (list (cons (car rest) (cons rtv (car r1))) (nth 1 r1) (nth 2 r1)))))) ((and (pairp rest) (__xam_cap_p (car rest)) (pairp (cdr rest))) (let ((r1 (__xam_ev_list (cdr rest) lex mid tot nil))) (list (cons (car rest) (car r1)) (nth 1 r1) (nth 2 r1)))) (t (__xam_ev_list rest lex mid tot nil))))\n",
                __th_41
            );
            let __th_43 = cons(
                "(def __xam_top_loop (todo mid tot acc) (if (null todo) (list (reverse acc) mid tot) (let ((f (car todo)) (rem (cdr todo))) (if (and (pairp f) (symbolp (car f))) (let ((hn (string-downcase (str (car f))))) (cond ((equal hn \"module\") (error \"Macro expansion cannot emit (module ...) declarations\")) ((equal hn \"import\") (error \"Macro expansion cannot emit (import ...) declarations\")) ((equal hn \"defmacro\") (if (and (pairp (cdr f)) (symbolp (nth 1 f)) (__xam_is (string-downcase (str (nth 1 f))))) (__xam_top_loop rem mid tot acc) (if (and (__xam_has_mac f) (fx>= (__xam_len f 0) 4)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r (__xam_ev_list (cdr (cdr (cdr f))) lex mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (cons (car f) (cons (nth 1 f) (cons (nth 2 f) (car r)))) acc))) (__xam_top_loop rem mid tot (cons f acc))))) ((__xam_is hn) (let* ((r (__xam_exp_top_mac f 0 mid tot)) (ef (car r)) (m1 (nth 1 r)) (t1 (nth 2 r))) (if (and (pairp ef) (symbolp (car ef)) (equal (string-downcase (str (car ef))) \"progn\") (fx>= (__xam_len ef 0) 1)) (__xam_top_loop (append (cdr ef) rem) m1 t1 acc) (__xam_top_loop (cons ef rem) m1 t1 acc)))) ((and (equal hn \"progn\") (fx>= (__xam_len f 0) 1)) (__xam_top_loop (append (cdr f) rem) mid tot acc)) ((or (equal hn \"struct\") (equal hn \"defstruct\") (equal hn \"data\") (equal hn \"type\") (equal hn \"trait\") (equal hn \"export\") (equal hn \"extern-c\") (equal hn \"export-c\") (equal hn \"__xa_struct_meta\") (equal hn \"__xa_data_meta\") (equal hn \"__xa_mod_priv_meta\")) (__xam_top_loop rem mid tot (cons f acc))) ((null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc))) ((and (equal hn \"impl\") (fx>= (__xam_len f 0) 2)) (let* ((r (__xam_top_loop (cdr (cdr f)) mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (cons (car f) (cons (nth 1 f) (car r))) acc)))) ((and (or (equal hn \"def\") (equal hn \"defun\") (equal hn \"def-\") (equal hn \"defun-local\")) (fx>= (__xam_len f 0) 4)) (let* ((ps (nth 2 f)) (lex (__xam_bind_ps ps (make-map))) (pr (__xam_exp_ps ps lex mid tot nil)) (rr (__xam_exp_rest (cdr (cdr (cdr f))) lex (nth 1 pr) (nth 2 pr)))) (__xam_top_loop rem (nth 1 rr) (nth 2 rr) (cons (cons (car f) (cons (nth 1 f) (cons (car pr) (car rr)))) acc)))) ((and (or (equal hn \"law\") (equal hn \"bidi-law\") (equal hn \"verify-theorem\")) (fx= (__xam_len f 0) 5)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r1 (__xam_ev (nth 3 f) lex 0 mid tot nil)) (r2 (__xam_ev (nth 4 f) lex 0 (nth 1 r1) (nth 2 r1) nil))) (__xam_top_loop rem (nth 1 r2) (nth 2 r2) (cons (list (car f) (nth 1 f) (nth 2 f) (car r1) (car r2)) acc)))) ((and (equal hn \"__xa_mod_top\") (fx= (__xam_len f 0) 3)) (let* ((own (nth 1 f)) (inn (nth 2 f)) (r (__xam_top_loop (list inn) mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (__xam_wrap_mtop_onto own (car r) acc)))) (t (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc)))))) (if (null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc)) (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc))))))))\n",
                __th_42
            );
            let __th_44 = cons(
                "(def __xam_expand_batch_l (pairs mid tot acc) (if (null pairs) (list (reverse acc) mid (car tot)) (let* ((p (car pairs)) (r (__xam_top_loop (list (cdr p)) mid tot nil))) (__xam_expand_batch_l (cdr pairs) (nth 1 r) (nth 2 r) (cons (cons (car p) (car r)) acc)))))\n",
                __th_43
            );
            let __th_45 = cons(
                "(def __xam_expand_batch (pairs start-id start-tot seed-mgs) (__xam_expand_batch_l pairs start-id (cons start-tot (__xam_ids_put seed-mgs (__xam_mg_collect (list pairs) (make-map)))) nil))\n",
                __th_44
            );
            let __th_46 = cons(
                "(def __xam_flat_l (stk out) (if (null stk) out (let ((x (car stk)) (rem (cdr stk))) (cond ((pairp x) (__xam_flat_l (cons (cdr x) (cons (car x) rem)) (cons 0 out))) ((vecp x) (__xam_flat_l (__xam_push_vec x 0 (len x) rem) (cons (fx+ (len x) 1) out))) (t (__xam_flat_l rem (cons (list x) out)))))))\n",
                __th_45
            );
            cons(
                "(def __xam_expand_batch_flat (pairs start-id start-tot seed-mgs) (let ((r (__xam_expand_batch pairs start-id start-tot seed-mgs))) (list (__xam_flat_l (list (car r)) nil) (nth 1 r) (nth 2 r))))\n",
                __th_46
            )
        }
    )
}

/// Build an AVL set of lowercase macro names ready to expand in the current wave.
pub fn xa_umac_ready_set(ready: Val, acc: Val) -> Val {
    if ready.is_none() {
        acc
    } else {
        let mn = string_downcase((nth(1, head(ready))).to_string());
        xa_umac_ready_set(tail(ready), xa_avl_put(mn, true, acc))
    }
}

/// Scan one cdr spine for macro name mentions, queuing only nested pairs.
pub fn xa_umac_mentions_spine(x: Val, rem: Val, rset: Val) -> Val {
    if pairp(x) {
        let hd = head(x);
        if pairp(hd) {
            xa_umac_mentions_spine(hd, cons(tail(x), rem), rset)
        } else if (symbolp(hd) && al_truthy(&(xa_sb_has_p(string_downcase(hd.to_string()), rset)))) {
            true
        } else {
            xa_umac_mentions_spine(tail(x), rem, rset)
        }
    } else if (symbolp(x) && al_truthy(&(xa_sb_has_p(string_downcase(x.to_string()), rset)))) {
        true
    } else {
        xa_umac_mentions_any(rem, rset)
    }
}

/// Fast pre-filter checking whether a top-level form mentions any macro name in `rset` before shipping it to the sandbox.
pub fn xa_umac_mentions_any(stk: Val, rset: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        xa_umac_mentions_spine(head(stk), tail(stk), rset)
    }
}

/// Partition program forms into untouched `(keep . form)` entries, dropped ready `defmacro`s, and `(idx . form)` sandbox work items.
pub fn xa_umac_partition(forms: Val, rset: Val, idx: Val, skel: Val, work: Val) -> Val {
    if forms.is_none() {
        cons(reverse(skel), reverse(work))
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "defmacro") &&
            pairp(tail(f)) &&
            symbolp(nth(1, f)) &&
            (!(xa_avl_get(string_downcase((nth(1, f)).to_string()), rset)).is_none())) {
            xa_umac_partition(tail(forms), rset, idx, skel, work)
        } else if al_truthy(&(xa_umac_mentions_any(vec![f], rset))) {
            xa_umac_partition(tail(forms), rset, (idx + 1), cons(cons(sym("slot"), idx), skel), cons(cons(idx, f), work))
        } else {
            xa_umac_partition(tail(forms), rset, idx, cons(cons(sym("keep"), f), skel), work)
        }
    }
}

/// Take up to `n` work items from the front of the macro-expansion queue for one sandbox batch.
pub fn xa_umac_take_n(xs: Val, n: Val, acc: Val) -> Val {
    if (xs.is_none() || (n <= 0)) {
        cons(reverse(acc), xs)
    } else {
        xa_umac_take_n(tail(xs), (n - 1), cons(head(xs), acc))
    }
}

/// Record expanded `(idx . forms)` results returned by one sandbox batch into the splice lookup AVL map.
pub fn xa_umac_put_batch(pairs: Val, amap: Val) -> Val {
    if pairs.is_none() {
        amap
    } else {
        let p = head(pairs);
        xa_umac_put_batch(tail(pairs), xa_avl_put(head(p).to_string(), tail(p), amap))
    }
}

/// Reconstruct the full program form list by splicing expanded sandbox results back into the skeleton order.
pub fn xa_umac_splice_skel(skel: Val, amap: Val, acc: Val) -> Val {
    if skel.is_none() {
        reverse(acc)
    } else {
        let it = head(skel);
        if al_eq(head(it), sym("keep")) {
            xa_umac_splice_skel(tail(skel), amap, cons(tail(it), acc))
        } else {
            let hit = xa_avl_get(tail(it).to_string(), amap);
            xa_umac_splice_skel(tail(skel), amap, xa_rev_prepend((if hit.is_none() { None } else { tail(hit) }), acc))
        }
    }
}

/// Detect sandbox OOM errors so `xa-umac-exec-batches` can halve the batch size and retry.
pub fn xa_umac_is_oom_err_p(msg: Val) -> Val {
    (stringp(msg) && (msg == "Sandbox memory limit exceeded"))
}

/// Compile-time CPU budget for macro expansion. Every sandbox batch (at most 512 top-level forms) gets
/// xa-umac-batch-fuel (5e7, the runaway-expansion guard) plus xa-umac-site-fuel (1e6) per macro CALL (macro name in
/// head position outside quoted data) in the batch, at most xa-umac-pair-fuel (3e4) per code pair of the batch (so the
/// bonus is also bounded by the source size); each batch also credits that same allowance to the per-compilation pool, which starts at
/// xa-umac-total-fuel (2e8) and is capped at xa-umac-fuel-cap (1e9). So the total scales with the number of macro
/// call sites. Compiling src/xa_compiler_all.aln needs 2.4e6 steps in total (5.5e5 in the largest batch).
pub fn xa_umac_batch_fuel() -> Val {
    50000000
}

/// Return the initial per-compilation macro-expansion CPU step pool (2e8 steps).
pub fn xa_umac_total_fuel() -> Val {
    200000000
}

/// Return the per-macro-call-site fuel allowance (1e6 steps) added to each batch and the total pool.
pub fn xa_umac_site_fuel() -> Val {
    1000000
}

/// Return the hard upper cap (1e9 steps) on the per-compilation macro-expansion fuel pool.
pub fn xa_umac_fuel_cap() -> Val {
    1000000000
}

/// Return the per-code-pair fuel cap (3e4 steps) bounding the macro-site bonus by batch source size.
pub fn xa_umac_pair_fuel() -> Val {
    30000
}

/// Detect sandbox fuel exhaustion errors to report a clear macro step-budget message when the total pool runs dry.
pub fn xa_umac_fuel_err_p(msg: Val) -> Val {
    (stringp(msg) && (msg == "Sandbox fuel limit exceeded"))
}

/// Strip lexical environments from `(expr . lex)` quasiquote-unquote pairs for macro call-site counting.
pub fn xa_umac_unq_forms(ents: Val, acc: Val) -> Val {
    if ents.is_none() {
        acc
    } else {
        xa_umac_unq_forms(tail(ents), cons(head(head(ents)), acc))
    }
}

/// (calls . pairs) of a batch: macro-name occurrences in CALL position outside quote/quasiquote data (the unquote
/// operands of a quasiquote are code), and the number of code pairs (the source size the per-call bonus is bounded by)
pub fn xa_umac_count_sites(stk: Val, rset: Val, n: Val, p: Val) -> Val {
    if stk.is_none() {
        cons(n, p)
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if pairp(x).is_none() {
            xa_umac_count_sites(rem, rset, n, p)
        } else {
            let hd = head(x);
            if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "quote") ||
                    (string_downcase(hd.to_string()) == "__xa_vec_lit"))) {
                xa_umac_count_sites(rem, rset, n, (p + 1))
            } else if (symbolp(hd) &&
                (string_downcase(hd.to_string()) == "quasiquote") &&
                pairp(tail(x)) &&
                tail(tail(x)).is_none()) {
                xa_umac_count_sites(xa_umac_unq_forms(xa_umac_push_qq_unq(vec![cons(nth(1, x), 0)], None, None), rem), rset, n, (p + 1))
            } else {
                xa_umac_count_sites(xa_mod_push_any(x, rem), rset, if (symbolp(hd) && (!(xa_avl_get(string_downcase(hd.to_string()), rset)).is_none())) {
                    (n + 1)
                } else {
                    n
                }, (p + 1))
            }
        }
    }
}

/// Compute a batch's dynamic fuel bonus as `min(calls * site_fuel, pairs * pair_fuel)`.
pub fn xa_umac_allow(stk: Val, rset: Val) -> Val {
    let cp = xa_umac_count_sites(stk, rset, 0, 0);
    let a = (xa_umac_site_fuel() * head(cp));
    let b = (xa_umac_pair_fuel() * tail(cp));
    if (a < b) {
        a
    } else {
        b
    }
}

/// Cold-bootstrap host probe: the Stage-0 VM's `xa-jit-sandbox-stats` is plain `xa-jit-sandbox` (2-slot `#(tag val)`),
/// while every native result carries stats, even the `#(err msg 0 0 ns)` a NUL in the name returns before any compile.
// !caps: !jit
pub fn xa_umac_stage0_host_p() -> Val {
    ((xa_jit_sandbox_stats(None, concat("__xam_probe", bytes_byte(0)), None, "none", 1, 1)).len() == 2)
}

/// Caps of the expander's scratch sandbox: the non-forgeable `xa-macro-scratch-caps` marker on native hosts, else "none"
/// on the Stage-0 VM, whose interpreted sandbox takes only caps strings and never type-checks (the marker is moot).
// !caps: !jit
pub fn xa_umac_scratch_caps() -> Val {
    if al_truthy(&(xa_umac_stage0_host_p())) {
        "none"
    } else {
        xa_macro_scratch_caps()
    }
}

/// One expansion attempt of walker entry `fn` within `min(avail, blim)` steps (a step-budget error when none are left).
// !caps: !jit
pub fn xa_umac_run_batch(bundle: Val, fn_: Val, args: Val, avail: Val, blim: Val) -> Val {
    let cap = (if (avail < blim) { avail } else { blim });
    if (cap <= 0) {
        vec![sym("err"), "Macro expansion step budget exceeded", 0, 0]
    } else {
        xa_jit_sandbox_stats(bundle, fn_, args, xa_umac_scratch_caps(), 67108864, cap)
    }
}

/// Steps a sandbox result reports in its stats slot 2 (0 for the Stage-0 VM's plain `#(tag val)` results).
pub fn xa_umac_res_used(res: Val) -> Val {
    if (vecp(res) && (res.len() > 2) && numberp(al_at(res, 2))) {
        al_at(res, 2)
    } else {
        0
    }
}

/// The sandbox result copy refuses values nested deeper than 256 levels; the batch is then rerun flat.
pub fn xa_umac_depth_err_p(msg: Val) -> Val {
    (
        stringp(msg) &&
        ((msg == "Maximum recursion depth exceeded") || (msg == "Maximum recursion depth exceeded\n"))
    )
}

/// Pop `n` decoder stack values: `(values-in-push-order . rest-of-stack)`.
pub fn xa_umac_unflat_pop(n: Val, vs: Val, acc: Val) -> Val {
    if (n <= 0) {
        cons(acc, vs)
    } else {
        xa_umac_unflat_pop((n - 1), tail(vs), cons(head(vs), acc))
    }
}

/// Decode the postfix tokens of `__xam_flat_l` (`(x)` pushes atom x, 0 conses the top two values, n >= 1 packs the
/// top n - 1 into a vector) on an explicit stack, so any nesting depth rebuilds without native recursion.
pub fn xa_umac_unflat_loop(toks: Val, vs: Val) -> Val {
    if toks.is_none() {
        head(vs)
    } else if pairp(head(toks)) {
        xa_umac_unflat_loop(tail(toks), cons(head(head(toks)), vs))
    } else if (head(toks) == 0) {
        xa_umac_unflat_loop(tail(toks), cons(cons(head(tail(vs)), head(vs)), tail(tail(vs))))
    } else {
        let pk = xa_umac_unflat_pop((head(toks) - 1), vs, None);
        xa_umac_unflat_loop(tail(toks), cons(apply(vec, head(pk)), tail(pk)))
    }
}

/// Run macro-expansion batches inside capability-free (`xa-umac-scratch-caps`) `xa-jit-sandbox-stats`, halving batch
/// size on OOM, rerunning too deeply nested results flat (`__xam_expand_batch_flat`), and accounting fuel.
// !caps: !jit
pub fn xa_umac_exec_batches(bundle: Val, work: Val, cur_id: Val, cur_tot: Val, amap: Val, first_p: Val, bsize: Val, left: Val, rset: Val, seed_mgs: Val) -> Val {
    if (work.is_none() && first_p.is_none()) {
        cons(true, vec![amap, cur_id, cur_tot, left])
    } else {
        let tk = xa_umac_take_n(work, bsize, None);
        let chunk = head(tk);
        let rem = tail(tk);
        let allow = xa_umac_allow(vec![chunk], rset);
        let avail = {
            let a = (left + allow);
            if (a < xa_umac_fuel_cap()) {
                a
            } else {
                xa_umac_fuel_cap()
            }
        };
        let blim = (xa_umac_batch_fuel() + allow);
        let args = vec![chunk, cur_id, cur_tot, seed_mgs];
        let res0 = xa_umac_run_batch(bundle, "__xam_expand_batch", args, avail, blim);
        let used0 = xa_umac_res_used(res0);
        let flat_p = (if (!(al_at(res0, 0) == sym("ok"))) { xa_umac_depth_err_p(al_at(res0, 1)) } else { None });
        let avail1 = (if al_truthy(&(flat_p)) { (avail - used0) } else { avail });
        let res1 = if al_truthy(&(flat_p)) {
            xa_umac_run_batch(bundle, "__xam_expand_batch_flat", args, avail1, blim)
        } else {
            res0
        };
        let res = if (al_truthy(&(flat_p)) && (al_at(res1, 0) == sym("ok"))) {
            vec![sym("ok"), cons(xa_umac_unflat_loop(head(al_at(res1, 1)), None), tail(al_at(res1, 1)))]
        } else {
            res1
        };
        let used = (if al_truthy(&(flat_p)) { (used0 + xa_umac_res_used(res1)) } else { used0 });
        let left2 = (avail - used);
        if (!(al_at(res, 0) == sym("ok"))) {
            let emsg0 = (if stringp(al_at(res, 1)) { al_at(res, 1) } else { format_sexp(al_at(res, 1)) });
            let emsg = if (al_truthy(&(xa_umac_fuel_err_p(emsg0))) && (avail1 < blim)) {
                "Macro expansion step budget exceeded"
            } else {
                emsg0
            };
            let clen = xa_list_len(chunk);
            if ((clen > 1) && al_truthy(&(xa_umac_is_oom_err_p(emsg)))) {
                xa_umac_exec_batches(bundle, work, cur_id, cur_tot, amap, first_p, al_div(clen, 2), left2, rset, seed_mgs)
            } else {
                cons(None, emsg)
            }
        } else {
            let out = al_at(res, 1);
            let pairs = nth(0, out);
            let nid = nth(1, out);
            let ntot = nth(2, out);
            let amap2 = xa_umac_put_batch(pairs, amap);
            let seed2 = if rem.is_none() {
                seed_mgs
            } else {
                xa_umac_mg_uniq_loop(vec![pairs], xa_umac_list_to_avl(seed_mgs, None), seed_mgs)
            };
            xa_umac_exec_batches(bundle, rem, nid, ntot, amap2, None, bsize, left2, rset, seed2)
        }
    }
}

/// Tail-recursive worklist loop checking top-level, `module`, and `progn` forms for forbidden `__xam_*` definitions.
pub fn xa_umac_chk_no_xam_defs_loop(stk: Val) -> Val {
    if pairp(stk).is_none() {
        true
    } else {
        let f = head(stk);
        let rem = tail(stk);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) {
                let fn_ = xa_def_hdr_name(nth(1, f));
                if ((!fn_.is_none()) && al_truthy(&(xa_umac_xam_pfx_p(fn_.to_string())))) {
                    panic!("{}", concat("Forbidden internal macro symbol in user code: ", fn_.to_string()));
                } else {
                    xa_umac_chk_no_xam_defs_loop(rem)
                }
            } else if ((hn == "module") && pairp(tail(tail(f)))) {
                xa_umac_chk_no_xam_defs_loop(xa_mod_push_any(tail(tail(f)), rem))
            } else if (hn == "progn") {
                xa_umac_chk_no_xam_defs_loop(xa_mod_push_any(tail(f), rem))
            } else if ((hn == "__xa_mod_top") && pairp(tail(tail(f)))) {
                xa_umac_chk_no_xam_defs_loop(cons(nth(2, f), rem))
            } else {
                xa_umac_chk_no_xam_defs_loop(rem)
            }
        } else {
            xa_umac_chk_no_xam_defs_loop(rem)
        }
    }
}

/// A user program may not define names in the expander's reserved __xam_ namespace (they would shadow the sandbox
/// walker's helpers) nor hide a `defmacro` in a (progn ...); matches alien-eval's checks and messages.
pub fn xa_umac_chk_no_xam_defs(forms: Val) -> Val {
    let _pg = xa_umac_chk_progn_defmacro_loop(xa_umac_tag_forms(forms, None, None));
    xa_umac_chk_no_xam_defs_loop(forms)
}

/// Push each form of a proper or dotted list onto `stk` as `(in-progn . form)` for `xa-umac-chk-progn-defmacro-loop`.
pub fn xa_umac_tag_forms(xs: Val, in_pg: Val, stk: Val) -> Val {
    if pairp(xs) {
        xa_umac_tag_forms(tail(xs), in_pg, cons(cons(in_pg, head(xs)), stk))
    } else if xs.is_none() {
        stk
    } else {
        cons(cons(in_pg, xs), stk)
    }
}

/// `defmacro`, `trait`, and `impl` are collected only at top level (or, for `defmacro`, directly in a module body), so
/// one inside a user-written `(progn ...)` would silently be dropped or diverge from `alien-eval`: reject it up front
/// (macro-emitted progns are spliced and collected later).
pub fn xa_umac_chk_progn_defmacro_loop(stk: Val) -> Val {
    if pairp(stk).is_none() {
        true
    } else {
        let it = head(stk);
        let f = tail(it);
        let rem = tail(stk);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if (al_truthy(&(head(it))) && (hn == "defmacro")) {
                panic!("{}", concat("defmacro must be a top-level form, not inside (progn ...): ", format_sexp(nth(1, f))));
            } else if (al_truthy(&(head(it))) && ((hn == "trait") || (hn == "impl"))) {
                panic!("{}", concat("Trait error: ", concat(hn, " must be a top-level form, not inside (progn ...)")));
            } else if ((hn == "module") && pairp(tail(tail(f)))) {
                xa_umac_chk_progn_defmacro_loop(xa_umac_tag_forms(tail(tail(f)), head(it), rem))
            } else if (hn == "progn") {
                xa_umac_chk_progn_defmacro_loop(xa_umac_tag_forms(tail(f), true, rem))
            } else {
                xa_umac_chk_progn_defmacro_loop(rem)
            }
        } else {
            xa_umac_chk_progn_defmacro_loop(rem)
        }
    }
}

/// Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules,
/// check fn/macro clashes and trait-method/macro clashes), optionally allowing host stash ops in trusted evaluator
/// builds; returns `(hasm mforms start-id imp-unqual)`.
pub fn xa_umac_prep_opts(forms0: Val, allow_stash: Val, ifm: Val) -> Val {
    let forms = xa_norm_vec_lits(forms0);
    let _chk = xa_check_no_internal_syms_only_opts(forms, allow_stash);
    let _chkx = xa_umac_chk_no_xam_defs(forms);
    let _nchk = xa_mod_chk_nested_modimp(forms);
    let hasm = xa_mod_has_forms_p(forms);
    let mres = (if al_truthy(&(hasm)) { xa_expand_modules_if_ext(forms, ifm) } else { cons(forms, None) });
    let mforms = head(mres);
    let imp_unqual = tail(mres);
    let _pchk = (if al_truthy(&(hasm)) { xa_mod_enforce_privs(mforms) } else { None });
    let _clash = xa_umac_chk_fn_macro_clash(mforms, xa_umac_top_macro_names(mforms, None));
    let _tmc = xa_tr_chk_macro_collide(mforms, ifm);
    let start_id = (xa_umac_max_mg_loop(vec![mforms], 0) + 1);
    let scope = (if al_truthy(&(hasm)) { xa_mod_scope_bind_map(forms, ifm) } else { None });
    vec![hasm, mforms, start_id, imp_unqual, scope]
}

/// Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules, check fn/macro clashes).
pub fn xa_umac_prep(forms0: Val) -> Val {
    xa_umac_prep_opts(forms0, None, None)
}

/// Collect all top-level `defmacro` names into an AVL set for function/macro name-clash checking.
pub fn xa_umac_top_macro_names(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (al_truthy(&(xa_umac_form_is_defmacro_p(f))) && pairp(tail(f)) && symbolp(nth(1, f))) {
            xa_umac_top_macro_names(tail(forms), xa_avl_put(string_downcase((nth(1, f)).to_string()), true, acc))
        } else {
            xa_umac_top_macro_names(tail(forms), acc)
        }
    }
}

/// Reject programs that define the same name as both a function and a macro.
pub fn xa_umac_chk_fn_macro_clash(forms: Val, mset: Val) -> Val {
    if forms.is_none() {
        true
    } else {
        let f = head(forms);
        let fn_ = if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            xa_def_hdr_name(nth(1, f))
        } else {
            None
        };
        if (!fn_.is_none()) {
            let hn = string_downcase(head(f).to_string());
            let nm = string_downcase(fn_.to_string());
            if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                (!(xa_avl_get(nm, mset)).is_none())) {
                panic!("{}", concat("Name defined as both a function and a macro: ", nm));
            } else {
                xa_umac_chk_fn_macro_clash(tail(forms), mset)
            }
        } else {
            xa_umac_chk_fn_macro_clash(tail(forms), mset)
        }
    }
}

/// Prune compile-time-only private macro helpers (`def-` / `defun-local`) that were
/// pulled into a macro expansion wave and are unreferenced by surviving runtime code.
pub fn xa_umac_priv_def_name(f: Val) -> Val {
    if (pairp(f) &&
        symbolp(head(f)) &&
        pairp(tail(f)) &&
        pairp(tail(tail(f))) &&
        pairp(tail(tail(tail(f))))) {
        let hd = string_downcase(head(f).to_string());
        let fn_ = xa_def_hdr_name(nth(1, f));
        if ((!fn_.is_none()) && ((hd == "def-") || (hd == "defun-local"))) {
            string_downcase(fn_.to_string())
        } else {
            None
        }
    } else {
        None
    }
}

/// Extract the lowercase defined name from any top-level `def`/`defun`/`def-`/`defun-local` form.
pub fn xa_umac_any_def_name(f: Val) -> Val {
    if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
        let hd = string_downcase(head(f).to_string());
        let fn_ = xa_def_hdr_name(nth(1, f));
        if ((!fn_.is_none()) &&
            ((hd == "def") || (hd == "defun") || (hd == "def-") || (hd == "defun-local"))) {
            string_downcase(fn_.to_string())
        } else {
            None
        }
    } else {
        None
    }
}

/// a macro-time helper copy `<mod>/__xa_mh_<name>` stands for the module helper `<mod>/<name>`: when the macro program only reaches
/// the copy, the original may be dead at run time too, so it is a pruning candidate (liveness is still decided by the run-time code)
pub fn xa_umac_mh_orig_name(nm: Val) -> Val {
    let i = string_find(nm, "/__xa_mh_", 0);
    if (i < 0) {
        None
    } else {
        concat((&nm[0..(i + 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&nm[(i + 9)..nm.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }
}

/// Record private macro helpers (and their un-mangled `<mod>/<name>` originals) as dead-helper pruning candidates.
pub fn xa_umac_record_priv_helpers(helpers: Val, hset: Val) -> Val {
    if helpers.is_none() {
        hset
    } else {
        let nm = xa_umac_priv_def_name(head(helpers));
        if nm.is_none() {
            xa_umac_record_priv_helpers(tail(helpers), hset)
        } else {
            let orig = xa_umac_mh_orig_name(nm);
            xa_umac_record_priv_helpers(tail(helpers), xa_avl_put(nm, true, (if orig.is_none() { hset } else { xa_avl_put(orig, true, hset) })))
        }
    }
}

/// Check whether any parameter in a definition carries a refinement predicate.
pub fn xa_umac_params_have_ref_p(ps: Val) -> Val {
    if pairp(ps).is_none() {
        None
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) {
            true
        } else {
            xa_umac_params_have_ref_p(tail(ps))
        }
    }
}

/// Check whether a function carries refinement types or `requires`/`ensures`/`decreases` contracts (disqualifying silent pruning).
pub fn xa_umac_def_has_spec_p(f: Val) -> Val {
    if (pairp(f).is_none() ||
        pairp(tail(f)).is_none() ||
        pairp(tail(tail(f))).is_none() ||
        pairp(tail(tail(tail(f)))).is_none()) {
        None
    } else {
        let sig = xa_split_defun_sig(tail(tail(tail(f))));
        let cs = xa_split_defun_contracts(nth(4, sig), None, None, None);
        al_or(
            xa_umac_params_have_ref_p(nth(2, f)),
            || al_or(
                (if al_truthy(&(head(sig))) { xa_umac_ret_ref_p(nth(1, sig)) } else { None }),
                || ((!(nth(0, cs)).is_none()) || ((!(nth(1, cs)).is_none()) || (!(nth(2, cs)).is_none())))
            )
        )
    }
}

/// Index uniquely defined, spec-free private macro helpers as pruning candidates while marking duplicates unprunable.
pub fn xa_umac_index_prune_cands(forms: Val, hset: Val, cmap: Val, dups: Val) -> Val {
    if forms.is_none() {
        cons(cmap, dups)
    } else {
        let f = head(forms);
        let anm = xa_umac_any_def_name(f);
        if (anm.is_none() || (xa_avl_get(anm, hset)).is_none()) {
            xa_umac_index_prune_cands(tail(forms), hset, cmap, dups)
        } else {
            let pnm = xa_umac_priv_def_name(f);
            if (pnm.is_none() ||
                al_truthy(&(xa_umac_def_has_spec_p(f))) ||
                (!(xa_avl_get(anm, cmap)).is_none()) ||
                (!(xa_avl_get(anm, dups)).is_none())) {
                xa_umac_index_prune_cands(tail(forms), hset, cmap, xa_avl_put(anm, true, dups))
            } else {
                xa_umac_index_prune_cands(tail(forms), hset, xa_avl_put(pnm, f, cmap), dups)
            }
        }
    }
}

/// Check whether a top-level form is a non-duplicate prunable private macro helper.
pub fn xa_umac_is_prunable_cand_p(f: Val, cmap: Val, dups: Val) -> Val {
    let nm = xa_umac_priv_def_name(f);
    ((!nm.is_none()) && ((!(xa_avl_get(nm, cmap)).is_none()) && (xa_avl_get(nm, dups)).is_none()))
}

/// Collect only symbols present in `cmap` from an AST worklist without allocating a full-program symbol list.
pub fn xa_umac_all_syms_in_loop(stk: Val, cmap: Val, out: Val) -> Val {
    if stk.is_none() {
        out
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            let s = string_downcase(e.to_string());
            if al_truthy(&(xa_sb_has_p(s, cmap))) {
                xa_umac_all_syms_in_loop(rem, cmap, cons(s, out))
            } else {
                xa_umac_all_syms_in_loop(rem, cmap, out)
            }
        } else if pairp(e) {
            xa_umac_all_syms_in_loop(cons(head(e), cons(tail(e), rem)), cmap, out)
        } else if vecp(e) {
            xa_umac_all_syms_in_loop(xa_umac_push_vec(e, 0, e.len(), rem), cmap, out)
        } else {
            xa_umac_all_syms_in_loop(rem, cmap, out)
        }
    }
}

/// Seed liveness pruning with candidate symbols referenced anywhere outside prunable private macro helpers.
pub fn xa_umac_collect_noncand_syms(forms: Val, cmap: Val, dups: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if al_truthy(&(xa_umac_is_prunable_cand_p(f, cmap, dups))) {
            xa_umac_collect_noncand_syms(tail(forms), cmap, dups, acc)
        } else {
            xa_umac_collect_noncand_syms(tail(forms), cmap, dups, xa_umac_all_syms_in_loop(vec![f], cmap, acc))
        }
    }
}

/// Compute the transitive set of private macro helpers still referenced by surviving runtime code.
pub fn xa_umac_live_priv_loop(todo: Val, cmap: Val, dups: Val, live: Val) -> Val {
    if todo.is_none() {
        live
    } else {
        let nm = head(todo);
        let rem = tail(todo);
        let hit = xa_avl_get(nm, cmap);
        if ((!hit.is_none()) && (xa_avl_get(nm, dups)).is_none() && (xa_avl_get(nm, live)).is_none()) {
            let f = tail(hit);
            xa_umac_live_priv_loop(xa_umac_all_syms_loop(vec![tail(tail(f))], rem), cmap, dups, xa_avl_put(nm, true, live))
        } else {
            xa_umac_live_priv_loop(rem, cmap, dups, live)
        }
    }
}

/// Drop unreferenced compile-time-only private macro helpers from the post-expansion form list.
pub fn xa_umac_filter_live_privs(forms: Val, cmap: Val, dups: Val, live: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (al_truthy(&(xa_umac_is_prunable_cand_p(f, cmap, dups))) &&
            (xa_avl_get(xa_umac_priv_def_name(f), live)).is_none()) {
            xa_umac_filter_live_privs(tail(forms), cmap, dups, live, acc)
        } else {
            xa_umac_filter_live_privs(tail(forms), cmap, dups, live, cons(f, acc))
        }
    }
}

/// Prune compile-time-only private macro helpers that have no surviving runtime references after all macro waves complete.
pub fn xa_umac_prune_dead_helpers(forms: Val, hset: Val) -> Val {
    if hset.is_none() {
        forms
    } else {
        let idx = xa_umac_index_prune_cands(forms, hset, None, None);
        let cmap = head(idx);
        let dups = tail(idx);
        if cmap.is_none() {
            forms
        } else {
            let seeds = xa_umac_collect_noncand_syms(forms, cmap, dups, None);
            let live = xa_umac_live_priv_loop(seeds, cmap, dups, None);
            xa_umac_filter_live_privs(forms, cmap, dups, live, None)
        }
    }
}

/// Plan one macro-expansion wave: reject any trait-method/macro collision (catching wave-generated macros), split ready
/// macros, compile dispatchers+walker bundle, and partition forms into work batches.
pub fn xa_umac_plan_pass_if(forms: Val, allow_pre: Val, ifm: Val) -> Val {
    let _tmc = (if al_truthy(&(allow_pre)) { true } else { xa_tr_chk_macro_collide(forms, ifm) });
    let col = xa_umac_collect_macros(forms, None, None);
    let all_mset = head(col);
    let macs = tail(col);
    let hm = xa_umac_index_helpers_in(forms, None, None, allow_pre);
    let sp = xa_umac_split_ready(macs, all_mset, head(hm), tail(hm), None, None, cons(None, None), None);
    let ready = nth(0, sp);
    let helpers = nth(2, sp);
    if ready.is_none() {
        cons(
            None,
            "Macro dependency cycle: no defmacro can compile without expanding another active defmacro"
        )
    } else {
        let _xchk1 = xa_umac_chk_no_xam_in(ready, allow_pre);
        let _xchk2 = xa_umac_chk_no_xam_in(helpers, allow_pre);
        let pm_info = xa_mod_find_privmeta(forms, None, None, None, None);
        let privmap = nth(1, pm_info);
        let hasauth = nth(2, pm_info);
        let authcounts = (if al_truthy(&(hasauth)) { nth(3, pm_info) } else { None });
        let pre_mset = (if al_truthy(&(allow_pre)) { xa_xao_before_sep_macs(forms, None) } else { None });
        let cr_macs = xa_umac_compile_ready(ready, 0, None, None, None, None, privmap, hasauth, authcounts, pre_mset, None);
        let mac_fns = head(cr_macs);
        let forms2 = (if al_truthy(&(hasauth)) { xa_mod_update_privmeta(forms, tail(cr_macs), None) } else { forms });
        let walker = xa_std_parse_lisp(xa_umac_walker_src());
        let bundle = xa_append_fast(helpers, xa_append_fast(mac_fns, walker));
        let rset = xa_umac_ready_set(ready, None);
        let part = xa_umac_partition(forms2, rset, 0, None, None);
        cons(true, vec![bundle, head(part), tail(part), rset, helpers])
    }
}

/// Plan one macro-expansion wave with no sibling interface metadata.
pub fn xa_umac_plan_pass_in(forms: Val, allow_pre: Val) -> Val {
    xa_umac_plan_pass_if(forms, allow_pre, None)
}

/// Plan a standard macro-expansion wave with `__xam_p*` placeholder names disallowed.
pub fn xa_umac_plan_pass(forms: Val) -> Val {
    xa_umac_plan_pass_if(forms, None, None)
}

/// Execute iterative macro-expansion waves (up to 16 passes) in sandbox batches, tracking every macro name defined
/// in the unit across all waves (`seen-unit`, scanning forms after `__xa_xao_unit_sep__` when `allow-pre`) and
/// rejecting every wave's and final post-expansion traits colliding with cumulative unit macros or unqualified imports
/// (`imp-unqual`); cross-unit prelude macro collisions are reported with exact owner paths by `alien-link`.
/// Returns `(t final-forms hset seen-unit)` or `(nil . err-msg)`.
// !caps: !jit
pub fn xa_umac_run_pass_core(forms: Val, start_id: Val, pass_num: Val, allow_pre: Val, hset: Val, left: Val, ifm: Val, seen_unit: Val, imp_unqual: Val) -> Val {
    let uforms = (if al_truthy(&(allow_pre)) { xa_xao_after_sep(forms) } else { forms });
    let seen_unit2 = xa_tr_macro_names(uforms, seen_unit);
    let _tmc = xa_tr_chk_macro_set(uforms, ifm, seen_unit2);
    let _tic = xa_tr_chk_unqual_imports(uforms, ifm, imp_unqual);
    let _tnc = xa_umac_chk_trait_names(uforms, imp_unqual);
    if xa_umac_has_defmacro_p(forms).is_none() {
        cons(true, vec![forms, hset, seen_unit2])
    } else if (pass_num >= 16) {
        cons(None, "Macro expansion meta-pass limit exceeded (max 16)")
    } else {
        let _pchk = (if (pass_num == 0) { xa_mod_chk_privs_pre(uforms) } else { true });
        let plan = xa_umac_plan_pass_if(forms, allow_pre, ifm);
        if head(plan).is_none() {
            plan
        } else {
            let pinfo = tail(plan);
            let bundle = nth(0, pinfo);
            let skel = nth(1, pinfo);
            let work = nth(2, pinfo);
            let hset2 = xa_umac_record_priv_helpers(nth(4, pinfo), hset);
            let smgs = xa_umac_mg_uniq_loop(vec![forms], None, None);
            let bres = xa_umac_exec_batches(bundle, work, start_id, 0, None, true, 512, left, nth(3, pinfo), smgs);
            if head(bres).is_none() {
                bres
            } else {
                let bo = tail(bres);
                let nforms = xa_umac_splice_skel(skel, nth(0, bo), None);
                let nid = nth(1, bo);
                xa_umac_run_pass_core(nforms, nid, (pass_num + 1), allow_pre, hset2, nth(3, bo), ifm, seen_unit2, imp_unqual)
            }
        }
    }
}

/// Execute iterative macro-expansion waves (up to 16 passes) in sandbox batches, checking trait/macro collisions
/// against both `forms` and sibling metadata `ifm` on every wave and accumulating private macro helper candidates.
// !caps: !jit
pub fn xa_umac_run_pass_if(forms: Val, start_id: Val, pass_num: Val, allow_pre: Val, hset: Val, left: Val, ifm: Val) -> Val {
    let res = xa_umac_run_pass_core(forms, start_id, pass_num, allow_pre, hset, left, ifm, None, None);
    if head(res).is_none() {
        res
    } else {
        cons(true, cons(nth(0, tail(res)), nth(1, tail(res))))
    }
}

/// Execute iterative macro-expansion waves with no sibling interface metadata.
// !caps: !jit
pub fn xa_umac_run_pass_h(forms: Val, start_id: Val, pass_num: Val, allow_pre: Val, hset: Val, left: Val) -> Val {
    xa_umac_run_pass_if(forms, start_id, pass_num, allow_pre, hset, left, None)
}

/// Exception-safe (`xa-try`) iterative wave loop tracking cumulative macros `seen-all` and top-level unqualified
/// imports `imp-unqual` across every wave and on the final post-expansion forms for daemon/JIT builds. When
/// `mpm-allowed` is non-nil (Tier-1 private-module expansion), any Wave >= 1 macro input introducing a new
/// unqualified non-gensym symbol absent from the original source fails closed so dynamic multi-wave synthesis cannot
/// bypass caller ambient-shadow checks.
// !caps: (!try !jit)
pub fn xa_umac_run_pass_try_mpm(forms: Val, start_id: Val, pass_num: Val, hset: Val, left: Val, seen_all: Val, imp_unqual: Val, mpm_allowed: Val) -> Val {
    let htry = xa_try(
        (|| {
            let seen2 = xa_tr_macro_names(forms, seen_all);
            let _tmc = xa_tr_chk_macro_set(forms, None, seen2);
            let _tic = xa_tr_chk_unqual_imports(forms, None, imp_unqual);
            let _tnc = xa_umac_chk_trait_names(forms, imp_unqual);
            let hasm = xa_umac_has_defmacro_p(forms);
            let _symc = if (al_truthy(&(hasm)) && (pass_num > 0) && (!mpm_allowed.is_none())) {
                xa_mpm_chk_wave_syms_loop(vec![forms], mpm_allowed)
            } else {
                true
            };
            cons(hasm, seen2)
        })
    );
    if (!(al_at(htry, 0) == sym("ok"))) {
        cons(None, (if stringp(al_at(htry, 1)) { al_at(htry, 1) } else { format_sexp(al_at(htry, 1)) }))
    } else if (head(al_at(htry, 1))).is_none() {
        cons(true, cons(forms, hset))
    } else if (pass_num >= 16) {
        cons(None, "Macro expansion meta-pass limit exceeded (max 16)")
    } else {
        let seen2 = tail(al_at(htry, 1));
        let ptry = xa_try(
            (|| {
                let _pchk = (if (pass_num == 0) { xa_mod_chk_privs_pre(forms) } else { true });
                xa_umac_plan_pass(forms)
            })
        );
        if (!(al_at(ptry, 0) == sym("ok"))) {
            cons(None, (if stringp(al_at(ptry, 1)) { al_at(ptry, 1) } else { format_sexp(al_at(ptry, 1)) }))
        } else {
            let plan = al_at(ptry, 1);
            if head(plan).is_none() {
                plan
            } else {
                let pinfo = tail(plan);
                let bundle = nth(0, pinfo);
                let skel = nth(1, pinfo);
                let work = nth(2, pinfo);
                let hset2 = xa_umac_record_priv_helpers(nth(4, pinfo), hset);
                let smgs = xa_umac_mg_uniq_loop(vec![forms], None, None);
                let bres = xa_umac_exec_batches(bundle, work, start_id, 0, None, true, 512, left, nth(3, pinfo), smgs);
                if head(bres).is_none() {
                    bres
                } else {
                    let bo = tail(bres);
                    let stry = xa_try(
                        (|| {
                            xa_umac_splice_skel(skel, nth(0, bo), None)
                        })
                    );
                    if (!(al_at(stry, 0) == sym("ok"))) {
                        cons(None, (if stringp(al_at(stry, 1)) { al_at(stry, 1) } else { format_sexp(al_at(stry, 1)) }))
                    } else {
                        let nforms = al_at(stry, 1);
                        let nid = nth(1, bo);
                        xa_umac_run_pass_try_mpm(nforms, nid, (pass_num + 1), hset2, nth(3, bo), seen2, imp_unqual, mpm_allowed)
                    }
                }
            }
        }
    }
}

/// Exception-safe (`xa-try`) iterative wave loop tracking cumulative macros `seen-all` and top-level unqualified
/// imports `imp-unqual` across every wave and on the final post-expansion forms for daemon/JIT builds.
// !caps: (!try !jit)
pub fn xa_umac_run_pass_try_core(forms: Val, start_id: Val, pass_num: Val, hset: Val, left: Val, seen_all: Val, imp_unqual: Val) -> Val {
    xa_umac_run_pass_try_mpm(forms, start_id, pass_num, hset, left, seen_all, imp_unqual, None)
}

/// Exception-safe (`xa-try`) variant of `xa-umac-run-pass-h` used by the compiler daemon so bad macros never crash the server.
// !caps: (!try !jit)
pub fn xa_umac_run_pass_try_h(forms: Val, start_id: Val, pass_num: Val, hset: Val, left: Val) -> Val {
    xa_umac_run_pass_try_core(forms, start_id, pass_num, hset, left, None, None)
}

/// macro-time helper copies (`<mod>/__xa_mh_<name>`, see xa-mod-rw-def-copy) only serve the macro program: drop them
/// from the expanded program so the run-time code is exactly the module's own definitions
pub fn xa_mh_copy_form_p(f: Val) -> Val {
    let fn_ = if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
        xa_def_hdr_name(nth(1, f))
    } else {
        None
    };
    if (!fn_.is_none()) {
        if al_truthy(&({
                let hn = string_downcase(head(f).to_string());
                ((hn == "def") || ((hn == "defun") || ((hn == "def-") || (hn == "defun-local"))))
            })) {
            (string_find(string_downcase(fn_.to_string()), "/__xa_mh_", 0) >= 0)
        } else {
            None
        }
    } else {
        None
    }
}

/// Filter out `<mod>/__xa_mh_*` macro-time helper copies from an expanded form list.
pub fn xa_mh_strip_loop(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_mh_copy_form_p(head(forms)))) {
        xa_mh_strip_loop(tail(forms), acc)
    } else {
        xa_mh_strip_loop(tail(forms), cons(head(forms), acc))
    }
}

/// Entry point removing module-internal macro-time helper copies after macro expansion finishes.
pub fn xa_mh_strip(forms: Val) -> Val {
    xa_mh_strip_loop(forms, None)
}

/// Privacy map of the `__xa_mod_priv_meta` record that module flattening put in macro-expanded `forms` (nil without
/// modules): enforcement strips the record before struct/data/trait expansion runs, so callers keep the map.
pub fn xa_umac_out_privmap(hasm: Val, forms: Val) -> Val {
    if al_truthy(&(hasm)) {
        nth(1, xa_mod_find_privmeta(forms, None, None, None, None))
    } else {
        None
    }
}

/// Give the helpers struct/data/trait expansion generated after a user-macro expansion stripped `__xa_mod_priv_meta`
/// (`make-*`, predicates, accessors, updaters, impl helpers, specializations of a private generic) the module privacy
/// the final enforcement of a macro-free build gives them, so `--no-macro-cache` matches a warm Tier-1 build byte for
/// byte.
pub fn xa_mod_localize_gen_privs(forms: Val, pm: Val) -> Val {
    xa_mod_localize_priv_defs(forms, pm, None)
}

/// Expand all user `defmacro` definitions safely in `--caps none` sandboxes, enforce module privacy, and prune
/// dead private helpers (optionally allowing host stash ops in trusted evaluator builds); returns
/// `(t forms . privmap)` (see `xa-umac-out-privmap`) or `(nil . err-msg)`.
// !caps: !jit
pub fn xa_expand_user_macros_safe_opts(forms0: Val, allow_stash: Val, ifm: Val) -> Val {
    if xa_umac_has_defmacro_p(forms0).is_none() {
        let _chkx = xa_umac_chk_no_xam_defs(forms0);
        cons(true, cons(forms0, None))
    } else {
        let pr = xa_umac_prep_opts(forms0, allow_stash, ifm);
        let hasm = nth(0, pr);
        let mforms = nth(1, pr);
        let start_id = nth(2, pr);
        let imp_unqual = nth(3, pr);
        let scope = nth(4, pr);
        let res = xa_umac_run_pass_core(mforms, start_id, 0, None, None, xa_umac_total_fuel(), ifm, None, imp_unqual);
        if head(res).is_none() {
            res
        } else {
            let out0 = nth(0, tail(res));
            let hset = nth(1, tail(res));
            let out1 = (if al_truthy(&(hasm)) { xa_mod_enforce_privs(xa_mh_strip(out0)) } else { out0 });
            let _chk = xa_check_no_internal_ops_opts(out1, allow_stash);
            let _msc = xa_umac_chk_scope_traits(out1, scope);
            let out = xa_umac_prune_dead_helpers(out1, hset);
            cons(true, cons(out, xa_umac_out_privmap(hasm, out0)))
        }
    }
}

/// Daemon-safe (`xa-try`) entrypoint expanding user macros and returning `(t forms . privmap)` or `(nil . err-msg)`.
// !caps: (!try !jit)
pub fn xa_expand_user_macros_try(forms0: Val) -> Val {
    let htry = xa_try(
        (|| {
            xa_umac_has_defmacro_p(forms0)
        })
    );
    if (!(al_at(htry, 0) == sym("ok"))) {
        cons(None, (if stringp(al_at(htry, 1)) { al_at(htry, 1) } else { format_sexp(al_at(htry, 1)) }))
    } else if (al_at(htry, 1)).is_none() {
        let xtry = xa_try(
            (|| {
                xa_umac_chk_no_xam_defs(forms0)
            })
        );
        if (al_at(xtry, 0) == sym("ok")) {
            cons(true, cons(forms0, None))
        } else {
            cons(None, (if stringp(al_at(xtry, 1)) { al_at(xtry, 1) } else { format_sexp(al_at(xtry, 1)) }))
        }
    } else {
        let ptry = xa_try(
            (|| {
                xa_umac_prep(forms0)
            })
        );
        if (!(al_at(ptry, 0) == sym("ok"))) {
            cons(None, (if stringp(al_at(ptry, 1)) { al_at(ptry, 1) } else { format_sexp(al_at(ptry, 1)) }))
        } else {
            let pr = al_at(ptry, 1);
            let hasm = nth(0, pr);
            let mforms = nth(1, pr);
            let start_id = nth(2, pr);
            let imp_unqual = nth(3, pr);
            let scope = nth(4, pr);
            let res = xa_umac_run_pass_try_core(mforms, start_id, 0, None, xa_umac_total_fuel(), None, imp_unqual);
            if head(res).is_none() {
                res
            } else {
                let etry = xa_try(
                    (|| {
                        let out0 = head(tail(res));
                        let hset = tail(tail(res));
                        let out1 = (if al_truthy(&(hasm)) { xa_mod_enforce_privs(xa_mh_strip(out0)) } else { out0 });
                        let _chk = xa_check_no_internal_ops(out1);
                        let _msc = xa_umac_chk_scope_traits(out1, scope);
                        cons(xa_umac_prune_dead_helpers(out1, hset), xa_umac_out_privmap(hasm, out0))
                    })
                );
                if (al_at(etry, 0) == sym("ok")) {
                    cons(true, al_at(etry, 1))
                } else {
                    cons(None, (if stringp(al_at(etry, 1)) { al_at(etry, 1) } else { format_sexp(al_at(etry, 1)) }))
                }
            }
        }
    }
}

/// Top-level user macro expander raising a compile error on expansion failure (optionally allowing host stash ops).
// !caps: !jit
pub fn xa_expand_user_macros_opts(forms0: Val, allow_stash: Val) -> Val {
    xa_expand_user_macros_if(forms0, allow_stash, None)
}

/// Expand user macros (field type names of sibling XIF metadata `ifm` recognized), raising a compile error on failure;
/// returns `(forms . privmap)` for `xa-mod-localize-gen-privs`.
// !caps: !jit
pub fn xa_expand_user_macros_pm(forms0: Val, allow_stash: Val, ifm: Val) -> Val {
    let forms1 = forms0;
    let spm = None;
    if xa_umac_has_defmacro_p(forms1).is_none() {
        let _chkx = xa_umac_chk_no_xam_defs(forms1);
        cons(forms1, spm)
    } else {
        let r = xa_expand_user_macros_safe_opts(forms1, allow_stash, ifm);
        if al_truthy(&(head(r))) {
            cons(head(tail(r)), (if tail(tail(r)).is_none() { spm } else { tail(tail(r)) }))
        } else {
            panic!("{}", concat("Macro expansion error: ", tail(r)));
        }
    }
}

/// Expand user macros after recognizing field type names supplied by sibling XIF metadata.
// !caps: !jit
pub fn xa_expand_user_macros_if(forms0: Val, allow_stash: Val, ifm: Val) -> Val {
    head(xa_expand_user_macros_pm(forms0, allow_stash, ifm))
}

/// Top-level user macro expander raising a compile error on expansion failure (fast no-op when no `defmacro` exists).
// !caps: !jit
pub fn xa_expand_user_macros(forms0: Val) -> Val {
    xa_expand_user_macros_opts(forms0, None)
}

/// Unified program frontend expansion: runs user macro expansion if `defmacro` is present, else normalizes vec literals and expands modules.
// !caps: !jit
pub fn xa_expand_program(forms0: Val) -> Val {
    xa_expand_program_if(forms0, None)
}

/// Check whether a formatted `f64` string already contains `.`, `e`, or `E` so integer-valued floats get a `.0` suffix.
pub fn xa_fmt_f64_has_dot_exp_p(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let cc = al_at(s, i);
        if ((cc == 46) || (cc == 101) || (cc == 69)) {
            true
        } else {
            xa_fmt_f64_has_dot_exp_p(s, (i + 1), n)
        }
    }
}

/// Format an `f64` value as valid readable Alien source (`1e999`, `-1e999`, or decimal with `.0`), failing closed on
/// `NaN` because Alien's reader has no `NaN` literal (emitting `(f64 "nan")` corrupts quoted data and invites capture).
pub fn xa_fmt_src_f64(x: Val) -> Val {
    if (!(x == x)) {
        panic!("{}", "Cannot serialize f64 NaN as Alien source (no NaN reader literal)");
    } else {
        let s = f64_to_str(x);
        if (s == "inf") {
            "1e999"
        } else if (s == "-inf") {
            "-1e999"
        } else if al_truthy(&(xa_fmt_f64_has_dot_exp_p(s, 0, s.len()))) {
            s
        } else {
            concat(s, ".0")
        }
    }
}

/// Recognize a proper `(__xa_vec_lit ...)` list form so the source printer renders it back as `#(...)`.
pub fn xa_fmt_src_is_veclit_p(v: Val) -> Val {
    if pairp(v).is_none() {
        None
    } else {
        let hd = head(v);
        if symbolp(hd) {
            (if (hd.to_string() == "__xa_vec_lit") { xa_std_proper_list_p(tail(v)) } else { None })
        } else {
            None
        }
    }
}

/// Recognize a proper 2-element `(unquote x)`, `(unquote-splicing x)`, or `(quasiquote x)` form for quasiquote depth tracking.
pub fn xa_fmt_src_is_qq_form_p(v: Val) -> Val {
    if (pairp(v) && symbolp(head(v)) && pairp(tail(v)) && tail(tail(v)).is_none()) {
        let hn = string_downcase(head(v).to_string());
        ((hn == "unquote") || ((hn == "unquote-splicing") || (hn == "quasiquote")))
    } else {
        None
    }
}

/// Return the element printer mode for vectors (`mode` inside `case` keys or quasiquote templates, else `4`).
pub fn xa_fmt_src_vec_mode(mode: Val) -> Val {
    if ((mode == 6) || (mode >= 10)) {
        mode
    } else {
        4
    }
}

/// Push reversed list elements onto the worklist using `(m0 m1 m2)` for indices `0`, `1`, and `>= 2`.
pub fn xa_fmt_src_push_rev_modes(relems: Val, idx: Val, m0: Val, m1: Val, m2: Val, stk: Val) -> Val {
    if relems.is_none() {
        stk
    } else {
        let itm = head(relems);
        let nxt = tail(relems);
        let em = (if (idx == 0) { m0 } else { (if (idx == 1) { m1 } else { m2 }) });
        let s1 = cons(cons(1, cons(em, itm)), stk);
        if nxt.is_none() {
            s1
        } else {
            let s2 = cons(cons(0, " "), s1);
            xa_fmt_src_push_rev_modes(nxt, (idx - 1), m0, m1, m2, s2)
        }
    }
}

/// Push reversed list elements separated by spaces onto the iterative S-expression source-printer worklist.
pub fn xa_fmt_src_push_rev_elems(relems: Val, mode: Val, stk: Val) -> Val {
    if relems.is_none() {
        stk
    } else {
        let itm = head(relems);
        let nxt = tail(relems);
        let s1 = cons(cons(1, cons(mode, itm)), stk);
        if nxt.is_none() {
            s1
        } else {
            let s2 = cons(cons(0, " "), s1);
            xa_fmt_src_push_rev_elems(nxt, mode, s2)
        }
    }
}

/// Push vector elements separated by spaces onto the iterative source-printer worklist using `vmode`.
pub fn xa_fmt_src_push_vec_elems(v: Val, i: Val, vmode: Val, stk: Val) -> Val {
    if (i < 0) {
        stk
    } else {
        let s1 = cons(cons(1, cons(vmode, al_vec_ref(v, i))), stk);
        let s2 = (if (i > 0) { cons(cons(0, " "), s1) } else { s1 });
        xa_fmt_src_push_vec_elems(v, (i - 1), vmode, s2)
    }
}

/// Push an improper dotted-pair tail (` . <tail>`) onto the iterative source-printer worklist.
pub fn xa_fmt_src_pair_tail(tail_2: Val, mode: Val, stk: Val) -> Val {
    if tail_2.is_none() {
        stk
    } else {
        let s1 = cons(cons(1, cons(mode, tail_2)), stk);
        cons(cons(0, " . "), s1)
    }
}

/// Collect a list spine in reverse order with element count and terminating tail, stopping before embedded
/// `__xa_vec_lit` forms (and before dotted `unquote`/`unquote-splicing`/`quasiquote` tails inside quasiquote).
pub fn xa_fmt_src_collect_list(cur: Val, mode: Val, acc: Val, cnt: Val) -> Val {
    if pairp(cur).is_none() {
        vec![acc, cur, cnt]
    } else if al_truthy(&(xa_fmt_src_is_veclit_p(cur))) {
        vec![acc, cur, cnt]
    } else if ((mode >= 10) && (cnt > 0) && al_truthy(&(xa_fmt_src_is_qq_form_p(cur)))) {
        vec![acc, cur, cnt]
    } else {
        xa_fmt_src_collect_list(tail(cur), mode, cons(head(cur), acc), (cnt + 1))
    }
}

/// Compute `(m0 m1 m2)` child modes for a list pair, mirroring `xa-nvl-modes` / `xa-nvl-visit-qq-pair` so
/// code-position `(quote <f64>)` unquotes only in true code mode (never inside quotes, quasiquotes, or `case` keys).
pub fn xa_fmt_src_list_modes(mode: Val, item: Val) -> Val {
    let hd = head(item);
    let tl = tail(item);
    let hn = (if symbolp(hd) { string_downcase(hd.to_string()) } else { "" });
    if (mode >= 10) {
        if (((hn == "unquote") || (hn == "unquote-splicing")) && pairp(tl) && tail(tl).is_none()) {
            let nk = (if (mode == 10) { 1 } else { (mode - 1) });
            vec![1, nk, nk]
        } else if ((hn == "quasiquote") && pairp(tl) && tail(tl).is_none()) {
            vec![1, (mode + 1), (mode + 1)]
        } else {
            vec![mode, mode, mode]
        }
    } else if (mode == 4) {
        vec![4, 4, 4]
    } else if (mode == 6) {
        vec![6, 6, 6]
    } else if (mode == 5) {
        vec![6, 1, 1]
    } else if (hn == "quote") {
        vec![1, 4, 4]
    } else if (hn == "quasiquote") {
        vec![1, 10, 10]
    } else if (hn == "case") {
        vec![1, 1, 5]
    } else {
        vec![1, 1, 1]
    }
}

/// Render a pair form as `#(...)`, `'datum` (unquoting f64 only in true code mode), or a proper/dotted list.
pub fn xa_fmt_src_pair(item: Val, mode: Val, stk: Val, out: Val, lp: Val, rp: Val) -> Val {
    if al_truthy(&(xa_fmt_src_is_veclit_p(item))) {
        let elems = tail(item);
        if elems.is_none() {
            xa_fmt_src_loop(stk, cons("#()", out), lp, rp)
        } else {
            let s1 = cons(cons(0, rp), stk);
            let s2 = xa_fmt_src_push_rev_elems(reverse(elems), xa_fmt_src_vec_mode(mode), s1);
            xa_fmt_src_loop(s2, cons(concat("#", lp), out), lp, rp)
        }
    } else if al_truthy(&(xa_std_is_quote_form(item))) {
        let qval = nth(1, item);
        if ((mode == 1) && f64p(qval)) {
            xa_fmt_src_loop(stk, cons(xa_fmt_src_f64(qval), out), lp, rp)
        } else {
            xa_fmt_src_loop(cons(cons(1, cons(4, qval)), stk), cons("'", out), lp, rp)
        }
    } else {
        let col = xa_fmt_src_collect_list(item, mode, None, 0);
        let relems = nth(0, col);
        let tail_2 = nth(1, col);
        let cnt = nth(2, col);
        let ms = xa_fmt_src_list_modes(mode, item);
        let m0 = nth(0, ms);
        let m1 = nth(1, ms);
        let m2 = nth(2, ms);
        let s1 = cons(cons(0, rp), stk);
        let s2 = xa_fmt_src_pair_tail(tail_2, m2, s1);
        let s3 = xa_fmt_src_push_rev_modes(relems, (cnt - 1), m0, m1, m2, s2);
        xa_fmt_src_loop(s3, cons(lp, out), lp, rp)
    }
}

/// Iterative stack-based S-expression printer turning expanded AST values back into valid Alien source text.
pub fn xa_fmt_src_loop(stk: Val, out: Val, lp: Val, rp: Val) -> Val {
    if stk.is_none() {
        xa_std_join_rev(out)
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let tag = head(top);
        if (tag == 0) {
            xa_fmt_src_loop(rem, cons(tail(top), out), lp, rp)
        } else {
            let payload = tail(top);
            let mode = head(payload);
            let item = tail(payload);
            if item.is_none() {
                xa_fmt_src_loop(rem, cons("nil", out), lp, rp)
            } else if symbolp(item) {
                xa_fmt_src_loop(rem, cons(xa_std_sym_repr(item.to_string()), out), lp, rp)
            } else if f64p(item) {
                xa_fmt_src_loop(rem, cons(xa_fmt_src_f64(item), out), lp, rp)
            } else if numberp(item) {
                xa_fmt_src_loop(rem, cons(item.to_string(), out), lp, rp)
            } else if stringp(item) {
                xa_fmt_src_loop(rem, cons(xa_std_escape_str(item), out), lp, rp)
            } else if vecp(item) {
                let n = item.len();
                if (n == 0) {
                    xa_fmt_src_loop(rem, cons("#()", out), lp, rp)
                } else {
                    let s1 = cons(cons(0, rp), rem);
                    let s2 = xa_fmt_src_push_vec_elems(item, (n - 1), xa_fmt_src_vec_mode(mode), s1);
                    xa_fmt_src_loop(s2, cons(concat("#", lp), out), lp, rp)
                }
            } else if pairp(item) {
                xa_fmt_src_pair(item, mode, rem, out, lp, rp)
            } else {
                xa_fmt_src_loop(rem, cons(format_sexp(item), out), lp, rp)
            }
        }
    }
}

/// Format a sequence of top-level expanded forms separated by blank lines into a source program string.
pub fn xa_fmt_src_prog_loop(forms: Val, acc: Val, lp: Val, rp: Val) -> Val {
    if forms.is_none() {
        xa_std_join_rev(cons("\n", acc))
    } else {
        let job = cons(1, cons(1, head(forms)));
        let fstr = xa_fmt_src_loop(vec![job], None, lp, rp);
        let nxt = tail(forms);
        if nxt.is_none() {
            xa_fmt_src_prog_loop(nxt, cons(fstr, acc), lp, rp)
        } else {
            xa_fmt_src_prog_loop(nxt, cons("\n\n", cons(fstr, acc)), lp, rp)
        }
    }
}

/// Record `<mod>/<sym>` entries from a module `(export ...)` clause into the unit's exported-symbol AVL set.
pub fn xa_xao_add_mod_exps(mname: Val, syms: Val, acc: Val) -> Val {
    if pairp(syms).is_none() {
        acc
    } else {
        let s = head(syms);
        if symbolp(s) {
            xa_xao_add_mod_exps(mname, tail(syms), xa_avl_put(concat(mname, concat("/", string_downcase(s.to_string()))), true, acc))
        } else {
            xa_xao_add_mod_exps(mname, tail(syms), acc)
        }
    }
}

/// Scan a `(module <name> ...)` body for `(export ...)` clauses to determine which macros are exported.
pub fn xa_xao_scan_mod_exps(mname: Val, body: Val, acc: Val) -> Val {
    if pairp(body).is_none() {
        acc
    } else {
        let f = head(body);
        if (pairp(f) && symbolp(head(f)) && (string_downcase(head(f).to_string()) == "export")) {
            xa_xao_scan_mod_exps(mname, tail(body), xa_xao_add_mod_exps(mname, tail(f), acc))
        } else {
            xa_xao_scan_mod_exps(mname, tail(body), acc)
        }
    }
}

/// Collect all exported `<mod>/<sym>` names across every `(module ...)` block in a compilation unit.
pub fn xa_xao_unit_mod_exports(forms: Val, acc: Val) -> Val {
    if pairp(forms).is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "module") &&
            pairp(tail(f)) &&
            symbolp(nth(1, f))) {
            xa_xao_unit_mod_exports(tail(forms), xa_xao_scan_mod_exps(string_downcase((nth(1, f)).to_string()), tail(tail(f)), acc))
        } else {
            xa_xao_unit_mod_exports(tail(forms), acc)
        }
    }
}

/// Build the per-unit mangling map (`name -> __xam_p<uid>_<name>`) for pure private helpers (`def-`/`defun-local`).
pub fn xa_xao_collect_priv_rmap(forms: Val, uid: Val, rmap: Val) -> Val {
    if pairp(forms).is_none() {
        rmap
    } else {
        let f = head(forms);
        let fn_ = if (pairp(f) && al_truthy(&(xa_proper_list_p(f))) && symbolp(head(f)) && (xa_list_len(f) >= 4)) {
            xa_def_hdr_name(nth(1, f))
        } else {
            None
        };
        if (!fn_.is_none()) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "def-") || (hn == "defun-local")) {
                let sig = xa_split_defun_sig(tail(tail(tail(f))));
                let nm = string_downcase(fn_.to_string());
                if al_truthy(&(nth(2, sig))) {
                    xa_xao_collect_priv_rmap(tail(forms), uid, rmap)
                } else {
                    let mangled = string_to_symbol(concat("__xam_p", concat(uid.to_string(), concat("_", nm))));
                    xa_xao_collect_priv_rmap(tail(forms), uid, xa_avl_put(nm, mangled, rmap))
                }
            } else {
                xa_xao_collect_priv_rmap(tail(forms), uid, rmap)
            }
        } else {
            xa_xao_collect_priv_rmap(tail(forms), uid, rmap)
        }
    }
}

/// CPS helper alpha-renaming elements of a proper or dotted list during cross-unit XAO macro prelude mangling.
pub fn xa_xao_arw_list(xs: Val, rmap: Val, lex: Val, kstk: Val) -> Val {
    if xs.is_none() {
        xa_xao_arw_co(None, kstk)
    } else if pairp(xs) {
        xa_xao_arw_ev(head(xs), rmap, lex, cons(vec![0, None, tail(xs), rmap, lex], kstk))
    } else {
        xa_xao_arw_ev(xs, rmap, lex, kstk)
    }
}

/// Element-by-element XAO alpha-renamer for `__xa_vec_lit` inside quasiquote templates.
pub fn xa_xao_arw_qq_vec(xs: Val, depth: Val, rmap: Val, lex: Val, kstk: Val) -> Val {
    if pairp(xs).is_none() {
        xa_xao_arw_co(xs, kstk)
    } else {
        xa_xao_arw_qq(head(xs), depth, rmap, lex, cons(vec![14, tail(xs), depth, rmap, lex], kstk))
    }
}

/// CPS helper alpha-renaming only unquoted expressions inside `quasiquote` templates for XAO macro preludes.
pub fn xa_xao_arw_qq(form: Val, depth: Val, rmap: Val, lex: Val, kstk: Val) -> Val {
    if pairp(form).is_none() {
        xa_xao_arw_co(form, kstk)
    } else {
        let hd = head(form);
        let tl = tail(form);
        if (symbolp(hd) && (string_downcase(hd.to_string()) == "__xa_vec_lit")) {
            xa_xao_arw_qq_vec(tl, depth, rmap, lex, cons(vec![4, hd], kstk))
        } else if (symbolp(hd) &&
            ((string_downcase(hd.to_string()) == "unquote") ||
                (string_downcase(hd.to_string()) == "unquote-splicing")) &&
            pairp(tl) &&
            tail(tl).is_none()) {
            if (depth == 0) {
                xa_xao_arw_ev(head(tl), rmap, lex, cons(vec![5, hd], kstk))
            } else {
                xa_xao_arw_qq(head(tl), (depth - 1), rmap, lex, cons(vec![5, hd], kstk))
            }
        } else if (symbolp(hd) &&
            (string_downcase(hd.to_string()) == "quasiquote") &&
            pairp(tl) &&
            tail(tl).is_none()) {
            xa_xao_arw_qq(head(tl), (depth + 1), rmap, lex, cons(vec![5, hd], kstk))
        } else {
            xa_xao_arw_qq(hd, depth, rmap, lex, cons(vec![3, tl, depth, rmap, lex], kstk))
        }
    }
}

/// CPS helper alpha-renaming `let`/`let*`/`par-let` binding RHSs and bodies while respecting lexical shadowing.
pub fn xa_xao_arw_let_step(hd: Val, nd: Val, td: Val, body: Val, blex: Val, is_st: Val, olex: Val, rmap: Val, kstk: Val) -> Val {
    if td.is_none() {
        xa_xao_arw_list(body, rmap, blex, cons(vec![1, vec![hd, reverse(nd)]], kstk))
    } else {
        let b0 = head(td);
        let nlex = (if al_truthy(&(is_st)) { blex } else { olex });
        if (pairp(b0) && pairp(tail(b0)) && tail(tail(b0)).is_none()) {
            xa_xao_arw_ev(nth(1, b0), rmap, nlex, cons(
                vec![2, hd, nd, tail(td), body, head(b0), xa_umac_bind_one_avl(head(b0), blex), is_st, olex, rmap],
                kstk
            ))
        } else if (pairp(b0) && tail(b0).is_none()) {
            xa_xao_arw_let_step(hd, cons(b0, nd), tail(td), body, xa_umac_bind_one_avl(head(b0), blex), is_st, olex, rmap, kstk)
        } else if symbolp(b0) {
            xa_xao_arw_let_step(hd, cons(b0, nd), tail(td), body, xa_umac_bind_one_avl(b0, blex), is_st, olex, rmap, kstk)
        } else {
            xa_xao_arw_list(body, rmap, blex, cons(vec![1, vec![hd, xa_append_fast(reverse(nd), td)]], kstk))
        }
    }
}

/// CPS helper alpha-renaming `case` clause bodies while leaving datum heads untouched.
pub fn xa_xao_arw_case(cls: Val, rmap: Val, lex: Val, kstk: Val) -> Val {
    if pairp(cls).is_none() {
        xa_xao_arw_co(cls, kstk)
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_xao_arw_list(tail(cl), rmap, lex, cons(vec![6, None, tail(cls), head(cl), rmap, lex], kstk))
        } else {
            xa_xao_arw_co(cls, kstk)
        }
    }
}

/// CPS helper alpha-renaming `match`/`recv-match` clauses while shadowing pattern-bound variables.
pub fn xa_xao_arw_match_cl(cl: Val, done: Val, rest: Val, isrecv: Val, rmap: Val, lex: Val, kstk: Val) -> Val {
    if (pairp(cl).is_none() || pairp(tail(cl)).is_none()) {
        xa_xao_arw_co(cl, cons(vec![8, done, rest, isrecv, rmap, lex], kstk))
    } else {
        let pat = head(cl);
        let crem = tail(cl);
        if (al_truthy(&(isrecv)) &&
            pairp(pat) &&
            symbolp(head(pat)) &&
            (string_downcase(head(pat).to_string()) == ":after") &&
            pairp(tail(pat))) {
            xa_xao_arw_ev(nth(1, pat), rmap, lex, cons(vec![9, done, rest, head(pat), crem, isrecv, rmap, lex], kstk))
        } else {
            let nlex = xa_umac_clause_pat_lex_avl(pat, lex);
            xa_xao_arw_list(crem, rmap, nlex, cons(vec![7, done, rest, pat, isrecv, rmap, lex], kstk))
        }
    }
}

/// CPS-style AST alpha-renamer substituting unit-mangled `__xam_p<uid>_<name>` helper names across macro/helper bodies.
pub fn xa_xao_arw_ev(expr: Val, rmap: Val, lex: Val, kstk: Val) -> Val {
    if symbolp(expr) {
        let sn = string_downcase(expr.to_string());
        if (xa_avl_get(sn, lex)).is_none() {
            let hit = xa_avl_get(sn, rmap);
            xa_xao_arw_co((if hit.is_none() { expr } else { tail(hit) }), kstk)
        } else {
            xa_xao_arw_co(expr, kstk)
        }
    } else if pairp(expr).is_none() {
        xa_xao_arw_co(expr, kstk)
    } else if symbolp(head(expr)).is_none() {
        xa_xao_arw_list(expr, rmap, lex, kstk)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        let hn = string_downcase(head(expr).to_string());
        if ((hn == "quote") || (hn == "__xa_vec_lit")) {
            xa_xao_arw_co(expr, kstk)
        } else if ((hn == "quasiquote") && pairp(args) && tail(args).is_none()) {
            xa_xao_arw_qq(head(args), 0, rmap, lex, cons(vec![5, hd], kstk))
        } else if (((hn == "let") || (hn == "par-let") || (hn == "let*")) && pairp(args)) {
            if pairp(head(args)) {
                xa_xao_arw_let_step(hd, None, head(args), tail(args), lex, (hn == "let*"), lex, rmap, kstk)
            } else {
                xa_xao_arw_list(tail(args), rmap, lex, cons(vec![1, vec![hd, head(args)]], kstk))
            }
        } else if (((hn == "bind") || (hn == "mv-let")) && pairp(args) && pairp(tail(args))) {
            let nlex = xa_umac_bind_ps_avl(head(args), lex);
            xa_xao_arw_ev(nth(1, args), rmap, lex, cons(vec![10, hd, head(args), tail(tail(args)), rmap, nlex], kstk))
        } else if ((hn == "lambda") && pairp(args)) {
            let nlex = xa_umac_bind_ps_avl(head(args), lex);
            xa_xao_arw_list(tail(args), rmap, nlex, cons(vec![1, vec![hd, head(args)]], kstk))
        } else if ((hn == "case") && pairp(args)) {
            xa_xao_arw_ev(head(args), rmap, lex, cons(vec![11, hd, tail(args), rmap, lex], kstk))
        } else if ((hn == "match") && pairp(args)) {
            xa_xao_arw_ev(head(args), rmap, lex, cons(vec![12, hd, tail(args), rmap, lex], kstk))
        } else if (hn == "recv-match") {
            if pairp(args) {
                xa_xao_arw_match_cl(head(args), None, tail(args), true, rmap, lex, cons(vec![1, vec![hd]], kstk))
            } else {
                xa_xao_arw_co(expr, kstk)
            }
        } else {
            let hit = (if (xa_avl_get(hn, lex)).is_none() { xa_avl_get(hn, rmap) } else { None });
            let nhd = (if hit.is_none() { hd } else { tail(hit) });
            xa_xao_arw_list(args, rmap, lex, cons(vec![1, vec![nhd]], kstk))
        }
    }
}

/// Continuation dispatcher for the CPS XAO macro-prelude alpha-renamer.
pub fn xa_xao_arw_co(val: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let k = head(fr);
        if (k == 0) {
            let nd = cons(val, nth(1, fr));
            let td = nth(2, fr);
            if td.is_none() {
                xa_xao_arw_co(reverse(nd), rem)
            } else if pairp(td) {
                xa_xao_arw_ev(head(td), nth(3, fr), nth(4, fr), cons(vec![0, nd, tail(td), nth(3, fr), nth(4, fr)], rem))
            } else {
                xa_xao_arw_ev(td, nth(3, fr), nth(4, fr), cons(vec![13, reverse(nd)], rem))
            }
        } else if (k == 1) {
            xa_xao_arw_co(xa_append_fast(nth(1, fr), val), rem)
        } else if (k == 2) {
            xa_xao_arw_let_step(nth(1, fr), cons(vec![nth(5, fr), val], nth(2, fr)), nth(3, fr), nth(4, fr), nth(6, fr), nth(7, fr), nth(8, fr), nth(9, fr), rem)
        } else if (k == 3) {
            xa_xao_arw_qq(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), cons(vec![4, val], rem))
        } else if (k == 4) {
            xa_xao_arw_co(cons(nth(1, fr), val), rem)
        } else if (k == 5) {
            xa_xao_arw_co(vec![nth(1, fr), val], rem)
        } else if (k == 6) {
            let nd = cons(cons(nth(3, fr), val), nth(1, fr));
            let td = nth(2, fr);
            if pairp(td).is_none() {
                xa_xao_arw_co(reverse(nd), rem)
            } else {
                let cl = head(td);
                if pairp(cl) {
                    xa_xao_arw_list(tail(cl), nth(4, fr), nth(5, fr), cons(vec![6, nd, tail(td), head(cl), nth(4, fr), nth(5, fr)], rem))
                } else {
                    xa_xao_arw_co(xa_append_fast(reverse(nd), td), rem)
                }
            }
        } else if (k == 7) {
            let nd = cons(cons(nth(3, fr), val), nth(1, fr));
            let td = nth(2, fr);
            if pairp(td).is_none() {
                xa_xao_arw_co(reverse(nd), rem)
            } else {
                xa_xao_arw_match_cl(head(td), nd, tail(td), nth(4, fr), nth(5, fr), nth(6, fr), rem)
            }
        } else if (k == 8) {
            let nd = cons(val, nth(1, fr));
            let td = nth(2, fr);
            if pairp(td).is_none() {
                xa_xao_arw_co(reverse(nd), rem)
            } else {
                xa_xao_arw_match_cl(head(td), nd, tail(td), nth(3, fr), nth(4, fr), nth(5, fr), rem)
            }
        } else if (k == 9) {
            xa_xao_arw_list(nth(4, fr), nth(6, fr), nth(7, fr), cons(
                vec![7, nth(1, fr), nth(2, fr), vec![nth(3, fr), val], nth(5, fr), nth(6, fr), nth(7, fr)],
                rem
            ))
        } else if (k == 10) {
            xa_xao_arw_list(nth(3, fr), nth(4, fr), nth(5, fr), cons(vec![1, vec![nth(1, fr), nth(2, fr), val]], rem))
        } else if (k == 11) {
            xa_xao_arw_case(nth(2, fr), nth(3, fr), nth(4, fr), cons(vec![1, vec![nth(1, fr), val]], rem))
        } else if (k == 12) {
            let cls = nth(2, fr);
            if pairp(cls) {
                xa_xao_arw_match_cl(head(cls), None, tail(cls), None, nth(3, fr), nth(4, fr), cons(vec![1, vec![nth(1, fr), val]], rem))
            } else {
                xa_xao_arw_co(vec![nth(1, fr), val], rem)
            }
        } else if (k == 14) {
            xa_xao_arw_qq_vec(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), cons(vec![4, val], rem))
        } else {
            xa_xao_arw_co(xa_xao_append_dotted(nth(1, fr), val), rem)
        }
    }
}

/// Prepend a proper list prefix onto an arbitrary (possibly dotted) tail.
pub fn xa_xao_append_dotted(xs: Val, tl: Val) -> Val {
    xa_xao_rev_dotted(reverse(xs), tl)
}

/// Tail-recursive helper reversing a prefix onto a possibly improper tail.
pub fn xa_xao_rev_dotted(rxs: Val, acc: Val) -> Val {
    if rxs.is_none() {
        acc
    } else {
        xa_xao_rev_dotted(tail(rxs), cons(head(rxs), acc))
    }
}

/// Alpha-rename a sequence of expressions under a unit's mangling map and lexical scope.
pub fn xa_xao_arw_exprs(exprs: Val, rmap: Val, lex: Val, acc: Val) -> Val {
    if exprs.is_none() {
        reverse(acc)
    } else {
        xa_xao_arw_exprs(tail(exprs), rmap, lex, cons(xa_xao_arw_ev(head(exprs), rmap, lex, None), acc))
    }
}

/// Alpha-rename refinement-predicate expressions inside a parameter list while preserving dotted tails.
pub fn xa_xao_arw_params_loop(ps: Val, rmap: Val, lex: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        if ps.is_none() {
            reverse(acc)
        } else {
            xa_xao_append_dotted(reverse(acc), ps)
        }
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) {
            let np = vec![head(p), nth(1, p), xa_xao_arw_ev(nth(2, p), rmap, lex, None)];
            xa_xao_arw_params_loop(tail(ps), rmap, lex, cons(np, acc))
        } else {
            xa_xao_arw_params_loop(tail(ps), rmap, lex, cons(p, acc))
        }
    }
}

/// Alpha-rename a return-type refinement predicate (with `result` shadowed).
pub fn xa_xao_arw_ret(rt: Val, rmap: Val, lex: Val) -> Val {
    if al_truthy(&(xa_umac_ret_ref_p(rt))) {
        vec![head(rt), xa_xao_arw_ev(nth(1, rt), rmap, xa_avl_put("result", true, lex), None)]
    } else {
        rt
    }
}

/// Rewrite a unit helper function definition to its mangled `__xam_p<uid>_<name>` symbol and alpha-rename its body.
pub fn xa_xao_arw_def_form(f: Val, rmap: Val) -> Val {
    if rmap.is_none() {
        f
    } else {
        let hdr = nth(1, f);
        let fn_ = xa_def_hdr_name(hdr);
        let nm = string_downcase(fn_.to_string());
        let hit = xa_avl_get(nm, rmap);
        let out_hd = (if hit.is_none() { head(f) } else { sym("def") });
        let out_hdr = (if hit.is_none() { hdr } else { (if pairp(hdr) { cons(tail(hit), tail(hdr)) } else { tail(hit) }) });
        let ps = nth(2, f);
        let lex = xa_umac_bind_ps_avl(ps, None);
        let nps = xa_xao_arw_params_loop(ps, rmap, lex, None);
        let sig = xa_split_defun_sig(tail(tail(tail(f))));
        let nret = (if al_truthy(&(head(sig))) { xa_xao_arw_ret(nth(1, sig), rmap, lex) } else { None });
        let nbody = xa_xao_arw_exprs(nth(4, sig), rmap, lex, None);
        let withcap = (if al_truthy(&(nth(2, sig))) { cons(nth(3, sig), nbody) } else { nbody });
        let nrest = (if al_truthy(&(head(sig))) { cons(sym("->"), cons(nret, withcap)) } else { withcap });
        cons(out_hd, cons(out_hdr, cons(nps, nrest)))
    }
}

/// Alpha-rename a `defmacro` body so references to unit helpers target their mangled prelude copies.
pub fn xa_xao_arw_mac_form(mf: Val, rmap: Val) -> Val {
    if rmap.is_none() {
        mf
    } else {
        let ps = nth(2, mf);
        let lex = xa_umac_bind_ps_avl(ps, None);
        let nbody = xa_xao_arw_exprs(tail(tail(tail(mf))), rmap, lex, None);
        cons(sym("defmacro"), cons(nth(1, mf), cons(ps, nbody)))
    }
}

/// Check whether a `defmacro` is globally visible (top-level or explicitly exported from its `module`).
pub fn xa_xao_mac_exported_p(mf: Val, mod_exps: Val) -> Val {
    let mnm = string_downcase((nth(1, mf)).to_string());
    let sl = string_find(mnm, "/", 0);
    if (sl < 0) {
        true
    } else {
        (!(xa_avl_get(mnm, mod_exps)).is_none())
    }
}

/// Build the mangling map (`name -> __xam_p<uid>_<name>`) for pure public functions across XAO units.
pub fn xa_xao_collect_pub_rmap(forms: Val, uid: Val, rmap: Val) -> Val {
    if pairp(forms).is_none() {
        rmap
    } else {
        let f = head(forms);
        let fn_ = if (pairp(f) && al_truthy(&(xa_proper_list_p(f))) && symbolp(head(f)) && (xa_list_len(f) >= 4)) {
            xa_def_hdr_name(nth(1, f))
        } else {
            None
        };
        if (!fn_.is_none()) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "def") || (hn == "defun")) {
                let sig = xa_split_defun_sig(tail(tail(tail(f))));
                let nm = string_downcase(fn_.to_string());
                if al_truthy(&(nth(2, sig))) {
                    xa_xao_collect_pub_rmap(tail(forms), uid, rmap)
                } else {
                    let mangled = string_to_symbol(concat("__xam_p", concat(uid.to_string(), concat("_", nm))));
                    xa_xao_collect_pub_rmap(tail(forms), uid, xa_avl_put(nm, mangled, rmap))
                }
            } else {
                xa_xao_collect_pub_rmap(tail(forms), uid, rmap)
            }
        } else {
            xa_xao_collect_pub_rmap(tail(forms), uid, rmap)
        }
    }
}

/// Copy entries for `ks` from one AVL map into another.
pub fn xa_xao_merge_avl_keys(ks: Val, src: Val, dst: Val) -> Val {
    if ks.is_none() {
        dst
    } else {
        let k = head(ks);
        let hit = xa_avl_get(k, src);
        xa_xao_merge_avl_keys(tail(ks), src, (if hit.is_none() { dst } else { xa_avl_put(k, tail(hit), dst) }))
    }
}

/// Overlay a unit's private mangling map on top of the shared public mangling map.
pub fn xa_xao_merge_avl(over: Val, base: Val) -> Val {
    if over.is_none() {
        base
    } else {
        xa_xao_merge_avl_keys(xa_avl_keys_stk(vec![over], None), over, base)
    }
}

/// Partition a unit's forms into module-private macros, exported macros, and non-macro forms.
pub fn xa_xao_split_unit_macs(forms: Val, mod_exps: Val, priv_macs: Val, exp_macs: Val, other_forms: Val) -> Val {
    if forms.is_none() {
        vec![reverse(priv_macs), reverse(exp_macs), reverse(other_forms)]
    } else {
        let f = head(forms);
        if (al_truthy(&(xa_umac_form_is_defmacro_p(f))) &&
            al_truthy(&(xa_proper_list_p(f))) &&
            (xa_list_len(f) >= 4) &&
            symbolp(nth(1, f))) {
            if al_truthy(&(xa_xao_mac_exported_p(f, mod_exps))) {
                xa_xao_split_unit_macs(tail(forms), mod_exps, priv_macs, cons(f, exp_macs), other_forms)
            } else {
                xa_xao_split_unit_macs(tail(forms), mod_exps, cons(f, priv_macs), exp_macs, other_forms)
            }
        } else {
            xa_xao_split_unit_macs(tail(forms), mod_exps, priv_macs, exp_macs, cons(f, other_forms))
        }
    }
}

/// Filter a form list down to `defmacro` forms whose names appear in `mset`.
pub fn xa_xao_pick_mset_macs(forms: Val, mset: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (al_truthy(&(xa_umac_form_is_defmacro_p(f))) &&
            pairp(tail(f)) &&
            symbolp(nth(1, f)) &&
            (!(xa_avl_get(string_downcase((nth(1, f)).to_string()), mset)).is_none())) {
            xa_xao_pick_mset_macs(tail(forms), mset, cons(f, acc))
        } else {
            xa_xao_pick_mset_macs(tail(forms), mset, acc)
        }
    }
}

/// Iteratively expand a fixed subset (`base-mset`) of macros in sandbox waves until none of them remain active.
// !caps: !jit
pub fn xa_xao_run_base_waves(forms: Val, base_mset: Val, start_id: Val, pass_num: Val, allow_pre: Val, left: Val) -> Val {
    let act_macs = xa_xao_pick_mset_macs(forms, base_mset, None);
    if act_macs.is_none() {
        cons(true, forms)
    } else if (pass_num >= 16) {
        cons(None, "Macro expansion meta-pass limit exceeded (max 16)")
    } else {
        let col = xa_umac_collect_macros(act_macs, None, None);
        let all_mset = head(col);
        let macs = tail(col);
        let hm = xa_umac_index_helpers_in(forms, None, None, allow_pre);
        let sp = xa_umac_split_ready(macs, all_mset, head(hm), tail(hm), None, None, cons(None, None), None);
        let ready = nth(0, sp);
        let helpers = nth(2, sp);
        if ready.is_none() {
            cons(
                None,
                "Macro dependency cycle: no defmacro can compile without expanding another active defmacro"
            )
        } else {
            let _xchk1 = xa_umac_chk_no_xam_in(ready, allow_pre);
            let _xchk2 = xa_umac_chk_no_xam_in(helpers, allow_pre);
            let pm_info = xa_mod_find_privmeta(forms, None, None, None, None);
            let privmap = nth(1, pm_info);
            let hasauth = nth(2, pm_info);
            let authcounts = (if al_truthy(&(hasauth)) { nth(3, pm_info) } else { None });
            let pre_mset = (if al_truthy(&(allow_pre)) { xa_xao_before_sep_macs(forms, None) } else { None });
            let cr_macs = xa_umac_compile_ready(ready, 0, None, None, None, None, privmap, hasauth, authcounts, pre_mset, None);
            let mac_fns = head(cr_macs);
            let forms2 = (if al_truthy(&(hasauth)) { xa_mod_update_privmeta(forms, tail(cr_macs), None) } else { forms });
            let walker = xa_std_parse_lisp(xa_umac_walker_src());
            let bundle = xa_append_fast(helpers, xa_append_fast(mac_fns, walker));
            let rset = xa_umac_ready_set(ready, None);
            let part = xa_umac_partition(forms2, rset, 0, None, None);
            let smgs = xa_umac_mg_uniq_loop(vec![forms], None, None);
            let bres = xa_umac_exec_batches(bundle, tail(part), start_id, 0, None, true, 512, left, rset, smgs);
            if head(bres).is_none() {
                bres
            } else {
                let bo = tail(bres);
                let nforms = xa_umac_splice_skel(head(part), nth(0, bo), None);
                let nid = nth(1, bo);
                xa_xao_run_base_waves(nforms, base_mset, nid, (pass_num + 1), allow_pre, nth(3, bo))
            }
        }
    }
}

/// Expand module-private macros inside their defining XAO unit before exporting the unit's macros to sibling units.
// !caps: !jit
pub fn xa_xao_expand_priv_mod_macs(um: Val, mod_exps: Val) -> Val {
    let sp = xa_xao_split_unit_macs(um, mod_exps, None, None, None);
    let pmacs = nth(0, sp);
    let emacs = nth(1, sp);
    let others = nth(2, sp);
    if pmacs.is_none() {
        um
    } else {
        let pmset = head(xa_umac_collect_macros(pmacs, None, None));
        if (al_or(xa_umac_mentions_any(emacs, pmset), || xa_umac_mentions_any(others, pmset))).is_none() {
            um
        } else {
            let start_id = (xa_umac_max_mg_loop(vec![um], 0) + 1);
            let comb = xa_append_fast(pmacs, cons(vec![sym("__xa_xao_unit_sep__")], xa_append_fast(others, emacs)));
            let res = xa_xao_run_base_waves(comb, pmset, start_id, 0, None, xa_umac_total_fuel());
            if head(res).is_none() {
                panic!("{}", concat("Macro expansion error: ", tail(res)));
            } else {
                let new_after = xa_xao_after_sep(tail(res));
                xa_append_fast(pmacs, new_after)
            }
        }
    }
}

/// Index one XAO unit's mangled `def`/`struct`/`data` helpers and raw alias metadata for cross-unit macro prelude construction.
pub fn xa_xao_index_unit_helpers(forms: Val, uid: Val, rmap: Val, hmap: Val, tmap: Val, priv_raw: Val, pub_raw: Val) -> Val {
    if forms.is_none() {
        vec![hmap, tmap, cons(priv_raw, pub_raw)]
    } else {
        let f = head(forms);
        if (pairp(f) && al_truthy(&(xa_proper_list_p(f))) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                (xa_list_len(f) >= 4) &&
                (!(xa_def_hdr_name(nth(1, f))).is_none())) {
                let sig = xa_split_defun_sig(tail(tail(tail(f))));
                if al_truthy(&(nth(2, sig))) {
                    xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, tmap, priv_raw, pub_raw)
                } else {
                    let orig_nm = string_downcase((xa_def_hdr_name(nth(1, f))).to_string());
                    let is_pub = ((hn == "def") || (hn == "defun"));
                    let is_mod_priv = (is_pub.is_none() && (string_find(orig_nm, "/", 0) >= 0));
                    let nf = xa_xao_arw_def_form(f, rmap);
                    let nfn = xa_def_hdr_name(nth(1, nf));
                    let nm = string_downcase(nfn.to_string());
                    let entry = vec![uid, orig_nm, nth(2, f), nfn];
                    let pr1 = if (al_truthy(&(is_pub)) || al_truthy(&(is_mod_priv))) {
                        priv_raw
                    } else {
                        xa_avl_put(concat(uid.to_string(), concat(":", orig_nm)), entry, priv_raw)
                    };
                    let pu1 = (if al_truthy(&(is_pub)) { xa_avl_put(orig_nm, entry, pub_raw) } else { pub_raw });
                    xa_xao_index_unit_helpers(tail(forms), uid, rmap, xa_avl_put(nm, cons(uid, nf), hmap), tmap, pr1, pu1)
                }
            } else if (((hn == "struct") || (hn == "defstruct")) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Struct error");
                let sn = nth(0, hinfo);
                let tpset = xa_str_list_to_avl(nth(2, hinfo), None);
                let fields = xa_mac_struct_fields_in_with(f, None, tpset);
                let tagf = cons(uid, f);
                let h1 = xa_avl_put(concat("make-", sn), tagf, xa_avl_put(concat(sn, "-p"), tagf, hmap));
                let h2 = xa_umac_add_struct_ops(sn, fields, tagf, h1);
                let t1 = xa_avl_put(sn, tagf, tmap);
                xa_xao_index_unit_helpers(tail(forms), uid, rmap, h2, t1, priv_raw, pub_raw)
            } else if ((hn == "data") &&
                (xa_list_len(f) >= 3) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Data error");
                let tn = nth(0, hinfo);
                let tagf = cons(uid, f);
                let h1 = xa_avl_put(concat(tn, "-p"), tagf, hmap);
                let h2 = xa_umac_add_data_ops(tail(tail(f)), tagf, h1);
                let t1 = xa_avl_put(tn, tagf, tmap);
                xa_xao_index_unit_helpers(tail(forms), uid, rmap, h2, t1, priv_raw, pub_raw)
            } else if ((hn == "type") &&
                (xa_list_len(f) == 3) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Type error");
                let tn = nth(0, hinfo);
                let tagf = cons(uid, f);
                let t1 = xa_avl_put(tn, tagf, tmap);
                xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, t1, priv_raw, pub_raw)
            } else {
                xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, tmap, priv_raw, pub_raw)
            }
        } else {
            xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, tmap, priv_raw, pub_raw)
        }
    }
}

/// Validate and collect exported `defmacro` definitions from one XAO unit with their bodies alpha-renamed.
pub fn xa_xao_collect_unit_macs(forms: Val, uid: Val, mod_exps: Val, rmap: Val, mset: Val, macs_acc: Val) -> Val {
    if forms.is_none() {
        cons(mset, macs_acc)
    } else {
        let f = head(forms);
        if al_truthy(&(xa_umac_form_is_defmacro_p(f))) {
            if (xa_proper_list_p(f).is_none() || (xa_list_len(f) < 4) || (symbolp(nth(1, f))).is_none()) {
                panic!("{}", "Malformed defmacro: expected (defmacro name (params...) body...)");
            } else {
                let mnm = string_downcase((nth(1, f)).to_string());
                let body = tail(tail(tail(f)));
                if al_truthy(&(xa_umac_reserved_p(mnm))) {
                    panic!("{}", concat("Cannot define defmacro with reserved name: ", mnm));
                } else if (!(xa_avl_get(mnm, mset)).is_none()) {
                    panic!("{}", concat("Duplicate defmacro: ", mnm));
                } else if (pairp(tail(body)) && al_truthy(&(xa_umac_cap_spec_p(head(body))))) {
                    panic!("{}", concat("defmacro must be pure; capability annotations are not allowed on ", mnm));
                } else {
                    let _pchk = xa_umac_parse_params_loop(nth(2, f), None, None, mnm);
                    if al_truthy(&(xa_xao_mac_exported_p(f, mod_exps))) {
                        let nf = xa_xao_arw_mac_form(f, rmap);
                        xa_xao_collect_unit_macs(tail(forms), uid, mod_exps, rmap, xa_avl_put(mnm, true, mset), cons(cons(uid, nf), macs_acc))
                    } else {
                        xa_xao_collect_unit_macs(tail(forms), uid, mod_exps, rmap, mset, macs_acc)
                    }
                }
            }
        } else {
            xa_xao_collect_unit_macs(tail(forms), uid, mod_exps, rmap, mset, macs_acc)
        }
    }
}

/// Collect global type headers before the macro pass flattens any unit's modules.
pub fn xa_xao_prescan_types(units: Val, acc: Val) -> Val {
    if units.is_none() {
        acc
    } else {
        xa_xao_prescan_types(tail(units), xa_mod_prescan_types(head(units), acc))
    }
}

/// Convert a list of `(__xa_mod_meta mname exps typs nullaries macs)` records into prelude-safe tuples without internal symbols.
pub fn xa_xao_mod_metas_to_entries(ms: Val, acc: Val) -> Val {
    if ms.is_none() {
        reverse(acc)
    } else {
        let m = head(ms);
        xa_xao_mod_metas_to_entries(tail(ms), cons(tail(m), acc))
    }
}

/// Merge one unit's extracted module interfaces into the manifest-wide `seed-mods` AVL map, rejecting duplicate module names.
pub fn xa_xao_merge_unit_mods(ms: Val, seen: Val, acc: Val) -> Val {
    if ms.is_none() {
        cons(seen, acc)
    } else {
        let m = head(ms);
        let mnm = string_downcase(nth(1, m));
        if (!(xa_sb_has_p(mnm, seen)).is_none()) {
            panic!("{}", concat("Module error: duplicate module ", mnm));
        } else {
            xa_xao_merge_unit_mods(tail(ms), xa_avl_put(mnm, true, seen), cons(m, acc))
        }
    }
}

/// Prescan every unit in a macro-prelude manifest to collect all `(module ...)` interfaces for cross-unit `(import ...)`.
pub fn xa_xao_prescan_mods(units: Val, seen: Val, acc: Val) -> Val {
    if units.is_none() {
        reverse(acc)
    } else {
        let u = head(units);
        if al_truthy(&(xa_mod_has_forms_p(u))) {
            let uif = xa_mod_unit_iface(u, None);
            let mr = xa_xao_merge_unit_mods(head(uif), seen, acc);
            xa_xao_prescan_mods(tail(units), head(mr), tail(mr))
        } else {
            xa_xao_prescan_mods(tail(units), seen, acc)
        }
    }
}

/// Build a `seed-mods` AVL map containing every sibling module interface except those defined locally in `forms`.
pub fn xa_xao_other_mods_for_unit(forms: Val, all_mods: Val, acc: Val) -> Val {
    if all_mods.is_none() {
        xa_mod_ifm_mods(reverse(acc), None)
    } else {
        let m = head(all_mods);
        let mnm = string_downcase(nth(1, m));
        if al_truthy(&(xa_xao_unit_defines_mod_p(forms, mnm))) {
            xa_xao_other_mods_for_unit(forms, tail(all_mods), acc)
        } else {
            xa_xao_other_mods_for_unit(forms, tail(all_mods), cons(m, acc))
        }
    }
}

/// Check whether `forms` directly declares a top-level `(module <mnm> ...)`.
pub fn xa_xao_unit_defines_mod_p(forms: Val, mnm: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "module") &&
            pairp(tail(f)) &&
            symbolp(nth(1, f)) &&
            (string_downcase((nth(1, f)).to_string()) == mnm)) {
            true
        } else {
            xa_xao_unit_defines_mod_p(tail(forms), mnm)
        }
    }
}

/// Pass 1 of XAO macro-prelude extraction: normalize, expand modules and private macros, and collect per-unit/public mangling maps.
// !caps: !jit
pub fn xa_xao_pass1_units(units: Val, uid: Val, pub_rmap: Val, uinfo_acc: Val, outer_types: Val, outer_mods: Val) -> Val {
    if units.is_none() {
        cons(pub_rmap, reverse(uinfo_acc))
    } else {
        let u0 = xa_norm_vec_lits(head(units));
        let _chk1 = xa_check_no_internal_syms_only(u0);
        let _chk2 = xa_mod_chk_nested_modimp(u0);
        let _chk3 = xa_umac_chk_no_xam_pre_only(u0);
        let hasm = xa_mod_has_forms_p(u0);
        let mod_exps = (if al_truthy(&(hasm)) { xa_xao_unit_mod_exports(u0, None) } else { None });
        let seed_mods = if (al_truthy(&(hasm)) && (!outer_mods.is_none())) {
            xa_xao_other_mods_for_unit(u0, outer_mods, None)
        } else {
            None
        };
        let um0 = if al_truthy(&(hasm)) {
            xa_mod_enforce_privs(xa_expand_modules_with_mods_opt(u0, outer_types, seed_mods, None))
        } else {
            u0
        };
        let um = (if al_truthy(&(hasm)) { xa_xao_expand_priv_mod_macs(um0, mod_exps) } else { um0 });
        let priv_rmap = xa_xao_collect_priv_rmap(um, uid, None);
        let pub_rmap1 = xa_xao_collect_pub_rmap(um, uid, pub_rmap);
        xa_xao_pass1_units(tail(units), (uid + 1), pub_rmap1, cons(vec![uid, mod_exps, um, priv_rmap], uinfo_acc), outer_types, outer_mods)
    }
}

/// Pass 2 of XAO macro-prelude extraction: index all unit helpers and collect all alpha-renamed exported macros.
pub fn xa_xao_pass2_units(uinfos: Val, pub_rmap: Val, mset: Val, macs_acc: Val, hmap: Val, tmap: Val, raw_pair: Val, rmaps_acc: Val) -> Val {
    if uinfos.is_none() {
        vec![reverse(macs_acc), hmap, tmap, raw_pair, rmaps_acc]
    } else {
        let ui = head(uinfos);
        let uid = nth(0, ui);
        let mod_exps = nth(1, ui);
        let um = nth(2, ui);
        let priv_rmap = nth(3, ui);
        let rmap = xa_xao_merge_avl(priv_rmap, pub_rmap);
        let hr = xa_xao_index_unit_helpers(um, uid, rmap, hmap, tmap, head(raw_pair), tail(raw_pair));
        let mr = xa_xao_collect_unit_macs(um, uid, mod_exps, rmap, mset, macs_acc);
        xa_xao_pass2_units(tail(uinfos), pub_rmap, head(mr), tail(mr), nth(0, hr), nth(1, hr), nth(2, hr), xa_avl_put(uid.to_string(), rmap, rmaps_acc))
    }
}

/// Index tagged `(uid . defmacro)` entries by lowercase macro name into an AVL map.
pub fn xa_xao_index_mac_map(tmacs: Val, acc: Val) -> Val {
    if tmacs.is_none() {
        acc
    } else {
        let mf = tail(head(tmacs));
        let mnm = string_downcase((nth(1, mf)).to_string());
        xa_xao_index_mac_map(tail(tmacs), xa_avl_put(mnm, mf, acc))
    }
}

/// Linear membership test checking whether `target` occurs in a list of lowercase symbol strings.
pub fn xa_xao_sym_in_list_p(target: String, xs: XaCompStrList) -> bool {
    if xs.is_none() {
        None
    } else if (head(xs) == target) {
        true
    } else {
        xa_xao_sym_in_list_p(target, tail(xs))
    }
}

/// Filter symbols down to ADT constructors registered in the unit-tagged helper map.
pub fn xa_xao_filter_tagged_data_syms(syms: Val, hmap: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        let nm = head(syms);
        let hit = xa_avl_get(nm, hmap);
        if ((!hit.is_none()) &&
            pairp(tail(hit)) &&
            pairp(tail(tail(hit))) &&
            symbolp(head(tail(tail(hit)))) &&
            (string_downcase(head(tail(tail(hit))).to_string()) == "data")) {
            xa_xao_filter_tagged_data_syms(tail(syms), hmap, cons(cons(None, nm), acc))
        } else {
            xa_xao_filter_tagged_data_syms(tail(syms), hmap, acc)
        }
    }
}

/// Gather initial helper and type-alias dependency symbols from all exported macros (pulling all symbols if a macro generates `defmacro`).
pub fn xa_xao_seed_mac_syms(tmacs: Val, hmap: Val, tmap: Val, acc: Val) -> Val {
    if tmacs.is_none() {
        acc
    } else {
        let mf = tail(head(tmacs));
        let body = tail(tail(tail(mf)));
        let mlex = xa_umac_bind_ps_avl(nth(2, mf), None);
        let bsyms = xa_umac_scan_eval_syms(xa_umac_push_lex_list(body, mlex, None), None);
        let all_s = xa_umac_all_syms_loop(vec![body], None);
        let acc0 = xa_umac_tag_val_syms(bsyms, acc);
        let acc1 = xa_xao_filter_tagged_data_syms(all_s, hmap, acc0);
        let acc1b = xa_umac_filter_type_syms(all_s, tmap, acc1);
        let acc2 = if al_truthy(&(xa_xao_sym_in_list_p("defmacro", all_s))) {
            xa_umac_tag_val_syms(all_s, acc1b)
        } else {
            acc1b
        };
        xa_xao_seed_mac_syms(tail(tmacs), hmap, tmap, acc2)
    }
}

/// Collect type, refinement, and ADT-constructor dependencies for a unit-tagged helper form.
pub fn xa_xao_tagged_extra_syms(hf: Val, hmap: Val) -> Val {
    let hhd = string_downcase(head(hf).to_string());
    if ((hhd == "struct") || (hhd == "defstruct")) {
        xa_umac_struct_field_type_syms(tail(tail(hf)), None)
    } else if (hhd == "data") {
        xa_umac_data_var_type_syms(tail(tail(hf)), None)
    } else if (hhd == "type") {
        xa_umac_tag_type_syms(xa_umac_all_syms_loop(vec![nth(2, hf)], None), None)
    } else if ((hhd == "def") || (hhd == "defun") || (hhd == "def-") || (hhd == "defun-local")) {
        let sig = xa_split_defun_sig(tail(tail(tail(hf))));
        let hlex = xa_umac_bind_ps_avl(nth(2, hf), None);
        let ts1 = xa_umac_param_type_syms(nth(2, hf), None);
        let ts2 = (if al_truthy(&(head(sig))) { xa_umac_ret_type_syms(nth(1, sig), ts1) } else { ts1 });
        let rstk0 = xa_umac_param_ref_evals(nth(2, hf), hlex, None);
        let rstk = (if al_truthy(&(head(sig))) { xa_umac_ret_ref_evals(nth(1, sig), hlex, rstk0) } else { rstk0 });
        let rsyms = xa_umac_tag_val_syms(xa_umac_scan_eval_syms(rstk, None), ts2);
        let hbody = nth(4, sig);
        xa_xao_filter_tagged_data_syms(xa_umac_all_syms_loop(vec![hbody], None), hmap, rsyms)
    } else {
        None
    }
}

/// Transitive reachability closure across all XAO units collecting every helper and type needed by exported macros.
pub fn xa_xao_reach_all(todo: Val, hmap: Val, tmap: Val, mmap: Val, vseen: Val, tseen: Val, mseen: Val, facc: Val) -> Val {
    if todo.is_none() {
        reverse(facc)
    } else {
        let it = head(todo);
        let is_treq = head(it);
        let nm = tail(it);
        let rem = tail(todo);
        if al_truthy(&(is_treq)) {
            let tvis = head(tseen);
            let temit = tail(tseen);
            if (!(xa_avl_get(nm, tvis)).is_none()) {
                xa_xao_reach_all(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc)
            } else {
                let hit = xa_avl_get(nm, tmap);
                if hit.is_none() {
                    xa_xao_reach_all(rem, hmap, tmap, mmap, vseen, cons(xa_avl_put(nm, true, tvis), temit), mseen, facc)
                } else {
                    let tagf = tail(hit);
                    let uid = head(tagf);
                    let hf = tail(tagf);
                    let hnm0 = string_downcase((if pairp(nth(1, hf)) { head(nth(1, hf)) } else { nth(1, hf) }).to_string());
                    let tkey = concat(uid.to_string(), concat(":", hnm0));
                    let already = (!(xa_avl_get(tkey, temit)).is_none());
                    let tseen1 = cons(xa_avl_put(nm, true, tvis), xa_avl_put(tkey, true, temit));
                    let facc1 = (if al_truthy(&(already)) { facc } else { cons(tagf, facc) });
                    let hsyms = (if al_truthy(&(already)) { None } else { xa_xao_tagged_extra_syms(hf, hmap) });
                    xa_xao_reach_all(xa_rev_prepend(hsyms, rem), hmap, tmap, mmap, vseen, tseen1, mseen, facc1)
                }
            }
        } else {
            let vvis = head(vseen);
            let vemit = tail(vseen);
            if (!(xa_avl_get(nm, vvis)).is_none()) {
                xa_xao_reach_all(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc)
            } else {
                let mhit = xa_avl_get(nm, mmap);
                if ((!mhit.is_none()) && (xa_avl_get(nm, mseen)).is_none()) {
                    let mf = tail(mhit);
                    let msyms = xa_umac_tag_val_syms(xa_umac_all_syms_loop(vec![tail(tail(tail(mf)))], None), None);
                    xa_xao_reach_all(xa_rev_prepend(msyms, rem), hmap, tmap, mmap, cons(xa_avl_put(nm, true, vvis), vemit), tseen, xa_avl_put(nm, true, mseen), facc)
                } else {
                    let hit = xa_avl_get(nm, hmap);
                    if hit.is_none() {
                        xa_xao_reach_all(rem, hmap, tmap, mmap, cons(xa_avl_put(nm, true, vvis), vemit), tseen, mseen, facc)
                    } else {
                        let tagf = tail(hit);
                        let uid = head(tagf);
                        let hf = tail(tagf);
                        let hhd = string_downcase(head(hf).to_string());
                        let is_type = ((hhd == "struct") || ((hhd == "defstruct") || ((hhd == "data") || (hhd == "type"))));
                        let hnm0 = string_downcase((if pairp(nth(1, hf)) { head(nth(1, hf)) } else { nth(1, hf) }).to_string());
                        let fkey = concat(uid.to_string(), concat(":", hnm0));
                        if al_truthy(&(is_type)) {
                            let tvis = head(tseen);
                            let temit = tail(tseen);
                            let already = (!(xa_avl_get(fkey, temit)).is_none());
                            let vseen1 = cons(xa_avl_put(nm, true, vvis), vemit);
                            let tseen1 = cons(tvis, xa_avl_put(fkey, true, temit));
                            let facc1 = (if al_truthy(&(already)) { facc } else { cons(tagf, facc) });
                            let hsyms = (if al_truthy(&(already)) { None } else { xa_xao_tagged_extra_syms(hf, hmap) });
                            xa_xao_reach_all(xa_rev_prepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen1, mseen, facc1)
                        } else {
                            let already = (!(xa_avl_get(fkey, vemit)).is_none());
                            let vseen1 = cons(xa_avl_put(nm, true, vvis), xa_avl_put(fkey, true, vemit));
                            let facc1 = (if al_truthy(&(already)) { facc } else { cons(tagf, facc) });
                            let is_def = ((hhd == "def") || ((hhd == "defun") || ((hhd == "def-") || (hhd == "defun-local"))));
                            let hbody = if (al_truthy(&(is_def)) && already.is_none()) {
                                nth(4, xa_split_defun_sig(tail(tail(tail(hf)))))
                            } else {
                                None
                            };
                            let hlex = if (al_truthy(&(is_def)) && already.is_none()) {
                                xa_umac_bind_ps_avl(nth(2, hf), None)
                            } else {
                                None
                            };
                            let hsyms0 = if al_truthy(&(already)) {
                                None
                            } else {
                                xa_umac_tag_val_syms(xa_umac_scan_eval_syms(xa_umac_push_lex_list(hbody, hlex, None), None), None)
                            };
                            let hsyms = if al_truthy(&(already)) {
                                None
                            } else {
                                xa_rev_prepend(xa_xao_tagged_extra_syms(hf, hmap), hsyms0)
                            };
                            xa_xao_reach_all(xa_rev_prepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen, mseen, facc1)
                        }
                    }
                }
            }
        }
    }
}

/// Identify macro-generating macros (macros whose bodies mention `defmacro`) requiring pre-harvesting across units.
pub fn xa_xao_macgen_set(tmacs: Val, acc: Val) -> Val {
    if tmacs.is_none() {
        acc
    } else {
        let mf = tail(head(tmacs));
        let mnm = string_downcase((nth(1, mf)).to_string());
        let all_s = xa_umac_all_syms_loop(vec![tail(tail(tail(mf)))], None);
        if al_truthy(&(xa_xao_sym_in_list_p("defmacro", all_s))) {
            xa_xao_macgen_set(tail(tmacs), xa_avl_put(mnm, true, acc))
        } else {
            xa_xao_macgen_set(tail(tmacs), acc)
        }
    }
}

/// Find top-level calls to macro-generating macros in a unit so their generated `defmacro`s can be harvested.
pub fn xa_xao_pick_top_calls(forms: Val, mgset: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (!(xa_avl_get(string_downcase(head(f).to_string()), mgset)).is_none())) {
            xa_xao_pick_top_calls(tail(forms), mgset, cons(f, acc))
        } else {
            xa_xao_pick_top_calls(tail(forms), mgset, acc)
        }
    }
}

/// Strip leading unit-id tags from `(uid . form)` pairs.
pub fn xa_xao_strip_tags(tforms: Val, acc: Val) -> Val {
    if tforms.is_none() {
        reverse(acc)
    } else {
        xa_xao_strip_tags(tail(tforms), cons(tail(head(tforms)), acc))
    }
}

/// Validate and collect exported `defmacro` forms produced by expanding macro-generating calls in a unit.
pub fn xa_xao_pick_gen_macs(forms: Val, uid: Val, mod_exps: Val, rmap: Val, mset: Val, acc: Val) -> Val {
    if forms.is_none() {
        cons(mset, acc)
    } else {
        let f = head(forms);
        if al_truthy(&(xa_umac_form_is_defmacro_p(f))) {
            if (xa_proper_list_p(f).is_none() || (xa_list_len(f) < 4) || (symbolp(nth(1, f))).is_none()) {
                panic!("{}", "Malformed defmacro: expected (defmacro name (params...) body...)");
            } else {
                let mnm = string_downcase((nth(1, f)).to_string());
                let body = tail(tail(tail(f)));
                if al_truthy(&(xa_umac_reserved_p(mnm))) {
                    panic!("{}", concat("Cannot define defmacro with reserved name: ", mnm));
                } else if (!(xa_avl_get(mnm, mset)).is_none()) {
                    panic!("{}", concat("Duplicate defmacro: ", mnm));
                } else if (pairp(tail(body)) && al_truthy(&(xa_umac_cap_spec_p(head(body))))) {
                    panic!("{}", concat("defmacro must be pure; capability annotations are not allowed on ", mnm));
                } else {
                    let _pchk = xa_umac_parse_params_loop(nth(2, f), None, None, mnm);
                    if al_truthy(&(xa_xao_mac_exported_p(f, mod_exps))) {
                        let nf = xa_xao_arw_mac_form(f, rmap);
                        xa_xao_pick_gen_macs(tail(forms), uid, mod_exps, rmap, xa_avl_put(mnm, true, mset), cons(cons(uid, nf), acc))
                    } else {
                        xa_xao_pick_gen_macs(tail(forms), uid, mod_exps, rmap, mset, acc)
                    }
                }
            }
        } else {
            xa_xao_pick_gen_macs(tail(forms), uid, mod_exps, rmap, mset, acc)
        }
    }
}

/// Expand top-level macro-generating calls across all XAO units to harvest dynamically generated cross-unit `defmacro`s.
// !caps: !jit
pub fn xa_xao_harvest_macgen_units(uinfos: Val, mgset: Val, base_forms: Val, base_mset: Val, rmaps: Val, mset: Val, acc: Val) -> Val {
    if uinfos.is_none() {
        acc
    } else {
        let ui = head(uinfos);
        let uid = nth(0, ui);
        let mod_exps = nth(1, ui);
        let uforms = nth(2, ui);
        let calls = xa_xao_pick_top_calls(uforms, mgset, None);
        if calls.is_none() {
            xa_xao_harvest_macgen_units(tail(uinfos), mgset, base_forms, base_mset, rmaps, mset, acc)
        } else {
            let start_id = (xa_umac_max_mg_loop(vec![base_forms, calls], 0) + 1);
            let combined = xa_append_fast(base_forms, cons(vec![sym("__xa_xao_unit_sep__")], calls));
            let res = xa_xao_run_base_waves(combined, base_mset, start_id, 0, true, xa_umac_total_fuel());
            if head(res).is_none() {
                panic!("{}", concat("Macro expansion error: ", tail(res)));
            } else {
                let out = xa_xao_after_sep(tail(res));
                let rhit = xa_avl_get(uid.to_string(), rmaps);
                let urmap = (if rhit.is_none() { None } else { tail(rhit) });
                let pk = xa_xao_pick_gen_macs(out, uid, mod_exps, urmap, mset, acc);
                xa_xao_harvest_macgen_units(tail(uinfos), mgset, base_forms, base_mset, rmaps, head(pk), tail(pk))
            }
        }
    }
}

/// Strip type/refinement wrappers from a parameter list to build forwarding alias definitions.
pub fn xa_xao_param_names_only(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        xa_xao_param_names_only(tail(ps), cons((if pairp(p) { head(p) } else { p }), acc))
    }
}

/// Argument list a forwarding alias passes on: the bound parameter names only. The `&rest` marker names no
/// value, so it is dropped here while the alias keeps it in its own parameter list, and the rest parameter
/// (`&rest (xs (list T))` -> `xs`) forwards as the one positional slot that holds its list.
pub fn xa_xao_param_args_only(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_xif_rest_marker_p(head(ps)))) {
        xa_xao_param_args_only(tail(ps), acc)
    } else {
        let p = head(ps);
        xa_xao_param_args_only(tail(ps), cons((if pairp(p) { head(p) } else { p }), acc))
    }
}

/// Body a forwarding alias calls its target with. A variadic alias forwards through `apply` so the rest
/// list it received is spread back into the target's rest slot; a plain call would hand that list on as
/// one more extra argument and the variadic lowering would pack it a second time.
pub fn xa_xao_alias_call(msym: Val, ps: Val, pargs: Val) -> Val {
    if (xa_rest_marker_idx(ps, 0) < 0) {
        cons(msym, pargs)
    } else {
        cons(sym("apply"), cons(msym, pargs))
    }
}

/// Generate `xao-pre-alias` forwarding stubs for public helpers referenced by macro-generating macros.
pub fn xa_xao_collect_mg_pub_syms(syms: Val, pub_raw: Val, seen: Val, extra_todo: Val, aliases: Val) -> Val {
    if syms.is_none() {
        vec![seen, extra_todo, aliases]
    } else {
        let nm = head(syms);
        if (!(xa_avl_get(nm, seen)).is_none()) {
            xa_xao_collect_mg_pub_syms(tail(syms), pub_raw, seen, extra_todo, aliases)
        } else {
            let hit = xa_avl_get(nm, pub_raw);
            if hit.is_none() {
                xa_xao_collect_mg_pub_syms(tail(syms), pub_raw, seen, extra_todo, aliases)
            } else {
                let info = tail(hit);
                let huid = nth(0, info);
                let onm = nth(1, info);
                let ps = xa_xao_param_names_only(nth(2, info), None);
                let pargs = xa_xao_param_args_only(nth(2, info), None);
                let msym = nth(3, info);
                let fdef = vec![sym("def"), string_to_symbol(onm), ps, xa_xao_alias_call(msym, ps, pargs)];
                let aitem = vec![sym("xao-pre-alias"), huid, onm, fdef];
                xa_xao_collect_mg_pub_syms(tail(syms), pub_raw, xa_avl_put(nm, true, seen), cons(cons(None, string_downcase(msym.to_string())), extra_todo), cons(aitem, aliases))
            }
        }
    }
}

/// Collect public helper forwarding aliases across all macro-generating macros.
pub fn xa_xao_collect_mg_pub(tmacs: Val, mgset: Val, pub_raw: Val, seen: Val, extra_todo: Val, aliases: Val) -> Val {
    if tmacs.is_none() {
        vec![seen, extra_todo, aliases]
    } else {
        let tm = head(tmacs);
        let mf = tail(tm);
        let mnm = string_downcase((nth(1, mf)).to_string());
        if (xa_avl_get(mnm, mgset)).is_none() {
            xa_xao_collect_mg_pub(tail(tmacs), mgset, pub_raw, seen, extra_todo, aliases)
        } else {
            let all_s = xa_umac_all_syms_loop(vec![tail(tail(tail(mf)))], None);
            let r = xa_xao_collect_mg_pub_syms(all_s, pub_raw, seen, extra_todo, aliases);
            xa_xao_collect_mg_pub(tail(tmacs), mgset, pub_raw, nth(0, r), nth(1, r), nth(2, r))
        }
    }
}

/// Generate `xao-pre-alias` forwarding stubs for unambiguous unit-private helpers referenced by macro-generating macros.
pub fn xa_xao_collect_mg_priv_syms(syms: Val, muid: Val, priv_raw: Val, pub_raw: Val, seen: Val, priv_owners: Val, extra_todo: Val, aliases: Val) -> Val {
    if syms.is_none() {
        vec![seen, priv_owners, extra_todo, aliases]
    } else {
        let nm = head(syms);
        let phit = xa_avl_get(concat(muid.to_string(), concat(":", nm)), priv_raw);
        if (phit.is_none() || (!(xa_avl_get(nm, pub_raw)).is_none())) {
            xa_xao_collect_mg_priv_syms(tail(syms), muid, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases)
        } else {
            let info = tail(phit);
            let huid = nth(0, info);
            let ohit = xa_avl_get(nm, priv_owners);
            if ((!ohit.is_none()) && (!(tail(ohit) == huid))) {
                panic!("{}", concat("Ambiguous cross-unit private macro-generator helper: ", nm));
            } else if (!(xa_avl_get(nm, seen)).is_none()) {
                xa_xao_collect_mg_priv_syms(tail(syms), muid, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases)
            } else {
                let onm = nth(1, info);
                let ps = xa_xao_param_names_only(nth(2, info), None);
                let pargs = xa_xao_param_args_only(nth(2, info), None);
                let msym = nth(3, info);
                let fdef = vec![sym("def"), string_to_symbol(onm), ps, xa_xao_alias_call(msym, ps, pargs)];
                let aitem = vec![sym("xao-pre-alias"), huid, onm, fdef];
                xa_xao_collect_mg_priv_syms(tail(syms), muid, priv_raw, pub_raw, xa_avl_put(nm, true, seen), xa_avl_put(nm, huid, priv_owners), cons(cons(None, string_downcase(msym.to_string())), extra_todo), cons(aitem, aliases))
            }
        }
    }
}

/// Collect private helper forwarding aliases across all macro-generating macros.
pub fn xa_xao_collect_mg_priv(tmacs: Val, mgset: Val, priv_raw: Val, pub_raw: Val, seen: Val, priv_owners: Val, extra_todo: Val, aliases: Val) -> Val {
    if tmacs.is_none() {
        cons(extra_todo, reverse(aliases))
    } else {
        let tm = head(tmacs);
        let muid = head(tm);
        let mf = tail(tm);
        let mnm = string_downcase((nth(1, mf)).to_string());
        if (xa_avl_get(mnm, mgset)).is_none() {
            xa_xao_collect_mg_priv(tail(tmacs), mgset, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases)
        } else {
            let all_s = xa_umac_all_syms_loop(vec![tail(tail(tail(mf)))], None);
            let r = xa_xao_collect_mg_priv_syms(all_s, muid, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases);
            xa_xao_collect_mg_priv(tail(tmacs), mgset, priv_raw, pub_raw, nth(0, r), nth(1, r), nth(2, r), nth(3, r))
        }
    }
}

/// Collect both public and private forwarding aliases needed by macro-generating macros.
pub fn xa_xao_collect_mg_aliases(tmacs: Val, mgset: Val, priv_raw: Val, pub_raw: Val) -> Val {
    let pr = xa_xao_collect_mg_pub(tmacs, mgset, pub_raw, None, None, None);
    xa_xao_collect_mg_priv(tmacs, mgset, priv_raw, pub_raw, nth(0, pr), None, nth(1, pr), nth(2, pr))
}

/// Wrap unit-tagged prelude forms as `(xao-pre-item uid form)` records for per-unit filtering.
pub fn xa_xao_wrap_pre_items(tforms: Val, acc: Val) -> Val {
    if tforms.is_none() {
        reverse(acc)
    } else {
        let it = head(tforms);
        xa_xao_wrap_pre_items(tail(tforms), cons(vec![sym("xao-pre-item"), head(it), tail(it)], acc))
    }
}

/// Build an AVL set of lowercase macro names from unit-tagged macro records.
pub fn xa_xao_mac_names_set(tmacs: Val, acc: Val) -> Val {
    if tmacs.is_none() {
        acc
    } else {
        let mnm = string_downcase((nth(1, tail(head(tmacs)))).to_string());
        xa_xao_mac_names_set(tail(tmacs), xa_avl_put(mnm, true, acc))
    }
}

/// Recover the original unmangled function name from a `__xam_p<uid>_<name>` prelude helper symbol.
pub fn xa_xao_mangled_orig_name(s: Val) -> Val {
    let low = string_downcase(s);
    let n = low.len();
    if al_truthy(&(xa_umac_xam_pre_p(low))) {
        let us = string_find(low, "_", 7);
        if ((us > 7) && ((us + 1) < n)) {
            (&low[(us + 1)..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            None
        }
    } else {
        None
    }
}

/// Build `xao-pre-alias` stubs so unmangled public helper names remain callable in macro-expanded code across units.
pub fn xa_xao_collect_pub_aliases(helpers: Val, pub_raw: Val, seen: Val, acc: Val) -> Val {
    if helpers.is_none() {
        cons(seen, reverse(acc))
    } else {
        let it = head(helpers);
        let hf = tail(it);
        if al_truthy(&(xa_xao_is_mangled_helper_p(hf))) {
            let onm = xa_xao_mangled_orig_name((xa_def_hdr_name(nth(1, hf))).to_string());
            if (onm.is_none() || (!(xa_avl_get(onm, seen)).is_none())) {
                xa_xao_collect_pub_aliases(tail(helpers), pub_raw, seen, acc)
            } else {
                let hit = xa_avl_get(onm, pub_raw);
                if (hit.is_none() || (!(nth(0, tail(hit)) == head(it)))) {
                    xa_xao_collect_pub_aliases(tail(helpers), pub_raw, seen, acc)
                } else {
                    let info = tail(hit);
                    let huid = nth(0, info);
                    let ps = xa_xao_param_names_only(nth(2, info), None);
                    let pargs = xa_xao_param_args_only(nth(2, info), None);
                    let msym = nth(3, info);
                    let fdef = vec![sym("def"), string_to_symbol(onm), ps, xa_xao_alias_call(msym, ps, pargs)];
                    let aitem = vec![sym("xao-pre-alias"), huid, onm, fdef];
                    xa_xao_collect_pub_aliases(tail(helpers), pub_raw, xa_avl_put(onm, true, seen), cons(aitem, acc))
                }
            }
        } else {
            xa_xao_collect_pub_aliases(tail(helpers), pub_raw, seen, acc)
        }
    }
}

/// Encode the outer namespace as plain reader data: module flattening needs names/arities, not an AVL object.
pub fn xa_xao_pre_type_entries(keys: Val, types: Val, acc: Val) -> Val {
    if keys.is_none() {
        reverse(acc)
    } else {
        let key = head(keys);
        xa_xao_pre_type_entries(tail(keys), types, cons(vec![key, tail(xa_avl_get(key, types))], acc))
    }
}

/// Include the outer type and module headers in the prelude so consumers use the same struct field syntax and cross-unit imports as prelude extraction.
// !caps: !jit
pub fn xa_xao_macro_prelude(units: Val) -> Val {
    let outer_types = xa_xao_prescan_types(units, None);
    let outer_mods = xa_xao_prescan_mods(units, None, None);
    let items0 = xa_xao_macro_prelude_with_types(units, outer_types, outer_mods);
    let items1 = if (al_truthy(&(items0)) && al_truthy(&(outer_mods))) {
        cons(vec![sym("xao-pre-mods"), xa_xao_mod_metas_to_entries(outer_mods, None)], items0)
    } else {
        items0
    };
    if (al_truthy(&(items1)) && al_truthy(&(outer_types))) {
        cons(
            vec![
                sym("xao-pre-types"),
                xa_xao_pre_type_entries(xa_avl_keys_stk(vec![outer_types], None), outer_types, None)
            ],
            items1
        )
    } else {
        items1
    }
}

/// Build the shared cross-unit macro prelude (`xao-pre-item`/`xao-pre-alias` records) for incremental multi-file XAO builds.
// !caps: !jit
pub fn xa_xao_macro_prelude_with_types(units: Val, outer_types: Val, outer_mods: Val) -> Val {
    let p1 = xa_xao_pass1_units(units, 0, None, None, outer_types, outer_mods);
    let pub_rmap = head(p1);
    let uinfos = tail(p1);
    let p2 = xa_xao_pass2_units(uinfos, pub_rmap, None, None, None, None, cons(None, None), None);
    let tmacs0 = nth(0, p2);
    let hmap = nth(1, p2);
    let tmap = nth(2, p2);
    let raw_pair = nth(3, p2);
    let priv_raw = head(raw_pair);
    let pub_raw = tail(raw_pair);
    let rmaps = nth(4, p2);
    if tmacs0.is_none() {
        None
    } else {
        let mmap0 = xa_xao_index_mac_map(tmacs0, None);
        let todo0 = xa_xao_seed_mac_syms(tmacs0, hmap, tmap, None);
        let helpers0 = xa_xao_reach_all(todo0, hmap, tmap, mmap0, cons(None, None), cons(None, None), None, None);
        let mgset = xa_xao_macgen_set(tmacs0, None);
        if mgset.is_none() {
            let pal = xa_xao_collect_pub_aliases(helpers0, pub_raw, None, None);
            let items = xa_xao_wrap_pre_items(xa_append_fast(helpers0, tmacs0), None);
            xa_append_fast(items, tail(pal))
        } else {
            let alr = xa_xao_collect_mg_aliases(tmacs0, mgset, priv_raw, pub_raw);
            let al_todo = head(alr);
            let mg_aliases = tail(alr);
            let base_forms = xa_append_fast(xa_xao_strip_tags(helpers0, None), xa_xao_strip_tags(tmacs0, None));
            let mset0 = xa_xao_mac_names_set(tmacs0, None);
            let extra_tmacs = xa_xao_harvest_macgen_units(uinfos, mgset, base_forms, mset0, rmaps, mset0, None);
            let tmacs1 = (if extra_tmacs.is_none() { tmacs0 } else { xa_append_fast(tmacs0, reverse(extra_tmacs)) });
            let mmap1 = xa_xao_index_mac_map(tmacs1, None);
            let todo1 = xa_rev_prepend(al_todo, xa_xao_seed_mac_syms(tmacs1, hmap, tmap, None));
            let helpers1 = xa_xao_reach_all(todo1, hmap, tmap, mmap1, cons(None, None), cons(None, None), None, None);
            let mg_seen = xa_xao_alias_names_set(mg_aliases, None);
            let pal = xa_xao_collect_pub_aliases(helpers1, pub_raw, mg_seen, None);
            let items = xa_xao_wrap_pre_items(xa_append_fast(helpers1, tmacs1), None);
            xa_append_fast(items, xa_append_fast(mg_aliases, tail(pal)))
        }
    }
}

/// Validate that every entry in `srcs` is a string and count the list length before parallel parsing.
pub fn xa_xao_check_unit_srcs(srcs: Val, n: Val) -> Val {
    if srcs.is_none() {
        n
    } else if pairp(srcs).is_none() {
        panic!("{}", "Malformed XAO unit source entry");
    } else if stringp(head(srcs)).is_none() {
        panic!("{}", "Malformed XAO unit source entry");
    } else {
        xa_xao_check_unit_srcs(tail(srcs), al_wrap((n + 1)))
    }
}

/// Worker parsing one XAO unit source string, returning sentinel `'__xa_deep_unit` when AST nesting exceeds safe IPC depth 200.
pub fn xa_xao_parse_unit_worker(s: Val) -> Val {
    let parsed = xa_std_parse_lisp(s);
    if al_truthy(&(xa_ast_exceeds_depth_p(parsed, 200))) {
        sym("__xa_deep_unit")
    } else {
        parsed
    }
}

/// Reconstruct parsed unit list from worker results, sequentially re-parsing any unit flagged `'__xa_deep_unit` on the main thread.
pub fn xa_xao_vec_to_list_rev(v: Val, srcv: Val, i: Val, acc: Val) -> Val {
    if (i < 0) {
        acc
    } else {
        let it = al_at(v, i);
        let val = (if al_eq(it, sym("__xa_deep_unit")) { xa_std_parse_lisp(al_at(srcv, i)) } else { it });
        xa_xao_vec_to_list_rev(v, srcv, al_wrap((i - 1)), cons(val, acc))
    }
}

/// Parse a list of unit source strings into S-expression lists for `xa-xao-macro-prelude-srcs`, using `pmap-vec` for >=4 units.
pub fn xa_xao_parse_unit_srcs(srcs: Val, acc: Val) -> Val {
    if (acc.is_none() && pairp(srcs)) {
        let n = xa_xao_check_unit_srcs(srcs, 0);
        if (n >= 4) {
            let srcv = xa_air_list_to_vec(srcs);
            let pv = pmap_vec(xa_xao_parse_unit_worker, srcv);
            xa_xao_vec_to_list_rev(pv, srcv, al_wrap((pv.len() - 1)), None)
        } else {
            xa_xao_parse_unit_srcs_seq(srcs, None)
        }
    } else {
        xa_xao_parse_unit_srcs_seq(srcs, acc)
    }
}

/// Sequential fallback parsing unit source strings into S-expression lists.
pub fn xa_xao_parse_unit_srcs_seq(srcs: Val, acc: Val) -> Val {
    if srcs.is_none() {
        reverse(acc)
    } else if pairp(srcs).is_none() {
        panic!("{}", "Malformed XAO unit source entry");
    } else {
        let s = head(srcs);
        if stringp(s).is_none() {
            panic!("{}", "Malformed XAO unit source entry");
        } else {
            xa_xao_parse_unit_srcs_seq(tail(srcs), cons(xa_std_parse_lisp(s), acc))
        }
    }
}

/// Convenience entrypoint building the cross-unit XAO macro prelude directly from raw source strings.
// !caps: !jit
pub fn xa_xao_macro_prelude_srcs(unit_srcs: Val) -> Val {
    xa_xao_macro_prelude(xa_xao_parse_unit_srcs(unit_srcs, None))
}

/// Build an AVL set of original function names covered by a list of `xao-pre-alias` items.
pub fn xa_xao_alias_names_set(aliases: Val, acc: Val) -> Val {
    if aliases.is_none() {
        acc
    } else {
        xa_xao_alias_names_set(tail(aliases), xa_avl_put(nth(2, head(aliases)), true, acc))
    }
}

/// Slice a combined prelude+unit form list to return only the expanded forms following `__xa_xao_unit_sep__`.
pub fn xa_xao_after_sep(forms: Val) -> Val {
    if forms.is_none() {
        panic!("{}", "Internal error: XAO macro unit separator missing");
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "__xa_xao_unit_sep__")) {
            tail(forms)
        } else {
            xa_xao_after_sep(tail(forms))
        }
    }
}

/// Collect all function, struct-op, and data-op names locally defined in a unit to avoid colliding with prelude aliases.
pub fn xa_xao_unit_fn_names(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) && al_truthy(&(xa_proper_list_p(f))) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                (!(xa_def_hdr_name(nth(1, f))).is_none())) {
                xa_xao_unit_fn_names(tail(forms), xa_avl_put(string_downcase((xa_def_hdr_name(nth(1, f))).to_string()), true, acc))
            } else if (((hn == "struct") || (hn == "defstruct")) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Struct error");
                let sn = nth(0, hinfo);
                let tpset = xa_str_list_to_avl(nth(2, hinfo), None);
                let fields = xa_mac_struct_fields_in_with(f, None, tpset);
                let __th_1 = xa_avl_put(concat("make-", sn), true, xa_avl_put(concat(sn, "-p"), true, acc));
                let __th_2 = xa_umac_add_struct_ops(sn, fields, true, __th_1);
                xa_xao_unit_fn_names(tail(forms), __th_2)
            } else if ((hn == "data") &&
                (xa_list_len(f) >= 3) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Data error");
                let tn = nth(0, hinfo);
                let __th_1 = acc;
                let __th_2 = xa_avl_put(concat(tn, "-p"), true, __th_1);
                let __th_3 = xa_umac_add_data_ops(tail(tail(f)), true, __th_2);
                xa_xao_unit_fn_names(tail(forms), __th_3)
            } else {
                xa_xao_unit_fn_names(tail(forms), acc)
            }
        } else {
            xa_xao_unit_fn_names(tail(forms), acc)
        }
    }
}

/// Check whether a form is a mangled `(def __xam_p<uid>_<name> ...)` prelude helper definition.
pub fn xa_xao_is_mangled_helper_p(f: Val) -> Val {
    let fn_ = if (pairp(f) &&
            symbolp(head(f)) &&
            pairp(tail(f)) &&
            (string_downcase(head(f).to_string()) == "def")) {
        xa_def_hdr_name(nth(1, f))
    } else {
        None
    };
    (if (!fn_.is_none()) { xa_umac_xam_pre_p(fn_.to_string()) } else { None })
}

/// Filter cross-unit prelude items for a specific unit, dropping its own non-mangled items and any shadowed aliases.
pub fn xa_xao_extract_other_prelude(pitems: Val, uid_str: Val, ufn_names: Val, acc: Val) -> Val {
    if pitems.is_none() {
        reverse(acc)
    } else {
        let it = head(pitems);
        if (pairp(it) && al_truthy(&(xa_proper_list_p(it))) && symbolp(head(it))) {
            let tag = string_downcase(head(it).to_string());
            if ((tag == "xao-pre-item") && (xa_list_len(it) == 3)) {
                let form = nth(2, it);
                if (((nth(1, it)).to_string() == uid_str) && xa_xao_is_mangled_helper_p(form).is_none()) {
                    xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, acc)
                } else {
                    xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, cons(form, acc))
                }
            } else if ((tag == "xao-pre-alias") && (xa_list_len(it) == 4)) {
                if (((nth(1, it)).to_string() == uid_str) ||
                    (!(xa_avl_get(string_downcase((nth(2, it)).to_string()), ufn_names)).is_none())) {
                    xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, acc)
                } else {
                    xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, cons(nth(3, it), acc))
                }
            } else {
                panic!("{}", "Malformed XAO macro prelude item");
            }
        } else {
            panic!("{}", "Malformed XAO macro prelude item");
        }
    }
}

/// Decode only well-formed (name arity) headers before the macro pass uses them for field disambiguation.
pub fn xa_xao_read_pre_types(entries: Val, acc: Val) -> Val {
    if entries.is_none() {
        acc
    } else if (!pairp(entries)) {
        panic!("{}", "Malformed XAO macro prelude type headers");
    } else {
        let e = head(entries);
        if (pairp(e) &&
            stringp(head(e)) &&
            pairp(tail(e)) &&
            tail(tail(e)).is_none() &&
            numberp(nth(1, e)) &&
            al_truthy(&(xa_fixnum_fits(nth(1, e)))) &&
            (nth(1, e) >= 0)) {
            xa_xao_read_pre_types(tail(entries), xa_avl_put(string_downcase(head(e)), nth(1, e), acc))
        } else {
            panic!("{}", "Malformed XAO macro prelude type header");
        }
    }
}

/// Decode validated `(mname exps typs nullaries macs)` entries from `xao-pre-mods` back into `__xa_mod_meta` records.
pub fn xa_xao_read_pre_mods(entries: Val, acc: Val) -> Val {
    if entries.is_none() {
        reverse(acc)
    } else if (!pairp(entries)) {
        panic!("{}", "Malformed XAO macro prelude module headers");
    } else {
        let m = cons(sym("__xa_mod_meta"), head(entries));
        if al_truthy(&(xa_mod_valid_meta_p(m))) {
            xa_xao_read_pre_mods(tail(entries), cons(m, acc))
        } else {
            panic!("{}", "Malformed XAO macro prelude module header");
        }
    }
}

/// Expand all macros in one XAO compilation unit against the shared cross-unit macro prelude, checking per-wave and
/// post-wave trait collisions against all active macros and unqualified imports; returns `(forms mac-names imp-names)`.
// !caps: !jit
pub fn xa_xao_expand_unit_core(unit_forms: Val, prelude_items: Val, unit_idx_str: Val) -> Val {
    let uforms = xa_norm_vec_lits(unit_forms);
    let prelude = xa_norm_vec_lits(prelude_items);
    let _chk1 = xa_check_no_internal_syms_only(uforms);
    let _chk2 = xa_check_no_internal_syms_only(prelude);
    let has_types = (pairp(prelude) && (pairp(head(prelude)) && (head(head(prelude)) == sym("xao-pre-types"))));
    let _thdr = if (al_truthy(&(has_types)) &&
            (!(pairp(tail(head(prelude))) && tail(tail(head(prelude))).is_none()))) {
        panic!("{}", "Malformed XAO macro prelude type headers")
    } else {
        true
    };
    let outer_types = if al_truthy(&(has_types)) {
        xa_xao_read_pre_types(nth(1, head(prelude)), None)
    } else {
        None
    };
    let pitems0 = (if al_truthy(&(has_types)) { tail(prelude) } else { prelude });
    let has_mods = (pairp(pitems0) && (pairp(head(pitems0)) && (head(head(pitems0)) == sym("xao-pre-mods"))));
    let _mhdr = if (al_truthy(&(has_mods)) &&
            (!(pairp(tail(head(pitems0))) && tail(tail(head(pitems0))).is_none()))) {
        panic!("{}", "Malformed XAO macro prelude module headers")
    } else {
        true
    };
    let outer_mods = (if al_truthy(&(has_mods)) { xa_xao_read_pre_mods(nth(1, head(pitems0)), None) } else { None });
    let pitems = (if al_truthy(&(has_mods)) { tail(pitems0) } else { pitems0 });
    let _chk3 = xa_umac_chk_no_xam_pre_only(uforms);
    let _chk3b = xa_umac_chk_no_xam_defs(uforms);
    let _chk3p = xa_umac_chk_no_xam_in(pitems, true);
    let _nchk = xa_mod_chk_nested_modimp(uforms);
    let hasm = xa_mod_has_forms_p(uforms);
    let seed_mods = if (al_truthy(&(hasm)) && (!outer_mods.is_none())) {
        xa_xao_other_mods_for_unit(uforms, outer_mods, None)
    } else {
        None
    };
    let mres = if al_truthy(&(hasm)) {
        xa_expand_modules_with_mods_ext(uforms, outer_types, seed_mods, None, None)
    } else {
        cons(uforms, None)
    };
    let umforms = head(mres);
    let top_unqual = tail(mres);
    let imp_names = (if top_unqual.is_none() { None } else { xa_avl_keys_stk(vec![top_unqual], None) });
    let umchk = (if al_truthy(&(hasm)) { xa_mod_enforce_privs(umforms) } else { umforms });
    let ufn_names = xa_xao_unit_fn_names(umchk, None);
    let other_p = xa_xao_extract_other_prelude(pitems, unit_idx_str, ufn_names, None);
    let pcol = xa_umac_collect_macros(other_p, None, None);
    let pmset = head(pcol);
    if (xa_umac_has_defmacro_p(uforms).is_none() &&
        hasm.is_none() &&
        (xa_umac_mentions_any(uforms, pmset)).is_none()) {
        vec![
            uforms,
            None,
            None,
            (if al_truthy(&(hasm)) { tail(xa_mod_unit_iface(uforms, None)) } else { None })
        ]
    } else {
        let _clash0 = xa_umac_chk_fn_macro_clash(umforms, xa_umac_top_macro_names(umforms, None));
        let start_id = (xa_umac_max_mg_loop(vec![other_p, umforms], 0) + 1);
        let combined = xa_append_fast(other_p, cons(vec![sym("__xa_xao_unit_sep__")], umforms));
        let res = xa_umac_run_pass_core(combined, start_id, 0, true, None, xa_umac_total_fuel(), None, None, top_unqual);
        if head(res).is_none() {
            panic!("{}", concat("Macro expansion error: ", tail(res)));
        } else {
            let uout0 = xa_xao_after_sep(nth(0, tail(res)));
            let hset = nth(1, tail(res));
            let seen_unit = nth(2, tail(res));
            let mac_names = (if seen_unit.is_none() { None } else { xa_avl_keys_stk(vec![seen_unit], None) });
            let uout1 = (if al_truthy(&(hasm)) { xa_mod_enforce_privs(xa_mh_strip(uout0)) } else { uout0 });
            let _chk4 = xa_check_no_internal_ops(uout1);
            vec![
                xa_umac_prune_dead_helpers(uout1, hset),
                mac_names,
                imp_names,
                xa_umac_out_privmap(hasm, uout0)
            ]
        }
    }
}

/// Expand all macros in one XAO compilation unit against the shared cross-unit macro prelude and prune dead helpers.
// !caps: !jit
pub fn xa_xao_expand_unit(unit_forms: Val, prelude_items: Val, unit_idx_str: Val) -> Val {
    nth(0, xa_xao_expand_unit_core(unit_forms, prelude_items, unit_idx_str))
}

/// Concatenate a list or single AIR verification/lowering error into a semicolon-separated diagnostic string.
pub fn xa_air_drv_join_errs(errs: Val, acc: Val) -> Val {
    if errs.is_none() {
        acc
    } else if pairp(errs) {
        let hd = head(errs);
        let s = (if stringp(hd) { hd } else { hd.to_string() });
        let nxt = (if (acc == "") { s } else { xa_cat3(acc, "; ", s) });
        xa_air_drv_join_errs(tail(errs), nxt)
    } else {
        let s = (if stringp(errs) { errs } else { errs.to_string() });
        if (acc == "") {
            s
        } else {
            xa_cat3(acc, "; ", s)
        }
    }
}

/// Pick a collision-free synthetic top-level init function name (`__air_top_init[_N]`) not present in `funs`.
pub fn xa_air_pick_top_fn(funs: Val, idx: Val) -> Val {
    let cand = (if (idx == 0) { "__air_top_init" } else { concat("__air_top_init_", idx.to_string()) });
    if (xa_sb_get(cand, funs)).is_none() {
        cand
    } else {
        xa_air_pick_top_fn(funs, al_wrap((idx + 1)))
    }
}

/// Pick a collision-free XAO top-level init name (`pfx`, then `pfx_N`) absent from both the module's own `funs`
/// and the external-label map, so a user def or import named like the synthetic `xa_top_<obj>` never aliases it.
pub fn xa_air_pick_top_fn_pfx(funs: Val, ext_map: Val, pfx: Val, idx: Val) -> Val {
    let cand = (if (idx == 0) { pfx } else { concat(pfx, concat("_", idx.to_string())) });
    if ((xa_sb_get(cand, funs)).is_none() &&
        (ext_map.is_none() || (xa_sb_get(cand, ext_map)).is_none())) {
        cand
    } else {
        xa_air_pick_top_fn_pfx(funs, ext_map, pfx, al_wrap((idx + 1)))
    }
}

/// Build a map from function name to `(fn-label clo-label arity)` for AIR code generation.
pub fn xa_air_build_fn_lbl_map_loop(names: Val, cmod: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let fhit = xa_sb_get(fname, xa_cmod_xcmfuns(cmod));
        if fhit.is_none() {
            xa_air_build_fn_lbl_map_loop(tail(names), cmod, acc)
        } else {
            let frec = tail(fhit);
            let fid = head(frec);
            let arity = nth(1, frec);
            let flbl = xa_fn_lbl_of(fid, fname, cmod);
            let clbl = xa_clo_lbl_of(fid, fname, cmod);
            xa_air_build_fn_lbl_map_loop(tail(names), cmod, xa_sb_put(fname, vec![flbl, clbl, arity, fid], acc))
        }
    }
}

/// Build the complete AIR function-label map, adding the synthetic top-level init function when top-level forms exist.
pub fn xa_air_build_fn_lbl_map(cmod: Val, top_fn: Val) -> Val {
    let m0 = xa_air_build_fn_lbl_map_loop(xa_cmod_xcmfunord(cmod), cmod, HashMap::new());
    if xa_cmod_xcmtops(cmod).is_none() {
        m0
    } else {
        xa_sb_put(top_fn, vec![concat("xfn_", top_fn), concat("xclo_", top_fn), 0, None], m0)
    }
}

/// Index AIR module data items by label into `(kind payload)` entries for backend data lowering.
pub fn xa_air_build_data_map_loop(items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let it = head(items);
        let lbl = nth(0, it);
        let kind = nth(1, it);
        let payload = nth(2, it);
        xa_air_build_data_map_loop(tail(items), xa_sb_put(lbl, vec![kind, payload], acc))
    }
}

/// Identify the six additional public stdlib result/lookup helpers retained when referenced in AIR builds.
pub fn xa_air_extra_pub_std_p(nm: Val) -> Val {
    (
        (nm == "map-get-or") ||
        (
            (nm == "get-or") ||
            (
                (nm == "vec-get-or") ||
                ((nm == "pvec-get-or") || ((nm == "list-head-or") || (nm == "try-parse-lisp")))
            )
        )
    )
}

/// Identify embedded stdlib (`xa-std-*`, private `xa-pvec-*` locals or library entry points, or public stdlib)
/// functions vs user-defined roots.
pub fn xa_air_embedded_std_fn_p(nm: Val, locals: Val) -> Val {
    let n = nm.len();
    if ((n >= 7) &&
            ((&nm[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-")) {
        true
    } else {
        al_or(
            if (n >= 8) {
                if ((&nm[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-pvec-") {
                    xa_sb_get_val(nm, locals)
                } else {
                    None
                }
            } else {
                None
            },
            || al_or(xa_std_twin_name_p(nm), || al_or(xa_pub_std_name_p(nm), || xa_air_extra_pub_std_p(nm)))
        )
    }
}

/// Collect non-stdlib user function names as reachability roots for AIR dead-function shaking.
pub fn xa_air_collect_user_roots(names: Val, locals: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let nm = head(names);
        xa_air_collect_user_roots(tail(names), locals, (if al_truthy(&(xa_air_embedded_std_fn_p(nm, locals))) { acc } else { cons(nm, acc) }))
    }
}

/// Set bit flags indicating which runtime-to-stdlib hooks (`parse-lisp`, `format-program`, `map-keys`, `eval`/`xa-jit-*`, `pvec`) a
/// symbol needs; 64 marks a direct reference to an embedded stdlib function (`xa-std-*`), which needs the stdlib embedded.
pub fn xa_air_hook_mask_sym(sn0: Val, mask: Val) -> Val {
    let sn = xa_bi_name(sn0);
    if (sn == "parse-lisp") {
        (mask | 1)
    } else if (sn == "format-program") {
        (mask | 2)
    } else if (sn == "map-keys") {
        (mask | 4)
    } else if ((sn == "eval") ||
        ((sn.len() >= 7) &&
            ((&sn[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-jit-"))) {
        (mask | 16)
    } else if ((sn == "try-parse-lisp") || (sn == "xa-std-parse-lisp-try")) {
        (mask | 33)
    } else if al_truthy(&(xa_std_twin_name_p(sn))) {
        (mask | 32)
    } else if (al_truthy(&(xa_pub_std_name_p(sn))) ||
        al_truthy(&(xa_air_extra_pub_std_p(sn))) ||
        (sn == "unquote-splicing")) {
        (mask | 32)
    } else if ((sn.len() >= 7) &&
        ((&sn[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-")) {
        (mask | 64)
    } else {
        mask
    }
}

/// Walk expanded forms until all requested hooks are found, caching each symbol's name-only bits in `memo`.
pub fn xa_air_hook_mask_walk(x: Val, stk: Val, mask: Val, want: Val, memo: Val) -> Val {
    if ((mask & want) == want) {
        mask
    } else if pairp(x) {
        xa_air_hook_mask_walk(head(x), cons(tail(x), stk), mask, want, memo)
    } else {
        let hit = (if (symbolp(x) && (!x.is_none())) { memo.get(x) } else { 0 });
        let bits = (if hit.is_none() { xa_air_hook_mask_sym(x.to_string(), 0) } else { hit });
        if stk.is_none() {
            (mask | bits)
        } else {
            xa_air_hook_mask_walk(head(stk), tail(stk), (mask | bits), want, (if hit.is_none() { map_put(memo, x, bits) } else { memo }))
        }
    }
}

/// Scan just the hooks this backend can use; explicit stdlib definitions make the scan unnecessary.
pub fn xa_air_needed_hook_mask(forms: Val, no_std_hooks_p: Val, has_user_std: Val) -> Val {
    if al_truthy(&(has_user_std)) {
        0
    } else {
        xa_air_hook_mask_walk(forms, None, 0, (if al_truthy(&(no_std_hooks_p)) { 96 } else { 117 }), HashMap::new())
    }
}

/// Walks forms for a reference to `apply`, the only head whose variadic lowering can emit a runtime
/// proper-list guard. Raw `#(...)` vectors are searched too: forms built as data (such as `xa-jit-call`
/// input) reach this pre-check before vector literal normalization, and a quasiquoted vector template
/// evaluates its unquoted elements.
pub fn xa_air_has_apply_loop(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if al_eq(e, sym("apply")) {
            true
        } else if pairp(e) {
            xa_air_has_apply_loop(cons(head(e), cons(tail(e), rem)))
        } else if vecp(e) {
            xa_air_has_apply_loop(cons(xa_qq_vec_to_list(e, (e.len() - 1), None), rem))
        } else {
            xa_air_has_apply_loop(rem)
        }
    }
}

/// True when a program can make the variadic lowering emit its runtime proper-list guard, which calls the
/// embedded `xa-std-proper-list-p`: that happens only for an `apply` whose callee is a `&rest` function or
/// lambda, so a program carrying both a `&rest` marker and an `apply` has to keep the prelude alive.
pub fn xa_air_rest_apply_plp_p(forms: Val) -> Val {
    if al_truthy(&(xa_rstl_has_rest_loop(vec![forms]))) {
        xa_air_has_apply_loop(vec![forms])
    } else {
        None
    }
}

/// Derive the minimal list of embedded stdlib root functions to keep alive during AIR tree-shaking.
pub fn xa_air_std_roots(no_std_hooks_p: Val, mask: Val, tfn: Val) -> Val {
    let r0 = (if ((!tfn.is_none()) && (tfn.len() > 0)) { vec!["xa-std-json-str"] } else { None });
    let r1 = if (no_std_hooks_p.is_none() && ((!((mask & 4) == 0)) || (!((mask & 16) == 0)))) {
        cons("xa-std-sort-keys", r0)
    } else {
        r0
    };
    let r2 = (if no_std_hooks_p.is_none() { cons("xa-std-format-program", r1) } else { r1 });
    let r3 = if (no_std_hooks_p.is_none() && ((!((mask & 1) == 0)) || (!((mask & 16) == 0)))) {
        cons("xa-std-parse-lisp", r2)
    } else {
        r2
    };
    let r4 = if no_std_hooks_p.is_none() {
        cons("xa-std-f64-parse", cons("xa-std-format-sexp", r3))
    } else {
        r3
    };
    if (!((mask & 32) == 0)) {
        cons(
            "pvec-empty",
            cons(
                "pvecp",
                cons(
                    "pvec-len",
                    cons(
                        "pvec-ref",
                        cons(
                            "pvec-set",
                            cons(
                                "pvec-push",
                                cons(
                                    "map-get-or",
                                    cons(
                                        "get-or",
                                        cons("vec-get-or", cons("pvec-get-or", cons("list-head-or", cons("try-parse-lisp", r4))))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    } else {
        r4
    }
}

/// Seed and visit public roots, stopping when every definition is already proven reachable.
pub fn xa_air_shake_all_loop(work: Val, funs: Val, vis: Val, remaining: Val) -> Val {
    if (vis.len() == remaining) {
        None
    } else if work.is_none() {
        vis
    } else {
        let frec = xa_sb_get_val(head(work), funs);
        let res = xa_ref_scan_loop(nth(3, frec), funs, vis, tail(work));
        xa_air_shake_all_loop(tail(res), funs, head(res), remaining)
    }
}

/// Use a saturated reachable set to retain the original function order without walking every public body.
pub fn xa_air_shake_all_std(mod_: Val) -> Val {
    let names = xa_cmod_xcmfunord(mod_);
    let funs = xa_cmod_xcmfuns(mod_);
    let pubs = xa_append_fast(
        xa_shake_collect_pub(names, xa_cmod_xcmlocals(mod_), None),
        xa_trm_impl_roots(names, None)
    );
    let stds = vec![
        "xa-std-parse-lisp",
        "xa-std-format-sexp",
        "xa-std-format-program",
        "xa-std-sort-keys",
        "xa-std-f64-parse"
    ];
    let tfn = xa_cmod_trace_fn(mod_);
    let roots = (if ((!tfn.is_none()) && (tfn.len() > 0)) { cons("xa-std-json-str", stds) } else { stds });
    let seeds = xa_shake_seed_names(roots, funs, HashMap::new(), None);
    let r1 = xa_shake_seed_names(pubs, funs, head(seeds), tail(seeds));
    let r2 = xa_ref_scan_loop(xa_cmod_xcmtops(mod_), funs, head(r1), tail(r1));
    let vis = xa_air_shake_all_loop(tail(r2), funs, head(r2), funs.len());
    if vis.is_none() {
        mod_
    } else {
        let kept = xa_shake_filter_ord(names, vis, None);
        let v = tail(tail(tail(mod_)));
        xa_cmod_with_v(mod_, map_put(v, 1, kept))
    }
}

/// Root user exports and implicit trait dispatch, but not compiler-injected stdlib helpers merely because
/// their definitions are public. A user override of a public stdlib name remains a normal export.
pub fn xa_air_shake_pub_roots(names: Val, locals: Val, st: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let nm = head(names);
        let local_p = xa_sb_get_val(nm, locals);
        let keep = al_or(
            xa_trm_impl_fn_p(nm),
            || if local_p.is_none() {
                if (!(al_truthy(&(xa_air_embedded_std_fn_p(nm, locals))))) {
                    true
                } else {
                    if al_truthy(&(xa_pub_std_name_p(nm))) {
                        xa_sb_get_val(concat(" ?user_std:", nm), st)
                    } else {
                        None
                    }
                }
            } else {
                None
            }
        );
        xa_air_shake_pub_roots(tail(names), locals, st, (if al_truthy(&(keep)) { cons(nm, acc) } else { acc }))
    }
}

/// Tree-shake a scanned module for AIR compilation, retaining user roots (or explicit exports) plus required
/// stdlib hook roots, and every lowered Wave-T9C impl method the unit defines.
pub fn xa_air_shake_mod(mod_: Val, force_2: Val, std_roots: Val, keep_all_std_p: Val) -> Val {
    let mod1 = xa_trm_keep_impls(mod_);
    if al_truthy(&(keep_all_std_p)) {
        if (al_truthy(&(force_2)) &&
            xa_cmod_xcmexports(mod1).is_none() &&
            (!xa_cmod_xcmfuns(mod1).is_none())) {
            xa_air_shake_all_std(mod1)
        } else {
            xa_shake_mod_opts(mod1, force_2, true)
        }
    } else {
        let exps = xa_cmod_xcmexports(mod1);
        let funs = xa_cmod_xcmfuns(mod1);
        let r0 = xa_shake_seed_names(std_roots, funs, None, None);
        if (exps.is_none() && force_2.is_none()) {
            xa_shake_mod_finish(
                mod1,
                xa_air_collect_user_roots(xa_cmod_xcmfunord(mod1), xa_cmod_xcmlocals(mod1), None),
                r0
            )
        } else if exps.is_none() {
            let tt = xa_cmod_typtbl(mod1);
            let st = (if tt.is_none() { None } else { head(tail(tt)) });
            let pubs = xa_air_shake_pub_roots(xa_cmod_xcmfunord(mod1), xa_cmod_xcmlocals(mod1), st, None);
            xa_shake_mod_finish(mod1, pubs, r0)
        } else {
            xa_shake_mod_finish(mod1, exps, r0)
        }
    }
}

/// Collect, in source order, user functions missing from the retained subsequence. A user override of a
/// prelude name is still user code and must go through the same dead-definition checking.
pub fn xa_air_dropped_user_fns(names: Val, kept: Val, locals: Val, st: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else if (pairp(kept) && (head(names) == head(kept))) {
        xa_air_dropped_user_fns(tail(names), tail(kept), locals, st, acc)
    } else if (al_truthy(&(xa_air_embedded_std_fn_p(head(names), locals))) &&
        (!(al_truthy(&(xa_sb_get_val(concat(" ?user_std:", head(names)), st)))))) {
        xa_air_dropped_user_fns(tail(names), kept, locals, st, acc)
    } else {
        xa_air_dropped_user_fns(tail(names), kept, locals, st, cons(head(names), acc))
    }
}

/// Check user defs the reachability shake dropped (`-O1` name/arity checks, static types, `--strict-types`) like
/// `--no-shake` and `--jit-aln`; an explicit `(export ...)` list drops unexported defs in every mode, so it is skipped.
pub fn xa_air_check_dropped_user_fns(mod1u: Val, mod1s: Val) -> Val {
    let names = xa_cmod_xcmfunord(mod1u);
    let kept = xa_cmod_xcmfunord(mod1s);
    if (al_eq(names, kept) || (!xa_cmod_xcmexports(mod1u).is_none())) {
        true
    } else {
        let tt = xa_cmod_typtbl(mod1u);
        let st = (if tt.is_none() { None } else { head(tail(tt)) });
        let dead = xa_air_dropped_user_fns(names, kept, xa_cmod_xcmlocals(mod1u), st, None);
        if dead.is_none() {
            true
        } else {
            let _pre = xa_o2_pre_check_defuns_with(
                dead,
                xa_cmod_xcmfuns(mod1u),
                xa_cmod_xcmglobs(mod1u),
                None,
                HashMap::new()
            );
            let v = tail(tail(tail(mod1u)));
            let _ty = xa_infer_types_mod_opts(xa_cmod_with_v(mod1u, map_put(map_put(v, 1, dead), 4, None)), true, None);
            true
        }
    }
}

/// Typecheck mode from process argv: `nil`, `t` (`--no-typecheck`) or `'strict` (`--strict-types`), rejecting both.
// !caps: (!io !try)
pub fn xa_air_cli_tc_mode() -> Val {
    let no_tc = xa_cli_no_typecheck_p();
    let strict_tc = xa_cli_strict_types_p();
    if (al_truthy(&(no_tc)) && al_truthy(&(strict_tc))) {
        panic!("{}", "CLI error: --strict-types cannot be combined with --no-typecheck");
    } else if al_truthy(&(no_tc)) {
        true
    } else if al_truthy(&(strict_tc)) {
        sym("strict")
    } else {
        None
    }
}

/// Run the shared frontend (macro expand, conditional stdlib embed, scan, uniqueness/caps, shake, `-O2` precheck/transforms, types) for AIR.
// !caps: (!jit !io !try)
pub fn xa_air_prep_cmod_opts(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val, no_std_hooks_p: Val) -> Val {
    xa_air_prep_cmod_tc(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, no_std_hooks_p, xa_air_cli_tc_mode(), None)
}

/// `xa-air-prep-cmod-opts` with an explicit typecheck mode (`nil`, `t` for `--no-typecheck`, or `'strict` for `--strict-types`)
/// instead of reading process argv (so it needs no `!io`), and a non-nil `pre-p` for pre-macro-expanded forms: `t`, or
/// the module privacy map their expansion enforced (`xa-expand-user-macros-try`).
// !caps: (!jit !try)
pub fn xa_air_prep_cmod_tc(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val, no_std_hooks_p: Val, tc_mode: Val, pre_p: Val) -> Val {
    xa_air_prep_cmod_core(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, no_std_hooks_p, tc_mode, pre_p, None, None)
}

/// AIR frontend preparation shared by every x86-64 / AArch64 build; `allow-stash` admits the host actor stash ops
/// (`__xa_recv_stash_take` / `__xa_recv_stash_put`) for the trusted `tools/xa_eval_ext.aln` evaluator build only;
/// `mt-opts` (xa-mt-opts-mk, or nil for a stock static ELF64) selects a multi-target object build.
// !caps: (!jit !try)
pub fn xa_air_prep_cmod_core(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val, no_std_hooks_p: Val, tc_mode: Val, pre_p: Val, allow_stash: Val, mt_opts: Val) -> Val {
    let hd = xa_air_prep_cmod_head(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, no_std_hooks_p, tc_mode, pre_p, allow_stash, mt_opts);
    xa_air_prep_cmod_canon_tail(al_at(hd, 0), al_at(hd, 1), o2)
}

/// Canonical frontend after `xa-air-prep-cmod-head`: the `-O2` declared-type precheck, then `-O2` precheck/transforms and
/// the final type pass with every check inline, in sequential order. Besides `xa-air-prep-cmod-core`, it is the fallback
/// that gives `xa-compile-air-m4b-elf-full-prof` its canonical errors.
// !caps: (!jit !try)
pub fn xa_air_prep_cmod_canon_tail(mod1c: Val, mres0: Val, o2: Val) -> Val {
    let prety = (if al_truthy(&(o2)) { xa_o2_precheck_types_with(mod1c, mres0) } else { None });
    head(xa_air_prep_cmod_tail(mod1c, mres0, o2, (!prety.is_none()), None))
}

/// Frontend through the caps check (plus the `-O2` `mres` table), returning `#(mod1c mres0)` for `xa-air-prep-cmod-tail`;
/// the declared-type `-O2` precheck sits between the two halves so a caller may run it later. A non-nil `mt-opts` records
/// the object target (FFI validation, target capability denials) and roots export-c / ffi-callback functions like
/// `xa-air-prep-cmod-mt`.
// !caps: (!jit !try)
pub fn xa_air_prep_cmod_head(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val, no_std_hooks_p: Val, tc_mode: Val, pre_p: Val, allow_stash: Val, mt_opts: Val) -> Val {
    let cspec = xa_parse_caps_spec(caps_str);
    let tfn = (if (stringp(trace_fn) && (trace_fn.len() > 0)) { trace_fn } else { None });
    let cflags0 = if (al_truthy(&(contracts)) || (!cspec.is_none()) || (!tfn.is_none())) {
        vec![contracts, cspec, None, tfn]
    } else {
        None
    };
    let strict_tc = al_eq(tc_mode, sym("strict"));
    let no_tc = ((!al_truthy(&(strict_tc))) && (!tc_mode.is_none()));
    let cflags = xa_cflags_with_mt(xa_cflags_with_tc(cflags0, no_tc, strict_tc), mt_opts);
    let upm = if al_truthy(&(pre_p)) {
        cons(forms, (if al_eq(pre_p, true) { None } else { pre_p }))
    } else {
        xa_expand_user_macros_pm(forms, allow_stash, None)
    };
    let uforms = head(upm);
    let has_user_std = (!(xa_prep_user_std_defs(uforms, None)).is_none());
    let hmask = xa_air_needed_hook_mask(uforms, no_std_hooks_p, has_user_std);
    let needs_plp = xa_air_rest_apply_plp_p(uforms);
    let need_embed = if no_std_hooks_p.is_none() {
        true
    } else {
        if al_truthy(&(has_user_std)) {
            has_user_std
        } else {
            (if al_truthy(&(needs_plp)) { needs_plp } else { ((!tfn.is_none()) || (!((hmask & 96) == 0))) })
        }
    };
    let pforms = xa_mod_localize_gen_privs(xa_prep_forms_opts(uforms, need_embed, allow_stash), tail(upm));
    let std_roots0 = xa_air_std_roots(no_std_hooks_p, (if (al_truthy(&(shk)) && al_truthy(&(no_std_hooks_p))) { 0 } else { hmask }), tfn);
    let std_roots = (if al_truthy(&(needs_plp)) { cons("xa-std-proper-list-p", std_roots0) } else { std_roots0 });
    let mod0a = xa_cmod_new();
    let xcmo2 = (if (al_truthy(&(o2)) || (!cflags.is_none())) { vec![o2, None, None, cflags] } else { None });
    let mod0 = xa_cmod_upd(mod0a, _prof, prof, _pure, (if al_truthy(&(pure)) { true } else { true }), _o2, xcmo2);
    let mod1r = xa_scan_top_loop_pre(pforms, mod0);
    let mod1 = xa_rstl_lower_cmod(mod1r);
    let mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, shk.is_none()));
    let mod1s = xa_air_shake_mod(mod1u, shk, xa_air_mt_std_roots(mt_opts, mod1, std_roots), has_user_std);
    let _dead = xa_air_check_dropped_user_fns(mod1u, mod1s);
    let mod1c = xa_check_caps_mod(
        if (shk.is_none() || xa_cmod_caps(mod1s).is_none()) {
            mod1s
        } else {
            xa_check_fn_caps_mod(mod1s, true)
        }
    );
    let mres0 = if al_truthy(&(o2)) {
        xa_o2_mres_build(xa_cmod_xcmfunord(mod1c), xa_cmod_xcmfuns(mod1c), None)
    } else {
        None
    };
    vec![mod1c, mres0]
}

/// Shake roots for a multi-target object frontend: export-c and ffi-callback functions (plus the CLI entry points for
/// non-library objects), as in `xa-air-prep-cmod-mt`; a stock build (nil mt-opts) keeps std-roots.
pub fn xa_air_mt_std_roots(mt_opts: Val, mod_: Val, std_roots: Val) -> Val {
    if mt_opts.is_none() {
        std_roots
    } else {
        let ffi = xa_cmod_ffi(mod_);
        let exps = (if pairp(ffi) { tail(ffi) } else { None });
        let exp_roots = xa_obj_export_fn_names(exps, None);
        let cb_roots = xa_obj_cb_fn_names(xa_ffi_collect_callbacks(mod_), None);
        let ent_roots = (if (nth(2, mt_opts)).is_none() { vec!["xa-cli-main", "main"] } else { None });
        xa_append_fast(ent_roots, xa_append_fast(cb_roots, xa_append_fast(exp_roots, std_roots)))
    }
}

/// Frontend after the `-O2` declared-type precheck (`pre-done` tells whether it ran or is deferred): `-O2` precheck and
/// transforms, then the final type pass; returns `(module . deferred-check)`, where `defer-gtyp` hands back the
/// final pass's generic checker (see `xa-infer-types-mod-core`). A deferred check has not run yet when the annotation
/// strip and later steps here raise, so only a caller that falls back to the canonical order may defer.
// !caps: (!jit !try)
pub fn xa_air_prep_cmod_tail(mod1c: Val, mres0: Val, o2: Val, pre_done: Val, defer_gtyp: Val) -> Val {
    let mod1pre = (if al_truthy(&(o2)) { xa_o2_precheck_mod_with(mod1c, mres0) } else { mod1c });
    let mod1t = if al_truthy(&(o2)) {
        nth(0, xa_o2_transform_mod_mres_opts(mod1pre, mres0, pre_done))
    } else {
        mod1pre
    };
    let tr = xa_infer_types_mod_core(mod1t, (!al_truthy(&(pre_done))), true, defer_gtyp);
    cons(xa_trace_cache_retcounts(head(tr)), tail(tr))
}

/// Standard AIR frontend preparation wrapper with stdlib hooks enabled.
// !caps: (!jit !io !try)
pub fn xa_air_prep_cmod(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val) -> Val {
    xa_air_prep_cmod_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, None)
}

/// Fused per-function AIR-H opt -> H-to-L -> AIR-L opt over a module's functions (module order), so only one
/// function's intermediate forms are live at a time (no materialized H-opt or H2L module).
pub fn xa_air_opt_hl_fns_loop(fns: Val, data_kinds: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_hl_fns_loop(tail(fns), data_kinds, cons(xa_air_opt_l_fn(xa_air_h2l_fn_with_data(xa_air_opt_h_fn(head(fns)), data_kinds)), acc))
    }
}

/// Parallel worker running fused AIR-H opt -> H-to-L -> AIR-L opt over one contiguous slice of functions.
pub fn xa_air_opt_hl_par_chunk(task: Val) -> Val {
    xa_air_opt_hl_fns_loop(head(task), tail(task), None)
}

/// Build contiguous order-preserving chunks of functions paired with shared `data-kinds` for `pmap-vec`.
pub fn xa_air_opt_hl_split_loop(fns: Val, k: Val, nworkers: Val, q: Val, r: Val, data_kinds: Val, acc: Val) -> Val {
    if (k >= nworkers) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ck = al_wrap((q + (if (k < r) { 1 } else { 0 })));
        let pr = xa_take_drop(fns, ck, None);
        xa_air_opt_hl_split_loop(tail(pr), al_wrap((k + 1)), nworkers, q, r, data_kinds, cons(cons(head(pr), data_kinds), acc))
    }
}

/// Flatten ordered chunk result lists back into module function order.
pub fn xa_air_opt_hl_merge_loop(res_vec: Val, idx: Val, n: Val, acc_rev: Val) -> Val {
    if (idx >= n) {
        reverse(acc_rev)
    } else {
        xa_air_opt_hl_merge_loop(res_vec, al_wrap((idx + 1)), n, xa_rev_prepend(al_at(res_vec, idx), acc_rev))
    }
}

/// Run fused AIR-H opt -> H-to-L -> AIR-L opt across functions, using 8-way `pmap-vec` for >=24 functions.
pub fn xa_air_opt_hl_fns(fns: Val, data_kinds: Val) -> Val {
    let n = xa_list_len(fns);
    if (n >= 24) {
        let nw = 8;
        let tasks = xa_air_opt_hl_split_loop(fns, 0, nw, al_wrap(al_div(n, nw)), al_mod(n, nw), data_kinds, None);
        let res_vec = pmap_vec(xa_air_opt_hl_par_chunk, tasks);
        xa_air_opt_hl_merge_loop(res_vec, 0, res_vec.len(), None)
    } else {
        xa_air_opt_hl_fns_loop(fns, data_kinds, None)
    }
}

/// Run AIR-H optimization, H-to-L lowering, and AIR-L optimization (skipping opt passes when `fast-p` is set).
/// The optimizing path fuses the per-function passes and runs the interprocedural effect fixpoint once on the
/// final AIR-L functions: the intermediate H/H2L fixpoints only rewrite function effect masks, which no pass
/// before the final fixpoint reads and which the fixpoint recomputes from instructions alone.
pub fn xa_air_opt_compile_hmod_opts(fast_p: Val, hmod: Val, no_inline_p: Val) -> Val {
    if al_truthy(&(fast_p)) {
        let hlr = xa_air_h2l_mod(hmod);
        if al_truthy(&(xa_air_err_p(hlr))) {
            panic!("{}", tail(hlr));
        } else {
            tail(hlr)
        }
    } else if (!(pairp(hmod) && al_eq(head(hmod), sym("air-mod")))) {
        panic!("{}", "xa-air-opt-h-mod: expected air-mod record");
    } else {
        let hmod1 = (if al_truthy(&(no_inline_p)) { hmod } else { xa_air_opt_h_inline_mod(hmod) });
        let data_kinds = xa_air_h2l_build_data_kinds(xa_air_mod_data(hmod1), HashMap::new());
        let priv_p = xa_air_v_has_attr_p(xa_air_mod_attrs(hmod1), "privileged");
        let lfns = xa_air_l_fix_effects_opts(xa_air_opt_hl_fns(xa_air_mod_funcs(hmod1), data_kinds), priv_p);
        xa_air_mk_mod(xa_air_mod_name(hmod1), xa_air_mod_data(hmod1), lfns, xa_air_mod_attrs(hmod1))
    }
}

/// Optimize and lower an AIR-H module to AIR-L with inlining enabled.
pub fn xa_air_opt_compile_hmod(fast_p: Val, hmod: Val) -> Val {
    xa_air_opt_compile_hmod_opts(fast_p, hmod, None)
}

/// Optimize, verify AIR-H, lower H-to-L, optimize AIR-L, and verify AIR-L (enforcing verifier checks for sandbox/caps builds).
pub fn xa_air_opt_verify_hmod_opts(sb: Val, hmod: Val, no_inline_p: Val) -> Val {
    let hor = (if al_truthy(&(sb)) { xa_air_ok(hmod) } else { xa_air_opt_h_mod_opts(hmod, no_inline_p) });
    if al_truthy(&(xa_air_err_p(hor))) {
        panic!("{}", tail(hor));
    } else {
        let hmod1 = tail(hor);
        let vr1 = xa_air_verify_mod(hmod1);
        if head(vr1).is_none() {
            panic!("{}", xa_air_drv_join_errs(nth(1, vr1), ""));
        } else {
            let hlr = xa_air_h2l_mod(hmod1);
            if al_truthy(&(xa_air_err_p(hlr))) {
                panic!("{}", tail(hlr));
            } else {
                let lor = (if al_truthy(&(sb)) { hlr } else { xa_air_opt_l_mod(tail(hlr)) });
                if al_truthy(&(xa_air_err_p(lor))) {
                    panic!("{}", tail(lor));
                } else {
                    let lmod = tail(lor);
                    let vr2 = xa_air_verify_mod(lmod);
                    if head(vr2).is_none() {
                        panic!("{}", xa_air_drv_join_errs(nth(1, vr2), ""));
                    } else {
                        lmod
                    }
                }
            }
        }
    }
}

/// Optimize, lower, and verify an AIR-H module with inlining enabled.
pub fn xa_air_opt_verify_hmod(sb: Val, hmod: Val) -> Val {
    xa_air_opt_verify_hmod_opts(sb, hmod, None)
}

/// Find the last index `<= i` in `s` whose byte equals `ch`, returning `-1` if absent.
pub fn xa_str_last_byte(s: Val, ch: Val, i: Val) -> Val {
    if (i < 0) {
        -1
    } else if (al_at(s, i) == ch) {
        i
    } else {
        xa_str_last_byte(s, ch, (i - 1))
    }
}

/// Extract the enclosing owner function name from a lifted-lambda symbol `__air_lam_<owner>_<id>`, or `nil`.
pub fn xa_air_lam_owner(fname: Val) -> Val {
    let n = fname.len();
    if ((n > 10) &&
        ((&fname[0..10] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__air_lam_")) {
        let us = xa_str_last_byte(fname, 95, al_wrap((n - 1)));
        if (us > 10) {
            (&fname[10..us] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            None
        }
    } else {
        None
    }
}

/// Assign `(xfn_lam_*, xclo_lam_*, arity)` entries in `fn-lbl-map` for lambda functions lifted by AIR lowering.
pub fn xa_air_reg_lifted_lams_pfx_loop(funcs: Val, fn_lbl_map: Val, objpfx: Val, idx: Val) -> Val {
    if funcs.is_none() {
        fn_lbl_map
    } else {
        let afn = head(funcs);
        let fname = xa_air_fn_name(afn);
        if (xa_sb_get(fname, fn_lbl_map)).is_none() {
            let owner = xa_air_lam_owner(fname);
            let ohit = (if owner.is_none() { None } else { xa_sb_get(owner, fn_lbl_map) });
            let ofid = if ((!ohit.is_none()) && pairp(tail(tail(tail(tail(ohit)))))) {
                nth(3, tail(ohit))
            } else {
                None
            };
            let flbl = xa_cat3(objpfx, "xfn_lam_", idx.to_string());
            let clbl = if ofid.is_none() {
                xa_cat3(objpfx, "xclo_lam_t_", idx.to_string())
            } else {
                xa_cat4(objpfx, "xclo_lam_f", ofid.to_string(), concat("_", idx.to_string()))
            };
            let arity = xa_list_len(xa_air_fn_params(afn));
            xa_air_reg_lifted_lams_pfx_loop(tail(funcs), xa_sb_put(fname, vec![flbl, clbl, arity], fn_lbl_map), objpfx, (idx + 1))
        } else {
            xa_air_reg_lifted_lams_pfx_loop(tail(funcs), fn_lbl_map, objpfx, idx)
        }
    }
}

/// Register lifted AIR lambda labels with an empty object prefix.
pub fn xa_air_reg_lifted_lams_loop(funcs: Val, fn_lbl_map: Val, idx: Val) -> Val {
    xa_air_reg_lifted_lams_pfx_loop(funcs, fn_lbl_map, "", idx)
}

/// Emit static closure records (`xclo_lam_*`) in `.data` for lifted AIR lambda functions.
pub fn xa_air_emit_lam_clos_loop(funcs: Val, fn_lbl_map: Val, top_fn: Val, funs: Val, dacc: Val) -> Val {
    if funcs.is_none() {
        dacc
    } else {
        let afn = head(funcs);
        let fname = xa_air_fn_name(afn);
        if ((xa_sb_get(fname, funs)).is_none() && (!(fname == top_fn))) {
            let hit = xa_sb_get(fname, fn_lbl_map);
            if hit.is_none() {
                xa_air_emit_lam_clos_loop(tail(funcs), fn_lbl_map, top_fn, funs, dacc)
            } else {
                let spec = tail(hit);
                let flbl = nth(0, spec);
                let clbl = nth(1, spec);
                let arity = nth(2, spec);
                xa_air_emit_lam_clos_loop(tail(funcs), fn_lbl_map, top_fn, funs, xa_rt_data_bclo(clbl, flbl, arity, dacc))
            }
        } else {
            xa_air_emit_lam_clos_loop(tail(funcs), fn_lbl_map, top_fn, funs, dacc)
        }
    }
}

/// Append static closure records for all lifted AIR lambdas onto `cmod`'s data section.
pub fn xa_air_emit_lam_clos(funcs: Val, fn_lbl_map: Val, top_fn: Val, cmod: Val) -> Val {
    let dacc = xa_air_emit_lam_clos_loop(funcs, fn_lbl_map, top_fn, xa_cmod_xcmfuns(cmod), xa_cmod_xcmdata(cmod));
    xa_cmod_upd(cmod, _data, dacc)
}

/// Attach a `("prof-fid" fid)` attribute to an AIR function so the x86-64 AIR backend emits `--profile` counters.
pub fn xa_air_attach_prof_fid_one(afn: Val, funs: Val, top_fn: Val) -> Val {
    let fname = xa_air_fn_name(afn);
    let fhit = (if (fname == top_fn) { None } else { xa_sb_get(fname, funs) });
    if fhit.is_none() {
        afn
    } else {
        xa_air_mk_fn(
            xa_air_fn_name(afn),
            xa_air_fn_params(afn),
            xa_air_fn_rets(afn),
            xa_air_fn_effects(afn),
            xa_air_fn_caps(afn),
            xa_air_fn_blocks(afn),
            xa_air_fn_valtbl(afn),
            xa_air_fn_valord(afn),
            xa_air_fn_blkidx(afn),
            cons(vec!["prof-fid", head(tail(fhit))], xa_air_fn_attrs(afn))
        )
    }
}

/// Attach profiling function IDs across a list of AIR functions.
pub fn xa_air_attach_prof_fids_loop(funcs: Val, funs: Val, top_fn: Val, acc: Val) -> Val {
    if funcs.is_none() {
        reverse(acc)
    } else {
        xa_air_attach_prof_fids_loop(tail(funcs), funs, top_fn, cons(xa_air_attach_prof_fid_one(head(funcs), funs, top_fn), acc))
    }
}

/// Pre-intern AIR module strings, symbols, bignums and quoted vectors (one quote per `vec` label) before workers fork.
pub fn xa_air_preintern_data_loop(items: Val, mod_: Val) -> Val {
    if items.is_none() {
        mod_
    } else {
        let it = head(items);
        let kind = nth(1, it);
        let payload = nth(2, it);
        if ((kind == "string") || ((kind == "bytes") && stringp(payload))) {
            if (payload.len() > 0) {
                xa_air_preintern_data_loop(tail(items), tail(xa_cmod_intern_str(payload, mod_)))
            } else {
                xa_air_preintern_data_loop(tail(items), mod_)
            }
        } else if (kind == "symbol") {
            let low = string_downcase(payload.to_string());
            if (low == "t") {
                xa_air_preintern_data_loop(tail(items), mod_)
            } else {
                xa_air_preintern_data_loop(tail(items), tail(xa_cmod_intern_sym(low, mod_)))
            }
        } else if (kind == "bigint") {
            let dec = (if stringp(payload) { payload } else { number_to_string(payload) });
            xa_air_preintern_data_loop(tail(items), tail(xa_cmod_intern_big(dec, mod_)))
        } else {
            xa_air_preintern_data_loop(tail(items), xa_cmod_prereg_quote_item(it, mod_))
        }
    }
}

/// Compile forms through the AIR frontend, verify AIR-H, and print the textual AIR-H module (`--emit-air`).
// !caps: (!jit !io !try)
pub fn xa_emit_air_text(forms: Val, caps_str: Val, shk: Val, o2: Val) -> Val {
    let cmod = xa_air_prep_cmod(forms, caps_str, shk, None, true, o2, None, None);
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0);
    let lr = xa_air_l_lower_mod_cmod_opts(cmod, top_fn, vec!["module", true, None]);
    if al_truthy(&(xa_air_err_p(lr))) {
        panic!("{}", tail(lr));
    } else {
        let hmod = tail(lr);
        let vr = xa_air_verify_mod(hmod);
        if head(vr).is_none() {
            panic!("{}", xa_air_drv_join_errs(nth(1, vr), ""));
        } else {
            xa_air_print_mod(hmod)
        }
    }
}

/// Compile forms through AIR-H, H-to-L lowering, optimization, and verification, printing textual AIR-L (`--emit-air-l`).
// !caps: (!jit !io !try)
pub fn xa_emit_air_l_text(forms: Val, caps_str: Val, shk: Val, o2: Val) -> Val {
    let cmod = xa_air_prep_cmod(forms, caps_str, shk, None, true, o2, None, None);
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0);
    let lr = xa_air_l_lower_mod_cmod_opts(cmod, top_fn, vec!["module", true, None]);
    if al_truthy(&(xa_air_err_p(lr))) {
        panic!("{}", tail(lr));
    } else {
        let lmod = xa_air_opt_verify_hmod(xa_cmod_sandbox_p(cmod), tail(lr));
        xa_air_print_mod(lmod)
    }
}

/// Parse textual AIR-H, verify it, lower to AIR-L, verify AIR-L, and print the resulting AIR-L text.
pub fn xa_air_h2l_text(src: Val) -> Val {
    let pr = xa_air_parse_str(src);
    if head(pr).is_none() {
        panic!("{}", tail(pr));
    } else {
        let hmod = tail(pr);
        let vr1 = xa_air_verify_mod(hmod);
        if head(vr1).is_none() {
            panic!("{}", xa_air_drv_join_errs(nth(1, vr1), ""));
        } else {
            let lr = xa_air_h2l_mod(hmod);
            if al_truthy(&(xa_air_err_p(lr))) {
                panic!("{}", tail(lr));
            } else {
                let lmod = tail(lr);
                let vr2 = xa_air_verify_mod(lmod);
                if head(vr2).is_none() {
                    panic!("{}", xa_air_drv_join_errs(nth(1, vr2), ""));
                } else {
                    xa_air_print_mod(lmod)
                }
            }
        }
    }
}

/// Convenience wrapper lowering raw Alien source text directly to textual AIR-H.
pub fn xa_air_lower_src_h_text(src: Val) -> Val {
    let r = xa_air_lower_to_text("src_mod", src);
    if al_truthy(&(xa_air_err_p(r))) {
        panic!("{}", tail(r));
    } else {
        tail(r)
    }
}

/// Convenience wrapper lowering raw Alien source text directly to textual AIR-L.
pub fn xa_air_lower_src_l_text(src: Val) -> Val {
    let r = xa_air_lower_to_l_text("src_mod", src);
    if al_truthy(&(xa_air_err_p(r))) {
        panic!("{}", tail(r));
    } else {
        tail(r)
    }
}

/// Walk newly prepended cmod .data entries (from cur down to stop-tail) and extract each emitted `xjtbl_*`
/// jump table as `(jtbl-lbl tgt1 tgt2 ...)` with deduplicated target labels in emission order.
pub fn xa_dump_air_mir_extract_jtbls(cur: Val, stop_tail: Val, tgts: Val, tseen: Val, acc: Val) -> Val {
    if (cur.is_none() || al_eq(cur, stop_tail)) {
        acc
    } else {
        let it = head(cur);
        let op = (if (pairp(it) && numberp(head(it))) { head(it) } else { -1 });
        if ((op == 47) && pairp(tail(it)) && stringp(nth(1, it))) {
            let tgt = nth(1, it);
            if tseen.contains_key(tgt) {
                xa_dump_air_mir_extract_jtbls(tail(cur), stop_tail, tgts, tseen, acc)
            } else {
                xa_dump_air_mir_extract_jtbls(tail(cur), stop_tail, cons(tgt, tgts), map_put(tseen, tgt, true), acc)
            }
        } else if ((op == 0) &&
            pairp(tail(it)) &&
            stringp(nth(1, it)) &&
            al_truthy(&({
                let s = nth(1, it);
                (
                    (s.len() >= 6) &&
                    ((&s[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xjtbl_")
                )
            }))) {
            xa_dump_air_mir_extract_jtbls(tail(cur), stop_tail, None, HashMap::new(), cons(cons(nth(1, it), tgts), acc))
        } else {
            xa_dump_air_mir_extract_jtbls(tail(cur), stop_tail, None, HashMap::new(), acc)
        }
    }
}

/// Serialize a list of escaped string labels as space-separated S-expression elements, closing with `)`.
pub fn xa_dump_air_mir_jtbl_strs(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        xa_join_rev(cons(")", acc))
    } else {
        xa_dump_air_mir_jtbl_strs(tail(xs), cons(xa_ir_sexp_esc(head(xs)), cons(" ", acc)))
    }
}

/// Serialize extracted jump-table entries `((jtbl-lbl tgt ...) ...)` for one MIR function entry.
pub fn xa_dump_air_mir_jtbls_sexp_loop(jtbls: Val, acc: Val) -> Val {
    if jtbls.is_none() {
        xa_join_rev(cons(")", acc))
    } else {
        let jt = head(jtbls);
        let item = xa_cat3("(", xa_ir_sexp_esc(head(jt)), xa_dump_air_mir_jtbl_strs(tail(jt), None));
        xa_dump_air_mir_jtbls_sexp_loop(tail(jtbls), cons(item, (if tail(acc).is_none() { acc } else { cons(" ", acc) })))
    }
}

/// Serialize a function's emitted jump-table target lists (`nil` when none) for `(xa-air-mir-dump ...)`.
pub fn xa_dump_air_mir_jtbls_sexp(jtbls: Val) -> Val {
    if jtbls.is_none() {
        "nil"
    } else {
        xa_dump_air_mir_jtbls_sexp_loop(jtbls, vec!["("])
    }
}

/// Dump AIR-H, AIR-L, and AIR-lowered x86-64 MIR for external machine verification (alien-ir-verify --file).
/// Format:
///   (xa-air-mir-dump <mode-str> <air-h-mod> <air-l-mod> ((<fn-lbl> <n-gc-slots> <tot-bytes> <noguard-p> <insts> <jtbls>) ...))
pub fn xa_dump_air_mir_fns_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, acc: Val) -> Val {
    if funcs.is_none() {
        xa_join_rev(cons(")", acc))
    } else {
        let afn = head(funcs);
        let old_data = xa_cmod_xcmdata(cmod);
        let res = xa_be_x64_compile_fn_opts(afn, fn_lbl_map, data_map, cmod, None, true);
        if al_truthy(&(xa_air_err_p(res))) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let ir_list = nth(0, payload);
            let new_cmod = nth(1, payload);
            let meta = nth(2, payload);
            let n_gc_slots = nth(1, meta);
            let tot_bytes = nth(2, meta);
            let noguard_p = xa_air_v_has_attr_p(xa_air_fn_attrs(afn), "noguard");
            let opt = xa_peephole_for_mod(ir_list, new_cmod);
            let ninsts = xa_norm_insts(opt);
            let flbl = xa_be_x64_fn_lbl(xa_air_fn_name(afn), fn_lbl_map);
            let jtbls = xa_dump_air_mir_extract_jtbls(xa_cmod_xcmdata(new_cmod), old_data, None, HashMap::new(), None);
            let entry = xa_cat5(
                xa_cat5("(", xa_ir_sexp_esc(flbl), " ", n_gc_slots.to_string(), " "),
                tot_bytes.to_string(),
                (if al_truthy(&(noguard_p)) { " t\n" } else { " nil\n" }),
                xa_ir_sexp_list(ninsts),
                xa_cat3(" ", xa_dump_air_mir_jtbls_sexp(jtbls), ")\n")
            );
            xa_dump_air_mir_fns_loop(tail(funcs), fn_lbl_map, data_map, new_cmod, cons(entry, acc))
        }
    }
}

/// Lower and optimize a module through AIR-H, AIR-L, and x86-64 MIR, serializing all three
/// stages into one `(xa-air-mir-dump ...)` S-expression for the IR verifier.
// !caps: (!jit !io !try)
pub fn xa_dump_air_mir_sexp_core(forms: Val, m4b_p: Val, o2: Val) -> Val {
    let cmod0 = if al_truthy(&(m4b_p)) {
        xa_air_prep_cmod_opts(forms, "all", true, None, true, o2, None, None, true)
    } else {
        xa_air_prep_cmod(forms, "all", None, None, true, o2, None, None)
    };
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["module", true, None]);
    let hmod = (if al_truthy(&(xa_air_err_p(lr))) { panic!("{}", tail(lr)) } else { tail(lr) });
    let hfuncs0 = xa_air_mod_funcs(hmod);
    let mod_data = xa_air_mod_data(hmod);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0);
    let cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0);
    let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
    let lmod = xa_air_opt_compile_hmod(None, hmod);
    let sh = xa_air_print_mod(hmod);
    let sl = xa_air_print_mod(lmod);
    let smir = xa_dump_air_mir_fns_loop(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod0b, cons("(\n", None));
    let mode_str = (if al_truthy(&(m4b_p)) { (if al_truthy(&(o2)) { "\"air-m4b-o2\"" } else { "\"air-m4b\"" }) } else { (if al_truthy(&(o2)) { "\"air-o2\"" } else { "\"air\"" }) });
    xa_cat5(xa_cat4("(xa-air-mir-dump ", mode_str, "\n", sh), "\n", sl, "\n", concat(smir, ")\n"))
}

/// Dump default `-O1` AIR-H/AIR-L/MIR verification S-expressions to `out-path` (used by `alien-ir-verify`).
// !caps: (!fs-rw !jit !io !try)
pub fn xa_dump_air_mir_to(forms: Val, out_path: Val) -> Val {
    let src = xa_dump_air_mir_sexp_core(forms, None, None);
    let _ = write_file(out_path, src);
    "OK"
}

/// Dump `-O2` AIR-H/AIR-L/MIR verification S-expressions to `out-path` for independent `-O2` auditing.
// !caps: (!fs-rw !jit !io !try)
pub fn xa_dump_air_mir_o2_to(forms: Val, out_path: Val) -> Val {
    let src = xa_dump_air_mir_sexp_core(forms, None, true);
    let _ = write_file(out_path, src);
    "OK"
}

/// Dump M4b-enabled AIR-H/AIR-L/MIR verification S-expressions to `out-path` for M4b backend checks.
// !caps: (!fs-rw !jit !io !try)
pub fn xa_dump_air_m4b_mir_to(forms: Val, out_path: Val) -> Val {
    let src = xa_dump_air_mir_sexp_core(forms, true, None);
    let _ = write_file(out_path, src);
    "OK"
}

/// Compile each AIR-L function through the x86-64 backend as the shipped build does (peephole, normalize), returning
/// the reversed list of per-function instruction chunks.
pub fn xa_air_lean_code_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, acc: Val) -> Val {
    if funcs.is_none() {
        acc
    } else {
        let afn = head(funcs);
        let res = xa_be_x64_compile_fn_opts(afn, fn_lbl_map, data_map, cmod, None, true);
        if al_truthy(&(xa_air_err_p(res))) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let new_cmod = nth(1, payload);
            let opt = xa_peephole_for_mod(nth(0, payload), new_cmod);
            xa_air_lean_code_loop(tail(funcs), fn_lbl_map, data_map, new_cmod, cons(xa_norm_insts(opt), acc))
        }
    }
}

/// Concatenate reversed per-function chunks into one forward instruction stream.
pub fn xa_air_lean_concat_rev(chunks: Val, acc: Val) -> Val {
    if chunks.is_none() {
        acc
    } else {
        xa_air_lean_concat_rev(tail(chunks), xa_append_fast(head(chunks), acc))
    }
}

/// Record every string operand of insts as a referenced name and every `(0 lbl)` as a defined label, returning
/// `(refs . defs)` sets (non-label strings such as condition codes are harmless extra references).
pub fn xa_air_lean_label_sets(insts: Val, refs: Val, defs: Val) -> Val {
    if insts.is_none() {
        cons(refs, defs)
    } else {
        let ins = head(insts);
        if ((head(ins) == 0) && stringp(nth(1, ins))) {
            xa_air_lean_label_sets(tail(insts), refs, xa_sb_put(nth(1, ins), true, defs))
        } else {
            xa_air_lean_label_sets(tail(insts), xa_air_lean_str_ops(tail(ins), refs), defs)
        }
    }
}

/// Add the string operands of one instruction to the reference set.
pub fn xa_air_lean_str_ops(ops: Val, refs: Val) -> Val {
    if ops.is_none() {
        refs
    } else if stringp(head(ops)) {
        xa_air_lean_str_ops(tail(ops), xa_sb_put(head(ops), true, refs))
    } else {
        xa_air_lean_str_ops(tail(ops), refs)
    }
}

/// Seed the label table with a distinct 16-byte-spaced address past the code region for every referenced name the
/// stream does not define (runtime routines, data and runtime-template labels), so external branches stay rel32.
pub fn xa_air_lean_seed_ext(names: Val, defs: Val, va: Val, tbl: Val) -> Val {
    if names.is_none() {
        tbl
    } else if al_truthy(&(xa_sb_has_p(head(names), defs))) {
        xa_air_lean_seed_ext(tail(names), defs, va, tbl)
    } else {
        xa_air_lean_seed_ext(tail(names), defs, al_wrap((va + 16)), xa_lbl_put(head(names), va, tbl))
    }
}

/// Lower forms through the shaken `air-m4b` x86-64 pipeline (`-O1` or `-O2`), relax the user code exactly like the
/// ELF writer, and render every MIR instruction as a Lean 4 `RawEncCheck` obligation (`.invalidOp` fails closed for
/// any opcode the model does not cover).
// !caps: (!jit !io !try)
pub fn xa_dump_air_lean_core(forms: Val, o2: Val) -> Val {
    let cmod0 = xa_air_prep_cmod_opts(forms, "all", true, None, true, o2, None, None, true);
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["module", true, None]);
    let hmod = (if al_truthy(&(xa_air_err_p(lr))) { panic!("{}", tail(lr)) } else { tail(lr) });
    let hfuncs0 = xa_air_mod_funcs(hmod);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0);
    let cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0);
    let data_map = xa_air_build_data_map_loop(xa_air_mod_data(hmod), HashMap::new());
    let lmod = xa_air_opt_compile_hmod(None, hmod);
    let code = xa_air_lean_concat_rev(xa_air_lean_code_loop(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod0b, None), None);
    let sets = xa_air_lean_label_sets(code, HashMap::new(), HashMap::new());
    let seed = xa_air_lean_seed_ext(map_keys(head(sets)), tail(sets), 71303168, None);
    let rel = xa_relax_code_chunk(code, 176, 4194304, seed);
    let tbl = nth(1, rel);
    let __th_1 = None;
    let __th_2 = xa_lean_collect_ir_raw(nth(2, rel), 176, 4194304, tbl, __th_1);
    let __th_3 = reverse(__th_2);
    xa_lean_format_live_ir(__th_3)
}

/// Compile forms through AIR at `-O1` and write the generated Lean 4 live-IR verification module to `out-path`.
// !caps: (!fs-rw !jit !io !try)
pub fn xa_dump_air_lean_to(forms: Val, out_path: Val) -> Val {
    let src = xa_dump_air_lean_core(forms, None);
    let _ = write_file(out_path, src);
    "OK"
}

/// Compile forms through AIR at `-O2` and write the generated Lean 4 live-IR verification module to `out-path`.
// !caps: (!fs-rw !jit !io !try)
pub fn xa_dump_air_lean_o2_to(forms: Val, out_path: Val) -> Val {
    let src = xa_dump_air_lean_core(forms, true);
    let _ = write_file(out_path, src);
    "OK"
}

/// Sequentially compile AIR-L functions through the x86-64 AIR backend, peephole-optimize, and stream into `sst`.
pub fn xa_air_compile_fns_tgt_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, sst: Val, target: Val) -> Val {
    if funcs.is_none() {
        cons(cmod, sst)
    } else {
        let afn = head(funcs);
        let res = xa_be_x64_compile_fn_with_tgt(
            afn,
            fn_lbl_map,
            data_map,
            cmod,
            fast_ra_p,
            (!xa_cmod_sandbox_p(cmod).is_none()),
            target
        );
        if al_truthy(&(xa_air_err_p(res))) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let ir_list = nth(0, payload);
            let new_cmod = nth(1, payload);
            let opt = xa_peephole_for_mod(ir_list, new_cmod);
            let nsst = xa_stream_add_fn_ir(opt, 4194304, sst);
            xa_air_compile_fns_tgt_loop(tail(funcs), fn_lbl_map, data_map, new_cmod, fast_ra_p, nsst, target)
        }
    }
}

/// Sequentially compile AIR-L functions using the default x86-64 RA target.
pub fn xa_air_compile_fns_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, sst: Val) -> Val {
    xa_air_compile_fns_tgt_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst, xa_air_ra_target_x64())
}

/// Worker inner loop compiling one slice of AIR-L functions into a chunk-relative x86-64 byte stream and label list.
pub fn xa_air_par_compile_chunk_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, mod_: Val, fast_ra_p: Val, sst: Val, sdefs: Val, target: Val) -> Val {
    if funcs.is_none() {
        vec![mod_, sst, sdefs]
    } else {
        let afn = head(funcs);
        let res = xa_be_x64_compile_fn_with_tgt(
            afn,
            fn_lbl_map,
            data_map,
            mod_,
            fast_ra_p,
            (!xa_cmod_sandbox_p(mod_).is_none()),
            target
        );
        if al_truthy(&(xa_air_err_p(res))) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let ir_list = nth(0, payload);
            let new_mod = nth(1, payload);
            let opt = if al_truthy(&(xa_cmod_sandbox_p(new_mod))) {
                xa_peephole_for_mod(ir_list, new_mod)
            } else {
                xa_peephole_o2(ir_list)
            };
            let streamed = xa_par_stream_fn(opt, sst, sdefs);
            let nsst = head(streamed);
            let nsdefs = tail(streamed);
            xa_air_par_compile_chunk_loop(tail(funcs), fn_lbl_map, data_map, xa_par_reset_code(new_mod), fast_ra_p, nsst, nsdefs, target)
        }
    }
}

/// Parallel x86-64 AIR codegen worker producing a 16-byte-aligned packed `i64-vec` chunk, relocations, and interned literals.
pub fn xa_air_par_compile_chunk(task: Val) -> Val {
    let base_id = nth(0, task);
    let chunk_funcs = nth(1, task);
    let mod1b = nth(2, task);
    let fn_lbl_map = nth(3, task);
    let data_map = nth(4, task);
    let fast_ra_p = nth(5, task);
    let m0 = xa_cmod_upd(
        mod1b,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    );
    let target = xa_air_ra_target_x64();
    let res = xa_air_par_compile_chunk_loop(chunk_funcs, fn_lbl_map, data_map, m0, fast_ra_p, xa_stream_new(0, None), None, target);
    let mf = head(res);
    let csst = nth(1, res);
    let sdefs = nth(2, res);
    let cpos0 = head(csst);
    let cpad = xa_align16_pad(cpos0);
    let cpos = al_wrap((cpos0 + cpad));
    let cacc = xa_push_nops(cpad, nth(2, csst));
    let packed = xa_par_pack_cacc(cacc, 0, None, None);
    vec![
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        sdefs,
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf)
    ]
}

/// Deterministic round-robin bucket distributor for balanced parallel compilation chunks
pub fn xa_air_rr_deal_loop(items: Val, k: Val, nworkers: Val, bmap: Val) -> Val {
    if items.is_none() {
        bmap
    } else {
        let cur = xa_sb_get_val(k, bmap);
        let nbmap = xa_sb_put(k, cons(head(items), cur), bmap);
        let nk = al_wrap((k + 1));
        let nk2 = (if (nk >= nworkers) { 0 } else { nk });
        xa_air_rr_deal_loop(tail(items), nk2, nworkers, nbmap)
    }
}

/// Pack round-robin dealt worker buckets into a vector of parallel compile tasks with disjoint label-ID ranges.
pub fn xa_air_rr_build_chunks_loop(bmap: Val, k: Val, nworkers: Val, id0: Val, id_step: Val, a1: Val, a2: Val, a3: Val, a4: Val, a5: Val, acc: Val) -> Val {
    if (k >= nworkers) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let task = vec![(id0 + ((k + 1) * id_step)), reverse(xa_sb_get_val(k, bmap)), a1, a2, a3, a4, a5];
        xa_air_rr_build_chunks_loop(bmap, al_wrap((k + 1)), nworkers, id0, id_step, a1, a2, a3, a4, a5, cons(task, acc))
    }
}

/// Split a worklist round-robin across `nworkers` parallel compile tasks with non-overlapping label-ID blocks.
pub fn xa_air_split_chunks_rr(items: Val, nworkers: Val, id0: Val, id_step: Val, a1: Val, a2: Val, a3: Val, a4: Val, a5: Val) -> Val {
    let bmap = xa_air_rr_deal_loop(items, 0, nworkers, HashMap::new());
    xa_air_rr_build_chunks_loop(bmap, 0, nworkers, id0, id_step, a1, a2, a3, a4, a5, None)
}

/// Drop bulky `funs`, `tops`, and `typtbl` payloads from `cmod` before cloning it to parallel workers (when profiling is off).
pub fn xa_air_strip_cmod_worker(cmodp: Val, prof: Val) -> Val {
    if prof.is_none() {
        let m1 = xa_cmod_upd(cmodp, _funs, None, _tops, None);
        if xa_cmod_typtbl(m1).is_none() {
            m1
        } else {
            xa_cmod_set_typtbl(m1, None)
        }
    } else {
        cmodp
    }
}

/// Compile AIR-L functions via 8-way `pmap-vec` parallelism when `>= 48` non-sandbox functions exist, else sequentially.
pub fn xa_air_par_compile_fns(funcs: Val, mod_data: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, sst0: Val) -> Val {
    let n_air_fns = xa_list_len(funcs);
    if ((n_air_fns >= 48) && xa_cmod_sandbox_p(cmod).is_none()) {
        let cmodp = xa_cmod_prereg_quote_dm(data_map, xa_air_preintern_data_loop(mod_data, cmod));
        let cmodw = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp));
        let nworkers = 8;
        let id0 = xa_cmod_xcmid(cmodp);
        let tasks = xa_air_split_chunks_rr(funcs, nworkers, id0, 10000000, cmodw, fn_lbl_map, data_map, fast_ra_p, None);
        let res_vec = pmap_vec(xa_air_par_compile_chunk, tasks);
        let pos0 = head(sst0);
        let pad0 = xa_align16_pad(pos0);
        let pos0a = al_wrap((pos0 + pad0));
        let acc0a = xa_push_nops(pad0, nth(2, sst0));
        xa_par_merge_chunks_opts(res_vec, 0, cmodp, 4194304, pos0a, nth(1, sst0), acc0a, xa_cmod_xcmcold(cmodp), xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp), true)
    } else {
        xa_air_compile_fns_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst0)
    }
}

/// Compile one native runtime routine on the live path, retaining any module data it emits.
pub fn xa_air_par_rt_compile_one(form: Val, target_s: Val, sigs: Val, fn_lbl_map: Val, data_map: Val, mod_: Val, target: Val) -> Val {
    let afn = xa_air_rt_lower_routine_sigs(form, target_s, sigs);
    let res = xa_be_x64_compile_fn_with_tgt(
        afn,
        fn_lbl_map,
        data_map,
        mod_,
        None,
        (!xa_cmod_sandbox_p(mod_).is_none()),
        target
    );
    if al_truthy(&(xa_air_err_p(res))) {
        panic!("{}", tail(res));
    } else {
        let payload = tail(res);
        let new_mod = nth(1, payload);
        let ir = head(payload);
        let opt = if al_truthy(&(xa_cmod_sandbox_p(new_mod))) {
            xa_peephole_for_mod(ir, new_mod)
        } else {
            xa_peephole_o2(ir)
        };
        vec![opt, xa_par_reset_code(new_mod), afn]
    }
}

/// Emit one runtime chunk in the original round-robin order, linking the preassembled template of each routine that
/// has one (index from `xa-air-m4b-tmpl-index`). Both paths start routines with alignment directives on a 16-byte
/// boundary, so a single template layout reproduces the live bytes at any chunk position.
pub fn xa_air_par_rt_lower_compile_loop(rforms: Val, target_s: Val, sigs: Val, bclo_tbl: Val, fn_lbl_map: Val, data_map: Val, mod_: Val, sst: Val, sdefs: Val, target: Val, bacc: Val, tmpl: Val) -> Val {
    if rforms.is_none() {
        vec![mod_, sst, sdefs, reverse(bacc)]
    } else {
        let form = head(rforms);
        let start = xa_air_m4b_tmpl_find(tmpl, xa_air_rt_routine_name(form), mod_);
        if start.is_none() {
            let res = xa_air_par_rt_compile_one(form, target_s, sigs, fn_lbl_map, data_map, mod_, target);
            let opt = head(res);
            let sst1 = (if al_truthy(&(xa_air_m4b_tmpl_align_p(opt))) { xa_air_m4b_tmpl_align(sst) } else { sst });
            let nsst = xa_stream_add_fn_ir(opt, 0, sst1);
            let nsdefs = xa_par_collect_str_defs(opt, nth(1, nsst), sdefs);
            let nbacc = if bclo_tbl.is_none() {
                bacc
            } else {
                cons(xa_air_rt_fn_bclo_list(nth(2, res), bclo_tbl), bacc)
            };
            xa_air_par_rt_lower_compile_loop(tail(rforms), target_s, sigs, bclo_tbl, fn_lbl_map, data_map, nth(1, res), nsst, nsdefs, target, nbacc, tmpl)
        } else {
            let res = xa_air_m4b_tmpl_link(tmpl, start, mod_, sst, sdefs);
            xa_air_par_rt_lower_compile_loop(tail(rforms), target_s, sigs, bclo_tbl, fn_lbl_map, data_map, head(res), nth(1, res), nth(2, res), target, (if bclo_tbl.is_none() { bacc } else { cons(nth(3, res), bacc) }), tmpl)
        }
    }
}

/// Parallel worker fusing runtime routine lowering with x86-64 codegen; returns the `xa-air-par-compile-chunk`
/// record plus a 12th element: the chunk's per-routine builtin-closure label lists (nil when not collected).
pub fn xa_air_par_rt_lower_compile_chunk(task: Val) -> Val {
    let base_id = nth(0, task);
    let chunk_rforms = nth(1, task);
    let mod1b = nth(2, task);
    let fn_lbl_map = nth(3, task);
    let data_map = nth(4, task);
    let sigs = nth(5, task);
    let opts = nth(6, task);
    let m0 = xa_cmod_upd(
        mod1b,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    );
    let target = xa_air_ra_target_x64();
    let res = xa_air_par_rt_lower_compile_loop(chunk_rforms, nth(0, opts), sigs, nth(1, opts), fn_lbl_map, data_map, m0, xa_stream_new(0, None), None, target, None, nth(2, opts));
    let mf = nth(0, res);
    let csst = nth(1, res);
    let cpos0 = head(csst);
    let cpad = xa_align16_pad(cpos0);
    let cpos = al_wrap((cpos0 + cpad));
    let cacc = xa_push_nops(cpad, nth(2, csst));
    let packed = xa_par_pack_cacc(cacc, 0, None, None);
    vec![
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        nth(2, res),
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf),
        nth(3, res)
    ]
}

/// Re-interleaves the per-chunk lists (element 11 of each round-robin worker result) back into module order.
pub fn xa_air_rr_unchunk_loop(cvecs: Val, j: Val, n: Val, nworkers: Val, acc: Val) -> Val {
    if (j >= n) {
        reverse(acc)
    } else {
        xa_air_rr_unchunk_loop(cvecs, al_wrap((j + 1)), n, nworkers, cons(al_at(al_at(cvecs, al_mod(j, nworkers)), al_div(j, nworkers)), acc))
    }
}

/// Collects element 11 of every worker result as a vector per chunk (index = round-robin position).
pub fn xa_air_rr_chunk_vecs_loop(res_vec: Val, idx: Val, acc: Val) -> Val {
    if (idx >= res_vec.len()) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_rr_chunk_vecs_loop(res_vec, al_wrap((idx + 1)), cons(xa_air_list_to_vec(nth(11, al_at(res_vec, idx))), acc))
    }
}

/// Scan forward to the next space delimiter (byte 32) or `end` without calling `string-find`.
pub fn xa_comp_tmpl_skip_to_sp(s: Val, i: Val, end: Val) -> Val {
    if ((i >= end) || (al_at(s, i) == 32)) {
        i
    } else {
        xa_comp_tmpl_skip_to_sp(s, al_wrap((i + 1)), end)
    }
}

/// Split line 0 of the template table into a label dictionary vector using inline byte scanning.
pub fn xa_comp_tmpl_words(s: Val, i: Val, end: Val, acc: Val) -> Val {
    if (i >= end) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let j = xa_comp_tmpl_skip_to_sp(s, i, end);
        xa_comp_tmpl_words(s, al_wrap((j + 1)), end, cons((&s[i..j] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    }
}

/// Decode the final 0..7 bytes `[i, j)` of a template base64 code run, enforcing identical corruption checks.
pub fn xa_comp_tmpl_run_tail(lut: Val, s: Val, i: Val, j: Val, acc: Val) -> Val {
    let nc = al_wrap((j - i));
    if (nc == 0) {
        cons(0, acc)
    } else {
        let nb = (al_wrap((nc * 3)) >> 2);
        let w = xa_air_m4b_tmpl_wpart(lut, s, i, j, 0, 0);
        if ((nb == (al_wrap((al_wrap((nc - 1)) * 3)) >> 2)) ||
            (w >= al_wrap((1 << (al_wrap((nb * 8)) & 63))))) {
            xa_air_m4b_tmpl_corrupt()
        } else {
            cons(nb, cons((al_wrap((nb << 56)) | w), acc))
        }
    }
}

/// Single-pass base64 code-run decoder consuming 8 chars per step directly from `s` without pre-scanning for space.
pub fn xa_comp_tmpl_run_direct(lut: Val, s: Val, i: Val, end: Val, pos: Val, acc: Val) -> Val {
    if (al_wrap((i + 8)) <= end) {
        let v0 = al_at(lut, al_at(s, i));
        let v1 = al_at(lut, al_at(s, al_wrap((i + 1))));
        let v2 = al_at(lut, al_at(s, al_wrap((i + 2))));
        let v3 = al_at(lut, al_at(s, al_wrap((i + 3))));
        let v4 = al_at(lut, al_at(s, al_wrap((i + 4))));
        let v5 = al_at(lut, al_at(s, al_wrap((i + 5))));
        let v6 = al_at(lut, al_at(s, al_wrap((i + 6))));
        let v7 = al_at(lut, al_at(s, al_wrap((i + 7))));
        if ((v0 | (v1 | (v2 | (v3 | (v4 | (v5 | (v6 | v7))))))) <= 63) {
            let w = (432345564227567616 | (v0 | (al_wrap((v1 << 6)) | (al_wrap((v2 << 12)) | (al_wrap((v3 << 18)) | (al_wrap((v4 << 24)) | (al_wrap((v5 << 30)) | (al_wrap((v6 << 36)) | al_wrap((v7 << 42))))))))));
            xa_comp_tmpl_run_direct(lut, s, al_wrap((i + 8)), end, al_wrap((pos + 6)), cons(w, acc))
        } else {
            let j = xa_comp_tmpl_skip_to_sp(s, i, al_wrap((i + 8)));
            let rt = xa_comp_tmpl_run_tail(lut, s, i, j, acc);
            vec![al_wrap((j + 1)), al_wrap((pos + head(rt))), tail(rt)]
        }
    } else {
        let j = xa_comp_tmpl_skip_to_sp(s, i, end);
        let rt = xa_comp_tmpl_run_tail(lut, s, i, j, acc);
        vec![al_wrap((j + 1)), al_wrap((pos + head(rt))), tail(rt)]
    }
}

/// Decode line 1 reusable pool pieces in a single pass per piece into `(byte-len . fwd-words-list)` entries.
pub fn xa_comp_tmpl_pieces(lut: Val, s: Val, i: Val, end: Val, acc: Val) -> Val {
    if (i >= end) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let r = xa_comp_tmpl_run_direct(lut, s, i, end, 0, None);
        xa_comp_tmpl_pieces(lut, s, nth(0, r), end, cons(cons(nth(1, r), reverse(nth(2, r))), acc))
    }
}

/// Fast drop-in replacement for `xa-air-m4b-tmpl-shard` returning the identical 4-element shard sub-index.
pub fn xa_comp_tmpl_shard(lut: Val, text: Val, shard: Val, o1: Val, o2: Val) -> Val {
    let n = text.len();
    if (n == 0) {
        vec![vec![text, vec![], vec![], -1], o1, o2]
    } else {
        let e1 = string_find(text, "\n", 0);
        let e2 = (if (e1 < 0) { -1 } else { string_find(text, "\n", al_wrap((e1 + 1))) });
        if ((e2 < 0) || (!(al_at(text, al_wrap((n - 1))) == 10))) {
            xa_air_m4b_tmpl_corrupt()
        } else {
            let lk = xa_air_m4b_tmpl_link_at(text, al_wrap((e2 + 1)), n);
            let r0 = (if (lk < 0) { al_wrap((e2 + 1)) } else { al_wrap((string_find(text, "\n", lk) + 1)) });
            let dict_2 = xa_comp_tmpl_words(text, 0, e1, None);
            let recs = xa_air_m4b_tmpl_records(lut, text, r0, n, dict_2, shard, o1, o2);
            vec![
                vec![text, dict_2, xa_comp_tmpl_pieces(lut, text, al_wrap((e1 + 1)), e2, None), lk],
                head(recs),
                tail(recs)
            ]
        }
    }
}

/// Parse the shard tables in order with the single-pass decoders, numbering them as the record starts encode them.
pub fn xa_comp_tmpl_index_loop(lut: Val, texts: Val, shard: Val, subs: Val, o1: Val, o2: Val) -> Val {
    if texts.is_none() {
        vec![xa_air_list_to_vec(reverse(subs)), None, None, o1, lut, o2]
    } else if (shard >= xa_air_m4b_tmpl_max_shards()) {
        xa_air_m4b_tmpl_corrupt()
    } else {
        let r = xa_comp_tmpl_shard(lut, head(texts), shard, o1, o2);
        xa_comp_tmpl_index_loop(lut, tail(texts), al_wrap((shard + 1)), cons(head(r), subs), nth(1, r), nth(2, r))
    }
}

/// Fast drop-in replacement for `xa-air-m4b-tmpl-index` returning the identical 6-element template index vector.
pub fn xa_comp_tmpl_index(texts: Val) -> Val {
    xa_comp_tmpl_index_loop(xa_air_m4b_tmpl_lut(255, None), texts, 0, None, HashMap::new(), HashMap::new())
}

/// Fast template string-label definition decoder appending `(label . addr)` directly to `sdefs` (workers do not use `gtbl`).
pub fn xa_comp_tmpl_defs(lut: Val, s: Val, i: Val, end: Val, dict_2: Val, labels: Val, pos: Val, sdefs: Val) -> Val {
    if ((i >= end) || (!(al_at(s, i) == 33))) {
        cons(i, sdefs)
    } else if (al_wrap((i + 3)) > end) {
        xa_air_m4b_tmpl_corrupt()
    } else {
        let j = xa_comp_tmpl_skip_to_sp(s, al_wrap((i + 3)), end);
        let g = al_at(dict_2, xa_air_m4b_tmpl_idx(lut, s, al_wrap((i + 1))));
        let label = if labels.is_none() {
            g
        } else {
            {
                let h = xa_sb_get_val(g, labels);
                if h.is_none() {
                    g
                } else {
                    h
                }
            }
        };
        let addr = al_wrap((pos + xa_air_m4b_tmpl_num(s, al_wrap((i + 3)), j)));
        xa_comp_tmpl_defs(lut, s, al_wrap((j + 1)), end, dict_2, labels, pos, cons(cons(label, addr), sdefs))
    }
}

/// Fast template code decoder handling fixed-width `@XX`/`#XX` tokens and single-pass base64 runs with zero `string-find` calls.
pub fn xa_comp_tmpl_code(lut: Val, s: Val, i: Val, end: Val, sdict: Val, pieces: Val, pos: Val, labels: Val, acc: Val) -> Val {
    if (i >= end) {
        cons(pos, acc)
    } else {
        let c = al_at(s, i);
        if (c == 64) {
            let j = al_wrap((i + 3));
            if ((j <= end) && ((j == end) || (al_at(s, j) == 32))) {
                let g = al_at(sdict, xa_air_m4b_tmpl_idx(lut, s, al_wrap((i + 1))));
                let label = if labels.is_none() {
                    g
                } else {
                    {
                        let h = xa_sb_get_val(g, labels);
                        if h.is_none() {
                            g
                        } else {
                            h
                        }
                    }
                };
                let next = al_wrap((pos + 4));
                xa_comp_tmpl_code(lut, s, al_wrap((j + 1)), end, sdict, pieces, next, labels, cons(cons(label, next), acc))
            } else {
                xa_air_m4b_tmpl_corrupt()
            }
        } else if (c == 35) {
            let j = al_wrap((i + 3));
            if ((j <= end) && ((j == end) || (al_at(s, j) == 32))) {
                let piece = al_at(pieces, xa_air_m4b_tmpl_idx(lut, s, al_wrap((i + 1))));
                xa_comp_tmpl_code(lut, s, al_wrap((j + 1)), end, sdict, pieces, al_wrap((pos + head(piece))), labels, xa_rev_prepend(tail(piece), acc))
            } else {
                xa_air_m4b_tmpl_corrupt()
            }
        } else {
            let r = xa_comp_tmpl_run_direct(lut, s, i, end, pos, acc);
            xa_comp_tmpl_code(lut, s, nth(0, r), end, sdict, pieces, nth(1, r), labels, nth(2, r))
        }
    }
}

/// Fast bit-identical template linker for RT chunks, threading `cur-id`, `pos`, and `acc` directly without dead `gtbl` updates.
pub fn xa_comp_tmpl_link_fast(index: Val, start: Val, cur_id: Val, mod_: Val, pos: Val, acc: Val, sdefs: Val) -> Val {
    let sub = al_at(al_at(index, 0), (start & 15));
    let s = al_at(sub, 0);
    let dict_2 = al_at(sub, 1);
    let pieces = al_at(sub, 2);
    let lut = al_at(index, 4);
    let off = (start >> 4);
    let end = string_find(s, "\n", off);
    let h = al_wrap((off + 3));
    let hend = xa_comp_tmpl_skip_to_sp(s, h, end);
    let kind = al_at(s, h);
    let i0 = xa_air_m4b_tmpl_skip_deps(s, al_wrap((hend + 1)), end);
    let c0 = (if (i0 < end) { al_at(s, i0) } else { 0 });
    let has_ev = ((c0 == 36) || ((c0 == 39) || (c0 == 38)));
    let ev = if al_truthy(&(has_ev)) {
        xa_air_m4b_tmpl_events(lut, s, i0, end, dict_2, 1, xa_air_m4b_cmod_set_id(mod_, cur_id), None)
    } else {
        None
    };
    let i1 = (if al_truthy(&(has_ev)) { head(ev) } else { i0 });
    let m0 = (if al_truthy(&(has_ev)) { nth(1, ev) } else { mod_ });
    let id1 = (if al_truthy(&(has_ev)) { xa_cmod_xcmid(m0) } else { cur_id });
    let labels = (if al_truthy(&(has_ev)) { nth(2, ev) } else { None });
    let next_id = (if al_truthy(&(has_ev)) { nth(3, ev) } else { 1 });
    let has_bc = ((i1 < end) && (al_at(s, i1) == 37));
    let bc = (if al_truthy(&(has_bc)) { xa_air_m4b_tmpl_bclos(lut, s, i1, end, dict_2, None) } else { None });
    let i2 = (if al_truthy(&(has_bc)) { head(bc) } else { i1 });
    let bclos = (if al_truthy(&(has_bc)) { tail(bc) } else { None });
    let pad = (if (kind == 65) { xa_align16_pad(pos) } else { (if (kind == 85) { 0 } else { xa_air_m4b_tmpl_corrupt() }) });
    let pos1 = al_wrap((pos + pad));
    let acc1 = (if (pad == 0) { acc } else { xa_push_nops_raw(pad, acc) });
    let df = xa_comp_tmpl_defs(lut, s, i2, end, dict_2, labels, pos1, sdefs);
    let i3 = head(df);
    let has_dt = ((i3 < end) && (al_at(s, i3) == 46));
    let dt = if al_truthy(&(has_dt)) {
        xa_air_m4b_tmpl_data(lut, s, i3, end, dict_2, labels, m0)
    } else {
        None
    };
    let i4 = (if al_truthy(&(has_dt)) { head(dt) } else { i3 });
    let m1 = (if al_truthy(&(has_dt)) { tail(dt) } else { m0 });
    let code = xa_comp_tmpl_code(lut, s, i4, end, dict_2, pieces, pos1, labels, acc1);
    let gap = al_wrap((xa_air_m4b_tmpl_num(s, al_wrap((h + 1)), hend) - next_id));
    if (gap < 0) {
        xa_air_m4b_tmpl_corrupt()
    } else {
        vec![al_wrap((id1 + gap)), m1, head(code), tail(code), tail(df), bclos]
    }
}

/// Insert every alternate entry-point symbol from an `(entry name ...)` attribute into `acc`.
pub fn xa_comp_rt_reg_entry_key_names(names: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        xa_comp_rt_reg_entry_key_names(tail(names), xa_sb_put(head(names).to_string(), true, acc))
    }
}

/// Record alternate `(entry name ...)` labels from routine attributes as `name -> t` keys without allocating descriptor tuples.
pub fn xa_comp_rt_reg_alias_keys(attrs: Val, acc: Val) -> Val {
    if attrs.is_none() {
        acc
    } else {
        let it = head(attrs);
        if (pairp(it) && (head(it).to_string() == "entry")) {
            xa_comp_rt_reg_alias_keys(tail(attrs), xa_comp_rt_reg_entry_key_names(tail(it), acc))
        } else {
            xa_comp_rt_reg_alias_keys(tail(attrs), acc)
        }
    }
}

/// Single-pass walk over `xa-air-rt-full-merged-forms` extracting `(data rforms key-map)` without scanning `sigs` or arities.
pub fn xa_comp_rt_full_fast_loop(forms: Val, data_rev: Val, rforms_rev: Val, key_m: Val) -> Val {
    if forms.is_none() {
        vec![reverse(data_rev), reverse(rforms_rev), xa_air_rt_add_tramp_lbls(key_m)]
    } else {
        let f = head(forms);
        if (pairp(f) && (xa_air_rt_kw_str(head(f)) == "data")) {
            let dr = xa_air_parse_data(f);
            if al_truthy(&(xa_air_err_p(dr))) {
                panic!("{}", tail(dr));
            } else {
                xa_comp_rt_full_fast_loop(tail(forms), cons(tail(dr), data_rev), rforms_rev, key_m)
            }
        } else if (pairp(f) && (xa_air_rt_kw_str(head(f)) == "routine")) {
            let hdr = xa_air_rt_parse_routine_hdr(f);
            let nm = nth(0, hdr);
            let km1 = xa_comp_rt_reg_alias_keys(nth(3, hdr), xa_sb_put(nm, true, key_m));
            xa_comp_rt_full_fast_loop(tail(forms), data_rev, cons(f, rforms_rev), km1)
        } else {
            panic!("{}", "xa-air-rt: unknown module form");
        }
    }
}

/// Fast replacement for `xa-air-rt-full-raw-and-lbl-map` returning `(data rforms nil key-map)` in one pass (sigs lazy).
pub fn xa_comp_rt_full_fast() -> Val {
    let r = xa_comp_rt_full_fast_loop(xa_air_rt_full_merged_forms(), None, None, HashMap::new());
    vec![nth(0, r), nth(1, r), None, nth(2, r)]
}

/// Resolve every routine (a raw form, or the name a template-selected runtime carries) to its template byte offset;
/// returns nil if any routine lacks a template.
pub fn xa_comp_rt_tmpl_starts(rforms: Val, tmpl: Val, mod_: Val, acc: Val) -> Val {
    if rforms.is_none() {
        reverse(acc)
    } else {
        let f = head(rforms);
        let st = xa_air_m4b_tmpl_find(tmpl, (if stringp(f) { f } else { xa_air_rt_routine_name(f) }), mod_);
        if st.is_none() {
            None
        } else {
            xa_comp_rt_tmpl_starts(tail(rforms), tmpl, mod_, cons(st, acc))
        }
    }
}

/// Link one slice of pre-resolved template start offsets into `(mod (pos nil acc) sdefs bclos)` without dead `gtbl` work.
pub fn xa_comp_rt_tmpl_chunk_loop(starts: Val, cur_id: Val, mod_: Val, pos: Val, acc: Val, sdefs: Val, collect_bc_p: Val, bacc: Val, tmpl: Val) -> Val {
    if starts.is_none() {
        vec![
            xa_air_m4b_cmod_set_id(mod_, cur_id),
            vec![pos, None, acc],
            sdefs,
            (if al_truthy(&(collect_bc_p)) { reverse(bacc) } else { None })
        ]
    } else {
        let res = xa_comp_tmpl_link_fast(tmpl, head(starts), cur_id, mod_, pos, acc, sdefs);
        xa_comp_rt_tmpl_chunk_loop(tail(starts), nth(0, res), nth(1, res), nth(2, res), nth(3, res), nth(4, res), collect_bc_p, (if al_truthy(&(collect_bc_p)) { cons(nth(5, res), bacc) } else { bacc }), tmpl)
    }
}

/// Lean parallel worker linking a chunk of pre-resolved runtime template offsets into a packed 12-element chunk record.
pub fn xa_comp_rt_par_tmpl_chunk(task: Val) -> Val {
    let base_id = nth(0, task);
    let chunk_starts = nth(1, task);
    let mod1b = nth(2, task);
    let tmpl = nth(3, task);
    let collect_bc_p = nth(4, task);
    let m0 = xa_cmod_upd(
        mod1b,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    );
    let res = xa_comp_rt_tmpl_chunk_loop(chunk_starts, base_id, m0, 0, None, None, collect_bc_p, None, tmpl);
    let mf = nth(0, res);
    let csst = nth(1, res);
    let cpos0 = head(csst);
    let cpad = xa_align16_pad(cpos0);
    let cpos = al_wrap((cpos0 + cpad));
    let cacc = xa_push_nops(cpad, nth(2, csst));
    let packed = xa_par_pack_cacc(cacc, 0, None, None);
    vec![
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        nth(2, res),
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf),
        nth(3, res)
    ]
}

/// Build a vector of lean template-only RT worker tasks from round-robin buckets of start offsets.
pub fn xa_comp_rt_build_tmpl_tasks(bmap: Val, k: Val, nworkers: Val, id0: Val, id_step: Val, cmodw: Val, tmpl: Val, collect_bc_p: Val, acc: Val) -> Val {
    if (k >= nworkers) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let task = vec![(id0 + ((k + 1) * id_step)), reverse(xa_sb_get_val(k, bmap)), cmodw, tmpl, collect_bc_p];
        xa_comp_rt_build_tmpl_tasks(bmap, al_wrap((k + 1)), nworkers, id0, id_step, cmodw, tmpl, collect_bc_p, cons(task, acc))
    }
}

/// Lower raw runtime routines and compile them like `xa-air-par-compile-fns` (identical code, IDs and chunking),
/// preferring fast template-only workers when every routine hits the template table and falling back lazily otherwise.
/// `rforms` holds raw forms or, from the template-only selection, routine names (mapped back to forms before lowering).
/// Returns (cmod sst per-routine-bclo-lists-in-module-order); the lists are nil when `bclo-tbl` is nil.
pub fn xa_air_par_lower_compile_rt(rforms: Val, target_s: Val, sigs: Val, bclo_tbl: Val, mod_data: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, sst0: Val, tmpl: Val) -> Val {
    let n = xa_list_len(rforms);
    if ((n >= 48) && xa_cmod_sandbox_p(cmod).is_none()) {
        let cmodp = xa_air_preintern_data_loop(mod_data, cmod);
        let cmodw = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp));
        let nworkers = 8;
        let id0 = xa_cmod_xcmid(cmodp);
        let starts = xa_comp_rt_tmpl_starts(rforms, tmpl, cmodp, None);
        let res_vec = if (!starts.is_none()) {
            {
                let bmap = xa_air_rr_deal_loop(starts, 0, nworkers, HashMap::new());
                let tasks = xa_comp_rt_build_tmpl_tasks(bmap, 0, nworkers, id0, 10000000, cmodw, tmpl, (!bclo_tbl.is_none()), None);
                pmap_vec(xa_comp_rt_par_tmpl_chunk, tasks)
            }
        } else {
            {
                let full_forms = xa_air_rt_full_merged_forms();
                let sigs1 = if sigs.is_none() {
                    xa_air_rt_scan_mod_sigs(full_forms, xa_air_rt_default_sigs())
                } else {
                    sigs
                };
                let flm1 = if sigs.is_none() {
                    xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(full_forms, HashMap::new()))
                } else {
                    fn_lbl_map
                };
                let dm1 = if data_map.is_none() {
                    xa_be_x64_build_data_map_loop(mod_data, HashMap::new())
                } else {
                    data_map
                };
                let tasks = xa_air_split_chunks_rr(xa_air_rt_named_forms(rforms), nworkers, id0, 10000000, cmodw, flm1, dm1, sigs1, vec![target_s, bclo_tbl, tmpl]);
                pmap_vec(xa_air_par_rt_lower_compile_chunk, tasks)
            }
        };
        let pos0 = head(sst0);
        let pad0 = xa_align16_pad(pos0);
        let pos0a = al_wrap((pos0 + pad0));
        let acc0a = xa_push_nops(pad0, nth(2, sst0));
        let mpr = xa_par_merge_chunks_opts(res_vec, 0, cmodp, 4194304, pos0a, nth(1, sst0), acc0a, xa_cmod_xcmcold(cmodp), xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp), true);
        vec![
            head(mpr),
            tail(mpr),
            if bclo_tbl.is_none() {
                None
            } else {
                xa_air_rr_unchunk_loop(xa_air_rr_chunk_vecs_loop(res_vec, 0, None), 0, n, nworkers, None)
            }
        ]
    } else {
        let full_forms = (if sigs.is_none() { xa_air_rt_full_merged_forms() } else { None });
        let sigs1 = if sigs.is_none() {
            xa_air_rt_scan_mod_sigs(full_forms, xa_air_rt_default_sigs())
        } else {
            sigs
        };
        let flm1 = if sigs.is_none() {
            xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(full_forms, HashMap::new()))
        } else {
            fn_lbl_map
        };
        let dm1 = if data_map.is_none() {
            xa_be_x64_build_data_map_loop(mod_data, HashMap::new())
        } else {
            data_map
        };
        let fns = xa_air_rt_lower_routines(xa_air_rt_named_forms(rforms), target_s, sigs1);
        let cpr = xa_air_compile_fns_loop(fns, flm1, dm1, cmod, None, sst0);
        vec![
            head(cpr),
            tail(cpr),
            (if bclo_tbl.is_none() { None } else { xa_air_rt_fns_bclo_lists(fns, bclo_tbl, None) })
        ]
    }
}

/// Run AIR-H opt, optional AIR-H verification, H-to-L lowering, and AIR-L opt over one chunk of functions.
pub fn xa_air_par_vhl_list(fns: Val, data_kinds: Val, vctx: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        let afn1 = xa_air_opt_h_fn(head(fns));
        let _vr1 = if vctx.is_none() {
            None
        } else {
            {
                let vr = xa_air_v_verify_fn_opts(afn1, nth(0, vctx), nth(1, vctx), nth(2, vctx), None);
                if head(vr).is_none() {
                    panic!("{}", xa_air_drv_join_errs(nth(1, vr), ""));
                } else {
                    None
                }
            }
        };
        let afn2 = xa_air_h2l_fn_with_data(afn1, data_kinds);
        let afn3 = xa_air_opt_l_fn(afn2);
        xa_air_par_vhl_list(tail(fns), data_kinds, vctx, cons(afn3, acc))
    }
}

/// Partition `items` evenly across `nworkers` tasks with disjoint base IDs for `pmap-vec` execution.
pub fn xa_air_split_chunks_loop(items: Val, k: Val, nworkers: Val, q: Val, r: Val, id0: Val, id_step: Val, a1: Val, a2: Val, a3: Val, a4: Val, a5: Val, acc: Val) -> Val {
    if (k >= nworkers) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ck = (q + (if (k < r) { 1 } else { 0 }));
        let pr = xa_take_drop(items, ck, None);
        let task = vec![(id0 + ((k + 1) * id_step)), head(pr), a1, a2, a3, a4, a5];
        xa_air_split_chunks_loop(tail(pr), (k + 1), nworkers, q, r, id0, id_step, a1, a2, a3, a4, a5, cons(task, acc))
    }
}

/// Parallel worker lowering one slice of scanned top-level definitions into AIR-H functions and module data.
pub fn xa_air_par_lower_chunk(task: Val) -> Val {
    let base_did = nth(0, task);
    let chunk_defs = nth(1, task);
    let fn_sigs = nth(2, task);
    let top_fn = nth(3, task);
    let pure_clo_p = nth(4, task);
    let st0 = xa_air_l_mk_st(fn_sigs, HashMap::new(), None, base_did);
    let st0a = xa_air_l_st_set_opts(st0, pure_clo_p, None, None, top_fn);
    xa_air_l_lower_defs_loop(chunk_defs, st0a, None)
}

/// Merge parallel lowering worker results into flat `(funcs . data)` lists, propagating any worker error.
pub fn xa_air_merge_lower_chunks(res_vec: Val, idx: Val, facc_rev: Val, dacc_rev: Val) -> Val {
    if (idx >= res_vec.len()) {
        cons(reverse(facc_rev), reverse(dacc_rev))
    } else {
        let cr = al_at(res_vec, idx);
        if al_truthy(&(xa_air_err_p(cr))) {
            panic!("{}", tail(cr));
        } else {
            let payload = tail(cr);
            xa_air_merge_lower_chunks(res_vec, al_wrap((idx + 1)), xa_rev_prepend(head(payload), facc_rev), xa_rev_prepend(tail(payload), dacc_rev))
        }
    }
}

/// Predicate recognizing the synthetic `top-fn` or its non-user-defined lifted lambdas so they emit after `xa_init_program`.
pub fn xa_air_top_fn_p(fname: Val, top_fn: Val, funs: Val) -> Val {
    if (fname == top_fn) {
        true
    } else {
        if (xa_sb_get(fname, funs)).is_none() {
            {
                let pfx = concat("__air_lam_", concat(top_fn, "_"));
                let pl = pfx.len();
                (
                    (fname.len() >= pl) &&
                    ((&fname[0..pl] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == pfx)
                )
            }
        } else {
            None
        }
    }
}

/// Partition lowered AIR functions into `(non-top . top)` lists so top-level init code sits past `xa_init_program`.
pub fn xa_air_split_top_fn(funcs: Val, top_fn: Val, funs: Val, non_acc: Val, top_acc: Val) -> Val {
    if funcs.is_none() {
        cons(reverse(non_acc), reverse(top_acc))
    } else {
        let afn = head(funcs);
        if al_truthy(&(xa_air_top_fn_p(xa_air_fn_name(afn), top_fn, funs))) {
            xa_air_split_top_fn(tail(funcs), top_fn, funs, non_acc, cons(afn, top_acc))
        } else {
            xa_air_split_top_fn(tail(funcs), top_fn, funs, cons(afn, non_acc), top_acc)
        }
    }
}

/// Partition scanned user def records into `(non-top . top)` for fused parallel AIR compilation.
pub fn xa_air_split_top_defs(defs: Val, top_fn: Val, non_acc: Val, top_acc: Val) -> Val {
    if defs.is_none() {
        cons(reverse(non_acc), reverse(top_acc))
    } else {
        let d = head(defs);
        if (nth(0, d) == top_fn) {
            xa_air_split_top_defs(tail(defs), top_fn, non_acc, cons(d, top_acc))
        } else {
            xa_air_split_top_defs(tail(defs), top_fn, cons(d, non_acc), top_acc)
        }
    }
}

/// Compile separated top-init AIR functions to peepholed x86-64 IR while accumulating their interned constants in `cmod`.
pub fn xa_air_compile_top_irs(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, acc: Val) -> Val {
    if funcs.is_none() {
        cons(cmod, reverse(acc))
    } else {
        let res = xa_be_x64_compile_fn_opts(
            head(funcs),
            fn_lbl_map,
            data_map,
            cmod,
            fast_ra_p,
            (!xa_cmod_sandbox_p(cmod).is_none())
        );
        if al_truthy(&(xa_air_err_p(res))) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let ir_list = nth(0, payload);
            let new_cmod = nth(1, payload);
            xa_air_compile_top_irs(tail(funcs), fn_lbl_map, data_map, xa_cmod_upd(new_cmod, _code, None), fast_ra_p, cons(xa_peephole_for_mod(ir_list, new_cmod), acc))
        }
    }
}

/// Stream a list of compiled x86-64 IR functions into the ELF stream state `sst`.
pub fn xa_air_stream_irs(irs: Val, sst: Val) -> Val {
    if irs.is_none() {
        sst
    } else {
        xa_air_stream_irs(tail(irs), xa_stream_add_fn_ir(head(irs), 4194304, sst))
    }
}

/// Merge a fused worker chunk's interned symbols, strings, bigints, quotes, and cold/data items into `mod`.
pub fn xa_air_merge_chunk_cmod(cres: Val, mod_: Val) -> Val {
    let csyms = nth(6, cres);
    let cstrs = nth(7, cres);
    let cbigs = nth(8, cres);
    xa_cmod_upd(
        mod_,
        _code,
        None,
        _cold,
        xa_append_fast(nth(5, cres), xa_cmod_xcmcold(mod_)),
        _id,
        (xa_cmod_xcmid(mod_) + 10000000),
        _syms,
        xa_par_merge_intern_map(csyms, xa_cmod_xcmsyms(mod_)),
        _symord,
        xa_append_fast(csyms, xa_cmod_xcmsymord(mod_)),
        _strs,
        xa_par_merge_intern_map(cstrs, xa_cmod_xcmstrs(mod_)),
        _strord,
        xa_append_fast(cstrs, xa_cmod_xcmstrord(mod_)),
        _bigs,
        xa_par_merge_intern_map(cbigs, xa_cmod_xcmbigs(mod_)),
        _bigord,
        xa_append_fast(cbigs, xa_cmod_xcmbigord(mod_)),
        _quos,
        xa_append_fast(nth(9, cres), xa_cmod_xcmquos(mod_)),
        _data,
        xa_append_fast(nth(10, cres), xa_cmod_xcmdata(mod_))
    )
}

/// Append a compiled worker chunk's aligned machine bytes and shifted symbol definitions onto `sst`.
pub fn xa_air_append_chunk_code(cres: Val, vbase: Val, sst: Val) -> Val {
    let pos0 = head(sst);
    let pad0 = xa_align16_pad(pos0);
    let pos0a = al_wrap((pos0 + pad0));
    let acc0a = xa_push_nops(pad0, nth(2, sst));
    let cpos = nth(0, cres);
    let plen = nth(1, cres);
    let pvec = nth(2, cres);
    let rels = nth(3, cres);
    let sdefs = nth(4, cres);
    let cvbase = al_wrap((vbase + pos0a));
    let gtbl1 = xa_par_shift_defs(sdefs, cvbase, nth(1, sst));
    let acc1 = (if (plen == 0) { acc0a } else { cons(vec![pvec, plen, rels, cvbase], acc0a) });
    vec![al_wrap((pos0a + cpos)), gtbl1, acc1]
}

/// Compile forms through the AIR AArch64 backend with full flags plus `--profile`, `--check-contracts`, and `--trace`.
// !caps: (!jit !io !try)
pub fn xa_compile_air_a64_to_elf_full_prof(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val) -> Val {
    xa_be_a64_build_elf_from_air_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn)
}

/// Compile forms through the AIR AArch64 backend into an AArch64 ELF64 binary with full option flags.
// !caps: (!jit !io !try)
pub fn xa_compile_air_a64_to_elf_full(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val) -> Val {
    xa_be_a64_build_elf_from_air(forms, caps_str, shk, pure, o2)
}

/// Compile forms through the AIR AArch64 backend into a packed AArch64 ELF64 binary.
// !caps: (!jit !io !try)
pub fn xa_compile_air_a64_to_elf_packed(forms: Val) -> Val {
    xa_be_a64_compile_elf_packed(forms)
}

/// Compile forms at `-O2` through the AIR AArch64 backend into a packed shaken AArch64 ELF64 binary.
// !caps: (!jit !io !try)
pub fn xa_compile_air_a64_to_elf_o2(forms: Val) -> Val {
    xa_compile_air_a64_to_elf_full(forms, "all", true, true, true)
}

/// Compile forms through the AIR AArch64 backend and serialize the ELF64 binary to hex.
// !caps: (!jit !io !try)
pub fn xa_compile_air_a64_to_elf(forms: Val) -> Val {
    let packed = xa_compile_air_a64_to_elf_packed(forms);
    xa_chunks_to_hex_loop(tail(packed), None)
}

/// Emit an 8-byte-aligned tagged static heap string object (header tag 16) for M4b runtime diagnostic messages.
pub fn xa_air_m4b_data_tstr(lbl: Val, sval: Val, acc: Val) -> Val {
    let slen = sval.len();
    let rawlen = (17 + slen);
    let pad8 = xa_align8_pad(rawlen);
    let aligned = (rawlen + pad8);
    let hdr = ((aligned * 256) + 16);
    let zpad = (1 + pad8);
    xa_asm(acc, align8(), label(lbl), quad_data(hdr), quad_data(slen), ascii(sval), zero_bytes(zpad))
}

/// Emit static builtin closure objects (`rt_clo_*`) referenced by the program or runtime in M4b `.data`.
pub fn xa_air_m4b_data_bclos(refs: Val, tbl: Val, acc: Val) -> Val {
    if refs.is_none() {
        acc
    } else {
        let clbl = head(refs);
        let hit = xa_sb_get(clbl, tbl);
        if hit.is_none() {
            xa_air_m4b_data_bclos(tail(refs), tbl, acc)
        } else {
            let spec = tail(hit);
            let flbl = nth(0, spec);
            let arity = nth(1, spec);
            xa_air_m4b_data_bclos(tail(refs), tbl, xa_rt_data_bclo(clbl, flbl, arity, acc))
        }
    }
}

/// Emit a labeled zero-initialized byte block of size `n` in M4b `.data`.
pub fn xa_air_m4b_data_z(lbl: Val, n: Val, acc: Val) -> Val {
    xa_asm(acc, label(lbl), zero_bytes(n))
}

/// Emit all mutable runtime global scalars, spinlocks, actor/pool/networking state, and CLI option slots for M4b.
pub fn xa_air_m4b_rt_data_scalars(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_rt_data_q("rt_cli_argc", 0, __th_1);
    let __th_3 = xa_rt_data_q("rt_cli_argv", 0, __th_2);
    let __th_4 = xa_rt_data_q("rt_cli_envp", 0, __th_3);
    let __th_5 = xa_rt_data_q("rt_main_stk_limit", 0, __th_4);
    let __th_6 = xa_rt_data_q("rt_const_frozen", 0, __th_5);
    let __th_7 = xa_rt_data_q("rt_perm_lock", 0, __th_6);
    let __th_8 = xa_rt_data_q("rt_perm_ptr", 0, __th_7);
    let __th_9 = xa_rt_data_q("rt_perm_end", 0, __th_8);
    let __th_10 = xa_rt_data_q("rt_sym_lock", 0, __th_9);
    let __th_11 = xa_rt_data_q("rt_hash_seed", 0, __th_10);
    let __th_12 = xa_rt_data_q("rt_semi_size", 33554432, __th_11);
    let __th_13 = xa_rt_data_q("rt_multicore_active", 0, __th_12);
    let __th_14 = xa_rt_data_q("rt_weak_swept", 0, __th_13);
    let __th_15 = xa_rt_data_q("rt_node_id", 0, __th_14);
    let __th_16 = xa_rt_data_q("rt_next_local_id", 2, __th_15);
    let __th_17 = xa_rt_data_q("rt_actor_lock", 0, __th_16);
    let __th_18 = xa_rt_data_q("rt_mon_fl_lock", 0, __th_17);
    let __th_19 = xa_rt_data_q("rt_mon_freelist", 0, __th_18);
    let __th_20 = xa_rt_data_q("rt_msg_slab_lock", 0, __th_19);
    let __th_21 = xa_rt_data_q("rt_msg_slab_head", 0, __th_20);
    let __th_22 = xa_rt_data_q("rt_msg_slab_cnt", 0, __th_21);
    let __th_23 = xa_rt_data_q("rt_xf_blk_lock", 0, __th_22);
    let __th_24 = xa_air_m4b_data_z("rt_xf_blk_head", 40, __th_23);
    let __th_25 = xa_air_m4b_data_z("rt_xf_blk_cnt", 40, __th_24);
    let __th_26 = xa_rt_data_q("rt_dead_thr_lock", 0, __th_25);
    let __th_27 = xa_rt_data_q("rt_dead_thr_head", 0, __th_26);
    let __th_28 = xa_rt_data_q("rt_pool_lock", 0, __th_27);
    let __th_29 = xa_rt_data_q("rt_pool_inited", 0, __th_28);
    let __th_30 = xa_rt_data_q("rt_pool_nworkers", 0, __th_29);
    let __th_31 = xa_rt_data_q("rt_pool_wake_seq", 0, __th_30);
    let __th_32 = xa_rt_data_q("rt_pool_l0_lock", 0, __th_31);
    let __th_33 = xa_rt_data_q("rt_pool_l0_job", 0, __th_32);
    let __th_34 = xa_rt_data_q("rt_pool_l0_gen", 0, __th_33);
    let __th_35 = xa_rt_data_q("rt_pool_l0_done", 0, __th_34);
    let __th_36 = xa_rt_data_q("rt_pool_l0_scratch", 0, __th_35);
    let __th_37 = xa_rt_data_q("rt_pool_l1_lock", 0, __th_36);
    let __th_38 = xa_rt_data_q("rt_pool_l1_job", 0, __th_37);
    let __th_39 = xa_rt_data_q("rt_pool_l1_done", 0, __th_38);
    let __th_40 = xa_rt_data_q("rt_pool_l1_helpers", 0, __th_39);
    let __th_41 = xa_rt_data_q("rt_pool_fut_lock", 0, __th_40);
    let __th_42 = xa_rt_data_q("rt_pool_fut_ring", 0, __th_41);
    let __th_43 = xa_rt_data_q("rt_pool_fut_head", 0, __th_42);
    let __th_44 = xa_rt_data_q("rt_pool_fut_tail", 0, __th_43);
    let __th_45 = xa_rt_data_q("rt_peer_lock", 0, __th_44);
    let __th_46 = xa_rt_data_q("rt_listen_fd", -1, __th_45);
    let __th_47 = xa_rt_data_q("rt_listen_port", 0, __th_46);
    let __th_48 = xa_rt_data_q("rt_tcp_conn_cnt", 0, __th_47);
    let __th_49 = xa_rt_data_q("rt_remote_pend", 0, __th_48);
    let __th_50 = xa_rt_data_q("rt_cpend_next", 0, __th_49);
    let __th_51 = xa_rt_data_q("rt_hs_next", 0, __th_50);
    let __th_52 = xa_rt_data_q("rt_ux_fd_lock", 0, __th_51);
    let __th_53 = xa_rt_data_q("rt_ux_fd_generation", 0, __th_52);
    let __th_54 = xa_rt_data_q("rt_shm_generation", 0, __th_53);
    let __th_55 = xa_rt_data_q("rt_proc_lock", 0, __th_54);
    let __th_56 = xa_rt_data_q("rt_proc_generation", 0, __th_55);
    let __th_57 = xa_rt_data_q("rt_rl_stdin_poison", 0, __th_56);
    let __th_58 = xa_rt_data_q("rt_opt_sbworker", 0, __th_57);
    let __th_59 = xa_rt_data_q("m4b_opt_call_cstr", 0, __th_58);
    let __th_60 = xa_rt_data_q("m4b_opt_out_cstr", 0, __th_59);
    let __th_61 = xa_rt_data_q("m4b_opt_outelf_cstr", 0, __th_60);
    let __th_62 = xa_rt_data_q("m4b_opt_outelfhex_cstr", 0, __th_61);
    let __th_63 = xa_rt_data_q("m4b_opt_jit_cstr", 0, __th_62);
    let __th_64 = xa_rt_data_q("m4b_opt_bench", 0, __th_63);
    let __th_65 = xa_rt_data_q("m4b_opt_gcstats", 0, __th_64);
    let __th_66 = xa_rt_data_q("m4b_opt_raw", 0, __th_65);
    let __th_67 = xa_rt_data_q("m4b_opt_fmtprog", 0, __th_66);
    let __th_68 = xa_rt_data_q("m4b_opt_profile", 0, __th_67);
    let __th_69 = xa_rt_data_q("m4b_opt_profjson", 0, __th_68);
    let __th_70 = xa_rt_data_q("m4b_opt_compd", 0, __th_69);
    let __th_71 = xa_rt_data_q("m4b_opt_rinit", 0, __th_70);
    let __th_72 = xa_rt_data_q("m4b_opt_rstep", 0, __th_71);
    let __th_73 = xa_rt_data_q("m4b_opt_rreply", 0, __th_72);
    let __th_74 = xa_rt_data_q("m4b_opt_tsep", 0, __th_73);
    let __th_75 = xa_rt_data_q("m4b_opt_sfile", 0, __th_74);
    let __th_76 = xa_rt_data_q("rt_has_avx2_fma", 0, __th_75);
    let __th_77 = xa_rt_data_q("rt_has_sha_ni", 0, __th_76);
    let __th_78 = xa_rt_data_q("rt_nur_rsv_base", 0, __th_77);
    xa_rt_data_q("rt_nur_rsv_end", 0, __th_78)
}

/// Pack byte-addressed CLI C strings without inter-string padding; tagged diagnostics still self-align.
pub fn xa_air_m4b_rt_data_cstrs(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_rt_data_packed_cstr("m4b_str_t_raw", "t", __th_1);
    let __th_3 = xa_rt_data_packed_cstr("m4b_str_ok_raw", "ok", __th_2);
    let __th_4 = xa_rt_data_packed_cstr("m4b_str_err_raw", "err", __th_3);
    let __th_5 = xa_rt_data_packed_cstr("m4b_cstr_xa_cli_main", "xa-cli-main", __th_4);
    let __th_6 = xa_rt_data_packed_cstr(
        "m4b_msg_init_oom",
        "Out of memory: cannot map the GC heap (try a smaller --gc-size)\n",
        __th_5
    );
    let __th_7 = xa_rt_data_packed_cstr("m4b_fl_dashdash", "--", __th_6);
    let __th_8 = xa_rt_data_packed_cstr("m4b_fl_gcsize", "--gc-size", __th_7);
    let __th_9 = xa_rt_data_packed_cstr("m4b_fl_gcthresh", "--gc-thresh", __th_8);
    let __th_10 = xa_rt_data_packed_cstr("m4b_fl_gcs", "-s", __th_9);
    let __th_11 = xa_rt_data_packed_cstr("m4b_fl_sbworker", "--sandbox-worker", __th_10);
    let __th_12 = xa_rt_data_packed_cstr("m4b_fl_call", "--call", __th_11);
    let __th_13 = xa_rt_data_packed_cstr("m4b_fl_arg", "--arg", __th_12);
    let __th_14 = xa_rt_data_packed_cstr("m4b_fl_intarg", "--int-arg", __th_13);
    let __th_15 = xa_rt_data_packed_cstr("m4b_fl_args", "--args", __th_14);
    let __th_16 = xa_rt_data_packed_cstr("m4b_fl_filearg", "--file-arg", __th_15);
    let __th_17 = xa_rt_data_packed_cstr("m4b_fl_filearg2", "--file-arg2", __th_16);
    let __th_18 = xa_rt_data_packed_cstr("m4b_fl_alnfilearg", "--aln-file-arg", __th_17);
    let __th_19 = xa_rt_data_packed_cstr("m4b_fl_alnmanifest", "--aln-manifest", __th_18);
    let __th_20 = xa_rt_data_packed_cstr("m4b_fl_out", "--out", __th_19);
    let __th_21 = xa_rt_data_packed_cstr("m4b_fl_outelf", "--out-elf", __th_20);
    let __th_22 = xa_rt_data_packed_cstr("m4b_fl_outelfhex", "--out-elf-hex", __th_21);
    let __th_23 = xa_rt_data_packed_cstr("m4b_fl_jitaln", "--jit-aln", __th_22);
    let __th_24 = xa_rt_data_packed_cstr("m4b_fl_bench", "--bench", __th_23);
    let __th_25 = xa_rt_data_packed_cstr("m4b_fl_gcstats", "--gc-stats", __th_24);
    let __th_26 = xa_rt_data_packed_cstr("m4b_fl_raw", "--raw", __th_25);
    let __th_27 = xa_rt_data_packed_cstr("m4b_fl_fmtprog", "--format-program", __th_26);
    let __th_28 = xa_rt_data_packed_cstr("m4b_fl_profile", "--profile", __th_27);
    let __th_29 = xa_rt_data_packed_cstr("m4b_fl_profjson", "--profile-json", __th_28);
    let __th_30 = xa_rt_data_packed_cstr("m4b_fl_compd", "--compile-daemon", __th_29);
    let __th_31 = xa_rt_data_packed_cstr("m4b_fl_rinit", "--repl-init", __th_30);
    let __th_32 = xa_rt_data_packed_cstr("m4b_fl_rstep", "--repl-step", __th_31);
    let __th_33 = xa_rt_data_packed_cstr("m4b_fl_rreply", "--repl-reply", __th_32);
    let __th_34 = xa_rt_data_packed_cstr("m4b_fl_tsep", "--turn-sep", __th_33);
    let __th_35 = xa_rt_data_packed_cstr("m4b_fl_sfile", "--script-file", __th_34);
    let __th_36 = xa_rt_data_packed_cstr("m4b_env_no_shani", "ALIEN_NO_SHA_NI=", __th_35);
    let __th_37 = xa_air_m4b_data_tstr("m4b_msg_bad_try", "xa-try expects a 0-arg function\n", __th_36);
    let __th_38 = xa_air_m4b_data_tstr("m4b_msg_sb_try", "xa-try is not available inside a sandbox", __th_37);
    let __th_39 = xa_air_m4b_data_tstr("m4b_msg_bad_ret", "return-val outside catch-return\n", __th_38);
    let __th_40 = xa_air_m4b_data_tstr("m4b_msg_bad_call", "Unknown exported function\n", __th_39);
    let __th_41 = xa_air_m4b_data_tstr("m4b_msg_bad_cli", "Invalid CLI option\n", __th_40);
    let __th_42 = xa_air_m4b_data_tstr("m4b_msg_nl", "\n", __th_41);
    let __th_43 = xa_air_m4b_data_tstr("m4b_msg_dot", ".", __th_42);
    let __th_44 = xa_air_m4b_data_tstr("m4b_msg_bench_pfx", "BENCH_MS=", __th_43);
    let __th_45 = xa_air_m4b_data_tstr("m4b_msg_gc_pfx", "GC_COLLECTIONS=", __th_44);
    let __th_46 = xa_air_m4b_data_tstr("m4b_msg_gc_peak", " PEAK_LIVE=", __th_45);
    let __th_47 = xa_air_m4b_data_tstr("m4b_msg_gc_alloc", " ALLOC_BYTES=", __th_46);
    let __th_48 = xa_air_m4b_data_tstr("m4b_msg_gc_minor", " MINOR=", __th_47);
    let __th_49 = xa_air_m4b_data_tstr("m4b_msg_gc_major", " MAJOR=", __th_48);
    xa_air_m4b_data_tstr("m4b_msg_gc_wswept", " WEAK_SWEPT=", __th_49)
}

/// Emit NUL-terminated symbol-name C-strings (`rt_js_<idx>`) for the M4b W^X JIT symbol table.
pub fn xa_air_m4b_rt_jsym_strs(syms: Val, idx: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        xa_air_m4b_rt_jsym_strs(tail(syms), (idx + 1), xa_rt_data_cstr(concat("rt_js_", idx.to_string()), head(syms), acc))
    }
}

/// Emit `(name-ptr, symbol-addr)` entries terminated by `(0, 0)` for `rt_jit_symtab`.
pub fn xa_air_m4b_rt_jsym_ents(syms: Val, idx: Val, acc: Val) -> Val {
    if syms.is_none() {
        xa_asm(acc, quad_data(0), quad_data(0))
    } else {
        let lbl = concat("rt_js_", idx.to_string());
        xa_asm(acc, quad_label(lbl), quad_label(head(syms)), xa_air_m4b_rt_jsym_ents(tail(syms), (idx + 1)))
    }
}

/// Emit the `rt_jit_symtab` lookup table: an `__xa_arch_x64_air` sentinel entry (routing `xa-jit-compile` to the
/// AIR x86-64 JIT) then `(name-ptr, addr)` entries for every linkable M4b runtime symbol.
pub fn xa_air_m4b_rt_symtab_onto(jit_syms: Val, acc: Val) -> Val {
    if jit_syms.is_none() {
        xa_asm(acc, label("rt_jit_symtab"), quad_data(0), quad_data(0))
    } else {
        let acc1 = xa_asm(acc, label("rt_js_arch"), ascii("__xa_arch_x64_air"), zero_bytes(1), align8());
        let __th_1 = acc1;
        let __th_2 = xa_air_m4b_rt_jsym_strs(jit_syms, 0, __th_1);
        let __th_3 = xa_asm_lbl("rt_jit_symtab", __th_2);
        let __th_4 = xa_op1("quad-label", "rt_js_arch", __th_3);
        let __th_5 = xa_op1("quad-data", 1, __th_4);
        xa_air_m4b_rt_jsym_ents(jit_syms, 0, __th_5)
    }
}

/// Emit a bare label pseudo-instruction `(0 nm)` onto an IR accumulator (pipeline helper).
pub fn xa_asm_lbl(nm: Val, acc: Val) -> Val {
    cons(vec![0, nm], acc)
}

/// Record all string-named label definitions from an IR data list into an assembler label table.
pub fn xa_air_m4b_collect_data_lbls(xs: Val, tbl: Val) -> Val {
    if xs.is_none() {
        tbl
    } else {
        let f = head(xs);
        if (pairp(f) && (head(f) == 0) && stringp(nth(1, f))) {
            xa_air_m4b_collect_data_lbls(tail(xs), xa_lbl_put(nth(1, f), true, tbl))
        } else {
            xa_air_m4b_collect_data_lbls(tail(xs), tbl)
        }
    }
}

/// Assemble the complete M4b runtime `.data` section: GC root ranges, hash buckets, scalars, strings, builtin closures, and JIT symtab.
pub fn xa_air_m4b_rt_data_opts(bclo_refs: Val, jit_syms: Val) -> Val {
    let __th_1 = xa_asm(
        None,
        align8(),
        label("rt_static_roots_start"),
        label("rt_val_t"),
        quad_data(7),
        label("rt_val_empty_str"),
        quad_data(7),
        label("rt_user_cli_list"),
        quad_data(7),
        label("rt_cli_call_args"),
        quad_data(7),
        label("rt_static_roots_end"),
        label("rt_str_empty"),
        quad_data(6160),
        quad_data(0),
        quad_data(0),
        label("m4b_bench_ts0"),
        zero_bytes(16),
        label("m4b_bench_ts1"),
        zero_bytes(16),
        label("rt_sym_buckets"),
        zero_bytes(8),
        label("rt_actor_buckets"),
        zero_bytes(8192),
        label("rt_pool_l0_inline_job"),
        zero_bytes(2112),
        label("rt_pool_l1_inline_job"),
        zero_bytes(320),
        label("rt_peer_buckets"),
        zero_bytes(2048),
        label("rt_conn_pend"),
        zero_bytes(2048),
        label("rt_hs_slots"),
        zero_bytes(256),
        label("rt_unix_fd_tab"),
        zero_bytes(32768),
        label("rt_shm_tab"),
        zero_bytes(2048),
        label("rt_proc_tab"),
        zero_bytes(2048),
        label("rt_mmap_tab"),
        zero_bytes(8208),
        label("rt_uring_tab"),
        zero_bytes(8208),
        align8(),
        label("m4b_shani_shuf"),
        xa_rt_act_emit_u32s_onto(vec![66051, 67438087, 134810123, 202182159]),
        label("m4b_shani_k32"),
        xa_rt_act_emit_u32s_onto(xa_rt_act_sha_k_list()),
        align8()
    );
    let __th_2 = xa_air_m4b_rt_data_scalars(__th_1);
    let __th_3 = xa_air_m4b_rt_data_cstrs(__th_2);
    let __th_4 = xa_air_m4b_data_bclos(bclo_refs, xa_air_rt_bclo_table(), __th_3);
    let __th_5 = xa_air_m4b_rt_symtab_onto(jit_syms, __th_4);
    reverse(__th_5)
}

/// Emit the PAL-only `.data` globals (tracked perm slabs, --lib lifecycle and library-thread state, pool worker
/// handle table, init error buffer) appended only to relocatable x86-64-linux objects: static zero-libc ELF binaries
/// never reference them, and the 8 KiB Darwin futex table is never needed on Linux.
pub fn xa_air_m4b_rt_data_pal() -> Val {
    reverse(
        {
            let __th_1 = xa_asm(None, align8());
            let __th_2 = xa_rt_data_q("rt_perm_chunk_head", 0, __th_1);
            let __th_3 = xa_rt_data_q("rt_lib_lifecycle_lock", 0, __th_2);
            let __th_4 = xa_rt_data_q("rt_lib_init_state", 0, __th_3);
            let __th_5 = xa_rt_data_q("rt_lib_err_active", 0, __th_4);
            let __th_6 = xa_rt_data_q("rt_lib_init_owner", 0, __th_5);
            let __th_7 = xa_rt_data_q("rt_lib_tc_count", 0, __th_6);
            let __th_8 = xa_rt_data_q("rt_lib_tc_key", 0, __th_7);
            let __th_9 = xa_rt_data_q("rt_lib_thr_live", 0, __th_8);
            let __th_10 = xa_rt_data_q("rt_lib_stopping", 0, __th_9);
            let __th_11 = xa_rt_data_q("rt_pool_stop", 0, __th_10);
            let __th_12 = xa_rt_data_q("rt_lib_orphan_msgs", 0, __th_11);
            let __th_13 = xa_rt_data_q("rt_has_fsgsbase", 0, __th_12);
            let __th_14 = xa_air_m4b_data_z("rt_lib_pool_thr", 128, __th_13);
            xa_air_m4b_data_z("rt_lib_init_errbuf", 256, __th_14)
        }
    )
}

/// PAL-only `.data` globals of a relocatable x86-64 object for target descriptor td: xa-air-m4b-rt-data-pal plus, on
/// Windows, the 8 KiB rt_pal_futex_table that holds all Win32 PAL state (SRW locks, condition variables, fd table).
pub fn xa_air_m4b_rt_data_pal_for(td: Val) -> Val {
    if ((!td.is_none()) && al_truthy(&(xa_air_rt_target_windows_p(td)))) {
        xa_append_fast(
            xa_air_m4b_rt_data_pal(),
            reverse(xa_air_m4b_data_z("rt_pal_futex_table", 8192, xa_asm(None, align8())))
        )
    } else {
        xa_air_m4b_rt_data_pal()
    }
}

/// Set up the native thread/heap and find xa-cli-main in the finished export table.
pub fn xa_air_m4b_tramp_start_prefix_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        label("_start"),
        mov_rm(7, 4, 0),
        lea_rm(6, 4, 8),
        mov_ripr("rt_cli_argc", 7),
        mov_ripr("rt_cli_argv", 6),
        mov_rr(2, 7),
        add_ri(2, 1),
        shl_ri(2, 3),
        add_rr(2, 6),
        mov_ripr("rt_cli_envp", 2),
        and_ri(4, -16),
        mov_ri(15, 1),
        label(".Lm4b_pre_lp"),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(15, 8),
        jcc("ge", ".Lm4b_pre_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_pre_dn"),
        lea_rip(6, "m4b_fl_dashdash"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_pre_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_sbworker"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_pre_gc"),
        mov_ri(0, 1),
        mov_ripr("rt_opt_sbworker", 0),
        jmp(".Lm4b_pre_nx"),
        label(".Lm4b_pre_gc"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_gcsize"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_pre_gcsz"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_gcthresh"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_pre_gcsz"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_gcs"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_pre_nx"),
        label(".Lm4b_pre_gcsz"),
        add_ri(15, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(15, 8),
        jcc("ge", ".Lm4b_pre_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_pre_dn"),
        mov_ri(0, 0),
        mov_ri(1, 0),
        label(".Lm4b_num_lp"),
        movzx_rx8(2, 7, 1),
        cmp_ri(2, 0),
        jcc("e", ".Lm4b_num_dn"),
        sub_ri(2, 48),
        cmp_ri(2, 0),
        jcc("l", ".Lm4b_pre_nx"),
        cmp_ri(2, 9),
        jcc("g", ".Lm4b_pre_nx"),
        imul_rri(0, 0, 10),
        add_rr(0, 2),
        cmp_ri(0, 1073741824),
        jcc("le", ".Lm4b_num_nx"),
        mov_ri(0, 1073741824),
        label(".Lm4b_num_nx"),
        add_ri(1, 1),
        jmp(".Lm4b_num_lp"),
        label(".Lm4b_num_dn"),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_pre_nx"),
        cmp_ri(0, 65536),
        jcc("ae", ".Lm4b_num_ok"),
        mov_ri(0, 65536),
        label(".Lm4b_num_ok"),
        add_ri(0, 4095),
        and_ri(0, -4096),
        mov_ripr("rt_semi_size", 0),
        label(".Lm4b_pre_nx"),
        add_ri(15, 1),
        jmp(".Lm4b_pre_lp"),
        label(".Lm4b_pre_dn"),
        mov_ri(7, 0),
        mov_ri(6, 131072),
        mov_ri(2, 3),
        mov_ri(10, 34),
        mov_ri(8, -1),
        mov_ri(9, 0),
        mov_ri(0, 9),
        syscall(),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_oom"),
        mov_rr(14, 0),
        mov_ri(7, 4097),
        mov_rr(6, 14),
        mov_ri(0, 158),
        syscall(),
        cmp_ri(0, 0),
        jcc("l", ".Lm4b_oom"),
        mov_gsr(0, 14),
        mov_ri(11, 7),
        mov_gsr(65480, 11),
        mov_rrip(3, "rt_semi_size"),
        mov_rr(7, 3),
        call("rt_w1s_init_heap"),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_oom"),
        mov_rr(2, 0),
        add_rr(2, 3),
        mov_gsr(16, 0),
        mov_gsr(24, 2),
        mov_gsr(32, 3),
        mov_rr(12, 0),
        mov_rr(13, 2),
        mov_rr(0, 4),
        sub_ri(0, 6291456),
        mov_gsr(504, 0),
        lea_rip(0, "rt_str_empty"),
        add_ri(0, 2),
        mov_ripr("rt_val_empty_str", 0),
        mov_ri(5, 0),
        mov_ri(3, 7),
        mov_ri(14, 7),
        mov_ri(15, 7),
        call("rt_sigaction_ign_pipe"),
        call("rt_init_main_stk"),
        call("m4b_detect_cpu_features"),
        call("rt_cli_env_telemetry"),
        test_ri(0, 1),
        jcc("e", ".Lm4b_env_nogc"),
        mov_ri(1, 1),
        mov_ripr("m4b_opt_gcstats", 1),
        label(".Lm4b_env_nogc"),
        test_ri(0, 2),
        jcc("e", ".Lm4b_env_noprof"),
        mov_ri(1, 1),
        mov_ripr("m4b_opt_profile", 1),
        mov_ripr("m4b_opt_profjson", 1),
        label(".Lm4b_env_noprof"),
        lea_rip(7, "m4b_str_t_raw"),
        mov_ri(6, 1),
        call("rt_intern_buf"),
        mov_ripr("rt_val_t", 0),
        call("m4b_parse_cli_dashdash"),
        call("xa_init_program"),
        call("rt_freeze_const_globals"),
        mov_rrip(0, "rt_opt_sbworker"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_chk_climain"),
        jmp("rt_sandbox_worker_main"),
        label(".Lm4b_chk_climain"),
        lea_rip(7, "xa_exports_table"),
        lea_rip(6, "m4b_cstr_xa_cli_main"),
        call("rt_find_export"),
        cmp_ri(0, 0)
    )
}

/// Call the custom CLI and preserve its exit status, profiling and GC-stat epilogue.
pub fn xa_air_m4b_tramp_start_custom_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        mov_rr(7, 0),
        mov_ri(6, 0),
        mov_rr(2, 4),
        call("rt_call_clo"),
        mov_rr(14, 0),
        mov_rrip(0, "m4b_opt_profile"),
        mov_rrip(1, "m4b_opt_profjson"),
        or_rr(0, 1),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_climain_gc"),
        mov_rr(7, 1),
        call("rt_print_profile"),
        label(".Lm4b_climain_gc"),
        mov_rrip(0, "m4b_opt_gcstats"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_climain_exit"),
        call("m4b_print_gc_stats"),
        label(".Lm4b_climain_exit"),
        mov_ri(7, 0),
        test_ri(14, 7),
        jcc("ne", ".Lm4b_do_exit"),
        mov_rr(7, 14),
        sar_ri(7, 3),
        jmp(".Lm4b_do_exit")
    )
}

/// Validate generic runtime flags and dispatch --call, --jit-aln, the REPL or compile daemon.
pub fn xa_air_m4b_tramp_start_generic_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        label(".Lm4b_nocli"),
        call("rt_cli_validate_flags"),
        call("m4b_run_cli_call"),
        mov_rrip(0, "m4b_opt_profile"),
        mov_rrip(1, "m4b_opt_profjson"),
        or_rr(0, 1),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_nocli_gc"),
        mov_rr(7, 1),
        call("rt_print_profile"),
        label(".Lm4b_nocli_gc"),
        mov_rrip(0, "m4b_opt_gcstats"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_exit0"),
        call("m4b_print_gc_stats")
    )
}

/// Terminate with the selected status, or report startup heap mapping failure.
pub fn xa_air_m4b_tramp_start_exit_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        label(".Lm4b_exit0"),
        mov_ri(7, 0),
        label(".Lm4b_do_exit"),
        mov_ri(0, 231),
        syscall(),
        label(".Lm4b_oom"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_init_oom"),
        mov_ri(2, 64),
        mov_ri(0, 1),
        syscall(),
        mov_ri(7, 1),
        mov_ri(0, 231),
        syscall()
    )
}

/// Emit M4b low-level startup/CLI helpers (`m4b_detect_cpu_features`, `m4b_cstr_eq/len`, `m4b_write_u64`, `m4b_print_gc_stats`, `--` parser).
pub fn xa_air_m4b_tramp_cli_helpers_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        label("m4b_detect_cpu_features"),
        push(3),
        mov_ri(0, 0),
        mov_ripr("rt_has_avx2_fma", 0),
        mov_ripr("rt_has_sha_ni", 0),
        cpuid(),
        mov_rr(8, 0),
        cmp_ri(8, 7),
        jcc("b", ".Lm4b_cpu_done"),
        mov_ri(0, 1),
        cpuid(),
        mov_rr(9, 1),
        mov_rr(10, 9),
        and_ri(10, 402657280),
        cmp_ri(10, 402657280),
        jcc("ne", ".Lm4b_cpu_chk_shani"),
        xor_rr(1, 1),
        xgetbv(),
        and_ri(0, 6),
        cmp_ri(0, 6),
        jcc("ne", ".Lm4b_cpu_chk_shani"),
        mov_ri(0, 7),
        xor_rr(1, 1),
        cpuid(),
        test_ri(3, 32),
        jcc("e", ".Lm4b_cpu_chk_shani"),
        mov_ri(0, 1),
        mov_ripr("rt_has_avx2_fma", 0),
        label(".Lm4b_cpu_chk_shani"),
        mov_rr(10, 9),
        and_ri(10, 524800),
        cmp_ri(10, 524800),
        jcc("ne", ".Lm4b_cpu_done"),
        mov_ri(0, 7),
        xor_rr(1, 1),
        cpuid(),
        test_ri(3, 536870912),
        jcc("e", ".Lm4b_cpu_done"),
        mov_rrip(8, "rt_cli_envp"),
        cmp_ri(8, 0),
        jcc("e", ".Lm4b_cpu_set_shani"),
        label(".Lm4b_shani_env_lp"),
        mov_rm(9, 8, 0),
        cmp_ri(9, 0),
        jcc("e", ".Lm4b_cpu_set_shani"),
        add_ri(8, 8),
        lea_rip(10, "m4b_env_no_shani"),
        mov_ri(11, 16),
        label(".Lm4b_shani_env_cmp"),
        cmp_ri(11, 0),
        jcc("e", ".Lm4b_shani_env_hit"),
        movzx_rm8(0, 9, 0),
        movzx_rm8(2, 10, 0),
        cmp_rr(0, 2),
        jcc("ne", ".Lm4b_shani_env_lp"),
        add_ri(9, 1),
        add_ri(10, 1),
        sub_ri(11, 1),
        jmp(".Lm4b_shani_env_cmp"),
        label(".Lm4b_shani_env_hit"),
        movzx_rm8(0, 9, 0),
        cmp_ri(0, 49),
        jcc("ne", ".Lm4b_cpu_set_shani"),
        movzx_rm8(0, 9, 1),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cpu_done"),
        label(".Lm4b_cpu_set_shani"),
        mov_ri(0, 1),
        mov_ripr("rt_has_sha_ni", 0),
        label(".Lm4b_cpu_done"),
        pop(3),
        ret(),
        label("m4b_cstr_eq"),
        mov_ri(2, 0),
        label(".Lm4b_ce_lp"),
        movzx_rx8(0, 7, 2),
        movzx_rx8(1, 6, 2),
        cmp_rr(0, 1),
        jcc("ne", ".Lm4b_ce_no"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_ce_yes"),
        add_ri(2, 1),
        jmp(".Lm4b_ce_lp"),
        label(".Lm4b_ce_yes"),
        mov_ri(0, 1),
        ret(),
        label(".Lm4b_ce_no"),
        mov_ri(0, 0),
        ret(),
        label("m4b_cstr_len"),
        mov_ri(0, 0),
        label(".Lm4b_cl_lp"),
        movzx_rx8(1, 7, 0),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_cl_dn"),
        add_ri(0, 1),
        jmp(".Lm4b_cl_lp"),
        label(".Lm4b_cl_dn"),
        ret(),
        label("m4b_write_u64"),
        push(5),
        mov_rr(5, 4),
        sub_ri(4, 32),
        mov_mr(5, -32, 7),
        mov_rr(0, 6),
        mov_rr(8, 5),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_wu_lp"),
        sub_ri(8, 1),
        mov_ri(2, 48),
        mov_mr8(8, 0, 2),
        jmp(".Lm4b_wu_wr"),
        label(".Lm4b_wu_lp"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_wu_wr"),
        mov_ri(2, 0),
        mov_ri(1, 10),
        div_r(1),
        add_ri(2, 48),
        sub_ri(8, 1),
        mov_mr8(8, 0, 2),
        jmp(".Lm4b_wu_lp"),
        label(".Lm4b_wu_wr"),
        mov_rm(7, 5, -32),
        mov_rr(6, 8),
        mov_rr(2, 5),
        sub_rr(2, 8),
        call("rt_write_all"),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label("m4b_print_gc_stats"),
        push(5),
        mov_rr(5, 4),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_pfx"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 144),
        mov_rgs(0, 152),
        add_rr(6, 0),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_peak"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 168),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_alloc"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 160),
        mov_rr(0, 12),
        mov_rgs(1, 16),
        sub_rr(0, 1),
        add_rr(6, 0),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_minor"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 144),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_major"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 152),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_wswept"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rrip(6, "rt_weak_swept"),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_nl"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        pop(5),
        ret(),
        label("m4b_parse_cli_dashdash"),
        push(5),
        mov_rr(5, 4),
        push_i(1),
        push_i(7),
        sub_ri(4, 16),
        mov_rrip(8, "rt_cli_argc"),
        mov_rrip(9, "rt_cli_argv"),
        mov_ri(10, 1),
        label(".Lm4b_dd_find"),
        cmp_rr(10, 8),
        jcc("ge", ".Lm4b_dd_dn"),
        mov_mr(5, -24, 10),
        mov_rx64(7, 9, 10),
        lea_rip(6, "m4b_fl_dashdash"),
        call("m4b_cstr_eq"),
        mov_rm(10, 5, -24),
        mov_rrip(8, "rt_cli_argc"),
        mov_rrip(9, "rt_cli_argv"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_dd_build"),
        add_ri(10, 1),
        jmp(".Lm4b_dd_find"),
        label(".Lm4b_dd_build"),
        add_ri(10, 1),
        mov_mr(5, -24, 10),
        sub_ri(8, 1),
        mov_mr(5, -32, 8),
        mov_ri(0, 7),
        mov_mr(5, -16, 0),
        label(".Lm4b_dd_lp"),
        mov_rm(1, 5, -32),
        mov_rm(2, 5, -24),
        cmp_rr(1, 2),
        jcc("l", ".Lm4b_dd_st"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_w1s_str_from_cstr"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        mov_rm(1, 5, -32),
        sub_ri(1, 1),
        mov_mr(5, -32, 1),
        jmp(".Lm4b_dd_lp"),
        label(".Lm4b_dd_st"),
        mov_rm(0, 5, -16),
        mov_ripr("rt_user_cli_list", 0),
        label(".Lm4b_dd_dn"),
        mov_rr(4, 5),
        pop(5),
        ret()
    )
}

/// Emit `m4b_run_cli_call` parsing `--call`, `--arg`, `--int-arg`, `--args`, `--file-arg`, `--jit-aln`, `--bench`, `--out*`, and invoking exports.
pub fn xa_air_m4b_tramp_cli_call_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        label("m4b_run_cli_call"),
        push(5),
        mov_rr(5, 4),
        push_i(3),
        push_i(7),
        push_i(7),
        push_i(7),
        sub_ri(4, 48),
        mov_ri(0, 1),
        mov_mr(5, -40, 0),
        label(".Lm4b_cf_lp"),
        mov_rm(1, 5, -40),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_dashdash"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_dn"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_call"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_arg"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_call_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_arg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_arg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_intarg"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_w1s_str_from_cstr"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_intarg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_intarg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_args"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        mov_mr(5, -48, 7),
        call("m4b_cstr_len"),
        mov_rm(7, 5, -48),
        mov_rr(6, 0),
        call("rt_cstr_to_num"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_args"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_args"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_bench"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_w1s_str_from_cstr"),
        mov_rr(7, 0),
        call("rt_b_parse_lisp"),
        mov_rr(7, 0),
        call("rt_cli_args_list"),
        mov_mr(5, -24, 0),
        label(".Lm4b_cfa_lp"),
        mov_rm(0, 5, -24),
        mov_rr(1, 0),
        and_ri(1, 7),
        cmp_ri(1, 1),
        jcc("ne", ".Lm4b_cf_nx"),
        mov_rm(7, 0, 7),
        mov_rm(2, 0, 15),
        mov_mr(5, -24, 2),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cfa_lp"),
        label(".Lm4b_cf_bench"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_bench"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_gcs"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        mov_ri(0, 0),
        mov_ri(1, 0),
        label(".Lm4b_bn_lp"),
        movzx_rx8(2, 7, 1),
        cmp_ri(2, 0),
        jcc("e", ".Lm4b_bn_dn"),
        sub_ri(2, 48),
        cmp_ri(2, 0),
        jcc("l", ".Lm4b_cf_bad"),
        cmp_ri(2, 9),
        jcc("g", ".Lm4b_cf_bad"),
        imul_rri(0, 0, 10),
        add_rr(0, 2),
        add_ri(1, 1),
        cmp_ri(1, 18),
        jcc("g", ".Lm4b_cf_bad"),
        jmp(".Lm4b_bn_lp"),
        label(".Lm4b_bn_dn"),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_cf_bad"),
        mov_ripr("m4b_opt_bench", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_gcs"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcstats"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_raw"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_gcstats", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_raw"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_raw"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_skipgc"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_raw", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_skipgc"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_filearg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_do_filearg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_filearg2"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_alnfilearg"),
        label(".Lm4b_cf_do_filearg"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_cli_file_arg"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_alnfilearg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_alnfilearg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_alnmanifest"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_cli_aln_file_arg"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_alnmanifest"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_alnmanifest"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_out"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_cli_aln_manifest"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_out"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_out"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_outelf"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_out_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_outelf"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_outelf"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_outelfhex"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_outelf_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_outelfhex"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_outelfhex"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_jitaln"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_outelfhex_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_jitaln"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_jitaln"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_prof"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_jit_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_prof"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_profile"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_profj"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_profile", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_profj"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_profjson"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_fmtp"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_profile", 0),
        mov_ripr("m4b_opt_profjson", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_fmtp"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_fmtprog"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_compd"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_fmtprog", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_compd"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_compd"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_rinit"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_compd", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_rinit"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_rinit"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_rstep"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_rinit", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_rstep"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_rstep"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_rreply"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_rstep", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_rreply"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_rreply"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_tsep"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_rreply", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_tsep"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_tsep"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_sfile"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_tsep", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_sfile"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_sfile"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_skgc2"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_sfile", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_skgc2"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcsize"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_sk1"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcthresh"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_sk1"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcs"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_nx"),
        label(".Lm4b_cf_sk1"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        label(".Lm4b_cf_nx"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_mr(5, -40, 1),
        jmp(".Lm4b_cf_lp"),
        label(".Lm4b_cf_dn"),
        mov_rm(7, 5, -16),
        call("rt_b_reverse"),
        mov_ripr("rt_cli_call_args", 0),
        mov_rrip(0, "m4b_opt_compd"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_rc_chkrepl"),
        call("rt_cli_run_comp_daemon"),
        jmp(".Lm4b_rc_ret"),
        label(".Lm4b_rc_chkrepl"),
        mov_rrip(7, "m4b_opt_rinit"),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_rc_chkjit"),
        mov_rrip(6, "m4b_opt_rstep"),
        mov_rrip(2, "m4b_opt_rreply"),
        mov_rrip(1, "m4b_opt_tsep"),
        mov_rrip(8, "m4b_opt_sfile"),
        mov_rrip(9, "m4b_opt_raw"),
        call("rt_cli_run_repl"),
        jmp(".Lm4b_rc_ret"),
        label(".Lm4b_rc_chkjit"),
        mov_rrip(7, "m4b_opt_jit_cstr"),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_rc_nojit"),
        call("rt_cli_aln_file_arg"),
        mov_rr(7, 0),
        mov_rrip(6, "m4b_opt_call_cstr"),
        mov_rrip(2, "rt_cli_call_args"),
        call("rt_w2s_jit_cli_exec"),
        mov_mr(5, -32, 0),
        mov_rrip(6, "m4b_opt_call_cstr"),
        cmp_ri(6, 0),
        jcc("e", ".Lm4b_rc_ret"),
        jmp(".Lm4b_rc_out"),
        label(".Lm4b_rc_nojit"),
        mov_rrip(6, "m4b_opt_call_cstr"),
        cmp_ri(6, 0),
        jcc("e", ".Lm4b_rc_ret"),
        lea_rip(7, "xa_exports_table"),
        call("rt_find_export"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_rc_found"),
        lea_rip(7, "m4b_msg_bad_call"),
        add_ri(7, 2),
        call("rt_fatal_str"),
        label(".Lm4b_rc_found"),
        mov_mr(5, -64, 0),
        mov_rrip(1, "m4b_opt_bench"),
        cmp_ri(1, 0),
        jcc("g", ".Lm4b_rc_hi"),
        mov_ri(1, 1),
        label(".Lm4b_rc_hi"),
        mov_mr(5, -48, 1),
        mov_mr(5, -56, 1),
        mov_rrip(0, "m4b_opt_bench"),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_rc_blp"),
        mov_ri(0, 228),
        mov_ri(7, 1),
        lea_rip(6, "m4b_bench_ts0"),
        syscall(),
        label(".Lm4b_rc_blp"),
        mov_rm(7, 5, -64),
        mov_rrip(6, "rt_cli_call_args"),
        call("rt_apply_list"),
        mov_mr(5, -32, 0),
        mov_rm(1, 5, -56),
        sub_ri(1, 1),
        mov_mr(5, -56, 1),
        cmp_ri(1, 0),
        jcc("g", ".Lm4b_rc_blp"),
        mov_rrip(0, "m4b_opt_bench"),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_rc_out"),
        mov_ri(0, 228),
        mov_ri(7, 1),
        lea_rip(6, "m4b_bench_ts1"),
        syscall(),
        mov_rrip(0, "m4b_bench_ts1"),
        mov_rrip(1, "m4b_bench_ts0"),
        sub_rr(0, 1),
        mov_ri(2, 1000000000),
        imul_rr(0, 2),
        lea_rip(8, "m4b_bench_ts1"),
        mov_rm(1, 8, 8),
        add_rr(0, 1),
        lea_rip(8, "m4b_bench_ts0"),
        mov_rm(1, 8, 8),
        sub_rr(0, 1),
        mov_rm(1, 5, -48),
        mov_ri(2, 1000),
        imul_rr(1, 2),
        mov_ri(2, 0),
        div_r(1),
        mov_ri(1, 1000),
        mov_ri(2, 0),
        div_r(1),
        mov_mr(5, -72, 0),
        mov_mr(5, -80, 2),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_bench_pfx"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_rm(6, 5, -72),
        mov_ri(7, 2),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_dot"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_rm(6, 5, -80),
        mov_ri(7, 2),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_nl"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        label(".Lm4b_rc_out"),
        mov_rm(7, 5, -32),
        mov_rrip(6, "m4b_opt_fmtprog"),
        cmp_ri(6, 0),
        jcc("e", ".Lm4b_rc_raw"),
        mov_ri(6, 2),
        jmp(".Lm4b_rc_emit"),
        label(".Lm4b_rc_raw"),
        mov_rrip(6, "m4b_opt_raw"),
        label(".Lm4b_rc_emit"),
        mov_rrip(2, "m4b_opt_out_cstr"),
        mov_rrip(1, "m4b_opt_outelf_cstr"),
        mov_rrip(8, "m4b_opt_outelfhex_cstr"),
        call("rt_cli_emit_result"),
        call("rt_w2s_jit_cli_cleanup"),
        label(".Lm4b_rc_ret"),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label(".Lm4b_cf_bad"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_bad_cli"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_ri(0, 231),
        syscall()
    )
}

/// Emit M4b `rt_gc_entry`, `rt_call_clo`, and `rt_call_clo_vec` with optional tc-r15 2-root GC mode.
pub fn xa_air_m4b_tramp_clo_ir_opts(acc: Val, tc_r15_p: Val) -> Val {
    let acc1 = if al_truthy(&(tc_r15_p)) {
        xa_asm(
            acc,
            label("rt_gc_entry"),
            push(5),
            mov_rr(5, 4),
            push_i(2),
            push(3),
            push(14),
            call("rt_gc_run"),
            pop(14),
            pop(3),
            mov_rr(4, 5),
            pop(5),
            ret()
        )
    } else {
        xa_asm(
            acc,
            label("rt_gc_entry"),
            push(5),
            mov_rr(5, 4),
            push_i(3),
            push(3),
            push(14),
            push(15),
            call("rt_gc_run"),
            pop(15),
            pop(14),
            pop(3),
            mov_rr(4, 5),
            pop(5),
            ret()
        )
    };
    xa_asm(
        acc1,
        label("rt_call_clo"),
        mov_rr(0, 7),
        and_ri(0, 7),
        cmp_ri(0, 4),
        jcc("ne", "rt_err_notfn"),
        mov_rr(10, 7),
        mov_rm(11, 10, 4),
        mov_rm(0, 10, 12),
        cmp_ri(0, -1),
        jcc("ne", ".Lm4b_cclo_chk"),
        mov_rr(7, 6),
        mov_rr(6, 2),
        jmp_r(11),
        label(".Lm4b_cclo_chk"),
        cmp_rr(0, 6),
        jcc("ne", "rt_err_arity_clo"),
        label(".Lm4b_cclo_unpack"),
        cmp_ri(6, 6),
        jcc("le", ".Lm4b_cclo_regs"),
        mov_rgs(8, 0),
        add_ri(8, 512),
        mov_rr(1, 6),
        sub_ri(1, 6),
        cmp_ri(1, 1024),
        jcc("a", "rt_err_arity"),
        mov_gsr(200, 1),
        mov_ri(9, 0),
        label(".Lm4b_cclo_xlp"),
        cmp_rr(9, 1),
        jcc("ae", ".Lm4b_cclo_regs"),
        mov_rr(0, 9),
        add_ri(0, 6),
        mov_rx64(7, 2, 0),
        mov_xr64(8, 9, 7),
        add_ri(9, 1),
        jmp(".Lm4b_cclo_xlp"),
        label(".Lm4b_cclo_regs"),
        mov_rr(0, 2),
        cmp_ri(6, 1),
        jcc("l", ".Lm4b_cclo_go"),
        mov_rm(7, 0, 0),
        cmp_ri(6, 2),
        jcc("l", ".Lm4b_cclo_go"),
        mov_rr(1, 6),
        mov_rm(6, 0, 8),
        cmp_ri(1, 3),
        jcc("l", ".Lm4b_cclo_go"),
        mov_rm(2, 0, 16),
        cmp_ri(1, 4),
        jcc("l", ".Lm4b_cclo_go"),
        cmp_ri(1, 5),
        jcc("l", ".Lm4b_cclo_4"),
        mov_rm(8, 0, 32),
        cmp_ri(1, 6),
        jcc("l", ".Lm4b_cclo_4"),
        mov_rm(9, 0, 40),
        label(".Lm4b_cclo_4"),
        mov_rm(1, 0, 24),
        label(".Lm4b_cclo_go"),
        jmp_r(11),
        xa_air_rt_emit_tail_guard_x64_onto,
        label("rt_call_clo_vec"),
        mov_rr(0, 7),
        and_ri(0, 7),
        cmp_ri(0, 4),
        jcc("ne", "rt_err_notfn"),
        mov_rr(0, 6),
        and_ri(0, 7),
        cmp_ri(0, 5),
        jcc("ne", "rt_err_type"),
        mov_rm(0, 6, -5),
        and_ri(0, 248),
        cmp_ri(0, 104),
        jcc("ne", "rt_err_type"),
        mov_rr(10, 7),
        mov_rm(11, 10, 4),
        mov_rm(0, 10, 12),
        mov_rm(2, 6, 3),
        lea_rm(6, 6, 11),
        cmp_ri(0, -1),
        jcc("e", ".Lm4b_ccv_var"),
        cmp_rr(0, 2),
        jcc("ne", ".Lm4b_ccv_arerr"),
        mov_rr(0, 6),
        mov_rr(6, 2),
        mov_rr(2, 0),
        jmp(".Lm4b_cclo_unpack"),
        label(".Lm4b_ccv_arerr"),
        mov_rr(6, 2),
        jmp("rt_err_arity_clo"),
        label(".Lm4b_ccv_var"),
        cmp_ri(2, 1030),
        jcc("a", "rt_prim_oob"),
        mov_rr(0, 2),
        shl_ri(0, 3),
        add_ri(0, 32),
        mov_rgs(8, 504),
        cmp_ri(8, 0),
        jcc("e", ".Lm4b_ccv_stk"),
        add_rr(8, 0),
        cmp_rr(4, 8),
        jcc("be", "rt_sb_stack_err"),
        label(".Lm4b_ccv_stk"),
        push(5),
        mov_rr(5, 4),
        mov_rr(1, 2),
        or_ri(1, 1),
        push(1),
        mov_rr(0, 1),
        shl_ri(0, 3),
        sub_rr(4, 0),
        mov_ri(0, 7),
        mov_mr(5, -16, 0),
        mov_ri(8, 0),
        label(".Lm4b_ccv_cp"),
        cmp_rr(8, 2),
        jcc("ae", ".Lm4b_ccv_call"),
        mov_rx64(0, 6, 8),
        mov_xr64(4, 8, 0),
        add_ri(8, 1),
        jmp(".Lm4b_ccv_cp"),
        label(".Lm4b_ccv_call"),
        mov_rr(7, 2),
        mov_rr(6, 4),
        call_r(11),
        mov_rgs(11, 224),
        cmp_rr(11, 4),
        jcc("ne", ".Lm4b_ccv_nomv"),
        lea_rm(11, 5, 16),
        mov_gsr(224, 11),
        label(".Lm4b_ccv_nomv"),
        mov_rr(4, 5),
        pop(5),
        ret()
    )
}

/// Emit default SysV M4b `rt_gc_entry`, `rt_call_clo`, and `rt_call_clo_vec` trampolines.
pub fn xa_air_m4b_tramp_clo_ir(acc: Val) -> Val {
    xa_air_m4b_tramp_clo_ir_opts(acc, None)
}

/// Emit M4b structured unwind and error-trapping trampolines: `rt_catch_barrier`, `rt_unwind_return`, and `rt_b_xa_try`.
pub fn xa_air_m4b_tramp_try_unwind_ir(acc: Val) -> Val {
    xa_air_m4b_tramp_try_unwind_ir_opts(acc, None)
}

/// Argument-order adapter of xa-air-m4b-tramp-try-unwind-ir-opts for `->>` pipelines.
pub fn xa_air_m4b_tramp_try_unwind_ir_opts_acc(ffi_p: Val, acc: Val) -> Val {
    xa_air_m4b_tramp_try_unwind_ir_opts(acc, ffi_p)
}

/// Emit the M4b unwind and try trampolines. ffi-p (relocatable objects with C FFI or --lib) also saves TC[70064]
/// (ffi-cleanup-top) at try entry and, when the try catches a trap, unwinds the c-str buffers marshaled inside the
/// thunk back to that saved top (static builds never marshal C strings and keep the plain trampoline).
pub fn xa_air_m4b_tramp_try_unwind_ir_opts(acc: Val, ffi_p: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_air_m4b_tramp_try_ir_a(__th_1);
    let __th_3 = xa_air_m4b_tramp_try_ffi_save(ffi_p, __th_2);
    let __th_4 = xa_air_m4b_tramp_try_ir_b(__th_3);
    let __th_5 = xa_air_m4b_tramp_try_ffi_unwind(ffi_p, __th_4);
    xa_air_m4b_tramp_try_ir_c(__th_5)
}

/// Try trampoline segment A: rt_catch_barrier, rt_bad_ret, rt_unwind_return, and rt_b_xa_try entry through the
/// TC state saves into its frame.
pub fn xa_air_m4b_tramp_try_ir_a(acc: Val) -> Val {
    xa_asm(
        acc,
        label("rt_catch_barrier"),
        push(0),
        push(1),
        push(2),
        mov_rgs(1, 208),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_cb_zero"),
        lea_rm(2, 1, 32),
        mov_rgs(0, 0),
        add_ri(0, 63392),
        cmp_rr(2, 0),
        jcc("ne", ".Lm4b_cb_nj"),
        mov_rgs(2, 0),
        add_ri(2, 66624),
        jmp(".Lm4b_cb_push"),
        label(".Lm4b_cb_nj"),
        cmp_rr(2, 0),
        jcc("b", ".Lm4b_cb_push"),
        mov_rgs(0, 0),
        add_ri(0, 69632),
        cmp_rr(2, 0),
        jcc("ae", "rt_err_catch_depth"),
        jmp(".Lm4b_cb_push"),
        label(".Lm4b_cb_zero"),
        mov_rgs(2, 0),
        add_ri(2, 8704),
        label(".Lm4b_cb_push"),
        mov_mr(2, 0, 1),
        mov_mr(2, 8, 5),
        lea_rm(0, 4, 32),
        mov_mr(2, 16, 0),
        lea_rip(0, "rt_bad_ret"),
        mov_mr(2, 24, 0),
        mov_gsr(208, 2),
        pop(2),
        pop(1),
        pop(0),
        ret(),
        label("rt_bad_ret"),
        lea_rip(7, "m4b_msg_bad_ret"),
        add_ri(7, 2),
        jmp("rt_fatal_str"),
        label("rt_unwind_return"),
        mov_rgs(9, 208),
        cmp_ri(9, 0),
        jcc("e", "rt_bad_ret"),
        mov_rgs(0, 65496),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_ur_noar"),
        push(7),
        push(9),
        mov_rr(10, 4),
        and_ri(4, -16),
        push(10),
        sub_ri(4, 8),
        mov_rm(7, 9, 8),
        mov_rr(6, 9),
        call("rt_arena_unwind_to"),
        add_ri(4, 8),
        pop(10),
        mov_rr(4, 10),
        pop(9),
        pop(7),
        label(".Lm4b_ur_noar"),
        mov_rm(10, 9, 0),
        mov_gsr(208, 10),
        mov_rm(5, 9, 8),
        mov_rm(4, 9, 16),
        mov_ri(11, 0),
        mov_gsr(224, 11),
        mov_rm(11, 9, 24),
        mov_rr(0, 7),
        jmp_r(11),
        label("rt_b_xa_try"),
        mov_rgs(0, 320),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_try_mok"),
        cmp_ri(0, 3),
        jcc("ne", ".Lm4b_try_nested"),
        label(".Lm4b_try_mok"),
        mov_rr(0, 7),
        and_ri(0, 7),
        cmp_ri(0, 4),
        jcc("ne", ".Lm4b_try_notfn"),
        mov_rgs(0, 504),
        cmp_rr(4, 0),
        jcc("be", "rt_sb_stack_err"),
        push(5),
        mov_rr(5, 4),
        push_i(5),
        push(3),
        push(14),
        push(15),
        push(7),
        push_i(7),
        sub_ri(4, 176),
        mov_rgs(8, 320),
        mov_mr(5, -56, 8),
        mov_rgs(8, 344),
        mov_mr(5, -64, 8),
        mov_rgs(8, 352),
        mov_mr(5, -72, 8),
        mov_rgs(8, 360),
        mov_mr(5, -80, 8),
        mov_rgs(8, 376),
        mov_mr(5, -88, 8),
        mov_rgs(8, 384),
        mov_mr(5, -96, 8),
        mov_rgs(8, 392),
        mov_mr(5, -104, 8),
        mov_rgs(8, 208),
        mov_mr(5, -112, 8),
        mov_rgs(8, 224),
        mov_mr(5, -120, 8),
        mov_rgs(8, 504),
        mov_mr(5, -128, 8),
        mov_rgs(8, 65496),
        mov_mr(5, -136, 8),
        mov_rgs(8, 496),
        mov_mr(5, -144, 8),
        mov_rgs(8, 63400),
        mov_mr(5, -152, 8),
        mov_rgs(8, 65528),
        mov_mr(5, -160, 8),
        mov_rgs(8, 69696),
        mov_mr(5, -168, 8),
        mov_rgs(8, 63408),
        mov_mr(5, -176, 8),
        mov_rgs(8, 69656),
        mov_mr(5, -184, 8),
        mov_rgs(8, 69664),
        mov_mr(5, -192, 8),
        mov_rgs(8, 69672),
        mov_mr(5, -200, 8),
        mov_rgs(8, 69680),
        mov_mr(5, -208, 8),
        mov_rgs(8, 69688),
        mov_mr(5, -216, 8)
    )
}

/// Save TC[70064] (ffi-cleanup-top) into the free try-frame slot [rbp-224] when ffi-p.
pub fn xa_air_m4b_tramp_try_ffi_save(ffi_p: Val, acc: Val) -> Val {
    if al_truthy(&(ffi_p)) {
        xa_asm(acc, mov_rgs(8, 70064), mov_mr(5, -224, 8))
    } else {
        acc
    }
}

/// Try trampoline segment B: catch barrier and handler install, thunk call, normal-return restore, and the
/// rt_try_catch TC restore.
pub fn xa_air_m4b_tramp_try_ir_b(acc: Val) -> Val {
    xa_asm(
        acc,
        call("rt_catch_barrier"),
        mov_gsr(344, 5),
        mov_gsr(352, 4),
        lea_rip(0, "rt_try_catch"),
        mov_gsr(360, 0),
        mov_gsr(376, 3),
        mov_gsr(384, 14),
        mov_gsr(392, 15),
        mov_ri(0, 0),
        mov_gsr(69656, 0),
        mov_gsr(69664, 0),
        mov_gsr(69672, 0),
        mov_gsr(69680, 0),
        mov_gsr(69688, 0),
        mov_gsr(69696, 0),
        mov_rgs(0, 400),
        mov_gsr(63408, 0),
        mov_rr(0, 4),
        sub_ri(0, 1048576),
        cmp_rr(0, 4),
        jcc("b", ".Lm4b_try_nw"),
        mov_ri(0, 0),
        label(".Lm4b_try_nw"),
        mov_rgs(1, 504),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_try_fok"),
        cmp_rr(0, 1),
        jcc("ae", ".Lm4b_try_fok"),
        mov_rr(0, 1),
        label(".Lm4b_try_fok"),
        mov_gsr(504, 0),
        mov_ri(0, 3),
        mov_gsr(320, 0),
        mov_rm(7, 5, -40),
        mov_ri(6, 0),
        mov_rr(2, 4),
        call("rt_call_clo"),
        mov_mr(5, -40, 0),
        mov_rm(8, 5, -56),
        mov_gsr(320, 8),
        mov_rm(8, 5, -64),
        mov_gsr(344, 8),
        mov_rm(8, 5, -72),
        mov_gsr(352, 8),
        mov_rm(8, 5, -80),
        mov_gsr(360, 8),
        mov_rm(8, 5, -88),
        mov_gsr(376, 8),
        mov_rm(8, 5, -96),
        mov_gsr(384, 8),
        mov_rm(8, 5, -104),
        mov_gsr(392, 8),
        mov_rm(8, 5, -112),
        mov_gsr(208, 8),
        mov_rm(8, 5, -120),
        mov_gsr(224, 8),
        mov_rm(8, 5, -128),
        mov_gsr(504, 8),
        mov_rm(8, 5, -144),
        mov_gsr(496, 8),
        mov_rm(8, 5, -152),
        mov_gsr(63400, 8),
        mov_rm(8, 5, -160),
        mov_gsr(65528, 8),
        mov_rm(8, 5, -168),
        mov_gsr(69696, 8),
        mov_rm(8, 5, -176),
        mov_gsr(63408, 8),
        mov_rm(8, 5, -184),
        mov_gsr(69656, 8),
        mov_rm(8, 5, -192),
        mov_gsr(69664, 8),
        mov_rm(8, 5, -200),
        mov_gsr(69672, 8),
        mov_rm(8, 5, -208),
        mov_gsr(69680, 8),
        mov_rm(8, 5, -216),
        mov_gsr(69688, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8),
        lea_rip(7, "m4b_str_ok_raw"),
        mov_ri(6, 2),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        jmp(".Lm4b_try_mkvec"),
        label("rt_try_catch"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_mr(5, -40, 0),
        mov_rm(8, 5, -56),
        mov_gsr(320, 8),
        mov_rm(8, 5, -64),
        mov_gsr(344, 8),
        mov_rm(8, 5, -72),
        mov_gsr(352, 8),
        mov_rm(8, 5, -80),
        mov_gsr(360, 8),
        mov_rm(8, 5, -88),
        mov_gsr(376, 8),
        mov_rm(8, 5, -96),
        mov_gsr(384, 8),
        mov_rm(8, 5, -104),
        mov_gsr(392, 8),
        mov_rm(8, 5, -112),
        mov_gsr(208, 8),
        mov_rm(8, 5, -120),
        mov_gsr(224, 8),
        mov_rm(8, 5, -128),
        mov_gsr(504, 8),
        mov_rm(8, 5, -144),
        mov_gsr(496, 8),
        mov_rm(8, 5, -152),
        mov_gsr(63400, 8),
        mov_rm(8, 5, -160),
        mov_gsr(65528, 8),
        mov_rm(8, 5, -168),
        mov_gsr(69696, 8),
        mov_rm(8, 5, -176),
        mov_gsr(63408, 8),
        mov_rm(8, 5, -184),
        mov_gsr(69656, 8),
        mov_rm(8, 5, -192),
        mov_gsr(69664, 8),
        mov_rm(8, 5, -200),
        mov_gsr(69672, 8),
        mov_rm(8, 5, -208),
        mov_gsr(69680, 8),
        mov_rm(8, 5, -216),
        mov_gsr(69688, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8)
    )
}

/// On a caught trap, unwind the c-str cleanup list back to the top saved at try entry when ffi-p.
pub fn xa_air_m4b_tramp_try_ffi_unwind(ffi_p: Val, acc: Val) -> Val {
    if al_truthy(&(ffi_p)) {
        xa_asm(
            acc,
            mov_rgs(0, 70064),
            mov_rm(7, 5, -224),
            cmp_rr(0, 7),
            jcc("e", ".Lm4b_try_noffi"),
            call("rt_ffi_cleanup_unwind"),
            label(".Lm4b_try_noffi")
        )
    } else {
        acc
    }
}

/// Try trampoline segment C: arena unwind, result vector build, epilogue, and the error entry stubs.
pub fn xa_air_m4b_tramp_try_ir_c(acc: Val) -> Val {
    xa_asm(
        acc,
        mov_rgs(0, 65496),
        mov_rm(1, 5, -136),
        cmp_rr(0, 1),
        jcc("be", ".Lm4b_try_noar"),
        mov_rr(7, 5),
        mov_ri(6, 0),
        call("rt_arena_unwind_to"),
        label(".Lm4b_try_noar"),
        lea_rip(7, "m4b_str_err_raw"),
        mov_ri(6, 3),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        label(".Lm4b_try_mkvec"),
        mov_ri(7, 2),
        lea_rm(6, 5, -48),
        call("rt_b_vec"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label(".Lm4b_try_notfn"),
        lea_rip(7, "m4b_msg_bad_try"),
        add_ri(7, 2),
        jmp("rt_fatal_str"),
        label(".Lm4b_try_nested"),
        lea_rip(7, "m4b_msg_sb_try"),
        add_ri(7, 2),
        jmp("rt_fatal_str")
    )
}

/// Drop the first n elements of list xs (tail-recursive).
pub fn xa_air_m4b_drop_n(n: Val, xs: Val) -> Val {
    if ((n <= 0) || xs.is_none()) {
        xs
    } else {
        xa_air_m4b_drop_n((n - 1), tail(xs))
    }
}

/// Patch forward numeric M4b try/unwind IR for tc-r15: push 15 (18 15) becomes push-i 7 (20 7); r15 save/reload is dropped.
/// The 14-instruction realigned arena-unwind call of rt_unwind_return (push rdi; push r9; ...; pop rdi) becomes a call
/// to rt_m4b_ur_arena_r15, an rbp-framed helper whose Win64 SEH record can describe its dynamic stack alignment.
pub fn xa_air_m4b_patch_r15_try_loop(ir: Val, acc: Val) -> Val {
    if ir.is_none() {
        reverse(acc)
    } else {
        let ins = head(ir);
        if (ins == vec![18, 15]) {
            xa_air_m4b_patch_r15_try_loop(tail(ir), cons(vec![20, 7], acc))
        } else if ((ins == vec![18, 7]) &&
            pairp(tail(ir)) &&
            (head(tail(ir)) == vec![18, 9]) &&
            (nth(8, ir) == vec![9, "rt_arena_unwind_to"]) &&
            (nth(13, ir) == vec![19, 7])) {
            xa_air_m4b_patch_r15_try_loop(xa_air_m4b_drop_n(14, ir), cons(vec![9, "rt_m4b_ur_arena_r15"], acc))
        } else if ((ins == vec![71, 392, 15]) || (ins == vec![2, 15, 5, -32])) {
            xa_air_m4b_patch_r15_try_loop(tail(ir), acc)
        } else {
            xa_air_m4b_patch_r15_try_loop(tail(ir), cons(ins, acc))
        }
    }
}

/// Emit M4b try/unwind trampolines with optional tc-r15 2-root mode (preserving exact stack frame offsets); ffi-p
/// selects the try trampoline that also unwinds c-str FFI buffers (see xa-air-m4b-tramp-try-unwind-ir-opts).
pub fn xa_air_m4b_tramp_try_unwind_ir_td(acc: Val, tc_r15_p: Val, ffi_p: Val) -> Val {
    if al_truthy(&(tc_r15_p)) {
        xa_asm(
            xa_rev_prepend(
                xa_air_m4b_patch_r15_try_loop(reverse(xa_air_m4b_tramp_try_unwind_ir_opts(None, ffi_p)), None),
                acc
            ),
            label("rt_m4b_ur_arena_r15"),
            push(5),
            mov_rr(5, 4),
            push(7),
            push(9),
            and_ri(4, -16),
            mov_rm(7, 9, 8),
            mov_rr(6, 9),
            call("rt_arena_unwind_to"),
            lea_rm(4, 5, -16),
            pop(9),
            pop(7),
            pop(5),
            ret()
        )
    } else {
        xa_air_m4b_tramp_try_unwind_ir_opts(acc, ffi_p)
    }
}

/// Emit M4b concurrency and sandbox trampolines for target flags: x86-64 Android (android-p, tc-r15) gets a raw-mode
/// `rt_jit_invoke_tramp` that tail-jumps to the entry with its arguments unpacked (the actor error hook runs through
/// it, so a trapping actor unwinds to its catch point instead of exiting the process) and returns nil for every
/// sandboxed (!jit) mode; Win64 and SysV keep xa-air-m4b-tramp-par-sb-ir-opts.
pub fn xa_air_m4b_tramp_par_sb_ir_td(acc: Val, tc_r15_p: Val, android_p: Val) -> Val {
    if (al_truthy(&(tc_r15_p)) && al_truthy(&(android_p))) {
        xa_asm(
            acc,
            label("rt_clone_thread"),
            mov_ri(0, -38),
            ret(),
            label("rt_sb_longjmp"),
            mov_rr(0, 7),
            mov_rgs(5, 344),
            mov_rgs(4, 352),
            mov_rgs(3, 376),
            mov_rgs(14, 384),
            mov_rgs(11, 360),
            jmp_r(11),
            label("rt_jit_invoke_tramp"),
            cmp_ri(1, 0),
            jcc("ne", ".Lm4b_jit_r15_deny"),
            mov_ri(0, 0),
            mov_gsr(200, 0),
            mov_rr(11, 7),
            jmp(".Lm4b_cclo_unpack"),
            label(".Lm4b_jit_r15_deny"),
            mov_ri(0, 7),
            ret()
        )
    } else {
        xa_air_m4b_tramp_par_sb_ir_opts(acc, tc_r15_p)
    }
}

/// Emit M4b concurrency and sandbox trampolines with optional tc-r15 mode (no Linux syscall/arch_prctl or r15 clobber).
pub fn xa_air_m4b_tramp_par_sb_ir_opts(acc: Val, tc_r15_p: Val) -> Val {
    if al_truthy(&(tc_r15_p)) {
        xa_asm(
            acc,
            label("rt_clone_thread"),
            mov_ri(0, -38),
            ret(),
            label("rt_sb_longjmp"),
            mov_rr(0, 7),
            mov_rgs(5, 344),
            mov_rgs(4, 352),
            mov_rgs(3, 376),
            mov_rgs(14, 384),
            mov_rgs(11, 360),
            jmp_r(11),
            label("rt_jit_invoke_tramp"),
            mov_ri(0, 7),
            ret()
        )
    } else {
        xa_air_m4b_tramp_par_sb_ir(acc)
    }
}

/// Emit M4b concurrency and sandbox trampolines: `rt_clone_thread` (Linux `clone`), `rt_sb_longjmp`, and `rt_jit_invoke_tramp`.
pub fn xa_air_m4b_tramp_par_sb_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        label("rt_clone_thread"),
        and_ri(2, -16),
        sub_ri(2, 32),
        mov_mr(2, 0, 7),
        mov_mr(2, 8, 6),
        mov_mr(2, 16, 1),
        mov_ri(0, 0),
        mov_mr(2, 24, 0),
        mov_ri(7, 331520),
        mov_rr(6, 2),
        mov_ri(2, 0),
        mov_ri(10, 0),
        mov_ri(8, 0),
        mov_ri(0, 56),
        syscall(),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_ct_parent"),
        mov_rm(14, 4, 0),
        mov_rm(15, 4, 8),
        mov_rm(3, 4, 16),
        add_ri(4, 32),
        mov_ri(7, 4097),
        mov_rr(6, 3),
        mov_ri(0, 158),
        syscall(),
        cmp_ri(0, 0),
        jcc("l", ".Lm4b_ct_fail"),
        mov_gsr(0, 3),
        mov_ri(5, 0),
        mov_rgs(12, 16),
        mov_rgs(13, 24),
        mov_rgs(0, 504),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_ct_slok"),
        mov_rr(0, 4),
        sub_ri(0, 262144),
        mov_gsr(504, 0),
        label(".Lm4b_ct_slok"),
        mov_rr(0, 14),
        mov_rr(7, 15),
        mov_ri(3, 7),
        mov_ri(14, 7),
        mov_ri(15, 7),
        call_r(0),
        xor_rr(7, 7),
        mov_ri(0, 60),
        syscall(),
        label(".Lm4b_ct_fail"),
        mov_ri(7, 1),
        mov_ri(0, 60),
        syscall(),
        label(".Lm4b_ct_parent"),
        ret(),
        label("rt_sb_longjmp"),
        mov_rr(0, 7),
        mov_rgs(5, 344),
        mov_rgs(4, 352),
        mov_rgs(3, 376),
        mov_rgs(14, 384),
        mov_rgs(15, 392),
        mov_rgs(11, 360),
        jmp_r(11),
        label("rt_jit_invoke_tramp"),
        mov_rgs(10, 512),
        mov_ri(0, 0),
        mov_gsr(200, 0),
        cmp_ri(1, 0),
        jcc("ne", ".Lm4b_jit_sb"),
        mov_rr(11, 7),
        jmp(".Lm4b_cclo_unpack"),
        label(".Lm4b_jit_sb"),
        mov_rgs(0, 504),
        cmp_rr(4, 0),
        jcc("be", "rt_sb_stack_err"),
        push(5),
        mov_rr(5, 4),
        push_i(5),
        push(3),
        push(14),
        push(15),
        push_i(7),
        push_i(7),
        sub_ri(4, 192),
        mov_mr(5, -56, 7),
        mov_mr(5, -64, 6),
        mov_mr(5, -72, 2),
        mov_mr(5, -80, 1),
        mov_mr(5, -88, 8),
        mov_mr(5, -96, 9),
        mov_mr(5, -104, 10),
        mov_rgs(11, 320),
        mov_mr(5, -112, 11),
        mov_rgs(11, 344),
        mov_mr(5, -120, 11),
        mov_rgs(11, 352),
        mov_mr(5, -128, 11),
        mov_rgs(11, 360),
        mov_mr(5, -136, 11),
        mov_rgs(11, 376),
        mov_mr(5, -144, 11),
        mov_rgs(11, 384),
        mov_mr(5, -152, 11),
        mov_rgs(11, 392),
        mov_mr(5, -160, 11),
        mov_rgs(11, 208),
        mov_mr(5, -168, 11),
        mov_rgs(11, 224),
        mov_mr(5, -176, 11),
        mov_rgs(11, 496),
        mov_mr(5, -184, 11),
        mov_rgs(11, 504),
        mov_mr(5, -192, 11),
        mov_rgs(11, 65496),
        mov_mr(5, -200, 11),
        mov_rgs(11, 408),
        mov_mr(5, -208, 11),
        mov_rgs(11, 416),
        mov_mr(5, -216, 11),
        mov_rgs(11, 424),
        mov_mr(5, -224, 11),
        mov_rgs(11, 368),
        mov_mr(5, -232, 11),
        call("rt_catch_barrier"),
        mov_gsr(344, 5),
        mov_gsr(352, 4),
        lea_rip(0, "rt_sb_catch"),
        mov_gsr(360, 0),
        mov_gsr(376, 3),
        mov_gsr(384, 14),
        mov_gsr(392, 15),
        mov_rm(0, 5, -88),
        mov_gsr(328, 0),
        mov_rm(0, 5, -96),
        mov_gsr(336, 0),
        mov_rm(0, 5, -104),
        mov_gsr(496, 0),
        mov_rm(0, 5, -80),
        mov_gsr(320, 0),
        cmp_ri(0, 2),
        jcc("ne", ".Lm4b_jit_stk"),
        mov_gsr(408, 12),
        mov_gsr(368, 13),
        mov_ri(0, 0),
        mov_gsr(416, 0),
        mov_gsr(424, 0),
        mov_rr(0, 12),
        mov_rm(1, 5, -96),
        add_rr(0, 1),
        jcc("b", ".Lm4b_jit_stk"),
        cmp_rr(0, 13),
        jcc("ae", ".Lm4b_jit_stk"),
        mov_rr(13, 0),
        label(".Lm4b_jit_stk"),
        mov_rgs(0, 65472),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_jit_hstk"),
        mov_gsr(504, 0),
        add_ri(0, 16646128),
        mov_rr(4, 0),
        jmp(".Lm4b_jit_invoke"),
        label(".Lm4b_jit_hstk"),
        mov_rr(0, 4),
        mov_ri(1, 1048576),
        cmp_rr(0, 1),
        jcc("ae", ".Lm4b_jit_sub"),
        mov_ri(0, 0),
        jmp(".Lm4b_jit_max"),
        label(".Lm4b_jit_sub"),
        sub_rr(0, 1),
        label(".Lm4b_jit_max"),
        mov_rgs(1, 504),
        cmp_rr(1, 0),
        jcc("ae", ".Lm4b_jit_invoke"),
        mov_gsr(504, 0),
        label(".Lm4b_jit_invoke"),
        mov_rm(11, 5, -56),
        mov_rm(6, 5, -64),
        mov_rm(2, 5, -72),
        call(".Lm4b_cclo_unpack"),
        mov_rgs(4, 352),
        mov_mr(5, -40, 0),
        mov_rm(0, 5, -80),
        cmp_ri(0, 2),
        jcc("ne", ".Lm4b_jit_rst"),
        mov_rgs(0, 368),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_jit_rst"),
        mov_rr(13, 0),
        label(".Lm4b_jit_rst"),
        mov_rm(8, 5, -112),
        mov_gsr(320, 8),
        mov_rm(8, 5, -120),
        mov_gsr(344, 8),
        mov_rm(8, 5, -128),
        mov_gsr(352, 8),
        mov_rm(8, 5, -136),
        mov_gsr(360, 8),
        mov_rm(8, 5, -144),
        mov_gsr(376, 8),
        mov_rm(8, 5, -152),
        mov_gsr(384, 8),
        mov_rm(8, 5, -160),
        mov_gsr(392, 8),
        mov_rm(8, 5, -168),
        mov_gsr(208, 8),
        mov_rm(8, 5, -176),
        mov_gsr(224, 8),
        mov_rm(8, 5, -184),
        mov_gsr(496, 8),
        mov_rm(8, 5, -192),
        mov_gsr(504, 8),
        mov_rm(8, 5, -232),
        mov_gsr(368, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8),
        mov_rgs(0, 65496),
        mov_rm(1, 5, -200),
        cmp_rr(0, 1),
        jcc("be", ".Lm4b_jit_noar"),
        mov_rm(7, 5, -200),
        mov_ri(6, 0),
        call("rt_arena_unwind_to_depth"),
        label(".Lm4b_jit_noar"),
        lea_rip(7, "m4b_str_ok_raw"),
        mov_ri(6, 2),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        jmp(".Lm4b_jit_mkvec"),
        label("rt_sb_catch"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_mr(5, -40, 0),
        mov_rm(0, 5, -80),
        cmp_ri(0, 2),
        jcc("ne", ".Lm4b_jcat_rst"),
        mov_rgs(0, 368),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_jcat_rst"),
        mov_rr(13, 0),
        label(".Lm4b_jcat_rst"),
        mov_rm(8, 5, -112),
        mov_gsr(320, 8),
        mov_rm(8, 5, -120),
        mov_gsr(344, 8),
        mov_rm(8, 5, -128),
        mov_gsr(352, 8),
        mov_rm(8, 5, -136),
        mov_gsr(360, 8),
        mov_rm(8, 5, -144),
        mov_gsr(376, 8),
        mov_rm(8, 5, -152),
        mov_gsr(384, 8),
        mov_rm(8, 5, -160),
        mov_gsr(392, 8),
        mov_rm(8, 5, -168),
        mov_gsr(208, 8),
        mov_rm(8, 5, -176),
        mov_gsr(224, 8),
        mov_rm(8, 5, -184),
        mov_gsr(496, 8),
        mov_rm(8, 5, -192),
        mov_gsr(504, 8),
        mov_rm(8, 5, -232),
        mov_gsr(368, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8),
        mov_rgs(0, 65496),
        mov_rm(1, 5, -200),
        cmp_rr(0, 1),
        jcc("be", ".Lm4b_jcat_noar"),
        mov_rm(7, 5, -200),
        mov_ri(6, 0),
        call("rt_arena_unwind_to_depth"),
        label(".Lm4b_jcat_noar"),
        lea_rip(7, "m4b_str_err_raw"),
        mov_ri(6, 3),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        label(".Lm4b_jit_mkvec"),
        mov_ri(7, 2),
        lea_rm(6, 5, -48),
        call("rt_b_vec"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_rr(4, 5),
        pop(5),
        ret()
    )
}

/// Emit M4b x86-64 SHA-NI multi-block SHA-256 compressor trampoline `rt_sha256_blocks_shani(rdi=st_u32x8, rsi=blk, rdx=nblocks)`.
/// Frameless leaf: preserves all callee-saved registers and clobbers only rsi, rdx, r8, xmm0..xmm10.
pub fn xa_air_m4b_tramp_shani_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        label("rt_sha256_blocks_shani"),
        cmp_ri(2, 0),
        jcc("le", ".Lm4b_shani_ret"),
        movdqu_xm(4, 7, 0),
        movdqu_xm(5, 7, 16),
        pshufd_xxi(4, 4, 27),
        pshufd_xxi(5, 5, 27),
        movdqa_xx(1, 5),
        punpckhqdq_xx(1, 4),
        movdqa_xx(2, 5),
        punpcklqdq_xx(2, 4),
        lea_rip(8, "m4b_shani_shuf"),
        movdqu_xm(8, 8, 0),
        lea_rip(8, "m4b_shani_k32"),
        label(".Lm4b_shani_blk_lp"),
        xa_rt_act_emit_shani_64rounds_onto,
        add_ri(6, 64),
        sub_ri(2, 1),
        jcc("ne", ".Lm4b_shani_blk_lp"),
        movdqa_xx(4, 2),
        punpckhqdq_xx(4, 1),
        movdqa_xx(5, 2),
        punpcklqdq_xx(5, 1),
        pshufd_xxi(4, 4, 27),
        pshufd_xxi(5, 5, 27),
        movdqu_mx(7, 0, 4),
        movdqu_mx(7, 16, 5),
        label(".Lm4b_shani_ret"),
        ret()
    )
}

/// Assemble the startup path, leaving out the generic dispatcher only for a proven custom CLI export.
pub fn xa_air_m4b_trampoline_ir_opts(cli_main_p: Val) -> Val {
    let a0 = xa_air_m4b_tramp_start_prefix_ir(None);
    let a1 = xa_asm(a0, jcc("e", (if al_truthy(&(cli_main_p)) { ".Lm4b_exit0" } else { ".Lm4b_nocli" })));
    let a2 = xa_air_m4b_tramp_start_custom_ir(a1);
    let a3 = (if al_truthy(&(cli_main_p)) { a2 } else { xa_air_m4b_tramp_start_generic_ir(a2) });
    let a4 = xa_air_m4b_tramp_cli_helpers_ir(xa_air_m4b_tramp_start_exit_ir(a3));
    let a5 = (if al_truthy(&(cli_main_p)) { a4 } else { xa_air_m4b_tramp_cli_call_ir(a4) });
    reverse(
        {
            let __th_1 = a5;
            let __th_2 = xa_air_m4b_tramp_clo_ir(__th_1);
            let __th_3 = xa_air_m4b_tramp_try_unwind_ir(__th_2);
            let __th_4 = xa_air_m4b_tramp_par_sb_ir(__th_3);
            xa_air_m4b_tramp_shani_ir(__th_4)
        }
    )
}

/// General-purpose trampoline layout used by JIT hosts and by template/self-test tooling.
pub fn xa_air_m4b_trampoline_ir() -> Val {
    xa_air_m4b_trampoline_ir_opts(None)
}

/// Smallest cons-cell count shipped as a static image, below the 250..1,000-cell AST parts of 150-line functions.
pub fn xa_qs_min_cells() -> Val {
    128
}

/// Whether images `imgs` (`(qid bytes ncells)`) total 64Ki+ cells, the compiler-sized case `xa-qs-prefault-ir` serves.
pub fn xa_qs_prefault_p(imgs: Val, n: Val) -> Val {
    if imgs.is_none() {
        (n >= 65536)
    } else {
        xa_qs_prefault_p(tail(imgs), al_wrap((n + nth(2, head(imgs)))))
    }
}

/// True for the `__xa_vec_lit` / `__xa_map_lit` heads that make a quoted pair a vector or map literal.
pub fn xa_qs_marker_p(hd: Val) -> Val {
    if symbolp(hd) {
        if (!hd.is_none()) {
            {
                let s = hd.to_string();
                ((s == "__xa_vec_lit") || (s == "__xa_map_lit"))
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Count the cons cells of the quoted data on the work stack `stk` while every atom has a static encoding (nil,
/// numbers, strings, symbols); -1 at the first vector or map literal or other value.
pub fn xa_qs_cells_loop(stk: Val, n: Val) -> Val {
    if stk.is_none() {
        n
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if x.is_none() {
            xa_qs_cells_loop(rem, n)
        } else if pairp(x) {
            if al_truthy(&(xa_qs_marker_p(head(x)))) {
                -1
            } else {
                xa_qs_cells_loop(cons(head(x), cons(tail(x), rem)), al_wrap((n + 1)))
            }
        } else if (numberp(x) || f64p(x) || stringp(x) || symbolp(x)) {
            xa_qs_cells_loop(rem, n)
        } else {
            -1
        }
    }
}

/// True when quoted datum `qv` ships as a lazily fixed static image: an encodable pair of at least
/// `xa-qs-min-cells` cells.
pub fn xa_qs_static_p(qv: Val) -> Val {
    (pairp(qv) && (xa_qs_cells_loop(vec![qv], 0) >= xa_qs_min_cells()))
}

/// `(slot-label . descriptor-label)` pairs for the static quotes one function compile added to the quote list `qs`
/// (its entries in front of the pre-compile list `old`).
pub fn xa_qs_new_lbls(qs: Val, old: Val, mod_: Val, acc: Val) -> Val {
    if (qs.is_none() || al_eq(qs, old)) {
        acc
    } else {
        let ent = head(qs);
        xa_qs_new_lbls(tail(qs), old, mod_, if al_truthy(&(xa_qs_static_p(tail(ent)))) {
            cons(cons(xa_obj_sym("xq_", head(ent), mod_), xa_obj_sym("xqd_", head(ent), mod_)), acc)
        } else {
            acc
        })
    }
}

/// Descriptor label paired with static quote slot label `s` in `lbls`, else nil.
pub fn xa_qs_lbl_desc(s: Val, lbls: Val) -> Val {
    if lbls.is_none() {
        None
    } else if (s == head(head(lbls))) {
        tail(head(lbls))
    } else {
        xa_qs_lbl_desc(s, tail(lbls))
    }
}

/// Descriptor label of the first static quote slot among an instruction's operands `ops`, else nil.
pub fn xa_qs_ins_desc(ops: Val, lbls: Val) -> Val {
    if (!pairp(ops)) {
        None
    } else if stringp(head(ops)) {
        let d = xa_qs_lbl_desc(head(ops), lbls);
        if d.is_none() {
            xa_qs_ins_desc(tail(ops), lbls)
        } else {
            d
        }
    } else {
        xa_qs_ins_desc(tail(ops), lbls)
    }
}

/// Rewrite one function's final IR so every instruction touching a static quote slot first runs
/// `push rdi; lea rdi, [descriptor]; call xa_qs_chk; pop rdi`, which leaves the flags and all registers intact.
pub fn xa_qs_rewrite_ir(ir: Val, lbls: Val, acc: Val) -> Val {
    if ir.is_none() {
        reverse(acc)
    } else {
        let ins = head(ir);
        let d = (if pairp(ins) { xa_qs_ins_desc(tail(ins), lbls) } else { None });
        xa_qs_rewrite_ir(tail(ir), lbls, cons(
            ins,
            if d.is_none() {
                acc
            } else {
                cons(vec![19, 7], cons(vec![9, "xa_qs_chk"], cons(vec![15, 7, d], cons(vec![18, 7], acc))))
            }
        ))
    }
}

/// Shared source-table index for `lbl`, returning #(word nidx back st) with the field word `(index << 3) | tag`;
/// `st` is #(mod src-map src-rev nsrc header-word).
pub fn xa_qs_src_word(lbl: Val, tag: Val, nidx: Val, back: Val, st: Val) -> Val {
    let hit = xa_sb_get_val(lbl, al_at(st, 1));
    if hit.is_none() {
        let idx = al_at(st, 3);
        vec![
            (al_wrap((idx << 3)) | tag),
            nidx,
            back,
            vec![
                al_at(st, 0),
                xa_sb_put(lbl, idx, al_at(st, 1)),
                cons(lbl, al_at(st, 2)),
                al_wrap((idx + 1)),
                al_at(st, 4)
            ]
        ]
    } else {
        vec![(al_wrap((hit << 3)) | tag), nidx, back, st]
    }
}

/// Encode one image field: a pair takes the next cell index (queued on `back`), nil and fixnums are literal words,
/// and other atoms become source placeholders (interning symbols, strings and bignums exactly like
/// `xa-init-preintern-qval`, and adding one eager quote per f64 atom). Returns #(word nidx back st).
pub fn xa_qs_enc(x: Val, nidx: Val, back: Val, st: Val) -> Val {
    if x.is_none() {
        vec![7, nidx, back, st]
    } else if pairp(x) {
        vec![al_wrap((al_wrap((nidx * 24)) + 1)), al_wrap((nidx + 1)), cons(x, back), st]
    } else if f64p(x) {
        let pr = xa_cmod_add_quote(x, al_at(st, 0));
        xa_qs_src_word(xa_obj_sym("xq_", head(pr), tail(pr)), 2, nidx, back, map_put(st, 0, tail(pr)))
    } else if numberp(x) {
        if al_truthy(&(xa_fixnum_fits(x))) {
            vec![(x * 8), nidx, back, st]
        } else {
            let pr = xa_cmod_intern_big(x.to_string(), al_at(st, 0));
            xa_qs_src_word(xa_obj_sym("xbig_", head(pr), tail(pr)), 2, nidx, back, map_put(st, 0, tail(pr)))
        }
    } else if stringp(x) {
        if (x.len() == 0) {
            xa_qs_src_word("rt_val_empty_str", 2, nidx, back, st)
        } else {
            let pr = xa_cmod_intern_str(x, al_at(st, 0));
            xa_qs_src_word(xa_obj_sym("xstr_", head(pr), tail(pr)), 4, nidx, back, map_put(st, 0, tail(pr)))
        }
    } else {
        let low = string_downcase(x.to_string());
        if (low == "t") {
            xa_qs_src_word("rt_val_t", 2, nidx, back, st)
        } else {
            let pr = xa_cmod_intern_sym(low, al_at(st, 0));
            xa_qs_src_word(xa_obj_sym("xsym_", head(pr), tail(pr)), 2, nidx, back, map_put(st, 0, tail(pr)))
        }
    }
}

/// Little-endian 8-byte image word for `w`; a tagged fixnum word may leave the fixnum range, so wide values are
/// split into two's-complement 32-bit halves exactly like `xa-push-u64-raw`.
pub fn xa_qs_word_bytes(w: Val) -> Val {
    if ((w >= -1152921504606846976) && (w <= 1152921504606846975)) {
        bytes_u64(w)
    } else {
        let lo = al_mod(w, 4294967296);
        let hi = al_mod(al_div((w - lo), 4294967296), 4294967296);
        bytes_concat(vec![bytes_u32(lo), bytes_u32(hi)])
    }
}

/// Emit image cells in index order from the FIFO `front` / `back` (back reversed) of queued pairs, returning
/// #(reversed-8-byte-words next-cell-index st); each cell is the pair header word, its car and its cdr.
pub fn xa_qs_img_loop(front: Val, back: Val, nidx: Val, acc: Val, st: Val) -> Val {
    if pairp(front) {
        let p = head(front);
        let rc = xa_qs_enc(head(p), nidx, back, st);
        let rd = xa_qs_enc(tail(p), al_at(rc, 1), al_at(rc, 2), al_at(rc, 3));
        let st2 = al_at(rd, 3);
        xa_qs_img_loop(tail(front), al_at(rd, 2), al_at(rd, 1), cons(xa_qs_word_bytes(al_at(rd, 0)), cons(xa_qs_word_bytes(al_at(rc, 0)), cons(al_at(st2, 4), acc))), st2)
    } else if pairp(back) {
        xa_qs_img_loop(reverse(back), None, nidx, acc, st)
    } else {
        vec![acc, nidx, st]
    }
}

/// Encode every static quote of `sq` (`(qid . datum)` entries in emission order, root pair at cell 0), returning
/// #(image-records st) with forward `(qid bytes ncells)` records.
pub fn xa_qs_images_loop(sq: Val, acc: Val, st: Val) -> Val {
    if sq.is_none() {
        vec![reverse(acc), st]
    } else {
        let ent = head(sq);
        let r = xa_qs_img_loop(vec![tail(ent)], None, 1, None, st);
        xa_qs_images_loop(tail(sq), cons(vec![head(ent), bytes_concat(reverse(al_at(r, 0))), al_at(r, 1)], acc), al_at(r, 2))
    }
}

/// Static quote entries of the emission-ordered quote list `rquos`, kept in order.
pub fn xa_qs_static_quos(rquos: Val, acc: Val) -> Val {
    if rquos.is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_qs_static_p(tail(head(rquos))))) {
        xa_qs_static_quos(tail(rquos), cons(head(rquos), acc))
    } else {
        xa_qs_static_quos(tail(rquos), acc)
    }
}

/// True when quote id `qid` belongs to one of the static entries `sq`.
pub fn xa_qs_qid_in_p(qid: Val, sq: Val) -> Val {
    if sq.is_none() {
        None
    } else if (qid == head(head(sq))) {
        true
    } else {
        xa_qs_qid_in_p(qid, tail(sq))
    }
}

/// The emission-ordered quote list `rquos` without the static entries `sq`: the quotes `xa_init_program` builds.
pub fn xa_qs_eager_quos(rquos: Val, sq: Val, acc: Val) -> Val {
    if rquos.is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_qs_qid_in_p(head(head(rquos)), sq))) {
        xa_qs_eager_quos(tail(rquos), sq, acc)
    } else {
        xa_qs_eager_quos(tail(rquos), sq, cons(head(rquos), acc))
    }
}

/// Prepend the 8-aligned image records of `imgs` onto the reversed data accumulator `acc`.
pub fn xa_qs_img_items(imgs: Val, mod_: Val, acc: Val) -> Val {
    if imgs.is_none() {
        acc
    } else {
        let im = head(imgs);
        xa_qs_img_items(tail(imgs), mod_, cons(vec![48, nth(1, im)], cons(vec![0, xa_obj_sym("xqi_", head(im), mod_)], cons(vec![50], acc))))
    }
}

/// Prepend one 40-byte descriptor per image (flag, spin lock, image address, cell count, quote slot address).
pub fn xa_qs_desc_items(imgs: Val, mod_: Val, acc: Val) -> Val {
    if imgs.is_none() {
        acc
    } else {
        let qid = head(head(imgs));
        xa_qs_desc_items(tail(imgs), mod_, {
            let __th_1 = acc;
            let __th_2 = cons(vec![0, xa_obj_sym("xqd_", qid, mod_)], __th_1);
            let __th_3 = cons(vec![46, 0], __th_2);
            let __th_4 = cons(vec![46, 0], __th_3);
            let __th_5 = cons(vec![47, xa_obj_sym("xqi_", qid, mod_)], __th_4);
            let __th_6 = cons(vec![46, nth(2, head(imgs))], __th_5);
            cons(vec![47, xa_obj_sym("xq_", qid, mod_)], __th_6)
        })
    }
}

/// Prepend the source table entries (labels in index order) onto `acc`.
pub fn xa_qs_src_items(lbls: Val, acc: Val) -> Val {
    if lbls.is_none() {
        acc
    } else {
        xa_qs_src_items(tail(lbls), cons(vec![47, head(lbls)], acc))
    }
}

/// User-data records of the static images, appended after the ordinary user data: images, descriptors and the
/// source table, bracketed by the `xa_qs_lo` / `xa_qs_hi` range that the startup pre-COW helper write-faults.
pub fn xa_qs_data(imgs: Val, srcs: Val, mod_: Val) -> Val {
    reverse(
        {
            let __th_1 = vec![vec![0, "xa_qs_lo"], vec![50]];
            let __th_2 = xa_qs_img_items(imgs, mod_, __th_1);
            let __th_3 = cons(vec![50], __th_2);
            let __th_4 = xa_qs_desc_items(imgs, mod_, __th_3);
            let __th_5 = cons(vec![0, "xa_qs_src"], __th_4);
            let __th_6 = xa_qs_src_items(srcs, __th_5);
            cons(vec![0, "xa_qs_hi"], __th_6)
        }
    )
}

/// Append one field fix of `xa_qs_fix` for the word at `[rdx+off]` (rsi = image base, r8 = source table): tag 1
/// relocates a cell pointer, tag 2 loads the source slot, tag 4 tags the source string address; other words stay.
pub fn xa_qs_fix_field_ir(off: Val, sfx: Val, acc: Val) -> Val {
    let la = concat(".Lxa_qs_fa", sfx);
    let lb = concat(".Lxa_qs_fb", sfx);
    let le = concat(".Lxa_qs_fe", sfx);
    xa_asm(
        acc,
        mov_rm(0, 2, off),
        mov_rr(9, 0),
        and_ri(9, 7),
        cmp_ri(9, 1),
        jcc("ne", la),
        add_rr(0, 6),
        mov_mr(2, off, 0),
        jmp(le),
        label(la),
        cmp_ri(9, 2),
        jcc("ne", lb),
        shr_ri(0, 3),
        mov_rx64(0, 8, 0),
        mov_rm(0, 0, 0),
        mov_mr(2, off, 0),
        jmp(le),
        label(lb),
        cmp_ri(9, 4),
        jcc("ne", le),
        shr_ri(0, 3),
        mov_rx64(0, 8, 0),
        add_ri(0, 2),
        mov_mr(2, off, 0),
        label(le)
    )
}

/// Raw `xa_qs_chk` / `xa_qs_fix` routines (forward IR). `xa_qs_chk` (rdi = descriptor) returns at once when the
/// descriptor flag is set; otherwise it takes the descriptor's spin lock, runs `xa_qs_fix` unless another thread
/// already did, publishes the flag and unlocks, saving the flags and every register it touches. `xa_qs_fix` fixes
/// every car and cdr of the image, then stores the tagged root (image + 1) into the quote slot.
pub fn xa_qs_routines_ir() -> Val {
    let pushfq = bytes_byte(156);
    let popfq = bytes_byte(157);
    let a0 = xa_asm(
        None,
        label("xa_qs_chk"),
        ascii(pushfq),
        push(0),
        mov_rm(0, 7, 0),
        test_rr(0, 0),
        jcc("e", ".Lxa_qs_slow"),
        pop(0),
        ascii(popfq),
        ret(),
        label(".Lxa_qs_slow"),
        push(1),
        push(2),
        push(6),
        push(8),
        push(9),
        push(10),
        push(11),
        label(".Lxa_qs_retry"),
        mov_rm(0, 7, 0),
        test_rr(0, 0),
        jcc("ne", ".Lxa_qs_out"),
        mov_ri(0, 0),
        mov_ri(1, 1),
        lock_cmpxchg_mr(7, 8, 1),
        jcc("ne", ".Lxa_qs_spin"),
        mov_rm(0, 7, 0),
        test_rr(0, 0),
        jcc("ne", ".Lxa_qs_unlock"),
        call("xa_qs_fix"),
        mov_ri(0, 1),
        mov_mr(7, 0, 0),
        label(".Lxa_qs_unlock"),
        mov_ri(0, 0),
        mov_mr(7, 8, 0),
        jmp(".Lxa_qs_out"),
        label(".Lxa_qs_spin"),
        pause(),
        jmp(".Lxa_qs_retry"),
        label(".Lxa_qs_out"),
        pop(11),
        pop(10),
        pop(9),
        pop(8),
        pop(6),
        pop(2),
        pop(1),
        pop(0),
        ascii(popfq),
        ret(),
        label("xa_qs_fix"),
        mov_rm(6, 7, 16),
        mov_rm(1, 7, 24),
        lea_rm(2, 6, 8),
        lea_rip(8, "xa_qs_src"),
        label(".Lxa_qs_cell"),
        test_rr(1, 1),
        jcc("e", ".Lxa_qs_done")
    );
    let a1 = xa_qs_fix_field_ir(8, "d", xa_qs_fix_field_ir(0, "a", a0));
    reverse(
        xa_asm(
            a1,
            add_ri(2, 24),
            sub_ri(1, 1),
            jmp(".Lxa_qs_cell"),
            label(".Lxa_qs_done"),
            mov_rm(0, 7, 32),
            lea_rm(9, 6, 1),
            mov_mr(0, 0, 9),
            ret()
        )
    )
}

/// Startup IR run first in `xa_init_program` when static images exist (skipped for sandbox workers and under
/// ALIEN_NO_PREFAULT=1): a kind-1 runtime helper write-faults the image range `[xa_qs_lo, xa_qs_hi)` with
/// value-preserving CAS, and, because the small init program no longer trips the runtime's own init-time prefault
/// (`rt_w1s_init_code_span` is 0), a second helper prefaults the fresh nursery the compile allocates into
/// (`rt_nur_rsv_base` + 512 KiB up to nursery size + 1 MiB, capped at the reservation end and 64 MiB).
pub fn xa_qs_prefault_ir(envlbl: Val) -> Val {
    reverse(
        xa_asm(
            None,
            mov_rrip(0, "rt_opt_sbworker"),
            cmp_ri(0, 0),
            jcc("ne", ".Lxa_qs_pf_done"),
            lea_rip(7, envlbl),
            add_ri(7, 2),
            mov_ri(6, 18),
            call("rt_w1s_env_flag1"),
            cmp_ri(0, 0),
            jcc("ne", ".Lxa_qs_pf_done"),
            call("rt_w1s_init_code_span"),
            cmp_ri(0, 0),
            jcc("ne", ".Lxa_qs_pf_img"),
            mov_rrip(6, "rt_nur_rsv_base"),
            cmp_ri(6, 0),
            jcc("e", ".Lxa_qs_pf_img"),
            mov_rgs(2, 32),
            add_rr(2, 6),
            add_ri(2, 1048576),
            add_ri(6, 524288),
            mov_rrip(0, "rt_nur_rsv_end"),
            cmp_rr(2, 0),
            jcc("be", ".Lxa_qs_pf_e1"),
            mov_rr(2, 0),
            label(".Lxa_qs_pf_e1"),
            mov_rr(0, 6),
            add_ri(0, 67108864),
            cmp_rr(2, 0),
            jcc("be", ".Lxa_qs_pf_e2"),
            mov_rr(2, 0),
            label(".Lxa_qs_pf_e2"),
            cmp_rr(6, 2),
            jcc("ae", ".Lxa_qs_pf_img"),
            mov_ri(7, 1),
            call("rt_w1s_helper_spawn"),
            label(".Lxa_qs_pf_img"),
            mov_ri(7, 1),
            lea_rip(6, "xa_qs_lo"),
            lea_rip(2, "xa_qs_hi"),
            call("rt_w1s_helper_spawn"),
            label(".Lxa_qs_pf_done")
        )
    )
}

/// `xa-air-m4b-compile-init-program` for the par-fused M4b paths, whose workers rewrote every static quote slot load
/// (`xa-qs-rewrite-ir`). Returns `((cmod . sst) . qs-data)`: static quotes are left out of `xa_init_program` (their
/// atoms are interned and each f64 atom gets an eager quote), the startup prefault IR and the `xa_qs_*` routines are
/// added, and `qs-data` holds the image records for `xa-air-m4b-user-data-qs`. Without static quotes the result is
/// exactly the plain init program with nil data.
pub fn xa_air_m4b_compile_init_program_qs(cmod: Val, top_fn: Val, sst: Val) -> Val {
    let qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None);
    let sq = xa_qs_static_quos(reverse(xa_cmod_xcmquos(qmod0)), None);
    if sq.is_none() {
        cons(xa_air_m4b_init_program_core(qmod0, reverse(xa_cmod_xcmquos(qmod0)), top_fn, sst, None), None)
    } else {
        let st0 = vec![qmod0, HashMap::new(), None, 0, bytes_u64(6152)];
        let ir = xa_qs_images_loop(sq, None, st0);
        let st1 = al_at(ir, 1);
        let epr = xa_cmod_intern_str("ALIEN_NO_PREFAULT=", al_at(st1, 0));
        let qmod1 = tail(epr);
        let pre_ir = if al_truthy(&(xa_qs_prefault_p(al_at(ir, 0), 0))) {
            xa_qs_prefault_ir(xa_obj_sym("xstr_", head(epr), qmod1))
        } else {
            None
        };
        let eager = xa_qs_eager_quos(reverse(xa_cmod_xcmquos(qmod1)), sq, None);
        let ipr = xa_air_m4b_init_program_core(qmod1, eager, top_fn, sst, pre_ir);
        let sst2 = xa_stream_add_ir(xa_qs_routines_ir(), 4194304, tail(ipr));
        cons(cons(head(ipr), sst2), xa_qs_data(al_at(ir, 0), reverse(al_at(st1, 2)), qmod1))
    }
}

/// Build pooled AOT data, then append the separately laid-out static quote images when present.
pub fn xa_air_m4b_user_data_qs(mod_: Val, qsd: Val) -> Val {
    let data = xa_build_user_data_pooled(mod_);
    if qsd.is_none() {
        data
    } else {
        xa_append_fast(data, qsd)
    }
}

/// Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment.
pub fn xa_air_m4b_compile_init_program(cmod: Val, top_fn: Val, sst: Val) -> Val {
    let qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None);
    xa_air_m4b_init_program_core(qmod0, reverse(xa_cmod_xcmquos(qmod0)), top_fn, sst, None)
}

/// Init program body over the code-reset module `qmod0`, building the emission-ordered quotes `rquos`; the forward
/// IR `pre-ir` runs right after the prologue, before symbol interning.
pub fn xa_air_m4b_init_program_core(qmod0: Val, rquos: Val, top_fn: Val, sst: Val, pre_ir: Val) -> Val {
    let initregs = vec![3, 14, 15];
    let ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None);
    if (xa_list_len(rquos) >= 16) {
        let pi = xa_init_preintern_quotes(rquos, 0, 0, 0, None, qmod0);
        let maxs = nth(0, pi);
        let totw = nth(1, pi);
        let wquos = nth(2, pi);
        let smod2 = nth(3, pi);
        let nslots0 = (3 + maxs);
        let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
        let objpfx = xa_cmod_xcmobjpfx(smod2);
        let pbuf0 = xa_asm(None, label("xa_init_program"));
        let pbuf1 = xa_rt_pro_with(nslots, 0, pbuf0);
        let pbuf2 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, xa_rev_prepend(pre_ir, pbuf1));
        let pbuf3 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, pbuf2);
        let sst1 = xa_stream_add_ir(xa_peephole_for_mod(reverse(pbuf3), smod2), 4194304, sst);
        let sst2 = xa_init_stream_par_quotes(wquos, rquos, totw, 0, xa_cmod_o2_p(smod2), smod2, 4194304, sst1);
        let fbuf = xa_asm(None, call("rt_freeze_const_globals"));
        let topcode = if xa_cmod_xcmtops(smod2).is_none() {
            None
        } else {
            xa_asm(None, call(concat("xfn_", top_fn)))
        };
        let tpr = xa_emit_init_topcode(topcode, true, smod2, fbuf);
        let smod2b = tail(tpr);
        let tbuf = xa_rt_epi_onto(head(tpr));
        let sst3 = xa_stream_add_ir(xa_peephole_for_mod(reverse(tbuf), smod2b), 4194304, sst2);
        let smod3 = xa_cmod_upd(smod2b, _code, None);
        cons(smod3, sst3)
    } else {
        let rq = xa_init_quotes_loop(rquos, ctx0, qmod0);
        let ctx2 = head(rq);
        let qmod1 = tail(rq);
        let quocode = reverse(xa_cmod_xcmcode(qmod1));
        let smod2 = xa_cmod_upd(qmod1, _code, None);
        let objpfx = xa_cmod_xcmobjpfx(smod2);
        let nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2));
        let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
        let buf = xa_asm(None, label("xa_init_program"));
        let buf_2 = xa_rt_pro_with(nslots, 0, buf);
        let buf_3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, xa_rev_prepend(pre_ir, buf_2));
        let buf_4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_3);
        let buf_5 = xa_rev_prepend(quocode, buf_4);
        let buf_6 = xa_asm(buf_5, call("rt_freeze_const_globals"));
        let topcode = if xa_cmod_xcmtops(smod2).is_none() {
            None
        } else {
            xa_asm(None, call(concat("xfn_", top_fn)))
        };
        let tpr = xa_emit_init_topcode(topcode, true, smod2, buf_6);
        let smod2b = tail(tpr);
        let buf_7 = xa_rt_epi_onto(head(tpr));
        let opt = xa_peephole_for_mod(reverse(buf_7), smod2b);
        let sst2 = xa_stream_add_ir(opt, 4194304, sst);
        let smod3 = xa_cmod_upd(smod2b, _code, None);
        cons(smod3, sst2)
    }
}

/// Resolve referenced builtin closure labels (`rt_clo_*`) to their underlying runtime function names as tree-shaking roots.
pub fn xa_air_m4b_bclo_target_fns(refs: Val, tbl: Val, acc: Val) -> Val {
    if refs.is_none() {
        acc
    } else {
        let hit = xa_sb_get(head(refs), tbl);
        if hit.is_none() {
            xa_air_m4b_bclo_target_fns(tail(refs), tbl, acc)
        } else {
            xa_air_m4b_bclo_target_fns(tail(refs), tbl, cons(nth(0, tail(hit)), acc))
        }
    }
}

/// Deduplicate a concatenated list of builtin closure label names while preserving first-seen order.
pub fn xa_air_m4b_merge_bclos_loop(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let x = head(xs);
        if (xa_sb_get(x, seen)).is_none() {
            xa_air_m4b_merge_bclos_loop(tail(xs), xa_sb_put(x, true, seen), cons(x, acc))
        } else {
            xa_air_m4b_merge_bclos_loop(tail(xs), seen, acc)
        }
    }
}

/// Merge two builtin-closure reference lists without duplicates.
pub fn xa_air_m4b_merge_bclos(a: Val, b: Val) -> Val {
    xa_air_m4b_merge_bclos_loop(xa_append_fast(a, b), HashMap::new(), None)
}

/// Runtime functions the fixed M4b trampolines, startup and CLI paths call in every static ELF, whatever the program
/// (`rt_w2p_alloc_vec_nil` and `rt_rem_slot` build a quoted vector too wide for init-frame staging in place).
pub fn xa_air_m4b_static_rt_roots() -> Val {
    vec![
        "rt_gc_run",
        "rt_intern_buf",
        "rt_err_notfn",
        "rt_err_arity",
        "rt_err_arity_clo",
        "rt_err_type",
        "rt_err_i64_val",
        "rt_err_catch_depth",
        "rt_fatal_str",
        "rt_b_vec",
        "rt_arena_unwind_to",
        "rt_arena_unwind_to_depth",
        "rt_sigaction_ign_pipe",
        "rt_init_main_stk",
        "rt_w1s_init_heap",
        "rt_freeze_const_globals",
        "rt_find_export",
        "rt_write_cstr",
        "rt_write_all",
        "rt_w1s_str_from_cstr",
        "rt_b_cons",
        "rt_b_reverse",
        "rt_cstr_to_num",
        "rt_b_f64",
        "rt_prim_oob",
        "rt_sb_stack_err",
        "rt_alloc",
        "rt_alloc_slow",
        "rt_rem_slot",
        "rt_w2p_alloc_vec_nil",
        "rt_cli_env_telemetry",
        "rt_print_profile"
    ]
}

/// Runtime calls only the generic startup dispatcher emits; an exported xa-cli-main already owns argument handling.
pub fn xa_air_m4b_generic_cli_roots() -> Val {
    vec![
        "rt_b_format_sexp",
        "rt_b_string_to_number",
        "rt_b_number_to_string",
        "rt_b_parse_lisp",
        "rt_cli_args_list",
        "rt_b_car",
        "rt_apply_list",
        "rt_w2s_cstr_len",
        "rt_cli_file_arg",
        "rt_cli_aln_file_arg",
        "rt_cli_aln_manifest",
        "rt_cli_validate_flags",
        "rt_cli_run_repl",
        "rt_cli_run_comp_daemon",
        "rt_cli_emit_result"
    ]
}

/// Prove the startup lookup succeeds using the same export rules as xa-build-user-data, not mere name presence.
pub fn xa_air_m4b_main_export_p(cmod: Val) -> Val {
    let nm = "xa-cli-main";
    if al_truthy(&(xa_sb_has_p(nm, xa_cmod_xcmfuns(cmod)))) {
        if al_truthy(&(xa_str_in_list_p(nm, xa_cmod_xcmfunord(cmod)))) {
            {
                let exps = xa_cmod_xcmexports(cmod);
                if exps.is_none() {
                    (xa_sb_get_val(nm, xa_cmod_xcmlocals(cmod))).is_none()
                } else {
                    xa_str_in_list_p(nm, exps)
                }
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking.
pub fn xa_air_m4b_extra_roots_opts(cmod: Val, bclo_refs: Val, bclo_tbl: Val, uses_jit_p: Val) -> Val {
    let base = xa_air_m4b_static_rt_roots();
    let r0a = if al_truthy(&(xa_air_m4b_main_export_p(cmod))) {
        base
    } else {
        xa_rev_prepend(xa_air_m4b_generic_cli_roots(), base)
    };
    let r0 = if al_truthy(&(uses_jit_p)) {
        cons("rt_sandbox_worker_main", cons("rt_w2s_jit_cli_exec", cons("rt_w2s_jit_cli_cleanup", r0a)))
    } else {
        r0a
    };
    let r1 = (if xa_cmod_xcmbigord(cmod).is_none() { r0 } else { cons("rt_cstr_to_num", r0) });
    let r2 = if xa_cmod_xcmquos(cmod).is_none() {
        r1
    } else {
        cons("rt_b_cons", cons("rt_b_map_from_pairs", cons("rt_b_f64", cons("rt_cstr_to_num", r1))))
    };
    xa_air_m4b_bclo_target_fns(bclo_refs, bclo_tbl, r2)
}

/// Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
/// `rt-names` is the name -> t membership map of the kept runtime routines.
pub fn xa_air_m4b_nonjit_stubs_ir(rt_names: Val) -> Val {
    let a0 = None;
    let a1 = if (xa_sb_has_p("rt_sandbox_worker_main", rt_names)).is_none() {
        xa_asm(a0, label("rt_sandbox_worker_main"), mov_ri(7, 1), mov_ri(0, 231), syscall())
    } else {
        a0
    };
    let a2 = if (!(al_truthy(&(xa_sb_has_p("rt_w2s_jit_cli_exec", rt_names))) ||
            al_truthy(&(xa_sb_has_p("rt_aot_jit_cli_exec", rt_names))))) {
        xa_asm(a1, label("rt_w2s_jit_cli_exec"), mov_ri(7, 1), mov_ri(0, 231), syscall())
    } else {
        a1
    };
    let a3 = if (xa_sb_has_p("rt_w2s_jit_cli_cleanup", rt_names)).is_none() {
        xa_asm(a2, label("rt_w2s_jit_cli_cleanup"), ret())
    } else {
        a2
    };
    reverse(xa_air_m4b_standalone_jit_stubs(xa_air_rt_standalone_jit_alts(), rt_names, a3))
}

/// Emit the 16 `rt_err_i64_r0..15` compatibility stubs jumping to `rt_err_not_num` for JIT-emitted code in M4b binaries.
pub fn xa_air_m4b_jit_err_i64_stubs(i: Val, acc: Val) -> Val {
    if (i > 15) {
        acc
    } else {
        xa_air_m4b_jit_err_i64_stubs((i + 1), xa_asm(acc, label(concat("rt_err_i64_r", i.to_string())), jmp("rt_err_not_num")))
    }
}

/// Emit JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) for M4b.
pub fn xa_air_m4b_jit_compat_ir() -> Val {
    reverse(
        xa_air_m4b_jit_err_i64_stubs(0, xa_asm(
            None,
            label("rt_bytes_notstr"),
            jmp("rt_err_not_str"),
            label("rt_f64_xmm0_to_int"),
            movq_rx(1, 0),
            shr_ri(1, 52),
            and_ri(1, 2047),
            cmp_ri(1, 2047),
            jcc("e", "rt_err_type"),
            cvttsd2si_rx(7, 0),
            mov_ri(1, 1),
            shl_ri(1, 63),
            cmp_rr(7, 1),
            jcc("ne", "rt_i64_to_val"),
            movq_rx(1, 0),
            mov_ri(2, 50144),
            shl_ri(2, 48),
            cmp_rr(1, 2),
            jcc("ne", "rt_err_type"),
            jmp("rt_i64_to_val")
        ))
    )
}

/// Append unseen string references from `xs` into `acc` while updating the deduplication map `seen`.
pub fn xa_air_m4b_dedup_refs_loop(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(seen, acc)
    } else {
        let x = head(xs);
        if (stringp(x) && (xa_sb_get(x, seen)).is_none()) {
            xa_air_m4b_dedup_refs_loop(tail(xs), xa_sb_put(x, true, seen), cons(x, acc))
        } else {
            xa_air_m4b_dedup_refs_loop(tail(xs), seen, acc)
        }
    }
}

/// Fused M4b worker inner loop: H-opt -> H2L -> L-opt -> optional `--profile` fid tag (`pctx` = `(funs . top-fn)`)
/// -> x86-64 codegen -> peephole -> stream, collecting runtime-shaker refs, builtin-closure refs, and JIT use.
pub fn xa_air_m4b_par_fused_chunk_loop(hfuncs: Val, data_kinds: Val, fn_lbl_map: Val, data_map: Val, bclo_tbl: Val, mod_: Val, sst: Val, sdefs: Val, target: Val, jit_p: Val, bclo_seen: Val, bclo_acc: Val, rt_seen: Val, rt_acc: Val, pctx: Val) -> Val {
    if hfuncs.is_none() {
        vec![mod_, sst, sdefs, jit_p, bclo_seen, bclo_acc, rt_acc]
    } else {
        let afn1 = xa_air_opt_h_fn(head(hfuncs));
        let afn2 = xa_air_h2l_fn_with_data(afn1, data_kinds);
        let afn3 = xa_air_opt_l_fn(afn2);
        let afn4 = (if pctx.is_none() { afn3 } else { xa_air_attach_prof_fid_one(afn3, head(pctx), tail(pctx)) });
        let blks = xa_air_fn_blocks(afn3);
        let nb = xa_air_v_nblks(blks);
        let fn_refs = (if al_truthy(&(jit_p)) { None } else { xa_air_rt_shake_scan_blks(blks, 0, nb, None) });
        let br = if al_truthy(&(jit_p)) {
            cons(bclo_seen, bclo_acc)
        } else {
            xa_air_rt_collect_blks_bclos(blks, 0, nb, bclo_tbl, bclo_seen, bclo_acc)
        };
        let nb_seen = head(br);
        let nb_acc = tail(br);
        let jit1 = if al_truthy(&(jit_p)) {
            jit_p
        } else {
            al_or(
                xa_air_rt_jit_fn_name_p(xa_air_fn_name(afn3)),
                || al_or(xa_air_m4b_any_full_runtime_ref_p(fn_refs), || xa_air_m4b_any_full_runtime_ref_p(nb_acc))
            )
        };
        let rr = if al_truthy(&(jit1)) {
            cons(rt_seen, rt_acc)
        } else {
            xa_air_m4b_dedup_refs_loop(fn_refs, rt_seen, rt_acc)
        };
        let res = xa_be_x64_compile_fn_with_tgt(afn4, fn_lbl_map, data_map, mod_, None, None, target);
        if al_truthy(&(xa_air_err_p(res))) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let ir_list = nth(0, payload);
            let new_mod = nth(1, payload);
            let opt0 = xa_peephole_o2(ir_list);
            let qsl = xa_qs_new_lbls(xa_cmod_xcmquos(new_mod), xa_cmod_xcmquos(mod_), new_mod, None);
            let opt = (if qsl.is_none() { opt0 } else { xa_qs_rewrite_ir(opt0, qsl, None) });
            let streamed = xa_par_stream_fn(opt, sst, sdefs);
            let nsst = head(streamed);
            let nsdefs = tail(streamed);
            xa_air_m4b_par_fused_chunk_loop(tail(hfuncs), data_kinds, fn_lbl_map, data_map, bclo_tbl, xa_par_reset_code(new_mod), nsst, nsdefs, target, jit1, nb_seen, nb_acc, head(rr), tail(rr), pctx)
        }
    }
}

/// Whether source-level instrumentation requires preserving M4b calls as written.
pub fn xa_air_m4b_no_inline_p(cmod: Val, prof: Val) -> Val {
    if al_truthy(&(prof)) {
        prof
    } else {
        al_or(xa_cmod_trace_fn(cmod), || xa_cmod_contracts_p(cmod))
    }
}

/// Find private inlinees using the -O2 inliner's 95-node AST screen, without admitting a self-recursive peel.
pub fn xa_air_m4b_inline_candidates(names: Val, funs: Val, counts: Val, utbl: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let name = head(names);
        let count = xa_o2_cc_get(name, counts);
        let rec = xa_sb_get_val(name, funs);
        let body = nth(3, rec);
        let uniq = tail(xa_uq_utbl_get(name, utbl));
        let cost = if ((count > 0) &&
                (count <= 3) &&
                (nth(1, rec) <= 6) &&
                pairp(body) &&
                tail(body).is_none() &&
                uniq.is_none()) {
            xa_o2_inline_ast_loop(body, name, funs, 0, 0, 0)
        } else {
            None
        };
        xa_air_m4b_inline_candidates(tail(names), funs, counts, utbl, if (al_truthy(&(cost)) && (nth(1, cost) == 0) && ((count == 1) || (head(cost) <= 35))) {
            map_put(acc, name, count)
        } else {
            acc
        })
    }
}

/// Reuse the -O2 inliner's call-site cost estimate. Dead-definition removal separately proves there are no references.
pub fn xa_air_m4b_inline_plan(cmod: Val) -> Val {
    let locals = xa_cmod_xcmlocals(cmod);
    let names = xa_cmod_xcmfunord(cmod);
    let exports = xa_build_name_set(xa_cmod_xcmexports(cmod), None);
    let private = xa_air_m4b_inline_private(names, locals, exports, None);
    if private.is_none() {
        HashMap::new()
    } else {
        let funs = xa_cmod_xcmfuns(cmod);
        let counts = xa_o2_cc_defuns(names, funs, xa_o2_cc_scan(xa_cmod_xcmtops(cmod), "", funs, HashMap::new()));
        xa_air_m4b_inline_candidates(private, funs, counts, xa_cmod_utbl(cmod), HashMap::new())
    }
}

/// Collect only private definitions which are not named in an explicit export list.
pub fn xa_air_m4b_inline_private(names: Val, locals: Val, exports: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let name = head(names);
        xa_air_m4b_inline_private(tail(names), locals, exports, if (al_truthy(&(xa_sb_get_val(name, locals))) && (!(al_truthy(&(xa_sb_has_p(name, exports)))))) {
            cons(name, acc)
        } else {
            acc
        })
    }
}

/// Reject context-sensitive ops and ownership facts before reusing the AIR-H instruction cloner.
pub fn xa_air_m4b_inline_safe_insts(insts: Val, i: Val, n: Val, vt: Val, kinds: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let ins = al_at(insts, i);
        let op = xa_air_inst_op(ins);
        if (!((op == "h.catch.enter") ||
                (op == "h.catch.exit") ||
                (op == "h.arena.enter") ||
                (op == "h.arena.exit") ||
                (op == "h.clo.new") ||
                (op == "h.case") ||
                (op == "call.clo") ||
                (op == "h.mv.call") ||
                ((op == "call.rt") &&
                    al_truthy(&(xa_air_v_fbip_rt_p(xa_air_v_callee_name(xa_air_inst_args(ins)))))))) {
            if (!al_truthy(&(xa_air_v_is_consuming_p(ins)))) {
                if (!(al_truthy(&(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique"))))) {
                    if (!(al_truthy(&(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(ins), vt))))) {
                        if al_truthy(&(xa_air_opt_h_inline_data_ok_p(xa_air_inst_args(ins), kinds))) {
                            xa_air_m4b_inline_safe_insts(insts, al_wrap((i + 1)), n, vt, kinds)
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

/// Normalize a fixed-width forwarding tail call so each cloned exit can jump to the caller's continuation.
pub fn xa_air_m4b_inline_returning_block(blk: Val, sigs: Val, nrets: Val, rets: Val, used: Val, next: Val) -> Val {
    let term = xa_air_blk_term(blk);
    let args = xa_air_term_args(term);
    let op = xa_air_term_op(term);
    let sig = (if (op == "tailcall") { xa_sb_get_val(xa_air_v_callee_name(args), sigs) } else { None });
    let tret = if (al_truthy(&(sig)) && (xa_list_len(sig) > 5) && pairp(nth(5, sig))) {
        tail(nth(5, sig))
    } else {
        "val"
    };
    if (!al_truthy(&(xa_air_v_tailcall_op_p(op)))) {
        cons(blk, next)
    } else if (al_truthy(&(sig)) &&
        xa_air_term_attrs(term).is_none() &&
        (nth(1, sig) == nrets) &&
        (((nrets == 1) && (tret == head(rets))) || ((nrets > 1) && al_truthy(&(nth(4, sig)))))) {
        let fr = xa_air_m4b_inline_results(rets, used, next, None);
        let dsts = head(fr);
        let c = xa_air_mk_inst(
            dsts,
            "call",
            args,
            None,
            xa_air_term_src(term),
            (if (nrets > 1) { vec![vec!["mv-exact", true]] } else { None })
        );
        let insts = xa_air_blk_insts(blk);
        let ni = xa_air_list_to_vec(reverse(cons(c, xa_air_opt_vec_to_rev_list(insts, 0, insts.len(), None))));
        let ret = xa_air_mk_term("ret", xa_air_m4b_inline_result_ops(dsts, None), xa_air_term_src(term), None);
        cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                ni,
                ret,
                xa_air_blk_attrs(blk)
            ),
            tail(fr)
        )
    } else {
        None
    }
}

/// Make collision-free AIR destinations preserving exact return types for a fixed-width tail call.
pub fn xa_air_m4b_inline_results(rets: Val, used: Val, next: Val, acc: Val) -> Val {
    if rets.is_none() {
        cons(reverse(acc), next)
    } else {
        let fr = xa_air_opt_fresh_var("inlret", next, used);
        xa_air_m4b_inline_results(tail(rets), used, tail(fr), cons(vec![head(fr), head(rets)], acc))
    }
}

/// Project SSA variables from a fixed-width result list.
pub fn xa_air_m4b_inline_result_ops(dsts: Val, acc: Val) -> Val {
    if dsts.is_none() {
        reverse(acc)
    } else {
        xa_air_m4b_inline_result_ops(tail(dsts), cons(vec![sym("var"), head(head(dsts))], acc))
    }
}

/// Validate an acyclic lowered body and normalize its fixed-width exits for the existing AIR cloner.
pub fn xa_air_m4b_inline_callee_blocks(blocks: Val, i: Val, n: Val, vt: Val, kinds: Val, sigs: Val, nrets: Val, rets: Val, next: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let blk = al_at(blocks, i);
        let ins = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        let op = xa_air_term_op(term);
        if ((!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))))) &&
            al_truthy(&(xa_air_opt_h_inline_params_ok_p(xa_air_blk_params(blk), vt))) &&
            al_truthy(&(xa_air_m4b_inline_safe_insts(ins, 0, ins.len(), vt, kinds))) &&
            al_truthy(&(if (op == "ret") {
                (xa_air_term_attrs(term).is_none() && (xa_list_len(xa_air_term_args(term)) == nrets))
            } else {
                if (op == "jump") {
                    true
                } else {
                    if (op == "br") {
                        true
                    } else {
                        if (op == "switch") {
                            true
                        } else {
                            (if (op == "trap") { true } else { xa_air_v_tailcall_op_p(op) })
                        }
                    }
                }
            }))) {
            let r = xa_air_m4b_inline_returning_block(blk, sigs, nrets, rets, vt, next);
            if al_truthy(&(r)) {
                xa_air_m4b_inline_callee_blocks(blocks, al_wrap((i + 1)), n, vt, kinds, sigs, nrets, rets, tail(r), cons(head(r), acc))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks.
pub fn xa_air_m4b_inline_air_candidates(fns: Val, plan: Val, sigs: Val, kinds: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        let fn_ = head(fns);
        let name = xa_air_fn_name(fn_);
        let sig = (if plan.contains_key(name) { xa_sb_get_val(name, sigs) } else { None });
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let rets = xa_air_fn_rets(fn_);
        let nrets = (if al_truthy(&(sig)) { nth(1, sig) } else { 0 });
        let new = if (al_truthy(&(sig)) &&
                (nrets > 0) &&
                (xa_list_len(rets) == nrets) &&
                ((nrets == 1) || al_truthy(&(nth(4, sig)))) &&
                (nb <= 16) &&
                (xa_air_fn_caps(fn_) == 0) &&
                (!al_truthy(&(xa_air_opt_h_inline_fn_forbidden_attr_p(fn_)))) &&
                al_truthy(&(xa_air_opt_h_inline_acyclic_p(blocks, xa_air_fn_blkidx(fn_))))) {
            xa_air_m4b_inline_callee_blocks(blocks, 0, nb, xa_air_fn_valtbl(fn_), kinds, sigs, nrets, rets, 0, None)
        } else {
            None
        };
        xa_air_m4b_inline_air_candidates(tail(fns), plan, sigs, kinds, if al_truthy(&(new)) {
            map_put(acc, name, xa_air_opt_rebuild_fn(fn_, xa_air_list_to_vec(new)))
        } else {
            acc
        })
    }
}

/// Pick an ordinary direct call whose result ABI agrees exactly with the normalized inlinee.
pub fn xa_air_m4b_inline_call_candidate(ins: Val, caller: Val, candidates: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let name = (if (xa_air_inst_op(ins) == "call") { xa_air_v_callee_name(args) } else { None });
    let cand = if (al_truthy(&(name)) && (!(name == xa_air_fn_name(caller)))) {
        candidates.get(name)
    } else {
        None
    };
    let attrs = xa_air_inst_attrs(ins);
    let dsts = xa_air_inst_dsts(ins);
    let vt = xa_air_fn_valtbl(caller);
    if (al_truthy(&(cand)) &&
        (attrs.is_none() || (attrs == vec![vec!["mv-exact", true]])) &&
        (!(al_truthy(&(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique"))))) &&
        (!(al_truthy(&(xa_air_opt_h_inline_dsts_unique_p(dsts, vt))))) &&
        al_truthy(&(xa_air_opt_h_inline_dsts_match_p(dsts, xa_air_fn_rets(cand)))) &&
        al_truthy(&(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(cand), vt)))) {
        cand
    } else {
        None
    }
}

/// Split the original block once per selected call. Never rescan a cloned body, including mutual recursion.
pub fn xa_air_m4b_inline_block(ins: Val, i: Val, n: Val, cur_name: Val, params: Val, attrs: Val, term: Val, caller: Val, candidates: Val, acc: Val, ctx: Val) -> Val {
    if (i >= n) {
        vec![
            cons(xa_air_mk_blk(0, cur_name, params, xa_air_list_to_vec(reverse(acc)), term, attrs), nth(4, ctx)),
            nth(0, ctx),
            nth(1, ctx),
            nth(2, ctx),
            nth(3, ctx),
            nth(5, ctx)
        ]
    } else {
        let site = al_at(ins, i);
        let cand = if (nth(5, ctx) < 3) {
            xa_air_m4b_inline_call_candidate(site, caller, candidates)
        } else {
            None
        };
        if cand.is_none() {
            xa_air_m4b_inline_block(ins, al_wrap((i + 1)), n, cur_name, params, attrs, term, caller, candidates, cons(site, acc), ctx)
        } else {
            let blocks = xa_air_fn_blocks(cand);
            let src = xa_air_inst_src(site);
            let abn = xa_air_opt_h_inline_alloc_bnames(blocks, 0, blocks.len(), nth(2, ctx), nth(3, ctx), HashMap::new());
            let bmap = nth(2, abn);
            let post = xa_air_opt_fresh_var("inljoin", nth(1, abn), nth(0, abn));
            let entry = bmap.get(xa_air_blk_name(al_at(blocks, 0)));
            let args = tail(xa_air_inst_args(site));
            let bp = xa_air_opt_h_inline_bind_params(
                xa_air_fn_params(cand),
                args,
                src,
                nth(0, ctx),
                xa_air_fn_valtbl(caller),
                nth(1, ctx),
                HashMap::new(),
                acc,
                0
            );
            let jmp = xa_air_mk_term("jump", vec![vec![sym("blk-ref"), entry, None]], src, None);
            let pre = xa_air_mk_blk(0, cur_name, params, xa_air_list_to_vec(reverse(nth(4, bp))), jmp, attrs);
            let crpo = head(xa_air_opt_blks_rpo(blocks, xa_air_fn_blkidx(cand)));
            let cl = xa_air_opt_h_inline_clone_blks_rpo(
                crpo,
                blocks,
                bmap,
                head(post),
                src,
                nth(0, bp),
                nth(1, bp),
                nth(2, bp),
                nth(3, bp),
                0,
                HashMap::new()
            );
            let out = xa_air_m4b_inline_clones(nth(5, cl), 0, nth(4, cl), cons(pre, nth(4, ctx)));
            let post_params = xa_air_m4b_inline_post_params(xa_air_inst_dsts(site), xa_air_inst_facts(site), None);
            let next = vec![
                nth(0, cl),
                nth(2, cl),
                map_put(nth(0, abn), head(post), true),
                tail(post),
                out,
                al_wrap((nth(5, ctx) + 1))
            ];
            xa_air_m4b_inline_block(ins, al_wrap((i + 1)), n, head(post), post_params, None, term, caller, candidates, None, next)
        }
    }
}

/// Append cloned CFG blocks in RPO to the reversed output; rebuild assigns the final block IDs.
pub fn xa_air_m4b_inline_clones(blks: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_m4b_inline_clones(blks, al_wrap((i + 1)), n, cons(blks.get(i), acc))
    }
}

/// Bind the original call result names, including all MV slots, on the continuation block.
pub fn xa_air_m4b_inline_post_params(dsts: Val, facts: Val, acc: Val) -> Val {
    if dsts.is_none() {
        reverse(acc)
    } else {
        let d = head(dsts);
        xa_air_m4b_inline_post_params(tail(dsts), facts, cons(vec![xa_air_v_dst_name(d), xa_air_v_dst_type(d), facts], acc))
    }
}

/// Walk only original blocks and preserve the original function when no call was changed.
pub fn xa_air_m4b_inline_blocks(blocks: Val, i: Val, n: Val, caller: Val, candidates: Val, ctx: Val) -> Val {
    if (i >= n) {
        if (nth(5, ctx) == 0) {
            caller
        } else {
            xa_air_opt_rebuild_fn(caller, xa_air_list_to_vec(reverse(nth(4, ctx))))
        }
    } else {
        let blk = al_at(blocks, i);
        let ins = xa_air_blk_insts(blk);
        let r = xa_air_m4b_inline_block(ins, 0, ins.len(), xa_air_blk_name(blk), xa_air_blk_params(blk), xa_air_blk_attrs(blk), xa_air_blk_term(blk), caller, candidates, None, ctx);
        xa_air_m4b_inline_blocks(blocks, al_wrap((i + 1)), n, caller, candidates, vec![nth(1, r), nth(2, r), nth(3, r), nth(4, r), nth(0, r), nth(5, r)])
    }
}

/// Rewrite callers with a small per-function expansion budget, retaining original exported definitions.
pub fn xa_air_m4b_inline_air_fns(fns: Val, candidates: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(fns);
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let nf = xa_air_m4b_inline_blocks(blocks, 0, nb, fn_, candidates, vec![
            xa_air_fn_valtbl(fn_),
            0,
            xa_air_opt_h_inline_seed_bnames(blocks, 0, nb, HashMap::new()),
            0,
            None,
            0
        ]);
        xa_air_m4b_inline_air_fns(tail(fns), candidates, cons(nf, acc))
    }
}

/// Estimate unquoted AST node weight of an expression, skipping inside `(quote ...)` and capping at `lim`.
pub fn xa_air_expr_weight_loop(stk: Val, w: Val, lim: Val) -> Val {
    if (stk.is_none() || (w >= lim)) {
        w
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if pairp(x) {
            let hd = head(x);
            if al_eq(hd, sym("quote")) {
                xa_air_expr_weight_loop(rem, al_wrap((w + 2)), lim)
            } else {
                xa_air_expr_weight_loop(cons(hd, cons(tail(x), rem)), al_wrap((w + 1)), lim)
            }
        } else {
            xa_air_expr_weight_loop(rem, w, lim)
        }
    }
}

/// Compute unquoted AST compilation weight for a scanned definition record `(fname params retcnt caps body ...)`.
pub fn xa_air_def_weight(d: Val) -> Val {
    xa_air_expr_weight_loop(vec![nth(4, d)], 1, 2500)
}

/// Sum AIR block instruction counts across a function's block vector to weight parallel compilation chunks.
pub fn xa_air_hfn_blks_weight(blks: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_hfn_blks_weight(blks, al_wrap((i + 1)), n, al_wrap((acc + al_wrap((2 + (xa_air_blk_insts(al_at(blks, i))).len())))))
    }
}

/// Compute total AIR instruction weight for an already-lowered AIR-H function.
pub fn xa_air_hfn_weight(afn: Val) -> Val {
    let blks = xa_air_fn_blocks(afn);
    xa_air_hfn_blks_weight(blks, 0, blks.len(), 1)
}

/// Sum total AIR-H instruction counts across a list of lowered functions for O(n) inline size guarding.
pub fn xa_air_m4b_count_fns_insts(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        xa_air_m4b_count_fns_insts(tail(fns), al_wrap((acc + xa_air_hfn_weight(head(fns)))))
    }
}

/// Stable descending merge of two `(weight . item)` lists sorted by non-increasing fixnum weight.
pub fn xa_air_wmerge_desc(a: Val, b: Val, acc: Val) -> Val {
    if a.is_none() {
        xa_rev_prepend(acc, b)
    } else if b.is_none() {
        xa_rev_prepend(acc, a)
    } else if (head(head(a)) >= head(head(b))) {
        xa_air_wmerge_desc(tail(a), b, cons(head(a), acc))
    } else {
        xa_air_wmerge_desc(a, tail(b), cons(head(b), acc))
    }
}

/// Merge adjacent pairs of descending sorted runs into a single pass of bottom-up merge sort.
pub fn xa_air_wmerge_pass_desc(runs: Val, acc: Val) -> Val {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xa_air_wmerge_pass_desc(tail(tail(runs)), cons(xa_air_wmerge_desc(head(runs), nth(1, runs), None), acc))
    }
}

/// Split `(weight . item)` pairs into maximal non-increasing runs for bottom-up natural merge sort.
pub fn xa_air_wruns_desc(xs: Val, cur_rev: Val, runs: Val) -> Val {
    if xs.is_none() {
        reverse((if cur_rev.is_none() { runs } else { cons(reverse(cur_rev), runs) }))
    } else if (cur_rev.is_none() || (head(head(cur_rev)) >= head(head(xs)))) {
        xa_air_wruns_desc(tail(xs), cons(head(xs), cur_rev), runs)
    } else {
        xa_air_wruns_desc(tail(xs), vec![head(xs)], cons(reverse(cur_rev), runs))
    }
}

/// Repeatedly merge descending run lists until a single globally sorted list remains.
pub fn xa_air_wmsort_runs_desc(runs: Val) -> Val {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xa_air_wmsort_runs_desc(xa_air_wmerge_pass_desc(runs, None))
    }
}

/// Deterministically sort `(weight . item)` pairs by non-increasing fixnum weight (preserving input order on ties).
pub fn xa_air_wsort_desc(xs: Val) -> Val {
    xa_air_wmsort_runs_desc(xa_air_wruns_desc(xs, None, None))
}

/// Attach unquoted AST weights to scanned defs in module order.
pub fn xa_air_weight_defs_loop(defs: Val, acc: Val) -> Val {
    if defs.is_none() {
        reverse(acc)
    } else {
        let d = head(defs);
        xa_air_weight_defs_loop(tail(defs), cons(cons(xa_air_def_weight(d), d), acc))
    }
}

/// Attach AIR instruction weights to lowered AIR-H functions in module order.
pub fn xa_air_weight_hfns_loop(hfns: Val, acc: Val) -> Val {
    if hfns.is_none() {
        reverse(acc)
    } else {
        let f = head(hfns);
        xa_air_weight_hfns_loop(tail(hfns), cons(cons(xa_air_hfn_weight(f), f), acc))
    }
}

/// Find the bucket index in `[0, k)` with minimum current load (breaking ties by smallest index).
pub fn xa_air_lpt_min_idx(loads: Val, i: Val, k: Val, best_i: Val, best_v: Val) -> Val {
    if (i >= k) {
        best_i
    } else {
        let v = al_vec_ref(loads, i);
        if (v < best_v) {
            xa_air_lpt_min_idx(loads, al_wrap((i + 1)), k, i, v)
        } else {
            xa_air_lpt_min_idx(loads, al_wrap((i + 1)), k, best_i, best_v)
        }
    }
}

/// Greedily assign descending weighted items to the lightest of `k` buckets (deterministic LPT scheduling).
pub fn xa_air_lpt_assign(witems: Val, loads: Val, bmap: Val, k: Val) -> Val {
    if witems.is_none() {
        cons(loads, bmap)
    } else {
        let wi = head(witems);
        let w = head(wi);
        let it = tail(wi);
        let bi = xa_air_lpt_min_idx(loads, 1, k, 0, loads[0]);
        let nloads = i64_vec_set(loads, bi, al_wrap((al_vec_ref(loads, bi) + w)));
        let cur = xa_sb_get_val(bi, bmap);
        let nbmap = xa_sb_put(bi, cons(it, cur), bmap);
        xa_air_lpt_assign(tail(witems), nloads, nbmap, k)
    }
}

/// Collect non-empty LPT buckets as `(load . forward-items)` pairs for heaviest-first work-stealing ordering.
pub fn xa_air_lpt_collect(loads: Val, bmap: Val, i: Val, k: Val, acc: Val) -> Val {
    if (i >= k) {
        reverse(acc)
    } else {
        let rev = xa_sb_get_val(i, bmap);
        if rev.is_none() {
            xa_air_lpt_collect(loads, bmap, al_wrap((i + 1)), k, acc)
        } else {
            xa_air_lpt_collect(loads, bmap, al_wrap((i + 1)), k, cons(cons(al_vec_ref(loads, i), reverse(rev)), acc))
        }
    }
}

/// Strip total-load keys from sorted LPT buckets to produce the final chunk list (heaviest chunk first).
pub fn xa_air_lpt_strip_loads(wbuckets: Val, acc: Val) -> Val {
    if wbuckets.is_none() {
        reverse(acc)
    } else {
        xa_air_lpt_strip_loads(tail(wbuckets), cons(tail(head(wbuckets)), acc))
    }
}

/// Partition weighted items into up to `nchunks` deterministic LPT buckets ordered heaviest-first for `pmap-vec`.
pub fn xa_air_lpt_partition(witems: Val, nchunks: Val) -> Val {
    if witems.is_none() {
        None
    } else {
        let n = xa_list_len(witems);
        let k = (if (n < nchunks) { n } else { nchunks });
        let sorted = xa_air_wsort_desc(witems);
        let res = xa_air_lpt_assign(sorted, vec![0; (k) as usize], HashMap::new(), k);
        let raw_b = xa_air_lpt_collect(head(res), tail(res), 0, k, None);
        xa_air_lpt_strip_loads(xa_air_wsort_desc(raw_b), None)
    }
}

/// Choose deterministic user chunk count fitting per-chunk allocations inside the 16 MiB worker nursery.
pub fn xa_air_choose_nchunks(n: Val, unified_jit_p: Val) -> Val {
    if (n >= 256) {
        16
    } else if (n >= 48) {
        if al_truthy(&(unified_jit_p)) {
            11
        } else {
            12
        }
    } else if al_truthy(&(unified_jit_p)) {
        7
    } else {
        8
    }
}

/// Lower a list of scanned definitions to AIR-H, using LPT-balanced parallel chunks only when `>= 160` defs justify CFG marshaling.
pub fn xa_air_m4b_lower_defs_par(defs: Val, sigs: Val, top_fn: Val, pure_clo: Val) -> Val {
    let n = xa_list_len(defs);
    if (n >= 160) {
        let k = 16;
        let chunks = xa_air_lpt_partition(xa_air_weight_defs_loop(defs, None), k);
        let tasks = xa_air_mk_lower_tasks(chunks, 0, sigs, top_fn, pure_clo, None);
        xa_air_merge_lower_chunks(pmap_vec(xa_air_par_lower_chunk, tasks), 0, None, None)
    } else {
        let r = xa_air_par_lower_chunk(vec![0, defs, sigs, top_fn, pure_clo]);
        if al_truthy(&(xa_air_err_p(r))) {
            panic!("{}", tail(r));
        } else {
            tail(r)
        }
    }
}

/// Pack LPT def chunks into a vector of `xa-air-par-lower-chunk` tasks with disjoint data-label base IDs.
pub fn xa_air_mk_lower_tasks(chunks: Val, idx: Val, sigs: Val, top_fn: Val, pure_clo: Val, acc: Val) -> Val {
    if chunks.is_none() {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_mk_lower_tasks(tail(chunks), al_wrap((idx + 1)), sigs, top_fn, pure_clo, cons(vec![(al_wrap((idx + 1)) * 1000000), head(chunks), sigs, top_fn, pure_clo], acc))
    }
}

/// Prove a private definition has no remaining direct call, tail call, or closure reference.
pub fn xa_air_m4b_inline_live_name(op: Val, args: Val, candidates: Val, live: Val) -> Val {
    if (al_truthy(&(xa_air_v_call_op_p(op))) || (op == "h.clo.new")) {
        let name = xa_air_v_callee_name(args);
        if candidates.contains_key(name) {
            map_put(live, name, true)
        } else {
            live
        }
    } else {
        live
    }
}

/// Accumulate candidate references in one lowered instruction vector.
pub fn xa_air_m4b_inline_live_insts(ins: Val, i: Val, n: Val, candidates: Val, live: Val) -> Val {
    if (i >= n) {
        live
    } else {
        let in_ = al_at(ins, i);
        xa_air_m4b_inline_live_insts(ins, al_wrap((i + 1)), n, candidates, xa_air_m4b_inline_live_name(xa_air_inst_op(in_), xa_air_inst_args(in_), candidates, live))
    }
}

/// Include terminators so a surviving tail call keeps its target and closure metadata.
pub fn xa_air_m4b_inline_live_blocks(blocks: Val, i: Val, n: Val, candidates: Val, live: Val) -> Val {
    if (i >= n) {
        live
    } else {
        let b = al_at(blocks, i);
        let ins = xa_air_blk_insts(b);
        let term = xa_air_blk_term(b);
        let next = xa_air_m4b_inline_live_name(xa_air_term_op(term), xa_air_term_args(term), candidates, live);
        xa_air_m4b_inline_live_blocks(blocks, al_wrap((i + 1)), n, candidates, xa_air_m4b_inline_live_insts(ins, 0, ins.len(), candidates, next))
    }
}

/// Scan all rewritten functions, including top-level and lifted closures, before filtering any definitions.
pub fn xa_air_m4b_inline_live_fns(fns: Val, candidates: Val, live: Val) -> Val {
    if fns.is_none() {
        live
    } else {
        let blocks = xa_air_fn_blocks(head(fns));
        xa_air_m4b_inline_live_fns(tail(fns), candidates, xa_air_m4b_inline_live_blocks(blocks, 0, blocks.len(), candidates, live))
    }
}

/// Keep emitted code in order; retain runtime hooks even when they have no source-level callers.
pub fn xa_air_m4b_inline_shake_fns(fns: Val, candidates: Val, live: Val, dead: Val, kept: Val) -> Val {
    if fns.is_none() {
        cons(reverse(kept), dead)
    } else {
        let fn_ = head(fns);
        let name = xa_air_fn_name(fn_);
        if (candidates.contains_key(name) &&
            (!live.contains_key(name)) &&
            (!al_truthy(&(xa_fp_std_hook_p(name)))) &&
            (!al_truthy(&(xa_air_rt_jit_fn_name_p(name))))) {
            xa_air_m4b_inline_shake_fns(tail(fns), candidates, live, map_put(dead, name, true), kept)
        } else {
            xa_air_m4b_inline_shake_fns(tail(fns), candidates, live, dead, cons(fn_, kept))
        }
    }
}

/// Drop closure and backtrace data for the private definitions removed from codegen.
pub fn xa_air_m4b_inline_keep_ord(names: Val, dead: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        xa_air_m4b_inline_keep_ord(tail(names), dead, (if dead.contains_key(head(names)) { acc } else { cons(head(names), acc) }))
    }
}

/// Keep just the codegen flags and literal IDs that M4b fused workers consume; the parent retains analysis state.
pub fn xa_air_m4b_worker_cmod(mod_: Val, prof: Val) -> Val {
    make_xa_cmod(
        None,
        None,
        xa_cmod_xcmid(mod_),
        (if al_truthy(&(prof)) { xa_cmod_xcmfuns(mod_) } else { None }),
        None,
        None,
        None,
        None,
        None,
        xa_cmod_xcmsyms(mod_),
        None,
        xa_cmod_xcmstrs(mod_),
        None,
        xa_cmod_xcmbigs(mod_),
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        xa_cmod_xcmprof(mod_),
        xa_cmod_xcmobjpfx(mod_),
        xa_cmod_xcmpure(mod_),
        xa_cmod_o2_p(mod_),
        xa_cmod_xcmqlbls(mod_),
        xa_cmod_xcmdbg(mod_)
    )
}

/// Fused M4b parallel worker: lowers a slice of defs to AIR, specializes known local closures when inline-p is set,
/// registers lifted lambdas, and compiles each function into a packed x86-64 chunk.
pub fn xa_air_m4b_par_fused_chunk(task: Val) -> Val {
    let k = nth(0, task);
    let base_id = nth(1, task);
    let base_did = nth(2, task);
    let chunk_defs = nth(3, task);
    let cmodp = nth(4, task);
    let fn_sigs = nth(5, task);
    let fn_lbl_map0 = nth(6, task);
    let top_fn = nth(7, task);
    let wopts = nth(8, task);
    let init_jit_p = nth(0, wopts);
    let prof = nth(1, wopts);
    let inline_p = nth(2, wopts);
    let pure_clo = nth(3, wopts);
    let st0 = xa_air_l_mk_st(fn_sigs, HashMap::new(), None, base_did);
    let st0a = xa_air_l_st_set_opts(st0, pure_clo, None, None, top_fn);
    let lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None);
    if al_truthy(&(xa_air_err_p(lr))) {
        panic!("{}", tail(lr));
    } else {
        let hfuncs = head(tail(lr));
        let chunk_data = tail(tail(lr));
        let data_map = xa_air_build_data_map_loop(chunk_data, HashMap::new());
        let data_kinds = xa_air_h2l_build_data_kinds(chunk_data, HashMap::new());
        let hfuncs1 = (if al_truthy(&(inline_p)) { xa_air_opt_h_known_clo_local(hfuncs) } else { hfuncs });
        let objpfx = xa_cat3("_c", k.to_string(), "_");
        let fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs1, fn_lbl_map0, objpfx, 0);
        let m0a = xa_cmod_upd(
            cmodp,
            _code,
            None,
            _cold,
            None,
            _id,
            base_id,
            _lams,
            None,
            _symord,
            None,
            _strord,
            None,
            _bigord,
            None,
            _quos,
            None,
            _data,
            None
        );
        let m0 = xa_cmod_upd(
            m0a,
            _data,
            xa_air_emit_lam_clos_loop(hfuncs1, fn_lbl_map, top_fn, fn_lbl_map0, xa_cmod_xcmdata(m0a))
        );
        let bclo_tbl = (if al_truthy(&(init_jit_p)) { HashMap::new() } else { xa_air_rt_bclo_table() });
        let target = xa_air_ra_target_x64();
        let pctx = (if prof.is_none() { None } else { cons(xa_cmod_xcmfuns(m0), top_fn) });
        let res = xa_air_m4b_par_fused_chunk_loop(hfuncs1, data_kinds, fn_lbl_map, data_map, bclo_tbl, m0, xa_stream_new(0, None), None, target, init_jit_p, HashMap::new(), None, HashMap::new(), None, pctx);
        let mf = nth(0, res);
        let csst = nth(1, res);
        let sdefs = nth(2, res);
        let jit0 = nth(3, res);
        let bseen0 = nth(4, res);
        let bacc0 = nth(5, res);
        let rt_refs = nth(6, res);
        let b1 = if al_truthy(&(jit0)) {
            cons(bseen0, bacc0)
        } else {
            xa_air_rt_scan_sexp_bclos(chunk_data, bclo_tbl, bseen0, bacc0)
        };
        let b2 = if al_truthy(&(jit0)) {
            b1
        } else {
            xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(mf), bclo_tbl, head(b1), tail(b1))
        };
        let b3 = if al_truthy(&(jit0)) {
            b2
        } else {
            xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(mf), bclo_tbl, head(b2), tail(b2))
        };
        let bclos = (if al_truthy(&(jit0)) { None } else { reverse(tail(b3)) });
        let jit_f = (if al_truthy(&(jit0)) { jit0 } else { xa_air_m4b_any_full_runtime_ref_p(bclos) });
        let cpos0 = head(csst);
        let cpad = xa_align16_pad(cpos0);
        let cpos = al_wrap((cpos0 + cpad));
        let cacc = xa_push_nops(cpad, nth(2, csst));
        let packed = xa_par_pack_cacc(cacc, 0, None, None);
        let pchunk = vec![
            cpos,
            nth(0, packed),
            nth(1, packed),
            nth(2, packed),
            sdefs,
            xa_cmod_xcmcold(mf),
            xa_cmod_xcmsymord(mf),
            xa_cmod_xcmstrord(mf),
            xa_cmod_xcmbigord(mf),
            xa_cmod_xcmquos(mf),
            xa_cmod_xcmdata(mf)
        ];
        vec![pchunk, jit_f, bclos, (if al_truthy(&(jit_f)) { None } else { rt_refs })]
    }
}

/// Unpack parallel fused M4b worker results into chunks while merging JIT flags, quoted-data flags, and deduplicated refs.
pub fn xa_air_m4b_unpack_fused_loop(raw_vec: Val, idx: Val, n: Val, chunks_rev: Val, jit_p: Val, bseen: Val, bacc: Val, rseen: Val, racc: Val, has_quos_p: Val) -> Val {
    if (idx >= n) {
        vec![xa_air_list_to_vec(reverse(chunks_rev)), jit_p, reverse(bacc), racc, has_quos_p]
    } else {
        let it = al_at(raw_vec, idx);
        let pch = nth(0, it);
        let cjit = nth(1, it);
        let cbclos = nth(2, it);
        let crefs = nth(3, it);
        let njit = (if al_truthy(&(jit_p)) { jit_p } else { cjit });
        let nhq = (if al_truthy(&(has_quos_p)) { has_quos_p } else { (!(nth(9, pch)).is_none()) });
        let br = if al_truthy(&(njit)) {
            cons(bseen, bacc)
        } else {
            xa_air_m4b_dedup_refs_loop(cbclos, bseen, bacc)
        };
        let rr = if al_truthy(&(njit)) {
            cons(rseen, racc)
        } else {
            xa_air_m4b_dedup_refs_loop(crefs, rseen, racc)
        };
        xa_air_m4b_unpack_fused_loop(raw_vec, al_wrap((idx + 1)), n, cons(pch, chunks_rev), njit, head(br), tail(br), head(rr), tail(rr), nhq)
    }
}

/// Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
/// runtime when the program can JIT (using single-pass fast loading when templates exist), else shaken routines plus kept-name set.
pub fn xa_air_m4b_select_rt_raw(u_refs: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, has_quos_p: Val, bclo_tbl: Val) -> Val {
    xa_air_m4b_select_rt_raw_indexed(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, None)
}

/// Use dependency prefixes from the same index used by the linker, falling back to the raw graph for missing records.
/// With a complete index (every shard has its link line and every reached routine a record) a non-sandbox compile
/// selects, orders and filters the runtime from the tables alone (`xa-air-m4b-select-rt-tmpl`).
pub fn xa_air_m4b_select_rt_raw_indexed(u_refs: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, has_quos_p: Val, bclo_tbl: Val, index: Val) -> Val {
    xa_air_m4b_select_rt_raw_prep(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, index, None, (!al_truthy(&(xa_cmod_o2_p(cmod0b)))))
}

/// Select the runtime using the fused wave's preparation `prep` when available.
pub fn xa_air_m4b_select_rt_raw_prep(u_refs: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, has_quos_p: Val, bclo_tbl: Val, index: Val, prep: Val, compact_p: Val) -> Val {
    if al_truthy(&(uses_jit_p)) {
        if al_truthy(&(xa_air_m4b_tmpl_have_p())) {
            xa_comp_rt_full_fast()
        } else {
            xa_air_rt_full_raw_and_lbl_map()
        }
    } else {
        let link_mode = (if al_truthy(&(compact_p)) { sym("compact") } else { true });
        let er0 = xa_air_m4b_extra_roots_opts(cmod0b, bclo_refs0, bclo_tbl, None);
        let extra_roots = if al_truthy(&(has_quos_p)) {
            cons("rt_b_cons", cons("rt_b_map_from_pairs", cons("rt_b_f64", cons("rt_cstr_to_num", er0))))
        } else {
            er0
        };
        let roots = if al_truthy(&(xa_air_m4b_main_export_p(cmod0b))) {
            extra_roots
        } else {
            xa_air_m4b_unbacked_jit_roots(u_refs, bclo_refs0, extra_roots, compact_p)
        };
        let fast = if (index.is_none() || al_truthy(&(xa_cmod_sandbox_p(cmod0b)))) {
            None
        } else {
            xa_air_m4b_select_rt_tmpl(index, u_refs, roots, bclo_tbl, prep, compact_p)
        };
        if (!fast.is_none()) {
            fast
        } else {
            let r1 = xa_air_rt_shaken_raw_from_refs_opts("x86-64", u_refs, roots, link_mode, index);
            let nm1 = xa_air_rt_rform_names_map(nth(1, r1), HashMap::new());
            if (al_truthy(&(xa_sb_has_p("rt_b_xa_jit_sandbox_isolated", nm1))) &&
                (!(al_truthy(&(xa_sb_has_p("rt_sandbox_worker_main", nm1)))))) {
                let r2 = xa_air_rt_shaken_raw_from_refs_opts(
                    "x86-64",
                    u_refs,
                    cons("rt_sandbox_worker_main", roots),
                    link_mode,
                    index
                );
                xa_append_fast(r2, vec![xa_air_rt_rform_names_map(nth(1, r2), HashMap::new())])
            } else {
                xa_append_fast(r1, vec![nm1])
            }
        }
    }
}

/// Template-only runtime selection for a static x86-64 compile: walk the dependency prefixes, order the reached routines
/// by the shards' link lines and keep only the portable data they reference, never loading the raw routine forms (their
/// lazily fixed quote images, merge and per-routine maps cost the critical path milliseconds and megabytes). Returns
/// (data routine-names nil nil visited), the shape of `xa-air-m4b-select-rt-raw-indexed` with names in place of forms
/// and the visited set (a superset that agrees on every routine name) as the kept-name set, or nil when a shard lacks
/// its link line, a reached routine lacks a record, or the template workers would not link the whole runtime. With the
/// wave's preparation `prep` the walk starts from its closed set, the data records come pre-parsed and a sixth element
/// holds (per-record-closure-lists) for the closure merge.
pub fn xa_air_m4b_select_rt_tmpl(index: Val, u_refs: Val, roots: Val, bclo_tbl: Val, prep: Val, compact_p: Val) -> Val {
    let li = xa_air_m4b_tmpl_standalone_link_info(index, compact_p);
    if li.is_none() {
        None
    } else {
        let rnames = head(li);
        let recs = nth(2, li);
        let wl0 = xa_air_m4b_tmpl_err_roots(
            rnames,
            xa_rev_prepend(xa_air_rt_shake_core_roots(), xa_rev_prepend(roots, u_refs))
        );
        let v0 = xa_air_m4b_tmpl_reach(
            wl0,
            if (prep.is_none() || (al_at(prep, 4)).is_none() || (!(al_eq(compact_p, al_at(prep, 7))))) {
                HashMap::new()
            } else {
                al_at(prep, 4)
            },
            recs,
            head(tail(li)),
            bclo_tbl,
            index
        );
        let v1 = if ((!v0.is_none()) &&
                al_truthy(&(xa_sb_has_p("rt_b_xa_jit_sandbox_isolated", v0))) &&
                (!(al_truthy(&(xa_sb_has_p("rt_sandbox_worker_main", v0)))))) {
            xa_air_m4b_tmpl_reach(vec!["rt_sandbox_worker_main"], v0, recs, head(tail(li)), bclo_tbl, index)
        } else {
            v0
        };
        let kept = (if v1.is_none() { None } else { xa_air_m4b_tmpl_kept(rnames, v1, recs, None) });
        if (xa_list_len(kept) < 48) {
            None
        } else if prep.is_none() {
            let pal = xa_air_rt_pal_data();
            vec![
                xa_air_rt_live_data_forms(
                    xa_air_rt_full_data_forms_pal(pal),
                    xa_air_m4b_static_pal_labels(pal),
                    v1,
                    None
                ),
                kept,
                None,
                None,
                v1
            ]
        } else {
            let live = xa_air_rt_live_data_items(al_at(prep, 1), v1, None, None);
            vec![head(live), kept, None, None, v1, vec![tail(live)]]
        }
    }
}

/// M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
/// stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
/// collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms).
pub fn xa_air_m4b_stage2_rt_from_refs(u_refs: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, has_quos_p: Val, jit_note_p: Val, compact_p: Val) -> Val {
    xa_air_m4b_stage2_rt_prep(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p, None, compact_p)
}

/// Link the selected runtime, reusing the fused wave's prepared index, trampolines, roots and data when available.
/// A JIT ELF note moves the code offset, so its link must rebuild the trampoline stream.
pub fn xa_air_m4b_stage2_rt_prep(u_refs: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, has_quos_p: Val, jit_note_p: Val, prep: Val, compact_p: Val) -> Val {
    let bclo_tbl = xa_air_rt_bclo_table();
    let index = (if prep.is_none() { xa_comp_tmpl_index(xa_air_m4b_tmpl_texts()) } else { al_at(prep, 5) });
    let raw = xa_air_m4b_select_rt_raw_prep(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, index, prep, compact_p);
    let rt_data = nth(0, raw);
    let rt_rforms = nth(1, raw);
    let rt_fn_lbl_map = nth(3, raw);
    let cli_main_p = (if (!al_truthy(&(uses_jit_p))) { xa_air_m4b_main_export_p(cmod0b) } else { None });
    let sst1a = if ((!prep.is_none()) && (!al_truthy(&(jit_note_p))) && (cli_main_p == al_at(prep, 6))) {
        al_at(prep, 0)
    } else {
        xa_stream_add_ir(
            xa_air_m4b_trampoline_ir_opts(cli_main_p),
            4194304,
            xa_stream_new((if al_truthy(&(jit_note_p)) { xa_elf_air_jit_code_off() } else { 176 }), None)
        )
    };
    let sst1 = if al_truthy(&(uses_jit_p)) {
        xa_stream_add_ir(xa_air_m4b_jit_compat_ir(), 4194304, sst1a)
    } else {
        {
            let stubs = xa_air_m4b_nonjit_stubs_ir(nth(4, raw));
            if stubs.is_none() {
                sst1a
            } else {
                xa_stream_add_ir(stubs, 4194304, sst1a)
            }
        }
    };
    let rpr = xa_air_par_lower_compile_rt(rt_rforms, "x86-64", nth(2, raw), (if al_truthy(&(uses_jit_p)) { None } else { bclo_tbl }), rt_data, rt_fn_lbl_map, None, cmod0b, sst1, index);
    let cmod0d = nth(0, rpr);
    let sst2 = nth(1, rpr);
    let bclo_refs = (if al_truthy(&(uses_jit_p)) { map_keys(bclo_tbl) } else { (if pairp(nth(5, raw)) { xa_air_m4b_merge_bclos(bclo_refs0, xa_air_rt_bclo_refs_from_lists(nth(2, rpr), head(nth(5, raw)))) } else { xa_air_m4b_merge_bclos(bclo_refs0, xa_air_rt_bclo_refs_from_fn_lists(nth(2, rpr), rt_data, None, bclo_tbl)) }) });
    let jit_syms = if al_truthy(&(uses_jit_p)) {
        {
            let rt_data0 = xa_air_m4b_rt_data_opts(bclo_refs, None);
            let def_lbls = xa_air_m4b_collect_data_lbls(rt_data0, xa_lbl_put("xa_bss_base", true, nth(1, sst2)));
            xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_fn_lbl_map), def_lbls, None)
        }
    } else {
        None
    };
    vec![cmod0d, sst2, bclo_refs, jit_syms]
}

/// Parallel worker lowering one slice of user defs to AIR-H and running H-opt -> H2L -> L-opt for M4b Stage 1.
pub fn xa_air_m4b_par_vhl_chunk(task: Val) -> Val {
    let base_did = nth(0, task);
    let chunk_defs = nth(1, task);
    let fn_sigs = nth(2, task);
    let top_fn = nth(3, task);
    let pure_clo = nth(4, task);
    let st0 = xa_air_l_mk_st(fn_sigs, HashMap::new(), None, base_did);
    let st0a = xa_air_l_st_set_opts(st0, pure_clo, None, None, top_fn);
    let lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None);
    if al_truthy(&(xa_air_err_p(lr))) {
        lr
    } else {
        let hfuncs = head(tail(lr));
        let chunk_data = tail(tail(lr));
        let data_kinds = xa_air_h2l_build_data_kinds(chunk_data, HashMap::new());
        let lfuncs = xa_air_par_vhl_list(hfuncs, data_kinds, None, None);
        xa_air_ok(cons(lfuncs, chunk_data))
    }
}

/// M4b Stage 1: prepare user module, lower & optimize user functions to AIR-L (parallel when large), and detect JIT/bclo usage.
// !caps: (!jit !io !try)
pub fn xa_air_m4b_stage1_user(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val) -> Val {
    xa_air_m4b_stage1_user_mt(forms, caps_str, shk, pure, o2, None)
}

/// `xa-air-m4b-stage1-user` for a multi-target object build (`mt-opts` from xa-mt-opts-mk; nil = stock ELF64).
// !caps: (!jit !io !try)
pub fn xa_air_m4b_stage1_user_mt(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val, mt_opts: Val) -> Val {
    let cmod0 = if mt_opts.is_none() {
        xa_air_prep_cmod_opts(forms, caps_str, shk, None, pure, o2, None, None, true)
    } else {
        xa_air_prep_cmod_core(forms, caps_str, shk, None, pure, o2, None, None, true, xa_air_cli_tc_mode(), None, None, mt_opts)
    };
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))));
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let sb = xa_cmod_sandbox_p(cmod0);
    let verify_p = (if al_truthy(&(sb)) { sb } else { (!xa_cmod_caps(cmod0).is_none()) });
    let par_p = (sb.is_none() && (verify_p.is_none() && (n_f0 >= 160)));
    let res_pr = if al_truthy(&(par_p)) {
        {
            let sr = xa_air_l_scan_cmod(cmod0, top_fn, None);
            if al_truthy(&(xa_air_err_p(sr))) {
                panic!("{}", tail(sr));
            } else {
                let fn_sigs = nth(0, tail(sr));
                let defs = nth(1, tail(sr));
                let pure_clo = xa_air_l_cmod_pure_clo_p(cmod0, true);
                let n_defs = xa_list_len(defs);
                let nworkers = 8;
                let qd = al_div(n_defs, nworkers);
                let rd = al_mod(n_defs, nworkers);
                let tasks = xa_air_split_chunks_loop(defs, 0, nworkers, qd, rd, 0, 1000000, fn_sigs, top_fn, pure_clo, None, None, None);
                let res_vec = pmap_vec(xa_air_m4b_par_vhl_chunk, tasks);
                let mpr = xa_air_merge_lower_chunks(res_vec, 0, None, None);
                let lfuncs = head(mpr);
                let mod_data = tail(mpr);
                let fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0);
                let cmod0b = xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0);
                let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
                let lmod = xa_air_mk_mod("module", mod_data, lfuncs, vec!["target-independent"]);
                vec![fn_lbl_map, cmod0b, data_map, lmod]
            }
        }
    } else {
        {
            let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["module", true, None]);
            let hmod = (if al_truthy(&(xa_air_err_p(lr))) { panic!("{}", tail(lr)) } else { tail(lr) });
            let hfuncs0 = xa_air_mod_funcs(hmod);
            let mod_data = xa_air_mod_data(hmod);
            let fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0);
            let cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0);
            let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
            let lmod = xa_air_opt_compile_hmod(None, hmod);
            vec![fn_lbl_map, cmod0b, data_map, lmod]
        }
    };
    let fn_lbl_map = nth(0, res_pr);
    let cmod0b = nth(1, res_pr);
    let data_map = nth(2, res_pr);
    let lmod = nth(3, res_pr);
    let bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b);
    let uses_jit_p = xa_air_m4b_mod_uses_jit_p(lmod, bclo_refs0);
    vec![top_fn, fn_lbl_map, cmod0b, data_map, lmod, uses_jit_p, bclo_refs0]
}

/// M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
/// compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
pub fn xa_air_m4b_stage2_rt_opts(lmod: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, jit_note_p: Val) -> Val {
    let u_refs = if (al_truthy(&(uses_jit_p)) || lmod.is_none()) {
        None
    } else {
        xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(lmod), None)
    };
    xa_air_m4b_stage2_rt_from_refs(u_refs, cmod0b, uses_jit_p, bclo_refs0, None, jit_note_p, (!al_truthy(&(xa_cmod_o2_p(cmod0b)))))
}

/// True iff an M4b x86-64 binary is a JIT-capable compiler host (it links the JIT runtime and exports `xa-jit-compile`),
/// so it carries the `M4B_X64_JIT_V01` ELF note that `alien --jit-aln` requires.
/// Get the named export's membership without rebuilding the full ordered exports list.
pub fn xa_air_m4b_jit_note_p(uses_jit_p: Val, cmod: Val) -> Val {
    if al_truthy(&(uses_jit_p)) {
        if al_truthy(&(xa_sb_has_p("xa-jit-compile", xa_cmod_xcmfuns(cmod)))) {
            if al_truthy(&(xa_str_in_list_p("xa-jit-compile", xa_cmod_xcmfunord(cmod)))) {
                {
                    let exports = xa_cmod_xcmexports(cmod);
                    if exports.is_none() {
                        (xa_sb_get_val("xa-jit-compile", xa_cmod_xcmlocals(cmod))).is_none()
                    } else {
                        xa_str_in_list_p("xa-jit-compile", exports)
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

/// M4b Stage 3: compile user AIR-L functions in parallel and append `xa_init_program`.
pub fn xa_air_m4b_stage3_compile(lfuncs: Val, fn_lbl_map: Val, data_map: Val, cmod0d: Val, top_fn: Val, sst2: Val) -> Val {
    let f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0d), None, None);
    let fpr = xa_air_par_compile_fns(head(f_sp), None, fn_lbl_map, data_map, cmod0d, None, sst2);
    let cmod1 = xa_cmod_upd(head(fpr), _code, None);
    let sst3 = tail(fpr);
    let tpr = xa_air_compile_top_irs(tail(f_sp), fn_lbl_map, data_map, cmod1, None, None);
    let ipr = xa_air_m4b_compile_init_program(head(tpr), top_fn, sst3);
    let modf = head(ipr);
    let sstf = xa_air_stream_irs(tail(tpr), tail(ipr));
    cons(modf, sstf)
}

/// Compile forms into a full-featured M4b x86-64 ELF64 binary backed completely by the AIR-compiled runtime, honoring
/// `--profile` (per-function fids; the sequential path also disables inlining), `--check-contracts`, and `--trace`.
/// It first tries the overlapped pipeline (`xa-air-m4b-overlap-elf`). If that raises anything, the canonical sequential
/// pipeline runs instead, outside the trap, so every error (and which error wins) is exactly the canonical one.
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_full_prof(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val) -> Val {
    let hd = xa_air_prep_cmod_head(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, true, xa_air_cli_tc_mode(), None, None, None);
    let mod1c = al_at(hd, 0);
    let mres0 = al_at(hd, 1);
    let r = xa_try(
        (|| {
            xa_air_m4b_overlap_elf(mod1c, mres0, o2, prof)
        })
    );
    if (al_at(r, 0) == sym("ok")) {
        al_at(r, 1)
    } else {
        xa_compile_air_m4b_cmod_elf(xa_air_prep_cmod_canon_tail(mod1c, mres0, o2), prof)
    }
}

/// Overlapped back half of `xa-compile-air-m4b-elf-full-prof`: the pure validating type check (the `-O2` declared-type
/// precheck when it applies, else the final pass's generic checker) is deferred into the parallel codegen wave as one
/// more task. Every path runs a pending check before returning, and deferring changes no module, so a returned ELF is
/// byte-identical to the canonical one; on any raise the caller falls back to the canonical pipeline.
// !caps: (!jit !try)
pub fn xa_air_m4b_overlap_elf(mod1c: Val, mres0: Val, o2: Val, prof: Val) -> Val {
    let chk0 = if (al_truthy(&(o2)) && al_truthy(&(xa_o2_precheck_applies_p(mod1c)))) {
        vec![sym("o2pre"), mod1c, mres0]
    } else {
        None
    };
    let tl = xa_air_prep_cmod_tail(mod1c, mres0, o2, (!chk0.is_none()), chk0.is_none());
    let chk = (if chk0.is_none() { tail(tl) } else { chk0 });
    xa_compile_air_m4b_cmod_elf_chk(head(tl), prof, chk)
}

/// Test whether a lowercased symbol name is one of the four JIT/sandbox builtins requiring the full runtime.
pub fn xa_air_m4b_jit_bi_name_p(nm: Val) -> Val {
    (
        (nm == "xa-jit-call") ||
        (
            (nm == "xa-jit-sandbox") ||
            ((nm == "xa-jit-sandbox-stats") || (nm == "xa-jit-sandbox-isolated"))
        )
    )
}

/// Check whether any symbol inside an S-expression binder/pattern tree matches a JIT builtin name.
pub fn xa_air_m4b_sexp_has_jit_bi_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            if al_truthy(&(xa_air_m4b_jit_bi_name_p(x.to_string()))) {
                true
            } else {
                xa_air_m4b_sexp_has_jit_bi_p(rem)
            }
        } else if pairp(x) {
            xa_air_m4b_sexp_has_jit_bi_p(cons(head(x), cons(tail(x), rem)))
        } else {
            xa_air_m4b_sexp_has_jit_bi_p(rem)
        }
    }
}

/// Push each element of a proper or dotted expression list onto the scan worklist `stk`.
pub fn xa_air_m4b_push_elems(xs: Val, stk: Val) -> Val {
    if pairp(xs) {
        xa_air_m4b_push_elems(tail(xs), cons(head(xs), stk))
    } else {
        stk
    }
}

/// Check whether any binder LHS in a `let`/`let*`/`par-let` binding list shadows a JIT builtin name, pushing RHS expressions onto `stk`.
pub fn xa_air_m4b_scan_let_bnds(bnds: Val, stk: Val) -> Val {
    if pairp(bnds).is_none() {
        cons(None, stk)
    } else if pairp(head(bnds)) {
        let b = head(bnds);
        if al_truthy(&(xa_air_m4b_sexp_has_jit_bi_p(vec![head(b)]))) {
            cons(true, None)
        } else {
            xa_air_m4b_scan_let_bnds(tail(bnds), xa_air_m4b_push_elems(tail(b), stk))
        }
    } else {
        xa_air_m4b_scan_let_bnds(tail(bnds), stk)
    }
}

/// Check whether any `match` arm pattern shadows a JIT builtin name, pushing arm body expressions onto `stk`.
pub fn xa_air_m4b_scan_match_arms(arms: Val, stk: Val) -> Val {
    if pairp(arms).is_none() {
        cons(None, stk)
    } else if pairp(head(arms)) {
        let arm = head(arms);
        if al_truthy(&(xa_air_m4b_sexp_has_jit_bi_p(vec![head(arm)]))) {
            cons(true, None)
        } else {
            xa_air_m4b_scan_match_arms(tail(arms), xa_air_m4b_push_elems(tail(arm), stk))
        }
    } else {
        xa_air_m4b_scan_match_arms(tail(arms), stk)
    }
}

/// Push test and body expressions of every `cond` clause onto `stk` without treating clauses as call forms.
pub fn xa_air_m4b_push_cond_cls(cls: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        stk
    } else if pairp(head(cls)) {
        xa_air_m4b_push_cond_cls(tail(cls), xa_air_m4b_push_elems(head(cls), stk))
    } else {
        xa_air_m4b_push_cond_cls(tail(cls), stk)
    }
}

/// Push body expressions of every `case` clause onto `stk`, skipping quoted datum key heads.
pub fn xa_air_m4b_push_case_cls(cls: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        stk
    } else if pairp(head(cls)) {
        xa_air_m4b_push_case_cls(tail(cls), xa_air_m4b_push_elems(tail(head(cls)), stk))
    } else {
        xa_air_m4b_push_case_cls(tail(cls), stk)
    }
}

/// Scan an unquoted expression worklist for unshadowed `(xa-jit-call ...)` / `(xa-jit-sandbox* ...)` calls.
pub fn xa_air_m4b_expr_jit_scan(stk: Val, found: Val) -> Val {
    if stk.is_none() {
        found
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if (!pairp(x)) {
            xa_air_m4b_expr_jit_scan(rem, found)
        } else {
            let hd = head(x);
            let tl = tail(x);
            if (!symbolp(hd)) {
                xa_air_m4b_expr_jit_scan(cons(hd, xa_air_m4b_push_elems(tl, rem)), found)
            } else if al_eq(hd, sym("quote")) {
                xa_air_m4b_expr_jit_scan(rem, found)
            } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("let*")) || al_eq(hd, sym("par-let"))) && pairp(tl)) {
                let br = xa_air_m4b_scan_let_bnds(head(tl), xa_air_m4b_push_elems(tail(tl), rem));
                if al_truthy(&(head(br))) {
                    None
                } else {
                    xa_air_m4b_expr_jit_scan(tail(br), found)
                }
            } else if ((al_eq(hd, sym("lambda")) || al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) && pairp(tl)) {
                if al_truthy(&(xa_air_m4b_sexp_has_jit_bi_p(vec![head(tl)]))) {
                    None
                } else {
                    xa_air_m4b_expr_jit_scan(xa_air_m4b_push_elems(tail(tl), rem), found)
                }
            } else if (al_eq(hd, sym("match")) && pairp(tl)) {
                let mr = xa_air_m4b_scan_match_arms(tail(tl), cons(head(tl), rem));
                if al_truthy(&(head(mr))) {
                    None
                } else {
                    xa_air_m4b_expr_jit_scan(tail(mr), found)
                }
            } else if al_eq(hd, sym("cond")) {
                xa_air_m4b_expr_jit_scan(xa_air_m4b_push_cond_cls(tl, rem), found)
            } else if (al_eq(hd, sym("case")) && pairp(tl)) {
                xa_air_m4b_expr_jit_scan(xa_air_m4b_push_case_cls(tail(tl), cons(head(tl), rem)), found)
            } else {
                let hn = hd.to_string();
                if (hn == "__xa_vec_lit") {
                    xa_air_m4b_expr_jit_scan(rem, found)
                } else if ((!(hn == "xa-jit-call")) && al_truthy(&(xa_air_m4b_jit_bi_name_p(hn)))) {
                    xa_air_m4b_expr_jit_scan(xa_air_m4b_push_elems(tl, rem), true)
                } else {
                    xa_air_m4b_expr_jit_scan(xa_air_m4b_push_elems(tl, rem), found)
                }
            }
        }
    }
}

/// Scan reachable module functions for any unshadowed call to a JIT builtin so full RT linking can overlap user codegen.
pub fn xa_air_m4b_defuns_jit_call_p(names: Val, funs: Val) -> Val {
    if names.is_none() {
        None
    } else {
        let frec = tail(xa_sb_get(head(names), funs));
        let pnames = xa_param_names_list(nth(2, frec), None);
        if ((!al_truthy(&(xa_air_m4b_sexp_has_jit_bi_p(pnames)))) &&
            al_truthy(&(xa_air_m4b_expr_jit_scan(nth(3, frec), None)))) {
            true
        } else {
            xa_air_m4b_defuns_jit_call_p(tail(names), funs)
        }
    }
}

/// Conservative zero-false-positive pre-JIT check on `cmod0`: true if a JIT host entrypoint is defined or an unshadowed JIT builtin call exists.
pub fn xa_air_m4b_pre_jit_p(cmod0: Val) -> Val {
    let funs0 = xa_cmod_xcmfuns(cmod0);
    if ((!(xa_sb_get("xa-jit-compile", funs0)).is_none()) ||
        (!(xa_sb_get("xa-jit-compile-sandbox", funs0)).is_none()) ||
        (!(xa_sb_get("xa_jit_compile", funs0)).is_none()) ||
        (!(xa_sb_get("xa_jit_compile_sandbox", funs0)).is_none())) {
        true
    } else if ((!(xa_sb_get("xa-jit-call", funs0)).is_none()) ||
        (!(xa_sb_get("xa-jit-sandbox", funs0)).is_none()) ||
        (!(xa_sb_get("xa-jit-sandbox-stats", funs0)).is_none()) ||
        (!(xa_sb_get("xa-jit-sandbox-isolated", funs0)).is_none())) {
        None
    } else if al_truthy(&(xa_air_m4b_expr_jit_scan(xa_cmod_xcmtops(cmod0), None))) {
        true
    } else {
        xa_air_m4b_defuns_jit_call_p(xa_cmod_xcmfunord(cmod0), funs0)
    }
}

/// Check whether an AIR operand list contains an `imm-sym` referencing any JIT/sandbox runtime routine or closure.
pub fn xa_air_m4b_ops_jit_p(ops: Val) -> Val {
    if ops.is_none() {
        None
    } else {
        let o = head(ops);
        if (pairp(o) &&
            al_eq(head(o), sym("imm-sym")) &&
            al_truthy(&(xa_air_m4b_full_runtime_ref_p((nth(1, o)).to_string())))) {
            true
        } else {
            xa_air_m4b_ops_jit_p(tail(ops))
        }
    }
}

/// Check whether any instruction in a block instruction vector references a JIT runtime symbol.
pub fn xa_air_m4b_insts_jit_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_air_m4b_ops_jit_p(xa_air_inst_args(al_at(insts, i))))) {
        true
    } else {
        xa_air_m4b_insts_jit_p(insts, al_wrap((i + 1)), n)
    }
}

/// Check whether any block of a lowered AIR function references a JIT runtime symbol.
pub fn xa_air_m4b_blks_jit_p(blks: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let b = al_at(blks, i);
        let ins = xa_air_blk_insts(b);
        if (al_truthy(&(xa_air_m4b_insts_jit_p(ins, 0, ins.len()))) ||
            al_truthy(&(xa_air_m4b_ops_jit_p(xa_air_term_args(xa_air_blk_term(b)))))) {
            true
        } else {
            xa_air_m4b_blks_jit_p(blks, al_wrap((i + 1)), n)
        }
    }
}

/// Exact JIT-requirement check over already-lowered AIR-H functions (exits on first JIT reference).
pub fn xa_air_m4b_hfuncs_jit_p(fns: Val) -> Val {
    if fns.is_none() {
        None
    } else {
        let fn_ = head(fns);
        let blks = xa_air_fn_blocks(fn_);
        if (al_truthy(&(xa_air_rt_jit_fn_name_p(xa_air_fn_name(fn_)))) ||
            al_truthy(&(xa_air_m4b_blks_jit_p(blks, 0, blks.len())))) {
            true
        } else {
            xa_air_m4b_hfuncs_jit_p(tail(fns))
        }
    }
}

/// Parallel fused worker compiling a slice of already-lowered AIR-H functions (H-opt -> H2L -> L-opt -> BE -> stream).
pub fn xa_air_m4b_par_fused_hfunc_chunk(task: Val) -> Val {
    let base_id = nth(0, task);
    let chunk_hfuncs = nth(1, task);
    let cmodw = nth(2, task);
    let data_kinds = nth(3, task);
    let fn_lbl_map = nth(4, task);
    let data_map = nth(5, task);
    let top_fn = nth(6, task);
    let wopts = nth(7, task);
    let init_jit_p = nth(0, wopts);
    let prof = nth(1, wopts);
    let m0 = xa_cmod_upd(
        cmodw,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    );
    let bclo_tbl = (if al_truthy(&(init_jit_p)) { HashMap::new() } else { xa_air_rt_bclo_table() });
    let target = xa_air_ra_target_x64();
    let pctx = (if prof.is_none() { None } else { cons(xa_cmod_xcmfuns(m0), top_fn) });
    let res = xa_air_m4b_par_fused_chunk_loop(chunk_hfuncs, data_kinds, fn_lbl_map, data_map, bclo_tbl, m0, xa_stream_new(0, None), None, target, init_jit_p, HashMap::new(), None, HashMap::new(), None, pctx);
    let mf = nth(0, res);
    let csst = nth(1, res);
    let sdefs = nth(2, res);
    let jit0 = nth(3, res);
    let bseen0 = nth(4, res);
    let bacc0 = nth(5, res);
    let rt_refs = nth(6, res);
    let b2 = if al_truthy(&(jit0)) {
        cons(bseen0, bacc0)
    } else {
        xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(mf), bclo_tbl, bseen0, bacc0)
    };
    let b3 = if al_truthy(&(jit0)) {
        b2
    } else {
        xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(mf), bclo_tbl, head(b2), tail(b2))
    };
    let bclos = (if al_truthy(&(jit0)) { None } else { reverse(tail(b3)) });
    let jit_f = (if al_truthy(&(jit0)) { jit0 } else { xa_air_m4b_any_full_runtime_ref_p(bclos) });
    let cpos0 = head(csst);
    let cpad = xa_align16_pad(cpos0);
    let cpos = al_wrap((cpos0 + cpad));
    let cacc = xa_push_nops(cpad, nth(2, csst));
    let packed = xa_par_pack_cacc(cacc, 0, None, None);
    let pchunk = vec![
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        sdefs,
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf)
    ];
    vec![pchunk, jit_f, bclos, (if al_truthy(&(jit_f)) { None } else { rt_refs })]
}

/// Single-worker full-JIT RT compiler running inside the unified `pmap-vec` wave: loads raw RT forms, pre-interns
/// RT data, parses the template table, links all routines (with live fallback), packs bytes, and builds JIT sym candidates.
pub fn xa_comp_rt_par_full_worker(task: Val) -> Val {
    let base_id = nth(0, task);
    let mod1b = nth(1, task);
    let rt_fast = xa_comp_rt_full_fast();
    let rt_data = nth(0, rt_fast);
    let rt_rforms = nth(1, rt_fast);
    let rt_fn_lbl_map = nth(3, rt_fast);
    let m0a = xa_cmod_upd(
        mod1b,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    );
    let m0 = xa_air_preintern_data_loop(rt_data, m0a);
    let tmpl = xa_comp_tmpl_index(xa_air_m4b_tmpl_texts());
    let starts = xa_comp_rt_tmpl_starts(rt_rforms, tmpl, m0, None);
    let res = if (!starts.is_none()) {
        xa_comp_rt_tmpl_chunk_loop(starts, xa_cmod_xcmid(m0), m0, 0, None, None, None, None, tmpl)
    } else {
        {
            let full_forms = xa_air_rt_full_merged_forms();
            let sigs = xa_air_rt_scan_mod_sigs(full_forms, xa_air_rt_default_sigs());
            let full_lbl_map = xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(full_forms, HashMap::new()));
            let rt_dm = xa_be_x64_build_data_map_loop(rt_data, HashMap::new());
            let target = xa_air_ra_target_x64();
            xa_air_par_rt_lower_compile_loop(rt_rforms, "x86-64", sigs, None, full_lbl_map, rt_dm, m0, xa_stream_new(0, None), None, target, None, tmpl)
        }
    };
    let mf = nth(0, res);
    let csst = nth(1, res);
    let cpos0 = head(csst);
    let cpad = xa_align16_pad(cpos0);
    let cpos = al_wrap((cpos0 + cpad));
    let cacc = xa_push_nops(cpad, nth(2, csst));
    let packed = xa_par_pack_cacc(cacc, 0, None, None);
    vec![
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        nth(2, res),
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf),
        xa_air_rt_jit_syms_from(rt_fn_lbl_map)
    ]
}

/// Unified single-wave worker dispatching user def chunks, user AIR-H chunks, the full RT worker, and a deferred
/// frontend type check (`tychk`, see `xa-air-run-deferred-chk`) in one `pmap-vec`.
pub fn xa_air_m4b_unified_worker(task: Val) -> Val {
    let tag = head(task);
    if al_eq(tag, sym("tychk")) {
        xa_air_run_deferred_chk(tail(task))
    } else if al_eq(tag, sym("rt-full")) {
        xa_comp_rt_par_full_worker(tail(task))
    } else if al_eq(tag, sym("rt")) {
        xa_comp_rt_par_tmpl_chunk(tail(task))
    } else if al_eq(tag, sym("hfn")) {
        head(xa_air_m4b_par_fused_hfunc_chunk(tail(task)))
    } else {
        head(xa_air_m4b_par_fused_chunk(tail(task)))
    }
}

/// Pack LPT def chunks into a list of `xa-air-m4b-par-fused-chunk` tasks (tagged with `tag` when non-nil).
pub fn xa_air_m4b_mk_def_tasks(chunks: Val, k: Val, id0: Val, cmodw: Val, fn_sigs: Val, fn_lbl_map0: Val, top_fn: Val, wopts: Val, tag: Val, acc: Val) -> Val {
    if chunks.is_none() {
        reverse(acc)
    } else {
        let raw = vec![
            k,
            (id0 + ((k + 1) * 10000000)),
            ((k + 1) * 1000000),
            head(chunks),
            cmodw,
            fn_sigs,
            fn_lbl_map0,
            top_fn,
            wopts
        ];
        let item = (if tag.is_none() { raw } else { cons(tag, raw) });
        xa_air_m4b_mk_def_tasks(tail(chunks), al_wrap((k + 1)), id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts, tag, cons(item, acc))
    }
}

/// Pack LPT AIR-H function chunks into a list of `xa-air-m4b-par-fused-hfunc-chunk` tasks (tagged with `tag` when non-nil).
pub fn xa_air_m4b_mk_hfn_tasks(chunks: Val, k: Val, id0: Val, cmodw: Val, data_kinds: Val, fn_lbl_map: Val, data_map: Val, top_fn: Val, wopts: Val, tag: Val, acc: Val) -> Val {
    if chunks.is_none() {
        reverse(acc)
    } else {
        let raw = vec![
            (id0 + ((k + 1) * 10000000)),
            head(chunks),
            cmodw,
            data_kinds,
            fn_lbl_map,
            data_map,
            top_fn,
            wopts
        ];
        let item = (if tag.is_none() { raw } else { cons(tag, raw) });
        xa_air_m4b_mk_hfn_tasks(tail(chunks), al_wrap((k + 1)), id0, cmodw, data_kinds, fn_lbl_map, data_map, top_fn, wopts, tag, cons(item, acc))
    }
}

/// `pmap-vec` worker for a non-JIT fused wave: `(tychk . chk)` runs a deferred type check, `(rtprep . task)` the runtime
/// preparation (`xa-air-m4b-rt-prep`), and `(hfn . task)` and `(def . task)` return the complete fused AIR-H / def chunk
/// results.
pub fn xa_air_m4b_chk_wave_worker(task: Val) -> Val {
    let tag = head(task);
    if al_eq(tag, sym("tychk")) {
        xa_air_run_deferred_chk(tail(task))
    } else if al_eq(tag, sym("rtprep")) {
        xa_air_m4b_rt_prep(tail(task))
    } else if al_eq(tag, sym("hfn")) {
        xa_air_m4b_par_fused_hfunc_chunk(tail(task))
    } else {
        xa_air_m4b_par_fused_chunk(tail(task))
    }
}

/// Runtime work a shaken static M4b compile needs from no user runtime reference, run as one more task of the fused user
/// wave (a worker that finished its chunks takes it while the slowest chunk finishes) instead of on the critical path
/// after the wave: the trampoline stream at the static code offset, the parsed non-PAL portable data records with their
/// builtin closures, the builtin closures of a module's data and quotes and of AIR data, the template index and the
/// template reachability closure of the roots every static ELF keeps (nil without complete templates). Transferring
/// them back costs the main thread far less than building them. `task` is (cmodp-or-nil ir-data-or-nil cli-main-p o2-p).
/// Returns #(trampoline-sst data-items cmod-bclos data-bclos visited index cli-main-p compact-p).
pub fn xa_air_m4b_rt_prep(task: Val) -> Val {
    xa_air_m4b_rt_prep_index(task, xa_comp_tmpl_index(xa_air_m4b_tmpl_texts()))
}

/// `xa-air-m4b-rt-prep` over a given template index (the template generator checks freshly built tables with it).
pub fn xa_air_m4b_rt_prep_index(task: Val, index: Val) -> Val {
    let cmodp = nth(0, task);
    let md = nth(1, task);
    let cli_main_p = nth(2, task);
    let bclo_tbl = xa_air_rt_bclo_table();
    let pal = xa_air_rt_pal_data();
    let compact_p = (!(al_truthy(&(nth(3, task)))));
    let li = xa_air_m4b_tmpl_standalone_link_info(index, compact_p);
    vec![
        xa_stream_add_ir(xa_air_m4b_trampoline_ir_opts(cli_main_p), 4194304, xa_stream_new(176, None)),
        xa_air_rt_static_data_items(
            xa_air_rt_full_data_forms_pal(pal),
            xa_air_m4b_static_pal_labels(pal),
            bclo_tbl,
            None
        ),
        (if cmodp.is_none() { None } else { xa_air_rt_collect_bclo_refs(None, cmodp) }),
        if md.is_none() {
            None
        } else {
            reverse(tail(xa_air_rt_scan_sexp_bclos(md, bclo_tbl, HashMap::new(), None)))
        },
        if li.is_none() {
            None
        } else {
            xa_air_m4b_tmpl_reach(
                xa_air_m4b_tmpl_err_roots(
                    head(li),
                    xa_rev_prepend(xa_air_rt_shake_core_roots(), xa_air_m4b_static_rt_roots())
                ),
                HashMap::new(),
                nth(2, li),
                head(tail(li)),
                bclo_tbl,
                index
            )
        },
        index,
        cli_main_p,
        compact_p
    ]
}

/// The PAL-only data labels a static x86-64 ELF drops unconditionally (keeping `rt_d_ffi_*` gated by `rt_ffi_trap_msg`).
pub fn xa_air_m4b_static_pal_labels(pal: Val) -> Val {
    if al_truthy(&(xa_air_rt_static_target_p("x86-64"))) {
        xa_air_rt_pal_nonffi_label_set(pal, HashMap::new())
    } else {
        HashMap::new()
    }
}

/// Collect `v[i..k)` into a fresh vector, walking `k` down (used to drop the deferred-check slot from wave results).
pub fn xa_air_vec_from_loop(v: Val, i: Val, k: Val, acc: Val) -> Val {
    if (k <= i) {
        xa_air_list_to_vec(acc)
    } else {
        xa_air_vec_from_loop(v, i, al_wrap((k - 1)), cons(al_at(v, al_wrap((k - 1))), acc))
    }
}

/// Results of a fused wave `tasks` (`hfn` or `def` chunk tasks) plus the runtime preparation task `prep`
/// ((cmodp ir-data), see `xa-air-m4b-rt-prep`) queued after the chunks. A pending deferred type check `chk` runs as the
/// last task, so the heaviest (first) chunk still starts at once on the calling thread; any wave error sends
/// `xa-compile-air-m4b-elf-full-prof` to its canonical fallback, so a type error still outranks every codegen trap.
/// Returns (chunk-results . preparation).
pub fn xa_air_m4b_pmap_fused(tasks: Val, tag: Val, chk: Val, prep: Val) -> Val {
    let n = tasks.len();
    let tail_2 = cons(cons(sym("rtprep"), prep), (if chk.is_none() { None } else { vec![cons(sym("tychk"), chk)] }));
    let rv = pmap_vec(
        xa_air_m4b_chk_wave_worker,
        xa_air_list_to_vec(xa_air_m4b_tag_tasks_loop(tasks, tag, al_wrap((n - 1)), tail_2))
    );
    cons(xa_air_vec_from_loop(rv, 0, n, None), al_at(rv, n))
}

/// Tag every task of `tasks[0..i]` with `tag`, preserving order.
pub fn xa_air_m4b_tag_tasks_loop(tasks: Val, tag: Val, i: Val, acc: Val) -> Val {
    if (i < 0) {
        acc
    } else {
        xa_air_m4b_tag_tasks_loop(tasks, tag, al_wrap((i - 1)), cons(cons(tag, al_at(tasks, i)), acc))
    }
}

/// Execute User chunks, optional Top chunk, and the single full RT worker in ONE `pmap-vec` wave for full-JIT builds,
/// hiding all RT loading, template indexing, and linking completely behind user codegen, then emit the deterministic ELF64.
/// A pending deferred type check `chk` rides the same wave as its last task (see `xa-air-m4b-pmap-fused`).
pub fn xa_air_m4b_finish_unified_jit(cmodp: Val, top_fn: Val, user_tasks: Val, top_task: Val, k_user: Val, id_base: Val, chk: Val) -> Val {
    let has_top = (!top_task.is_none());
    let rt_off = (if al_truthy(&(has_top)) { al_wrap((k_user + 1)) } else { k_user });
    let cmodw_rt = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp));
    let id_rt = (id_base + ((rt_off + 3) * 10000000));
    let rt_task = cons(sym("rt-full"), vec![id_rt, cmodw_rt]);
    let tail_tasks = (if al_truthy(&(has_top)) { vec![top_task, rt_task] } else { vec![rt_task] });
    let all_list = xa_append_fast(user_tasks, tail_tasks);
    let res_vec = if chk.is_none() {
        pmap_vec(xa_air_m4b_unified_worker, xa_air_list_to_vec(all_list))
    } else {
        {
            let rv = pmap_vec(
                xa_air_m4b_unified_worker,
                xa_air_list_to_vec(xa_append_fast(all_list, vec![cons(sym("tychk"), chk)]))
            );
            xa_air_vec_from_loop(rv, 0, al_wrap((rv.len() - 1)), None)
        }
    };
    let jit_note_p = xa_air_m4b_jit_note_p(true, cmodp);
    let sst0 = xa_stream_new((if al_truthy(&(jit_note_p)) { xa_elf_air_jit_code_off() } else { 176 }), None);
    let sst1a = xa_stream_add_ir(xa_air_m4b_trampoline_ir(), 4194304, sst0);
    let sst1 = xa_stream_add_ir(xa_air_m4b_jit_compat_ir(), 4194304, sst1a);
    let rpos0 = head(sst1);
    let rpad0 = xa_align16_pad(rpos0);
    let rpr = xa_par_merge_chunks_range(res_vec, rt_off, al_wrap((rt_off + 1)), cmodp, 4194304, al_wrap((rpos0 + rpad0)), nth(1, sst1), xa_push_nops(rpad0, nth(2, sst1)), xa_cmod_xcmcold(cmodp), xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp), true);
    let cmod0d = head(rpr);
    let sst2 = tail(rpr);
    let rt_jit_cands = nth(11, al_at(res_vec, rt_off));
    let bclo_refs = map_keys(xa_air_rt_bclo_table());
    let rt_data0 = xa_air_m4b_rt_data_opts(bclo_refs, None);
    let def_lbls = xa_air_m4b_collect_data_lbls(rt_data0, xa_lbl_put("xa_bss_base", true, nth(1, sst2)));
    let jit_syms = xa_air_rt_filter_defined_syms(rt_jit_cands, def_lbls, None);
    let upos0 = head(sst2);
    let upad0 = xa_align16_pad(upos0);
    let fpr = xa_par_merge_chunks_range(res_vec, 0, k_user, cmod0d, 4194304, al_wrap((upos0 + upad0)), nth(1, sst2), xa_push_nops(upad0, nth(2, sst2)), xa_cmod_xcmcold(cmod0d), xa_cmod_xcmsyms(cmod0d), xa_cmod_xcmsymord(cmod0d), xa_cmod_xcmstrs(cmod0d), xa_cmod_xcmstrord(cmod0d), xa_cmod_xcmbigs(cmod0d), xa_cmod_xcmbigord(cmod0d), xa_cmod_xcmquos(cmod0d), xa_cmod_xcmdata(cmod0d), true);
    let top_cres = (if al_truthy(&(has_top)) { al_at(res_vec, k_user) } else { None });
    let cmod1a = xa_cmod_upd(head(fpr), _code, None);
    let cmod1b = (if top_cres.is_none() { cmod1a } else { xa_air_merge_chunk_cmod(top_cres, cmod1a) });
    let cmod1 = xa_cmod_upd(cmod1b, _id, (id_base + ((rt_off + 5) * 10000000)));
    let sst3 = tail(fpr);
    let iq = xa_air_m4b_compile_init_program_qs(cmod1, top_fn, sst3);
    let ipr = head(iq);
    let modf = head(ipr);
    let sstf0 = tail(ipr);
    let sstf = (if top_cres.is_none() { sstf0 } else { xa_air_append_chunk_code(top_cres, 4194304, sstf0) });
    let rtdata = xa_air_m4b_rt_data_opts(bclo_refs, jit_syms);
    let udata = xa_air_m4b_user_data_qs(modf, tail(iq));
    xa_dwarf_finish_elf(
        modf,
        sstf,
        rtdata,
        udata,
        (if al_truthy(&(jit_note_p)) { concat("M4B_X64_", "JIT_V01") } else { None })
    )
}

/// Compile already-lowered AIR-H functions in a parallel fused pipeline (LPT chunks + single-wave RT overlap when JIT),
/// running a pending deferred type check `chk` inside the codegen wave.
pub fn xa_air_m4b_finish_hmod_par(cmod0: Val, top_fn: Val, prof: Val, hfuncs: Val, mod_data: Val, chk: Val) -> Val {
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs, fn_lbl_map0, 0);
    let cmod0b = xa_air_emit_lam_clos(hfuncs, fn_lbl_map, top_fn, cmod0);
    let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
    let data_kinds = xa_air_h2l_build_data_kinds(mod_data, HashMap::new());
    let cmodp = xa_air_preintern_data_loop(mod_data, cmod0b);
    let f_sp = xa_air_split_top_fn(hfuncs, top_fn, xa_cmod_xcmfuns(cmodp), None, None);
    let u_hfns = head(f_sp);
    let top_hfns = tail(f_sp);
    let hjit = xa_air_m4b_hfuncs_jit_p(hfuncs);
    let cmod_bclos0 = (if al_truthy(&(hjit)) { None } else { xa_air_rt_collect_bclo_refs(None, cmodp) });
    let pre_jit_p = (if al_truthy(&(hjit)) { hjit } else { xa_air_m4b_any_full_runtime_ref_p(cmod_bclos0) });
    let cmodw = xa_air_m4b_worker_cmod(cmodp, prof);
    let id0 = xa_cmod_xcmid(cmodp);
    let n_u = xa_list_len(u_hfns);
    let nchunks = xa_air_choose_nchunks(n_u, pre_jit_p);
    let u_chunks = xa_air_lpt_partition(xa_air_weight_hfns_loop(u_hfns, None), nchunks);
    let k_user = xa_list_len(u_chunks);
    let wopts = vec![pre_jit_p, prof];
    if al_truthy(&(pre_jit_p)) {
        let u_tasks = xa_air_m4b_mk_hfn_tasks(u_chunks, 0, id0, cmodw, data_kinds, fn_lbl_map, data_map, top_fn, wopts, sym("hfn"), None);
        let top_task = if top_hfns.is_none() {
            None
        } else {
            cons(
                sym("hfn"),
                vec![
                    (id0 + ((k_user + 1) * 10000000)),
                    top_hfns,
                    cmodw,
                    data_kinds,
                    fn_lbl_map,
                    data_map,
                    top_fn,
                    wopts
                ]
            )
        };
        xa_air_m4b_finish_unified_jit(cmodp, top_fn, u_tasks, top_task, k_user, id0, chk)
    } else {
        let u_tasks = xa_air_m4b_mk_hfn_tasks(u_chunks, 0, id0, cmodw, data_kinds, fn_lbl_map, data_map, top_fn, wopts, None, None);
        let has_top = (!top_hfns.is_none());
        let all_tasks = xa_air_list_to_vec(
            if al_truthy(&(has_top)) {
                xa_append_fast(
                    u_tasks,
                    vec![
                        vec![
                            (id0 + ((k_user + 1) * 10000000)),
                            top_hfns,
                            cmodw,
                            data_kinds,
                            fn_lbl_map,
                            data_map,
                            top_fn,
                            wopts
                        ]
                    ]
                )
            } else {
                u_tasks
            }
        );
        let wave = xa_air_m4b_pmap_fused(all_tasks, sym("hfn"), chk, vec![None, mod_data, xa_air_m4b_main_export_p(cmodp), xa_cmod_o2_p(cmodp)]);
        let raw_vec = head(wave);
        let prep = tail(wave);
        let top_raw = (if al_truthy(&(has_top)) { al_at(raw_vec, k_user) } else { None });
        let unp0 = xa_air_m4b_unpack_fused_loop(raw_vec, 0, k_user, None, pre_jit_p, HashMap::new(), None, HashMap::new(), None, None);
        let unp = if top_raw.is_none() {
            unp0
        } else {
            {
                let t_unp = xa_air_m4b_unpack_fused_loop(vec![top_raw], 0, 1, None, nth(1, unp0), HashMap::new(), None, HashMap::new(), None, nth(4, unp0));
                let tj = nth(1, t_unp);
                let tb = (if al_truthy(&(tj)) { None } else { xa_air_m4b_merge_bclos(nth(2, t_unp), nth(2, unp0)) });
                let tr = (if al_truthy(&(tj)) { None } else { xa_append_fast(nth(3, t_unp), nth(3, unp0)) });
                vec![nth(0, unp0), tj, tb, tr, nth(4, t_unp)]
            }
        };
        let user_res_vec = nth(0, unp);
        let top_cres = (if top_raw.is_none() { None } else { nth(0, top_raw) });
        let jit_chunks = nth(1, unp);
        let chunk_bclos = nth(2, unp);
        let u_refs = nth(3, unp);
        let has_quos_p = nth(4, unp);
        let md_bclos = (if al_truthy(&(jit_chunks)) { None } else { al_at(prep, 3) });
        let cmod_bclos = (if al_truthy(&(jit_chunks)) { None } else { cmod_bclos0 });
        let bclo_refs0 = if al_truthy(&(jit_chunks)) {
            None
        } else {
            xa_air_m4b_merge_bclos(chunk_bclos, xa_air_m4b_merge_bclos(md_bclos, cmod_bclos))
        };
        let uses_jit_p = if al_truthy(&(jit_chunks)) {
            jit_chunks
        } else {
            xa_air_m4b_any_full_runtime_ref_p(bclo_refs0)
        };
        let jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmodp);
        let cmod_rt0 = xa_cmod_upd(cmodp, _id, (id0 + ((k_user + 3) * 10000000)));
        let s2 = xa_air_m4b_stage2_rt_prep(u_refs, cmod_rt0, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p, prep, (!al_truthy(&(xa_cmod_o2_p(cmod_rt0)))));
        let cmod0d = nth(0, s2);
        let sst2 = nth(1, s2);
        let bclo_refs = nth(2, s2);
        let jit_syms = nth(3, s2);
        let pos0 = head(sst2);
        let pad0 = xa_align16_pad(pos0);
        let pos0a = al_wrap((pos0 + pad0));
        let acc0a = xa_push_nops(pad0, nth(2, sst2));
        let fpr = xa_par_merge_chunks_opts(user_res_vec, 0, cmod0d, 4194304, pos0a, nth(1, sst2), acc0a, xa_cmod_xcmcold(cmod0d), xa_cmod_xcmsyms(cmod0d), xa_cmod_xcmsymord(cmod0d), xa_cmod_xcmstrs(cmod0d), xa_cmod_xcmstrord(cmod0d), xa_cmod_xcmbigs(cmod0d), xa_cmod_xcmbigord(cmod0d), xa_cmod_xcmquos(cmod0d), xa_cmod_xcmdata(cmod0d), true);
        let cmod1a = xa_cmod_upd(head(fpr), _code, None);
        let cmod1 = (if top_cres.is_none() { cmod1a } else { xa_air_merge_chunk_cmod(top_cres, cmod1a) });
        let sst3 = tail(fpr);
        let iq = xa_air_m4b_compile_init_program_qs(cmod1, top_fn, sst3);
        let ipr = head(iq);
        let modf = head(ipr);
        let sstf0 = tail(ipr);
        let sstf = (if top_cres.is_none() { sstf0 } else { xa_air_append_chunk_code(top_cres, 4194304, sstf0) });
        let bclo_refs_f = if al_truthy(&(uses_jit_p)) {
            bclo_refs
        } else {
            xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf))
        };
        let rtdata = xa_air_m4b_rt_data_opts(bclo_refs_f, jit_syms);
        let udata = xa_air_m4b_user_data_qs(modf, tail(iq));
        xa_dwarf_finish_elf(
            modf,
            sstf,
            rtdata,
            udata,
            (if al_truthy(&(jit_note_p)) { concat("M4B_X64_", "JIT_V01") } else { None })
        )
    }
}

/// Single-pass `-O2` inlining driver: lowers once, applies AIR-H private inlining + 1% AIR-H size guard, and compiles once
/// (a pending deferred type check `chk` rides the parallel codegen wave, else runs before sequential codegen).
pub fn xa_air_m4b_o2_inline_single_pass(cmod: Val, plan: Val, chk: Val) -> Val {
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0);
    let sr = xa_air_l_scan_cmod(cmod, top_fn, None);
    let sigs = (if al_truthy(&(xa_air_err_p(sr))) { panic!("{}", tail(sr)) } else { nth(0, tail(sr)) });
    let defs = nth(1, tail(sr));
    let pure_clo = xa_air_l_cmod_pure_clo_p(cmod, true);
    let hd = xa_air_m4b_lower_defs_par(defs, sigs, top_fn, pure_clo);
    let fns = head(hd);
    let data = tail(hd);
    let kinds = xa_air_opt_h_inline_build_data_kinds(data, HashMap::new());
    let cands = xa_air_m4b_inline_air_candidates(fns, plan, sigs, kinds, HashMap::new());
    let picked = if (cands.len() == 0) {
        cons(cmod, xa_air_opt_h_inline_m4b_fns(fns, kinds))
    } else {
        {
            let orig_insts = xa_air_m4b_count_fns_insts(fns, 0);
            let rw = xa_air_m4b_inline_air_fns(fns, cands, None);
            let live = xa_air_m4b_inline_live_fns(rw, cands, HashMap::new());
            let shaken = xa_air_m4b_inline_shake_fns(rw, cands, live, HashMap::new(), None);
            let hfuncs_inl = xa_air_opt_h_inline_m4b_fns(head(shaken), kinds);
            let inl_insts = xa_air_m4b_count_fns_insts(hfuncs_inl, 0);
            let delta = al_wrap((inl_insts - orig_insts));
            let rt_est = (if al_truthy(&(xa_air_m4b_hfuncs_jit_p(fns))) { 18000 } else { 6000 });
            if ((delta <= 0) || ((delta * 100) <= al_wrap((orig_insts + rt_est)))) {
                let ord = xa_air_m4b_inline_keep_ord(xa_cmod_xcmfunord(cmod), tail(shaken), None);
                cons(xa_cmod_upd(cmod, _funord, ord), hfuncs_inl)
            } else {
                cons(cmod, xa_air_opt_h_inline_m4b_fns(fns, kinds))
            }
        }
    };
    let final_cmod = head(picked);
    let final_fns = tail(picked);
    if (xa_list_len(final_fns) >= 16) {
        xa_air_m4b_finish_hmod_par(final_cmod, top_fn, None, final_fns, data, chk)
    } else {
        let _c = xa_air_run_deferred_chk(chk);
        xa_air_m4b_finish_hmod(final_cmod, top_fn, None, None, true, xa_air_mk_mod("module", data, final_fns, vec!["target-independent"]))
    }
}

/// Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
/// it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
/// Uses single-pass AIR-H inlining + parallel fused codegen at `-O2` when private inline candidates exist.
// !caps: (!jit !try)
pub fn xa_compile_air_m4b_cmod_elf(cmod: Val, prof: Val) -> Val {
    xa_compile_air_m4b_cmod_elf_chk(cmod, prof, None)
}

/// `xa-compile-air-m4b-cmod-elf` with a pending deferred frontend type check `chk` (or `nil`), which runs as a task of
/// the parallel codegen wave, or before codegen on the sequential paths.
// !caps: (!jit !try)
pub fn xa_compile_air_m4b_cmod_elf_chk(cmod: Val, prof: Val, chk: Val) -> Val {
    let verify_p = al_or(xa_cmod_sandbox_p(cmod), || (!xa_cmod_caps(cmod).is_none()));
    let enabled = if al_truthy(&(xa_cmod_o2_p(cmod))) {
        ((!al_truthy(&(verify_p))) && (!(al_truthy(&(xa_air_m4b_no_inline_p(cmod, prof))))))
    } else {
        None
    };
    let plan = (if al_truthy(&(enabled)) { xa_air_m4b_inline_plan(cmod) } else { HashMap::new() });
    if (plan.len() > 0) {
        xa_air_m4b_o2_inline_single_pass(cmod, plan, chk)
    } else {
        xa_compile_air_m4b_cmod_elf_plan(cmod, prof, chk)
    }
}

/// Emit the M4b pipeline using LPT-balanced parallel fused chunks and single-wave RT overlap when JIT is detected; a
/// pending deferred type check `chk` rides the codegen wave, else runs before sequential codegen.
// !caps: (!jit !try)
pub fn xa_compile_air_m4b_cmod_elf_plan(cmod0: Val, prof: Val, chk: Val) -> Val {
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))));
    let sb = xa_cmod_sandbox_p(cmod0);
    let verify_p = (if al_truthy(&(sb)) { sb } else { (!xa_cmod_caps(cmod0).is_none()) });
    let no_inl = xa_air_m4b_no_inline_p(cmod0, prof);
    let inline_p = if al_truthy(&(xa_cmod_o2_p(cmod0))) {
        (no_inl.is_none() && verify_p.is_none())
    } else {
        None
    };
    let par_fused_p = (sb.is_none() && (verify_p.is_none() && (n_f0 >= 64)));
    if al_truthy(&(par_fused_p)) {
        let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
        let sr = xa_air_l_scan_cmod(cmod0, top_fn, None);
        if al_truthy(&(xa_air_err_p(sr))) {
            panic!("{}", tail(sr));
        } else {
            let fn_sigs = nth(0, tail(sr));
            let d_sp = xa_air_split_top_defs(nth(1, tail(sr)), top_fn, None, None);
            let defs = head(d_sp);
            let top_defs = tail(d_sp);
            let pre_jit_p = xa_air_m4b_pre_jit_p(cmod0);
            let cmodp = xa_par_preintern_loop(xa_cmod_xcmtops(cmod0), xa_par_preintern_defuns(xa_cmod_xcmfunord(cmod0), cmod0));
            let cmodw = xa_air_m4b_worker_cmod(cmodp, prof);
            let id0 = xa_cmod_xcmid(cmodp);
            let wopts = vec![pre_jit_p, prof, inline_p, xa_air_l_cmod_pure_clo_p(cmod0, true)];
            let nchunks = xa_air_choose_nchunks(xa_list_len(defs), pre_jit_p);
            let u_chunks = xa_air_lpt_partition(xa_air_weight_defs_loop(defs, None), nchunks);
            let k_user = xa_list_len(u_chunks);
            if al_truthy(&(pre_jit_p)) {
                let u_tasks = xa_air_m4b_mk_def_tasks(u_chunks, 0, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts, sym("def"), None);
                let top_task = if top_defs.is_none() {
                    None
                } else {
                    cons(
                        sym("def"),
                        vec![
                            k_user,
                            (id0 + ((k_user + 1) * 10000000)),
                            ((k_user + 1) * 1000000),
                            top_defs,
                            cmodw,
                            fn_sigs,
                            fn_lbl_map0,
                            top_fn,
                            wopts
                        ]
                    )
                };
                xa_air_m4b_finish_unified_jit(cmodp, top_fn, u_tasks, top_task, k_user, id0, chk)
            } else {
                let u_tasks = xa_air_m4b_mk_def_tasks(u_chunks, 0, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts, None, None);
                let has_top = (!top_defs.is_none());
                let all_tasks = xa_air_list_to_vec(
                    if al_truthy(&(has_top)) {
                        xa_append_fast(
                            u_tasks,
                            vec![
                                vec![
                                    k_user,
                                    (id0 + ((k_user + 1) * 10000000)),
                                    ((k_user + 1) * 1000000),
                                    top_defs,
                                    cmodw,
                                    fn_sigs,
                                    fn_lbl_map0,
                                    top_fn,
                                    wopts
                                ]
                            ]
                        )
                    } else {
                        u_tasks
                    }
                );
                let wave = xa_air_m4b_pmap_fused(all_tasks, sym("def"), chk, vec![cmodp, None, xa_air_m4b_main_export_p(cmodp), xa_cmod_o2_p(cmodp)]);
                let raw_vec = head(wave);
                let prep = tail(wave);
                let top_raw = (if al_truthy(&(has_top)) { al_at(raw_vec, k_user) } else { None });
                let unp0 = xa_air_m4b_unpack_fused_loop(raw_vec, 0, k_user, None, pre_jit_p, HashMap::new(), None, HashMap::new(), None, None);
                let unp = if top_raw.is_none() {
                    unp0
                } else {
                    {
                        let t_unp = xa_air_m4b_unpack_fused_loop(vec![top_raw], 0, 1, None, nth(1, unp0), HashMap::new(), None, HashMap::new(), None, nth(4, unp0));
                        let tj = nth(1, t_unp);
                        let tb = (if al_truthy(&(tj)) { None } else { xa_air_m4b_merge_bclos(nth(2, t_unp), nth(2, unp0)) });
                        let tr = (if al_truthy(&(tj)) { None } else { xa_append_fast(nth(3, t_unp), nth(3, unp0)) });
                        vec![nth(0, unp0), tj, tb, tr, nth(4, t_unp)]
                    }
                };
                let user_res_vec = nth(0, unp);
                let top_cres = (if top_raw.is_none() { None } else { nth(0, top_raw) });
                let jit_chunks = nth(1, unp);
                let chunk_bclos = nth(2, unp);
                let u_refs = nth(3, unp);
                let has_quos_p = nth(4, unp);
                let cmod_bclos = (if al_truthy(&(jit_chunks)) { None } else { al_at(prep, 2) });
                let bclo_refs0 = (if al_truthy(&(jit_chunks)) { None } else { xa_air_m4b_merge_bclos(chunk_bclos, cmod_bclos) });
                let uses_jit_p = if al_truthy(&(jit_chunks)) {
                    jit_chunks
                } else {
                    xa_air_m4b_any_full_runtime_ref_p(bclo_refs0)
                };
                let jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmodp);
                let cmod_rt0 = xa_cmod_upd(cmodp, _id, (id0 + ((k_user + 3) * 10000000)));
                let s2 = xa_air_m4b_stage2_rt_prep(u_refs, cmod_rt0, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p, prep, (!al_truthy(&(xa_cmod_o2_p(cmod_rt0)))));
                let cmod0d = nth(0, s2);
                let sst2 = nth(1, s2);
                let bclo_refs = nth(2, s2);
                let jit_syms = nth(3, s2);
                let pos0 = head(sst2);
                let pad0 = xa_align16_pad(pos0);
                let pos0a = al_wrap((pos0 + pad0));
                let acc0a = xa_push_nops(pad0, nth(2, sst2));
                let fpr = xa_par_merge_chunks_opts(user_res_vec, 0, cmod0d, 4194304, pos0a, nth(1, sst2), acc0a, xa_cmod_xcmcold(cmod0d), xa_cmod_xcmsyms(cmod0d), xa_cmod_xcmsymord(cmod0d), xa_cmod_xcmstrs(cmod0d), xa_cmod_xcmstrord(cmod0d), xa_cmod_xcmbigs(cmod0d), xa_cmod_xcmbigord(cmod0d), xa_cmod_xcmquos(cmod0d), xa_cmod_xcmdata(cmod0d), true);
                let cmod1a = xa_cmod_upd(head(fpr), _code, None);
                let cmod1 = (if top_cres.is_none() { cmod1a } else { xa_air_merge_chunk_cmod(top_cres, cmod1a) });
                let sst3 = tail(fpr);
                let iq = xa_air_m4b_compile_init_program_qs(cmod1, top_fn, sst3);
                let ipr = head(iq);
                let modf = head(ipr);
                let sstf0 = tail(ipr);
                let sstf = (if top_cres.is_none() { sstf0 } else { xa_air_append_chunk_code(top_cres, 4194304, sstf0) });
                let bclo_refs_f = if al_truthy(&(uses_jit_p)) {
                    bclo_refs
                } else {
                    xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf))
                };
                let rtdata = xa_air_m4b_rt_data_opts(bclo_refs_f, jit_syms);
                let udata = xa_air_m4b_user_data_qs(modf, tail(iq));
                xa_dwarf_finish_elf(
                    modf,
                    sstf,
                    rtdata,
                    udata,
                    (if al_truthy(&(jit_note_p)) { concat("M4B_X64_", "JIT_V01") } else { None })
                )
            }
        }
    } else {
        let _c = xa_air_run_deferred_chk(chk);
        let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["module", true, None]);
        let hmod = (if al_truthy(&(xa_air_err_p(lr))) { panic!("{}", tail(lr)) } else { tail(lr) });
        xa_air_m4b_finish_hmod(cmod0, top_fn, prof, inline_p, no_inl, hmod)
    }
}

/// Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data.
pub fn xa_air_m4b_finish_hmod(cmod0: Val, top_fn: Val, prof: Val, inline_p: Val, no_inl: Val, hmod: Val) -> Val {
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let hfuncs0 = xa_air_mod_funcs(hmod);
    let mod_data = xa_air_mod_data(hmod);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0);
    let cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0);
    let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
    let hfuncs1 = if al_truthy(&(inline_p)) {
        xa_air_opt_h_inline_m4b_fns(hfuncs0, xa_air_opt_h_inline_build_data_kinds(mod_data, HashMap::new()))
    } else {
        hfuncs0
    };
    let hmod1 = if al_truthy(&(inline_p)) {
        xa_air_mk_mod(xa_air_mod_name(hmod), mod_data, hfuncs1, xa_air_mod_attrs(hmod))
    } else {
        hmod
    };
    let lmod0 = xa_air_opt_compile_hmod_opts(None, hmod1, (if al_truthy(&(inline_p)) { inline_p } else { no_inl }));
    let lmod = if prof.is_none() {
        lmod0
    } else {
        xa_air_mk_mod(
            xa_air_mod_name(lmod0),
            xa_air_mod_data(lmod0),
            xa_air_attach_prof_fids_loop(xa_air_mod_funcs(lmod0), xa_cmod_xcmfuns(cmod0b), top_fn, None),
            xa_air_mod_attrs(lmod0)
        )
    };
    let bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b);
    let uses_jit_p = xa_air_m4b_mod_uses_jit_p(lmod, bclo_refs0);
    let jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmod0b);
    let s2 = xa_air_m4b_stage2_rt_opts(lmod, cmod0b, uses_jit_p, bclo_refs0, jit_note_p);
    let cmod0d = nth(0, s2);
    let sst2 = nth(1, s2);
    let bclo_refs = nth(2, s2);
    let jit_syms = nth(3, s2);
    let ipr = xa_air_m4b_stage3_compile(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod0d, top_fn, sst2);
    let modf = head(ipr);
    let sstf = tail(ipr);
    let bclo_refs_f = if al_truthy(&(uses_jit_p)) {
        bclo_refs
    } else {
        xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf))
    };
    let rtdata = xa_air_m4b_rt_data_opts(bclo_refs_f, jit_syms);
    let udata = xa_build_user_data_pooled(modf);
    xa_dwarf_finish_elf(
        modf,
        sstf,
        rtdata,
        udata,
        (if al_truthy(&(jit_note_p)) { concat("M4B_X64_", "JIT_V01") } else { None })
    )
}

/// Default-option M4b build (no profiling, contracts, or tracing).
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_full(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val) -> Val {
    xa_compile_air_m4b_elf_full_prof(forms, caps_str, shk, None, pure, o2, None, None)
}

/// Compile forms into a packed shaken M4b AIR-runtime ELF64 binary.
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_packed(forms: Val) -> Val {
    xa_compile_air_m4b_elf_full(forms, "all", true, true, None)
}

/// Compile forms at `-O2` into a packed shaken M4b AIR-runtime ELF64 binary (the `alien -O2` build).
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_o2(forms: Val) -> Val {
    xa_compile_air_m4b_elf_full(forms, "all", true, true, true)
}

/// Compile forms into a packed shaken M4b AIR-runtime ELF64 binary with runtime `requires`/`ensures` checks enabled.
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_contracts(forms: Val) -> Val {
    xa_compile_air_m4b_elf_full_prof(forms, "all", true, None, true, None, true, None)
}

/// `-O2` twin of `xa-compile-air-m4b-elf-contracts` (runtime contract checks on the `-O2` build).
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_contracts_o2(forms: Val) -> Val {
    xa_compile_air_m4b_elf_full_prof(forms, "all", true, None, true, true, true, None)
}

/// Compile the trusted `tools/xa_eval_ext.aln` evaluator into a packed M4b ELF64 binary with the host actor stash ops
/// (`__xa_recv_stash_take` / `__xa_recv_stash_put`) admitted; every other source keeps rejecting them.
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_eval(forms: Val) -> Val {
    let tc_mode = (if al_truthy(&(xa_cli_no_typecheck_p())) { true } else { (if al_truthy(&(xa_cli_strict_types_p())) { sym("strict") } else { None }) });
    xa_compile_air_m4b_cmod_elf(xa_air_prep_cmod_core(forms, "all", true, None, true, None, None, None, true, tc_mode, None, true, None), None)
}

/// Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary.
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf(forms: Val) -> Val {
    let packed = xa_compile_air_m4b_elf_packed(forms);
    xa_chunks_to_hex_loop(tail(packed), None)
}

/// Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
/// no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
pub fn xa_daemon_prefix() -> Val {
    None
}

/// Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
/// prefix is unused).
// !caps: (!jit !io !try)
pub fn xa_daemon_compile(forms: Val, _pfx: Val) -> Val {
    xa_compile_air_m4b_elf_packed(forms)
}

/// Parse a dotted major.minor[.patch] Apple version string into packed Mach-O LC_BUILD_VERSION u32 (0 if nil/empty).
pub fn xa_obj_parse_ver_parts(s: Val, i: Val, n: Val, cur: Val, parts: Val) -> Val {
    if (i >= n) {
        reverse(cons(cur, parts))
    } else {
        let c = al_at(s, i);
        if (c == 46) {
            xa_obj_parse_ver_parts(s, al_wrap((i + 1)), n, 0, cons(cur, parts))
        } else {
            xa_obj_parse_ver_parts(s, al_wrap((i + 1)), n, al_wrap((al_wrap((cur * 10)) + al_wrap((c - 48)))), parts)
        }
    }
}

/// Convert an optional version string ("14.0" / "17.2.1") or integer into Mach-O packed u32 version.
pub fn xa_obj_parse_ver(v: Val) -> Val {
    if v.is_none() {
        0
    } else if numberp(v) {
        v
    } else if ((!stringp(v)) || (v.len() == 0)) {
        0
    } else {
        let ps = xa_obj_parse_ver_parts(v, 0, v.len(), 0, None);
        let maj = (if pairp(ps) { head(ps) } else { 0 });
        let min_2 = (if (pairp(ps) && pairp(tail(ps))) { head(tail(ps)) } else { 0 });
        let pat = (if (pairp(ps) && pairp(tail(ps)) && pairp(tail(tail(ps)))) { head(tail(tail(ps))) } else { 0 });
        xa_macho_pack_ver(maj, min_2, pat)
    }
}

/// Extract lowercased alien-fn names from export-c declarations so tree-shaking retains all C-exported roots.
pub fn xa_obj_export_fn_names(exps: Val, acc: Val) -> Val {
    if exps.is_none() {
        reverse(acc)
    } else {
        let afn = string_downcase(xa_ffi_exp_alien_fn(head(exps)).to_string());
        xa_obj_export_fn_names(tail(exps), cons(afn, acc))
    }
}

/// Extract C symbol names from export-c declarations for object-file global symbol table export.
pub fn xa_obj_export_c_syms(exps: Val, acc: Val) -> Val {
    if exps.is_none() {
        reverse(acc)
    } else {
        xa_obj_export_c_syms(tail(exps), cons(xa_ffi_exp_c_sym(head(exps)), acc))
    }
}

/// Extract lowercased Alien function names from static ffi-callback descriptors for tree-shaker rooting.
pub fn xa_obj_cb_fn_names(cbs: Val, acc: Val) -> Val {
    if cbs.is_none() {
        reverse(acc)
    } else {
        let afn = string_downcase((nth(1, head(cbs))).to_string());
        xa_obj_cb_fn_names(tail(cbs), cons(afn, acc))
    }
}

/// Prepare a cmod for multi-target --out-obj compilation with mt-opts attached and export-c, callback, and
/// standalone C-main entry (`xa-cli-main`/`main` outside --lib) roots preserved; `&rest` calls are normalized before the
/// `-O2` arity precheck and the `apply` proper-list guard prelude is kept, exactly as in `xa-air-prep-cmod-head`.
// !caps: (!jit !try)
pub fn xa_air_prep_cmod_mt(forms: Val, caps_str: Val, shk: Val, o2: Val, contracts: Val, tc_mode: Val, mt_opts: Val) -> Val {
    xa_air_prep_cmod_mt_stash(forms, caps_str, shk, o2, contracts, tc_mode, mt_opts, None)
}

/// `xa-air-prep-cmod-mt` with `allow-stash` admitting the host actor stash ops (`__xa_recv_stash_take` /
/// `__xa_recv_stash_put`) like `xa-compile-air-m4b-elf-eval`, for the trusted `tools/xa_eval_ext.aln` evaluator object.
// !caps: (!jit !try)
pub fn xa_air_prep_cmod_mt_stash(forms: Val, caps_str: Val, shk: Val, o2: Val, contracts: Val, tc_mode: Val, mt_opts: Val, allow_stash: Val) -> Val {
    let cspec = xa_parse_caps_spec(caps_str);
    let cflags0 = if (al_truthy(&(contracts)) || (!cspec.is_none())) {
        vec![contracts, cspec, None, None]
    } else {
        None
    };
    let strict_tc = al_eq(tc_mode, sym("strict"));
    let no_tc = ((!al_truthy(&(strict_tc))) && (!tc_mode.is_none()));
    let cflags1 = xa_cflags_with_tc(cflags0, no_tc, strict_tc);
    let cflags = xa_cflags_with_mt(cflags1, mt_opts);
    let upm = xa_expand_user_macros_pm(forms, allow_stash, None);
    let uforms = head(upm);
    let has_user_std = (!(xa_prep_user_std_defs(uforms, None)).is_none());
    let hmask = xa_air_needed_hook_mask(uforms, true, has_user_std);
    let needs_plp = xa_air_rest_apply_plp_p(uforms);
    let need_embed = if al_truthy(&(has_user_std)) {
        has_user_std
    } else {
        (if al_truthy(&(needs_plp)) { needs_plp } else { (!((hmask & 96) == 0)) })
    };
    let pforms = xa_mod_localize_gen_privs(xa_prep_forms_opts(uforms, need_embed, allow_stash), tail(upm));
    let std_roots0a = xa_air_std_roots(true, (if al_truthy(&(shk)) { 0 } else { hmask }), None);
    let std_roots0 = (if al_truthy(&(needs_plp)) { cons("xa-std-proper-list-p", std_roots0a) } else { std_roots0a });
    let mod0a = xa_cmod_new();
    let xcmo2 = vec![o2, None, None, cflags];
    let mod0 = xa_cmod_upd(mod0a, _prof, None, _pure, true, _o2, xcmo2);
    let mod1 = xa_rstl_lower_cmod(xa_scan_top_loop_pre(pforms, mod0));
    let ffi = xa_cmod_ffi(mod1);
    let exps = (if pairp(ffi) { tail(ffi) } else { None });
    let cbs = xa_ffi_collect_callbacks(mod1);
    let exp_roots = xa_obj_export_fn_names(exps, None);
    let cb_roots = xa_obj_cb_fn_names(cbs, None);
    let ent_roots = if (pairp(mt_opts) && (nth(2, mt_opts)).is_none()) {
        vec!["xa-cli-main", "main"]
    } else {
        None
    };
    let std_roots = xa_append_fast(ent_roots, xa_append_fast(cb_roots, xa_append_fast(exp_roots, std_roots0)));
    let mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, shk.is_none()));
    let mod1s = xa_air_shake_mod(mod1u, shk, std_roots, has_user_std);
    let _dead = xa_air_check_dropped_user_fns(mod1u, mod1s);
    let mod1c = xa_check_caps_mod(
        if (shk.is_none() || xa_cmod_caps(mod1s).is_none()) {
            mod1s
        } else {
            xa_check_fn_caps_mod(mod1s, true)
        }
    );
    let mres0 = if al_truthy(&(o2)) {
        xa_o2_mres_build(xa_cmod_xcmfunord(mod1c), xa_cmod_xcmfuns(mod1c), None)
    } else {
        None
    };
    let prety = (if al_truthy(&(o2)) { xa_o2_precheck_types_with(mod1c, mres0) } else { None });
    let mod1pre = (if al_truthy(&(o2)) { xa_o2_precheck_mod_with(mod1c, mres0) } else { mod1c });
    let mod1t = if al_truthy(&(o2)) {
        nth(0, xa_o2_transform_mod_mres_opts(mod1pre, mres0, (!prety.is_none())))
    } else {
        mod1pre
    };
    xa_trace_cache_retcounts(xa_infer_types_mod_opts(mod1t, prety.is_none(), true))
}

/// Build the extra runtime root list required by --out-obj (--lib lifecycle, FFI marshalers, PAL, and main init).
/// BigInt literals and quoted constants (xa_init_program decodes them with rt_cstr_to_num) add that root in
/// xa-obj-rt-roots-for; `rt_w2p_alloc_vec_nil` and `rt_rem_slot` build a quoted vector too wide for init-frame staging.
pub fn xa_obj_rt_extra_roots(lib_p: Val, has_ffi_p: Val, bclo_flbls: Val) -> Val {
    let base = vec![
        "rt_gc_run",
        "rt_alloc_slow",
        "rt_cons_slow",
        "rt_err_arity",
        "rt_err_notfn",
        "rt_sb_stack_err",
        "rt_err_catch_depth",
        "rt_bad_ret",
        "rt_arena_unwind_to_depth",
        "rt_freeze_const_globals",
        "rt_intern_buf",
        "rt_b_vec",
        "rt_b_f64",
        "rt_rem_slot",
        "rt_w2p_alloc_vec_nil",
        "rt_pal_init_fsgsbase",
        "rt_pal_mmap_anon_raw",
        "rt_pal_munmap_raw",
        "rt_pal_stack_limit_raw",
        "rt_pal_futex_table_init",
        "rt_pal_futex_table_destroy",
        "rt_pal_exit"
    ];
    let ffi_roots = if al_truthy(&(has_ffi_p)) {
        vec![
            "rt_ffi_i64_to_val",
            "rt_ffi_u64_to_val",
            "rt_ffi_val_to_i64",
            "rt_ffi_val_to_u64",
            "rt_ffi_val_to_i32",
            "rt_ffi_val_to_u32",
            "rt_ffi_box_f64",
            "rt_ffi_val_to_f64",
            "rt_ffi_val_to_f32",
            "rt_ffi_val_to_bool",
            "rt_ffi_bool_to_val",
            "rt_ffi_cstr_to_val",
            "rt_ffi_val_to_cstr_buf",
            "rt_ffi_cleanup_unwind",
            "rt_ffi_cleanup_pop_one",
            "rt_ffi_set_last_err",
            "rt_ffi_clear_last_err",
            "rt_ffi_set_last_err_val"
        ]
    } else {
        None
    };
    let mode_roots = if al_truthy(&(lib_p)) {
        vec![
            "rt_lib_init",
            "rt_lib_attach_tc",
            "rt_lib_thread_detach",
            "rt_lib_shutdown",
            "rt_lib_last_error",
            "rt_lib_init_globals_on_tc",
            "rt_lib_tc_destroy",
            "rt_ffi_cleanup_unwind",
            "rt_ffi_set_last_err_val"
        ]
    } else {
        vec!["rt_init_main_tc"]
    };
    xa_append_fast(bclo_flbls, xa_append_fast(mode_roots, xa_append_fast(ffi_roots, base)))
}

/// Extend the --out-obj runtime roots with the xa_init_program roots of xa-obj-init-rt-roots (rt_cstr_to_num whenever
/// cmod interned BigInt literals or quoted constants).
pub fn xa_obj_rt_roots_for(cmod: Val, lib_p: Val, has_ffi_p: Val, bclo_flbls: Val) -> Val {
    xa_append_fast(xa_obj_init_rt_roots(cmod), xa_obj_rt_extra_roots(lib_p, has_ffi_p, bclo_flbls))
}

/// Build the set of legitimate external symbols of a relocatable object: every libc/libSystem symbol the runtime
/// imports (PAL call-ext targets) plus the user's extern-c C symbols.
pub fn xa_obj_allowed_exts(exts: Val) -> Val {
    let m0 = xa_obj_str_set_loop(xa_air_rt_pal_import_names(), HashMap::new());
    xa_obj_str_set_loop(xa_obj_extern_c_syms(exts, None), m0)
}

/// Target-aware xa-obj-allowed-exts: Windows objects also import the Win32 PAL symbols (kernel32 and friends) and the
/// GetLastError/SetLastError pair the Win64 entry wrappers call to preserve the caller's last-error value.
pub fn xa_obj_allowed_exts_td(exts: Val, td: Val) -> Val {
    let m = xa_obj_allowed_exts(exts);
    if ((!td.is_none()) && al_truthy(&(xa_air_rt_target_windows_p(td)))) {
        xa_obj_str_set_loop(cons("GetLastError", cons("SetLastError", xa_air_rt_pal_win_import_names())), m)
    } else {
        m
    }
}

/// Insert every string of xs into map m as a key mapped to t.
pub fn xa_obj_str_set_loop(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        xa_obj_str_set_loop(tail(xs), map_put(m, head(xs), true))
    }
}

/// Collect the C symbols of extern-c declarations.
pub fn xa_obj_extern_c_syms(exts: Val, acc: Val) -> Val {
    if exts.is_none() {
        reverse(acc)
    } else {
        xa_obj_extern_c_syms(tail(exts), cons(xa_ffi_ext_c_sym(head(exts)), acc))
    }
}

/// Fail closed at compile time when an undefined reference is not a runtime import or user extern-c symbol: a
/// missing internal rt_*/xa_* routine or label must never become an undefined import resolved by the host link.
pub fn xa_obj_check_exts(ext_syms: Val, allowed: Val) -> Val {
    if ext_syms.is_none() {
        true
    } else if allowed.contains_key(head(ext_syms)) {
        xa_obj_check_exts(tail(ext_syms), allowed)
    } else {
        panic!("{}", concat("xa-compile-air-obj: unresolved internal symbol ", concat(head(ext_syms).to_string(), " (not a runtime libc import or extern-c symbol)")));
    }
}

/// Reject extern-c C symbols that name a label defined inside the object: the call would bind to the internal
/// routine with the C ABI instead of the foreign function.
pub fn xa_obj_check_extern_collisions(exts: Val, def_m: Val) -> Val {
    if exts.is_none() {
        true
    } else if def_m.contains_key(xa_ffi_ext_c_sym(head(exts))) {
        panic!("{}", concat("FFI error: extern-c symbol ", concat(xa_ffi_ext_c_sym(head(exts)), " collides with an internal symbol of the compiled object")));
    } else {
        xa_obj_check_extern_collisions(tail(exts), def_m)
    }
}

/// Fail closed when an exported global name (export-c or lifecycle/main symbol, the keys of watch) is defined twice
/// in a normalized x86-64 IR stream: an export colliding with an internal label would otherwise silently resolve to
/// whichever definition the assembler saw last. Returns the updated seen map.
pub fn xa_obj_x64_check_dup_labels(insts: Val, watch: Val, seen: Val) -> Val {
    if insts.is_none() {
        seen
    } else {
        let ins = head(insts);
        if (pairp(ins) && (head(ins) == 0) && watch.contains_key(nth(1, ins))) {
            let lbl = nth(1, ins);
            if seen.contains_key(lbl) {
                panic!("{}", concat("FFI error: exported symbol ", concat(lbl.to_string(), " collides with an internal symbol")));
            } else {
                xa_obj_x64_check_dup_labels(tail(insts), watch, map_put(seen, lbl, true))
            }
        } else {
            xa_obj_x64_check_dup_labels(tail(insts), watch, seen)
        }
    }
}

/// AArch64 twin of xa-obj-x64-check-dup-labels over `(lbl NAME)` code/data forms.
pub fn xa_obj_a64_check_dup_labels(forms: Val, watch: Val, seen: Val) -> Val {
    if forms.is_none() {
        seen
    } else {
        let f = head(forms);
        if (pairp(f) && al_eq(head(f), sym("lbl")) && watch.contains_key(nth(1, f))) {
            let lbl = nth(1, f);
            if seen.contains_key(lbl) {
                panic!("{}", concat("FFI error: exported symbol ", concat(lbl.to_string(), " collides with an internal symbol")));
            } else {
                xa_obj_a64_check_dup_labels(tail(forms), watch, map_put(seen, lbl, true))
            }
        } else {
            xa_obj_a64_check_dup_labels(tail(forms), watch, seen)
        }
    }
}

/// Insert the car of every (label . offset) pair (relocated .bss buffers) into map m as a key mapped to t.
pub fn xa_obj_pair_key_set(pairs: Val, m: Val) -> Val {
    if pairs.is_none() {
        m
    } else {
        xa_obj_pair_key_set(tail(pairs), map_put(m, head(head(pairs)), true))
    }
}

/// Index every `(lbl NAME)` of an AArch64 code/data form list into map m.
pub fn xa_obj_a64_label_set(forms: Val, m: Val) -> Val {
    if forms.is_none() {
        m
    } else {
        let f = head(forms);
        xa_obj_a64_label_set(tail(forms), (if (pairp(f) && al_eq(head(f), sym("lbl"))) { map_put(m, nth(1, f), true) } else { m }))
    }
}

/// Runtime roots the generated `xa_init_program` needs beyond the user module: `rt_cstr_to_num` parses BigInt literals
/// (standalone or inside quoted constants), matching the `--out-elf` root rule.
pub fn xa_obj_init_rt_roots(cmod: Val) -> Val {
    if (xa_cmod_xcmbigord(cmod).is_none() && xa_cmod_xcmquos(cmod).is_none()) {
        None
    } else {
        vec!["rt_cstr_to_num"]
    }
}

/// Resolve an export-c alien-fn symbol to its mangled AIR function label from fn-lbl-map.
pub fn xa_obj_resolve_fn_lbl(fname: Val, fn_lbl_map: Val) -> Val {
    let k = string_downcase(fname.to_string());
    let hit = xa_sb_get(k, fn_lbl_map);
    if hit.is_none() {
        panic!("{}", concat("xa-compile-air-obj: export-c function label not found: ", k));
    } else {
        head(tail(hit))
    }
}

/// Pick standalone C main entry label ("xa-cli-main" or "main") from fn-lbl-map, or nil if none defined.
pub fn xa_obj_pick_entry_lbl(fn_lbl_map: Val) -> Val {
    let h1 = xa_sb_get("xa-cli-main", fn_lbl_map);
    if (!h1.is_none()) {
        head(tail(h1))
    } else {
        let h2 = xa_sb_get("main", fn_lbl_map);
        if (!h2.is_none()) {
            head(tail(h2))
        } else {
            None
        }
    }
}

/// Compile a list of AIR-L functions to x86-64 peepholed IR lists for target descriptor td, threading cmod.
// local
fn xa_obj_x64_compile_fns_td_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, ra_tgt: Val, td: Val, nogc: Val, acc: Val) -> Val {
    if funcs.is_none() {
        cons(cmod, reverse(acc))
    } else {
        let res = xa_be_x64_compile_fn_td_nogc(head(funcs), fn_lbl_map, data_map, cmod, None, None, ra_tgt, td, nogc);
        if al_truthy(&(xa_air_err_p(res))) {
            panic!("{}", tail(res));
        } else {
            let pl = tail(res);
            xa_obj_x64_compile_fns_td_loop(tail(funcs), fn_lbl_map, data_map, xa_cmod_upd(nth(1, pl), _code, None), ra_tgt, td, nogc, cons(xa_peephole_for_mod(nth(0, pl), nth(1, pl)), acc))
        }
    }
}

/// Compile a list of AIR-L functions to x86-64 IR for td, threading module-wide nogc facts.
pub fn xa_obj_x64_compile_fns_td(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, ra_tgt: Val, td: Val, acc: Val) -> Val {
    xa_obj_x64_compile_fns_td_loop(funcs, fn_lbl_map, data_map, cmod, ra_tgt, td, xa_be_x64_compute_nogc_fns(funcs), acc)
}

/// Compile a list of AIR-L functions to x86-64 peepholed IR lists, threading cmod.
pub fn xa_obj_x64_compile_fns(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, acc: Val) -> Val {
    xa_obj_x64_compile_fns_td(funcs, fn_lbl_map, data_map, cmod, xa_air_ra_target_x64(), None, acc)
}

/// Flatten a list of IR instruction lists into one forward IR list tail-recursively.
pub fn xa_obj_flatten_irs_rev(irs: Val, acc: Val) -> Val {
    if irs.is_none() {
        reverse(acc)
    } else {
        xa_obj_flatten_irs_rev(tail(irs), xa_rev_prepend(head(irs), acc))
    }
}

/// Emit x86-64 export-c trampolines for all exports using resolved AIR function labels from fn-lbl-map and target td.
pub fn xa_obj_x64_emit_tramps_td(exps: Val, lib_pfx: Val, td: Val, fn_lbl_map: Val, acc: Val) -> Val {
    if exps.is_none() {
        xa_obj_flatten_irs_rev(reverse(acc), None)
    } else {
        let d = head(exps);
        let flbl = xa_obj_resolve_fn_lbl(xa_ffi_exp_alien_fn(d), fn_lbl_map);
        let tir = xa_be_x64_emit_export_c_tramp_lbl_td(d, lib_pfx, flbl, td);
        xa_obj_x64_emit_tramps_td(tail(exps), lib_pfx, td, fn_lbl_map, cons(tir, acc))
    }
}

/// Emit x86-64 export-c trampolines for all exports using resolved AIR function labels from fn-lbl-map.
pub fn xa_obj_x64_emit_tramps(exps: Val, lib_pfx: Val, fn_lbl_map: Val, acc: Val) -> Val {
    xa_obj_x64_emit_tramps_td(exps, lib_pfx, None, fn_lbl_map, acc)
}

/// Emit a GC-scannable 2-root prologue for tc-r15 mode (pushing tagged nil in slot -32 to preserve -40-slot*8 offsets).
/// A frame needing more GC slots than the walkers scan fails the compile (`xa-frame-slots-check`).
pub fn xa_obj_x64_pro_r15(nslots: Val, acc: Val) -> Val {
    let _n = xa_frame_slots_check(nslots);
    let buf = xa_asm(acc, push(5));
    let buf_2 = xa_asm(buf, mov_rr(5, 4));
    let buf_3 = xa_asm(buf_2, push_i(nslots));
    let buf_4 = xa_asm(buf_3, push(3));
    let buf_5 = xa_asm(buf_4, push(14));
    let buf_6 = xa_asm(buf_5, push_i(7));
    xa_rt_pro_slots((nslots - 3), buf_6)
}

/// Emit a 2-root epilogue for tc-r15 mode restoring r14/rbx/rsp/rbp without touching r15.
pub fn xa_obj_x64_epi_r15(acc: Val) -> Val {
    xa_asm(acc, mov_rm(14, 5, -24), mov_rm(3, 5, -16), mov_rr(4, 5), pop(5), ret())
}

/// Emit x86-64 xa_init_program IR list for relocatable object builds with optional tc-r15 2-root mode.
pub fn xa_obj_x64_init_program_ir_opts(cmod: Val, top_fn: Val, tc_r15_p: Val) -> Val {
    let initregs = (if al_truthy(&(tc_r15_p)) { vec![3, 14] } else { vec![3, 14, 15] });
    let ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None);
    let qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None);
    let rquos = reverse(xa_cmod_xcmquos(qmod0));
    let rq = xa_init_quotes_loop(rquos, ctx0, qmod0);
    let ctx2 = head(rq);
    let qmod1 = tail(rq);
    let quocode = reverse(xa_cmod_xcmcode(qmod1));
    let smod2 = xa_cmod_upd(qmod1, _code, None);
    let objpfx = xa_cmod_xcmobjpfx(smod2);
    let nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2));
    let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
    let buf = xa_asm(None, label("xa_init_program"));
    let buf_2 = if al_truthy(&(tc_r15_p)) {
        xa_obj_x64_pro_r15(nslots, buf)
    } else {
        xa_rt_pro_with(nslots, 0, buf)
    };
    let buf_3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, buf_2);
    let buf_4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_3);
    let buf_5 = xa_rev_prepend(quocode, buf_4);
    let buf_6 = xa_asm(buf_5, call("rt_freeze_const_globals"));
    let topcode = if xa_cmod_xcmtops(smod2).is_none() {
        None
    } else {
        xa_asm(None, call(concat("xfn_", top_fn)))
    };
    let tpr = xa_emit_init_topcode(topcode, true, smod2, buf_6);
    let smod2b = tail(tpr);
    let buf_7 = (if al_truthy(&(tc_r15_p)) { xa_obj_x64_epi_r15(head(tpr)) } else { xa_rt_epi_onto(head(tpr)) });
    let opt = xa_peephole_for_mod(reverse(buf_7), smod2b);
    cons(xa_cmod_upd(smod2b, _code, None), opt)
}

/// Emit x86-64 xa_init_program IR list for relocatable object builds, returning (cmod . ir-list).
pub fn xa_obj_x64_init_program_ir(cmod: Val, top_fn: Val) -> Val {
    xa_obj_x64_init_program_ir_opts(cmod, top_fn, None)
}

/// Index all defined labels in normalized x86-64 IR into a map.
pub fn xa_obj_x64_collect_defs(insts: Val, m: Val) -> Val {
    if insts.is_none() {
        m
    } else {
        let ins = head(insts);
        if (pairp(ins) && (head(ins) == 0)) {
            xa_obj_x64_collect_defs(tail(insts), map_put(m, nth(1, ins), true))
        } else {
            xa_obj_x64_collect_defs(tail(insts), m)
        }
    }
}

/// Scan normalized x86-64 code IR for external undefined symbol references not in def-m.
pub fn xa_obj_x64_collect_exts(insts: Val, def_m: Val, seen: Val, acc: Val) -> Val {
    if insts.is_none() {
        reverse(acc)
    } else {
        let ins = head(insts);
        let op = (if pairp(ins) { head(ins) } else { -1 });
        let lbl = (if ((op == 7) || (op == 9)) { nth(1, ins) } else { (if ((op == 15) || (op == 16)) { nth(2, ins) } else { (if (op == 17) { nth(1, ins) } else { None }) }) });
        if (stringp(lbl) && def_m.get(lbl).is_none() && seen.get(lbl).is_none()) {
            xa_obj_x64_collect_exts(tail(insts), def_m, map_put(seen, lbl, true), cons(lbl, acc))
        } else {
            xa_obj_x64_collect_exts(tail(insts), def_m, seen, acc)
        }
    }
}

/// Compile a list of AIR-L functions to AArch64 IR lists for tgt-desc, threading cmod.
pub fn xa_obj_a64_compile_fns(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, ra_tgt: Val, acc: Val) -> Val {
    if funcs.is_none() {
        cons(cmod, reverse(acc))
    } else {
        let res = xa_be_a64_compile_fn_with_tgt(head(funcs), fn_lbl_map, data_map, cmod, None, None, ra_tgt);
        if al_truthy(&(xa_air_err_p(res))) {
            panic!("{}", tail(res));
        } else {
            let pl = tail(res);
            let ir = nth(0, pl);
            let ncmod = xa_be_a64_cmod_reset_code(nth(1, pl));
            xa_obj_a64_compile_fns(tail(funcs), fn_lbl_map, data_map, ncmod, ra_tgt, cons(ir, acc))
        }
    }
}

/// Emit AArch64 export-c trampolines, optionally replacing the entry with a verified leaf.
pub fn xa_obj_a64_emit_tramps_indexed(exps: Val, lib_pfx: Val, tgt_desc: Val, fn_lbl_map: Val, lib_p: Val, idx: Val, lse_p: Val, acc: Val) -> Val {
    if exps.is_none() {
        xa_obj_flatten_irs_rev(reverse(acc), None)
    } else {
        let d = head(exps);
        let flbl = xa_obj_resolve_fn_lbl(xa_ffi_exp_alien_fn(d), fn_lbl_map);
        let tir = xa_be_a64_emit_export_c_tramp_lbl_opts_lse(d, lib_pfx, tgt_desc, flbl, lib_p, lse_p);
        xa_obj_a64_emit_tramps_indexed(tail(exps), lib_pfx, tgt_desc, fn_lbl_map, lib_p, idx, lse_p, cons(xa_be_a64_leaf_tramp(d, flbl, idx, tir), acc))
    }
}

/// Preserve the general entry at call sites without matched AIR and MIR bodies.
pub fn xa_obj_a64_emit_tramps_opts(exps: Val, lib_pfx: Val, tgt_desc: Val, fn_lbl_map: Val, lib_p: Val, acc: Val) -> Val {
    xa_obj_a64_emit_tramps_indexed(exps, lib_pfx, tgt_desc, fn_lbl_map, lib_p, None, (
        (!tgt_desc.is_none()) &&
        ((xa_tgt_os(tgt_desc) == "darwin") || (xa_tgt_os(tgt_desc) == "ios-sim"))
    ), acc)
}

/// Emit AArch64 export-c trampolines for all exports using resolved AIR function labels from fn-lbl-map.
pub fn xa_obj_a64_emit_tramps(exps: Val, lib_pfx: Val, tgt_desc: Val, fn_lbl_map: Val, acc: Val) -> Val {
    xa_obj_a64_emit_tramps_opts(exps, lib_pfx, tgt_desc, fn_lbl_map, true, acc)
}

/// Report whether an AIR function list defines the routine named nm (used to detect the Apple pthread trampoline
/// placeholder that the runtime shaker kept because rt_pal_thread_spawn_tc is reachable).
pub fn xa_obj_a64_has_fn_p(fns: Val, nm: Val) -> Val {
    if fns.is_none() {
        None
    } else if (xa_air_fn_name(head(fns)) == nm) {
        true
    } else {
        xa_obj_a64_has_fn_p(tail(fns), nm)
    }
}

/// Apple and Android objects (pthread-p): replace the fail-closed AIR rt_pal_pthread_trampoline placeholder with the
/// machine-level trampoline (x28/x27/x26 setup, terminated frame chain, [tc+192] release store, zero TPIDR_EL0 writes).
/// Returns (rt-fns . extra-tramp-ir); objects that never start a thread keep their runtime list and get no extra IR.
pub fn xa_obj_a64_apple_pthread_swap(pthread_p: Val, fns: Val) -> Val {
    if (al_truthy(&(pthread_p)) && al_truthy(&(xa_obj_a64_has_fn_p(fns, "rt_pal_pthread_trampoline")))) {
        cons(xa_air_rt_pal_drop_fallback_tramp(fns, None), xa_air_rt_pal_a64_pthread_tramp_ir())
    } else {
        cons(fns, None)
    }
}

/// x86-64 Android (tc-r15) objects: replace the fail-closed AIR rt_pal_pthread_trampoline placeholder with the
/// machine-level tc-r15 trampoline (r15/r12/r13 setup, terminated frame, [tc+192] store, zero %gs/arch_prctl).
/// Returns (rt-fns . extra-tramp-ir); other x86-64 objects keep their runtime list unchanged and get no extra IR.
pub fn xa_obj_x64_android_pthread_swap(android_p: Val, fns: Val) -> Val {
    if (al_truthy(&(android_p)) && al_truthy(&(xa_obj_a64_has_fn_p(fns, "rt_pal_pthread_trampoline")))) {
        cons(xa_air_rt_pal_drop_fallback_tramp(fns, None), xa_air_rt_pal_x64_pthread_tramp_ir())
    } else {
        cons(fns, None)
    }
}

/// Add the runtime routines the Darwin C main (xa-be-a64-emit-darwin-main) calls beyond the stock --out-obj roots
/// (rt_sigaction_ign_pipe) to roots for Apple executables; libraries and non-Apple objects keep roots unchanged.
pub fn xa_obj_a64_darwin_main_roots(apple_p: Val, lib_p: Val, roots: Val) -> Val {
    if (al_truthy(&(apple_p)) && (!al_truthy(&(lib_p)))) {
        cons("rt_sigaction_ign_pipe", roots)
    } else {
        roots
    }
}

/// Strip Linux-only rt_clone_thread (containing svc 0 and msr-tpidr) from xa-be-a64-tramp-core-ir on Apple targets.
pub fn xa_obj_a64_strip_clone_loop(ir: Val, acc: Val) -> Val {
    if ir.is_none() {
        reverse(acc)
    } else if (head(ir) == vec![sym("lbl"), "rt_clone_thread"]) {
        reverse(
            cons(
                vec![sym("ret")],
                cons(vec![sym("movn"), 0, 0, 0], cons(vec![sym("lbl"), "rt_clone_thread"], acc))
            )
        )
    } else {
        xa_obj_a64_strip_clone_loop(tail(ir), cons(head(ir), acc))
    }
}

/// Return AArch64 runtime trampolines without Linux _start; strip-clone-p (Apple, Android) replaces rt_clone_thread with
/// a -1 stub (zero svc on Apple, no TPIDR_EL0 write on Android). ffi-p selects the try trampoline that also unwinds
/// c-str FFI buffers when a try catches a trap.
pub fn xa_obj_a64_rt_tramps(strip_clone_p: Val, ffi_p: Val) -> Val {
    let core = if al_truthy(&(strip_clone_p)) {
        xa_obj_a64_strip_clone_loop(xa_be_a64_tramp_core_ir(), None)
    } else {
        xa_be_a64_tramp_core_ir()
    };
    xa_append_fast(core, xa_append_fast(xa_be_a64_tramp_try_ir_opts(ffi_p), xa_be_a64_tramp_sb_ir()))
}

/// Convert frozen callback param descriptors `(name ty)` to dotted `(name . ty)` pairs for x86-64 trampolines.
pub fn xa_obj_norm_cb_params_loop(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        let pair = (if (!pairp(p)) { cons("a", p) } else { (if (pairp(tail(p)) && tail(tail(p)).is_none()) { cons(head(p), head(tail(p))) } else { p }) });
        xa_obj_norm_cb_params_loop(tail(ps), cons(pair, acc))
    }
}

/// Normalize frozen `xa-ffi-collect-callbacks` descriptors so `xa-be-x64-emit-callback-tramps` receives `(name . ty)` params.
pub fn xa_obj_norm_cbs_for_x64_loop(cbs: Val, acc: Val) -> Val {
    if cbs.is_none() {
        reverse(acc)
    } else {
        let cb = head(cbs);
        xa_obj_norm_cbs_for_x64_loop(tail(cbs), cons(vec![nth(0, cb), nth(1, cb), xa_obj_norm_cb_params_loop(nth(2, cb), None), nth(3, cb)], acc))
    }
}

/// Return t when a standalone (non --lib) object defines export-c or ffi-callback entries needing the main-TC anchor.
pub fn xa_obj_sa_anchor_p(lib_p: Val, exps: Val, cbs: Val) -> Val {
    ((!al_truthy(&(lib_p))) && (pairp(exps) || pairp(cbs)))
}

/// Return ir with the instruction list ins spliced right after the first instruction equal to pat (error if absent).
pub fn xa_obj_ir_insert_after(ir: Val, pat: Val, ins: Val, acc: Val) -> Val {
    if ir.is_none() {
        panic!("{}", "xa-obj-ir-insert-after: anchor instruction not found");
    } else if (head(ir) == pat) {
        xa_rev_prepend(cons(head(ir), acc), xa_append_fast(ins, tail(ir)))
    } else {
        xa_obj_ir_insert_after(tail(ir), pat, ins, cons(head(ir), acc))
    }
}

/// Emit minimal standalone `rt_lib_enter` stub for x86-64 non-`--lib` objects that define export-c or callback entries.
/// SysV reads the runtime-owned gs:[0]; tc-r15/Win64 return rt_sa_main_tc only when rsp lies inside the registered
/// main-thread stack [TC[504] - 64 KiB, rt_sa_main_sp_hi) and 0 otherwise (never trusts the caller's callee-saved r15).
pub fn xa_obj_x64_standalone_cb_enter_ir(tc_r15_p: Val) -> Val {
    if al_truthy(&(tc_r15_p)) {
        vec![
            vec![0, "rt_lib_enter"],
            vec![16, 0, "rt_sa_main_tc"],
            vec![10, 0, 0],
            vec![5, "e", ".Lrt_sa_enter_fail"],
            vec![16, 1, "rt_sa_main_sp_hi"],
            vec![22, 4, 1],
            vec![5, "ae", ".Lrt_sa_enter_fail"],
            vec![2, 1, 0, 504],
            vec![12, 1, 65536],
            vec![5, "b", ".Lrt_sa_enter_ok"],
            vec![22, 4, 1],
            vec![5, "b", ".Lrt_sa_enter_fail"],
            vec![0, ".Lrt_sa_enter_ok"],
            vec![21],
            vec![0, ".Lrt_sa_enter_fail"],
            vec![4, 0, 0],
            vec![21]
        ]
    } else {
        vec![vec![0, "rt_lib_enter"], vec![70, 0, 0], vec![1, 2, 0], vec![21]]
    }
}

/// Zero-initialized 8-byte-aligned standalone main-TC anchor slots (x86-64 IR data forms).
pub fn xa_obj_x64_sa_anchor_data() -> Val {
    vec![vec![50], vec![0, "rt_sa_main_tc"], vec![46, 0], vec![0, "rt_sa_main_sp_hi"], vec![46, 0]]
}

/// Zero-initialized 8-byte-aligned standalone main-TC anchor slots (AArch64 data forms).
pub fn xa_obj_a64_sa_anchor_data() -> Val {
    vec![
        vec![sym("align8")],
        vec![sym("lbl"), "rt_sa_main_tc"],
        vec![sym("u64"), 0],
        vec![sym("lbl"), "rt_sa_main_sp_hi"],
        vec![sym("u64"), 0]
    ]
}

/// Register the main TC (r15) and the C main frame rsp as the standalone anchor right after rt_init_main_tc (tc-r15/Win64).
pub fn xa_obj_x64_sa_anchor_main(main_ir: Val) -> Val {
    xa_obj_ir_insert_after(main_ir, vec![9, "rt_init_main_tc"], vec![vec![17, "rt_sa_main_tc", 15], vec![17, "rt_sa_main_sp_hi", 4]], None)
}

/// Register the main TC (x28) and the C main frame sp as the standalone anchor right after rt_init_main_tc (AArch64).
pub fn xa_obj_a64_sa_anchor_main(main_ir: Val) -> Val {
    xa_obj_ir_insert_after(main_ir, vec![sym("bl"), "rt_init_main_tc"], vec![
        vec![sym("adr-str-x"), 28, 16, "rt_sa_main_tc"],
        vec![sym("add-i"), 17, 31, 0],
        vec![sym("adr-str-x"), 17, 16, "rt_sa_main_sp_hi"]
    ], None)
}

/// Emit x86-64 relocatable ELF64 or PE/COFF .obj bytes from prepared cmod, user lmod, and target options.
pub fn xa_obj_finish_x64(cmod0: Val, lmod: Val, top_fn: Val, fn_lbl_map: Val, data_map: Val, lib_p: Val, lib_pfx: Val, exps: Val, exts: Val, tgt_desc: Val, nursery_bytes: Val) -> Val {
    let tc_r15_p = (if (!tgt_desc.is_none()) { xa_tgt_tc_r15_p(tgt_desc) } else { None });
    let win64_p = (if (!tgt_desc.is_none()) { xa_tgt_win64_abi_p(tgt_desc) } else { None });
    let ra_tgt = xa_air_ra_target_for_x64_td(tgt_desc);
    let bclo_tbl = xa_air_rt_bclo_table();
    let bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0);
    let bclo_flbls = xa_be_a64_collect_bclo_flbls(bclo_refs0, bclo_tbl, None);
    let cbs = xa_ffi_collect_callbacks(cmod0);
    let has_ffi = ((!exps.is_none()) || ((!exts.is_none()) || (!cbs.is_none())));
    let extra_roots = xa_obj_rt_roots_for(cmod0, lib_p, has_ffi, bclo_flbls);
    let rt_pr = xa_air_rt_shaken_mod_and_lbl_map_opts(tgt_desc, lmod, extra_roots, None);
    let rt_mod = head(rt_pr);
    let rt_lbl_map = tail(rt_pr);
    let bclo_refs1 = xa_air_m4b_merge_bclos(bclo_refs0, xa_air_rt_collect_bclo_refs(rt_mod, cmod0));
    let rt_mod_data = xa_air_mod_data(rt_mod);
    let rt_dm = xa_air_build_data_map_loop(rt_mod_data, HashMap::new());
    let cmod1 = cmod0;
    let ur = xa_obj_x64_compile_fns_td(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod1, ra_tgt, tgt_desc, None);
    let cmod2 = head(ur);
    let u_irs = tail(ur);
    let pswap = xa_obj_x64_android_pthread_swap((if (!tgt_desc.is_none()) { xa_tgt_android_p(tgt_desc) } else { None }), xa_air_mod_funcs(rt_mod));
    let rr = xa_obj_x64_compile_fns_td(head(pswap), rt_lbl_map, rt_dm, cmod2, ra_tgt, tgt_desc, None);
    let cmod3 = head(rr);
    let rt_irs = tail(rr);
    let ipr = xa_obj_x64_init_program_ir_opts(cmod3, top_fn, tc_r15_p);
    let modf = head(ipr);
    let init_ir = tail(ipr);
    let bclo_refs = xa_air_m4b_merge_bclos(bclo_refs1, xa_air_rt_collect_bclo_refs(None, modf));
    let t0 = xa_air_m4b_tramp_clo_ir_opts(None, tc_r15_p);
    let t1 = xa_air_m4b_tramp_try_unwind_ir_td(t0, tc_r15_p, (if al_truthy(&(lib_p)) { lib_p } else { has_ffi }));
    let t2 = xa_air_m4b_tramp_par_sb_ir_td(t1, tc_r15_p, (if (!tgt_desc.is_none()) { xa_tgt_android_p(tgt_desc) } else { None }));
    let tramp_ir = xa_append_fast(reverse(xa_air_m4b_tramp_shani_ir(t2)), tail(pswap));
    let exp_ir = xa_be_x64_emit_export_c_tramps_td(
        exps,
        lib_pfx,
        tgt_desc,
        fn_lbl_map,
        lib_p,
        xa_air_mod_funcs(lmod),
        u_irs
    );
    let cb_ir = xa_be_x64_emit_callback_tramps(xa_obj_norm_cbs_for_x64_loop(cbs, None), tgt_desc, fn_lbl_map);
    let sa_p = xa_obj_sa_anchor_p(lib_p, exps, cbs);
    let sa_slots_p = if al_truthy(&(sa_p)) {
        (if al_truthy(&(tc_r15_p)) { tc_r15_p } else { win64_p })
    } else {
        None
    };
    let cb_enter_ir = if al_truthy(&(sa_p)) {
        xa_obj_x64_standalone_cb_enter_ir((if al_truthy(&(tc_r15_p)) { tc_r15_p } else { win64_p }))
    } else {
        None
    };
    let main_ir0 = if al_truthy(&(lib_p)) {
        None
    } else {
        xa_be_x64_emit_x64_c_main_td(xa_obj_pick_entry_lbl(fn_lbl_map), tgt_desc, nursery_bytes)
    };
    let entry_ir = (if al_truthy(&(lib_p)) { xa_be_x64_emit_lib_lifecycle_wrappers_td(lib_pfx, tgt_desc) } else { (if al_truthy(&(sa_slots_p)) { xa_obj_x64_sa_anchor_main(main_ir0) } else { main_ir0 }) });
    let code_all = xa_obj_flatten_irs_rev(vec![
        entry_ir,
        cb_enter_ir,
        exp_ir,
        cb_ir,
        tramp_ir,
        if (al_truthy(&(tc_r15_p)) || al_truthy(&(win64_p))) {
            None
        } else {
            xa_be_x64_emit_pthread_start_tramp()
        },
        xa_obj_flatten_irs_rev(rt_irs, None),
        xa_obj_flatten_irs_rev(u_irs, None),
        init_ir
    ], None);
    let rt_split = xa_rt_bss_split(
        xa_append_fast(xa_air_m4b_rt_data_opts(bclo_refs, None), xa_air_m4b_rt_data_pal_for(tgt_desc)),
        0,
        49
    );
    let rt_bss_labels = tail(tail(rt_split));
    let udata0 = xa_build_user_data_pooled(modf);
    let udata = if al_truthy(&(sa_slots_p)) {
        xa_append_fast(udata0, xa_obj_x64_sa_anchor_data())
    } else {
        udata0
    };
    let ncode = xa_norm_insts(code_all);
    let ndata = xa_norm_insts(xa_append_fast(head(rt_split), udata));
    let watch = xa_obj_str_set_loop((if al_truthy(&(lib_p)) { xa_ffi_lifecycle_names(lib_pfx) } else { vec!["main"] }), xa_obj_str_set_loop(xa_obj_export_c_syms(exps, None), HashMap::new()));
    let _dup = xa_obj_x64_check_dup_labels(ndata, watch, xa_obj_x64_check_dup_labels(ncode, watch, HashMap::new()));
    let def_m = {
        let __th_1 = map_put(HashMap::new(), "xa_bss_base", true);
        let __th_2 = xa_rt_bss_bind_labels(rt_bss_labels, 0, __th_1);
        let __th_3 = xa_obj_x64_collect_defs(ncode, __th_2);
        xa_obj_x64_collect_defs(ndata, __th_3)
    };
    let _xcol = xa_obj_check_extern_collisions(exts, def_m);
    let ext_syms = xa_obj_x64_collect_exts(ncode, def_m, HashMap::new(), None);
    let _xchk = xa_obj_check_exts(ext_syms, xa_obj_allowed_exts_td(exts, tgt_desc));
    let exp_csyms = xa_obj_export_c_syms(exps, None);
    let gdefs = if al_truthy(&(lib_p)) {
        xa_append_fast(xa_ffi_lifecycle_names(lib_pfx), exp_csyms)
    } else {
        cons("main", exp_csyms)
    };
    let bopts = vec![
        cons(sym("lib-p"), lib_p),
        cons(sym("lib-pfx"), (if stringp(lib_pfx) { lib_pfx } else { "" })),
        cons(sym("rt-bss-labels"), rt_bss_labels),
        cons(sym("tc-r15"), tc_r15_p),
        cons(sym("win64"), win64_p),
        cons(sym("target"), tgt_desc)
    ];
    let bundle = xa_emit_x64_obj_bundle_opts(ncode, ndata, head(tail(rt_split)), gdefs, ext_syms, bopts);
    if ((!tgt_desc.is_none()) && al_truthy(&(xa_tgt_coff_p(tgt_desc)))) {
        xa_obj_coff_emit(bundle)
    } else {
        xa_obj_elf_emit(bundle)
    }
}

/// Shaker roots for a JIT host object: the JIT CLI entry points, every `rt_jit_symtab` candidate and the target of
/// every builtin closure (all `rt_clo_*` are emitted), so JIT-compiled units, which link against the host runtime by
/// name, find the full runtime, matching the `--out-elf` JIT build.
pub fn xa_obj_a64_jit_roots(uses_jit_p: Val, roots: Val) -> Val {
    if al_truthy(&(uses_jit_p)) {
        let bclo_tbl = xa_air_rt_bclo_table();
        cons(
            "rt_sandbox_worker_main",
            cons(
                "rt_w2s_jit_cli_exec",
                cons(
                    "rt_w2s_jit_cli_cleanup",
                    xa_be_a64_collect_bclo_flbls(
                        map_keys(bclo_tbl),
                        bclo_tbl,
                        xa_rev_prepend(xa_air_rt_jit_syms(), roots)
                    )
                )
            )
        )
    } else {
        roots
    }
}

/// Add the labels of every IR list in `irs` to a membership map.
pub fn xa_obj_a64_irs_label_set(irs: Val, m: Val) -> Val {
    if irs.is_none() {
        m
    } else {
        xa_obj_a64_irs_label_set(tail(irs), xa_obj_a64_label_set(head(irs), m))
    }
}

/// `rt_jit_symtab` entries for a JIT host object: every JIT candidate symbol defined by the runtime trampolines, runtime
/// code, runtime data or .bss (the `--out-elf` rule), or nil for non-JIT objects, which keep the empty `(0, 0)` table.
pub fn xa_obj_a64_jit_syms(uses_jit_p: Val, rt_lbl_map: Val, tramp_ir: Val, rt_irs: Val, rt_data0: Val) -> Val {
    if al_truthy(&(uses_jit_p)) {
        let def_lbls = {
            let __th_1 = map_put(HashMap::new(), "xa_bss_base", true);
            let __th_2 = xa_obj_a64_label_set(tramp_ir, __th_1);
            let __th_3 = xa_obj_a64_irs_label_set(rt_irs, __th_2);
            xa_obj_a64_label_set(rt_data0, __th_3)
        };
        xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_lbl_map), def_lbls, None)
    } else {
        None
    }
}

/// Emit AArch64 relocatable ELF64 or Apple Mach-O .o bytes from prepared cmod, user lmod, and target options.
pub fn xa_obj_finish_a64(cmod0: Val, lmod: Val, top_fn: Val, fn_lbl_map: Val, data_map: Val, lib_p: Val, lib_pfx: Val, minos: Val, sdk: Val, exps: Val, exts: Val, tgt_desc: Val, nursery_bytes: Val) -> Val {
    let apple_p = xa_tgt_apple_p(tgt_desc);
    let bclo_tbl = xa_air_rt_bclo_table();
    let bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0);
    let bclo_flbls = xa_be_a64_collect_bclo_flbls(bclo_refs0, bclo_tbl, None);
    let cbs = xa_ffi_collect_callbacks(cmod0);
    let has_ffi = ((!exps.is_none()) || ((!exts.is_none()) || (!cbs.is_none())));
    let uses_jit_p = xa_air_m4b_mod_uses_jit_p(lmod, bclo_refs0);
    let extra_roots = xa_obj_a64_jit_roots(uses_jit_p, xa_obj_a64_darwin_main_roots(apple_p, lib_p, xa_obj_rt_roots_for(cmod0, lib_p, has_ffi, bclo_flbls)));
    let rt_pr = xa_air_rt_shaken_mod_and_lbl_map_opts(tgt_desc, lmod, extra_roots, None);
    let rt_mod = head(rt_pr);
    let rt_lbl_map = tail(rt_pr);
    let bclo_refs1 = xa_be_a64_merge_bclos(bclo_refs0, xa_air_rt_collect_bclo_refs(rt_mod, cmod0));
    let rt_mod_data = xa_air_mod_data(rt_mod);
    let rt_dm = xa_be_a64_build_data_map_loop(rt_mod_data, HashMap::new());
    let cmod1 = cmod0;
    let ra_tgt = xa_air_ra_target_a64();
    let ur = xa_obj_a64_compile_fns(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod1, ra_tgt, None);
    let cmod2 = head(ur);
    let u_irs = tail(ur);
    let pswap = xa_obj_a64_apple_pthread_swap((if al_truthy(&(apple_p)) { apple_p } else { xa_tgt_android_p(tgt_desc) }), xa_air_mod_funcs(rt_mod));
    let rr = xa_obj_a64_compile_fns(head(pswap), rt_lbl_map, rt_dm, cmod2, ra_tgt, None);
    let cmod3 = head(rr);
    let rt_irs = tail(rr);
    let ipr = xa_be_a64_init_program_ir(cmod3, top_fn, fn_lbl_map);
    let modf = head(ipr);
    let init_ir = tail(ipr);
    let bclo_refs = if al_truthy(&(uses_jit_p)) {
        map_keys(bclo_tbl)
    } else {
        xa_be_a64_merge_bclos(bclo_refs1, xa_air_rt_collect_bclo_refs(None, modf))
    };
    let tramp_ir = xa_append_fast(
        xa_obj_a64_rt_tramps((if al_truthy(&(apple_p)) { apple_p } else { xa_tgt_android_p(tgt_desc) }), (if al_truthy(&(lib_p)) { lib_p } else { has_ffi })),
        tail(pswap)
    );
    let exp_idx = if (al_truthy(&(lib_p)) && pairp(exps)) {
        xa_be_a64_leaf_index(xa_air_mod_funcs(lmod), u_irs, HashMap::new())
    } else {
        None
    };
    let exp_ir = xa_obj_a64_emit_tramps_indexed(exps, lib_pfx, tgt_desc, fn_lbl_map, lib_p, exp_idx, xa_be_a64_use_lse_p(cmod0), None);
    let cb_ir = xa_be_a64_emit_callback_tramps_lse(cbs, lib_p, tgt_desc, fn_lbl_map, xa_be_a64_use_lse_p(cmod0));
    let sa_p = xa_obj_sa_anchor_p(lib_p, exps, cbs);
    let main_ir0 = (if al_truthy(&(lib_p)) { None } else { (if al_truthy(&(apple_p)) { xa_be_a64_emit_darwin_main_sized(xa_obj_pick_entry_lbl(fn_lbl_map), tgt_desc, nursery_bytes) } else { xa_be_a64_emit_linux_c_main(xa_obj_pick_entry_lbl(fn_lbl_map), nursery_bytes) }) });
    let entry_ir = (if al_truthy(&(lib_p)) { xa_be_a64_emit_lib_lifecycle_wrappers(lib_pfx) } else { (if al_truthy(&(sa_p)) { xa_obj_a64_sa_anchor_main(main_ir0) } else { main_ir0 }) });
    let code_all = xa_obj_flatten_irs_rev(vec![
        entry_ir,
        exp_ir,
        cb_ir,
        tramp_ir,
        (if al_truthy(&(apple_p)) { None } else { xa_be_a64_emit_pthread_start_tramp() }),
        xa_obj_flatten_irs_rev(rt_irs, None),
        xa_obj_flatten_irs_rev(u_irs, None),
        init_ir
    ], None);
    let udata0 = xa_be_a64_x86data_to_a64_loop(xa_build_user_data_pooled(modf), None);
    let udata = (if al_truthy(&(sa_p)) { xa_append_fast(udata0, xa_obj_a64_sa_anchor_data()) } else { udata0 });
    let rt_data_pal = xa_be_a64_rt_data_pal(apple_p);
    let jit_syms = xa_obj_a64_jit_syms(uses_jit_p, rt_lbl_map, tramp_ir, rt_irs, xa_append_fast(xa_be_a64_rt_data_for_opts(bclo_refs, None), rt_data_pal));
    let rt_split = xa_rt_bss_split(
        xa_append_fast(xa_be_a64_rt_data_for_opts(bclo_refs, jit_syms), rt_data_pal),
        sym("lbl"),
        sym("zeros")
    );
    let data_all = xa_append_fast(head(rt_split), udata);
    let exp_csyms = xa_obj_export_c_syms(exps, None);
    let gdefs = if al_truthy(&(lib_p)) {
        xa_append_fast(xa_ffi_lifecycle_names(lib_pfx), exp_csyms)
    } else {
        cons("main", exp_csyms)
    };
    let watch = xa_obj_str_set_loop(gdefs, HashMap::new());
    let _dup = xa_obj_a64_check_dup_labels(data_all, watch, xa_obj_a64_check_dup_labels(code_all, watch, HashMap::new()));
    let _xcol = xa_obj_check_extern_collisions(exts, xa_obj_a64_label_set(data_all, xa_obj_a64_label_set(code_all, xa_obj_pair_key_set(tail(tail(rt_split)), HashMap::new()))));
    let opts = vec![
        cons(sym("lib-p"), lib_p),
        cons(sym("lib-pfx"), (if stringp(lib_pfx) { lib_pfx } else { "" })),
        cons(sym("minos"), xa_obj_parse_ver(minos)),
        cons(sym("sdk"), xa_obj_parse_ver(sdk)),
        cons(sym("bss-lbls"), tail(tail(rt_split)))
    ];
    let bundle = xa_be_a64_emit_obj_bundle(code_all, data_all, head(tail(rt_split)), gdefs, None, tgt_desc, opts);
    let _xchk = xa_obj_check_exts(xa_obj_b_exts(bundle), xa_obj_allowed_exts_td(exts, tgt_desc));
    if al_truthy(&(apple_p)) {
        xa_obj_macho_emit(bundle)
    } else {
        xa_obj_elf_emit(bundle)
    }
}

/// Find the last '/' index in path string s, or -1 if none.
pub fn xa_obj_last_slash_loop(s: Val, i: Val, last: Val) -> Val {
    if (i >= s.len()) {
        last
    } else {
        xa_obj_last_slash_loop(s, al_wrap((i + 1)), (if (al_at(s, i) == 47) { i } else { last }))
    }
}

/// Return the filename basename component of a POSIX path.
pub fn xa_obj_path_basename(p: Val) -> Val {
    let idx = xa_obj_last_slash_loop(p, 0, -1);
    if (idx < 0) {
        p
    } else {
        (&p[al_wrap((idx + 1))..p.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Strip trailing underscores from an identifier string for Clang module naming.
pub fn xa_obj_strip_trail_us(s: Val) -> Val {
    let n = s.len();
    if ((n > 0) && (al_at(s, al_wrap((n - 1))) == 95)) {
        xa_obj_strip_trail_us((&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        s
    }
}

/// Sanitize a filename stem into a valid Clang/Swift module identifier.
pub fn xa_obj_sanitize_modname_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let c = al_at(s, i);
        if (c == 46) {
            acc
        } else if (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)) || ((c >= 48) && (c <= 57)) || (c == 95)) {
            xa_obj_sanitize_modname_loop(s, al_wrap((i + 1)), n, concat(acc, (&s[i..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
        } else {
            xa_obj_sanitize_modname_loop(s, al_wrap((i + 1)), n, concat(acc, "_"))
        }
    }
}

/// Split a POSIX path into its non-empty, non-"." components (acc is the reversed component list so far).
pub fn xa_obj_path_comps_loop(p: Val, i: Val, seg: Val, acc: Val) -> Val {
    if (i >= p.len()) {
        let c = (&p[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        reverse((if ((c.len() == 0) || (c == ".")) { acc } else { cons(c, acc) }))
    } else if (al_at(p, i) == 47) {
        let c = (&p[seg..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        xa_obj_path_comps_loop(p, al_wrap((i + 1)), al_wrap((i + 1)), (if ((c.len() == 0) || (c == ".")) { acc } else { cons(c, acc) }))
    } else {
        xa_obj_path_comps_loop(p, al_wrap((i + 1)), seg, acc)
    }
}

/// Drop the common leading components of two component lists, returning (rest-a . rest-b).
pub fn xa_obj_drop_common(a: Val, b: Val) -> Val {
    if (pairp(a) && pairp(b) && (head(a) == head(b))) {
        xa_obj_drop_common(tail(a), tail(b))
    } else {
        cons(a, b)
    }
}

/// Prepend one "../" per remaining modulemap-directory component onto the header suffix.
pub fn xa_obj_dotdot_loop(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_obj_dotdot_loop(al_wrap((n - 1)), concat("../", acc))
    }
}

/// Join path components with "/".
pub fn xa_obj_join_comps(cs: Val, acc: Val) -> Val {
    if cs.is_none() {
        acc
    } else if (acc.len() == 0) {
        xa_obj_join_comps(tail(cs), head(cs))
    } else {
        xa_obj_join_comps(tail(cs), concat(acc, concat("/", head(cs))))
    }
}

/// Return t when string s starts with "/".
pub fn xa_obj_abs_path_p(s: Val) -> Val {
    ((s.len() > 0) && (al_at(s, 0) == 47))
}

/// Resolve "." and ".." components lexically (".." above the root stays at the root); returns the normalized list.
pub fn xa_obj_norm_dots_loop(cs: Val, acc: Val) -> Val {
    if cs.is_none() {
        reverse(acc)
    } else if (head(cs) == "..") {
        xa_obj_norm_dots_loop(tail(cs), (if pairp(acc) { tail(acc) } else { acc }))
    } else {
        xa_obj_norm_dots_loop(tail(cs), cons(head(cs), acc))
    }
}

/// Absolute normalized component list of path p, joining a relative p onto the absolute cwd first.
pub fn xa_obj_abs_comps(p: Val, cwd: Val) -> Val {
    xa_obj_norm_dots_loop(if al_truthy(&(xa_obj_abs_path_p(p))) {
        xa_obj_path_comps_loop(p, 0, 0, None)
    } else {
        xa_append_fast(xa_obj_path_comps_loop(cwd, 0, 0, None), xa_obj_path_comps_loop(p, 0, 0, None))
    }, None)
}

/// Path of the header as written inside module.modulemap (clang resolves it against the modulemap's directory):
/// both paths are made absolute against cwd and normalized, then the header is referenced relative to the
/// modulemap directory, or by its absolute path when cwd is unknown for a relative input.
pub fn xa_obj_modmap_hdr_ref(modmap_path: Val, hdr_path: Val, cwd: Val) -> Val {
    let cwd_ok = (if stringp(cwd) { xa_obj_abs_path_p(cwd) } else { None });
    if ((!al_truthy(&(cwd_ok))) &&
        (!(al_truthy(&(xa_obj_abs_path_p(modmap_path))) && al_truthy(&(xa_obj_abs_path_p(hdr_path)))))) {
        hdr_path
    } else {
        let mm = xa_obj_abs_comps(modmap_path, cwd);
        let mm_dir = (if pairp(mm) { reverse(tail(reverse(mm))) } else { None });
        let hc = xa_obj_abs_comps(hdr_path, cwd);
        let pr = xa_obj_drop_common(mm_dir, hc);
        if pairp(tail(pr)) {
            xa_obj_dotdot_loop(xa_list_len(head(pr)), xa_obj_join_comps(tail(pr), ""))
        } else {
            concat("/", xa_obj_join_comps(hc, ""))
        }
    }
}

/// Current working directory for modulemap header references, or nil when getcwd fails (or under the Stage-0 VM).
// !caps: (!fs-ro !try)
pub fn xa_obj_safe_cwd() -> Val {
    let r = xa_try(
        (|| {
            sys_getcwd()
        })
    );
    if (al_eq(r[0], sym("ok")) && stringp(r[1])) {
        r[1]
    } else {
        None
    }
}

/// Return t when s is a non-empty identifier not starting with a digit (valid Clang/Swift module name).
pub fn xa_obj_modname_ok_p(s: Val) -> Val {
    ((s.len() > 0) && (!((al_at(s, 0) >= 48) && (al_at(s, 0) <= 57))))
}

/// Derive the modulemap module name from the header file stem (Foo.h -> Foo), else lib-pfx, else AlienModule.
pub fn xa_obj_modmap_name(lib_pfx: Val, hdr_path: Val) -> Val {
    let b = xa_obj_path_basename(hdr_path);
    let s0 = xa_obj_sanitize_modname_loop(b, 0, b.len(), "");
    let p0 = (if stringp(lib_pfx) { xa_obj_strip_trail_us(lib_pfx) } else { "" });
    if al_truthy(&(xa_obj_modname_ok_p(s0))) {
        s0
    } else if al_truthy(&(xa_obj_modname_ok_p(p0))) {
        p0
    } else {
        "AlienModule"
    }
}

/// End-to-end multi-target object compiler with optional C99 header and Clang/Swift modulemap emission.
// !caps: (!io !fs !try !jit)
pub fn xa_compile_air_obj_opts(forms: Val, tgt_desc: Val, out_obj_path: Val, lib_p: Val, lib_pfx: Val, hdr_path: Val, modmap_path: Val, minos: Val, sdk: Val, caps_str: Val, shk: Val, o2: Val, contracts: Val, tc_mode: Val, nursery_bytes: Val) -> Val {
    xa_compile_air_obj_opts_stash(forms, tgt_desc, out_obj_path, lib_p, lib_pfx, hdr_path, modmap_path, minos, sdk, caps_str, shk, o2, contracts, tc_mode, nursery_bytes, None)
}

/// `xa-compile-air-obj-opts` with `allow-stash` (`--eval-host`): admits the host actor stash ops for the trusted
/// evaluator, the object-build twin of `xa-compile-air-m4b-elf-eval` (native macOS `build/alien-eval`).
// !caps: (!io !fs !try !jit)
pub fn xa_compile_air_obj_opts_stash(forms: Val, tgt_desc: Val, out_obj_path: Val, lib_p: Val, lib_pfx: Val, hdr_path: Val, modmap_path: Val, minos: Val, sdk: Val, caps_str: Val, shk: Val, o2: Val, contracts: Val, tc_mode: Val, nursery_bytes: Val, allow_stash: Val) -> Val {
    let td = (if stringp(tgt_desc) { xa_tgt_lookup(tgt_desc) } else { tgt_desc });
    let _tchk = if td.is_none() {
        panic!("{}", concat("Target error: unknown target: ", tgt_desc.to_string()))
    } else {
        true
    };
    let _ichk = if (al_truthy(&(xa_tgt_ios_p(td))) && (!al_truthy(&(lib_p)))) {
        panic!("{}", concat("Target error: ", concat(xa_tgt_name(td), " requires --lib (iOS targets are library-only)")))
    } else {
        true
    };
    let has_hdr = (stringp(hdr_path) && (hdr_path.len() > 0));
    let has_mm = (stringp(modmap_path) && (modmap_path.len() > 0));
    let _mchk = if (al_truthy(&(has_mm)) && (!al_truthy(&(has_hdr)))) {
        panic!("{}", "Target error: --emit-modulemap requires --emit-header <path>")
    } else {
        true
    };
    let pfx = (if stringp(lib_pfx) { lib_pfx } else { "" });
    let mt_opts = xa_be_a64_mt_opts_with_lse(xa_mt_opts_mk(td, true, lib_p, pfx, minos, sdk), xa_be_a64_cli_lse_p());
    let cmod0 = xa_air_prep_cmod_mt_stash(forms, caps_str, shk, o2, contracts, tc_mode, mt_opts, allow_stash);
    let ffi = xa_cmod_ffi(cmod0);
    let exts = (if pairp(ffi) { head(ffi) } else { None });
    let exps = (if pairp(ffi) { tail(ffi) } else { None });
    let _hdr = if al_truthy(&(has_hdr)) {
        write_file(hdr_path, xa_ffi_emit_header_ext(exps, exts, pfx))
    } else {
        None
    };
    let _mm = if al_truthy(&(has_mm)) {
        write_file(
            modmap_path,
            xa_ffi_emit_modulemap(
                xa_obj_modmap_name(pfx, hdr_path),
                xa_obj_modmap_hdr_ref(modmap_path, hdr_path, xa_obj_safe_cwd())
            )
        )
    } else {
        None
    };
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["module", true, None]);
    let hmod = (if al_truthy(&(xa_air_err_p(lr))) { panic!("{}", tail(lr)) } else { tail(lr) });
    let hfuncs0 = xa_air_mod_funcs(hmod);
    let mod_data = xa_air_mod_data(hmod);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0);
    let lam_dacc = xa_air_emit_lam_clos_loop(hfuncs0, fn_lbl_map, top_fn, xa_cmod_xcmfuns(cmod0), xa_cmod_xcmdata(cmod0));
    let cmod0b = xa_cmod_upd(cmod0, _data, lam_dacc);
    let cmod0p = xa_air_preintern_data_loop(mod_data, cmod0b);
    let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
    let lmod = xa_air_opt_compile_hmod_opts(None, hmod, None);
    let isa = xa_tgt_isa(td);
    let obj_bytes = (if (isa == "x86-64") { xa_obj_finish_x64(cmod0p, lmod, top_fn, fn_lbl_map, data_map, lib_p, pfx, exps, exts, td, nursery_bytes) } else { (if (isa == "aarch64") { xa_obj_finish_a64(cmod0p, lmod, top_fn, fn_lbl_map, data_map, lib_p, pfx, minos, sdk, exps, exts, td, nursery_bytes) } else { (if (isa == "wasm32") { xa_be_wasm_compile_mod(
        cmod0p,
        lmod,
        top_fn,
        fn_lbl_map,
        data_map,
        lib_p,
        pfx,
        exps,
        exts,
        td,
        nursery_bytes
    ) } else { panic!("{}", concat("xa-compile-air-obj: unsupported target ISA: ", isa.to_string())) }) }) });
    xa_obj_write_file(out_obj_path, obj_bytes);
    out_obj_path
}

/// End-to-end multi-target object compiler: frontend -> FFI validation -> optional C99 header -> AIR-L -> live RT -> .o/.obj/.wasm.
// !caps: (!io !fs !try !jit)
pub fn xa_compile_air_obj(forms: Val, tgt_desc: Val, out_obj_path: Val, lib_p: Val, lib_pfx: Val, hdr_path: Val, minos: Val, sdk: Val, caps_str: Val, shk: Val, o2: Val, contracts: Val, tc_mode: Val) -> Val {
    xa_compile_air_obj_opts(forms, tgt_desc, out_obj_path, lib_p, lib_pfx, hdr_path, None, minos, sdk, caps_str, shk, o2, contracts, tc_mode, 4194304)
}

/// Skip argv tokens up to and including the first "--" delimiter.
pub fn xa_obj_cli_after_dd(av: Val) -> Val {
    if av.is_none() {
        None
    } else if (head(av) == "--") {
        tail(av)
    } else {
        xa_obj_cli_after_dd(tail(av))
    }
}

/// Split a newline-delimited manifest string into trimmed non-empty file path lines.
pub fn xa_obj_split_lines_loop(s: Val, i: Val, n: Val, cur: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse((if (cur.len() > 0) { cons(cur, acc) } else { acc }))
    } else {
        let c = al_at(s, i);
        if ((c == 10) || (c == 13)) {
            xa_obj_split_lines_loop(s, al_wrap((i + 1)), n, "", (if (cur.len() > 0) { cons(cur, acc) } else { acc }))
        } else {
            xa_obj_split_lines_loop(s, al_wrap((i + 1)), n, concat(cur, (&s[i..al_wrap((i + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)), acc)
        }
    }
}

/// Parse all .aln source files listed in paths and concatenate their S-expression forms in order.
// !caps: !fs-ro
pub fn xa_obj_read_forms_loop(paths: Val, acc: Val) -> Val {
    if paths.is_none() {
        reverse(acc)
    } else {
        let src = read_file(head(paths));
        let fs = xa_std_parse_lisp(src);
        xa_obj_read_forms_loop(tail(paths), xa_rev_prepend(fs, acc))
    }
}

/// Parse --call xa-compile-air-obj-cli -- ... argv into an options map.
pub fn xa_obj_cli_parse(av: Val, opts: Val) -> Val {
    if av.is_none() {
        opts
    } else {
        let a = head(av);
        let rest = tail(av);
        if (a == "--target") {
            xa_obj_cli_parse(tail(rest), map_put(opts, "target", head(rest)))
        } else if (a == "--out-obj") {
            xa_obj_cli_parse(tail(rest), map_put(opts, "out-obj", head(rest)))
        } else if (a == "--gc-size") {
            if rest.is_none() {
                panic!("{}", "xa-compile-air-obj-cli: missing --gc-size value");
            } else {
                xa_obj_cli_parse(tail(rest), map_put(opts, "gc-size", head(rest)))
            }
        } else if (a == "--lib") {
            xa_obj_cli_parse(rest, map_put(opts, "lib", true))
        } else if (a == "--lib-prefix") {
            xa_obj_cli_parse(tail(rest), map_put(opts, "lib-prefix", head(rest)))
        } else if (a == "--emit-header") {
            xa_obj_cli_parse(tail(rest), map_put(opts, "emit-header", head(rest)))
        } else if (a == "--emit-modulemap") {
            xa_obj_cli_parse(tail(rest), map_put(opts, "emit-modulemap", head(rest)))
        } else if (a == "--minos") {
            xa_obj_cli_parse(tail(rest), map_put(opts, "minos", head(rest)))
        } else if (a == "--sdk-version") {
            xa_obj_cli_parse(tail(rest), map_put(opts, "sdk-version", head(rest)))
        } else if (a == "-O1") {
            xa_obj_cli_parse(rest, map_put(opts, "o2", None))
        } else if (a == "-O2") {
            xa_obj_cli_parse(rest, map_put(opts, "o2", true))
        } else if (a == "--caps") {
            xa_obj_cli_parse(tail(rest), map_put(opts, "caps", head(rest)))
        } else if (a == "--no-typecheck") {
            xa_obj_cli_parse(rest, map_put(opts, "tc", true))
        } else if (a == "--strict-types") {
            xa_obj_cli_parse(rest, map_put(opts, "tc", sym("strict")))
        } else if (a == "--shake") {
            xa_obj_cli_parse(rest, map_put(opts, "shake", true))
        } else if (a == "--no-shake") {
            xa_obj_cli_parse(rest, map_put(opts, "shake", None))
        } else if (a == "--check-contracts") {
            xa_obj_cli_parse(rest, map_put(opts, "contracts", true))
        } else if (a == "--eval-host") {
            xa_obj_cli_parse(rest, map_put(opts, "eval-host", true))
        } else if ((a == "--a64-lse") || (a == "--no-a64-lse")) {
            xa_obj_cli_parse(rest, map_put(opts, "a64-lse", (a == "--a64-lse")))
        } else if (a == "--file") {
            xa_obj_cli_parse(tail(rest), map_put(opts, "file", head(rest)))
        } else if (a == "--aln-manifest") {
            xa_obj_cli_parse(tail(rest), map_put(opts, "manifest", head(rest)))
        } else {
            xa_dwarf_obj_cli_opt(a, rest, opts)
        }
    }
}

/// Validate the decimal size and apply the native startup minimum and page rounding.
pub fn xa_obj_main_nursery_bytes(raw: Val) -> Val {
    if raw.is_none() {
        4194304
    } else {
        let n = raw.len();
        let s = (if (n <= 18) { concat(raw, ":") } else { ":" });
        let v = xa_parse_uint_until(s, 0, s.len(), 58, 0, None);
        if (v.is_none() || (v > 4294967296) || (!(string_find(raw, ":", 0) == -1))) {
            panic!("{}", "--gc-size expects a decimal integer from 0 to 4294967296");
        } else {
            let bounded = (if (v < 65536) { 65536 } else { (if (v > 1073741824) { 1073741824 } else { v }) });
            (al_wrap((bounded + 4095)) & -4096)
        }
    }
}

/// Target-aware --gc-size nursery for an object's process entry point: xa-obj-main-nursery-bytes, rounded up to the
/// 16 KiB page of Apple Silicon (Darwin / iOS arm64) so the nursery ends on a page boundary there (the 1 GiB cap and
/// the 4 MiB default are already 16 KiB multiples).
pub fn xa_obj_main_nursery_bytes_td(raw: Val, td: Val) -> Val {
    let nb = xa_obj_main_nursery_bytes(raw);
    if (pairp(td) && al_truthy(&(xa_tgt_apple_p(td)))) {
        (al_wrap((nb + 16383)) & -16384)
    } else {
        nb
    }
}

/// 0-arg CLI entrypoint invoked via `alien-compiler --call xa-compile-air-obj-cli -- ...`.
// !caps: (!io !fs !try !jit)
pub fn xa_compile_air_obj_cli() -> Val {
    let av = xa_obj_cli_after_dd(sys_argv());
    let defaults = map_put(map_put(map_put(map_put(HashMap::new(), "target", "x86-64-linux"), "caps", "all"), "shake", true), "lib-prefix", "");
    let opts = xa_obj_cli_parse(av, defaults);
    let out_obj = opts.get("out-obj");
    let _ochk = if (stringp(out_obj) && (out_obj.len() > 0)) {
        true
    } else {
        panic!("{}", "xa-compile-air-obj-cli: missing --out-obj <path.o>")
    };
    let man = opts.get("manifest");
    let fpath = opts.get("file");
    let paths = (if (stringp(man) && (man.len() > 0)) { xa_obj_split_lines_loop(read_file(man), 0, read_file(man).len(), "", None) } else { (if (stringp(fpath) && (fpath.len() > 0)) { vec![fpath] } else { panic!("{}", "xa-compile-air-obj-cli: missing --file or --aln-manifest") }) });
    let forms = xa_obj_read_forms_loop(paths, None);
    let td = xa_tgt_lookup(opts.get("target"));
    let lib_p = (!opts.get("lib").is_none());
    let lib_pfx = opts.get("lib-prefix");
    let hdr = opts.get("emit-header");
    let modmap = opts.get("emit-modulemap");
    let minos = opts.get("minos");
    let sdk = opts.get("sdk-version");
    let caps = opts.get("caps");
    let shk = (!opts.get("shake").is_none());
    let o2 = (!opts.get("o2").is_none());
    let contracts = (!opts.get("contracts").is_none());
    let tc_mode = opts.get("tc");
    let nursery_bytes = xa_obj_main_nursery_bytes_td(opts.get("gc-size"), td);
    xa_compile_air_obj_opts_stash(forms, td, out_obj, lib_p, lib_pfx, hdr, modmap, minos, sdk, caps, shk, o2, contracts, tc_mode, nursery_bytes, (!opts.get("eval-host").is_none()));
    xa_dwarf_obj_cli_post(opts, out_obj)
}

/// The first cell of `symalist` (or nil) whose entry name is a string with length bit set in `lmask` (lengths of 60
/// and more always pass), see `xa-jit-sym-len-mask`. A call-free loop (one tag and one length test per entry, no string
/// comparison or hashing) that walks the ~1,170-entry runtime alist in registers; it takes `(car (car cell))` of every
/// cell it passes, so a malformed alist raises exactly where a name-comparing walk would.
// local
fn xa_jit_sym_skip(symalist: Val, lmask: Val) -> Val {
    if symalist.is_none() {
        None
    } else {
        let nm = head(head(symalist));
        if (stringp(nm) &&
            al_truthy(&({
                let n = nm.len();
                ((n >= 60) || (!((lmask & al_wrap((1 << (n & 63)))) == 0)))
            }))) {
            symalist
        } else {
            xa_jit_sym_skip(tail(symalist), lmask)
        }
    }
}

/// Bit `n` of the result is set for every name length `n` < 60 in `names`; -1 (every bit) once a name is 60 bytes or
/// longer, so `xa-jit-sym-skip` can rule out an alist entry by its length alone without missing a needed name.
// local
fn xa_jit_sym_len_mask(names: Val, mask: Val) -> Val {
    if names.is_none() {
        mask
    } else if (mask < 0) {
        mask
    } else {
        let n = head(names).len();
        xa_jit_sym_len_mask(tail(names), (if (n < 60) { (mask | al_wrap((1 << (n & 63)))) } else { -1 }))
    }
}

/// Bind the host symbols in `need` to their `rt_jit_symtab` addresses in one walk over `symalist`, inserting exactly
/// what `xa-be-x64-jit-ext-need` inserts in the same order (only names in `need`; a later duplicate wins), so the
/// external table and the linked bytes are identical. `xa-jit-sym-skip` passes over every entry whose name length bit
/// is clear in `lmask` (`xa-jit-sym-len-mask` of the needed names) without hashing its name: a unit typically needs a
/// handful of the ~1,170 host symbols, so only the few same-length names reach the string-keyed `need` probe.
// local
fn xa_jit_ext_bind(symalist: Val, need: Val, lmask: Val, tbl: Val) -> Val {
    let c = xa_jit_sym_skip(symalist, lmask);
    if c.is_none() {
        tbl
    } else {
        let ent = head(c);
        let nm = head(ent);
        xa_jit_ext_bind(tail(c), need, lmask, (if need.contains_key(nm) { map_put(tbl, nm, tail(ent)) } else { tbl }))
    }
}

/// The external table of a unit needing the host symbols in `need` (empty when it needs none).
pub fn xa_jit_ext_table(symalist: Val, need: Val) -> Val {
    if (need.len() == 0) {
        HashMap::new()
    } else {
        xa_jit_ext_bind(symalist, need, xa_jit_sym_len_mask(map_keys(need), 0), HashMap::new())
    }
}

/// `xa-be-x64-emit-jit` (keep the two in step) with the host-symbol table bound by `xa-jit-ext-table`: links user, init
/// and top-level IR plus data into a W^X JIT package at `jitvbase` (user functions precede `xa_init_program`, top-level
/// code and far veneers follow it). The table holds only the externals the unit references (per call, nothing shared
/// or stale across threads or units) and doubles as the assembler seed, so the package is byte-identical to the
/// backend entry's (`xa-compile-air-x64-to-jit`).
pub fn xa_jit_x64_emit(u_irs: Val, init_ir: Val, top_irs: Val, udata: Val, symalist: Val, jitvbase: Val) -> Val {
    let u_n = xa_be_x64_jit_norm_irs(u_irs, None);
    let init_n = xa_norm_insts(init_ir);
    let top_n = xa_be_x64_jit_norm_irs(top_irs, None);
    let udata_n = xa_norm_insts(udata);
    let local_lbls = {
        let __th_1 = HashMap::new();
        let __th_2 = xa_be_x64_jit_collect_irs_lbls(u_n, __th_1);
        let __th_3 = xa_be_x64_jit_collect_lbls(init_n, __th_2);
        let __th_4 = xa_be_x64_jit_collect_irs_lbls(top_n, __th_3);
        xa_be_x64_jit_collect_lbls(udata_n, __th_4)
    };
    let need = {
        let __th_1 = HashMap::new();
        let __th_2 = xa_be_x64_jit_need_irs(u_n, local_lbls, __th_1);
        let __th_3 = xa_be_x64_jit_need_lbls(init_n, local_lbls, __th_2);
        let __th_4 = xa_be_x64_jit_need_irs(top_n, local_lbls, __th_3);
        xa_be_x64_jit_need_lbls(udata_n, local_lbls, __th_4)
    };
    let ext_tbl = xa_jit_ext_table(symalist, need);
    let jc = vec![local_lbls, ext_tbl, jitvbase];
    let sst0 = xa_stream_new(0, ext_tbl);
    let r1 = xa_be_x64_jit_stream_irs(u_n, jc, 0, HashMap::new(), None, sst0);
    let r2 = xa_be_x64_jit_stream_irs(vec![init_n], jc, nth(1, r1), nth(2, r1), nth(3, r1), nth(0, r1));
    let r3 = xa_be_x64_jit_stream_irs(top_n, jc, nth(1, r2), nth(2, r2), nth(3, r2), nth(0, r2));
    let ven_rev = nth(3, r3);
    let sst4 = if ven_rev.is_none() {
        nth(0, r3)
    } else {
        xa_stream_add_ir(reverse(ven_rev), jitvbase, nth(0, r3))
    };
    xa_stream_finish_jit(sst4, xa_be_x64_jit_rewrite_data(udata_n, local_lbls, ext_tbl, None), jitvbase)
}

/// `xa-be-x64-compile-jit-from-cmod` (keep the two in step) linked by `xa-jit-x64-emit`: lowers a prepared cmod through
/// AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for sandboxes) to x86-64 and links a W^X
/// JIT package; the top-level function and its lifted lambdas are split past `xa_init_program` like the AOT layout.
pub fn xa_jit_x64_from_cmod(cmod0: Val, symalist: Val, jitvbase: Val) -> Val {
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["jit", true, None]);
    let hmod = (if al_truthy(&(xa_air_err_p(lr))) { panic!("{}", tail(lr)) } else { tail(lr) });
    let hfuncs0 = xa_air_mod_funcs(hmod);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0);
    let cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0);
    let data_map = xa_air_build_data_map_loop(xa_air_mod_data(hmod), HashMap::new());
    let sb = (!xa_cmod_sandbox_p(cmod0b).is_none());
    let lmod = if al_truthy(&(sb)) {
        xa_air_opt_verify_hmod(true, hmod)
    } else {
        xa_air_opt_compile_hmod(None, hmod)
    };
    let target = xa_air_ra_target_x64();
    let f_sp = xa_air_split_top_fn(xa_air_mod_funcs(lmod), top_fn, xa_cmod_xcmfuns(cmod0b), None, None);
    let upr = xa_be_x64_jit_compile_irs(
        head(f_sp),
        fn_lbl_map,
        data_map,
        cmod0b,
        sb,
        sb,
        (!al_truthy(&(sb))),
        target,
        None
    );
    let tpr = xa_be_x64_jit_compile_irs(tail(f_sp), fn_lbl_map, data_map, tail(upr), sb, sb, None, target, None);
    let ipr = xa_be_x64_jit_init_program_ir(tail(tpr), top_fn, fn_lbl_map);
    xa_jit_x64_emit(head(upr), tail(ipr), head(tpr), xa_build_user_data(head(ipr)), symalist, jitvbase)
}

/// x86-64 W^X JIT compile of raw forms (the backend's whole-program JIT front end, then `xa-jit-x64-from-cmod`).
// !caps: (!jit !io !try)
pub fn xa_jit_x64_compile(forms: Val, symalist: Val, jitvbase: Val) -> Val {
    xa_jit_x64_from_cmod(head(xa_be_x64_jit_frontend(forms)), symalist, jitvbase)
}

/// Front end of the overlapped demand compile from the prepared forms `mforms` through the function-caps check: scan,
/// `&rest` lowering, export uniqueness and function caps, the steps `xa-be-x64-jit-frontend` runs between its stdlib
/// prelude and its uniqueness check (keep the two in step; the canonical fallback calls that front end itself).
// !caps: (!jit !io !try)
pub fn xa_jit_aln_fe_mod(mforms: Val) -> Val {
    let no_tc = xa_cli_no_typecheck_p();
    let strict_tc = xa_cli_strict_types_p();
    let mod0a = xa_cmod_new();
    let mod0 = if (al_truthy(&(no_tc)) || al_truthy(&(strict_tc))) {
        xa_cmod_set_o2(mod0a, vec![None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
    } else {
        mod0a
    };
    let mod1 = xa_rstl_lower_cmod(xa_scan_top_loop_pre(mforms, mod0));
    xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), None)
}

/// `xa-prep-forms-with` of the user-macro-expanded forms for the overlapped compile, returning `(forms . rchk)`. With
/// the stdlib embedded it runs unchanged (`rchk` nil). Otherwise the passes of `xa-prep-forms-opts` run (keep the two
/// in step) without its final reserved-name check, which parses the embedded stdlib; `rchk` (`(uforms . forms)`)
/// hands that check to the overlapped wave, where `xa-jit-aln-chk-prep` reruns the canonical prelude.
pub fn xa_jit_aln_prep_fast(uforms: Val, embed: Val, pm: Val) -> Val {
    if al_truthy(&(embed)) {
        cons(xa_mod_localize_gen_privs(xa_prep_forms_with(uforms, true), pm), None)
    } else {
        let flags = xa_fe_scan_forms_opts(uforms, None);
        let forms = (if (!((flags & 1) == 0)) { xa_nvl_forms(uforms) } else { uforms });
        let hasmod = (!((flags & 2) == 0));
        let modded = (if al_truthy(&(hasmod)) { xa_expand_modules(forms) } else { forms });
        let expanded0 = (if al_truthy(&(hasmod)) { xa_expand_macros(modded) } else { (if (!((flags & 4) == 0)) { xa_expand_macros_body(modded, 0) } else { (if al_truthy(&(xa_tr_needs_p(modded))) { xa_expand_macros_body(modded, 0) } else { modded }) }) });
        let expanded = xa_mod_localize_gen_privs(expanded0, pm);
        cons(expanded, vec![uforms, expanded, pm])
    }
}

/// Deferred half of `xa-jit-aln-prep-fast` (nil: nothing pending): the canonical `xa-prep-forms-with`, reserved-name
/// check included, must reproduce the fast prelude's forms. A reserved name, or any drift between the two preludes,
/// raises and sends the compile down the canonical order; returns t.
pub fn xa_jit_aln_chk_prep(rchk: Val) -> Val {
    if rchk.is_none() {
        true
    } else if (xa_mod_localize_gen_privs(xa_prep_forms_with(nth(0, rchk), None), nth(2, rchk)) == nth(1, rchk)) {
        true
    } else {
        panic!("{}", "xa-jit-aln: the fast stdlib prelude differs from xa-prep-forms-with");
    }
}

/// Canonical demand compile of a checked module: the whole program `full` goes through the same AIR lowering call the
/// whole-program compile makes when the shake drops anything, so every lowering diagnostic fires in code that never
/// runs. A unit with FFI declarations, or whose lowered module `xa-jit-aln-whole-p` flags (codegen, link or init
/// failures the shaken compile would skip), takes the whole-program compile; otherwise only the functions that `entry`
/// and the top-level forms reach are lowered for codegen, optimized, register-allocated and JIT-compiled.
pub fn xa_jit_aln_canon(full: Val, uforms: Val, symalist: Val, jitvbase: Val, entry: Val) -> Val {
    let kept = xa_jit_aln_demand_shake(full, uforms, entry);
    if (xa_list_len(xa_cmod_xcmfunord(kept)) == xa_list_len(xa_cmod_xcmfunord(full))) {
        xa_jit_x64_from_cmod(kept, symalist, jitvbase)
    } else if al_truthy(&(xa_jit_aln_ffi_p(full))) {
        xa_jit_x64_from_cmod(full, symalist, jitvbase)
    } else if al_eq(xa_jit_aln_diag(full, symalist), sym("whole")) {
        xa_jit_x64_from_cmod(full, symalist, jitvbase)
    } else {
        xa_jit_x64_from_cmod(kept, symalist, jitvbase)
    }
}

/// Diagnostics half of a demand compile: lower the whole checked module with the whole-program compile's AIR lowering
/// call (raising the same lowering diagnostics) and report `whole` when `xa-jit-aln-whole-p` finds a codegen, link or
/// init failure the shaken compile would skip, else `kept`.
pub fn xa_jit_aln_diag(full: Val, symalist: Val) -> Val {
    let lr = xa_air_l_lower_mod_cmod_opts(
        full,
        xa_air_pick_top_fn(xa_cmod_xcmfuns(full), 0),
        vec!["jit", true, None]
    );
    let hmod = (if al_truthy(&(xa_air_err_p(lr))) { panic!("{}", tail(lr)) } else { tail(lr) });
    if al_truthy(&(xa_jit_aln_whole_p(hmod, symalist))) {
        sym("whole")
    } else {
        sym("kept")
    }
}

/// `xa-jit-aln-whole-p` evidence of one slice of a module's scanned definitions, lowered exactly as
/// `xa-air-l-lower-mod-cmod-opts` lowers them (the module's resolved signatures `fn-sigs`, FFI callback table `cbt`
/// and options, fresh lowering state) and raising its first lowering error: the slice's `call.rt` target set (nil on
/// an FFI call) consed with whether every data item it produced builds at JIT init.
pub fn xa_jit_aln_diag_chunk(defs: Val, fn_sigs: Val, cbt: Val, pure_clo: Val, top_fn: Val) -> Val {
    if defs.is_none() {
        cons(HashMap::new(), true)
    } else {
        let st0 = xa_air_l_mk_st(fn_sigs, cbt, None, 0);
        let st0a = xa_air_l_st_set_opts(st0, pure_clo, None, None, top_fn);
        let lr = xa_air_l_lower_defs_loop(defs, st0a, None);
        if al_truthy(&(xa_air_err_p(lr))) {
            panic!("{}", tail(lr));
        } else {
            cons(xa_jit_aln_scan_fns(head(tail(lr)), HashMap::new()), xa_jit_aln_data_ok_p(tail(tail(lr))))
        }
    }
}

/// Add every key of the `call.rt` target set `m` to `acc`.
pub fn xa_jit_aln_need_union(ks: Val, m: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xa_jit_aln_need_union(tail(ks), m, map_put(acc, head(ks), true))
    }
}

/// `xa-jit-aln-whole-p` over the per-slice evidence `rs` of `xa-jit-aln-diag-chunk`: t on an FFI call, on data the init
/// could reject, or when the slices' `call.rt` targets are not all bound in `symalist`.
pub fn xa_jit_aln_diag_whole_p(rs: Val, symalist: Val, need: Val) -> Val {
    if rs.is_none() {
        if (need.len() == 0) {
            None
        } else {
            (!((xa_jit_ext_table(symalist, need)).len() == need.len()))
        }
    } else if head(head(rs)).is_none() {
        true
    } else if (!al_truthy(&(tail(head(rs))))) {
        true
    } else {
        xa_jit_aln_diag_whole_p(tail(rs), symalist, xa_jit_aln_need_union(map_keys(head(head(rs))), head(head(rs)), need))
    }
}

/// Parallel `xa-jit-aln-diag` of the overlapped demand compile: the whole-program AIR scan of `full` (closed-world
/// analysis and resolved signatures, raising its diagnostics), then its definitions lowered as four LPT-balanced slices
/// in one nested `par-let`, each returning only the small `xa-jit-aln-whole-p` evidence (no lowered CFG crosses
/// threads). Lowering a definition depends only on the scan result, so a slice raises exactly the errors the
/// sequential lowering raises for its definitions (the AOT build lowers whole programs the same way); the effect
/// fixpoint that follows lowering only rewrites effect masks, which no part of the verdict reads.
pub fn xa_jit_aln_diag_par(full: Val, symalist: Val) -> Val {
    let op = xa_air_l_cmod_parse_opts(vec!["jit", true, None]);
    let pure_clo = xa_air_l_cmod_pure_clo_p(full, nth(1, op));
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(full), 0);
    let sr = xa_air_l_scan_cmod(full, top_fn, nth(2, op));
    if al_truthy(&(xa_air_err_p(sr))) {
        panic!("{}", tail(sr));
    } else {
        let fn_sigs = nth(0, tail(sr));
        let cbt = xa_air_l_cb_data_tbl(xa_ffi_collect_callback_map(full));
        let ch = xa_air_lpt_partition(xa_air_weight_defs_loop(nth(1, tail(sr)), None), 4);
        let rs = {
            // par-let
            let r0 = xa_jit_aln_diag_chunk(nth(0, ch), fn_sigs, cbt, pure_clo, top_fn);
            let r1 = xa_jit_aln_diag_chunk(nth(1, ch), fn_sigs, cbt, pure_clo, top_fn);
            let r2 = xa_jit_aln_diag_chunk(nth(2, ch), fn_sigs, cbt, pure_clo, top_fn);
            let r3 = xa_jit_aln_diag_chunk(nth(3, ch), fn_sigs, cbt, pure_clo, top_fn);
            vec![r0, r1, r2, r3]
        };
        if al_truthy(&(xa_jit_aln_diag_whole_p(rs, symalist, HashMap::new()))) {
            sym("whole")
        } else {
            sym("kept")
        }
    }
}

/// Deferred uniqueness check of the overlapped demand compile: `xa-check-unique-mod` validates and hands back its
/// module unchanged, which this re-verifies (a check that rewrote its module raises here, so the compile falls back
/// to the canonical order); returns t.
pub fn xa_jit_aln_chk_unique(mod_: Val) -> Val {
    if al_eq(xa_check_unique_mod(mod_), mod_) {
        true
    } else {
        panic!("{}", "xa-jit-aln: the uniqueness check changed its module");
    }
}

/// `xa-jit-x64-from-cmod` of `mod` overlapped with the deferred prelude, uniqueness and generic type checks:
/// inside one `par-let` when `mod` compiles sequentially anyway, else after them on the calling thread (see
/// `xa-jit-aln-par-min`).
pub fn xa_jit_aln_checked_compile(rchk: Val, mod1c: Val, gchk: Val, mod_: Val, symalist: Val, jitvbase: Val) -> Val {
    if (xa_list_len(xa_cmod_xcmfunord(mod_)) >= xa_jit_aln_par_min()) {
        let _c = {
            // par-let
            let cr = xa_jit_aln_chk_prep(rchk);
            let cu = xa_jit_aln_chk_unique(mod1c);
            let cg = xa_air_run_deferred_chk(gchk);
            (if al_truthy(&(cr)) { (if al_truthy(&(cu)) { cg } else { None }) } else { None })
        };
        xa_jit_x64_from_cmod(mod_, symalist, jitvbase)
    } else {
        // par-let
        let cr = xa_jit_aln_chk_prep(rchk);
        let cu = xa_jit_aln_chk_unique(mod1c);
        let cg = xa_air_run_deferred_chk(gchk);
        let p = xa_jit_x64_from_cmod(mod_, symalist, jitvbase);
        p
    }
}

/// Unquoted AST weight of the functions `names` of a module (`funs` records, see `xa-air-expr-weight-loop`), added to
/// `acc` and capped near `lim`.
pub fn xa_jit_aln_mod_weight(names: Val, funs: Val, acc: Val, lim: Val) -> Val {
    if (names.is_none() || (acc >= lim)) {
        acc
    } else {
        let hit = xa_sb_get(head(names), funs);
        xa_jit_aln_mod_weight(tail(names), funs, (if hit.is_none() { acc } else { xa_air_expr_weight_loop(vec![nth(3, tail(hit))], acc, lim) }), lim)
    }
}

/// True when a checked demand module is large enough for the overlapped wave to pay for entering the worker pool
/// (thread start-up, the shared-heap publication GC): 8192 weight units of whole-program diagnostics lowering, or 2048
/// when the generic type checker (`gchk`, typically the embedded stdlib's typed helpers) rides along. Smaller units
/// stay single-threaded.
pub fn xa_jit_aln_overlap_worth_p(full: Val, gchk: Val) -> Val {
    let w = xa_jit_aln_mod_weight(xa_cmod_xcmfunord(full), xa_cmod_xcmfuns(full), 0, 8192);
    ((w >= 8192) || ((!gchk.is_none()) && (w >= 2048)))
}

/// Overlapped demand compile from the user-macro-expanded forms: the same front end and decisions as the canonical
/// order (`xa-be-x64-jit-frontend`, `xa-jit-aln-canon`) on the same module, with the validation-only checks (the
/// prelude's reserved-name check, uniqueness, and the generic type checker handed back by
/// `xa-infer-types-mod-core`) deferred into one `par-let` wave together with the parallel whole-program diagnostics
/// lowering and the speculative compile of the kept functions; a compile that turns out to need the whole program
/// recompiles it afterwards. Every check runs before a package is returned and deferring changes no module, so the
/// package equals the canonical one; any raise sends `xa-jit-aln-compile-x64` down the canonical order instead.
// !caps: (!jit !io !try)
pub fn xa_jit_aln_overlap(uforms: Val, embed: Val, symalist: Val, jitvbase: Val, entry: Val, pm: Val) -> Val {
    let pr = xa_jit_aln_prep_fast(uforms, embed, pm);
    let rchk = tail(pr);
    let mod1c = xa_jit_aln_fe_mod(head(pr));
    let tr = xa_infer_types_mod_core(xa_infer_fixparams(xa_shake_mod(mod1c, None)), true, true, true);
    let full = head(tr);
    let gchk = tail(tr);
    let kept = xa_jit_aln_demand_shake(full, uforms, entry);
    let nk = xa_list_len(xa_cmod_xcmfunord(kept));
    if (!(al_truthy(&(xa_jit_aln_overlap_worth_p(full, gchk))))) {
        let _r = xa_jit_aln_chk_prep(rchk);
        let _u = xa_jit_aln_chk_unique(mod1c);
        let _g = xa_air_run_deferred_chk(gchk);
        xa_jit_aln_canon(full, uforms, symalist, jitvbase, entry)
    } else if (nk == xa_list_len(xa_cmod_xcmfunord(full))) {
        xa_jit_aln_checked_compile(rchk, mod1c, gchk, kept, symalist, jitvbase)
    } else if al_truthy(&(xa_jit_aln_ffi_p(full))) {
        xa_jit_aln_checked_compile(rchk, mod1c, gchk, full, symalist, jitvbase)
    } else if (nk >= xa_jit_aln_par_min()) {
        let d = {
            // par-let
            let cr = xa_jit_aln_chk_prep(rchk);
            let cu = xa_jit_aln_chk_unique(mod1c);
            let cg = xa_air_run_deferred_chk(gchk);
            let w = xa_jit_aln_diag_par(full, symalist);
            w
        };
        xa_jit_x64_from_cmod((if al_eq(d, sym("whole")) { full } else { kept }), symalist, jitvbase)
    } else {
        let r = {
            // par-let
            let cr = xa_jit_aln_chk_prep(rchk);
            let cu = xa_jit_aln_chk_unique(mod1c);
            let cg = xa_air_run_deferred_chk(gchk);
            let w = xa_jit_aln_diag_par(full, symalist);
            let p = xa_jit_x64_from_cmod(kept, symalist, jitvbase);
            cons(w, p)
        };
        if al_eq(head(r), sym("whole")) {
            xa_jit_x64_from_cmod(full, symalist, jitvbase)
        } else {
            tail(r)
        }
    }
}

/// Lowercase names of the functions an embedded-stdlib form list defines (the `(__xa_std_begin)` region that
/// `xa-prep-std-forms` prepends), so the macro scratch shake can tell stdlib definitions from user roots.
pub fn xa_umac_std_def_names(forms: Val, acc: Val) -> Val {
    if pairp(forms).is_none() {
        acc
    } else {
        let f = head(forms);
        let nm = if (pairp(f) &&
                symbolp(head(f)) &&
                pairp(tail(f)) &&
                al_truthy(&({
                    let hn = string_downcase(head(f).to_string());
                    ((hn == "def") || ((hn == "defun") || ((hn == "def-") || (hn == "defun-local"))))
                }))) {
            xa_def_hdr_name(nth(1, f))
        } else {
            None
        };
        xa_umac_std_def_names(tail(forms), (if ((!nm.is_none()) && symbolp(nm)) { xa_sb_put(nm.to_string(), true, acc) } else { acc }))
    }
}

/// Reachability roots of a macro scratch module: every function not defined by the embedded stdlib, in order.
pub fn xa_umac_scratch_roots(names: Val, stdset: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        xa_umac_scratch_roots(tail(names), stdset, (if al_truthy(&(xa_sb_has_p(head(names), stdset))) { acc } else { cons(head(names), acc) }))
    }
}

/// The defmacro expander's one-shot scratch sandbox (`xa-macro-scratch-caps`) compiles only what the walker and the
/// user macros reach: every non-stdlib function stays a root, plus the variadic `apply` guard and the AIR hook-mask
/// roots. The host runtime serves the runtime-to-stdlib hooks (`format-sexp`, `parse-lisp`, ...) from its own copies,
/// so unreferenced embedded-stdlib functions skip lowering, verification and codegen.
pub fn xa_umac_scratch_shake(mod_: Val, uforms: Val, stdforms: Val) -> Val {
    let stdset = xa_umac_std_def_names(stdforms, None);
    let hooks = cons(
        "xa-std-proper-list-p",
        xa_air_std_roots(true, xa_air_needed_hook_mask(uforms, None, None), xa_cmod_trace_fn(mod_))
    );
    let r0 = xa_shake_seed_names(hooks, xa_cmod_xcmfuns(mod_), None, None);
    xa_shake_mod_finish(mod_, xa_umac_scratch_roots(xa_cmod_xcmfunord(mod_), stdset, None), r0)
}

/// Fail-closed rejection for `xa-expand-module-private-macros-source`: callers treat any error (a non-zero exit) as
/// "fall back to whole-bundle expansion", so every unsupported or unprovable shape raises this one prefixed error.
pub fn xa_mpm_reject(why: Val) -> Val {
    panic!("{}", concat("NOT_PRIVATE_MODULE: ", why));
}

/// Lowercase head name of a list form, or "" for anything that is not a pair headed by a non-nil symbol.
pub fn xa_mpm_head(f: Val) -> Val {
    if (pairp(f) && symbolp(head(f)) && (!head(f).is_none())) {
        string_downcase(head(f).to_string())
    } else {
        ""
    }
}

/// Split a module body into `(headers . rest)`: `(import ...)` / `(export ...)` clauses and every other form, both in
/// source order; a nested `(module ...)` is rejected.
pub fn xa_mpm_split_body(body: Val, hdrs: Val, rest: Val) -> Val {
    if body.is_none() {
        cons(reverse(hdrs), reverse(rest))
    } else if pairp(body).is_none() {
        xa_mpm_reject("module body is not a proper list")
    } else {
        let f = head(body);
        let hn = xa_mpm_head(f);
        if (hn == "module") {
            xa_mpm_reject("nested (module ...) form")
        } else if ((hn == "import") || (hn == "export")) {
            xa_mpm_split_body(tail(body), cons(f, hdrs), rest)
        } else {
            xa_mpm_split_body(tail(body), hdrs, cons(f, rest))
        }
    }
}

/// AVL set of the lowercase names of the top-level `(defmacro name ...)` forms of a module body.
pub fn xa_mpm_macro_names(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if ((xa_mpm_head(f) == "defmacro") &&
            pairp(tail(f)) &&
            symbolp(nth(1, f)) &&
            (!(nth(1, f)).is_none())) {
            xa_mpm_macro_names(tail(forms), xa_avl_put(string_downcase((nth(1, f)).to_string()), true, acc))
        } else {
            xa_mpm_macro_names(tail(forms), acc)
        }
    }
}

/// Check the symbols of one `(export ...)` clause: `*` or a defined macro name would export a macro (rejected).
pub fn xa_mpm_chk_export_syms(syms: Val, mset: Val) -> Val {
    if syms.is_none() {
        true
    } else if pairp(syms).is_none() {
        xa_mpm_reject("malformed (export ...) clause")
    } else {
        let s = head(syms);
        if (symbolp(s) && (!s.is_none()) && (s.to_string() == "*")) {
            xa_mpm_reject("(export *) may export a macro")
        } else if (symbolp(s) &&
            (!s.is_none()) &&
            (!(xa_avl_get(string_downcase(s.to_string()), mset)).is_none())) {
            xa_mpm_reject(concat("exported defmacro ", string_downcase(s.to_string())))
        } else {
            xa_mpm_chk_export_syms(tail(syms), mset)
        }
    }
}

/// Validate the header clauses: no export may name a macro and every clause is a proper list naming its target;
/// imports are resolved (non-partially) against the supplied macro-free dependency modules.
pub fn xa_mpm_chk_headers(hdrs: Val, mset: Val) -> Val {
    if hdrs.is_none() {
        true
    } else {
        let f = head(hdrs);
        let hn = xa_mpm_head(f);
        if xa_proper_list_p(f).is_none() {
            xa_mpm_reject(concat("malformed (", concat(hn, " ...) clause")))
        } else if (hn == "export") {
            let _c = xa_mpm_chk_export_syms(tail(f), mset);
            xa_mpm_chk_headers(tail(hdrs), mset)
        } else if pairp(tail(f)).is_none() {
            xa_mpm_reject("malformed (import ...) clause")
        } else {
            xa_mpm_chk_headers(tail(hdrs), mset)
        }
    }
}

/// Exported names of the header `(export ...)` clauses, as an AVL set of lowercase strings.
pub fn xa_mpm_export_set(hdrs: Val, acc: Val) -> Val {
    if hdrs.is_none() {
        acc
    } else {
        let f = head(hdrs);
        if (xa_mpm_head(f) == "export") {
            xa_mpm_export_set(tail(hdrs), xa_mpm_put_syms(tail(f), acc))
        } else {
            xa_mpm_export_set(tail(hdrs), acc)
        }
    }
}

/// Add every non-nil symbol of a proper list to an AVL set of lowercase names.
pub fn xa_mpm_put_syms(syms: Val, acc: Val) -> Val {
    if pairp(syms).is_none() {
        acc
    } else {
        xa_mpm_put_syms(tail(syms), if (symbolp(head(syms)) && (!head(syms).is_none())) {
            xa_avl_put(string_downcase(head(syms).to_string()), true, acc)
        } else {
            acc
        })
    }
}

/// AVL set of the lowercase names every top-level def form of `forms` defines.
pub fn xa_mpm_def_names(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let nm = xa_umac_any_def_name(head(forms));
        xa_mpm_def_names(tail(forms), (if nm.is_none() { acc } else { xa_avl_put(nm, true, acc) }))
    }
}

/// Exported names defined before expansion that are missing afterwards (an exported helper must never be pruned).
pub fn xa_mpm_chk_exports_kept(names: Val, before: Val, after: Val) -> Val {
    if names.is_none() {
        true
    } else if ((!(xa_avl_get(head(names), before)).is_none()) && (xa_avl_get(head(names), after)).is_none()) {
        xa_mpm_reject(concat("expansion dropped exported definition ", head(names)))
    } else {
        xa_mpm_chk_exports_kept(tail(names), before, after)
    }
}

/// Reject any `(module ...)`, `(import ...)` or `(export ...)` form a macro expansion spliced into the module body.
pub fn xa_mpm_chk_no_decls(forms: Val) -> Val {
    if forms.is_none() {
        true
    } else {
        let hn = xa_mpm_head(head(forms));
        if ((hn == "module") || (hn == "import") || (hn == "export")) {
            xa_mpm_reject(concat("macro expansion emitted (", concat(hn, " ...)")))
        } else {
            xa_mpm_chk_no_decls(tail(forms))
        }
    }
}

/// Pre-expansion checks of an unflattened module body (the `xa-umac-prep-opts` checks minus flattening); returns
/// the first free gensym id.
pub fn xa_mpm_body_prep(body: Val) -> Val {
    let _chk = xa_check_no_internal_syms_only_opts(body, None);
    let _chkx = xa_umac_chk_no_xam_defs(body);
    let _clash = xa_umac_chk_fn_macro_clash(body, xa_umac_top_macro_names(body, None));
    let _tmc = xa_tr_chk_macro_collide(body, None);
    (xa_umac_max_mg_loop(vec![body], 0) + 1)
}

/// Post-expansion checks of the expanded module body (no spliced declarations, no internal ops), then dead private
/// macro-helper pruning.
pub fn xa_mpm_body_post(out0: Val, hset: Val) -> Val {
    let _dchk = xa_mpm_chk_no_decls(out0);
    let _ichk = xa_check_no_internal_ops_opts(out0, None);
    xa_umac_prune_dead_helpers(out0, hset)
}

/// Reference prep: the standard frontend's checks and full (non-partial) module flattening, so every import must
/// resolve to a supplied module; returns `(start-id . flattened-forms)`.
pub fn xa_mpm_flat_prep(forms: Val) -> Val {
    let _chk = xa_check_no_internal_syms_only_opts(forms, None);
    let _chkx = xa_umac_chk_no_xam_defs(forms);
    let _nchk = xa_mod_chk_nested_modimp(forms);
    let mforms = xa_expand_modules_if_opt(forms, None, None);
    let _pchk = xa_mod_enforce_privs(mforms);
    let _clash = xa_umac_chk_fn_macro_clash(mforms, xa_umac_top_macro_names(mforms, None));
    let _tmc = xa_tr_chk_macro_collide(mforms, None);
    cons((xa_umac_max_mg_loop(vec![mforms], 0) + 1), mforms)
}

/// Reference post: strip macro-time helper copies, enforce module privacy, check internal ops, prune dead helpers.
pub fn xa_mpm_flat_post(out0: Val, hset: Val) -> Val {
    let out1 = xa_mod_enforce_privs(xa_mh_strip(out0));
    let _ichk = xa_check_no_internal_ops_opts(out1, None);
    xa_umac_prune_dead_helpers(out1, hset)
}

/// Collect every lowercased symbol name appearing anywhere in `stk` into an AVL set.
pub fn xa_mpm_sym_set_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            xa_mpm_sym_set_loop(rem, xa_avl_put(string_downcase(x.to_string()), true, acc))
        } else if pairp(x) {
            xa_mpm_sym_set_loop(cons(head(x), cons(tail(x), rem)), acc)
        } else if vecp(x) {
            xa_mpm_sym_set_loop(xa_umac_push_vec(x, 0, x.len(), rem), acc)
        } else {
            xa_mpm_sym_set_loop(rem, acc)
        }
    }
}

/// Verify every symbol in a Wave >= 1 form list already appeared in `allowed`, is a gensym, is module-qualified, or
/// names an unshadowable syntax keyword; reject dynamically synthesized unqualified symbols before Wave >= 1 runs.
pub fn xa_mpm_chk_wave_syms_loop(stk: Val, allowed: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            let low = string_downcase(x.to_string());
            if ((!(xa_avl_get(low, allowed)).is_none()) ||
                (!xa_mpm_mg_span(low).is_none()) ||
                (string_find(low, "/", 0) >= 0) ||
                (low == "__xa_vec_lit") ||
                (low == "__xa_mod_top") ||
                (low == "progn") ||
                (low == "quote") ||
                (low == "quasiquote") ||
                (low == "unquote") ||
                (low == "unquote-splicing")) {
                xa_mpm_chk_wave_syms_loop(rem, allowed)
            } else {
                panic!("{}", concat("multi-wave macro synthesized new symbol ", low));
            }
        } else if pairp(x) {
            xa_mpm_chk_wave_syms_loop(cons(head(x), cons(tail(x), rem)), allowed)
        } else if vecp(x) {
            xa_mpm_chk_wave_syms_loop(xa_umac_push_vec(x, 0, x.len(), rem), allowed)
        } else {
            xa_mpm_chk_wave_syms_loop(rem, allowed)
        }
    }
}

/// Run the sandboxed macro waves over `forms` (sandbox batches cannot nest in `xa-try`, so the daemon-safe
/// `xa-umac-run-pass-try-mpm` guards only the host-side steps and rejects multi-wave dynamic symbol synthesis);
/// returns `(forms . hset)` or rejects.
// !caps: (!try !jit)
pub fn xa_mpm_run_waves(what: Val, forms: Val, start_id: Val) -> Val {
    let allowed = xa_mpm_sym_set_loop(vec![forms], None);
    let res = xa_umac_run_pass_try_mpm(forms, start_id, 0, None, xa_umac_total_fuel(), None, None, allowed);
    if al_truthy(&(head(res))) {
        tail(res)
    } else {
        xa_mpm_reject(concat(what, concat(": ", (if stringp(tail(res)) { tail(res) } else { format_sexp(tail(res)) }))))
    }
}

/// Flatten an already macro-free program exactly as a downstream build would (full non-partial flattening).
pub fn xa_mpm_flatten(forms: Val) -> Val {
    let _chk = xa_check_no_internal_ops(forms);
    let _nchk = xa_mod_chk_nested_modimp(forms);
    xa_mod_enforce_privs(xa_expand_modules_if_opt(forms, None, None))
}

/// Gensym id span of a (lowercased) symbol name: `(start . end)` of `__mg_<digits>` (end at the `_` after the digits),
/// or nil when the name carries no gensym.
pub fn xa_mpm_mg_span(s: Val) -> Val {
    let i = string_find(s, "__mg_", 0);
    if (i < 0) {
        None
    } else {
        let j = xa_mpm_digits_end(s, (i + 5), s.len());
        if ((j > (i + 5)) && (j < s.len()) && (al_at(s, j) == 95)) {
            cons(i, j)
        } else {
            None
        }
    }
}

/// Index of the first non-digit byte of `s` at or after `i`.
pub fn xa_mpm_digits_end(s: Val, i: Val, n: Val) -> Val {
    if ((i < n) && (al_at(s, i) >= 48) && (al_at(s, i) <= 57)) {
        xa_mpm_digits_end(s, (i + 1), n)
    } else {
        i
    }
}

/// Flatten an S-expression into canonical tokens (reversed), renumbering gensym ids by first occurrence so two
/// expansions that differ only in gensym numbering compare equal; `nid` counts the ids seen so far. Plain symbols
/// keep their exact case (tag "s") and renumbered gensyms use their own tag "g" so they never alias a literal name.
pub fn xa_mpm_canon_loop(stk: Val, acc: Val, idmap: Val, nid: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if x.is_none() {
            xa_mpm_canon_loop(rem, cons(cons("n", None), acc), idmap, nid)
        } else if symbolp(x) {
            let s = x.to_string();
            let sp = xa_mpm_mg_span(string_downcase(s));
            if sp.is_none() {
                xa_mpm_canon_loop(rem, cons(cons("s", s), acc), idmap, nid)
            } else {
                let id = (&s[(head(sp) + 5)..tail(sp)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let hit = xa_avl_get(id, idmap);
                let k = (if hit.is_none() { nid } else { tail(hit) });
                let cs = concat((&s[0..head(sp)] /* approximate: byte-string sub, panics off a UTF-8 boundary */), concat("__mg_c", concat(k.to_string(), (&s[tail(sp)..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))));
                xa_mpm_canon_loop(rem, cons(cons("g", cs), acc), (if hit.is_none() { xa_avl_put(id, k, idmap) } else { idmap }), (if hit.is_none() { (nid + 1) } else { nid }))
            }
        } else if pairp(x) {
            xa_mpm_canon_loop(cons(head(x), cons(tail(x), rem)), cons(cons("p", None), acc), idmap, nid)
        } else if vecp(x) {
            xa_mpm_canon_loop(xa_umac_push_vec(x, 0, x.len(), rem), cons(cons("v", x.len()), acc), idmap, nid)
        } else {
            xa_mpm_canon_loop(rem, cons(cons("a", x), acc), idmap, nid)
        }
    }
}

/// Compare two canonical token lists element by element (tag and payload `equal`).
pub fn xa_mpm_tokens_eq(as_: Val, bs: Val) -> Val {
    if (as_.is_none() && bs.is_none()) {
        true
    } else if (as_.is_none() || bs.is_none()) {
        None
    } else if ((head(head(as_)) == head(head(bs))) && (tail(head(as_)) == tail(head(bs)))) {
        xa_mpm_tokens_eq(tail(as_), tail(bs))
    } else {
        None
    }
}

/// True when two form lists are identical up to a consistent renumbering of gensym ids.
pub fn xa_mpm_alpha_eq(a: Val, b: Val) -> Val {
    xa_mpm_tokens_eq(xa_mpm_canon_loop(vec![a], None, None, 0), xa_mpm_canon_loop(vec![b], None, None, 0))
}

/// Unwrap an `xa-try` result vector, turning any failure into a fail-closed `NOT_PRIVATE_MODULE:` rejection.
pub fn xa_mpm_unwrap(what: Val, r: Val) -> Val {
    if (al_at(r, 0) == sym("ok")) {
        al_at(r, 1)
    } else {
        xa_mpm_reject(concat(what, concat(": ", (if stringp(al_at(r, 1)) { al_at(r, 1) } else { format_sexp(al_at(r, 1)) }))))
    }
}

/// Validate one module form's shape (proper list, valid module name); `what` names it in the rejection.
pub fn xa_mpm_chk_mod_shape(f: Val, what: Val) -> Val {
    if ((!(xa_mpm_head(f) == "module")) || xa_proper_list_p(f).is_none()) {
        xa_mpm_reject(concat(what, " must be a (module ...) form"))
    } else if (pairp(tail(f)).is_none() ||
        (symbolp(nth(1, f))).is_none() ||
        (nth(1, f)).is_none() ||
        (xa_mod_valid_name_p(string_downcase((nth(1, f)).to_string()))).is_none()) {
        xa_mpm_reject(concat("invalid module name in ", what))
    } else {
        true
    }
}

/// Validate the dependency modules preceding the target: each is a well-formed `(module ...)` with no `defmacro`
/// and no nested module, so it expands identically in the reference and the module-preserving pipelines.
pub fn xa_mpm_chk_deps(deps: Val) -> Val {
    if tail(deps).is_none() {
        true
    } else {
        let d = head(deps);
        let _s = xa_mpm_chk_mod_shape(d, "dependency");
        let _m = if al_truthy(&(xa_umac_has_defmacro_p(vec![d]))) {
            xa_mpm_reject(concat("dependency module ", concat(string_downcase((nth(1, d)).to_string()), " defines a defmacro")))
        } else {
            true
        };
        let _n = xa_mpm_split_body(tail(tail(d)), None, None);
        xa_mpm_chk_deps(tail(deps))
    }
}

/// All but the last element of a non-empty proper list, in order.
pub fn xa_mpm_butlast(xs: Val, acc: Val) -> Val {
    if tail(xs).is_none() {
        reverse(acc)
    } else {
        xa_mpm_butlast(tail(xs), cons(head(xs), acc))
    }
}

/// Last element of a non-empty proper list.
pub fn xa_mpm_last(xs: Val) -> Val {
    if tail(xs).is_none() {
        head(xs)
    } else {
        xa_mpm_last(tail(xs))
    }
}

/// Expand only the private `defmacro`s of the last module of `(dep_1 ... dep_k target)` while keeping its
/// `(module M (import ...) (export ...) ...)` wrapper, so a library module can be pre-expanded and cached
/// independently of its importers. The `dep_i` are macro-free modules the target may import; every import must
/// resolve against them (full non-partial flattening). Fails closed with `NOT_PRIVATE_MODULE: <reason>` unless the
/// target exports no macro and the printed target, read back, prefixed with the deps and flattened, matches the
/// standard flatten-then-expand frontend over the whole program up to gensym numbering. Returns only the target text.
// !caps: (!try !jit)
pub fn xa_expand_module_private_macros_source(forms0: Val) -> Val {
    if (pairp(forms0).is_none() || xa_proper_list_p(forms0).is_none()) {
        xa_mpm_reject("input must be a non-empty list of (module ...) forms ending in exactly one target module")
    } else {
        let _d = xa_mpm_chk_deps(forms0);
        let _t = xa_mpm_chk_mod_shape(xa_mpm_last(forms0), "target");
        let forms = xa_mpm_unwrap("reader", xa_try(
            (|| {
                xa_norm_vec_lits(forms0)
            })
        ));
        let deps = xa_mpm_butlast(forms, None);
        let mf = xa_mpm_last(forms);
        let mname = nth(1, mf);
        let sp = xa_mpm_split_body(tail(tail(mf)), None, None);
        let hdrs = head(sp);
        let body = tail(sp);
        let mset = xa_mpm_macro_names(body, None);
        if mset.is_none() {
            xa_mpm_reject("module defines no defmacro")
        } else {
            let _h = xa_mpm_chk_headers(hdrs, mset);
            let rprep = xa_mpm_unwrap("reference expansion", xa_try(
                (|| {
                    xa_mpm_flat_prep(forms)
                })
            ));
            let rres = xa_mpm_run_waves("reference expansion", tail(rprep), head(rprep));
            let ref_ = xa_mpm_unwrap("reference expansion", xa_try(
                (|| {
                    xa_mpm_flat_post(head(rres), tail(rres))
                })
            ));
            let bstart = xa_mpm_unwrap("private expansion", xa_try(
                (|| {
                    xa_mpm_body_prep(body)
                })
            ));
            let bres = xa_mpm_run_waves("private expansion", body, bstart);
            let ebody = xa_mpm_unwrap("private expansion", xa_try(
                (|| {
                    xa_mpm_body_post(head(bres), tail(bres))
                })
            ));
            let exps = xa_mpm_export_set(hdrs, None);
            let _k = xa_mpm_chk_exports_kept(xa_avl_keys_stk(vec![exps], None), xa_mpm_def_names(body, None), xa_mpm_def_names(ebody, None));
            let _sv = if (al_truthy(&(xa_esq_loop(ebody, HashMap::new()))) ||
                    al_truthy(&(xa_esq_loop(ref_, HashMap::new())))) {
                xa_mpm_reject("macro expansion shares a vector literal")
            } else {
                true
            };
            let out = cons(sym("module"), cons(mname, xa_append_fast(hdrs, ebody)));
            let txt = xa_mpm_unwrap("format", xa_try(
                (|| {
                    xa_fmt_src_prog_loop(vec![out], None, xa_std_lparen(), xa_std_rparen())
                })
            ));
            let back = xa_mpm_unwrap("re-read", xa_try(
                (|| {
                    xa_norm_vec_lits(xa_std_parse_lisp(txt))
                })
            ));
            let _one = if (pairp(back) && tail(back).is_none()) {
                true
            } else {
                xa_mpm_reject("re-read yielded more than one form")
            };
            let chk = xa_mpm_unwrap("re-flatten", xa_try(
                (|| {
                    xa_mpm_flatten(xa_append_fast(deps, back))
                })
            ));
            if al_truthy(&(xa_mpm_alpha_eq(xa_norm_vec_lits(ref_), xa_norm_vec_lits(chk)))) {
                txt
            } else {
                xa_mpm_reject("module-preserving expansion differs from the flattened reference expansion")
            }
        }
    }
}

