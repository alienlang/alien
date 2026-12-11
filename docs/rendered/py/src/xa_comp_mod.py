# [Alien pure view (python) | 248 fns, 0 structs | 16 effectful]
from __future__ import annotations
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
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# List of strings used across compiler-driver symbol, export, and path tables.
type XaCompStrList = list[str]

# Pair of strings used for compiler-driver name/label mappings.
type XaCompStrPair = tuple[str, str]

# Map from string labels or symbols to 64-bit offsets or indices.
type XaCompU64Map = dict[str, int]

# Generic association list mapping keys of type `k` to values of type `v`.
type XaCompAlist[K, V] = list[tuple[K, V]]

# String-keyed association list alias for compiler-driver tables.
type XaCompStrAlist[V] = list[tuple[str, V]]

# Fixnum-keyed association list alias for compiler-driver tables.
type XaCompFxAlist[V] = list[tuple[int, V]]

# Checked unary predicate function type used by compiler-driver filters.
type XaCompPred[A] = Callable[[A], bool]

# Escape a string for embedding in a JSON literal (delegating to `xa-std-jx-loop`).
def xa_json_esc_str(s):
    return xa_std_jx_loop(s, 0, al_len(s), None)

# Generate synthetic `__xa_tr_pN` parameter names so `--trace` instrumentation never collides with user parameter names.
def xa_trace_fresh_params(params, idx, acc):
    if (params is None):
        return reverse(acc)
    else:
        return xa_trace_fresh_params(tail(params), (idx + 1), cons(string_to_symbol(("__xa_tr_p" + str(idx))), acc))

# Build `((orig-param __xa_tr_pN) ...)` `let` bindings restoring user parameter names inside a traced wrapper body.
def xa_trace_param_bnds(params, tparams, acc):
    if (params is None):
        return reverse(acc)
    else:
        return xa_trace_param_bnds(tail(params), tail(tparams), cons([head(params), head(tparams)], acc))

# Reuse AIR's return-arity analysis on the uninstrumented functions. A
# dynamic tail call reserves all result slots so its caller can still bind
# any of the values, including the nils supplied for unavailable slots.
def xa_trace_retcnt_defs(names, funs, declarations, acc):
    if (names is None):
        return acc
    else:
        name = head(names)
        fn = xa_sb_get_val(name, funs)
        body = nth(3, fn)
        extern_p = al_bool((body is None))
        params = xa_param_names_list(nth(2, fn), None)
        scalar_p = al_equal(xa_sb_get_val(name, declarations), 1)
        arity = (-1 if (al_truthy(extern_p) and (not al_truthy(scalar_p))) else 1)
        item = [
            name,
            None,
            arity,
            0,
            body,
            None,
            None,
            None,
            (extern_p if al_truthy(extern_p) else scalar_p),
            params
        ]
        return xa_trace_retcnt_defs(tail(names), funs, declarations, cons(item, acc))

# Run AIR's return-arity fixed-point analysis across the module so `--trace` wrappers preserve multi-value returns.
def xa_trace_retcounts(mod):
    funs = xa_cmod_xcmfuns(mod)
    declarations = xa_nth_safe(5, xa_cmod_cflags(mod))
    defs = xa_trace_retcnt_defs((None if (funs is None) else map_keys(funs)), funs, declarations, None)
    seed = xa_air_l_fnsigs_to_retmap_defs(defs, {})
    return xa_air_l_retcnt_fp_loop(defs, seed, al_wrap((xa_list_len(defs) + 2)))

