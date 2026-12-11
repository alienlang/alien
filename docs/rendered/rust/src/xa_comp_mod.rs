// [Alien pure view (rust) | 248 fns, 0 structs | 16 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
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

/// Return `cflags` with slot 6 (`no-tc`) and slot 8 (`strict-tc`) set, preserving slots 0..5, slot 7 (`pend`), slot 9 (`mt-opts`), slot 10 (`acr-preempt`), and slot 11.
pub fn xa_cflags_with_tc(cflags: Val, no_tc: Val, strict_tc: Val) -> Val {
    let pend = xa_nth_safe(7, cflags);
    let mt = xa_nth_safe(9, cflags);
    let acr = xa_nth_safe(10, cflags);
    if (no_tc.is_none() && strict_tc.is_none()) {
        cflags
    } else {
        xa_cflags_keep11(xa_cflags_tc_core(cflags, no_tc, strict_tc, pend, mt, acr), cflags)
    }
}

/// Slots 0..10 of `cflags` with `no-tc`/`strict-tc` applied (xa-cflags-with-tc re-attaches slot 11 afterwards).
pub fn xa_cflags_tc_core(cflags: Val, no_tc: Val, strict_tc: Val, pend: Val, mt: Val, acr: Val) -> Val {
    if (!acr.is_none()) {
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
            mt,
            acr
        ]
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

/// `ncf` with slot 11 (the `fp-contract=fast` key) of the original `cf` re-attached, padding with nil; `ncf` itself when
/// `cf` has no slot 11, so every rebuilder keeps the default flag list (and every object) byte-identical.
pub fn xa_cflags_keep11(ncf: Val, cf: Val) -> Val {
    let k = xa_nth_safe(11, cf);
    if k.is_none() {
        ncf
    } else {
        xa_xao_cflags_put11(ncf, 0, k, None)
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

/// Return `mt-opts` with slot 7 (`strict-c-abi`) set when `strict-p` is non-nil, preserving slots 0..6; else `mo` unchanged.
pub fn xa_mt_opts_with_strict_c_abi(mo: Val, strict_p: Val) -> Val {
    if strict_p.is_none() {
        mo
    } else {
        vec![
            (if pairp(mo) { xa_nth_safe(0, mo) } else { None }),
            (if pairp(mo) { xa_nth_safe(1, mo) } else { None }),
            (if pairp(mo) { xa_nth_safe(2, mo) } else { None }),
            (if pairp(mo) { xa_nth_safe(3, mo) } else { "" }),
            (if pairp(mo) { xa_nth_safe(4, mo) } else { 0 }),
            (if pairp(mo) { xa_nth_safe(5, mo) } else { 0 }),
            (if pairp(mo) { xa_nth_safe(6, mo) } else { None }),
            true
        ]
    }
}

/// Construct `mt-opts` with optional AArch64 LSE/dotprod overrides and CLI `--strict-c-abi` flag attached.
// !caps: (!io !try)
pub fn xa_mt_opts_mk_cli(tgt_desc: Val, out_obj_p: Val, lib_mode_p: Val, lib_prefix: Val, minos: Val, sdk_ver: Val, lse_mode: Val) -> Val {
    xa_be_a64_mt_opts_with_dotprod(
        xa_mt_opts_with_strict_c_abi(xa_be_a64_mt_opts_with_lse(
            xa_mt_opts_mk(tgt_desc, out_obj_p, lib_mode_p, lib_prefix, minos, sdk_ver),
            lse_mode
        ), xa_ffi_cli_strict_c_abi_p()),
        xa_be_a64_cli_dotprod_p()
    )
}

/// Return non-nil when `--strict-c-abi` is active on `mod` (`mt-opts` slot 7).
pub fn xa_cmod_strict_c_abi_p(mod_: Val) -> Val {
    let mo = xa_cmod_mt_opts(mod_);
    (pairp(mo) && (!(xa_nth_safe(7, mo)).is_none()))
}

/// Return `cflags` with slot 9 (`mt-opts`) attached while preserving slots 0..8, slot 10 (`acr-preempt`) and slot 11.
pub fn xa_cflags_with_mt(cflags: Val, mt_opts: Val) -> Val {
    if mt_opts.is_none() {
        cflags
    } else {
        let acr = xa_nth_safe(10, cflags);
        xa_cflags_keep11(if (!acr.is_none()) {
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
                mt_opts,
                acr
            ]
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
        }, cflags)
    }
}

/// Report whether ACR preemption is active on `mod` (`cflags` slot 10).
pub fn xa_cmod_acr_preempt_p(mod_: Val) -> Val {
    (!(xa_nth_safe(10, xa_cmod_cflags(mod_))).is_none())
}

/// Return `mod` with `cflags` slot 10 (`acr-preempt`) set while preserving slots 0..9 and slot 11.
pub fn xa_cmod_with_acr_preempt(mod_: Val) -> Val {
    let cf = xa_cmod_cflags(mod_);
    xa_cmod_set_cflags(
        mod_,
        xa_cflags_keep11(vec![
            xa_nth_safe(0, cf),
            xa_nth_safe(1, cf),
            xa_nth_safe(2, cf),
            xa_nth_safe(3, cf),
            xa_nth_safe(4, cf),
            xa_nth_safe(5, cf),
            xa_nth_safe(6, cf),
            xa_nth_safe(7, cf),
            xa_nth_safe(8, cf),
            xa_nth_safe(9, cf),
            true
        ], cf)
    )
}

/// Compute and cache per-function return-value counts in `cflags` once when `--trace` is active.
pub fn xa_trace_cache_retcounts(mod_: Val) -> Val {
    if xa_cmod_trace_fn(mod_).is_none() {
        mod_
    } else {
        let cf = xa_cmod_cflags(mod_);
        xa_cmod_set_cflags(
            mod_,
            xa_cflags_keep11(xa_cflags_with_tc(vec![
                nth(0, cf),
                nth(1, cf),
                nth(2, cf),
                nth(3, cf),
                xa_trace_retcounts(mod_),
                xa_nth_safe(5, cf),
                None,
                xa_nth_safe(7, cf)
            ], xa_nth_safe(6, cf), xa_nth_safe(8, cf)), cf)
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
        vec![maxs, al_wrap((w + 2)), mod_]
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
        let a1 = cons(vec![9, "rt_f64_box"], cons(vec![79, 0, 0], cons(vec![4, 0, xa_be_a64_f64_to_bits(qv)], acc)));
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
/// An f64 is boxed directly from its exact IEEE-754 bits via `rt_f64_box` (avoids pulling the decimal parser/BigInt stack).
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
        cons(ctx, xa_emit(mod_, mov_ri(0, xa_be_a64_f64_to_bits(qv)), movq_xr(0, 0), call("rt_f64_box")))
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

/// Determine the list of externally visible exported function names (explicit exports, or all non-private functions),
/// leaving out the Wave-T14 linked private functions (`xa-tgx-marked`): they are linkable symbols for a sibling's
/// template instances, never names a host or sandbox may resolve.
pub fn xa_export_names_for(mod_: Val) -> Val {
    let exps = xa_cmod_xcmexports(mod_);
    let names = if exps.is_none().is_none() {
        xa_filter_export_names(xa_cmod_xcmfunord(mod_), xa_build_name_set(exps, None), None)
    } else {
        xa_shake_collect_pub(xa_cmod_xcmfunord(mod_), xa_cmod_xcmlocals(mod_), None)
    };
    let tgx = xa_tgx_marked(mod_);
    if tgx.is_none() {
        names
    } else {
        xa_tgx_drop_names(names, xa_tgx_union(tgx, None), None)
    }
}

/// True when exported function `nm` declares a unique (`!`) parameter in the module's uniqueness table `utbl`.
pub fn xa_export_uniq_p(nm: Val, utbl: Val) -> Val {
    let uhit = xa_uq_utbl_get(nm, utbl);
    if (!uhit.is_none()) {
        (if (!tail(uhit).is_none()) { xa_uq_any_nonnull_p(head(tail(uhit))) } else { None })
    } else {
        None
    }
}

/// Drop imported-module functions (qualified `mod/name`) that take unique parameters: they are library kit
/// internals (for example `crypto_mlkem_ntt/ntt-at`) that other modules call, never host entry points, so the
/// host-resolvable export table leaves them out instead of rejecting the whole program.
pub fn xa_host_export_filter(names: Val, utbl: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let nm = head(names);
        if ((xa_mod_last_slash(nm, 0, -1) >= 0) && al_truthy(&(xa_export_uniq_p(nm, utbl)))) {
            xa_host_export_filter(tail(names), utbl, acc)
        } else {
            xa_host_export_filter(tail(names), utbl, cons(nm, acc))
        }
    }
}

/// Names a host (`xa_exports_table`, JIT and sandbox calls by name) may resolve: xa-export-names-for without the
/// unique-parameter functions of imported modules.
pub fn xa_host_export_names_for(mod_: Val) -> Val {
    xa_host_export_filter(xa_export_names_for(mod_), xa_cmod_utbl(mod_), None)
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
/// xa-host-export-names-for (the (export ...) set, else every non-def- function, minus imported-module functions with
/// unique params, which the host cannot resolve), so reject unique params on the remaining names.
pub fn xa_check_jit_export_uniq(mod_: Val) -> Val {
    let _ok = xa_jit_export_uniq_loop(xa_host_export_names_for(mod_), xa_cmod_utbl(mod_));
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

/// Advance `i` past contiguous ASCII decimal digits in `s` up to `n`.
pub fn xa_skip_digits(s: Val, i: Val, n: Val) -> Val {
    if ((i < n) &&
        al_truthy(&({
            let c = al_at(s, i);
            ((c >= 48) && (c <= 57))
        }))) {
        xa_skip_digits(s, al_wrap((i + 1)), n)
    } else {
        i
    }
}

/// Skip an optional parallel-chunk prefix `_c<digits>_` starting at `pos` in `lbl`, returning the index after it.
pub fn xa_skip_chunk_pfx(lbl: Val, pos: Val, n: Val) -> Val {
    if ((al_wrap((n - pos)) >= 4) && al_truthy(&(string_eq_at(lbl, pos, "_c")))) {
        let p = xa_skip_digits(lbl, al_wrap((pos + 2)), n);
        if ((p > al_wrap((pos + 2))) && (p < n) && (al_at(lbl, p) == 95)) {
            al_wrap((p + 1))
        } else {
            pos
        }
    } else {
        pos
    }
}

/// Extract the owning function id encoded in a lifted-lambda closure label (`<objpfx>[_c<k>_]xclo_lam_f<fid>_*`), or `nil`.
pub fn xa_parse_lam_btbl_fid(lbl: Val, objpfx: Val) -> Val {
    let pl = objpfx.len();
    let n = lbl.len();
    if ((n >= al_wrap((pl + 12))) && ((pl == 0) || al_truthy(&(string_eq_at(lbl, 0, objpfx))))) {
        let p = xa_skip_chunk_pfx(lbl, pl, n);
        if ((al_wrap((n - p)) >= 12) && al_truthy(&(string_eq_at(lbl, p, "xclo_lam_f")))) {
            xa_parse_uint_until(lbl, al_wrap((p + 10)), n, 95, 0, None)
        } else {
            None
        }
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
    let fwd = reverse(xs);
    let r = xa_air_pool_raw_data_loop(fwd, HashMap::new(), HashMap::new(), None);
    let aliases = head(r);
    if (aliases.len() == 0) {
        fwd
    } else {
        xa_air_pool_raw_data_aliases(tail(r), aliases, None)
    }
}

/// Assemble user data, optionally pooling native constants and appending the native backtrace extension.
pub fn xa_build_user_data_opts(mod_: Val, pool_p: Val, btbl_p: Val) -> Val {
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
    let d11 = xa_emit_data_exports_body(xa_host_export_names_for(mod_), mod_, d10);
    let d12 = (if al_truthy(&(btbl_p)) { xa_emit_data_btbl(mod_, d11) } else { d11 });
    let __th_1 = d12;
    let __th_2 = xa_emit_exports_term_onto(__th_1);
    let __th_3 = xa_emit_data_prof_table(mod_, __th_2);
    reverse(__th_3)
}

/// Append the metadata used to symbolize native return addresses, after the public export entries.
pub fn xa_emit_data_btbl(mod_: Val, acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_emit_exports_btbl_term_onto(__th_1);
    let __th_3 = xa_emit_data_exports_body(xa_cmod_xcmfunord(mod_), mod_, __th_2);
    xa_emit_data_lam_btbl_loop(xa_cmod_xcmdata(mod_), mod_, __th_3)
}

/// Preserve the original data layout for JIT and other emitters not using the portable AOT constant pool.
pub fn xa_build_user_data(mod_: Val) -> Val {
    xa_build_user_data_opts(mod_, None, true)
}

/// Emit static function name C-strings (`xen_*`) and closures (`xclo_*`) only for labels present in `live-m`.
// local
fn xa_emit_data_fnclos_live(names: Val, mod_: Val, live_m: Val, acc: Val) -> Val {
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
        let a1 = (if al_truthy(&(xa_sb_has_p(elbl, live_m))) { xa_rt_data_cstr(elbl, fname, acc) } else { acc });
        let a2 = if al_truthy(&(xa_sb_has_p(clbl, live_m))) {
            xa_rt_data_bclo(clbl, flbl, arity, a1)
        } else {
            a1
        };
        xa_emit_data_fnclos_live(tail(names), mod_, live_m, a2)
    }
}

/// Select pooling only for native AOT finalization; code and labels have all been collected at this point.
pub fn xa_build_user_data_pooled(mod_: Val) -> Val {
    xa_build_user_data_opts(mod_, true, true)
}

/// Pooled user data shaking dead `xa_exports_table`, `btbl`, `xen_*`, `xclo_*`, and `xa_prof_table` when unreferenced.
pub fn xa_build_user_data_shaken(mod_: Val, live_m: Val) -> Val {
    if (live_m.is_none() || al_truthy(&(xa_sb_has_p("xa_exports_table", live_m)))) {
        xa_build_user_data_opts(mod_, true, true)
    } else {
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
        let d8b = xa_rev_prepend(xa_air_pool_raw_data(xa_cmod_xcmdata(mod_)), d8);
        let d9 = xa_emit_data_fnclos_live(xa_cmod_xcmfunord(mod_), mod_, live_m, d8b);
        let d10 = if al_truthy(&(xa_sb_has_p("xa_prof_table", live_m))) {
            xa_emit_data_prof_table(mod_, d9)
        } else {
            d9
        };
        reverse(d10)
    }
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

/// Pack bytes `[lo, hi)` (`1 <= hi - lo <= 6`) of `s` little-endian into a fixnum code chunk (`len` in bits 56..63).
// local
fn xa_par_pack_str_word(s: Val, lo: Val, hi: Val, shift: Val, acc: Val) -> Val {
    if (lo >= hi) {
        acc
    } else {
        xa_par_pack_str_word(s, al_wrap((lo + 1)), hi, al_wrap((shift + 8)), (acc | al_wrap((al_at(s, lo) << (shift & 63)))))
    }
}

/// Count total packed `i64-vec` words in reversed code accumulator `cacc` with zero allocations.
// local
fn xa_par_count_cacc(cacc: Val, acc: i64) -> i64 {
    if cacc.is_none() {
        acc
    } else {
        let el = head(cacc);
        xa_par_count_cacc(tail(cacc), al_wrap((acc + (if stringp(el) { al_wrap(al_div(al_wrap((el.len() + 5)), 6)) } else { 1 }))))
    }
}

/// Fill `!i64-vec` `out` in reverse from `dst` downward for string bytes `[0, pos)` of `s`, then resume `xa-par-fill-cacc`.
// local
// !unique: out: !i64-vec
fn xa_par_fill_str(s: Val, pos: i64, cacc: Val, rev_idx: i64, dst: i64, out: Vec<i64>, rels_fwd: Val) -> Val {
    if (pos <= 0) {
        xa_par_fill_cacc(cacc, rev_idx, dst, out, rels_fwd)
    } else {
        let k = (if (pos >= 6) { 6 } else { pos });
        let lo = al_wrap((pos - k));
        let w = xa_par_pack_str_word(s, lo, pos, 0, al_wrap((k << 56)));
        xa_par_fill_str(s, lo, cacc, al_wrap((rev_idx + 1)), al_wrap((dst - 1)), i64_vec_set(out, dst, w), rels_fwd)
    }
}

/// Fill `!i64-vec` `out` in place from `dst` downward while collecting indexed relocations in `rels-fwd`.
// local
// !unique: out: !i64-vec
fn xa_par_fill_cacc(cacc: Val, rev_idx: i64, dst: i64, out: Vec<i64>, rels_fwd: Val) -> Val {
    if cacc.is_none() {
        vec![rev_idx, out, rels_fwd]
    } else {
        let el = head(cacc);
        if pairp(el) {
            xa_par_fill_cacc(tail(cacc), al_wrap((rev_idx + 1)), al_wrap((dst - 1)), out, cons(cons(rev_idx, el), rels_fwd))
        } else if stringp(el) {
            xa_par_fill_str(el, el.len(), tail(cacc), rev_idx, dst, out, rels_fwd)
        } else {
            xa_par_fill_cacc(tail(cacc), al_wrap((rev_idx + 1)), al_wrap((dst - 1)), i64_vec_set(out, dst, el), rels_fwd)
        }
    }
}

/// Split a raw byte-string chunk in reverse code accumulator `cacc` into 1..6 byte packed fixnum chunks for `i64-vec`.
// local
fn xa_par_pack_str(s: Val, pos: Val, cacc: Val, rev_idx: Val, pk_fwd: Val, rels_fwd: Val) -> Val {
    if (pos <= 0) {
        xa_par_pack_cacc(cacc, rev_idx, pk_fwd, rels_fwd)
    } else {
        let k = (if (pos >= 6) { 6 } else { pos });
        let lo = al_wrap((pos - k));
        let w = xa_par_pack_str_word(s, lo, pos, 0, al_wrap((k << 56)));
        xa_par_pack_str(s, lo, cacc, al_wrap((rev_idx + 1)), cons(w, pk_fwd), rels_fwd)
    }
}

/// Pack a chunk's mixed byte-word/relocation accumulator into a compact `i64-vec` plus an indexed relocation list for fast worker transfer.
pub fn xa_par_pack_cacc(cacc: Val, rev_idx: Val, pk_fwd: Val, rels_fwd: Val) -> Val {
    if ((rev_idx == 0) && pk_fwd.is_none() && rels_fwd.is_none()) {
        let total = xa_par_count_cacc(cacc, 0);
        if (total == 0) {
            vec![0, vec![0; (0) as usize], None]
        } else {
            xa_par_fill_cacc(cacc, 0, al_wrap((total - 1)), vec![0; (total) as usize], None)
        }
    } else if cacc.is_none() {
        vec![rev_idx, pk_fwd.clone(), rels_fwd]
    } else {
        let el = head(cacc);
        if pairp(el) {
            xa_par_pack_cacc(tail(cacc), al_wrap((rev_idx + 1)), cons(0, pk_fwd), cons(cons(rev_idx, el), rels_fwd))
        } else if stringp(el) {
            xa_par_pack_str(el, el.len(), tail(cacc), rev_idx, pk_fwd, rels_fwd)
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

/// Pre-intern one node directly along list spines, skipping symbol/fixnum heads with zero stack consing while
/// preserving exact left-to-right literal intern order.
pub fn xa_par_preintern_node(cur: Val, rem: Val, mod_: Val) -> Val {
    if pairp(cur) {
        let hd = head(cur);
        let tl = tail(cur);
        if al_eq(hd, sym("quote")) {
            let m1 = if pairp(tl) {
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
            };
            if rem.is_none() {
                m1
            } else {
                xa_par_preintern_node(head(rem), tail(rem), m1)
            }
        } else if (al_eq(hd, sym("case")) && pairp(tl)) {
            let pr = xa_par_preintern_case_cls(tail(tl), mod_, cons(head(tl), rem));
            xa_par_preintern_loop(tail(pr), head(pr))
        } else if pairp(hd) {
            xa_par_preintern_node(hd, (if tl.is_none() { rem } else { cons(tl, rem) }), mod_)
        } else if (symbolp(hd) || hd.is_none()) {
            if (!tl.is_none()) {
                xa_par_preintern_node(tl, rem, mod_)
            } else if rem.is_none() {
                mod_
            } else {
                xa_par_preintern_node(head(rem), tail(rem), mod_)
            }
        } else if stringp(hd) {
            let m1 = tail(xa_cmod_intern_str(hd, mod_));
            if (!tl.is_none()) {
                xa_par_preintern_node(tl, rem, m1)
            } else if rem.is_none() {
                m1
            } else {
                xa_par_preintern_node(head(rem), tail(rem), m1)
            }
        } else if numberp(hd) {
            let m1 = if al_truthy(&(xa_fixnum_fits(hd))) {
                mod_
            } else {
                tail(xa_cmod_intern_big(hd.to_string(), mod_))
            };
            if (!tl.is_none()) {
                xa_par_preintern_node(tl, rem, m1)
            } else if rem.is_none() {
                m1
            } else {
                xa_par_preintern_node(head(rem), tail(rem), m1)
            }
        } else if vecp(hd) {
            xa_par_preintern_loop(xa_par_push_vec(hd, (hd.len() - 1), (if tl.is_none() { rem } else { cons(tl, rem) })), mod_)
        } else if (!tl.is_none()) {
            xa_par_preintern_node(tl, rem, mod_)
        } else if rem.is_none() {
            mod_
        } else {
            xa_par_preintern_node(head(rem), tail(rem), mod_)
        }
    } else if stringp(cur) {
        let m1 = tail(xa_cmod_intern_str(cur, mod_));
        if rem.is_none() {
            m1
        } else {
            xa_par_preintern_node(head(rem), tail(rem), m1)
        }
    } else if numberp(cur) {
        let m1 = if al_truthy(&(xa_fixnum_fits(cur))) {
            mod_
        } else {
            tail(xa_cmod_intern_big(cur.to_string(), mod_))
        };
        if rem.is_none() {
            m1
        } else {
            xa_par_preintern_node(head(rem), tail(rem), m1)
        }
    } else if vecp(cur) {
        xa_par_preintern_loop(xa_par_push_vec(cur, (cur.len() - 1), rem), mod_)
    } else if rem.is_none() {
        mod_
    } else {
        xa_par_preintern_node(head(rem), tail(rem), mod_)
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
        xa_par_merge_chunks_range(res_vec, al_wrap((idx + 1)), end_idx, xa_dws_merge_dbg_cmod(mod1b, cres, 11), vbase, al_wrap((pos + cpos)), gtbl1, acc1, cold1, syms1, symord1, strs1, strord1, bigs1, bigord1, quos1, data1, keep_vec_p)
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
    let data_map = xa_air_build_data_map_loop(xa_air_mod_data(hmod), HashMap::new());
    let sb = (!xa_cmod_sandbox_p(cmod0).is_none());
    let lmod = if al_truthy(&(sb)) {
        xa_air_opt_verify_hmod(true, hmod)
    } else {
        xa_air_opt_compile_hmod(None, hmod)
    };
    let lfuncs = xa_air_mod_funcs(lmod);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0);
    let cmod0b = xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0);
    let target = xa_air_ra_target_x64();
    let f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None);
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
        let expanded0 = (if al_truthy(&(hasmod)) { xa_expand_macros(modded) } else { (if (!((flags & 4) == 0)) { xa_expand_macros_body(modded, 0) } else { (if al_truthy(&(xa_tr_needs_p(modded))) { xa_expand_macros_body(modded, 0) } else { (if al_truthy(&(xa_ref_needs_p(modded))) { xa_expand_macros_body(modded, 0) } else { modded }) }) }) });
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

/// Proper-list length >= 0, or -1 if improper (shared by direct host macro walker and module resolver).
pub fn xa_umac_fw_len(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else if pairp(xs) {
        xa_umac_fw_len(tail(xs), al_wrap((acc + 1)))
    } else {
        -1
    }
}

/// Bind one parameter spec `p` into lexical map `lex` (mirror of `__xam_bind_one`).
pub fn xa_umac_fw_bind_one(p: Val, lex: Val) -> Val {
    let s = (if pairp(p) { head(p) } else { p });
    if (symbolp(s) && (!s.is_none())) {
        let sn = string_downcase(s.to_string());
        if (sn == "&rest") {
            lex
        } else {
            map_put(lex, sn, true)
        }
    } else {
        lex
    }
}

/// Bind all parameter specs `ps` into lexical map `lex`.
pub fn xa_umac_fw_bind_ps(ps: Val, lex: Val) -> Val {
    if ps.is_none() {
        lex
    } else if pairp(ps) {
        xa_umac_fw_bind_ps(tail(ps), xa_umac_fw_bind_one(head(ps), lex))
    } else {
        xa_umac_fw_bind_one(ps, lex)
    }
}

/// Collect pattern-bound variable names into `lex` (returns `nil` on `record` pattern to fall back to sandbox JIT).
// local
fn xa_umac_fw_pat_lex_l(stk: Val, lex: Val) -> Val {
    if stk.is_none() {
        lex
    } else {
        let p = head(stk);
        let rem = tail(stk);
        if (p.is_none() || al_eq(p, true) || numberp(p) || stringp(p)) {
            xa_umac_fw_pat_lex_l(rem, lex)
        } else if symbolp(p) {
            let s = string_downcase(p.to_string());
            xa_umac_fw_pat_lex_l(rem, (if (s == "_") { lex } else { map_put(lex, s, true) }))
        } else if pairp(p) {
            let hd = head(p);
            if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "quote") ||
                    (string_downcase(hd.to_string()) == "__xa_vec_lit"))) {
                xa_umac_fw_pat_lex_l(rem, lex)
            } else if (symbolp(hd) && (string_downcase(hd.to_string()) == "record")) {
                None
            } else if (symbolp(hd) && (hd.to_string() == ":") && (xa_umac_fw_len(p, 0) == 3)) {
                xa_umac_fw_pat_lex_l(cons(nth(1, p), rem), lex)
            } else {
                xa_umac_fw_pat_lex_l(xa_mod_push_any(tail(p), rem), lex)
            }
        } else {
            xa_umac_fw_pat_lex_l(rem, lex)
        }
    }
}

/// Pattern lexical binder honoring `else` wildcard arm.
pub fn xa_umac_fw_pat_lex(pat: Val, lex: Val) -> Val {
    if (symbolp(pat) && (string_downcase(pat.to_string()) == "else")) {
        lex
    } else {
        xa_umac_fw_pat_lex_l(vec![pat], lex)
    }
}

/// Fast zero-alloc scan checking whether `x` contains any symbol in module resolution map `mm`.
// local
fn xa_umac_fmrq(x: Val, stk: Val, mm: Val) -> Val {
    if pairp(x) {
        let a = head(x);
        if pairp(a) {
            xa_umac_fmrq(a, cons(tail(x), stk), mm)
        } else if (symbolp(a) && (!a.is_none()) && mm.contains_key(string_downcase(a.to_string()))) {
            true
        } else {
            xa_umac_fmrq(tail(x), stk, mm)
        }
    } else if (symbolp(x) && (!x.is_none()) && mm.contains_key(string_downcase(x.to_string()))) {
        true
    } else if stk.is_none() {
        None
    } else {
        xa_umac_fmrq(head(stk), tail(stk), mm)
    }
}

/// Pop `n` values from `vs` onto `acc` and push the resulting list onto the remaining stack (mirror of `__xam_mr_pop`).
// local
fn xa_umac_fmr_pop(n: Val, vs: Val, acc: Val) -> Val {
    if (n <= 0) {
        cons(acc, vs)
    } else {
        xa_umac_fmr_pop(al_wrap((n - 1)), tail(vs), cons(head(vs), acc))
    }
}

/// Queue reversed expressions `rxs` under scope `sc` onto module-resolution worklist `wk`.
// local
fn xa_umac_fmr_xr(rxs: Val, sc: Val, wk: Val) -> Val {
    if rxs.is_none() {
        wk
    } else {
        xa_umac_fmr_xr(tail(rxs), sc, cons(vec![0, head(rxs), sc], wk))
    }
}

/// Queue forward expressions `xs` under scope `sc` onto `wk`.
// local
fn xa_umac_fmr_xs(xs: Val, sc: Val, wk: Val) -> Val {
    xa_umac_fmr_xr(reverse(xs), sc, wk)
}

/// Queue reversed parameter specs `rps` (resolving 3-element refinement predicates) onto `wk`.
// local
fn xa_umac_fmr_pr(rps: Val, psc: Val, wk: Val) -> Val {
    if rps.is_none() {
        wk
    } else {
        let p = head(rps);
        xa_umac_fmr_pr(tail(rps), psc, if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) {
            cons(
                vec![1, head(p)],
                cons(
                    vec![1, nth(1, p)],
                    cons(
                        vec![0, nth(2, p), psc],
                        cons(vec![1, tail(tail(tail(p)))], cons(vec![4], cons(vec![4], cons(vec![4], wk))))
                    )
                )
            )
        } else {
            cons(vec![1, p], wk)
        })
    }
}

/// Queue `let`/`let*`/`par-let` bindings and body for module-output resolution.
// local
fn xa_umac_fmr_bn(bs: Val, osc: Val, isstar: Val, nsc: Val, racc: Val, nb: Val, x: Val, wk: Val) -> Val {
    if bs.is_none() {
        xa_rev_prepend(
            racc,
            cons(
                vec![2, nb, None],
                xa_umac_fmr_xs(tail(tail(x)), nsc, cons(vec![2, xa_umac_fw_len(x, 0), None], wk))
            )
        )
    } else {
        let b = head(bs);
        if (pairp(b) && (xa_umac_fw_len(b, 0) == 2)) {
            xa_umac_fmr_bn(tail(bs), osc, isstar, xa_umac_fw_bind_one(head(b), nsc), cons(
                vec![2, 2, None],
                cons(
                    vec![0, nth(1, b), (if al_truthy(&(isstar)) { nsc } else { osc })],
                    cons(vec![1, head(b)], racc)
                )
            ), al_wrap((nb + 1)), x, wk)
        } else {
            xa_umac_fmr_bn(tail(bs), osc, isstar, xa_umac_fw_bind_one(b, nsc), cons(vec![1, b], racc), al_wrap((nb + 1)), x, wk)
        }
    }
}

/// Queue reversed `cond`/`case`/`match`/`recv-match` clauses for module-output resolution; returns `nil` on `record` pat.
// local
fn xa_umac_fmr_clr(rcls: Val, sc: Val, mode: Val, wk: Val) -> Val {
    if rcls.is_none() {
        wk
    } else {
        let cl = head(rcls);
        if (xa_umac_fw_len(cl, 0) < 1) {
            xa_umac_fmr_clr(tail(rcls), sc, mode, cons(vec![1, cl], wk))
        } else if (mode == 0) {
            xa_umac_fmr_clr(tail(rcls), sc, mode, cons(vec![5, cl, sc], wk))
        } else if (mode == 1) {
            xa_umac_fmr_clr(tail(rcls), sc, mode, cons(
                vec![1, head(cl)],
                xa_umac_fmr_xs(tail(cl), sc, cons(vec![2, xa_umac_fw_len(cl, 0), None], wk))
            ))
        } else if ((mode == 3) &&
            pairp(head(cl)) &&
            symbolp(head(head(cl))) &&
            (!head(head(cl)).is_none()) &&
            (string_downcase(head(head(cl)).to_string()) == ":after") &&
            pairp(tail(head(cl)))) {
            xa_umac_fmr_clr(tail(rcls), sc, mode, cons(
                vec![1, head(head(cl))],
                cons(
                    vec![0, nth(1, head(cl)), sc],
                    cons(
                        vec![1, tail(tail(head(cl)))],
                        cons(
                            vec![4],
                            cons(vec![4], xa_umac_fmr_xs(tail(cl), sc, cons(vec![2, xa_umac_fw_len(cl, 0), None], wk)))
                        )
                    )
                )
            ))
        } else {
            let nsc = xa_umac_fw_pat_lex(head(cl), sc);
            if nsc.is_none() {
                None
            } else {
                xa_umac_fmr_clr(tail(rcls), sc, mode, cons(
                    vec![1, head(cl)],
                    xa_umac_fmr_xs(tail(cl), nsc, cons(vec![2, xa_umac_fw_len(cl, 0), None], wk))
                ))
            }
        }
    }
}

/// Queue one form `x` with head `hn` onto module-output resolution stack `wk`; returns `nil` on unsupported construct.
// local
fn xa_umac_fmr_form(x: Val, hn: Val, sc: Val, wk: Val) -> Val {
    if (al_truthy(&(xa_str_in(
            hn,
            "quote",
            "__xa_vec_lit",
            "unquote",
            "unquote-splicing",
            "struct",
            "defstruct",
            "data",
            "type",
            "trait",
            "impl",
            "defmacro",
            "module",
            "import",
            "export",
            "export-c",
            "extern-c",
            "law",
            "bidi-law",
            "verify-theorem"
        ))) ||
        ((string_find(hn, "__xa_", 0) == 0) && (string_find(hn, "meta", 0) >= 0))) {
        cons(vec![1, x], wk)
    } else if (hn == "quasiquote") {
        if (xa_umac_fw_len(x, 0) == 2) {
            cons(vec![1, head(x)], cons(vec![3, nth(1, x), 0, sc], cons(vec![2, 2, None], wk)))
        } else {
            cons(vec![1, x], wk)
        }
    } else if ((hn == "let") || (hn == "let*") || (hn == "par-let")) {
        if ((xa_umac_fw_len(x, 0) < 2) || (xa_umac_fw_len(nth(1, x), 0) < 0)) {
            cons(vec![1, x], wk)
        } else {
            xa_umac_fmr_bn(nth(1, x), sc, (hn == "let*"), sc, vec![vec![1, head(x)]], 0, x, wk)
        }
    } else if (hn == "lambda") {
        if (xa_umac_fw_len(x, 0) < 2) {
            cons(vec![1, x], wk)
        } else {
            let ps = nth(1, x);
            let psc = xa_umac_fw_bind_ps(ps, sc);
            let aft = tail(tail(x));
            let hasr = (pairp(aft) && (symbolp(head(aft)) && ((head(aft).to_string() == "->") && pairp(tail(aft)))));
            let tl = xa_umac_fmr_xs((if al_truthy(&(hasr)) { tail(tail(aft)) } else { aft }), psc, cons(vec![2, xa_umac_fw_len(x, 0), None], wk));
            let tl2 = (if al_truthy(&(hasr)) { cons(vec![1, head(aft)], cons(vec![1, nth(1, aft)], tl)) } else { tl });
            cons(
                vec![1, head(x)],
                if (xa_umac_fw_len(ps, 0) < 0) {
                    cons(vec![1, ps], tl2)
                } else {
                    xa_umac_fmr_pr(reverse(ps), psc, cons(vec![2, xa_umac_fw_len(ps, 0), None], tl2))
                }
            )
        }
    } else if ((hn == "bind") || (hn == "mv-let")) {
        if (xa_umac_fw_len(x, 0) >= 3) {
            cons(
                vec![1, head(x)],
                cons(
                    vec![1, nth(1, x)],
                    cons(
                        vec![0, nth(2, x), sc],
                        xa_umac_fmr_xs(tail(tail(tail(x))), xa_umac_fw_bind_ps(nth(1, x), sc), cons(vec![2, xa_umac_fw_len(x, 0), None], wk))
                    )
                )
            )
        } else {
            cons(vec![1, x], wk)
        }
    } else if ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) {
        None
    } else if (hn == "cond") {
        let w1 = xa_umac_fmr_clr(reverse(tail(x)), sc, 0, cons(vec![2, xa_umac_fw_len(x, 0), None], wk));
        if w1.is_none() {
            None
        } else {
            cons(vec![1, head(x)], w1)
        }
    } else if ((hn == "case") || (hn == "match")) {
        if (xa_umac_fw_len(x, 0) >= 2) {
            let w1 = xa_umac_fmr_clr(reverse(tail(tail(x))), sc, (if (hn == "case") { 1 } else { 2 }), cons(vec![2, xa_umac_fw_len(x, 0), None], wk));
            if w1.is_none() {
                None
            } else {
                cons(vec![1, head(x)], cons(vec![0, nth(1, x), sc], w1))
            }
        } else {
            cons(vec![1, x], wk)
        }
    } else if (hn == "recv-match") {
        let w1 = xa_umac_fmr_clr(reverse(tail(x)), sc, 3, cons(vec![2, xa_umac_fw_len(x, 0), None], wk));
        if w1.is_none() {
            None
        } else {
            cons(vec![1, head(x)], w1)
        }
    } else if al_truthy(&(xa_str_in(
        hn,
        "if",
        "and",
        "or",
        "progn",
        "values",
        "with-arena",
        "catch-return",
        "return-val",
        "future",
        "->>",
        "__xa_while",
        "__xa_setq"
    ))) {
        cons(vec![6, x, sc], wk)
    } else {
        cons(vec![5, x, sc], wk)
    }
}

/// Explicit-stack module-output resolver (mirror of `__xam_mr_run`); returns `(t . resolved)` or `nil` on fallback.
// local
fn xa_umac_fmr_run(wk: Val, vs: Val, mm: Val) -> Val {
    if wk.is_none() {
        cons(true, head(vs))
    } else {
        let it = head(wk);
        let rem = tail(wk);
        let k = head(it);
        if (k == 0) {
            let x = nth(1, it);
            let sc = nth(2, it);
            if symbolp(x) {
                let res = if x.is_none() {
                    x
                } else {
                    {
                        let nm = string_downcase(x.to_string());
                        if sc.contains_key(nm) {
                            x
                        } else {
                            let q = mm.get(nm);
                            if q.is_none() {
                                x
                            } else {
                                q
                            }
                        }
                    }
                };
                xa_umac_fmr_run(rem, cons(res, vs), mm)
            } else if (pairp(x).is_none() || (xa_umac_fw_len(x, 0) < 0)) {
                xa_umac_fmr_run(rem, cons(x, vs), mm)
            } else if (head(x).is_none() || symbolp(head(x)).is_none()) {
                xa_umac_fmr_run(cons(vec![5, x, sc], rem), vs, mm)
            } else {
                let nw = xa_umac_fmr_form(x, string_downcase(head(x).to_string()), sc, rem);
                if nw.is_none() {
                    None
                } else {
                    xa_umac_fmr_run(nw, vs, mm)
                }
            }
        } else if (k == 1) {
            xa_umac_fmr_run(rem, cons(nth(1, it), vs), mm)
        } else if (k == 2) {
            xa_umac_fmr_run(rem, xa_umac_fmr_pop(nth(1, it), vs, nth(2, it)), mm)
        } else if (k == 3) {
            let q = nth(1, it);
            let d = nth(2, it);
            let sc = nth(3, it);
            if pairp(q).is_none() {
                xa_umac_fmr_run(rem, cons(q, vs), mm)
            } else {
                let hd = head(q);
                let hn = (if (symbolp(hd) && (!hd.is_none())) { string_downcase(hd.to_string()) } else { "" });
                let one = (pairp(tail(q)) && tail(tail(q)).is_none());
                if (al_truthy(&(one)) && ((hn == "unquote") || (hn == "unquote-splicing"))) {
                    xa_umac_fmr_run(cons(
                        vec![1, hd],
                        cons(
                            (if (d == 0) { vec![0, nth(1, q), sc] } else { vec![3, nth(1, q), al_wrap((d - 1)), sc] }),
                            cons(vec![2, 2, None], rem)
                        )
                    ), vs, mm)
                } else if (al_truthy(&(one)) && (hn == "quasiquote")) {
                    xa_umac_fmr_run(cons(vec![1, hd], cons(vec![3, nth(1, q), al_wrap((d + 1)), sc], cons(vec![2, 2, None], rem))), vs, mm)
                } else {
                    xa_umac_fmr_run(cons(vec![3, hd, d, sc], cons(vec![3, tail(q), d, sc], cons(vec![4], rem))), vs, mm)
                }
            }
        } else if (k == 4) {
            xa_umac_fmr_run(rem, cons(cons(head(tail(vs)), head(vs)), tail(tail(vs))), mm)
        } else if (k == 5) {
            xa_umac_fmr_run(xa_umac_fmr_xs(nth(1, it), nth(2, it), cons(vec![2, xa_umac_fw_len(nth(1, it), 0), None], rem)), vs, mm)
        } else {
            xa_umac_fmr_run(cons(
                vec![1, head(nth(1, it))],
                xa_umac_fmr_xs(tail(nth(1, it)), nth(2, it), cons(vec![2, xa_umac_fw_len(nth(1, it), 0), None], rem))
            ), vs, mm)
        }
    }
}

/// Resolve free module-local names in macro output `ex` when a module macro expands inside its own module;
/// returns `(t . ex2)` or `nil` on fallback.
pub fn xa_umac_fmr_out(ex: Val, hn: Val, lex: Val, ctx: Val) -> Val {
    let m = lex.get(0);
    if ((!m.is_none()) && (m == (al_at(ctx, 3)).get(hn))) {
        let mm = (al_at(ctx, 5)).get(m);
        if ((!mm.is_none()) && al_truthy(&(xa_umac_fmrq(ex, None, mm)))) {
            xa_umac_fmr_run(vec![vec![0, ex, lex]], None, mm)
        } else {
            cons(true, ex)
        }
    } else {
        cons(true, ex)
    }
}

/// Return proper-list length of `xs` (>= 0), -1 if improper, or -2 if exceeding step budget `lim`.
pub fn xa_fev_plen_lim(xs: Val, acc: Val, lim: Val) -> Val {
    if xs.is_none() {
        acc
    } else if (lim <= 0) {
        -2
    } else if (!pairp(xs)) {
        -1
    } else {
        xa_fev_plen_lim(tail(xs), al_wrap((acc + 1)), al_wrap((lim - 1)))
    }
}

/// Return proper-list length of `xs` (>= 0), or -1 if improper.
pub fn xa_fev_plen(xs: Val, acc: Val) -> Val {
    xa_fev_plen_lim(xs, acc, 200000)
}

/// Safe `nth` charging fuel per step; returns `(list t val rem-fuel rem-mem)` or `nil`.
// local
fn xa_fev_safe_nth(i: Val, xs: Val, fuel: Val, mem: Val) -> Val {
    if ((fuel <= 0) || (i < 0) || (!pairp(xs))) {
        None
    } else if (i == 0) {
        vec![true, head(xs), al_wrap((fuel - 1)), mem]
    } else {
        xa_fev_safe_nth(al_wrap((i - 1)), tail(xs), al_wrap((fuel - 1)), mem)
    }
}

/// Prepend reversed proper lists `rev-lists` onto `tail` in order.
// local
fn xa_fev_append_rev(rev_lists: Val, tail_2: Val) -> Val {
    if rev_lists.is_none() {
        tail_2
    } else {
        xa_fev_append_rev(tail(rev_lists), xa_append_fast(head(rev_lists), tail_2))
    }
}

/// Tail-recursive safe `append` charging fuel and allocation bytes per copied element and requiring EVERY argument
/// (including the last) to be a proper list; returns `(list t val rem-fuel rem-mem)` or `nil`.
// local
fn xa_fev_safe_append_loop(args: Val, rev_lists: Val, fuel: Val, mem: Val) -> Val {
    if args.is_none() {
        vec![true, xa_fev_append_rev(rev_lists, None), fuel, mem]
    } else {
        let pl = xa_fev_plen_lim(head(args), 0, fuel);
        if (pl < 0) {
            None
        } else {
            let f1 = al_wrap((fuel - al_wrap((pl + 1))));
            if tail(args).is_none() {
                if (f1 <= 0) {
                    None
                } else {
                    vec![true, xa_fev_append_rev(rev_lists, head(args)), f1, mem]
                }
            } else {
                let m1 = al_wrap((mem - al_wrap((pl * 32))));
                if ((f1 <= 0) || (m1 <= 0)) {
                    None
                } else {
                    xa_fev_safe_append_loop(tail(args), cons(head(args), rev_lists), f1, m1)
                }
            }
        }
    }
}

/// Safe `cat`/`string-append` over string arguments capped at 65,536 bytes and charged against both `fuel` and `mem`.
// local
fn xa_fev_safe_cat(args: Val, tot: Val, rev_acc: Val, fuel: Val, mem: Val) -> Val {
    if args.is_none() {
        let f1 = al_wrap((fuel - al_wrap((1 + (tot >> 4)))));
        let m1 = al_wrap((mem - al_wrap((tot + 32))));
        if ((f1 <= 0) || (m1 <= 0)) {
            None
        } else {
            vec![true, xa_join_rev(rev_acc), f1, m1]
        }
    } else if (!stringp(head(args))) {
        None
    } else {
        let nt = al_wrap((tot + head(args).len()));
        if (nt > 65536) {
            None
        } else {
            xa_fev_safe_cat(tail(args), nt, cons(head(args), rev_acc), fuel, mem)
        }
    }
}

/// Fuel-bounded structural equality over `(a . b)` pairs on `stk` (short-circuiting on `eq`), returning `(list t bool rem-fuel)` or `nil`.
pub fn xa_fev_safe_equal(stk: Val, fuel: Val) -> Val {
    if (fuel <= 0) {
        None
    } else if stk.is_none() {
        vec![true, true, fuel]
    } else {
        let a = head(head(stk));
        let b = tail(head(stk));
        let rem = tail(stk);
        let f1 = al_wrap((fuel - 1));
        if al_eq(a, b) {
            xa_fev_safe_equal(rem, f1)
        } else if (pairp(a) && pairp(b)) {
            xa_fev_safe_equal(cons(cons(head(a), head(b)), cons(cons(tail(a), tail(b)), rem)), f1)
        } else if (pairp(a) || pairp(b) || vecp(a) || vecp(b)) {
            if (vecp(a) && vecp(b)) {
                None
            } else {
                vec![true, None, f1]
            }
        } else if (a == b) {
            xa_fev_safe_equal(rem, f1)
        } else {
            vec![true, None, f1]
        }
    }
}

/// Verify an AST value fits within `lim` tree nodes before calling host `format-sexp`, returning remaining budget or -1.
// local
fn xa_fev_tree_ok(stk: Val, lim: Val) -> Val {
    if (lim <= 0) {
        -1
    } else if stk.is_none() {
        lim
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if pairp(x) {
            xa_fev_tree_ok(cons(head(x), cons(tail(x), rem)), al_wrap((lim - 1)))
        } else if vecp(x) {
            -1
        } else {
            xa_fev_tree_ok(rem, al_wrap((lim - 1)))
        }
    }
}

/// Safe `member` using fuel-bounded equality over a proper list; returns `(list t sublist-or-nil rem-fuel)` or `nil`.
pub fn xa_fev_safe_member(x: Val, xs: Val, fuel: Val) -> Val {
    if (fuel <= 0) {
        None
    } else if xs.is_none() {
        vec![true, None, fuel]
    } else if (!pairp(xs)) {
        None
    } else {
        let eqr = xa_fev_safe_equal(vec![cons(x, head(xs))], fuel);
        if eqr.is_none() {
            None
        } else if al_truthy(&(nth(1, eqr))) {
            vec![true, xs, nth(2, eqr)]
        } else {
            xa_fev_safe_member(x, tail(xs), nth(2, eqr))
        }
    }
}

/// Safe `assoc` using fuel-bounded equality over an alist of pairs; returns `(list t pair-or-nil rem-fuel rem-mem)` or `nil`.
// local
fn xa_fev_safe_assoc(k: Val, xs: Val, fuel: Val, mem: Val) -> Val {
    if (fuel <= 0) {
        None
    } else if xs.is_none() {
        vec![true, None, fuel, mem]
    } else if ((!pairp(xs)) || (!pairp(head(xs)))) {
        None
    } else {
        let eqr = xa_fev_safe_equal(vec![cons(k, head(head(xs)))], fuel);
        if eqr.is_none() {
            None
        } else if al_truthy(&(nth(1, eqr))) {
            vec![true, head(xs), nth(2, eqr), mem]
        } else {
            xa_fev_safe_assoc(k, tail(xs), nth(2, eqr), mem)
        }
    }
}

/// Drop `n` leading pairs from `xs` for `__xam_drop`.
// local
fn xa_fev_drop(n: Val, xs: Val) -> Val {
    if ((n <= 0) || xs.is_none() || (!pairp(xs))) {
        xs
    } else {
        xa_fev_drop(al_wrap((n - 1)), tail(xs))
    }
}

/// True when `x` is a host fixnum (non-f64 number fitting in signed 61-bit fixnum range).
// local
fn xa_fev_fixp(x: Val) -> Val {
    (if numberp(x) { (if (!f64p(x)) { xa_fixnum_fits(x) } else { None }) } else { None })
}

/// Safe fixnum arithmetic & comparisons; returns `(list t val fuel mem)` or `nil` on overflow/bignum/div0.
// local
fn xa_fev_bi_num(hn: Val, args: Val, fuel: Val, mem: Val) -> Val {
    if (pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none()) {
        let a = head(args);
        let b = nth(1, args);
        if (al_truthy(&(xa_fev_fixp(a))) && al_truthy(&(xa_fev_fixp(b)))) {
            if ((hn == "fx+") || (hn == "+")) {
                let r = (a + b);
                if al_truthy(&(xa_fixnum_fits(r))) {
                    vec![true, r, fuel, mem]
                } else {
                    None
                }
            } else if ((hn == "fx-") || (hn == "-")) {
                let r = (a - b);
                if al_truthy(&(xa_fixnum_fits(r))) {
                    vec![true, r, fuel, mem]
                } else {
                    None
                }
            } else if ((hn == "fx*") || (hn == "*")) {
                if ((a >= -100000000) && (a <= 100000000) && (b >= -100000000) && (b <= 100000000)) {
                    vec![true, al_wrap((a * b)), fuel, mem]
                } else {
                    None
                }
            } else if (hn == "fx/") {
                if (b == 0) {
                    None
                } else {
                    vec![true, al_wrap(al_div(a, b)), fuel, mem]
                }
            } else if (hn == "/") {
                if (b == 0) {
                    None
                } else {
                    let r = al_div(a, b);
                    if al_truthy(&(xa_fixnum_fits(r))) {
                        vec![true, r, fuel, mem]
                    } else {
                        None
                    }
                }
            } else if ((hn == "fxmod") || (hn == "mod")) {
                if (b == 0) {
                    None
                } else {
                    vec![true, al_mod(a, b), fuel, mem]
                }
            } else if ((hn == "fx=") || (hn == "=")) {
                vec![true, (a == b), fuel, mem]
            } else if ((hn == "fx<") || (hn == "<")) {
                vec![true, (a < b), fuel, mem]
            } else if ((hn == "fx>") || (hn == ">")) {
                vec![true, (a > b), fuel, mem]
            } else if ((hn == "fx<=") || (hn == "<=")) {
                vec![true, (a <= b), fuel, mem]
            } else if ((hn == "fx>=") || (hn == ">=")) {
                vec![true, (a >= b), fuel, mem]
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

/// Safe string/symbol/index builtins charging fuel & allocation bytes and rejecting bignum indices cleanly.
// local
fn xa_fev_bi_str(hn: Val, args: Val, n: Val, fuel: Val, mem: Val) -> Val {
    if (hn == "str") {
        if ((n == 1) &&
            al_truthy(&({
                let a = head(args);
                (a.is_none() || (al_eq(a, true) || (symbolp(a) || (stringp(a) || numberp(a)))))
            }))) {
            let s = head(args).to_string();
            let m1 = al_wrap((mem - al_wrap((s.len() + 32))));
            if (m1 <= 0) {
                None
            } else {
                vec![true, s, fuel, m1]
            }
        } else {
            None
        }
    } else if ((hn == "sym") || (hn == "string-to-symbol")) {
        if ((n == 1) && stringp(head(args)) && (head(args).len() > 0) && (head(args).len() <= 4096)) {
            let m1 = al_wrap((mem - al_wrap((head(args).len() + 32))));
            if (m1 <= 0) {
                None
            } else {
                vec![true, string_to_symbol(head(args)), fuel, m1]
            }
        } else if ((hn == "sym") && (n == 1) && symbolp(head(args))) {
            vec![true, head(args), fuel, mem]
        } else {
            None
        }
    } else if (hn == "string-downcase") {
        if ((n == 1) && stringp(head(args))) {
            let ln = head(args).len();
            let f1 = al_wrap((fuel - al_wrap((1 + (ln >> 4)))));
            let m1 = al_wrap((mem - al_wrap((ln + 32))));
            if ((f1 <= 0) || (m1 <= 0)) {
                None
            } else {
                vec![true, string_downcase(head(args)), f1, m1]
            }
        } else {
            None
        }
    } else if ((hn == "cat") || (hn == "string-append")) {
        xa_fev_safe_cat(args, 0, None, fuel, mem)
    } else if ((hn == "len") || (hn == "length") || (hn == "string-length")) {
        if (n == 1) {
            let a = head(args);
            if stringp(a) {
                vec![true, a.len(), fuel, mem]
            } else if ((!(hn == "string-length")) && vecp(a)) {
                vec![true, a.len(), fuel, mem]
            } else if ((!(hn == "string-length")) && (a.is_none() || pairp(a))) {
                let pl = xa_fev_plen_lim(a, 0, fuel);
                if (pl >= 0) {
                    vec![true, pl, al_wrap((fuel - al_wrap((pl + 1)))), mem]
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else if ((hn == "sub") || (hn == "substring")) {
        if ((n == 3) &&
            stringp(head(args)) &&
            al_truthy(&(xa_fev_fixp(nth(1, args)))) &&
            al_truthy(&(xa_fev_fixp(nth(2, args))))) {
            let s = head(args);
            let i = nth(1, args);
            let j = nth(2, args);
            if ((i >= 0) && (i <= j) && (j <= s.len())) {
                let m1 = al_wrap((mem - al_wrap((al_wrap((j - i)) + 32))));
                if (m1 <= 0) {
                    None
                } else {
                    vec![true, (&s[i..j] /* approximate: byte-string sub, panics off a UTF-8 boundary */), fuel, m1]
                }
            } else {
                None
            }
        } else {
            None
        }
    } else if (hn == "string-find") {
        if ((n == 3) &&
            stringp(head(args)) &&
            stringp(nth(1, args)) &&
            al_truthy(&(xa_fev_fixp(nth(2, args))))) {
            let s = head(args);
            let i = nth(2, args);
            if ((i >= 0) && (i <= s.len())) {
                vec![true, string_find(s, nth(1, args), i), fuel, mem]
            } else {
                None
            }
        } else {
            None
        }
    } else if (hn == "string-eq-at") {
        if ((n == 3) &&
            stringp(head(args)) &&
            al_truthy(&(xa_fev_fixp(nth(1, args)))) &&
            stringp(nth(2, args)) &&
            (nth(1, args) >= 0)) {
            vec![true, string_eq_at(head(args), nth(1, args), nth(2, args)), fuel, mem]
        } else {
            None
        }
    } else if ((hn == "char-code-at") || (hn == "byte") || (hn == "at")) {
        if ((n == 2) && al_truthy(&(xa_fev_fixp(nth(1, args))))) {
            let a = head(args);
            let i = nth(1, args);
            if (stringp(a) && (i >= 0) && (i < a.len())) {
                vec![true, al_at(a, i), fuel, mem]
            } else if ((hn == "at") && vecp(a) && (i >= 0) && (i < a.len())) {
                vec![true, al_vec_ref(a, i), fuel, mem]
            } else if ((hn == "at") && pairp(a)) {
                xa_fev_safe_nth(i, a, fuel, mem)
            } else {
                None
            }
        } else {
            None
        }
    } else if (hn == "format-sexp") {
        if (n == 1) {
            let cap = (if (fuel < 8192) { fuel } else { 8192 });
            let rem = xa_fev_tree_ok(vec![head(args)], cap);
            if (rem < 0) {
                None
            } else {
                let fs = format_sexp(head(args));
                let m1 = al_wrap((mem - al_wrap((fs.len() + 32))));
                if (m1 <= 0) {
                    None
                } else {
                    vec![true, fs, al_wrap((fuel - al_wrap((cap - rem)))), m1]
                }
            }
        } else {
            None
        }
    } else {
        xa_fev_bi_num(hn, args, fuel, mem)
    }
}

/// Apply a pure builtin `hn` to evaluated argument list `args` charging fuel & allocation bytes; returns
/// `(list t val rem-fuel rem-mem)` or `nil` to fall back cleanly to the sandbox JIT.
pub fn xa_fev_apply_bi(hn: Val, args: Val, fuel: Val, mem: Val) -> Val {
    let n = xa_fev_plen_lim(args, 0, fuel);
    if (n < 0) {
        None
    } else {
        let f1 = al_wrap((fuel - al_wrap((n + 1))));
        if ((f1 <= 0) || (mem <= 0)) {
            None
        } else if (hn == "cons") {
            if ((n == 2) && (mem > 32)) {
                vec![true, cons(head(args), nth(1, args)), f1, al_wrap((mem - 32))]
            } else {
                None
            }
        } else if (hn == "car") {
            if ((n == 1) && pairp(head(args))) {
                vec![true, head(head(args)), f1, mem]
            } else {
                None
            }
        } else if (hn == "cdr") {
            if ((n == 1) && pairp(head(args))) {
                vec![true, tail(head(args)), f1, mem]
            } else {
                None
            }
        } else if (hn == "caar") {
            if ((n == 1) && pairp(head(args)) && pairp(head(head(args)))) {
                vec![true, head(head(head(args))), f1, mem]
            } else {
                None
            }
        } else if (hn == "cadr") {
            if ((n == 1) && pairp(head(args)) && pairp(tail(head(args)))) {
                vec![true, head(tail(head(args))), f1, mem]
            } else {
                None
            }
        } else if (hn == "cdar") {
            if ((n == 1) && pairp(head(args)) && pairp(head(head(args)))) {
                vec![true, tail(head(head(args))), f1, mem]
            } else {
                None
            }
        } else if (hn == "cddr") {
            if ((n == 1) && pairp(head(args)) && pairp(tail(head(args)))) {
                vec![true, tail(tail(head(args))), f1, mem]
            } else {
                None
            }
        } else if (hn == "list") {
            let m1 = al_wrap((mem - al_wrap((n * 32))));
            if (m1 <= 0) {
                None
            } else {
                vec![true, args, f1, m1]
            }
        } else if (hn == "append") {
            xa_fev_safe_append_loop(args, None, f1, mem)
        } else if (hn == "reverse") {
            if (n == 1) {
                let pl = xa_fev_plen_lim(head(args), 0, f1);
                if (pl < 0) {
                    None
                } else {
                    let m1 = al_wrap((mem - al_wrap((pl * 32))));
                    if (m1 <= 0) {
                        None
                    } else {
                        vec![true, reverse(head(args)), al_wrap((f1 - al_wrap((pl + 1)))), m1]
                    }
                }
            } else {
                None
            }
        } else if (hn == "nth") {
            if ((n == 2) && al_truthy(&(xa_fev_fixp(head(args))))) {
                xa_fev_safe_nth(head(args), nth(1, args), f1, mem)
            } else {
                None
            }
        } else if ((hn == "null") || (hn == "not")) {
            if (n == 1) {
                vec![true, head(args).is_none(), f1, mem]
            } else {
                None
            }
        } else if (hn == "pairp") {
            if (n == 1) {
                vec![true, pairp(head(args)), f1, mem]
            } else {
                None
            }
        } else if (hn == "symbolp") {
            if (n == 1) {
                vec![true, symbolp(head(args)), f1, mem]
            } else {
                None
            }
        } else if (hn == "stringp") {
            if (n == 1) {
                vec![true, stringp(head(args)), f1, mem]
            } else {
                None
            }
        } else if (hn == "numberp") {
            if (n == 1) {
                vec![true, numberp(head(args)), f1, mem]
            } else {
                None
            }
        } else if (hn == "f64p") {
            if (n == 1) {
                vec![true, f64p(head(args)), f1, mem]
            } else {
                None
            }
        } else if (hn == "vecp") {
            if (n == 1) {
                vec![true, vecp(head(args)), f1, mem]
            } else {
                None
            }
        } else if (hn == "eq") {
            if (n == 2) {
                let a = head(args);
                let b = nth(1, args);
                if al_eq(a, b) {
                    vec![true, true, f1, mem]
                } else if ((stringp(a) && stringp(b)) ||
                    (f64p(a) && f64p(b)) ||
                    (numberp(a) && numberp(b) && (!al_truthy(&(xa_fev_fixp(a)))) && (!al_truthy(&(xa_fev_fixp(b)))))) {
                    None
                } else {
                    vec![true, None, f1, mem]
                }
            } else {
                None
            }
        } else if (hn == "equal") {
            if (n == 2) {
                let r = xa_fev_safe_equal(vec![cons(head(args), nth(1, args))], f1);
                if r.is_none() {
                    None
                } else {
                    vec![true, nth(1, r), nth(2, r), mem]
                }
            } else {
                None
            }
        } else if (hn == "member") {
            if (n == 2) {
                let r = xa_fev_safe_member(head(args), nth(1, args), f1);
                if r.is_none() {
                    None
                } else {
                    vec![true, nth(1, r), nth(2, r), mem]
                }
            } else {
                None
            }
        } else if (hn == "assoc") {
            if (n == 2) {
                xa_fev_safe_assoc(head(args), nth(1, args), f1, mem)
            } else {
                None
            }
        } else if (hn == "__xam_mg") {
            if ((n == 2) &&
                numberp(head(args)) &&
                (!f64p(head(args))) &&
                stringp(nth(1, args)) &&
                ((nth(1, args)).len() <= 1024)) {
                let res = string_to_symbol(concat("__mg_", concat(head(args).to_string(), concat("_", nth(1, args)))));
                let m1 = al_wrap((mem - 64));
                if (m1 <= 0) {
                    None
                } else {
                    vec![true, res, f1, m1]
                }
            } else {
                None
            }
        } else if (hn == "__xam_spl") {
            if (n == 1) {
                let pl = xa_fev_plen_lim(head(args), 0, f1);
                if (pl >= 0) {
                    vec![true, head(args), al_wrap((f1 - al_wrap((pl + 1)))), mem]
                } else {
                    None
                }
            } else {
                None
            }
        } else if (hn == "xa-std-proper-list-p") {
            if (n == 1) {
                let pl = xa_fev_plen_lim(head(args), 0, f1);
                if (pl >= 0) {
                    vec![true, true, al_wrap((f1 - al_wrap((pl + 1)))), mem]
                } else if (pl == -1) {
                    vec![true, None, f1, mem]
                } else {
                    None
                }
            } else {
                None
            }
        } else if (hn == "__xam_len") {
            if ((n == 2) && al_truthy(&(xa_fev_fixp(nth(1, args))))) {
                let pl = xa_fev_plen_lim(head(args), 0, f1);
                if (pl >= 0) {
                    vec![true, al_wrap((nth(1, args) + pl)), al_wrap((f1 - al_wrap((pl + 1)))), mem]
                } else if (pl == -1) {
                    vec![true, -1, f1, mem]
                } else {
                    None
                }
            } else {
                None
            }
        } else if (hn == "__xam_drop") {
            if ((n == 2) && al_truthy(&(xa_fev_fixp(head(args)))) && (head(args) >= 0) && (head(args) < f1)) {
                vec![true, xa_fev_drop(head(args), nth(1, args)), al_wrap((f1 - head(args))), mem]
            } else {
                None
            }
        } else if (hn == "error") {
            None
        } else {
            xa_fev_bi_str(hn, args, n, f1, mem)
        }
    }
}

/// Insert a list of gensym name strings into map `am`.
pub fn xa_umac_fw_ids_put(ids: Val, am: Val) -> Val {
    if ids.is_none() {
        am
    } else {
        xa_umac_fw_ids_put(tail(ids), map_put(am, head(ids), true))
    }
}

/// Add `__mg_<id>_*` symbol `x` to `am` when valid (generic `>=` handles bignum ids safely).
// local
fn xa_umac_fw_mg_add(x: Val, am: Val) -> Val {
    if symbolp(x) {
        let s = string_downcase(x.to_string());
        if ((s.len() >= 7) &&
            al_truthy(&(string_eq_at(s, 0, "__mg_"))) &&
            (xa_umac_parse_mg_id_loop(s, 5, s.len(), 0) >= 0)) {
            map_put(am, s, true)
        } else {
            am
        }
    } else {
        am
    }
}

/// Collect all `__mg_<id>_*` symbols across AST worklist into map `am`.
pub fn xa_umac_fw_mgc(x: Val, rem: Val, am: Val) -> Val {
    if pairp(x) {
        let a = head(x);
        if (pairp(a) || vecp(a)) {
            xa_umac_fw_mgc(a, cons(tail(x), rem), am)
        } else {
            xa_umac_fw_mgc(tail(x), rem, xa_umac_fw_mg_add(a, am))
        }
    } else if vecp(x) {
        let r2 = xa_umac_push_vec(x, 0, x.len(), rem);
        if r2.is_none() {
            am
        } else {
            xa_umac_fw_mgc(head(r2), tail(r2), am)
        }
    } else if rem.is_none() {
        xa_umac_fw_mg_add(x, am)
    } else {
        xa_umac_fw_mgc(head(rem), tail(rem), xa_umac_fw_mg_add(x, am))
    }
}

/// Budget-charged check whether `s` is derived from a gensym prefix in `am` (`__mg_<id>_<pfx><non-alnum>...`);
/// returns `(cons matched-bool rem-bud)` or `nil` when `bud` is exhausted (sealing O(N^2) long-symbol CPU DoS).
// local
fn xa_umac_fw_derived_bud(s: Val, am: Val, i: Val, n: Val, bud: Val) -> Val {
    if (bud <= 0) {
        None
    } else if (i >= n) {
        cons(None, bud)
    } else if al_truthy(&({
        let c = al_at(s, i);
        (!(((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 122)) || ((c >= 65) && (c <= 90))))
    })) {
        let b1 = al_wrap((bud - al_wrap((i + 1))));
        if (b1 <= 0) {
            None
        } else if am.contains_key((&s[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) {
            cons(true, b1)
        } else {
            xa_umac_fw_derived_bud(s, am, al_wrap((i + 1)), n, b1)
        }
    } else {
        xa_umac_fw_derived_bud(s, am, al_wrap((i + 1)), n, al_wrap((bud - 1)))
    }
}

/// True when `sh` is one of the allowed `__xa_b_<builtin>` alias heads in macro output.
// local
fn xa_umac_fw_ok_bi_p(sh: Val) -> Val {
    if (sh.len() > 7) {
        if al_truthy(&(string_eq_at(sh, 0, "__xa_b_"))) {
            {
                let bn = (&sh[7..sh.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                (
                    (string_find(bn, "|", 0) < 0) &&
                    (string_find(
                        "|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-wall-seconds|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|shm-ring-attach|shm-ring-call|shm-ring-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|",
                        concat("|", concat(bn, "|")),
                        0
                    ) >= 0)
                )
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Check whether lowercase symbol `target` appears anywhere in bounded AST worklist `stk`.
// local
fn xa_umac_fw_sym_in_p(stk: Val, target: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            if (string_downcase(x.to_string()) == target) {
                true
            } else {
                xa_umac_fw_sym_in_p(rem, target)
            }
        } else if pairp(x) {
            xa_umac_fw_sym_in_p(cons(head(x), cons(tail(x), rem)), target)
        } else if vecp(x) {
            xa_umac_fw_sym_in_p(xa_umac_push_vec(x, 0, x.len(), rem), target)
        } else {
            xa_umac_fw_sym_in_p(rem, target)
        }
    }
}

/// Bounded check that macro input `args` stays within `rem-nodes` (16,384) and nesting `max-d` (256), matching
/// sandbox pre-checks so oversized inputs fall back immediately to the real OS sandbox.
pub fn xa_umac_fw_arg_ok_p(stk: Val, rem_n: Val, max_d: Val) -> Val {
    if (rem_n <= 0) {
        None
    } else if stk.is_none() {
        true
    } else {
        let it = head(stk);
        let x = head(it);
        let d = tail(it);
        let rem = tail(stk);
        if (d > max_d) {
            None
        } else if pairp(x) {
            xa_umac_fw_arg_ok_p(cons(cons(head(x), al_wrap((d + 1))), cons(cons(tail(x), d), rem)), al_wrap((rem_n - 1)), max_d)
        } else if vecp(x) {
            None
        } else if (symbolp(x) && (x.to_string().len() > 4096)) {
            None
        } else if (stringp(x) && (x.len() > 4096)) {
            None
        } else {
            xa_umac_fw_arg_ok_p(rem, al_wrap((rem_n - 1)), max_d)
        }
    }
}

/// Compiled host mirror of `__xam_chk_out_l`: validates hygiene, privacy, gensyms (bignum-safe and budget-charged),
/// serializability, tree node budget `bud`, and nesting depth `<= 256`; returns `(cons gm rem-bud)` or `nil` on fallback.
pub fn xa_umac_fchk_out_l(stk: Val, args: Val, mid: Val, am: Val, hn: Val, ctx: Val, gm: Val, bud: Val) -> Val {
    if (bud <= 0) {
        None
    } else if stk.is_none() {
        cons(gm, bud)
    } else {
        let it = head(stk);
        let x = head(it);
        let d = tail(it);
        let rem = tail(stk);
        let b1 = al_wrap((bud - 1));
        if (d > 256) {
            None
        } else if symbolp(x) {
            let s = string_downcase(x.to_string());
            let sn = s.len();
            if (sn > 4096) {
                None
            } else if ((sn >= 5) &&
                (al_truthy(&(string_eq_at(s, 0, "__xa_"))) ||
                    ((sn >= 6) && al_truthy(&(string_eq_at(s, 0, "__xam_")))))) {
                None
            } else if al_truthy(&({
                let pm = (al_at(ctx, 2)).get(s);
                (
                    (!pm.is_none()) &&
                    ((!(pm == (al_at(ctx, 3)).get(hn))) && (xa_umac_fw_sym_in_p(vec![args], s)).is_none())
                )
            })) {
                None
            } else if ((sn >= 7) && al_truthy(&(string_eq_at(s, 0, "__mg_")))) {
                let id = xa_umac_parse_mg_id_loop(s, 5, sn, 0);
                if (id < 0) {
                    xa_umac_fchk_out_l(rem, args, mid, am, hn, ctx, gm, b1)
                } else if (id == mid) {
                    xa_umac_fchk_out_l(rem, args, mid, am, hn, ctx, map_put(gm, s, mid), b1)
                } else {
                    let am2 = if numberp(am) {
                        xa_umac_fw_ids_put((al_at(ctx, 4)).get(hn), xa_umac_fw_mgc(args, None, HashMap::new()))
                    } else {
                        am
                    };
                    if am2.contains_key(s) {
                        xa_umac_fchk_out_l(rem, args, mid, am2, hn, ctx, gm, b1)
                    } else {
                        let dr = xa_umac_fw_derived_bud(s, am2, 7, sn, al_wrap((b1 - sn)));
                        if ((!dr.is_none()) &&
                            al_truthy(&(head(dr))) &&
                            al_truthy(&({
                                let ow = gm.get(s);
                                (ow.is_none() || (ow == mid))
                            }))) {
                            xa_umac_fchk_out_l(rem, args, mid, am2, hn, ctx, map_put(gm, s, mid), tail(dr))
                        } else {
                            None
                        }
                    }
                }
            } else {
                xa_umac_fchk_out_l(rem, args, mid, am, hn, ctx, gm, b1)
            }
        } else if pairp(x) {
            if (symbolp(head(x)) &&
                al_truthy(&({
                    let sh = string_downcase(head(x).to_string());
                    (if (sh == "__xa_vec_lit") { true } else { xa_umac_fw_ok_bi_p(sh) })
                }))) {
                xa_umac_fchk_out_l(cons(cons(tail(x), al_wrap((d + 1))), rem), args, mid, am, hn, ctx, gm, b1)
            } else {
                xa_umac_fchk_out_l(cons(cons(head(x), al_wrap((d + 1))), cons(cons(tail(x), d), rem)), args, mid, am, hn, ctx, gm, b1)
            }
        } else if vecp(x) {
            None
        } else if (x.is_none() || numberp(x) || f64p(x) || stringp(x)) {
            xa_umac_fchk_out_l(rem, args, mid, am, hn, ctx, gm, b1)
        } else {
            None
        }
    }
}

/// Build symbol-keyed `!map` `csym` from candidate map key list `ks` (lowercase symbol -> lowercase name string).
// !unique: acc: !map, -> !map
pub fn xa_umac_cmap_syms(ks: Val, acc: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if ks.is_none() {
        acc
    } else {
        xa_umac_cmap_syms(tail(ks), map_put(acc, string_to_symbol(head(ks)), head(ks)))
    }
}

/// Direct-spine candidate symbol collector caching lowercase non-candidate symbols as `0` in `!map` `csym`.
// local
// !unique: csym: !map
fn xa_umac_syms_in_walk(forms: Val, cmap: Val, dups: Val, x: Val, stk: Val, csym: HashMap<Val, Val>, out: Val) -> Val {
    if pairp(x) {
        let hd = head(x);
        let tl = tail(x);
        if pairp(hd) {
            xa_umac_syms_in_walk(forms, cmap, dups, hd, (if tl.is_none() { stk } else { cons(tl, stk) }), csym, out)
        } else if (symbolp(hd) && (!hd.is_none())) {
            let r0 = csym.get(hd);
            if al_eq(r0, 0) {
                if (!tl.is_none()) {
                    xa_umac_syms_in_walk(forms, cmap, dups, tl, stk, csym, out)
                } else if pairp(stk) {
                    xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, out)
                } else {
                    xa_umac_syms_in_next(forms, cmap, dups, csym, out)
                }
            } else if (!r0.is_none()) {
                let o1 = cons(r0, out);
                if (!tl.is_none()) {
                    xa_umac_syms_in_walk(forms, cmap, dups, tl, stk, csym, o1)
                } else if pairp(stk) {
                    xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, o1)
                } else {
                    xa_umac_syms_in_next(forms, cmap, dups, csym, o1)
                }
            } else {
                let s = hd.to_string();
                let up = xa_str_has_upper_p(s, 0, s.len());
                let low = (if al_truthy(&(up)) { string_downcase(s) } else { s });
                let hit = (if al_truthy(&(up)) { xa_sb_has_p(low, cmap) } else { None });
                let o1 = (if al_truthy(&(hit)) { cons(low, out) } else { out });
                let c1: HashMap<Val, Val> = map_put(csym, hd, (if al_truthy(&(hit)) { low } else { 0 })); // !unique
                if (!tl.is_none()) {
                    xa_umac_syms_in_walk(forms, cmap, dups, tl, stk, c1, o1)
                } else if pairp(stk) {
                    xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), c1, o1)
                } else {
                    xa_umac_syms_in_next(forms, cmap, dups, c1, o1)
                }
            }
        } else if vecp(hd) {
            xa_umac_syms_in_walk(forms, cmap, dups, (if tl.is_none() { None } else { tl }), xa_umac_push_vec(hd, 0, hd.len(), stk), csym, out)
        } else if (!tl.is_none()) {
            xa_umac_syms_in_walk(forms, cmap, dups, tl, stk, csym, out)
        } else if pairp(stk) {
            xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, out)
        } else {
            xa_umac_syms_in_next(forms, cmap, dups, csym, out)
        }
    } else if (symbolp(x) && (!x.is_none())) {
        let r0 = csym.get(x);
        if al_eq(r0, 0) {
            if pairp(stk) {
                xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, out)
            } else {
                xa_umac_syms_in_next(forms, cmap, dups, csym, out)
            }
        } else if (!r0.is_none()) {
            if pairp(stk) {
                xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, cons(r0, out))
            } else {
                xa_umac_syms_in_next(forms, cmap, dups, csym, cons(r0, out))
            }
        } else {
            let s = x.to_string();
            let up = xa_str_has_upper_p(s, 0, s.len());
            let low = (if al_truthy(&(up)) { string_downcase(s) } else { s });
            let hit = (if al_truthy(&(up)) { xa_sb_has_p(low, cmap) } else { None });
            let o1 = (if al_truthy(&(hit)) { cons(low, out) } else { out });
            let c1: HashMap<Val, Val> = map_put(csym, x, (if al_truthy(&(hit)) { low } else { 0 })); // !unique
            if pairp(stk) {
                xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), c1, o1)
            } else {
                xa_umac_syms_in_next(forms, cmap, dups, c1, o1)
            }
        }
    } else if vecp(x) {
        let s1 = xa_umac_push_vec(x, 0, x.len(), stk);
        if pairp(s1) {
            xa_umac_syms_in_walk(forms, cmap, dups, head(s1), tail(s1), csym, out)
        } else {
            xa_umac_syms_in_next(forms, cmap, dups, csym, out)
        }
    } else if pairp(stk) {
        xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, out)
    } else {
        xa_umac_syms_in_next(forms, cmap, dups, csym, out)
    }
}

/// Advance fused non-candidate symbol scan to the next non-prunable top-level form.
// !unique: csym: !map
pub fn xa_umac_syms_in_next(forms: Val, cmap: Val, dups: Val, csym: HashMap<Val, Val>, out: Val) -> Val {
    if forms.is_none() {
        out
    } else {
        let f = head(forms);
        if al_truthy(&(xa_umac_is_prunable_cand_p(f, cmap, dups))) {
            xa_umac_syms_in_next(tail(forms), cmap, dups, csym, out)
        } else {
            xa_umac_syms_in_walk(tail(forms), cmap, dups, f, None, csym, out)
        }
    }
}