# Test whether a compiler runtime flag consumes the following argv element as its value.
def xa_cli_val_flag_p(a):
    return xa_str_in(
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

# Scan an argv tail (excluding `argv[0]`) before `--` for `--no-typecheck`, skipping values of value-taking flags.
def xa_cli_no_typecheck_loop(argv):
    if (pairp(argv) is None):
        return None
    else:
        a = head(argv)
        if al_equal(a, "--"):
            return None
        elif al_equal(a, "--no-typecheck"):
            return True
        elif al_truthy(xa_cli_val_flag_p(a)):
            rest = tail(argv)
            if pairp(rest):
                return xa_cli_no_typecheck_loop(tail(rest))
            else:
                return None
        else:
            return xa_cli_no_typecheck_loop(tail(argv))

# Check the live compiler process argv (skipping `argv[0]`) for `--no-typecheck` directly (safe inside sandbox compile mode 1).
# !caps: !io
def xa_cli_no_typecheck_direct_p():
    av = sys_argv()
    if pairp(av):
        return xa_cli_no_typecheck_loop(tail(av))
    else:
        return None

# Check the compiler process argv (skipping `argv[0]`) for `--no-typecheck`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
# !caps: (!io !try)
def xa_cli_no_typecheck_p():
    r = xa_try((lambda : sys_argv()))
    if (al_eq(r[0], sym("ok")) and pairp(r[1])):
        return xa_cli_no_typecheck_loop(tail(r[1]))
    else:
        return None

# Scan an argv tail (excluding `argv[0]`) before `--` for `--strict-types`, skipping values of value-taking flags.
def xa_cli_strict_types_loop(argv):
    if (pairp(argv) is None):
        return None
    else:
        a = head(argv)
        if al_equal(a, "--"):
            return None
        elif al_equal(a, "--strict-types"):
            return True
        elif al_truthy(xa_cli_val_flag_p(a)):
            rest = tail(argv)
            if pairp(rest):
                return xa_cli_strict_types_loop(tail(rest))
            else:
                return None
        else:
            return xa_cli_strict_types_loop(tail(argv))

# Check the live compiler process argv (skipping `argv[0]`) for `--strict-types` directly (safe inside sandbox compile mode 1).
# !caps: !io
def xa_cli_strict_types_direct_p():
    av = sys_argv()
    if pairp(av):
        return xa_cli_strict_types_loop(tail(av))
    else:
        return None

# Check the compiler process argv (skipping `argv[0]`) for `--strict-types`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
# !caps: (!io !try)
def xa_cli_strict_types_p():
    r = xa_try((lambda : sys_argv()))
    if (al_eq(r[0], sym("ok")) and pairp(r[1])):
        return xa_cli_strict_types_loop(tail(r[1]))
    else:
        return None

# Return `cflags` with slot 6 (`no-tc`) and slot 8 (`strict-tc`) set, preserving slots 0..5, slot 7 (`pend`), slot 9 (`mt-opts`), slot 10 (`acr-preempt`), and slot 11.
def xa_cflags_with_tc(cflags, no_tc, strict_tc):
    pend = xa_nth_safe(7, cflags)
    mt = xa_nth_safe(9, cflags)
    acr = xa_nth_safe(10, cflags)
    if ((no_tc is None) and (strict_tc is None)):
        return cflags
    else:
        return xa_cflags_keep11(xa_cflags_tc_core(cflags, no_tc, strict_tc, pend, mt, acr), cflags)

# Slots 0..10 of `cflags` with `no-tc`/`strict-tc` applied (xa-cflags-with-tc re-attaches slot 11 afterwards).
def xa_cflags_tc_core(cflags, no_tc, strict_tc, pend, mt, acr):
    if (not (acr is None)):
        return [
            xa_nth_safe(0, cflags),
            xa_nth_safe(1, cflags),
            xa_nth_safe(2, cflags),
            xa_nth_safe(3, cflags),
            xa_nth_safe(4, cflags),
            xa_nth_safe(5, cflags),
            al_bool((not (no_tc is None))),
            pend,
            al_bool((not (strict_tc is None))),
            mt,
            acr
        ]
    elif (not (mt is None)):
        return [
            xa_nth_safe(0, cflags),
            xa_nth_safe(1, cflags),
            xa_nth_safe(2, cflags),
            xa_nth_safe(3, cflags),
            xa_nth_safe(4, cflags),
            xa_nth_safe(5, cflags),
            al_bool((not (no_tc is None))),
            pend,
            al_bool((not (strict_tc is None))),
            mt
        ]
    elif (strict_tc is None):
        if (pend is None):
            return [
                xa_nth_safe(0, cflags),
                xa_nth_safe(1, cflags),
                xa_nth_safe(2, cflags),
                xa_nth_safe(3, cflags),
                xa_nth_safe(4, cflags),
                xa_nth_safe(5, cflags),
                True
            ]
        else:
            return [
                xa_nth_safe(0, cflags),
                xa_nth_safe(1, cflags),
                xa_nth_safe(2, cflags),
                xa_nth_safe(3, cflags),
                xa_nth_safe(4, cflags),
                xa_nth_safe(5, cflags),
                True,
                pend
            ]
    else:
        return [
            xa_nth_safe(0, cflags),
            xa_nth_safe(1, cflags),
            xa_nth_safe(2, cflags),
            xa_nth_safe(3, cflags),
            xa_nth_safe(4, cflags),
            xa_nth_safe(5, cflags),
            al_bool((not (no_tc is None))),
            pend,
            True
        ]

# `ncf` with slot 11 (the `fp-contract=fast` key) of the original `cf` re-attached, padding with nil; `ncf` itself when
# `cf` has no slot 11, so every rebuilder keeps the default flag list (and every object) byte-identical.
def xa_cflags_keep11(ncf, cf):
    k = xa_nth_safe(11, cf)
    if (k is None):
        return ncf
    else:
        return xa_xao_cflags_put11(ncf, 0, k, None)

# Report whether static type checking is disabled on `mod` (`cflags` slot 6 = `no-tc`).
def xa_cmod_no_typecheck_p(mod):
    return al_bool((not (xa_nth_safe(6, xa_cmod_cflags(mod)) is None)))

# Report whether strict static type checking is enabled on `mod` (`cflags` slot 8 = `strict-tc`, unless `no-tc` is set).
def xa_cmod_strict_types_p(mod):
    cf = xa_cmod_cflags(mod)
    return (al_bool((xa_nth_safe(6, cf) is None)) and al_bool((not (xa_nth_safe(8, cf) is None))))

# Construct a frozen multi-target/object-mode options record stored in `cflags` slot 9.
def xa_mt_opts_mk(tgt_desc, out_obj_p, lib_mode_p, lib_prefix, minos, sdk_ver):
    return [tgt_desc, out_obj_p, lib_mode_p, lib_prefix, minos, sdk_ver]

# Return the optional multi-target options record from `mod` (`cflags` slot 9), or nil for stock static ELF64.
def xa_cmod_mt_opts(mod):
    return xa_nth_safe(9, xa_cmod_cflags(mod))

# Return the active target descriptor for `mod` (defaulting to x86-64-linux when unset).
def xa_cmod_target_desc(mod):
    mo = xa_cmod_mt_opts(mod)
    if (pairp(mo) and (not (nth(0, mo) is None))):
        return nth(0, mo)
    else:
        return xa_tgt_lookup("x86-64-linux")

# Return non-nil when `mod` is compiling to a relocatable object file (--out-obj).
def xa_cmod_out_obj_p(mod):
    mo = xa_cmod_mt_opts(mod)
    return (pairp(mo) and al_bool((not (nth(1, mo) is None))))

# Return non-nil when `mod` is compiling in C-callable library mode (--lib).
def xa_cmod_lib_mode_p(mod):
    mo = xa_cmod_mt_opts(mod)
    return (pairp(mo) and al_bool((not (nth(2, mo) is None))))

# Return the --lib-prefix identifier string for `mod` (default "").
def xa_cmod_lib_prefix(mod):
    mo = xa_cmod_mt_opts(mod)
    if (pairp(mo) and stringp(nth(3, mo))):
        return nth(3, mo)
    else:
        return ""

# Return the packed Apple LC_BUILD_VERSION minos value for `mod` (0 if unset).
def xa_cmod_minos(mod):
    mo = xa_cmod_mt_opts(mod)
    if (pairp(mo) and numberp(nth(4, mo))):
        return nth(4, mo)
    else:
        return 0

# Return the packed Apple LC_BUILD_VERSION sdk value for `mod` (0 = n/a if unset).
def xa_cmod_sdk_ver(mod):
    mo = xa_cmod_mt_opts(mod)
    if (pairp(mo) and numberp(nth(5, mo))):
        return nth(5, mo)
    else:
        return 0

# Return `mt-opts` with slot 7 (`strict-c-abi`) set when `strict-p` is non-nil, preserving slots 0..6; else `mo` unchanged.
def xa_mt_opts_with_strict_c_abi(mo, strict_p):
    if (strict_p is None):
        return mo
    else:
        return [
            (xa_nth_safe(0, mo) if pairp(mo) else None),
            (xa_nth_safe(1, mo) if pairp(mo) else None),
            (xa_nth_safe(2, mo) if pairp(mo) else None),
            (xa_nth_safe(3, mo) if pairp(mo) else ""),
            (xa_nth_safe(4, mo) if pairp(mo) else 0),
            (xa_nth_safe(5, mo) if pairp(mo) else 0),
            (xa_nth_safe(6, mo) if pairp(mo) else None),
            True
        ]

# Construct `mt-opts` with optional AArch64 LSE/dotprod overrides and CLI `--strict-c-abi` flag attached.
# !caps: (!io !try)
def xa_mt_opts_mk_cli(tgt_desc, out_obj_p, lib_mode_p, lib_prefix, minos, sdk_ver, lse_mode):
    return xa_be_a64_mt_opts_with_dotprod(
        xa_mt_opts_with_strict_c_abi(xa_be_a64_mt_opts_with_lse(
            xa_mt_opts_mk(tgt_desc, out_obj_p, lib_mode_p, lib_prefix, minos, sdk_ver),
            lse_mode
        ), xa_ffi_cli_strict_c_abi_p()),
        xa_be_a64_cli_dotprod_p()
    )

# Return non-nil when `--strict-c-abi` is active on `mod` (`mt-opts` slot 7).
def xa_cmod_strict_c_abi_p(mod):
    mo = xa_cmod_mt_opts(mod)
    return (pairp(mo) and al_bool((not (xa_nth_safe(7, mo) is None))))

# Return `cflags` with slot 9 (`mt-opts`) attached while preserving slots 0..8, slot 10 (`acr-preempt`) and slot 11.
def xa_cflags_with_mt(cflags, mt_opts):
    if (mt_opts is None):
        return cflags
    else:
        acr = xa_nth_safe(10, cflags)
        return xa_cflags_keep11((
            [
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
            if (not (acr is None))
            else [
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
        ), cflags)

# Report whether ACR preemption is active on `mod` (`cflags` slot 10).
def xa_cmod_acr_preempt_p(mod):
    return al_bool((not (xa_nth_safe(10, xa_cmod_cflags(mod)) is None)))

# Return `mod` with `cflags` slot 10 (`acr-preempt`) set while preserving slots 0..9 and slot 11.
def xa_cmod_with_acr_preempt(mod):
    cf = xa_cmod_cflags(mod)
    return xa_cmod_set_cflags(
        mod,
        xa_cflags_keep11([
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
            True
        ], cf)
    )

# Compute and cache per-function return-value counts in `cflags` once when `--trace` is active.
def xa_trace_cache_retcounts(mod):
    if (xa_cmod_trace_fn(mod) is None):
        return mod
    else:
        cf = xa_cmod_cflags(mod)
        return xa_cmod_set_cflags(
            mod,
            xa_cflags_keep11(xa_cflags_with_tc([
                nth(0, cf),
                nth(1, cf),
                nth(2, cf),
                nth(3, cf),
                xa_trace_retcounts(mod),
                xa_nth_safe(5, cf),
                None,
                xa_nth_safe(7, cf)
            ], xa_nth_safe(6, cf), xa_nth_safe(8, cf)), cf)
        )

# Query the number of return value lanes a traced function can produce (1 for scalar, or inferred MV capacity).
def xa_trace_retcnt(name, params, body, mod):
    if al_equal(xa_cmod_declared_retcnt(name, mod), 1):
        return 1
    else:
        cached = xa_nth_safe(4, xa_cmod_cflags(mod))
        counts = (xa_trace_retcounts(mod) if (cached is None) else cached)
        return xa_air_l_retcnt_capacity(xa_air_l_infer_fn_retcnt(body, xa_param_names_list(params, None), counts))

# Generate synthetic `__xa_tr_rN` local variable names to capture all return lanes of a traced function.
def xa_trace_result_names(n, idx, acc):
    if (idx >= n):
        return reverse(acc)
    else:
        return xa_trace_result_names(n, al_wrap((idx + 1)), cons(string_to_symbol(("__xa_tr_r" + str(idx))), acc))

# Rewrite a function body into a `--trace` wrapper that times execution and logs JSON `TRACE {...}` to stderr while preserving MV returns.
def xa_wrap_trace_body(fname, params, tparams, body, retcnt):
    pbnds = xa_trace_param_bnds(params, tparams, None)
    body_expr = ((None if (body is None) else (head(body) if (tail(body) is None) else cons(sym("let"), cons(None, body)))) if (pbnds is None) else ([sym("let"), pbnds, None] if (body is None) else cons(sym("let"), cons(pbnds, body))))
    efn = xa_json_esc_str(fname)
    results = xa_trace_result_names(retcnt, 0, None)
    primary = head(results)
    emit = [
        sym("print-err"),
        [
            sym("cat"),
            ("TRACE {\"fn\":\"" + (efn + "\",\"args\":")),
            [
                sym("cat"),
                sym("__xa_tr_args"),
                [
                    sym("cat"),
                    ",\"ret\":",
                    [
                        sym("cat"),
                        [sym("xa-std-json-str"), [sym("format-sexp"), primary]],
                        [
                            sym("cat"),
                            ",\"ns\":",
                            [sym("cat"), [sym("str"), [sym("-"), [sym("sys-time-ns")], sym("__xa_tr_t0")]], "}"]
                        ]
                    ]
                ]
            ]
        ]
    ]
    result_expr = (
        [sym("let"), [[primary, body_expr]], emit, primary]
        if al_num_eq(retcnt, 1)
        else [sym("mv-let"), results, body_expr, emit, cons(sym("values"), results)]
    )
    return [
        [
            sym("let"),
            [[sym("__xa_tr_args"), [sym("xa-std-json-str"), [sym("format-sexp"), cons(sym("list"), tparams)]]]],
            [sym("let"), [[sym("__xa_tr_t0"), [sym("sys-time-ns")]]], result_expr]
        ]
    ]

# Wrap a function's parameters and body with `--trace` logging if its name matches the active trace filter.
def xa_maybe_trace_fn(fname, params, body, mod):
    if al_truthy(xa_trace_matches_p(xa_cmod_trace_fn(mod), fname)):
        tparams = xa_trace_fresh_params(params, 0, None)
        retcnt = xa_trace_retcnt(fname, params, body, mod)
        return cons(tparams, xa_wrap_trace_body(fname, params, tparams, body, retcnt))
    else:
        return cons(params, body)

# Build a module-scoped or XAO-prefixed internal symbol label for literals, strings, symbols, or quotes.
def xa_obj_sym(pfx, id, mod):
    op = xa_cmod_xcmobjpfx(mod)
    if al_equal(al_len(op), 0):
        return (pfx + str(id))
    else:
        return xa_cat3(op, pfx, str(id))

# Check whether a function name is module-private (`defun-local`/`def-`) in the current compilation unit.
def xa_is_local_fn_p(fname, mod):
    hit = xa_sb_get(fname, xa_cmod_xcmlocals(mod))
    if (hit is None):
        return None
    else:
        return tail(hit)

# Resolve the assembly/link label for a function entry point in standalone or XAO object-module mode.
def xa_fn_lbl_of(fid, fname, mod):
    op = xa_cmod_xcmobjpfx(mod)
    if al_equal(al_len(op), 0):
        return ("xfn_" + str(fid))
    elif al_truthy(xa_is_local_fn_p(fname, mod)):
        return xa_cat3(op, "xfn:", fname)
    else:
        return ("xfn:" + fname)

# Resolve the static closure-object label for a top-level function in standalone or XAO object-module mode.
def xa_clo_lbl_of(fid, fname, mod):
    op = xa_cmod_xcmobjpfx(mod)
    if al_equal(al_len(op), 0):
        return ("xclo_" + str(fid))
    elif al_truthy(xa_is_local_fn_p(fname, mod)):
        return xa_cat3(op, "xclo:", fname)
    else:
        return ("xclo:" + fname)

# Reserve one stack spill slot in the function context and advance the high-water max-slot watermark.
def xa_ctx_alloc_slot(ctx):
    s = xa_fnctx_xfcslot(ctx)
    ns = (s + 1)
    mx = xa_max2(xa_fnctx_xfcmaxslot(ctx), ns)
    nctx = xa_fnctx_upd(ctx, _slot, ns, _maxslot, mx)
    return cons(s, nctx)

# Reserve a contiguous run of stack spill slots in the function context and update the max-slot watermark.
def xa_ctx_alloc_slots(cnt, ctx):
    s = xa_fnctx_xfcslot(ctx)
    ns = (s + cnt)
    mx = xa_max2(xa_fnctx_xfcmaxslot(ctx), ns)
    nctx = xa_fnctx_upd(ctx, _slot, ns, _maxslot, mx)
    return cons(s, nctx)

# Rewind the active stack-slot cursor after a scoped subexpression while preserving the max-slot watermark.
def xa_ctx_restore_slot(saved, ctx):
    return xa_fnctx_upd(ctx, _slot, saved)

# Materialize an integer literal into a target register, using a tagged fixnum immediate or an interned bignum load.
def xa_cg_int_into(n, reg, mod):
    if al_truthy(xa_fixnum_fits(n)):
        return xa_cg_int_fix_into(n, reg, mod)
    else:
        pair = xa_cmod_intern_big(str(n), mod)
        bid = head(pair)
        mod2 = tail(pair)
        lbl = xa_obj_sym("xbig_", bid, mod2)
        return xa_emit(mod2, mov_rrip(reg, lbl))

# Load a small integer literal as a shifted tagged fixnum (n * 8) directly into a register.
def xa_cg_int_fix_into(n, reg, mod):
    n8 = (n * 8)
    return xa_emit(mod, mov_ri(reg, n8))

# Materialize an integer literal into the primary result register rax.
def xa_cg_int(n, mod):
    return xa_cg_int_into(n, 0, mod)

# Materialize a string literal into a register, loading the static empty-string singleton or an interned tagged string pointer.
def xa_cg_str_into(s, reg, mod):
    if al_equal(al_len(s), 0):
        return xa_emit(mod, mov_rrip(reg, "rt_val_empty_str"))
    else:
        pair = xa_cmod_intern_str(s, mod)
        sid = head(pair)
        mod2 = tail(pair)
        lbl = xa_obj_sym("xstr_", sid, mod2)
        mod3 = xa_emit(mod2, lea_rip(reg, lbl))
        return xa_emit(mod3, add_ri(reg, 2))

# Materialize a string literal into rax.
def xa_cg_str(s, mod):
    return xa_cg_str_into(s, 0, mod)

# Materialize a case-folded symbol literal into a register from the interned symbol table or rt_val_t.
def xa_cg_sym_lit_into(sname, reg, mod):
    low = string_downcase(sname)
    if al_equal(low, "t"):
        return xa_emit(mod, mov_rrip(reg, "rt_val_t"))
    else:
        pair = xa_cmod_intern_sym(low, mod)
        sid = head(pair)
        mod2 = tail(pair)
        lbl = xa_obj_sym("xsym_", sid, mod2)
        return xa_emit(mod2, mov_rrip(reg, lbl))

# Materialize a symbol literal into rax.
def xa_cg_sym_lit(sname, mod):
    return xa_cg_sym_lit_into(sname, 0, mod)

# Emit startup code interning every module symbol literal directly onto a reverse IR accumulator without copying `mod`.
def xa_init_syms_buf(symord, objpfx, buf):
    if (symord is None):
        return buf
    else:
        ent = head(symord)
        sid = head(ent)
        nm = tail(ent)
        idstr = str(sid)
        slbl = (("xsym_" + idstr) if al_num_eq(al_len(objpfx), 0) else xa_cat3(objpfx, "xsym_", idstr))
        nlbl = (("xsymn_" + idstr) if al_num_eq(al_len(objpfx), 0) else xa_cat3(objpfx, "xsymn_", idstr))
        b1 = xa_asm(buf, lea_rip(7, nlbl), mov_ri(6, al_len(nm)), call("rt_intern_buf"), mov_ripr(slbl, 0))
        return xa_init_syms_buf(tail(symord), objpfx, b1)

# Emit startup code parsing every module bignum literal directly onto a reverse IR accumulator without copying `mod`.
def xa_init_bigs_buf(bigord, objpfx, buf):
    if (bigord is None):
        return buf
    else:
        ent = head(bigord)
        bid = head(ent)
        dec = tail(ent)
        idstr = str(bid)
        blbl = (("xbig_" + idstr) if al_num_eq(al_len(objpfx), 0) else xa_cat3(objpfx, "xbig_", idstr))
        nlbl = (("xbign_" + idstr) if al_num_eq(al_len(objpfx), 0) else xa_cat3(objpfx, "xbign_", idstr))
        b1 = xa_asm(buf, lea_rip(7, nlbl), mov_ri(6, al_len(dec)), call("rt_cstr_to_num"), mov_ripr(blbl, 0))
        return xa_init_bigs_buf(tail(bigord), objpfx, b1)

# Format a quote/literal data label from prefix, numeric id, and optional XAO object prefix.
def xa_init_qenv_lbl(pfx, id, objpfx):
    if al_num_eq(al_len(objpfx), 0):
        return (pfx + str(id))
    else:
        return xa_cat3(objpfx, pfx, str(id))

# Pre-intern literals inside elements of a quoted list or vector while tracking max spill slot and node weight.
def xa_init_preintern_qelems(xs, slot, maxs, w, mod):
    if (xs is None):
        return [maxs, w, mod]
    else:
        r = xa_init_preintern_qval(head(xs), slot, maxs, w, mod)
        return xa_init_preintern_qelems(tail(xs), slot, nth(0, r), nth(1, r), nth(2, r))

# Pre-intern a quoted map literal's key-value pair list in exact `xa-init-build-qmap` order.
def xa_init_preintern_qmap(pairs, slot, maxs, w, mod):
    return xa_init_preintern_qval(pairs, slot, maxs, al_wrap((w + 2)), mod)

# Pre-intern a quoted vector literal's elements and compute exact stack-slot watermark: a staged literal
# (`xa-init-qvec-staged-p`) holds its `n` elements in slots `slot..slot+n-1`, an in-place one only its heap vector in
# `slot`, and its elements build above those slots.
def xa_init_preintern_qvec(elems, slot, maxs, w, mod):
    if (xa_chk_plen(elems, 0) < 0):
        raise RuntimeError("Malformed vector literal: improper argument list")
    else:
        n = xa_list_len(elems)
        if al_num_eq(n, 0):
            return [maxs, al_wrap((w + 3)), mod]
        else:
            slot1 = (al_wrap((slot + n)) if al_truthy(xa_init_qvec_staged_p(slot, n)) else al_wrap((slot + 1)))
            max1 = (slot1 if (slot1 > maxs) else maxs)
            return xa_init_preintern_qelems(elems, slot1, max1, al_wrap((w + 3)), mod)

# Pre-intern a quoted list spine (tail first, then elements right-to-left) matching `xa-init-build-qlist-spine` exactly.
def xa_init_preintern_qlist(qv, slot, maxs, w, mod):
    sp = xa_qpair_split(qv, None)
    revs = head(sp)
    tail_2 = tail(sp)
    slot1 = al_wrap((slot + 1))
    max1 = (slot1 if (slot1 > maxs) else maxs)
    rt = xa_init_preintern_qval(tail_2, slot1, max1, al_wrap((w + 1)), mod)
    return xa_init_preintern_qelems(revs, slot1, nth(0, rt), nth(1, rt), nth(2, rt))

# Pre-intern every symbol, string, and bignum inside a quoted datum and return `(maxs weight mod)` without emitting IR.
def xa_init_preintern_qval(qv, slot, maxs, w, mod):
    if (qv is None):
        return [maxs, al_wrap((w + 1)), mod]
    elif numberp(qv):
        return [
            maxs,
            al_wrap((w + 1)),
            (mod if al_truthy(xa_fixnum_fits(qv)) else tail(xa_cmod_intern_big(str(qv), mod)))
        ]
    elif stringp(qv):
        return [maxs, al_wrap((w + 1)), (mod if al_num_eq(al_len(qv), 0) else tail(xa_cmod_intern_str(qv, mod)))]
    elif symbolp(qv):
        low = string_downcase(str(qv))
        return [maxs, al_wrap((w + 1)), (mod if al_equal(low, "t") else tail(xa_cmod_intern_sym(low, mod)))]
    elif f64p(qv):
        return [maxs, al_wrap((w + 2)), mod]
    elif (pairp(qv) is None):
        raise RuntimeError(("Unsupported quoted literal value: " + format_sexp(qv)))
    elif (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_vec_lit")):
        return xa_init_preintern_qvec(tail(qv), slot, maxs, w, mod)
    elif (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_map_lit")):
        return xa_init_preintern_qmap(tail(qv), slot, maxs, w, mod)
    else:
        return xa_init_preintern_qlist(qv, slot, maxs, w, mod)

# Pre-intern all module quotes in emission order, returning `(maxs total-weight weighted-quos mod)`.
def xa_init_preintern_quotes(quos, slot, maxs, totw, wacc, mod):
    if (quos is None):
        return [maxs, totw, reverse(wacc), mod]
    else:
        ent = head(quos)
        r = xa_init_preintern_qval(tail(ent), slot, maxs, 0, mod)
        nmax = nth(0, r)
        qw = nth(1, r)
        nmod = nth(2, r)
        return xa_init_preintern_quotes(tail(quos), slot, nmax, al_wrap((totw + qw)), cons(cons(qw, ent), wacc), nmod)

# Emit a pre-interned string literal load into register `reg` as pre-normalized numeric IR onto a reverse accumulator.
def xa_init_emit_str_buf(s, reg, qenv, acc):
    if al_num_eq(al_len(s), 0):
        return cons([16, reg, "rt_val_empty_str"], acc)
    else:
        lbl = xa_init_qenv_lbl("xstr_", (al_at(qenv, 1)).get(s), al_at(qenv, 3))
        return cons([11, reg, 2], cons([15, reg, lbl], acc))

# Test whether a quoted datum can load directly into any GPR without runtime calls, GC, or clobbering rax/rsi.
def xa_init_qval_atom_p(qv):
    return (
        al_bool((qv is None)) or
        ((numberp(qv) and al_bool((not f64p(qv)))) or (stringp(qv) or symbolp(qv)))
    )

# Emit a quoted map literal into rax as pre-normalized numeric IR onto a reverse accumulator.
def xa_init_emit_qmap_buf(pairs, slot, qenv, acc):
    a1 = xa_init_emit_qval_dst(pairs, 7, slot, qenv, acc)
    return cons([9, "rt_b_map_from_pairs"], a1)

# Emit quoted vector elements into descending stack slots as pre-normalized numeric IR onto a reverse accumulator.
def xa_init_emit_qvec_loop_buf(elems, sl, slot1, qenv, acc):
    if (elems is None):
        return acc
    else:
        __th_1 = acc
        __th_2 = xa_init_emit_qval_dst(head(elems), 0, slot1, qenv, __th_1)
        __th_3 = cons([3, 5, xa_slot_off(sl), 0], __th_2)
        return xa_init_emit_qvec_loop_buf(tail(elems), al_wrap((sl - 1)), slot1, qenv, __th_3)

# Emit a quoted vector literal `#(...)` into rax as pre-normalized numeric IR onto a reverse accumulator. A literal too
# wide for init-frame staging (`xa-init-qvec-staged-p`) is built in place by `xa-init-emit-qvec-heap-buf`.
def xa_init_emit_qvec_buf(elems, slot, qenv, acc):
    n = xa_list_len(elems)
    if al_num_eq(n, 0):
        return cons([9, "rt_b_vec"], cons([4, 6, 0], cons([4, 7, 0], acc)))
    elif al_truthy(xa_init_qvec_staged_p(slot, n)):
        slot1 = al_wrap((slot + n))
        topsl = al_wrap((slot1 - 1))
        a1 = xa_init_emit_qvec_loop_buf(elems, topsl, slot1, qenv, acc)
        return cons([9, "rt_b_vec"], cons([14, 6, 5, xa_slot_off(topsl)], cons([4, 7, n], a1)))
    else:
        return xa_init_emit_qvec_heap_buf(elems, n, slot, qenv, acc)

# Emit an in-place quoted vector build as pre-normalized numeric IR: `rt_w2p_alloc_vec_nil` allocates the nil-filled
# `n`-element vector (from the old generation when it outgrows the nursery) into GC slot `slot`, then every element,
# built above that slot, is stored through the `rt_rem_slot` write barrier at the vector's current address, reloaded
# from the slot after each build since a collection may move it. Leaves the vector in rax.
def xa_init_emit_qvec_heap_buf(elems, n, slot, qenv, acc):
    voff = xa_slot_off(slot)
    __th_1 = acc
    __th_2 = cons([4, 7, n], __th_1)
    __th_3 = cons([9, "rt_w2p_alloc_vec_nil"], __th_2)
    __th_4 = cons([3, 5, voff, 0], __th_3)
    __th_5 = xa_init_emit_qvec_heap_loop_buf(elems, 0, voff, al_wrap((slot + 1)), qenv, __th_4)
    return cons([2, 0, 5, voff], __th_5)

# Store quoted vector elements `i..` into the heap vector rooted at `[rbp+voff]`: build the element into rsi (nested
# data uses slots from `slot1`), load the vector, point rdi at its element `i` (tagged address + 16 - 5 + 8i) and
# call `rt_rem_slot`, which stores and records the slot when an old-generation vector receives a nursery object.
def xa_init_emit_qvec_heap_loop_buf(elems, i, voff, slot1, qenv, acc):
    if (elems is None):
        return acc
    else:
        __th_1 = acc
        __th_2 = xa_init_emit_qval_dst(head(elems), 6, slot1, qenv, __th_1)
        __th_3 = cons([2, 7, 5, voff], __th_2)
        __th_4 = cons([11, 7, al_wrap((11 + al_wrap((8 * i))))], __th_3)
        __th_5 = cons([9, "rt_rem_slot"], __th_4)
        return xa_init_emit_qvec_heap_loop_buf(tail(elems), al_wrap((i + 1)), voff, slot1, qenv, __th_5)

# Emit a quoted list's right-to-left `rt_b_cons` loop directly as pre-normalized numeric IR, keeping atom-car
# steps in registers (`mov rsi, rax`) and spilling to GC-rooted `[rbp+toff]` only before compound-car calls.
def xa_init_emit_qlist_cons_buf(revs, toff, slot1, qenv, acc):
    if (revs is None):
        return acc
    else:
        el = head(revs)
        if al_truthy(xa_init_qval_atom_p(el)):
            __th_1 = acc
            __th_2 = cons([1, 6, 0], __th_1)
            __th_3 = xa_init_emit_qval_dst(el, 7, slot1, qenv, __th_2)
            __th_4 = cons([9, "rt_b_cons"], __th_3)
            return xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, __th_4)
        else:
            a1 = cons([3, 5, toff, 0], acc)
            a2 = xa_init_emit_qval_dst(el, 7, slot1, qenv, a1)
            a3 = cons([9, "rt_b_cons"], cons([2, 6, 5, toff], a2))
            return xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, a3)

# Emit a quoted list spine into rax as pre-normalized numeric IR without `xa-cmod` or `xa-fnctx` allocations.
def xa_init_emit_qlist_buf(qv, slot, qenv, acc):
    sp = xa_qpair_split(qv, None)
    revs = head(sp)
    tail_2 = tail(sp)
    toff = xa_slot_off(slot)
    slot1 = al_wrap((slot + 1))
    el0 = head(revs)
    if al_truthy(xa_init_qval_atom_p(el0)):
        __th_1 = acc
        __th_2 = xa_init_emit_qval_dst(tail_2, 6, slot1, qenv, __th_1)
        __th_3 = xa_init_emit_qval_dst(el0, 7, slot1, qenv, __th_2)
        __th_4 = cons([9, "rt_b_cons"], __th_3)
        return xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, __th_4)
    else:
        a1 = xa_init_emit_qval_dst(tail_2, 0, slot1, qenv, acc)
        a2 = cons([3, 5, toff, 0], a1)
        a3 = xa_init_emit_qval_dst(el0, 7, slot1, qenv, a2)
        a4 = cons([9, "rt_b_cons"], cons([2, 6, 5, toff], a3))
        return xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, a4)

# Emit pre-normalized numeric IR materializing a pre-interned quoted datum into GPR `dst` (0=rax, 6=rsi, 7=rdi).
def xa_init_emit_qval_dst(qv, dst, slot, qenv, acc):
    if (qv is None):
        return cons([4, dst, 7], acc)
    elif (numberp(qv) and (not f64p(qv))):
        if al_truthy(xa_fixnum_fits(qv)):
            return cons([4, dst, (qv * 8)], acc)
        else:
            lbl = xa_init_qenv_lbl("xbig_", (al_at(qenv, 2)).get(str(qv)), al_at(qenv, 3))
            return cons([16, dst, lbl], acc)
    elif stringp(qv):
        return xa_init_emit_str_buf(qv, dst, qenv, acc)
    elif symbolp(qv):
        low = string_downcase(str(qv))
        if al_equal(low, "t"):
            return cons([16, dst, "rt_val_t"], acc)
        else:
            lbl = xa_init_qenv_lbl("xsym_", (al_at(qenv, 0)).get(low), al_at(qenv, 3))
            return cons([16, dst, lbl], acc)
    elif f64p(qv):
        a1 = cons([9, "rt_f64_box"], cons([79, 0, 0], cons([4, 0, xa_be_a64_f64_to_bits(qv)], acc)))
        if al_num_eq(dst, 0):
            return a1
        else:
            return cons([1, dst, 0], a1)
    elif (pairp(qv) is None):
        raise RuntimeError(("Unsupported quoted literal value: " + format_sexp(qv)))
    elif (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_vec_lit")):
        a1 = xa_init_emit_qvec_buf(tail(qv), slot, qenv, acc)
        if al_num_eq(dst, 0):
            return a1
        else:
            return cons([1, dst, 0], a1)
    elif (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_map_lit")):
        a1 = xa_init_emit_qmap_buf(tail(qv), slot, qenv, acc)
        if al_num_eq(dst, 0):
            return a1
        else:
            return cons([1, dst, 0], a1)
    else:
        a1 = xa_init_emit_qlist_buf(qv, slot, qenv, acc)
        if al_num_eq(dst, 0):
            return a1
        else:
            return cons([1, dst, 0], a1)

# Emit IR materializing a pre-interned quoted datum into `rax` directly onto a reverse IR accumulator.
def xa_init_emit_qval_buf(qv, slot, qenv, acc):
    return xa_init_emit_qval_dst(qv, 0, slot, qenv, acc)

# Stream-compile a slice of quotes one quote at a time directly from pre-normalized label-free IR into `csst`.
def xa_init_par_quotes_loop(quos, slot, o2p, qenv, csst):
    if (quos is None):
        return csst
    else:
        ent = head(quos)
        qid = head(ent)
        qv = tail(ent)
        qlbl = xa_init_qenv_lbl("xq_", qid, al_at(qenv, 3))
        a1 = xa_init_emit_qval_dst(qv, 0, slot, qenv, None)
        a2 = cons([17, qlbl, 0], a1)
        ir = reverse(a2)
        nsst = xa_stream_add_fn_ir_norm(ir, head(csst), 0, nth(1, csst), nth(2, csst))
        return xa_init_par_quotes_loop(tail(quos), slot, o2p, qenv, nsst)

# `pmap-vec` worker compiling one contiguous weight-balanced quote chunk into packed `(cpos plen pvec rels)` bytes.
def xa_init_par_quote_chunk(task):
    quos = nth(0, task)
    slot = nth(1, task)
    o2p = nth(2, task)
    qenv = nth(3, task)
    csst = xa_init_par_quotes_loop(quos, slot, o2p, qenv, xa_stream_new(0, None))
    cpos = head(csst)
    packed = xa_par_pack_cacc(nth(2, csst), 0, None, None)
    return [cpos, nth(0, packed), nth(1, packed), nth(2, packed)]

# Partition weighted quotes into up to `remk` contiguous order-preserving chunks balanced by node weight.
def xa_init_split_wquos(wquos, remk, target, cur, curw, acc):
    if (wquos is None):
        return reverse((acc if (cur is None) else cons(reverse(cur), acc)))
    elif (remk <= 1):
        return xa_init_split_wquos(tail(wquos), 1, target, cons(tail(head(wquos)), cur), curw, acc)
    else:
        it = head(wquos)
        w = head(it)
        ent = tail(it)
        nw = al_wrap((curw + w))
        if ((not (cur is None)) and (nw >= target)):
            return xa_init_split_wquos(tail(wquos), al_wrap((remk - 1)), target, [ent], w, cons(reverse(cur), acc))
        else:
            return xa_init_split_wquos(tail(wquos), remk, target, cons(ent, cur), nw, acc)

# Build a vector of parallel quote-worker tasks from partitioned quote chunks.
def xa_init_mk_qtasks(chunks, slot, o2p, qenv, acc):
    if (chunks is None):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_init_mk_qtasks(tail(chunks), slot, o2p, qenv, cons([head(chunks), slot, o2p, qenv], acc))

# Append packed quote chunks onto streaming assembler state `sst` in exact order without unpacking into cons cells.
def xa_init_merge_qchunks(res_vec, idx, n, vbase, pos, gtbl, acc):
    if (idx >= n):
        return [pos, gtbl, acc]
    else:
        ch = al_at(res_vec, idx)
        cpos = nth(0, ch)
        plen = nth(1, ch)
        pvec = nth(2, ch)
        rels = nth(3, ch)
        cvbase = al_wrap((vbase + pos))
        nacc = (acc if al_num_eq(plen, 0) else cons([pvec, plen, rels, cvbase], acc))
        return xa_init_merge_qchunks(res_vec, al_wrap((idx + 1)), n, vbase, al_wrap((pos + cpos)), gtbl, nacc)

# Stream pre-interned quotes sequentially on the main thread when total quote weight is small (avoids a pmap-vec barrier).
def xa_init_stream_seq_quotes(quos, slot, qenv, vbase, sst):
    if (quos is None):
        return sst
    else:
        ent = head(quos)
        qlbl = xa_init_qenv_lbl("xq_", head(ent), al_at(qenv, 3))
        a1 = xa_init_emit_qval_dst(tail(ent), 0, slot, qenv, None)
        ir = reverse(cons([17, qlbl, 0], a1))
        nsst = xa_stream_add_fn_ir_norm(ir, head(sst), vbase, nth(1, sst), nth(2, sst))
        return xa_init_stream_seq_quotes(tail(quos), slot, qenv, vbase, nsst)

# Compile pre-interned weighted quotes in parallel chunks when total weight justifies thread-pool dispatch, else sequentially.
def xa_init_stream_par_quotes(wquos, rquos, totw, slot, o2p, mod, vbase, sst):
    qenv = [xa_cmod_xcmsyms(mod), xa_cmod_xcmstrs(mod), xa_cmod_xcmbigs(mod), xa_cmod_xcmobjpfx(mod)]
    if (totw < 800):
        return xa_init_stream_seq_quotes(rquos, slot, qenv, vbase, sst)
    else:
        nw = (8 if (totw >= 4000) else 4)
        target = (lambda t0: (1 if (t0 < 1) else t0))(al_wrap((al_wrap((totw + al_wrap((nw - 1)))) // nw)))
        chunks = xa_init_split_wquos(wquos, nw, target, None, 0, None)
        tasks = xa_init_mk_qtasks(chunks, slot, o2p, qenv, None)
        res_vec = pmap_vec(xa_init_par_quote_chunk, tasks)
        return xa_init_merge_qchunks(res_vec, 0, al_len(res_vec), vbase, head(sst), nth(1, sst), nth(2, sst))

# Emit startup initialization code materializing an arbitrary quoted datum (atoms, f64, vectors, maps, and lists) into rax.
# An f64 is boxed directly from its exact IEEE-754 bits via `rt_f64_box` (avoids pulling the decimal parser/BigInt stack).
def xa_init_build_qval(qv, ctx, mod):
    if (qv is None):
        return cons(ctx, xa_emit(mod, mov_ri(0, 7)))
    elif numberp(qv):
        return cons(ctx, xa_cg_int(qv, mod))
    elif stringp(qv):
        return cons(ctx, xa_cg_str(qv, mod))
    elif symbolp(qv):
        return cons(ctx, xa_cg_sym_lit(str(qv), mod))
    elif f64p(qv):
        return cons(ctx, xa_emit(mod, mov_ri(0, xa_be_a64_f64_to_bits(qv)), movq_xr(0, 0), call("rt_f64_box")))
    elif (pairp(qv) is None):
        raise RuntimeError(("Unsupported quoted literal value: " + format_sexp(qv)))
    elif (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_vec_lit")):
        return xa_init_build_qvec(tail(qv), ctx, mod)
    elif (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_map_lit")):
        return xa_init_build_qmap(tail(qv), ctx, mod)
    else:
        return xa_init_build_qlist_spine(qv, ctx, mod)

# Emit startup code constructing a quoted map literal by building its key-value pair list and calling `rt_b_map_from_pairs`.
def xa_init_build_qmap(pairs, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    rr = xa_init_build_qval(pairs, ctx, mod)
    ctx1 = xa_ctx_restore_slot(saved, head(rr))
    m1 = xa_emit(tail(rr), mov_rr(7, 0), call("rt_b_map_from_pairs"))
    return cons(ctx1, m1)

# Emit startup code evaluating quoted vector elements into descending stack slots for `rt_b_vec`.
def xa_init_build_qvec_loop(elems, sl, ctx, mod):
    if (elems is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        rr = xa_init_build_qval(head(elems), ctx, mod)
        ctx1 = xa_ctx_restore_slot(saved, head(rr))
        m1 = xa_emit(tail(rr), mov_mr(5, xa_slot_off(sl), 0))
        return xa_init_build_qvec_loop(tail(elems), (sl - 1), ctx1, m1)

# Emit startup code constructing a quoted `#(...)` vector literal via `rt_b_vec`, or in place
# (`xa-init-build-qvec-heap`) when its elements would overrun the init-frame staging budget.
def xa_init_build_qvec(elems, ctx, mod):
    if (xa_chk_plen(elems, 0) < 0):
        raise RuntimeError("Malformed vector literal: improper argument list")
    else:
        n = xa_list_len(elems)
        if al_equal(n, 0):
            return xa_init_build_qvec0_in(ctx, mod)
        elif (not al_truthy(xa_init_qvec_staged_p(xa_fnctx_xfcslot(ctx), n))):
            return xa_init_build_qvec_heap(elems, n, ctx, mod)
        else:
            saved = xa_fnctx_xfcslot(ctx)
            sp = xa_ctx_alloc_slots(n, ctx)
            base = head(sp)
            ctx1 = tail(sp)
            topsl = ((base + n) - 1)
            ev = xa_init_build_qvec_loop(elems, topsl, ctx1, mod)
            ctx2 = xa_ctx_restore_slot(saved, head(ev))
            return cons(
                ctx2,
                xa_emit(xa_emit(tail(ev), mov_ri(7, n)), lea_rm(6, 5, xa_slot_off(topsl)), call("rt_b_vec"))
            )

# Emit startup code building a quoted vector literal too wide for init-frame staging (`xa-init-qvec-staged-p`) in
# place: `rt_w2p_alloc_vec_nil` allocates it nil-filled into one reserved GC slot, then each element, built above that
# slot, is stored through the `rt_rem_slot` barrier at the vector's current (reloaded) address. Leaves it in rax.
def xa_init_build_qvec_heap(elems, n, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    sp = xa_ctx_alloc_slot(ctx)
    voff = xa_slot_off(head(sp))
    m1 = xa_emit(mod, mov_ri(7, n), call("rt_w2p_alloc_vec_nil"), mov_mr(5, voff, 0))
    ev = xa_init_build_qvec_heap_loop(elems, 0, voff, tail(sp), m1)
    ctx2 = xa_ctx_restore_slot(saved, head(ev))
    return cons(ctx2, xa_emit(tail(ev), mov_rm(0, 5, voff)))

# Emit startup code storing quoted vector elements `i..` into the heap vector rooted at `[rbp+voff]`: build the
# element into rax, move it to rsi, point rdi at element `i` of the reloaded vector (tagged address + 16 - 5 + 8i)
# and call `rt_rem_slot`, which stores it and records the slot when an old-generation vector gets a nursery object.
def xa_init_build_qvec_heap_loop(elems, i, voff, ctx, mod):
    if (elems is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        rr = xa_init_build_qval(head(elems), ctx, mod)
        ctx1 = xa_ctx_restore_slot(saved, head(rr))
        m1 = xa_emit(
            tail(rr),
            mov_rr(6, 0),
            mov_rm(7, 5, voff),
            add_ri(7, al_wrap((11 + al_wrap((8 * i))))),
            call("rt_rem_slot")
        )
        return xa_init_build_qvec_heap_loop(tail(elems), al_wrap((i + 1)), voff, ctx1, m1)

# Fast path emitting startup construction of an empty quoted vector `#()`.
def xa_init_build_qvec0_in(ctx, mod):
    return cons(ctx, xa_emit(mod, mov_ri(7, 0), mov_ri(6, 0), call("rt_b_vec")))

# Iteratively split a quoted list spine into reversed elements and final tail, stopping before embedded `__xa_vec_lit`/`__xa_map_lit`.
def xa_qpair_split(xs, acc):
    if (pairp(xs) is None):
        return cons(acc, xs)
    elif (symbolp(head(xs)) and
        (al_equal(str(head(xs)), "__xa_vec_lit") or al_equal(str(head(xs)), "__xa_map_lit"))):
        return cons(acc, xs)
    else:
        return xa_qpair_split(tail(xs), cons(head(xs), acc))

# Build a quoted list spine right-to-left from reversed elements using `rt_b_cons` against a spilled tail slot.
def xa_init_qlist_cons_loop(revs, stail, ctx, mod):
    if (revs is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_init_build_qval(head(revs), ctx, mod)
        ctx1 = xa_ctx_restore_slot(saved, head(r1))
        m1 = xa_emit(tail(r1), mov_rr(7, 0))
        m2 = xa_emit(m1, mov_rm(6, 5, xa_slot_off(stail)))
        m3 = xa_emit(m2, call("rt_b_cons"))
        if (tail(revs) is None):
            return cons(ctx1, m3)
        else:
            m4 = xa_emit(m3, mov_mr(5, xa_slot_off(stail), 0))
            return xa_init_qlist_cons_loop(tail(revs), stail, ctx1, m4)

# Emit iterative startup code constructing a quoted proper or dotted list without deep recursion.
def xa_init_build_qlist_spine(qv, ctx, mod):
    sp = xa_qpair_split(qv, None)
    revs = head(sp)
    tail_2 = tail(sp)
    saved = xa_fnctx_xfcslot(ctx)
    slp = xa_ctx_alloc_slot(ctx)
    stail = head(slp)
    ctx1 = tail(slp)
    rt = xa_init_build_qval(tail_2, ctx1, mod)
    ctx2 = xa_ctx_restore_slot(xa_fnctx_xfcslot(ctx1), head(rt))
    m1 = xa_emit(tail(rt), mov_mr(5, xa_slot_off(stail), 0))
    rl = xa_init_qlist_cons_loop(revs, stail, ctx2, m1)
    return cons(xa_ctx_restore_slot(saved, head(rl)), tail(rl))

# Emit startup code populating every `xq_*` quoted-aggregate global slot in the module.
def xa_init_quotes_loop(quos, ctx, mod):
    if (quos is None):
        return cons(ctx, mod)
    else:
        ent = head(quos)
        qid = head(ent)
        qv = tail(ent)
        saved = xa_fnctx_xfcslot(ctx)
        rr = xa_init_build_qval(qv, ctx, mod)
        ctx1 = xa_ctx_restore_slot(saved, head(rr))
        qlbl = xa_obj_sym("xq_", qid, tail(rr))
        m1 = xa_emit(tail(rr), mov_ripr(qlbl, 0))
        return xa_init_quotes_loop(tail(quos), ctx1, m1)

# Append top-level expression code to the init function, skipping it in sandbox-worker child processes when `rt_opt_sbworker != 0`.
def xa_emit_init_topcode(topcode, allowskip, mod, buf):
    if (topcode is None):
        return cons(buf, mod)
    elif (allowskip is None):
        return cons(xa_rev_prepend(topcode, buf), mod)
    else:
        lp = xa_cmod_label(".Lst", mod)
        skiplbl = head(lp)
        mod2 = tail(lp)
        b1 = cons([16, 0, "rt_opt_sbworker"], buf)
        b2 = cons([10, 0, 0], b1)
        b3 = cons([5, "ne", skiplbl], b2)
        b4 = xa_rev_prepend(topcode, b3)
        return cons(cons([0, skiplbl], b4), mod2)

# Reject any mutable top-level globals at data-emission time under Alien's strict purity guarantee.
def xa_emit_data_globs(globord, mod, acc):
    if (globord is None):
        return acc
    else:
        raise RuntimeError(("Pure error: mutable globals are not supported: " + tail(head(globord))))

# Emit zero-initialized 8-byte data slots (`xbig_*`) for interned bignum literals.
def xa_emit_data_bigslots(bigord, mod, acc):
    if (bigord is None):
        return acc
    else:
        bid = head(head(bigord))
        lbl = xa_obj_sym("xbig_", bid, mod)
        return xa_asm(acc, label(lbl), quad_data(0), xa_emit_data_bigslots(tail(bigord), mod))

# Emit nil-initialized (7) 8-byte data slots (`xq_*`) for startup-built quoted aggregates.
def xa_emit_data_quoslots(quos, mod, acc):
    if (quos is None):
        return acc
    else:
        qid = head(head(quos))
        lbl = xa_obj_sym("xq_", qid, mod)
        return xa_asm(acc, label(lbl), quad_data(7), xa_emit_data_quoslots(tail(quos), mod))

# Emit nil-initialized (7) 8-byte data slots (`xsym_*`) for interned module symbols.
def xa_emit_data_symslots(symord, mod, acc):
    if (symord is None):
        return acc
    else:
        ent = head(symord)
        sid = head(ent)
        slbl = xa_obj_sym("xsym_", sid, mod)
        return xa_asm(acc, label(slbl), quad_data(7), xa_emit_data_symslots(tail(symord), mod))

# Emit NUL-terminated C-string name buffers (`xsymn_*`) passed to `rt_intern_buf` at startup.
def xa_emit_data_symstrs(symord, mod, acc):
    if (symord is None):
        return acc
    else:
        ent = head(symord)
        sid = head(ent)
        nm = tail(ent)
        nlbl = xa_obj_sym("xsymn_", sid, mod)
        buf = xa_rt_data_cstr(nlbl, nm, acc)
        return xa_emit_data_symstrs(tail(symord), mod, buf)

# Emit NUL-terminated decimal C-string buffers (`xbign_*`) passed to `rt_cstr_to_num` at startup.
def xa_emit_data_bigstrs(bigord, mod, acc):
    if (bigord is None):
        return acc
    else:
        ent = head(bigord)
        bid = head(ent)
        dec = tail(ent)
        nlbl = xa_obj_sym("xbign_", bid, mod)
        buf = xa_rt_data_cstr(nlbl, dec, acc)
        return xa_emit_data_bigstrs(tail(bigord), mod, buf)

# Emit 8-byte-aligned tagged static heap string objects (`xstr_*`, header tag 16) directly in `.data`.
def xa_emit_data_strs(strord, mod, acc):
    if (strord is None):
        return acc
    else:
        ent = head(strord)
        sid = head(ent)
        sval = tail(ent)
        slen = al_len(sval)
        rawlen = (17 + slen)
        pad8 = xa_align8_pad(rawlen)
        aligned = (rawlen + pad8)
        hshift = (aligned * 256)
        hdr = (hshift + 16)
        zpad = (1 + pad8)
        lbl = xa_obj_sym("xstr_", sid, mod)
        return xa_asm(
            acc,
            label(lbl),
            quad_data(hdr),
            quad_data(slen),
            ascii(sval),
            zero_bytes(zpad),
            xa_emit_data_strs(tail(strord), mod)
        )

# Emit static top-level function name C-strings (`xen_*`) and static closure objects (`xclo_*`) for all module functions.
def xa_emit_data_fnclos(names, mod, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        arity = nth(1, frec)
        flbl = xa_fn_lbl_of(fid, fname, mod)
        clbl = xa_clo_lbl_of(fid, fname, mod)
        elbl = xa_obj_sym("xen_", fid, mod)
        __th_1 = acc
        __th_2 = xa_rt_data_cstr(elbl, fname, __th_1)
        __th_3 = xa_rt_data_bclo(clbl, flbl, arity, __th_2)
        return xa_emit_data_fnclos(tail(names), mod, __th_3)

# Convert a list of exported function names into an AVL string set for O(log n) filtering.
def xa_build_name_set(names, tbl):
    if (names is None):
        return tbl
    else:
        return xa_build_name_set(tail(names), xa_sb_put(head(names), True, tbl))

# Filter the module's function order down to names present in the explicit `(export ...)` set.
def xa_filter_export_names(names, eset, acc):
    if (names is None):
        return reverse(acc)
    else:
        nm = head(names)
        if (al_bool((xa_sb_get(nm, eset) is None)) is None):
            return xa_filter_export_names(tail(names), eset, cons(nm, acc))
        else:
            return xa_filter_export_names(tail(names), eset, acc)

# Determine the list of externally visible exported function names (explicit exports, or all non-private functions),
# leaving out the Wave-T14 linked private functions (`xa-tgx-marked`): they are linkable symbols for a sibling's
# template instances, never names a host or sandbox may resolve.
def xa_export_names_for(mod):
    exps = xa_cmod_xcmexports(mod)
    names = (
        xa_filter_export_names(xa_cmod_xcmfunord(mod), xa_build_name_set(exps, None), None)
        if (al_bool((exps is None)) is None)
        else xa_shake_collect_pub(xa_cmod_xcmfunord(mod), xa_cmod_xcmlocals(mod), None)
    )
    tgx = xa_tgx_marked(mod)
    if (tgx is None):
        return names
    else:
        return xa_tgx_drop_names(names, xa_tgx_union(tgx, None), None)

# True when exported function `nm` declares a unique (`!`) parameter in the module's uniqueness table `utbl`.
def xa_export_uniq_p(nm, utbl):
    uhit = xa_uq_utbl_get(nm, utbl)
    return (
        (xa_uq_any_nonnull_p(head(tail(uhit))) if (not (tail(uhit) is None)) else None)
        if (not (uhit is None))
        else None
    )

# Drop imported-module functions (qualified `mod/name`) that take unique parameters: they are library kit
# internals (for example `crypto_mlkem_ntt/ntt-at`) that other modules call, never host entry points, so the
# host-resolvable export table leaves them out instead of rejecting the whole program.
def xa_host_export_filter(names, utbl, acc):
    if (names is None):
        return reverse(acc)
    else:
        nm = head(names)
        if ((xa_mod_last_slash(nm, 0, -1) >= 0) and al_truthy(xa_export_uniq_p(nm, utbl))):
            return xa_host_export_filter(tail(names), utbl, acc)
        else:
            return xa_host_export_filter(tail(names), utbl, cons(nm, acc))

# Names a host (`xa_exports_table`, JIT and sandbox calls by name) may resolve: xa-export-names-for without the
# unique-parameter functions of imported modules.
def xa_host_export_names_for(mod):
    return xa_host_export_filter(xa_export_names_for(mod), xa_cmod_utbl(mod), None)

# Reject any JIT/sandbox host-callable exported function that declares a unique (`!`) parameter.
def xa_jit_export_uniq_loop(names, utbl):
    if (names is None):
        return True
    else:
        uhit = xa_uq_utbl_get(head(names), utbl)
        if ((not (uhit is None)) and
            (not (tail(uhit) is None)) and
            al_truthy(xa_uq_any_nonnull_p(head(tail(uhit))))):
            raise RuntimeError(("Uniqueness error: function callable by name from the host cannot declare unique (!) parameters: " + (head(names) + " (host-provided arguments are shared; use def- for helpers that take unique parameters)")))
        else:
            return xa_jit_export_uniq_loop(tail(names), utbl)

# JIT / sandbox units are entered by NAME (xa-jit-call, xa-jit-sandbox*), which bypasses the first-class-use
# check of the uniqueness checker. Entry functions receive host-owned (shared) arguments, so FBIP in-place
# updates on a "!" entry parameter would write into host objects. The resolvable names are exactly
# xa-host-export-names-for (the (export ...) set, else every non-def- function, minus imported-module functions with
# unique params, which the host cannot resolve), so reject unique params on the remaining names.
def xa_check_jit_export_uniq(mod):
    _ok = xa_jit_export_uniq_loop(xa_host_export_names_for(mod), xa_cmod_utbl(mod))
    return mod

# Emit `(name-ptr, closure-ptr, arity)` triples for `xa_exports_table` without a trailing terminator.
def xa_emit_data_exports_body(names, mod, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        arity = nth(1, frec)
        clbl = xa_clo_lbl_of(fid, fname, mod)
        elbl = xa_obj_sym("xen_", fid, mod)
        return xa_asm(
            acc,
            quad_label(elbl),
            quad_label(clbl),
            quad_data(arity),
            xa_emit_data_exports_body(tail(names), mod)
        )

# Emit the three-qword zero terminator closing an exports or profiling table.
def xa_emit_exports_term_onto(acc):
    return xa_asm(acc, quad_data(0), quad_data(0), quad_data(0))

# Emit the 24-byte exports terminator carrying the in-bounds `BTBL` sentinel (`1112817986`) in its second qword.
def xa_emit_exports_btbl_term_onto(acc):
    return xa_asm(acc, quad_data(0), quad_data(1112817986), quad_data(0))

# Parse an unsigned decimal integer from `s` starting at `i` until delimiter byte `end-ch`, returning `nil` on mismatch.
def xa_parse_uint_until(s, i, n, end_ch, acc, got_p):
    if (i >= n):
        return None
    else:
        c = al_at(s, i)
        if al_equal(c, end_ch):
            if al_truthy(got_p):
                return acc
            else:
                return None
        elif ((c >= 48) and (c <= 57)):
            return xa_parse_uint_until(s, al_wrap((i + 1)), n, end_ch, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))), True)
        else:
            return None

# Advance `i` past contiguous ASCII decimal digits in `s` up to `n`.
def xa_skip_digits(s, i, n):
    if ((i < n) and al_truthy((lambda c: (al_bool((c >= 48)) and al_bool((c <= 57))))(al_at(s, i)))):
        return xa_skip_digits(s, al_wrap((i + 1)), n)
    else:
        return i

# Skip an optional parallel-chunk prefix `_c<digits>_` starting at `pos` in `lbl`, returning the index after it.
def xa_skip_chunk_pfx(lbl, pos, n):
    if ((al_wrap((n - pos)) >= 4) and al_truthy(string_eq_at(lbl, pos, "_c"))):
        p = xa_skip_digits(lbl, al_wrap((pos + 2)), n)
        if ((p > al_wrap((pos + 2))) and (p < n) and al_num_eq(al_at(lbl, p), 95)):
            return al_wrap((p + 1))
        else:
            return pos
    else:
        return pos

# Extract the owning function id encoded in a lifted-lambda closure label (`<objpfx>[_c<k>_]xclo_lam_f<fid>_*`), or `nil`.
def xa_parse_lam_btbl_fid(lbl, objpfx):
    pl = al_len(objpfx)
    n = al_len(lbl)
    if ((n >= al_wrap((pl + 12))) and (al_num_eq(pl, 0) or al_truthy(string_eq_at(lbl, 0, objpfx)))):
        p = xa_skip_chunk_pfx(lbl, pl, n)
        if ((al_wrap((n - p)) >= 12) and al_truthy(string_eq_at(lbl, p, "xclo_lam_f"))):
            return xa_parse_uint_until(lbl, al_wrap((p + 10)), n, 95, 0, None)
        else:
            return None
    else:
        return None

# Emit `BTBL` entries mapping lifted-lambda closure labels to their owning function's name symbol,
# plus a `name = 0` barrier entry before trailing top-level lambdas in non-XAO builds.
def xa_emit_data_lam_btbl_loop(items, mod, acc):
    if (items is None):
        return acc
    else:
        it = head(items)
        if (pairp(it) and al_equal(head(it), 0) and pairp(tail(it)) and stringp(nth(1, it))):
            clbl = nth(1, it)
            if al_equal(clbl, "xa_bt_top_bar_mark"):
                return xa_asm(
                    acc,
                    quad_data(1),
                    quad_data(0),
                    quad_label("xa_bt_top_bar"),
                    xa_emit_data_lam_btbl_loop(tail(items), mod)
                )
            else:
                fid = xa_parse_lam_btbl_fid(clbl, xa_cmod_xcmobjpfx(mod))
                if (fid is None):
                    return xa_emit_data_lam_btbl_loop(tail(items), mod, acc)
                else:
                    elbl = xa_obj_sym("xen_", fid, mod)
                    return xa_asm(
                        acc,
                        quad_label(elbl),
                        quad_label(clbl),
                        quad_data(0),
                        xa_emit_data_lam_btbl_loop(tail(items), mod)
                    )
        else:
            return xa_emit_data_lam_btbl_loop(tail(items), mod, acc)

# Emit `(name-ptr, call-count, cycle-total)` profiling table entries (`xpc_*_c`/`xpc_*_t`) for every module function.
def xa_emit_data_prof_loop(names, mod, acc):
    if (names is None):
        return xa_emit_exports_term_onto(acc)
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        elbl = xa_obj_sym("xen_", fid, mod)
        clbl = xa_cat3("xpc_", str(fid), "_c")
        tlbl = xa_cat3("xpc_", str(fid), "_t")
        return xa_asm(
            acc,
            quad_label(elbl),
            label(clbl),
            quad_data(0),
            label(tlbl),
            quad_data(0),
            xa_emit_data_prof_loop(tail(names), mod)
        )

# Emit the aligned `xa_prof_table` symbol (empty single-zero word when `--profile` is disabled).
def xa_emit_data_prof_table(mod, acc):
    b0 = xa_asm(acc, align8())
    b1 = xa_asm(b0, label("xa_prof_table"))
    if (xa_cmod_xcmprof(mod) is None):
        return xa_asm(b1, quad_data(0))
    else:
        return xa_emit_data_prof_loop(xa_cmod_xcmfunord(mod), mod, b1)

# Read whole literal qword records; a relocation or any other directive ends the run.
def xa_air_pool_qwords(xs, words):
    if (pairp(xs) and al_eq(caar(xs), 46) and numberp(head(tail(head(xs))))):
        return xa_air_pool_qwords(tail(xs), cons(head(tail(head(xs))), words))
    else:
        return cons(words, xs)

# Compare full payloads after the first-word lookup: distinct tables can share the same first word.
def xa_air_pool_qwords_find(words, bucket):
    if (bucket is None):
        return None
    elif al_equal(words, caar(bucket)):
        return cdar(bucket)
    else:
        return xa_air_pool_qwords_find(words, tail(bucket))

# Move one already-validated literal run onto the reversed output.
def xa_air_pool_qwords_copy(xs, end, acc):
    if al_eq(xs, end):
        return acc
    else:
        return xa_air_pool_qwords_copy(tail(xs), end, cons(head(xs), acc))

# Pool large backend-generated numeric constants, leaving addresses, strings, boxed data and mutable globals alone.
# Both native backends emit an align8/xb*_dr_ label/qword run for an address of an immutable raw data literal.
def xa_air_pool_raw_data_loop(xs, table, aliases, acc):
    if (xs is None):
        return cons(aliases, acc)
    else:
        f = head(xs)
        lab = head(tail(xs))
        nm = (head(tail(lab)) if al_eq(head(lab), 0) else None)
        body = tail(tail(xs))
        if (al_eq(head(f), 50) and
            stringp(nm) and
            (al_truthy(string_eq_at(nm, 0, "xbx_dr_")) or al_truthy(string_eq_at(nm, 0, "xba_dr_"))) and
            al_eq(caar(body), 46)):
            run = xa_air_pool_qwords(body, None)
            words = head(run)
            rest = tail(run)
            acc1 = cons(lab, cons(f, acc))
            if ((xa_list_len(words) >= 16) and
                ((rest is None) or al_eq(caar(rest), 50) or al_eq(caar(rest), 0))):
                key = head(tail(head(body)))
                bucket = table.get(key)
                canon = xa_air_pool_qwords_find(words, bucket)
                if (canon is None):
                    return xa_air_pool_raw_data_loop(rest, map_put(table, key, cons(cons(words, nm), bucket)), aliases, xa_air_pool_qwords_copy(body, rest, acc1))
                else:
                    return xa_air_pool_raw_data_loop(rest, table, map_put(aliases, canon, cons(lab, aliases.get(canon))), cons(f, acc))
            else:
                return xa_air_pool_raw_data_loop(rest, table, aliases, xa_air_pool_qwords_copy(body, rest, acc1))
        else:
            return xa_air_pool_raw_data_loop(tail(xs), table, aliases, cons(f, acc))

# Bind every original relocation target at its canonical payload. Put aliases before the canonical label so the
# canonical symbol still spans the full record in object symbol tables.
def xa_air_pool_raw_data_aliases(xs, aliases, acc):
    if (xs is None):
        return acc
    else:
        f = head(xs)
        more = (aliases.get(head(tail(f))) if al_eq(head(f), 0) else None)
        return xa_air_pool_raw_data_aliases(tail(xs), aliases, xa_rev_prepend(more, cons(f, acc)))

# Convert reversed data IR to forward order, sharing raw runtime constants without changing code or relocations.
def xa_air_pool_raw_data(xs):
    fwd = reverse(xs)
    r = xa_air_pool_raw_data_loop(fwd, {}, {}, None)
    aliases = head(r)
    if al_num_eq(al_len(aliases), 0):
        return fwd
    else:
        return xa_air_pool_raw_data_aliases(tail(r), aliases, None)

# Assemble user data, optionally pooling native constants and appending the native backtrace extension.
def xa_build_user_data_opts(mod, pool_p, btbl_p):
    rbigs = reverse(xa_cmod_xcmbigord(mod))
    rsyms = reverse(xa_cmod_xcmsymord(mod))
    d0 = xa_asm(None, label("xa_user_globals_start"))
    d1 = xa_asm(d0, label("xa_const_globals_start"))
    d2 = xa_emit_data_bigslots(rbigs, mod, d1)
    d3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod)), mod, d2)
    d4 = xa_emit_data_symslots(rsyms, mod, d3)
    d4b = xa_asm(d4, label("xa_const_globals_end"))
    d4c = xa_asm(d4b, label("xa_mut_globals_start"))
    d4d = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod)), mod, d4c)
    d4e = xa_asm(d4d, label("xa_mut_globals_end"))
    d5 = xa_asm(d4e, label("xa_user_globals_end"))
    d6 = xa_emit_data_symstrs(rsyms, mod, d5)
    d7 = xa_emit_data_bigstrs(rbigs, mod, d6)
    d8 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(mod)), mod, d7)
    d8b = xa_rev_prepend(
        (
            xa_air_pool_raw_data(xa_cmod_xcmdata(mod))
            if al_truthy(pool_p)
            else reverse(xa_cmod_xcmdata(mod))
        ),
        d8
    )
    d9 = xa_emit_data_fnclos(xa_cmod_xcmfunord(mod), mod, d8b)
    d10 = xa_asm(d9, label("xa_exports_table"))
    d11 = xa_emit_data_exports_body(xa_host_export_names_for(mod), mod, d10)
    d12 = (xa_emit_data_btbl(mod, d11) if al_truthy(btbl_p) else d11)
    __th_1 = d12
    __th_2 = xa_emit_exports_term_onto(__th_1)
    __th_3 = xa_emit_data_prof_table(mod, __th_2)
    return reverse(__th_3)

# Append the metadata used to symbolize native return addresses, after the public export entries.
def xa_emit_data_btbl(mod, acc):
    __th_1 = acc
    __th_2 = xa_emit_exports_btbl_term_onto(__th_1)
    __th_3 = xa_emit_data_exports_body(xa_cmod_xcmfunord(mod), mod, __th_2)
    return xa_emit_data_lam_btbl_loop(xa_cmod_xcmdata(mod), mod, __th_3)

# Preserve the original data layout for JIT and other emitters not using the portable AOT constant pool.
def xa_build_user_data(mod):
    return xa_build_user_data_opts(mod, None, True)

# Emit static function name C-strings (`xen_*`) and closures (`xclo_*`) only for labels present in `live-m`.
# local
def xa_emit_data_fnclos_live(names, mod, live_m, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        arity = nth(1, frec)
        flbl = xa_fn_lbl_of(fid, fname, mod)
        clbl = xa_clo_lbl_of(fid, fname, mod)
        elbl = xa_obj_sym("xen_", fid, mod)
        a1 = (xa_rt_data_cstr(elbl, fname, acc) if al_truthy(xa_sb_has_p(elbl, live_m)) else acc)
        a2 = (xa_rt_data_bclo(clbl, flbl, arity, a1) if al_truthy(xa_sb_has_p(clbl, live_m)) else a1)
        return xa_emit_data_fnclos_live(tail(names), mod, live_m, a2)

# Select pooling only for native AOT finalization; code and labels have all been collected at this point.
def xa_build_user_data_pooled(mod):
    return xa_build_user_data_opts(mod, True, True)

# Pooled user data shaking dead `xa_exports_table`, `btbl`, `xen_*`, `xclo_*`, and `xa_prof_table` when unreferenced.
def xa_build_user_data_shaken(mod, live_m):
    if ((live_m is None) or al_truthy(xa_sb_has_p("xa_exports_table", live_m))):
        return xa_build_user_data_opts(mod, True, True)
    else:
        rbigs = reverse(xa_cmod_xcmbigord(mod))
        rsyms = reverse(xa_cmod_xcmsymord(mod))
        d0 = xa_asm(None, label("xa_user_globals_start"))
        d1 = xa_asm(d0, label("xa_const_globals_start"))
        d2 = xa_emit_data_bigslots(rbigs, mod, d1)
        d3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod)), mod, d2)
        d4 = xa_emit_data_symslots(rsyms, mod, d3)
        d4b = xa_asm(d4, label("xa_const_globals_end"))
        d4c = xa_asm(d4b, label("xa_mut_globals_start"))
        d4d = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod)), mod, d4c)
        d4e = xa_asm(d4d, label("xa_mut_globals_end"))
        d5 = xa_asm(d4e, label("xa_user_globals_end"))
        d6 = xa_emit_data_symstrs(rsyms, mod, d5)
        d7 = xa_emit_data_bigstrs(rbigs, mod, d6)
        d8 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(mod)), mod, d7)
        d8b = xa_rev_prepend(xa_air_pool_raw_data(xa_cmod_xcmdata(mod)), d8)
        d9 = xa_emit_data_fnclos_live(xa_cmod_xcmfunord(mod), mod, live_m, d8b)
        d10 = (xa_emit_data_prof_table(mod, d9) if al_truthy(xa_sb_has_p("xa_prof_table", live_m)) else d9)
        return reverse(d10)

# Run either `-O2` or standard `-O1` IR peephole optimization on a function's instruction list.
def xa_peephole_for_mod(insts, mod):
    if al_truthy(xa_cmod_o2_p(mod)):
        return xa_peephole_o2(insts)
    else:
        return xa_peephole(insts)

# Split a list into its first `k` elements and remaining tail for parallel chunk partitioning.
def xa_take_drop(xs, k, acc):
    if ((k <= 0) or (xs is None)):
        return cons(reverse(acc), xs)
    else:
        return xa_take_drop(tail(xs), (k - 1), cons(head(xs), acc))

# Fast-clear the module's code buffer (`car`) without rebuilding the outer `cmod` tuple during parallel chunk compilation.
def xa_par_reset_code(mod):
    return cons(None, tail(mod))

# Extract string-named label definitions and chunk-relative offsets from a compiled instruction sequence.
def xa_par_collect_str_defs(insts, tbl, acc):
    if (insts is None):
        return acc
    else:
        ins = head(insts)
        if al_num_eq(head(ins), 0):
            lbl = nth(1, ins)
            if stringp(lbl):
                addr = xa_sb_get_val(lbl, tbl)
                if (addr is None):
                    return xa_par_collect_str_defs(tail(insts), tbl, acc)
                else:
                    return xa_par_collect_str_defs(tail(insts), tbl, cons(cons(lbl, addr), acc))
            else:
                return xa_par_collect_str_defs(tail(insts), tbl, acc)
        else:
            return xa_par_collect_str_defs(tail(insts), tbl, acc)

# Stream one numeric worker function and collect named definitions from its layout events, not a third IR walk.
def xa_par_stream_fn(insts0, sst, sdefs):
    insts = xa_x64_compact_tc_stores(insts0)
    pos = head(sst)
    gtbl = nth(1, sst)
    acc = nth(2, sst)
    p1 = xa_stream_pass1_align_fn(insts, pos, 0, None, 0)
    if (p1 is None):
        out = xa_stream_add_fn_ir(insts, 0, sst)
        return cons(out, xa_par_collect_str_defs(insts, nth(1, out), sdefs))
    else:
        nlbls = nth(3, p1)
        if al_num_eq(nlbls, 0):
            return cons([head(p1), gtbl, xa_stream_fn_pass2_loop(insts, pos, gtbl, None, None, acc)], sdefs)
        else:
            evts = reverse(nth(2, p1))
            usemap = al_bool((nlbls > 8))
            ltbl = ({} if al_truthy(usemap) else None)
            lay = (
                (
                    lambda tbla:
                        (
                            lambda rel:
                                cons(al_wrap((head(rel) + nth(1, p1))), tail(rel))
                        )(xa_relax_fn_events(evts, pos, 0, tbla, usemap, gtbl, ltbl, None))
                )((xa_build_tbla_map(evts, {}) if al_truthy(usemap) else xa_build_tbla_alist(evts, None)))
                if al_truthy(nth(4, p1))
                else (
                    lambda tp:
                        [head(p1), head(tp), tail(tp), None]
                )(xa_apply_evts_nobr(evts, 0, usemap, gtbl, ltbl))
            )
            g1 = nth(1, lay)
            a1 = xa_stream_fn_pass2_loop(insts, pos, g1, nth(2, lay), nth(3, lay), acc)
            return cons([head(lay), g1, a1], xa_par_add_event_defs(evts, g1, sdefs))

# Export only named labels, in reverse definition order matching the worker's original IR walk.
def xa_par_add_event_defs(evts, tbl, acc):
    if (evts is None):
        return acc
    else:
        ev = head(evts)
        if (pairp(ev) and al_num_eq((head(ev) & 63), 0)):
            lbl = tail(tail(ev))
            if stringp(lbl):
                return xa_par_add_event_defs(tail(evts), tbl, cons(cons(lbl, tbl.get(lbl)), acc))
            else:
                return xa_par_add_event_defs(tail(evts), tbl, acc)
        else:
            return xa_par_add_event_defs(tail(evts), tbl, acc)

# Pack bytes `[lo, hi)` (`1 <= hi - lo <= 6`) of `s` little-endian into a fixnum code chunk (`len` in bits 56..63).
# local
def xa_par_pack_str_word(s, lo, hi, shift, acc):
    if (lo >= hi):
        return acc
    else:
        return xa_par_pack_str_word(s, al_wrap((lo + 1)), hi, al_wrap((shift + 8)), (acc | al_wrap((al_at(s, lo) << (shift & 63)))))

# Count total packed `i64-vec` words in reversed code accumulator `cacc` with zero allocations.
# local
def xa_par_count_cacc(cacc, acc: int) -> int:
    if (cacc is None):
        return acc
    else:
        el = head(cacc)
        return xa_par_count_cacc(tail(cacc), al_wrap((acc + (al_wrap((al_wrap((al_len(el) + 5)) // 6)) if stringp(el) else 1))))

# Fill `!i64-vec` `out` in reverse from `dst` downward for string bytes `[0, pos)` of `s`, then resume `xa-par-fill-cacc`.
# local
# !unique: out: !i64-vec
def xa_par_fill_str(s, pos: int, cacc, rev_idx: int, dst: int, out: list[int], rels_fwd):
    if (pos <= 0):
        return xa_par_fill_cacc(cacc, rev_idx, dst, out, rels_fwd)
    else:
        k = (6 if (pos >= 6) else pos)
        lo = al_wrap((pos - k))
        w = xa_par_pack_str_word(s, lo, pos, 0, al_wrap((k << 56)))
        return xa_par_fill_str(s, lo, cacc, al_wrap((rev_idx + 1)), al_wrap((dst - 1)), i64_vec_set(out, dst, w), rels_fwd)

# Fill `!i64-vec` `out` in place from `dst` downward while collecting indexed relocations in `rels-fwd`.
# local
# !unique: out: !i64-vec
def xa_par_fill_cacc(cacc, rev_idx: int, dst: int, out: list[int], rels_fwd):
    if (cacc is None):
        return [rev_idx, out, rels_fwd]
    else:
        el = head(cacc)
        if pairp(el):
            return xa_par_fill_cacc(tail(cacc), al_wrap((rev_idx + 1)), al_wrap((dst - 1)), out, cons(cons(rev_idx, el), rels_fwd))
        elif stringp(el):
            return xa_par_fill_str(el, al_len(el), tail(cacc), rev_idx, dst, out, rels_fwd)
        else:
            return xa_par_fill_cacc(tail(cacc), al_wrap((rev_idx + 1)), al_wrap((dst - 1)), i64_vec_set(out, dst, el), rels_fwd)

# Split a raw byte-string chunk in reverse code accumulator `cacc` into 1..6 byte packed fixnum chunks for `i64-vec`.
# local
def xa_par_pack_str(s, pos, cacc, rev_idx, pk_fwd, rels_fwd):
    if (pos <= 0):
        return xa_par_pack_cacc(cacc, rev_idx, pk_fwd, rels_fwd)
    else:
        k = (6 if (pos >= 6) else pos)
        lo = al_wrap((pos - k))
        w = xa_par_pack_str_word(s, lo, pos, 0, al_wrap((k << 56)))
        return xa_par_pack_str(s, lo, cacc, al_wrap((rev_idx + 1)), cons(w, pk_fwd), rels_fwd)

# Pack a chunk's mixed byte-word/relocation accumulator into a compact `i64-vec` plus an indexed relocation list for fast worker transfer.
def xa_par_pack_cacc(cacc, rev_idx, pk_fwd, rels_fwd):
    if (al_num_eq(rev_idx, 0) and (pk_fwd is None) and (rels_fwd is None)):
        total = xa_par_count_cacc(cacc, 0)
        if al_num_eq(total, 0):
            return [0, ([0] * 0), None]
        else:
            return xa_par_fill_cacc(cacc, 0, al_wrap((total - 1)), ([0] * total), None)
    elif (cacc is None):
        return [rev_idx, list(pk_fwd), rels_fwd]
    else:
        el = head(cacc)
        if pairp(el):
            return xa_par_pack_cacc(tail(cacc), al_wrap((rev_idx + 1)), cons(0, pk_fwd), cons(cons(rev_idx, el), rels_fwd))
        elif stringp(el):
            return xa_par_pack_str(el, al_len(el), tail(cacc), rev_idx, pk_fwd, rels_fwd)
        else:
            return xa_par_pack_cacc(tail(cacc), al_wrap((rev_idx + 1)), cons(el, pk_fwd), rels_fwd)

# Prepend `n` single-byte `nop` (0x90) instructions to 16-byte-align a parallel code chunk.
def xa_push_nops(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_push_nops(al_wrap((n - 1)), cons(xa_pk1(144), acc))

# Relocate a worker chunk's label definitions by adding `chunk-vbase` into the global assembler label table.
def xa_par_shift_defs(sdefs, chunk_vbase, gtbl):
    if (sdefs is None):
        return gtbl
    else:
        d = head(sdefs)
        return xa_par_shift_defs(tail(sdefs), chunk_vbase, xa_lbl_put(head(d), al_wrap((chunk_vbase + tail(d))), gtbl))

# Unpack a worker's packed `i64-vec` and shift its relocations by `chunk-vbase` back into the master code accumulator.
def xa_par_unpack_pvec(pvec, idx, plen, last, rels, chunk_vbase, acc):
    if (idx >= plen):
        return acc
    elif ((not (rels is None)) and al_num_eq(idx, al_wrap((last - head(head(rels)))))):
        el = tail(head(rels))
        ref = cons(head(el), al_wrap((chunk_vbase + tail(el))))
        return xa_par_unpack_pvec(pvec, al_wrap((idx + 1)), plen, last, tail(rels), chunk_vbase, cons(ref, acc))
    else:
        return xa_par_unpack_pvec(pvec, al_wrap((idx + 1)), plen, last, rels, chunk_vbase, cons(al_vec_ref(pvec, idx), acc))

# Merge a worker's newly interned symbol/string/bignum entries into the master module intern table.
def xa_par_merge_intern_map(ord, tbl):
    if (ord is None):
        return tbl
    else:
        it = head(ord)
        if (xa_sb_get(tail(it), tbl) is None):
            return xa_par_merge_intern_map(tail(ord), xa_sb_put(tail(it), head(it), tbl))
        else:
            return xa_par_merge_intern_map(tail(ord), tbl)

# Push all elements of a vector onto the pre-interning traversal stack.
def xa_par_push_vec(v, idx, acc):
    if (idx < 0):
        return acc
    else:
        return xa_par_push_vec(v, (idx - 1), cons(al_at(v, idx), acc))

# Pre-intern a `case` datum (string, bignum, or non-keyword symbol) into the master module before forking parallel workers.
def xa_par_preintern_case_key(k, mod):
    if (k is None):
        return mod
    elif stringp(k):
        return tail(xa_cmod_intern_str(k, mod))
    elif numberp(k):
        if al_truthy(xa_fixnum_fits(k)):
            return mod
        else:
            return tail(xa_cmod_intern_big(str(k), mod))
    elif symbolp(k):
        low = string_downcase(str(k))
        if (al_eq(k, True) or
            al_equal(low, "else") or
            al_equal(low, "otherwise") or
            al_equal(low, "default")):
            return mod
        else:
            return tail(xa_cmod_intern_sym(low, mod))
    else:
        return mod

# Pre-intern a list of `case` datums before parallel compilation.
def xa_par_preintern_case_keys(ks, mod):
    if (pairp(ks) is None):
        return mod
    else:
        return xa_par_preintern_case_keys(tail(ks), xa_par_preintern_case_key(head(ks), mod))

# Pre-intern all datum keys of `case` clauses and push their clause bodies onto the pre-intern traversal stack.
def xa_par_preintern_case_cls(cls, mod, stk):
    if (pairp(cls) is None):
        return cons(mod, stk)
    else:
        cl = head(cls)
        if pairp(cl):
            kh = head(cl)
            m1 = (xa_par_preintern_case_keys(kh, mod) if pairp(kh) else xa_par_preintern_case_key(kh, mod))
            return xa_par_preintern_case_cls(tail(cls), m1, cons(tail(cl), stk))
        else:
            return xa_par_preintern_case_cls(tail(cls), mod, stk)

# Pre-intern one node directly along list spines, skipping symbol/fixnum heads with zero stack consing while
# preserving exact left-to-right literal intern order.
def xa_par_preintern_node(cur, rem, mod):
    if pairp(cur):
        hd = head(cur)
        tl = tail(cur)
        if al_eq(hd, sym("quote")):
            m1 = (
                (
                    lambda qv:
                        (tail(xa_cmod_intern_str(qv, mod)) if stringp(qv) else ((mod if al_truthy(xa_fixnum_fits(qv)) else tail(xa_cmod_intern_big(str(qv), mod))) if numberp(qv) else (tail(xa_cmod_intern_sym(str(qv), mod)) if (symbolp(qv) and (not (qv is None)) and (not al_eq(qv, True))) else mod)))
                )(head(tl))
                if pairp(tl)
                else mod
            )
            if (rem is None):
                return m1
            else:
                return xa_par_preintern_node(head(rem), tail(rem), m1)
        elif (al_eq(hd, sym("case")) and pairp(tl)):
            pr = xa_par_preintern_case_cls(tail(tl), mod, cons(head(tl), rem))
            return xa_par_preintern_loop(tail(pr), head(pr))
        elif pairp(hd):
            return xa_par_preintern_node(hd, (rem if (tl is None) else cons(tl, rem)), mod)
        elif (symbolp(hd) or (hd is None)):
            if (not (tl is None)):
                return xa_par_preintern_node(tl, rem, mod)
            elif (rem is None):
                return mod
            else:
                return xa_par_preintern_node(head(rem), tail(rem), mod)
        elif stringp(hd):
            m1 = tail(xa_cmod_intern_str(hd, mod))
            if (not (tl is None)):
                return xa_par_preintern_node(tl, rem, m1)
            elif (rem is None):
                return m1
            else:
                return xa_par_preintern_node(head(rem), tail(rem), m1)
        elif numberp(hd):
            m1 = (mod if al_truthy(xa_fixnum_fits(hd)) else tail(xa_cmod_intern_big(str(hd), mod)))
            if (not (tl is None)):
                return xa_par_preintern_node(tl, rem, m1)
            elif (rem is None):
                return m1
            else:
                return xa_par_preintern_node(head(rem), tail(rem), m1)
        elif vecp(hd):
            return xa_par_preintern_loop(xa_par_push_vec(hd, (al_len(hd) - 1), (rem if (tl is None) else cons(tl, rem))), mod)
        elif (not (tl is None)):
            return xa_par_preintern_node(tl, rem, mod)
        elif (rem is None):
            return mod
        else:
            return xa_par_preintern_node(head(rem), tail(rem), mod)
    elif stringp(cur):
        m1 = tail(xa_cmod_intern_str(cur, mod))
        if (rem is None):
            return m1
        else:
            return xa_par_preintern_node(head(rem), tail(rem), m1)
    elif numberp(cur):
        m1 = (mod if al_truthy(xa_fixnum_fits(cur)) else tail(xa_cmod_intern_big(str(cur), mod)))
        if (rem is None):
            return m1
        else:
            return xa_par_preintern_node(head(rem), tail(rem), m1)
    elif vecp(cur):
        return xa_par_preintern_loop(xa_par_push_vec(cur, (al_len(cur) - 1), rem), mod)
    elif (rem is None):
        return mod
    else:
        return xa_par_preintern_node(head(rem), tail(rem), mod)

# Visit literals in source order so parallel workers share the same pre-assigned IDs.
def xa_par_preintern_loop(stk, mod):
    if (stk is None):
        return mod
    else:
        return xa_par_preintern_node(head(stk), tail(stk), mod)

# Pre-intern literals across all module functions (including `--trace` wrappers) prior to 4-way parallel codegen.
def xa_par_preintern_defuns(names, mod):
    if (names is None):
        return mod
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        tr = xa_maybe_trace_fn(fname, nth(2, frec), nth(3, frec), mod)
        return xa_par_preintern_defuns(tail(names), xa_par_preintern_loop([tail(tr)], mod))

# Merge parallel worker chunk outputs in `[idx, end-idx)` (relocated code/vecs, labels, cold IR, interned literals, data) into the master module.
def xa_par_merge_chunks_range(res_vec, idx, end_idx, mod1b, vbase, pos, gtbl, acc, cold, syms, symord, strs, strord, bigs, bigord, quos, data, keep_vec_p):
    if (idx >= end_idx):
        mod2 = xa_cmod_upd(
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
        )
        return cons(mod2, [pos, gtbl, acc])
    else:
        cres = al_at(res_vec, idx)
        cpos = nth(0, cres)
        plen = nth(1, cres)
        pvec = nth(2, cres)
        rels = nth(3, cres)
        sdefs = nth(4, cres)
        cvbase = al_wrap((vbase + pos))
        gtbl1 = xa_par_shift_defs(sdefs, cvbase, gtbl)
        acc1 = (
            (acc if al_num_eq(plen, 0) else cons([pvec, plen, rels, cvbase], acc))
            if al_truthy(keep_vec_p)
            else xa_par_unpack_pvec(pvec, 0, plen, al_wrap((plen - 1)), rels, cvbase, acc)
        )
        cold1 = xa_append_fast(nth(5, cres), cold)
        csyms = nth(6, cres)
        cstrs = nth(7, cres)
        cbigs = nth(8, cres)
        syms1 = xa_par_merge_intern_map(csyms, syms)
        symord1 = xa_append_fast(csyms, symord)
        strs1 = xa_par_merge_intern_map(cstrs, strs)
        strord1 = xa_append_fast(cstrs, strord)
        bigs1 = xa_par_merge_intern_map(cbigs, bigs)
        bigord1 = xa_append_fast(cbigs, bigord)
        quos1 = xa_append_fast(nth(9, cres), quos)
        data1 = xa_append_fast(nth(10, cres), data)
        return xa_par_merge_chunks_range(res_vec, al_wrap((idx + 1)), end_idx, xa_dws_merge_dbg_cmod(mod1b, cres, 11), vbase, al_wrap((pos + cpos)), gtbl1, acc1, cold1, syms1, symord1, strs1, strord1, bigs1, bigord1, quos1, data1, keep_vec_p)

# Merge all parallel worker chunk outputs in `res-vec` into the master module.
def xa_par_merge_chunks_opts(res_vec, idx, mod1b, vbase, pos, gtbl, acc, cold, syms, symord, strs, strord, bigs, bigord, quos, data, keep_vec_p):
    return xa_par_merge_chunks_range(res_vec, idx, al_len(res_vec), mod1b, vbase, pos, gtbl, acc, cold, syms, symord, strs, strord, bigs, bigord, quos, data, keep_vec_p)

# Whether `xa-o2-precheck-types-with` checks anything (it returns non-nil exactly then).
def xa_o2_precheck_applies_p(mod):
    return al_bool((not (al_truthy(xa_cmod_no_typecheck_p(mod)) or al_truthy(xa_typ_table_empty_p(xa_cmod_typtbl(mod))))))

# Run a deferred frontend type check: `(o2pre mod mres)` (the `-O2` declared-type precheck) or `(gtyp names funs tops
# ft2 st0 msets wlim)` (the generic checker over the pre-strip bodies). Both only validate, raising on a type error, so
# this returns `t`.
def xa_air_run_deferred_chk(chk):
    if (chk is None):
        return True
    elif al_eq(head(chk), sym("o2pre")):
        _m = xa_o2_precheck_types_with(nth(1, chk), nth(2, chk))
        return True
    else:
        _g = xa_gtyp_check_mod_lim(
            nth(1, chk),
            nth(2, chk),
            nth(3, chk),
            nth(4, chk),
            nth(5, chk),
            nth(6, chk),
            nth(7, chk)
        )
        return True

# Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away,
# reusing precomputed `mres-tbl` entries during fixparam inference.
def xa_o2_precheck_types_with(mod, mres_tbl):
    if (al_truthy(xa_cmod_no_typecheck_p(mod)) or al_truthy(xa_typ_table_empty_p(xa_cmod_typtbl(mod)))):
        return None
    else:
        return xa_infer_types_mod_opts(xa_infer_fixparams_with(mod, mres_tbl), True, None)

# Dispatch AArch64 W^X JIT compilation to the AIR AArch64 backend.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_jit(forms, symalist, jitvbase):
    return xa_be_a64_compile_jit(forms, symalist, jitvbase)

# Dispatch sandboxed AArch64 W^X JIT compilation to the AIR AArch64 backend.
# !caps: !io
def xa_compile_air_a64_to_jit_sandbox(forms0, symalist, jitvbase, caps):
    return xa_be_a64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)

# Dispatch x86-64 W^X JIT compilation to the AIR x86-64 backend.
# !caps: (!jit !io !try)
def xa_compile_air_x64_to_jit(forms, symalist, jitvbase):
    return xa_be_x64_compile_jit(forms, symalist, jitvbase)

# Dispatch sandboxed x86-64 W^X JIT compilation to the AIR x86-64 backend.
# !caps: !io
def xa_compile_air_x64_to_jit_sandbox(forms0, symalist, jitvbase, caps):
    return xa_be_x64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)

# Find the JIT host's runtime architecture marker in its `rt_jit_symtab` alist: `air-a64` (AArch64 takes precedence
# if both markers are present), `air-x64`, or nil when the table carries neither marker. `xa-jit-sym-skip` with the
# marker lengths 13 and 17 (mask 139264) jumps between the only entries a marker name could match.
def xa_jit_host_kind(symalist, air_x64_p):
    c = xa_jit_sym_skip(symalist, 139264)
    if (c is None):
        if al_truthy(air_x64_p):
            return sym("air-x64")
        else:
            return None
    elif al_equal(head(head(c)), "__xa_arch_a64"):
        return sym("air-a64")
    elif al_equal(head(head(c)), "__xa_arch_x64_air"):
        return xa_jit_host_kind(tail(c), True)
    else:
        return xa_jit_host_kind(tail(c), air_x64_p)

# Embedded-stdlib functions a demand-compiled `--jit-aln` unit keeps as roots: every hook the whole-program JIT
# shake keeps (`xa-shake-mod`), the variadic `apply` proper-list guard, and the AIR builds' hook-mask roots
# (`xa-air-std-roots`), since lowering may call them by label; a root the program does not define is ignored.
def xa_jit_aln_std_roots(mod, uforms):
    aot = xa_air_std_roots(None, xa_air_needed_hook_mask(uforms, None, None), xa_cmod_trace_fn(mod))
    return cons(
        "xa-std-proper-list-p",
        cons(
            "xa-std-parse-lisp",
            cons(
                "xa-std-format-sexp",
                cons("xa-std-format-program", cons("xa-std-sort-keys", cons("xa-std-f64-parse", aot)))
            )
        )
    )

# Restrict a fully checked JIT module to the functions reachable from `entry`, the top-level forms and the stdlib
# roots (BFS over the call graph, as AIR builds shake); lowering and codegen then see only the kept functions.
def xa_jit_aln_demand_shake(mod, uforms, entry):
    r0 = xa_shake_seed_names(xa_jit_aln_std_roots(mod, uforms), xa_cmod_xcmfuns(mod), None, None)
    return xa_shake_mod_finish(mod, [entry], r0)

# True when the module declares an `extern-c` or `export-c` binding. The x86-64 JIT host links no FFI runtime, so such
# a unit keeps the whole-program compile and fails exactly as it does, unreachable FFI calls included.
def xa_jit_aln_ffi_p(mod):
    ffi = xa_cmod_ffi(mod)
    return (pairp(ffi) and (al_bool((not (head(ffi) is None))) or al_bool((not (tail(ffi) is None)))))

# Scan instructions `i..n-1` of one AIR block: nil on a `call.ext`/`call.ext.raw` (an FFI call the JIT cannot link),
# else `need` extended with the name of every `call.rt` runtime target.
def xa_jit_aln_scan_insts(insts, i, n, need):
    if (i >= n):
        return need
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(ins)
        if (al_equal(op, "call.ext") or al_equal(op, "call.ext.raw")):
            return None
        elif al_equal(op, "call.rt"):
            a0 = head(xa_air_inst_args(ins))
            nm = (nth(1, a0) if (pairp(a0) and al_eq(head(a0), sym("imm-sym"))) else None)
            return xa_jit_aln_scan_insts(insts, al_wrap((i + 1)), n, (map_put(need, nm, True) if (stringp(nm) and (not (nm in need))) else need))
        else:
            return xa_jit_aln_scan_insts(insts, al_wrap((i + 1)), n, need)

# Scan blocks `i..n-1` of one AIR function with `xa-jit-aln-scan-insts` (nil stays nil).
def xa_jit_aln_scan_blks(blks, i, n, need):
    if (need is None):
        return None
    elif (i >= n):
        return need
    else:
        insts = xa_air_blk_insts(xa_air_v_blk_at(blks, i))
        return xa_jit_aln_scan_blks(blks, al_wrap((i + 1)), n, xa_jit_aln_scan_insts(insts, 0, xa_air_v_ninsts(insts), need))

# Scan every function of a lowered AIR module: the set of `call.rt` target names, or nil on an FFI call.
def xa_jit_aln_scan_fns(fns, need):
    if (need is None):
        return None
    elif (fns is None):
        return need
    else:
        blks = xa_air_fn_blocks(head(fns))
        return xa_jit_aln_scan_fns(tail(fns), xa_jit_aln_scan_blks(blks, 0, xa_air_v_nblks(blks), need))

# `vec` or `map` when quoted datum `qv` is a cons headed by the `__xa_vec_lit` / `__xa_map_lit` literal tag that
# `xa-init-build-qval` decodes, else nil.
def xa_jit_aln_qtag(qv):
    if (pairp(qv) and symbolp(head(qv))):
        s = str(head(qv))
        if al_equal(s, "__xa_vec_lit"):
            return sym("vec")
        elif al_equal(s, "__xa_map_lit"):
            return sym("map")
        else:
            return None
    else:
        return None

# Push the elements of a quoted list spine and its tail onto `stk`, stopping like `xa-qpair-split` at a cell headed
# by a literal tag (the init builder decodes that tail as a vector or map literal).
def xa_jit_aln_qspine(xs, stk):
    if (not pairp(xs)):
        return cons(xs, stk)
    elif (not (xa_jit_aln_qtag(xs) is None)):
        return cons(xs, stk)
    else:
        return xa_jit_aln_qspine(tail(xs), cons(head(xs), stk))

# Push the entries of a quoted map literal's pair list onto `stk`, or `bad` unless it is a proper list whose every
# entry builds a cons (`rt_b_map_from_pairs` raises "Expected pair" at JIT init on anything else; conservative).
def xa_jit_aln_qmap_entries(pairs, stk):
    if (pairs is None):
        return stk
    elif (not pairp(pairs)):
        return sym("bad")
    elif ((not pairp(head(pairs))) or (not (xa_jit_aln_qtag(head(pairs)) is None))):
        return sym("bad")
    else:
        return xa_jit_aln_qmap_entries(tail(pairs), cons(head(pairs), stk))

# True when every quoted datum on `stk` (normalized as `xa-cmod-add-quote` receives it) builds at JIT init without
# error: the atoms `xa-init-build-qval` accepts, proper `__xa_vec_lit` element lists, list spines and map literals
# whose entries are conses. Anything else is reported unsafe.
def xa_jit_aln_qv_ok_p(stk):
    if (stk is None):
        return True
    else:
        qv = head(stk)
        rest = tail(stk)
        if ((qv is None) or numberp(qv) or stringp(qv) or symbolp(qv) or f64p(qv)):
            return xa_jit_aln_qv_ok_p(rest)
        elif (not pairp(qv)):
            return None
        else:
            __xar_case_k = xa_jit_aln_qtag(qv)
            if al_equal(__xar_case_k, sym("vec")):
                if (xa_chk_plen(tail(qv), 0) < 0):
                    return None
                else:
                    return xa_jit_aln_qv_ok_p(xa_append_fast(tail(qv), rest))
            elif al_equal(__xar_case_k, sym("map")):
                s2 = xa_jit_aln_qmap_entries(tail(qv), rest)
                if al_eq(s2, sym("bad")):
                    return None
                else:
                    return xa_jit_aln_qv_ok_p(s2)
            else:
                return xa_jit_aln_qv_ok_p(xa_jit_aln_qspine(qv, rest))

# True when elements `i..n-1` of a typed-vector data payload are all fixnums.
def xa_jit_aln_tvec_loop(v, i, n):
    if (i >= n):
        return True
    elif al_truthy((lambda x: (xa_fixnum_fits(x) if numberp(x) else None))(al_vec_ref(v, i))):
        return xa_jit_aln_tvec_loop(v, al_wrap((i + 1)), n)
    else:
        return None

# True when every data item of a lowered module (`(label kind payload)`) is one the x86-64 backend emits and the JIT
# init builds without error: quoted pair/vector/map literals pass `xa-jit-aln-qv-ok-p`, typed-vector payloads are nil
# or vectors of fixnums, and other kinds never fail.
def xa_jit_aln_data_ok_p(items):
    if (items is None):
        return True
    else:
        it = head(items)
        kind = nth(1, it)
        payload = nth(2, it)
        ok = (xa_jit_aln_qv_ok_p([xa_be_x64_norm_qval(payload)]) if (al_equal(kind, "pair") or al_equal(kind, "vec") or al_equal(kind, "map")) else ((
            True
            if (payload is None)
            else (xa_jit_aln_tvec_loop(payload, 0, al_len(payload)) if vecp(payload) else None)
        ) if (al_equal(kind, "u8-vec") or al_equal(kind, "i32-vec") or al_equal(kind, "i64-vec")) else True))
        if al_truthy(ok):
            return xa_jit_aln_data_ok_p(tail(items))
        else:
            return None

# True when the whole module, lowered for diagnostics, holds something whose codegen, linking or init could fail:
# an FFI call, a `call.rt` target missing from the host JIT symbol table, or quoted/typed-vector data the init could
# reject. Such a unit keeps the whole-program compile, so unreachable code fails exactly as it does there.
def xa_jit_aln_whole_p(hmod, symalist):
    need = xa_jit_aln_scan_fns(xa_air_mod_funcs(hmod), {})
    if (need is None):
        return True
    elif (not al_truthy(xa_jit_aln_data_ok_p(xa_air_mod_data(hmod)))):
        return True
    elif al_num_eq(al_len(need), 0):
        return None
    else:
        return al_bool((not al_num_eq(al_len(xa_jit_ext_table(symalist, need)), al_len(need))))

# Demand-driven x86-64 compile of the top-level `--jit-aln <file> --call <entry>` unit: every front-end, lowering,
# codegen, link and init diagnostic of the whole program fires as in the whole-program compile (`xa-jit-aln-canon`).
# After user macro expansion the overlapped pipeline (`xa-jit-aln-overlap`) runs; if it raises anything, the
# backend's whole-program JIT front end and the canonical demand compile run instead, outside the trap, so every
# error (and which error wins) is exactly the canonical one. User macros are pure (sandboxed expanders), so the
# fallback may expand them again.
# !caps: (!jit !io !try)
def xa_jit_aln_compile_x64(forms, symalist, jitvbase, entry):
    upm = xa_expand_user_macros_pm(forms, None, None)
    uforms = head(upm)
    pm = tail(upm)
    embed = al_or(xa_forms_use_std_p([uforms]), lambda: xa_air_rest_apply_plp_p(uforms))
    r = xa_try((lambda : xa_jit_aln_overlap(uforms, embed, symalist, jitvbase, entry, pm)))
    if al_equal(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        fr = xa_be_x64_jit_frontend(forms)
        return xa_jit_aln_canon(head(fr), tail(fr), symalist, jitvbase, entry)

# Function count from which `xa-jit-x64-from-cmod` fans its optimizer and codegen out over the worker pool
# (`xa-air-opt-hl-fns`, `xa-be-x64-jit-compile-irs`). A parallel map nested in a pool task runs inline, so a module
# this large compiles on the calling thread after the overlapped checks rather than inside one of their tasks (the
# checks themselves, and the diagnostics lowering, are single-threaded).
def xa_jit_aln_par_min():
    return 24

# W^X JIT entry the runtime looks up by name: compile user forms into a relocatable code/data payload at `jitvbase`
# with the AIR backend matching the host runtime's architecture marker; raises when the host carries no marker.
# !caps: (!jit !io !try)
def xa_jit_compile(forms, symalist, jitvbase):
    __xar_case_k = xa_jit_host_kind(symalist, None)
    if al_equal(__xar_case_k, sym("air-a64")):
        return xa_be_a64_compile_jit(forms, symalist, jitvbase)
    elif al_equal(__xar_case_k, sym("air-x64")):
        return xa_jit_x64_compile(forms, symalist, jitvbase)
    else:
        raise RuntimeError("xa-jit-compile: the JIT host runtime carries no architecture marker")

# W^X JIT entry `rt_w2s_jit_cli_exec` alone calls (out of band, by export name) for the top-level
# `--jit-aln <file> --call <entry>` unit; nested `xa-jit-call` compiles and source forms cannot reach it. The x86-64
# backend compiles only what `entry` and the top-level forms reach (`xa-jit-aln-compile-x64`); AArch64 compiles the
# whole program.
# !caps: (!jit !io !try)
def xa_jit_compile_demand(forms, symalist, jitvbase, entry):
    __xar_case_k = xa_jit_host_kind(symalist, None)
    if al_equal(__xar_case_k, sym("air-a64")):
        return xa_be_a64_compile_jit(forms, symalist, jitvbase)
    elif al_equal(__xar_case_k, sym("air-x64")):
        if (stringp(entry) and (al_len(entry) > 0)):
            return xa_jit_aln_compile_x64(forms, symalist, jitvbase, entry)
        else:
            return xa_jit_x64_compile(forms, symalist, jitvbase)
    else:
        raise RuntimeError("xa-jit-compile: the JIT host runtime carries no architecture marker")

# Sandbox source shape/cost guard. Compilation runs before fuel applies and the compiler recurses over the
# source shape, so hostile sources could (a) overflow the native stack of the host/daemon (nested ~10^5
# deep, one list ~10^5 wide, or a few hundred wide levels whose pending cdr frames add up) or (b) burn
# minutes of compile CPU in super-linear paths: n-ary + - * (quadratic desugaring, ~0.6 s at 1024 args),
# nested lambdas (closure conversion ~cubic in the nesting depth, ~20 s at depth 250) and lambdas that
# capture many variables (~0.14 ms per captured reference per enclosing lambda, ~10 s at 2000 x 24).
# Iterative walk (explicit stack of (form depth lambda-ctx)); every list element sits one level below its
# list (quoted data counts too). Limits: nesting depth 256, 2048 elements per list, 10000 list elements in
# total, lambda nesting depth 24, sum over (+ - *) forms of (argument count)^2 <= 131072 (one 362-argument
# form), and a lambda-capture budget of 1500 (every symbol element inside a lambda, call heads included --
# captured variables can be called, `(v0) (v1) ...` --, counts once per enclosing lambda: an upper bound on
# the captured references). Worst-case compile time at the limits is
# ~0.5 s (many distinct quoted symbols dominate). The loop returns t or the error text.
def xa_sbx_push_kids(x, d, ld, inq, wlim, n, syms, stk):
    if pairp(x):
        if (n >= wlim):
            return "wide"
        else:
            stk1 = (cons([head(x), d, ld, inq], stk) if pairp(head(x)) else stk)
            syms1 = ((syms + 1) if symbolp(head(x)) else syms)
            return xa_sbx_push_kids(tail(x), d, ld, inq, wlim, (n + 1), syms1, stk1)
    else:
        return [stk, n, syms]

# Check whether a list form's head is a symbol matching `nm` for sandbox source shape/cost guards.
def xa_sbx_head_is(form, nm):
    if pairp(form):
        hd = head(form)
        if symbolp(hd):
            return al_equal(str(hd), nm)
        else:
            return None
    else:
        return None

# Check whether a form is an n-ary `+`, `-`, or `*` expression subject to the quadratic argument budget.
def xa_sbx_arith_head_p(form):
    if al_truthy(xa_sbx_head_is(form, "+")):
        return True
    elif al_truthy(xa_sbx_head_is(form, "-")):
        return True
    else:
        return xa_sbx_head_is(form, "*")

# Return the canonical error message for sandbox sources exceeding nesting depth or list-element size limits.
def xa_sbx_msg_shape():
    return "Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)"

# Return the canonical error message for sandbox sources exceeding arithmetic, lambda-depth, or capture-budget limits.
def xa_sbx_msg_cost():
    return "Sandbox source too expensive to compile (n-ary + - * argument budget, lambda nesting > 24 or lambda capture budget exceeded)"

# Update total element count, quadratic arithmetic weight, and lambda-capture budget after expanding one list node.
def xa_sbx_step(r, form, ld, tot, wtot, lw, maxd):
    tot2 = (tot + nth(1, r))
    if (tot2 > 10000):
        return xa_sbx_msg_shape()
    else:
        argc = (nth(1, r) - 1)
        w2 = ((wtot + (argc * argc)) if al_truthy(xa_sbx_arith_head_p(form)) else wtot)
        lw2 = (lw + (ld * nth(2, r)))
        if (w2 > 131072):
            return xa_sbx_msg_cost()
        elif (lw2 > 1500):
            return xa_sbx_msg_cost()
        else:
            return xa_sbx_depth_loop(head(r), maxd, tot2, w2, lw2)

# Iterative worklist checker enforcing nesting depth, list width, total size, lambda depth, and compile-cost budgets on sandbox input.
def xa_sbx_depth_loop(stk, maxd, tot, wtot, lw):
    if (stk is None):
        return True
    else:
        top = head(stk)
        form = head(top)
        d = nth(1, top)
        ld = (nth(2, top) + (1 if al_truthy(xa_sbx_head_is(form, "lambda")) else 0))
        inq = al_or(nth(3, top), lambda: xa_sbx_head_is(form, "quote"))
        if (d > maxd):
            return xa_sbx_msg_shape()
        elif (ld > 24):
            return xa_sbx_msg_cost()
        else:
            r = xa_sbx_push_kids(form, (d + 1), ld, inq, (4096 if al_truthy(inq) else 2048), 0, 0, tail(stk))
            if stringp(r):
                return xa_sbx_msg_shape()
            else:
                return xa_sbx_step(r, form, ld, tot, wtot, lw, maxd)

# Validate sandbox source shape and compile-cost limits before running macro expansion or codegen.
def xa_sbx_check_depth(forms):
    r = xa_sbx_depth_loop([[forms, 0, 0, None]], 256, 0, 0, 0)
    if stringp(r):
        raise RuntimeError(r)
    else:
        return True

# Sandbox JIT entry the runtime looks up by name: the hardened AIR sandbox compile (AST shape/cost limits, purity,
# capability isolation, fuel checks, no defmacro) for the host runtime's architecture, routed like `xa-jit-compile`.
# !caps: !io
def xa_jit_compile_sandbox(forms0, symalist, jitvbase, caps):
    __xar_case_k = xa_jit_host_kind(symalist, None)
    if al_equal(__xar_case_k, sym("air-a64")):
        return xa_be_a64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)
    elif al_equal(__xar_case_k, sym("air-x64")):
        return xa_be_x64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)
    else:
        raise RuntimeError("xa-jit-compile-sandbox: the JIT host runtime carries no architecture marker")

# The first cell of `symalist` (or nil) whose entry name is a string with length bit set in `lmask` (lengths of 60
# and more always pass), see `xa-jit-sym-len-mask`. A call-free loop (one tag and one length test per entry, no string
# comparison or hashing) that walks the ~1,170-entry runtime alist in registers; it takes `(car (car cell))` of every
# cell it passes, so a malformed alist raises exactly where a name-comparing walk would.
# local
def xa_jit_sym_skip(symalist, lmask):
    if (symalist is None):
        return None
    else:
        nm = head(head(symalist))
        if (stringp(nm) and
            al_truthy((
                lambda n:
                    (al_bool((n >= 60)) or al_bool((not al_num_eq((lmask & al_wrap((1 << (n & 63)))), 0))))
            )(al_len(nm)))):
            return symalist
        else:
            return xa_jit_sym_skip(tail(symalist), lmask)

# Bit `n` of the result is set for every name length `n` < 60 in `names`; -1 (every bit) once a name is 60 bytes or
# longer, so `xa-jit-sym-skip` can rule out an alist entry by its length alone without missing a needed name.
# local
def xa_jit_sym_len_mask(names, mask):
    if (names is None):
        return mask
    elif (mask < 0):
        return mask
    else:
        n = al_len(head(names))
        return xa_jit_sym_len_mask(tail(names), ((mask | al_wrap((1 << (n & 63)))) if (n < 60) else -1))

# Bind the host symbols in `need` to their `rt_jit_symtab` addresses in one walk over `symalist`, inserting exactly
# what `xa-be-x64-jit-ext-need` inserts in the same order (only names in `need`; a later duplicate wins), so the
# external table and the linked bytes are identical. `xa-jit-sym-skip` passes over every entry whose name length bit
# is clear in `lmask` (`xa-jit-sym-len-mask` of the needed names) without hashing its name: a unit typically needs a
# handful of the ~1,170 host symbols, so only the few same-length names reach the string-keyed `need` probe.
# local
def xa_jit_ext_bind(symalist, need, lmask, tbl):
    c = xa_jit_sym_skip(symalist, lmask)
    if (c is None):
        return tbl
    else:
        ent = head(c)
        nm = head(ent)
        return xa_jit_ext_bind(tail(c), need, lmask, (map_put(tbl, nm, tail(ent)) if (nm in need) else tbl))

# The external table of a unit needing the host symbols in `need` (empty when it needs none).
def xa_jit_ext_table(symalist, need):
    if al_num_eq(al_len(need), 0):
        return {}
    else:
        return xa_jit_ext_bind(symalist, need, xa_jit_sym_len_mask(map_keys(need), 0), {})

# `xa-be-x64-emit-jit` (keep the two in step) with the host-symbol table bound by `xa-jit-ext-table`: links user, init
# and top-level IR plus data into a W^X JIT package at `jitvbase` (user functions precede `xa_init_program`, top-level
# code and far veneers follow it). The table holds only the externals the unit references (per call, nothing shared
# or stale across threads or units) and doubles as the assembler seed, so the package is byte-identical to the
# backend entry's (`xa-compile-air-x64-to-jit`).
def xa_jit_x64_emit(u_irs, init_ir, top_irs, udata, symalist, jitvbase):
    u_n = xa_be_x64_jit_norm_irs(u_irs, None)
    init_n = xa_norm_insts(init_ir)
    top_n = xa_be_x64_jit_norm_irs(top_irs, None)
    udata_n = xa_norm_insts(udata)
    local_lbls = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_be_x64_jit_collect_lbls(udata_n, __th_4)
                            )(xa_be_x64_jit_collect_irs_lbls(top_n, __th_3))
                    )(xa_be_x64_jit_collect_lbls(init_n, __th_2))
            )(xa_be_x64_jit_collect_irs_lbls(u_n, __th_1))
    )({})
    need = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_be_x64_jit_need_lbls(udata_n, local_lbls, __th_4)
                            )(xa_be_x64_jit_need_irs(top_n, local_lbls, __th_3))
                    )(xa_be_x64_jit_need_lbls(init_n, local_lbls, __th_2))
            )(xa_be_x64_jit_need_irs(u_n, local_lbls, __th_1))
    )({})
    ext_tbl = xa_jit_ext_table(symalist, need)
    jc = [local_lbls, ext_tbl, jitvbase]
    sst0 = xa_stream_new(0, ext_tbl)
    r1 = xa_be_x64_jit_stream_irs(u_n, jc, 0, {}, None, sst0)
    r2 = xa_be_x64_jit_stream_irs([init_n], jc, nth(1, r1), nth(2, r1), nth(3, r1), nth(0, r1))
    r3 = xa_be_x64_jit_stream_irs(top_n, jc, nth(1, r2), nth(2, r2), nth(3, r2), nth(0, r2))
    ven_rev = nth(3, r3)
    sst4 = (nth(0, r3) if (ven_rev is None) else xa_stream_add_ir(reverse(ven_rev), jitvbase, nth(0, r3)))
    return xa_stream_finish_jit(sst4, xa_be_x64_jit_rewrite_data(udata_n, local_lbls, ext_tbl, None), jitvbase)

# `xa-be-x64-compile-jit-from-cmod` (keep the two in step) linked by `xa-jit-x64-emit`: lowers a prepared cmod through
# AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for sandboxes) to x86-64 and links a W^X
# JIT package; the top-level function and its lifted lambdas are split past `xa_init_program` like the AOT layout.
def xa_jit_x64_from_cmod(cmod0, symalist, jitvbase):
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["jit", True, None])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    data_map = xa_air_build_data_map_loop(xa_air_mod_data(hmod), {})
    sb = al_bool((not (xa_cmod_sandbox_p(cmod0) is None)))
    lmod = (xa_air_opt_verify_hmod(True, hmod) if al_truthy(sb) else xa_air_opt_compile_hmod(None, hmod))
    lfuncs = xa_air_mod_funcs(lmod)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0)
    cmod0b = xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0)
    target = xa_air_ra_target_x64()
    f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None)
    upr = xa_be_x64_jit_compile_irs(
        head(f_sp),
        fn_lbl_map,
        data_map,
        cmod0b,
        sb,
        sb,
        al_bool((not al_truthy(sb))),
        target,
        None
    )
    tpr = xa_be_x64_jit_compile_irs(tail(f_sp), fn_lbl_map, data_map, tail(upr), sb, sb, None, target, None)
    ipr = xa_be_x64_jit_init_program_ir(tail(tpr), top_fn, fn_lbl_map)
    return xa_jit_x64_emit(head(upr), tail(ipr), head(tpr), xa_build_user_data(head(ipr)), symalist, jitvbase)

# x86-64 W^X JIT compile of raw forms (the backend's whole-program JIT front end, then `xa-jit-x64-from-cmod`).
# !caps: (!jit !io !try)
def xa_jit_x64_compile(forms, symalist, jitvbase):
    return xa_jit_x64_from_cmod(head(xa_be_x64_jit_frontend(forms)), symalist, jitvbase)

# Front end of the overlapped demand compile from the prepared forms `mforms` through the function-caps check: scan,
# `&rest` lowering, export uniqueness and function caps, the steps `xa-be-x64-jit-frontend` runs between its stdlib
# prelude and its uniqueness check (keep the two in step; the canonical fallback calls that front end itself).
# !caps: (!jit !io !try)
def xa_jit_aln_fe_mod(mforms):
    no_tc = xa_cli_no_typecheck_p()
    strict_tc = xa_cli_strict_types_p()
    mod0a = xa_cmod_new()
    mod0 = (
        xa_cmod_set_o2(mod0a, [None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
        if (al_truthy(no_tc) or al_truthy(strict_tc))
        else mod0a
    )
    mod1 = xa_rstl_lower_cmod(xa_scan_top_loop_pre(mforms, mod0))
    return xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), None)

# `xa-prep-forms-with` of the user-macro-expanded forms for the overlapped compile, returning `(forms . rchk)`. With
# the stdlib embedded it runs unchanged (`rchk` nil). Otherwise the passes of `xa-prep-forms-opts` run (keep the two
# in step) without its final reserved-name check, which parses the embedded stdlib; `rchk` (`(uforms . forms)`)
# hands that check to the overlapped wave, where `xa-jit-aln-chk-prep` reruns the canonical prelude.
def xa_jit_aln_prep_fast(uforms, embed, pm):
    if al_truthy(embed):
        return cons(xa_mod_localize_gen_privs(xa_prep_forms_with(uforms, True), pm), None)
    else:
        flags = xa_fe_scan_forms_opts(uforms, None)
        forms = (xa_nvl_forms(uforms) if (not al_equal((flags & 1), 0)) else uforms)
        hasmod = al_bool((not al_equal((flags & 2), 0)))
        modded = (xa_expand_modules(forms) if al_truthy(hasmod) else forms)
        expanded0 = (xa_expand_macros(modded) if al_truthy(hasmod) else (xa_expand_macros_body(modded, 0) if (not al_equal((flags & 4), 0)) else (xa_expand_macros_body(modded, 0) if al_truthy(xa_tr_needs_p(modded)) else (xa_expand_macros_body(modded, 0) if al_truthy(xa_ref_needs_p(modded)) else modded))))
        expanded = xa_mod_localize_gen_privs(expanded0, pm)
        return cons(expanded, [uforms, expanded, pm])

# Deferred half of `xa-jit-aln-prep-fast` (nil: nothing pending): the canonical `xa-prep-forms-with`, reserved-name
# check included, must reproduce the fast prelude's forms. A reserved name, or any drift between the two preludes,
# raises and sends the compile down the canonical order; returns t.
def xa_jit_aln_chk_prep(rchk):
    if (rchk is None):
        return True
    elif al_equal(xa_mod_localize_gen_privs(xa_prep_forms_with(nth(0, rchk), None), nth(2, rchk)), nth(1, rchk)):
        return True
    else:
        raise RuntimeError("xa-jit-aln: the fast stdlib prelude differs from xa-prep-forms-with")

# Canonical demand compile of a checked module: the whole program `full` goes through the same AIR lowering call the
# whole-program compile makes when the shake drops anything, so every lowering diagnostic fires in code that never
# runs. A unit with FFI declarations, or whose lowered module `xa-jit-aln-whole-p` flags (codegen, link or init
# failures the shaken compile would skip), takes the whole-program compile; otherwise only the functions that `entry`
# and the top-level forms reach are lowered for codegen, optimized, register-allocated and JIT-compiled.
def xa_jit_aln_canon(full, uforms, symalist, jitvbase, entry):
    kept = xa_jit_aln_demand_shake(full, uforms, entry)
    if al_num_eq(xa_list_len(xa_cmod_xcmfunord(kept)), xa_list_len(xa_cmod_xcmfunord(full))):
        return xa_jit_x64_from_cmod(kept, symalist, jitvbase)
    elif al_truthy(xa_jit_aln_ffi_p(full)):
        return xa_jit_x64_from_cmod(full, symalist, jitvbase)
    elif al_eq(xa_jit_aln_diag(full, symalist), sym("whole")):
        return xa_jit_x64_from_cmod(full, symalist, jitvbase)
    else:
        return xa_jit_x64_from_cmod(kept, symalist, jitvbase)

# Diagnostics half of a demand compile: lower the whole checked module with the whole-program compile's AIR lowering
# call (raising the same lowering diagnostics) and report `whole` when `xa-jit-aln-whole-p` finds a codegen, link or
# init failure the shaken compile would skip, else `kept`.
def xa_jit_aln_diag(full, symalist):
    lr = xa_air_l_lower_mod_cmod_opts(
        full,
        xa_air_pick_top_fn(xa_cmod_xcmfuns(full), 0),
        ["jit", True, None]
    )
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    if al_truthy(xa_jit_aln_whole_p(hmod, symalist)):
        return sym("whole")
    else:
        return sym("kept")

# `xa-jit-aln-whole-p` evidence of one slice of a module's scanned definitions, lowered exactly as
# `xa-air-l-lower-mod-cmod-opts` lowers them (the module's resolved signatures `fn-sigs`, FFI callback table `cbt`
# and options, fresh lowering state) and raising its first lowering error: the slice's `call.rt` target set (nil on
# an FFI call) consed with whether every data item it produced builds at JIT init.
def xa_jit_aln_diag_chunk(defs, fn_sigs, cbt, pure_clo, top_fn):
    if (defs is None):
        return cons({}, True)
    else:
        st0 = xa_air_l_mk_st(fn_sigs, cbt, None, 0)
        st0a = xa_air_l_st_set_opts(st0, pure_clo, None, None, top_fn)
        lr = xa_air_l_lower_defs_loop(defs, st0a, None)
        if al_truthy(xa_air_err_p(lr)):
            raise RuntimeError(tail(lr))
        else:
            return cons(xa_jit_aln_scan_fns(head(tail(lr)), {}), xa_jit_aln_data_ok_p(tail(tail(lr))))

# Add every key of the `call.rt` target set `m` to `acc`.
def xa_jit_aln_need_union(ks, m, acc):
    if (ks is None):
        return acc
    else:
        return xa_jit_aln_need_union(tail(ks), m, map_put(acc, head(ks), True))

# `xa-jit-aln-whole-p` over the per-slice evidence `rs` of `xa-jit-aln-diag-chunk`: t on an FFI call, on data the init
# could reject, or when the slices' `call.rt` targets are not all bound in `symalist`.
def xa_jit_aln_diag_whole_p(rs, symalist, need):
    if (rs is None):
        if al_num_eq(al_len(need), 0):
            return None
        else:
            return al_bool((not al_num_eq(al_len(xa_jit_ext_table(symalist, need)), al_len(need))))
    elif (head(head(rs)) is None):
        return True
    elif (not al_truthy(tail(head(rs)))):
        return True
    else:
        return xa_jit_aln_diag_whole_p(tail(rs), symalist, xa_jit_aln_need_union(map_keys(head(head(rs))), head(head(rs)), need))

# Parallel `xa-jit-aln-diag` of the overlapped demand compile: the whole-program AIR scan of `full` (closed-world
# analysis and resolved signatures, raising its diagnostics), then its definitions lowered as four LPT-balanced slices
# in one nested `par-let`, each returning only the small `xa-jit-aln-whole-p` evidence (no lowered CFG crosses
# threads). Lowering a definition depends only on the scan result, so a slice raises exactly the errors the
# sequential lowering raises for its definitions (the AOT build lowers whole programs the same way); the effect
# fixpoint that follows lowering only rewrites effect masks, which no part of the verdict reads.
def xa_jit_aln_diag_par(full, symalist):
    op = xa_air_l_cmod_parse_opts(["jit", True, None])
    pure_clo = xa_air_l_cmod_pure_clo_p(full, nth(1, op))
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(full), 0)
    sr = xa_air_l_scan_cmod(full, top_fn, nth(2, op))
    if al_truthy(xa_air_err_p(sr)):
        raise RuntimeError(tail(sr))
    else:
        fn_sigs = nth(0, tail(sr))
        cbt = xa_air_l_cb_data_tbl(xa_ffi_collect_callback_map(full))
        ch = xa_air_lpt_partition(xa_air_weight_defs_loop(nth(1, tail(sr)), None), 4)
        rs = (
            lambda r0, r1, r2, r3:
                [r0, r1, r2, r3]
        )(xa_jit_aln_diag_chunk(nth(0, ch), fn_sigs, cbt, pure_clo, top_fn), xa_jit_aln_diag_chunk(nth(1, ch), fn_sigs, cbt, pure_clo, top_fn), xa_jit_aln_diag_chunk(nth(2, ch), fn_sigs, cbt, pure_clo, top_fn), xa_jit_aln_diag_chunk(nth(3, ch), fn_sigs, cbt, pure_clo, top_fn))
        if al_truthy(xa_jit_aln_diag_whole_p(rs, symalist, {})):
            return sym("whole")
        else:
            return sym("kept")

# Deferred uniqueness check of the overlapped demand compile: `xa-check-unique-mod` validates and hands back its
# module unchanged, which this re-verifies (a check that rewrote its module raises here, so the compile falls back
# to the canonical order); returns t.
def xa_jit_aln_chk_unique(mod):
    if al_eq(xa_check_unique_mod(mod), mod):
        return True
    else:
        raise RuntimeError("xa-jit-aln: the uniqueness check changed its module")

# `xa-jit-x64-from-cmod` of `mod` overlapped with the deferred prelude, uniqueness and generic type checks:
# inside one `par-let` when `mod` compiles sequentially anyway, else after them on the calling thread (see
# `xa-jit-aln-par-min`).
def xa_jit_aln_checked_compile(rchk, mod1c, gchk, mod, symalist, jitvbase):
    if (xa_list_len(xa_cmod_xcmfunord(mod)) >= xa_jit_aln_par_min()):
        _c = (
            lambda cr, cu, cg:
                ((cg if al_truthy(cu) else None) if al_truthy(cr) else None)
        )(xa_jit_aln_chk_prep(rchk), xa_jit_aln_chk_unique(mod1c), xa_air_run_deferred_chk(gchk))
        return xa_jit_x64_from_cmod(mod, symalist, jitvbase)
    else:
        # par-let
        cr = xa_jit_aln_chk_prep(rchk)
        cu = xa_jit_aln_chk_unique(mod1c)
        cg = xa_air_run_deferred_chk(gchk)
        p = xa_jit_x64_from_cmod(mod, symalist, jitvbase)
        return p

# Unquoted AST weight of the functions `names` of a module (`funs` records, see `xa-air-expr-weight-loop`), added to
# `acc` and capped near `lim`.
def xa_jit_aln_mod_weight(names, funs, acc, lim):
    if ((names is None) or (acc >= lim)):
        return acc
    else:
        hit = xa_sb_get(head(names), funs)
        return xa_jit_aln_mod_weight(tail(names), funs, (acc if (hit is None) else xa_air_expr_weight_loop([nth(3, tail(hit))], acc, lim)), lim)

# True when a checked demand module is large enough for the overlapped wave to pay for entering the worker pool
# (thread start-up, the shared-heap publication GC): 8192 weight units of whole-program diagnostics lowering, or 2048
# when the generic type checker (`gchk`, typically the embedded stdlib's typed helpers) rides along. Smaller units
# stay single-threaded.
def xa_jit_aln_overlap_worth_p(full, gchk):
    w = xa_jit_aln_mod_weight(xa_cmod_xcmfunord(full), xa_cmod_xcmfuns(full), 0, 8192)
    return (al_bool((w >= 8192)) or (al_bool((not (gchk is None))) and al_bool((w >= 2048))))

# Overlapped demand compile from the user-macro-expanded forms: the same front end and decisions as the canonical
# order (`xa-be-x64-jit-frontend`, `xa-jit-aln-canon`) on the same module, with the validation-only checks (the
# prelude's reserved-name check, uniqueness, and the generic type checker handed back by
# `xa-infer-types-mod-core`) deferred into one `par-let` wave together with the parallel whole-program diagnostics
# lowering and the speculative compile of the kept functions; a compile that turns out to need the whole program
# recompiles it afterwards. Every check runs before a package is returned and deferring changes no module, so the
# package equals the canonical one; any raise sends `xa-jit-aln-compile-x64` down the canonical order instead.
# !caps: (!jit !io !try)
def xa_jit_aln_overlap(uforms, embed, symalist, jitvbase, entry, pm):
    pr = xa_jit_aln_prep_fast(uforms, embed, pm)
    rchk = tail(pr)
    mod1c = xa_jit_aln_fe_mod(head(pr))
    tr = xa_infer_types_mod_core(xa_infer_fixparams(xa_shake_mod(mod1c, None)), True, True, True)
    full = head(tr)
    gchk = tail(tr)
    kept = xa_jit_aln_demand_shake(full, uforms, entry)
    nk = xa_list_len(xa_cmod_xcmfunord(kept))
    if (not al_truthy(xa_jit_aln_overlap_worth_p(full, gchk))):
        _r = xa_jit_aln_chk_prep(rchk)
        _u = xa_jit_aln_chk_unique(mod1c)
        _g = xa_air_run_deferred_chk(gchk)
        return xa_jit_aln_canon(full, uforms, symalist, jitvbase, entry)
    elif al_num_eq(nk, xa_list_len(xa_cmod_xcmfunord(full))):
        return xa_jit_aln_checked_compile(rchk, mod1c, gchk, kept, symalist, jitvbase)
    elif al_truthy(xa_jit_aln_ffi_p(full)):
        return xa_jit_aln_checked_compile(rchk, mod1c, gchk, full, symalist, jitvbase)
    elif (nk >= xa_jit_aln_par_min()):
        d = (
            lambda cr, cu, cg, w:
                w
        )(xa_jit_aln_chk_prep(rchk), xa_jit_aln_chk_unique(mod1c), xa_air_run_deferred_chk(gchk), xa_jit_aln_diag_par(full, symalist))
        return xa_jit_x64_from_cmod((full if al_eq(d, sym("whole")) else kept), symalist, jitvbase)
    else:
        r = (
            lambda cr, cu, cg, w, p:
                cons(w, p)
        )(xa_jit_aln_chk_prep(rchk), xa_jit_aln_chk_unique(mod1c), xa_air_run_deferred_chk(gchk), xa_jit_aln_diag_par(full, symalist), xa_jit_x64_from_cmod(kept, symalist, jitvbase))
        if al_eq(head(r), sym("whole")):
            return xa_jit_x64_from_cmod(full, symalist, jitvbase)
        else:
            return tail(r)

# Proper-list length >= 0, or -1 if improper (shared by direct host macro walker and module resolver).
def xa_umac_fw_len(xs, acc):
    if (xs is None):
        return acc
    elif pairp(xs):
        return xa_umac_fw_len(tail(xs), al_wrap((acc + 1)))
    else:
        return -1

# Bind one parameter spec `p` into lexical map `lex` (mirror of `__xam_bind_one`).
def xa_umac_fw_bind_one(p, lex):
    s = (head(p) if pairp(p) else p)
    if (symbolp(s) and (not (s is None))):
        sn = string_downcase(str(s))
        if al_equal(sn, "&rest"):
            return lex
        else:
            return map_put(lex, sn, True)
    else:
        return lex

# Bind all parameter specs `ps` into lexical map `lex`.
def xa_umac_fw_bind_ps(ps, lex):
    if (ps is None):
        return lex
    elif pairp(ps):
        return xa_umac_fw_bind_ps(tail(ps), xa_umac_fw_bind_one(head(ps), lex))
    else:
        return xa_umac_fw_bind_one(ps, lex)

# Collect pattern-bound variable names into `lex` (returns `nil` on `record` pattern to fall back to sandbox JIT).
# local
def xa_umac_fw_pat_lex_l(stk, lex):
    if (stk is None):
        return lex
    else:
        p = head(stk)
        rem = tail(stk)
        if ((p is None) or al_eq(p, True) or numberp(p) or stringp(p)):
            return xa_umac_fw_pat_lex_l(rem, lex)
        elif symbolp(p):
            s = string_downcase(str(p))
            return xa_umac_fw_pat_lex_l(rem, (lex if al_equal(s, "_") else map_put(lex, s, True)))
        elif pairp(p):
            hd = head(p)
            if (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "quote") or
                    al_equal(string_downcase(str(hd)), "__xa_vec_lit"))):
                return xa_umac_fw_pat_lex_l(rem, lex)
            elif (symbolp(hd) and al_equal(string_downcase(str(hd)), "record")):
                return None
            elif (symbolp(hd) and al_equal(str(hd), ":") and al_num_eq(xa_umac_fw_len(p, 0), 3)):
                return xa_umac_fw_pat_lex_l(cons(nth(1, p), rem), lex)
            else:
                return xa_umac_fw_pat_lex_l(xa_mod_push_any(tail(p), rem), lex)
        else:
            return xa_umac_fw_pat_lex_l(rem, lex)

# Pattern lexical binder honoring `else` wildcard arm.
def xa_umac_fw_pat_lex(pat, lex):
    if (symbolp(pat) and al_equal(string_downcase(str(pat)), "else")):
        return lex
    else:
        return xa_umac_fw_pat_lex_l([pat], lex)

# Fast zero-alloc scan checking whether `x` contains any symbol in module resolution map `mm`.
# local
def xa_umac_fmrq(x, stk, mm):
    if pairp(x):
        a = head(x)
        if pairp(a):
            return xa_umac_fmrq(a, cons(tail(x), stk), mm)
        elif (symbolp(a) and (not (a is None)) and (string_downcase(str(a)) in mm)):
            return True
        else:
            return xa_umac_fmrq(tail(x), stk, mm)
    elif (symbolp(x) and (not (x is None)) and (string_downcase(str(x)) in mm)):
        return True
    elif (stk is None):
        return None
    else:
        return xa_umac_fmrq(head(stk), tail(stk), mm)

# Pop `n` values from `vs` onto `acc` and push the resulting list onto the remaining stack (mirror of `__xam_mr_pop`).
# local
def xa_umac_fmr_pop(n, vs, acc):
    if (n <= 0):
        return cons(acc, vs)
    else:
        return xa_umac_fmr_pop(al_wrap((n - 1)), tail(vs), cons(head(vs), acc))

# Queue reversed expressions `rxs` under scope `sc` onto module-resolution worklist `wk`.
# local
def xa_umac_fmr_xr(rxs, sc, wk):
    if (rxs is None):
        return wk
    else:
        return xa_umac_fmr_xr(tail(rxs), sc, cons([0, head(rxs), sc], wk))

# Queue forward expressions `xs` under scope `sc` onto `wk`.
# local
def xa_umac_fmr_xs(xs, sc, wk):
    return xa_umac_fmr_xr(reverse(xs), sc, wk)

# Queue reversed parameter specs `rps` (resolving 3-element refinement predicates) onto `wk`.
# local
def xa_umac_fmr_pr(rps, psc, wk):
    if (rps is None):
        return wk
    else:
        p = head(rps)
        return xa_umac_fmr_pr(tail(rps), psc, (
            cons(
                [1, head(p)],
                cons(
                    [1, nth(1, p)],
                    cons([0, nth(2, p), psc], cons([1, tail(tail(tail(p)))], cons([4], cons([4], cons([4], wk)))))
                )
            )
            if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p))))
            else cons([1, p], wk)
        ))

# Queue `let`/`let*`/`par-let` bindings and body for module-output resolution.
# local
def xa_umac_fmr_bn(bs, osc, isstar, nsc, racc, nb, x, wk):
    if (bs is None):
        return xa_rev_prepend(
            racc,
            cons([2, nb, None], xa_umac_fmr_xs(tail(tail(x)), nsc, cons([2, xa_umac_fw_len(x, 0), None], wk)))
        )
    else:
        b = head(bs)
        if (pairp(b) and al_num_eq(xa_umac_fw_len(b, 0), 2)):
            return xa_umac_fmr_bn(tail(bs), osc, isstar, xa_umac_fw_bind_one(head(b), nsc), cons(
                [2, 2, None],
                cons([0, nth(1, b), (nsc if al_truthy(isstar) else osc)], cons([1, head(b)], racc))
            ), al_wrap((nb + 1)), x, wk)
        else:
            return xa_umac_fmr_bn(tail(bs), osc, isstar, xa_umac_fw_bind_one(b, nsc), cons([1, b], racc), al_wrap((nb + 1)), x, wk)

# Queue reversed `cond`/`case`/`match`/`recv-match` clauses for module-output resolution; returns `nil` on `record` pat.
# local
def xa_umac_fmr_clr(rcls, sc, mode, wk):
    if (rcls is None):
        return wk
    else:
        cl = head(rcls)
        if (xa_umac_fw_len(cl, 0) < 1):
            return xa_umac_fmr_clr(tail(rcls), sc, mode, cons([1, cl], wk))
        elif al_num_eq(mode, 0):
            return xa_umac_fmr_clr(tail(rcls), sc, mode, cons([5, cl, sc], wk))
        elif al_num_eq(mode, 1):
            return xa_umac_fmr_clr(tail(rcls), sc, mode, cons([1, head(cl)], xa_umac_fmr_xs(tail(cl), sc, cons([2, xa_umac_fw_len(cl, 0), None], wk))))
        elif (al_num_eq(mode, 3) and
            pairp(head(cl)) and
            symbolp(head(head(cl))) and
            (not (head(head(cl)) is None)) and
            al_equal(string_downcase(str(head(head(cl)))), ":after") and
            pairp(tail(head(cl)))):
            return xa_umac_fmr_clr(tail(rcls), sc, mode, cons(
                [1, head(head(cl))],
                cons(
                    [0, nth(1, head(cl)), sc],
                    cons(
                        [1, tail(tail(head(cl)))],
                        cons([4], cons([4], xa_umac_fmr_xs(tail(cl), sc, cons([2, xa_umac_fw_len(cl, 0), None], wk))))
                    )
                )
            ))
        else:
            nsc = xa_umac_fw_pat_lex(head(cl), sc)
            if (nsc is None):
                return None
            else:
                return xa_umac_fmr_clr(tail(rcls), sc, mode, cons([1, head(cl)], xa_umac_fmr_xs(tail(cl), nsc, cons([2, xa_umac_fw_len(cl, 0), None], wk))))

# Queue one form `x` with head `hn` onto module-output resolution stack `wk`; returns `nil` on unsupported construct.
# local
def xa_umac_fmr_form(x, hn, sc, wk):
    if (al_truthy(xa_str_in(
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
        )) or
        (al_num_eq(string_find(hn, "__xa_", 0), 0) and (string_find(hn, "meta", 0) >= 0))):
        return cons([1, x], wk)
    elif al_equal(hn, "quasiquote"):
        if al_num_eq(xa_umac_fw_len(x, 0), 2):
            return cons([1, head(x)], cons([3, nth(1, x), 0, sc], cons([2, 2, None], wk)))
        else:
            return cons([1, x], wk)
    elif (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")):
        if ((xa_umac_fw_len(x, 0) < 2) or (xa_umac_fw_len(nth(1, x), 0) < 0)):
            return cons([1, x], wk)
        else:
            return xa_umac_fmr_bn(nth(1, x), sc, al_equal(hn, "let*"), sc, [[1, head(x)]], 0, x, wk)
    elif al_equal(hn, "lambda"):
        if (xa_umac_fw_len(x, 0) < 2):
            return cons([1, x], wk)
        else:
            ps = nth(1, x)
            psc = xa_umac_fw_bind_ps(ps, sc)
            aft = tail(tail(x))
            hasr = (pairp(aft) and (symbolp(head(aft)) and (al_equal(str(head(aft)), "->") and pairp(tail(aft)))))
            tl = xa_umac_fmr_xs((tail(tail(aft)) if al_truthy(hasr) else aft), psc, cons([2, xa_umac_fw_len(x, 0), None], wk))
            tl2 = (cons([1, head(aft)], cons([1, nth(1, aft)], tl)) if al_truthy(hasr) else tl)
            return cons(
                [1, head(x)],
                (
                    cons([1, ps], tl2)
                    if (xa_umac_fw_len(ps, 0) < 0)
                    else xa_umac_fmr_pr(reverse(ps), psc, cons([2, xa_umac_fw_len(ps, 0), None], tl2))
                )
            )
    elif (al_equal(hn, "bind") or al_equal(hn, "mv-let")):
        if (xa_umac_fw_len(x, 0) >= 3):
            return cons(
                [1, head(x)],
                cons(
                    [1, nth(1, x)],
                    cons(
                        [0, nth(2, x), sc],
                        xa_umac_fmr_xs(tail(tail(tail(x))), xa_umac_fw_bind_ps(nth(1, x), sc), cons([2, xa_umac_fw_len(x, 0), None], wk))
                    )
                )
            )
        else:
            return cons([1, x], wk)
    elif (al_equal(hn, "def") or
        al_equal(hn, "defun") or
        al_equal(hn, "def-") or
        al_equal(hn, "defun-local")):
        return None
    elif al_equal(hn, "cond"):
        w1 = xa_umac_fmr_clr(reverse(tail(x)), sc, 0, cons([2, xa_umac_fw_len(x, 0), None], wk))
        if (w1 is None):
            return None
        else:
            return cons([1, head(x)], w1)
    elif (al_equal(hn, "case") or al_equal(hn, "match")):
        if (xa_umac_fw_len(x, 0) >= 2):
            w1 = xa_umac_fmr_clr(reverse(tail(tail(x))), sc, (1 if al_equal(hn, "case") else 2), cons([2, xa_umac_fw_len(x, 0), None], wk))
            if (w1 is None):
                return None
            else:
                return cons([1, head(x)], cons([0, nth(1, x), sc], w1))
        else:
            return cons([1, x], wk)
    elif al_equal(hn, "recv-match"):
        w1 = xa_umac_fmr_clr(reverse(tail(x)), sc, 3, cons([2, xa_umac_fw_len(x, 0), None], wk))
        if (w1 is None):
            return None
        else:
            return cons([1, head(x)], w1)
    elif al_truthy(xa_str_in(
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
    )):
        return cons([6, x, sc], wk)
    else:
        return cons([5, x, sc], wk)

# Explicit-stack module-output resolver (mirror of `__xam_mr_run`); returns `(t . resolved)` or `nil` on fallback.
# local
def xa_umac_fmr_run(wk, vs, mm):
    if (wk is None):
        return cons(True, head(vs))
    else:
        it = head(wk)
        rem = tail(wk)
        k = head(it)
        if al_num_eq(k, 0):
            x = nth(1, it)
            sc = nth(2, it)
            if symbolp(x):
                res = (
                    x
                    if (x is None)
                    else (
                        lambda nm:
                            (x if (nm in sc) else (lambda q: (x if (q is None) else q))(mm.get(nm)))
                    )(string_downcase(str(x)))
                )
                return xa_umac_fmr_run(rem, cons(res, vs), mm)
            elif ((pairp(x) is None) or (xa_umac_fw_len(x, 0) < 0)):
                return xa_umac_fmr_run(rem, cons(x, vs), mm)
            elif ((head(x) is None) or (symbolp(head(x)) is None)):
                return xa_umac_fmr_run(cons([5, x, sc], rem), vs, mm)
            else:
                nw = xa_umac_fmr_form(x, string_downcase(str(head(x))), sc, rem)
                if (nw is None):
                    return None
                else:
                    return xa_umac_fmr_run(nw, vs, mm)
        elif al_num_eq(k, 1):
            return xa_umac_fmr_run(rem, cons(nth(1, it), vs), mm)
        elif al_num_eq(k, 2):
            return xa_umac_fmr_run(rem, xa_umac_fmr_pop(nth(1, it), vs, nth(2, it)), mm)
        elif al_num_eq(k, 3):
            q = nth(1, it)
            d = nth(2, it)
            sc = nth(3, it)
            if (pairp(q) is None):
                return xa_umac_fmr_run(rem, cons(q, vs), mm)
            else:
                hd = head(q)
                hn = (string_downcase(str(hd)) if (symbolp(hd) and (not (hd is None))) else "")
                one = (pairp(tail(q)) and al_bool((tail(tail(q)) is None)))
                if (al_truthy(one) and (al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing"))):
                    return xa_umac_fmr_run(cons(
                        [1, hd],
                        cons(
                            ([0, nth(1, q), sc] if al_num_eq(d, 0) else [3, nth(1, q), al_wrap((d - 1)), sc]),
                            cons([2, 2, None], rem)
                        )
                    ), vs, mm)
                elif (al_truthy(one) and al_equal(hn, "quasiquote")):
                    return xa_umac_fmr_run(cons([1, hd], cons([3, nth(1, q), al_wrap((d + 1)), sc], cons([2, 2, None], rem))), vs, mm)
                else:
                    return xa_umac_fmr_run(cons([3, hd, d, sc], cons([3, tail(q), d, sc], cons([4], rem))), vs, mm)
        elif al_num_eq(k, 4):
            return xa_umac_fmr_run(rem, cons(cons(head(tail(vs)), head(vs)), tail(tail(vs))), mm)
        elif al_num_eq(k, 5):
            return xa_umac_fmr_run(xa_umac_fmr_xs(nth(1, it), nth(2, it), cons([2, xa_umac_fw_len(nth(1, it), 0), None], rem)), vs, mm)
        else:
            return xa_umac_fmr_run(cons(
                [1, head(nth(1, it))],
                xa_umac_fmr_xs(tail(nth(1, it)), nth(2, it), cons([2, xa_umac_fw_len(nth(1, it), 0), None], rem))
            ), vs, mm)

# Resolve free module-local names in macro output `ex` when a module macro expands inside its own module;
# returns `(t . ex2)` or `nil` on fallback.
def xa_umac_fmr_out(ex, hn, lex, ctx):
    m = lex.get(0)
    if ((not (m is None)) and al_equal(m, (al_at(ctx, 3)).get(hn))):
        mm = (al_at(ctx, 5)).get(m)
        if ((not (mm is None)) and al_truthy(xa_umac_fmrq(ex, None, mm))):
            return xa_umac_fmr_run([[0, ex, lex]], None, mm)
        else:
            return cons(True, ex)
    else:
        return cons(True, ex)

# Return proper-list length of `xs` (>= 0), -1 if improper, or -2 if exceeding step budget `lim`.
def xa_fev_plen_lim(xs, acc, lim):
    if (xs is None):
        return acc
    elif (lim <= 0):
        return -2
    elif (not pairp(xs)):
        return -1
    else:
        return xa_fev_plen_lim(tail(xs), al_wrap((acc + 1)), al_wrap((lim - 1)))

# Return proper-list length of `xs` (>= 0), or -1 if improper.
def xa_fev_plen(xs, acc):
    return xa_fev_plen_lim(xs, acc, 200000)

# Safe `nth` charging fuel per step; returns `(list t val rem-fuel rem-mem)` or `nil`.
# local
def xa_fev_safe_nth(i, xs, fuel, mem):
    if ((fuel <= 0) or (i < 0) or (not pairp(xs))):
        return None
    elif al_num_eq(i, 0):
        return [True, head(xs), al_wrap((fuel - 1)), mem]
    else:
        return xa_fev_safe_nth(al_wrap((i - 1)), tail(xs), al_wrap((fuel - 1)), mem)

# Prepend reversed proper lists `rev-lists` onto `tail` in order.
# local
def xa_fev_append_rev(rev_lists, tail_2):
    if (rev_lists is None):
        return tail_2
    else:
        return xa_fev_append_rev(tail(rev_lists), xa_append_fast(head(rev_lists), tail_2))

# Tail-recursive safe `append` charging fuel and allocation bytes per copied element and requiring EVERY argument
# (including the last) to be a proper list; returns `(list t val rem-fuel rem-mem)` or `nil`.
# local
def xa_fev_safe_append_loop(args, rev_lists, fuel, mem):
    if (args is None):
        return [True, xa_fev_append_rev(rev_lists, None), fuel, mem]
    else:
        pl = xa_fev_plen_lim(head(args), 0, fuel)
        if (pl < 0):
            return None
        else:
            f1 = al_wrap((fuel - al_wrap((pl + 1))))
            if (tail(args) is None):
                if (f1 <= 0):
                    return None
                else:
                    return [True, xa_fev_append_rev(rev_lists, head(args)), f1, mem]
            else:
                m1 = al_wrap((mem - al_wrap((pl * 32))))
                if ((f1 <= 0) or (m1 <= 0)):
                    return None
                else:
                    return xa_fev_safe_append_loop(tail(args), cons(head(args), rev_lists), f1, m1)

# Safe `cat`/`string-append` over string arguments capped at 65,536 bytes and charged against both `fuel` and `mem`.
# local
def xa_fev_safe_cat(args, tot, rev_acc, fuel, mem):
    if (args is None):
        f1 = al_wrap((fuel - al_wrap((1 + (tot >> 4)))))
        m1 = al_wrap((mem - al_wrap((tot + 32))))
        if ((f1 <= 0) or (m1 <= 0)):
            return None
        else:
            return [True, xa_join_rev(rev_acc), f1, m1]
    elif (not stringp(head(args))):
        return None
    else:
        nt = al_wrap((tot + al_len(head(args))))
        if (nt > 65536):
            return None
        else:
            return xa_fev_safe_cat(tail(args), nt, cons(head(args), rev_acc), fuel, mem)

# Fuel-bounded structural equality over `(a . b)` pairs on `stk` (short-circuiting on `eq`), returning `(list t bool rem-fuel)` or `nil`.
def xa_fev_safe_equal(stk, fuel):
    if (fuel <= 0):
        return None
    elif (stk is None):
        return [True, True, fuel]
    else:
        a = head(head(stk))
        b = tail(head(stk))
        rem = tail(stk)
        f1 = al_wrap((fuel - 1))
        if al_eq(a, b):
            return xa_fev_safe_equal(rem, f1)
        elif (pairp(a) and pairp(b)):
            return xa_fev_safe_equal(cons(cons(head(a), head(b)), cons(cons(tail(a), tail(b)), rem)), f1)
        elif (pairp(a) or pairp(b) or vecp(a) or vecp(b)):
            if (vecp(a) and vecp(b)):
                return None
            else:
                return [True, None, f1]
        elif al_equal(a, b):
            return xa_fev_safe_equal(rem, f1)
        else:
            return [True, None, f1]

# Verify an AST value fits within `lim` tree nodes before calling host `format-sexp`, returning remaining budget or -1.
# local
def xa_fev_tree_ok(stk, lim):
    if (lim <= 0):
        return -1
    elif (stk is None):
        return lim
    else:
        x = head(stk)
        rem = tail(stk)
        if pairp(x):
            return xa_fev_tree_ok(cons(head(x), cons(tail(x), rem)), al_wrap((lim - 1)))
        elif vecp(x):
            return -1
        else:
            return xa_fev_tree_ok(rem, al_wrap((lim - 1)))

# Safe `member` using fuel-bounded equality over a proper list; returns `(list t sublist-or-nil rem-fuel)` or `nil`.
def xa_fev_safe_member(x, xs, fuel):
    if (fuel <= 0):
        return None
    elif (xs is None):
        return [True, None, fuel]
    elif (not pairp(xs)):
        return None
    else:
        eqr = xa_fev_safe_equal([cons(x, head(xs))], fuel)
        if (eqr is None):
            return None
        elif al_truthy(nth(1, eqr)):
            return [True, xs, nth(2, eqr)]
        else:
            return xa_fev_safe_member(x, tail(xs), nth(2, eqr))

# Safe `assoc` using fuel-bounded equality over an alist of pairs; returns `(list t pair-or-nil rem-fuel rem-mem)` or `nil`.
# local
def xa_fev_safe_assoc(k, xs, fuel, mem):
    if (fuel <= 0):
        return None
    elif (xs is None):
        return [True, None, fuel, mem]
    elif ((not pairp(xs)) or (not pairp(head(xs)))):
        return None
    else:
        eqr = xa_fev_safe_equal([cons(k, head(head(xs)))], fuel)
        if (eqr is None):
            return None
        elif al_truthy(nth(1, eqr)):
            return [True, head(xs), nth(2, eqr), mem]
        else:
            return xa_fev_safe_assoc(k, tail(xs), nth(2, eqr), mem)

# Drop `n` leading pairs from `xs` for `__xam_drop`.
# local
def xa_fev_drop(n, xs):
    if ((n <= 0) or (xs is None) or (not pairp(xs))):
        return xs
    else:
        return xa_fev_drop(al_wrap((n - 1)), tail(xs))

# True when `x` is a host fixnum (non-f64 number fitting in signed 61-bit fixnum range).
# local
def xa_fev_fixp(x):
    return ((xa_fixnum_fits(x) if (not f64p(x)) else None) if numberp(x) else None)

# Safe fixnum arithmetic & comparisons; returns `(list t val fuel mem)` or `nil` on overflow/bignum/div0.
# local
def xa_fev_bi_num(hn, args, fuel, mem):
    if (pairp(args) and pairp(tail(args)) and (tail(tail(args)) is None)):
        a = head(args)
        b = nth(1, args)
        if (al_truthy(xa_fev_fixp(a)) and al_truthy(xa_fev_fixp(b))):
            if (al_equal(hn, "fx+") or al_equal(hn, "+")):
                r = (a + b)
                if al_truthy(xa_fixnum_fits(r)):
                    return [True, r, fuel, mem]
                else:
                    return None
            elif (al_equal(hn, "fx-") or al_equal(hn, "-")):
                r = (a - b)
                if al_truthy(xa_fixnum_fits(r)):
                    return [True, r, fuel, mem]
                else:
                    return None
            elif (al_equal(hn, "fx*") or al_equal(hn, "*")):
                if ((a >= -100000000) and (a <= 100000000) and (b >= -100000000) and (b <= 100000000)):
                    return [True, al_wrap((a * b)), fuel, mem]
                else:
                    return None
            elif al_equal(hn, "fx/"):
                if al_num_eq(b, 0):
                    return None
                else:
                    return [True, al_wrap((a // b)), fuel, mem]
            elif al_equal(hn, "/"):
                if al_num_eq(b, 0):
                    return None
                else:
                    r = al_div(a, b)
                    if al_truthy(xa_fixnum_fits(r)):
                        return [True, r, fuel, mem]
                    else:
                        return None
            elif (al_equal(hn, "fxmod") or al_equal(hn, "mod")):
                if al_num_eq(b, 0):
                    return None
                else:
                    return [True, (a % b), fuel, mem]
            elif (al_equal(hn, "fx=") or al_equal(hn, "=")):
                return [True, al_bool(al_num_eq(a, b)), fuel, mem]
            elif (al_equal(hn, "fx<") or al_equal(hn, "<")):
                return [True, al_bool((a < b)), fuel, mem]
            elif (al_equal(hn, "fx>") or al_equal(hn, ">")):
                return [True, al_bool((a > b)), fuel, mem]
            elif (al_equal(hn, "fx<=") or al_equal(hn, "<=")):
                return [True, al_bool((a <= b)), fuel, mem]
            elif (al_equal(hn, "fx>=") or al_equal(hn, ">=")):
                return [True, al_bool((a >= b)), fuel, mem]
            else:
                return None
        else:
            return None
    else:
        return None

# Safe string/symbol/index builtins charging fuel & allocation bytes and rejecting bignum indices cleanly.
# local
def xa_fev_bi_str(hn, args, n, fuel, mem):
    if al_equal(hn, "str"):
        if (al_num_eq(n, 1) and
            al_truthy((
                lambda a:
                    (al_bool((a is None)) or (al_eq(a, True) or (symbolp(a) or (stringp(a) or numberp(a)))))
            )(head(args)))):
            s = str(head(args))
            m1 = al_wrap((mem - al_wrap((al_len(s) + 32))))
            if (m1 <= 0):
                return None
            else:
                return [True, s, fuel, m1]
        else:
            return None
    elif (al_equal(hn, "sym") or al_equal(hn, "string-to-symbol")):
        if (al_num_eq(n, 1) and
            stringp(head(args)) and
            (al_len(head(args)) > 0) and
            (al_len(head(args)) <= 4096)):
            m1 = al_wrap((mem - al_wrap((al_len(head(args)) + 32))))
            if (m1 <= 0):
                return None
            else:
                return [True, string_to_symbol(head(args)), fuel, m1]
        elif (al_equal(hn, "sym") and al_num_eq(n, 1) and symbolp(head(args))):
            return [True, head(args), fuel, mem]
        else:
            return None
    elif al_equal(hn, "string-downcase"):
        if (al_num_eq(n, 1) and stringp(head(args))):
            ln = al_len(head(args))
            f1 = al_wrap((fuel - al_wrap((1 + (ln >> 4)))))
            m1 = al_wrap((mem - al_wrap((ln + 32))))
            if ((f1 <= 0) or (m1 <= 0)):
                return None
            else:
                return [True, string_downcase(head(args)), f1, m1]
        else:
            return None
    elif (al_equal(hn, "cat") or al_equal(hn, "string-append")):
        return xa_fev_safe_cat(args, 0, None, fuel, mem)
    elif (al_equal(hn, "len") or al_equal(hn, "length") or al_equal(hn, "string-length")):
        if al_num_eq(n, 1):
            a = head(args)
            if stringp(a):
                return [True, al_len(a), fuel, mem]
            elif ((not al_equal(hn, "string-length")) and vecp(a)):
                return [True, al_len(a), fuel, mem]
            elif ((not al_equal(hn, "string-length")) and ((a is None) or pairp(a))):
                pl = xa_fev_plen_lim(a, 0, fuel)
                if (pl >= 0):
                    return [True, pl, al_wrap((fuel - al_wrap((pl + 1)))), mem]
                else:
                    return None
            else:
                return None
        else:
            return None
    elif (al_equal(hn, "sub") or al_equal(hn, "substring")):
        if (al_num_eq(n, 3) and
            stringp(head(args)) and
            al_truthy(xa_fev_fixp(nth(1, args))) and
            al_truthy(xa_fev_fixp(nth(2, args)))):
            s = head(args)
            i = nth(1, args)
            j = nth(2, args)
            if ((i >= 0) and (i <= j) and (j <= al_len(s))):
                m1 = al_wrap((mem - al_wrap((al_wrap((j - i)) + 32))))
                if (m1 <= 0):
                    return None
                else:
                    return [True, al_sub(s, i, j), fuel, m1]
            else:
                return None
        else:
            return None
    elif al_equal(hn, "string-find"):
        if (al_num_eq(n, 3) and
            stringp(head(args)) and
            stringp(nth(1, args)) and
            al_truthy(xa_fev_fixp(nth(2, args)))):
            s = head(args)
            i = nth(2, args)
            if ((i >= 0) and (i <= al_len(s))):
                return [True, string_find(s, nth(1, args), i), fuel, mem]
            else:
                return None
        else:
            return None
    elif al_equal(hn, "string-eq-at"):
        if (al_num_eq(n, 3) and
            stringp(head(args)) and
            al_truthy(xa_fev_fixp(nth(1, args))) and
            stringp(nth(2, args)) and
            (nth(1, args) >= 0)):
            return [True, string_eq_at(head(args), nth(1, args), nth(2, args)), fuel, mem]
        else:
            return None
    elif (al_equal(hn, "char-code-at") or al_equal(hn, "byte") or al_equal(hn, "at")):
        if (al_num_eq(n, 2) and al_truthy(xa_fev_fixp(nth(1, args)))):
            a = head(args)
            i = nth(1, args)
            if (stringp(a) and (i >= 0) and (i < al_len(a))):
                return [True, al_at(a, i), fuel, mem]
            elif (al_equal(hn, "at") and vecp(a) and (i >= 0) and (i < al_len(a))):
                return [True, al_vec_ref(a, i), fuel, mem]
            elif (al_equal(hn, "at") and pairp(a)):
                return xa_fev_safe_nth(i, a, fuel, mem)
            else:
                return None
        else:
            return None
    elif al_equal(hn, "format-sexp"):
        if al_num_eq(n, 1):
            cap = (fuel if (fuel < 8192) else 8192)
            rem = xa_fev_tree_ok([head(args)], cap)
            if (rem < 0):
                return None
            else:
                fs = format_sexp(head(args))
                m1 = al_wrap((mem - al_wrap((al_len(fs) + 32))))
                if (m1 <= 0):
                    return None
                else:
                    return [True, fs, al_wrap((fuel - al_wrap((cap - rem)))), m1]
        else:
            return None
    else:
        return xa_fev_bi_num(hn, args, fuel, mem)

# Apply a pure builtin `hn` to evaluated argument list `args` charging fuel & allocation bytes; returns
# `(list t val rem-fuel rem-mem)` or `nil` to fall back cleanly to the sandbox JIT.
def xa_fev_apply_bi(hn, args, fuel, mem):
    n = xa_fev_plen_lim(args, 0, fuel)
    if (n < 0):
        return None
    else:
        f1 = al_wrap((fuel - al_wrap((n + 1))))
        if ((f1 <= 0) or (mem <= 0)):
            return None
        elif al_equal(hn, "cons"):
            if (al_num_eq(n, 2) and (mem > 32)):
                return [True, cons(head(args), nth(1, args)), f1, al_wrap((mem - 32))]
            else:
                return None
        elif al_equal(hn, "car"):
            if (al_num_eq(n, 1) and pairp(head(args))):
                return [True, head(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "cdr"):
            if (al_num_eq(n, 1) and pairp(head(args))):
                return [True, tail(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "caar"):
            if (al_num_eq(n, 1) and pairp(head(args)) and pairp(head(head(args)))):
                return [True, head(head(head(args))), f1, mem]
            else:
                return None
        elif al_equal(hn, "cadr"):
            if (al_num_eq(n, 1) and pairp(head(args)) and pairp(tail(head(args)))):
                return [True, head(tail(head(args))), f1, mem]
            else:
                return None
        elif al_equal(hn, "cdar"):
            if (al_num_eq(n, 1) and pairp(head(args)) and pairp(head(head(args)))):
                return [True, tail(head(head(args))), f1, mem]
            else:
                return None
        elif al_equal(hn, "cddr"):
            if (al_num_eq(n, 1) and pairp(head(args)) and pairp(tail(head(args)))):
                return [True, tail(tail(head(args))), f1, mem]
            else:
                return None
        elif al_equal(hn, "list"):
            m1 = al_wrap((mem - al_wrap((n * 32))))
            if (m1 <= 0):
                return None
            else:
                return [True, args, f1, m1]
        elif al_equal(hn, "append"):
            return xa_fev_safe_append_loop(args, None, f1, mem)
        elif al_equal(hn, "reverse"):
            if al_num_eq(n, 1):
                pl = xa_fev_plen_lim(head(args), 0, f1)
                if (pl < 0):
                    return None
                else:
                    m1 = al_wrap((mem - al_wrap((pl * 32))))
                    if (m1 <= 0):
                        return None
                    else:
                        return [True, reverse(head(args)), al_wrap((f1 - al_wrap((pl + 1)))), m1]
            else:
                return None
        elif al_equal(hn, "nth"):
            if (al_num_eq(n, 2) and al_truthy(xa_fev_fixp(head(args)))):
                return xa_fev_safe_nth(head(args), nth(1, args), f1, mem)
            else:
                return None
        elif (al_equal(hn, "null") or al_equal(hn, "not")):
            if al_num_eq(n, 1):
                return [True, al_bool((head(args) is None)), f1, mem]
            else:
                return None
        elif al_equal(hn, "pairp"):
            if al_num_eq(n, 1):
                return [True, pairp(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "symbolp"):
            if al_num_eq(n, 1):
                return [True, symbolp(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "stringp"):
            if al_num_eq(n, 1):
                return [True, stringp(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "numberp"):
            if al_num_eq(n, 1):
                return [True, numberp(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "f64p"):
            if al_num_eq(n, 1):
                return [True, f64p(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "vecp"):
            if al_num_eq(n, 1):
                return [True, vecp(head(args)), f1, mem]
            else:
                return None
        elif al_equal(hn, "eq"):
            if al_num_eq(n, 2):
                a = head(args)
                b = nth(1, args)
                if al_eq(a, b):
                    return [True, True, f1, mem]
                elif ((stringp(a) and stringp(b)) or
                    (f64p(a) and f64p(b)) or
                    (numberp(a) and
                        numberp(b) and
                        (not al_truthy(xa_fev_fixp(a))) and
                        (not al_truthy(xa_fev_fixp(b))))):
                    return None
                else:
                    return [True, None, f1, mem]
            else:
                return None
        elif al_equal(hn, "equal"):
            if al_num_eq(n, 2):
                r = xa_fev_safe_equal([cons(head(args), nth(1, args))], f1)
                if (r is None):
                    return None
                else:
                    return [True, nth(1, r), nth(2, r), mem]
            else:
                return None
        elif al_equal(hn, "member"):
            if al_num_eq(n, 2):
                r = xa_fev_safe_member(head(args), nth(1, args), f1)
                if (r is None):
                    return None
                else:
                    return [True, nth(1, r), nth(2, r), mem]
            else:
                return None
        elif al_equal(hn, "assoc"):
            if al_num_eq(n, 2):
                return xa_fev_safe_assoc(head(args), nth(1, args), f1, mem)
            else:
                return None
        elif al_equal(hn, "__xam_mg"):
            if (al_num_eq(n, 2) and
                numberp(head(args)) and
                (not f64p(head(args))) and
                stringp(nth(1, args)) and
                (al_len(nth(1, args)) <= 1024)):
                res = string_to_symbol(("__mg_" + (str(head(args)) + ("_" + nth(1, args)))))
                m1 = al_wrap((mem - 64))
                if (m1 <= 0):
                    return None
                else:
                    return [True, res, f1, m1]
            else:
                return None
        elif al_equal(hn, "__xam_spl"):
            if al_num_eq(n, 1):
                pl = xa_fev_plen_lim(head(args), 0, f1)
                if (pl >= 0):
                    return [True, head(args), al_wrap((f1 - al_wrap((pl + 1)))), mem]
                else:
                    return None
            else:
                return None
        elif al_equal(hn, "xa-std-proper-list-p"):
            if al_num_eq(n, 1):
                pl = xa_fev_plen_lim(head(args), 0, f1)
                if (pl >= 0):
                    return [True, True, al_wrap((f1 - al_wrap((pl + 1)))), mem]
                elif al_num_eq(pl, -1):
                    return [True, None, f1, mem]
                else:
                    return None
            else:
                return None
        elif al_equal(hn, "__xam_len"):
            if (al_num_eq(n, 2) and al_truthy(xa_fev_fixp(nth(1, args)))):
                pl = xa_fev_plen_lim(head(args), 0, f1)
                if (pl >= 0):
                    return [True, al_wrap((nth(1, args) + pl)), al_wrap((f1 - al_wrap((pl + 1)))), mem]
                elif al_num_eq(pl, -1):
                    return [True, -1, f1, mem]
                else:
                    return None
            else:
                return None
        elif al_equal(hn, "__xam_drop"):
            if (al_num_eq(n, 2) and
                al_truthy(xa_fev_fixp(head(args))) and
                (head(args) >= 0) and
                (head(args) < f1)):
                return [True, xa_fev_drop(head(args), nth(1, args)), al_wrap((f1 - head(args))), mem]
            else:
                return None
        elif al_equal(hn, "error"):
            return None
        else:
            return xa_fev_bi_str(hn, args, n, f1, mem)

# Insert a list of gensym name strings into map `am`.
def xa_umac_fw_ids_put(ids, am):
    if (ids is None):
        return am
    else:
        return xa_umac_fw_ids_put(tail(ids), map_put(am, head(ids), True))

# Add `__mg_<id>_*` symbol `x` to `am` when valid (generic `>=` handles bignum ids safely).
# local
def xa_umac_fw_mg_add(x, am):
    if symbolp(x):
        s = string_downcase(str(x))
        if ((al_len(s) >= 7) and
            al_truthy(string_eq_at(s, 0, "__mg_")) and
            (xa_umac_parse_mg_id_loop(s, 5, al_len(s), 0) >= 0)):
            return map_put(am, s, True)
        else:
            return am
    else:
        return am

# Collect all `__mg_<id>_*` symbols across AST worklist into map `am`.
def xa_umac_fw_mgc(x, rem, am):
    if pairp(x):
        a = head(x)
        if (pairp(a) or vecp(a)):
            return xa_umac_fw_mgc(a, cons(tail(x), rem), am)
        else:
            return xa_umac_fw_mgc(tail(x), rem, xa_umac_fw_mg_add(a, am))
    elif vecp(x):
        r2 = xa_umac_push_vec(x, 0, al_len(x), rem)
        if (r2 is None):
            return am
        else:
            return xa_umac_fw_mgc(head(r2), tail(r2), am)
    elif (rem is None):
        return xa_umac_fw_mg_add(x, am)
    else:
        return xa_umac_fw_mgc(head(rem), tail(rem), xa_umac_fw_mg_add(x, am))

# Budget-charged check whether `s` is derived from a gensym prefix in `am` (`__mg_<id>_<pfx><non-alnum>...`);
# returns `(cons matched-bool rem-bud)` or `nil` when `bud` is exhausted (sealing O(N^2) long-symbol CPU DoS).
# local
def xa_umac_fw_derived_bud(s, am, i, n, bud):
    if (bud <= 0):
        return None
    elif (i >= n):
        return cons(None, bud)
    elif al_truthy((
        lambda c:
            al_bool((not (((c >= 48) and (c <= 57)) or ((c >= 97) and (c <= 122)) or ((c >= 65) and (c <= 90)))))
    )(al_at(s, i))):
        b1 = al_wrap((bud - al_wrap((i + 1))))
        if (b1 <= 0):
            return None
        elif (al_sub(s, 0, i) in am):
            return cons(True, b1)
        else:
            return xa_umac_fw_derived_bud(s, am, al_wrap((i + 1)), n, b1)
    else:
        return xa_umac_fw_derived_bud(s, am, al_wrap((i + 1)), n, al_wrap((bud - 1)))

# True when `sh` is one of the allowed `__xa_b_<builtin>` alias heads in macro output.
# local
def xa_umac_fw_ok_bi_p(sh):
    return (
        (
            (
                lambda bn:
                    (
                        al_bool((string_find(bn, "|", 0) < 0)) and
                        al_bool((string_find(
                            "|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-wall-seconds|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|shm-ring-attach|shm-ring-call|shm-ring-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|",
                            ("|" + (bn + "|")),
                            0
                        ) >= 0))
                    )
            )(al_sub(sh, 7, al_len(sh)))
            if al_truthy(string_eq_at(sh, 0, "__xa_b_"))
            else None
        )
        if (al_len(sh) > 7)
        else None
    )

# Check whether lowercase symbol `target` appears anywhere in bounded AST worklist `stk`.
# local
def xa_umac_fw_sym_in_p(stk, target):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            if al_equal(string_downcase(str(x)), target):
                return True
            else:
                return xa_umac_fw_sym_in_p(rem, target)
        elif pairp(x):
            return xa_umac_fw_sym_in_p(cons(head(x), cons(tail(x), rem)), target)
        elif vecp(x):
            return xa_umac_fw_sym_in_p(xa_umac_push_vec(x, 0, al_len(x), rem), target)
        else:
            return xa_umac_fw_sym_in_p(rem, target)

# Bounded check that macro input `args` stays within `rem-nodes` (16,384) and nesting `max-d` (256), matching
# sandbox pre-checks so oversized inputs fall back immediately to the real OS sandbox.
def xa_umac_fw_arg_ok_p(stk, rem_n, max_d):
    if (rem_n <= 0):
        return None
    elif (stk is None):
        return True
    else:
        it = head(stk)
        x = head(it)
        d = tail(it)
        rem = tail(stk)
        if (d > max_d):
            return None
        elif pairp(x):
            return xa_umac_fw_arg_ok_p(cons(cons(head(x), al_wrap((d + 1))), cons(cons(tail(x), d), rem)), al_wrap((rem_n - 1)), max_d)
        elif vecp(x):
            return None
        elif (symbolp(x) and (al_len(str(x)) > 4096)):
            return None
        elif (stringp(x) and (al_len(x) > 4096)):
            return None
        else:
            return xa_umac_fw_arg_ok_p(rem, al_wrap((rem_n - 1)), max_d)

# Compiled host mirror of `__xam_chk_out_l`: validates hygiene, privacy, gensyms (bignum-safe and budget-charged),
# serializability, tree node budget `bud`, and nesting depth `<= 256`; returns `(cons gm rem-bud)` or `nil` on fallback.
def xa_umac_fchk_out_l(stk, args, mid, am, hn, ctx, gm, bud):
    if (bud <= 0):
        return None
    elif (stk is None):
        return cons(gm, bud)
    else:
        it = head(stk)
        x = head(it)
        d = tail(it)
        rem = tail(stk)
        b1 = al_wrap((bud - 1))
        if (d > 256):
            return None
        elif symbolp(x):
            s = string_downcase(str(x))
            sn = al_len(s)
            if (sn > 4096):
                return None
            elif ((sn >= 5) and
                (al_truthy(string_eq_at(s, 0, "__xa_")) or
                    ((sn >= 6) and al_truthy(string_eq_at(s, 0, "__xam_"))))):
                return None
            elif al_truthy((
                lambda pm:
                    (
                        al_bool((not (pm is None))) and
                        (
                            al_bool((not al_equal(pm, (al_at(ctx, 3)).get(hn)))) and
                            al_bool((xa_umac_fw_sym_in_p([args], s) is None))
                        )
                    )
            )((al_at(ctx, 2)).get(s))):
                return None
            elif ((sn >= 7) and al_truthy(string_eq_at(s, 0, "__mg_"))):
                id = xa_umac_parse_mg_id_loop(s, 5, sn, 0)
                if (id < 0):
                    return xa_umac_fchk_out_l(rem, args, mid, am, hn, ctx, gm, b1)
                elif al_equal(id, mid):
                    return xa_umac_fchk_out_l(rem, args, mid, am, hn, ctx, map_put(gm, s, mid), b1)
                else:
                    am2 = (
                        xa_umac_fw_ids_put((al_at(ctx, 4)).get(hn), xa_umac_fw_mgc(args, None, {}))
                        if numberp(am)
                        else am
                    )
                    if (s in am2):
                        return xa_umac_fchk_out_l(rem, args, mid, am2, hn, ctx, gm, b1)
                    else:
                        dr = xa_umac_fw_derived_bud(s, am2, 7, sn, al_wrap((b1 - sn)))
                        if ((not (dr is None)) and
                            al_truthy(head(dr)) and
                            al_truthy((lambda ow: (al_bool((ow is None)) or al_equal(ow, mid)))(gm.get(s)))):
                            return xa_umac_fchk_out_l(rem, args, mid, am2, hn, ctx, map_put(gm, s, mid), tail(dr))
                        else:
                            return None
            else:
                return xa_umac_fchk_out_l(rem, args, mid, am, hn, ctx, gm, b1)
        elif pairp(x):
            if (symbolp(head(x)) and
                al_truthy((
                    lambda sh:
                        (True if al_equal(sh, "__xa_vec_lit") else xa_umac_fw_ok_bi_p(sh))
                )(string_downcase(str(head(x)))))):
                return xa_umac_fchk_out_l(cons(cons(tail(x), al_wrap((d + 1))), rem), args, mid, am, hn, ctx, gm, b1)
            else:
                return xa_umac_fchk_out_l(cons(cons(head(x), al_wrap((d + 1))), cons(cons(tail(x), d), rem)), args, mid, am, hn, ctx, gm, b1)
        elif vecp(x):
            return None
        elif ((x is None) or numberp(x) or f64p(x) or stringp(x)):
            return xa_umac_fchk_out_l(rem, args, mid, am, hn, ctx, gm, b1)
        else:
            return None

# Build symbol-keyed `!map` `csym` from candidate map key list `ks` (lowercase symbol -> lowercase name string).
# !unique: acc: !map, -> !map
def xa_umac_cmap_syms(ks, acc: dict[Any, Any]) -> dict[Any, Any]:
    if (ks is None):
        return acc
    else:
        return xa_umac_cmap_syms(tail(ks), map_put(acc, string_to_symbol(head(ks)), head(ks)))

# Direct-spine candidate symbol collector caching lowercase non-candidate symbols as `0` in `!map` `csym`.
# local
# !unique: csym: !map
def xa_umac_syms_in_walk(forms, cmap, dups, x, stk, csym: dict[Any, Any], out):
    if pairp(x):
        hd = head(x)
        tl = tail(x)
        if pairp(hd):
            return xa_umac_syms_in_walk(forms, cmap, dups, hd, (stk if (tl is None) else cons(tl, stk)), csym, out)
        elif (symbolp(hd) and (not (hd is None))):
            r0 = csym.get(hd)
            if al_eq(r0, 0):
                if (not (tl is None)):
                    return xa_umac_syms_in_walk(forms, cmap, dups, tl, stk, csym, out)
                elif pairp(stk):
                    return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, out)
                else:
                    return xa_umac_syms_in_next(forms, cmap, dups, csym, out)
            elif (not (r0 is None)):
                o1 = cons(r0, out)
                if (not (tl is None)):
                    return xa_umac_syms_in_walk(forms, cmap, dups, tl, stk, csym, o1)
                elif pairp(stk):
                    return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, o1)
                else:
                    return xa_umac_syms_in_next(forms, cmap, dups, csym, o1)
            else:
                s = str(hd)
                up = xa_str_has_upper_p(s, 0, al_len(s))
                low = (string_downcase(s) if al_truthy(up) else s)
                hit = (xa_sb_has_p(low, cmap) if al_truthy(up) else None)
                o1 = (cons(low, out) if al_truthy(hit) else out)
                c1: dict[Any, Any] = map_put(csym, hd, (low if al_truthy(hit) else 0))  # !unique
                if (not (tl is None)):
                    return xa_umac_syms_in_walk(forms, cmap, dups, tl, stk, c1, o1)
                elif pairp(stk):
                    return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), c1, o1)
                else:
                    return xa_umac_syms_in_next(forms, cmap, dups, c1, o1)
        elif vecp(hd):
            return xa_umac_syms_in_walk(forms, cmap, dups, (None if (tl is None) else tl), xa_umac_push_vec(hd, 0, al_len(hd), stk), csym, out)
        elif (not (tl is None)):
            return xa_umac_syms_in_walk(forms, cmap, dups, tl, stk, csym, out)
        elif pairp(stk):
            return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, out)
        else:
            return xa_umac_syms_in_next(forms, cmap, dups, csym, out)
    elif (symbolp(x) and (not (x is None))):
        r0 = csym.get(x)
        if al_eq(r0, 0):
            if pairp(stk):
                return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, out)
            else:
                return xa_umac_syms_in_next(forms, cmap, dups, csym, out)
        elif (not (r0 is None)):
            if pairp(stk):
                return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, cons(r0, out))
            else:
                return xa_umac_syms_in_next(forms, cmap, dups, csym, cons(r0, out))
        else:
            s = str(x)
            up = xa_str_has_upper_p(s, 0, al_len(s))
            low = (string_downcase(s) if al_truthy(up) else s)
            hit = (xa_sb_has_p(low, cmap) if al_truthy(up) else None)
            o1 = (cons(low, out) if al_truthy(hit) else out)
            c1: dict[Any, Any] = map_put(csym, x, (low if al_truthy(hit) else 0))  # !unique
            if pairp(stk):
                return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), c1, o1)
            else:
                return xa_umac_syms_in_next(forms, cmap, dups, c1, o1)
    elif vecp(x):
        s1 = xa_umac_push_vec(x, 0, al_len(x), stk)
        if pairp(s1):
            return xa_umac_syms_in_walk(forms, cmap, dups, head(s1), tail(s1), csym, out)
        else:
            return xa_umac_syms_in_next(forms, cmap, dups, csym, out)
    elif pairp(stk):
        return xa_umac_syms_in_walk(forms, cmap, dups, head(stk), tail(stk), csym, out)
    else:
        return xa_umac_syms_in_next(forms, cmap, dups, csym, out)

# Advance fused non-candidate symbol scan to the next non-prunable top-level form.
# !unique: csym: !map
def xa_umac_syms_in_next(forms, cmap, dups, csym: dict[Any, Any], out):
    if (forms is None):
        return out
    else:
        f = head(forms)
        if al_truthy(xa_umac_is_prunable_cand_p(f, cmap, dups)):
            return xa_umac_syms_in_next(tail(forms), cmap, dups, csym, out)
        else:
            return xa_umac_syms_in_walk(tail(forms), cmap, dups, f, None, csym, out)

