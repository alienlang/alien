# [Alien pure view (python) | 1114 fns, 0 structs | 123 effectful]
# effects: sys-exec=2, xa-jit-call=3, io=5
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

# Return `cflags` with slot 6 (`no-tc`) and slot 8 (`strict-tc`) set, preserving slots 0..5, slot 7 (`pend`), and slot 9 (`mt-opts`).
def xa_cflags_with_tc(cflags, no_tc, strict_tc):
    pend = xa_nth_safe(7, cflags)
    mt = xa_nth_safe(9, cflags)
    if ((no_tc is None) and (strict_tc is None)):
        return cflags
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

# Return `cflags` with slot 9 (`mt-opts`) attached while preserving slots 0..8.
def xa_cflags_with_mt(cflags, mt_opts):
    if (mt_opts is None):
        return cflags
    else:
        return [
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

# Compute and cache per-function return-value counts in `cflags` once when `--trace` is active.
def xa_trace_cache_retcounts(mod):
    if (xa_cmod_trace_fn(mod) is None):
        return mod
    else:
        cf = xa_cmod_cflags(mod)
        return xa_cmod_set_cflags(
            mod,
            xa_cflags_with_tc([
                nth(0, cf),
                nth(1, cf),
                nth(2, cf),
                nth(3, cf),
                xa_trace_retcounts(mod),
                xa_nth_safe(5, cf),
                None,
                xa_nth_safe(7, cf)
            ], xa_nth_safe(6, cf), xa_nth_safe(8, cf))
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
        fs = f64_to_str(qv)
        return [maxs, al_wrap((w + 2)), (mod if al_num_eq(al_len(fs), 0) else tail(xa_cmod_intern_str(fs, mod)))]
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
        a1 = cons([9, "rt_b_f64"], xa_init_emit_str_buf(f64_to_str(qv), 7, qenv, acc))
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
# An f64 is rebuilt from its shortest decimal text by `rt_b_f64` (string in rdi), exactly like `xa-init-emit-qval-buf`.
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
        return cons(ctx, xa_emit(xa_cg_str_into(f64_to_str(qv), 7, mod), call("rt_b_f64")))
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

# Determine the list of externally visible exported function names (explicit exports, or all non-private functions).
def xa_export_names_for(mod):
    exps = xa_cmod_xcmexports(mod)
    if (al_bool((exps is None)) is None):
        return xa_filter_export_names(xa_cmod_xcmfunord(mod), xa_build_name_set(exps, None), None)
    else:
        return xa_shake_collect_pub(xa_cmod_xcmfunord(mod), xa_cmod_xcmlocals(mod), None)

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
# xa-export-names-for (the (export ...) set, else every non-def- function), so reject unique params there.
def xa_check_jit_export_uniq(mod):
    _ok = xa_jit_export_uniq_loop(xa_export_names_for(mod), xa_cmod_utbl(mod))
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

# Extract the owning function id encoded in a lifted-lambda closure label (`<objpfx>xclo_lam_f<fid>_*`), or `nil`.
def xa_parse_lam_btbl_fid(lbl, objpfx):
    pl = al_len(objpfx)
    n = al_len(lbl)
    if ((n >= al_wrap((pl + 12))) and
        (al_num_eq(pl, 0) or al_truthy(string_eq_at(lbl, 0, objpfx))) and
        al_truthy(string_eq_at(lbl, pl, "xclo_lam_f"))):
        return xa_parse_uint_until(lbl, al_wrap((pl + 10)), n, 95, 0, None)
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
    r = xa_air_pool_raw_data_loop(reverse(xs), {}, {}, None)
    aliases = head(r)
    if al_num_eq(al_len(aliases), 0):
        return reverse(xs)
    else:
        return xa_air_pool_raw_data_aliases(tail(r), aliases, None)

# Assemble user data, optionally pooling native AOT runtime constants before relocation layout.
def xa_build_user_data_opts(mod, pool_p):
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
    expnames = xa_export_names_for(mod)
    __th_1 = d10
    __th_2 = xa_emit_data_exports_body(expnames, mod, __th_1)
    __th_3 = xa_emit_exports_btbl_term_onto(__th_2)
    __th_4 = xa_emit_data_exports_body(xa_cmod_xcmfunord(mod), mod, __th_3)
    __th_5 = xa_emit_data_lam_btbl_loop(xa_cmod_xcmdata(mod), mod, __th_4)
    __th_6 = xa_emit_exports_term_onto(__th_5)
    __th_7 = xa_emit_data_prof_table(mod, __th_6)
    return reverse(__th_7)

# Preserve the original data layout for JIT and other emitters not using the portable AOT constant pool.
def xa_build_user_data(mod):
    return xa_build_user_data_opts(mod, None)

# Select pooling only for native AOT finalization; code and labels have all been collected at this point.
def xa_build_user_data_pooled(mod):
    return xa_build_user_data_opts(mod, True)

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

# Pack a chunk's mixed byte-word/relocation accumulator into a compact `i64-vec` plus an indexed relocation list for fast worker transfer.
def xa_par_pack_cacc(cacc, rev_idx, pk_fwd, rels_fwd):
    if (cacc is None):
        return [rev_idx, list(pk_fwd), rels_fwd]
    else:
        el = head(cacc)
        if pairp(el):
            return xa_par_pack_cacc(tail(cacc), al_wrap((rev_idx + 1)), cons(0, pk_fwd), cons(cons(rev_idx, el), rels_fwd))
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

# Classify a pair head for pre-interning: 1 for `quote`, 2 for `case`, else 0 (symbols are interned lowercased,
# so comparing the head symbol with `eq` matches the downcased-name test without building strings).
def xa_par_preintern_head(hd):
    if al_eq(hd, sym("quote")):
        return 1
    elif al_eq(hd, sym("case")):
        return 2
    else:
        return 0

# Pre-intern one node; descend into its left child without consing it onto the traversal stack.
def xa_par_preintern_node(cur, rem, mod):
    if stringp(cur):
        return xa_par_preintern_loop(rem, tail(xa_cmod_intern_str(cur, mod)))
    elif numberp(cur):
        if al_truthy(xa_fixnum_fits(cur)):
            return xa_par_preintern_loop(rem, mod)
        else:
            return xa_par_preintern_loop(rem, tail(xa_cmod_intern_big(str(cur), mod)))
    elif pairp(cur):
        hd = head(cur)
        tl = tail(cur)
        name = xa_par_preintern_head(hd)
        if al_num_eq(name, 1):
            return xa_par_preintern_loop(rem, (
                (
                    lambda qv:
                        (tail(xa_cmod_intern_str(qv, mod)) if stringp(qv) else ((mod if al_truthy(xa_fixnum_fits(qv)) else tail(xa_cmod_intern_big(str(qv), mod))) if numberp(qv) else (tail(xa_cmod_intern_sym(str(qv), mod)) if (symbolp(qv) and (not (qv is None)) and (not al_eq(qv, True))) else mod)))
                )(head(tl))
                if pairp(tl)
                else mod
            ))
        elif (al_num_eq(name, 2) and pairp(tl)):
            pr = xa_par_preintern_case_cls(tail(tl), mod, cons(head(tl), rem))
            return xa_par_preintern_loop(tail(pr), head(pr))
        else:
            return xa_par_preintern_node(hd, cons(tl, rem), mod)
    elif vecp(cur):
        return xa_par_preintern_loop(xa_par_push_vec(cur, (al_len(cur) - 1), rem), mod)
    else:
        return xa_par_preintern_loop(rem, mod)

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
        return xa_par_merge_chunks_range(res_vec, al_wrap((idx + 1)), end_idx, mod1b, vbase, al_wrap((pos + cpos)), gtbl1, acc1, cold1, syms1, symord1, strs1, strord1, bigs1, bigord1, quos1, data1, keep_vec_p)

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

# Encode a 5-byte relative `jmp`/`call` in an XAO `.text` stream, emitting a 32-bit relocation when `lbl` is external.
def xa_xao_text_rel5(opc, lbl, pos, rem, tbl, chs, defs, rels):
    if (not al_truthy(xa_sb_has_p(lbl, tbl))):
        return xa_xao_text_loop(rem, (pos + 5), tbl, cons(xa_pk1_u32(opc, 0), chs), defs, cons(cons((pos + 1), lbl), rels))
    else:
        return xa_xao_text_loop(rem, (pos + 5), tbl, xa_enc_rel5_raw(opc, lbl, pos, tbl, chs), defs, rels)

# Encode a 6-byte conditional `jcc` in an XAO `.text` stream, deferring unresolved external labels to relocations.
def xa_xao_text_jcc(cc, lbl, pos, rem, tbl, chs, defs, rels):
    if (not al_truthy(xa_sb_has_p(lbl, tbl))):
        return xa_xao_text_jcc_ext(cc, lbl, pos, rem, tbl, chs, defs, rels)
    else:
        return xa_xao_text_loop(rem, (pos + 6), tbl, xa_enc_jcc_raw(cc, lbl, pos, tbl, chs), defs, rels)

# Emit a placeholder 6-byte `jcc rel32` instruction with an external `TEXT_REL32` relocation entry.
def xa_xao_text_jcc_ext(cc, lbl, pos, rem, tbl, chs, defs, rels):
    ccnum = xa_cc_code(cc)
    opc2 = (128 + ccnum)
    pk = xa_pk2_u32(15, opc2, 0)
    return xa_xao_text_loop(rem, (pos + 6), tbl, cons(pk, chs), defs, cons(cons((pos + 2), lbl), rels))

# Encode a 7-byte RIP-relative `lea`/`mov` in an XAO `.text` stream, emitting a relocation when `lbl` is external.
def xa_xao_text_ripop(opc, r, lbl, pos, rem, tbl, chs, defs, rels):
    if (not al_truthy(xa_sb_has_p(lbl, tbl))):
        return xa_xao_text_ripop_ext(opc, r, lbl, pos, rem, tbl, chs, defs, rels)
    else:
        return xa_xao_text_loop(rem, (pos + 7), tbl, xa_enc_ripop_raw(opc, r, lbl, pos, tbl, chs), defs, rels)

# Emit a placeholder 7-byte RIP-relative instruction with an external `TEXT_REL32` relocation entry.
def xa_xao_text_ripop_ext(opc, r, lbl, pos, rem, tbl, chs, defs, rels):
    rex = xa_rex(1, xa_reg_hi(r), 0, 0)
    mrm = xa_modrm(0, xa_reg_lo(r), 5)
    pk = xa_pk3_u32(rex, opc, mrm, 0)
    return xa_xao_text_loop(rem, (pos + 7), tbl, cons(pk, chs), defs, cons(cons((pos + 3), lbl), rels))

# Encode an 8/9-byte RIP-relative `movdqu` (op 180) in XAO `.text`, emitting a relocation when `lbl` is external.
def xa_xao_text_movdqu_xrip(xmm, lbl, pos, rem, tbl, chs, defs, rels):
    sz = (9 if al_num_eq(xa_reg_hi(xa_chk_reg16(xmm, "movdqu-xrip")), 1) else 8)
    if (not al_truthy(xa_sb_has_p(lbl, tbl))):
        return xa_xao_text_loop(rem, (pos + sz), tbl, xa_enc_movdqu_xrip_ext(xmm, chs), defs, cons(cons((pos + (sz - 4)), lbl), rels))
    else:
        return xa_xao_text_loop(rem, (pos + sz), tbl, xa_enc_movdqu_xrip_raw(xmm, lbl, pos, tbl, chs), defs, rels)

# Assemble relaxed code IR into an XAO `.text` chunk list, recording local symbol definitions and external 32-bit relocations.
def xa_xao_text_loop(insts, pos, tbl, chs, defs, rels):
    if (insts is None):
        return [pos, reverse(chs), reverse(defs), reverse(rels)]
    else:
        ins = head(insts)
        rem = tail(insts)
        op = head(ins)
        if al_equal(op, 0):
            return xa_xao_text_lbl(nth(1, ins), pos, rem, tbl, chs, defs, rels)
        elif al_equal(op, 7):
            return xa_xao_text_rel5(233, nth(1, ins), pos, rem, tbl, chs, defs, rels)
        elif al_equal(op, 9):
            return xa_xao_text_rel5(232, nth(1, ins), pos, rem, tbl, chs, defs, rels)
        elif al_equal(op, 5):
            return xa_xao_text_jcc(nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
        elif al_equal(op, 15):
            return xa_xao_text_ripop(141, nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
        elif al_equal(op, 16):
            return xa_xao_text_ripop(139, nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
        elif al_equal(op, 17):
            return xa_xao_text_ripop(137, nth(2, ins), nth(1, ins), pos, rem, tbl, chs, defs, rels)
        elif al_equal(op, 180):
            return xa_xao_text_movdqu_xrip(nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
        else:
            sz = xa_inst_size(ins, pos)
            nchs = xa_enc_inst_raw(ins, pos, tbl, chs)
            return xa_xao_text_loop(rem, (pos + sz), tbl, nchs, defs, rels)

# Record a string-named label's `.text` byte offset into the XAO symbol-definition list.
def xa_xao_text_lbl(lbl, pos, rem, tbl, chs, defs, rels):
    if stringp(lbl):
        return xa_xao_text_loop(rem, pos, tbl, chs, cons(cons(lbl, pos), defs), rels)
    else:
        return xa_xao_text_loop(rem, pos, tbl, chs, defs, rels)

# Relax code IR at offset 0 and encode it into XAO `.text` chunks, definitions, and relocations.
def xa_xao_enc_text_chs(codeinsts):
    rel = xa_relax_code_chunk(codeinsts, 0, 0, None)
    tbl = nth(1, rel)
    rcode = nth(2, rel)
    return xa_xao_text_loop(rcode, 0, tbl, None, None, None)

# Encode XAO `.text` IR into `(length hex-string defs rels)` for text-format `XAO1` objects.
def xa_xao_enc_text(codeinsts):
    r = xa_xao_enc_text_chs(codeinsts)
    return [nth(0, r), xa_chunks_to_hex_loop(nth(1, r), None), nth(2, r), nth(3, r)]

# Encode XAO `.text` IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects.
def xa_xao_enc_text_bin(codeinsts):
    r = xa_xao_enc_text_chs(codeinsts)
    return [nth(0, r), xa_chunks_to_bytes(nth(1, r)), nth(2, r), nth(3, r)]

# Assemble normalized data IR into XAO section chunks, recording label definitions and 64-bit pointer relocations.
def xa_xao_data_loop(insts, pos, chs, defs, rels):
    if (insts is None):
        return [pos, reverse(chs), reverse(defs), reverse(rels)]
    else:
        ins = head(insts)
        rem = tail(insts)
        op = head(ins)
        if al_equal(op, 0):
            return xa_xao_data_lbl(nth(1, ins), pos, rem, chs, defs, rels)
        elif al_equal(op, 47):
            return xa_xao_data_loop(rem, (pos + 8), cons(-8, chs), defs, cons(cons(pos, nth(1, ins)), rels))
        else:
            sz = xa_inst_size(ins, pos)
            nchs = xa_enc_inst_raw(ins, pos, None, chs)
            return xa_xao_data_loop(rem, (pos + sz), nchs, defs, rels)

# Record a string-named label's data-section byte offset into the XAO symbol-definition list.
def xa_xao_data_lbl(lbl, pos, rem, chs, defs, rels):
    if stringp(lbl):
        return xa_xao_data_loop(rem, pos, chs, cons(cons(lbl, pos), defs), rels)
    else:
        return xa_xao_data_loop(rem, pos, chs, defs, rels)

# Normalize data IR and encode it into XAO data chunks, definitions, and 64-bit relocations.
def xa_xao_enc_data_chs(datainsts):
    dnorm = xa_norm_insts(datainsts)
    return xa_xao_data_loop(dnorm, 0, None, None, None)

# Encode XAO data IR into `(length hex-string defs rels)` for text-format `XAO1` objects.
def xa_xao_enc_data(datainsts):
    r = xa_xao_enc_data_chs(datainsts)
    return [nth(0, r), xa_chunks_to_hex_loop(nth(1, r), None), nth(2, r), nth(3, r)]

# Encode XAO data IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects.
def xa_xao_enc_data_bin(datainsts):
    r = xa_xao_enc_data_chs(datainsts)
    return [nth(0, r), xa_chunks_to_bytes(nth(1, r)), nth(2, r), nth(3, r)]

# XAO1 names are whitespace-delimited tokens: escape backslash, space, tab, LF, CR as \\ \s \t \n \r and the empty name as \e
# (tools/xa_xao_linker.aln xal-unesc-slice reverses it). Names without those characters are emitted unchanged.
def xa_xao_esc_rep(c):
    if al_equal(c, 92):
        return "\\\\"
    elif al_equal(c, 32):
        return "\\s"
    elif al_equal(c, 9):
        return "\\t"
    elif al_equal(c, 10):
        return "\\n"
    elif al_equal(c, 13):
        return "\\r"
    else:
        return None

# Iteratively escape whitespace/backslash characters in an XAO1 symbol token.
def xa_xao_esc_loop(s, i, n, start, acc):
    if (i >= n):
        return xa_join_rev(cons(al_sub(s, start, n), acc))
    else:
        r = xa_xao_esc_rep(al_at(s, i))
        if (r is None):
            return xa_xao_esc_loop(s, (i + 1), n, start, acc)
        else:
            return xa_xao_esc_loop(s, (i + 1), n, (i + 1), cons(r, cons(al_sub(s, start, i), acc)))

# Escape a symbol name for whitespace-delimited `XAO1` records (encoding empty strings as `\e`).
def xa_xao_esc(s):
    if al_equal(al_len(s), 0):
        return "\\e"
    else:
        return xa_xao_esc_loop(s, 0, al_len(s), 0, None)

# Format `(sym . offset)` section definitions as `TEXT_DEF`/`GDATA_DEF`/`MDATA_DEF`/`CDATA_DEF` XAO1 lines.
def xa_xao_fmt_defs(tag, defs, acc):
    if (defs is None):
        return acc
    else:
        d = head(defs)
        ln = xa_cat5(tag, " ", xa_xao_esc(head(d)), " ", (str(tail(d)) + "\n"))
        return xa_xao_fmt_defs(tag, tail(defs), cons(ln, acc))

# Format `(offset . sym)` relocations as `TEXT_REL32` or `CDATA_REL64` XAO1 lines.
def xa_xao_fmt_rels(tag, rels, acc):
    if (rels is None):
        return acc
    else:
        r = head(rels)
        ln = xa_cat5(tag, " ", str(head(r)), " ", (xa_xao_esc(tail(r)) + "\n"))
        return xa_xao_fmt_rels(tag, tail(rels), cons(ln, acc))

# Format module exports as `EXPORT <name> <clbl> <elbl> <arity>` XAO1 lines.
def xa_xao_fmt_exports(names, mod, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        arity = nth(1, frec)
        clbl = xa_clo_lbl_of(fid, fname, mod)
        elbl = xa_obj_sym("xen_", fid, mod)
        p1 = xa_cat4("EXPORT ", xa_xao_esc(fname), " ", xa_xao_esc(clbl))
        p2 = xa_cat5(" ", xa_xao_esc(elbl), " ", str(arity), "\n")
        return xa_xao_fmt_exports(tail(names), mod, cons((p1 + p2), acc))

# Extract the byte offset of the synthetic `xbt_end` boundary label from `tdefs` and strip it from exported defs.
def xa_xao_extract_user_text_end(defs, lbl, acc):
    if (defs is None):
        return cons(None, reverse(acc))
    else:
        d = head(defs)
        if al_equal(head(d), lbl):
            return cons(tail(d), xa_rev_prepend(acc, tail(defs)))
        else:
            return xa_xao_extract_user_text_end(tail(defs), lbl, cons(d, acc))

# Format `BTBL <clbl> <elbl>` XAO1 lines for every module function (public and private `def-`).
def xa_xao_fmt_btbl_funs(names, mod, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        clbl = xa_clo_lbl_of(fid, fname, mod)
        elbl = xa_obj_sym("xen_", fid, mod)
        ln = xa_cat5("BTBL ", xa_xao_esc(clbl), " ", xa_xao_esc(elbl), "\n")
        return xa_xao_fmt_btbl_funs(tail(names), mod, cons(ln, acc))

# Format `BTBL <clbl> <elbl>` XAO1 lines for lifted-lambda closure labels owned by module functions.
def xa_xao_fmt_btbl_lams(items, mod, acc):
    if (items is None):
        return acc
    else:
        it = head(items)
        if (pairp(it) and al_equal(head(it), 0) and pairp(tail(it)) and stringp(nth(1, it))):
            clbl = nth(1, it)
            fid = xa_parse_lam_btbl_fid(clbl, xa_cmod_xcmobjpfx(mod))
            if (fid is None):
                return xa_xao_fmt_btbl_lams(tail(items), mod, acc)
            else:
                elbl = xa_obj_sym("xen_", fid, mod)
                ln = xa_cat5("BTBL ", xa_xao_esc(clbl), " ", xa_xao_esc(elbl), "\n")
                return xa_xao_fmt_btbl_lams(tail(items), mod, cons(ln, acc))
        else:
            return xa_xao_fmt_btbl_lams(tail(items), mod, acc)

# Conditionally format a `USER_TEXT_END <off>` XAO1 directive when a non-user tail boundary is recorded.
def xa_xao_fmt_user_text_end(ute, acc):
    if (ute is None):
        return acc
    else:
        return cons(xa_cat3("USER_TEXT_END ", str(ute), "\n"), acc)

# Pack a function's per-parameter uniqueness flags into a 60-bit fixnum bitmask for cross-module XAO metadata.
def xa_xao_pu_mask(pu, idx, acc):
    if (pu is None):
        return acc
    else:
        nacc = ((acc | al_wrap((1 << (idx & 63)))) if ((idx < 60) and (not (head(pu) is None))) else acc)
        return xa_xao_pu_mask(tail(pu), (idx + 1), nacc)

# Emit `UNIQ_EXPORT` XAO1 lines advertising exported functions that require unique (`!`) parameters.
def xa_xao_fmt_uniq_exports(names, utbl, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        uhit = (
            None
            if (utbl is None)
            else (
                lambda h1:
                    (xa_sb_get(string_downcase(fname), utbl) if (h1 is None) else h1)
            )(xa_sb_get(fname, utbl))
        )
        if ((uhit is None) or (tail(uhit) is None)):
            return xa_xao_fmt_uniq_exports(tail(names), utbl, acc)
        else:
            umask = xa_xao_pu_mask(head(tail(uhit)), 0, 0)
            if (umask > 0):
                ln = xa_cat5("UNIQ_EXPORT ", xa_xao_esc(string_downcase(fname)), " ", str(umask), "\n")
                return xa_xao_fmt_uniq_exports(tail(names), utbl, cons(ln, acc))
            else:
                return xa_xao_fmt_uniq_exports(tail(names), utbl, acc)

# Insertion-sort helper placing a `(key . val)` pair in lexicographical key order.
def xa_xao_ins_pair_loop[V](p: tuple[str, V], xs: XaCompStrAlist[V], revpfx: XaCompStrAlist[V]) -> XaCompStrAlist[V]:
    if ((xs is None) or (xa_str_cmp(head(p), head(head(xs))) <= 0)):
        return xa_rev_prepend(revpfx, cons(p, xs))
    else:
        return xa_xao_ins_pair_loop(p, tail(xs), cons(head(xs), revpfx))

# Sort `(key . val)` pairs deterministically by key name so XAO metadata output is reproducible.
def xa_xao_sort_pairs[V](xs: XaCompStrAlist[V], acc: XaCompStrAlist[V]) -> XaCompStrAlist[V]:
    if (xs is None):
        return acc
    else:
        return xa_xao_sort_pairs(tail(xs), xa_xao_ins_pair_loop(head(xs), acc, None))

# Collect `?xu <name>` cross-module checked uniqueness masks stored in the module's globals map.
def xa_xao_collect_checked_uniq(ks, globs, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        if ((al_len(k) >= 6) and al_equal(al_sub(k, 0, 5), " ?xu ")):
            vhit = xa_sb_get(k, globs)
            umask = (0 if (vhit is None) else tail(vhit))
            if (numberp(umask) and (umask > 0)):
                return xa_xao_collect_checked_uniq(tail(ks), globs, cons(cons(al_sub(k, 5, al_len(k)), umask), acc))
            else:
                return xa_xao_collect_checked_uniq(tail(ks), globs, acc)
        else:
            return xa_xao_collect_checked_uniq(tail(ks), globs, acc)

# Format sorted `(name . umask)` entries as `UNIQ_CHECKED` XAO1 lines.
def xa_xao_emit_uniq_checked(pairs, acc):
    if (pairs is None):
        return acc
    else:
        p = head(pairs)
        ln = xa_cat5("UNIQ_CHECKED ", xa_xao_esc(head(p)), " ", str(tail(p)), "\n")
        return xa_xao_emit_uniq_checked(tail(pairs), cons(ln, acc))

# Emit all `UNIQ_CHECKED` XAO1 lines recording caller-verified unique-parameter masks for externs.
def xa_xao_fmt_uniq_checked(mod, acc):
    globs = xa_cmod_xcmglobs(mod)
    if (globs is None):
        return acc
    else:
        pairs = xa_xao_collect_checked_uniq(map_keys(globs), globs, None)
        if (pairs is None):
            return acc
        else:
            return xa_xao_emit_uniq_checked(xa_xao_sort_pairs(pairs, None), acc)

# Emit `CAP_EXPORT` XAO1 lines recording each exported function's required capability bitmask.
def xa_xao_fmt_cap_exports(names, mod, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        low = string_downcase(fname)
        globs = xa_cmod_xcmglobs(mod)
        xhit = (None if (globs is None) else xa_sb_get((" ?xf " + low), globs))
        xmask = (0 if (xhit is None) else tail(xhit))
        fchit = xa_sb_get(fname, xa_cmod_fncaps(mod))
        dcaps = (None if ((fchit is None) or (tail(fchit) is None)) else head(tail(fchit)))
        cmask = (xmask | xa_caps_to_mask(dcaps))
        if (cmask > 0):
            ln = xa_cat5("CAP_EXPORT ", xa_xao_esc(low), " ", str(cmask), "\n")
            return xa_xao_fmt_cap_exports(tail(names), mod, cons(ln, acc))
        else:
            return xa_xao_fmt_cap_exports(tail(names), mod, acc)

# Collect `?xc <name>` and `?xcok <name>` (setting bit 65536 for compiler-verified effect-poly/typed closure args) into a map.
def xa_xao_collect_checked_caps_map(ks, globs, mp):
    if (ks is None):
        return mp
    else:
        k = head(ks)
        if ((al_len(k) >= 6) and al_equal(al_sub(k, 0, 5), " ?xc ")):
            vhit = xa_sb_get(k, globs)
            cmask = (0 if (vhit is None) else tail(vhit))
            if (numberp(cmask) and (cmask > 0)):
                nm = al_sub(k, 5, al_len(k))
                prev = mp.get(nm)
                nv = (cmask if (prev is None) else (prev | cmask))
                return xa_xao_collect_checked_caps_map(tail(ks), globs, map_put(mp, nm, nv))
            else:
                return xa_xao_collect_checked_caps_map(tail(ks), globs, mp)
        elif ((al_len(k) >= 8) and al_equal(al_sub(k, 0, 7), " ?xcok ")):
            vhit = xa_sb_get(k, globs)
            cmask = (0 if (vhit is None) else tail(vhit))
            if (numberp(cmask) and (cmask > 0)):
                nm = al_sub(k, 7, al_len(k))
                prev = mp.get(nm)
                nv = (65536 | (cmask if (prev is None) else (prev | cmask)))
                return xa_xao_collect_checked_caps_map(tail(ks), globs, map_put(mp, nm, nv))
            else:
                return xa_xao_collect_checked_caps_map(tail(ks), globs, mp)
        else:
            return xa_xao_collect_checked_caps_map(tail(ks), globs, mp)

# Convert a checked-cap map back into `(name . mask)` pairs for `XAO1` serialization.
def xa_xao_map_to_pairs(ks, mp, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        return xa_xao_map_to_pairs(tail(ks), mp, cons(cons(k, mp.get(k)), acc))

# Collect `?xc <name>` and `?xcok <name>` cross-module capability masks into `(name . mask)` pairs.
def xa_xao_collect_checked_caps(ks, globs, acc):
    mp = xa_xao_collect_checked_caps_map(ks, globs, {})
    return xa_xao_map_to_pairs(map_keys(mp), mp, acc)

# Format sorted `(name . cmask)` entries as `CAP_CHECKED` XAO1 lines.
def xa_xao_emit_cap_checked(pairs, acc):
    if (pairs is None):
        return acc
    else:
        p = head(pairs)
        ln = xa_cat5("CAP_CHECKED ", xa_xao_esc(head(p)), " ", str(tail(p)), "\n")
        return xa_xao_emit_cap_checked(tail(pairs), cons(ln, acc))

# Emit all `CAP_CHECKED` XAO1 lines recording capability requirements assumed for external callees.
def xa_xao_fmt_cap_checked(mod, acc):
    globs = xa_cmod_xcmglobs(mod)
    if (globs is None):
        return acc
    else:
        pairs = xa_xao_collect_checked_caps(map_keys(globs), globs, None)
        if (pairs is None):
            return acc
        else:
            return xa_xao_emit_cap_checked(xa_xao_sort_pairs(pairs, None), acc)

# Conditionally emit a boolean XAO1 header flag line (`EFF_ESCAPE` / `PURE_IND_CALL`) when marked in globals.
def xa_xao_fmt_glob_flag(mod, key, line, acc):
    globs = xa_cmod_xcmglobs(mod)
    hit = (None if (globs is None) else xa_sb_get(key, globs))
    if ((not (hit is None)) and al_equal(tail(hit), 1)):
        return cons(line, acc)
    else:
        return acc

# Serialize x86-64 compiled text, data, relocations, exports, backtrace table, uniqueness, and capability metadata into `XAO1`.
def xa_xao_format(objid, initsym, tres, gres, mres, cres, expnames, mod, user_text_end):
    a0 = cons(xa_cat3("XAO1 ", objid, "\n"), None)
    a1 = cons(xa_cat3("INIT ", initsym, "\n"), a0)
    a2 = cons(xa_cat3("TEXT_LEN ", str(head(tres)), "\n"), a1)
    a3 = cons(xa_cat3("TEXT_HEX ", nth(1, tres), "\n"), a2)
    a4 = xa_xao_fmt_defs("TEXT_DEF", nth(2, tres), a3)
    a5 = xa_xao_fmt_rels("TEXT_REL32", nth(3, tres), a4)
    a6 = cons(xa_cat3("GDATA_LEN ", str(head(gres)), "\n"), a5)
    a7 = cons(xa_cat3("GDATA_HEX ", nth(1, gres), "\n"), a6)
    a8 = xa_xao_fmt_defs("GDATA_DEF", nth(2, gres), a7)
    a8b = cons(xa_cat3("MDATA_LEN ", str(head(mres)), "\n"), a8)
    a8c = cons(xa_cat3("MDATA_HEX ", nth(1, mres), "\n"), a8b)
    a8d = xa_xao_fmt_defs("MDATA_DEF", nth(2, mres), a8c)
    a9 = cons(xa_cat3("CDATA_LEN ", str(head(cres)), "\n"), a8d)
    a10 = cons(xa_cat3("CDATA_HEX ", nth(1, cres), "\n"), a9)
    a11 = xa_xao_fmt_defs("CDATA_DEF", nth(2, cres), a10)
    a12 = xa_xao_fmt_rels("CDATA_REL64", nth(3, cres), a11)
    a13 = xa_xao_fmt_exports(expnames, mod, a12)
    a13b = xa_xao_fmt_btbl_funs(xa_cmod_xcmfunord(mod), mod, a13)
    a13c = xa_xao_fmt_btbl_lams(xa_cmod_xcmdata(mod), mod, a13b)
    a13d = xa_xao_fmt_user_text_end(user_text_end, a13c)
    pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(mod), xa_cmod_xcmlocals(mod), None)
    __th_1 = a13d
    __th_2 = xa_xao_fmt_uniq_exports(pubs, xa_cmod_utbl(mod), __th_1)
    __th_3 = xa_xao_fmt_uniq_checked(mod, __th_2)
    __th_4 = xa_xao_fmt_cap_exports(pubs, mod, __th_3)
    __th_5 = xa_xao_fmt_cap_checked(mod, __th_4)
    __th_6 = xa_xao_fmt_glob_flag(mod, " ?xe ", "EFF_ESCAPE 1\n", __th_5)
    __th_7 = xa_xao_fmt_glob_flag(mod, " ?xi ", "PURE_IND_CALL 1\n", __th_6)
    __th_8 = cons("END\n", __th_7)
    return xa_join_rev(__th_8)

# Pre-populate the module's function and metadata tables with external sibling-module symbols, arities, uniqueness, and cap masks.
def xa_xao_seed_externs(extlist, mod):
    if (extlist is None):
        return mod
    else:
        ent = head(extlist)
        sym_2 = head(ent)
        raw = tail(ent)
        ar = (head(raw) if pairp(raw) else raw)
        rest = (tail(raw) if pairp(raw) else 0)
        umask = (head(rest) if pairp(rest) else rest)
        cmask0 = (tail(rest) if pairp(rest) else 0)
        cmask = (cmask0 if numberp(cmask0) else 0)
        nm = xa_xao_ext_name(sym_2)
        if al_equal(ar, -2):
            raise RuntimeError(("Pure error: extern mutable globals are not supported: " + nm))
        else:
            rec = [0, ar, None, None]
            nfuns = xa_sb_put(nm, rec, xa_cmod_xcmfuns(mod))
            nglobs0 = (
                xa_sb_put((" ?xu " + nm), umask, xa_cmod_xcmglobs(mod))
                if ((ar > 0) and numberp(umask) and (umask > 0))
                else xa_cmod_xcmglobs(mod)
            )
            nglobs = xa_sb_put((" ?xc " + nm), cmask, nglobs0)
            mod2 = xa_cmod_upd(mod, _funs, nfuns, _globs, nglobs)
            return xa_xao_seed_externs(tail(extlist), mod2)

# Normalize an external symbol or string name to lowercase for XAO extern table lookup.
def xa_xao_ext_name(sym_2):
    if symbolp(sym_2):
        return string_downcase(str(sym_2))
    else:
        return string_downcase(sym_2)

# Emit `n` zero bytes using 8-byte, 4-byte, and 1-byte chunks for binary `XAO7` payloads.
def xa_zero_bytes_loop(n, acc):
    if (n <= 0):
        return acc
    elif (n >= 8):
        return xa_zero_bytes_loop(al_wrap((n - 8)), cons(bytes_u64(0), acc))
    elif (n >= 4):
        return xa_zero_bytes_loop(al_wrap((n - 4)), cons(bytes_u32(0), acc))
    else:
        return xa_zero_bytes_loop(al_wrap((n - 1)), cons(bytes_byte(0), acc))

# Unpack a little-endian packed machine-code integer word (`cnt` bytes) into raw byte chunks.
def xa_pk_bytes_loop(val, cnt, acc):
    if (cnt <= 0):
        return acc
    elif (cnt >= 4):
        return xa_pk_bytes_loop((val >> 32), al_wrap((cnt - 4)), cons(bytes_u32((val & 4294967295)), acc))
    else:
        return xa_pk_bytes_loop((val >> 8), al_wrap((cnt - 1)), cons(bytes_byte((val & 255)), acc))

# Convert mixed string, negative zero-run, and packed-word assembler chunks into a flat raw byte string.
def xa_chunks_to_bytes_loop(xs, acc):
    if (xs is None):
        if (acc is None):
            return ""
        else:
            return bytes_concat(reverse(acc))
    else:
        ch = head(xs)
        if stringp(ch):
            return xa_chunks_to_bytes_loop(tail(xs), cons(ch, acc))
        elif (ch < 0):
            return xa_chunks_to_bytes_loop(tail(xs), xa_zero_bytes_loop((0 - ch), acc))
        else:
            cnt = (ch >> 56)
            if al_num_eq(cnt, 4):
                return xa_chunks_to_bytes_loop(tail(xs), cons(bytes_u32((ch & 4294967295)), acc))
            else:
                return xa_chunks_to_bytes_loop(tail(xs), xa_pk_bytes_loop(ch, cnt, acc))

# Entry point materializing an assembler chunk list into a contiguous raw binary string.
def xa_chunks_to_bytes(xs):
    return xa_chunks_to_bytes_loop(xs, None)

# Lexicographically compare two strings byte-by-byte up to `lim`.
def xa_xao6_str_cmp_loop(a, b, i, lim):
    if (i >= lim):
        return 0
    else:
        ca = al_at(a, i)
        cb = al_at(b, i)
        if al_num_eq(ca, cb):
            return xa_xao6_str_cmp_loop(a, b, al_wrap((i + 1)), lim)
        elif (ca < cb):
            return -1
        else:
            return 1

# Strict lexicographical `<` predicate on strings for deterministic `XAO7` table sorting.
def xa_xao6_str_lt_(a, b):
    la = al_len(a)
    lb = al_len(b)
    lim = (la if (la < lb) else lb)
    c = xa_xao6_str_cmp_loop(a, b, 0, lim)
    if al_num_eq(c, 0):
        return al_bool((la < lb))
    else:
        return al_bool((c < 0))

# Merge two sorted lists of strings in ascending lexicographical order.
def xa_xao6_merge_str(a: XaCompStrList, b: XaCompStrList, acc: XaCompStrList) -> XaCompStrList:
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    elif al_truthy(xa_xao6_str_lt_(head(b), head(a))):
        return xa_xao6_merge_str(a, tail(b), cons(head(b), acc))
    else:
        return xa_xao6_merge_str(tail(a), b, cons(head(a), acc))

# Perform one bottom-up natural merge-sort pass over sorted string runs.
def xa_xao6_merge_str_pass(runs: list[XaCompStrList], acc: list[XaCompStrList]) -> list[XaCompStrList]:
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xa_xao6_merge_str_pass(tail(tail(runs)), cons(xa_xao6_merge_str(head(runs), head(tail(runs)), None), acc))

# Partition a string list into ascending runs for bottom-up natural merge sort.
def xa_xao6_runs_str(xs: XaCompStrList, cur_rev: XaCompStrList, runs: list[XaCompStrList]) -> list[XaCompStrList]:
    if (xs is None):
        return reverse((runs if (cur_rev is None) else cons(reverse(cur_rev), runs)))
    else:
        x = head(xs)
        if ((cur_rev is None) or (not al_truthy(xa_xao6_str_lt_(x, head(cur_rev))))):
            return xa_xao6_runs_str(tail(xs), cons(x, cur_rev), runs)
        else:
            return xa_xao6_runs_str(tail(xs), [x], cons(reverse(cur_rev), runs))

# Repeatedly merge string runs until a single sorted list remains.
def xa_xao6_msort_str_runs(runs: list[XaCompStrList]) -> XaCompStrList:
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xa_xao6_msort_str_runs(xa_xao6_merge_str_pass(runs, None))

# Deterministically sort a list of strings via natural merge sort for `XAO7` binary maps.
def xa_xao6_sort_str_list(xs: XaCompStrList) -> XaCompStrList:
    if ((xs is None) or (tail(xs) is None)):
        return xs
    else:
        return xa_xao6_msort_str_runs(xa_xao6_runs_str(xs, None, None))

# Merge two lists of `(fixnum-key . val)` pairs sorted ascending by `car`.
def xa_xao6_merge_fx[V](a: XaCompFxAlist[V], b: XaCompFxAlist[V], acc: XaCompFxAlist[V]) -> XaCompFxAlist[V]:
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    elif (head(head(b)) < head(head(a))):
        return xa_xao6_merge_fx(a, tail(b), cons(head(b), acc))
    else:
        return xa_xao6_merge_fx(tail(a), b, cons(head(a), acc))

# Perform one pairwise merge pass over sorted fixnum-keyed runs.
def xa_xao6_merge_fx_pass[V](runs: list[XaCompFxAlist[V]], acc: list[XaCompFxAlist[V]]) -> list[XaCompFxAlist[V]]:
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xa_xao6_merge_fx_pass(tail(tail(runs)), cons(xa_xao6_merge_fx(head(runs), head(tail(runs)), None), acc))

# Split a fixnum-keyed pair list into ascending runs for natural merge sort.
def xa_xao6_runs_fx[V](xs: XaCompFxAlist[V], cur_rev: XaCompFxAlist[V], runs: list[XaCompFxAlist[V]]) -> list[XaCompFxAlist[V]]:
    if (xs is None):
        return reverse((runs if (cur_rev is None) else cons(reverse(cur_rev), runs)))
    else:
        x = head(xs)
        if ((cur_rev is None) or (head(x) >= head(head(cur_rev)))):
            return xa_xao6_runs_fx(tail(xs), cons(x, cur_rev), runs)
        else:
            return xa_xao6_runs_fx(tail(xs), [x], cons(reverse(cur_rev), runs))

# Iteratively merge fixnum-keyed runs until one sorted list remains.
def xa_xao6_msort_fx_runs[V](runs: list[XaCompFxAlist[V]]) -> XaCompFxAlist[V]:
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xa_xao6_msort_fx_runs(xa_xao6_merge_fx_pass(runs, None))

# Sort relocation pairs ascending by byte offset via natural merge sort.
def xa_xao6_sort_by_car_fx[V](xs: XaCompFxAlist[V]) -> XaCompFxAlist[V]:
    if ((xs is None) or (tail(xs) is None)):
        return xs
    else:
        return xa_xao6_msort_fx_runs(xa_xao6_runs_fx(xs, None, None))

# Detect whether a `.text` symbol table defines `_start` (identifying the runtime object).
def xa_xao6_has_start_def(defs):
    if (defs is None):
        return None
    elif al_equal(head(head(defs)), "_start"):
        return True
    else:
        return xa_xao6_has_start_def(tail(defs))

# Check whether an object ID has the `o*_` prefix used to distinguish module-private symbols in `XAO7`.
def xa_xao6_obj_has_local_pfx(obj_id):
    n = al_len(obj_id)
    return (
        al_bool((n >= 3)) and
        (
            al_bool((not al_equal(obj_id, "_runtime"))) and
            (
                al_bool(al_num_eq(al_at(obj_id, 0), 111)) and
                al_bool(al_num_eq(al_at(obj_id, al_wrap((n - 1))), 95))
            )
        )
    )

# Check whether a symbol is internal to the current object (prefixed by `obj-id` or a text `xbody:` label).
def xa_xao6_is_private_sym(sym_2, obj_id, has_pfx, is_text):
    return al_or(
        (string_eq_at(sym_2, 0, obj_id) if al_truthy(has_pfx) else None),
        lambda: (string_eq_at(sym_2, 0, "xbody:") if al_truthy(is_text) else None)
    )

# Split section definitions into binary public entries and an internal local-offset map (`bit31 | sec<<29 | off`) for `XAO7`.
def xa_xao6_split_defs_loop(defs, obj_id, has_pfx, sec, sec_len, loc_map, gacc):
    if (defs is None):
        return cons(("" if (gacc is None) else bytes_concat(reverse(gacc))), loc_map)
    else:
        d = head(defs)
        sym_2 = head(d)
        off = tail(d)
        if ((off < 0) or
            (off > sec_len) or
            (off >= 536870912) or
            ((al_num_eq(sec, 1) or al_num_eq(sec, 2)) and al_num_eq(sec_len, 0))):
            raise RuntimeError(("Object " + (obj_id + (": def " + (sym_2 + (" offset " + (str(off) + " out of range")))))))
        elif al_truthy(xa_xao6_is_private_sym(sym_2, obj_id, has_pfx, al_bool(al_num_eq(sec, 0)))):
            code = (2147483648 | (al_wrap((sec << 29)) | off))
            return xa_xao6_split_defs_loop(tail(defs), obj_id, has_pfx, sec, sec_len, map_put(loc_map, sym_2, code), gacc)
        else:
            return xa_xao6_split_defs_loop(tail(defs), obj_id, has_pfx, sec, sec_len, loc_map, cons(sym_2, cons(bytes_u32(al_len(sym_2)), cons(bytes_u32(off), gacc))))

# Split `.cdata` definitions into private locals, separate `xclo:` closure exports, and ordinary global data defs.
def xa_xao6_split_cdata_defs_loop(defs, obj_id, has_pfx, clen, loc_map, xclo_map, gacc, xacc):
    if (defs is None):
        return [
            ("" if (gacc is None) else bytes_concat(reverse(gacc))),
            ("" if (xacc is None) else bytes_concat(reverse(xacc))),
            loc_map,
            xclo_map
        ]
    else:
        d = head(defs)
        sym_2 = head(d)
        off = tail(d)
        if ((off < 0) or (off > clen) or (off >= 536870912) or al_num_eq(clen, 0)):
            raise RuntimeError(("Object " + (obj_id + (": CDATA_DEF " + (sym_2 + (" offset " + (str(off) + " out of range")))))))
        elif al_truthy(xa_xao6_is_private_sym(sym_2, obj_id, has_pfx, None)):
            code = (2147483648 | (1610612736 | off))
            return xa_xao6_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, map_put(loc_map, sym_2, code), xclo_map, gacc, xacc)
        elif ((al_len(sym_2) >= 5) and al_truthy(string_eq_at(sym_2, 0, "xclo:"))):
            return xa_xao6_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, loc_map, map_put(xclo_map, sym_2, off), gacc, cons(sym_2, cons(bytes_u32(al_len(sym_2)), cons(bytes_u32(off), xacc))))
        else:
            return xa_xao6_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, loc_map, xclo_map, cons(sym_2, cons(bytes_u32(al_len(sym_2)), cons(bytes_u32(off), gacc))), xacc)

# Map AArch64 relocation tag strings (`CALL26`/`JUMP26`/`ADR21`/`ABS64`) to their 2-bit `XAO7` kind codes (0..3).
def xa_xao6_a64_rel_kind(tag):
    if al_equal(tag, "TEXT_REL_A64_CALL26"):
        return 0
    elif al_equal(tag, "TEXT_REL_A64_JUMP26"):
        return 1
    elif al_equal(tag, "TEXT_REL_A64_ADR21"):
        return 2
    elif al_equal(tag, "TEXT_REL_A64_ABS64"):
        return 3
    else:
        raise RuntimeError(("Unknown AArch64 reloc tag: " + tag))

# Pack AArch64 relocation kind and 29-bit byte offset into a single 32-bit word `(kind<<29 | off)` for `XAO7`.
def xa_xao6_pack_a64_trels(rels, acc):
    if (rels is None):
        return reverse(acc)
    else:
        r = head(rels)
        kind = xa_xao6_a64_rel_kind(nth(0, r))
        off = nth(1, r)
        sym_2 = nth(2, r)
        if ((off >= 0) and (off < 536870912) and (al_num_eq(kind, 3) or al_num_eq((off & 3), 0))):
            return xa_xao6_pack_a64_trels(tail(rels), cons(cons((al_wrap((kind << 29)) | off), sym_2), acc))
        else:
            raise RuntimeError(("Malformed AArch64 XAO7 text reloc offset: " + str(off)))

# Resolve relocations against local definitions or intern external symbol names into a compact index table for `XAO7`.
def xa_xao6_intern_rels_loop(rels, loc_map, smap, srev, cnt, out):
    if (rels is None):
        return [reverse(out), smap, srev, cnt]
    else:
        r = head(rels)
        off = head(r)
        sym_2 = tail(r)
        lv = loc_map.get(sym_2)
        if al_truthy(lv):
            return xa_xao6_intern_rels_loop(tail(rels), loc_map, smap, srev, cnt, cons(cons(off, lv), out))
        else:
            sv = smap.get(sym_2)
            if al_truthy(sv):
                return xa_xao6_intern_rels_loop(tail(rels), loc_map, smap, srev, cnt, cons(cons(off, sv), out))
            else:
                return xa_xao6_intern_rels_loop(tail(rels), loc_map, map_put(smap, sym_2, cnt), cons(sym_2, srev), al_wrap((cnt + 1)), cons(cons(off, cnt), out))

# Serialize `(offset . sym-or-local-code)` relocation pairs as packed little-endian `(u32, u32)` records.
def xa_xao6_pack_rel_pairs_loop(rps, acc):
    if (rps is None):
        return bytes_concat(reverse(acc))
    else:
        p = head(rps)
        return xa_xao6_pack_rel_pairs_loop(tail(rps), cons(bytes_u32(tail(p)), cons(bytes_u32(head(p)), acc)))

# Sort x86-64 relocations by offset and serialize them into `XAO7` binary format.
def xa_xao6_pack_rel_pairs(rps):
    if (rps is None):
        return ""
    else:
        return xa_xao6_pack_rel_pairs_loop(xa_xao6_sort_by_car_fx(rps), None)

# Extract the 29-bit byte offset from packed AArch64 relocation words as a sort key.
def xa_xao6_tag_off29(rps, acc):
    if (rps is None):
        return reverse(acc)
    else:
        p = head(rps)
        return xa_xao6_tag_off29(tail(rps), cons(cons((head(p) & 536870911), p), acc))

# Strip the temporary 29-bit sort-key wrapper after sorting AArch64 relocations.
def xa_xao6_untag_rel_pairs(tagged, acc):
    if (tagged is None):
        return reverse(acc)
    else:
        return xa_xao6_untag_rel_pairs(tail(tagged), cons(tail(head(tagged)), acc))

# Sort AArch64 relocations by their 29-bit byte offset and pack them into `XAO7` binary format.
def xa_xao6_pack_rel_pairs_a64(rps):
    if (rps is None):
        return ""
    else:
        return xa_xao6_pack_rel_pairs_loop(xa_xao6_untag_rel_pairs(xa_xao6_sort_by_car_fx(xa_xao6_tag_off29(rps, None)), None), None)

# Serialize the deduplicated external relocation symbol table as length-prefixed binary strings.
def xa_xao6_pack_syms_loop(syms, acc):
    if (syms is None):
        return bytes_concat(reverse(acc))
    else:
        s = head(syms)
        return xa_xao6_pack_syms_loop(tail(syms), cons(s, cons(bytes_u32(al_len(s)), acc)))

# Serialize exported function records into `XAO7` binary format, replacing local closure/name refs with direct offsets when possible.
def xa_xao6_pack_exports_loop(names, mod, loc_map, xclo_map, acc):
    if (names is None):
        if (acc is None):
            return ""
        else:
            return bytes_concat(reverse(acc))
    else:
        fn = head(names)
        frec = tail(xa_sb_get(fn, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        ar = nth(1, frec)
        clo = xa_clo_lbl_of(fid, fn, mod)
        cstr = xa_obj_sym("xen_", fid, mod)
        a0 = cons(fn, cons(bytes_u32(al_len(fn)), acc))
        xoff = xclo_map.get(clo)
        a1 = (
            cons(bytes_u32(xoff), a0)
            if al_truthy(xoff)
            else cons(clo, cons(bytes_u32(al_len(clo)), cons(bytes_u32(4294967295), a0)))
        )
        lv = loc_map.get(cstr)
        if (al_truthy(lv) and al_num_eq(((lv >> 29) & 3), 3)):
            coff = (lv & 536870911)
            return xa_xao6_pack_exports_loop(tail(names), mod, loc_map, xclo_map, cons(bytes_u32(ar), cons(bytes_u32(coff), a1)))
        else:
            return xa_xao6_pack_exports_loop(tail(names), mod, loc_map, xclo_map, cons(bytes_u32(ar), cons(cstr, cons(bytes_u32(al_len(cstr)), cons(bytes_u32(4294967295), a1)))))

# Serialize sorted `(string-key -> u64-mask)` map entries into length-prefixed binary records.
def xa_xao6_pack_u64_map_loop(keys: XaCompStrList, mp: XaCompU64Map, acc: XaCompStrList) -> str:
    if (keys is None):
        if (acc is None):
            return ""
        else:
            return bytes_concat(reverse(acc))
    else:
        k = head(keys)
        return xa_xao6_pack_u64_map_loop(tail(keys), mp, cons(bytes_u64(mp.get(k)), cons(k, cons(bytes_u32(al_len(k)), acc))))

# Sort and serialize a string-to-u64 metadata map for `XAO7` uniqueness/capability sections.
def xa_xao6_pack_u64_map(mp: XaCompU64Map) -> str:
    keys = map_keys(mp)
    if (keys is None):
        return ""
    else:
        return xa_xao6_pack_u64_map_loop(xa_xao6_sort_str_list(keys), mp, None)

# Collect exported functions' unique-parameter bitmasks into a map for `XAO7`.
def xa_xao6_collect_uexp(names, utbl, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        uhit = (
            None
            if (utbl is None)
            else (
                lambda h1:
                    (xa_sb_get(string_downcase(fname), utbl) if (h1 is None) else h1)
            )(xa_sb_get(fname, utbl))
        )
        if ((uhit is None) or (tail(uhit) is None)):
            return xa_xao6_collect_uexp(tail(names), utbl, acc)
        else:
            umask = xa_xao_pu_mask(head(tail(uhit)), 0, 0)
            return xa_xao6_collect_uexp(tail(names), utbl, (map_put(acc, string_downcase(fname), umask) if (umask > 0) else acc))

# Convert `(name . mask)` pairs into a lowercased map for `XAO7` serialization.
def xa_xao6_pairs_to_map[V](pairs: XaCompStrAlist[V], mp: dict[str, V]) -> dict[str, V]:
    if (pairs is None):
        return mp
    else:
        p = head(pairs)
        return xa_xao6_pairs_to_map(tail(pairs), map_put(mp, string_downcase(head(p)), tail(p)))

# Collect caller-checked extern uniqueness bitmasks into a map for `XAO7`.
def xa_xao6_collect_uchk(mod):
    globs = xa_cmod_xcmglobs(mod)
    if (globs is None):
        return {}
    else:
        return xa_xao6_pairs_to_map(xa_xao_collect_checked_uniq(map_keys(globs), globs, None), {})

# Collect exported functions' required capability bitmasks into a map for `XAO7`.
def xa_xao6_collect_cexp(names, mod, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        low = string_downcase(fname)
        globs = xa_cmod_xcmglobs(mod)
        xhit = (None if (globs is None) else xa_sb_get((" ?xf " + low), globs))
        xmask = (0 if (xhit is None) else tail(xhit))
        fchit = xa_sb_get(fname, xa_cmod_fncaps(mod))
        dcaps = (None if ((fchit is None) or (tail(fchit) is None)) else head(tail(fchit)))
        cmask = (xmask | xa_caps_to_mask(dcaps))
        return xa_xao6_collect_cexp(tail(names), mod, (map_put(acc, low, cmask) if (cmask > 0) else acc))

# Collect caller-checked extern capability bitmasks into a map for `XAO7`.
def xa_xao6_collect_cchk(mod):
    globs = xa_cmod_xcmglobs(mod)
    if (globs is None):
        return {}
    else:
        return xa_xao6_pairs_to_map(xa_xao_collect_checked_caps(map_keys(globs), globs, None), {})

# Query whether an integer flag key (`?xe` or `?xi`) is set to 1 in the module's globals map.
def xa_xao6_glob_flag_p(mod, key):
    globs = xa_cmod_xcmglobs(mod)
    hit = (None if (globs is None) else xa_sb_get(key, globs))
    return (al_bool((not (hit is None))) and al_equal(tail(hit), 1))

# Build a lookup map from every `.cdata` label to its local byte offset for compact `XAO7` `btbl` packing.
def xa_xao7_build_cdata_map(defs, mp):
    if (defs is None):
        return mp
    else:
        d = head(defs)
        return xa_xao7_build_cdata_map(tail(defs), map_put(mp, head(d), tail(d)))

# Pack one `BTBL` symbol field as a direct `.cdata` offset when local (rejecting out-of-bounds local defs), else as an external symbol name.
def xa_xao7_pack_btbl_field(sym_2, cmap, clen, need, acc):
    off = cmap.get(sym_2)
    if (not (off is None)):
        if ((off >= 0) and (al_wrap((off + need)) <= clen)):
            return cons(bytes_u32(off), acc)
        else:
            raise RuntimeError(("Malformed XAO7 BTBL local .cdata offset: " + sym_2))
    else:
        return cons(sym_2, cons(bytes_u32(al_len(sym_2)), cons(bytes_u32(4294967295), acc)))

# Pack `BTBL` `(clo, cstr)` records for all module functions (public and private `def-`) into `XAO7` binary chunks.
def xa_xao7_pack_btbl_funs(names, mod, cmap, clen, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        clbl = xa_clo_lbl_of(fid, fname, mod)
        elbl = xa_obj_sym("xen_", fid, mod)
        __th_1 = acc
        __th_2 = xa_xao7_pack_btbl_field(clbl, cmap, clen, 16, __th_1)
        __th_3 = xa_xao7_pack_btbl_field(elbl, cmap, clen, 1, __th_2)
        return xa_xao7_pack_btbl_funs(tail(names), mod, cmap, clen, __th_3)

# Pack `BTBL` `(clo, cstr)` records for lifted-lambda closure labels owned by module functions into `XAO7` binary chunks.
def xa_xao7_pack_btbl_lams(items, mod, cmap, clen, acc):
    if (items is None):
        return acc
    else:
        it = head(items)
        if (pairp(it) and al_equal(head(it), 0) and pairp(tail(it)) and stringp(nth(1, it))):
            clbl = nth(1, it)
            fid = xa_parse_lam_btbl_fid(clbl, xa_cmod_xcmobjpfx(mod))
            if (fid is None):
                return xa_xao7_pack_btbl_lams(tail(items), mod, cmap, clen, acc)
            else:
                elbl = xa_obj_sym("xen_", fid, mod)
                __th_1 = acc
                __th_2 = xa_xao7_pack_btbl_field(clbl, cmap, clen, 16, __th_1)
                __th_3 = xa_xao7_pack_btbl_field(elbl, cmap, clen, 1, __th_2)
                return xa_xao7_pack_btbl_lams(tail(items), mod, cmap, clen, __th_3)
        else:
            return xa_xao7_pack_btbl_lams(tail(items), mod, cmap, clen, acc)

# Assemble the complete binary `XAO7` object container (header, flags, section bytes, defs, relocs, exports, btbl, and uniq/cap maps).
def xa_xao7_format(objid, initsym, is_rt, tres, gres, mres, cres, expnames, mod, is_a64, user_text_end):
    tb = nth(1, tres)
    tdefs = nth(2, tres)
    trels0 = nth(3, tres)
    gb = nth(1, gres)
    gdefs = nth(2, gres)
    mb = nth(1, mres)
    mdefs = nth(2, mres)
    cb = nth(1, cres)
    cdefs = nth(2, cres)
    crels = nth(3, cres)
    rt = (
        is_rt
        if al_truthy(is_rt)
        else (
            True
            if al_equal(objid, "_runtime")
            else (
                True
                if al_equal(objid, "rt")
                else (True if al_equal(objid, "runtime") else xa_xao6_has_start_def(tdefs))
            )
        )
    )
    has_pfx = (xa_xao6_obj_has_local_pfx(objid) if (not al_truthy(rt)) else None)
    td_pr = xa_xao6_split_defs_loop(tdefs, objid, has_pfx, 0, al_len(tb), {}, None)
    gd_pr = xa_xao6_split_defs_loop(gdefs, objid, has_pfx, 1, al_len(gb), tail(td_pr), None)
    md_pr = xa_xao6_split_defs_loop(mdefs, objid, has_pfx, 2, al_len(mb), tail(gd_pr), None)
    cd_res = xa_xao6_split_cdata_defs_loop(cdefs, objid, has_pfx, al_len(cb), tail(md_pr), {}, None, None)
    lm4 = nth(2, cd_res)
    xclo_map = nth(3, cd_res)
    trels = (xa_xao6_pack_a64_trels(trels0, None) if al_truthy(is_a64) else trels0)
    ir1 = xa_xao6_intern_rels_loop(trels, lm4, {}, None, 0, None)
    ir2 = xa_xao6_intern_rels_loop(crels, lm4, nth(1, ir1), nth(2, ir1), nth(3, ir1), None)
    tr_bin = (
        xa_xao6_pack_rel_pairs_a64(nth(0, ir1))
        if al_truthy(is_a64)
        else xa_xao6_pack_rel_pairs(nth(0, ir1))
    )
    cr_bin = xa_xao6_pack_rel_pairs(nth(0, ir2))
    srev2 = nth(2, ir2)
    rs_bin = ("" if (srev2 is None) else xa_xao6_pack_syms_loop(reverse(srev2), None))
    ex_bin = ("" if (expnames is None) else xa_xao6_pack_exports_loop(expnames, mod, lm4, xclo_map, None))
    cmap = xa_xao7_build_cdata_map(cdefs, {})
    bt_acc0 = xa_xao7_pack_btbl_funs(xa_cmod_xcmfunord(mod), mod, cmap, al_len(cb), None)
    bt_acc1 = xa_xao7_pack_btbl_lams(xa_cmod_xcmdata(mod), mod, cmap, al_len(cb), bt_acc0)
    bt_bin = ("" if (bt_acc1 is None) else bytes_concat(reverse(bt_acc1)))
    ute_u32 = (4294967295 if (user_text_end is None) else user_text_end)
    td_bin = head(td_pr)
    gd_bin = head(gd_pr)
    md_bin = head(md_pr)
    cd_bin = nth(0, cd_res)
    xc_bin = nth(1, cd_res)
    pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(mod), xa_cmod_xcmlocals(mod), None)
    ue_bin = xa_xao6_pack_u64_map(xa_xao6_collect_uexp(pubs, xa_cmod_utbl(mod), {}))
    uc_bin = xa_xao6_pack_u64_map(xa_xao6_collect_uchk(mod))
    ce_bin = xa_xao6_pack_u64_map(xa_xao6_collect_cexp(pubs, mod, {}))
    cc_bin = xa_xao6_pack_u64_map(xa_xao6_collect_cchk(mod))
    eff_esc = xa_xao6_glob_flag_p(mod, " ?xe ")
    pure_ind = xa_xao6_glob_flag_p(mod, " ?xi ")
    init_s = (initsym if al_truthy(initsym) else "")
    flags = ((1 if al_truthy(rt) else 0) | ((2 if al_truthy(initsym) else 0) | ((4 if al_truthy(eff_esc) else 0) | ((8 if al_truthy(pure_ind) else 0) | (16 if al_truthy(is_a64) else 0)))))
    return bytes_concat(
        [
            "XAO7",
            bytes_u32(flags),
            bytes_u32(al_len(objid)),
            bytes_u32(al_len(init_s)),
            bytes_u32(al_len(tb)),
            bytes_u32(al_len(gb)),
            bytes_u32(al_len(mb)),
            bytes_u32(al_len(cb)),
            bytes_u32(al_len(td_bin)),
            bytes_u32(al_len(gd_bin)),
            bytes_u32(al_len(md_bin)),
            bytes_u32(al_len(cd_bin)),
            bytes_u32(al_len(tr_bin)),
            bytes_u32(al_len(cr_bin)),
            bytes_u32(al_len(rs_bin)),
            bytes_u32(al_len(ex_bin)),
            bytes_u32(al_len(xc_bin)),
            bytes_u32(al_len(ue_bin)),
            bytes_u32(al_len(uc_bin)),
            bytes_u32(al_len(ce_bin)),
            bytes_u32(al_len(cc_bin)),
            bytes_u32(al_len(bt_bin)),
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

# Extracts variable symbols from a `mv-let`/`bind` binder list (supporting bare `x` and typed `(x T)` binders).
def xa_xao_mv_bnd_names(bnds, acc):
    if (bnds is None):
        return reverse(acc)
    else:
        b = head(bnds)
        if (symbolp(b) and (not (b is None))):
            return xa_xao_mv_bnd_names(tail(bnds), cons(b, acc))
        elif (pairp(b) and symbolp(head(b)) and (not (head(b) is None))):
            return xa_xao_mv_bnd_names(tail(bnds), cons(head(b), acc))
        else:
            return xa_xao_mv_bnd_names(tail(bnds), acc)

# Builds `(list __xa_ep0 ... __xa_ep{n-1})` parameter symbols for XAO effect-poly eta-wrapping.
def xa_xao_mk_eta_params(idx, n, acc):
    if (idx >= n):
        return reverse(acc)
    else:
        return xa_xao_mk_eta_params((idx + 1), n, cons(string_to_symbol(("__xa_ep" + str(idx))), acc))

# Returns a parallel boolean mask marking parameter slots typed as effectful or effect-polymorphic `(fn ... !cap/!e)`, or `nil` if none.
def xa_xao_effpoly_param_mask(rawps, anyp, acc):
    if (rawps is None):
        if al_truthy(anyp):
            return reverse(acc)
        else:
            return None
    else:
        ef = xa_fncap_rawt_fn_eff(head(rawps))
        isep = (
            al_bool((not (ef is None))) and
            (al_bool((nth(1, ef) > 0)) or al_bool((not (nth(2, ef) is None))))
        )
        return xa_xao_effpoly_param_mask(tail(rawps), (anyp if al_truthy(anyp) else isep), cons(isep, acc))

# Looks up a function's capability mask from XAO module `globs` (` ?xf ` local or ` ?xc ` extern).
def xa_xao_fn_cap_mask(nm, globs):
    low = string_downcase(nm)
    lh = xa_sb_get((" ?xf " + low), globs)
    if (not (lh is None)):
        return tail(lh)
    else:
        xh = xa_fncap_ext_lookup(nm, globs)
        if (xh is None):
            return 0
        else:
            return tail(xh)

# Returns the arity (`>= 0`) of an unshadowed effectful user/external function symbol, or `-1` if not eligible.
def xa_xao_eff_fn_arity(arg, shad, funs, globs):
    if ((symbolp(arg) is None) or (arg is None) or al_eq(arg, True)):
        return -1
    else:
        nm = str(arg)
        low = string_downcase(nm)
        if (al_truthy(xa_sb_has_p(nm, shad)) or al_truthy(xa_sb_has_p(low, shad))):
            return -1
        else:
            frec = (lambda h: (xa_sb_get_val(low, funs) if (h is None) else h))(xa_sb_get_val(nm, funs))
            if ((frec is None) or (numberp(nth(1, frec)) is None) or (nth(1, frec) < 0)):
                return -1
            elif (xa_xao_fn_cap_mask(nm, globs) > 0):
                return nth(1, frec)
            else:
                return -1

# Builds a local eta-lambda `(lambda (__xa_ep0 ...) (fn __xa_ep0 ...))` for an eligible effectful function symbol, else returns `arg`.
def xa_xao_eta_wrap_fn(arg, shad, funs, globs):
    ar = xa_xao_eff_fn_arity(arg, shad, funs, globs)
    if (ar >= 0):
        ps = xa_xao_mk_eta_params(0, ar, None)
        return [sym("lambda"), ps, cons(arg, ps)]
    else:
        return arg

# Wraps any direct effectful function symbol in an effect-typed or effect-polymorphic argument slot with a local eta-lambda so XAO emits `xfn:` instead of `xclo:`.
def xa_xao_eta_wrap_call_args(args, epmask, shad, funs, globs, acc):
    if (args is None):
        return reverse(acc)
    else:
        a = head(args)
        isep = (head(epmask) if pairp(epmask) else None)
        na = (xa_xao_eta_wrap_fn(a, shad, funs, globs) if al_truthy(isep) else a)
        return xa_xao_eta_wrap_call_args(tail(args), (tail(epmask) if pairp(epmask) else None), shad, funs, globs, cons(na, acc))

# Wraps only the leading `npos` positional arguments of an `apply` call (leaving the trailing list argument untouched).
def xa_xao_eta_wrap_apply_args(args, npos, epmask, shad, funs, globs, acc):
    if ((args is None) or (npos <= 0)):
        return xa_rev_prepend(acc, args)
    else:
        a = head(args)
        isep = (head(epmask) if pairp(epmask) else None)
        na = (xa_xao_eta_wrap_fn(a, shad, funs, globs) if al_truthy(isep) else a)
        return xa_xao_eta_wrap_apply_args(tail(args), (npos - 1), (tail(epmask) if pairp(epmask) else None), shad, funs, globs, cons(na, acc))

# Looks up the effect-parameter boolean mask for an unshadowed callee `cname` when `nargs` matches (or is <= arity for `apply`).
def xa_xao_callee_eff_mask(cname, nargs, is_apply, shad, stypes):
    low = string_downcase(cname)
    if (al_truthy(xa_sb_has_p(cname, shad)) or al_truthy(xa_sb_has_p(low, shad)) or (stypes is None)):
        return None
    else:
        gh = xa_sb_get_val((" ?gfn:" + low), stypes)
        if ((not (gh is None)) and
            al_truthy((
                al_bool((nargs <= xa_list_len(head(gh))))
                if al_truthy(is_apply)
                else al_equal(nargs, xa_list_len(head(gh)))
            ))):
            return xa_xao_effpoly_param_mask(head(gh), None, None)
        else:
            return None

# Explicit-stack AST rewriter eta-wrapping direct effectful function args passed to effect-polymorphic callees in XAO units.
def xa_xao_eta_eval(expr, shad, funs, globs, stypes, kstk):
    if (pairp(expr) is None):
        return xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
    else:
        hd = head(expr)
        args = tail(expr)
        if (symbolp(hd) is None):
            return xa_xao_eta_eval(hd, shad, funs, globs, stypes, cons([0, shad, None, args, None], kstk))
        else:
            hn = str(hd)
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
            elif (al_equal(hn, "let") or al_equal(hn, "par-let")):
                if ((pairp(args) is None) or (pairp(tail(args)) is None) or (xa_proper_list_p(head(args)) is None)):
                    return xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                else:
                    bnds = head(args)
                    bnames = xa_o2_let_bnd_names(bnds, None)
                    nshad = xa_sym_set_add_list(bnames, shad)
                    if (bnds is None):
                        return xa_xao_eta_eval(head(tail(args)), nshad, funs, globs, stypes, cons([2, hd, None, nshad, None, tail(tail(args))], kstk))
                    else:
                        b0 = head(bnds)
                        if (pairp(b0) and pairp(tail(b0))):
                            return xa_xao_eta_eval(nth(1, b0), shad, funs, globs, stypes, cons([1, hd, None, head(b0), tail(bnds), shad, nshad, tail(args), None], kstk))
                        else:
                            return xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
            elif al_equal(hn, "let*"):
                if ((pairp(args) is None) or (pairp(tail(args)) is None) or (xa_proper_list_p(head(args)) is None)):
                    return xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                else:
                    bnds = head(args)
                    if (bnds is None):
                        return xa_xao_eta_eval(head(tail(args)), shad, funs, globs, stypes, cons([2, hd, None, shad, None, tail(tail(args))], kstk))
                    else:
                        b0 = head(bnds)
                        if (pairp(b0) and pairp(tail(b0))):
                            return xa_xao_eta_eval(nth(1, b0), shad, funs, globs, stypes, cons([1, hd, None, head(b0), tail(bnds), shad, shad, tail(args), True], kstk))
                        else:
                            return xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
            elif (al_equal(hn, "mv-let") or al_equal(hn, "bind")):
                if ((pairp(args) is None) or (pairp(tail(args)) is None) or (pairp(tail(tail(args))) is None)):
                    return xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                else:
                    bvars = head(args)
                    bnames = (xa_xao_mv_bnd_names(bvars, None) if al_truthy(xa_proper_list_p(bvars)) else None)
                    nshad = xa_sym_set_add_list(bnames, shad)
                    return xa_xao_eta_eval(nth(1, args), shad, funs, globs, stypes, cons([3, hd, bvars, nshad, tail(tail(args))], kstk))
            elif al_equal(hn, "lambda"):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                else:
                    lh = xa_parse_lambda_hdr(args)
                    nshad = xa_sym_set_add_list(nth(1, lh), shad)
                    body = nth(4, lh)
                    pfx = ([hd, head(args), sym("->"), nth(3, lh)] if al_truthy(nth(2, lh)) else [hd, head(args)])
                    if (body is None):
                        return xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                    else:
                        return xa_xao_eta_eval(head(body), nshad, funs, globs, stypes, cons([4, pfx, nshad, None, tail(body)], kstk))
            elif al_equal(hn, "cond"):
                if (args is None):
                    return xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                else:
                    return xa_xao_eta_cond_start(args, shad, None, funs, globs, stypes, kstk)
            elif al_equal(hn, "case"):
                if ((pairp(args) is None) or (pairp(tail(args)) is None)):
                    return xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                else:
                    return xa_xao_eta_eval(head(args), shad, funs, globs, stypes, cons([6, hd, shad, tail(args)], kstk))
            else:
                lowhn = string_downcase(hn)
                args1 = ((
                    lambda callee:
                        (
                            lambda cargs:
                                (
                                    lambda epmask:
                                        (
                                            lambda wcallee:
                                                (
                                                    lambda wcargs:
                                                        cons(wcallee, wcargs)
                                                )((
                                                        cargs
                                                        if (epmask is None)
                                                        else xa_xao_eta_wrap_call_args(cargs, epmask, shad, funs, globs, None)
                                                    ))
                                        )(xa_xao_eta_wrap_fn(callee, shad, funs, globs))
                                )(xa_xao_callee_eff_mask(str(callee), xa_list_len(cargs), None, shad, stypes))
                        )(tail(args))
                )(head(args)) if ((al_equal(lowhn, "funcall") or al_equal(lowhn, "__xa_b_funcall")) and
                    (xa_sb_has_p(hn, shad) is None) and
                    (xa_sb_has_p(lowhn, shad) is None) and
                    pairp(args) and
                    symbolp(head(args)) and
                    (not (head(args) is None))) else ((
                    lambda callee:
                        (
                            lambda cargs:
                                (
                                    lambda npos:
                                        (
                                            lambda epmask:
                                                (
                                                    lambda wcallee:
                                                        (
                                                            lambda wcargs:
                                                                cons(wcallee, wcargs)
                                                        )((
                                                                cargs
                                                                if (epmask is None)
                                                                else xa_xao_eta_wrap_apply_args(cargs, npos, epmask, shad, funs, globs, None)
                                                            ))
                                                )(xa_xao_eta_wrap_fn(callee, shad, funs, globs))
                                        )((xa_xao_callee_eff_mask(str(callee), npos, True, shad, stypes) if (npos > 0) else None))
                                )((xa_list_len(cargs) - 1))
                        )(tail(args))
                )(head(args)) if ((al_equal(lowhn, "apply") or al_equal(lowhn, "__xa_b_apply")) and
                    (xa_sb_has_p(hn, shad) is None) and
                    (xa_sb_has_p(lowhn, shad) is None) and
                    pairp(args) and
                    pairp(tail(args)) and
                    symbolp(head(args)) and
                    (not (head(args) is None))) else (
                    lambda epmask:
                        (args if (epmask is None) else xa_xao_eta_wrap_call_args(args, epmask, shad, funs, globs, None))
                )(xa_xao_callee_eff_mask(hn, xa_list_len(args), None, shad, stypes))))
                if (args1 is None):
                    return xa_xao_eta_cont(expr, funs, globs, stypes, kstk)
                else:
                    return xa_xao_eta_eval(head(args1), shad, funs, globs, stypes, cons([0, shad, [hd], tail(args1), True], kstk))

# Starts rewriting the next `cond` clause in `xa-xao-eta-eval`.
def xa_xao_eta_cond_start(cls, shad, done, funs, globs, stypes, kstk):
    if (cls is None):
        return xa_xao_eta_cont(cons(sym("cond"), reverse(done)), funs, globs, stypes, kstk)
    else:
        cl = head(cls)
        if (pairp(cl) and al_truthy(xa_proper_list_p(cl))):
            return xa_xao_eta_eval(head(cl), shad, funs, globs, stypes, cons([5, shad, done, tail(cls), None, tail(cl)], kstk))
        else:
            return xa_xao_eta_cond_start(tail(cls), shad, cons(cl, done), funs, globs, stypes, kstk)

# Starts rewriting the next `case` clause body while leaving its datum keys untouched.
def xa_xao_eta_case_start(hd, scrut, cls, shad, done, funs, globs, stypes, kstk):
    if (cls is None):
        return xa_xao_eta_cont(cons(hd, cons(scrut, reverse(done))), funs, globs, stypes, kstk)
    else:
        cl = head(cls)
        if (pairp(cl) and pairp(tail(cl))):
            return xa_xao_eta_eval(nth(1, cl), shad, funs, globs, stypes, cons([7, hd, scrut, shad, done, tail(cls), head(cl), None, tail(tail(cl))], kstk))
        else:
            return xa_xao_eta_case_start(hd, scrut, tail(cls), shad, cons(cl, done), funs, globs, stypes, kstk)

# Continuation step for `xa-xao-eta-eval` rebuilding transformed expressions bottom-up.
def xa_xao_eta_cont(val, funs, globs, stypes, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        k = head(fr)
        if al_equal(k, 0):
            shad = nth(1, fr)
            ndone = cons(val, nth(2, fr))
            todo = nth(3, fr)
            if (todo is None):
                return xa_xao_eta_cont(reverse(ndone), funs, globs, stypes, rem)
            else:
                return xa_xao_eta_eval(head(todo), shad, funs, globs, stypes, cons([0, shad, ndone, tail(todo), nth(4, fr)], rem))
        elif al_equal(k, 1):
            hd = nth(1, fr)
            bdone = cons([nth(3, fr), val], nth(2, fr))
            btodo = nth(4, fr)
            isstar = nth(8, fr)
            evalshad = (
                xa_sym_set_add_list(xa_o2_let_bnd_names([[nth(3, fr), None]], None), nth(5, fr))
                if al_truthy(isstar)
                else nth(5, fr)
            )
            nshad = (evalshad if al_truthy(isstar) else nth(6, fr))
            body = nth(7, fr)
            if (btodo is None):
                return xa_xao_eta_eval(head(body), nshad, funs, globs, stypes, cons([2, hd, reverse(bdone), nshad, None, tail(body)], rem))
            else:
                b0 = head(btodo)
                if (pairp(b0) and pairp(tail(b0))):
                    return xa_xao_eta_eval(nth(1, b0), evalshad, funs, globs, stypes, cons([1, hd, bdone, head(b0), tail(btodo), evalshad, nshad, body, isstar], rem))
                else:
                    return xa_xao_eta_cont(cons(hd, cons(reverse(bdone), body)), funs, globs, stypes, rem)
        elif al_equal(k, 2):
            ndone = cons(val, nth(4, fr))
            todo = nth(5, fr)
            if (todo is None):
                return xa_xao_eta_cont(cons(nth(1, fr), cons(nth(2, fr), reverse(ndone))), funs, globs, stypes, rem)
            else:
                return xa_xao_eta_eval(head(todo), nth(3, fr), funs, globs, stypes, cons([2, nth(1, fr), nth(2, fr), nth(3, fr), ndone, tail(todo)], rem))
        elif al_equal(k, 3):
            body = nth(4, fr)
            return xa_xao_eta_eval(head(body), nth(3, fr), funs, globs, stypes, cons([4, [nth(1, fr), nth(2, fr), val], nth(3, fr), None, tail(body)], rem))
        elif al_equal(k, 4):
            ndone = cons(val, nth(3, fr))
            todo = nth(4, fr)
            if (todo is None):
                return xa_xao_eta_cont(xa_append_fast(nth(1, fr), reverse(ndone)), funs, globs, stypes, rem)
            else:
                return xa_xao_eta_eval(head(todo), nth(2, fr), funs, globs, stypes, cons([4, nth(1, fr), nth(2, fr), ndone, tail(todo)], rem))
        elif al_equal(k, 5):
            ndone = cons(val, nth(4, fr))
            todo = nth(5, fr)
            if (todo is None):
                return xa_xao_eta_cond_start(nth(3, fr), nth(1, fr), cons(reverse(ndone), nth(2, fr)), funs, globs, stypes, rem)
            else:
                return xa_xao_eta_eval(head(todo), nth(1, fr), funs, globs, stypes, cons([5, nth(1, fr), nth(2, fr), nth(3, fr), ndone, tail(todo)], rem))
        elif al_equal(k, 6):
            return xa_xao_eta_case_start(nth(1, fr), val, nth(3, fr), nth(2, fr), None, funs, globs, stypes, rem)
        else:
            ndone = cons(val, nth(7, fr))
            todo = nth(8, fr)
            if (todo is None):
                return xa_xao_eta_case_start(nth(1, fr), nth(2, fr), nth(5, fr), nth(3, fr), cons(cons(nth(6, fr), reverse(ndone)), nth(4, fr)), funs, globs, stypes, rem)
            else:
                return xa_xao_eta_eval(head(todo), nth(3, fr), funs, globs, stypes, cons(
                    [7, nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), nth(5, fr), nth(6, fr), ndone, tail(todo)],
                    rem
                ))

# Rewrites a list of expressions under lexical shadow set `shad` via `xa-xao-eta-eval`.
def xa_xao_eta_expr_list(exprs, shad, funs, globs, stypes, acc):
    if (exprs is None):
        return reverse(acc)
    else:
        return xa_xao_eta_expr_list(tail(exprs), shad, funs, globs, stypes, cons(xa_xao_eta_eval(head(exprs), shad, funs, globs, stypes, None), acc))

# Applies `xa-xao-eta-expr-list` across every local function body in `names`.
def xa_xao_eta_funs_loop(names, funs, globs, stypes, nfuns):
    if (names is None):
        return nfuns
    else:
        fn = head(names)
        frec = xa_sb_get_val(fn, funs)
        if ((frec is None) or (nth(3, frec) is None)):
            return xa_xao_eta_funs_loop(tail(names), funs, globs, stypes, nfuns)
        else:
            shad = xa_sym_set_add_list(nth(2, frec), None)
            nbody = xa_xao_eta_expr_list(nth(3, frec), shad, funs, globs, stypes, None)
            nrec = [nth(0, frec), nth(1, frec), nth(2, frec), nbody]
            return xa_xao_eta_funs_loop(tail(names), funs, globs, stypes, xa_sb_put(fn, nrec, nfuns))

# Eta-wraps direct effectful function arguments passed to effect-polymorphic callees in an XAO module so cross-unit linking emits `xfn:` instead of `xclo:`.
def xa_xao_eta_wrap_effpoly_mod(mod):
    tt = xa_cmod_typtbl(mod)
    stypes = (None if (tt is None) else head(tail(tt)))
    if (stypes is None):
        return mod
    else:
        funs = xa_cmod_xcmfuns(mod)
        globs = xa_cmod_xcmglobs(mod)
        nfuns = xa_xao_eta_funs_loop(xa_cmod_xcmfunord(mod), funs, globs, stypes, funs)
        ntops = xa_xao_eta_expr_list(xa_cmod_xcmtops(mod), None, funs, globs, stypes, None)
        return xa_cmod_upd(mod, _funs, nfuns, _tops, ntops)

# Find a user definition owned by the embedded parser/stdlib, not merely a name sharing its prefix.
def xa_xao_std_conflict(std, defs):
    if (std is None):
        return None
    else:
        f = head(std)
        if (pairp(f) and pairp(tail(f)) and symbolp(nth(1, f))):
            nm = string_downcase(str(nth(1, f)))
            if (al_truthy(xa_prep_std_name_p(nm)) and al_truthy(xa_sb_has_p(nm, defs))):
                return nm
            else:
                return xa_xao_std_conflict(tail(std), defs)
        else:
            return xa_xao_std_conflict(tail(std), defs)

# Reject private embedded helpers in user units (after struct/data expansion). A unit that carries the complete
# self-hosted stdlib may supply its xa-std-* names; other compiler modules can still use unrelated xa-std-* names.
def xa_xao_chk_reserved_defs(forms):
    if (xa_xao_has_xa_def_p(forms) is None):
        return True
    else:
        defs = xa_prep_user_std_defs(forms, None)
        std = xa_std_embedded_forms()
        pdef = xa_prep_first_private_def(forms, xa_prep_std_private_names(std, None))
        conflict = (None if (defs is None) else xa_xao_std_conflict(std, defs))
        if al_truthy(pdef):
            raise RuntimeError(("Reserved internal name: " + pdef))
        elif (al_truthy(conflict) and al_truthy(xa_prep_std_missing(std, defs))):
            raise RuntimeError(("Reserved internal name: " + conflict))
        else:
            return True

# Cheap pre-filter for `xa-xao-chk-reserved-defs`: does any top-level definition name start with `xa-`?
def xa_xao_has_xa_def_p(forms):
    if (forms is None):
        return None
    else:
        f = head(forms)
        nm = (
            xa_def_hdr_name(nth(1, f))
            if (pairp(f) and
                symbolp(head(f)) and
                pairp(tail(f)) and
                al_truthy(xa_prep_def_head_p(string_downcase(str(head(f))))))
            else None
        )
        ns = ("" if (nm is None) else string_downcase(str(nm)))
        if ((al_len(ns) >= 3) and al_equal(al_sub(ns, 0, 3), "xa-")):
            return True
        else:
            return xa_xao_has_xa_def_p(tail(forms))

# Validate that every entry of an XAO externs alist is a well-formed `(name . arity|mask-spec)` pair.
def xa_xao_chk_extalist(xs):
    if (xs is None):
        return True
    elif (not pairp(xs)):
        raise RuntimeError("Malformed XAO externs list")
    else:
        e = head(xs)
        if (not pairp(e)):
            raise RuntimeError("Malformed XAO externs entry")
        else:
            k = head(e)
            v = tail(e)
            kok = ((symbolp(k) and al_bool((not (k is None)))) or stringp(k))
            vok = (True if numberp(v) else ((lambda r: (numberp(r) or (pairp(r) and (numberp(head(r)) and numberp(tail(r))))))(tail(v)) if (pairp(v) and numberp(head(v))) else None))
            if (al_truthy(kok) and al_truthy(vok)):
                return xa_xao_chk_extalist(tail(xs))
            else:
                raise RuntimeError("Malformed XAO externs entry")

# Validate a linker `(__xa_data_base "name" base)` pin: a nonempty type name and a fixnum base on the ADT tag grid
# (1000 + 64 * h, 0 <= h < 100000) that `xa-data-alloc-base-loop` could have produced.
def xa_xao_dbase_pin_ok_p(m):
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    al_bool((nth(2, m) >= 1000)) and
                                    (al_bool((nth(2, m) < 6401000)) and al_equal(((nth(2, m) - 1000) % 64), 0))
                                )
                                if al_truthy(xa_fixnum_fits(nth(2, m)))
                                else None
                            )
                            if numberp(nth(2, m))
                            else None
                        )
                        if (al_len(nth(1, m)) > 0)
                        else None
                    )
                    if stringp(nth(1, m))
                    else None
                )
                if (tail(tail(tail(m))) is None)
                else None
            )
            if pairp(tail(tail(m)))
            else None
        )
        if pairp(tail(m))
        else None
    )

# Validate that every XAO interface item is a well-formed `(xif-meta ...)`, `(xif-sig ...)`, or `(xif-ustd "name")` tuple.
def xa_xao_chk_ifitems(xs):
    if (xs is None):
        return True
    elif (not pairp(xs)):
        raise RuntimeError("Malformed XAO interface items")
    else:
        it = head(xs)
        if al_truthy(xa_xif_item_kind_p(it, "xif-meta")):
            if (pairp(tail(it)) and
                (tail(tail(it)) is None) and
                al_truthy((
                    lambda m:
                        (
                            (
                                (
                                    lambda mh:
                                        (
                                            True
                                            if al_equal(mh, "__xa_struct_meta")
                                            else (
                                                True
                                                if al_equal(mh, "__xa_data_meta")
                                                else al_or(
                                                    (xa_xao_dbase_pin_ok_p(m) if al_equal(mh, "__xa_data_base") else None),
                                                    lambda: al_or(
                                                        (xa_ta_valid_meta_p(m) if al_equal(mh, "__xa_type_meta") else None),
                                                        lambda: al_or(
                                                            (xa_mod_valid_meta_p(m) if al_equal(mh, "__xa_mod_meta") else None),
                                                            lambda: (
                                                                xa_tr_valid_meta_p(m)
                                                                if al_truthy(xa_str_in(mh, "__xa_trait_meta", "__xa_impl_meta"))
                                                                else None
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                )(string_downcase(str(head(m))))
                                if symbolp(head(m))
                                else None
                            )
                            if pairp(m)
                            else None
                        )
                )(nth(1, it)))):
                return xa_xao_chk_ifitems(tail(xs))
            else:
                raise RuntimeError("Malformed XAO interface meta item")
        elif al_truthy(xa_xif_item_kind_p(it, "xif-sig")):
            if (pairp(tail(it)) and
                pairp(tail(tail(it))) and
                pairp(tail(tail(tail(it)))) and
                (tail(tail(tail(tail(it)))) is None) and
                stringp(nth(1, it)) and
                numberp(nth(2, it)) and
                al_truthy((
                    lambda st:
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                lambda hdn:
                                                    (symbolp(hdn) and al_equal(string_downcase(str(hdn)), string_downcase(nth(1, it))))
                                            )(xa_def_hdr_name(nth(1, st)))
                                            if pairp(tail(tail(st)))
                                            else None
                                        )
                                        if pairp(tail(st))
                                        else None
                                    )
                                    if al_truthy((lambda sh: (al_equal(sh, "def") or al_equal(sh, "defun")))(string_downcase(str(head(st)))))
                                    else None
                                )
                                if symbolp(head(st))
                                else None
                            )
                            if pairp(st)
                            else None
                        )
                )(nth(3, it)))):
                return xa_xao_chk_ifitems(tail(xs))
            else:
                raise RuntimeError("Malformed XAO interface sig item")
        elif al_truthy(xa_xif_item_kind_p(it, "xif-ustd")):
            if (pairp(tail(it)) and
                (tail(tail(it)) is None) and
                stringp(nth(1, it)) and
                (al_len(nth(1, it)) > 0)):
                return xa_xao_chk_ifitems(tail(xs))
            else:
                raise RuntimeError("Malformed XAO interface ustd item")
        else:
            raise RuntimeError("Unknown XAO interface item")

# Validate and unpack `(externs-alist [interface-items])`, failing closed on trailing forms or malformed items.
def xa_xao_unpack_extforms(extforms):
    if (extforms is None):
        return cons(None, None)
    elif (not pairp(extforms)):
        raise RuntimeError("Malformed XAO extforms")
    elif (tail(extforms) is None):
        _ok = xa_xao_chk_extalist(head(extforms))
        return cons(head(extforms), None)
    elif (pairp(tail(extforms)) and (tail(tail(extforms)) is None)):
        _ok1 = xa_xao_chk_extalist(head(extforms))
        _ok2 = xa_xao_chk_ifitems(head(tail(extforms)))
        return cons(head(extforms), head(tail(extforms)))
    else:
        raise RuntimeError("Malformed XAO extforms: unexpected trailing forms")

# Format AArch64 `(tag offset sym)` relocations as `XAO1` text lines.
def xa_xao_fmt_rels_a64(rels, acc):
    if (rels is None):
        return acc
    else:
        r = head(rels)
        ln = xa_cat5(nth(0, r), " ", str(nth(1, r)), " ", (xa_xao_esc(nth(2, r)) + "\n"))
        return xa_xao_fmt_rels_a64(tail(rels), cons(ln, acc))

# Serialize an AArch64 compiled object (with `ARCH aarch64` header) into `XAO1` text format.
def xa_xao_format_a64(objid, initsym, tres, gres, mres, cres, expnames, mod, user_text_end):
    a0 = cons(xa_cat3("XAO1 ", objid, "\n"), None)
    a0a = cons("ARCH aarch64\n", a0)
    a1 = cons(xa_cat3("INIT ", initsym, "\n"), a0a)
    a2 = cons(xa_cat3("TEXT_LEN ", str(head(tres)), "\n"), a1)
    a3 = cons(xa_cat3("TEXT_HEX ", nth(1, tres), "\n"), a2)
    a4 = xa_xao_fmt_defs("TEXT_DEF", nth(2, tres), a3)
    a5 = xa_xao_fmt_rels_a64(nth(3, tres), a4)
    a6 = cons(xa_cat3("GDATA_LEN ", str(head(gres)), "\n"), a5)
    a7 = cons(xa_cat3("GDATA_HEX ", nth(1, gres), "\n"), a6)
    a8 = xa_xao_fmt_defs("GDATA_DEF", nth(2, gres), a7)
    a8b = cons(xa_cat3("MDATA_LEN ", str(head(mres)), "\n"), a8)
    a8c = cons(xa_cat3("MDATA_HEX ", nth(1, mres), "\n"), a8b)
    a8d = xa_xao_fmt_defs("MDATA_DEF", nth(2, mres), a8c)
    a9 = cons(xa_cat3("CDATA_LEN ", str(head(cres)), "\n"), a8d)
    a10 = cons(xa_cat3("CDATA_HEX ", nth(1, cres), "\n"), a9)
    a11 = xa_xao_fmt_defs("CDATA_DEF", nth(2, cres), a10)
    a12 = xa_xao_fmt_rels("CDATA_REL64", nth(3, cres), a11)
    a13 = xa_xao_fmt_exports(expnames, mod, a12)
    a13b = xa_xao_fmt_btbl_funs(xa_cmod_xcmfunord(mod), mod, a13)
    a13c = xa_xao_fmt_btbl_lams(xa_cmod_xcmdata(mod), mod, a13b)
    a13d = xa_xao_fmt_user_text_end(user_text_end, a13c)
    pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(mod), xa_cmod_xcmlocals(mod), None)
    __th_1 = a13d
    __th_2 = xa_xao_fmt_uniq_exports(pubs, xa_cmod_utbl(mod), __th_1)
    __th_3 = xa_xao_fmt_uniq_checked(mod, __th_2)
    __th_4 = xa_xao_fmt_cap_exports(pubs, mod, __th_3)
    __th_5 = xa_xao_fmt_cap_checked(mod, __th_4)
    __th_6 = xa_xao_fmt_glob_flag(mod, " ?xe ", "EFF_ESCAPE 1\n", __th_5)
    __th_7 = xa_xao_fmt_glob_flag(mod, " ?xi ", "PURE_IND_CALL 1\n", __th_6)
    __th_8 = cons("END\n", __th_7)
    return xa_join_rev(__th_8)

# Extract the declared return counts (including single-value `-> T`) from sibling `xif-sig` interface stubs (expanding
# `alias-metas` first) so AIR lowering knows extern arities; a stub without `->` records nothing (its count stays unknown).
def xa_xao_a64_mv_ret_map(items, alias_metas, acc):
    if (items is None):
        return acc
    else:
        it = head(items)
        if al_truthy(xa_xif_item_kind_p(it, "xif-sig")):
            nm = string_downcase(nth(1, it))
            stub0 = nth(3, it)
            stub = (
                stub0
                if (alias_metas is None)
                else (lambda ex: (head(ex) if pairp(ex) else stub0))(xa_expand_type_aliases_if([stub0], alias_metas))
            )
            sig = xa_split_defun_sig(tail(tail(tail(stub))))
            rawret = (nth(1, sig) if al_truthy(head(sig)) else None)
            rc = (xa_air_l_ret_count_from_type(rawret) if al_truthy(head(sig)) else 1)
            sname = (string_downcase(str(nth(1, stub))) if (pairp(tail(stub)) and symbolp(nth(1, stub))) else nm)
            acc1 = (xa_sb_put(nm, rc, acc) if al_truthy(head(sig)) else acc)
            acc2 = (xa_sb_put(sname, rc, acc1) if (al_truthy(head(sig)) and (not al_equal(sname, nm))) else acc1)
            return xa_xao_a64_mv_ret_map(tail(items), alias_metas, acc2)
        else:
            return xa_xao_a64_mv_ret_map(tail(items), alias_metas, acc)

# Build the extern `(arity retcnt capmask)` signature table consumed by AIR lowering. An extern without a declared
# return count (an untyped sibling whose inferred `values` arity is not exported) is dynamic (-1): its callers receive
# through the MV marker exactly as for `funcall`, so a cross-unit `bind` sees every value a whole-program build does.
def xa_xao_a64_ext_sigs_loop(extlist, local_set, mv_ret_map, acc):
    if (extlist is None):
        return acc
    else:
        ent = head(extlist)
        sym_2 = head(ent)
        raw = tail(ent)
        ar = (head(raw) if pairp(raw) else raw)
        rest = (tail(raw) if pairp(raw) else 0)
        cmask0 = (tail(rest) if pairp(rest) else 0)
        cmask = (cmask0 if numberp(cmask0) else 0)
        nm = xa_xao_ext_name(sym_2)
        if (not (xa_sb_get(nm, local_set) is None)):
            return xa_xao_a64_ext_sigs_loop(tail(extlist), local_set, mv_ret_map, acc)
        else:
            mvh = xa_sb_get(nm, mv_ret_map)
            rc = (-1 if (mvh is None) else tail(mvh))
            return xa_xao_a64_ext_sigs_loop(tail(extlist), local_set, mv_ret_map, xa_sb_put(nm, [ar, rc, cmask], acc))

# Map external sibling function names to their cross-object `xfn:<name>` and `xclo:<name>` labels.
def xa_xao_a64_ext_lbls_loop(extlist, local_set, acc):
    if (extlist is None):
        return acc
    else:
        ent = head(extlist)
        sym_2 = head(ent)
        raw = tail(ent)
        ar = (head(raw) if pairp(raw) else raw)
        nm = xa_xao_ext_name(sym_2)
        if (not (xa_sb_get(nm, local_set) is None)):
            return xa_xao_a64_ext_lbls_loop(tail(extlist), local_set, acc)
        else:
            return xa_xao_a64_ext_lbls_loop(tail(extlist), local_set, xa_sb_put(nm, [("xfn:" + nm), ("xclo:" + nm), ar], acc))

# Overlay local module function labels on top of the extern label map so local definitions shadow externs.
def xa_xao_a64_overlay_map[Tk, Tv](keys: list[Tk], src: dict[Tk, Tv], dst: dict[Tk, Tv]) -> dict[Tk, Tv]:
    if (keys is None):
        return dst
    else:
        k = head(keys)
        h = xa_sb_get(k, src)
        return xa_xao_a64_overlay_map(tail(keys), src, (dst if (h is None) else xa_sb_put(k, tail(h), dst)))

# Emit AArch64 branch trampolines for the five runtime-to-stdlib hooks when building the stdlib object.
def xa_xao_opt_hooks_a64(local_set, force_2):
    if (not (al_truthy(force_2) or (not (xa_sb_get("xa-std-parse-lisp", local_set) is None)))):
        return None
    else:
        return [
            [sym("lbl"), "xfn___xa_parse_lisp"],
            [sym("b"), "xfn:xa-std-parse-lisp"],
            [sym("lbl"), "xfn___xa_format_sexp"],
            [sym("b"), "xfn:xa-std-format-sexp"],
            [sym("lbl"), "xfn___xa_format_program"],
            [sym("b"), "xfn:xa-std-format-program"],
            [sym("lbl"), "xfn___xa_sort_keys"],
            [sym("b"), "xfn:xa-std-sort-keys"],
            [sym("lbl"), "xfn___xa_f64_parse"],
            [sym("b"), "xfn:xa-std-f64-parse"]
        ]

# Compile one AArch64 incremental module through AIR lowering and AArch64 codegen into `XAO1` or `XAO7`.
# !caps: (!jit !io !try)
def xa_compile_xao_a64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, xao7_p, xme_p):
    ifm = xa_xif_pick_item_metas(ifitems, None)
    unit = (xa_mod_xao_privmeta(forms0) if al_truthy(xme_p) else cons(forms0, None))
    mforms = xa_expand_program_if(head(unit), ifm)
    privmap = xa_mod_unit_privmap(head(unit), ifm, tail(unit))
    _pchk = xa_check_pure_syntax(mforms)
    no_tc = xa_cli_no_typecheck_p()
    strict_tc = (None if al_equal(objid, "std_") else xa_cli_strict_types_p())
    mod0a = xa_cmod_new()
    mod0b = (
        xa_cmod_upd(mod0a, _o2, [None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
        if (al_truthy(no_tc) or al_truthy(strict_tc))
        else mod0a
    )
    mod0 = xa_cmod_upd(mod0b, _objpfx, objid)
    mod0e = xa_xao_seed_externs(extalist, mod0)
    mod1a = xa_xif_scan_unit(mforms, objid, ifitems, ifm, privmap, mod0e)
    mod1 = xa_rstl_lower_cmod(
        (
            mod1a
            if (not (xa_sb_get("xa-std-proper-list-p", xa_cmod_xcmfuns(mod1a)) is None))
            else xa_xao_seed_externs([cons("xa-std-proper-list-p", 1)], mod1a)
        )
    )
    mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, None))
    mod1s0 = xa_shake_mod(xa_trm_keep_impls(mod1u), None)
    mod1s = (
        mod1s0
        if al_eq(xa_cmod_xcmfunord(mod1s0), xa_cmod_xcmfunord(mod1u))
        else xa_check_fn_caps_mod(mod1s0, None)
    )
    mod1f = xa_infer_fixparams(mod1s)
    mod1ty = xa_xao_eta_wrap_effpoly_mod(xa_infer_types_mod(mod1f))
    local_set = xa_build_name_set(xa_cmod_xcmfunord(mod1ty), None)
    extalist1 = (
        extalist
        if (not (xa_sb_get("xa-std-proper-list-p", local_set) is None))
        else cons(cons("xa-std-proper-list-p", 1), extalist)
    )
    alias_metas = xa_append_fast(ifm, xa_ta_own_metas(mforms, ifm))
    mv_ret_map = xa_xao_a64_mv_ret_map(ifitems, alias_metas, {})
    ext_sigs = xa_xao_a64_ext_sigs_loop(extalist1, local_set, mv_ret_map, {})
    fn_lbl_map_ext = xa_xao_a64_ext_lbls_loop(extalist1, local_set, {})
    top_fn = xa_air_pick_top_fn_pfx(xa_cmod_xcmfuns(mod1ty), fn_lbl_map_ext, ("xa_top_" + objid), 0)
    lr = xa_air_l_lower_mod_cmod_opts(mod1ty, top_fn, [("xao_" + objid), True, ext_sigs])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    hfuncs0 = xa_air_mod_funcs(hmod)
    mod_data = xa_air_mod_data(hmod)
    fn_lbl_map_loc = xa_air_build_fn_lbl_map(mod1ty, top_fn)
    fn_lbl_map0 = xa_xao_a64_overlay_map(map_keys(fn_lbl_map_loc), fn_lbl_map_loc, fn_lbl_map_ext)
    fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs0, fn_lbl_map0, objid, 0)
    lam_dacc = xa_air_emit_lam_clos_loop(hfuncs0, fn_lbl_map, top_fn, xa_cmod_xcmfuns(mod1ty), xa_cmod_xcmdata(mod1ty))
    cmod0b = xa_be_a64_cmod_set_data(mod1ty, lam_dacc)
    data_map = xa_be_a64_build_data_map_loop(mod_data, {})
    lmod = xa_air_opt_compile_hmod(None, hmod)
    lfuncs = xa_air_mod_funcs(lmod)
    f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None)
    u_res = xa_be_a64_compile_mod_loop_opts(head(f_sp), fn_lbl_map, data_map, cmod0b, None, None, None)
    u_pl = (raise_err(tail(u_res)) if al_truthy(xa_air_err_p(u_res)) else tail(u_res))
    u_irs = nth(0, u_pl)
    cmod0c1 = xa_be_a64_cmod_reset_code(nth(1, u_pl))
    t_res = (
        xa_air_ok([None, cmod0c1])
        if (tail(f_sp) is None)
        else xa_be_a64_compile_mod_loop_opts(tail(f_sp), fn_lbl_map, data_map, cmod0c1, None, None, None)
    )
    t_pl = (raise_err(tail(t_res)) if al_truthy(xa_air_err_p(t_res)) else tail(t_res))
    t_irs = nth(0, t_pl)
    cmod0c = xa_be_a64_cmod_reset_code(nth(1, t_pl))
    hook_ir = xa_xao_opt_hooks_a64(local_set, forcehooks)
    initlbl = ("xa_init_" + objid)
    ipr = xa_be_a64_init_program_ir_as(initlbl, True, cmod0c, top_fn, fn_lbl_map)
    mod5 = head(ipr)
    init_ir = tail(ipr)
    bt_end_lbl = (objid + "xbt_end")
    code_forms = reverse(
        xa_rev_prepend(
            init_ir,
            xa_rev_prepend(
                hook_ir,
                xa_be_a64_flatten_irs(t_irs, cons([sym("lbl"), bt_end_lbl], xa_be_a64_flatten_irs(u_irs, None)))
            )
        )
    )
    tres0 = (
        xa_be_a64_enc_text_xao_bin(code_forms)
        if al_truthy(xao7_p)
        else xa_be_a64_enc_text_xao(code_forms)
    )
    ute_pr = xa_xao_extract_user_text_end(nth(2, tres0), bt_end_lbl, None)
    user_text_end = head(ute_pr)
    tres = [nth(0, tres0), nth(1, tres0), tail(ute_pr), nth(3, tres0)]
    g2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(mod5)), mod5, None)
    g3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod5)), mod5, g2)
    g4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(mod5)), mod5, g3)
    ga = xa_be_a64_x86data_to_a64_loop(reverse(g4), None)
    gres = (xa_be_a64_enc_data_xao_bin(ga) if al_truthy(xao7_p) else xa_be_a64_enc_data_xao(ga))
    m1 = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod5)), mod5, None)
    ma = xa_be_a64_x86data_to_a64_loop(reverse(m1), None)
    mres = (xa_be_a64_enc_data_xao_bin(ma) if al_truthy(xao7_p) else xa_be_a64_enc_data_xao(ma))
    c1 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(mod5)), mod5, None)
    c2 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(mod5)), mod5, c1)
    c3 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(mod5)), mod5, c2)
    c4 = xa_rev_prepend(reverse(xa_cmod_xcmdata(mod5)), c3)
    c5 = xa_emit_data_fnclos(xa_cmod_xcmfunord(mod5), mod5, c4)
    ca = xa_be_a64_x86data_to_a64_loop(reverse(c5), None)
    cres = (xa_be_a64_enc_data_xao_bin(ca) if al_truthy(xao7_p) else xa_be_a64_enc_data_xao(ca))
    expnames = xa_export_names_for(mod5)
    if al_truthy(xao7_p):
        return xa_xao7_format(objid, initlbl, None, tres, gres, mres, cres, expnames, mod5, True, user_text_end)
    else:
        return xa_xao_format_a64(objid, initlbl, tres, gres, mres, cres, expnames, mod5, user_text_end)

# Compile one AArch64 module into `XAO1` text format.
# !caps: (!jit !io !try)
def xa_compile_xao_a64_core(forms0, objid, extalist, forcehooks, ifitems):
    return xa_compile_xao_a64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, None, None)

# Compile one AArch64 module into `XAO7` binary format.
# !caps: (!jit !io !try)
def xa_compile_xao7_a64_core(forms0, objid, extalist, forcehooks, ifitems):
    return xa_compile_xao_a64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, True, None)

# Compile the AIR-based AArch64 runtime (with trampolines and JIT symtab) into `_runtime` `XAO1` or `XAO7`.
def xa_compile_rt_xao_a64_fmt(xao7_p):
    rt_pr = xa_air_rt_full_mod_and_lbl_map("aarch64")
    rt_mod = head(rt_pr)
    rt_fn_lbl_map = tail(rt_pr)
    cmod0 = xa_cmod_upd(xa_cmod_new(), _objpfx, "_rt_")
    rt_res = xa_be_a64_compile_mod_par_opts(rt_mod, rt_fn_lbl_map, cmod0, None, True, None, None)
    rt_pl = (raise_err(tail(rt_res)) if al_truthy(xa_air_err_p(rt_res)) else tail(rt_res))
    rt_irs = nth(0, rt_pl)
    cmod1 = xa_be_a64_cmod_reset_code(nth(1, rt_pl))
    rt_code = reverse(xa_be_a64_flatten_irs(rt_irs, xa_rev_prepend(xa_be_a64_trampoline_ir(), None)))
    bclo_refs = map_keys(xa_air_rt_bclo_table())
    extra_c = xa_be_a64_x86data_to_a64_loop(
        reverse(
            xa_rev_prepend(
                reverse(xa_cmod_xcmdata(cmod1)),
                xa_emit_data_strs(reverse(xa_cmod_xcmstrord(cmod1)), cmod1, None)
            )
        ),
        None
    )
    rt_data0 = xa_append_fast(xa_be_a64_rt_data_for_opts(bclo_refs, None), extra_c)
    def_lbls = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_a64_collect_lbls_into(rt_data0, __th_2)
            )(xa_be_a64_collect_lbls_into(rt_code, __th_1))
    )(xa_sb_put("xa_bss_base", True, {}))
    jit_syms = xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_fn_lbl_map), def_lbls, None)
    rt_data = xa_append_fast(xa_be_a64_rt_data_for_opts(bclo_refs, jit_syms), extra_c)
    tres = (xa_be_a64_enc_text_xao_bin(rt_code) if al_truthy(xao7_p) else xa_be_a64_enc_text_xao(rt_code))
    gres = [0, "", None, None]
    mres = [0, "", None, None]
    cres = (xa_be_a64_enc_data_xao_bin(rt_data) if al_truthy(xao7_p) else xa_be_a64_enc_data_xao(rt_data))
    if al_truthy(xao7_p):
        return xa_xao7_format("_runtime", None, True, tres, gres, mres, cres, None, xa_cmod_new(), True, 0)
    else:
        return xa_xao_format_a64("_runtime", "NONE", tres, gres, mres, cres, None, xa_cmod_new(), 0)

# Compile the AArch64 runtime into `XAO1` text format.
def xa_compile_rt_xao_a64():
    return xa_compile_rt_xao_a64_fmt(None)

# Compile the AArch64 runtime into `XAO7` binary format.
def xa_compile_rt_xao7_a64():
    return xa_compile_rt_xao_a64_fmt(True)

# Compile the embedded standard library for AArch64 into a `std_` `XAO1` object.
# !caps: (!jit !io !try)
def xa_compile_stdlib_xao_a64():
    return xa_compile_xao_a64_core(xa_std_embedded_forms(), "std_", None, True, None)

# Compile the embedded standard library for AArch64 into a `std_` `XAO7` object.
# !caps: (!jit !io !try)
def xa_compile_stdlib_xao7_a64():
    return xa_compile_xao7_a64_core(xa_std_embedded_forms(), "std_", None, True, None)

# Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO1` object.
# !caps: (!jit !io !try)
def xa_compile_xao_a64(forms, objid, extforms):
    u = xa_xao_unpack_extforms(extforms)
    return xa_compile_xao_a64_core(forms, objid, head(u), None, tail(u))

# Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO7` object.
# !caps: (!jit !io !try)
def xa_compile_xao7_a64(forms, objid, extforms):
    u = xa_xao_unpack_extforms(extforms)
    return xa_compile_xao7_a64_core(forms, objid, head(u), None, tail(u))

# Emit the stdlib runtime-bridge hook trampolines (`xfn___xa_*` -> `xfn:xa-std-*`) for an x86-64 AIR XAO unit
# when forced (the `std_` module) or when the unit itself defines `xa-std-parse-lisp`.
def xa_xao_opt_hooks_air_x64(local_set, force_2):
    if (not (al_truthy(force_2) or (not (xa_sb_get("xa-std-parse-lisp", local_set) is None)))):
        return None
    else:
        return reverse(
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

# Peephole each per-function x86-64 IR list and prepend it (reversed) onto one flat XAO text accumulator.
def xa_air_xao_x64_flatten_irs(irs, mod, acc):
    if (irs is None):
        return acc
    else:
        opt = xa_peephole_for_mod(head(irs), mod)
        return xa_air_xao_x64_flatten_irs(tail(irs), mod, xa_rev_prepend(opt, acc))

# Emit pre-interned `(weight qid . datum)` quotes in order as straight-line `xq_*` slot stores onto a reverse IR
# accumulator, using M4b's buffer-based quote emitter for AIR XAO7 init.
def xa_air_xao_x64_quotes_buf(wquos, qenv, acc):
    if (wquos is None):
        return acc
    else:
        ent = tail(head(wquos))
        qlbl = xa_init_qenv_lbl("xq_", head(ent), al_at(qenv, 3))
        a1 = xa_init_emit_qval_buf(tail(ent), 0, qenv, acc)
        return xa_air_xao_x64_quotes_buf(tail(wquos), qenv, xa_asm(a1, mov_ripr(qlbl, 0)))

# Build an XAO unit's `initlbl` routine (symbol/bignum interning and quoted data) and, when top-level forms exist,
# a separate `xa_top_<objpfx>` routine calling the synthetic top-level function (skipped under `--sandbox-worker`), so
# the linker runs every unit's init, then `rt_freeze_const_globals`, then every `xa_top_*` (constants freeze before
# any top-level form runs). Returns `(cmod . ir)` as one peepholed IR list; slot counts stay odd so calls are
# 16-byte aligned. Sandboxed units keep the top-level call inside `initlbl`.
def xa_air_xao_x64_init_ir_as(initlbl, allowskip, cmod, top_fn, fn_lbl_map):
    qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None)
    pi = xa_init_preintern_quotes(reverse(xa_cmod_xcmquos(qmod0)), 0, 0, 0, None, qmod0)
    smod2 = nth(3, pi)
    objpfx = xa_cmod_xcmobjpfx(smod2)
    qenv = [xa_cmod_xcmsyms(smod2), xa_cmod_xcmstrs(smod2), xa_cmod_xcmbigs(smod2), objpfx]
    nslots0 = (3 + nth(0, pi))
    nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
    buf = xa_asm(None, label(initlbl))
    buf_2 = xa_rt_pro_with(nslots, 0, buf)
    buf_3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, buf_2)
    buf_4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_3)
    buf_5 = xa_air_xao_x64_quotes_buf(nth(2, pi), qenv, buf_4)
    has_top = (True if (not (xa_cmod_xcmtops(smod2) is None)) else xa_sb_has_p(top_fn, fn_lbl_map))
    topcode = (xa_asm(None, call(xa_be_x64_fn_lbl(top_fn, fn_lbl_map))) if al_truthy(has_top) else None)
    split_p = (al_bool((xa_cmod_sandbox_p(smod2) is None)) if al_truthy(allowskip) else None)
    tpr = (xa_emit_init_topcode(topcode, allowskip, smod2, buf_5) if (not al_truthy(split_p)) else (cons(buf_5, smod2) if (topcode is None) else xa_emit_init_topcode(topcode, True, smod2, xa_rt_pro_with(nslots, 0, xa_asm(xa_rt_epi_onto(buf_5), label(("xa_top_" + objpfx)))))))
    smod2b = tail(tpr)
    buf_6 = xa_rt_epi_onto(head(tpr))
    opt = xa_peephole_for_mod(reverse(buf_6), smod2b)
    smod3 = xa_cmod_upd(smod2b, _code, None)
    return cons(smod3, opt)

# Parallel XAO codegen worker: compile one slice of AIR-L functions to x86-64 IR lists on a code-reset copy of
# the pre-interned module with a disjoint label-id base; returns the `xa-be-x64-compile-mod-loop-opts` result.
def xa_air_xao_x64_par_chunk(task):
    base_id = nth(0, task)
    chunk_funcs = nth(1, task)
    cmod = nth(2, task)
    fn_lbl_map = nth(3, task)
    data_map = nth(4, task)
    m0 = xa_cmod_upd(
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
    )
    return xa_be_x64_compile_mod_loop_opts(chunk_funcs, fn_lbl_map, data_map, m0, None, None, None)

# Merge parallel XAO worker results in chunk order: concatenate IR lists and fold each worker's new
# symbol/string/bignum/quote/data interns back into the master module; propagates the first worker error.
def xa_air_xao_x64_par_merge(res_vec, idx, nchunks, cmod, new_id, irs_rev, syms, symord, strs, strord, bigs, bigord, quos, data):
    if (idx >= nchunks):
        return xa_air_ok(
            [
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
    else:
        cr = al_at(res_vec, idx)
        if al_truthy(xa_air_err_p(cr)):
            return cr
        else:
            pl = tail(cr)
            cirs = nth(0, pl)
            cm = nth(1, pl)
            csymord = xa_cmod_xcmsymord(cm)
            cstrord = xa_cmod_xcmstrord(cm)
            cbigord = xa_cmod_xcmbigord(cm)
            return xa_air_xao_x64_par_merge(res_vec, al_wrap((idx + 1)), nchunks, cmod, new_id, xa_rev_prepend(cirs, irs_rev), xa_par_merge_intern_map(csymord, syms), xa_append_fast(csymord, symord), xa_par_merge_intern_map(cstrord, strs), xa_append_fast(cstrord, strord), xa_par_merge_intern_map(cbigord, bigs), xa_append_fast(cbigord, bigord), xa_append_fast(xa_cmod_xcmquos(cm), quos), xa_append_fast(xa_cmod_xcmdata(cm), data))

# Compile AIR-L functions to per-function x86-64 IR lists for an XAO object: sequentially below 32 functions,
# else in 8 `pmap-vec` workers over a pre-interned module (label ids stay disjoint per worker).
def xa_air_xao_x64_compile_par(funcs, mod_data, fn_lbl_map, data_map, cmod):
    nfuncs = xa_list_len(funcs)
    if (nfuncs < 32):
        return xa_be_x64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, None, None, None)
    else:
        cmodp = (cmod if (mod_data is None) else xa_air_preintern_data_loop(mod_data, cmod))
        nworkers = 8
        q = al_div(nfuncs, nworkers)
        r = (nfuncs % nworkers)
        id0 = xa_cmod_xcmid(cmodp)
        tasks = xa_air_split_chunks_loop(funcs, 0, nworkers, q, r, id0, 10000000, cmodp, fn_lbl_map, data_map, None, None, None)
        res_vec = pmap_vec(xa_air_xao_x64_par_chunk, tasks)
        new_id = (id0 + ((nworkers + 1) * 10000000))
        return xa_air_xao_x64_par_merge(res_vec, 0, nworkers, cmodp, new_id, None, xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp))

# Compile one x86-64 incremental module through the AIR pipeline (shared XAO frontend, AIR lowering/opt, AIR
# x86-64 codegen for the portable runtime) into `XAO1` text or `XAO7` binary, with externs and interface items.
# !caps: (!jit !io !try)
def xa_compile_xao_air_x64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, xao7_p, xme_p):
    ifm = xa_xif_pick_item_metas(ifitems, None)
    unit = (xa_mod_xao_privmeta(forms0) if al_truthy(xme_p) else cons(forms0, None))
    mforms = xa_expand_program_if(head(unit), ifm)
    privmap = xa_mod_unit_privmap(head(unit), ifm, tail(unit))
    _pchk = xa_check_pure_syntax(mforms)
    no_tc = xa_cli_no_typecheck_p()
    strict_tc = (None if al_equal(objid, "std_") else xa_cli_strict_types_p())
    mod0a = xa_cmod_new()
    mod0b = (
        xa_cmod_upd(mod0a, _o2, [None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
        if (al_truthy(no_tc) or al_truthy(strict_tc))
        else mod0a
    )
    mod0 = xa_cmod_upd(mod0b, _objpfx, objid)
    mod0e = xa_xao_seed_externs(extalist, mod0)
    mod1a = xa_xif_scan_unit(mforms, objid, ifitems, ifm, privmap, mod0e)
    mod1 = xa_rstl_lower_cmod(
        (
            mod1a
            if (not (xa_sb_get("xa-std-proper-list-p", xa_cmod_xcmfuns(mod1a)) is None))
            else xa_xao_seed_externs([cons("xa-std-proper-list-p", 1)], mod1a)
        )
    )
    mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, None))
    mod1s0 = xa_shake_mod(xa_trm_keep_impls(mod1u), None)
    mod1s = (
        mod1s0
        if al_eq(xa_cmod_xcmfunord(mod1s0), xa_cmod_xcmfunord(mod1u))
        else xa_check_fn_caps_mod(mod1s0, None)
    )
    mod1f = xa_infer_fixparams(mod1s)
    mod1ty = xa_xao_eta_wrap_effpoly_mod(xa_infer_types_mod(mod1f))
    local_set = xa_build_name_set(xa_cmod_xcmfunord(mod1ty), None)
    extalist1 = (
        extalist
        if (not (xa_sb_get("xa-std-proper-list-p", local_set) is None))
        else cons(cons("xa-std-proper-list-p", 1), extalist)
    )
    alias_metas = xa_append_fast(ifm, xa_ta_own_metas(mforms, ifm))
    mv_ret_map = xa_xao_a64_mv_ret_map(ifitems, alias_metas, {})
    ext_sigs = xa_xao_a64_ext_sigs_loop(extalist1, local_set, mv_ret_map, {})
    fn_lbl_map_ext = xa_xao_a64_ext_lbls_loop(extalist1, local_set, {})
    top_fn = xa_air_pick_top_fn_pfx(xa_cmod_xcmfuns(mod1ty), fn_lbl_map_ext, ("xa_top_" + objid), 0)
    lr = xa_air_l_lower_mod_cmod_opts(mod1ty, top_fn, [("xao_" + objid), True, ext_sigs])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    hfuncs0 = xa_air_mod_funcs(hmod)
    mod_data = xa_air_mod_data(hmod)
    fn_lbl_map_loc = xa_air_build_fn_lbl_map(mod1ty, top_fn)
    fn_lbl_map0 = xa_xao_a64_overlay_map(map_keys(fn_lbl_map_loc), fn_lbl_map_loc, fn_lbl_map_ext)
    fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs0, fn_lbl_map0, objid, 0)
    cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, mod1ty)
    data_map = xa_air_build_data_map_loop(mod_data, {})
    lmod = xa_air_opt_compile_hmod(None, hmod)
    lfuncs = xa_air_mod_funcs(lmod)
    f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None)
    u_res = xa_air_xao_x64_compile_par(head(f_sp), mod_data, fn_lbl_map, data_map, cmod0b)
    u_pl = (raise_err(tail(u_res)) if al_truthy(xa_air_err_p(u_res)) else tail(u_res))
    u_irs = nth(0, u_pl)
    cmod0c1 = xa_cmod_upd(nth(1, u_pl), _code, None)
    t_res = (
        xa_air_ok([None, cmod0c1])
        if (tail(f_sp) is None)
        else xa_air_xao_x64_compile_par(tail(f_sp), mod_data, fn_lbl_map, data_map, cmod0c1)
    )
    t_pl = (raise_err(tail(t_res)) if al_truthy(xa_air_err_p(t_res)) else tail(t_res))
    t_irs = nth(0, t_pl)
    cmod0c = xa_cmod_upd(nth(1, t_pl), _code, None)
    hook_ir = xa_xao_opt_hooks_air_x64(local_set, forcehooks)
    initlbl = ("xa_init_" + objid)
    ipr = xa_air_xao_x64_init_ir_as(initlbl, True, cmod0c, top_fn, fn_lbl_map)
    mod5 = head(ipr)
    init_ir = tail(ipr)
    bt_end_lbl = (objid + "xbt_end")
    code_forms = reverse(
        xa_rev_prepend(
            init_ir,
            xa_rev_prepend(
                hook_ir,
                xa_air_xao_x64_flatten_irs(t_irs, mod5, xa_asm(xa_air_xao_x64_flatten_irs(u_irs, mod5, None), label(bt_end_lbl)))
            )
        )
    )
    tres0 = (xa_xao_enc_text_bin(code_forms) if al_truthy(xao7_p) else xa_xao_enc_text(code_forms))
    ute_pr = xa_xao_extract_user_text_end(nth(2, tres0), bt_end_lbl, None)
    user_text_end = head(ute_pr)
    tres = [nth(0, tres0), nth(1, tres0), tail(ute_pr), nth(3, tres0)]
    g2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(mod5)), mod5, None)
    g3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod5)), mod5, g2)
    g4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(mod5)), mod5, g3)
    gres = (xa_xao_enc_data_bin(reverse(g4)) if al_truthy(xao7_p) else xa_xao_enc_data(reverse(g4)))
    m1 = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod5)), mod5, None)
    mres = (xa_xao_enc_data_bin(reverse(m1)) if al_truthy(xao7_p) else xa_xao_enc_data(reverse(m1)))
    c1 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(mod5)), mod5, None)
    c2 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(mod5)), mod5, c1)
    c3 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(mod5)), mod5, c2)
    c4 = xa_rev_prepend(reverse(xa_cmod_xcmdata(mod5)), c3)
    c5 = xa_emit_data_fnclos(xa_cmod_xcmfunord(mod5), mod5, c4)
    cres = (xa_xao_enc_data_bin(reverse(c5)) if al_truthy(xao7_p) else xa_xao_enc_data(reverse(c5)))
    expnames = xa_export_names_for(mod5)
    if al_truthy(xao7_p):
        return xa_xao7_format(objid, initlbl, None, tres, gres, mres, cres, expnames, mod5, None, user_text_end)
    else:
        return xa_xao_format(objid, initlbl, tres, gres, mres, cres, expnames, mod5, user_text_end)

# Compile one x86-64 AIR module into text-format `XAO1`.
# !caps: (!jit !io !try)
def xa_compile_xao_air_x64_core(forms0, objid, extalist, forcehooks, ifitems):
    return xa_compile_xao_air_x64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, None, None)

# Compile one x86-64 AIR module into binary `XAO7`.
# !caps: (!jit !io !try)
def xa_compile_xao7_air_x64_core(forms0, objid, extalist, forcehooks, ifitems):
    return xa_compile_xao_air_x64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, True, None)

# Compile the full (unshaken) portable runtime with the M4b trampolines, JIT compat bridges, and JIT symtab into
# a linkable x86-64 `_runtime` `XAO1`/`XAO7` object (plus an `xa_init__rt_` routine if it interns literals).
def xa_compile_rt_xao_air_x64_fmt(xao7_p):
    rt_pr = xa_air_rt_full_mod_and_lbl_map("x86-64")
    rt_mod = head(rt_pr)
    rt_fn_lbl_map = tail(rt_pr)
    cmod0 = xa_cmod_upd(xa_cmod_new(), _objpfx, "_rt_")
    rt_dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(rt_mod), {})
    rt_res = xa_air_xao_x64_compile_par(xa_air_mod_funcs(rt_mod), xa_air_mod_data(rt_mod), rt_fn_lbl_map, rt_dm, cmod0)
    rt_pl = (raise_err(tail(rt_res)) if al_truthy(xa_air_err_p(rt_res)) else tail(rt_res))
    rt_irs = nth(0, rt_pl)
    cmod1 = xa_cmod_upd(nth(1, rt_pl), _code, None)
    need_init = (
        al_bool((not (xa_cmod_xcmquos(cmod1) is None))) or
        (
            al_bool((not (xa_cmod_xcmsymord(cmod1) is None))) or
            al_bool((not (xa_cmod_xcmbigord(cmod1) is None)))
        )
    )
    ipr = (
        xa_air_xao_x64_init_ir_as("xa_init__rt_", None, cmod1, "", {})
        if al_truthy(need_init)
        else cons(cmod1, None)
    )
    cmod2 = head(ipr)
    init_ir = tail(ipr)
    tramp_code = xa_append_fast(xa_air_m4b_trampoline_ir(), xa_air_m4b_jit_compat_ir())
    rt_code0 = xa_air_xao_x64_flatten_irs(rt_irs, cmod2, xa_rev_prepend(tramp_code, None))
    rt_code = reverse((xa_rev_prepend(init_ir, rt_code0) if al_truthy(need_init) else rt_code0))
    bclo_refs = map_keys(xa_air_rt_bclo_table())
    g2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(cmod2)), cmod2, None)
    g3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(cmod2)), cmod2, g2)
    g4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(cmod2)), cmod2, g3)
    ec1 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(cmod2)), cmod2, None)
    ec2 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(cmod2)), cmod2, ec1)
    ec3 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(cmod2)), cmod2, ec2)
    extra_c = reverse(xa_rev_prepend(reverse(xa_cmod_xcmdata(cmod2)), ec3))
    rt_data0 = xa_append_fast(xa_air_m4b_rt_data_opts(bclo_refs, None), extra_c)
    def_lbls = xa_air_m4b_collect_data_lbls(rt_code, xa_air_m4b_collect_data_lbls(rt_data0, xa_lbl_put("xa_bss_base", True, None)))
    jit_syms = xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_fn_lbl_map), def_lbls, None)
    rt_data = xa_append_fast(xa_air_m4b_rt_data_opts(bclo_refs, jit_syms), extra_c)
    tres = (xa_xao_enc_text_bin(rt_code) if al_truthy(xao7_p) else xa_xao_enc_text(rt_code))
    gres = ([0, "", None, None] if (g4 is None) else (xa_xao_enc_data_bin(reverse(g4)) if al_truthy(xao7_p) else xa_xao_enc_data(reverse(g4))))
    mres = [0, "", None, None]
    cres = (xa_xao_enc_data_bin(rt_data) if al_truthy(xao7_p) else xa_xao_enc_data(rt_data))
    if al_truthy(xao7_p):
        return xa_xao7_format("_runtime", ("xa_init__rt_" if al_truthy(need_init) else None), True, tres, gres, mres, cres, None, xa_cmod_new(), None, 0)
    else:
        return xa_xao_format("_runtime", ("xa_init__rt_" if al_truthy(need_init) else "NONE"), tres, gres, mres, cres, None, xa_cmod_new(), 0)

# Compile the x86-64 portable runtime into a `_runtime` `XAO1` text object.
def xa_compile_rt_xao_air_x64():
    return xa_compile_rt_xao_air_x64_fmt(None)

# Compile the x86-64 portable runtime into a `_runtime` `XAO7` binary object.
def xa_compile_rt_xao7_air_x64():
    return xa_compile_rt_xao_air_x64_fmt(True)

# Compile the embedded standard library into an x86-64 AIR `std_` `XAO1` object with stdlib hooks enabled.
# !caps: (!jit !io !try)
def xa_compile_stdlib_xao_air_x64():
    return xa_compile_xao_air_x64_core(xa_std_embedded_forms(), "std_", None, True, None)

# Compile the embedded standard library into an x86-64 AIR `std_` `XAO7` object with stdlib hooks enabled.
# !caps: (!jit !io !try)
def xa_compile_stdlib_xao7_air_x64():
    return xa_compile_xao7_air_x64_core(xa_std_embedded_forms(), "std_", None, True, None)

# Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO1`.
# !caps: (!jit !io !try)
def xa_compile_xao_air_x64(forms, objid, extforms):
    u = xa_xao_unpack_extforms(extforms)
    return xa_compile_xao_air_x64_core(forms, objid, head(u), None, tail(u))

# Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO7`.
# !caps: (!jit !io !try)
def xa_compile_xao7_air_x64(forms, objid, extforms):
    u = xa_xao_unpack_extforms(extforms)
    return xa_compile_xao7_air_x64_core(forms, objid, head(u), None, tail(u))

# Extract the bare type-parameter symbol of a generic header entry: the entry itself for a plain parameter or an
# `!e` effect variable, and `a` for a constrained pair `(a Ord ...)` whose tail names the traits it implements.
def xa_trm_hdr_tp(p):
    if (pairp(p) and symbolp(head(p)) and (not (head(p) is None))):
        return head(p)
    else:
        return p

# Drop the trait constraints from a generic header tail, keeping the bare type and effect parameters in order.
def xa_trm_hdr_bare_tail(ps, acc):
    if (pairp(ps) is None):
        return reverse(acc)
    else:
        return xa_trm_hdr_bare_tail(tail(ps), cons(xa_trm_hdr_tp(head(ps)), acc))

# Rebuild a `def` header without its trait constraints, so a walker that only needs `(name a b !e)` reads the
# same shape whether or not the source constrained the parameters.
def xa_trm_hdr_bare(hdr):
    if (pairp(hdr) and symbolp(head(hdr)) and al_truthy(xa_proper_list_p(hdr))):
        return cons(head(hdr), xa_trm_hdr_bare_tail(tail(hdr), None))
    else:
        return hdr

# Test whether a top-level form head names a function definition that can appear as an impl method.
def xa_trm_def_head_p(hn):
    return (
        al_equal(hn, "def") or
        (al_equal(hn, "defun") or (al_equal(hn, "def-") or al_equal(hn, "defun-local")))
    )

# Test whether a top-level form is a `(trait ...)` declaration.
def xa_trm_trait_form_p(f):
    return (pairp(f) and (symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "trait")))

# Test whether a top-level form is an `(impl ...)` block.
def xa_trm_impl_form_p(f):
    return (pairp(f) and (symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "impl")))

# Test whether an `(impl ...)` block is the Wave-T11 parameterized spelling `(impl ((a Ord)) (Ord (list a)) ...)`,
# whose first form is a constraint list rather than the `(Trait Type)` header: a constraint list's first entry is
# itself a pair `(a Ord)`, while an unparameterized header `(Ord i64)` starts with the bare trait symbol.
def xa_trm_impl_constrained_p(f):
    return (pairp(f) and (pairp(tail(f)) and (pairp(nth(1, f)) and pairp(head(nth(1, f))))))

# The `(Trait Type)` header form of an `(impl ...)` block, skipping a Wave-T11 leading constraint list, or nil
# when the block carries none.
def xa_trm_impl_hdr_form(f):
    if al_truthy(xa_trm_impl_constrained_p(f)):
        if pairp(tail(tail(f))):
            return nth(2, f)
        else:
            return None
    elif pairp(tail(f)):
        return nth(1, f)
    else:
        return None

# The method forms of an `(impl ...)` block, skipping its header and any Wave-T11 leading constraint list, so a
# parameterized impl lowers exactly the same methods an unparameterized one does.
def xa_trm_impl_method_forms(f):
    if al_truthy(xa_trm_impl_constrained_p(f)):
        if pairp(tail(tail(f))):
            return tail(tail(tail(f)))
        else:
            return None
    elif pairp(tail(f)):
        return tail(tail(f))
    else:
        return None

# Test whether a trait body entry is the Wave-T11 `:super` keyword introducing a supertrait specification.
def xa_trm_super_kw_p(x):
    return (symbolp(x) and (al_bool((not (x is None))) and al_equal(string_downcase(str(x)), ":super")))

# Trait body entries with every `:super <spec>` pair removed, so method collection never reads a supertrait
# specification as a method signature.
def xa_trm_trait_members(ms, acc):
    if (pairp(ms) is None):
        return reverse(acc)
    elif al_truthy(xa_trm_super_kw_p(head(ms))):
        return xa_trm_trait_members((tail(tail(ms)) if pairp(tail(ms)) else None), acc)
    else:
        return xa_trm_trait_members(tail(ms), cons(head(ms), acc))

# Supertrait names declared by the `:super <spec>` entries of a trait body (`(Eq a)` contributes `eq`), which a
# sibling unit using the trait needs the interface of just as much as the trait's own name.
def xa_trm_trait_super_names(ms, acc):
    if (pairp(ms) is None):
        return acc
    elif al_truthy(xa_trm_super_kw_p(head(ms))):
        sp = (nth(1, ms) if pairp(tail(ms)) else None)
        sn = (sp if (symbolp(sp) and (not (sp is None))) else (head(sp) if (pairp(sp) and symbolp(head(sp)) and (not (head(sp) is None))) else None))
        return xa_trm_trait_super_names((tail(tail(ms)) if pairp(tail(ms)) else None), (acc if (sn is None) else cons(string_downcase(str(sn)), acc)))
    else:
        return xa_trm_trait_super_names(tail(ms), acc)

# The method name one trait body entry introduces: a bare signature `(cmp ((x a)) -> i64)` or generic
# `((cmp b) ...)` names it directly, and a Wave-T11 default method `(def lt ((x a)) -> bool ...)` names it
# through its definition header, never through the `def` keyword itself. A trait body may not use the private
# `def-` or `defun-local` heads (`xa-tr-trait-def-head-p`), so such an entry is not read as a default method
# here either: the trait validator rejects the whole declaration.
def xa_trm_trait_member_name(m):
    if (pairp(m) is None):
        return None
    elif (symbolp(head(m)) is None):
        if (pairp(head(m)) and symbolp(head(head(m))) and (not (head(head(m)) is None))):
            return head(head(m))
        else:
            return None
    elif (head(m) is None):
        return None
    elif (al_truthy(xa_tr_trait_def_head_p(string_downcase(str(head(m))))) and pairp(tail(m))):
        h = nth(1, m)
        if (symbolp(h) and (not (h is None))):
            return h
        elif (pairp(h) and symbolp(head(h)) and (not (head(h) is None))):
            return head(h)
        else:
            return None
    else:
        return head(m)

# Build the lowered global name `__xat_impl_<trait>_<type>_<method>` of one impl method: exactly the name Pass A
# gives the helper (`xa-tr-impl-name`, z-encoded components), so the interface stub a sibling unit links against
# is the very symbol the unit defines and the `__xa_impl_meta` record names.
def xa_trm_impl_fn_name(trait, type_, method):
    return xa_tr_impl_name(trait, type_, method)

# Test whether a name is a lowered impl method, the form tree shaking has to keep reachable from constrained
# generics and trait calls even when only a dispatch site names it.
def xa_trm_impl_fn_p(nm):
    return (stringp(nm) and (al_bool((al_len(nm) >= 11)) and al_equal(al_sub(nm, 0, 11), "__xat_impl_")))

# Lowercased `(trait . type)` names of an `(impl (Ord i64) ...)` header, or nil when the header is malformed;
# a parameterized impl type `(list a)` contributes its head name, exactly as the lowering contract spells it,
# and a Wave-T11 leading constraint list `((a Ord))` is skipped before the header is read.
def xa_trm_impl_head(f):
    h = xa_trm_impl_hdr_form(f)
    if (pairp(h) and pairp(tail(h))):
        tr = head(h)
        ty0 = nth(1, h)
        ty = (head(ty0) if pairp(ty0) else ty0)
        if (symbolp(tr) and (not (tr is None)) and symbolp(ty) and (not (ty is None))):
            return cons(string_downcase(str(tr)), string_downcase(str(ty)))
        else:
            return None
    else:
        return None

# Rewrite one impl method into a top-level definition of its lowered name, keeping the original definition head
# (so a `def-` method stays module-private), the generic header tail, parameter list, return type, effects and
# body; a malformed method yields nil so the unit's own compile diagnoses it.
def xa_trm_lower_method(m, trait, type_):
    if (pairp(m) and
        symbolp(head(m)) and
        al_truthy(xa_proper_list_p(m)) and
        pairp(tail(m)) and
        pairp(tail(tail(m))) and
        al_truthy(xa_trm_def_head_p(string_downcase(str(head(m)))))):
        hdr = nth(1, m)
        nm = xa_def_hdr_name(hdr)
        if (nm is None):
            return None
        else:
            lname = string_to_symbol(xa_trm_impl_fn_name(trait, type_, string_downcase(str(nm))))
            nhdr = (cons(lname, tail(hdr)) if pairp(hdr) else lname)
            return cons(head(m), cons(nhdr, tail(tail(m))))
    else:
        return None

# Lower every method of one `(impl ...)` block.
def xa_trm_lower_impl_methods(ms, trait, type_, acc):
    if (pairp(ms) is None):
        return reverse(acc)
    else:
        lw = xa_trm_lower_method(head(ms), trait, type_)
        return xa_trm_lower_impl_methods(tail(ms), trait, type_, (acc if (lw is None) else cons(lw, acc)))

# Lower every `(impl ...)` block of a top-level form list to its `def` methods, in source order.
def xa_trm_lower_impls(forms, acc):
    if (pairp(forms) is None):
        return reverse(acc)
    else:
        f = head(forms)
        return xa_trm_lower_impls(tail(forms), (
            (
                lambda hd:
                    (
                        acc
                        if (hd is None)
                        else xa_rev_prepend(
                            xa_trm_lower_impl_methods(xa_trm_impl_method_forms(f), head(hd), tail(hd), None),
                            acc
                        )
                    )
            )(xa_trm_impl_head(f))
            if al_truthy(xa_trm_impl_form_p(f))
            else acc
        ))

# Collect the method names a `(trait ...)` declaration introduces, so they become interface triggers. Wave-T11
# `:super <spec>` entries contribute no method, and a default `(def lt ...)` method contributes `lt`.
def xa_trm_trait_method_names(ms, acc):
    mems = xa_trm_trait_members(ms, None)
    return xa_trm_trait_method_names_loop(mems, acc)

# Fold the method names of already `:super`-filtered trait body entries onto `acc`.
def xa_trm_trait_method_names_loop(ms, acc):
    if (pairp(ms) is None):
        return acc
    else:
        nm = xa_trm_trait_member_name(head(ms))
        return xa_trm_trait_method_names_loop(tail(ms), (acc if (nm is None) else cons(string_downcase(str(nm)), acc)))

# Collect XIF1 trigger names from every `(trait ...)` and `(impl ...)` form of a unit: the trait name, each
# Wave-T11 `:super` supertrait name, each trait method name (default methods included) and each impl's trait
# and type name, so a sibling unit that mentions any of them pulls this module's interface and its lowered
# impl signatures.
def xa_trm_form_triggers(forms, acc):
    if (pairp(forms) is None):
        return acc
    else:
        f = head(forms)
        if al_truthy(xa_trm_trait_form_p(f)):
            hdr = (nth(1, f) if pairp(tail(f)) else None)
            tn = (hdr if (symbolp(hdr) and (not (hdr is None))) else (head(hdr) if (pairp(hdr) and symbolp(head(hdr)) and (not (head(hdr) is None))) else None))
            acc1 = (acc if (tn is None) else cons(string_downcase(str(tn)), acc))
            acc2 = xa_trm_trait_super_names(tail(tail(f)), acc1)
            return xa_trm_form_triggers(tail(forms), xa_trm_trait_method_names(tail(tail(f)), acc2))
        elif al_truthy(xa_trm_impl_form_p(f)):
            hd = xa_trm_impl_head(f)
            return xa_trm_form_triggers(tail(forms), (acc if (hd is None) else cons(head(hd), cons(tail(hd), acc))))
        else:
            return xa_trm_form_triggers(tail(forms), acc)

# Keep only the lowered impl methods of a name list, the tree-shaking roots a trait call or constrained generic
# can reach through a dispatch site no reachability scan can name.
def xa_trm_impl_roots(names, acc):
    if (names is None):
        return reverse(acc)
    else:
        return xa_trm_impl_roots(tail(names), (cons(head(names), acc) if al_truthy(xa_trm_impl_fn_p(head(names))) else acc))

# Extend a module's explicit `(export ...)` roots with its lowered impl methods, so `--shake` with an export list
# never drops an impl a constrained generic or trait call still selects. A module without an explicit export list
# is left alone: its roots are computed from the public (or user) functions, which already cover the impls.
def xa_trm_keep_impls(mod):
    exps = xa_cmod_xcmexports(mod)
    if (exps is None):
        return mod
    else:
        impls = xa_trm_impl_roots(xa_cmod_xcmfunord(mod), None)
        if (impls is None):
            return mod
        else:
            return xa_cmod_with_v(mod, map_put(tail(tail(tail(mod))), 16, xa_append_fast(exps, impls)))

# Public shake roots of a module plus every lowered impl method it defines, private (`def-`) impls included.
def xa_trm_pub_impl_roots(mod):
    return xa_append_fast(
        xa_shake_collect_pub(xa_cmod_xcmfunord(mod), xa_cmod_xcmlocals(mod), None),
        xa_trm_impl_roots(xa_cmod_xcmfunord(mod), None)
    )

# Check whether a form's head symbol (case-insensitively) matches one of the names in `names`.
def xa_xif_head_in_p(f, names):
    if (pairp(f) and symbolp(head(f))):
        hn = string_downcase(str(head(f)))
        return xa_xif_name_in_p(hn, names)
    else:
        return None

# Linear membership test for a lowercased string in a list of head names.
def xa_xif_name_in_p(hn, names):
    if (names is None):
        return None
    elif al_equal(hn, head(names)):
        return True
    else:
        return xa_xif_name_in_p(hn, tail(names))

# Filter a list of top-level forms down to those whose head symbol appears in `names`.
def xa_xif_pick(forms, names, acc):
    if (forms is None):
        return reverse(acc)
    else:
        return xa_xif_pick(tail(forms), names, (cons(head(forms), acc) if al_truthy(xa_xif_head_in_p(head(forms), names)) else acc))

# Strip refinement predicates from typed parameter specs, keeping only `(param type)` or bare param names for XIF stubs.
def xa_xif_strip_params(ps, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        return xa_xif_strip_params(tail(ps), cons(([head(p), nth(1, p)] if (pairp(p) and pairp(tail(p))) else p), acc))

# Test whether a parameter-list entry is the `&rest` marker, which names no parameter of its own: the spec after
# it (bare `xs` or typed `(xs (list T))`) is the one bound parameter the tail contributes.
def xa_xif_rest_marker_p(p):
    return (symbolp(p) and (al_bool((not (p is None))) and al_equal(string_downcase(str(p)), "&rest")))

# Count the parameters an XIF1 `S` line declares, skipping `&rest` markers so a typed `&rest (xs (list T))` tail
# is counted once, as the definition itself binds it.
def xa_xif_param_count(ps, n):
    if (pairp(ps) is None):
        return n
    elif al_truthy(xa_xif_rest_marker_p(head(ps))):
        return xa_xif_param_count(tail(ps), n)
    else:
        return xa_xif_param_count(tail(ps), (n + 1))

# Test syntactically whether any parameter in `ps` carries a type annotation `(param type ...)`.
def xa_xif_params_typed_p(ps):
    if (pairp(ps) is None):
        return None
    elif pairp(head(ps)):
        return True
    else:
        return xa_xif_params_typed_p(tail(ps))

# True for the head of a Wave-T9B length-indexed typed vector type (`(f64-vec N)` .. `(u8-vec N)`), including
# its `!`-unique spelling. The plain `(vec T N)` form is headed by `vec`, which every caller already treats as
# a parameterized container.
def xa_xif_lenvec_head_p(hs):
    return (
        al_equal(hs, "f64-vec") or
        (
            al_equal(hs, "i64-vec") or
            (
                al_equal(hs, "f32-vec") or
                (
                    al_equal(hs, "i32-vec") or
                    (
                        al_equal(hs, "u8-vec") or
                        (
                            al_equal(hs, "!f64-vec") or
                            (
                                al_equal(hs, "!i64-vec") or
                                (al_equal(hs, "!f32-vec") or (al_equal(hs, "!i32-vec") or al_equal(hs, "!u8-vec")))
                            )
                        )
                    )
                )
            )
        )
    )

# True for a fixed length index inside a type application: a non-negative integer literal, never a refinement
# predicate, so `-> (f64-vec 16)` and `-> (vec i64 4)` survive an XIF1 round trip with their length intact.
def xa_xif_len_index_p(x):
    return (numberp(x) and (al_bool((f64p(x) is None)) and al_bool((x >= 0))))

# Syntactically strip a `(Type (pred ...))` return refinement without validating unknown sibling type names.
# `(or ...)` joins the compound type heads that are never a refinement, so a union return type survives the
# round trip; `(pid M)` needs no entry because its module argument is a bare symbol, and adding one would stop
# a genuine `(pid (not (null result)))` refinement from being stripped. A nested union argument
# (`(list (or i64 str))`, `(pid (or i64 str))`) is a type too: `or` heads both a union and a refinement
# predicate, and only the predicate mentions `result`. A length-indexed `(f64-vec 16)` .. `(u8-vec 16)` is a
# type as well: its argument is a fixed-length integer literal, so it is never read as a refinement, while a
# genuine refinement on such a return (`((f64-vec 16) (pred result))`) still strips to `(f64-vec 16)`.
def xa_xif_strip_ret_ref(rawret, fntpset):
    if (pairp(rawret) and
        al_truthy(xa_proper_list_p(rawret)) and
        pairp(tail(rawret)) and
        (tail(tail(rawret)) is None) and
        pairp(nth(1, rawret)) and
        (xa_xif_len_index_p(nth(1, rawret)) is None)):
        t0 = head(rawret)
        p0 = nth(1, rawret)
        res_is_tp = (al_bool((not (fntpset is None))) and al_bool((not (xa_sb_has_p("result", fntpset) is None))))
        ment_res = (xa_ret_mentions_result_p(p0) if (res_is_tp is None) else None)
        if (symbolp(t0) and
            (al_equal(string_downcase(str(t0)), "values") or
                al_equal(string_downcase(str(t0)), "fn") or
                al_equal(string_downcase(str(t0)), "struct") or
                al_equal(string_downcase(str(t0)), "?") or
                al_equal(string_downcase(str(t0)), "or") or
                al_equal(string_downcase(str(t0)), "tuple") or
                al_equal(string_downcase(str(t0)), "future"))):
            return rawret
        elif al_truthy(xa_xif_union_type_arg_p(p0, ment_res)):
            return rawret
        elif (al_truthy(ment_res) or al_truthy(xa_ret_pred_head_p(p0))):
            return t0
        else:
            return rawret
    else:
        return rawret

# True when the second item of a 2-element return spec is a closed union type argument rather than a
# refinement predicate, so `-> (list (or i64 str))` keeps its element type through an XIF1 stub.
def xa_xif_union_type_arg_p(p0, ment_res):
    return (
        al_bool((ment_res is None)) and
        (pairp(p0) and (symbolp(head(p0)) and al_equal(string_downcase(str(head(p0))), "or")))
    )

# Build an AVL set of lowercase type-parameter names from a generic function header tail, skipping `!e` effect
# vars and reading the bare parameter out of a Wave-T9C constrained pair `(a Ord ...)`.
def xa_xif_hdr_tpset(ps, acc):
    if (pairp(ps) is None):
        return acc
    else:
        p = xa_trm_hdr_tp(head(ps))
        if (symbolp(p) and (xa_sym_bang_p(p) is None)):
            return xa_xif_hdr_tpset(tail(ps), xa_avl_put(string_downcase(str(p)), True, acc))
        else:
            return xa_xif_hdr_tpset(tail(ps), acc)

# Test whether a generic function header tail declares any `!e` effect variable (a constrained `(a Ord)` pair
# never is one: effect parameters carry no trait constraints).
def xa_xif_hdr_has_effvar_p(ps):
    if (pairp(ps) is None):
        return None
    elif al_truthy(xa_sym_bang_p(xa_trm_hdr_tp(head(ps)))):
        return True
    else:
        return xa_xif_hdr_has_effvar_p(tail(ps))

# Test whether a raw type worklist contains any effect-annotated `(fn (arg...) ret !caps)` form.
def xa_xif_raw_has_fn_eff_p(stk):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if (pairp(x) and
            symbolp(head(x)) and
            al_equal(string_downcase(str(head(x))), "fn") and
            pairp(tail(x)) and
            pairp(tail(tail(x))) and
            pairp(tail(tail(tail(x)))) and
            al_truthy((
                lambda ef:
                    al_or(xa_sym_bang_p(ef), lambda: (xa_sym_bang_p(head(ef)) if pairp(ef) else None))
            )(nth(3, x)))):
            return True
        elif pairp(x):
            return xa_xif_raw_has_fn_eff_p(cons(head(x), cons(tail(x), rem)))
        else:
            return xa_xif_raw_has_fn_eff_p(rem)

# Map backslash, LF, and CR to single-line XIF1 escapes so S-expression payloads never break line framing.
def xa_xif_esc_line_rep(c):
    if al_equal(c, 92):
        return "\\\\"
    elif al_equal(c, 10):
        return "\\n"
    elif al_equal(c, 13):
        return "\\r"
    else:
        return None

# Iteratively escape backslash, LF, and CR bytes in a formatted XIF1 line payload.
def xa_xif_esc_line_loop(s, i, n, start, acc):
    if (i >= n):
        return xa_join_rev(cons(al_sub(s, start, n), acc))
    else:
        r = xa_xif_esc_line_rep(al_at(s, i))
        if (r is None):
            return xa_xif_esc_line_loop(s, (i + 1), n, start, acc)
        else:
            return xa_xif_esc_line_loop(s, (i + 1), n, (i + 1), cons(r, cons(al_sub(s, start, i), acc)))

# Escape backslash, LF, and CR in an XIF1 `M` or `S` S-expression payload to preserve single-line framing.
def xa_xif_esc_line(s):
    return xa_xif_esc_line_loop(s, 0, al_len(s), 0, None)

# Return the last element of a non-empty list, or `nil` if empty.
def xa_xif_last_form(xs):
    if (pairp(xs) is None):
        return None
    elif (tail(xs) is None):
        return head(xs)
    else:
        return xa_xif_last_form(tail(xs))

# Build a list of `n` `'any` type symbols for synthesizing an untyped `(values any ...)` XIF1 return stub.
def xa_xif_mk_anys(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_xif_mk_anys((n - 1), cons(sym("any"), acc))

# Explicit-stack tail-recursive walker inferring a static multi-value return count (> 1) from tail expressions, or 1.
def xa_xif_body_mv_count_stk(stk):
    if (stk is None):
        return 1
    else:
        e = head(stk)
        rem = tail(stk)
        if (pairp(e) and symbolp(head(e))):
            hn = string_downcase(str(head(e)))
            args = tail(e)
            if al_equal(hn, "values"):
                n = xa_list_len(args)
                if (n > 1):
                    return n
                else:
                    return xa_xif_body_mv_count_stk(rem)
            elif (al_equal(hn, "progn") or al_equal(hn, "with-arena")):
                laste = xa_xif_last_form(args)
                return xa_xif_body_mv_count_stk((rem if (laste is None) else cons(laste, rem)))
            elif (al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")):
                laste = (xa_xif_last_form(tail(args)) if pairp(tail(args)) else None)
                return xa_xif_body_mv_count_stk((rem if (laste is None) else cons(laste, rem)))
            elif (al_equal(hn, "bind") or al_equal(hn, "mv-let")):
                laste = (
                    xa_xif_last_form(tail(tail(args)))
                    if (pairp(tail(args)) and pairp(tail(tail(args))))
                    else None
                )
                return xa_xif_body_mv_count_stk((rem if (laste is None) else cons(laste, rem)))
            elif al_equal(hn, "if"):
                s1 = (cons(nth(2, args), rem) if pairp(tail(tail(args))) else rem)
                s2 = (cons(nth(1, args), s1) if pairp(tail(args)) else s1)
                return xa_xif_body_mv_count_stk(s2)
            else:
                return xa_xif_body_mv_count_stk(rem)
        else:
            return xa_xif_body_mv_count_stk(rem)

# Infer a static multi-value return count (> 1) from an untyped function body's tail expression, or 1 if scalar/unknown.
def xa_xif_body_mv_count(body):
    e = xa_xif_last_form(body)
    if (e is None):
        return 1
    else:
        return xa_xif_body_mv_count_stk([e])

# Format a typed, generic, unique-annotated, effect-polymorphic, untyped-MV, variadic, or generated function definition as an `S <name> <arity> <stub>` XIF1 line
# without validating types against incomplete single-file `stypes` (full validation runs during compilation with all sibling metas).
# A `&rest` definition always gets a line, typed or not: its `&rest` marker is the only record a sibling unit
# has that the call `(g 10 20)` has to pack its extra arguments into the one rest slot of the compiled arity.
# A Wave-T9C constrained header `(f (a Ord) !e)` is published with its constraints stripped (`(f a !e)`): the
# stub carries the parameter and return types a caller needs, while the trait obligations are checked where the
# generic is defined, and the interface stays the plain symbol-tail header the linker validates.
def xa_xif_sig_line(f, stypes, isgen):
    hdr = nth(1, f)
    isgenfn = pairp(hdr)
    hdn = xa_def_hdr_name(hdr)
    sthdr = xa_trm_hdr_bare(hdr)
    fname = (string_downcase(str(hdn)) if symbolp(hdn) else string_downcase(str(hdr)))
    fntpset = (xa_xif_hdr_tpset(tail(hdr), None) if al_truthy(isgenfn) else None)
    params = nth(2, f)
    sig = xa_split_defun_sig(tail(tail(tail(f))))
    hasret = head(sig)
    rawret = (xa_xif_strip_ret_ref(nth(1, sig), fntpset) if al_truthy(hasret) else None)
    hascap = nth(2, sig)
    rawcap = nth(3, sig)
    mv_cnt = (1 if al_truthy(hasret) else xa_xif_body_mv_count(nth(4, sig)))
    if (al_truthy(isgen) or
        al_truthy(isgenfn) or
        al_truthy(hasret) or
        al_truthy(xa_xif_params_typed_p(params)) or
        (xa_rest_marker_idx(params, 0) >= 0)):
        sp = xa_xif_strip_params(params, None)
        pts = xa_xif_param_raw_types(sp, None)
        rawtypes = (cons(rawret, pts) if al_truthy(hasret) else pts)
        keep_cap = (
            al_or(
                (xa_xif_hdr_has_effvar_p(tail(hdr)) if al_truthy(isgenfn) else None),
                lambda: xa_xif_raw_has_fn_eff_p(rawtypes)
            )
            if al_truthy(hascap)
            else None
        )
        stub = ([sym("def"), sthdr, sp, sym("->"), rawret, rawcap, None] if (al_truthy(hasret) and al_truthy(keep_cap)) else ([sym("def"), sthdr, sp, sym("->"), rawret, None] if al_truthy(hasret) else ([sym("def"), sthdr, sp, sym("->"), cons(sym("values"), xa_xif_mk_anys(mv_cnt, None)), rawcap, None] if ((mv_cnt > 1) and al_truthy(keep_cap)) else ([sym("def"), sthdr, sp, sym("->"), cons(sym("values"), xa_xif_mk_anys(mv_cnt, None)), None] if (mv_cnt > 1) else ([sym("def"), sthdr, sp, rawcap, None] if al_truthy(keep_cap) else [sym("def"), sthdr, sp, None])))))
        return xa_cat5(
            "S ",
            xa_xao_esc(fname),
            " ",
            str(xa_xif_param_count(params, 0)),
            (" " + xa_xif_esc_line(xa_std_format_sexp(stub)) + "\n")
        )
    elif (mv_cnt > 1):
        sp = xa_xif_strip_params(params, None)
        stub = [sym("def"), sthdr, sp, sym("->"), cons(sym("values"), xa_xif_mk_anys(mv_cnt, None)), None]
        return xa_cat5(
            "S ",
            xa_xao_esc(fname),
            " ",
            str(xa_xif_param_count(params, 0)),
            (" " + xa_xif_esc_line(xa_std_format_sexp(stub)) + "\n")
        )
    else:
        return None

# Emit deduplicated `S` signature lines for a list of function definitions into an XIF1 accumulator, recording every
# seen name (even untyped) so later redefinitions shadow earlier typed signatures; a malformed (dotted or too-short)
# definition is skipped here so the unit's own compile reports it with the frontend diagnostic.
def xa_xif_sig_lines(defs, stypes, isgen, seen, acc):
    if (defs is None):
        return cons(acc, seen)
    elif (xa_xif_def_shape_ok_p(head(defs)) is None):
        return xa_xif_sig_lines(tail(defs), stypes, isgen, seen, acc)
    else:
        f = head(defs)
        nm = string_downcase(str(xa_def_hdr_name(nth(1, f))))
        if al_truthy(xa_sb_get(nm, seen)):
            return xa_xif_sig_lines(tail(defs), stypes, isgen, seen, acc)
        else:
            ln = xa_xif_sig_line(f, stypes, isgen)
            seen1 = xa_sb_put(nm, True, seen)
            if (ln is None):
                return xa_xif_sig_lines(tail(defs), stypes, isgen, seen1, acc)
            else:
                return xa_xif_sig_lines(tail(defs), stypes, isgen, seen1, cons(ln, acc))

# Tests that a `def`/`defun` form is a proper list with a header, a proper parameter list (`()` included), and a body
# tail, the only shape `xa-xif-sig-line` can stub without walking a dotted list or a bare-symbol parameter list.
def xa_xif_def_shape_ok_p(f):
    return (
        ((xa_proper_list_p(nth(2, f)) if pairp(tail(tail(f))) else None) if pairp(tail(f)) else None)
        if al_truthy(xa_proper_list_p(f))
        else None
    )

# Collect all lowercase constructor names from an expanded `__xa_data_meta` variant descriptor list.
def xa_xif_variant_names(vmeta, acc):
    if (vmeta is None):
        return acc
    else:
        return xa_xif_variant_names(tail(vmeta), cons(string_downcase(str(head(head(vmeta)))), acc))

# Collect type and variant trigger names from `__xa_struct_meta`/`__xa_data_meta` forms for XIF1 `T` lines.
def xa_xif_meta_triggers(metas, acc):
    if (metas is None):
        return acc
    else:
        m = head(metas)
        if (al_equal(head(m), sym("__xa_mod_meta")) or al_equal(head(m), sym("__xa_data_base"))):
            return xa_xif_meta_triggers(tail(metas), acc)
        elif al_equal(head(m), sym("__xa_data_meta")):
            return xa_xif_meta_triggers(tail(metas), xa_xif_variant_names(nth(3, m), cons(string_downcase(str(nth(1, m))), acc)))
        else:
            return xa_xif_meta_triggers(tail(metas), cons(string_downcase(str(nth(1, m))), acc))

# Collect generated function names (constructors, accessors, predicates) as XIF1 `T` trigger names.
def xa_xif_def_triggers(defs, acc):
    if (defs is None):
        return acc
    else:
        return xa_xif_def_triggers(tail(defs), cons(string_downcase(str(xa_def_hdr_name(nth(1, head(defs))))), acc))

# Collect `mod:<name>` triggers for top-level `(module <name> ...)` blocks so importers pull their metas.
def xa_xif_mod_triggers(forms, seen, acc):
    if (forms is None):
        return cons(seen, acc)
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "module") and
            pairp(tail(f))):
            mp = string_downcase(str(nth(1, f)))
            if (xa_avl_get(mp, seen) is None):
                return xa_xif_mod_triggers(tail(forms), xa_avl_put(mp, True, seen), cons(("mod:" + mp), acc))
            else:
                return xa_xif_mod_triggers(tail(forms), seen, acc)
        else:
            return xa_xif_mod_triggers(tail(forms), seen, acc)

# Derive `mod:<prefix>` triggers from slash-qualified symbol names when definitions were pre-flattened.
def xa_xif_slash_mod_triggers(names, seen, acc):
    if (names is None):
        return acc
    else:
        nm = head(names)
        sl = string_find(nm, "/", 0)
        if ((sl > 0) and (xa_avl_get(al_sub(nm, 0, sl), seen) is None)):
            mp = al_sub(nm, 0, sl)
            return xa_xif_slash_mod_triggers(tail(names), xa_avl_put(mp, True, seen), cons(("mod:" + mp), acc))
        else:
            return xa_xif_slash_mod_triggers(tail(names), seen, acc)

# Format expanded struct/data metadata forms as `M <meta>` XIF1 lines.
def xa_xif_meta_lines(metas, acc):
    if (metas is None):
        return acc
    else:
        return xa_xif_meta_lines(tail(metas), cons(("M " + xa_xif_esc_line(xa_std_format_sexp(head(metas))) + "\n"), acc))

# Prepend space-separated escaped trigger names onto an accumulator for building the XIF1 `T` line.
def xa_xif_join_names(ns: XaCompStrList, acc: XaCompStrList) -> XaCompStrList:
    if (ns is None):
        return acc
    else:
        return xa_xif_join_names(tail(ns), cons((" " + xa_xao_esc(head(ns))), acc))

# Strip function bodies across top-level forms and nested `module` blocks to accelerate module expansion during XIF extraction;
# a dotted form list keeps its tail so the module expander reports the malformed `module` form itself.
def xa_xif_strip_forms(forms, acc):
    if (forms is None):
        return reverse(acc)
    elif (pairp(forms) is None):
        return xa_rev_prepend(acc, forms)
    else:
        return xa_xif_strip_forms(tail(forms), cons(xa_xif_strip_def(head(forms)), acc))

# Replace a `def`/`defun` body with `nil` while preserving its parameter list, return-type arrow, and capability clause for fast XIF extraction.
def xa_xif_strip_def(f):
    if (pairp(f) and symbolp(head(f))):
        hn = string_downcase(str(head(f)))
        if (al_equal(hn, "def") or al_equal(hn, "defun")):
            if (pairp(tail(f)) and pairp(tail(tail(f))) and pairp(tail(tail(tail(f))))):
                tail_2 = tail(tail(tail(f)))
                sig = xa_split_defun_sig(tail_2)
                if (al_truthy(head(sig)) and al_truthy(nth(2, sig))):
                    return [head(f), nth(1, f), nth(2, f), sym("->"), nth(1, sig), nth(3, sig), None]
                elif al_truthy(head(sig)):
                    return [head(f), nth(1, f), nth(2, f), sym("->"), nth(1, sig), None]
                elif al_truthy(nth(2, sig)):
                    return [head(f), nth(1, f), nth(2, f), nth(3, sig), None]
                else:
                    return [head(f), nth(1, f), nth(2, f), None]
            else:
                return f
        elif (al_equal(hn, "module") and pairp(tail(f))):
            return cons(head(f), cons(nth(1, f), xa_xif_strip_forms(tail(tail(f)), None)))
        elif (al_equal(hn, "impl") and pairp(tail(f))):
            return cons(head(f), cons(nth(1, f), xa_xif_strip_forms(tail(tail(f)), None)))
        else:
            return f
    else:
        return f

# Derive a module's `XIF1` cross-module interface (triggers, struct/data/type metas, and typed/unique signature stubs) for incremental XAO linking.
# !caps: !jit
def xa_xao_iface(forms0):
    return xa_xao_iface_core(forms0, None, None, True, None)

# Interface phase 2: re-derive the interface with the sibling `(xif-meta ...)` items (`extforms` = `(items)`) the
# unit's own compile will see, so its struct/data metas use cross-unit aliases, type names and the linker's ADT
# tag-base pins exactly as compiled. Pins alone (no sibling metas) repeat the isolated, provisional derivation.
# !caps: !jit
def xa_xao_iface_with(forms0, extforms):
    _shape = (
        True
        if ((extforms is None) or (pairp(extforms) and (tail(extforms) is None)))
        else raise_err("Malformed XAO extforms")
    )
    items = (head(extforms) if pairp(extforms) else None)
    _ok = xa_xao_chk_ifitems(items)
    ifm = xa_xif_pick_item_metas(items, None)
    return xa_xao_iface_core(forms0, ifm, xa_xif_pick_dbase_pins(items, None), al_bool((ifm is None)), None)

# Module-expands a module-using unit's body-stripped forms for its interface, after the whole-program frontend scan
# (`xa-fe-scan-forms-opts`) so a malformed form such as `(def f x -> i64 1)` inside a module gets the whole-program
# diagnostic instead of reaching (and crashing) the module rewriter, which trusts the shapes that scan enforces.
def xa_xif_expand_mod_forms(forms0, ifm, partial):
    _fe = xa_fe_scan_forms_opts(forms0, None)
    return xa_expand_modules_if_opt(xa_xif_strip_forms(forms0, None), ifm, partial)

# Collects all lowercased symbol names appearing inside a raw type expression tree into an AVL set.
def xa_xif_collect_type_syms(stk, acc):
    if (stk is None):
        return acc
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            return xa_xif_collect_type_syms(rem, (acc if (x is None) else xa_avl_put(string_downcase(str(x)), True, acc)))
        elif pairp(x):
            return xa_xif_collect_type_syms(cons(head(x), cons(tail(x), rem)), acc)
        else:
            return xa_xif_collect_type_syms(rem, acc)

# Collects all type symbol names referenced in parameter or return annotations of exported `udefs` so opaque private structs/ADTs stay typecheckable.
def xa_xif_udefs_sig_types(defs, acc):
    if (defs is None):
        return acc
    else:
        f = head(defs)
        if al_truthy(xa_xif_def_shape_ok_p(f)):
            return xa_xif_udefs_sig_types(tail(defs), xa_xif_collect_type_syms(xa_xif_stub_raw_types(f), acc))
        else:
            return xa_xif_udefs_sig_types(tail(defs), acc)

# Shared interface derivation; `ifm` (sibling metas, or nil in isolation) seeds alias expansion and the struct table,
# and `pins` (linker `__xa_data_base` forms) fix the tag bases of the unit's own `data` declarations.
# !caps: !jit
def xa_xao_iface_core(forms0, ifm, pins, partial, xme_p):
    tp0 = (xa_mod_xao_privmeta(forms0) if al_truthy(xme_p) else cons(forms0, None))
    forms0b = head(tp0)
    _pgchk = xa_umac_chk_progn_defmacro_loop(xa_umac_tag_forms(forms0b, None, None))
    has_mac = xa_umac_has_defmacro_p(forms0b)
    has_mod = (None if al_truthy(has_mac) else xa_mod_has_forms_p(forms0b))
    mforms0 = (xa_expand_program_if(forms0b, ifm) if al_truthy(has_mac) else (xa_xif_expand_mod_forms(forms0b, ifm, partial) if al_truthy(has_mod) else forms0b))
    uif = (
        xa_mod_unit_iface(forms0b, ifm)
        if al_truthy(xa_mod_has_forms_p(forms0b))
        else cons(None, None)
    )
    mod_metas = head(uif)
    privmap = (
        tail(uif)
        if (tail(tp0) is None)
        else xa_mod_priv_union(xa_avl_keys_stk([tail(tp0)], None), tail(tp0), tail(uif))
    )
    tares = xa_ta_xif_expand_if(mforms0, ifm)
    mforms = head(tares)
    tmetas = tail(tares)
    sd0 = xa_xif_pick(mforms, ["struct", "defstruct", "data"], None)
    sd = (sd0 if al_truthy(has_mac) else xa_norm_vec_lits(sd0))
    init = (xa_avl_put("__xif_partial_fields", True, None) if al_truthy(partial) else None)
    seed = xa_mac_seed_metas(xa_append_fast(ifm, pins), init, None)
    alltp = tail(xa_avl_get("__all_tparams", seed))
    stbl = xa_mac_collect_bodies(sd, xa_mac_collect_hdrs(sd, seed, alltp))
    exp = xa_mac_expand_top_loop(sd, stbl, cons(1, None), None)
    sdmetas = xa_xif_pick(exp, ["__xa_struct_meta", "__xa_data_meta"], None)
    mod1 = xa_scan_pre_metas(sdmetas, xa_cmod_new())
    tt = xa_cmod_typtbl(mod1)
    stypes = (None if (tt is None) else head(tail(tt)))
    gdefs0 = xa_xif_pick(exp, ["defun"], None)
    _rsv = xa_xao_chk_reserved_defs(xa_append_fast(mforms, gdefs0))
    gpub = xa_mod_filter_pub_defs(gdefs0, privmap, None, None)
    gdefs = head(gpub)
    gpub_set = tail(gpub)
    gpub_keys = (None if (privmap is None) else xa_avl_keys_stk([gpub_set], None))
    udefs0 = xa_xif_pick(mforms, ["def", "defun"], None)
    impl_defs0 = xa_xif_pick(xa_trm_lower_impls(mforms, None), ["def", "defun"], None)
    impl_defs = (
        impl_defs0
        if (privmap is None)
        else head(xa_mod_filter_pub_defs(impl_defs0, privmap, None, None))
    )
    udefs = (udefs0 if (impl_defs is None) else xa_append_fast(udefs0, impl_defs))
    sig_types = (None if (privmap is None) else xa_xif_udefs_sig_types(udefs, None))
    pub_metas = xa_mod_filter_pub_metas(
        xa_append_fast(tmetas, sdmetas),
        privmap,
        gpub_set,
        gpub_keys,
        sig_types,
        None
    )
    metas = xa_append_fast(
        mod_metas,
        xa_append_fast(pub_metas, xa_xif_pub_trait_metas(xa_tr_metas(mforms), privmap, sig_types, None))
    )
    r1 = xa_xif_sig_lines(reverse(udefs), stypes, None, None, None)
    r2 = xa_xif_sig_lines(reverse(gdefs), stypes, True, tail(r1), head(r1))
    trigs0 = xa_trm_form_triggers(mforms, xa_xif_def_triggers(gdefs, xa_xif_meta_triggers(pub_metas, None)))
    mtrig = xa_xif_mod_triggers(forms0b, None, trigs0)
    trigs = xa_xif_slash_mod_triggers(trigs0, head(mtrig), tail(mtrig))
    tline = xa_join_rev(cons("\n", xa_xif_join_names(trigs, ["T"])))
    mlines = xa_xif_meta_lines(metas, None)
    return xa_join_rev(xa_rev_prepend(reverse(head(r2)), xa_rev_prepend(reverse(mlines), [tline, "XIF1\n"])))

# Interface items handed to xa-compile-xao: (xif-meta <meta>) / (xif-sig "<name>" <arity> <stub>)
# Check whether a parsed XIF interface item tuple has head tag `kind` (`xif-meta` or `xif-sig`).
def xa_xif_item_kind_p(it, kind):
    return (pairp(it) and (symbolp(head(it)) and al_equal(string_downcase(str(head(it))), kind)))

# Extract the list of raw `__xa_struct_meta`/`__xa_data_meta`/`__xa_type_meta` forms from XIF interface items (the
# linker's `__xa_data_base` tag pins are left to `xa-xif-pick-dbase-pins`).
def xa_xif_pick_item_metas(items, acc):
    if (items is None):
        return reverse(acc)
    else:
        it = head(items)
        return xa_xif_pick_item_metas(tail(items), (
            cons(nth(1, it), acc)
            if (al_truthy(xa_xif_item_kind_p(it, "xif-meta")) and (not al_truthy(xa_xif_dbase_pin_item_p(it))))
            else acc
        ))

# Check whether an interface item is a linker `(xif-meta (__xa_data_base ...))` ADT tag-base pin.
def xa_xif_dbase_pin_item_p(it):
    m = nth(1, it)
    return (pairp(m) and (symbolp(head(m)) and al_equal(string_downcase(str(head(m))), "__xa_data_base")))

# Extract the `(__xa_data_base "name" base)` pins the linker computed so this unit's own `data` declarations take the
# same tag bases as in a whole-program build of the manifest.
def xa_xif_pick_dbase_pins(items, acc):
    if (items is None):
        return reverse(acc)
    else:
        it = head(items)
        return xa_xif_pick_dbase_pins(tail(items), (
            cons(nth(1, it), acc)
            if (al_truthy(xa_xif_item_kind_p(it, "xif-meta")) and al_truthy(xa_xif_dbase_pin_item_p(it)))
            else acc
        ))

# Record an external function's unique-parameter bitmask under `?xu <name>` in the module's globals map.
def xa_xif_record_xu(name, pu, mod):
    umask = xa_xao_pu_mask(pu, 0, 0)
    if (umask > 0):
        k = (" ?xu " + string_downcase(name))
        nglobs = xa_sb_put(k, umask, xa_cmod_xcmglobs(mod))
        return xa_cmod_upd(mod, _globs, nglobs)
    else:
        return mod

# Check whether any raw type expression in worklist `stk` uses a parameterized container or generic type.
# A Wave-T9B length-indexed vector (`(f64-vec 16)` .. `(u8-vec 16)`, and their `!`-unique spellings) counts:
# its fixed length is part of the signature a sibling unit must see, so the raw form has to be recorded.
# `(vec T N)` needs no entry of its own, as `vec` is already a parameterized head.
def xa_xif_raw_has_param_p(stk, stypes):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if (pairp(x) and symbolp(head(x)) and pairp(tail(x))):
            hs = string_downcase(str(head(x)))
            if (al_equal(hs, "vec") or
                al_equal(hs, "!vec") or
                al_equal(hs, "list") or
                al_equal(hs, "pvec") or
                al_equal(hs, "map") or
                al_equal(hs, "!map") or
                al_equal(hs, "pair") or
                al_equal(hs, "slice") or
                al_equal(hs, "fn") or
                al_equal(hs, "?") or
                al_equal(hs, "tuple") or
                al_equal(hs, "future") or
                al_equal(hs, "values")):
                return True
            elif al_truthy(xa_xif_lenvec_head_p(hs)):
                return True
            elif al_equal(hs, "struct"):
                return xa_xif_raw_has_param_p(rem, stypes)
            else:
                tm = (None if (stypes is None) else xa_sb_get_val((" ?typmeta:" + hs), stypes))
                if ((not (tm is None)) and (nth(0, tm) > 0)):
                    return True
                else:
                    return xa_xif_raw_has_param_p(xa_rev_prepend(tail(x), rem), stypes)
        elif pairp(x):
            return xa_xif_raw_has_param_p(cons(head(x), cons(tail(x), rem)), stypes)
        else:
            return xa_xif_raw_has_param_p(rem, stypes)

# Record a cross-module function's raw parameterized signature under ` ?gfn:<fname>` and optional ` ?gfntp:<fname>` (enabling ` ?has_gen` when needed).
def xa_xif_record_gfn(fname, rawptypes, rawret, hasret, fntps, need_gen, mod):
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    st0 = (None if (tt is None) else head(tail(tt)))
    st1 = (
        xa_sb_put(" ?has_gen", True, st0)
        if ((al_truthy(need_gen) or (not (fntps is None))) and
            ((st0 is None) or (xa_sb_get(" ?has_gen", st0) is None)))
        else st0
    )
    if ((st1 is None) or (xa_sb_get(" ?has_gen", st1) is None)):
        return mod
    else:
        st2 = xa_sb_put((" ?gfn:" + fname), cons(rawptypes, (rawret if al_truthy(hasret) else None)), st1)
        st3 = (st2 if (fntps is None) else xa_sb_put((" ?gfntp:" + fname), fntps, st2))
        return xa_cmod_set_typtbl(mod, [ft, st3])

# Check whether a raw type expression in a sibling XIF stub references only types known to `stypes` or `fntpset`
# (strictly: an unknown bare name is not assumed to be a struct).
def xa_xif_type_known_p(rawt, stypes, fntpset):
    return xa_is_type_expr_loop([cons(rawt, None)], stypes, True, fntpset, True, True)

# Fails closed when a sibling XIF stub type is unknown to this unit (its own and every pulled sibling's
# struct/data/alias metas are in `stypes` by now), instead of silently erasing it to `any` or misreading
# an alias name as a struct.
def xa_xif_chk_known_type(rawt, stypes, fntpset, name):
    if al_truthy(xa_xif_type_known_p(rawt, stypes, fntpset)):
        return True
    else:
        raise RuntimeError(("Link error: interface of " + (name + (" references unknown type " + xa_std_format_sexp(rawt)))))

# Checks every typed parameter of a sibling XIF stub with `xa-xif-chk-known-type`; a string-spelled type
# (`(v "!vec")`) is kept only for the uniqueness mask and drops to an untyped parameter, as before.
def xa_xif_sanitize_params(ps, stypes, fntpset, name, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        if ((pairp(p) and pairp(tail(p))) is None):
            return xa_xif_sanitize_params(tail(ps), stypes, fntpset, name, cons(p, acc))
        elif stringp(nth(1, p)):
            return xa_xif_sanitize_params(tail(ps), stypes, fntpset, name, cons(head(p), acc))
        else:
            _ok = xa_xif_chk_known_type(nth(1, p), stypes, fntpset, name)
            return xa_xif_sanitize_params(tail(ps), stypes, fntpset, name, cons(p, acc))

# Register a sibling module's `xif-sig` stub (expanding any seeded `__xa_type_meta` aliases first) into the current module.
def xa_xif_apply_sig_if(name, stub0, ifm, mod):
    stub = (
        stub0
        if (ifm is None)
        else (lambda ex: (head(ex) if pairp(ex) else stub0))(xa_expand_type_aliases_if([stub0], ifm))
    )
    tt0 = xa_cmod_typtbl(mod)
    stypes = (None if (tt0 is None) else head(tail(tt0)))
    hdr = (nth(1, stub) if pairp(tail(stub)) else None)
    isgenfn = pairp(hdr)
    hinfo = (xa_parse_fn_hdr(hdr, "Function error") if al_truthy(isgenfn) else None)
    fntps = (nth(2, hinfo) if al_truthy(isgenfn) else None)
    fneff = (nth(3, hinfo) if al_truthy(isgenfn) else None)
    fntpset = (None if (fntps is None) else xa_str_list_to_avl(fntps, None))
    effset = (None if (fneff is None) else xa_str_list_to_avl(fneff, None))
    rawparams = nth(2, stub)
    pu = xa_parse_param_uniques(rawparams, None, None)
    params = xa_xif_sanitize_params(rawparams, stypes, fntpset, name, None)
    pr = xa_parse_typed_params_tp(params, stypes, fntpset, None, None, None, None, None)
    sig = xa_split_defun_sig(tail(tail(tail(stub))))
    rawret0 = (
        head(xa_split_ret_refinement_tp(nth(1, sig), stypes, True, fntpset))
        if al_truthy(head(sig))
        else None
    )
    ret_ok = (
        (xa_xif_chk_known_type(rawret0, stypes, fntpset, name) if (not stringp(rawret0)) else None)
        if al_truthy(head(sig))
        else None
    )
    rawret = (rawret0 if al_truthy(ret_ok) else None)
    rtype = (xa_norm_type_val_in(rawret, stypes, True, fntpset, True) if al_truthy(ret_ok) else 0)
    runiq = (
        xa_type_unique_base(rawret0)
        if (al_truthy(head(sig)) and al_truthy(xa_type_is_unique_p(rawret0)))
        else None
    )
    sname = (str(head(hdr)) if al_truthy(isgenfn) else (str(hdr) if symbolp(hdr) else name))
    rawptypes = nth(4, pr)
    _effok = xa_validate_fn_type_effs((cons(rawret, rawptypes) if al_truthy(ret_ok) else rawptypes), effset)
    cres = (xa_parse_fn_cap_spec_in(nth(3, sig), effset) if al_truthy(nth(2, sig)) else None)
    fneffdecl = (None if (cres is None) else nth(1, cres))
    need_gen = (
        isgenfn
        if al_truthy(isgenfn)
        else (
            True
            if (not (fneff is None))
            else (
                True
                if (not (fneffdecl is None))
                else xa_xif_raw_has_param_p((cons(rawret, rawptypes) if al_truthy(ret_ok) else rawptypes), stypes)
            )
        )
    )
    mod1 = xa_xif_record_xu(name, head(pu), xa_scan_record_fnmeta(sname, cons(tail(pu), head(pu)), runiq, None, mod))
    mod2 = xa_xif_put_extft(name, nth(1, pr), rtype, nth(2, pr), mod1)
    mod3 = (
        mod2
        if al_equal(sname, name)
        else xa_xif_put_extft(sname, nth(1, pr), rtype, nth(2, pr), mod2)
    )
    mod4 = xa_xif_record_gfn(name, rawptypes, rawret, ret_ok, fntps, need_gen, mod3)
    mod5 = (
        mod4
        if al_equal(sname, name)
        else xa_xif_record_gfn(sname, rawptypes, rawret, ret_ok, fntps, need_gen, mod4)
    )
    mod6 = xa_scan_record_fneff(name, fneff, fneffdecl, mod5)
    ridx = xa_rest_marker_idx(rawparams, 0)
    mod7 = (mod6 if (ridx < 0) else xa_xif_record_rest(name, ridx, mod6))
    if al_equal(sname, name):
        return mod7
    else:
        mod8 = xa_scan_record_fneff(sname, fneff, fneffdecl, mod7)
        if (ridx < 0):
            return mod8
        else:
            return xa_xif_record_rest(sname, ridx, mod8)

# Record an imported sibling's `&rest` arity under `" ?rest:<name>"` and queue the name in `" ?rest_ext"`,
# the list `xa-rstl-lower-cmod` reads so a cross-unit variadic call packs exactly like a same-file one.
def xa_xif_record_rest(name, ridx, mod):
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    st = (None if (tt is None) else head(tail(tt)))
    st1 = xa_sb_put((" ?rest:" + name), ridx, st)
    return xa_cmod_set_typtbl(
        mod,
        [ft, xa_sb_put(" ?rest_ext", cons(name, xa_sb_get_val(" ?rest_ext", st1)), st1)]
    )

# Append an external function's `(ptypes . rtype)` signature to the `?extft` entry of the module's type table.
def xa_xif_put_extft(name, ptypes, rtype, hastyp, mod):
    if (al_truthy(hastyp) or (not al_equal(rtype, 0))):
        tt = xa_cmod_typtbl(mod)
        ft = (None if (tt is None) else head(tt))
        st = (None if (tt is None) else head(tail(tt)))
        old = (lambda h: (None if (h is None) else tail(h)))(xa_sb_get(" ?extft", st))
        return xa_cmod_set_typtbl(mod, [ft, xa_sb_put(" ?extft", cons(cons(name, cons(ptypes, rtype)), old), st)])
    else:
        return mod

# Tail-recursive worker applying all `xif-sig` items with seeded sibling `ifm` type-alias metadata, and marking every
# `xif-ustd` name (a sibling's user definition of a stdlib function) ` ?user_std:` like a same-unit override (U4).
def xa_xif_apply_sigs_loop(items, ifm, mod):
    if (items is None):
        return mod
    else:
        it = head(items)
        if al_truthy(xa_xif_item_kind_p(it, "xif-sig")):
            return xa_xif_apply_sigs_loop(tail(items), ifm, xa_xif_apply_sig_if(nth(1, it), nth(3, it), ifm, mod))
        elif al_truthy(xa_xif_item_kind_p(it, "xif-ustd")):
            return xa_xif_apply_sigs_loop(tail(items), ifm, xa_scan_pre_mark_user_std(nth(1, it), mod))
        else:
            return xa_xif_apply_sigs_loop(tail(items), ifm, mod)

# Raw parameter and return type expressions of an (alias-expanded) `xif-sig` stub, skipping string-spelled types.
def xa_xif_stub_raw_types(stub):
    ps = (nth(2, stub) if pairp(tail(tail(stub))) else None)
    sig = xa_split_defun_sig((tail(tail(tail(stub))) if pairp(tail(tail(stub))) else None))
    pts = xa_xif_param_raw_types(ps, None)
    if (al_truthy(head(sig)) and (not stringp(nth(1, sig)))):
        return cons(nth(1, sig), pts)
    else:
        return pts

# Collects the declared raw types of a stub parameter list (non-string annotations only).
def xa_xif_param_raw_types(ps, acc):
    if (pairp(ps) is None):
        return acc
    elif (pairp(head(ps)) and pairp(tail(head(ps))) and (not stringp(nth(1, head(ps))))):
        return xa_xif_param_raw_types(tail(ps), cons(nth(1, head(ps)), acc))
    else:
        return xa_xif_param_raw_types(tail(ps), acc)

# Tests whether any sibling `xif-sig` stub is generic or uses a parameterized type known from the sibling metas, i.e.
# whether applying the stubs will turn on Wave-2 (`" ?has_gen"`).
def xa_xif_sigs_need_gen_p(items, ifm, stypes):
    if (items is None):
        return None
    else:
        it = head(items)
        if al_truthy(xa_xif_item_kind_p(it, "xif-sig")):
            stub0 = nth(3, it)
            stub = (
                stub0
                if (ifm is None)
                else (lambda ex: (head(ex) if pairp(ex) else stub0))(xa_expand_type_aliases_if([stub0], ifm))
            )
            hdr = (nth(1, stub) if pairp(tail(stub)) else None)
            if (pairp(hdr) or al_truthy(xa_xif_raw_has_param_p(xa_xif_stub_raw_types(stub), stypes))):
                return True
            else:
                return xa_xif_sigs_need_gen_p(tail(items), ifm, stypes)
        else:
            return xa_xif_sigs_need_gen_p(tail(items), ifm, stypes)

# Stubs are applied after the unit's own scan, but a generic/parameterized sibling stub must turn on `" ?has_gen"`
# BEFORE it, so own functions record their raw `" ?gfn:"` signatures (and explicit `-> any` stays `any`).
def xa_xif_pre_mark_gen(items, ifm, mod):
    tt = xa_cmod_typtbl(mod)
    st = (None if (tt is None) else head(tail(tt)))
    if ((not (st is None)) and al_truthy(xa_sb_has_p(" ?has_gen", st))):
        return mod
    elif al_truthy(xa_xif_sigs_need_gen_p(items, ifm, st)):
        return xa_scan_pre_mark_gen(mod)
    else:
        return mod

# Expand built-in macros (`struct`/`data`/type aliases) against sibling metas and the linker's ADT tag-base pins,
# localize module-private generated struct/data helpers, enforce reserved stdlib names on expanded defs (unless
# compiling `std_`), resolve caller and sibling aliases for Wave-2 pre-marking, and scan.
def xa_xif_scan_unit(forms, objid, items, ifm, privmap, mod):
    _pchk = xa_check_pure_syntax(forms)
    _nchk = xa_mod_chk_nested_modimp(forms)
    mforms = (xa_expand_modules_if(forms, ifm) if al_truthy(xa_mod_has_forms_p(forms)) else forms)
    xforms0 = xa_expand_macros_seeded(mforms, xa_append_fast(ifm, xa_xif_pick_dbase_pins(items, None)))
    xforms = xa_mod_localize_priv_defs(xforms0, privmap, None)
    _rsv = (True if al_equal(objid, "std_") else xa_xao_chk_reserved_defs(xforms))
    alias_metas = xa_append_fast(ifm, xa_ta_own_metas(mforms, ifm))
    __th_1 = mod
    __th_2 = xa_scan_pre_metas(ifm, __th_1)
    __th_3 = xa_xif_pre_mark_gen(items, alias_metas, __th_2)
    __th_4 = xa_scan_pre_metas(xforms, __th_3)
    __th_5 = xa_scan_top_raw(xforms, __th_4)
    return xa_xif_apply_sigs_loop(items, alias_metas, __th_5)

# Check whether an ASCII byte is horizontal whitespace (space, tab, or CR) for manifest parsing.
def xa_uxd_ws_p(ch: int) -> bool:
    return (al_equal(ch, 32) or (al_equal(ch, 9) or al_equal(ch, 13)))

# Advance an index past leading horizontal whitespace in a daemon manifest line.
def xa_uxd_skip_ws_l(s: str, i: int, end: int) -> int:
    if (i >= end):
        return i
    elif al_truthy(xa_uxd_ws_p(al_at(s, i))):
        return xa_uxd_skip_ws_l(s, (i + 1), end)
    else:
        return i

# Trim trailing horizontal whitespace from a daemon manifest line.
def xa_uxd_trim_ws_r(s: str, l0: int, i: int) -> int:
    if (i <= l0):
        return i
    elif al_truthy(xa_uxd_ws_p(al_at(s, (i - 1)))):
        return xa_uxd_trim_ws_r(s, l0, (i - 1))
    else:
        return i

# Join a base directory and relative file path for daemon manifest resolution.
def xa_uxd_join_path(dir: str, rel: str) -> str:
    if al_equal(dir, "."):
        return rel
    elif al_equal(dir, "/"):
        return ("/" + rel)
    else:
        return (dir + ("/" + rel))

# Check via `sys-stat` whether a path exists and is a regular non-directory file.
# !caps: !fs-ro
def xa_uxd_regfile_p(p):
    st = sys_stat(p)
    if (st is None):
        return None
    else:
        return al_bool((nth(3, st) is None))

# Parse a newline-delimited manifest file (ignoring comments/blanks) and parse all referenced `.aln` source files.
# !caps: !fs-ro
def xa_uxd_man_loop(text, pos, n, mdir, acc):
    if (pos >= n):
        return cons(True, reverse(acc))
    else:
        nl = string_find(text, "\n", pos)
        raw_end = (n if (nl < 0) else nl)
        nxt = (n if (nl < 0) else (nl + 1))
        l0 = xa_uxd_skip_ws_l(text, pos, raw_end)
        l1 = xa_uxd_trim_ws_r(text, l0, raw_end)
        if ((l0 >= l1) or al_equal(al_at(text, l0), 35)):
            return xa_uxd_man_loop(text, nxt, n, mdir, acc)
        else:
            entry = al_sub(text, l0, l1)
            fpath = (entry if al_equal(al_at(entry, 0), 47) else xa_uxd_join_path(mdir, entry))
            if (xa_uxd_regfile_p(fpath) is None):
                return cons(None, ("manifest entry not found: " + entry))
            else:
                pforms = xa_std_parse_lisp(read_file(fpath))
                return xa_uxd_man_loop(text, nxt, n, mdir, xa_rev_prepend(pforms, acc))

# Load and parse all source files listed in a compiler-daemon manifest file.
# !caps: !fs-ro
def xa_uxd_read_manifest(mpath, cwd):
    if (xa_uxd_regfile_p(mpath) is None):
        return cons(None, ("manifest file not found: " + mpath))
    else:
        text = read_file(mpath)
        return xa_uxd_man_loop(text, 0, al_len(text), cwd, None)

# Replace CR/LF bytes with spaces so daemon protocol replies remain single-line framed.
def xa_uxd_one_line_loop(s: str, i: int, n: int, acc: XaCompStrList) -> str:
    if (i >= n):
        return xa_join_rev(acc)
    else:
        c = al_at(s, i)
        p = (" " if (al_equal(c, 10) or al_equal(c, 13)) else al_sub(s, i, (i + 1)))
        return xa_uxd_one_line_loop(s, (i + 1), n, cons(p, acc))

# Sanitize an arbitrary message string into a single-line daemon response.
def xa_uxd_one_line(s: str) -> str:
    return xa_uxd_one_line_loop(s, 0, al_len(s), None)

# Write a bounded-timeout reply to a client Unix socket fd and close it.
# !caps: !net
def xa_uxd_reply_close(cfd, msg):
    _ = unix_write_bounded(cfd, msg, 2000)
    return unix_close(cfd)

# Verify a single capability token requested for daemon eval is empty or `none`.
def xa_uxd_eval_cap_safe_p(c: str) -> bool:
    return (al_equal(c, "") or al_equal(c, "none"))

# Verify every comma-separated capability token in a daemon eval request is safe (`none`).
def xa_uxd_eval_caps_list_ok_p(xs: XaCompStrList) -> bool:
    if (xs is None):
        return True
    elif al_truthy(xa_uxd_eval_cap_safe_p(head(xs))):
        return xa_uxd_eval_caps_list_ok_p(tail(xs))
    else:
        return None

# Reject any daemon `(eval ...)` request asking for capabilities beyond `none`.
def xa_uxd_eval_caps_ok_p(caps):
    if (caps is None):
        return True
    elif stringp(caps):
        if (al_equal(caps, "") or al_equal(caps, "none")):
            return True
        else:
            return xa_uxd_eval_caps_list_ok_p(xa_split_comma(caps))
    else:
        return None

# Check that a daemon compile request path is a non-empty absolute path starting with `/`.
def xa_uxd_absolute_path_p(path):
    return (stringp(path) and (al_bool((al_len(path) > 0)) and al_equal(al_at(path, 0), 47)))

# Validate a 13- or 14-element `compile-v2` daemon request (compiler binary fingerprint and absolute paths) and
# read/parse its source or manifest.
# !caps: !fs
def xa_uxd_read_compile_req(req, fingerprint):
    rlen = xa_list_len(req)
    if (((not al_equal(rlen, 13)) and (not al_equal(rlen, 14))) or
        (not al_equal(nth(11, req), fingerprint))):
        return cons(None, "bad compile request or compiler identity mismatch")
    else:
        src_path = nth(1, req)
        out_path = nth(2, req)
        is_man = nth(9, req)
        if ((xa_uxd_absolute_path_p(src_path) is None) or
            (xa_uxd_absolute_path_p(out_path) is None) or
            (xa_uxd_absolute_path_p(nth(12, req)) is None)):
            return cons(None, "bad compile paths")
        elif al_truthy(is_man):
            return xa_uxd_read_manifest(src_path, nth(12, req))
        elif (xa_uxd_regfile_p(src_path) is None):
            return cons(None, "file not found")
        else:
            return cons(True, xa_std_parse_lisp(read_file(src_path)))

# Compile the `(forms . privmap)` of `xa-expand-user-macros-try` for a daemon `compile-v2` request through the AIR
# x86-64 pipeline (request caps, shake, -O2, contracts, trace, and `--no-typecheck`/`--strict-types`, as the cold
# `alien` build) and write the ELF.
# !caps: (!jit !try !fs)
def xa_uxd_handle_compile_air(fpm, req):
    caps = nth(3, req)
    trace_fn = nth(8, req)
    tfn = (trace_fn if (stringp(trace_fn) and (al_len(trace_fn) > 0)) else None)
    tc_raw = xa_nth_safe(13, req)
    tc_mode = (sym("strict") if al_eq(tc_raw, sym("strict")) else (True if (not (tc_raw is None)) else None))
    cmod = xa_air_prep_cmod_tc(head(fpm), ("all" if (caps is None) else caps), nth(4, req), nth(10, req), nth(5, req), nth(6, req), nth(7, req), tfn, True, tc_mode, (True if (tail(fpm) is None) else tail(fpm)))
    packed = xa_compile_air_m4b_cmod_elf(cmod, nth(10, req))
    _ = xa_write_elf_raw(nth(2, req), packed)
    return ("OK " + (str(head(packed)) + "\n"))

# Error payload of a failed `xa-try` (or an error message) as text.
def xa_uxd_err_text(v):
    if stringp(v):
        return v
    else:
        return format_sexp(v)

# Single-line `ERR <msg>` daemon reply for an error payload.
def xa_uxd_err_line(v):
    return ("ERR " + (xa_uxd_one_line(xa_uxd_err_text(v)) + "\n"))

# Compile a prepared request inside `xa-try` and return its `OK <bytes>` / `ERR <msg>` reply line.
# !caps: (!jit !try !fs)
def xa_uxd_compile_air_reply(req, fpm):
    res = xa_try((lambda : xa_uxd_handle_compile_air(fpm, req)))
    if al_equal(al_at(res, 0), sym("ok")):
        return al_at(res, 1)
    else:
        return xa_uxd_err_line(al_at(res, 1))

# Parse and clamp a 7- or 8-element daemon `(eval ...)` request (checking capability safety, mem/step caps, and optional typecheck mode `nil`/`t`/`strict`).
def xa_uxd_eval_parse(req):
    rlen = xa_list_len(req)
    if ((not al_equal(rlen, 7)) and (not al_equal(rlen, 8))):
        return cons(None, "bad eval request")
    else:
        forms_raw = nth(1, req)
        fn_name = nth(2, req)
        args_raw = nth(3, req)
        caps = nth(4, req)
        mb_raw = nth(5, req)
        ms_raw = nth(6, req)
        tc_raw = xa_nth_safe(7, req)
        tc_mode = (sym("strict") if al_eq(tc_raw, sym("strict")) else (True if (not (tc_raw is None)) else None))
        if (stringp(fn_name) is None):
            return cons(None, "bad eval fn name")
        elif (xa_uxd_eval_caps_ok_p(caps) is None):
            return cons(None, "eval daemon forbids requested capability")
        else:
            max_bytes = (
                (67108864 if (mb_raw > 67108864) else mb_raw)
                if (numberp(mb_raw) and (mb_raw > 0))
                else 1048576
            )
            max_steps = (
                (10000000 if (ms_raw > 10000000) else ms_raw)
                if (numberp(ms_raw) and (ms_raw > 0))
                else 1000000
            )
            forms = (xa_std_parse_lisp(forms_raw) if stringp(forms_raw) else forms_raw)
            args = (
                (
                    None
                    if (al_equal(args_raw, "") or al_equal(args_raw, "()"))
                    else (lambda ap: (None if (ap is None) else head(ap)))(xa_std_parse_lisp(args_raw))
                )
                if stringp(args_raw)
                else args_raw
            )
            return cons(
                True,
                [forms, fn_name, args, ("none" if (caps is None) else caps), max_bytes, max_steps, tc_mode]
            )

# Worker-side evaluator running a single parsed `(eval ...)` request inside `xa-jit-sandbox` and formatting `OK`/`ERR`.
# !caps: !jit
def xa_uxd_run_eval(line):
    parsed = xa_std_parse_lisp(line)
    if ((pairp(head(parsed)) is None) or
        al_truthy(tail(parsed)) or
        (not al_eq(head(head(parsed)), sym("eval")))):
        return "ERR bad eval request"
    else:
        p = xa_uxd_eval_parse(head(parsed))
        if (head(p) is None):
            return ("ERR " + tail(p))
        else:
            spec = tail(p)
            res = xa_jit_sandbox(nth(0, spec), nth(1, spec), nth(2, spec), nth(3, spec), nth(4, spec), nth(5, spec))
            if al_equal(al_at(res, 0), sym("ok")):
                return ("OK " + xa_uxd_one_line(format_sexp(al_at(res, 1))))
            else:
                value = al_at(res, 1)
                return ("ERR " + xa_uxd_one_line((value if stringp(value) else format_sexp(value))))

# Entry point invoked in an isolated `prlimit`/`timeout` subprocess (`--call xa-uxd-eval-worker`) to run one eval line from stdin.
# !caps: (!io !jit)
def xa_uxd_eval_worker():
    return xa_uxd_run_eval(read_line())

# Inspect a raw daemon `(eval ...)` wire line via pure `xa-std-parse-lisp-try` to decode its optional 8th element (`nil`, `t`, or `strict`).
def xa_uxd_eval_tc_mode(line: str):
    pres = xa_std_parse_lisp_try(line)
    if (not al_eq(al_at(pres, 0), sym("ok"))):
        return None
    else:
        parsed = al_at(pres, 1)
        if (pairp(head(parsed)) and (tail(parsed) is None) and al_eq(head(head(parsed)), sym("eval"))):
            v = xa_nth_safe(7, head(parsed))
            if al_eq(v, sym("strict")):
                return sym("strict")
            elif (not (v is None)):
                return True
            else:
                return None
        else:
            return None

# Spawn a CPU/AS/time-bounded child compiler subprocess to execute a daemon `(eval ...)` request safely.
# !caps: (!exec !net)
def xa_uxd_handle_eval(cfd, line: str):
    tcm = xa_uxd_eval_tc_mode(line)
    cmd = ("exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --strict-types --call xa-uxd-eval-worker" if al_eq(tcm, sym("strict")) else ("exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --no-typecheck --call xa-uxd-eval-worker" if (not (tcm is None)) else "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --call xa-uxd-eval-worker"))
    res = sys_exec(["/bin/sh", "-c", cmd], (line + "\n"))
    out = head(tail(res))
    if (al_equal(head(res), 0) and (al_len(out) > 0) and (al_len(out) <= 262144)):
        return xa_uxd_reply_close(cfd, (xa_uxd_one_line(out) + "\n"))
    else:
        return xa_uxd_reply_close(cfd, "ERR eval worker failed or exceeded a resource limit\n")

# Parse one `(compile-v2 ...)` wire line (pure `xa-std-parse-lisp-try`), validate it under `xa-try`, read its sources
# and expand user macros: `(t req forms . privmap)` or `(nil . err-msg)`.
# !caps: (!try !fs !jit)
def xa_uxd_prep_compile(line: str, fingerprint):
    pres = xa_std_parse_lisp_try(line)
    if (not al_eq(al_at(pres, 0), sym("ok"))):
        return cons(None, "parse error")
    else:
        parsed = al_at(pres, 1)
        if (not (pairp(head(parsed)) and
            (tail(parsed) is None) and
            al_eq(head(head(parsed)), sym("compile-v2")))):
            return cons(None, "bad compile request")
        else:
            req = head(parsed)
            rres = xa_try((lambda : xa_uxd_read_compile_req(req, fingerprint)))
            if (not al_equal(al_at(rres, 0), sym("ok"))):
                return cons(None, xa_uxd_err_text(al_at(rres, 1)))
            elif (head(al_at(rres, 1)) is None):
                return cons(None, tail(al_at(rres, 1)))
            else:
                ures = xa_expand_user_macros_try(tail(al_at(rres, 1)))
                if (head(ures) is None):
                    return ures
                else:
                    return cons(True, cons(req, tail(ures)))

# Handle the control commands of one request line (`(ping)`, `(identity)`, `(eval ...)`, oversized and unknown
# requests reply and return t; `(quit)` replies and returns nil); a `(compile-v2 ...)` line returns 'compile.
# !caps: (!exec !net)
def xa_uxd_dispatch_control(cfd, line, fingerprint):
    if al_equal(line, "(ping)"):
        _ = xa_uxd_reply_close(cfd, "PONG\n")
        return True
    elif al_equal(line, "(identity)"):
        _ = xa_uxd_reply_close(cfd, ("PONG " + (fingerprint + "\n")))
        return True
    elif al_equal(line, "(quit)"):
        _ = xa_uxd_reply_close(cfd, "BYE\n")
        return None
    elif (al_len(line) > 65535):
        _ = xa_uxd_reply_close(cfd, "ERR daemon request too large\n")
        return True
    elif al_truthy(string_eq_at(line, 0, "(eval ")):
        _ = xa_uxd_handle_eval(cfd, line)
        return True
    elif al_truthy(string_eq_at(line, 0, "(compile-v2 ")):
        return sym("compile")
    else:
        _ = xa_uxd_reply_close(cfd, "ERR unknown command\n")
        return True

# Route one daemon request: control and eval commands plus compiles; returns nil after `(quit)`.
# !caps: (!exec !net !try !fs !jit)
def xa_uxd_dispatch_air(cfd, line, fingerprint):
    ctl = xa_uxd_dispatch_control(cfd, line, fingerprint)
    if (not al_eq(ctl, sym("compile"))):
        return ctl
    else:
        pr = xa_uxd_prep_compile(line, fingerprint)
        _ = xa_uxd_reply_close(cfd, (
            xa_uxd_compile_air_reply(head(tail(pr)), tail(tail(pr)))
            if al_truthy(head(pr))
            else xa_uxd_err_line(tail(pr))
        ))
        return True

# Close the daemon's listening socket and unlink its path (after `(quit)` or an accept failure), returning 0.
# !caps: (!net !fs)
def xa_uxd_shutdown(lfd, sock_path):
    _ = unix_close(lfd)
    _2 = sys_unlink(sock_path)
    return 0

# Accept loop of the warm compile daemon: serve one bounded request line per connection until `(quit)`.
# !caps: (!exec !net !try !fs !jit)
def xa_uxd_loop_air(lfd, sock_path, fingerprint):
    cfd = unix_accept(lfd)
    if (cfd is None):
        return xa_uxd_shutdown(lfd, sock_path)
    else:
        line = unix_read_line_bounded(cfd, 65535, 2000)
        if ((line is None) or al_equal(al_len(line), 0)):
            _ = unix_close(cfd)
            return xa_uxd_loop_air(lfd, sock_path, fingerprint)
        elif al_truthy(xa_uxd_dispatch_air(cfd, line, fingerprint)):
            return xa_uxd_loop_air(lfd, sock_path, fingerprint)
        else:
            return xa_uxd_shutdown(lfd, sock_path)

# Fingerprint this daemon's own executable (`stat` of `/proc/$PPID/exe` from a child shell) as `dev:ino:size:mtime`.
# !caps: !exec
def xa_uxd_self_fingerprint():
    identity = sys_exec(["/bin/sh", "-c", "exec /usr/bin/stat -Lc '%d:%i:%s:%Y' -- \"/proc/$PPID/exe\""], "")
    if (not al_equal(head(identity), 0)):
        raise RuntimeError("could not fingerprint running compiler")
    else:
        fp = head(tail(identity))
        return al_sub(fp, 0, (al_len(fp) - 1))

# Warm compiler daemon (`alien --daemon-start`): listens on `sock-path` and serves AIR x86-64 compiles, evals and
# control requests.
# !caps: (!exec !net !try !fs !jit)
def xa_unix_daemon_serve_air(sock_path):
    fingerprint = xa_uxd_self_fingerprint()
    lfd = unix_listen(sock_path)
    if (lfd is None):
        raise RuntimeError(("unix-listen failed: " + sock_path))
    else:
        return xa_uxd_loop_air(lfd, sock_path, fingerprint)

# Format a non-negative integer as a Lean 4 `Nat` literal (defaulting invalid values to `999` to fail closed).
def xa_lean_nat(n):
    if (numberp(n) and (n >= 0)):
        return str(n)
    else:
        return "999"

# Format a signed integer as a Lean 4 `Int` literal (parenthesizing negatives; invalid values emit out-of-range sentinel).
def xa_lean_int(n):
    if (numberp(n) is None):
        return "18446744073709551616"
    elif (n < 0):
        return xa_cat3("(", str(n), ")")
    else:
        return str(n)

# Emit a `.invalidOp` Lean 4 `RawEncCheck` record so unrecognized/unresolved IR opcodes fail verification closed.
def xa_lean_push_invalid(op, acc):
    return cons((".invalidOp " + xa_lean_nat(op)), acc)

# Emit a `.branchRel` Lean 4 `RawEncCheck` with the resolved 32-bit PC-relative displacement.
def xa_lean_push_br(op, lbl, nextva, tbl, acc):
    dst = xa_sb_get_val(lbl, tbl)
    if (dst is None):
        return xa_lean_push_invalid(op, acc)
    else:
        rel = (dst - nextva)
        return cons(xa_cat4(".branchRel ", xa_lean_nat(op), " ", xa_lean_int(rel)), acc)

# Emit a `.branchRel8` Lean 4 `RawEncCheck` with the resolved 8-bit short-branch displacement.
def xa_lean_push_br8(op, lbl, nextva, tbl, acc):
    dst = xa_sb_get_val(lbl, tbl)
    if (dst is None):
        return xa_lean_push_invalid(op, acc)
    else:
        rel = (dst - nextva)
        return cons(xa_cat4(".branchRel8 ", xa_lean_nat(op), " ", xa_lean_int(rel)), acc)

# Emit a `.regReg` Lean 4 `RawEncCheck` recording opcode and register operand indices.
def xa_lean_push_regreg(op, dst, src, acc):
    return cons(xa_cat5(".regReg ", xa_lean_nat(op), " ", xa_lean_nat(dst), (" " + xa_lean_nat(src))), acc)

# Emit a `.regMem` Lean 4 `RawEncCheck` recording opcode, register, base register, and displacement.
def xa_lean_push_regmem(op, reg, base, disp, acc):
    p1 = xa_cat5(".regMem ", xa_lean_nat(op), " ", xa_lean_nat(reg), " ")
    return cons(xa_cat4(p1, xa_lean_nat(base), " ", xa_lean_int(disp)), acc)

# Emit a `.memImm32` Lean 4 `RawEncCheck` for a `mov qword [base+disp], imm32` store (opcode 142 `mov-mi64`, e.g. the
# `-O2` GC slot-count stores and nil fills of `xa-gcd-rewrite`), recording base register, displacement, and immediate.
def xa_lean_push_memimm(op, base, disp, imm, acc):
    p1 = xa_cat5(".memImm32 ", xa_lean_nat(op), " ", xa_lean_nat(base), " ")
    return cons(xa_cat4(p1, xa_lean_int(disp), " ", xa_lean_int(imm)), acc)

# Emit a `.sibOp` Lean 4 `RawEncCheck` recording opcode, register, base, index, scale, and displacement.
def xa_lean_push_sib(op, reg, base, idx, scale, disp, acc):
    p1 = xa_cat5(".sibOp ", xa_lean_nat(op), " ", xa_lean_nat(reg), " ")
    p2 = xa_cat5(xa_lean_nat(base), " ", xa_lean_nat(idx), " ", xa_lean_nat(scale))
    return cons(xa_cat4(p1, p2, " ", xa_lean_int(disp)), acc)

# Emit a `.vexOp` Lean 4 `RawEncCheck` recording a 3-register AVX/VEX opcode and operand register indices.
def xa_lean_push_vex(op, dst, src1, src2, acc):
    p1 = xa_cat5(".vexOp ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ")
    return cons(xa_cat4(p1, xa_lean_nat(src1), " ", xa_lean_nat(src2)), acc)

# Emit a `.vexImm` Lean 4 `RawEncCheck` recording a VEX opcode with an 8-bit immediate.
def xa_lean_push_veximm(op, dst, src, imm8, acc):
    p1 = xa_cat5(".vexImm ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ")
    return cons(xa_cat4(p1, xa_lean_nat(src), " ", xa_lean_nat(imm8)), acc)

# Emit a `.aluImm32` Lean 4 `RawEncCheck` recording an ALU/TLS immediate instruction.
def xa_lean_push_aluimm(op, dst, imm, acc):
    p1 = xa_cat5(".aluImm32 ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ")
    return cons((p1 + xa_lean_int(imm)), acc)

# Emit a `.shiftImm` Lean 4 `RawEncCheck` recording a shift-by-immediate instruction.
def xa_lean_push_shiftimm(op, dst, imm, acc):
    p1 = xa_cat5(".shiftImm ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ")
    return cons((p1 + xa_lean_int(imm)), acc)

# Emit a `.movImm64` Lean 4 `RawEncCheck` recording a 64-bit immediate move.
def xa_lean_push_movimm(dst, imm, acc):
    return cons(xa_cat4(".movImm64 ", xa_lean_nat(dst), " ", xa_lean_int(imm)), acc)

# Translate one x86-64 IR instruction at virtual address `va` into Lean 4 `RawEncCheck` encoding-bounds obligations
# (`setcc r8` / `movzx r32, r8` / `bswap r32` as one-register `.regReg`; `lea` with base+index*2^scale+disp32 as `.sibOp`;
# `vmovapd ymm, ymm` as a two-register `.vexOp`; `mov qword gs:[disp32], imm32` as a base-0 `.memImm32`).
def xa_lean_inst_checks(ins, va, tbl, acc):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 46) or al_equal(__xar_case_k, 48) or al_equal(__xar_case_k, 49) or al_equal(__xar_case_k, 50) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 52) or al_equal(__xar_case_k, 53) or al_equal(__xar_case_k, 54) or al_equal(__xar_case_k, 55) or al_equal(__xar_case_k, 68) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 103) or al_equal(__xar_case_k, 104) or al_equal(__xar_case_k, 105):
        return acc
    elif al_equal(__xar_case_k, 47):
        if (not al_truthy(xa_sb_has_p(nth(1, ins), tbl))):
            return xa_lean_push_invalid(47, acc)
        else:
            return acc
    elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 82) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 85) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 91) or al_equal(__xar_case_k, 92) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 99) or al_equal(__xar_case_k, 100) or al_equal(__xar_case_k, 101) or al_equal(__xar_case_k, 102) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 118) or al_equal(__xar_case_k, 119) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 133) or al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 153) or al_equal(__xar_case_k, 154) or al_equal(__xar_case_k, 156) or al_equal(__xar_case_k, 158) or al_equal(__xar_case_k, 159) or al_equal(__xar_case_k, 160) or al_equal(__xar_case_k, 163) or al_equal(__xar_case_k, 168):
        return xa_lean_push_regreg(op, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143):
        return xa_lean_push_regmem(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73) or al_equal(__xar_case_k, 74) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 151):
        return xa_lean_push_regmem(op, nth(3, ins), nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 4):
        return xa_lean_push_movimm(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 142):
        return xa_lean_push_memimm(142, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 5):
        return xa_lean_push_br(5, nth(2, ins), (va + 6), tbl, acc)
    elif al_equal(__xar_case_k, 6):
        return xa_lean_push_br8(6, nth(2, ins), (va + 2), tbl, acc)
    elif al_equal(__xar_case_k, 7):
        return xa_lean_push_br(7, nth(1, ins), (va + 5), tbl, acc)
    elif al_equal(__xar_case_k, 8):
        return xa_lean_push_br8(8, nth(1, ins), (va + 2), tbl, acc)
    elif al_equal(__xar_case_k, 9):
        return xa_lean_push_br(9, nth(1, ins), (va + 5), tbl, acc)
    elif al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 70):
        return xa_lean_push_aluimm(op, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16):
        a1 = xa_lean_push_regreg(op, nth(1, ins), nth(1, ins), acc)
        return xa_lean_push_br(op, nth(2, ins), (va + 7), tbl, a1)
    elif al_equal(__xar_case_k, 17):
        a1 = xa_lean_push_regreg(17, nth(2, ins), nth(2, ins), acc)
        return xa_lean_push_br(17, nth(1, ins), (va + 7), tbl, a1)
    elif al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 19) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 59) or al_equal(__xar_case_k, 60) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64) or al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 138):
        return xa_lean_push_regreg(op, nth(1, ins), nth(1, ins), acc)
    elif al_equal(__xar_case_k, 20):
        return xa_lean_push_aluimm(20, 0, nth(1, ins), acc)
    elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 137):
        return xa_lean_push_shiftimm(op, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 40):
        return xa_lean_push_sib(40, nth(1, ins), nth(2, ins), nth(3, ins), 0, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 41):
        return xa_lean_push_sib(41, nth(3, ins), nth(1, ins), nth(2, ins), 0, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 42):
        return xa_lean_push_sib(42, nth(1, ins), nth(2, ins), nth(3, ins), 2, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 120):
        return xa_lean_push_sib(120, nth(1, ins), nth(2, ins), nth(3, ins), 2, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 43):
        return xa_lean_push_sib(43, nth(3, ins), nth(1, ins), nth(2, ins), 2, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 44):
        return xa_lean_push_sib(44, nth(1, ins), nth(2, ins), nth(3, ins), 3, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 45):
        return xa_lean_push_sib(45, nth(3, ins), nth(1, ins), nth(2, ins), 3, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 71):
        return xa_lean_push_aluimm(71, nth(2, ins), nth(1, ins), acc)
    elif al_equal(__xar_case_k, 76) or al_equal(__xar_case_k, 145):
        return xa_lean_push_regreg(op, nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 148):
        return xa_lean_push_sib(148, nth(1, ins), nth(2, ins), nth(3, ins), nth(4, ins), nth(5, ins), acc)
    elif al_equal(__xar_case_k, 77):
        a1 = xa_lean_push_regreg(77, nth(1, ins), nth(2, ins), acc)
        return xa_lean_push_aluimm(77, nth(1, ins), nth(3, ins), a1)
    elif al_equal(__xar_case_k, 108) or al_equal(__xar_case_k, 109) or al_equal(__xar_case_k, 110) or al_equal(__xar_case_k, 113) or al_equal(__xar_case_k, 123) or al_equal(__xar_case_k, 124) or al_equal(__xar_case_k, 125) or al_equal(__xar_case_k, 129) or al_equal(__xar_case_k, 130) or al_equal(__xar_case_k, 131) or al_equal(__xar_case_k, 161) or al_equal(__xar_case_k, 162):
        return xa_lean_push_vex(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 112) or al_equal(__xar_case_k, 155) or al_equal(__xar_case_k, 157):
        return xa_lean_push_veximm(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 164):
        return xa_lean_push_vex(164, nth(1, ins), nth(2, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 140):
        return xa_lean_push_regreg(140, nth(2, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 141):
        return xa_lean_push_regreg(141, nth(1, ins), nth(1, ins), acc)
    elif al_equal(__xar_case_k, 150):
        return xa_lean_push_memimm(150, 0, nth(1, ins), nth(2, ins), acc)
    else:
        return xa_lean_push_invalid(op, acc)

# Walk relaxed IR instructions tracking byte offsets to accumulate Lean 4 `RawEncCheck` items.
def xa_lean_collect_ir_raw(insts, pos, vbase, tbl, acc):
    if (insts is None):
        return acc
    else:
        ins = head(insts)
        sz = xa_inst_size(ins, pos)
        va = al_wrap((vbase + pos))
        nacc = xa_lean_inst_checks(ins, va, tbl, acc)
        return xa_lean_collect_ir_raw(tail(insts), al_wrap((pos + sz)), vbase, tbl, nacc)

# Collect Lean 4 `RawEncCheck` items for VEX/SIMD, SHA-NI, SIB, and extended runtime instructions emitted by the shared runtime.
def xa_lean_collect_rt_vex_loop(insts, pos, vbase, tbl, acc):
    if (insts is None):
        return acc
    else:
        ins = head(insts)
        sz = xa_inst_size(ins, pos)
        op = head(ins)
        if (((op >= 106) and (op <= 135)) or
            al_num_eq(op, 142) or
            ((op >= 151) and (op <= 163)) or
            ((op >= 40) and (op <= 45))):
            va = al_wrap((vbase + pos))
            nacc = xa_lean_inst_checks(ins, va, tbl, acc)
            return xa_lean_collect_rt_vex_loop(tail(insts), al_wrap((pos + sz)), vbase, tbl, nacc)
        else:
            return xa_lean_collect_rt_vex_loop(tail(insts), al_wrap((pos + sz)), vbase, tbl, acc)

# Format a non-empty list of Lean 4 check terms as an indented `[ ... ]` list literal.
def xa_lean_fmt_items_loop(items, first, acc):
    if (items is None):
        return xa_join_rev(cons("  ]\n", acc))
    else:
        pfx = ("  [ " if al_truthy(first) else "  , ")
        return xa_lean_fmt_items_loop(tail(items), None, cons(xa_cat3(pfx, head(items), "\n"), acc))

# Format a list of Lean 4 `RawEncCheck` terms (or `[]` when empty).
def xa_lean_fmt_checks(items):
    if (items is None):
        return "  []\n"
    else:
        return xa_lean_fmt_items_loop(items, True, None)

# Wrap collected `RawEncCheck` items into a complete Lean 4 file proving `verifyRawIRStream` and `allRawEncBoundsOK`.
def xa_lean_format_live_ir(items):
    hdr = "import alien_compiler_proofs\nopen AlienCompilerProofs\n\nnamespace AlienLiveIR\n\nset_option maxRecDepth 65536\nset_option maxHeartbeats 4000000\n\ndef liveIRChecks : List RawEncCheck :=\n"
    body = xa_lean_fmt_checks(items)
    ftr = "\ntheorem live_ir_encoding_valid :\n    verifyRawIRStream liveIRChecks = true /\\\n    allRawEncBoundsOK liveIRChecks := by\n  have h : verifyRawIRStream liveIRChecks = true := by decide\n  exact And.intro h (verifyRawIRStream_sound liveIRChecks h)\n\n#print axioms live_ir_encoding_valid\n\nend AlienLiveIR\n"
    return xa_cat3(hdr, body, ftr)

# Escape backslashes, quotes, and control characters when serializing IR string operands to S-expressions.
def xa_ir_sexp_esc_loop(s, i, start, n, acc):
    if (i >= n):
        if (acc is None):
            return xa_cat3("\"", s, "\"")
        else:
            tail_2 = (cons(al_sub(s, start, n), acc) if (start < n) else acc)
            return xa_join_rev(cons("\"", tail_2))
    else:
        c = al_at(s, i)
        esc = (lambda __xar_k: ("\\\\" if al_equal(__xar_k, 92) else ("\\\"" if al_equal(__xar_k, 34) else ("\\n" if al_equal(__xar_k, 10) else ("\\r" if al_equal(__xar_k, 13) else ("\\t" if al_equal(__xar_k, 9) else None))))))(c)
        if (esc is None):
            return xa_ir_sexp_esc_loop(s, al_wrap((i + 1)), start, n, acc)
        else:
            a1 = (cons("\"", acc) if (acc is None) else acc)
            a2 = (cons(al_sub(s, start, i), a1) if (start < i) else a1)
            return xa_ir_sexp_esc_loop(s, al_wrap((i + 1)), al_wrap((i + 1)), n, cons(esc, a2))

# Serialize a string as a double-quoted escaped S-expression literal.
def xa_ir_sexp_esc(s):
    return xa_ir_sexp_esc_loop(s, 0, 0, al_len(s), None)

# Format a single IR instruction argument (number, string, bool, or symbol) as S-expression text.
def xa_ir_sexp_arg(v):
    if numberp(v):
        return str(v)
    elif stringp(v):
        return xa_ir_sexp_esc(v)
    elif (v is None):
        return "nil"
    elif al_eq(v, True):
        return "t"
    elif symbolp(v):
        return str(v)
    else:
        return xa_ir_sexp_esc(str(v))

# Format remaining operands of an instruction with 4+ arguments into an S-expression line.
def xa_ir_sexp_args_loop(args, acc):
    if (args is None):
        return xa_join_rev(cons(")\n", acc))
    else:
        return xa_ir_sexp_args_loop(tail(args), cons(xa_ir_sexp_arg(head(args)), cons(" ", acc)))

# Format one IR instruction tuple as a single-line S-expression (summarizing opcode 48 ASCII blobs by byte length).
def xa_ir_sexp_inst(ins):
    op = head(ins)
    if al_num_eq(op, 48):
        arg = nth(1, ins)
        n = (al_len(arg) if stringp(arg) else (arg if numberp(arg) else 0))
        return xa_cat3("(48 ", str(n), ")\n")
    else:
        args = tail(ins)
        if (args is None):
            return xa_cat3("(", str(op), ")\n")
        else:
            a0 = xa_ir_sexp_arg(head(args))
            r1 = tail(args)
            if (r1 is None):
                return xa_cat5("(", str(op), " ", a0, ")\n")
            else:
                a1 = xa_ir_sexp_arg(head(r1))
                r2 = tail(r1)
                if (r2 is None):
                    return xa_cat4(xa_cat4("(", str(op), " ", a0), " ", a1, ")\n")
                else:
                    a2 = xa_ir_sexp_arg(head(r2))
                    r3 = tail(r2)
                    if (r3 is None):
                        return xa_cat4(xa_cat4("(", str(op), " ", a0), xa_cat3(" ", a1, " "), a2, ")\n")
                    else:
                        return xa_ir_sexp_args_loop(args, cons(str(op), cons("(", None)))

# Serialize a list of IR instructions into an S-expression list body.
def xa_ir_sexp_list_loop(insts, acc):
    if (insts is None):
        return xa_join_rev(cons(")", acc))
    else:
        return xa_ir_sexp_list_loop(tail(insts), cons(xa_ir_sexp_inst(head(insts)), acc))

# Serialize an IR instruction sequence as a parenthesized S-expression list.
def xa_ir_sexp_list(insts):
    if (insts is None):
        return "()"
    else:
        return xa_ir_sexp_list_loop(insts, cons("(\n", None))

# Assemble a raw code-IR instruction list directly into a minimal packed ELF64 binary (used by encoder/oracle tests).
def xa_assemble_raw_ir_elf(codeinsts):
    return xa_emit_elf_packed(codeinsts, None, 0)

# Emit GNU assembler (`.s`) text for a raw code-IR instruction list to `out-path`.
# !caps: !fs-rw
def xa_emit_raw_ir_gas_to(codeinsts, out_path):
    txt = xa_emit_gas(codeinsts, None, 0)
    _ = write_file(out_path, txt)
    return "OK"

# Return the byte length represented by one encoded assembler chunk (string, negative zero-fill, or packed word).
def xa_enc_chunk_len(ch):
    if stringp(ch):
        return al_len(ch)
    elif (ch < 0):
        return (0 - ch)
    else:
        return (ch >> 56)

# Sum the encoded byte lengths of all chunks produced for a single IR instruction.
def xa_enc_chunks_len(chs, acc):
    if (chs is None):
        return acc
    else:
        return xa_enc_chunks_len(tail(chs), (acc + xa_enc_chunk_len(head(chs))))

# Verify every instruction's `xa-inst-size` prediction matches its actual `xa-enc-inst-raw` byte length and final `codeend`.
def xa_check_enc_sizes_loop(insts, pos, codeend, tbl, idx):
    if (insts is None):
        if (not al_equal(pos, codeend)):
            raise RuntimeError(xa_cat4("enc-size total mismatch: pos=", str(pos), " codeend=", str(codeend)))
        else:
            return ("OK:" + str(idx))
    else:
        ins = head(insts)
        sz = xa_inst_size(ins, pos)
        va = (4194304 + pos)
        chs = xa_enc_inst_raw(ins, va, tbl, None)
        actual = xa_enc_chunks_len(chs, 0)
        if (not al_equal(actual, sz)):
            raise RuntimeError(xa_cat5(
    xa_cat4("enc-size mismatch at idx=", str(idx), " op=", str(head(ins))),
    " expected=",
    str(sz),
    " actual=",
    str(actual)
))
        else:
            return xa_check_enc_sizes_loop(tail(insts), (pos + sz), codeend, tbl, (idx + 1))

# Self-check that relaxation size predictions match exact emitted machine-code sizes for an IR sequence.
def xa_check_enc_sizes(codeinsts):
    ninsts = xa_norm_insts(codeinsts)
    rel = xa_relax_code_chunk(ninsts, 176, 4194304, None)
    codeend = head(rel)
    tbl1 = nth(1, rel)
    rcode = nth(2, rel)
    return xa_check_enc_sizes_loop(rcode, 176, codeend, tbl1, 0)

# Check whether an S-expression form is a `(defmacro ...)` definition.
def xa_umac_form_is_defmacro_p(f):
    return (pairp(f) and (symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "defmacro")))

# Iteratively scan top-level forms and nested `(module ...)` blocks to detect any `defmacro` definition.
def xa_umac_has_defmacro_loop(stk):
    if (pairp(stk) is None):
        return None
    else:
        f = head(stk)
        rem = tail(stk)
        if al_truthy(xa_umac_form_is_defmacro_p(f)):
            return True
        elif (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "module") and
            pairp(tail(f)) and
            pairp(tail(tail(f)))):
            return xa_umac_has_defmacro_loop(xa_mod_push_any(tail(tail(f)), rem))
        else:
            return xa_umac_has_defmacro_loop(rem)

# Fast check determining whether a program contains any user `defmacro` requiring native sandbox expansion.
def xa_umac_has_defmacro_p(forms):
    return xa_umac_has_defmacro_loop(forms)

# Push all elements of a vector literal onto a symbol-scanning worklist.
def xa_umac_push_vec(v, i, n, stk):
    if (i >= n):
        return stk
    else:
        return xa_umac_push_vec(v, (i + 1), n, cons(al_at(v, i), stk))

# Check whether a symbol name begins with the expander's reserved `__xam_` prefix.
def xa_umac_xam_pfx_p(s):
    return (
        al_bool((al_len(s) >= 6)) and
        (
            al_bool(al_num_eq(al_at(s, 0), 95)) and
            (al_bool(al_num_eq(al_at(s, 1), 95)) and al_equal(al_sub(string_downcase(s), 0, 6), "__xam_"))
        )
    )

# Verify the digit-and-underscore suffix of a compiler-generated `__xam_p<digits>_<name>` hygienic macro parameter.
def xa_umac_xam_pre_digits_p(low, i, n):
    if (i >= n):
        return None
    else:
        c = al_at(low, i)
        if al_equal(c, 95):
            return (al_bool((i > 7)) and al_bool(((i + 1) < n)))
        elif ((c >= 48) and (c <= 57)):
            return xa_umac_xam_pre_digits_p(low, (i + 1), n)
        else:
            return None

# Recognize a valid compiler-synthesized `__xam_p<N>_<name>` pre-pass hygienic symbol.
def xa_umac_xam_pre_p(s):
    low = string_downcase(s)
    n = al_len(low)
    return (
        (xa_umac_xam_pre_digits_p(low, 7, n) if al_equal(al_sub(low, 0, 7), "__xam_p") else None)
        if (n >= 10)
        else None
    )

# Check whether a symbol violates the reserved `__xam_` namespace (optionally allowing `__xam_p*` placeholders).
def xa_umac_xam_bad_p(s, allow_pre):
    return (
        (al_bool((allow_pre is None)) or al_bool((xa_umac_xam_pre_p(s) is None)))
        if al_truthy(xa_umac_xam_pfx_p(s))
        else None
    )

# Walk user code (lists and vectors) rejecting any forbidden `__xam_*` symbol.
def xa_umac_chk_no_xam_in(stk, allow_pre):
    if (stk is None):
        return True
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            if al_truthy(xa_umac_xam_bad_p(str(e), allow_pre)):
                raise RuntimeError(("Forbidden internal macro symbol in user code: " + str(e)))
            else:
                return xa_umac_chk_no_xam_in(rem, allow_pre)
        elif pairp(e):
            return xa_umac_chk_no_xam_in(cons(head(e), cons(tail(e), rem)), allow_pre)
        elif vecp(e):
            return xa_umac_chk_no_xam_in(xa_umac_push_vec(e, 0, al_len(e), rem), allow_pre)
        else:
            return xa_umac_chk_no_xam_in(rem, allow_pre)

# Walk user code rejecting any `__xam_p*` placeholder symbol before hygienic rewriting.
def xa_umac_chk_no_xam_pre_only(stk):
    if (stk is None):
        return True
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            if al_truthy(xa_umac_xam_pre_p(str(e))):
                raise RuntimeError(("Forbidden internal macro symbol in user code: " + str(e)))
            else:
                return xa_umac_chk_no_xam_pre_only(rem)
        elif pairp(e):
            return xa_umac_chk_no_xam_pre_only(cons(head(e), cons(tail(e), rem)))
        elif vecp(e):
            return xa_umac_chk_no_xam_pre_only(xa_umac_push_vec(e, 0, al_len(e), rem))
        else:
            return xa_umac_chk_no_xam_pre_only(rem)

# Recognize a capability annotation symbol starting with `!` (such as `!fs` or `!net`).
def xa_umac_cap_atom_p(x):
    return (symbolp(x) and (al_bool((al_len(str(x)) > 1)) and al_equal(al_at(str(x), 0), 33)))

# Recognize a single `!cap` symbol or parenthesized `(!cap ...)` capability list on a function header.
def xa_umac_cap_spec_p(x):
    return al_or(xa_umac_cap_atom_p(x), lambda: (xa_umac_cap_atom_p(head(x)) if pairp(x) else None))

# Predicate identifying core special forms, keywords, and internal prefixes that a user `defmacro` is forbidden to redefine.
def xa_umac_reserved_p(hn):
    return (
        al_equal(hn, "nil") or
        (
            al_equal(hn, "t") or
            (
                al_equal(hn, "quote") or
                (
                    al_equal(hn, "quasiquote") or
                    (
                        al_equal(hn, "unquote") or
                        (
                            al_equal(hn, "unquote-splicing") or
                            (
                                al_equal(hn, "if") or
                                (
                                    al_equal(hn, "cond") or
                                    (
                                        al_equal(hn, "case") or
                                        (
                                            al_equal(hn, "match") or
                                            (
                                                al_equal(hn, "recv-match") or
                                                (
                                                    al_equal(hn, "let") or
                                                    (
                                                        al_equal(hn, "let*") or
                                                        (
                                                            al_equal(hn, "par-let") or
                                                            (
                                                                al_equal(hn, "mv-let") or
                                                                (
                                                                    al_equal(hn, "bind") or
                                                                    (
                                                                        al_equal(hn, "lambda") or
                                                                        (
                                                                            al_equal(hn, "progn") or
                                                                            (
                                                                                al_equal(hn, "and") or
                                                                                (
                                                                                    al_equal(hn, "or") or
                                                                                    (
                                                                                        al_equal(hn, "def") or
                                                                                        (
                                                                                            al_equal(hn, "defun") or
                                                                                            (
                                                                                                al_equal(hn, "def-") or
                                                                                                (
                                                                                                    al_equal(hn, "defun-local") or
                                                                                                    (
                                                                                                        al_equal(hn, "defmacro") or
                                                                                                        (
                                                                                                            al_equal(hn, "struct") or
                                                                                                            (
                                                                                                                al_equal(hn, "defstruct") or
                                                                                                                (
                                                                                                                    al_equal(hn, "data") or
                                                                                                                    (
                                                                                                                        al_equal(hn, "type") or
                                                                                                                        (
                                                                                                                            al_equal(hn, "trait") or
                                                                                                                            (
                                                                                                                                al_equal(hn, "impl") or
                                                                                                                                (
                                                                                                                                    al_equal(hn, "module") or
                                                                                                                                    (
                                                                                                                                        al_equal(hn, "import") or
                                                                                                                                        (
                                                                                                                                            al_equal(hn, "export") or
                                                                                                                                            (
                                                                                                                                                al_equal(hn, "law") or
                                                                                                                                                (
                                                                                                                                                    al_equal(hn, "bidi-law") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(hn, "verify-theorem") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(hn, "requires") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(hn, "ensures") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(hn, "decreases") or
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(hn, "setq") or
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(hn, "defvar") or
                                                                                                                                                                            (
                                                                                                                                                                                al_equal(hn, "while") or
                                                                                                                                                                                (
                                                                                                                                                                                    al_equal(hn, "with-arena") or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(hn, "catch-return") or
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(hn, "return-val") or
                                                                                                                                                                                            (
                                                                                                                                                                                                al_equal(hn, "values") or
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_equal(hn, "future") or
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_equal(hn, "map") or
                                                                                                                                                                                                        (
                                                                                                                                                                                                            al_equal(hn, "->>") or
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (al_bool((al_len(hn) >= 5)) and al_equal(al_sub(hn, 0, 5), "__xa_")) or
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (al_bool((al_len(hn) >= 6)) and al_equal(al_sub(hn, 0, 6), "__xam_")) or
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (al_bool((al_len(hn) >= 7)) and al_equal(al_sub(hn, 0, 7), "xa-std-")) or
                                                                                                                                                                                                                        (al_bool((al_len(hn) >= 8)) and al_equal(al_sub(hn, 0, 8), "xa-pvec-"))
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

# Parse and validate a `defmacro` parameter list (fixed params plus optional dotted or `&rest` tail), rejecting duplicates/reserved names.
def xa_umac_parse_params_loop(ps, seen, fixed, mname):
    if (ps is None):
        return cons(reverse(fixed), None)
    elif symbolp(ps):
        pn = string_downcase(str(ps))
        if (al_equal(pn, "nil") or
            al_equal(pn, "t") or
            al_equal(pn, "&rest") or
            al_truthy(xa_umac_xam_pfx_p(pn)) or
            al_truthy(xa_chk_bad_bind_p(pn, None))):
            raise RuntimeError(("Invalid defmacro rest parameter in " + mname))
        elif (not (xa_avl_get(pn, seen) is None)):
            raise RuntimeError(("Duplicate defmacro parameter " + (pn + (" in " + mname))))
        else:
            return cons(reverse(fixed), ps)
    elif pairp(ps):
        p = head(ps)
        tl = tail(ps)
        if ((symbolp(p) is None) or (p is None) or al_eq(p, True)):
            raise RuntimeError(("Invalid defmacro parameter in " + mname))
        else:
            pn = string_downcase(str(p))
            if al_equal(pn, "&rest"):
                if ((pairp(tl) is None) or
                    (not (tail(tl) is None)) or
                    (symbolp(head(tl)) is None) or
                    (head(tl) is None) or
                    al_eq(head(tl), True)):
                    raise RuntimeError(("Malformed &rest parameter in defmacro " + mname))
                else:
                    rn = string_downcase(str(head(tl)))
                    if (al_equal(rn, "&rest") or
                        al_truthy(xa_umac_xam_pfx_p(rn)) or
                        al_truthy(xa_chk_bad_bind_p(rn, None))):
                        raise RuntimeError(("Invalid &rest parameter name in defmacro " + mname))
                    elif (not (xa_avl_get(rn, seen) is None)):
                        raise RuntimeError(("Duplicate defmacro parameter " + (rn + (" in " + mname))))
                    else:
                        return cons(reverse(fixed), head(tl))
            elif (al_truthy(xa_umac_xam_pfx_p(pn)) or al_truthy(xa_chk_bad_bind_p(pn, None))):
                raise RuntimeError(("Invalid defmacro parameter " + (pn + (" in " + mname))))
            elif (not (xa_avl_get(pn, seen) is None)):
                raise RuntimeError(("Duplicate defmacro parameter " + (pn + (" in " + mname))))
            else:
                return xa_umac_parse_params_loop(tl, xa_avl_put(pn, True, seen), cons(p, fixed), mname)
    else:
        raise RuntimeError(("Malformed parameter list in defmacro " + mname))

# Detect an auto-gensym symbol ending with `#` (e.g., `tmp#`) inside a macro quasiquote and return its stem.
def xa_umac_gs_prefix(s):
    if (symbolp(s) is None):
        return None
    else:
        st = str(s)
        n = al_len(st)
        if ((n >= 2) and al_equal(al_at(st, (n - 1)), 35)):
            return al_sub(st, 0, (n - 1))
        else:
            return None

# Element-by-element auto-gensym/unquote rewriter for `__xa_vec_lit` inside quasiquote templates.
def xa_umac_rw_gs_vec(xs, depth, kstk):
    if (pairp(xs) is None):
        return xa_umac_rw_gs_cont(xs, kstk)
    else:
        return xa_umac_rw_gs_eval(head(xs), True, depth, cons([4, tail(xs), depth], kstk))

# CPS-style rewriter lowering `foo#` auto-gensyms in quasiquotes to `,(__xam_mg __xam_mid 'foo')` and wrapping splices in `__xam_spl`.
def xa_umac_rw_gs_eval(expr, qqmode, depth, kstk):
    if (pairp(expr) is None):
        if (al_truthy(qqmode) and al_equal(depth, 0)):
            pfx = xa_umac_gs_prefix(expr)
            if (pfx is None):
                return xa_umac_rw_gs_cont(expr, kstk)
            else:
                return xa_umac_rw_gs_cont([sym("unquote"), [sym("__xam_mg"), sym("__xam_mid"), pfx]], kstk)
        else:
            return xa_umac_rw_gs_cont(expr, kstk)
    elif al_truthy(qqmode):
        hd = head(expr)
        tl = tail(expr)
        if (symbolp(hd) and al_equal(string_downcase(str(hd)), "__xa_vec_lit")):
            return xa_umac_rw_gs_vec(tl, depth, cons([1, hd], kstk))
        elif (symbolp(hd) and
            (al_equal(string_downcase(str(hd)), "unquote") or
                al_equal(string_downcase(str(hd)), "unquote-splicing")) and
            pairp(tl) and
            (tail(tl) is None)):
            if al_equal(depth, 0):
                return xa_umac_rw_gs_eval(head(tl), None, 0, cons([(3 if al_equal(string_downcase(str(hd)), "unquote-splicing") else 2), hd], kstk))
            else:
                return xa_umac_rw_gs_eval(head(tl), True, (depth - 1), cons([2, hd], kstk))
        elif (symbolp(hd) and
            al_equal(string_downcase(str(hd)), "quasiquote") and
            pairp(tl) and
            (tail(tl) is None)):
            return xa_umac_rw_gs_eval(head(tl), True, (depth + 1), cons([2, hd], kstk))
        else:
            return xa_umac_rw_gs_eval(hd, True, depth, cons([0, tl, True, depth], kstk))
    else:
        hd = head(expr)
        tl = tail(expr)
        if (symbolp(hd) and
            (al_equal(string_downcase(str(hd)), "quote") or
                al_equal(string_downcase(str(hd)), "__xa_vec_lit"))):
            return xa_umac_rw_gs_cont(expr, kstk)
        elif (symbolp(hd) and
            al_equal(string_downcase(str(hd)), "quasiquote") and
            pairp(tl) and
            (tail(tl) is None)):
            return xa_umac_rw_gs_eval(head(tl), True, 0, cons([2, hd], kstk))
        else:
            return xa_umac_rw_gs_eval(hd, None, 0, cons([0, tl, None, 0], kstk))

# Continuation dispatcher for the CPS auto-gensym/unquote-splicing macro body rewriter.
def xa_umac_rw_gs_cont(val, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            return xa_umac_rw_gs_eval(nth(1, fr), nth(2, fr), nth(3, fr), cons([1, val], rem))
        elif al_equal(kind, 1):
            return xa_umac_rw_gs_cont(cons(nth(1, fr), val), rem)
        elif al_equal(kind, 3):
            return xa_umac_rw_gs_cont([nth(1, fr), [sym("__xam_spl"), val]], rem)
        elif al_equal(kind, 4):
            return xa_umac_rw_gs_vec(nth(1, fr), nth(2, fr), cons([1, val], rem))
        else:
            return xa_umac_rw_gs_cont([nth(1, fr), val], rem)

# Parse the numeric expansion id out of a `__mg_<id>_<pfx>` gensym symbol name (returning `-1` on mismatch).
def xa_umac_parse_mg_id_loop(s, i, n, acc):
    if (i >= n):
        return -1
    else:
        c = al_at(s, i)
        if al_equal(c, 95):
            if (i > 5):
                return acc
            else:
                return -1
        elif ((c >= 48) and (c <= 57)):
            return xa_umac_parse_mg_id_loop(s, (i + 1), n, ((acc * 10) + (c - 48)))
        else:
            return -1

# Find the highest numeric `__mg_<id>_*` gensym id already present in user source so fresh gensyms never collide.
def xa_umac_max_mg_loop(stk, best):
    if (stk is None):
        return best
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            raw = str(x)
            n = al_len(raw)
            if ((n > 6) and al_num_eq(al_at(raw, 0), 95) and al_num_eq(al_at(raw, 1), 95)):
                s = string_downcase(raw)
                if al_equal(al_sub(s, 0, 5), "__mg_"):
                    v = xa_umac_parse_mg_id_loop(s, 5, n, 0)
                    return xa_umac_max_mg_loop(rem, (v if (v > best) else best))
                else:
                    return xa_umac_max_mg_loop(rem, best)
            else:
                return xa_umac_max_mg_loop(rem, best)
        elif pairp(x):
            return xa_umac_max_mg_loop(cons(head(x), cons(tail(x), rem)), best)
        elif vecp(x):
            return xa_umac_max_mg_loop(xa_umac_push_vec(x, 0, al_len(x), rem), best)
        else:
            return xa_umac_max_mg_loop(rem, best)

# Collect unique `__mg_<id>_*` symbol names across an AST so cross-wave/batch hygiene checks detect derived collisions.
def xa_umac_mg_uniq_loop(stk, seen, acc):
    if (stk is None):
        return acc
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            raw = str(x)
            n = al_len(raw)
            if ((n > 6) and al_num_eq(al_at(raw, 0), 95) and al_num_eq(al_at(raw, 1), 95)):
                s = string_downcase(raw)
                v = (xa_umac_parse_mg_id_loop(s, 5, n, 0) if al_equal(al_sub(s, 0, 5), "__mg_") else -1)
                if ((v >= 0) and (xa_sb_has_p(s, seen) is None)):
                    return xa_umac_mg_uniq_loop(rem, xa_avl_put(s, True, seen), cons(s, acc))
                else:
                    return xa_umac_mg_uniq_loop(rem, seen, acc)
            else:
                return xa_umac_mg_uniq_loop(rem, seen, acc)
        elif pairp(x):
            return xa_umac_mg_uniq_loop(cons(head(x), cons(tail(x), rem)), seen, acc)
        elif vecp(x):
            return xa_umac_mg_uniq_loop(xa_umac_push_vec(x, 0, al_len(x), rem), seen, acc)
        else:
            return xa_umac_mg_uniq_loop(rem, seen, acc)

# Insert a list of string keys into an AVL set for deduplicating gensym seed lists across batches.
def xa_umac_list_to_avl(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_umac_list_to_avl(tail(xs), xa_avl_put(head(xs), True, acc))

# Collect all literal `__mg_<id>_*` symbol names embedded inside a `defmacro` body so hygiene checks allow them.
def xa_umac_mg_ids_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            raw = str(x)
            n = al_len(raw)
            if ((n > 6) and al_num_eq(al_at(raw, 0), 95) and al_num_eq(al_at(raw, 1), 95)):
                s = string_downcase(raw)
                v = (xa_umac_parse_mg_id_loop(s, 5, n, 0) if al_equal(al_sub(s, 0, 5), "__mg_") else -1)
                return xa_umac_mg_ids_loop(rem, (cons(s, acc) if (v >= 0) else acc))
            else:
                return xa_umac_mg_ids_loop(rem, acc)
        elif pairp(x):
            return xa_umac_mg_ids_loop(cons(head(x), cons(tail(x), rem)), acc)
        elif vecp(x):
            return xa_umac_mg_ids_loop(xa_umac_push_vec(x, 0, al_len(x), rem), acc)
        else:
            return xa_umac_mg_ids_loop(rem, acc)

# Index generated `<struct>-<field>` and `<struct>-with-<field>` helper names back to their defining `struct` form (a
# dotted field list stops the walk; `xa-mac-validate-fields` reports it after expansion).
def xa_umac_add_struct_ops(sname, fields, f, hmap):
    if (not pairp(fields)):
        return hmap
    else:
        fl = head(fields)
        fn = string_downcase(str((head(fl) if pairp(fl) else fl)))
        __th_1 = hmap
        __th_2 = xa_avl_put((sname + ("-" + fn)), f, __th_1)
        __th_3 = xa_avl_put((sname + ("-with-" + fn)), f, __th_2)
        return xa_umac_add_struct_ops(sname, tail(fields), f, __th_3)

# Index generated ADT constructor variant names back to their defining `data` form.
def xa_umac_add_data_ops(vars, f, hmap):
    if (vars is None):
        return hmap
    else:
        v = head(vars)
        vn = string_downcase(str((head(v) if pairp(v) else v)))
        h1 = xa_avl_put(vn, f, hmap)
        return xa_umac_add_data_ops(tail(vars), f, h1)

# Index pure top-level `def`/`struct`/`data` definitions into value and type maps so macro waves pull only needed helpers.
def xa_umac_index_helpers_in(forms, vmap, tmap, allow_pre):
    if (forms is None):
        return cons(vmap, tmap)
    else:
        f = head(forms)
        if (pairp(f) and al_truthy(xa_proper_list_p(f)) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                (xa_list_len(f) >= 4) and
                (not (xa_def_hdr_name(nth(1, f)) is None))):
                sig = xa_split_defun_sig(tail(tail(tail(f))))
                nm = string_downcase(str(xa_def_hdr_name(nth(1, f))))
                if (al_truthy(nth(2, sig)) or al_truthy(xa_umac_xam_bad_p(nm, allow_pre))):
                    return xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                else:
                    return xa_umac_index_helpers_in(tail(forms), xa_avl_put(nm, f, vmap), tmap, allow_pre)
            elif (al_equal(hn, "type") and
                al_equal(xa_list_len(f), 3) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Type error")
                tn = nth(0, hinfo)
                if al_truthy(xa_umac_xam_bad_p(tn, allow_pre)):
                    return xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                else:
                    return xa_umac_index_helpers_in(tail(forms), vmap, xa_avl_put(tn, f, tmap), allow_pre)
            elif ((al_equal(hn, "struct") or al_equal(hn, "defstruct")) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Struct error")
                sn = nth(0, hinfo)
                if al_truthy(xa_umac_xam_bad_p(sn, allow_pre)):
                    return xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                else:
                    tpset = xa_str_list_to_avl(nth(2, hinfo), None)
                    fields = xa_mac_struct_fields_in_with(f, None, tpset)
                    v1 = xa_avl_put(("make-" + sn), f, xa_avl_put((sn + "-p"), f, vmap))
                    v2 = xa_umac_add_struct_ops(sn, fields, f, v1)
                    t1 = xa_avl_put(sn, f, tmap)
                    return xa_umac_index_helpers_in(tail(forms), v2, t1, allow_pre)
            elif (al_equal(hn, "data") and
                (xa_list_len(f) >= 3) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Data error")
                tn = nth(0, hinfo)
                if al_truthy(xa_umac_xam_bad_p(tn, allow_pre)):
                    return xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                else:
                    v1 = xa_avl_put((tn + "-p"), f, vmap)
                    v2 = xa_umac_add_data_ops(tail(tail(f)), f, v1)
                    t1 = xa_avl_put(tn, f, tmap)
                    return xa_umac_index_helpers_in(tail(forms), v2, t1, allow_pre)
            else:
                return xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
        else:
            return xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)

# Add one parameter or binding symbol (ignoring `&rest`) into a lexical-shadowing AVL set for macro dependency analysis.
def xa_umac_bind_one_avl(p, lex):
    s = (head(p) if pairp(p) else p)
    if (symbolp(s) and (not (s is None))):
        sn = string_downcase(str(s))
        if al_equal(sn, "&rest"):
            return lex
        else:
            return xa_avl_put(sn, True, lex)
    else:
        return lex

# Add all parameters from a proper or dotted parameter list into a lexical-shadowing AVL set.
def xa_umac_bind_ps_avl(ps, lex):
    if (ps is None):
        return lex
    elif pairp(ps):
        return xa_umac_bind_ps_avl(tail(ps), xa_umac_bind_one_avl(head(ps), lex))
    else:
        return xa_umac_bind_one_avl(ps, lex)

# Extract pattern-bound variable names (excluding `_`) from `match`/`recv-match` patterns into a shadowing AVL set;
# a nested `else` binds like any name (a bare top-level `else` head is handled by `xa-umac-clause-pat-lex-avl`).
def xa_umac_pat_lex_avl(stk, lex):
    if (stk is None):
        return lex
    else:
        p = head(stk)
        rem = tail(stk)
        if ((p is None) or al_eq(p, True) or numberp(p) or stringp(p)):
            return xa_umac_pat_lex_avl(rem, lex)
        elif symbolp(p):
            sn = string_downcase(str(p))
            if al_equal(sn, "_"):
                return xa_umac_pat_lex_avl(rem, lex)
            else:
                return xa_umac_pat_lex_avl(rem, xa_avl_put(sn, True, lex))
        elif pairp(p):
            if (symbolp(head(p)) and
                (al_equal(string_downcase(str(head(p))), "quote") or
                    al_equal(string_downcase(str(head(p))), "__xa_vec_lit"))):
                return xa_umac_pat_lex_avl(rem, lex)
            else:
                return xa_umac_pat_lex_avl(xa_mod_push_any(tail(p), rem), lex)
        else:
            return xa_umac_pat_lex_avl(rem, lex)

# Shadowing set of one clause pattern: a bare top-level `else` catch-all binds nothing (matching
# `xa-mac-norm-top-else`); any other pattern contributes every variable it binds, nested `else` included.
def xa_umac_clause_pat_lex_avl(pat, lex):
    if (symbolp(pat) and (not (pat is None)) and al_equal(string_downcase(str(pat)), "else")):
        return lex
    else:
        return xa_umac_pat_lex_avl([pat], lex)

# Push a proper or dotted list of expressions paired with a lexical-shadowing set onto the symbol-scanner worklist.
def xa_umac_push_lex_list(xs, lex, stk):
    if (xs is None):
        return stk
    elif pairp(xs):
        return xa_umac_push_lex_list(tail(xs), lex, cons(cons(head(xs), lex), stk))
    else:
        return cons(cons(xs, lex), stk)

# Walk a `quasiquote` template tracking nesting depth and queue only evaluated `unquote`/`unquote-splicing` expressions.
def xa_umac_push_qq_unq(stk, lex, out):
    if (stk is None):
        return out
    else:
        it = head(stk)
        rem = tail(stk)
        e = head(it)
        d = tail(it)
        if (pairp(e) is None):
            return xa_umac_push_qq_unq(rem, lex, out)
        else:
            hd = head(e)
            tl = tail(e)
            if (symbolp(hd) and al_equal(string_downcase(str(hd)), "__xa_vec_lit")):
                return xa_umac_push_qq_unq(xa_chk_push_qq_list(tl, d, rem), lex, out)
            elif (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "unquote") or
                    al_equal(string_downcase(str(hd)), "unquote-splicing")) and
                pairp(tl) and
                (tail(tl) is None)):
                if al_equal(d, 0):
                    return xa_umac_push_qq_unq(rem, lex, cons(cons(head(tl), lex), out))
                else:
                    return xa_umac_push_qq_unq(cons(cons(head(tl), (d - 1)), rem), lex, out)
            elif (symbolp(hd) and
                al_equal(string_downcase(str(hd)), "quasiquote") and
                pairp(tl) and
                (tail(tl) is None)):
                return xa_umac_push_qq_unq(cons(cons(head(tl), (d + 1)), rem), lex, out)
            else:
                return xa_umac_push_qq_unq(cons(cons(hd, d), cons(cons(tl, d), rem)), lex, out)

# Queue `let`/`let*`/`par-let` binding RHSs with appropriate shadowing and return the extended body lexical set.
def xa_umac_scan_let_bnds(bnds, lex, blex, is_st, stk):
    if (pairp(bnds) is None):
        return cons(stk, blex)
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b)) and (tail(tail(b)) is None)):
            s1 = cons(cons(nth(1, b), (blex if al_truthy(is_st) else lex)), stk)
            nb = xa_umac_bind_one_avl(head(b), blex)
            return xa_umac_scan_let_bnds(tail(bnds), lex, nb, is_st, s1)
        else:
            nb = (xa_umac_bind_one_avl(head(b), blex) if pairp(b) else xa_umac_bind_one_avl(b, blex))
            return xa_umac_scan_let_bnds(tail(bnds), lex, nb, is_st, stk)

# Queue all `case` clause bodies (skipping datum heads) for macro-helper reachability scanning.
def xa_umac_scan_case_cls(cls, lex, stk):
    if (pairp(cls) is None):
        return stk
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_umac_scan_case_cls(tail(cls), lex, xa_umac_push_lex_list(tail(cl), lex, stk))
        else:
            return xa_umac_scan_case_cls(tail(cls), lex, stk)

# Queue non-builtin constructor heads appearing inside `match` patterns so their defining `data`/`struct` forms are pulled in.
def xa_umac_push_pat_ctors(pstk, lex, stk):
    if (pstk is None):
        return stk
    else:
        p = head(pstk)
        rem = tail(pstk)
        if (pairp(p) is None):
            return xa_umac_push_pat_ctors(rem, lex, stk)
        else:
            hd = head(p)
            if (symbolp(hd) is None):
                return xa_umac_push_pat_ctors(rem, lex, stk)
            else:
                hn = string_downcase(str(hd))
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_umac_push_pat_ctors(rem, lex, stk)
                elif (al_equal(hn, "or") or
                    al_equal(hn, "cons") or
                    al_equal(hn, "list") or
                    al_equal(hn, "vec") or
                    al_equal(hn, "and") or
                    al_equal(hn, "as")):
                    return xa_umac_push_pat_ctors(xa_mod_push_any(tail(p), rem), lex, stk)
                else:
                    return xa_umac_push_pat_ctors(xa_mod_push_any(tail(p), rem), lex, cons(cons(hd, lex), stk))

# Queue `match`/`recv-match` clause patterns, `:after` timeouts, and bodies with pattern-bound variables shadowed.
def xa_umac_scan_match_cls(cls, isrecv, lex, stk):
    if (pairp(cls) is None):
        return stk
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xa_umac_scan_match_cls(tail(cls), isrecv, lex, stk)
        else:
            pat = head(cl)
            crem = tail(cl)
            if (al_truthy(isrecv) and
                pairp(pat) and
                symbolp(head(pat)) and
                al_equal(string_downcase(str(head(pat))), ":after") and
                pairp(tail(pat))):
                return xa_umac_scan_match_cls(tail(cls), isrecv, lex, cons(cons(nth(1, pat), lex), xa_umac_push_lex_list(crem, lex, stk)))
            else:
                nlex = xa_umac_clause_pat_lex_avl(pat, lex)
                stk1 = xa_umac_push_pat_ctors([pat], lex, xa_umac_push_lex_list(crem, nlex, stk))
                return xa_umac_scan_match_cls(tail(cls), isrecv, lex, stk1)

# Collect free symbols referenced in evaluated positions (respecting quotes, quasiquotes, `let`, `lambda`, `match`) for helper reachability.
def xa_umac_scan_eval_syms(stk, out):
    if (stk is None):
        return out
    else:
        it = head(stk)
        rem = tail(stk)
        e = head(it)
        lex = tail(it)
        if symbolp(e):
            sn = string_downcase(str(e))
            if (not (xa_avl_get(sn, lex) is None)):
                return xa_umac_scan_eval_syms(rem, out)
            else:
                return xa_umac_scan_eval_syms(rem, cons(sn, out))
        elif (pairp(e) is None):
            return xa_umac_scan_eval_syms(rem, out)
        elif (symbolp(head(e)) is None):
            return xa_umac_scan_eval_syms(xa_umac_push_lex_list(e, lex, rem), out)
        else:
            hd = head(e)
            args = tail(e)
            hn = string_downcase(str(head(e)))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_umac_scan_eval_syms(rem, out)
            elif (al_equal(hn, "quasiquote") and pairp(args) and (tail(args) is None)):
                return xa_umac_scan_eval_syms(xa_umac_push_qq_unq([cons(head(args), 0)], lex, rem), out)
            elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and pairp(args)):
                pr = xa_umac_scan_let_bnds(head(args), lex, lex, al_equal(hn, "let*"), rem)
                return xa_umac_scan_eval_syms(xa_umac_push_lex_list(tail(args), tail(pr), head(pr)), out)
            elif ((al_equal(hn, "mv-let") or al_equal(hn, "bind")) and pairp(args) and pairp(tail(args))):
                nlex = xa_umac_bind_ps_avl(head(args), lex)
                return xa_umac_scan_eval_syms(cons(cons(nth(1, args), lex), xa_umac_push_lex_list(tail(tail(args)), nlex, rem)), out)
            elif (al_equal(hn, "lambda") and pairp(args)):
                nlex = xa_umac_bind_ps_avl(head(args), lex)
                return xa_umac_scan_eval_syms(xa_umac_push_lex_list(tail(args), nlex, rem), out)
            elif (al_equal(hn, "case") and pairp(args)):
                return xa_umac_scan_eval_syms(cons(cons(head(args), lex), xa_umac_scan_case_cls(tail(args), lex, rem)), out)
            elif (al_equal(hn, "match") and pairp(args)):
                return xa_umac_scan_eval_syms(cons(cons(head(args), lex), xa_umac_scan_match_cls(tail(args), None, lex, rem)), out)
            elif al_equal(hn, "recv-match"):
                return xa_umac_scan_eval_syms(xa_umac_scan_match_cls(args, True, lex, rem), out)
            else:
                return xa_umac_scan_eval_syms(cons(cons(hd, lex), xa_umac_push_lex_list(args, lex, rem)), out)

# Collect all symbols appearing anywhere (including inside quotes/types/vectors) in an AST subtree.
def xa_umac_all_syms_loop(stk, out):
    if (stk is None):
        return out
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            return xa_umac_all_syms_loop(rem, cons(string_downcase(str(e)), out))
        elif pairp(e):
            return xa_umac_all_syms_loop(cons(head(e), cons(tail(e), rem)), out)
        elif vecp(e):
            return xa_umac_all_syms_loop(xa_umac_push_vec(e, 0, al_len(e), rem), out)
        else:
            return xa_umac_all_syms_loop(rem, out)

# Tag symbol names with `t` (type-namespace lookup) for the macro helper reachability worklist.
def xa_umac_tag_type_syms(syms, acc):
    if (syms is None):
        return acc
    else:
        return xa_umac_tag_type_syms(tail(syms), cons(cons(True, head(syms)), acc))

# Tag symbol names with `nil` (value-namespace lookup) for the macro helper reachability worklist.
def xa_umac_tag_val_syms(syms, acc):
    if (syms is None):
        return acc
    else:
        return xa_umac_tag_val_syms(tail(syms), cons(cons(None, head(syms)), acc))

# Collect type-namespace symbols referenced in a `struct` definition's field annotations.
def xa_umac_struct_field_type_syms(fields, acc):
    if (pairp(fields) is None):
        return acc
    else:
        fl = head(fields)
        if (pairp(fl) and pairp(tail(fl))):
            return xa_umac_struct_field_type_syms(tail(fields), xa_umac_tag_type_syms(xa_umac_all_syms_loop([nth(1, fl)], None), acc))
        else:
            return xa_umac_struct_field_type_syms(tail(fields), acc)

# Collect type-namespace symbols referenced in a `data` ADT's variant field annotations.
def xa_umac_data_var_type_syms(vars, acc):
    if (pairp(vars) is None):
        return acc
    else:
        v = head(vars)
        if (pairp(v) and pairp(tail(v))):
            return xa_umac_data_var_type_syms(tail(vars), xa_umac_struct_field_type_syms(tail(v), acc))
        else:
            return xa_umac_data_var_type_syms(tail(vars), acc)

# Collect type-namespace symbols referenced in a function's parameter type annotations.
def xa_umac_param_type_syms(ps, acc):
    if (pairp(ps) is None):
        return acc
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p))):
            return xa_umac_param_type_syms(tail(ps), xa_umac_tag_type_syms(xa_umac_all_syms_loop([nth(1, p)], None), acc))
        else:
            return xa_umac_param_type_syms(tail(ps), acc)

# Queue parameter refinement-predicate expressions so helpers they invoke are pulled into the macro sandbox.
def xa_umac_param_ref_evals(ps, lex, stk):
    if (pairp(ps) is None):
        return stk
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p)))):
            return xa_umac_param_ref_evals(tail(ps), lex, cons(cons(nth(2, p), lex), stk))
        else:
            return xa_umac_param_ref_evals(tail(ps), lex, stk)

# Check whether a return type annotation carries a refinement predicate.
def xa_umac_ret_ref_p(rt):
    return al_bool((not (tail(xa_split_ret_refinement_in(rt, None, None)) is None)))

# Collect type-namespace symbols referenced inside a return-type annotation.
def xa_umac_ret_type_syms(rt, acc):
    return xa_umac_tag_type_syms(xa_umac_all_syms_loop([rt], None), acc)

# Queue a return-type refinement predicate (with `result` shadowed) for macro helper reachability.
def xa_umac_ret_ref_evals(rt, lex, stk):
    if al_truthy(xa_umac_ret_ref_p(rt)):
        return cons(cons(nth(1, rt), xa_avl_put("result", True, lex)), stk)
    else:
        return stk

# Filter symbols down to ADT constructors so `data` definitions referenced in macro/helper bodies are pulled in.
def xa_umac_filter_data_syms(syms, vmap, acc):
    if (syms is None):
        return acc
    else:
        nm = head(syms)
        hit = xa_avl_get(nm, vmap)
        if ((not (hit is None)) and
            pairp(tail(hit)) and
            symbolp(head(tail(hit))) and
            al_equal(string_downcase(str(head(tail(hit)))), "data")):
            return xa_umac_filter_data_syms(tail(syms), vmap, cons(cons(None, nm), acc))
        else:
            return xa_umac_filter_data_syms(tail(syms), vmap, acc)

# Gather type-annotation, refinement-predicate, and ADT-constructor dependencies of a reachable macro helper form.
def xa_umac_helper_extra_syms(hf, vmap):
    hhd = string_downcase(str(head(hf)))
    if (al_equal(hhd, "struct") or al_equal(hhd, "defstruct")):
        return xa_umac_struct_field_type_syms(tail(tail(hf)), None)
    elif al_equal(hhd, "data"):
        return xa_umac_data_var_type_syms(tail(tail(hf)), None)
    elif al_equal(hhd, "type"):
        return xa_umac_tag_type_syms(xa_umac_all_syms_loop([nth(2, hf)], None), None)
    elif (al_equal(hhd, "def") or
        al_equal(hhd, "defun") or
        al_equal(hhd, "def-") or
        al_equal(hhd, "defun-local")):
        sig = xa_split_defun_sig(tail(tail(tail(hf))))
        hlex = xa_umac_bind_ps_avl(nth(2, hf), None)
        ts1 = xa_umac_param_type_syms(nth(2, hf), None)
        ts2 = (xa_umac_ret_type_syms(nth(1, sig), ts1) if al_truthy(head(sig)) else ts1)
        rstk0 = xa_umac_param_ref_evals(nth(2, hf), hlex, None)
        rstk = (xa_umac_ret_ref_evals(nth(1, sig), hlex, rstk0) if al_truthy(head(sig)) else rstk0)
        rsyms = xa_umac_tag_val_syms(xa_umac_scan_eval_syms(rstk, None), ts2)
        hbody = nth(4, sig)
        return xa_umac_filter_data_syms(xa_umac_all_syms_loop([hbody], None), vmap, rsyms)
    else:
        return None

# Transitive reachability closure finding all pure `def`/`struct`/`data` helpers needed by a macro (failing if it depends on an unexpanded macro).
def xa_umac_reach_loop(todo, vmap, tmap, all_mset, vseen, tseen, forms_acc):
    if (todo is None):
        return cons(True, forms_acc)
    else:
        it = head(todo)
        is_treq = head(it)
        nm = tail(it)
        rem = tail(todo)
        if al_truthy(is_treq):
            if (not (xa_avl_get(nm, tseen) is None)):
                return xa_umac_reach_loop(rem, vmap, tmap, all_mset, vseen, tseen, forms_acc)
            else:
                hit = xa_avl_get(nm, tmap)
                if (hit is None):
                    return xa_umac_reach_loop(rem, vmap, tmap, all_mset, vseen, xa_avl_put(nm, True, tseen), forms_acc)
                else:
                    hf = tail(hit)
                    hnm0 = string_downcase(str((head(nth(1, hf)) if pairp(nth(1, hf)) else nth(1, hf))))
                    already = al_bool((not (xa_avl_get(hnm0, tseen) is None)))
                    tseen1 = xa_avl_put(nm, True, xa_avl_put(hnm0, True, tseen))
                    facc1 = (forms_acc if al_truthy(already) else cons(hf, forms_acc))
                    hsyms = (None if al_truthy(already) else xa_umac_helper_extra_syms(hf, vmap))
                    return xa_umac_reach_loop(xa_rev_prepend(hsyms, rem), vmap, tmap, all_mset, vseen, tseen1, facc1)
        elif (not (xa_avl_get(nm, all_mset) is None)):
            return cons(None, None)
        elif (not (xa_avl_get(nm, vseen) is None)):
            return xa_umac_reach_loop(rem, vmap, tmap, all_mset, vseen, tseen, forms_acc)
        else:
            hit = xa_avl_get(nm, vmap)
            if (hit is None):
                return xa_umac_reach_loop(rem, vmap, tmap, all_mset, xa_avl_put(nm, True, vseen), tseen, forms_acc)
            else:
                hf = tail(hit)
                hhd = string_downcase(str(head(hf)))
                is_type = (
                    al_equal(hhd, "struct") or
                    (al_equal(hhd, "defstruct") or (al_equal(hhd, "data") or al_equal(hhd, "type")))
                )
                hnm0 = string_downcase(str((head(nth(1, hf)) if pairp(nth(1, hf)) else nth(1, hf))))
                vseen1 = (
                    xa_avl_put(nm, True, vseen)
                    if al_truthy(is_type)
                    else xa_avl_put(nm, True, xa_avl_put(hnm0, True, vseen))
                )
                tseen1 = (xa_avl_put(hnm0, True, tseen) if al_truthy(is_type) else tseen)
                already = (
                    al_bool((not (xa_avl_get(hnm0, tseen) is None)))
                    if al_truthy(is_type)
                    else al_bool((not (xa_avl_get(hnm0, vseen) is None)))
                )
                facc1 = (forms_acc if al_truthy(already) else cons(hf, forms_acc))
                is_def = (
                    al_equal(hhd, "def") or
                    (al_equal(hhd, "defun") or (al_equal(hhd, "def-") or al_equal(hhd, "defun-local")))
                )
                hbody = (
                    nth(4, xa_split_defun_sig(tail(tail(tail(hf)))))
                    if (al_truthy(is_def) and (already is None))
                    else None
                )
                hlex = (xa_umac_bind_ps_avl(nth(2, hf), None) if (al_truthy(is_def) and (already is None)) else None)
                hsyms0 = (
                    None
                    if al_truthy(already)
                    else xa_umac_tag_val_syms(xa_umac_scan_eval_syms(xa_umac_push_lex_list(hbody, hlex, None), None), None)
                )
                hsyms1 = (
                    xa_umac_filter_type_syms(xa_umac_all_syms_loop([hbody], None), tmap, hsyms0)
                    if (al_truthy(is_def) and (already is None))
                    else hsyms0
                )
                hsyms = (None if al_truthy(already) else xa_rev_prepend(xa_umac_helper_extra_syms(hf, vmap), hsyms1))
                return xa_umac_reach_loop(xa_rev_prepend(hsyms, rem), vmap, tmap, all_mset, vseen1, tseen1, facc1)

# Deduplicate reachable helper forms across multiple ready macros in the same expansion wave.
def xa_umac_merge_helpers(hfs, hseen, acc):
    if (hfs is None):
        return cons(hseen, acc)
    else:
        hf = head(hfs)
        hhd = string_downcase(str(head(hf)))
        is_type = (
            al_equal(hhd, "struct") or
            (al_equal(hhd, "defstruct") or (al_equal(hhd, "data") or al_equal(hhd, "type")))
        )
        hnm0 = string_downcase(str((head(nth(1, hf)) if pairp(nth(1, hf)) else nth(1, hf))))
        vs = head(hseen)
        ts = tail(hseen)
        if al_truthy(is_type):
            if (not (xa_avl_get(hnm0, ts) is None)):
                return xa_umac_merge_helpers(tail(hfs), hseen, acc)
            else:
                return xa_umac_merge_helpers(tail(hfs), cons(vs, xa_avl_put(hnm0, True, ts)), cons(hf, acc))
        elif (not (xa_avl_get(hnm0, vs) is None)):
            return xa_umac_merge_helpers(tail(hfs), hseen, acc)
        else:
            return xa_umac_merge_helpers(tail(hfs), cons(xa_avl_put(hnm0, True, vs), ts), cons(hf, acc))

# Validate and collect all top-level `defmacro` definitions, rejecting reserved names, duplicates, capability annotations, and bad params.
def xa_umac_collect_macros(forms, mset, macs):
    if (forms is None):
        return cons(mset, reverse(macs))
    else:
        f = head(forms)
        if al_truthy(xa_umac_form_is_defmacro_p(f)):
            if ((xa_proper_list_p(f) is None) or (xa_list_len(f) < 4) or (symbolp(nth(1, f)) is None)):
                raise RuntimeError("Malformed defmacro: expected (defmacro name (params...) body...)")
            else:
                mnm = string_downcase(str(nth(1, f)))
                body = tail(tail(tail(f)))
                if al_truthy(xa_umac_reserved_p(mnm)):
                    raise RuntimeError(("Cannot define defmacro with reserved name: " + mnm))
                elif (not (xa_avl_get(mnm, mset) is None)):
                    raise RuntimeError(("Duplicate defmacro: " + mnm))
                elif (pairp(tail(body)) and al_truthy(xa_umac_cap_spec_p(head(body)))):
                    raise RuntimeError(("defmacro must be pure; capability annotations are not allowed on " + mnm))
                else:
                    _pchk = xa_umac_parse_params_loop(nth(2, f), None, None, mnm)
                    return xa_umac_collect_macros(tail(forms), xa_avl_put(mnm, True, mset), cons(f, macs))
        else:
            return xa_umac_collect_macros(tail(forms), mset, macs)

# Filter symbol names against `tmap` so type aliases and structs referenced in `defmacro`/helper `let` bindings are pulled into the sandbox.
def xa_umac_filter_type_syms(syms, tmap, acc):
    if (syms is None):
        return acc
    else:
        nm = head(syms)
        if (not (xa_avl_get(nm, tmap) is None)):
            return xa_umac_filter_type_syms(tail(syms), tmap, cons(cons(True, nm), acc))
        else:
            return xa_umac_filter_type_syms(tail(syms), tmap, acc)

# Partition active macros into those ready to compile now (no dependencies on unexpanded macros) and those deferred to later waves.
def xa_umac_split_ready(macs, all_mset, vmap, tmap, ready, defer, hseen, hacc):
    if (macs is None):
        return [reverse(ready), reverse(defer), reverse(hacc)]
    else:
        mf = head(macs)
        body = tail(tail(tail(mf)))
        mlex = xa_umac_bind_ps_avl(nth(2, mf), None)
        all_s = xa_umac_all_syms_loop([body], None)
        bsyms0 = xa_umac_tag_val_syms(xa_umac_scan_eval_syms(xa_umac_push_lex_list(body, mlex, None), None), None)
        bsyms1 = xa_umac_filter_data_syms(all_s, vmap, bsyms0)
        bsyms = xa_umac_filter_type_syms(all_s, tmap, bsyms1)
        rr = xa_umac_reach_loop(bsyms, vmap, tmap, all_mset, None, None, None)
        if (head(rr) is None):
            return xa_umac_split_ready(tail(macs), all_mset, vmap, tmap, ready, cons(mf, defer), hseen, hacc)
        else:
            mg = xa_umac_merge_helpers(tail(rr), hseen, hacc)
            return xa_umac_split_ready(tail(macs), all_mset, vmap, tmap, cons(mf, ready), defer, head(mg), tail(mg))

# Generate `let` bindings extracting fixed and `&rest` macro arguments from `__xam_args` inside a compiled macro function.
def xa_umac_build_bnds(fixed, rest_sym, idx, acc):
    if (fixed is None):
        return reverse(
            (
                acc
                if (rest_sym is None)
                else cons([rest_sym, [sym("__xam_drop"), idx, sym("__xam_args")]], acc)
            )
        )
    else:
        return xa_umac_build_bnds(tail(fixed), rest_sym, (idx + 1), cons([head(fixed), [sym("nth"), idx, sym("__xam_args")]], acc))

# Lower one `defmacro` form into a sandbox-runnable `(def __xam_m<idx> (__xam_args __xam_mid) ...)` with arity check and gensym rewrite.
def xa_umac_compile_one(idx, mf):
    mname = string_downcase(str(nth(1, mf)))
    ps = xa_umac_parse_params_loop(nth(2, mf), None, None, mname)
    fixed = head(ps)
    rest_sym = tail(ps)
    nfix = xa_list_len(fixed)
    raw_body = tail(tail(tail(mf)))
    body0 = (head(raw_body) if (tail(raw_body) is None) else cons(sym("progn"), raw_body))
    body1 = xa_umac_rw_gs_eval(body0, None, 0, None)
    bnds = xa_umac_build_bnds(fixed, rest_sym, 0, None)
    inner = (body1 if (bnds is None) else [sym("let"), bnds, body1])
    chk = (
        [
            sym("if"),
            [sym("not"), [sym("fx="), [sym("__xam_len"), sym("__xam_args"), 0], nfix]],
            [sym("error"), ("Macro " + (mname + (" expects " + (str(nfix) + " arg(s)"))))],
            inner
        ]
        if (rest_sym is None)
        else [
            sym("if"),
            [sym("fx<"), [sym("__xam_len"), sym("__xam_args"), 0], nfix],
            [sym("error"), ("Macro " + (mname + (" expects at least " + (str(nfix) + " arg(s)"))))],
            inner
        ]
    )
    fn_sym = string_to_symbol(("__xam_m" + str(idx)))
    return [sym("def"), fn_sym, [sym("__xam_args"), sym("__xam_mid")], chk]

# Pack every private module symbol in `privmap` into one `"\n<sym>\t<mod>\n..."` lookup string (O(1) sandbox AST size).
def xa_umac_priv_pack(ks, privmap, acc):
    if (ks is None):
        if (acc is None):
            return ""
        else:
            return xa_join_rev(cons("\n", acc))
    else:
        k = head(ks)
        vh = xa_avl_get(k, privmap)
        return xa_umac_priv_pack(tail(ks), privmap, (
            cons(tail(vh), cons("\t", cons(k, cons("\n", acc))))
            if ((not (vh is None)) and stringp(tail(vh)))
            else acc
        ))

# Collect lowercase names of `defmacro` forms appearing before `__xa_xao_unit_sep__` in an XAO prelude-prefixed wave.
def xa_xao_before_sep_macs(forms, acc):
    if (forms is None):
        return None
    else:
        f = head(forms)
        if (pairp(f) and al_equal(head(f), sym("__xa_xao_unit_sep__"))):
            return acc
        elif (al_truthy(xa_umac_form_is_defmacro_p(f)) and pairp(tail(f)) and symbolp(nth(1, f))):
            return xa_xao_before_sep_macs(tail(forms), xa_avl_put(string_downcase(str(nth(1, f))), True, acc))
        else:
            return xa_xao_before_sep_macs(tail(forms), acc)

# Replace the `authcounts` slot of the first `__xa_mod_priv_meta` record in `forms` after ready macros consume their slots.
def xa_mod_update_privmeta(forms, authcounts, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "__xa_mod_priv_meta") and
            pairp(tail(f)) and
            pairp(tail(tail(f)))):
            return xa_append_fast(reverse(cons([sym("__xa_mod_priv_meta"), nth(1, f), authcounts], acc)), tail(forms))
        else:
            return xa_mod_update_privmeta(tail(forms), authcounts, cons(f, acc))

# Compile a wave of ready macros plus the generated `__xam_is`, `__xam_call`, `__xam_defids`, `__xam_priv_mod`, and
# `__xam_mac_mod` dispatchers, consuming `mac:` authcounts and returning `(compiled-fns . updated-authcounts)`.
def xa_umac_compile_ready(ready, idx, fns_acc, disp_acc, is_acc, ids_acc, privmap, hasauth, authcounts, pre_mset, mmod_acc):
    if (ready is None):
        is_fn = [sym("def"), sym("__xam_is"), [sym("h")], cons(sym("or"), reverse(is_acc))]
        disp_fn = [
            sym("def"),
            sym("__xam_call"),
            [sym("h"), sym("a"), sym("m")],
            cons(
                sym("cond"),
                reverse(cons([True, [sym("error"), [sym("cat"), "Unknown macro: ", sym("h")]]], disp_acc))
            )
        ]
        ids_fn = [
            sym("def"),
            sym("__xam_defids"),
            [sym("h")],
            cons(sym("cond"), reverse(cons([True, None], ids_acc)))
        ]
        pks = (None if (privmap is None) else xa_avl_keys_stk([privmap], None))
        pstr = ("" if (pks is None) else xa_umac_priv_pack(pks, privmap, None))
        mstr = ("" if (mmod_acc is None) else xa_join_rev(cons("\n", mmod_acc)))
        pmod_fn = [
            sym("def"),
            sym("__xam_priv_mod"),
            [sym("s")],
            (None if al_equal(al_len(pstr), 0) else [sym("__xam_tbl_get"), pstr, sym("s")])
        ]
        mmod_fn = [
            sym("def"),
            sym("__xam_mac_mod"),
            [sym("h")],
            (None if al_equal(al_len(mstr), 0) else [sym("__xam_tbl_get"), mstr, sym("h")])
        ]
        return cons(xa_append_fast(reverse(fns_acc), [is_fn, disp_fn, ids_fn, pmod_fn, mmod_fn]), authcounts)
    else:
        mf = head(ready)
        mname = string_downcase(str(nth(1, mf)))
        fn_sym = string_to_symbol(("__xam_m" + str(idx)))
        fdef = xa_umac_compile_one(idx, mf)
        dcl = [[sym("equal"), sym("h"), mname], [fn_sym, sym("a"), sym("m")]]
        icl = [sym("equal"), sym("h"), mname]
        mids = xa_umac_mg_ids_loop([tail(tail(tail(mf)))], None)
        idcl = [[sym("equal"), sym("h"), mname], [sym("quote"), mids]]
        is_pre = (al_bool((not (pre_mset is None))) and al_bool((not (xa_avl_get(mname, pre_mset) is None))))
        is_xamp = xa_mod_xam_mangled_p(mname)
        ownm0 = (None if (al_truthy(is_pre) or al_truthy(is_xamp)) else xa_mod_priv_of_fn(mname))
        mkey = (("mac:" + mname) if ((not (ownm0 is None)) and al_truthy(hasauth)) else None)
        mhit = (None if (mkey is None) else xa_avl_get(mkey, authcounts))
        _redef = (
            raise_err(("Module error: identifier cannot contain '/': " + str(nth(1, mf))))
            if ((not (mhit is None)) and (tail(mhit) <= 0))
            else True
        )
        ownm = (ownm0 if ((not (mhit is None)) and (tail(mhit) > 0)) else None)
        ac2 = (authcounts if (ownm is None) else xa_avl_put(mkey, (tail(mhit) - 1), authcounts))
        nmmod = (mmod_acc if (ownm is None) else cons(ownm, cons("\t", cons(mname, cons("\n", mmod_acc)))))
        return xa_umac_compile_ready(tail(ready), (idx + 1), cons(fdef, fns_acc), cons(dcl, disp_acc), cons(icl, is_acc), cons(idcl, ids_acc), privmap, hasauth, ac2, pre_mset, nmmod)

# Return the embedded Stage-0 source string of the sandboxed CPS macro-expansion walker (`__xam_ev`, `__xam_co`, hygiene checks).
def xa_umac_walker_src():
    return xa_join_rev(
        (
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
                                                                                                                                                (
                                                                                                                                                    lambda __th_18:
                                                                                                                                                        (
                                                                                                                                                            lambda __th_19:
                                                                                                                                                                (
                                                                                                                                                                    lambda __th_20:
                                                                                                                                                                        (
                                                                                                                                                                            lambda __th_21:
                                                                                                                                                                                (
                                                                                                                                                                                    lambda __th_22:
                                                                                                                                                                                        (
                                                                                                                                                                                            lambda __th_23:
                                                                                                                                                                                                (
                                                                                                                                                                                                    lambda __th_24:
                                                                                                                                                                                                        (
                                                                                                                                                                                                            lambda __th_25:
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    lambda __th_26:
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            lambda __th_27:
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    lambda __th_28:
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            lambda __th_29:
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    lambda __th_30:
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            lambda __th_31:
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    lambda __th_32:
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            lambda __th_33:
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    lambda __th_34:
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            lambda __th_35:
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    lambda __th_36:
                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                            lambda __th_37:
                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                    lambda __th_38:
                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                            lambda __th_39:
                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                    lambda __th_40:
                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                            lambda __th_41:
                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                    lambda __th_42:
                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                            lambda __th_43:
                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                    lambda __th_44:
                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                            lambda __th_45:
                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                    lambda __th_46:
                                                                                                                                                                                                                                                                                                                                                                                        cons(
                                                                                                                                                                                                                                                                                                                                                                                            "(def __xam_expand_batch_flat (pairs start-id start-tot seed-mgs) (let ((r (__xam_expand_batch pairs start-id start-tot seed-mgs))) (list (__xam_flat_l (list (car r)) nil) (nth 1 r) (nth 2 r))))\n",
                                                                                                                                                                                                                                                                                                                                                                                            __th_46
                                                                                                                                                                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                                                                                                                                                                        "(def __xam_flat_l (stk out) (if (null stk) out (let ((x (car stk)) (rem (cdr stk))) (cond ((pairp x) (__xam_flat_l (cons (cdr x) (cons (car x) rem)) (cons 0 out))) ((vecp x) (__xam_flat_l (__xam_push_vec x 0 (len x) rem) (cons (fx+ (len x) 1) out))) (t (__xam_flat_l rem (cons (list x) out)))))))\n",
                                                                                                                                                                                                                                                                                                                                                                                        __th_45
                                                                                                                                                                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                                                                                                                                                "(def __xam_expand_batch (pairs start-id start-tot seed-mgs) (__xam_expand_batch_l pairs start-id (cons start-tot (__xam_ids_put seed-mgs (__xam_mg_collect (list pairs) (make-map)))) nil))\n",
                                                                                                                                                                                                                                                                                                                                                                                __th_44
                                                                                                                                                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                                                                                                                                                        "(def __xam_expand_batch_l (pairs mid tot acc) (if (null pairs) (list (reverse acc) mid (car tot)) (let* ((p (car pairs)) (r (__xam_top_loop (list (cdr p)) mid tot nil))) (__xam_expand_batch_l (cdr pairs) (nth 1 r) (nth 2 r) (cons (cons (car p) (car r)) acc)))))\n",
                                                                                                                                                                                                                                                                                                                                                                        __th_43
                                                                                                                                                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                                                                                                                                "(def __xam_top_loop (todo mid tot acc) (if (null todo) (list (reverse acc) mid tot) (let ((f (car todo)) (rem (cdr todo))) (if (and (pairp f) (symbolp (car f))) (let ((hn (string-downcase (str (car f))))) (cond ((equal hn \"module\") (error \"Macro expansion cannot emit (module ...) declarations\")) ((equal hn \"import\") (error \"Macro expansion cannot emit (import ...) declarations\")) ((equal hn \"defmacro\") (if (and (pairp (cdr f)) (symbolp (nth 1 f)) (__xam_is (string-downcase (str (nth 1 f))))) (__xam_top_loop rem mid tot acc) (if (and (__xam_has_mac f) (fx>= (__xam_len f 0) 4)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r (__xam_ev_list (cdr (cdr (cdr f))) lex mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (cons (car f) (cons (nth 1 f) (cons (nth 2 f) (car r)))) acc))) (__xam_top_loop rem mid tot (cons f acc))))) ((__xam_is hn) (let* ((r (__xam_exp_top_mac f 0 mid tot)) (ef (car r)) (m1 (nth 1 r)) (t1 (nth 2 r))) (if (and (pairp ef) (symbolp (car ef)) (equal (string-downcase (str (car ef))) \"progn\") (fx>= (__xam_len ef 0) 1)) (__xam_top_loop (append (cdr ef) rem) m1 t1 acc) (__xam_top_loop (cons ef rem) m1 t1 acc)))) ((and (equal hn \"progn\") (fx>= (__xam_len f 0) 1)) (__xam_top_loop (append (cdr f) rem) mid tot acc)) ((or (equal hn \"struct\") (equal hn \"defstruct\") (equal hn \"data\") (equal hn \"type\") (equal hn \"trait\") (equal hn \"export\") (equal hn \"extern-c\") (equal hn \"export-c\") (equal hn \"__xa_struct_meta\") (equal hn \"__xa_data_meta\") (equal hn \"__xa_mod_priv_meta\")) (__xam_top_loop rem mid tot (cons f acc))) ((null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc))) ((and (equal hn \"impl\") (fx>= (__xam_len f 0) 2)) (let* ((r (__xam_top_loop (cdr (cdr f)) mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (cons (car f) (cons (nth 1 f) (car r))) acc)))) ((and (or (equal hn \"def\") (equal hn \"defun\") (equal hn \"def-\") (equal hn \"defun-local\")) (fx>= (__xam_len f 0) 4)) (let* ((ps (nth 2 f)) (lex (__xam_bind_ps ps (make-map))) (pr (__xam_exp_ps ps lex mid tot nil)) (rr (__xam_exp_rest (cdr (cdr (cdr f))) lex (nth 1 pr) (nth 2 pr)))) (__xam_top_loop rem (nth 1 rr) (nth 2 rr) (cons (cons (car f) (cons (nth 1 f) (cons (car pr) (car rr)))) acc)))) ((and (or (equal hn \"law\") (equal hn \"bidi-law\") (equal hn \"verify-theorem\")) (fx= (__xam_len f 0) 5)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r1 (__xam_ev (nth 3 f) lex 0 mid tot nil)) (r2 (__xam_ev (nth 4 f) lex 0 (nth 1 r1) (nth 2 r1) nil))) (__xam_top_loop rem (nth 1 r2) (nth 2 r2) (cons (list (car f) (nth 1 f) (nth 2 f) (car r1) (car r2)) acc)))) ((and (equal hn \"__xa_mod_top\") (fx= (__xam_len f 0) 3)) (let* ((own (nth 1 f)) (inn (nth 2 f)) (r (__xam_top_loop (list inn) mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (__xam_wrap_mtop_onto own (car r) acc)))) (t (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc)))))) (if (null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc)) (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc))))))))\n",
                                                                                                                                                                                                                                                                                                                                                                __th_42
                                                                                                                                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                                                                                                                                        "(def __xam_exp_rest (rest lex mid tot) (cond ((and (pairp rest) (symbolp (car rest)) (equal (str (car rest)) \"->\") (pairp (cdr rest)) (pairp (cdr (cdr rest)))) (let* ((rt (nth 1 rest)) (aft (cdr (cdr rest))) (rt2 (if (__xam_ret_ref_p rt) (let ((r0 (__xam_ev (nth 1 rt) (map-put lex \"result\" t) 0 mid tot nil))) (list (list (car rt) (car r0)) (nth 1 r0) (nth 2 r0))) (list rt mid tot))) (rtv (car rt2)) (m1 (nth 1 rt2)) (t1 (nth 2 rt2))) (if (and (pairp aft) (__xam_cap_p (car aft)) (pairp (cdr aft))) (let ((r1 (__xam_ev_list (cdr aft) lex m1 t1 nil))) (list (cons (car rest) (cons rtv (cons (car aft) (car r1)))) (nth 1 r1) (nth 2 r1))) (let ((r1 (__xam_ev_list aft lex m1 t1 nil))) (list (cons (car rest) (cons rtv (car r1))) (nth 1 r1) (nth 2 r1)))))) ((and (pairp rest) (__xam_cap_p (car rest)) (pairp (cdr rest))) (let ((r1 (__xam_ev_list (cdr rest) lex mid tot nil))) (list (cons (car rest) (car r1)) (nth 1 r1) (nth 2 r1)))) (t (__xam_ev_list rest lex mid tot nil))))\n",
                                                                                                                                                                                                                                                                                                                                                        __th_41
                                                                                                                                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                                                                                                                "(def __xam_ret_ref_p (rt) (if (and (pairp rt) (fx= (__xam_len rt 0) 2) (pairp (nth 1 rt))) (let ((t0 (car rt)) (p0 (nth 1 rt))) (if (and (symbolp t0) (not (null t0))) (let ((ts (string-downcase (str t0)))) (cond ((or (equal ts \"values\") (equal ts \"fn\") (equal ts \"function\") (equal ts \"struct\") (equal ts \"?\") (equal ts \"tuple\")) nil) ((or (equal ts \"list\") (equal ts \"vec\") (equal ts \"pvec\") (equal ts \"!vec\") (equal ts \"map\") (equal ts \"!map\") (equal ts \"pair\") (equal ts \"future\")) (or (__xam_has_res_l (list p0)) (__xam_pred_head_p p0))) (t t))) t)) nil))\n",
                                                                                                                                                                                                                                                                                                                                                __th_40
                                                                                                                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                                                                                                                        "(def __xam_pred_head_p (p0) (and (pairp p0) (symbolp (car p0)) (let ((s (string-downcase (str (car p0))))) (or (equal s \"=\") (equal s \"<\") (equal s \">\") (equal s \"<=\") (equal s \">=\") (equal s \"fx=\") (equal s \"fx<\") (equal s \"fx>\") (equal s \"fx<=\") (equal s \"fx>=\") (equal s \"f64=\") (equal s \"f64<\") (equal s \"f64>\") (equal s \"f64<=\") (equal s \"f64>=\") (equal s \"and\") (equal s \"or\") (equal s \"not\") (equal s \"eq\") (equal s \"equal\") (equal s \"null\") (equal s \"pairp\") (equal s \"vecp\") (equal s \"pvecp\") (equal s \"mapp\") (equal s \"numberp\") (equal s \"stringp\") (equal s \"symbolp\") (equal s \"futurep\")))))\n",
                                                                                                                                                                                                                                                                                                                                        __th_39
                                                                                                                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                                                                                                "(def __xam_has_res_l (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (equal (string-downcase (str x)) \"result\") t (__xam_has_res_l rem))) ((pairp x) (let ((hd (car x))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_has_res_l rem) (__xam_has_res_l (cons (car x) (cons (cdr x) rem)))))) (t (__xam_has_res_l rem))))))\n",
                                                                                                                                                                                                                                                                                                                                __th_38
                                                                                                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                                                                                                        "(def __xam_exp_ps (ps lex mid tot acc) (if (null ps) (list (reverse acc) mid tot) (let ((p (car ps))) (if (and (pairp p) (fx= (__xam_len p 0) 3)) (let ((r (__xam_ev (nth 2 p) lex 0 mid tot nil))) (__xam_exp_ps (cdr ps) lex (nth 1 r) (nth 2 r) (cons (list (car p) (nth 1 p) (car r)) acc))) (__xam_exp_ps (cdr ps) lex mid tot (cons p acc))))))\n",
                                                                                                                                                                                                                                                                                                                        __th_37
                                                                                                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                                                                                "(def __xam_wrap_mtop_onto (own xs acc) (if (null xs) acc (__xam_wrap_mtop_onto own (cdr xs) (cons (list '__xa_mod_top own (car xs)) acc))))\n",
                                                                                                                                                                                                                                                                                                                __th_36
                                                                                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                                                                                        "(def __xam_exp_top_mac (f step mid tot) (if (and (pairp f) (symbolp (car f)) (__xam_is (string-downcase (str (car f))))) (cond ((fx< (__xam_len f 0) 0) (error (cat \"Malformed macro call: improper argument list in \" (str (car f))))) ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" (str (car f))))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call (string-downcase (str (car f))) (cdr f) mid) (cdr f) mid (string-downcase (str (car f))) (cdr tot)))) (__xam_exp_top_mac (car cr) (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)))))) (list f mid tot)))\n",
                                                                                                                                                                                                                                                                                                        __th_35
                                                                                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                                                                "(def __xam_co (val mid tot kstk) (if (null kstk) (list val mid tot) (let* ((fr (car kstk)) (rem (cdr kstk)) (k (car fr))) (cond ((fx= k 0) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev (car td) (nth 3 fr) 0 mid tot (cons (list 0 nd (cdr td) (nth 3 fr)) rem))))) ((fx= k 1) (__xam_co (append (nth 1 fr) val) mid tot rem)) ((fx= k 2) (__xam_ev_let_step (nth 1 fr) (cons (list (nth 5 fr) val) (nth 2 fr)) (nth 3 fr) (nth 4 fr) (nth 6 fr) (nth 7 fr) (nth 8 fr) mid tot rem)) ((fx= k 3) (__xam_ev_list (nth 3 fr) (nth 4 fr) mid tot (cons (list 1 (list (nth 1 fr) (nth 2 fr) val)) rem))) ((fx= k 4) (__xam_ev_case (nth 2 fr) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 5) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl (nth 3 fr) mid tot (cons (list 5 nd (cdr td) (nth 3 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 6) (let ((nd (cons (cons (nth 3 fr) val) (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) (nth 4 fr) mid tot (cons (list 6 nd (cdr td) (car cl) (nth 4 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 7) (__xam_ev_match (nth 2 fr) nil (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 8) (__xam_ev_list (nth 5 fr) (nth 8 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (nth 3 fr) (list (nth 4 fr) val) (nth 6 fr) (nth 7 fr)) rem))) ((fx= k 9) (let* ((cl (cons (nth 3 fr) (append (nth 4 fr) val))) (nd (cons cl (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 5 fr) (nth 6 fr) mid tot rem)))) ((fx= k 10) (__xam_ev_list (nth 4 fr) (nth 6 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (list (nth 3 fr) val) nil (nth 5 fr) (nth 6 fr)) rem))) ((fx= k 11) (let ((td (nth 2 fr))) (if (null td) (__xam_co (list (nth 1 fr) val) mid tot rem) (__xam_ev_tstep (car td) nil (cdr td) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))))) ((fx= k 12) (let* ((st (if (nth 4 fr) (cons (nth 3 fr) val) val)) (nd (cons st (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_tstep (car td) nd (cdr td) (nth 5 fr) mid tot rem)))) ((fx= k 13) (__xam_qq_ev (nth 1 fr) (nth 2 fr) (nth 3 fr) mid tot (cons (list 14 val) rem))) ((fx= k 14) (__xam_co (cons (nth 1 fr) val) mid tot rem)) ((fx= k 15) (__xam_co (list (nth 1 fr) val) mid tot rem)) ((fx= k 17) (__xam_qq_vec (nth 1 fr) (nth 2 fr) (nth 3 fr) mid tot (cons (list 14 val) rem))) (t (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 3 fr) (nth 4 fr) mid tot rem))))))))\n",
                                                                                                                                                                                                                                                                                                __th_34
                                                                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                                                                        "(def __xam_ev (expr lex step mid tot kstk) (cond ((null (pairp expr)) (__xam_co expr mid tot kstk)) ((and (fx= step 0) (null (__xam_has_mac expr))) (__xam_co expr mid tot kstk)) ((fx< (__xam_len expr 0) 0) (if (and (symbolp (car expr)) (__xam_is (string-downcase (str (car expr)))) (null (map-has lex (string-downcase (str (car expr)))))) (error (cat \"Malformed macro call: improper argument list in \" (str (car expr)))) (__xam_co expr mid tot kstk))) (t (let ((hd (car expr)) (args (cdr expr))) (if (null (symbolp hd)) (__xam_ev_list expr lex mid tot kstk) (let ((hn (string-downcase (str hd)))) (cond ((or (equal hn \"quote\") (equal hn \"__xa_vec_lit\")) (__xam_co expr mid tot kstk)) ((and (equal hn \"quasiquote\") (pairp args) (null (cdr args))) (__xam_qq_ev (car args) 0 lex mid tot (cons (list 15 hd) kstk))) ((and (__xam_is hn) (null (map-has lex hn))) (cond ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" hn))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call hn args mid) args mid hn (cdr tot)))) (__xam_ev (car cr) lex (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)) kstk))))) ((or (equal hn \"let\") (equal hn \"par-let\")) (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex nil mid tot kstk) (__xam_co expr mid tot kstk))) ((equal hn \"let*\") (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex t mid tot kstk) (__xam_co expr mid tot kstk))) ((or (equal hn \"bind\") (equal hn \"mv-let\")) (if (and (pairp args) (pairp (cdr args))) (__xam_ev (nth 1 args) lex 0 mid tot (cons (list 3 hd (car args) (cdr (cdr args)) (__xam_bind_ps (car args) lex)) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"lambda\") (if (pairp args) (let ((aft (cdr args)) (blex (__xam_bind_ps (car args) lex))) (if (and (pairp aft) (symbolp (car aft)) (equal (str (car aft)) \"->\") (pairp (cdr aft))) (__xam_ev_list (cdr (cdr aft)) blex mid tot (cons (list 1 (list hd (car args) (car aft) (nth 1 aft))) kstk)) (__xam_ev_list aft blex mid tot (cons (list 1 (list hd (car args))) kstk)))) (__xam_co expr mid tot kstk))) ((equal hn \"cond\") (__xam_ev_cond args lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"case\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 4 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"match\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 7 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"recv-match\") (__xam_ev_match args t lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"->>\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 11 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) (t (__xam_ev_list args lex mid tot (cons (list 1 (list hd)) kstk))))))))))\n",
                                                                                                                                                                                                                                                                                        __th_33
                                                                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                                                "(def __xam_ev_tstep (st done rest lex mid tot kstk) (if (and (pairp st) (fx>= (__xam_len st 0) 1)) (if (symbolp (car st)) (__xam_ev_list (cdr st) lex mid tot (cons (list 12 done rest (car st) t lex) kstk)) (__xam_ev_list st lex mid tot (cons (list 12 done rest nil nil lex) kstk))) (__xam_co st mid tot (cons (list 12 done rest nil nil lex) kstk))))\n",
                                                                                                                                                                                                                                                                                __th_32
                                                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                                                        "(def __xam_ev_match (cls isrecv lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (__xam_ev_match_cl (car cls) nil (cdr cls) isrecv lex mid tot kstk)))\n",
                                                                                                                                                                                                                                                                        __th_31
                                                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                                "(def __xam_ev_match_cl (cl done rest isrecv lex mid tot kstk) (if (or (null (pairp cl)) (fx< (__xam_len cl 0) 2)) (__xam_co cl mid tot (cons (list 16 done rest isrecv lex) kstk)) (let ((pat (car cl)) (crem (cdr cl))) (cond ((and isrecv (pairp pat) (symbolp (car pat)) (equal (string-downcase (str (car pat))) \":after\") (pairp (cdr pat))) (__xam_ev (nth 1 pat) lex 0 mid tot (cons (list 10 done rest (car pat) crem isrecv lex) kstk))) (t (let ((nlex (__xam_pat_lex pat lex))) (if (and (symbolp (car crem)) (equal (string-downcase (str (car crem))) \":when\") (pairp (cdr crem)) (pairp (cdr (cdr crem)))) (__xam_ev (nth 1 crem) nlex 0 mid tot (cons (list 8 done rest pat (car crem) (cdr (cdr crem)) isrecv lex nlex) kstk)) (__xam_ev_list crem nlex mid tot (cons (list 9 done rest pat nil isrecv lex) kstk)))))))))\n",
                                                                                                                                                                                                                                                                __th_30
                                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                                        "(def __xam_ev_case (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) lex mid tot (cons (list 6 nil (cdr cls) (car cl) lex) kstk)) (__xam_co cls mid tot kstk)))))\n",
                                                                                                                                                                                                                                                        __th_29
                                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                "(def __xam_ev_cond (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl lex mid tot (cons (list 5 nil (cdr cls) lex) kstk)) (__xam_co cls mid tot kstk)))))\n",
                                                                                                                                                                                                                                                __th_28
                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                        "(def __xam_ev_let (hd bnds body lex is-star mid tot kstk) (if (or (null bnds) (null (pairp bnds))) (__xam_ev_list body lex mid tot (cons (list 1 (list hd bnds)) kstk)) (__xam_ev_let_step hd nil bnds body lex is-star lex mid tot kstk)))\n",
                                                                                                                                                                                                                                        __th_27
                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                "(def __xam_ev_let_step (hd nd td body blex is-st olex mid tot kstk) (if (null td) (__xam_ev_list body blex mid tot (cons (list 1 (list hd (reverse nd))) kstk)) (let ((b0 (car td)) (nlex (if is-st blex olex))) (cond ((and (pairp b0) (fx= (__xam_len b0 0) 2)) (__xam_ev (nth 1 b0) nlex 0 mid tot (cons (list 2 hd nd (cdr td) body (car b0) (__xam_bind_one (car b0) blex) is-st olex) kstk))) ((and (pairp b0) (fx= (__xam_len b0 0) 1)) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one (car b0) blex) is-st olex mid tot kstk)) ((symbolp b0) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one b0 blex) is-st olex mid tot kstk)) (t (__xam_ev_list body blex mid tot (cons (list 1 (list hd (append (reverse nd) td))) kstk)))))))\n",
                                                                                                                                                                                                                                __th_26
                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                        "(def __xam_ev_list (xs lex mid tot kstk) (if (null xs) (__xam_co nil mid tot kstk) (__xam_ev (car xs) lex 0 mid tot (cons (list 0 nil (cdr xs) lex) kstk))))\n",
                                                                                                                                                                                                                        __th_25
                                                                                                                                                                                                                    ))
                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                "(def __xam_qq_ev (form depth lex mid tot kstk) (if (null (pairp form)) (__xam_co form mid tot kstk) (let ((hd (car form)) (tl (cdr form))) (cond ((and (symbolp hd) (equal (string-downcase (str hd)) \"__xa_vec_lit\")) (__xam_qq_vec tl depth lex mid tot (cons (list 14 hd) kstk))) ((and (symbolp hd) (or (equal (string-downcase (str hd)) \"unquote\") (equal (string-downcase (str hd)) \"unquote-splicing\")) (pairp tl) (null (cdr tl))) (if (fx= depth 0) (__xam_ev (car tl) lex 0 mid tot (cons (list 15 hd) kstk)) (__xam_qq_ev (car tl) (fx- depth 1) lex mid tot (cons (list 15 hd) kstk)))) ((and (symbolp hd) (equal (string-downcase (str hd)) \"quasiquote\") (pairp tl) (null (cdr tl))) (__xam_qq_ev (car tl) (fx+ depth 1) lex mid tot (cons (list 15 hd) kstk))) (t (__xam_qq_ev hd depth lex mid tot (cons (list 13 tl depth lex) kstk)))))))\n",
                                                                                                                                                                                                                __th_24
                                                                                                                                                                                                            ))
                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                        "(def __xam_qq_vec (xs depth lex mid tot kstk) (if (null (pairp xs)) (__xam_co xs mid tot kstk) (__xam_qq_ev (car xs) depth lex mid tot (cons (list 17 (cdr xs) depth lex) kstk))))\n",
                                                                                                                                                                                                        __th_23
                                                                                                                                                                                                    ))
                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                "(def __xam_cap_p (x) (or (and (symbolp x) (fx> (len (str x)) 1) (fx= (at (str x) 0) 33)) (and (pairp x) (symbolp (car x)) (fx> (len (str (car x))) 1) (fx= (at (str (car x)) 0) 33))))\n",
                                                                                                                                                                                                __th_22
                                                                                                                                                                                            ))
                                                                                                                                                                                )(cons(
                                                                                                                                                                                        "(def __xam_pat_lex (pat lex) (if (and (symbolp pat) (equal (string-downcase (str pat)) \"else\")) lex (__xam_pat_lex_l (list pat) lex)))\n",
                                                                                                                                                                                        __th_21
                                                                                                                                                                                    ))
                                                                                                                                                                        )(cons(
                                                                                                                                                                                "(def __xam_pat_lex_l (stk lex) (if (null stk) lex (let ((p (car stk)) (rem (cdr stk))) (cond ((or (null p) (eq p t) (numberp p) (stringp p)) (__xam_pat_lex_l rem lex)) ((symbolp p) (let ((s (string-downcase (str p)))) (if (equal s \"_\") (__xam_pat_lex_l rem lex) (__xam_pat_lex_l rem (map-put lex s t))))) ((pairp p) (let ((hd (car p))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_pat_lex_l rem lex) (__xam_pat_lex_l (__xam_push_all (cdr p) rem) lex)))) (t (__xam_pat_lex_l rem lex))))))\n",
                                                                                                                                                                                __th_20
                                                                                                                                                                            ))
                                                                                                                                                                )(cons(
                                                                                                                                                                        "(def __xam_push_all (xs stk) (cond ((null xs) stk) ((pairp xs) (__xam_push_all (cdr xs) (cons (car xs) stk))) (t (cons xs stk))))\n",
                                                                                                                                                                        __th_19
                                                                                                                                                                    ))
                                                                                                                                                        )(cons(
                                                                                                                                                                "(def __xam_bind_ps (ps lex) (if (null ps) lex (if (pairp ps) (__xam_bind_ps (cdr ps) (__xam_bind_one (car ps) lex)) (__xam_bind_one ps lex))))\n",
                                                                                                                                                                __th_18
                                                                                                                                                            ))
                                                                                                                                                )(cons(
                                                                                                                                                        "(def __xam_bind_one (p lex) (let ((s (if (pairp p) (car p) p))) (if (and (symbolp s) (not (null s))) (let ((sn (string-downcase (str s)))) (if (equal sn \"&rest\") lex (map-put lex sn t))) lex)))\n",
                                                                                                                                                        __th_17
                                                                                                                                                    ))
                                                                                                                                        )(cons("(def __xam_has_mac (x) (__xam_has_loop (list x)))\n", __th_16))
                                                                                                                                )(cons(
                                                                                                                                        "(def __xam_has_loop (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (__xam_is (string-downcase (str x))) t (__xam_has_loop rem))) ((pairp x) (__xam_has_loop (cons (car x) (cons (cdr x) rem)))) (t (__xam_has_loop rem))))))\n",
                                                                                                                                        __th_15
                                                                                                                                    ))
                                                                                                                        )(cons(
                                                                                                                                "(def __xam_chk_out (ex args mid hn gm) (cons ex (__xam_chk_out_l (list ex) args mid 0 hn gm)))\n",
                                                                                                                                __th_14
                                                                                                                            ))
                                                                                                                )(cons(
                                                                                                                        "(def __xam_chk_out_l (stk args mid am hn gm) (if (null stk) gm (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (cond ((or (and (fx>= (len s) 5) (equal (sub s 0 5) \"__xa_\")) (and (fx>= (len s) 6) (equal (sub s 0 6) \"__xam_\"))) (error (cat \"Macro output cannot emit internal symbol \" (str x)))) ((let ((pm (__xam_priv_mod s))) (and (not (null pm)) (not (equal pm (__xam_mac_mod hn))) (null (__xam_sym_in_l (list args) s)))) (let ((pm (__xam_priv_mod s))) (error (cat \"Module error: symbol \" (cat (sub s (fx+ (len pm) 1) (len s)) (cat \" is not exported by module \" pm)))))) ((and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\")) (let ((id (__xam_mgid_l s 5 (len s) 0))) (cond ((< id 0) (__xam_chk_out_l rem args mid am hn gm)) ((= id mid) (__xam_chk_out_l rem args mid am hn (map-put gm s mid))) (t (let ((am2 (if (numberp am) (__xam_ids_put (__xam_defids hn) (__xam_mg_collect (list args) (make-map))) am))) (cond ((map-has am2 s) (__xam_chk_out_l rem args mid am2 hn gm)) ((and (__xam_derived s am2 7 (len s)) (let ((ow (map-get gm s))) (or (null ow) (equal ow mid)))) (__xam_chk_out_l rem args mid am2 hn (map-put gm s mid))) (t (error (cat \"Macro output cannot emit reserved gensym symbol \" (str x)))))))))) (t (__xam_chk_out_l rem args mid am hn gm))))) ((pairp x) (if (and (symbolp (car x)) (let ((sh (string-downcase (str (car x))))) (or (equal sh \"__xa_vec_lit\") (__xam_ok_bi sh)))) (__xam_chk_out_l (cons (cdr x) rem) args mid am hn gm) (__xam_chk_out_l (cons (car x) (cons (cdr x) rem)) args mid am hn gm))) ((vecp x) (__xam_chk_out_l (__xam_push_vec x 0 (len x) rem) args mid am hn gm)) ((or (null x) (numberp x) (f64p x) (stringp x)) (__xam_chk_out_l rem args mid am hn gm)) (t (error (cat \"Macro output cannot contain a value with no source syntax: \" (format-sexp x))))))))\n",
                                                                                                                        __th_13
                                                                                                                    ))
                                                                                                        )(cons(
                                                                                                                "(def __xam_sym_in_l (stk target) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (equal (string-downcase (str x)) target) t (__xam_sym_in_l rem target))) ((pairp x) (__xam_sym_in_l (cons (car x) (cons (cdr x) rem)) target)) ((vecp x) (__xam_sym_in_l (__xam_push_vec x 0 (len x) rem) target)) (t (__xam_sym_in_l rem target))))))\n",
                                                                                                                __th_12
                                                                                                            ))
                                                                                                )(cons(
                                                                                                        "(def __xam_tbl_get (tbl k) (let* ((pat (cat \"\\n\" (cat k \"\\t\"))) (pos (string-find tbl pat 0))) (if (fx< pos 0) nil (let* ((vs (fx+ pos (len pat))) (ve (string-find tbl \"\\n\" vs))) (if (fx< ve 0) nil (sub tbl vs ve))))))\n",
                                                                                                        __th_11
                                                                                                    ))
                                                                                        )(cons(
                                                                                                "(def __xam_ok_bi (sh) (and (fx> (len sh) 7) (equal (sub sh 0 7) \"__xa_b_\") (let ((bn (sub sh 7 (len sh)))) (and (fx< (string-find bn \"|\" 0) 0) (fx>= (string-find \"|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|shm-ring-attach|shm-ring-call|shm-ring-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|\" (cat \"|\" (cat bn \"|\")) 0) 0)))))\n",
                                                                                                __th_10
                                                                                            ))
                                                                                )(cons(
                                                                                        "(def __xam_derived (s am i n) (cond ((fx>= i n) nil) ((let ((c (at s i))) (not (or (and (fx>= c 48) (fx<= c 57)) (and (fx>= c 97) (fx<= c 122)) (and (fx>= c 65) (fx<= c 90))))) (if (map-has am (sub s 0 i)) t (__xam_derived s am (fx+ i 1) n))) (t (__xam_derived s am (fx+ i 1) n))))\n",
                                                                                        __th_9
                                                                                    ))
                                                                        )(cons(
                                                                                "(def __xam_ids_put (ids am) (if (null ids) am (__xam_ids_put (cdr ids) (map-put am (car ids) t))))\n",
                                                                                __th_8
                                                                            ))
                                                                )(cons(
                                                                        "(def __xam_mg_collect (stk am) (if (null stk) am (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (if (and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\") (>= (__xam_mgid_l s 5 (len s) 0) 0)) (__xam_mg_collect rem (map-put am s t)) (__xam_mg_collect rem am)))) ((pairp x) (__xam_mg_collect (cons (car x) (cons (cdr x) rem)) am)) ((vecp x) (__xam_mg_collect (__xam_push_vec x 0 (len x) rem) am)) (t (__xam_mg_collect rem am))))))\n",
                                                                        __th_7
                                                                    ))
                                                        )(cons(
                                                                "(def __xam_mgid_l (s i n acc) (if (fx>= i n) -1 (let ((c (at s i))) (cond ((fx= c 95) (if (fx> i 5) acc -1)) ((and (fx>= c 48) (fx<= c 57)) (__xam_mgid_l s (fx+ i 1) n (+ (* acc 10) (fx- c 48)))) (t -1)))))\n",
                                                                __th_6
                                                            ))
                                                )(cons(
                                                        "(def __xam_push_vec (v i n stk) (if (fx>= i n) stk (__xam_push_vec v (fx+ i 1) n (cons (at v i) stk))))\n",
                                                        __th_5
                                                    ))
                                        )(cons(
                                                "(def __xam_drop (n xs) (if (or (fx<= n 0) (null xs)) xs (__xam_drop (fx- n 1) (cdr xs))))\n",
                                                __th_4
                                            ))
                                )(cons(
                                        "(def __xam_spl (x) (if (fx< (__xam_len x 0) 0) (error (cat \"unquote-splicing: expected proper list, got \" (format-sexp x))) x))\n",
                                        __th_3
                                    ))
                        )(cons(
                                "(def __xam_len (xs acc) (if (null xs) acc (if (pairp xs) (__xam_len (cdr xs) (fx+ acc 1)) -1)))\n",
                                __th_2
                            ))
                )(cons("(def __xam_mg (mid pfx) (sym (cat \"__mg_\" (str mid) \"_\" pfx)))\n", __th_1))
        )(None)
    )

# Build an AVL set of lowercase macro names ready to expand in the current wave.
def xa_umac_ready_set(ready, acc):
    if (ready is None):
        return acc
    else:
        mn = string_downcase(str(nth(1, head(ready))))
        return xa_umac_ready_set(tail(ready), xa_avl_put(mn, True, acc))

# Scan one cdr spine for macro name mentions, queuing only nested pairs.
def xa_umac_mentions_spine(x, rem, rset):
    if pairp(x):
        hd = head(x)
        if pairp(hd):
            return xa_umac_mentions_spine(hd, cons(tail(x), rem), rset)
        elif (symbolp(hd) and al_truthy(xa_sb_has_p(string_downcase(str(hd)), rset))):
            return True
        else:
            return xa_umac_mentions_spine(tail(x), rem, rset)
    elif (symbolp(x) and al_truthy(xa_sb_has_p(string_downcase(str(x)), rset))):
        return True
    else:
        return xa_umac_mentions_any(rem, rset)

# Fast pre-filter checking whether a top-level form mentions any macro name in `rset` before shipping it to the sandbox.
def xa_umac_mentions_any(stk, rset):
    if (stk is None):
        return None
    else:
        return xa_umac_mentions_spine(head(stk), tail(stk), rset)

# Partition program forms into untouched `(keep . form)` entries, dropped ready `defmacro`s, and `(idx . form)` sandbox work items.
def xa_umac_partition(forms, rset, idx, skel, work):
    if (forms is None):
        return cons(reverse(skel), reverse(work))
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "defmacro") and
            pairp(tail(f)) and
            symbolp(nth(1, f)) and
            (not (xa_avl_get(string_downcase(str(nth(1, f))), rset) is None))):
            return xa_umac_partition(tail(forms), rset, idx, skel, work)
        elif al_truthy(xa_umac_mentions_any([f], rset)):
            return xa_umac_partition(tail(forms), rset, (idx + 1), cons(cons(sym("slot"), idx), skel), cons(cons(idx, f), work))
        else:
            return xa_umac_partition(tail(forms), rset, idx, cons(cons(sym("keep"), f), skel), work)

# Take up to `n` work items from the front of the macro-expansion queue for one sandbox batch.
def xa_umac_take_n(xs, n, acc):
    if ((xs is None) or (n <= 0)):
        return cons(reverse(acc), xs)
    else:
        return xa_umac_take_n(tail(xs), (n - 1), cons(head(xs), acc))

# Record expanded `(idx . forms)` results returned by one sandbox batch into the splice lookup AVL map.
def xa_umac_put_batch(pairs, amap):
    if (pairs is None):
        return amap
    else:
        p = head(pairs)
        return xa_umac_put_batch(tail(pairs), xa_avl_put(str(head(p)), tail(p), amap))

# Reconstruct the full program form list by splicing expanded sandbox results back into the skeleton order.
def xa_umac_splice_skel(skel, amap, acc):
    if (skel is None):
        return reverse(acc)
    else:
        it = head(skel)
        if al_eq(head(it), sym("keep")):
            return xa_umac_splice_skel(tail(skel), amap, cons(tail(it), acc))
        else:
            hit = xa_avl_get(str(tail(it)), amap)
            return xa_umac_splice_skel(tail(skel), amap, xa_rev_prepend((None if (hit is None) else tail(hit)), acc))

# Detect sandbox OOM errors so `xa-umac-exec-batches` can halve the batch size and retry.
def xa_umac_is_oom_err_p(msg):
    return (stringp(msg) and al_equal(msg, "Sandbox memory limit exceeded"))

# Compile-time CPU budget for macro expansion. Every sandbox batch (at most 512 top-level forms) gets
# xa-umac-batch-fuel (5e7, the runaway-expansion guard) plus xa-umac-site-fuel (1e6) per macro CALL (macro name in
# head position outside quoted data) in the batch, at most xa-umac-pair-fuel (3e4) per code pair of the batch (so the
# bonus is also bounded by the source size); each batch also credits that same allowance to the per-compilation pool, which starts at
# xa-umac-total-fuel (2e8) and is capped at xa-umac-fuel-cap (1e9). So the total scales with the number of macro
# call sites. Compiling src/xa_compiler_all.aln needs 2.4e6 steps in total (5.5e5 in the largest batch).
def xa_umac_batch_fuel():
    return 50000000

# Return the initial per-compilation macro-expansion CPU step pool (2e8 steps).
def xa_umac_total_fuel():
    return 200000000

# Return the per-macro-call-site fuel allowance (1e6 steps) added to each batch and the total pool.
def xa_umac_site_fuel():
    return 1000000

# Return the hard upper cap (1e9 steps) on the per-compilation macro-expansion fuel pool.
def xa_umac_fuel_cap():
    return 1000000000

# Return the per-code-pair fuel cap (3e4 steps) bounding the macro-site bonus by batch source size.
def xa_umac_pair_fuel():
    return 30000

# Detect sandbox fuel exhaustion errors to report a clear macro step-budget message when the total pool runs dry.
def xa_umac_fuel_err_p(msg):
    return (stringp(msg) and al_equal(msg, "Sandbox fuel limit exceeded"))

# Strip lexical environments from `(expr . lex)` quasiquote-unquote pairs for macro call-site counting.
def xa_umac_unq_forms(ents, acc):
    if (ents is None):
        return acc
    else:
        return xa_umac_unq_forms(tail(ents), cons(head(head(ents)), acc))

# (calls . pairs) of a batch: macro-name occurrences in CALL position outside quote/quasiquote data (the unquote
# operands of a quasiquote are code), and the number of code pairs (the source size the per-call bonus is bounded by)
def xa_umac_count_sites(stk, rset, n, p):
    if (stk is None):
        return cons(n, p)
    else:
        x = head(stk)
        rem = tail(stk)
        if (pairp(x) is None):
            return xa_umac_count_sites(rem, rset, n, p)
        else:
            hd = head(x)
            if (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "quote") or
                    al_equal(string_downcase(str(hd)), "__xa_vec_lit"))):
                return xa_umac_count_sites(rem, rset, n, (p + 1))
            elif (symbolp(hd) and
                al_equal(string_downcase(str(hd)), "quasiquote") and
                pairp(tail(x)) and
                (tail(tail(x)) is None)):
                return xa_umac_count_sites(xa_umac_unq_forms(xa_umac_push_qq_unq([cons(nth(1, x), 0)], None, None), rem), rset, n, (p + 1))
            else:
                return xa_umac_count_sites(xa_mod_push_any(x, rem), rset, ((n + 1) if (symbolp(hd) and (not (xa_avl_get(string_downcase(str(hd)), rset) is None))) else n), (p + 1))

# Compute a batch's dynamic fuel bonus as `min(calls * site_fuel, pairs * pair_fuel)`.
def xa_umac_allow(stk, rset):
    cp = xa_umac_count_sites(stk, rset, 0, 0)
    a = (xa_umac_site_fuel() * head(cp))
    b = (xa_umac_pair_fuel() * tail(cp))
    if (a < b):
        return a
    else:
        return b

# Cold-bootstrap host probe: the Stage-0 VM's `xa-jit-sandbox-stats` is plain `xa-jit-sandbox` (2-slot `#(tag val)`),
# while every native result carries stats, even the `#(err msg 0 0 ns)` a NUL in the name returns before any compile.
# !caps: !jit
def xa_umac_stage0_host_p():
    return al_bool(al_num_eq(al_len(xa_jit_sandbox_stats(None, ("__xam_probe" + bytes_byte(0)), None, "none", 1, 1)), 2))

# Caps of the expander's scratch sandbox: the non-forgeable `xa-macro-scratch-caps` marker on native hosts, else "none"
# on the Stage-0 VM, whose interpreted sandbox takes only caps strings and never type-checks (the marker is moot).
# !caps: !jit
def xa_umac_scratch_caps():
    if al_truthy(xa_umac_stage0_host_p()):
        return "none"
    else:
        return xa_macro_scratch_caps()

# One expansion attempt of walker entry `fn` within `min(avail, blim)` steps (a step-budget error when none are left).
# !caps: !jit
def xa_umac_run_batch(bundle, fn, args, avail, blim):
    cap = (avail if (avail < blim) else blim)
    if (cap <= 0):
        return [sym("err"), "Macro expansion step budget exceeded", 0, 0]
    else:
        return xa_jit_sandbox_stats(bundle, fn, args, xa_umac_scratch_caps(), 67108864, cap)

# Steps a sandbox result reports in its stats slot 2 (0 for the Stage-0 VM's plain `#(tag val)` results).
def xa_umac_res_used(res):
    if (vecp(res) and (al_len(res) > 2) and numberp(al_at(res, 2))):
        return al_at(res, 2)
    else:
        return 0

# The sandbox result copy refuses values nested deeper than 256 levels; the batch is then rerun flat.
def xa_umac_depth_err_p(msg):
    return (
        stringp(msg) and
        (
            al_equal(msg, "Maximum recursion depth exceeded") or
            al_equal(msg, "Maximum recursion depth exceeded\n")
        )
    )

# Pop `n` decoder stack values: `(values-in-push-order . rest-of-stack)`.
def xa_umac_unflat_pop(n, vs, acc):
    if (n <= 0):
        return cons(acc, vs)
    else:
        return xa_umac_unflat_pop((n - 1), tail(vs), cons(head(vs), acc))

# Decode the postfix tokens of `__xam_flat_l` (`(x)` pushes atom x, 0 conses the top two values, n >= 1 packs the
# top n - 1 into a vector) on an explicit stack, so any nesting depth rebuilds without native recursion.
def xa_umac_unflat_loop(toks, vs):
    if (toks is None):
        return head(vs)
    elif pairp(head(toks)):
        return xa_umac_unflat_loop(tail(toks), cons(head(head(toks)), vs))
    elif al_equal(head(toks), 0):
        return xa_umac_unflat_loop(tail(toks), cons(cons(head(tail(vs)), head(vs)), tail(tail(vs))))
    else:
        pk = xa_umac_unflat_pop((head(toks) - 1), vs, None)
        return xa_umac_unflat_loop(tail(toks), cons(vec(*head(pk)), tail(pk)))

# Run macro-expansion batches inside capability-free (`xa-umac-scratch-caps`) `xa-jit-sandbox-stats`, halving batch
# size on OOM, rerunning too deeply nested results flat (`__xam_expand_batch_flat`), and accounting fuel.
# !caps: !jit
def xa_umac_exec_batches(bundle, work, cur_id, cur_tot, amap, first_p, bsize, left, rset, seed_mgs):
    if ((work is None) and (first_p is None)):
        return cons(True, [amap, cur_id, cur_tot, left])
    else:
        tk = xa_umac_take_n(work, bsize, None)
        chunk = head(tk)
        rem = tail(tk)
        allow = xa_umac_allow([chunk], rset)
        avail = (lambda a: (a if (a < xa_umac_fuel_cap()) else xa_umac_fuel_cap()))((left + allow))
        blim = (xa_umac_batch_fuel() + allow)
        args = [chunk, cur_id, cur_tot, seed_mgs]
        res0 = xa_umac_run_batch(bundle, "__xam_expand_batch", args, avail, blim)
        used0 = xa_umac_res_used(res0)
        flat_p = (xa_umac_depth_err_p(al_at(res0, 1)) if (not al_equal(al_at(res0, 0), sym("ok"))) else None)
        avail1 = ((avail - used0) if al_truthy(flat_p) else avail)
        res1 = (
            xa_umac_run_batch(bundle, "__xam_expand_batch_flat", args, avail1, blim)
            if al_truthy(flat_p)
            else res0
        )
        res = (
            [sym("ok"), cons(xa_umac_unflat_loop(head(al_at(res1, 1)), None), tail(al_at(res1, 1)))]
            if (al_truthy(flat_p) and al_equal(al_at(res1, 0), sym("ok")))
            else res1
        )
        used = ((used0 + xa_umac_res_used(res1)) if al_truthy(flat_p) else used0)
        left2 = (avail - used)
        if (not al_equal(al_at(res, 0), sym("ok"))):
            emsg0 = (al_at(res, 1) if stringp(al_at(res, 1)) else format_sexp(al_at(res, 1)))
            emsg = (
                "Macro expansion step budget exceeded"
                if (al_truthy(xa_umac_fuel_err_p(emsg0)) and (avail1 < blim))
                else emsg0
            )
            clen = xa_list_len(chunk)
            if ((clen > 1) and al_truthy(xa_umac_is_oom_err_p(emsg))):
                return xa_umac_exec_batches(bundle, work, cur_id, cur_tot, amap, first_p, al_div(clen, 2), left2, rset, seed_mgs)
            else:
                return cons(None, emsg)
        else:
            out = al_at(res, 1)
            pairs = nth(0, out)
            nid = nth(1, out)
            ntot = nth(2, out)
            amap2 = xa_umac_put_batch(pairs, amap)
            seed2 = (
                seed_mgs
                if (rem is None)
                else xa_umac_mg_uniq_loop([pairs], xa_umac_list_to_avl(seed_mgs, None), seed_mgs)
            )
            return xa_umac_exec_batches(bundle, rem, nid, ntot, amap2, None, bsize, left2, rset, seed2)

# Tail-recursive worklist loop checking top-level, `module`, and `progn` forms for forbidden `__xam_*` definitions.
def xa_umac_chk_no_xam_defs_loop(stk):
    if (pairp(stk) is None):
        return True
    else:
        f = head(stk)
        rem = tail(stk)
        if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "def") or
                al_equal(hn, "defun") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun-local")):
                fn = xa_def_hdr_name(nth(1, f))
                if ((not (fn is None)) and al_truthy(xa_umac_xam_pfx_p(str(fn)))):
                    raise RuntimeError(("Forbidden internal macro symbol in user code: " + str(fn)))
                else:
                    return xa_umac_chk_no_xam_defs_loop(rem)
            elif (al_equal(hn, "module") and pairp(tail(tail(f)))):
                return xa_umac_chk_no_xam_defs_loop(xa_mod_push_any(tail(tail(f)), rem))
            elif al_equal(hn, "progn"):
                return xa_umac_chk_no_xam_defs_loop(xa_mod_push_any(tail(f), rem))
            elif (al_equal(hn, "__xa_mod_top") and pairp(tail(tail(f)))):
                return xa_umac_chk_no_xam_defs_loop(cons(nth(2, f), rem))
            else:
                return xa_umac_chk_no_xam_defs_loop(rem)
        else:
            return xa_umac_chk_no_xam_defs_loop(rem)

# A user program may not define names in the expander's reserved __xam_ namespace (they would shadow the sandbox
# walker's helpers) nor hide a `defmacro` in a (progn ...); matches alien-eval's checks and messages.
def xa_umac_chk_no_xam_defs(forms):
    _pg = xa_umac_chk_progn_defmacro_loop(xa_umac_tag_forms(forms, None, None))
    return xa_umac_chk_no_xam_defs_loop(forms)

# Push each form of a proper or dotted list onto `stk` as `(in-progn . form)` for `xa-umac-chk-progn-defmacro-loop`.
def xa_umac_tag_forms(xs, in_pg, stk):
    if pairp(xs):
        return xa_umac_tag_forms(tail(xs), in_pg, cons(cons(in_pg, head(xs)), stk))
    elif (xs is None):
        return stk
    else:
        return cons(cons(in_pg, xs), stk)

# `defmacro`, `trait`, and `impl` are collected only at top level (or, for `defmacro`, directly in a module body), so
# one inside a user-written `(progn ...)` would silently be dropped or diverge from `alien-eval`: reject it up front
# (macro-emitted progns are spliced and collected later).
def xa_umac_chk_progn_defmacro_loop(stk):
    if (pairp(stk) is None):
        return True
    else:
        it = head(stk)
        f = tail(it)
        rem = tail(stk)
        if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if (al_truthy(head(it)) and al_equal(hn, "defmacro")):
                raise RuntimeError(("defmacro must be a top-level form, not inside (progn ...): " + format_sexp(nth(1, f))))
            elif (al_truthy(head(it)) and (al_equal(hn, "trait") or al_equal(hn, "impl"))):
                raise RuntimeError(("Trait error: " + (hn + " must be a top-level form, not inside (progn ...)")))
            elif (al_equal(hn, "module") and pairp(tail(tail(f)))):
                return xa_umac_chk_progn_defmacro_loop(xa_umac_tag_forms(tail(tail(f)), head(it), rem))
            elif al_equal(hn, "progn"):
                return xa_umac_chk_progn_defmacro_loop(xa_umac_tag_forms(tail(f), True, rem))
            else:
                return xa_umac_chk_progn_defmacro_loop(rem)
        else:
            return xa_umac_chk_progn_defmacro_loop(rem)

# Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules,
# check fn/macro clashes and trait-method/macro clashes), optionally allowing host stash ops in trusted evaluator
# builds; returns `(hasm mforms start-id imp-unqual)`.
def xa_umac_prep_opts(forms0, allow_stash, ifm):
    forms = xa_norm_vec_lits(forms0)
    _chk = xa_check_no_internal_syms_only_opts(forms, allow_stash)
    _chkx = xa_umac_chk_no_xam_defs(forms)
    _nchk = xa_mod_chk_nested_modimp(forms)
    hasm = xa_mod_has_forms_p(forms)
    mres = (xa_expand_modules_if_ext(forms, ifm) if al_truthy(hasm) else cons(forms, None))
    mforms = head(mres)
    imp_unqual = tail(mres)
    _pchk = (xa_mod_enforce_privs(mforms) if al_truthy(hasm) else None)
    _clash = xa_umac_chk_fn_macro_clash(mforms, xa_umac_top_macro_names(mforms, None))
    _tmc = xa_tr_chk_macro_collide(mforms, ifm)
    start_id = (xa_umac_max_mg_loop([mforms], 0) + 1)
    scope = (xa_mod_scope_bind_map(forms, ifm) if al_truthy(hasm) else None)
    return [hasm, mforms, start_id, imp_unqual, scope]

# Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules, check fn/macro clashes).
def xa_umac_prep(forms0):
    return xa_umac_prep_opts(forms0, None, None)

# Collect all top-level `defmacro` names into an AVL set for function/macro name-clash checking.
def xa_umac_top_macro_names(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (al_truthy(xa_umac_form_is_defmacro_p(f)) and pairp(tail(f)) and symbolp(nth(1, f))):
            return xa_umac_top_macro_names(tail(forms), xa_avl_put(string_downcase(str(nth(1, f))), True, acc))
        else:
            return xa_umac_top_macro_names(tail(forms), acc)

# Reject programs that define the same name as both a function and a macro.
def xa_umac_chk_fn_macro_clash(forms, mset):
    if (forms is None):
        return True
    else:
        f = head(forms)
        fn = (xa_def_hdr_name(nth(1, f)) if (pairp(f) and symbolp(head(f)) and pairp(tail(f))) else None)
        if (not (fn is None)):
            hn = string_downcase(str(head(f)))
            nm = string_downcase(str(fn))
            if ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                (not (xa_avl_get(nm, mset) is None))):
                raise RuntimeError(("Name defined as both a function and a macro: " + nm))
            else:
                return xa_umac_chk_fn_macro_clash(tail(forms), mset)
        else:
            return xa_umac_chk_fn_macro_clash(tail(forms), mset)

# Prune compile-time-only private macro helpers (`def-` / `defun-local`) that were
# pulled into a macro expansion wave and are unreferenced by surviving runtime code.
def xa_umac_priv_def_name(f):
    if (pairp(f) and
        symbolp(head(f)) and
        pairp(tail(f)) and
        pairp(tail(tail(f))) and
        pairp(tail(tail(tail(f))))):
        hd = string_downcase(str(head(f)))
        fn = xa_def_hdr_name(nth(1, f))
        if ((not (fn is None)) and (al_equal(hd, "def-") or al_equal(hd, "defun-local"))):
            return string_downcase(str(fn))
        else:
            return None
    else:
        return None

# Extract the lowercase defined name from any top-level `def`/`defun`/`def-`/`defun-local` form.
def xa_umac_any_def_name(f):
    if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
        hd = string_downcase(str(head(f)))
        fn = xa_def_hdr_name(nth(1, f))
        if ((not (fn is None)) and
            (al_equal(hd, "def") or
                al_equal(hd, "defun") or
                al_equal(hd, "def-") or
                al_equal(hd, "defun-local"))):
            return string_downcase(str(fn))
        else:
            return None
    else:
        return None

# a macro-time helper copy `<mod>/__xa_mh_<name>` stands for the module helper `<mod>/<name>`: when the macro program only reaches
# the copy, the original may be dead at run time too, so it is a pruning candidate (liveness is still decided by the run-time code)
def xa_umac_mh_orig_name(nm):
    i = string_find(nm, "/__xa_mh_", 0)
    if (i < 0):
        return None
    else:
        return (al_sub(nm, 0, (i + 1)) + al_sub(nm, (i + 9), al_len(nm)))

# Record private macro helpers (and their un-mangled `<mod>/<name>` originals) as dead-helper pruning candidates.
def xa_umac_record_priv_helpers(helpers, hset):
    if (helpers is None):
        return hset
    else:
        nm = xa_umac_priv_def_name(head(helpers))
        if (nm is None):
            return xa_umac_record_priv_helpers(tail(helpers), hset)
        else:
            orig = xa_umac_mh_orig_name(nm)
            return xa_umac_record_priv_helpers(tail(helpers), xa_avl_put(nm, True, (hset if (orig is None) else xa_avl_put(orig, True, hset))))

# Check whether any parameter in a definition carries a refinement predicate.
def xa_umac_params_have_ref_p(ps):
    if (pairp(ps) is None):
        return None
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p)))):
            return True
        else:
            return xa_umac_params_have_ref_p(tail(ps))

# Check whether a function carries refinement types or `requires`/`ensures`/`decreases` contracts (disqualifying silent pruning).
def xa_umac_def_has_spec_p(f):
    if ((pairp(f) is None) or
        (pairp(tail(f)) is None) or
        (pairp(tail(tail(f))) is None) or
        (pairp(tail(tail(tail(f)))) is None)):
        return None
    else:
        sig = xa_split_defun_sig(tail(tail(tail(f))))
        cs = xa_split_defun_contracts(nth(4, sig), None, None, None)
        return al_or(
            xa_umac_params_have_ref_p(nth(2, f)),
            lambda: al_or(
                (xa_umac_ret_ref_p(nth(1, sig)) if al_truthy(head(sig)) else None),
                lambda: (
                    al_bool((not (nth(0, cs) is None))) or
                    (al_bool((not (nth(1, cs) is None))) or al_bool((not (nth(2, cs) is None))))
                )
            )
        )

# Index uniquely defined, spec-free private macro helpers as pruning candidates while marking duplicates unprunable.
def xa_umac_index_prune_cands(forms, hset, cmap, dups):
    if (forms is None):
        return cons(cmap, dups)
    else:
        f = head(forms)
        anm = xa_umac_any_def_name(f)
        if ((anm is None) or (xa_avl_get(anm, hset) is None)):
            return xa_umac_index_prune_cands(tail(forms), hset, cmap, dups)
        else:
            pnm = xa_umac_priv_def_name(f)
            if ((pnm is None) or
                al_truthy(xa_umac_def_has_spec_p(f)) or
                (not (xa_avl_get(anm, cmap) is None)) or
                (not (xa_avl_get(anm, dups) is None))):
                return xa_umac_index_prune_cands(tail(forms), hset, cmap, xa_avl_put(anm, True, dups))
            else:
                return xa_umac_index_prune_cands(tail(forms), hset, xa_avl_put(pnm, f, cmap), dups)

# Check whether a top-level form is a non-duplicate prunable private macro helper.
def xa_umac_is_prunable_cand_p(f, cmap, dups):
    nm = xa_umac_priv_def_name(f)
    return (
        al_bool((not (nm is None))) and
        (al_bool((not (xa_avl_get(nm, cmap) is None))) and al_bool((xa_avl_get(nm, dups) is None)))
    )

# Collect only symbols present in `cmap` from an AST worklist without allocating a full-program symbol list.
def xa_umac_all_syms_in_loop(stk, cmap, out):
    if (stk is None):
        return out
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            s = string_downcase(str(e))
            if al_truthy(xa_sb_has_p(s, cmap)):
                return xa_umac_all_syms_in_loop(rem, cmap, cons(s, out))
            else:
                return xa_umac_all_syms_in_loop(rem, cmap, out)
        elif pairp(e):
            return xa_umac_all_syms_in_loop(cons(head(e), cons(tail(e), rem)), cmap, out)
        elif vecp(e):
            return xa_umac_all_syms_in_loop(xa_umac_push_vec(e, 0, al_len(e), rem), cmap, out)
        else:
            return xa_umac_all_syms_in_loop(rem, cmap, out)

# Seed liveness pruning with candidate symbols referenced anywhere outside prunable private macro helpers.
def xa_umac_collect_noncand_syms(forms, cmap, dups, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if al_truthy(xa_umac_is_prunable_cand_p(f, cmap, dups)):
            return xa_umac_collect_noncand_syms(tail(forms), cmap, dups, acc)
        else:
            return xa_umac_collect_noncand_syms(tail(forms), cmap, dups, xa_umac_all_syms_in_loop([f], cmap, acc))

# Compute the transitive set of private macro helpers still referenced by surviving runtime code.
def xa_umac_live_priv_loop(todo, cmap, dups, live):
    if (todo is None):
        return live
    else:
        nm = head(todo)
        rem = tail(todo)
        hit = xa_avl_get(nm, cmap)
        if ((not (hit is None)) and (xa_avl_get(nm, dups) is None) and (xa_avl_get(nm, live) is None)):
            f = tail(hit)
            return xa_umac_live_priv_loop(xa_umac_all_syms_loop([tail(tail(f))], rem), cmap, dups, xa_avl_put(nm, True, live))
        else:
            return xa_umac_live_priv_loop(rem, cmap, dups, live)

# Drop unreferenced compile-time-only private macro helpers from the post-expansion form list.
def xa_umac_filter_live_privs(forms, cmap, dups, live, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (al_truthy(xa_umac_is_prunable_cand_p(f, cmap, dups)) and
            (xa_avl_get(xa_umac_priv_def_name(f), live) is None)):
            return xa_umac_filter_live_privs(tail(forms), cmap, dups, live, acc)
        else:
            return xa_umac_filter_live_privs(tail(forms), cmap, dups, live, cons(f, acc))

# Prune compile-time-only private macro helpers that have no surviving runtime references after all macro waves complete.
def xa_umac_prune_dead_helpers(forms, hset):
    if (hset is None):
        return forms
    else:
        idx = xa_umac_index_prune_cands(forms, hset, None, None)
        cmap = head(idx)
        dups = tail(idx)
        if (cmap is None):
            return forms
        else:
            seeds = xa_umac_collect_noncand_syms(forms, cmap, dups, None)
            live = xa_umac_live_priv_loop(seeds, cmap, dups, None)
            return xa_umac_filter_live_privs(forms, cmap, dups, live, None)

# Plan one macro-expansion wave: reject any trait-method/macro collision (catching wave-generated macros), split ready
# macros, compile dispatchers+walker bundle, and partition forms into work batches.
def xa_umac_plan_pass_if(forms, allow_pre, ifm):
    _tmc = (True if al_truthy(allow_pre) else xa_tr_chk_macro_collide(forms, ifm))
    col = xa_umac_collect_macros(forms, None, None)
    all_mset = head(col)
    macs = tail(col)
    hm = xa_umac_index_helpers_in(forms, None, None, allow_pre)
    sp = xa_umac_split_ready(macs, all_mset, head(hm), tail(hm), None, None, cons(None, None), None)
    ready = nth(0, sp)
    helpers = nth(2, sp)
    if (ready is None):
        return cons(
            None,
            "Macro dependency cycle: no defmacro can compile without expanding another active defmacro"
        )
    else:
        _xchk1 = xa_umac_chk_no_xam_in(ready, allow_pre)
        _xchk2 = xa_umac_chk_no_xam_in(helpers, allow_pre)
        pm_info = xa_mod_find_privmeta(forms, None, None, None, None)
        privmap = nth(1, pm_info)
        hasauth = nth(2, pm_info)
        authcounts = (nth(3, pm_info) if al_truthy(hasauth) else None)
        pre_mset = (xa_xao_before_sep_macs(forms, None) if al_truthy(allow_pre) else None)
        cr_macs = xa_umac_compile_ready(ready, 0, None, None, None, None, privmap, hasauth, authcounts, pre_mset, None)
        mac_fns = head(cr_macs)
        forms2 = (xa_mod_update_privmeta(forms, tail(cr_macs), None) if al_truthy(hasauth) else forms)
        walker = xa_std_parse_lisp(xa_umac_walker_src())
        bundle = xa_append_fast(helpers, xa_append_fast(mac_fns, walker))
        rset = xa_umac_ready_set(ready, None)
        part = xa_umac_partition(forms2, rset, 0, None, None)
        return cons(True, [bundle, head(part), tail(part), rset, helpers])

# Plan one macro-expansion wave with no sibling interface metadata.
def xa_umac_plan_pass_in(forms, allow_pre):
    return xa_umac_plan_pass_if(forms, allow_pre, None)

# Plan a standard macro-expansion wave with `__xam_p*` placeholder names disallowed.
def xa_umac_plan_pass(forms):
    return xa_umac_plan_pass_if(forms, None, None)

# Execute iterative macro-expansion waves (up to 16 passes) in sandbox batches, tracking every macro name defined
# in the unit across all waves (`seen-unit`, scanning forms after `__xa_xao_unit_sep__` when `allow-pre`) and
# rejecting every wave's and final post-expansion traits colliding with cumulative unit macros or unqualified imports
# (`imp-unqual`); cross-unit prelude macro collisions are reported with exact owner paths by `alien-link`.
# Returns `(t final-forms hset seen-unit)` or `(nil . err-msg)`.
# !caps: !jit
def xa_umac_run_pass_core(forms, start_id, pass_num, allow_pre, hset, left, ifm, seen_unit, imp_unqual):
    uforms = (xa_xao_after_sep(forms) if al_truthy(allow_pre) else forms)
    seen_unit2 = xa_tr_macro_names(uforms, seen_unit)
    _tmc = xa_tr_chk_macro_set(uforms, ifm, seen_unit2)
    _tic = xa_tr_chk_unqual_imports(uforms, ifm, imp_unqual)
    _tnc = xa_umac_chk_trait_names(uforms, imp_unqual)
    if (xa_umac_has_defmacro_p(forms) is None):
        return cons(True, [forms, hset, seen_unit2])
    elif (pass_num >= 16):
        return cons(None, "Macro expansion meta-pass limit exceeded (max 16)")
    else:
        _pchk = (xa_mod_chk_privs_pre(uforms) if al_equal(pass_num, 0) else True)
        plan = xa_umac_plan_pass_if(forms, allow_pre, ifm)
        if (head(plan) is None):
            return plan
        else:
            pinfo = tail(plan)
            bundle = nth(0, pinfo)
            skel = nth(1, pinfo)
            work = nth(2, pinfo)
            hset2 = xa_umac_record_priv_helpers(nth(4, pinfo), hset)
            smgs = xa_umac_mg_uniq_loop([forms], None, None)
            bres = xa_umac_exec_batches(bundle, work, start_id, 0, None, True, 512, left, nth(3, pinfo), smgs)
            if (head(bres) is None):
                return bres
            else:
                bo = tail(bres)
                nforms = xa_umac_splice_skel(skel, nth(0, bo), None)
                nid = nth(1, bo)
                return xa_umac_run_pass_core(nforms, nid, (pass_num + 1), allow_pre, hset2, nth(3, bo), ifm, seen_unit2, imp_unqual)

# Execute iterative macro-expansion waves (up to 16 passes) in sandbox batches, checking trait/macro collisions
# against both `forms` and sibling metadata `ifm` on every wave and accumulating private macro helper candidates.
# !caps: !jit
def xa_umac_run_pass_if(forms, start_id, pass_num, allow_pre, hset, left, ifm):
    res = xa_umac_run_pass_core(forms, start_id, pass_num, allow_pre, hset, left, ifm, None, None)
    if (head(res) is None):
        return res
    else:
        return cons(True, cons(nth(0, tail(res)), nth(1, tail(res))))

# Execute iterative macro-expansion waves with no sibling interface metadata.
# !caps: !jit
def xa_umac_run_pass_h(forms, start_id, pass_num, allow_pre, hset, left):
    return xa_umac_run_pass_if(forms, start_id, pass_num, allow_pre, hset, left, None)

# Exception-safe (`xa-try`) iterative wave loop tracking cumulative macros `seen-all` and top-level unqualified
# imports `imp-unqual` across every wave and on the final post-expansion forms for daemon/JIT builds. When
# `mpm-allowed` is non-nil (Tier-1 private-module expansion), any Wave >= 1 macro input introducing a new
# unqualified non-gensym symbol absent from the original source fails closed so dynamic multi-wave synthesis cannot
# bypass caller ambient-shadow checks.
# !caps: (!try !jit)
def xa_umac_run_pass_try_mpm(forms, start_id, pass_num, hset, left, seen_all, imp_unqual, mpm_allowed):
    htry = xa_try(
        (lambda : (
            lambda seen2:
                (
                    lambda _tmc:
                        (
                            lambda _tic:
                                (
                                    lambda _tnc:
                                        (
                                            lambda hasm:
                                                (
                                                    lambda _symc:
                                                        cons(hasm, seen2)
                                                )((
                                                        xa_mpm_chk_wave_syms_loop([forms], mpm_allowed)
                                                        if (al_truthy(hasm) and (pass_num > 0) and (not (mpm_allowed is None)))
                                                        else True
                                                    ))
                                        )(xa_umac_has_defmacro_p(forms))
                                )(xa_umac_chk_trait_names(forms, imp_unqual))
                        )(xa_tr_chk_unqual_imports(forms, None, imp_unqual))
                )(xa_tr_chk_macro_set(forms, None, seen2))
        )(xa_tr_macro_names(forms, seen_all)))
    )
    if (not al_equal(al_at(htry, 0), sym("ok"))):
        return cons(None, (al_at(htry, 1) if stringp(al_at(htry, 1)) else format_sexp(al_at(htry, 1))))
    elif (head(al_at(htry, 1)) is None):
        return cons(True, cons(forms, hset))
    elif (pass_num >= 16):
        return cons(None, "Macro expansion meta-pass limit exceeded (max 16)")
    else:
        seen2 = tail(al_at(htry, 1))
        ptry = xa_try(
            (lambda : (
                lambda _pchk:
                    xa_umac_plan_pass(forms)
            )((xa_mod_chk_privs_pre(forms) if al_equal(pass_num, 0) else True)))
        )
        if (not al_equal(al_at(ptry, 0), sym("ok"))):
            return cons(None, (al_at(ptry, 1) if stringp(al_at(ptry, 1)) else format_sexp(al_at(ptry, 1))))
        else:
            plan = al_at(ptry, 1)
            if (head(plan) is None):
                return plan
            else:
                pinfo = tail(plan)
                bundle = nth(0, pinfo)
                skel = nth(1, pinfo)
                work = nth(2, pinfo)
                hset2 = xa_umac_record_priv_helpers(nth(4, pinfo), hset)
                smgs = xa_umac_mg_uniq_loop([forms], None, None)
                bres = xa_umac_exec_batches(bundle, work, start_id, 0, None, True, 512, left, nth(3, pinfo), smgs)
                if (head(bres) is None):
                    return bres
                else:
                    bo = tail(bres)
                    stry = xa_try((lambda : xa_umac_splice_skel(skel, nth(0, bo), None)))
                    if (not al_equal(al_at(stry, 0), sym("ok"))):
                        return cons(None, (al_at(stry, 1) if stringp(al_at(stry, 1)) else format_sexp(al_at(stry, 1))))
                    else:
                        nforms = al_at(stry, 1)
                        nid = nth(1, bo)
                        return xa_umac_run_pass_try_mpm(nforms, nid, (pass_num + 1), hset2, nth(3, bo), seen2, imp_unqual, mpm_allowed)

# Exception-safe (`xa-try`) iterative wave loop tracking cumulative macros `seen-all` and top-level unqualified
# imports `imp-unqual` across every wave and on the final post-expansion forms for daemon/JIT builds.
# !caps: (!try !jit)
def xa_umac_run_pass_try_core(forms, start_id, pass_num, hset, left, seen_all, imp_unqual):
    return xa_umac_run_pass_try_mpm(forms, start_id, pass_num, hset, left, seen_all, imp_unqual, None)

# Exception-safe (`xa-try`) variant of `xa-umac-run-pass-h` used by the compiler daemon so bad macros never crash the server.
# !caps: (!try !jit)
def xa_umac_run_pass_try_h(forms, start_id, pass_num, hset, left):
    return xa_umac_run_pass_try_core(forms, start_id, pass_num, hset, left, None, None)

# macro-time helper copies (`<mod>/__xa_mh_<name>`, see xa-mod-rw-def-copy) only serve the macro program: drop them
# from the expanded program so the run-time code is exactly the module's own definitions
def xa_mh_copy_form_p(f):
    fn = (xa_def_hdr_name(nth(1, f)) if (pairp(f) and symbolp(head(f)) and pairp(tail(f))) else None)
    return (
        (
            al_bool((string_find(string_downcase(str(fn)), "/__xa_mh_", 0) >= 0))
            if al_truthy((
                lambda hn:
                    (
                        al_equal(hn, "def") or
                        (al_equal(hn, "defun") or (al_equal(hn, "def-") or al_equal(hn, "defun-local")))
                    )
            )(string_downcase(str(head(f)))))
            else None
        )
        if (not (fn is None))
        else None
    )

# Filter out `<mod>/__xa_mh_*` macro-time helper copies from an expanded form list.
def xa_mh_strip_loop(forms, acc):
    if (forms is None):
        return reverse(acc)
    elif al_truthy(xa_mh_copy_form_p(head(forms))):
        return xa_mh_strip_loop(tail(forms), acc)
    else:
        return xa_mh_strip_loop(tail(forms), cons(head(forms), acc))

# Entry point removing module-internal macro-time helper copies after macro expansion finishes.
def xa_mh_strip(forms):
    return xa_mh_strip_loop(forms, None)

# Privacy map of the `__xa_mod_priv_meta` record that module flattening put in macro-expanded `forms` (nil without
# modules): enforcement strips the record before struct/data/trait expansion runs, so callers keep the map.
def xa_umac_out_privmap(hasm, forms):
    if al_truthy(hasm):
        return nth(1, xa_mod_find_privmeta(forms, None, None, None, None))
    else:
        return None

# Give the helpers struct/data/trait expansion generated after a user-macro expansion stripped `__xa_mod_priv_meta`
# (`make-*`, predicates, accessors, updaters, impl helpers, specializations of a private generic) the module privacy
# the final enforcement of a macro-free build gives them, so `--no-macro-cache` matches a warm Tier-1 build byte for
# byte.
def xa_mod_localize_gen_privs(forms, pm):
    return xa_mod_localize_priv_defs(forms, pm, None)

# Expand all user `defmacro` definitions safely in `--caps none` sandboxes, enforce module privacy, and prune
# dead private helpers (optionally allowing host stash ops in trusted evaluator builds); returns
# `(t forms . privmap)` (see `xa-umac-out-privmap`) or `(nil . err-msg)`.
# !caps: !jit
def xa_expand_user_macros_safe_opts(forms0, allow_stash, ifm):
    if (xa_umac_has_defmacro_p(forms0) is None):
        _chkx = xa_umac_chk_no_xam_defs(forms0)
        return cons(True, cons(forms0, None))
    else:
        pr = xa_umac_prep_opts(forms0, allow_stash, ifm)
        hasm = nth(0, pr)
        mforms = nth(1, pr)
        start_id = nth(2, pr)
        imp_unqual = nth(3, pr)
        scope = nth(4, pr)
        res = xa_umac_run_pass_core(mforms, start_id, 0, None, None, xa_umac_total_fuel(), ifm, None, imp_unqual)
        if (head(res) is None):
            return res
        else:
            out0 = nth(0, tail(res))
            hset = nth(1, tail(res))
            out1 = (xa_mod_enforce_privs(xa_mh_strip(out0)) if al_truthy(hasm) else out0)
            _chk = xa_check_no_internal_ops_opts(out1, allow_stash)
            _msc = xa_umac_chk_scope_traits(out1, scope)
            out = xa_umac_prune_dead_helpers(out1, hset)
            return cons(True, cons(out, xa_umac_out_privmap(hasm, out0)))

# Daemon-safe (`xa-try`) entrypoint expanding user macros and returning `(t forms . privmap)` or `(nil . err-msg)`.
# !caps: (!try !jit)
def xa_expand_user_macros_try(forms0):
    htry = xa_try((lambda : xa_umac_has_defmacro_p(forms0)))
    if (not al_equal(al_at(htry, 0), sym("ok"))):
        return cons(None, (al_at(htry, 1) if stringp(al_at(htry, 1)) else format_sexp(al_at(htry, 1))))
    elif (al_at(htry, 1) is None):
        xtry = xa_try((lambda : xa_umac_chk_no_xam_defs(forms0)))
        if al_equal(al_at(xtry, 0), sym("ok")):
            return cons(True, cons(forms0, None))
        else:
            return cons(None, (al_at(xtry, 1) if stringp(al_at(xtry, 1)) else format_sexp(al_at(xtry, 1))))
    else:
        ptry = xa_try((lambda : xa_umac_prep(forms0)))
        if (not al_equal(al_at(ptry, 0), sym("ok"))):
            return cons(None, (al_at(ptry, 1) if stringp(al_at(ptry, 1)) else format_sexp(al_at(ptry, 1))))
        else:
            pr = al_at(ptry, 1)
            hasm = nth(0, pr)
            mforms = nth(1, pr)
            start_id = nth(2, pr)
            imp_unqual = nth(3, pr)
            scope = nth(4, pr)
            res = xa_umac_run_pass_try_core(mforms, start_id, 0, None, xa_umac_total_fuel(), None, imp_unqual)
            if (head(res) is None):
                return res
            else:
                etry = xa_try(
                    (lambda : (
                        lambda out0:
                            (
                                lambda hset:
                                    (
                                        lambda out1:
                                            (
                                                lambda _chk:
                                                    (
                                                        lambda _msc:
                                                            cons(xa_umac_prune_dead_helpers(out1, hset), xa_umac_out_privmap(hasm, out0))
                                                    )(xa_umac_chk_scope_traits(out1, scope))
                                            )(xa_check_no_internal_ops(out1))
                                    )((xa_mod_enforce_privs(xa_mh_strip(out0)) if al_truthy(hasm) else out0))
                            )(tail(tail(res)))
                    )(head(tail(res))))
                )
                if al_equal(al_at(etry, 0), sym("ok")):
                    return cons(True, al_at(etry, 1))
                else:
                    return cons(None, (al_at(etry, 1) if stringp(al_at(etry, 1)) else format_sexp(al_at(etry, 1))))

# Top-level user macro expander raising a compile error on expansion failure (optionally allowing host stash ops).
# !caps: !jit
def xa_expand_user_macros_opts(forms0, allow_stash):
    return xa_expand_user_macros_if(forms0, allow_stash, None)

# Expand user macros (field type names of sibling XIF metadata `ifm` recognized), raising a compile error on failure;
# returns `(forms . privmap)` for `xa-mod-localize-gen-privs`.
# !caps: !jit
def xa_expand_user_macros_pm(forms0, allow_stash, ifm):
    forms1 = forms0
    spm = None
    if (xa_umac_has_defmacro_p(forms1) is None):
        _chkx = xa_umac_chk_no_xam_defs(forms1)
        return cons(forms1, spm)
    else:
        r = xa_expand_user_macros_safe_opts(forms1, allow_stash, ifm)
        if al_truthy(head(r)):
            return cons(head(tail(r)), (spm if (tail(tail(r)) is None) else tail(tail(r))))
        else:
            raise RuntimeError(("Macro expansion error: " + tail(r)))

# Expand user macros after recognizing field type names supplied by sibling XIF metadata.
# !caps: !jit
def xa_expand_user_macros_if(forms0, allow_stash, ifm):
    return head(xa_expand_user_macros_pm(forms0, allow_stash, ifm))

# Top-level user macro expander raising a compile error on expansion failure (fast no-op when no `defmacro` exists).
# !caps: !jit
def xa_expand_user_macros(forms0):
    return xa_expand_user_macros_opts(forms0, None)

# Unified program frontend expansion: runs user macro expansion if `defmacro` is present, else normalizes vec literals and expands modules.
# !caps: !jit
def xa_expand_program(forms0):
    return xa_expand_program_if(forms0, None)

# Check whether a formatted `f64` string already contains `.`, `e`, or `E` so integer-valued floats get a `.0` suffix.
def xa_fmt_f64_has_dot_exp_p(s, i, n):
    if (i >= n):
        return None
    else:
        cc = al_at(s, i)
        if (al_equal(cc, 46) or al_equal(cc, 101) or al_equal(cc, 69)):
            return True
        else:
            return xa_fmt_f64_has_dot_exp_p(s, (i + 1), n)

# Format an `f64` value as valid readable Alien source (`1e999`, `-1e999`, or decimal with `.0`), failing closed on
# `NaN` because Alien's reader has no `NaN` literal (emitting `(f64 "nan")` corrupts quoted data and invites capture).
def xa_fmt_src_f64(x):
    if (not al_num_eq(x, x)):
        raise RuntimeError("Cannot serialize f64 NaN as Alien source (no NaN reader literal)")
    else:
        s = f64_to_str(x)
        if al_equal(s, "inf"):
            return "1e999"
        elif al_equal(s, "-inf"):
            return "-1e999"
        elif al_truthy(xa_fmt_f64_has_dot_exp_p(s, 0, al_len(s))):
            return s
        else:
            return (s + ".0")

# Recognize a proper `(__xa_vec_lit ...)` list form so the source printer renders it back as `#(...)`.
def xa_fmt_src_is_veclit_p(v):
    if (pairp(v) is None):
        return None
    else:
        hd = head(v)
        return (
            (xa_std_proper_list_p(tail(v)) if al_equal(str(hd), "__xa_vec_lit") else None)
            if symbolp(hd)
            else None
        )

# Recognize a proper 2-element `(unquote x)`, `(unquote-splicing x)`, or `(quasiquote x)` form for quasiquote depth tracking.
def xa_fmt_src_is_qq_form_p(v):
    if (pairp(v) and symbolp(head(v)) and pairp(tail(v)) and (tail(tail(v)) is None)):
        hn = string_downcase(str(head(v)))
        return (al_equal(hn, "unquote") or (al_equal(hn, "unquote-splicing") or al_equal(hn, "quasiquote")))
    else:
        return None

# Return the element printer mode for vectors (`mode` inside `case` keys or quasiquote templates, else `4`).
def xa_fmt_src_vec_mode(mode):
    if (al_equal(mode, 6) or (mode >= 10)):
        return mode
    else:
        return 4

# Push reversed list elements onto the worklist using `(m0 m1 m2)` for indices `0`, `1`, and `>= 2`.
def xa_fmt_src_push_rev_modes(relems, idx, m0, m1, m2, stk):
    if (relems is None):
        return stk
    else:
        itm = head(relems)
        nxt = tail(relems)
        em = (m0 if al_equal(idx, 0) else (m1 if al_equal(idx, 1) else m2))
        s1 = cons(cons(1, cons(em, itm)), stk)
        if (nxt is None):
            return s1
        else:
            s2 = cons(cons(0, " "), s1)
            return xa_fmt_src_push_rev_modes(nxt, (idx - 1), m0, m1, m2, s2)

# Push reversed list elements separated by spaces onto the iterative S-expression source-printer worklist.
def xa_fmt_src_push_rev_elems(relems, mode, stk):
    if (relems is None):
        return stk
    else:
        itm = head(relems)
        nxt = tail(relems)
        s1 = cons(cons(1, cons(mode, itm)), stk)
        if (nxt is None):
            return s1
        else:
            s2 = cons(cons(0, " "), s1)
            return xa_fmt_src_push_rev_elems(nxt, mode, s2)

# Push vector elements separated by spaces onto the iterative source-printer worklist using `vmode`.
def xa_fmt_src_push_vec_elems(v, i, vmode, stk):
    if (i < 0):
        return stk
    else:
        s1 = cons(cons(1, cons(vmode, al_vec_ref(v, i))), stk)
        s2 = (cons(cons(0, " "), s1) if (i > 0) else s1)
        return xa_fmt_src_push_vec_elems(v, (i - 1), vmode, s2)

# Push an improper dotted-pair tail (` . <tail>`) onto the iterative source-printer worklist.
def xa_fmt_src_pair_tail(tail_2, mode, stk):
    if (tail_2 is None):
        return stk
    else:
        s1 = cons(cons(1, cons(mode, tail_2)), stk)
        return cons(cons(0, " . "), s1)

# Collect a list spine in reverse order with element count and terminating tail, stopping before embedded
# `__xa_vec_lit` forms (and before dotted `unquote`/`unquote-splicing`/`quasiquote` tails inside quasiquote).
def xa_fmt_src_collect_list(cur, mode, acc, cnt):
    if (pairp(cur) is None):
        return [acc, cur, cnt]
    elif al_truthy(xa_fmt_src_is_veclit_p(cur)):
        return [acc, cur, cnt]
    elif ((mode >= 10) and (cnt > 0) and al_truthy(xa_fmt_src_is_qq_form_p(cur))):
        return [acc, cur, cnt]
    else:
        return xa_fmt_src_collect_list(tail(cur), mode, cons(head(cur), acc), (cnt + 1))

# Compute `(m0 m1 m2)` child modes for a list pair, mirroring `xa-nvl-modes` / `xa-nvl-visit-qq-pair` so
# code-position `(quote <f64>)` unquotes only in true code mode (never inside quotes, quasiquotes, or `case` keys).
def xa_fmt_src_list_modes(mode, item):
    hd = head(item)
    tl = tail(item)
    hn = (string_downcase(str(hd)) if symbolp(hd) else "")
    if (mode >= 10):
        if ((al_equal(hn, "unquote") or al_equal(hn, "unquote-splicing")) and
            pairp(tl) and
            (tail(tl) is None)):
            nk = (1 if al_equal(mode, 10) else (mode - 1))
            return [1, nk, nk]
        elif (al_equal(hn, "quasiquote") and pairp(tl) and (tail(tl) is None)):
            return [1, (mode + 1), (mode + 1)]
        else:
            return [mode, mode, mode]
    elif al_equal(mode, 4):
        return [4, 4, 4]
    elif al_equal(mode, 6):
        return [6, 6, 6]
    elif al_equal(mode, 5):
        return [6, 1, 1]
    elif al_equal(hn, "quote"):
        return [1, 4, 4]
    elif al_equal(hn, "quasiquote"):
        return [1, 10, 10]
    elif al_equal(hn, "case"):
        return [1, 1, 5]
    else:
        return [1, 1, 1]

# Render a pair form as `#(...)`, `'datum` (unquoting f64 only in true code mode), or a proper/dotted list.
def xa_fmt_src_pair(item, mode, stk, out, lp, rp):
    if al_truthy(xa_fmt_src_is_veclit_p(item)):
        elems = tail(item)
        if (elems is None):
            return xa_fmt_src_loop(stk, cons("#()", out), lp, rp)
        else:
            s1 = cons(cons(0, rp), stk)
            s2 = xa_fmt_src_push_rev_elems(reverse(elems), xa_fmt_src_vec_mode(mode), s1)
            return xa_fmt_src_loop(s2, cons(("#" + lp), out), lp, rp)
    elif al_truthy(xa_std_is_quote_form(item)):
        qval = nth(1, item)
        if (al_equal(mode, 1) and f64p(qval)):
            return xa_fmt_src_loop(stk, cons(xa_fmt_src_f64(qval), out), lp, rp)
        else:
            return xa_fmt_src_loop(cons(cons(1, cons(4, qval)), stk), cons("'", out), lp, rp)
    else:
        col = xa_fmt_src_collect_list(item, mode, None, 0)
        relems = nth(0, col)
        tail_2 = nth(1, col)
        cnt = nth(2, col)
        ms = xa_fmt_src_list_modes(mode, item)
        m0 = nth(0, ms)
        m1 = nth(1, ms)
        m2 = nth(2, ms)
        s1 = cons(cons(0, rp), stk)
        s2 = xa_fmt_src_pair_tail(tail_2, m2, s1)
        s3 = xa_fmt_src_push_rev_modes(relems, (cnt - 1), m0, m1, m2, s2)
        return xa_fmt_src_loop(s3, cons(lp, out), lp, rp)

# Iterative stack-based S-expression printer turning expanded AST values back into valid Alien source text.
def xa_fmt_src_loop(stk, out, lp, rp):
    if (stk is None):
        return xa_std_join_rev(out)
    else:
        top = head(stk)
        rem = tail(stk)
        tag = head(top)
        if al_equal(tag, 0):
            return xa_fmt_src_loop(rem, cons(tail(top), out), lp, rp)
        else:
            payload = tail(top)
            mode = head(payload)
            item = tail(payload)
            if (item is None):
                return xa_fmt_src_loop(rem, cons("nil", out), lp, rp)
            elif symbolp(item):
                return xa_fmt_src_loop(rem, cons(xa_std_sym_repr(str(item)), out), lp, rp)
            elif f64p(item):
                return xa_fmt_src_loop(rem, cons(xa_fmt_src_f64(item), out), lp, rp)
            elif numberp(item):
                return xa_fmt_src_loop(rem, cons(str(item), out), lp, rp)
            elif stringp(item):
                return xa_fmt_src_loop(rem, cons(xa_std_escape_str(item), out), lp, rp)
            elif vecp(item):
                n = al_len(item)
                if al_equal(n, 0):
                    return xa_fmt_src_loop(rem, cons("#()", out), lp, rp)
                else:
                    s1 = cons(cons(0, rp), rem)
                    s2 = xa_fmt_src_push_vec_elems(item, (n - 1), xa_fmt_src_vec_mode(mode), s1)
                    return xa_fmt_src_loop(s2, cons(("#" + lp), out), lp, rp)
            elif pairp(item):
                return xa_fmt_src_pair(item, mode, rem, out, lp, rp)
            else:
                return xa_fmt_src_loop(rem, cons(format_sexp(item), out), lp, rp)

# Format a sequence of top-level expanded forms separated by blank lines into a source program string.
def xa_fmt_src_prog_loop(forms, acc, lp, rp):
    if (forms is None):
        return xa_std_join_rev(cons("\n", acc))
    else:
        job = cons(1, cons(1, head(forms)))
        fstr = xa_fmt_src_loop([job], None, lp, rp)
        nxt = tail(forms)
        if (nxt is None):
            return xa_fmt_src_prog_loop(nxt, cons(fstr, acc), lp, rp)
        else:
            return xa_fmt_src_prog_loop(nxt, cons("\n\n", cons(fstr, acc)), lp, rp)

# Record `<mod>/<sym>` entries from a module `(export ...)` clause into the unit's exported-symbol AVL set.
def xa_xao_add_mod_exps(mname, syms, acc):
    if (pairp(syms) is None):
        return acc
    else:
        s = head(syms)
        if symbolp(s):
            return xa_xao_add_mod_exps(mname, tail(syms), xa_avl_put((mname + ("/" + string_downcase(str(s)))), True, acc))
        else:
            return xa_xao_add_mod_exps(mname, tail(syms), acc)

# Scan a `(module <name> ...)` body for `(export ...)` clauses to determine which macros are exported.
def xa_xao_scan_mod_exps(mname, body, acc):
    if (pairp(body) is None):
        return acc
    else:
        f = head(body)
        if (pairp(f) and symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "export")):
            return xa_xao_scan_mod_exps(mname, tail(body), xa_xao_add_mod_exps(mname, tail(f), acc))
        else:
            return xa_xao_scan_mod_exps(mname, tail(body), acc)

# Collect all exported `<mod>/<sym>` names across every `(module ...)` block in a compilation unit.
def xa_xao_unit_mod_exports(forms, acc):
    if (pairp(forms) is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "module") and
            pairp(tail(f)) and
            symbolp(nth(1, f))):
            return xa_xao_unit_mod_exports(tail(forms), xa_xao_scan_mod_exps(string_downcase(str(nth(1, f))), tail(tail(f)), acc))
        else:
            return xa_xao_unit_mod_exports(tail(forms), acc)

# Build the per-unit mangling map (`name -> __xam_p<uid>_<name>`) for pure private helpers (`def-`/`defun-local`).
def xa_xao_collect_priv_rmap(forms, uid, rmap):
    if (pairp(forms) is None):
        return rmap
    else:
        f = head(forms)
        fn = (
            xa_def_hdr_name(nth(1, f))
            if (pairp(f) and al_truthy(xa_proper_list_p(f)) and symbolp(head(f)) and (xa_list_len(f) >= 4))
            else None
        )
        if (not (fn is None)):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "def-") or al_equal(hn, "defun-local")):
                sig = xa_split_defun_sig(tail(tail(tail(f))))
                nm = string_downcase(str(fn))
                if al_truthy(nth(2, sig)):
                    return xa_xao_collect_priv_rmap(tail(forms), uid, rmap)
                else:
                    mangled = string_to_symbol(("__xam_p" + (str(uid) + ("_" + nm))))
                    return xa_xao_collect_priv_rmap(tail(forms), uid, xa_avl_put(nm, mangled, rmap))
            else:
                return xa_xao_collect_priv_rmap(tail(forms), uid, rmap)
        else:
            return xa_xao_collect_priv_rmap(tail(forms), uid, rmap)

# CPS helper alpha-renaming elements of a proper or dotted list during cross-unit XAO macro prelude mangling.
def xa_xao_arw_list(xs, rmap, lex, kstk):
    if (xs is None):
        return xa_xao_arw_co(None, kstk)
    elif pairp(xs):
        return xa_xao_arw_ev(head(xs), rmap, lex, cons([0, None, tail(xs), rmap, lex], kstk))
    else:
        return xa_xao_arw_ev(xs, rmap, lex, kstk)

# Element-by-element XAO alpha-renamer for `__xa_vec_lit` inside quasiquote templates.
def xa_xao_arw_qq_vec(xs, depth, rmap, lex, kstk):
    if (pairp(xs) is None):
        return xa_xao_arw_co(xs, kstk)
    else:
        return xa_xao_arw_qq(head(xs), depth, rmap, lex, cons([14, tail(xs), depth, rmap, lex], kstk))

# CPS helper alpha-renaming only unquoted expressions inside `quasiquote` templates for XAO macro preludes.
def xa_xao_arw_qq(form, depth, rmap, lex, kstk):
    if (pairp(form) is None):
        return xa_xao_arw_co(form, kstk)
    else:
        hd = head(form)
        tl = tail(form)
        if (symbolp(hd) and al_equal(string_downcase(str(hd)), "__xa_vec_lit")):
            return xa_xao_arw_qq_vec(tl, depth, rmap, lex, cons([4, hd], kstk))
        elif (symbolp(hd) and
            (al_equal(string_downcase(str(hd)), "unquote") or
                al_equal(string_downcase(str(hd)), "unquote-splicing")) and
            pairp(tl) and
            (tail(tl) is None)):
            if al_equal(depth, 0):
                return xa_xao_arw_ev(head(tl), rmap, lex, cons([5, hd], kstk))
            else:
                return xa_xao_arw_qq(head(tl), (depth - 1), rmap, lex, cons([5, hd], kstk))
        elif (symbolp(hd) and
            al_equal(string_downcase(str(hd)), "quasiquote") and
            pairp(tl) and
            (tail(tl) is None)):
            return xa_xao_arw_qq(head(tl), (depth + 1), rmap, lex, cons([5, hd], kstk))
        else:
            return xa_xao_arw_qq(hd, depth, rmap, lex, cons([3, tl, depth, rmap, lex], kstk))

# CPS helper alpha-renaming `let`/`let*`/`par-let` binding RHSs and bodies while respecting lexical shadowing.
def xa_xao_arw_let_step(hd, nd, td, body, blex, is_st, olex, rmap, kstk):
    if (td is None):
        return xa_xao_arw_list(body, rmap, blex, cons([1, [hd, reverse(nd)]], kstk))
    else:
        b0 = head(td)
        nlex = (blex if al_truthy(is_st) else olex)
        if (pairp(b0) and pairp(tail(b0)) and (tail(tail(b0)) is None)):
            return xa_xao_arw_ev(nth(1, b0), rmap, nlex, cons(
                [2, hd, nd, tail(td), body, head(b0), xa_umac_bind_one_avl(head(b0), blex), is_st, olex, rmap],
                kstk
            ))
        elif (pairp(b0) and (tail(b0) is None)):
            return xa_xao_arw_let_step(hd, cons(b0, nd), tail(td), body, xa_umac_bind_one_avl(head(b0), blex), is_st, olex, rmap, kstk)
        elif symbolp(b0):
            return xa_xao_arw_let_step(hd, cons(b0, nd), tail(td), body, xa_umac_bind_one_avl(b0, blex), is_st, olex, rmap, kstk)
        else:
            return xa_xao_arw_list(body, rmap, blex, cons([1, [hd, xa_append_fast(reverse(nd), td)]], kstk))

# CPS helper alpha-renaming `case` clause bodies while leaving datum heads untouched.
def xa_xao_arw_case(cls, rmap, lex, kstk):
    if (pairp(cls) is None):
        return xa_xao_arw_co(cls, kstk)
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_xao_arw_list(tail(cl), rmap, lex, cons([6, None, tail(cls), head(cl), rmap, lex], kstk))
        else:
            return xa_xao_arw_co(cls, kstk)

# CPS helper alpha-renaming `match`/`recv-match` clauses while shadowing pattern-bound variables.
def xa_xao_arw_match_cl(cl, done, rest, isrecv, rmap, lex, kstk):
    if ((pairp(cl) is None) or (pairp(tail(cl)) is None)):
        return xa_xao_arw_co(cl, cons([8, done, rest, isrecv, rmap, lex], kstk))
    else:
        pat = head(cl)
        crem = tail(cl)
        if (al_truthy(isrecv) and
            pairp(pat) and
            symbolp(head(pat)) and
            al_equal(string_downcase(str(head(pat))), ":after") and
            pairp(tail(pat))):
            return xa_xao_arw_ev(nth(1, pat), rmap, lex, cons([9, done, rest, head(pat), crem, isrecv, rmap, lex], kstk))
        else:
            nlex = xa_umac_clause_pat_lex_avl(pat, lex)
            return xa_xao_arw_list(crem, rmap, nlex, cons([7, done, rest, pat, isrecv, rmap, lex], kstk))

# CPS-style AST alpha-renamer substituting unit-mangled `__xam_p<uid>_<name>` helper names across macro/helper bodies.
def xa_xao_arw_ev(expr, rmap, lex, kstk):
    if symbolp(expr):
        sn = string_downcase(str(expr))
        if (xa_avl_get(sn, lex) is None):
            hit = xa_avl_get(sn, rmap)
            return xa_xao_arw_co((expr if (hit is None) else tail(hit)), kstk)
        else:
            return xa_xao_arw_co(expr, kstk)
    elif (pairp(expr) is None):
        return xa_xao_arw_co(expr, kstk)
    elif (symbolp(head(expr)) is None):
        return xa_xao_arw_list(expr, rmap, lex, kstk)
    else:
        hd = head(expr)
        args = tail(expr)
        hn = string_downcase(str(head(expr)))
        if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
            return xa_xao_arw_co(expr, kstk)
        elif (al_equal(hn, "quasiquote") and pairp(args) and (tail(args) is None)):
            return xa_xao_arw_qq(head(args), 0, rmap, lex, cons([5, hd], kstk))
        elif ((al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*")) and pairp(args)):
            if pairp(head(args)):
                return xa_xao_arw_let_step(hd, None, head(args), tail(args), lex, al_equal(hn, "let*"), lex, rmap, kstk)
            else:
                return xa_xao_arw_list(tail(args), rmap, lex, cons([1, [hd, head(args)]], kstk))
        elif ((al_equal(hn, "bind") or al_equal(hn, "mv-let")) and pairp(args) and pairp(tail(args))):
            nlex = xa_umac_bind_ps_avl(head(args), lex)
            return xa_xao_arw_ev(nth(1, args), rmap, lex, cons([10, hd, head(args), tail(tail(args)), rmap, nlex], kstk))
        elif (al_equal(hn, "lambda") and pairp(args)):
            nlex = xa_umac_bind_ps_avl(head(args), lex)
            return xa_xao_arw_list(tail(args), rmap, nlex, cons([1, [hd, head(args)]], kstk))
        elif (al_equal(hn, "case") and pairp(args)):
            return xa_xao_arw_ev(head(args), rmap, lex, cons([11, hd, tail(args), rmap, lex], kstk))
        elif (al_equal(hn, "match") and pairp(args)):
            return xa_xao_arw_ev(head(args), rmap, lex, cons([12, hd, tail(args), rmap, lex], kstk))
        elif al_equal(hn, "recv-match"):
            if pairp(args):
                return xa_xao_arw_match_cl(head(args), None, tail(args), True, rmap, lex, cons([1, [hd]], kstk))
            else:
                return xa_xao_arw_co(expr, kstk)
        else:
            hit = (xa_avl_get(hn, rmap) if (xa_avl_get(hn, lex) is None) else None)
            nhd = (hd if (hit is None) else tail(hit))
            return xa_xao_arw_list(args, rmap, lex, cons([1, [nhd]], kstk))

# Continuation dispatcher for the CPS XAO macro-prelude alpha-renamer.
def xa_xao_arw_co(val, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        k = head(fr)
        if al_equal(k, 0):
            nd = cons(val, nth(1, fr))
            td = nth(2, fr)
            if (td is None):
                return xa_xao_arw_co(reverse(nd), rem)
            elif pairp(td):
                return xa_xao_arw_ev(head(td), nth(3, fr), nth(4, fr), cons([0, nd, tail(td), nth(3, fr), nth(4, fr)], rem))
            else:
                return xa_xao_arw_ev(td, nth(3, fr), nth(4, fr), cons([13, reverse(nd)], rem))
        elif al_equal(k, 1):
            return xa_xao_arw_co(xa_append_fast(nth(1, fr), val), rem)
        elif al_equal(k, 2):
            return xa_xao_arw_let_step(nth(1, fr), cons([nth(5, fr), val], nth(2, fr)), nth(3, fr), nth(4, fr), nth(6, fr), nth(7, fr), nth(8, fr), nth(9, fr), rem)
        elif al_equal(k, 3):
            return xa_xao_arw_qq(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), cons([4, val], rem))
        elif al_equal(k, 4):
            return xa_xao_arw_co(cons(nth(1, fr), val), rem)
        elif al_equal(k, 5):
            return xa_xao_arw_co([nth(1, fr), val], rem)
        elif al_equal(k, 6):
            nd = cons(cons(nth(3, fr), val), nth(1, fr))
            td = nth(2, fr)
            if (pairp(td) is None):
                return xa_xao_arw_co(reverse(nd), rem)
            else:
                cl = head(td)
                if pairp(cl):
                    return xa_xao_arw_list(tail(cl), nth(4, fr), nth(5, fr), cons([6, nd, tail(td), head(cl), nth(4, fr), nth(5, fr)], rem))
                else:
                    return xa_xao_arw_co(xa_append_fast(reverse(nd), td), rem)
        elif al_equal(k, 7):
            nd = cons(cons(nth(3, fr), val), nth(1, fr))
            td = nth(2, fr)
            if (pairp(td) is None):
                return xa_xao_arw_co(reverse(nd), rem)
            else:
                return xa_xao_arw_match_cl(head(td), nd, tail(td), nth(4, fr), nth(5, fr), nth(6, fr), rem)
        elif al_equal(k, 8):
            nd = cons(val, nth(1, fr))
            td = nth(2, fr)
            if (pairp(td) is None):
                return xa_xao_arw_co(reverse(nd), rem)
            else:
                return xa_xao_arw_match_cl(head(td), nd, tail(td), nth(3, fr), nth(4, fr), nth(5, fr), rem)
        elif al_equal(k, 9):
            return xa_xao_arw_list(nth(4, fr), nth(6, fr), nth(7, fr), cons([7, nth(1, fr), nth(2, fr), [nth(3, fr), val], nth(5, fr), nth(6, fr), nth(7, fr)], rem))
        elif al_equal(k, 10):
            return xa_xao_arw_list(nth(3, fr), nth(4, fr), nth(5, fr), cons([1, [nth(1, fr), nth(2, fr), val]], rem))
        elif al_equal(k, 11):
            return xa_xao_arw_case(nth(2, fr), nth(3, fr), nth(4, fr), cons([1, [nth(1, fr), val]], rem))
        elif al_equal(k, 12):
            cls = nth(2, fr)
            if pairp(cls):
                return xa_xao_arw_match_cl(head(cls), None, tail(cls), None, nth(3, fr), nth(4, fr), cons([1, [nth(1, fr), val]], rem))
            else:
                return xa_xao_arw_co([nth(1, fr), val], rem)
        elif al_equal(k, 14):
            return xa_xao_arw_qq_vec(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), cons([4, val], rem))
        else:
            return xa_xao_arw_co(xa_xao_append_dotted(nth(1, fr), val), rem)

# Prepend a proper list prefix onto an arbitrary (possibly dotted) tail.
def xa_xao_append_dotted(xs, tl):
    return xa_xao_rev_dotted(reverse(xs), tl)

# Tail-recursive helper reversing a prefix onto a possibly improper tail.
def xa_xao_rev_dotted(rxs, acc):
    if (rxs is None):
        return acc
    else:
        return xa_xao_rev_dotted(tail(rxs), cons(head(rxs), acc))

# Alpha-rename a sequence of expressions under a unit's mangling map and lexical scope.
def xa_xao_arw_exprs(exprs, rmap, lex, acc):
    if (exprs is None):
        return reverse(acc)
    else:
        return xa_xao_arw_exprs(tail(exprs), rmap, lex, cons(xa_xao_arw_ev(head(exprs), rmap, lex, None), acc))

# Alpha-rename refinement-predicate expressions inside a parameter list while preserving dotted tails.
def xa_xao_arw_params_loop(ps, rmap, lex, acc):
    if (pairp(ps) is None):
        if (ps is None):
            return reverse(acc)
        else:
            return xa_xao_append_dotted(reverse(acc), ps)
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p)))):
            np = [head(p), nth(1, p), xa_xao_arw_ev(nth(2, p), rmap, lex, None)]
            return xa_xao_arw_params_loop(tail(ps), rmap, lex, cons(np, acc))
        else:
            return xa_xao_arw_params_loop(tail(ps), rmap, lex, cons(p, acc))

# Alpha-rename a return-type refinement predicate (with `result` shadowed).
def xa_xao_arw_ret(rt, rmap, lex):
    if al_truthy(xa_umac_ret_ref_p(rt)):
        return [head(rt), xa_xao_arw_ev(nth(1, rt), rmap, xa_avl_put("result", True, lex), None)]
    else:
        return rt

# Rewrite a unit helper function definition to its mangled `__xam_p<uid>_<name>` symbol and alpha-rename its body.
def xa_xao_arw_def_form(f, rmap):
    if (rmap is None):
        return f
    else:
        hdr = nth(1, f)
        fn = xa_def_hdr_name(hdr)
        nm = string_downcase(str(fn))
        hit = xa_avl_get(nm, rmap)
        out_hd = (head(f) if (hit is None) else sym("def"))
        out_hdr = (hdr if (hit is None) else (cons(tail(hit), tail(hdr)) if pairp(hdr) else tail(hit)))
        ps = nth(2, f)
        lex = xa_umac_bind_ps_avl(ps, None)
        nps = xa_xao_arw_params_loop(ps, rmap, lex, None)
        sig = xa_split_defun_sig(tail(tail(tail(f))))
        nret = (xa_xao_arw_ret(nth(1, sig), rmap, lex) if al_truthy(head(sig)) else None)
        nbody = xa_xao_arw_exprs(nth(4, sig), rmap, lex, None)
        withcap = (cons(nth(3, sig), nbody) if al_truthy(nth(2, sig)) else nbody)
        nrest = (cons(sym("->"), cons(nret, withcap)) if al_truthy(head(sig)) else withcap)
        return cons(out_hd, cons(out_hdr, cons(nps, nrest)))

# Alpha-rename a `defmacro` body so references to unit helpers target their mangled prelude copies.
def xa_xao_arw_mac_form(mf, rmap):
    if (rmap is None):
        return mf
    else:
        ps = nth(2, mf)
        lex = xa_umac_bind_ps_avl(ps, None)
        nbody = xa_xao_arw_exprs(tail(tail(tail(mf))), rmap, lex, None)
        return cons(sym("defmacro"), cons(nth(1, mf), cons(ps, nbody)))

# Check whether a `defmacro` is globally visible (top-level or explicitly exported from its `module`).
def xa_xao_mac_exported_p(mf, mod_exps):
    mnm = string_downcase(str(nth(1, mf)))
    sl = string_find(mnm, "/", 0)
    if (sl < 0):
        return True
    else:
        return al_bool((not (xa_avl_get(mnm, mod_exps) is None)))

# Build the mangling map (`name -> __xam_p<uid>_<name>`) for pure public functions across XAO units.
def xa_xao_collect_pub_rmap(forms, uid, rmap):
    if (pairp(forms) is None):
        return rmap
    else:
        f = head(forms)
        fn = (
            xa_def_hdr_name(nth(1, f))
            if (pairp(f) and al_truthy(xa_proper_list_p(f)) and symbolp(head(f)) and (xa_list_len(f) >= 4))
            else None
        )
        if (not (fn is None)):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "def") or al_equal(hn, "defun")):
                sig = xa_split_defun_sig(tail(tail(tail(f))))
                nm = string_downcase(str(fn))
                if al_truthy(nth(2, sig)):
                    return xa_xao_collect_pub_rmap(tail(forms), uid, rmap)
                else:
                    mangled = string_to_symbol(("__xam_p" + (str(uid) + ("_" + nm))))
                    return xa_xao_collect_pub_rmap(tail(forms), uid, xa_avl_put(nm, mangled, rmap))
            else:
                return xa_xao_collect_pub_rmap(tail(forms), uid, rmap)
        else:
            return xa_xao_collect_pub_rmap(tail(forms), uid, rmap)

# Copy entries for `ks` from one AVL map into another.
def xa_xao_merge_avl_keys(ks, src, dst):
    if (ks is None):
        return dst
    else:
        k = head(ks)
        hit = xa_avl_get(k, src)
        return xa_xao_merge_avl_keys(tail(ks), src, (dst if (hit is None) else xa_avl_put(k, tail(hit), dst)))

# Overlay a unit's private mangling map on top of the shared public mangling map.
def xa_xao_merge_avl(over, base):
    if (over is None):
        return base
    else:
        return xa_xao_merge_avl_keys(xa_avl_keys_stk([over], None), over, base)

# Partition a unit's forms into module-private macros, exported macros, and non-macro forms.
def xa_xao_split_unit_macs(forms, mod_exps, priv_macs, exp_macs, other_forms):
    if (forms is None):
        return [reverse(priv_macs), reverse(exp_macs), reverse(other_forms)]
    else:
        f = head(forms)
        if (al_truthy(xa_umac_form_is_defmacro_p(f)) and
            al_truthy(xa_proper_list_p(f)) and
            (xa_list_len(f) >= 4) and
            symbolp(nth(1, f))):
            if al_truthy(xa_xao_mac_exported_p(f, mod_exps)):
                return xa_xao_split_unit_macs(tail(forms), mod_exps, priv_macs, cons(f, exp_macs), other_forms)
            else:
                return xa_xao_split_unit_macs(tail(forms), mod_exps, cons(f, priv_macs), exp_macs, other_forms)
        else:
            return xa_xao_split_unit_macs(tail(forms), mod_exps, priv_macs, exp_macs, cons(f, other_forms))

# Filter a form list down to `defmacro` forms whose names appear in `mset`.
def xa_xao_pick_mset_macs(forms, mset, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (al_truthy(xa_umac_form_is_defmacro_p(f)) and
            pairp(tail(f)) and
            symbolp(nth(1, f)) and
            (not (xa_avl_get(string_downcase(str(nth(1, f))), mset) is None))):
            return xa_xao_pick_mset_macs(tail(forms), mset, cons(f, acc))
        else:
            return xa_xao_pick_mset_macs(tail(forms), mset, acc)

# Iteratively expand a fixed subset (`base-mset`) of macros in sandbox waves until none of them remain active.
# !caps: !jit
def xa_xao_run_base_waves(forms, base_mset, start_id, pass_num, allow_pre, left):
    act_macs = xa_xao_pick_mset_macs(forms, base_mset, None)
    if (act_macs is None):
        return cons(True, forms)
    elif (pass_num >= 16):
        return cons(None, "Macro expansion meta-pass limit exceeded (max 16)")
    else:
        col = xa_umac_collect_macros(act_macs, None, None)
        all_mset = head(col)
        macs = tail(col)
        hm = xa_umac_index_helpers_in(forms, None, None, allow_pre)
        sp = xa_umac_split_ready(macs, all_mset, head(hm), tail(hm), None, None, cons(None, None), None)
        ready = nth(0, sp)
        helpers = nth(2, sp)
        if (ready is None):
            return cons(
                None,
                "Macro dependency cycle: no defmacro can compile without expanding another active defmacro"
            )
        else:
            _xchk1 = xa_umac_chk_no_xam_in(ready, allow_pre)
            _xchk2 = xa_umac_chk_no_xam_in(helpers, allow_pre)
            pm_info = xa_mod_find_privmeta(forms, None, None, None, None)
            privmap = nth(1, pm_info)
            hasauth = nth(2, pm_info)
            authcounts = (nth(3, pm_info) if al_truthy(hasauth) else None)
            pre_mset = (xa_xao_before_sep_macs(forms, None) if al_truthy(allow_pre) else None)
            cr_macs = xa_umac_compile_ready(ready, 0, None, None, None, None, privmap, hasauth, authcounts, pre_mset, None)
            mac_fns = head(cr_macs)
            forms2 = (xa_mod_update_privmeta(forms, tail(cr_macs), None) if al_truthy(hasauth) else forms)
            walker = xa_std_parse_lisp(xa_umac_walker_src())
            bundle = xa_append_fast(helpers, xa_append_fast(mac_fns, walker))
            rset = xa_umac_ready_set(ready, None)
            part = xa_umac_partition(forms2, rset, 0, None, None)
            smgs = xa_umac_mg_uniq_loop([forms], None, None)
            bres = xa_umac_exec_batches(bundle, tail(part), start_id, 0, None, True, 512, left, rset, smgs)
            if (head(bres) is None):
                return bres
            else:
                bo = tail(bres)
                nforms = xa_umac_splice_skel(head(part), nth(0, bo), None)
                nid = nth(1, bo)
                return xa_xao_run_base_waves(nforms, base_mset, nid, (pass_num + 1), allow_pre, nth(3, bo))

# Expand module-private macros inside their defining XAO unit before exporting the unit's macros to sibling units.
# !caps: !jit
def xa_xao_expand_priv_mod_macs(um, mod_exps):
    sp = xa_xao_split_unit_macs(um, mod_exps, None, None, None)
    pmacs = nth(0, sp)
    emacs = nth(1, sp)
    others = nth(2, sp)
    if (pmacs is None):
        return um
    else:
        pmset = head(xa_umac_collect_macros(pmacs, None, None))
        if (al_or(xa_umac_mentions_any(emacs, pmset), lambda: xa_umac_mentions_any(others, pmset)) is None):
            return um
        else:
            start_id = (xa_umac_max_mg_loop([um], 0) + 1)
            comb = xa_append_fast(pmacs, cons([sym("__xa_xao_unit_sep__")], xa_append_fast(others, emacs)))
            res = xa_xao_run_base_waves(comb, pmset, start_id, 0, None, xa_umac_total_fuel())
            if (head(res) is None):
                raise RuntimeError(("Macro expansion error: " + tail(res)))
            else:
                new_after = xa_xao_after_sep(tail(res))
                return xa_append_fast(pmacs, new_after)

# Index one XAO unit's mangled `def`/`struct`/`data` helpers and raw alias metadata for cross-unit macro prelude construction.
def xa_xao_index_unit_helpers(forms, uid, rmap, hmap, tmap, priv_raw, pub_raw):
    if (forms is None):
        return [hmap, tmap, cons(priv_raw, pub_raw)]
    else:
        f = head(forms)
        if (pairp(f) and al_truthy(xa_proper_list_p(f)) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                (xa_list_len(f) >= 4) and
                (not (xa_def_hdr_name(nth(1, f)) is None))):
                sig = xa_split_defun_sig(tail(tail(tail(f))))
                if al_truthy(nth(2, sig)):
                    return xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, tmap, priv_raw, pub_raw)
                else:
                    orig_nm = string_downcase(str(xa_def_hdr_name(nth(1, f))))
                    is_pub = (al_equal(hn, "def") or al_equal(hn, "defun"))
                    is_mod_priv = (al_bool((is_pub is None)) and al_bool((string_find(orig_nm, "/", 0) >= 0)))
                    nf = xa_xao_arw_def_form(f, rmap)
                    nfn = xa_def_hdr_name(nth(1, nf))
                    nm = string_downcase(str(nfn))
                    entry = [uid, orig_nm, nth(2, f), nfn]
                    pr1 = (
                        priv_raw
                        if (al_truthy(is_pub) or al_truthy(is_mod_priv))
                        else xa_avl_put((str(uid) + (":" + orig_nm)), entry, priv_raw)
                    )
                    pu1 = (xa_avl_put(orig_nm, entry, pub_raw) if al_truthy(is_pub) else pub_raw)
                    return xa_xao_index_unit_helpers(tail(forms), uid, rmap, xa_avl_put(nm, cons(uid, nf), hmap), tmap, pr1, pu1)
            elif ((al_equal(hn, "struct") or al_equal(hn, "defstruct")) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Struct error")
                sn = nth(0, hinfo)
                tpset = xa_str_list_to_avl(nth(2, hinfo), None)
                fields = xa_mac_struct_fields_in_with(f, None, tpset)
                tagf = cons(uid, f)
                h1 = xa_avl_put(("make-" + sn), tagf, xa_avl_put((sn + "-p"), tagf, hmap))
                h2 = xa_umac_add_struct_ops(sn, fields, tagf, h1)
                t1 = xa_avl_put(sn, tagf, tmap)
                return xa_xao_index_unit_helpers(tail(forms), uid, rmap, h2, t1, priv_raw, pub_raw)
            elif (al_equal(hn, "data") and
                (xa_list_len(f) >= 3) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Data error")
                tn = nth(0, hinfo)
                tagf = cons(uid, f)
                h1 = xa_avl_put((tn + "-p"), tagf, hmap)
                h2 = xa_umac_add_data_ops(tail(tail(f)), tagf, h1)
                t1 = xa_avl_put(tn, tagf, tmap)
                return xa_xao_index_unit_helpers(tail(forms), uid, rmap, h2, t1, priv_raw, pub_raw)
            elif (al_equal(hn, "type") and
                al_equal(xa_list_len(f), 3) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Type error")
                tn = nth(0, hinfo)
                tagf = cons(uid, f)
                t1 = xa_avl_put(tn, tagf, tmap)
                return xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, t1, priv_raw, pub_raw)
            else:
                return xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, tmap, priv_raw, pub_raw)
        else:
            return xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, tmap, priv_raw, pub_raw)

# Validate and collect exported `defmacro` definitions from one XAO unit with their bodies alpha-renamed.
def xa_xao_collect_unit_macs(forms, uid, mod_exps, rmap, mset, macs_acc):
    if (forms is None):
        return cons(mset, macs_acc)
    else:
        f = head(forms)
        if al_truthy(xa_umac_form_is_defmacro_p(f)):
            if ((xa_proper_list_p(f) is None) or (xa_list_len(f) < 4) or (symbolp(nth(1, f)) is None)):
                raise RuntimeError("Malformed defmacro: expected (defmacro name (params...) body...)")
            else:
                mnm = string_downcase(str(nth(1, f)))
                body = tail(tail(tail(f)))
                if al_truthy(xa_umac_reserved_p(mnm)):
                    raise RuntimeError(("Cannot define defmacro with reserved name: " + mnm))
                elif (not (xa_avl_get(mnm, mset) is None)):
                    raise RuntimeError(("Duplicate defmacro: " + mnm))
                elif (pairp(tail(body)) and al_truthy(xa_umac_cap_spec_p(head(body)))):
                    raise RuntimeError(("defmacro must be pure; capability annotations are not allowed on " + mnm))
                else:
                    _pchk = xa_umac_parse_params_loop(nth(2, f), None, None, mnm)
                    if al_truthy(xa_xao_mac_exported_p(f, mod_exps)):
                        nf = xa_xao_arw_mac_form(f, rmap)
                        return xa_xao_collect_unit_macs(tail(forms), uid, mod_exps, rmap, xa_avl_put(mnm, True, mset), cons(cons(uid, nf), macs_acc))
                    else:
                        return xa_xao_collect_unit_macs(tail(forms), uid, mod_exps, rmap, mset, macs_acc)
        else:
            return xa_xao_collect_unit_macs(tail(forms), uid, mod_exps, rmap, mset, macs_acc)

# Collect global type headers before the macro pass flattens any unit's modules.
def xa_xao_prescan_types(units, acc):
    if (units is None):
        return acc
    else:
        return xa_xao_prescan_types(tail(units), xa_mod_prescan_types(head(units), acc))

# Convert a list of `(__xa_mod_meta mname exps typs nullaries macs)` records into prelude-safe tuples without internal symbols.
def xa_xao_mod_metas_to_entries(ms, acc):
    if (ms is None):
        return reverse(acc)
    else:
        m = head(ms)
        return xa_xao_mod_metas_to_entries(tail(ms), cons(tail(m), acc))

# Merge one unit's extracted module interfaces into the manifest-wide `seed-mods` AVL map, rejecting duplicate module names.
def xa_xao_merge_unit_mods(ms, seen, acc):
    if (ms is None):
        return cons(seen, acc)
    else:
        m = head(ms)
        mnm = string_downcase(nth(1, m))
        if (not (xa_sb_has_p(mnm, seen) is None)):
            raise RuntimeError(("Module error: duplicate module " + mnm))
        else:
            return xa_xao_merge_unit_mods(tail(ms), xa_avl_put(mnm, True, seen), cons(m, acc))

# Prescan every unit in a macro-prelude manifest to collect all `(module ...)` interfaces for cross-unit `(import ...)`.
def xa_xao_prescan_mods(units, seen, acc):
    if (units is None):
        return reverse(acc)
    else:
        u = head(units)
        if al_truthy(xa_mod_has_forms_p(u)):
            uif = xa_mod_unit_iface(u, None)
            mr = xa_xao_merge_unit_mods(head(uif), seen, acc)
            return xa_xao_prescan_mods(tail(units), head(mr), tail(mr))
        else:
            return xa_xao_prescan_mods(tail(units), seen, acc)

# Build a `seed-mods` AVL map containing every sibling module interface except those defined locally in `forms`.
def xa_xao_other_mods_for_unit(forms, all_mods, acc):
    if (all_mods is None):
        return xa_mod_ifm_mods(reverse(acc), None)
    else:
        m = head(all_mods)
        mnm = string_downcase(nth(1, m))
        if al_truthy(xa_xao_unit_defines_mod_p(forms, mnm)):
            return xa_xao_other_mods_for_unit(forms, tail(all_mods), acc)
        else:
            return xa_xao_other_mods_for_unit(forms, tail(all_mods), cons(m, acc))

# Check whether `forms` directly declares a top-level `(module <mnm> ...)`.
def xa_xao_unit_defines_mod_p(forms, mnm):
    if (forms is None):
        return None
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "module") and
            pairp(tail(f)) and
            symbolp(nth(1, f)) and
            al_equal(string_downcase(str(nth(1, f))), mnm)):
            return True
        else:
            return xa_xao_unit_defines_mod_p(tail(forms), mnm)

# Pass 1 of XAO macro-prelude extraction: normalize, expand modules and private macros, and collect per-unit/public mangling maps.
# !caps: !jit
def xa_xao_pass1_units(units, uid, pub_rmap, uinfo_acc, outer_types, outer_mods):
    if (units is None):
        return cons(pub_rmap, reverse(uinfo_acc))
    else:
        u0 = xa_norm_vec_lits(head(units))
        _chk1 = xa_check_no_internal_syms_only(u0)
        _chk2 = xa_mod_chk_nested_modimp(u0)
        _chk3 = xa_umac_chk_no_xam_pre_only(u0)
        hasm = xa_mod_has_forms_p(u0)
        mod_exps = (xa_xao_unit_mod_exports(u0, None) if al_truthy(hasm) else None)
        seed_mods = (
            xa_xao_other_mods_for_unit(u0, outer_mods, None)
            if (al_truthy(hasm) and (not (outer_mods is None)))
            else None
        )
        um0 = (
            xa_mod_enforce_privs(xa_expand_modules_with_mods_opt(u0, outer_types, seed_mods, None))
            if al_truthy(hasm)
            else u0
        )
        um = (xa_xao_expand_priv_mod_macs(um0, mod_exps) if al_truthy(hasm) else um0)
        priv_rmap = xa_xao_collect_priv_rmap(um, uid, None)
        pub_rmap1 = xa_xao_collect_pub_rmap(um, uid, pub_rmap)
        return xa_xao_pass1_units(tail(units), (uid + 1), pub_rmap1, cons([uid, mod_exps, um, priv_rmap], uinfo_acc), outer_types, outer_mods)

# Pass 2 of XAO macro-prelude extraction: index all unit helpers and collect all alpha-renamed exported macros.
def xa_xao_pass2_units(uinfos, pub_rmap, mset, macs_acc, hmap, tmap, raw_pair, rmaps_acc):
    if (uinfos is None):
        return [reverse(macs_acc), hmap, tmap, raw_pair, rmaps_acc]
    else:
        ui = head(uinfos)
        uid = nth(0, ui)
        mod_exps = nth(1, ui)
        um = nth(2, ui)
        priv_rmap = nth(3, ui)
        rmap = xa_xao_merge_avl(priv_rmap, pub_rmap)
        hr = xa_xao_index_unit_helpers(um, uid, rmap, hmap, tmap, head(raw_pair), tail(raw_pair))
        mr = xa_xao_collect_unit_macs(um, uid, mod_exps, rmap, mset, macs_acc)
        return xa_xao_pass2_units(tail(uinfos), pub_rmap, head(mr), tail(mr), nth(0, hr), nth(1, hr), nth(2, hr), xa_avl_put(str(uid), rmap, rmaps_acc))

# Index tagged `(uid . defmacro)` entries by lowercase macro name into an AVL map.
def xa_xao_index_mac_map(tmacs, acc):
    if (tmacs is None):
        return acc
    else:
        mf = tail(head(tmacs))
        mnm = string_downcase(str(nth(1, mf)))
        return xa_xao_index_mac_map(tail(tmacs), xa_avl_put(mnm, mf, acc))

# Linear membership test checking whether `target` occurs in a list of lowercase symbol strings.
def xa_xao_sym_in_list_p(target: str, xs: XaCompStrList) -> bool:
    if (xs is None):
        return None
    elif al_equal(head(xs), target):
        return True
    else:
        return xa_xao_sym_in_list_p(target, tail(xs))

# Filter symbols down to ADT constructors registered in the unit-tagged helper map.
def xa_xao_filter_tagged_data_syms(syms, hmap, acc):
    if (syms is None):
        return acc
    else:
        nm = head(syms)
        hit = xa_avl_get(nm, hmap)
        if ((not (hit is None)) and
            pairp(tail(hit)) and
            pairp(tail(tail(hit))) and
            symbolp(head(tail(tail(hit)))) and
            al_equal(string_downcase(str(head(tail(tail(hit))))), "data")):
            return xa_xao_filter_tagged_data_syms(tail(syms), hmap, cons(cons(None, nm), acc))
        else:
            return xa_xao_filter_tagged_data_syms(tail(syms), hmap, acc)

# Gather initial helper and type-alias dependency symbols from all exported macros (pulling all symbols if a macro generates `defmacro`).
def xa_xao_seed_mac_syms(tmacs, hmap, tmap, acc):
    if (tmacs is None):
        return acc
    else:
        mf = tail(head(tmacs))
        body = tail(tail(tail(mf)))
        mlex = xa_umac_bind_ps_avl(nth(2, mf), None)
        bsyms = xa_umac_scan_eval_syms(xa_umac_push_lex_list(body, mlex, None), None)
        all_s = xa_umac_all_syms_loop([body], None)
        acc0 = xa_umac_tag_val_syms(bsyms, acc)
        acc1 = xa_xao_filter_tagged_data_syms(all_s, hmap, acc0)
        acc1b = xa_umac_filter_type_syms(all_s, tmap, acc1)
        acc2 = (
            xa_umac_tag_val_syms(all_s, acc1b)
            if al_truthy(xa_xao_sym_in_list_p("defmacro", all_s))
            else acc1b
        )
        return xa_xao_seed_mac_syms(tail(tmacs), hmap, tmap, acc2)

# Collect type, refinement, and ADT-constructor dependencies for a unit-tagged helper form.
def xa_xao_tagged_extra_syms(hf, hmap):
    hhd = string_downcase(str(head(hf)))
    if (al_equal(hhd, "struct") or al_equal(hhd, "defstruct")):
        return xa_umac_struct_field_type_syms(tail(tail(hf)), None)
    elif al_equal(hhd, "data"):
        return xa_umac_data_var_type_syms(tail(tail(hf)), None)
    elif al_equal(hhd, "type"):
        return xa_umac_tag_type_syms(xa_umac_all_syms_loop([nth(2, hf)], None), None)
    elif (al_equal(hhd, "def") or
        al_equal(hhd, "defun") or
        al_equal(hhd, "def-") or
        al_equal(hhd, "defun-local")):
        sig = xa_split_defun_sig(tail(tail(tail(hf))))
        hlex = xa_umac_bind_ps_avl(nth(2, hf), None)
        ts1 = xa_umac_param_type_syms(nth(2, hf), None)
        ts2 = (xa_umac_ret_type_syms(nth(1, sig), ts1) if al_truthy(head(sig)) else ts1)
        rstk0 = xa_umac_param_ref_evals(nth(2, hf), hlex, None)
        rstk = (xa_umac_ret_ref_evals(nth(1, sig), hlex, rstk0) if al_truthy(head(sig)) else rstk0)
        rsyms = xa_umac_tag_val_syms(xa_umac_scan_eval_syms(rstk, None), ts2)
        hbody = nth(4, sig)
        return xa_xao_filter_tagged_data_syms(xa_umac_all_syms_loop([hbody], None), hmap, rsyms)
    else:
        return None

# Transitive reachability closure across all XAO units collecting every helper and type needed by exported macros.
def xa_xao_reach_all(todo, hmap, tmap, mmap, vseen, tseen, mseen, facc):
    if (todo is None):
        return reverse(facc)
    else:
        it = head(todo)
        is_treq = head(it)
        nm = tail(it)
        rem = tail(todo)
        if al_truthy(is_treq):
            tvis = head(tseen)
            temit = tail(tseen)
            if (not (xa_avl_get(nm, tvis) is None)):
                return xa_xao_reach_all(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc)
            else:
                hit = xa_avl_get(nm, tmap)
                if (hit is None):
                    return xa_xao_reach_all(rem, hmap, tmap, mmap, vseen, cons(xa_avl_put(nm, True, tvis), temit), mseen, facc)
                else:
                    tagf = tail(hit)
                    uid = head(tagf)
                    hf = tail(tagf)
                    hnm0 = string_downcase(str((head(nth(1, hf)) if pairp(nth(1, hf)) else nth(1, hf))))
                    tkey = (str(uid) + (":" + hnm0))
                    already = al_bool((not (xa_avl_get(tkey, temit) is None)))
                    tseen1 = cons(xa_avl_put(nm, True, tvis), xa_avl_put(tkey, True, temit))
                    facc1 = (facc if al_truthy(already) else cons(tagf, facc))
                    hsyms = (None if al_truthy(already) else xa_xao_tagged_extra_syms(hf, hmap))
                    return xa_xao_reach_all(xa_rev_prepend(hsyms, rem), hmap, tmap, mmap, vseen, tseen1, mseen, facc1)
        else:
            vvis = head(vseen)
            vemit = tail(vseen)
            if (not (xa_avl_get(nm, vvis) is None)):
                return xa_xao_reach_all(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc)
            else:
                mhit = xa_avl_get(nm, mmap)
                if ((not (mhit is None)) and (xa_avl_get(nm, mseen) is None)):
                    mf = tail(mhit)
                    msyms = xa_umac_tag_val_syms(xa_umac_all_syms_loop([tail(tail(tail(mf)))], None), None)
                    return xa_xao_reach_all(xa_rev_prepend(msyms, rem), hmap, tmap, mmap, cons(xa_avl_put(nm, True, vvis), vemit), tseen, xa_avl_put(nm, True, mseen), facc)
                else:
                    hit = xa_avl_get(nm, hmap)
                    if (hit is None):
                        return xa_xao_reach_all(rem, hmap, tmap, mmap, cons(xa_avl_put(nm, True, vvis), vemit), tseen, mseen, facc)
                    else:
                        tagf = tail(hit)
                        uid = head(tagf)
                        hf = tail(tagf)
                        hhd = string_downcase(str(head(hf)))
                        is_type = (
                            al_equal(hhd, "struct") or
                            (al_equal(hhd, "defstruct") or (al_equal(hhd, "data") or al_equal(hhd, "type")))
                        )
                        hnm0 = string_downcase(str((head(nth(1, hf)) if pairp(nth(1, hf)) else nth(1, hf))))
                        fkey = (str(uid) + (":" + hnm0))
                        if al_truthy(is_type):
                            tvis = head(tseen)
                            temit = tail(tseen)
                            already = al_bool((not (xa_avl_get(fkey, temit) is None)))
                            vseen1 = cons(xa_avl_put(nm, True, vvis), vemit)
                            tseen1 = cons(tvis, xa_avl_put(fkey, True, temit))
                            facc1 = (facc if al_truthy(already) else cons(tagf, facc))
                            hsyms = (None if al_truthy(already) else xa_xao_tagged_extra_syms(hf, hmap))
                            return xa_xao_reach_all(xa_rev_prepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen1, mseen, facc1)
                        else:
                            already = al_bool((not (xa_avl_get(fkey, vemit) is None)))
                            vseen1 = cons(xa_avl_put(nm, True, vvis), xa_avl_put(fkey, True, vemit))
                            facc1 = (facc if al_truthy(already) else cons(tagf, facc))
                            is_def = (
                                al_equal(hhd, "def") or
                                (al_equal(hhd, "defun") or (al_equal(hhd, "def-") or al_equal(hhd, "defun-local")))
                            )
                            hbody = (
                                nth(4, xa_split_defun_sig(tail(tail(tail(hf)))))
                                if (al_truthy(is_def) and (already is None))
                                else None
                            )
                            hlex = (xa_umac_bind_ps_avl(nth(2, hf), None) if (al_truthy(is_def) and (already is None)) else None)
                            hsyms0 = (
                                None
                                if al_truthy(already)
                                else xa_umac_tag_val_syms(xa_umac_scan_eval_syms(xa_umac_push_lex_list(hbody, hlex, None), None), None)
                            )
                            hsyms = (None if al_truthy(already) else xa_rev_prepend(xa_xao_tagged_extra_syms(hf, hmap), hsyms0))
                            return xa_xao_reach_all(xa_rev_prepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen, mseen, facc1)

# Identify macro-generating macros (macros whose bodies mention `defmacro`) requiring pre-harvesting across units.
def xa_xao_macgen_set(tmacs, acc):
    if (tmacs is None):
        return acc
    else:
        mf = tail(head(tmacs))
        mnm = string_downcase(str(nth(1, mf)))
        all_s = xa_umac_all_syms_loop([tail(tail(tail(mf)))], None)
        if al_truthy(xa_xao_sym_in_list_p("defmacro", all_s)):
            return xa_xao_macgen_set(tail(tmacs), xa_avl_put(mnm, True, acc))
        else:
            return xa_xao_macgen_set(tail(tmacs), acc)

# Find top-level calls to macro-generating macros in a unit so their generated `defmacro`s can be harvested.
def xa_xao_pick_top_calls(forms, mgset, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            (not (xa_avl_get(string_downcase(str(head(f))), mgset) is None))):
            return xa_xao_pick_top_calls(tail(forms), mgset, cons(f, acc))
        else:
            return xa_xao_pick_top_calls(tail(forms), mgset, acc)

# Strip leading unit-id tags from `(uid . form)` pairs.
def xa_xao_strip_tags(tforms, acc):
    if (tforms is None):
        return reverse(acc)
    else:
        return xa_xao_strip_tags(tail(tforms), cons(tail(head(tforms)), acc))

# Validate and collect exported `defmacro` forms produced by expanding macro-generating calls in a unit.
def xa_xao_pick_gen_macs(forms, uid, mod_exps, rmap, mset, acc):
    if (forms is None):
        return cons(mset, acc)
    else:
        f = head(forms)
        if al_truthy(xa_umac_form_is_defmacro_p(f)):
            if ((xa_proper_list_p(f) is None) or (xa_list_len(f) < 4) or (symbolp(nth(1, f)) is None)):
                raise RuntimeError("Malformed defmacro: expected (defmacro name (params...) body...)")
            else:
                mnm = string_downcase(str(nth(1, f)))
                body = tail(tail(tail(f)))
                if al_truthy(xa_umac_reserved_p(mnm)):
                    raise RuntimeError(("Cannot define defmacro with reserved name: " + mnm))
                elif (not (xa_avl_get(mnm, mset) is None)):
                    raise RuntimeError(("Duplicate defmacro: " + mnm))
                elif (pairp(tail(body)) and al_truthy(xa_umac_cap_spec_p(head(body)))):
                    raise RuntimeError(("defmacro must be pure; capability annotations are not allowed on " + mnm))
                else:
                    _pchk = xa_umac_parse_params_loop(nth(2, f), None, None, mnm)
                    if al_truthy(xa_xao_mac_exported_p(f, mod_exps)):
                        nf = xa_xao_arw_mac_form(f, rmap)
                        return xa_xao_pick_gen_macs(tail(forms), uid, mod_exps, rmap, xa_avl_put(mnm, True, mset), cons(cons(uid, nf), acc))
                    else:
                        return xa_xao_pick_gen_macs(tail(forms), uid, mod_exps, rmap, mset, acc)
        else:
            return xa_xao_pick_gen_macs(tail(forms), uid, mod_exps, rmap, mset, acc)

# Expand top-level macro-generating calls across all XAO units to harvest dynamically generated cross-unit `defmacro`s.
# !caps: !jit
def xa_xao_harvest_macgen_units(uinfos, mgset, base_forms, base_mset, rmaps, mset, acc):
    if (uinfos is None):
        return acc
    else:
        ui = head(uinfos)
        uid = nth(0, ui)
        mod_exps = nth(1, ui)
        uforms = nth(2, ui)
        calls = xa_xao_pick_top_calls(uforms, mgset, None)
        if (calls is None):
            return xa_xao_harvest_macgen_units(tail(uinfos), mgset, base_forms, base_mset, rmaps, mset, acc)
        else:
            start_id = (xa_umac_max_mg_loop([base_forms, calls], 0) + 1)
            combined = xa_append_fast(base_forms, cons([sym("__xa_xao_unit_sep__")], calls))
            res = xa_xao_run_base_waves(combined, base_mset, start_id, 0, True, xa_umac_total_fuel())
            if (head(res) is None):
                raise RuntimeError(("Macro expansion error: " + tail(res)))
            else:
                out = xa_xao_after_sep(tail(res))
                rhit = xa_avl_get(str(uid), rmaps)
                urmap = (None if (rhit is None) else tail(rhit))
                pk = xa_xao_pick_gen_macs(out, uid, mod_exps, urmap, mset, acc)
                return xa_xao_harvest_macgen_units(tail(uinfos), mgset, base_forms, base_mset, rmaps, head(pk), tail(pk))

# Strip type/refinement wrappers from a parameter list to build forwarding alias definitions.
def xa_xao_param_names_only(ps, acc):
    if (pairp(ps) is None):
        return reverse(acc)
    else:
        p = head(ps)
        return xa_xao_param_names_only(tail(ps), cons((head(p) if pairp(p) else p), acc))

# Argument list a forwarding alias passes on: the bound parameter names only. The `&rest` marker names no
# value, so it is dropped here while the alias keeps it in its own parameter list, and the rest parameter
# (`&rest (xs (list T))` -> `xs`) forwards as the one positional slot that holds its list.
def xa_xao_param_args_only(ps, acc):
    if (pairp(ps) is None):
        return reverse(acc)
    elif al_truthy(xa_xif_rest_marker_p(head(ps))):
        return xa_xao_param_args_only(tail(ps), acc)
    else:
        p = head(ps)
        return xa_xao_param_args_only(tail(ps), cons((head(p) if pairp(p) else p), acc))

# Body a forwarding alias calls its target with. A variadic alias forwards through `apply` so the rest
# list it received is spread back into the target's rest slot; a plain call would hand that list on as
# one more extra argument and the variadic lowering would pack it a second time.
def xa_xao_alias_call(msym, ps, pargs):
    if (xa_rest_marker_idx(ps, 0) < 0):
        return cons(msym, pargs)
    else:
        return cons(sym("apply"), cons(msym, pargs))

# Generate `xao-pre-alias` forwarding stubs for public helpers referenced by macro-generating macros.
def xa_xao_collect_mg_pub_syms(syms, pub_raw, seen, extra_todo, aliases):
    if (syms is None):
        return [seen, extra_todo, aliases]
    else:
        nm = head(syms)
        if (not (xa_avl_get(nm, seen) is None)):
            return xa_xao_collect_mg_pub_syms(tail(syms), pub_raw, seen, extra_todo, aliases)
        else:
            hit = xa_avl_get(nm, pub_raw)
            if (hit is None):
                return xa_xao_collect_mg_pub_syms(tail(syms), pub_raw, seen, extra_todo, aliases)
            else:
                info = tail(hit)
                huid = nth(0, info)
                onm = nth(1, info)
                ps = xa_xao_param_names_only(nth(2, info), None)
                pargs = xa_xao_param_args_only(nth(2, info), None)
                msym = nth(3, info)
                fdef = [sym("def"), string_to_symbol(onm), ps, xa_xao_alias_call(msym, ps, pargs)]
                aitem = [sym("xao-pre-alias"), huid, onm, fdef]
                return xa_xao_collect_mg_pub_syms(tail(syms), pub_raw, xa_avl_put(nm, True, seen), cons(cons(None, string_downcase(str(msym))), extra_todo), cons(aitem, aliases))

# Collect public helper forwarding aliases across all macro-generating macros.
def xa_xao_collect_mg_pub(tmacs, mgset, pub_raw, seen, extra_todo, aliases):
    if (tmacs is None):
        return [seen, extra_todo, aliases]
    else:
        tm = head(tmacs)
        mf = tail(tm)
        mnm = string_downcase(str(nth(1, mf)))
        if (xa_avl_get(mnm, mgset) is None):
            return xa_xao_collect_mg_pub(tail(tmacs), mgset, pub_raw, seen, extra_todo, aliases)
        else:
            all_s = xa_umac_all_syms_loop([tail(tail(tail(mf)))], None)
            r = xa_xao_collect_mg_pub_syms(all_s, pub_raw, seen, extra_todo, aliases)
            return xa_xao_collect_mg_pub(tail(tmacs), mgset, pub_raw, nth(0, r), nth(1, r), nth(2, r))

# Generate `xao-pre-alias` forwarding stubs for unambiguous unit-private helpers referenced by macro-generating macros.
def xa_xao_collect_mg_priv_syms(syms, muid, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases):
    if (syms is None):
        return [seen, priv_owners, extra_todo, aliases]
    else:
        nm = head(syms)
        phit = xa_avl_get((str(muid) + (":" + nm)), priv_raw)
        if ((phit is None) or (not (xa_avl_get(nm, pub_raw) is None))):
            return xa_xao_collect_mg_priv_syms(tail(syms), muid, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases)
        else:
            info = tail(phit)
            huid = nth(0, info)
            ohit = xa_avl_get(nm, priv_owners)
            if ((not (ohit is None)) and (not al_equal(tail(ohit), huid))):
                raise RuntimeError(("Ambiguous cross-unit private macro-generator helper: " + nm))
            elif (not (xa_avl_get(nm, seen) is None)):
                return xa_xao_collect_mg_priv_syms(tail(syms), muid, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases)
            else:
                onm = nth(1, info)
                ps = xa_xao_param_names_only(nth(2, info), None)
                pargs = xa_xao_param_args_only(nth(2, info), None)
                msym = nth(3, info)
                fdef = [sym("def"), string_to_symbol(onm), ps, xa_xao_alias_call(msym, ps, pargs)]
                aitem = [sym("xao-pre-alias"), huid, onm, fdef]
                return xa_xao_collect_mg_priv_syms(tail(syms), muid, priv_raw, pub_raw, xa_avl_put(nm, True, seen), xa_avl_put(nm, huid, priv_owners), cons(cons(None, string_downcase(str(msym))), extra_todo), cons(aitem, aliases))

# Collect private helper forwarding aliases across all macro-generating macros.
def xa_xao_collect_mg_priv(tmacs, mgset, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases):
    if (tmacs is None):
        return cons(extra_todo, reverse(aliases))
    else:
        tm = head(tmacs)
        muid = head(tm)
        mf = tail(tm)
        mnm = string_downcase(str(nth(1, mf)))
        if (xa_avl_get(mnm, mgset) is None):
            return xa_xao_collect_mg_priv(tail(tmacs), mgset, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases)
        else:
            all_s = xa_umac_all_syms_loop([tail(tail(tail(mf)))], None)
            r = xa_xao_collect_mg_priv_syms(all_s, muid, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases)
            return xa_xao_collect_mg_priv(tail(tmacs), mgset, priv_raw, pub_raw, nth(0, r), nth(1, r), nth(2, r), nth(3, r))

# Collect both public and private forwarding aliases needed by macro-generating macros.
def xa_xao_collect_mg_aliases(tmacs, mgset, priv_raw, pub_raw):
    pr = xa_xao_collect_mg_pub(tmacs, mgset, pub_raw, None, None, None)
    return xa_xao_collect_mg_priv(tmacs, mgset, priv_raw, pub_raw, nth(0, pr), None, nth(1, pr), nth(2, pr))

# Wrap unit-tagged prelude forms as `(xao-pre-item uid form)` records for per-unit filtering.
def xa_xao_wrap_pre_items(tforms, acc):
    if (tforms is None):
        return reverse(acc)
    else:
        it = head(tforms)
        return xa_xao_wrap_pre_items(tail(tforms), cons([sym("xao-pre-item"), head(it), tail(it)], acc))

# Build an AVL set of lowercase macro names from unit-tagged macro records.
def xa_xao_mac_names_set(tmacs, acc):
    if (tmacs is None):
        return acc
    else:
        mnm = string_downcase(str(nth(1, tail(head(tmacs)))))
        return xa_xao_mac_names_set(tail(tmacs), xa_avl_put(mnm, True, acc))

# Recover the original unmangled function name from a `__xam_p<uid>_<name>` prelude helper symbol.
def xa_xao_mangled_orig_name(s):
    low = string_downcase(s)
    n = al_len(low)
    if al_truthy(xa_umac_xam_pre_p(low)):
        us = string_find(low, "_", 7)
        if ((us > 7) and ((us + 1) < n)):
            return al_sub(low, (us + 1), n)
        else:
            return None
    else:
        return None

# Build `xao-pre-alias` stubs so unmangled public helper names remain callable in macro-expanded code across units.
def xa_xao_collect_pub_aliases(helpers, pub_raw, seen, acc):
    if (helpers is None):
        return cons(seen, reverse(acc))
    else:
        it = head(helpers)
        hf = tail(it)
        if al_truthy(xa_xao_is_mangled_helper_p(hf)):
            onm = xa_xao_mangled_orig_name(str(xa_def_hdr_name(nth(1, hf))))
            if ((onm is None) or (not (xa_avl_get(onm, seen) is None))):
                return xa_xao_collect_pub_aliases(tail(helpers), pub_raw, seen, acc)
            else:
                hit = xa_avl_get(onm, pub_raw)
                if ((hit is None) or (not al_equal(nth(0, tail(hit)), head(it)))):
                    return xa_xao_collect_pub_aliases(tail(helpers), pub_raw, seen, acc)
                else:
                    info = tail(hit)
                    huid = nth(0, info)
                    ps = xa_xao_param_names_only(nth(2, info), None)
                    pargs = xa_xao_param_args_only(nth(2, info), None)
                    msym = nth(3, info)
                    fdef = [sym("def"), string_to_symbol(onm), ps, xa_xao_alias_call(msym, ps, pargs)]
                    aitem = [sym("xao-pre-alias"), huid, onm, fdef]
                    return xa_xao_collect_pub_aliases(tail(helpers), pub_raw, xa_avl_put(onm, True, seen), cons(aitem, acc))
        else:
            return xa_xao_collect_pub_aliases(tail(helpers), pub_raw, seen, acc)

# Encode the outer namespace as plain reader data: module flattening needs names/arities, not an AVL object.
def xa_xao_pre_type_entries(keys, types, acc):
    if (keys is None):
        return reverse(acc)
    else:
        key = head(keys)
        return xa_xao_pre_type_entries(tail(keys), types, cons([key, tail(xa_avl_get(key, types))], acc))

# Include the outer type and module headers in the prelude so consumers use the same struct field syntax and cross-unit imports as prelude extraction.
# !caps: !jit
def xa_xao_macro_prelude(units):
    outer_types = xa_xao_prescan_types(units, None)
    outer_mods = xa_xao_prescan_mods(units, None, None)
    items0 = xa_xao_macro_prelude_with_types(units, outer_types, outer_mods)
    items1 = (
        cons([sym("xao-pre-mods"), xa_xao_mod_metas_to_entries(outer_mods, None)], items0)
        if (al_truthy(items0) and al_truthy(outer_mods))
        else items0
    )
    if (al_truthy(items1) and al_truthy(outer_types)):
        return cons(
            [
                sym("xao-pre-types"),
                xa_xao_pre_type_entries(xa_avl_keys_stk([outer_types], None), outer_types, None)
            ],
            items1
        )
    else:
        return items1

# Build the shared cross-unit macro prelude (`xao-pre-item`/`xao-pre-alias` records) for incremental multi-file XAO builds.
# !caps: !jit
def xa_xao_macro_prelude_with_types(units, outer_types, outer_mods):
    p1 = xa_xao_pass1_units(units, 0, None, None, outer_types, outer_mods)
    pub_rmap = head(p1)
    uinfos = tail(p1)
    p2 = xa_xao_pass2_units(uinfos, pub_rmap, None, None, None, None, cons(None, None), None)
    tmacs0 = nth(0, p2)
    hmap = nth(1, p2)
    tmap = nth(2, p2)
    raw_pair = nth(3, p2)
    priv_raw = head(raw_pair)
    pub_raw = tail(raw_pair)
    rmaps = nth(4, p2)
    if (tmacs0 is None):
        return None
    else:
        mmap0 = xa_xao_index_mac_map(tmacs0, None)
        todo0 = xa_xao_seed_mac_syms(tmacs0, hmap, tmap, None)
        helpers0 = xa_xao_reach_all(todo0, hmap, tmap, mmap0, cons(None, None), cons(None, None), None, None)
        mgset = xa_xao_macgen_set(tmacs0, None)
        if (mgset is None):
            pal = xa_xao_collect_pub_aliases(helpers0, pub_raw, None, None)
            items = xa_xao_wrap_pre_items(xa_append_fast(helpers0, tmacs0), None)
            return xa_append_fast(items, tail(pal))
        else:
            alr = xa_xao_collect_mg_aliases(tmacs0, mgset, priv_raw, pub_raw)
            al_todo = head(alr)
            mg_aliases = tail(alr)
            base_forms = xa_append_fast(xa_xao_strip_tags(helpers0, None), xa_xao_strip_tags(tmacs0, None))
            mset0 = xa_xao_mac_names_set(tmacs0, None)
            extra_tmacs = xa_xao_harvest_macgen_units(uinfos, mgset, base_forms, mset0, rmaps, mset0, None)
            tmacs1 = (tmacs0 if (extra_tmacs is None) else xa_append_fast(tmacs0, reverse(extra_tmacs)))
            mmap1 = xa_xao_index_mac_map(tmacs1, None)
            todo1 = xa_rev_prepend(al_todo, xa_xao_seed_mac_syms(tmacs1, hmap, tmap, None))
            helpers1 = xa_xao_reach_all(todo1, hmap, tmap, mmap1, cons(None, None), cons(None, None), None, None)
            mg_seen = xa_xao_alias_names_set(mg_aliases, None)
            pal = xa_xao_collect_pub_aliases(helpers1, pub_raw, mg_seen, None)
            items = xa_xao_wrap_pre_items(xa_append_fast(helpers1, tmacs1), None)
            return xa_append_fast(items, xa_append_fast(mg_aliases, tail(pal)))

# Validate that every entry in `srcs` is a string and count the list length before parallel parsing.
def xa_xao_check_unit_srcs(srcs, n):
    if (srcs is None):
        return n
    elif (pairp(srcs) is None):
        raise RuntimeError("Malformed XAO unit source entry")
    elif (stringp(head(srcs)) is None):
        raise RuntimeError("Malformed XAO unit source entry")
    else:
        return xa_xao_check_unit_srcs(tail(srcs), al_wrap((n + 1)))

# Worker parsing one XAO unit source string, returning sentinel `'__xa_deep_unit` when AST nesting exceeds safe IPC depth 200.
def xa_xao_parse_unit_worker(s):
    parsed = xa_std_parse_lisp(s)
    if al_truthy(xa_ast_exceeds_depth_p(parsed, 200)):
        return sym("__xa_deep_unit")
    else:
        return parsed

# Reconstruct parsed unit list from worker results, sequentially re-parsing any unit flagged `'__xa_deep_unit` on the main thread.
def xa_xao_vec_to_list_rev(v, srcv, i, acc):
    if (i < 0):
        return acc
    else:
        it = al_at(v, i)
        val = (xa_std_parse_lisp(al_at(srcv, i)) if al_eq(it, sym("__xa_deep_unit")) else it)
        return xa_xao_vec_to_list_rev(v, srcv, al_wrap((i - 1)), cons(val, acc))

# Parse a list of unit source strings into S-expression lists for `xa-xao-macro-prelude-srcs`, using `pmap-vec` for >=4 units.
def xa_xao_parse_unit_srcs(srcs, acc):
    if ((acc is None) and pairp(srcs)):
        n = xa_xao_check_unit_srcs(srcs, 0)
        if (n >= 4):
            srcv = xa_air_list_to_vec(srcs)
            pv = pmap_vec(xa_xao_parse_unit_worker, srcv)
            return xa_xao_vec_to_list_rev(pv, srcv, al_wrap((al_len(pv) - 1)), None)
        else:
            return xa_xao_parse_unit_srcs_seq(srcs, None)
    else:
        return xa_xao_parse_unit_srcs_seq(srcs, acc)

# Sequential fallback parsing unit source strings into S-expression lists.
def xa_xao_parse_unit_srcs_seq(srcs, acc):
    if (srcs is None):
        return reverse(acc)
    elif (pairp(srcs) is None):
        raise RuntimeError("Malformed XAO unit source entry")
    else:
        s = head(srcs)
        if (stringp(s) is None):
            raise RuntimeError("Malformed XAO unit source entry")
        else:
            return xa_xao_parse_unit_srcs_seq(tail(srcs), cons(xa_std_parse_lisp(s), acc))

# Convenience entrypoint building the cross-unit XAO macro prelude directly from raw source strings.
# !caps: !jit
def xa_xao_macro_prelude_srcs(unit_srcs):
    return xa_xao_macro_prelude(xa_xao_parse_unit_srcs(unit_srcs, None))

# Build an AVL set of original function names covered by a list of `xao-pre-alias` items.
def xa_xao_alias_names_set(aliases, acc):
    if (aliases is None):
        return acc
    else:
        return xa_xao_alias_names_set(tail(aliases), xa_avl_put(nth(2, head(aliases)), True, acc))

# Slice a combined prelude+unit form list to return only the expanded forms following `__xa_xao_unit_sep__`.
def xa_xao_after_sep(forms):
    if (forms is None):
        raise RuntimeError("Internal error: XAO macro unit separator missing")
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "__xa_xao_unit_sep__")):
            return tail(forms)
        else:
            return xa_xao_after_sep(tail(forms))

# Collect all function, struct-op, and data-op names locally defined in a unit to avoid colliding with prelude aliases.
def xa_xao_unit_fn_names(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and al_truthy(xa_proper_list_p(f)) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                (not (xa_def_hdr_name(nth(1, f)) is None))):
                return xa_xao_unit_fn_names(tail(forms), xa_avl_put(string_downcase(str(xa_def_hdr_name(nth(1, f)))), True, acc))
            elif ((al_equal(hn, "struct") or al_equal(hn, "defstruct")) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Struct error")
                sn = nth(0, hinfo)
                tpset = xa_str_list_to_avl(nth(2, hinfo), None)
                fields = xa_mac_struct_fields_in_with(f, None, tpset)
                __th_1 = xa_avl_put(("make-" + sn), True, xa_avl_put((sn + "-p"), True, acc))
                __th_2 = xa_umac_add_struct_ops(sn, fields, True, __th_1)
                return xa_xao_unit_fn_names(tail(forms), __th_2)
            elif (al_equal(hn, "data") and
                (xa_list_len(f) >= 3) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Data error")
                tn = nth(0, hinfo)
                __th_1 = acc
                __th_2 = xa_avl_put((tn + "-p"), True, __th_1)
                __th_3 = xa_umac_add_data_ops(tail(tail(f)), True, __th_2)
                return xa_xao_unit_fn_names(tail(forms), __th_3)
            else:
                return xa_xao_unit_fn_names(tail(forms), acc)
        else:
            return xa_xao_unit_fn_names(tail(forms), acc)

# Check whether a form is a mangled `(def __xam_p<uid>_<name> ...)` prelude helper definition.
def xa_xao_is_mangled_helper_p(f):
    fn = (
        xa_def_hdr_name(nth(1, f))
        if (pairp(f) and
            symbolp(head(f)) and
            pairp(tail(f)) and
            al_equal(string_downcase(str(head(f))), "def"))
        else None
    )
    return (xa_umac_xam_pre_p(str(fn)) if (not (fn is None)) else None)

# Filter cross-unit prelude items for a specific unit, dropping its own non-mangled items and any shadowed aliases.
def xa_xao_extract_other_prelude(pitems, uid_str, ufn_names, acc):
    if (pitems is None):
        return reverse(acc)
    else:
        it = head(pitems)
        if (pairp(it) and al_truthy(xa_proper_list_p(it)) and symbolp(head(it))):
            tag = string_downcase(str(head(it)))
            if (al_equal(tag, "xao-pre-item") and al_equal(xa_list_len(it), 3)):
                form = nth(2, it)
                if (al_equal(str(nth(1, it)), uid_str) and (xa_xao_is_mangled_helper_p(form) is None)):
                    return xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, acc)
                else:
                    return xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, cons(form, acc))
            elif (al_equal(tag, "xao-pre-alias") and al_equal(xa_list_len(it), 4)):
                if (al_equal(str(nth(1, it)), uid_str) or
                    (not (xa_avl_get(string_downcase(str(nth(2, it))), ufn_names) is None))):
                    return xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, acc)
                else:
                    return xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, cons(nth(3, it), acc))
            else:
                raise RuntimeError("Malformed XAO macro prelude item")
        else:
            raise RuntimeError("Malformed XAO macro prelude item")

# Decode only well-formed (name arity) headers before the macro pass uses them for field disambiguation.
def xa_xao_read_pre_types(entries, acc):
    if (entries is None):
        return acc
    elif (not pairp(entries)):
        raise RuntimeError("Malformed XAO macro prelude type headers")
    else:
        e = head(entries)
        if (pairp(e) and
            stringp(head(e)) and
            pairp(tail(e)) and
            (tail(tail(e)) is None) and
            numberp(nth(1, e)) and
            al_truthy(xa_fixnum_fits(nth(1, e))) and
            (nth(1, e) >= 0)):
            return xa_xao_read_pre_types(tail(entries), xa_avl_put(string_downcase(head(e)), nth(1, e), acc))
        else:
            raise RuntimeError("Malformed XAO macro prelude type header")

# Decode validated `(mname exps typs nullaries macs)` entries from `xao-pre-mods` back into `__xa_mod_meta` records.
def xa_xao_read_pre_mods(entries, acc):
    if (entries is None):
        return reverse(acc)
    elif (not pairp(entries)):
        raise RuntimeError("Malformed XAO macro prelude module headers")
    else:
        m = cons(sym("__xa_mod_meta"), head(entries))
        if al_truthy(xa_mod_valid_meta_p(m)):
            return xa_xao_read_pre_mods(tail(entries), cons(m, acc))
        else:
            raise RuntimeError("Malformed XAO macro prelude module header")

# Expand all macros in one XAO compilation unit against the shared cross-unit macro prelude, checking per-wave and
# post-wave trait collisions against all active macros and unqualified imports; returns `(forms mac-names imp-names)`.
# !caps: !jit
def xa_xao_expand_unit_core(unit_forms, prelude_items, unit_idx_str):
    uforms = xa_norm_vec_lits(unit_forms)
    prelude = xa_norm_vec_lits(prelude_items)
    _chk1 = xa_check_no_internal_syms_only(uforms)
    _chk2 = xa_check_no_internal_syms_only(prelude)
    has_types = (
        pairp(prelude) and
        (pairp(head(prelude)) and al_equal(head(head(prelude)), sym("xao-pre-types")))
    )
    _thdr = (
        raise_err("Malformed XAO macro prelude type headers")
        if (al_truthy(has_types) and
            (not (pairp(tail(head(prelude))) and (tail(tail(head(prelude))) is None))))
        else True
    )
    outer_types = (xa_xao_read_pre_types(nth(1, head(prelude)), None) if al_truthy(has_types) else None)
    pitems0 = (tail(prelude) if al_truthy(has_types) else prelude)
    has_mods = (
        pairp(pitems0) and
        (pairp(head(pitems0)) and al_equal(head(head(pitems0)), sym("xao-pre-mods")))
    )
    _mhdr = (
        raise_err("Malformed XAO macro prelude module headers")
        if (al_truthy(has_mods) and
            (not (pairp(tail(head(pitems0))) and (tail(tail(head(pitems0))) is None))))
        else True
    )
    outer_mods = (xa_xao_read_pre_mods(nth(1, head(pitems0)), None) if al_truthy(has_mods) else None)
    pitems = (tail(pitems0) if al_truthy(has_mods) else pitems0)
    _chk3 = xa_umac_chk_no_xam_pre_only(uforms)
    _chk3b = xa_umac_chk_no_xam_defs(uforms)
    _chk3p = xa_umac_chk_no_xam_in(pitems, True)
    _nchk = xa_mod_chk_nested_modimp(uforms)
    hasm = xa_mod_has_forms_p(uforms)
    seed_mods = (
        xa_xao_other_mods_for_unit(uforms, outer_mods, None)
        if (al_truthy(hasm) and (not (outer_mods is None)))
        else None
    )
    mres = (
        xa_expand_modules_with_mods_ext(uforms, outer_types, seed_mods, None, None)
        if al_truthy(hasm)
        else cons(uforms, None)
    )
    umforms = head(mres)
    top_unqual = tail(mres)
    imp_names = (None if (top_unqual is None) else xa_avl_keys_stk([top_unqual], None))
    umchk = (xa_mod_enforce_privs(umforms) if al_truthy(hasm) else umforms)
    ufn_names = xa_xao_unit_fn_names(umchk, None)
    other_p = xa_xao_extract_other_prelude(pitems, unit_idx_str, ufn_names, None)
    pcol = xa_umac_collect_macros(other_p, None, None)
    pmset = head(pcol)
    if ((xa_umac_has_defmacro_p(uforms) is None) and
        (hasm is None) and
        (xa_umac_mentions_any(uforms, pmset) is None)):
        return [uforms, None, None, (tail(xa_mod_unit_iface(uforms, None)) if al_truthy(hasm) else None)]
    else:
        _clash0 = xa_umac_chk_fn_macro_clash(umforms, xa_umac_top_macro_names(umforms, None))
        start_id = (xa_umac_max_mg_loop([other_p, umforms], 0) + 1)
        combined = xa_append_fast(other_p, cons([sym("__xa_xao_unit_sep__")], umforms))
        res = xa_umac_run_pass_core(combined, start_id, 0, True, None, xa_umac_total_fuel(), None, None, top_unqual)
        if (head(res) is None):
            raise RuntimeError(("Macro expansion error: " + tail(res)))
        else:
            uout0 = xa_xao_after_sep(nth(0, tail(res)))
            hset = nth(1, tail(res))
            seen_unit = nth(2, tail(res))
            mac_names = (None if (seen_unit is None) else xa_avl_keys_stk([seen_unit], None))
            uout1 = (xa_mod_enforce_privs(xa_mh_strip(uout0)) if al_truthy(hasm) else uout0)
            _chk4 = xa_check_no_internal_ops(uout1)
            return [xa_umac_prune_dead_helpers(uout1, hset), mac_names, imp_names, xa_umac_out_privmap(hasm, uout0)]

# Expand all macros in one XAO compilation unit against the shared cross-unit macro prelude and prune dead helpers.
# !caps: !jit
def xa_xao_expand_unit(unit_forms, prelude_items, unit_idx_str):
    return nth(0, xa_xao_expand_unit_core(unit_forms, prelude_items, unit_idx_str))

# Concatenate a list or single AIR verification/lowering error into a semicolon-separated diagnostic string.
def xa_air_drv_join_errs(errs, acc):
    if (errs is None):
        return acc
    elif pairp(errs):
        hd = head(errs)
        s = (hd if stringp(hd) else str(hd))
        nxt = (s if al_equal(acc, "") else xa_cat3(acc, "; ", s))
        return xa_air_drv_join_errs(tail(errs), nxt)
    else:
        s = (errs if stringp(errs) else str(errs))
        if al_equal(acc, ""):
            return s
        else:
            return xa_cat3(acc, "; ", s)

# Pick a collision-free synthetic top-level init function name (`__air_top_init[_N]`) not present in `funs`.
def xa_air_pick_top_fn(funs, idx):
    cand = ("__air_top_init" if al_num_eq(idx, 0) else ("__air_top_init_" + str(idx)))
    if (xa_sb_get(cand, funs) is None):
        return cand
    else:
        return xa_air_pick_top_fn(funs, al_wrap((idx + 1)))

# Pick a collision-free XAO top-level init name (`pfx`, then `pfx_N`) absent from both the module's own `funs`
# and the external-label map, so a user def or import named like the synthetic `xa_top_<obj>` never aliases it.
def xa_air_pick_top_fn_pfx(funs, ext_map, pfx, idx):
    cand = (pfx if al_num_eq(idx, 0) else (pfx + ("_" + str(idx))))
    if ((xa_sb_get(cand, funs) is None) and ((ext_map is None) or (xa_sb_get(cand, ext_map) is None))):
        return cand
    else:
        return xa_air_pick_top_fn_pfx(funs, ext_map, pfx, al_wrap((idx + 1)))

# Build a map from function name to `(fn-label clo-label arity)` for AIR code generation.
def xa_air_build_fn_lbl_map_loop(names, cmod, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        fhit = xa_sb_get(fname, xa_cmod_xcmfuns(cmod))
        if (fhit is None):
            return xa_air_build_fn_lbl_map_loop(tail(names), cmod, acc)
        else:
            frec = tail(fhit)
            fid = head(frec)
            arity = nth(1, frec)
            flbl = xa_fn_lbl_of(fid, fname, cmod)
            clbl = xa_clo_lbl_of(fid, fname, cmod)
            return xa_air_build_fn_lbl_map_loop(tail(names), cmod, xa_sb_put(fname, [flbl, clbl, arity, fid], acc))

# Build the complete AIR function-label map, adding the synthetic top-level init function when top-level forms exist.
def xa_air_build_fn_lbl_map(cmod, top_fn):
    m0 = xa_air_build_fn_lbl_map_loop(xa_cmod_xcmfunord(cmod), cmod, {})
    if (xa_cmod_xcmtops(cmod) is None):
        return m0
    else:
        return xa_sb_put(top_fn, [("xfn_" + top_fn), ("xclo_" + top_fn), 0, None], m0)

# Index AIR module data items by label into `(kind payload)` entries for backend data lowering.
def xa_air_build_data_map_loop(items, acc):
    if (items is None):
        return acc
    else:
        it = head(items)
        lbl = nth(0, it)
        kind = nth(1, it)
        payload = nth(2, it)
        return xa_air_build_data_map_loop(tail(items), xa_sb_put(lbl, [kind, payload], acc))

# Identify the six additional public stdlib result/lookup helpers retained when referenced in AIR builds.
def xa_air_extra_pub_std_p(nm):
    return (
        al_equal(nm, "map-get-or") or
        (
            al_equal(nm, "get-or") or
            (
                al_equal(nm, "vec-get-or") or
                (
                    al_equal(nm, "pvec-get-or") or
                    (al_equal(nm, "list-head-or") or al_equal(nm, "try-parse-lisp"))
                )
            )
        )
    )

# Identify embedded stdlib (`xa-std-*`, private `xa-pvec-*` locals or library entry points, or public stdlib)
# functions vs user-defined roots.
def xa_air_embedded_std_fn_p(nm, locals):
    n = al_len(nm)
    return (
        True
        if ((n >= 7) and al_equal(al_sub(nm, 0, 7), "xa-std-"))
        else al_or(
            (
                (xa_sb_get_val(nm, locals) if al_equal(al_sub(nm, 0, 8), "xa-pvec-") else None)
                if (n >= 8)
                else None
            ),
            lambda: al_or(
                xa_std_twin_name_p(nm),
                lambda: al_or(xa_pub_std_name_p(nm), lambda: xa_air_extra_pub_std_p(nm))
            )
        )
    )

# Collect non-stdlib user function names as reachability roots for AIR dead-function shaking.
def xa_air_collect_user_roots(names, locals, acc):
    if (names is None):
        return reverse(acc)
    else:
        nm = head(names)
        return xa_air_collect_user_roots(tail(names), locals, (acc if al_truthy(xa_air_embedded_std_fn_p(nm, locals)) else cons(nm, acc)))

# Set bit flags indicating which runtime-to-stdlib hooks (`parse-lisp`, `format-program`, `map-keys`, `eval`/`xa-jit-*`, `pvec`) a
# symbol needs; 64 marks a direct reference to an embedded stdlib function (`xa-std-*`), which needs the stdlib embedded.
def xa_air_hook_mask_sym(sn0, mask):
    sn = xa_bi_name(sn0)
    if al_equal(sn, "parse-lisp"):
        return (mask | 1)
    elif al_equal(sn, "format-program"):
        return (mask | 2)
    elif al_equal(sn, "map-keys"):
        return (mask | 4)
    elif (al_equal(sn, "eval") or ((al_len(sn) >= 7) and al_equal(al_sub(sn, 0, 7), "xa-jit-"))):
        return (mask | 16)
    elif (al_equal(sn, "try-parse-lisp") or al_equal(sn, "xa-std-parse-lisp-try")):
        return (mask | 33)
    elif al_truthy(xa_std_twin_name_p(sn)):
        return (mask | 32)
    elif (al_truthy(xa_pub_std_name_p(sn)) or
        al_truthy(xa_air_extra_pub_std_p(sn)) or
        al_equal(sn, "unquote-splicing")):
        return (mask | 32)
    elif ((al_len(sn) >= 7) and al_equal(al_sub(sn, 0, 7), "xa-std-")):
        return (mask | 64)
    else:
        return mask

# Walk expanded forms until all requested hooks are found, caching each symbol's name-only bits in `memo`.
def xa_air_hook_mask_walk(x, stk, mask, want, memo):
    if al_num_eq((mask & want), want):
        return mask
    elif pairp(x):
        return xa_air_hook_mask_walk(head(x), cons(tail(x), stk), mask, want, memo)
    else:
        hit = (memo.get(x) if (symbolp(x) and (not (x is None))) else 0)
        bits = (xa_air_hook_mask_sym(str(x), 0) if (hit is None) else hit)
        if (stk is None):
            return (mask | bits)
        else:
            return xa_air_hook_mask_walk(head(stk), tail(stk), (mask | bits), want, (map_put(memo, x, bits) if (hit is None) else memo))

# Scan just the hooks this backend can use; explicit stdlib definitions make the scan unnecessary.
def xa_air_needed_hook_mask(forms, no_std_hooks_p, has_user_std):
    if al_truthy(has_user_std):
        return 0
    else:
        return xa_air_hook_mask_walk(forms, None, 0, (96 if al_truthy(no_std_hooks_p) else 117), {})

# Walks forms for a reference to `apply`, the only head whose variadic lowering can emit a runtime
# proper-list guard. Raw `#(...)` vectors are searched too: forms built as data (such as `xa-jit-call`
# input) reach this pre-check before vector literal normalization, and a quasiquoted vector template
# evaluates its unquoted elements.
def xa_air_has_apply_loop(stk):
    if (stk is None):
        return None
    else:
        e = head(stk)
        rem = tail(stk)
        if al_eq(e, sym("apply")):
            return True
        elif pairp(e):
            return xa_air_has_apply_loop(cons(head(e), cons(tail(e), rem)))
        elif vecp(e):
            return xa_air_has_apply_loop(cons(xa_qq_vec_to_list(e, (al_len(e) - 1), None), rem))
        else:
            return xa_air_has_apply_loop(rem)

# True when a program can make the variadic lowering emit its runtime proper-list guard, which calls the
# embedded `xa-std-proper-list-p`: that happens only for an `apply` whose callee is a `&rest` function or
# lambda, so a program carrying both a `&rest` marker and an `apply` has to keep the prelude alive.
def xa_air_rest_apply_plp_p(forms):
    return (xa_air_has_apply_loop([forms]) if al_truthy(xa_rstl_has_rest_loop([forms])) else None)

# Derive the minimal list of embedded stdlib root functions to keep alive during AIR tree-shaking.
def xa_air_std_roots(no_std_hooks_p, mask, tfn):
    r0 = (["xa-std-json-str"] if ((not (tfn is None)) and (al_len(tfn) > 0)) else None)
    r1 = (
        cons("xa-std-sort-keys", r0)
        if ((no_std_hooks_p is None) and
            ((not al_num_eq((mask & 4), 0)) or (not al_num_eq((mask & 16), 0))))
        else r0
    )
    r2 = (cons("xa-std-format-program", r1) if (no_std_hooks_p is None) else r1)
    r3 = (
        cons("xa-std-parse-lisp", r2)
        if ((no_std_hooks_p is None) and
            ((not al_num_eq((mask & 1), 0)) or (not al_num_eq((mask & 16), 0))))
        else r2
    )
    r4 = (cons("xa-std-f64-parse", cons("xa-std-format-sexp", r3)) if (no_std_hooks_p is None) else r3)
    if (not al_num_eq((mask & 32), 0)):
        return cons(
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
    else:
        return r4

# Seed and visit public roots, stopping when every definition is already proven reachable.
def xa_air_shake_all_loop(work, funs, vis, remaining):
    if al_num_eq(al_len(vis), remaining):
        return None
    elif (work is None):
        return vis
    else:
        frec = xa_sb_get_val(head(work), funs)
        res = xa_ref_scan_loop(nth(3, frec), funs, vis, tail(work))
        return xa_air_shake_all_loop(tail(res), funs, head(res), remaining)

# Use a saturated reachable set to retain the original function order without walking every public body.
def xa_air_shake_all_std(mod):
    names = xa_cmod_xcmfunord(mod)
    funs = xa_cmod_xcmfuns(mod)
    pubs = xa_append_fast(
        xa_shake_collect_pub(names, xa_cmod_xcmlocals(mod), None),
        xa_trm_impl_roots(names, None)
    )
    stds = [
        "xa-std-parse-lisp",
        "xa-std-format-sexp",
        "xa-std-format-program",
        "xa-std-sort-keys",
        "xa-std-f64-parse"
    ]
    tfn = xa_cmod_trace_fn(mod)
    roots = (cons("xa-std-json-str", stds) if ((not (tfn is None)) and (al_len(tfn) > 0)) else stds)
    seeds = xa_shake_seed_names(roots, funs, {}, None)
    r1 = xa_shake_seed_names(pubs, funs, head(seeds), tail(seeds))
    r2 = xa_ref_scan_loop(xa_cmod_xcmtops(mod), funs, head(r1), tail(r1))
    vis = xa_air_shake_all_loop(tail(r2), funs, head(r2), al_len(funs))
    if (vis is None):
        return mod
    else:
        kept = xa_shake_filter_ord(names, vis, None)
        v = tail(tail(tail(mod)))
        return xa_cmod_with_v(mod, map_put(v, 1, kept))

# Root user exports and implicit trait dispatch, but not compiler-injected stdlib helpers merely because
# their definitions are public. A user override of a public stdlib name remains a normal export.
def xa_air_shake_pub_roots(names, locals, st, acc):
    if (names is None):
        return reverse(acc)
    else:
        nm = head(names)
        local_p = xa_sb_get_val(nm, locals)
        keep = al_or(
            xa_trm_impl_fn_p(nm),
            lambda: (
                (
                    True
                    if (not al_truthy(xa_air_embedded_std_fn_p(nm, locals)))
                    else (xa_sb_get_val((" ?user_std:" + nm), st) if al_truthy(xa_pub_std_name_p(nm)) else None)
                )
                if (local_p is None)
                else None
            )
        )
        return xa_air_shake_pub_roots(tail(names), locals, st, (cons(nm, acc) if al_truthy(keep) else acc))

# Tree-shake a scanned module for AIR compilation, retaining user roots (or explicit exports) plus required
# stdlib hook roots, and every lowered Wave-T9C impl method the unit defines.
def xa_air_shake_mod(mod, force_2, std_roots, keep_all_std_p):
    mod1 = xa_trm_keep_impls(mod)
    if al_truthy(keep_all_std_p):
        if (al_truthy(force_2) and
            (xa_cmod_xcmexports(mod1) is None) and
            (not (xa_cmod_xcmfuns(mod1) is None))):
            return xa_air_shake_all_std(mod1)
        else:
            return xa_shake_mod_opts(mod1, force_2, True)
    else:
        exps = xa_cmod_xcmexports(mod1)
        funs = xa_cmod_xcmfuns(mod1)
        r0 = xa_shake_seed_names(std_roots, funs, None, None)
        if ((exps is None) and (force_2 is None)):
            return xa_shake_mod_finish(
                mod1,
                xa_air_collect_user_roots(xa_cmod_xcmfunord(mod1), xa_cmod_xcmlocals(mod1), None),
                r0
            )
        elif (exps is None):
            tt = xa_cmod_typtbl(mod1)
            st = (None if (tt is None) else head(tail(tt)))
            pubs = xa_air_shake_pub_roots(xa_cmod_xcmfunord(mod1), xa_cmod_xcmlocals(mod1), st, None)
            return xa_shake_mod_finish(mod1, pubs, r0)
        else:
            return xa_shake_mod_finish(mod1, exps, r0)

# Collect, in source order, user functions missing from the retained subsequence. A user override of a
# prelude name is still user code and must go through the same dead-definition checking.
def xa_air_dropped_user_fns(names, kept, locals, st, acc):
    if (names is None):
        return reverse(acc)
    elif (pairp(kept) and al_equal(head(names), head(kept))):
        return xa_air_dropped_user_fns(tail(names), tail(kept), locals, st, acc)
    elif (al_truthy(xa_air_embedded_std_fn_p(head(names), locals)) and
        (not al_truthy(xa_sb_get_val((" ?user_std:" + head(names)), st)))):
        return xa_air_dropped_user_fns(tail(names), kept, locals, st, acc)
    else:
        return xa_air_dropped_user_fns(tail(names), kept, locals, st, cons(head(names), acc))

# Check user defs the reachability shake dropped (`-O1` name/arity checks, static types, `--strict-types`) like
# `--no-shake` and `--jit-aln`; an explicit `(export ...)` list drops unexported defs in every mode, so it is skipped.
def xa_air_check_dropped_user_fns(mod1u, mod1s):
    names = xa_cmod_xcmfunord(mod1u)
    kept = xa_cmod_xcmfunord(mod1s)
    if (al_eq(names, kept) or (not (xa_cmod_xcmexports(mod1u) is None))):
        return True
    else:
        tt = xa_cmod_typtbl(mod1u)
        st = (None if (tt is None) else head(tail(tt)))
        dead = xa_air_dropped_user_fns(names, kept, xa_cmod_xcmlocals(mod1u), st, None)
        if (dead is None):
            return True
        else:
            _pre = xa_o2_pre_check_defuns_with(dead, xa_cmod_xcmfuns(mod1u), xa_cmod_xcmglobs(mod1u), None, {})
            v = tail(tail(tail(mod1u)))
            _ty = xa_infer_types_mod_opts(xa_cmod_with_v(mod1u, map_put(map_put(v, 1, dead), 4, None)), True, None)
            return True

# Typecheck mode from process argv: `nil`, `t` (`--no-typecheck`) or `'strict` (`--strict-types`), rejecting both.
# !caps: (!io !try)
def xa_air_cli_tc_mode():
    no_tc = xa_cli_no_typecheck_p()
    strict_tc = xa_cli_strict_types_p()
    if (al_truthy(no_tc) and al_truthy(strict_tc)):
        raise RuntimeError("CLI error: --strict-types cannot be combined with --no-typecheck")
    elif al_truthy(no_tc):
        return True
    elif al_truthy(strict_tc):
        return sym("strict")
    else:
        return None

# Run the shared frontend (macro expand, conditional stdlib embed, scan, uniqueness/caps, shake, `-O2` precheck/transforms, types) for AIR.
# !caps: (!jit !io !try)
def xa_air_prep_cmod_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, no_std_hooks_p):
    return xa_air_prep_cmod_tc(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, no_std_hooks_p, xa_air_cli_tc_mode(), None)

# `xa-air-prep-cmod-opts` with an explicit typecheck mode (`nil`, `t` for `--no-typecheck`, or `'strict` for `--strict-types`)
# instead of reading process argv (so it needs no `!io`), and a non-nil `pre-p` for pre-macro-expanded forms: `t`, or
# the module privacy map their expansion enforced (`xa-expand-user-macros-try`).
# !caps: (!jit !try)
def xa_air_prep_cmod_tc(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, no_std_hooks_p, tc_mode, pre_p):
    return xa_air_prep_cmod_core(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, no_std_hooks_p, tc_mode, pre_p, None, None)

# AIR frontend preparation shared by every x86-64 / AArch64 build; `allow-stash` admits the host actor stash ops
# (`__xa_recv_stash_take` / `__xa_recv_stash_put`) for the trusted `tools/xa_eval_ext.aln` evaluator build only;
# `mt-opts` (xa-mt-opts-mk, or nil for a stock static ELF64) selects a multi-target object build.
# !caps: (!jit !try)
def xa_air_prep_cmod_core(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, no_std_hooks_p, tc_mode, pre_p, allow_stash, mt_opts):
    hd = xa_air_prep_cmod_head(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, no_std_hooks_p, tc_mode, pre_p, allow_stash, mt_opts)
    return xa_air_prep_cmod_canon_tail(al_at(hd, 0), al_at(hd, 1), o2)

# Canonical frontend after `xa-air-prep-cmod-head`: the `-O2` declared-type precheck, then `-O2` precheck/transforms and
# the final type pass with every check inline, in sequential order. Besides `xa-air-prep-cmod-core`, it is the fallback
# that gives `xa-compile-air-m4b-elf-full-prof` its canonical errors.
# !caps: (!jit !try)
def xa_air_prep_cmod_canon_tail(mod1c, mres0, o2):
    prety = (xa_o2_precheck_types_with(mod1c, mres0) if al_truthy(o2) else None)
    return head(xa_air_prep_cmod_tail(mod1c, mres0, o2, al_bool((not (prety is None))), None))

# Frontend through the caps check (plus the `-O2` `mres` table), returning `#(mod1c mres0)` for `xa-air-prep-cmod-tail`;
# the declared-type `-O2` precheck sits between the two halves so a caller may run it later. A non-nil `mt-opts` records
# the object target (FFI validation, target capability denials) and roots export-c / ffi-callback functions like
# `xa-air-prep-cmod-mt`.
# !caps: (!jit !try)
def xa_air_prep_cmod_head(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, no_std_hooks_p, tc_mode, pre_p, allow_stash, mt_opts):
    cspec = xa_parse_caps_spec(caps_str)
    tfn = (trace_fn if (stringp(trace_fn) and (al_len(trace_fn) > 0)) else None)
    cflags0 = (
        [contracts, cspec, None, tfn]
        if (al_truthy(contracts) or (not (cspec is None)) or (not (tfn is None)))
        else None
    )
    strict_tc = al_eq(tc_mode, sym("strict"))
    no_tc = (al_bool((not al_truthy(strict_tc))) and al_bool((not (tc_mode is None))))
    cflags = xa_cflags_with_mt(xa_cflags_with_tc(cflags0, no_tc, strict_tc), mt_opts)
    upm = (
        cons(forms, (None if al_eq(pre_p, True) else pre_p))
        if al_truthy(pre_p)
        else xa_expand_user_macros_pm(forms, allow_stash, None)
    )
    uforms = head(upm)
    has_user_std = al_bool((not (xa_prep_user_std_defs(uforms, None) is None)))
    hmask = xa_air_needed_hook_mask(uforms, no_std_hooks_p, has_user_std)
    needs_plp = xa_air_rest_apply_plp_p(uforms)
    need_embed = (
        True
        if (no_std_hooks_p is None)
        else (
            has_user_std
            if al_truthy(has_user_std)
            else (
                needs_plp
                if al_truthy(needs_plp)
                else (al_bool((not (tfn is None))) or al_bool((not al_num_eq((hmask & 96), 0))))
            )
        )
    )
    pforms = xa_mod_localize_gen_privs(xa_prep_forms_opts(uforms, need_embed, allow_stash), tail(upm))
    std_roots0 = xa_air_std_roots(no_std_hooks_p, (0 if (al_truthy(shk) and al_truthy(no_std_hooks_p)) else hmask), tfn)
    std_roots = (cons("xa-std-proper-list-p", std_roots0) if al_truthy(needs_plp) else std_roots0)
    mod0a = xa_cmod_new()
    xcmo2 = ([o2, None, None, cflags] if (al_truthy(o2) or (not (cflags is None))) else None)
    mod0 = xa_cmod_upd(mod0a, _prof, prof, _pure, (True if al_truthy(pure) else True), _o2, xcmo2)
    mod1r = xa_scan_top_loop_pre(pforms, mod0)
    mod1 = xa_rstl_lower_cmod(mod1r)
    mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, al_bool((shk is None))))
    mod1s = xa_air_shake_mod(mod1u, shk, xa_air_mt_std_roots(mt_opts, mod1, std_roots), has_user_std)
    _dead = xa_air_check_dropped_user_fns(mod1u, mod1s)
    mod1c = xa_check_caps_mod(
        (
            mod1s
            if ((shk is None) or (xa_cmod_caps(mod1s) is None))
            else xa_check_fn_caps_mod(mod1s, True)
        )
    )
    mres0 = (
        xa_o2_mres_build(xa_cmod_xcmfunord(mod1c), xa_cmod_xcmfuns(mod1c), None)
        if al_truthy(o2)
        else None
    )
    return [mod1c, mres0]

# Shake roots for a multi-target object frontend: export-c and ffi-callback functions (plus the CLI entry points for
# non-library objects), as in `xa-air-prep-cmod-mt`; a stock build (nil mt-opts) keeps std-roots.
def xa_air_mt_std_roots(mt_opts, mod, std_roots):
    if (mt_opts is None):
        return std_roots
    else:
        ffi = xa_cmod_ffi(mod)
        exps = (tail(ffi) if pairp(ffi) else None)
        exp_roots = xa_obj_export_fn_names(exps, None)
        cb_roots = xa_obj_cb_fn_names(xa_ffi_collect_callbacks(mod), None)
        ent_roots = (["xa-cli-main", "main"] if (nth(2, mt_opts) is None) else None)
        return xa_append_fast(ent_roots, xa_append_fast(cb_roots, xa_append_fast(exp_roots, std_roots)))

# Frontend after the `-O2` declared-type precheck (`pre-done` tells whether it ran or is deferred): `-O2` precheck and
# transforms, then the final type pass; returns `(module . deferred-check)`, where `defer-gtyp` hands back the
# final pass's generic checker (see `xa-infer-types-mod-core`). A deferred check has not run yet when the annotation
# strip and later steps here raise, so only a caller that falls back to the canonical order may defer.
# !caps: (!jit !try)
def xa_air_prep_cmod_tail(mod1c, mres0, o2, pre_done, defer_gtyp):
    mod1pre = (xa_o2_precheck_mod_with(mod1c, mres0) if al_truthy(o2) else mod1c)
    mod1t = (nth(0, xa_o2_transform_mod_mres_opts(mod1pre, mres0, pre_done)) if al_truthy(o2) else mod1pre)
    tr = xa_infer_types_mod_core(mod1t, al_bool((not al_truthy(pre_done))), True, defer_gtyp)
    return cons(xa_trace_cache_retcounts(head(tr)), tail(tr))

# Standard AIR frontend preparation wrapper with stdlib hooks enabled.
# !caps: (!jit !io !try)
def xa_air_prep_cmod(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn):
    return xa_air_prep_cmod_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, None)

# Fused per-function AIR-H opt -> H-to-L -> AIR-L opt over a module's functions (module order), so only one
# function's intermediate forms are live at a time (no materialized H-opt or H2L module).
def xa_air_opt_hl_fns_loop(fns, data_kinds, acc):
    if (fns is None):
        return reverse(acc)
    else:
        return xa_air_opt_hl_fns_loop(tail(fns), data_kinds, cons(xa_air_opt_l_fn(xa_air_h2l_fn_with_data(xa_air_opt_h_fn(head(fns)), data_kinds)), acc))

# Parallel worker running fused AIR-H opt -> H-to-L -> AIR-L opt over one contiguous slice of functions.
def xa_air_opt_hl_par_chunk(task):
    return xa_air_opt_hl_fns_loop(head(task), tail(task), None)

# Build contiguous order-preserving chunks of functions paired with shared `data-kinds` for `pmap-vec`.
def xa_air_opt_hl_split_loop(fns, k, nworkers, q, r, data_kinds, acc):
    if (k >= nworkers):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ck = al_wrap((q + (1 if (k < r) else 0)))
        pr = xa_take_drop(fns, ck, None)
        return xa_air_opt_hl_split_loop(tail(pr), al_wrap((k + 1)), nworkers, q, r, data_kinds, cons(cons(head(pr), data_kinds), acc))

# Flatten ordered chunk result lists back into module function order.
def xa_air_opt_hl_merge_loop(res_vec, idx, n, acc_rev):
    if (idx >= n):
        return reverse(acc_rev)
    else:
        return xa_air_opt_hl_merge_loop(res_vec, al_wrap((idx + 1)), n, xa_rev_prepend(al_at(res_vec, idx), acc_rev))

# Run fused AIR-H opt -> H-to-L -> AIR-L opt across functions, using 8-way `pmap-vec` for >=24 functions.
def xa_air_opt_hl_fns(fns, data_kinds):
    n = xa_list_len(fns)
    if (n >= 24):
        nw = 8
        tasks = xa_air_opt_hl_split_loop(fns, 0, nw, al_wrap((n // nw)), (n % nw), data_kinds, None)
        res_vec = pmap_vec(xa_air_opt_hl_par_chunk, tasks)
        return xa_air_opt_hl_merge_loop(res_vec, 0, al_len(res_vec), None)
    else:
        return xa_air_opt_hl_fns_loop(fns, data_kinds, None)

# Run AIR-H optimization, H-to-L lowering, and AIR-L optimization (skipping opt passes when `fast-p` is set).
# The optimizing path fuses the per-function passes and runs the interprocedural effect fixpoint once on the
# final AIR-L functions: the intermediate H/H2L fixpoints only rewrite function effect masks, which no pass
# before the final fixpoint reads and which the fixpoint recomputes from instructions alone.
def xa_air_opt_compile_hmod_opts(fast_p, hmod, no_inline_p):
    if al_truthy(fast_p):
        hlr = xa_air_h2l_mod(hmod)
        if al_truthy(xa_air_err_p(hlr)):
            raise RuntimeError(tail(hlr))
        else:
            return tail(hlr)
    elif (not (pairp(hmod) and al_eq(head(hmod), sym("air-mod")))):
        raise RuntimeError("xa-air-opt-h-mod: expected air-mod record")
    else:
        hmod1 = (hmod if al_truthy(no_inline_p) else xa_air_opt_h_inline_mod(hmod))
        data_kinds = xa_air_h2l_build_data_kinds(xa_air_mod_data(hmod1), {})
        priv_p = xa_air_v_has_attr_p(xa_air_mod_attrs(hmod1), "privileged")
        lfns = xa_air_l_fix_effects_opts(xa_air_opt_hl_fns(xa_air_mod_funcs(hmod1), data_kinds), priv_p)
        return xa_air_mk_mod(xa_air_mod_name(hmod1), xa_air_mod_data(hmod1), lfns, xa_air_mod_attrs(hmod1))

# Optimize and lower an AIR-H module to AIR-L with inlining enabled.
def xa_air_opt_compile_hmod(fast_p, hmod):
    return xa_air_opt_compile_hmod_opts(fast_p, hmod, None)

# Optimize, verify AIR-H, lower H-to-L, optimize AIR-L, and verify AIR-L (enforcing verifier checks for sandbox/caps builds).
def xa_air_opt_verify_hmod_opts(sb, hmod, no_inline_p):
    hor = (xa_air_ok(hmod) if al_truthy(sb) else xa_air_opt_h_mod_opts(hmod, no_inline_p))
    if al_truthy(xa_air_err_p(hor)):
        raise RuntimeError(tail(hor))
    else:
        hmod1 = tail(hor)
        vr1 = xa_air_verify_mod(hmod1)
        if (head(vr1) is None):
            raise RuntimeError(xa_air_drv_join_errs(nth(1, vr1), ""))
        else:
            hlr = xa_air_h2l_mod(hmod1)
            if al_truthy(xa_air_err_p(hlr)):
                raise RuntimeError(tail(hlr))
            else:
                lor = (hlr if al_truthy(sb) else xa_air_opt_l_mod(tail(hlr)))
                if al_truthy(xa_air_err_p(lor)):
                    raise RuntimeError(tail(lor))
                else:
                    lmod = tail(lor)
                    vr2 = xa_air_verify_mod(lmod)
                    if (head(vr2) is None):
                        raise RuntimeError(xa_air_drv_join_errs(nth(1, vr2), ""))
                    else:
                        return lmod

# Optimize, lower, and verify an AIR-H module with inlining enabled.
def xa_air_opt_verify_hmod(sb, hmod):
    return xa_air_opt_verify_hmod_opts(sb, hmod, None)

# Find the last index `<= i` in `s` whose byte equals `ch`, returning `-1` if absent.
def xa_str_last_byte(s, ch, i):
    if (i < 0):
        return -1
    elif al_equal(al_at(s, i), ch):
        return i
    else:
        return xa_str_last_byte(s, ch, (i - 1))

# Extract the enclosing owner function name from a lifted-lambda symbol `__air_lam_<owner>_<id>`, or `nil`.
def xa_air_lam_owner(fname):
    n = al_len(fname)
    if ((n > 10) and al_equal(al_sub(fname, 0, 10), "__air_lam_")):
        us = xa_str_last_byte(fname, 95, al_wrap((n - 1)))
        if (us > 10):
            return al_sub(fname, 10, us)
        else:
            return None
    else:
        return None

# Assign `(xfn_lam_*, xclo_lam_*, arity)` entries in `fn-lbl-map` for lambda functions lifted by AIR lowering.
def xa_air_reg_lifted_lams_pfx_loop(funcs, fn_lbl_map, objpfx, idx):
    if (funcs is None):
        return fn_lbl_map
    else:
        afn = head(funcs)
        fname = xa_air_fn_name(afn)
        if (xa_sb_get(fname, fn_lbl_map) is None):
            owner = xa_air_lam_owner(fname)
            ohit = (None if (owner is None) else xa_sb_get(owner, fn_lbl_map))
            ofid = (nth(3, tail(ohit)) if ((not (ohit is None)) and pairp(tail(tail(tail(tail(ohit)))))) else None)
            flbl = xa_cat3(objpfx, "xfn_lam_", str(idx))
            clbl = (
                xa_cat3(objpfx, "xclo_lam_t_", str(idx))
                if (ofid is None)
                else xa_cat4(objpfx, "xclo_lam_f", str(ofid), ("_" + str(idx)))
            )
            arity = xa_list_len(xa_air_fn_params(afn))
            return xa_air_reg_lifted_lams_pfx_loop(tail(funcs), xa_sb_put(fname, [flbl, clbl, arity], fn_lbl_map), objpfx, (idx + 1))
        else:
            return xa_air_reg_lifted_lams_pfx_loop(tail(funcs), fn_lbl_map, objpfx, idx)

# Register lifted AIR lambda labels with an empty object prefix.
def xa_air_reg_lifted_lams_loop(funcs, fn_lbl_map, idx):
    return xa_air_reg_lifted_lams_pfx_loop(funcs, fn_lbl_map, "", idx)

# Emit static closure records (`xclo_lam_*`) in `.data` for lifted AIR lambda functions.
def xa_air_emit_lam_clos_loop(funcs, fn_lbl_map, top_fn, funs, dacc):
    if (funcs is None):
        return dacc
    else:
        afn = head(funcs)
        fname = xa_air_fn_name(afn)
        if ((xa_sb_get(fname, funs) is None) and (not al_equal(fname, top_fn))):
            hit = xa_sb_get(fname, fn_lbl_map)
            if (hit is None):
                return xa_air_emit_lam_clos_loop(tail(funcs), fn_lbl_map, top_fn, funs, dacc)
            else:
                spec = tail(hit)
                flbl = nth(0, spec)
                clbl = nth(1, spec)
                arity = nth(2, spec)
                return xa_air_emit_lam_clos_loop(tail(funcs), fn_lbl_map, top_fn, funs, xa_rt_data_bclo(clbl, flbl, arity, dacc))
        else:
            return xa_air_emit_lam_clos_loop(tail(funcs), fn_lbl_map, top_fn, funs, dacc)

# Append static closure records for all lifted AIR lambdas onto `cmod`'s data section.
def xa_air_emit_lam_clos(funcs, fn_lbl_map, top_fn, cmod):
    dacc = xa_air_emit_lam_clos_loop(funcs, fn_lbl_map, top_fn, xa_cmod_xcmfuns(cmod), xa_cmod_xcmdata(cmod))
    return xa_cmod_upd(cmod, _data, dacc)

# Attach a `("prof-fid" fid)` attribute to an AIR function so the x86-64 AIR backend emits `--profile` counters.
def xa_air_attach_prof_fid_one(afn, funs, top_fn):
    fname = xa_air_fn_name(afn)
    fhit = (None if al_equal(fname, top_fn) else xa_sb_get(fname, funs))
    if (fhit is None):
        return afn
    else:
        return xa_air_mk_fn(
            xa_air_fn_name(afn),
            xa_air_fn_params(afn),
            xa_air_fn_rets(afn),
            xa_air_fn_effects(afn),
            xa_air_fn_caps(afn),
            xa_air_fn_blocks(afn),
            xa_air_fn_valtbl(afn),
            xa_air_fn_valord(afn),
            xa_air_fn_blkidx(afn),
            cons(["prof-fid", head(tail(fhit))], xa_air_fn_attrs(afn))
        )

# Attach profiling function IDs across a list of AIR functions.
def xa_air_attach_prof_fids_loop(funcs, funs, top_fn, acc):
    if (funcs is None):
        return reverse(acc)
    else:
        return xa_air_attach_prof_fids_loop(tail(funcs), funs, top_fn, cons(xa_air_attach_prof_fid_one(head(funcs), funs, top_fn), acc))

# Pre-intern AIR module strings, symbols, bignums and quoted vectors (one quote per `vec` label) before workers fork.
def xa_air_preintern_data_loop(items, mod):
    if (items is None):
        return mod
    else:
        it = head(items)
        kind = nth(1, it)
        payload = nth(2, it)
        if (al_equal(kind, "string") or (al_equal(kind, "bytes") and stringp(payload))):
            if (al_len(payload) > 0):
                return xa_air_preintern_data_loop(tail(items), tail(xa_cmod_intern_str(payload, mod)))
            else:
                return xa_air_preintern_data_loop(tail(items), mod)
        elif al_equal(kind, "symbol"):
            low = string_downcase(str(payload))
            if al_equal(low, "t"):
                return xa_air_preintern_data_loop(tail(items), mod)
            else:
                return xa_air_preintern_data_loop(tail(items), tail(xa_cmod_intern_sym(low, mod)))
        elif al_equal(kind, "bigint"):
            dec = (payload if stringp(payload) else number_to_string(payload))
            return xa_air_preintern_data_loop(tail(items), tail(xa_cmod_intern_big(dec, mod)))
        else:
            return xa_air_preintern_data_loop(tail(items), xa_cmod_prereg_quote_item(it, mod))

# Compile forms through the AIR frontend, verify AIR-H, and print the textual AIR-H module (`--emit-air`).
# !caps: (!jit !io !try)
def xa_emit_air_text(forms, caps_str, shk, o2):
    cmod = xa_air_prep_cmod(forms, caps_str, shk, None, True, o2, None, None)
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0)
    lr = xa_air_l_lower_mod_cmod_opts(cmod, top_fn, ["module", True, None])
    if al_truthy(xa_air_err_p(lr)):
        raise RuntimeError(tail(lr))
    else:
        hmod = tail(lr)
        vr = xa_air_verify_mod(hmod)
        if (head(vr) is None):
            raise RuntimeError(xa_air_drv_join_errs(nth(1, vr), ""))
        else:
            return xa_air_print_mod(hmod)

# Compile forms through AIR-H, H-to-L lowering, optimization, and verification, printing textual AIR-L (`--emit-air-l`).
# !caps: (!jit !io !try)
def xa_emit_air_l_text(forms, caps_str, shk, o2):
    cmod = xa_air_prep_cmod(forms, caps_str, shk, None, True, o2, None, None)
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0)
    lr = xa_air_l_lower_mod_cmod_opts(cmod, top_fn, ["module", True, None])
    if al_truthy(xa_air_err_p(lr)):
        raise RuntimeError(tail(lr))
    else:
        lmod = xa_air_opt_verify_hmod(xa_cmod_sandbox_p(cmod), tail(lr))
        return xa_air_print_mod(lmod)

# Parse textual AIR-H, verify it, lower to AIR-L, verify AIR-L, and print the resulting AIR-L text.
def xa_air_h2l_text(src):
    pr = xa_air_parse_str(src)
    if (head(pr) is None):
        raise RuntimeError(tail(pr))
    else:
        hmod = tail(pr)
        vr1 = xa_air_verify_mod(hmod)
        if (head(vr1) is None):
            raise RuntimeError(xa_air_drv_join_errs(nth(1, vr1), ""))
        else:
            lr = xa_air_h2l_mod(hmod)
            if al_truthy(xa_air_err_p(lr)):
                raise RuntimeError(tail(lr))
            else:
                lmod = tail(lr)
                vr2 = xa_air_verify_mod(lmod)
                if (head(vr2) is None):
                    raise RuntimeError(xa_air_drv_join_errs(nth(1, vr2), ""))
                else:
                    return xa_air_print_mod(lmod)

# Convenience wrapper lowering raw Alien source text directly to textual AIR-H.
def xa_air_lower_src_h_text(src):
    r = xa_air_lower_to_text("src_mod", src)
    if al_truthy(xa_air_err_p(r)):
        raise RuntimeError(tail(r))
    else:
        return tail(r)

# Convenience wrapper lowering raw Alien source text directly to textual AIR-L.
def xa_air_lower_src_l_text(src):
    r = xa_air_lower_to_l_text("src_mod", src)
    if al_truthy(xa_air_err_p(r)):
        raise RuntimeError(tail(r))
    else:
        return tail(r)

# Walk newly prepended cmod .data entries (from cur down to stop-tail) and extract each emitted `xjtbl_*`
# jump table as `(jtbl-lbl tgt1 tgt2 ...)` with deduplicated target labels in emission order.
def xa_dump_air_mir_extract_jtbls(cur, stop_tail, tgts, tseen, acc):
    if ((cur is None) or al_eq(cur, stop_tail)):
        return acc
    else:
        it = head(cur)
        op = (head(it) if (pairp(it) and numberp(head(it))) else -1)
        if (al_num_eq(op, 47) and pairp(tail(it)) and stringp(nth(1, it))):
            tgt = nth(1, it)
            if (tgt in tseen):
                return xa_dump_air_mir_extract_jtbls(tail(cur), stop_tail, tgts, tseen, acc)
            else:
                return xa_dump_air_mir_extract_jtbls(tail(cur), stop_tail, cons(tgt, tgts), map_put(tseen, tgt, True), acc)
        elif (al_num_eq(op, 0) and
            pairp(tail(it)) and
            stringp(nth(1, it)) and
            al_truthy((lambda s: (al_bool((al_len(s) >= 6)) and al_equal(al_sub(s, 0, 6), "xjtbl_")))(nth(1, it)))):
            return xa_dump_air_mir_extract_jtbls(tail(cur), stop_tail, None, {}, cons(cons(nth(1, it), tgts), acc))
        else:
            return xa_dump_air_mir_extract_jtbls(tail(cur), stop_tail, None, {}, acc)

# Serialize a list of escaped string labels as space-separated S-expression elements, closing with `)`.
def xa_dump_air_mir_jtbl_strs(xs, acc):
    if (xs is None):
        return xa_join_rev(cons(")", acc))
    else:
        return xa_dump_air_mir_jtbl_strs(tail(xs), cons(xa_ir_sexp_esc(head(xs)), cons(" ", acc)))

# Serialize extracted jump-table entries `((jtbl-lbl tgt ...) ...)` for one MIR function entry.
def xa_dump_air_mir_jtbls_sexp_loop(jtbls, acc):
    if (jtbls is None):
        return xa_join_rev(cons(")", acc))
    else:
        jt = head(jtbls)
        item = xa_cat3("(", xa_ir_sexp_esc(head(jt)), xa_dump_air_mir_jtbl_strs(tail(jt), None))
        return xa_dump_air_mir_jtbls_sexp_loop(tail(jtbls), cons(item, (acc if (tail(acc) is None) else cons(" ", acc))))

# Serialize a function's emitted jump-table target lists (`nil` when none) for `(xa-air-mir-dump ...)`.
def xa_dump_air_mir_jtbls_sexp(jtbls):
    if (jtbls is None):
        return "nil"
    else:
        return xa_dump_air_mir_jtbls_sexp_loop(jtbls, ["("])

# Dump AIR-H, AIR-L, and AIR-lowered x86-64 MIR for external machine verification (alien-ir-verify --file).
# Format:
#   (xa-air-mir-dump <mode-str> <air-h-mod> <air-l-mod> ((<fn-lbl> <n-gc-slots> <tot-bytes> <noguard-p> <insts> <jtbls>) ...))
def xa_dump_air_mir_fns_loop(funcs, fn_lbl_map, data_map, cmod, acc):
    if (funcs is None):
        return xa_join_rev(cons(")", acc))
    else:
        afn = head(funcs)
        old_data = xa_cmod_xcmdata(cmod)
        res = xa_be_x64_compile_fn_opts(afn, fn_lbl_map, data_map, cmod, None, True)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_cmod = nth(1, payload)
            meta = nth(2, payload)
            n_gc_slots = nth(1, meta)
            tot_bytes = nth(2, meta)
            noguard_p = xa_air_v_has_attr_p(xa_air_fn_attrs(afn), "noguard")
            opt = xa_peephole_for_mod(ir_list, new_cmod)
            ninsts = xa_norm_insts(opt)
            flbl = xa_be_x64_fn_lbl(xa_air_fn_name(afn), fn_lbl_map)
            jtbls = xa_dump_air_mir_extract_jtbls(xa_cmod_xcmdata(new_cmod), old_data, None, {}, None)
            entry = xa_cat5(
                xa_cat5("(", xa_ir_sexp_esc(flbl), " ", str(n_gc_slots), " "),
                str(tot_bytes),
                (" t\n" if al_truthy(noguard_p) else " nil\n"),
                xa_ir_sexp_list(ninsts),
                xa_cat3(" ", xa_dump_air_mir_jtbls_sexp(jtbls), ")\n")
            )
            return xa_dump_air_mir_fns_loop(tail(funcs), fn_lbl_map, data_map, new_cmod, cons(entry, acc))

# Lower and optimize a module through AIR-H, AIR-L, and x86-64 MIR, serializing all three
# stages into one `(xa-air-mir-dump ...)` S-expression for the IR verifier.
# !caps: (!jit !io !try)
def xa_dump_air_mir_sexp_core(forms, m4b_p, o2):
    cmod0 = (
        xa_air_prep_cmod_opts(forms, "all", True, None, True, o2, None, None, True)
        if al_truthy(m4b_p)
        else xa_air_prep_cmod(forms, "all", None, None, True, o2, None, None)
    )
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["module", True, None])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    hfuncs0 = xa_air_mod_funcs(hmod)
    mod_data = xa_air_mod_data(hmod)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0)
    cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0)
    data_map = xa_air_build_data_map_loop(mod_data, {})
    lmod = xa_air_opt_compile_hmod(None, hmod)
    sh = xa_air_print_mod(hmod)
    sl = xa_air_print_mod(lmod)
    smir = xa_dump_air_mir_fns_loop(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod0b, cons("(\n", None))
    mode_str = (("\"air-m4b-o2\"" if al_truthy(o2) else "\"air-m4b\"") if al_truthy(m4b_p) else ("\"air-o2\"" if al_truthy(o2) else "\"air\""))
    return xa_cat5(xa_cat4("(xa-air-mir-dump ", mode_str, "\n", sh), "\n", sl, "\n", (smir + ")\n"))

# Dump default `-O1` AIR-H/AIR-L/MIR verification S-expressions to `out-path` (used by `alien-ir-verify`).
# !caps: (!fs-rw !jit !io !try)
def xa_dump_air_mir_to(forms, out_path):
    src = xa_dump_air_mir_sexp_core(forms, None, None)
    _ = write_file(out_path, src)
    return "OK"

# Dump `-O2` AIR-H/AIR-L/MIR verification S-expressions to `out-path` for independent `-O2` auditing.
# !caps: (!fs-rw !jit !io !try)
def xa_dump_air_mir_o2_to(forms, out_path):
    src = xa_dump_air_mir_sexp_core(forms, None, True)
    _ = write_file(out_path, src)
    return "OK"

# Dump M4b-enabled AIR-H/AIR-L/MIR verification S-expressions to `out-path` for M4b backend checks.
# !caps: (!fs-rw !jit !io !try)
def xa_dump_air_m4b_mir_to(forms, out_path):
    src = xa_dump_air_mir_sexp_core(forms, True, None)
    _ = write_file(out_path, src)
    return "OK"

# Compile each AIR-L function through the x86-64 backend as the shipped build does (peephole, normalize), returning
# the reversed list of per-function instruction chunks.
def xa_air_lean_code_loop(funcs, fn_lbl_map, data_map, cmod, acc):
    if (funcs is None):
        return acc
    else:
        afn = head(funcs)
        res = xa_be_x64_compile_fn_opts(afn, fn_lbl_map, data_map, cmod, None, True)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            new_cmod = nth(1, payload)
            opt = xa_peephole_for_mod(nth(0, payload), new_cmod)
            return xa_air_lean_code_loop(tail(funcs), fn_lbl_map, data_map, new_cmod, cons(xa_norm_insts(opt), acc))

# Concatenate reversed per-function chunks into one forward instruction stream.
def xa_air_lean_concat_rev(chunks, acc):
    if (chunks is None):
        return acc
    else:
        return xa_air_lean_concat_rev(tail(chunks), xa_append_fast(head(chunks), acc))

# Record every string operand of insts as a referenced name and every `(0 lbl)` as a defined label, returning
# `(refs . defs)` sets (non-label strings such as condition codes are harmless extra references).
def xa_air_lean_label_sets(insts, refs, defs):
    if (insts is None):
        return cons(refs, defs)
    else:
        ins = head(insts)
        if (al_num_eq(head(ins), 0) and stringp(nth(1, ins))):
            return xa_air_lean_label_sets(tail(insts), refs, xa_sb_put(nth(1, ins), True, defs))
        else:
            return xa_air_lean_label_sets(tail(insts), xa_air_lean_str_ops(tail(ins), refs), defs)

# Add the string operands of one instruction to the reference set.
def xa_air_lean_str_ops(ops, refs):
    if (ops is None):
        return refs
    elif stringp(head(ops)):
        return xa_air_lean_str_ops(tail(ops), xa_sb_put(head(ops), True, refs))
    else:
        return xa_air_lean_str_ops(tail(ops), refs)

# Seed the label table with a distinct 16-byte-spaced address past the code region for every referenced name the
# stream does not define (runtime routines, data and runtime-template labels), so external branches stay rel32.
def xa_air_lean_seed_ext(names, defs, va, tbl):
    if (names is None):
        return tbl
    elif al_truthy(xa_sb_has_p(head(names), defs)):
        return xa_air_lean_seed_ext(tail(names), defs, va, tbl)
    else:
        return xa_air_lean_seed_ext(tail(names), defs, al_wrap((va + 16)), xa_lbl_put(head(names), va, tbl))

# Lower forms through the shaken `air-m4b` x86-64 pipeline (`-O1` or `-O2`), relax the user code exactly like the
# ELF writer, and render every MIR instruction as a Lean 4 `RawEncCheck` obligation (`.invalidOp` fails closed for
# any opcode the model does not cover).
# !caps: (!jit !io !try)
def xa_dump_air_lean_core(forms, o2):
    cmod0 = xa_air_prep_cmod_opts(forms, "all", True, None, True, o2, None, None, True)
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["module", True, None])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    hfuncs0 = xa_air_mod_funcs(hmod)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0)
    cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0)
    data_map = xa_air_build_data_map_loop(xa_air_mod_data(hmod), {})
    lmod = xa_air_opt_compile_hmod(None, hmod)
    code = xa_air_lean_concat_rev(xa_air_lean_code_loop(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod0b, None), None)
    sets = xa_air_lean_label_sets(code, {}, {})
    seed = xa_air_lean_seed_ext(map_keys(head(sets)), tail(sets), 71303168, None)
    rel = xa_relax_code_chunk(code, 176, 4194304, seed)
    tbl = nth(1, rel)
    __th_1 = None
    __th_2 = xa_lean_collect_ir_raw(nth(2, rel), 176, 4194304, tbl, __th_1)
    __th_3 = reverse(__th_2)
    return xa_lean_format_live_ir(__th_3)

# Compile forms through AIR at `-O1` and write the generated Lean 4 live-IR verification module to `out-path`.
# !caps: (!fs-rw !jit !io !try)
def xa_dump_air_lean_to(forms, out_path):
    src = xa_dump_air_lean_core(forms, None)
    _ = write_file(out_path, src)
    return "OK"

# Compile forms through AIR at `-O2` and write the generated Lean 4 live-IR verification module to `out-path`.
# !caps: (!fs-rw !jit !io !try)
def xa_dump_air_lean_o2_to(forms, out_path):
    src = xa_dump_air_lean_core(forms, True)
    _ = write_file(out_path, src)
    return "OK"

# Sequentially compile AIR-L functions through the x86-64 AIR backend, peephole-optimize, and stream into `sst`.
def xa_air_compile_fns_tgt_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst, target):
    if (funcs is None):
        return cons(cmod, sst)
    else:
        afn = head(funcs)
        res = xa_be_x64_compile_fn_with_tgt(
            afn,
            fn_lbl_map,
            data_map,
            cmod,
            fast_ra_p,
            al_bool((not (xa_cmod_sandbox_p(cmod) is None))),
            target
        )
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_cmod = nth(1, payload)
            opt = xa_peephole_for_mod(ir_list, new_cmod)
            nsst = xa_stream_add_fn_ir(opt, 4194304, sst)
            return xa_air_compile_fns_tgt_loop(tail(funcs), fn_lbl_map, data_map, new_cmod, fast_ra_p, nsst, target)

# Sequentially compile AIR-L functions using the default x86-64 RA target.
def xa_air_compile_fns_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst):
    return xa_air_compile_fns_tgt_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst, xa_air_ra_target_x64())

# Worker inner loop compiling one slice of AIR-L functions into a chunk-relative x86-64 byte stream and label list.
def xa_air_par_compile_chunk_loop(funcs, fn_lbl_map, data_map, mod, fast_ra_p, sst, sdefs, target):
    if (funcs is None):
        return [mod, sst, sdefs]
    else:
        afn = head(funcs)
        res = xa_be_x64_compile_fn_with_tgt(
            afn,
            fn_lbl_map,
            data_map,
            mod,
            fast_ra_p,
            al_bool((not (xa_cmod_sandbox_p(mod) is None))),
            target
        )
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_mod = nth(1, payload)
            opt = (
                xa_peephole_for_mod(ir_list, new_mod)
                if al_truthy(xa_cmod_sandbox_p(new_mod))
                else xa_peephole_o2(ir_list)
            )
            streamed = xa_par_stream_fn(opt, sst, sdefs)
            nsst = head(streamed)
            nsdefs = tail(streamed)
            return xa_air_par_compile_chunk_loop(tail(funcs), fn_lbl_map, data_map, xa_par_reset_code(new_mod), fast_ra_p, nsst, nsdefs, target)

# Parallel x86-64 AIR codegen worker producing a 16-byte-aligned packed `i64-vec` chunk, relocations, and interned literals.
def xa_air_par_compile_chunk(task):
    base_id = nth(0, task)
    chunk_funcs = nth(1, task)
    mod1b = nth(2, task)
    fn_lbl_map = nth(3, task)
    data_map = nth(4, task)
    fast_ra_p = nth(5, task)
    m0 = xa_cmod_upd(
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
    )
    target = xa_air_ra_target_x64()
    res = xa_air_par_compile_chunk_loop(chunk_funcs, fn_lbl_map, data_map, m0, fast_ra_p, xa_stream_new(0, None), None, target)
    mf = head(res)
    csst = nth(1, res)
    sdefs = nth(2, res)
    cpos0 = head(csst)
    cpad = xa_align16_pad(cpos0)
    cpos = al_wrap((cpos0 + cpad))
    cacc = xa_push_nops(cpad, nth(2, csst))
    packed = xa_par_pack_cacc(cacc, 0, None, None)
    return [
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

# Deterministic round-robin bucket distributor for balanced parallel compilation chunks
def xa_air_rr_deal_loop(items, k, nworkers, bmap):
    if (items is None):
        return bmap
    else:
        cur = xa_sb_get_val(k, bmap)
        nbmap = xa_sb_put(k, cons(head(items), cur), bmap)
        nk = al_wrap((k + 1))
        nk2 = (0 if (nk >= nworkers) else nk)
        return xa_air_rr_deal_loop(tail(items), nk2, nworkers, nbmap)

# Pack round-robin dealt worker buckets into a vector of parallel compile tasks with disjoint label-ID ranges.
def xa_air_rr_build_chunks_loop(bmap, k, nworkers, id0, id_step, a1, a2, a3, a4, a5, acc):
    if (k >= nworkers):
        return xa_air_list_to_vec(reverse(acc))
    else:
        task = [(id0 + ((k + 1) * id_step)), reverse(xa_sb_get_val(k, bmap)), a1, a2, a3, a4, a5]
        return xa_air_rr_build_chunks_loop(bmap, al_wrap((k + 1)), nworkers, id0, id_step, a1, a2, a3, a4, a5, cons(task, acc))

# Split a worklist round-robin across `nworkers` parallel compile tasks with non-overlapping label-ID blocks.
def xa_air_split_chunks_rr(items, nworkers, id0, id_step, a1, a2, a3, a4, a5):
    bmap = xa_air_rr_deal_loop(items, 0, nworkers, {})
    return xa_air_rr_build_chunks_loop(bmap, 0, nworkers, id0, id_step, a1, a2, a3, a4, a5, None)

# Drop bulky `funs`, `tops`, and `typtbl` payloads from `cmod` before cloning it to parallel workers (when profiling is off).
def xa_air_strip_cmod_worker(cmodp, prof):
    if (prof is None):
        m1 = xa_cmod_upd(cmodp, _funs, None, _tops, None)
        if (xa_cmod_typtbl(m1) is None):
            return m1
        else:
            return xa_cmod_set_typtbl(m1, None)
    else:
        return cmodp

# Compile AIR-L functions via 8-way `pmap-vec` parallelism when `>= 48` non-sandbox functions exist, else sequentially.
def xa_air_par_compile_fns(funcs, mod_data, fn_lbl_map, data_map, cmod, fast_ra_p, sst0):
    n_air_fns = xa_list_len(funcs)
    if ((n_air_fns >= 48) and (xa_cmod_sandbox_p(cmod) is None)):
        cmodp = xa_cmod_prereg_quote_dm(data_map, xa_air_preintern_data_loop(mod_data, cmod))
        cmodw = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp))
        nworkers = 8
        id0 = xa_cmod_xcmid(cmodp)
        tasks = xa_air_split_chunks_rr(funcs, nworkers, id0, 10000000, cmodw, fn_lbl_map, data_map, fast_ra_p, None)
        res_vec = pmap_vec(xa_air_par_compile_chunk, tasks)
        pos0 = head(sst0)
        pad0 = xa_align16_pad(pos0)
        pos0a = al_wrap((pos0 + pad0))
        acc0a = xa_push_nops(pad0, nth(2, sst0))
        return xa_par_merge_chunks_opts(res_vec, 0, cmodp, 4194304, pos0a, nth(1, sst0), acc0a, xa_cmod_xcmcold(cmodp), xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp), True)
    else:
        return xa_air_compile_fns_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst0)

# Compile one native runtime routine on the live path, retaining any module data it emits.
def xa_air_par_rt_compile_one(form, target_s, sigs, fn_lbl_map, data_map, mod, target):
    afn = xa_air_rt_lower_routine_sigs(form, target_s, sigs)
    res = xa_be_x64_compile_fn_with_tgt(
        afn,
        fn_lbl_map,
        data_map,
        mod,
        None,
        al_bool((not (xa_cmod_sandbox_p(mod) is None))),
        target
    )
    if al_truthy(xa_air_err_p(res)):
        raise RuntimeError(tail(res))
    else:
        payload = tail(res)
        new_mod = nth(1, payload)
        ir = head(payload)
        opt = (
            xa_peephole_for_mod(ir, new_mod)
            if al_truthy(xa_cmod_sandbox_p(new_mod))
            else xa_peephole_o2(ir)
        )
        return [opt, xa_par_reset_code(new_mod), afn]

# Emit one runtime chunk in the original round-robin order, linking the preassembled template of each routine that
# has one (index from `xa-air-m4b-tmpl-index`). Both paths start routines with alignment directives on a 16-byte
# boundary, so a single template layout reproduces the live bytes at any chunk position.
def xa_air_par_rt_lower_compile_loop(rforms, target_s, sigs, bclo_tbl, fn_lbl_map, data_map, mod, sst, sdefs, target, bacc, tmpl):
    if (rforms is None):
        return [mod, sst, sdefs, reverse(bacc)]
    else:
        form = head(rforms)
        start = xa_air_m4b_tmpl_find(tmpl, xa_air_rt_routine_name(form), mod)
        if (start is None):
            res = xa_air_par_rt_compile_one(form, target_s, sigs, fn_lbl_map, data_map, mod, target)
            opt = head(res)
            sst1 = (xa_air_m4b_tmpl_align(sst) if al_truthy(xa_air_m4b_tmpl_align_p(opt)) else sst)
            nsst = xa_stream_add_fn_ir(opt, 0, sst1)
            nsdefs = xa_par_collect_str_defs(opt, nth(1, nsst), sdefs)
            nbacc = (bacc if (bclo_tbl is None) else cons(xa_air_rt_fn_bclo_list(nth(2, res), bclo_tbl), bacc))
            return xa_air_par_rt_lower_compile_loop(tail(rforms), target_s, sigs, bclo_tbl, fn_lbl_map, data_map, nth(1, res), nsst, nsdefs, target, nbacc, tmpl)
        else:
            res = xa_air_m4b_tmpl_link(tmpl, start, mod, sst, sdefs)
            return xa_air_par_rt_lower_compile_loop(tail(rforms), target_s, sigs, bclo_tbl, fn_lbl_map, data_map, head(res), nth(1, res), nth(2, res), target, (bacc if (bclo_tbl is None) else cons(nth(3, res), bacc)), tmpl)

# Parallel worker fusing runtime routine lowering with x86-64 codegen; returns the `xa-air-par-compile-chunk`
# record plus a 12th element: the chunk's per-routine builtin-closure label lists (nil when not collected).
def xa_air_par_rt_lower_compile_chunk(task):
    base_id = nth(0, task)
    chunk_rforms = nth(1, task)
    mod1b = nth(2, task)
    fn_lbl_map = nth(3, task)
    data_map = nth(4, task)
    sigs = nth(5, task)
    opts = nth(6, task)
    m0 = xa_cmod_upd(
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
    )
    target = xa_air_ra_target_x64()
    res = xa_air_par_rt_lower_compile_loop(chunk_rforms, nth(0, opts), sigs, nth(1, opts), fn_lbl_map, data_map, m0, xa_stream_new(0, None), None, target, None, nth(2, opts))
    mf = nth(0, res)
    csst = nth(1, res)
    cpos0 = head(csst)
    cpad = xa_align16_pad(cpos0)
    cpos = al_wrap((cpos0 + cpad))
    cacc = xa_push_nops(cpad, nth(2, csst))
    packed = xa_par_pack_cacc(cacc, 0, None, None)
    return [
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

# Re-interleaves the per-chunk lists (element 11 of each round-robin worker result) back into module order.
def xa_air_rr_unchunk_loop(cvecs, j, n, nworkers, acc):
    if (j >= n):
        return reverse(acc)
    else:
        return xa_air_rr_unchunk_loop(cvecs, al_wrap((j + 1)), n, nworkers, cons(al_at(al_at(cvecs, (j % nworkers)), al_div(j, nworkers)), acc))

# Collects element 11 of every worker result as a vector per chunk (index = round-robin position).
def xa_air_rr_chunk_vecs_loop(res_vec, idx, acc):
    if (idx >= al_len(res_vec)):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_rr_chunk_vecs_loop(res_vec, al_wrap((idx + 1)), cons(xa_air_list_to_vec(nth(11, al_at(res_vec, idx))), acc))

# Scan forward to the next space delimiter (byte 32) or `end` without calling `string-find`.
def xa_comp_tmpl_skip_to_sp(s, i, end):
    if ((i >= end) or al_num_eq(al_at(s, i), 32)):
        return i
    else:
        return xa_comp_tmpl_skip_to_sp(s, al_wrap((i + 1)), end)

# Split line 0 of the template table into a label dictionary vector using inline byte scanning.
def xa_comp_tmpl_words(s, i, end, acc):
    if (i >= end):
        return xa_air_list_to_vec(reverse(acc))
    else:
        j = xa_comp_tmpl_skip_to_sp(s, i, end)
        return xa_comp_tmpl_words(s, al_wrap((j + 1)), end, cons(al_sub(s, i, j), acc))

# Decode the final 0..7 bytes `[i, j)` of a template base64 code run, enforcing identical corruption checks.
def xa_comp_tmpl_run_tail(lut, s, i, j, acc):
    nc = al_wrap((j - i))
    if al_num_eq(nc, 0):
        return cons(0, acc)
    else:
        nb = (al_wrap((nc * 3)) >> 2)
        w = xa_air_m4b_tmpl_wpart(lut, s, i, j, 0, 0)
        if (al_num_eq(nb, (al_wrap((al_wrap((nc - 1)) * 3)) >> 2)) or
            (w >= al_wrap((1 << (al_wrap((nb * 8)) & 63))))):
            return xa_air_m4b_tmpl_corrupt()
        else:
            return cons(nb, cons((al_wrap((nb << 56)) | w), acc))

# Single-pass base64 code-run decoder consuming 8 chars per step directly from `s` without pre-scanning for space.
def xa_comp_tmpl_run_direct(lut, s, i, end, pos, acc):
    if (al_wrap((i + 8)) <= end):
        v0 = al_at(lut, al_at(s, i))
        v1 = al_at(lut, al_at(s, al_wrap((i + 1))))
        v2 = al_at(lut, al_at(s, al_wrap((i + 2))))
        v3 = al_at(lut, al_at(s, al_wrap((i + 3))))
        v4 = al_at(lut, al_at(s, al_wrap((i + 4))))
        v5 = al_at(lut, al_at(s, al_wrap((i + 5))))
        v6 = al_at(lut, al_at(s, al_wrap((i + 6))))
        v7 = al_at(lut, al_at(s, al_wrap((i + 7))))
        if ((v0 | (v1 | (v2 | (v3 | (v4 | (v5 | (v6 | v7))))))) <= 63):
            w = (432345564227567616 | (v0 | (al_wrap((v1 << 6)) | (al_wrap((v2 << 12)) | (al_wrap((v3 << 18)) | (al_wrap((v4 << 24)) | (al_wrap((v5 << 30)) | (al_wrap((v6 << 36)) | al_wrap((v7 << 42))))))))))
            return xa_comp_tmpl_run_direct(lut, s, al_wrap((i + 8)), end, al_wrap((pos + 6)), cons(w, acc))
        else:
            j = xa_comp_tmpl_skip_to_sp(s, i, al_wrap((i + 8)))
            rt = xa_comp_tmpl_run_tail(lut, s, i, j, acc)
            return [al_wrap((j + 1)), al_wrap((pos + head(rt))), tail(rt)]
    else:
        j = xa_comp_tmpl_skip_to_sp(s, i, end)
        rt = xa_comp_tmpl_run_tail(lut, s, i, j, acc)
        return [al_wrap((j + 1)), al_wrap((pos + head(rt))), tail(rt)]

# Decode line 1 reusable pool pieces in a single pass per piece into `(byte-len . fwd-words-list)` entries.
def xa_comp_tmpl_pieces(lut, s, i, end, acc):
    if (i >= end):
        return xa_air_list_to_vec(reverse(acc))
    else:
        r = xa_comp_tmpl_run_direct(lut, s, i, end, 0, None)
        return xa_comp_tmpl_pieces(lut, s, nth(0, r), end, cons(cons(nth(1, r), reverse(nth(2, r))), acc))

# Fast drop-in replacement for `xa-air-m4b-tmpl-shard` returning the identical 4-element shard sub-index.
def xa_comp_tmpl_shard(lut, text, shard, o1, o2):
    n = al_len(text)
    if al_num_eq(n, 0):
        return [[text, [], [], -1], o1, o2]
    else:
        e1 = string_find(text, "\n", 0)
        e2 = (-1 if (e1 < 0) else string_find(text, "\n", al_wrap((e1 + 1))))
        if ((e2 < 0) or (not al_num_eq(al_at(text, al_wrap((n - 1))), 10))):
            return xa_air_m4b_tmpl_corrupt()
        else:
            lk = xa_air_m4b_tmpl_link_at(text, al_wrap((e2 + 1)), n)
            r0 = (al_wrap((e2 + 1)) if (lk < 0) else al_wrap((string_find(text, "\n", lk) + 1)))
            dict_2 = xa_comp_tmpl_words(text, 0, e1, None)
            recs = xa_air_m4b_tmpl_records(lut, text, r0, n, dict_2, shard, o1, o2)
            return [
                [text, dict_2, xa_comp_tmpl_pieces(lut, text, al_wrap((e1 + 1)), e2, None), lk],
                head(recs),
                tail(recs)
            ]

# Parse the shard tables in order with the single-pass decoders, numbering them as the record starts encode them.
def xa_comp_tmpl_index_loop(lut, texts, shard, subs, o1, o2):
    if (texts is None):
        return [xa_air_list_to_vec(reverse(subs)), None, None, o1, lut, o2]
    elif (shard >= xa_air_m4b_tmpl_max_shards()):
        return xa_air_m4b_tmpl_corrupt()
    else:
        r = xa_comp_tmpl_shard(lut, head(texts), shard, o1, o2)
        return xa_comp_tmpl_index_loop(lut, tail(texts), al_wrap((shard + 1)), cons(head(r), subs), nth(1, r), nth(2, r))

# Fast drop-in replacement for `xa-air-m4b-tmpl-index` returning the identical 6-element template index vector.
def xa_comp_tmpl_index(texts):
    return xa_comp_tmpl_index_loop(xa_air_m4b_tmpl_lut(255, None), texts, 0, None, {}, {})

# Fast template string-label definition decoder appending `(label . addr)` directly to `sdefs` (workers do not use `gtbl`).
def xa_comp_tmpl_defs(lut, s, i, end, dict_2, labels, pos, sdefs):
    if ((i >= end) or (not al_num_eq(al_at(s, i), 33))):
        return cons(i, sdefs)
    elif (al_wrap((i + 3)) > end):
        return xa_air_m4b_tmpl_corrupt()
    else:
        j = xa_comp_tmpl_skip_to_sp(s, al_wrap((i + 3)), end)
        g = al_at(dict_2, xa_air_m4b_tmpl_idx(lut, s, al_wrap((i + 1))))
        label = (g if (labels is None) else (lambda h: (g if (h is None) else h))(xa_sb_get_val(g, labels)))
        addr = al_wrap((pos + xa_air_m4b_tmpl_num(s, al_wrap((i + 3)), j)))
        return xa_comp_tmpl_defs(lut, s, al_wrap((j + 1)), end, dict_2, labels, pos, cons(cons(label, addr), sdefs))

# Fast template code decoder handling fixed-width `@XX`/`#XX` tokens and single-pass base64 runs with zero `string-find` calls.
def xa_comp_tmpl_code(lut, s, i, end, sdict, pieces, pos, labels, acc):
    if (i >= end):
        return cons(pos, acc)
    else:
        c = al_at(s, i)
        if al_num_eq(c, 64):
            j = al_wrap((i + 3))
            if ((j <= end) and (al_num_eq(j, end) or al_num_eq(al_at(s, j), 32))):
                g = al_at(sdict, xa_air_m4b_tmpl_idx(lut, s, al_wrap((i + 1))))
                label = (g if (labels is None) else (lambda h: (g if (h is None) else h))(xa_sb_get_val(g, labels)))
                next = al_wrap((pos + 4))
                return xa_comp_tmpl_code(lut, s, al_wrap((j + 1)), end, sdict, pieces, next, labels, cons(cons(label, next), acc))
            else:
                return xa_air_m4b_tmpl_corrupt()
        elif al_num_eq(c, 35):
            j = al_wrap((i + 3))
            if ((j <= end) and (al_num_eq(j, end) or al_num_eq(al_at(s, j), 32))):
                piece = al_at(pieces, xa_air_m4b_tmpl_idx(lut, s, al_wrap((i + 1))))
                return xa_comp_tmpl_code(lut, s, al_wrap((j + 1)), end, sdict, pieces, al_wrap((pos + head(piece))), labels, xa_rev_prepend(tail(piece), acc))
            else:
                return xa_air_m4b_tmpl_corrupt()
        else:
            r = xa_comp_tmpl_run_direct(lut, s, i, end, pos, acc)
            return xa_comp_tmpl_code(lut, s, nth(0, r), end, sdict, pieces, nth(1, r), labels, nth(2, r))

# Fast bit-identical template linker for RT chunks, threading `cur-id`, `pos`, and `acc` directly without dead `gtbl` updates.
def xa_comp_tmpl_link_fast(index, start, cur_id, mod, pos, acc, sdefs):
    sub = al_at(al_at(index, 0), (start & 15))
    s = al_at(sub, 0)
    dict_2 = al_at(sub, 1)
    pieces = al_at(sub, 2)
    lut = al_at(index, 4)
    off = (start >> 4)
    end = string_find(s, "\n", off)
    h = al_wrap((off + 3))
    hend = xa_comp_tmpl_skip_to_sp(s, h, end)
    kind = al_at(s, h)
    i0 = xa_air_m4b_tmpl_skip_deps(s, al_wrap((hend + 1)), end)
    c0 = (al_at(s, i0) if (i0 < end) else 0)
    has_ev = (al_bool(al_num_eq(c0, 36)) or (al_bool(al_num_eq(c0, 39)) or al_bool(al_num_eq(c0, 38))))
    ev = (
        xa_air_m4b_tmpl_events(lut, s, i0, end, dict_2, 1, xa_air_m4b_cmod_set_id(mod, cur_id), None)
        if al_truthy(has_ev)
        else None
    )
    i1 = (head(ev) if al_truthy(has_ev) else i0)
    m0 = (nth(1, ev) if al_truthy(has_ev) else mod)
    id1 = (xa_cmod_xcmid(m0) if al_truthy(has_ev) else cur_id)
    labels = (nth(2, ev) if al_truthy(has_ev) else None)
    next_id = (nth(3, ev) if al_truthy(has_ev) else 1)
    has_bc = (al_bool((i1 < end)) and al_bool(al_num_eq(al_at(s, i1), 37)))
    bc = (xa_air_m4b_tmpl_bclos(lut, s, i1, end, dict_2, None) if al_truthy(has_bc) else None)
    i2 = (head(bc) if al_truthy(has_bc) else i1)
    bclos = (tail(bc) if al_truthy(has_bc) else None)
    pad = (xa_align16_pad(pos) if al_num_eq(kind, 65) else (0 if al_num_eq(kind, 85) else xa_air_m4b_tmpl_corrupt()))
    pos1 = al_wrap((pos + pad))
    acc1 = (acc if al_num_eq(pad, 0) else xa_push_nops_raw(pad, acc))
    df = xa_comp_tmpl_defs(lut, s, i2, end, dict_2, labels, pos1, sdefs)
    i3 = head(df)
    has_dt = (al_bool((i3 < end)) and al_bool(al_num_eq(al_at(s, i3), 46)))
    dt = (xa_air_m4b_tmpl_data(lut, s, i3, end, dict_2, labels, m0) if al_truthy(has_dt) else None)
    i4 = (head(dt) if al_truthy(has_dt) else i3)
    m1 = (tail(dt) if al_truthy(has_dt) else m0)
    code = xa_comp_tmpl_code(lut, s, i4, end, dict_2, pieces, pos1, labels, acc1)
    gap = al_wrap((xa_air_m4b_tmpl_num(s, al_wrap((h + 1)), hend) - next_id))
    if (gap < 0):
        return xa_air_m4b_tmpl_corrupt()
    else:
        return [al_wrap((id1 + gap)), m1, head(code), tail(code), tail(df), bclos]

# Insert every alternate entry-point symbol from an `(entry name ...)` attribute into `acc`.
def xa_comp_rt_reg_entry_key_names(names, acc):
    if (names is None):
        return acc
    else:
        return xa_comp_rt_reg_entry_key_names(tail(names), xa_sb_put(str(head(names)), True, acc))

# Record alternate `(entry name ...)` labels from routine attributes as `name -> t` keys without allocating descriptor tuples.
def xa_comp_rt_reg_alias_keys(attrs, acc):
    if (attrs is None):
        return acc
    else:
        it = head(attrs)
        if (pairp(it) and al_equal(str(head(it)), "entry")):
            return xa_comp_rt_reg_alias_keys(tail(attrs), xa_comp_rt_reg_entry_key_names(tail(it), acc))
        else:
            return xa_comp_rt_reg_alias_keys(tail(attrs), acc)

# Single-pass walk over `xa-air-rt-full-merged-forms` extracting `(data rforms key-map)` without scanning `sigs` or arities.
def xa_comp_rt_full_fast_loop(forms, data_rev, rforms_rev, key_m):
    if (forms is None):
        return [reverse(data_rev), reverse(rforms_rev), xa_air_rt_add_tramp_lbls(key_m)]
    else:
        f = head(forms)
        if (pairp(f) and al_equal(xa_air_rt_kw_str(head(f)), "data")):
            dr = xa_air_parse_data(f)
            if al_truthy(xa_air_err_p(dr)):
                raise RuntimeError(tail(dr))
            else:
                return xa_comp_rt_full_fast_loop(tail(forms), cons(tail(dr), data_rev), rforms_rev, key_m)
        elif (pairp(f) and al_equal(xa_air_rt_kw_str(head(f)), "routine")):
            hdr = xa_air_rt_parse_routine_hdr(f)
            nm = nth(0, hdr)
            km1 = xa_comp_rt_reg_alias_keys(nth(3, hdr), xa_sb_put(nm, True, key_m))
            return xa_comp_rt_full_fast_loop(tail(forms), data_rev, cons(f, rforms_rev), km1)
        else:
            raise RuntimeError("xa-air-rt: unknown module form")

# Fast replacement for `xa-air-rt-full-raw-and-lbl-map` returning `(data rforms nil key-map)` in one pass (sigs lazy).
def xa_comp_rt_full_fast():
    r = xa_comp_rt_full_fast_loop(xa_air_rt_full_merged_forms(), None, None, {})
    return [nth(0, r), nth(1, r), None, nth(2, r)]

# Resolve every routine (a raw form, or the name a template-selected runtime carries) to its template byte offset;
# returns nil if any routine lacks a template.
def xa_comp_rt_tmpl_starts(rforms, tmpl, mod, acc):
    if (rforms is None):
        return reverse(acc)
    else:
        f = head(rforms)
        st = xa_air_m4b_tmpl_find(tmpl, (f if stringp(f) else xa_air_rt_routine_name(f)), mod)
        if (st is None):
            return None
        else:
            return xa_comp_rt_tmpl_starts(tail(rforms), tmpl, mod, cons(st, acc))

# Link one slice of pre-resolved template start offsets into `(mod (pos nil acc) sdefs bclos)` without dead `gtbl` work.
def xa_comp_rt_tmpl_chunk_loop(starts, cur_id, mod, pos, acc, sdefs, collect_bc_p, bacc, tmpl):
    if (starts is None):
        return [
            xa_air_m4b_cmod_set_id(mod, cur_id),
            [pos, None, acc],
            sdefs,
            (reverse(bacc) if al_truthy(collect_bc_p) else None)
        ]
    else:
        res = xa_comp_tmpl_link_fast(tmpl, head(starts), cur_id, mod, pos, acc, sdefs)
        return xa_comp_rt_tmpl_chunk_loop(tail(starts), nth(0, res), nth(1, res), nth(2, res), nth(3, res), nth(4, res), collect_bc_p, (cons(nth(5, res), bacc) if al_truthy(collect_bc_p) else bacc), tmpl)

# Lean parallel worker linking a chunk of pre-resolved runtime template offsets into a packed 12-element chunk record.
def xa_comp_rt_par_tmpl_chunk(task):
    base_id = nth(0, task)
    chunk_starts = nth(1, task)
    mod1b = nth(2, task)
    tmpl = nth(3, task)
    collect_bc_p = nth(4, task)
    m0 = xa_cmod_upd(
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
    )
    res = xa_comp_rt_tmpl_chunk_loop(chunk_starts, base_id, m0, 0, None, None, collect_bc_p, None, tmpl)
    mf = nth(0, res)
    csst = nth(1, res)
    cpos0 = head(csst)
    cpad = xa_align16_pad(cpos0)
    cpos = al_wrap((cpos0 + cpad))
    cacc = xa_push_nops(cpad, nth(2, csst))
    packed = xa_par_pack_cacc(cacc, 0, None, None)
    return [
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

# Build a vector of lean template-only RT worker tasks from round-robin buckets of start offsets.
def xa_comp_rt_build_tmpl_tasks(bmap, k, nworkers, id0, id_step, cmodw, tmpl, collect_bc_p, acc):
    if (k >= nworkers):
        return xa_air_list_to_vec(reverse(acc))
    else:
        task = [(id0 + ((k + 1) * id_step)), reverse(xa_sb_get_val(k, bmap)), cmodw, tmpl, collect_bc_p]
        return xa_comp_rt_build_tmpl_tasks(bmap, al_wrap((k + 1)), nworkers, id0, id_step, cmodw, tmpl, collect_bc_p, cons(task, acc))

# Lower raw runtime routines and compile them like `xa-air-par-compile-fns` (identical code, IDs and chunking),
# preferring fast template-only workers when every routine hits the template table and falling back lazily otherwise.
# `rforms` holds raw forms or, from the template-only selection, routine names (mapped back to forms before lowering).
# Returns (cmod sst per-routine-bclo-lists-in-module-order); the lists are nil when `bclo-tbl` is nil.
def xa_air_par_lower_compile_rt(rforms, target_s, sigs, bclo_tbl, mod_data, fn_lbl_map, data_map, cmod, sst0, tmpl):
    n = xa_list_len(rforms)
    if ((n >= 48) and (xa_cmod_sandbox_p(cmod) is None)):
        cmodp = xa_air_preintern_data_loop(mod_data, cmod)
        cmodw = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp))
        nworkers = 8
        id0 = xa_cmod_xcmid(cmodp)
        starts = xa_comp_rt_tmpl_starts(rforms, tmpl, cmodp, None)
        res_vec = (
            (
                lambda bmap:
                    (
                        lambda tasks:
                            pmap_vec(xa_comp_rt_par_tmpl_chunk, tasks)
                    )(xa_comp_rt_build_tmpl_tasks(bmap, 0, nworkers, id0, 10000000, cmodw, tmpl, al_bool((not (bclo_tbl is None))), None))
            )(xa_air_rr_deal_loop(starts, 0, nworkers, {}))
            if (not (starts is None))
            else (
                lambda full_forms:
                    (
                        lambda sigs1:
                            (
                                lambda flm1:
                                    (
                                        lambda dm1:
                                            (
                                                lambda tasks:
                                                    pmap_vec(xa_air_par_rt_lower_compile_chunk, tasks)
                                            )(xa_air_split_chunks_rr(xa_air_rt_named_forms(rforms), nworkers, id0, 10000000, cmodw, flm1, dm1, sigs1, [target_s, bclo_tbl, tmpl]))
                                    )((xa_be_x64_build_data_map_loop(mod_data, {}) if (data_map is None) else data_map))
                            )((
                                    xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(full_forms, {}))
                                    if (sigs is None)
                                    else fn_lbl_map
                                ))
                    )((xa_air_rt_scan_mod_sigs(full_forms, xa_air_rt_default_sigs()) if (sigs is None) else sigs))
            )(xa_air_rt_full_merged_forms())
        )
        pos0 = head(sst0)
        pad0 = xa_align16_pad(pos0)
        pos0a = al_wrap((pos0 + pad0))
        acc0a = xa_push_nops(pad0, nth(2, sst0))
        mpr = xa_par_merge_chunks_opts(res_vec, 0, cmodp, 4194304, pos0a, nth(1, sst0), acc0a, xa_cmod_xcmcold(cmodp), xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp), True)
        return [
            head(mpr),
            tail(mpr),
            (
                None
                if (bclo_tbl is None)
                else xa_air_rr_unchunk_loop(xa_air_rr_chunk_vecs_loop(res_vec, 0, None), 0, n, nworkers, None)
            )
        ]
    else:
        full_forms = (xa_air_rt_full_merged_forms() if (sigs is None) else None)
        sigs1 = (xa_air_rt_scan_mod_sigs(full_forms, xa_air_rt_default_sigs()) if (sigs is None) else sigs)
        flm1 = (
            xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(full_forms, {}))
            if (sigs is None)
            else fn_lbl_map
        )
        dm1 = (xa_be_x64_build_data_map_loop(mod_data, {}) if (data_map is None) else data_map)
        fns = xa_air_rt_lower_routines(xa_air_rt_named_forms(rforms), target_s, sigs1)
        cpr = xa_air_compile_fns_loop(fns, flm1, dm1, cmod, None, sst0)
        return [
            head(cpr),
            tail(cpr),
            (None if (bclo_tbl is None) else xa_air_rt_fns_bclo_lists(fns, bclo_tbl, None))
        ]

# Run AIR-H opt, optional AIR-H verification, H-to-L lowering, and AIR-L opt over one chunk of functions.
def xa_air_par_vhl_list(fns, data_kinds, vctx, acc):
    if (fns is None):
        return reverse(acc)
    else:
        afn1 = xa_air_opt_h_fn(head(fns))
        _vr1 = (
            None
            if (vctx is None)
            else (
                lambda vr:
                    (raise_err(xa_air_drv_join_errs(nth(1, vr), "")) if (head(vr) is None) else None)
            )(xa_air_v_verify_fn_opts(afn1, nth(0, vctx), nth(1, vctx), nth(2, vctx), None))
        )
        afn2 = xa_air_h2l_fn_with_data(afn1, data_kinds)
        afn3 = xa_air_opt_l_fn(afn2)
        return xa_air_par_vhl_list(tail(fns), data_kinds, vctx, cons(afn3, acc))

# Partition `items` evenly across `nworkers` tasks with disjoint base IDs for `pmap-vec` execution.
def xa_air_split_chunks_loop(items, k, nworkers, q, r, id0, id_step, a1, a2, a3, a4, a5, acc):
    if (k >= nworkers):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ck = (q + (1 if (k < r) else 0))
        pr = xa_take_drop(items, ck, None)
        task = [(id0 + ((k + 1) * id_step)), head(pr), a1, a2, a3, a4, a5]
        return xa_air_split_chunks_loop(tail(pr), (k + 1), nworkers, q, r, id0, id_step, a1, a2, a3, a4, a5, cons(task, acc))

# Parallel worker lowering one slice of scanned top-level definitions into AIR-H functions and module data.
def xa_air_par_lower_chunk(task):
    base_did = nth(0, task)
    chunk_defs = nth(1, task)
    fn_sigs = nth(2, task)
    top_fn = nth(3, task)
    pure_clo_p = nth(4, task)
    st0 = xa_air_l_mk_st(fn_sigs, {}, None, base_did)
    st0a = xa_air_l_st_set_opts(st0, pure_clo_p, None, None, top_fn)
    return xa_air_l_lower_defs_loop(chunk_defs, st0a, None)

# Merge parallel lowering worker results into flat `(funcs . data)` lists, propagating any worker error.
def xa_air_merge_lower_chunks(res_vec, idx, facc_rev, dacc_rev):
    if (idx >= al_len(res_vec)):
        return cons(reverse(facc_rev), reverse(dacc_rev))
    else:
        cr = al_at(res_vec, idx)
        if al_truthy(xa_air_err_p(cr)):
            raise RuntimeError(tail(cr))
        else:
            payload = tail(cr)
            return xa_air_merge_lower_chunks(res_vec, al_wrap((idx + 1)), xa_rev_prepend(head(payload), facc_rev), xa_rev_prepend(tail(payload), dacc_rev))

# Predicate recognizing the synthetic `top-fn` or its non-user-defined lifted lambdas so they emit after `xa_init_program`.
def xa_air_top_fn_p(fname, top_fn, funs):
    return (
        True
        if al_equal(fname, top_fn)
        else (
            (
                lambda pfx:
                    (
                        lambda pl:
                            (al_bool((al_len(fname) >= pl)) and al_equal(al_sub(fname, 0, pl), pfx))
                    )(al_len(pfx))
            )(("__air_lam_" + (top_fn + "_")))
            if (xa_sb_get(fname, funs) is None)
            else None
        )
    )

# Partition lowered AIR functions into `(non-top . top)` lists so top-level init code sits past `xa_init_program`.
def xa_air_split_top_fn(funcs, top_fn, funs, non_acc, top_acc):
    if (funcs is None):
        return cons(reverse(non_acc), reverse(top_acc))
    else:
        afn = head(funcs)
        if al_truthy(xa_air_top_fn_p(xa_air_fn_name(afn), top_fn, funs)):
            return xa_air_split_top_fn(tail(funcs), top_fn, funs, non_acc, cons(afn, top_acc))
        else:
            return xa_air_split_top_fn(tail(funcs), top_fn, funs, cons(afn, non_acc), top_acc)

# Partition scanned user def records into `(non-top . top)` for fused parallel AIR compilation.
def xa_air_split_top_defs(defs, top_fn, non_acc, top_acc):
    if (defs is None):
        return cons(reverse(non_acc), reverse(top_acc))
    else:
        d = head(defs)
        if al_equal(nth(0, d), top_fn):
            return xa_air_split_top_defs(tail(defs), top_fn, non_acc, cons(d, top_acc))
        else:
            return xa_air_split_top_defs(tail(defs), top_fn, cons(d, non_acc), top_acc)

# Compile separated top-init AIR functions to peepholed x86-64 IR while accumulating their interned constants in `cmod`.
def xa_air_compile_top_irs(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, acc):
    if (funcs is None):
        return cons(cmod, reverse(acc))
    else:
        res = xa_be_x64_compile_fn_opts(
            head(funcs),
            fn_lbl_map,
            data_map,
            cmod,
            fast_ra_p,
            al_bool((not (xa_cmod_sandbox_p(cmod) is None)))
        )
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_cmod = nth(1, payload)
            return xa_air_compile_top_irs(tail(funcs), fn_lbl_map, data_map, xa_cmod_upd(new_cmod, _code, None), fast_ra_p, cons(xa_peephole_for_mod(ir_list, new_cmod), acc))

# Stream a list of compiled x86-64 IR functions into the ELF stream state `sst`.
def xa_air_stream_irs(irs, sst):
    if (irs is None):
        return sst
    else:
        return xa_air_stream_irs(tail(irs), xa_stream_add_fn_ir(head(irs), 4194304, sst))

# Merge a fused worker chunk's interned symbols, strings, bigints, quotes, and cold/data items into `mod`.
def xa_air_merge_chunk_cmod(cres, mod):
    csyms = nth(6, cres)
    cstrs = nth(7, cres)
    cbigs = nth(8, cres)
    return xa_cmod_upd(
        mod,
        _code,
        None,
        _cold,
        xa_append_fast(nth(5, cres), xa_cmod_xcmcold(mod)),
        _id,
        (xa_cmod_xcmid(mod) + 10000000),
        _syms,
        xa_par_merge_intern_map(csyms, xa_cmod_xcmsyms(mod)),
        _symord,
        xa_append_fast(csyms, xa_cmod_xcmsymord(mod)),
        _strs,
        xa_par_merge_intern_map(cstrs, xa_cmod_xcmstrs(mod)),
        _strord,
        xa_append_fast(cstrs, xa_cmod_xcmstrord(mod)),
        _bigs,
        xa_par_merge_intern_map(cbigs, xa_cmod_xcmbigs(mod)),
        _bigord,
        xa_append_fast(cbigs, xa_cmod_xcmbigord(mod)),
        _quos,
        xa_append_fast(nth(9, cres), xa_cmod_xcmquos(mod)),
        _data,
        xa_append_fast(nth(10, cres), xa_cmod_xcmdata(mod))
    )

# Append a compiled worker chunk's aligned machine bytes and shifted symbol definitions onto `sst`.
def xa_air_append_chunk_code(cres, vbase, sst):
    pos0 = head(sst)
    pad0 = xa_align16_pad(pos0)
    pos0a = al_wrap((pos0 + pad0))
    acc0a = xa_push_nops(pad0, nth(2, sst))
    cpos = nth(0, cres)
    plen = nth(1, cres)
    pvec = nth(2, cres)
    rels = nth(3, cres)
    sdefs = nth(4, cres)
    cvbase = al_wrap((vbase + pos0a))
    gtbl1 = xa_par_shift_defs(sdefs, cvbase, nth(1, sst))
    acc1 = (acc0a if al_num_eq(plen, 0) else cons([pvec, plen, rels, cvbase], acc0a))
    return [al_wrap((pos0a + cpos)), gtbl1, acc1]

# Compile forms through the AIR AArch64 backend with full flags plus `--profile`, `--check-contracts`, and `--trace`.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_elf_full_prof(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn):
    return xa_be_a64_build_elf_from_air_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn)

# Compile forms through the AIR AArch64 backend into an AArch64 ELF64 binary with full option flags.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_elf_full(forms, caps_str, shk, pure, o2):
    return xa_be_a64_build_elf_from_air(forms, caps_str, shk, pure, o2)

# Compile forms through the AIR AArch64 backend into a packed AArch64 ELF64 binary.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_elf_packed(forms):
    return xa_be_a64_compile_elf_packed(forms)

# Compile forms at `-O2` through the AIR AArch64 backend into a packed shaken AArch64 ELF64 binary.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_elf_o2(forms):
    return xa_compile_air_a64_to_elf_full(forms, "all", True, True, True)

# Compile forms through the AIR AArch64 backend and serialize the ELF64 binary to hex.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_elf(forms):
    packed = xa_compile_air_a64_to_elf_packed(forms)
    return xa_chunks_to_hex_loop(tail(packed), None)

# Emit an 8-byte-aligned tagged static heap string object (header tag 16) for M4b runtime diagnostic messages.
def xa_air_m4b_data_tstr(lbl, sval, acc):
    slen = al_len(sval)
    rawlen = (17 + slen)
    pad8 = xa_align8_pad(rawlen)
    aligned = (rawlen + pad8)
    hdr = ((aligned * 256) + 16)
    zpad = (1 + pad8)
    return xa_asm(acc, align8(), label(lbl), quad_data(hdr), quad_data(slen), ascii(sval), zero_bytes(zpad))

# Emit static builtin closure objects (`rt_clo_*`) referenced by the program or runtime in M4b `.data`.
def xa_air_m4b_data_bclos(refs, tbl, acc):
    if (refs is None):
        return acc
    else:
        clbl = head(refs)
        hit = xa_sb_get(clbl, tbl)
        if (hit is None):
            return xa_air_m4b_data_bclos(tail(refs), tbl, acc)
        else:
            spec = tail(hit)
            flbl = nth(0, spec)
            arity = nth(1, spec)
            return xa_air_m4b_data_bclos(tail(refs), tbl, xa_rt_data_bclo(clbl, flbl, arity, acc))

# Emit a labeled zero-initialized byte block of size `n` in M4b `.data`.
def xa_air_m4b_data_z(lbl, n, acc):
    return xa_asm(acc, label(lbl), zero_bytes(n))

# Emit all mutable runtime global scalars, spinlocks, actor/pool/networking state, and CLI option slots for M4b.
def xa_air_m4b_rt_data_scalars(acc):
    __th_1 = acc
    __th_2 = xa_rt_data_q("rt_cli_argc", 0, __th_1)
    __th_3 = xa_rt_data_q("rt_cli_argv", 0, __th_2)
    __th_4 = xa_rt_data_q("rt_cli_envp", 0, __th_3)
    __th_5 = xa_rt_data_q("rt_main_stk_limit", 0, __th_4)
    __th_6 = xa_rt_data_q("rt_const_frozen", 0, __th_5)
    __th_7 = xa_rt_data_q("rt_perm_lock", 0, __th_6)
    __th_8 = xa_rt_data_q("rt_perm_ptr", 0, __th_7)
    __th_9 = xa_rt_data_q("rt_perm_end", 0, __th_8)
    __th_10 = xa_rt_data_q("rt_sym_lock", 0, __th_9)
    __th_11 = xa_rt_data_q("rt_hash_seed", 0, __th_10)
    __th_12 = xa_rt_data_q("rt_semi_size", 33554432, __th_11)
    __th_13 = xa_rt_data_q("rt_multicore_active", 0, __th_12)
    __th_14 = xa_rt_data_q("rt_weak_swept", 0, __th_13)
    __th_15 = xa_rt_data_q("rt_node_id", 0, __th_14)
    __th_16 = xa_rt_data_q("rt_next_local_id", 2, __th_15)
    __th_17 = xa_rt_data_q("rt_actor_lock", 0, __th_16)
    __th_18 = xa_rt_data_q("rt_mon_fl_lock", 0, __th_17)
    __th_19 = xa_rt_data_q("rt_mon_freelist", 0, __th_18)
    __th_20 = xa_rt_data_q("rt_msg_slab_lock", 0, __th_19)
    __th_21 = xa_rt_data_q("rt_msg_slab_head", 0, __th_20)
    __th_22 = xa_rt_data_q("rt_msg_slab_cnt", 0, __th_21)
    __th_23 = xa_rt_data_q("rt_xf_blk_lock", 0, __th_22)
    __th_24 = xa_air_m4b_data_z("rt_xf_blk_head", 40, __th_23)
    __th_25 = xa_air_m4b_data_z("rt_xf_blk_cnt", 40, __th_24)
    __th_26 = xa_rt_data_q("rt_dead_thr_lock", 0, __th_25)
    __th_27 = xa_rt_data_q("rt_dead_thr_head", 0, __th_26)
    __th_28 = xa_rt_data_q("rt_pool_lock", 0, __th_27)
    __th_29 = xa_rt_data_q("rt_pool_inited", 0, __th_28)
    __th_30 = xa_rt_data_q("rt_pool_nworkers", 0, __th_29)
    __th_31 = xa_rt_data_q("rt_pool_wake_seq", 0, __th_30)
    __th_32 = xa_rt_data_q("rt_pool_l0_lock", 0, __th_31)
    __th_33 = xa_rt_data_q("rt_pool_l0_job", 0, __th_32)
    __th_34 = xa_rt_data_q("rt_pool_l0_gen", 0, __th_33)
    __th_35 = xa_rt_data_q("rt_pool_l0_done", 0, __th_34)
    __th_36 = xa_rt_data_q("rt_pool_l0_scratch", 0, __th_35)
    __th_37 = xa_rt_data_q("rt_pool_l1_lock", 0, __th_36)
    __th_38 = xa_rt_data_q("rt_pool_l1_job", 0, __th_37)
    __th_39 = xa_rt_data_q("rt_pool_l1_done", 0, __th_38)
    __th_40 = xa_rt_data_q("rt_pool_l1_helpers", 0, __th_39)
    __th_41 = xa_rt_data_q("rt_pool_fut_lock", 0, __th_40)
    __th_42 = xa_rt_data_q("rt_pool_fut_ring", 0, __th_41)
    __th_43 = xa_rt_data_q("rt_pool_fut_head", 0, __th_42)
    __th_44 = xa_rt_data_q("rt_pool_fut_tail", 0, __th_43)
    __th_45 = xa_rt_data_q("rt_peer_lock", 0, __th_44)
    __th_46 = xa_rt_data_q("rt_listen_fd", -1, __th_45)
    __th_47 = xa_rt_data_q("rt_listen_port", 0, __th_46)
    __th_48 = xa_rt_data_q("rt_tcp_conn_cnt", 0, __th_47)
    __th_49 = xa_rt_data_q("rt_remote_pend", 0, __th_48)
    __th_50 = xa_rt_data_q("rt_cpend_next", 0, __th_49)
    __th_51 = xa_rt_data_q("rt_hs_next", 0, __th_50)
    __th_52 = xa_rt_data_q("rt_ux_fd_lock", 0, __th_51)
    __th_53 = xa_rt_data_q("rt_ux_fd_generation", 0, __th_52)
    __th_54 = xa_rt_data_q("rt_shm_generation", 0, __th_53)
    __th_55 = xa_rt_data_q("rt_proc_lock", 0, __th_54)
    __th_56 = xa_rt_data_q("rt_proc_generation", 0, __th_55)
    __th_57 = xa_rt_data_q("rt_rl_stdin_poison", 0, __th_56)
    __th_58 = xa_rt_data_q("rt_opt_sbworker", 0, __th_57)
    __th_59 = xa_rt_data_q("m4b_opt_call_cstr", 0, __th_58)
    __th_60 = xa_rt_data_q("m4b_opt_out_cstr", 0, __th_59)
    __th_61 = xa_rt_data_q("m4b_opt_outelf_cstr", 0, __th_60)
    __th_62 = xa_rt_data_q("m4b_opt_outelfhex_cstr", 0, __th_61)
    __th_63 = xa_rt_data_q("m4b_opt_jit_cstr", 0, __th_62)
    __th_64 = xa_rt_data_q("m4b_opt_bench", 0, __th_63)
    __th_65 = xa_rt_data_q("m4b_opt_gcstats", 0, __th_64)
    __th_66 = xa_rt_data_q("m4b_opt_raw", 0, __th_65)
    __th_67 = xa_rt_data_q("m4b_opt_fmtprog", 0, __th_66)
    __th_68 = xa_rt_data_q("m4b_opt_profile", 0, __th_67)
    __th_69 = xa_rt_data_q("m4b_opt_profjson", 0, __th_68)
    __th_70 = xa_rt_data_q("m4b_opt_compd", 0, __th_69)
    __th_71 = xa_rt_data_q("m4b_opt_rinit", 0, __th_70)
    __th_72 = xa_rt_data_q("m4b_opt_rstep", 0, __th_71)
    __th_73 = xa_rt_data_q("m4b_opt_rreply", 0, __th_72)
    __th_74 = xa_rt_data_q("m4b_opt_tsep", 0, __th_73)
    __th_75 = xa_rt_data_q("m4b_opt_sfile", 0, __th_74)
    __th_76 = xa_rt_data_q("rt_has_avx2_fma", 0, __th_75)
    __th_77 = xa_rt_data_q("rt_has_sha_ni", 0, __th_76)
    __th_78 = xa_rt_data_q("rt_has_sse42", 0, __th_77)
    __th_79 = xa_rt_data_q("rt_nur_rsv_base", 0, __th_78)
    return xa_rt_data_q("rt_nur_rsv_end", 0, __th_79)

# Pack byte-addressed CLI C strings without inter-string padding; tagged diagnostics still self-align.
def xa_air_m4b_rt_data_cstrs(acc):
    __th_1 = acc
    __th_2 = xa_rt_data_packed_cstr("m4b_str_t_raw", "t", __th_1)
    __th_3 = xa_rt_data_packed_cstr("m4b_str_ok_raw", "ok", __th_2)
    __th_4 = xa_rt_data_packed_cstr("m4b_str_err_raw", "err", __th_3)
    __th_5 = xa_rt_data_packed_cstr("m4b_cstr_xa_cli_main", "xa-cli-main", __th_4)
    __th_6 = xa_rt_data_packed_cstr(
        "m4b_msg_init_oom",
        "Out of memory: cannot map the GC heap (try a smaller --gc-size)\n",
        __th_5
    )
    __th_7 = xa_rt_data_packed_cstr("m4b_fl_dashdash", "--", __th_6)
    __th_8 = xa_rt_data_packed_cstr("m4b_fl_gcsize", "--gc-size", __th_7)
    __th_9 = xa_rt_data_packed_cstr("m4b_fl_gcthresh", "--gc-thresh", __th_8)
    __th_10 = xa_rt_data_packed_cstr("m4b_fl_gcs", "-s", __th_9)
    __th_11 = xa_rt_data_packed_cstr("m4b_fl_sbworker", "--sandbox-worker", __th_10)
    __th_12 = xa_rt_data_packed_cstr("m4b_fl_call", "--call", __th_11)
    __th_13 = xa_rt_data_packed_cstr("m4b_fl_arg", "--arg", __th_12)
    __th_14 = xa_rt_data_packed_cstr("m4b_fl_intarg", "--int-arg", __th_13)
    __th_15 = xa_rt_data_packed_cstr("m4b_fl_args", "--args", __th_14)
    __th_16 = xa_rt_data_packed_cstr("m4b_fl_filearg", "--file-arg", __th_15)
    __th_17 = xa_rt_data_packed_cstr("m4b_fl_filearg2", "--file-arg2", __th_16)
    __th_18 = xa_rt_data_packed_cstr("m4b_fl_alnfilearg", "--aln-file-arg", __th_17)
    __th_19 = xa_rt_data_packed_cstr("m4b_fl_alnmanifest", "--aln-manifest", __th_18)
    __th_20 = xa_rt_data_packed_cstr("m4b_fl_out", "--out", __th_19)
    __th_21 = xa_rt_data_packed_cstr("m4b_fl_outelf", "--out-elf", __th_20)
    __th_22 = xa_rt_data_packed_cstr("m4b_fl_outelfhex", "--out-elf-hex", __th_21)
    __th_23 = xa_rt_data_packed_cstr("m4b_fl_jitaln", "--jit-aln", __th_22)
    __th_24 = xa_rt_data_packed_cstr("m4b_fl_bench", "--bench", __th_23)
    __th_25 = xa_rt_data_packed_cstr("m4b_fl_gcstats", "--gc-stats", __th_24)
    __th_26 = xa_rt_data_packed_cstr("m4b_fl_raw", "--raw", __th_25)
    __th_27 = xa_rt_data_packed_cstr("m4b_fl_fmtprog", "--format-program", __th_26)
    __th_28 = xa_rt_data_packed_cstr("m4b_fl_profile", "--profile", __th_27)
    __th_29 = xa_rt_data_packed_cstr("m4b_fl_profjson", "--profile-json", __th_28)
    __th_30 = xa_rt_data_packed_cstr("m4b_fl_compd", "--compile-daemon", __th_29)
    __th_31 = xa_rt_data_packed_cstr("m4b_fl_rinit", "--repl-init", __th_30)
    __th_32 = xa_rt_data_packed_cstr("m4b_fl_rstep", "--repl-step", __th_31)
    __th_33 = xa_rt_data_packed_cstr("m4b_fl_rreply", "--repl-reply", __th_32)
    __th_34 = xa_rt_data_packed_cstr("m4b_fl_tsep", "--turn-sep", __th_33)
    __th_35 = xa_rt_data_packed_cstr("m4b_fl_sfile", "--script-file", __th_34)
    __th_36 = xa_rt_data_packed_cstr("m4b_env_no_shani", "ALIEN_NO_SHA_NI=", __th_35)
    __th_37 = xa_air_m4b_data_tstr("m4b_msg_bad_try", "xa-try expects a 0-arg function\n", __th_36)
    __th_38 = xa_air_m4b_data_tstr("m4b_msg_sb_try", "xa-try is not available inside a sandbox", __th_37)
    __th_39 = xa_air_m4b_data_tstr("m4b_msg_bad_ret", "return-val outside catch-return\n", __th_38)
    __th_40 = xa_air_m4b_data_tstr("m4b_msg_bad_call", "Unknown exported function\n", __th_39)
    __th_41 = xa_air_m4b_data_tstr("m4b_msg_bad_cli", "Invalid CLI option\n", __th_40)
    __th_42 = xa_air_m4b_data_tstr("m4b_msg_nl", "\n", __th_41)
    __th_43 = xa_air_m4b_data_tstr("m4b_msg_dot", ".", __th_42)
    __th_44 = xa_air_m4b_data_tstr("m4b_msg_bench_pfx", "BENCH_MS=", __th_43)
    __th_45 = xa_air_m4b_data_tstr("m4b_msg_gc_pfx", "GC_COLLECTIONS=", __th_44)
    __th_46 = xa_air_m4b_data_tstr("m4b_msg_gc_peak", " PEAK_LIVE=", __th_45)
    __th_47 = xa_air_m4b_data_tstr("m4b_msg_gc_alloc", " ALLOC_BYTES=", __th_46)
    __th_48 = xa_air_m4b_data_tstr("m4b_msg_gc_minor", " MINOR=", __th_47)
    __th_49 = xa_air_m4b_data_tstr("m4b_msg_gc_major", " MAJOR=", __th_48)
    return xa_air_m4b_data_tstr("m4b_msg_gc_wswept", " WEAK_SWEPT=", __th_49)

# Emit NUL-terminated symbol-name C-strings (`rt_js_<idx>`) for the M4b W^X JIT symbol table.
def xa_air_m4b_rt_jsym_strs(syms, idx, acc):
    if (syms is None):
        return acc
    else:
        return xa_air_m4b_rt_jsym_strs(tail(syms), (idx + 1), xa_rt_data_cstr(("rt_js_" + str(idx)), head(syms), acc))

# Emit `(name-ptr, symbol-addr)` entries terminated by `(0, 0)` for `rt_jit_symtab`.
def xa_air_m4b_rt_jsym_ents(syms, idx, acc):
    if (syms is None):
        return xa_asm(acc, quad_data(0), quad_data(0))
    else:
        lbl = ("rt_js_" + str(idx))
        return xa_asm(acc, quad_label(lbl), quad_label(head(syms)), xa_air_m4b_rt_jsym_ents(tail(syms), (idx + 1)))

# Emit the `rt_jit_symtab` lookup table: an `__xa_arch_x64_air` sentinel entry (routing `xa-jit-compile` to the
# AIR x86-64 JIT) then `(name-ptr, addr)` entries for every linkable M4b runtime symbol.
def xa_air_m4b_rt_symtab_onto(jit_syms, acc):
    if (jit_syms is None):
        return xa_asm(acc, label("rt_jit_symtab"), quad_data(0), quad_data(0))
    else:
        acc1 = xa_asm(acc, label("rt_js_arch"), ascii("__xa_arch_x64_air"), zero_bytes(1), align8())
        __th_1 = acc1
        __th_2 = xa_air_m4b_rt_jsym_strs(jit_syms, 0, __th_1)
        __th_3 = xa_asm_lbl("rt_jit_symtab", __th_2)
        __th_4 = xa_op1("quad-label", "rt_js_arch", __th_3)
        __th_5 = xa_op1("quad-data", 1, __th_4)
        return xa_air_m4b_rt_jsym_ents(jit_syms, 0, __th_5)

# Emit a bare label pseudo-instruction `(0 nm)` onto an IR accumulator (pipeline helper).
def xa_asm_lbl(nm, acc):
    return cons([0, nm], acc)

# Record all string-named label definitions from an IR data list into an assembler label table.
def xa_air_m4b_collect_data_lbls(xs, tbl):
    if (xs is None):
        return tbl
    else:
        f = head(xs)
        if (pairp(f) and al_equal(head(f), 0) and stringp(nth(1, f))):
            return xa_air_m4b_collect_data_lbls(tail(xs), xa_lbl_put(nth(1, f), True, tbl))
        else:
            return xa_air_m4b_collect_data_lbls(tail(xs), tbl)

# Assemble the complete M4b runtime `.data` section: GC root ranges, hash buckets, scalars, strings, builtin closures, and JIT symtab.
def xa_air_m4b_rt_data_opts(bclo_refs, jit_syms):
    __th_1 = xa_asm(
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
        xa_rt_act_emit_u32s_onto([66051, 67438087, 134810123, 202182159]),
        label("m4b_shani_k32"),
        xa_rt_act_emit_u32s_onto(xa_rt_act_sha_k_list()),
        align8()
    )
    __th_2 = xa_air_m4b_rt_data_scalars(__th_1)
    __th_3 = xa_air_m4b_rt_data_cstrs(__th_2)
    __th_4 = xa_air_m4b_data_bclos(bclo_refs, xa_air_rt_bclo_table(), __th_3)
    __th_5 = xa_air_m4b_rt_symtab_onto(jit_syms, __th_4)
    return reverse(__th_5)

# Emit the PAL-only `.data` globals (tracked perm slabs, --lib lifecycle and library-thread state, pool worker
# handle table, init error buffer) appended only to relocatable x86-64-linux objects: static zero-libc ELF binaries
# never reference them, and the 8 KiB Darwin futex table is never needed on Linux.
def xa_air_m4b_rt_data_pal():
    return reverse(
        (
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
                                                                                                                        xa_air_m4b_data_z("rt_lib_init_errbuf", 256, __th_14)
                                                                                                                )(xa_air_m4b_data_z("rt_lib_pool_thr", 128, __th_13))
                                                                                                        )(xa_rt_data_q("rt_has_fsgsbase", 0, __th_12))
                                                                                                )(xa_rt_data_q("rt_lib_orphan_msgs", 0, __th_11))
                                                                                        )(xa_rt_data_q("rt_pool_stop", 0, __th_10))
                                                                                )(xa_rt_data_q("rt_lib_stopping", 0, __th_9))
                                                                        )(xa_rt_data_q("rt_lib_thr_live", 0, __th_8))
                                                                )(xa_rt_data_q("rt_lib_tc_key", 0, __th_7))
                                                        )(xa_rt_data_q("rt_lib_tc_count", 0, __th_6))
                                                )(xa_rt_data_q("rt_lib_init_owner", 0, __th_5))
                                        )(xa_rt_data_q("rt_lib_err_active", 0, __th_4))
                                )(xa_rt_data_q("rt_lib_init_state", 0, __th_3))
                        )(xa_rt_data_q("rt_lib_lifecycle_lock", 0, __th_2))
                )(xa_rt_data_q("rt_perm_chunk_head", 0, __th_1))
        )(xa_asm(None, align8()))
    )

# PAL-only `.data` globals of a relocatable x86-64 object for target descriptor td: xa-air-m4b-rt-data-pal plus, on
# Windows, the 8 KiB rt_pal_futex_table that holds all Win32 PAL state (SRW locks, condition variables, fd table).
def xa_air_m4b_rt_data_pal_for(td):
    if ((not (td is None)) and al_truthy(xa_air_rt_target_windows_p(td))):
        return xa_append_fast(
            xa_air_m4b_rt_data_pal(),
            reverse(xa_air_m4b_data_z("rt_pal_futex_table", 8192, xa_asm(None, align8())))
        )
    else:
        return xa_air_m4b_rt_data_pal()

# Set up the native thread/heap and find xa-cli-main in the finished export table.
def xa_air_m4b_tramp_start_prefix_ir(acc):
    return xa_asm(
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

# Call the custom CLI and preserve its exit status, profiling and GC-stat epilogue.
def xa_air_m4b_tramp_start_custom_ir(acc):
    return xa_asm(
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

# Validate generic runtime flags and dispatch --call, --jit-aln, the REPL or compile daemon.
def xa_air_m4b_tramp_start_generic_ir(acc):
    return xa_asm(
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

# Terminate with the selected status, or report startup heap mapping failure.
def xa_air_m4b_tramp_start_exit_ir(acc):
    return xa_asm(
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

# Emit M4b low-level startup/CLI helpers (`m4b_detect_cpu_features`, `m4b_cstr_eq/len`, `m4b_write_u64`, `m4b_print_gc_stats`, `--` parser).
def xa_air_m4b_tramp_cli_helpers_ir(acc):
    return xa_asm(
        acc,
        label("m4b_detect_cpu_features"),
        call("m4b_detect_sse42"),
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

# Emit `m4b_run_cli_call` parsing `--call`, `--arg`, `--int-arg`, `--args`, `--file-arg`, `--jit-aln`, `--bench`, `--out*`, and invoking exports.
def xa_air_m4b_tramp_cli_call_ir(acc):
    return xa_asm(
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

# Emit M4b `rt_gc_entry`, `rt_call_clo`, and `rt_call_clo_vec` with optional tc-r15 2-root GC mode.
def xa_air_m4b_tramp_clo_ir_opts(acc, tc_r15_p):
    acc1 = (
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
        if al_truthy(tc_r15_p)
        else xa_asm(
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
    )
    return xa_asm(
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

# Emit default SysV M4b `rt_gc_entry`, `rt_call_clo`, and `rt_call_clo_vec` trampolines.
def xa_air_m4b_tramp_clo_ir(acc):
    return xa_air_m4b_tramp_clo_ir_opts(acc, None)

# Emit M4b structured unwind and error-trapping trampolines: `rt_catch_barrier`, `rt_unwind_return`, and `rt_b_xa_try`.
def xa_air_m4b_tramp_try_unwind_ir(acc):
    return xa_air_m4b_tramp_try_unwind_ir_opts(acc, None)

# Argument-order adapter of xa-air-m4b-tramp-try-unwind-ir-opts for `->>` pipelines.
def xa_air_m4b_tramp_try_unwind_ir_opts_acc(ffi_p, acc):
    return xa_air_m4b_tramp_try_unwind_ir_opts(acc, ffi_p)

# Emit the M4b unwind and try trampolines. ffi-p (relocatable objects with C FFI or --lib) also saves TC[70064]
# (ffi-cleanup-top) at try entry and, when the try catches a trap, unwinds the c-str buffers marshaled inside the
# thunk back to that saved top (static builds never marshal C strings and keep the plain trampoline).
def xa_air_m4b_tramp_try_unwind_ir_opts(acc, ffi_p):
    __th_1 = acc
    __th_2 = xa_air_m4b_tramp_try_ir_a(__th_1)
    __th_3 = xa_air_m4b_tramp_try_ffi_save(ffi_p, __th_2)
    __th_4 = xa_air_m4b_tramp_try_ir_b(__th_3)
    __th_5 = xa_air_m4b_tramp_try_ffi_unwind(ffi_p, __th_4)
    return xa_air_m4b_tramp_try_ir_c(__th_5)

# Try trampoline segment A: rt_catch_barrier, rt_bad_ret, rt_unwind_return, and rt_b_xa_try entry through the
# TC state saves into its frame.
def xa_air_m4b_tramp_try_ir_a(acc):
    return xa_asm(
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

# Save TC[70064] (ffi-cleanup-top) into the free try-frame slot [rbp-224] when ffi-p.
def xa_air_m4b_tramp_try_ffi_save(ffi_p, acc):
    if al_truthy(ffi_p):
        return xa_asm(acc, mov_rgs(8, 70064), mov_mr(5, -224, 8))
    else:
        return acc

# Try trampoline segment B: catch barrier and handler install, thunk call, normal-return restore, and the
# rt_try_catch TC restore.
def xa_air_m4b_tramp_try_ir_b(acc):
    return xa_asm(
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

# On a caught trap, unwind the c-str cleanup list back to the top saved at try entry when ffi-p.
def xa_air_m4b_tramp_try_ffi_unwind(ffi_p, acc):
    if al_truthy(ffi_p):
        return xa_asm(
            acc,
            mov_rgs(0, 70064),
            mov_rm(7, 5, -224),
            cmp_rr(0, 7),
            jcc("e", ".Lm4b_try_noffi"),
            call("rt_ffi_cleanup_unwind"),
            label(".Lm4b_try_noffi")
        )
    else:
        return acc

# Try trampoline segment C: arena unwind, result vector build, epilogue, and the error entry stubs.
def xa_air_m4b_tramp_try_ir_c(acc):
    return xa_asm(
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

# Drop the first n elements of list xs (tail-recursive).
def xa_air_m4b_drop_n(n, xs):
    if ((n <= 0) or (xs is None)):
        return xs
    else:
        return xa_air_m4b_drop_n((n - 1), tail(xs))

# Patch forward numeric M4b try/unwind IR for tc-r15: push 15 (18 15) becomes push-i 7 (20 7); r15 save/reload is dropped.
# The 14-instruction realigned arena-unwind call of rt_unwind_return (push rdi; push r9; ...; pop rdi) becomes a call
# to rt_m4b_ur_arena_r15, an rbp-framed helper whose Win64 SEH record can describe its dynamic stack alignment.
def xa_air_m4b_patch_r15_try_loop(ir, acc):
    if (ir is None):
        return reverse(acc)
    else:
        ins = head(ir)
        if al_equal(ins, [18, 15]):
            return xa_air_m4b_patch_r15_try_loop(tail(ir), cons([20, 7], acc))
        elif (al_equal(ins, [18, 7]) and
            pairp(tail(ir)) and
            al_equal(head(tail(ir)), [18, 9]) and
            al_equal(nth(8, ir), [9, "rt_arena_unwind_to"]) and
            al_equal(nth(13, ir), [19, 7])):
            return xa_air_m4b_patch_r15_try_loop(xa_air_m4b_drop_n(14, ir), cons([9, "rt_m4b_ur_arena_r15"], acc))
        elif (al_equal(ins, [71, 392, 15]) or al_equal(ins, [2, 15, 5, -32])):
            return xa_air_m4b_patch_r15_try_loop(tail(ir), acc)
        else:
            return xa_air_m4b_patch_r15_try_loop(tail(ir), cons(ins, acc))

# Emit M4b try/unwind trampolines with optional tc-r15 2-root mode (preserving exact stack frame offsets); ffi-p
# selects the try trampoline that also unwinds c-str FFI buffers (see xa-air-m4b-tramp-try-unwind-ir-opts).
def xa_air_m4b_tramp_try_unwind_ir_td(acc, tc_r15_p, ffi_p):
    if al_truthy(tc_r15_p):
        return xa_asm(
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
    else:
        return xa_air_m4b_tramp_try_unwind_ir_opts(acc, ffi_p)

# Emit M4b concurrency and sandbox trampolines for target flags: x86-64 Android (android-p, tc-r15) gets a raw-mode
# `rt_jit_invoke_tramp` that tail-jumps to the entry with its arguments unpacked (the actor error hook runs through
# it, so a trapping actor unwinds to its catch point instead of exiting the process) and returns nil for every
# sandboxed (!jit) mode; Win64 and SysV keep xa-air-m4b-tramp-par-sb-ir-opts.
def xa_air_m4b_tramp_par_sb_ir_td(acc, tc_r15_p, android_p):
    if (al_truthy(tc_r15_p) and al_truthy(android_p)):
        return xa_asm(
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
    else:
        return xa_air_m4b_tramp_par_sb_ir_opts(acc, tc_r15_p)

# Emit M4b concurrency and sandbox trampolines with optional tc-r15 mode (no Linux syscall/arch_prctl or r15 clobber).
def xa_air_m4b_tramp_par_sb_ir_opts(acc, tc_r15_p):
    if al_truthy(tc_r15_p):
        return xa_asm(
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
    else:
        return xa_air_m4b_tramp_par_sb_ir(acc)

# Emit M4b concurrency and sandbox trampolines: `rt_clone_thread` (Linux `clone`), `rt_sb_longjmp`, and `rt_jit_invoke_tramp`.
def xa_air_m4b_tramp_par_sb_ir(acc):
    return xa_asm(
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

# Emit the SSE4.2 `rt_crc32c_hw` leaf, then the M4b x86-64 SHA-NI multi-block SHA-256 trampoline `rt_sha256_blocks_shani(rdi=st_u32x8, rsi=blk, rdx=nblocks)`.
# Frameless leaf: preserves all callee-saved registers and clobbers only rsi, rdx, r8, xmm0..xmm10.
def xa_air_m4b_tramp_shani_ir(acc):
    return xa_asm(
        xa_rt_crc32c_hw_onto(acc),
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

# Assemble the startup path, leaving out the generic dispatcher only for a proven custom CLI export.
def xa_air_m4b_trampoline_ir_opts(cli_main_p):
    a0 = xa_air_m4b_tramp_start_prefix_ir(None)
    a1 = xa_asm(a0, jcc("e", (".Lm4b_exit0" if al_truthy(cli_main_p) else ".Lm4b_nocli")))
    a2 = xa_air_m4b_tramp_start_custom_ir(a1)
    a3 = (a2 if al_truthy(cli_main_p) else xa_air_m4b_tramp_start_generic_ir(a2))
    a4 = xa_air_m4b_tramp_cli_helpers_ir(xa_air_m4b_tramp_start_exit_ir(a3))
    a5 = (a4 if al_truthy(cli_main_p) else xa_air_m4b_tramp_cli_call_ir(a4))
    return reverse(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (lambda __th_4: xa_air_m4b_tramp_shani_ir(__th_4))(xa_air_m4b_tramp_par_sb_ir(__th_3))
                        )(xa_air_m4b_tramp_try_unwind_ir(__th_2))
                )(xa_air_m4b_tramp_clo_ir(__th_1))
        )(a5)
    )

# General-purpose trampoline layout used by JIT hosts and by template/self-test tooling.
def xa_air_m4b_trampoline_ir():
    return xa_air_m4b_trampoline_ir_opts(None)

# Smallest cons-cell count shipped as a static image, below the 250..1,000-cell AST parts of 150-line functions.
def xa_qs_min_cells():
    return 128

# Whether images `imgs` (`(qid bytes ncells)`) total 64Ki+ cells, the compiler-sized case `xa-qs-prefault-ir` serves.
def xa_qs_prefault_p(imgs, n):
    if (imgs is None):
        return al_bool((n >= 65536))
    else:
        return xa_qs_prefault_p(tail(imgs), al_wrap((n + nth(2, head(imgs)))))

# True for the `__xa_vec_lit` / `__xa_map_lit` heads that make a quoted pair a vector or map literal.
def xa_qs_marker_p(hd):
    return (
        (
            (lambda s: (al_equal(s, "__xa_vec_lit") or al_equal(s, "__xa_map_lit")))(str(hd))
            if (not (hd is None))
            else None
        )
        if symbolp(hd)
        else None
    )

# Count the cons cells of the quoted data on the work stack `stk` while every atom has a static encoding (nil,
# numbers, strings, symbols); -1 at the first vector or map literal or other value.
def xa_qs_cells_loop(stk, n):
    if (stk is None):
        return n
    else:
        x = head(stk)
        rem = tail(stk)
        if (x is None):
            return xa_qs_cells_loop(rem, n)
        elif pairp(x):
            if al_truthy(xa_qs_marker_p(head(x))):
                return -1
            else:
                return xa_qs_cells_loop(cons(head(x), cons(tail(x), rem)), al_wrap((n + 1)))
        elif (numberp(x) or f64p(x) or stringp(x) or symbolp(x)):
            return xa_qs_cells_loop(rem, n)
        else:
            return -1

# True when quoted datum `qv` ships as a lazily fixed static image: an encodable pair of at least
# `xa-qs-min-cells` cells.
def xa_qs_static_p(qv):
    return (pairp(qv) and al_bool((xa_qs_cells_loop([qv], 0) >= xa_qs_min_cells())))

# `(slot-label . descriptor-label)` pairs for the static quotes one function compile added to the quote list `qs`
# (its entries in front of the pre-compile list `old`).
def xa_qs_new_lbls(qs, old, mod, acc):
    if ((qs is None) or al_eq(qs, old)):
        return acc
    else:
        ent = head(qs)
        return xa_qs_new_lbls(tail(qs), old, mod, (
            cons(cons(xa_obj_sym("xq_", head(ent), mod), xa_obj_sym("xqd_", head(ent), mod)), acc)
            if al_truthy(xa_qs_static_p(tail(ent)))
            else acc
        ))

# Descriptor label paired with static quote slot label `s` in `lbls`, else nil.
def xa_qs_lbl_desc(s, lbls):
    if (lbls is None):
        return None
    elif al_equal(s, head(head(lbls))):
        return tail(head(lbls))
    else:
        return xa_qs_lbl_desc(s, tail(lbls))

# Descriptor label of the first static quote slot among an instruction's operands `ops`, else nil.
def xa_qs_ins_desc(ops, lbls):
    if (not pairp(ops)):
        return None
    elif stringp(head(ops)):
        d = xa_qs_lbl_desc(head(ops), lbls)
        if (d is None):
            return xa_qs_ins_desc(tail(ops), lbls)
        else:
            return d
    else:
        return xa_qs_ins_desc(tail(ops), lbls)

# Rewrite one function's final IR so every instruction touching a static quote slot first runs
# `push rdi; lea rdi, [descriptor]; call xa_qs_chk; pop rdi`, which leaves the flags and all registers intact.
def xa_qs_rewrite_ir(ir, lbls, acc):
    if (ir is None):
        return reverse(acc)
    else:
        ins = head(ir)
        d = (xa_qs_ins_desc(tail(ins), lbls) if pairp(ins) else None)
        return xa_qs_rewrite_ir(tail(ir), lbls, cons(
            ins,
            (
                acc
                if (d is None)
                else cons([19, 7], cons([9, "xa_qs_chk"], cons([15, 7, d], cons([18, 7], acc))))
            )
        ))

# Shared source-table index for `lbl`, returning #(word nidx back st) with the field word `(index << 3) | tag`;
# `st` is #(mod src-map src-rev nsrc header-word).
def xa_qs_src_word(lbl, tag, nidx, back, st):
    hit = xa_sb_get_val(lbl, al_at(st, 1))
    if (hit is None):
        idx = al_at(st, 3)
        return [
            (al_wrap((idx << 3)) | tag),
            nidx,
            back,
            [
                al_at(st, 0),
                xa_sb_put(lbl, idx, al_at(st, 1)),
                cons(lbl, al_at(st, 2)),
                al_wrap((idx + 1)),
                al_at(st, 4)
            ]
        ]
    else:
        return [(al_wrap((hit << 3)) | tag), nidx, back, st]

# Encode one image field: a pair takes the next cell index (queued on `back`), nil and fixnums are literal words,
# and other atoms become source placeholders (interning symbols, strings and bignums exactly like
# `xa-init-preintern-qval`, and adding one eager quote per f64 atom). Returns #(word nidx back st).
def xa_qs_enc(x, nidx, back, st):
    if (x is None):
        return [7, nidx, back, st]
    elif pairp(x):
        return [al_wrap((al_wrap((nidx * 24)) + 1)), al_wrap((nidx + 1)), cons(x, back), st]
    elif f64p(x):
        pr = xa_cmod_add_quote(x, al_at(st, 0))
        return xa_qs_src_word(xa_obj_sym("xq_", head(pr), tail(pr)), 2, nidx, back, map_put(st, 0, tail(pr)))
    elif numberp(x):
        if al_truthy(xa_fixnum_fits(x)):
            return [(x * 8), nidx, back, st]
        else:
            pr = xa_cmod_intern_big(str(x), al_at(st, 0))
            return xa_qs_src_word(xa_obj_sym("xbig_", head(pr), tail(pr)), 2, nidx, back, map_put(st, 0, tail(pr)))
    elif stringp(x):
        if al_num_eq(al_len(x), 0):
            return xa_qs_src_word("rt_val_empty_str", 2, nidx, back, st)
        else:
            pr = xa_cmod_intern_str(x, al_at(st, 0))
            return xa_qs_src_word(xa_obj_sym("xstr_", head(pr), tail(pr)), 4, nidx, back, map_put(st, 0, tail(pr)))
    else:
        low = string_downcase(str(x))
        if al_equal(low, "t"):
            return xa_qs_src_word("rt_val_t", 2, nidx, back, st)
        else:
            pr = xa_cmod_intern_sym(low, al_at(st, 0))
            return xa_qs_src_word(xa_obj_sym("xsym_", head(pr), tail(pr)), 2, nidx, back, map_put(st, 0, tail(pr)))

# Little-endian 8-byte image word for `w`; a tagged fixnum word may leave the fixnum range, so wide values are
# split into two's-complement 32-bit halves exactly like `xa-push-u64-raw`.
def xa_qs_word_bytes(w):
    if ((w >= -1152921504606846976) and (w <= 1152921504606846975)):
        return bytes_u64(w)
    else:
        lo = (w % 4294967296)
        hi = (al_div((w - lo), 4294967296) % 4294967296)
        return bytes_concat([bytes_u32(lo), bytes_u32(hi)])

# Emit image cells in index order from the FIFO `front` / `back` (back reversed) of queued pairs, returning
# #(reversed-8-byte-words next-cell-index st); each cell is the pair header word, its car and its cdr.
def xa_qs_img_loop(front, back, nidx, acc, st):
    if pairp(front):
        p = head(front)
        rc = xa_qs_enc(head(p), nidx, back, st)
        rd = xa_qs_enc(tail(p), al_at(rc, 1), al_at(rc, 2), al_at(rc, 3))
        st2 = al_at(rd, 3)
        return xa_qs_img_loop(tail(front), al_at(rd, 2), al_at(rd, 1), cons(xa_qs_word_bytes(al_at(rd, 0)), cons(xa_qs_word_bytes(al_at(rc, 0)), cons(al_at(st2, 4), acc))), st2)
    elif pairp(back):
        return xa_qs_img_loop(reverse(back), None, nidx, acc, st)
    else:
        return [acc, nidx, st]

# Encode every static quote of `sq` (`(qid . datum)` entries in emission order, root pair at cell 0), returning
# #(image-records st) with forward `(qid bytes ncells)` records.
def xa_qs_images_loop(sq, acc, st):
    if (sq is None):
        return [reverse(acc), st]
    else:
        ent = head(sq)
        r = xa_qs_img_loop([tail(ent)], None, 1, None, st)
        return xa_qs_images_loop(tail(sq), cons([head(ent), bytes_concat(reverse(al_at(r, 0))), al_at(r, 1)], acc), al_at(r, 2))

# Static quote entries of the emission-ordered quote list `rquos`, kept in order.
def xa_qs_static_quos(rquos, acc):
    if (rquos is None):
        return reverse(acc)
    elif al_truthy(xa_qs_static_p(tail(head(rquos)))):
        return xa_qs_static_quos(tail(rquos), cons(head(rquos), acc))
    else:
        return xa_qs_static_quos(tail(rquos), acc)

# True when quote id `qid` belongs to one of the static entries `sq`.
def xa_qs_qid_in_p(qid, sq):
    if (sq is None):
        return None
    elif al_equal(qid, head(head(sq))):
        return True
    else:
        return xa_qs_qid_in_p(qid, tail(sq))

# The emission-ordered quote list `rquos` without the static entries `sq`: the quotes `xa_init_program` builds.
def xa_qs_eager_quos(rquos, sq, acc):
    if (rquos is None):
        return reverse(acc)
    elif al_truthy(xa_qs_qid_in_p(head(head(rquos)), sq)):
        return xa_qs_eager_quos(tail(rquos), sq, acc)
    else:
        return xa_qs_eager_quos(tail(rquos), sq, cons(head(rquos), acc))

# Prepend the 8-aligned image records of `imgs` onto the reversed data accumulator `acc`.
def xa_qs_img_items(imgs, mod, acc):
    if (imgs is None):
        return acc
    else:
        im = head(imgs)
        return xa_qs_img_items(tail(imgs), mod, cons([48, nth(1, im)], cons([0, xa_obj_sym("xqi_", head(im), mod)], cons([50], acc))))

# Prepend one 40-byte descriptor per image (flag, spin lock, image address, cell count, quote slot address).
def xa_qs_desc_items(imgs, mod, acc):
    if (imgs is None):
        return acc
    else:
        qid = head(head(imgs))
        return xa_qs_desc_items(tail(imgs), mod, (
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
                                                        cons([47, xa_obj_sym("xq_", qid, mod)], __th_6)
                                                )(cons([46, nth(2, head(imgs))], __th_5))
                                        )(cons([47, xa_obj_sym("xqi_", qid, mod)], __th_4))
                                )(cons([46, 0], __th_3))
                        )(cons([46, 0], __th_2))
                )(cons([0, xa_obj_sym("xqd_", qid, mod)], __th_1))
        )(acc))

# Prepend the source table entries (labels in index order) onto `acc`.
def xa_qs_src_items(lbls, acc):
    if (lbls is None):
        return acc
    else:
        return xa_qs_src_items(tail(lbls), cons([47, head(lbls)], acc))

# User-data records of the static images (images, descriptors, source table) inside the `xa_qs_lo` / `xa_qs_hi`
# range the pre-COW helper write-faults, then the helper's state word `xa_qs_pf` (0 off, 1 armed, 2 started).
def xa_qs_data(imgs, srcs, mod):
    return reverse(
        (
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
                                                                        (lambda __th_9: cons([46, 0], __th_9))(cons([0, "xa_qs_pf"], __th_8))
                                                                )(cons([50], __th_7))
                                                        )(cons([0, "xa_qs_hi"], __th_6))
                                                )(xa_qs_src_items(srcs, __th_5))
                                        )(cons([0, "xa_qs_src"], __th_4))
                                )(xa_qs_desc_items(imgs, mod, __th_3))
                        )(cons([50], __th_2))
                )(xa_qs_img_items(imgs, mod, __th_1))
        )([[0, "xa_qs_lo"], [50]])
    )

# Append one field fix of `xa_qs_fix` for the word at `[rdx+off]` (rsi = image base, r8 = source table): tag 1
# relocates a cell pointer, tag 2 loads the source slot, tag 4 tags the source string address; other words stay.
def xa_qs_fix_field_ir(off, sfx, acc):
    la = (".Lxa_qs_fa" + sfx)
    lb = (".Lxa_qs_fb" + sfx)
    le = (".Lxa_qs_fe" + sfx)
    return xa_asm(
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

# Raw `xa_qs_chk` / `xa_qs_fix` routines (forward IR). `xa_qs_chk` (rdi = descriptor) returns at once when the
# descriptor flag is set; otherwise it takes the descriptor's spin lock, runs `xa_qs_fix` unless another thread
# already did, publishes the flag and unlocks, saving the flags and every register it touches; a slow path that finds
# the image pre-COW helper armed (`xa_qs_pf` 1) calls rt_w2s_qs_pf_kick, which starts it once (1 -> 2), keeping the
# thread's multiple-value marker (TC+224) the runtime call resets. `xa_qs_fix` fixes every car and cdr of the image,
# then stores the tagged root (image + 1) into the quote slot.
def xa_qs_routines_ir():
    pushfq = bytes_byte(156)
    popfq = bytes_byte(157)
    a0 = xa_asm(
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
        mov_rrip(0, "xa_qs_pf"),
        cmp_ri(0, 1),
        jcc("ne", ".Lxa_qs_retry"),
        push(7),
        mov_rgs(0, 224),
        push(0),
        lea_rip(7, "xa_qs_pf"),
        lea_rip(6, "xa_qs_lo"),
        lea_rip(2, "xa_qs_hi"),
        call("rt_w2s_qs_pf_kick"),
        pop(0),
        mov_gsr(224, 0),
        pop(7),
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
    )
    a1 = xa_qs_fix_field_ir(8, "d", xa_qs_fix_field_ir(0, "a", a0))
    return reverse(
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

# Startup IR run first in `xa_init_program` when static images total 64Ki+ cells (`xa-qs-prefault-p`): it calls
# rt_w2s_qs_prefault, which prefaults the nursery the small init program first allocates into and arms the image
# pre-COW helper (`xa_qs_pf`, started at once for a compile run) for the first `xa_qs_chk` slow path, neither for
# sandbox workers nor under ALIEN_NO_PREFAULT=1.
def xa_qs_prefault_ir():
    return reverse(
        xa_asm(
            None,
            lea_rip(7, "xa_qs_pf"),
            lea_rip(6, "xa_qs_lo"),
            lea_rip(2, "xa_qs_hi"),
            call("rt_w2s_qs_prefault")
        )
    )

# `xa-air-m4b-compile-init-program` for the par-fused M4b paths, whose workers rewrote every static quote slot load
# (`xa-qs-rewrite-ir`). Returns `((cmod . sst) . qs-data)`: static quotes are left out of `xa_init_program` (their
# atoms are interned and each f64 atom gets an eager quote), the startup prefault IR and the `xa_qs_*` routines are
# added, and `qs-data` holds the image records for `xa-air-m4b-user-data-qs`. Without static quotes the result is
# exactly the plain init program with nil data.
def xa_air_m4b_compile_init_program_qs(cmod, top_fn, sst):
    qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None)
    sq = xa_qs_static_quos(reverse(xa_cmod_xcmquos(qmod0)), None)
    if (sq is None):
        return cons(xa_air_m4b_init_program_core(qmod0, reverse(xa_cmod_xcmquos(qmod0)), top_fn, sst, None), None)
    else:
        st0 = [qmod0, {}, None, 0, bytes_u64(6152)]
        ir = xa_qs_images_loop(sq, None, st0)
        st1 = al_at(ir, 1)
        qmod1 = al_at(st1, 0)
        pre_ir = (xa_qs_prefault_ir() if al_truthy(xa_qs_prefault_p(al_at(ir, 0), 0)) else None)
        eager = xa_qs_eager_quos(reverse(xa_cmod_xcmquos(qmod1)), sq, None)
        ipr = xa_air_m4b_init_program_core(qmod1, eager, top_fn, sst, pre_ir)
        sst2 = xa_stream_add_ir(xa_qs_routines_ir(), 4194304, tail(ipr))
        return cons(cons(head(ipr), sst2), xa_qs_data(al_at(ir, 0), reverse(al_at(st1, 2)), qmod1))

# Build pooled AOT data, then append the separately laid-out static quote images when present.
def xa_air_m4b_user_data_qs(mod, qsd):
    data = xa_build_user_data_pooled(mod)
    if (qsd is None):
        return data
    else:
        return xa_append_fast(data, qsd)

# Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment.
def xa_air_m4b_compile_init_program(cmod, top_fn, sst):
    qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None)
    return xa_air_m4b_init_program_core(qmod0, reverse(xa_cmod_xcmquos(qmod0)), top_fn, sst, None)

# Init program body over the code-reset module `qmod0`, building the emission-ordered quotes `rquos`; the forward
# IR `pre-ir` runs right after the prologue, before symbol interning.
def xa_air_m4b_init_program_core(qmod0, rquos, top_fn, sst, pre_ir):
    initregs = [3, 14, 15]
    ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None)
    if (xa_list_len(rquos) >= 16):
        pi = xa_init_preintern_quotes(rquos, 0, 0, 0, None, qmod0)
        maxs = nth(0, pi)
        totw = nth(1, pi)
        wquos = nth(2, pi)
        smod2 = nth(3, pi)
        nslots0 = (3 + maxs)
        nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
        objpfx = xa_cmod_xcmobjpfx(smod2)
        pbuf0 = xa_asm(None, label("xa_init_program"))
        pbuf1 = xa_rt_pro_with(nslots, 0, pbuf0)
        pbuf2 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, xa_rev_prepend(pre_ir, pbuf1))
        pbuf3 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, pbuf2)
        sst1 = xa_stream_add_ir(xa_peephole_for_mod(reverse(pbuf3), smod2), 4194304, sst)
        sst2 = xa_init_stream_par_quotes(wquos, rquos, totw, 0, xa_cmod_o2_p(smod2), smod2, 4194304, sst1)
        fbuf = xa_asm(None, call("rt_freeze_const_globals"))
        topcode = (None if (xa_cmod_xcmtops(smod2) is None) else xa_asm(None, call(("xfn_" + top_fn))))
        tpr = xa_emit_init_topcode(topcode, True, smod2, fbuf)
        smod2b = tail(tpr)
        tbuf = xa_rt_epi_onto(head(tpr))
        sst3 = xa_stream_add_ir(xa_peephole_for_mod(reverse(tbuf), smod2b), 4194304, sst2)
        smod3 = xa_cmod_upd(smod2b, _code, None)
        return cons(smod3, sst3)
    else:
        rq = xa_init_quotes_loop(rquos, ctx0, qmod0)
        ctx2 = head(rq)
        qmod1 = tail(rq)
        quocode = reverse(xa_cmod_xcmcode(qmod1))
        smod2 = xa_cmod_upd(qmod1, _code, None)
        objpfx = xa_cmod_xcmobjpfx(smod2)
        nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2))
        nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
        buf = xa_asm(None, label("xa_init_program"))
        buf_2 = xa_rt_pro_with(nslots, 0, buf)
        buf_3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, xa_rev_prepend(pre_ir, buf_2))
        buf_4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_3)
        buf_5 = xa_rev_prepend(quocode, buf_4)
        buf_6 = xa_asm(buf_5, call("rt_freeze_const_globals"))
        topcode = (None if (xa_cmod_xcmtops(smod2) is None) else xa_asm(None, call(("xfn_" + top_fn))))
        tpr = xa_emit_init_topcode(topcode, True, smod2, buf_6)
        smod2b = tail(tpr)
        buf_7 = xa_rt_epi_onto(head(tpr))
        opt = xa_peephole_for_mod(reverse(buf_7), smod2b)
        sst2 = xa_stream_add_ir(opt, 4194304, sst)
        smod3 = xa_cmod_upd(smod2b, _code, None)
        return cons(smod3, sst2)

# Resolve referenced builtin closure labels (`rt_clo_*`) to their underlying runtime function names as tree-shaking roots.
def xa_air_m4b_bclo_target_fns(refs, tbl, acc):
    if (refs is None):
        return acc
    else:
        hit = xa_sb_get(head(refs), tbl)
        if (hit is None):
            return xa_air_m4b_bclo_target_fns(tail(refs), tbl, acc)
        else:
            return xa_air_m4b_bclo_target_fns(tail(refs), tbl, cons(nth(0, tail(hit)), acc))

# Deduplicate a concatenated list of builtin closure label names while preserving first-seen order.
def xa_air_m4b_merge_bclos_loop(xs, seen, acc):
    if (xs is None):
        return reverse(acc)
    else:
        x = head(xs)
        if (xa_sb_get(x, seen) is None):
            return xa_air_m4b_merge_bclos_loop(tail(xs), xa_sb_put(x, True, seen), cons(x, acc))
        else:
            return xa_air_m4b_merge_bclos_loop(tail(xs), seen, acc)

# Merge two builtin-closure reference lists without duplicates.
def xa_air_m4b_merge_bclos(a, b):
    return xa_air_m4b_merge_bclos_loop(xa_append_fast(a, b), {}, None)

# Runtime functions the fixed M4b trampolines, startup and CLI paths call in every static ELF, whatever the program
# (`rt_w2p_alloc_vec_nil` and `rt_rem_slot` build a quoted vector too wide for init-frame staging in place).
def xa_air_m4b_static_rt_roots():
    return [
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

# Runtime calls only the generic startup dispatcher emits; an exported xa-cli-main already owns argument handling.
def xa_air_m4b_generic_cli_roots():
    return [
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

# Prove the startup lookup succeeds using the same export rules as xa-build-user-data, not mere name presence.
def xa_air_m4b_main_export_p(cmod):
    nm = "xa-cli-main"
    return (
        (
            (
                lambda exps:
                    (
                        al_bool((xa_sb_get_val(nm, xa_cmod_xcmlocals(cmod)) is None))
                        if (exps is None)
                        else xa_str_in_list_p(nm, exps)
                    )
            )(xa_cmod_xcmexports(cmod))
            if al_truthy(xa_str_in_list_p(nm, xa_cmod_xcmfunord(cmod)))
            else None
        )
        if al_truthy(xa_sb_has_p(nm, xa_cmod_xcmfuns(cmod)))
        else None
    )

# Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking.
def xa_air_m4b_extra_roots_opts(cmod, bclo_refs, bclo_tbl, uses_jit_p):
    base = xa_air_m4b_static_rt_roots()
    r0a = (
        base
        if al_truthy(xa_air_m4b_main_export_p(cmod))
        else xa_rev_prepend(xa_air_m4b_generic_cli_roots(), base)
    )
    r0 = (
        cons("rt_sandbox_worker_main", cons("rt_w2s_jit_cli_exec", cons("rt_w2s_jit_cli_cleanup", r0a)))
        if al_truthy(uses_jit_p)
        else r0a
    )
    r1 = (r0 if (xa_cmod_xcmbigord(cmod) is None) else cons("rt_cstr_to_num", r0))
    r2 = (
        r1
        if (xa_cmod_xcmquos(cmod) is None)
        else cons("rt_b_cons", cons("rt_b_map_from_pairs", cons("rt_b_f64", cons("rt_cstr_to_num", r1))))
    )
    return xa_air_m4b_bclo_target_fns(bclo_refs, bclo_tbl, r2)

# Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
# `rt-names` is the name -> t membership map of the kept runtime routines.
def xa_air_m4b_nonjit_stubs_ir(rt_names):
    a0 = None
    a1 = (
        xa_asm(a0, label("rt_sandbox_worker_main"), mov_ri(7, 1), mov_ri(0, 231), syscall())
        if (xa_sb_has_p("rt_sandbox_worker_main", rt_names) is None)
        else a0
    )
    a2 = (
        xa_asm(a1, label("rt_w2s_jit_cli_exec"), mov_ri(7, 1), mov_ri(0, 231), syscall())
        if (not (al_truthy(xa_sb_has_p("rt_w2s_jit_cli_exec", rt_names)) or
            al_truthy(xa_sb_has_p("rt_aot_jit_cli_exec", rt_names))))
        else a1
    )
    a3 = (
        xa_asm(a2, label("rt_w2s_jit_cli_cleanup"), ret())
        if (xa_sb_has_p("rt_w2s_jit_cli_cleanup", rt_names) is None)
        else a2
    )
    return reverse(xa_air_m4b_standalone_jit_stubs(xa_air_rt_standalone_jit_alts(), rt_names, a3))

# Emit the 16 `rt_err_i64_r0..15` compatibility stubs jumping to `rt_err_not_num` for JIT-emitted code in M4b binaries.
def xa_air_m4b_jit_err_i64_stubs(i, acc):
    if (i > 15):
        return acc
    else:
        return xa_air_m4b_jit_err_i64_stubs((i + 1), xa_asm(acc, label(("rt_err_i64_r" + str(i))), jmp("rt_err_not_num")))

# Emit JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) for M4b.
def xa_air_m4b_jit_compat_ir():
    return reverse(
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

# Append unseen string references from `xs` into `acc` while updating the deduplication map `seen`.
def xa_air_m4b_dedup_refs_loop(xs, seen, acc):
    if (xs is None):
        return cons(seen, acc)
    else:
        x = head(xs)
        if (stringp(x) and (xa_sb_get(x, seen) is None)):
            return xa_air_m4b_dedup_refs_loop(tail(xs), xa_sb_put(x, True, seen), cons(x, acc))
        else:
            return xa_air_m4b_dedup_refs_loop(tail(xs), seen, acc)

# Fused M4b worker inner loop: H-opt -> H2L -> L-opt -> optional `--profile` fid tag (`pctx` = `(funs . top-fn)`)
# -> x86-64 codegen -> peephole -> stream, collecting runtime-shaker refs, builtin-closure refs, and JIT use.
def xa_air_m4b_par_fused_chunk_loop(hfuncs, data_kinds, fn_lbl_map, data_map, bclo_tbl, mod, sst, sdefs, target, jit_p, bclo_seen, bclo_acc, rt_seen, rt_acc, pctx):
    if (hfuncs is None):
        return [mod, sst, sdefs, jit_p, bclo_seen, bclo_acc, rt_acc]
    else:
        afn1 = xa_air_opt_h_fn(head(hfuncs))
        afn2 = xa_air_h2l_fn_with_data(afn1, data_kinds)
        afn3 = xa_air_opt_l_fn(afn2)
        afn4 = (afn3 if (pctx is None) else xa_air_attach_prof_fid_one(afn3, head(pctx), tail(pctx)))
        blks = xa_air_fn_blocks(afn3)
        nb = xa_air_v_nblks(blks)
        fn_refs = (None if al_truthy(jit_p) else xa_air_rt_shake_scan_blks(blks, 0, nb, None))
        br = (
            cons(bclo_seen, bclo_acc)
            if al_truthy(jit_p)
            else xa_air_rt_collect_blks_bclos(blks, 0, nb, bclo_tbl, bclo_seen, bclo_acc)
        )
        nb_seen = head(br)
        nb_acc = tail(br)
        jit1 = (
            jit_p
            if al_truthy(jit_p)
            else al_or(
                xa_air_rt_jit_fn_name_p(xa_air_fn_name(afn3)),
                lambda: al_or(
                    xa_air_m4b_any_full_runtime_ref_p(fn_refs),
                    lambda: xa_air_m4b_any_full_runtime_ref_p(nb_acc)
                )
            )
        )
        rr = (
            cons(rt_seen, rt_acc)
            if al_truthy(jit1)
            else xa_air_m4b_dedup_refs_loop(fn_refs, rt_seen, rt_acc)
        )
        res = xa_be_x64_compile_fn_with_tgt(afn4, fn_lbl_map, data_map, mod, None, None, target)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_mod = nth(1, payload)
            opt0 = xa_peephole_o2(ir_list)
            qsl = xa_qs_new_lbls(xa_cmod_xcmquos(new_mod), xa_cmod_xcmquos(mod), new_mod, None)
            opt = (opt0 if (qsl is None) else xa_qs_rewrite_ir(opt0, qsl, None))
            streamed = xa_par_stream_fn(opt, sst, sdefs)
            nsst = head(streamed)
            nsdefs = tail(streamed)
            return xa_air_m4b_par_fused_chunk_loop(tail(hfuncs), data_kinds, fn_lbl_map, data_map, bclo_tbl, xa_par_reset_code(new_mod), nsst, nsdefs, target, jit1, nb_seen, nb_acc, head(rr), tail(rr), pctx)

# Whether source-level instrumentation requires preserving M4b calls as written.
def xa_air_m4b_no_inline_p(cmod, prof):
    return (prof if al_truthy(prof) else al_or(xa_cmod_trace_fn(cmod), lambda: xa_cmod_contracts_p(cmod)))

# Find private inlinees using the -O2 inliner's 95-node AST screen, without admitting a self-recursive peel.
def xa_air_m4b_inline_candidates(names, funs, counts, utbl, acc):
    if (names is None):
        return acc
    else:
        name = head(names)
        count = xa_o2_cc_get(name, counts)
        rec = xa_sb_get_val(name, funs)
        body = nth(3, rec)
        uniq = tail(xa_uq_utbl_get(name, utbl))
        cost = (
            xa_o2_inline_ast_loop(body, name, funs, 0, 0, 0)
            if ((count > 0) and
                (count <= 3) and
                (nth(1, rec) <= 6) and
                pairp(body) and
                (tail(body) is None) and
                (uniq is None))
            else None
        )
        return xa_air_m4b_inline_candidates(tail(names), funs, counts, utbl, (
            map_put(acc, name, count)
            if (al_truthy(cost) and al_num_eq(nth(1, cost), 0) and (al_num_eq(count, 1) or (head(cost) <= 35)))
            else acc
        ))

# Reuse the -O2 inliner's call-site cost estimate. Dead-definition removal separately proves there are no references.
def xa_air_m4b_inline_plan(cmod):
    locals = xa_cmod_xcmlocals(cmod)
    names = xa_cmod_xcmfunord(cmod)
    exports = xa_build_name_set(xa_cmod_xcmexports(cmod), None)
    private = xa_air_m4b_inline_private(names, locals, exports, None)
    if (private is None):
        return {}
    else:
        funs = xa_cmod_xcmfuns(cmod)
        counts = xa_o2_cc_defuns(names, funs, xa_o2_cc_scan(xa_cmod_xcmtops(cmod), "", funs, {}))
        return xa_air_m4b_inline_candidates(private, funs, counts, xa_cmod_utbl(cmod), {})

# Collect only private definitions which are not named in an explicit export list.
def xa_air_m4b_inline_private(names, locals, exports, acc):
    if (names is None):
        return reverse(acc)
    else:
        name = head(names)
        return xa_air_m4b_inline_private(tail(names), locals, exports, (
            cons(name, acc)
            if (al_truthy(xa_sb_get_val(name, locals)) and (not al_truthy(xa_sb_has_p(name, exports))))
            else acc
        ))

# Reject context-sensitive ops and ownership facts before reusing the AIR-H instruction cloner.
def xa_air_m4b_inline_safe_insts(insts, i, n, vt, kinds):
    if (i >= n):
        return True
    else:
        ins = al_at(insts, i)
        op = xa_air_inst_op(ins)
        return (
            (
                (
                    (
                        (
                            xa_air_m4b_inline_safe_insts(insts, al_wrap((i + 1)), n, vt, kinds)
                            if al_truthy(xa_air_opt_h_inline_data_ok_p(xa_air_inst_args(ins), kinds))
                            else None
                        )
                        if (not al_truthy(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(ins), vt)))
                        else None
                    )
                    if (not al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique")))
                    else None
                )
                if (not al_truthy(xa_air_v_is_consuming_p(ins)))
                else None
            )
            if (not (al_equal(op, "h.catch.enter") or
                al_equal(op, "h.catch.exit") or
                al_equal(op, "h.arena.enter") or
                al_equal(op, "h.arena.exit") or
                al_equal(op, "h.clo.new") or
                al_equal(op, "h.case") or
                al_equal(op, "call.clo") or
                al_equal(op, "h.mv.call") or
                (al_equal(op, "call.rt") and
                    al_truthy(xa_air_v_fbip_rt_p(xa_air_v_callee_name(xa_air_inst_args(ins)))))))
            else None
        )

# Normalize a fixed-width forwarding tail call so each cloned exit can jump to the caller's continuation.
def xa_air_m4b_inline_returning_block(blk, sigs, nrets, rets, used, next):
    term = xa_air_blk_term(blk)
    args = xa_air_term_args(term)
    op = xa_air_term_op(term)
    sig = (xa_sb_get_val(xa_air_v_callee_name(args), sigs) if al_equal(op, "tailcall") else None)
    tret = (
        tail(nth(5, sig))
        if (al_truthy(sig) and (xa_list_len(sig) > 5) and pairp(nth(5, sig)))
        else "val"
    )
    if (not al_truthy(xa_air_v_tailcall_op_p(op))):
        return cons(blk, next)
    elif (al_truthy(sig) and
        (xa_air_term_attrs(term) is None) and
        al_num_eq(nth(1, sig), nrets) and
        ((al_num_eq(nrets, 1) and al_equal(tret, head(rets))) or
            ((nrets > 1) and al_truthy(nth(4, sig))))):
        fr = xa_air_m4b_inline_results(rets, used, next, None)
        dsts = head(fr)
        c = xa_air_mk_inst(
            dsts,
            "call",
            args,
            None,
            xa_air_term_src(term),
            ([["mv-exact", True]] if (nrets > 1) else None)
        )
        insts = xa_air_blk_insts(blk)
        ni = xa_air_list_to_vec(reverse(cons(c, xa_air_opt_vec_to_rev_list(insts, 0, al_len(insts), None))))
        ret = xa_air_mk_term("ret", xa_air_m4b_inline_result_ops(dsts, None), xa_air_term_src(term), None)
        return cons(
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
    else:
        return None

# Make collision-free AIR destinations preserving exact return types for a fixed-width tail call.
def xa_air_m4b_inline_results(rets, used, next, acc):
    if (rets is None):
        return cons(reverse(acc), next)
    else:
        fr = xa_air_opt_fresh_var("inlret", next, used)
        return xa_air_m4b_inline_results(tail(rets), used, tail(fr), cons([head(fr), head(rets)], acc))

# Project SSA variables from a fixed-width result list.
def xa_air_m4b_inline_result_ops(dsts, acc):
    if (dsts is None):
        return reverse(acc)
    else:
        return xa_air_m4b_inline_result_ops(tail(dsts), cons([sym("var"), head(head(dsts))], acc))

# Validate an acyclic lowered body and normalize its fixed-width exits for the existing AIR cloner.
def xa_air_m4b_inline_callee_blocks(blocks, i, n, vt, kinds, sigs, nrets, rets, next, acc):
    if (i >= n):
        return reverse(acc)
    else:
        blk = al_at(blocks, i)
        ins = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        op = xa_air_term_op(term)
        if ((not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) and
            al_truthy(xa_air_opt_h_inline_params_ok_p(xa_air_blk_params(blk), vt)) and
            al_truthy(xa_air_m4b_inline_safe_insts(ins, 0, al_len(ins), vt, kinds)) and
            al_truthy((
                (
                    al_bool((xa_air_term_attrs(term) is None)) and
                    al_bool(al_num_eq(xa_list_len(xa_air_term_args(term)), nrets))
                )
                if al_equal(op, "ret")
                else (
                    True
                    if al_equal(op, "jump")
                    else (
                        True
                        if al_equal(op, "br")
                        else (
                            True
                            if al_equal(op, "switch")
                            else (True if al_equal(op, "trap") else xa_air_v_tailcall_op_p(op))
                        )
                    )
                )
            ))):
            r = xa_air_m4b_inline_returning_block(blk, sigs, nrets, rets, vt, next)
            if al_truthy(r):
                return xa_air_m4b_inline_callee_blocks(blocks, al_wrap((i + 1)), n, vt, kinds, sigs, nrets, rets, tail(r), cons(head(r), acc))
            else:
                return None
        else:
            return None

# Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks.
def xa_air_m4b_inline_air_candidates(fns, plan, sigs, kinds, acc):
    if (fns is None):
        return acc
    else:
        fn = head(fns)
        name = xa_air_fn_name(fn)
        sig = (xa_sb_get_val(name, sigs) if (name in plan) else None)
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        rets = xa_air_fn_rets(fn)
        nrets = (nth(1, sig) if al_truthy(sig) else 0)
        new = (
            xa_air_m4b_inline_callee_blocks(blocks, 0, nb, xa_air_fn_valtbl(fn), kinds, sigs, nrets, rets, 0, None)
            if (al_truthy(sig) and
                (nrets > 0) and
                al_num_eq(xa_list_len(rets), nrets) and
                (al_num_eq(nrets, 1) or al_truthy(nth(4, sig))) and
                (nb <= 16) and
                al_num_eq(xa_air_fn_caps(fn), 0) and
                (not al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(fn))) and
                al_truthy(xa_air_opt_h_inline_acyclic_p(blocks, xa_air_fn_blkidx(fn))))
            else None
        )
        return xa_air_m4b_inline_air_candidates(tail(fns), plan, sigs, kinds, (
            map_put(acc, name, xa_air_opt_rebuild_fn(fn, xa_air_list_to_vec(new)))
            if al_truthy(new)
            else acc
        ))

# Pick an ordinary direct call whose result ABI agrees exactly with the normalized inlinee.
def xa_air_m4b_inline_call_candidate(ins, caller, candidates):
    args = xa_air_inst_args(ins)
    name = (xa_air_v_callee_name(args) if al_equal(xa_air_inst_op(ins), "call") else None)
    cand = (
        candidates.get(name)
        if (al_truthy(name) and (not al_equal(name, xa_air_fn_name(caller))))
        else None
    )
    attrs = xa_air_inst_attrs(ins)
    dsts = xa_air_inst_dsts(ins)
    vt = xa_air_fn_valtbl(caller)
    if (al_truthy(cand) and
        ((attrs is None) or al_equal(attrs, [["mv-exact", True]])) and
        (not al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique"))) and
        (not al_truthy(xa_air_opt_h_inline_dsts_unique_p(dsts, vt))) and
        al_truthy(xa_air_opt_h_inline_dsts_match_p(dsts, xa_air_fn_rets(cand))) and
        al_truthy(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(cand), vt))):
        return cand
    else:
        return None

# Split the original block once per selected call. Never rescan a cloned body, including mutual recursion.
def xa_air_m4b_inline_block(ins, i, n, cur_name, params, attrs, term, caller, candidates, acc, ctx):
    if (i >= n):
        return [
            cons(xa_air_mk_blk(0, cur_name, params, xa_air_list_to_vec(reverse(acc)), term, attrs), nth(4, ctx)),
            nth(0, ctx),
            nth(1, ctx),
            nth(2, ctx),
            nth(3, ctx),
            nth(5, ctx)
        ]
    else:
        site = al_at(ins, i)
        cand = (xa_air_m4b_inline_call_candidate(site, caller, candidates) if (nth(5, ctx) < 3) else None)
        if (cand is None):
            return xa_air_m4b_inline_block(ins, al_wrap((i + 1)), n, cur_name, params, attrs, term, caller, candidates, cons(site, acc), ctx)
        else:
            blocks = xa_air_fn_blocks(cand)
            src = xa_air_inst_src(site)
            abn = xa_air_opt_h_inline_alloc_bnames(blocks, 0, al_len(blocks), nth(2, ctx), nth(3, ctx), {})
            bmap = nth(2, abn)
            post = xa_air_opt_fresh_var("inljoin", nth(1, abn), nth(0, abn))
            entry = bmap.get(xa_air_blk_name(al_at(blocks, 0)))
            args = tail(xa_air_inst_args(site))
            bp = xa_air_opt_h_inline_bind_params(
                xa_air_fn_params(cand),
                args,
                src,
                nth(0, ctx),
                xa_air_fn_valtbl(caller),
                nth(1, ctx),
                {},
                acc,
                0
            )
            jmp = xa_air_mk_term("jump", [[sym("blk-ref"), entry, None]], src, None)
            pre = xa_air_mk_blk(0, cur_name, params, xa_air_list_to_vec(reverse(nth(4, bp))), jmp, attrs)
            crpo = head(xa_air_opt_blks_rpo(blocks, xa_air_fn_blkidx(cand)))
            cl = xa_air_opt_h_inline_clone_blks_rpo(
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
                {}
            )
            out = xa_air_m4b_inline_clones(nth(5, cl), 0, nth(4, cl), cons(pre, nth(4, ctx)))
            post_params = xa_air_m4b_inline_post_params(xa_air_inst_dsts(site), xa_air_inst_facts(site), None)
            next = [
                nth(0, cl),
                nth(2, cl),
                map_put(nth(0, abn), head(post), True),
                tail(post),
                out,
                al_wrap((nth(5, ctx) + 1))
            ]
            return xa_air_m4b_inline_block(ins, al_wrap((i + 1)), n, head(post), post_params, None, term, caller, candidates, None, next)

# Append cloned CFG blocks in RPO to the reversed output; rebuild assigns the final block IDs.
def xa_air_m4b_inline_clones(blks, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_m4b_inline_clones(blks, al_wrap((i + 1)), n, cons(blks.get(i), acc))

# Bind the original call result names, including all MV slots, on the continuation block.
def xa_air_m4b_inline_post_params(dsts, facts, acc):
    if (dsts is None):
        return reverse(acc)
    else:
        d = head(dsts)
        return xa_air_m4b_inline_post_params(tail(dsts), facts, cons([xa_air_v_dst_name(d), xa_air_v_dst_type(d), facts], acc))

# Walk only original blocks and preserve the original function when no call was changed.
def xa_air_m4b_inline_blocks(blocks, i, n, caller, candidates, ctx):
    if (i >= n):
        if al_num_eq(nth(5, ctx), 0):
            return caller
        else:
            return xa_air_opt_rebuild_fn(caller, xa_air_list_to_vec(reverse(nth(4, ctx))))
    else:
        blk = al_at(blocks, i)
        ins = xa_air_blk_insts(blk)
        r = xa_air_m4b_inline_block(ins, 0, al_len(ins), xa_air_blk_name(blk), xa_air_blk_params(blk), xa_air_blk_attrs(blk), xa_air_blk_term(blk), caller, candidates, None, ctx)
        return xa_air_m4b_inline_blocks(blocks, al_wrap((i + 1)), n, caller, candidates, [nth(1, r), nth(2, r), nth(3, r), nth(4, r), nth(0, r), nth(5, r)])

# Rewrite callers with a small per-function expansion budget, retaining original exported definitions.
def xa_air_m4b_inline_air_fns(fns, candidates, acc):
    if (fns is None):
        return reverse(acc)
    else:
        fn = head(fns)
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        nf = xa_air_m4b_inline_blocks(blocks, 0, nb, fn, candidates, [xa_air_fn_valtbl(fn), 0, xa_air_opt_h_inline_seed_bnames(blocks, 0, nb, {}), 0, None, 0])
        return xa_air_m4b_inline_air_fns(tail(fns), candidates, cons(nf, acc))

# Estimate unquoted AST node weight of an expression, skipping inside `(quote ...)` and capping at `lim`.
def xa_air_expr_weight_loop(stk, w, lim):
    if ((stk is None) or (w >= lim)):
        return w
    else:
        x = head(stk)
        rem = tail(stk)
        if pairp(x):
            hd = head(x)
            if al_eq(hd, sym("quote")):
                return xa_air_expr_weight_loop(rem, al_wrap((w + 2)), lim)
            else:
                return xa_air_expr_weight_loop(cons(hd, cons(tail(x), rem)), al_wrap((w + 1)), lim)
        else:
            return xa_air_expr_weight_loop(rem, w, lim)

# Compute unquoted AST compilation weight for a scanned definition record `(fname params retcnt caps body ...)`.
def xa_air_def_weight(d):
    return xa_air_expr_weight_loop([nth(4, d)], 1, 2500)

# Sum AIR block instruction counts across a function's block vector to weight parallel compilation chunks.
def xa_air_hfn_blks_weight(blks, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_hfn_blks_weight(blks, al_wrap((i + 1)), n, al_wrap((acc + al_wrap((2 + al_len(xa_air_blk_insts(al_at(blks, i))))))))

# Compute total AIR instruction weight for an already-lowered AIR-H function.
def xa_air_hfn_weight(afn):
    blks = xa_air_fn_blocks(afn)
    return xa_air_hfn_blks_weight(blks, 0, al_len(blks), 1)

# Sum total AIR-H instruction counts across a list of lowered functions for O(n) inline size guarding.
def xa_air_m4b_count_fns_insts(fns, acc):
    if (fns is None):
        return acc
    else:
        return xa_air_m4b_count_fns_insts(tail(fns), al_wrap((acc + xa_air_hfn_weight(head(fns)))))

# Stable descending merge of two `(weight . item)` lists sorted by non-increasing fixnum weight.
def xa_air_wmerge_desc(a, b, acc):
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    elif (head(head(a)) >= head(head(b))):
        return xa_air_wmerge_desc(tail(a), b, cons(head(a), acc))
    else:
        return xa_air_wmerge_desc(a, tail(b), cons(head(b), acc))

# Merge adjacent pairs of descending sorted runs into a single pass of bottom-up merge sort.
def xa_air_wmerge_pass_desc(runs, acc):
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xa_air_wmerge_pass_desc(tail(tail(runs)), cons(xa_air_wmerge_desc(head(runs), nth(1, runs), None), acc))

# Split `(weight . item)` pairs into maximal non-increasing runs for bottom-up natural merge sort.
def xa_air_wruns_desc(xs, cur_rev, runs):
    if (xs is None):
        return reverse((runs if (cur_rev is None) else cons(reverse(cur_rev), runs)))
    elif ((cur_rev is None) or (head(head(cur_rev)) >= head(head(xs)))):
        return xa_air_wruns_desc(tail(xs), cons(head(xs), cur_rev), runs)
    else:
        return xa_air_wruns_desc(tail(xs), [head(xs)], cons(reverse(cur_rev), runs))

# Repeatedly merge descending run lists until a single globally sorted list remains.
def xa_air_wmsort_runs_desc(runs):
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xa_air_wmsort_runs_desc(xa_air_wmerge_pass_desc(runs, None))

# Deterministically sort `(weight . item)` pairs by non-increasing fixnum weight (preserving input order on ties).
def xa_air_wsort_desc(xs):
    return xa_air_wmsort_runs_desc(xa_air_wruns_desc(xs, None, None))

# Attach unquoted AST weights to scanned defs in module order.
def xa_air_weight_defs_loop(defs, acc):
    if (defs is None):
        return reverse(acc)
    else:
        d = head(defs)
        return xa_air_weight_defs_loop(tail(defs), cons(cons(xa_air_def_weight(d), d), acc))

# Attach AIR instruction weights to lowered AIR-H functions in module order.
def xa_air_weight_hfns_loop(hfns, acc):
    if (hfns is None):
        return reverse(acc)
    else:
        f = head(hfns)
        return xa_air_weight_hfns_loop(tail(hfns), cons(cons(xa_air_hfn_weight(f), f), acc))

# Find the bucket index in `[0, k)` with minimum current load (breaking ties by smallest index).
def xa_air_lpt_min_idx(loads, i, k, best_i, best_v):
    if (i >= k):
        return best_i
    else:
        v = al_vec_ref(loads, i)
        if (v < best_v):
            return xa_air_lpt_min_idx(loads, al_wrap((i + 1)), k, i, v)
        else:
            return xa_air_lpt_min_idx(loads, al_wrap((i + 1)), k, best_i, best_v)

# Greedily assign descending weighted items to the lightest of `k` buckets (deterministic LPT scheduling).
def xa_air_lpt_assign(witems, loads, bmap, k):
    if (witems is None):
        return cons(loads, bmap)
    else:
        wi = head(witems)
        w = head(wi)
        it = tail(wi)
        bi = xa_air_lpt_min_idx(loads, 1, k, 0, loads[0])
        nloads = i64_vec_set(loads, bi, al_wrap((al_vec_ref(loads, bi) + w)))
        cur = xa_sb_get_val(bi, bmap)
        nbmap = xa_sb_put(bi, cons(it, cur), bmap)
        return xa_air_lpt_assign(tail(witems), nloads, nbmap, k)

# Collect non-empty LPT buckets as `(load . forward-items)` pairs for heaviest-first work-stealing ordering.
def xa_air_lpt_collect(loads, bmap, i, k, acc):
    if (i >= k):
        return reverse(acc)
    else:
        rev = xa_sb_get_val(i, bmap)
        if (rev is None):
            return xa_air_lpt_collect(loads, bmap, al_wrap((i + 1)), k, acc)
        else:
            return xa_air_lpt_collect(loads, bmap, al_wrap((i + 1)), k, cons(cons(al_vec_ref(loads, i), reverse(rev)), acc))

# Strip total-load keys from sorted LPT buckets to produce the final chunk list (heaviest chunk first).
def xa_air_lpt_strip_loads(wbuckets, acc):
    if (wbuckets is None):
        return reverse(acc)
    else:
        return xa_air_lpt_strip_loads(tail(wbuckets), cons(tail(head(wbuckets)), acc))

# Partition weighted items into up to `nchunks` deterministic LPT buckets ordered heaviest-first for `pmap-vec`.
def xa_air_lpt_partition(witems, nchunks):
    if (witems is None):
        return None
    else:
        n = xa_list_len(witems)
        k = (n if (n < nchunks) else nchunks)
        sorted = xa_air_wsort_desc(witems)
        res = xa_air_lpt_assign(sorted, ([0] * k), {}, k)
        raw_b = xa_air_lpt_collect(head(res), tail(res), 0, k, None)
        return xa_air_lpt_strip_loads(xa_air_wsort_desc(raw_b), None)

# Choose deterministic user chunk count fitting per-chunk allocations inside the 16 MiB worker nursery.
def xa_air_choose_nchunks(n, unified_jit_p):
    if (n >= 256):
        return 16
    elif (n >= 48):
        if al_truthy(unified_jit_p):
            return 11
        else:
            return 12
    elif al_truthy(unified_jit_p):
        return 7
    else:
        return 8

# Lower a list of scanned definitions to AIR-H, using LPT-balanced parallel chunks only when `>= 160` defs justify CFG marshaling.
def xa_air_m4b_lower_defs_par(defs, sigs, top_fn, pure_clo):
    n = xa_list_len(defs)
    if (n >= 160):
        k = 16
        chunks = xa_air_lpt_partition(xa_air_weight_defs_loop(defs, None), k)
        tasks = xa_air_mk_lower_tasks(chunks, 0, sigs, top_fn, pure_clo, None)
        return xa_air_merge_lower_chunks(pmap_vec(xa_air_par_lower_chunk, tasks), 0, None, None)
    else:
        r = xa_air_par_lower_chunk([0, defs, sigs, top_fn, pure_clo])
        if al_truthy(xa_air_err_p(r)):
            raise RuntimeError(tail(r))
        else:
            return tail(r)

# Pack LPT def chunks into a vector of `xa-air-par-lower-chunk` tasks with disjoint data-label base IDs.
def xa_air_mk_lower_tasks(chunks, idx, sigs, top_fn, pure_clo, acc):
    if (chunks is None):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_mk_lower_tasks(tail(chunks), al_wrap((idx + 1)), sigs, top_fn, pure_clo, cons([(al_wrap((idx + 1)) * 1000000), head(chunks), sigs, top_fn, pure_clo], acc))

# Prove a private definition has no remaining direct call, tail call, or closure reference.
def xa_air_m4b_inline_live_name(op, args, candidates, live):
    if (al_truthy(xa_air_v_call_op_p(op)) or al_equal(op, "h.clo.new")):
        name = xa_air_v_callee_name(args)
        if (name in candidates):
            return map_put(live, name, True)
        else:
            return live
    else:
        return live

# Accumulate candidate references in one lowered instruction vector.
def xa_air_m4b_inline_live_insts(ins, i, n, candidates, live):
    if (i >= n):
        return live
    else:
        in_ = al_at(ins, i)
        return xa_air_m4b_inline_live_insts(ins, al_wrap((i + 1)), n, candidates, xa_air_m4b_inline_live_name(xa_air_inst_op(in_), xa_air_inst_args(in_), candidates, live))

# Include terminators so a surviving tail call keeps its target and closure metadata.
def xa_air_m4b_inline_live_blocks(blocks, i, n, candidates, live):
    if (i >= n):
        return live
    else:
        b = al_at(blocks, i)
        ins = xa_air_blk_insts(b)
        term = xa_air_blk_term(b)
        next = xa_air_m4b_inline_live_name(xa_air_term_op(term), xa_air_term_args(term), candidates, live)
        return xa_air_m4b_inline_live_blocks(blocks, al_wrap((i + 1)), n, candidates, xa_air_m4b_inline_live_insts(ins, 0, al_len(ins), candidates, next))

# Scan all rewritten functions, including top-level and lifted closures, before filtering any definitions.
def xa_air_m4b_inline_live_fns(fns, candidates, live):
    if (fns is None):
        return live
    else:
        blocks = xa_air_fn_blocks(head(fns))
        return xa_air_m4b_inline_live_fns(tail(fns), candidates, xa_air_m4b_inline_live_blocks(blocks, 0, al_len(blocks), candidates, live))

# Keep emitted code in order; retain runtime hooks even when they have no source-level callers.
def xa_air_m4b_inline_shake_fns(fns, candidates, live, dead, kept):
    if (fns is None):
        return cons(reverse(kept), dead)
    else:
        fn = head(fns)
        name = xa_air_fn_name(fn)
        if ((name in candidates) and
            (not (name in live)) and
            (not al_truthy(xa_fp_std_hook_p(name))) and
            (not al_truthy(xa_air_rt_jit_fn_name_p(name)))):
            return xa_air_m4b_inline_shake_fns(tail(fns), candidates, live, map_put(dead, name, True), kept)
        else:
            return xa_air_m4b_inline_shake_fns(tail(fns), candidates, live, dead, cons(fn, kept))

# Drop closure and backtrace data for the private definitions removed from codegen.
def xa_air_m4b_inline_keep_ord(names, dead, acc):
    if (names is None):
        return reverse(acc)
    else:
        return xa_air_m4b_inline_keep_ord(tail(names), dead, (acc if (head(names) in dead) else cons(head(names), acc)))

# Keep just the codegen flags and literal IDs that M4b fused workers consume; the parent retains analysis state.
def xa_air_m4b_worker_cmod(mod, prof):
    return make_xa_cmod(
        None,
        None,
        xa_cmod_xcmid(mod),
        (xa_cmod_xcmfuns(mod) if al_truthy(prof) else None),
        None,
        None,
        None,
        None,
        None,
        xa_cmod_xcmsyms(mod),
        None,
        xa_cmod_xcmstrs(mod),
        None,
        xa_cmod_xcmbigs(mod),
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        xa_cmod_xcmprof(mod),
        xa_cmod_xcmobjpfx(mod),
        xa_cmod_xcmpure(mod),
        xa_cmod_o2_p(mod),
        xa_cmod_xcmqlbls(mod),
        xa_cmod_xcmdbg(mod)
    )

# Fused M4b parallel worker: lowers a slice of defs to AIR, specializes known local closures when inline-p is set,
# registers lifted lambdas, and compiles each function into a packed x86-64 chunk.
def xa_air_m4b_par_fused_chunk(task):
    k = nth(0, task)
    base_id = nth(1, task)
    base_did = nth(2, task)
    chunk_defs = nth(3, task)
    cmodp = nth(4, task)
    fn_sigs = nth(5, task)
    fn_lbl_map0 = nth(6, task)
    top_fn = nth(7, task)
    wopts = nth(8, task)
    init_jit_p = nth(0, wopts)
    prof = nth(1, wopts)
    inline_p = nth(2, wopts)
    pure_clo = nth(3, wopts)
    st0 = xa_air_l_mk_st(fn_sigs, {}, None, base_did)
    st0a = xa_air_l_st_set_opts(st0, pure_clo, None, None, top_fn)
    lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None)
    if al_truthy(xa_air_err_p(lr)):
        raise RuntimeError(tail(lr))
    else:
        hfuncs = head(tail(lr))
        chunk_data = tail(tail(lr))
        data_map = xa_air_build_data_map_loop(chunk_data, {})
        data_kinds = xa_air_h2l_build_data_kinds(chunk_data, {})
        hfuncs1 = (xa_air_opt_h_known_clo_local(hfuncs) if al_truthy(inline_p) else hfuncs)
        objpfx = xa_cat3("_c", str(k), "_")
        fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs1, fn_lbl_map0, objpfx, 0)
        m0a = xa_cmod_upd(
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
        )
        m0 = xa_cmod_upd(
            m0a,
            _data,
            xa_air_emit_lam_clos_loop(hfuncs1, fn_lbl_map, top_fn, fn_lbl_map0, xa_cmod_xcmdata(m0a))
        )
        bclo_tbl = ({} if al_truthy(init_jit_p) else xa_air_rt_bclo_table())
        target = xa_air_ra_target_x64()
        pctx = (None if (prof is None) else cons(xa_cmod_xcmfuns(m0), top_fn))
        res = xa_air_m4b_par_fused_chunk_loop(hfuncs1, data_kinds, fn_lbl_map, data_map, bclo_tbl, m0, xa_stream_new(0, None), None, target, init_jit_p, {}, None, {}, None, pctx)
        mf = nth(0, res)
        csst = nth(1, res)
        sdefs = nth(2, res)
        jit0 = nth(3, res)
        bseen0 = nth(4, res)
        bacc0 = nth(5, res)
        rt_refs = nth(6, res)
        b1 = (
            cons(bseen0, bacc0)
            if al_truthy(jit0)
            else xa_air_rt_scan_sexp_bclos(chunk_data, bclo_tbl, bseen0, bacc0)
        )
        b2 = (
            b1
            if al_truthy(jit0)
            else xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(mf), bclo_tbl, head(b1), tail(b1))
        )
        b3 = (
            b2
            if al_truthy(jit0)
            else xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(mf), bclo_tbl, head(b2), tail(b2))
        )
        bclos = (None if al_truthy(jit0) else reverse(tail(b3)))
        jit_f = (jit0 if al_truthy(jit0) else xa_air_m4b_any_full_runtime_ref_p(bclos))
        cpos0 = head(csst)
        cpad = xa_align16_pad(cpos0)
        cpos = al_wrap((cpos0 + cpad))
        cacc = xa_push_nops(cpad, nth(2, csst))
        packed = xa_par_pack_cacc(cacc, 0, None, None)
        pchunk = [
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
        return [pchunk, jit_f, bclos, (None if al_truthy(jit_f) else rt_refs)]

# Unpack parallel fused M4b worker results into chunks while merging JIT flags, quoted-data flags, and deduplicated refs.
def xa_air_m4b_unpack_fused_loop(raw_vec, idx, n, chunks_rev, jit_p, bseen, bacc, rseen, racc, has_quos_p):
    if (idx >= n):
        return [xa_air_list_to_vec(reverse(chunks_rev)), jit_p, reverse(bacc), racc, has_quos_p]
    else:
        it = al_at(raw_vec, idx)
        pch = nth(0, it)
        cjit = nth(1, it)
        cbclos = nth(2, it)
        crefs = nth(3, it)
        njit = (jit_p if al_truthy(jit_p) else cjit)
        nhq = (has_quos_p if al_truthy(has_quos_p) else al_bool((not (nth(9, pch) is None))))
        br = (cons(bseen, bacc) if al_truthy(njit) else xa_air_m4b_dedup_refs_loop(cbclos, bseen, bacc))
        rr = (cons(rseen, racc) if al_truthy(njit) else xa_air_m4b_dedup_refs_loop(crefs, rseen, racc))
        return xa_air_m4b_unpack_fused_loop(raw_vec, al_wrap((idx + 1)), n, cons(pch, chunks_rev), njit, head(br), tail(br), head(rr), tail(rr), nhq)

# Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
# runtime when the program can JIT (using single-pass fast loading when templates exist), else shaken routines plus kept-name set.
def xa_air_m4b_select_rt_raw(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl):
    return xa_air_m4b_select_rt_raw_indexed(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, None)

# Use dependency prefixes from the same index used by the linker, falling back to the raw graph for missing records.
# With a complete index (every shard has its link line and every reached routine a record) a non-sandbox compile
# selects, orders and filters the runtime from the tables alone (`xa-air-m4b-select-rt-tmpl`).
def xa_air_m4b_select_rt_raw_indexed(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, index):
    return xa_air_m4b_select_rt_raw_prep(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, index, None, al_bool((not al_truthy(xa_cmod_o2_p(cmod0b)))))

# Select the runtime using the fused wave's preparation `prep` when available.
def xa_air_m4b_select_rt_raw_prep(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, index, prep, compact_p):
    if al_truthy(uses_jit_p):
        if al_truthy(xa_air_m4b_tmpl_have_p()):
            return xa_comp_rt_full_fast()
        else:
            return xa_air_rt_full_raw_and_lbl_map()
    else:
        link_mode = (sym("compact") if al_truthy(compact_p) else True)
        er0 = xa_air_m4b_extra_roots_opts(cmod0b, bclo_refs0, bclo_tbl, None)
        extra_roots = (
            cons(
                "rt_w2s_qs_prefault",
                cons(
                    "rt_w2s_qs_pf_kick",
                    cons("rt_b_cons", cons("rt_b_map_from_pairs", cons("rt_b_f64", cons("rt_cstr_to_num", er0))))
                )
            )
            if al_truthy(has_quos_p)
            else er0
        )
        roots = (
            extra_roots
            if al_truthy(xa_air_m4b_main_export_p(cmod0b))
            else xa_air_m4b_unbacked_jit_roots(u_refs, bclo_refs0, extra_roots, compact_p)
        )
        fast = (
            None
            if ((index is None) or al_truthy(xa_cmod_sandbox_p(cmod0b)))
            else xa_air_m4b_select_rt_tmpl(index, u_refs, roots, bclo_tbl, prep, compact_p)
        )
        if (not (fast is None)):
            return fast
        else:
            r1 = xa_air_rt_shaken_raw_from_refs_opts("x86-64", u_refs, roots, link_mode, index)
            nm1 = xa_air_rt_rform_names_map(nth(1, r1), {})
            if (al_truthy(xa_sb_has_p("rt_b_xa_jit_sandbox_isolated", nm1)) and
                (not al_truthy(xa_sb_has_p("rt_sandbox_worker_main", nm1)))):
                r2 = xa_air_rt_shaken_raw_from_refs_opts(
                    "x86-64",
                    u_refs,
                    cons("rt_sandbox_worker_main", roots),
                    link_mode,
                    index
                )
                return xa_append_fast(r2, [xa_air_rt_rform_names_map(nth(1, r2), {})])
            else:
                return xa_append_fast(r1, [nm1])

# Template-only runtime selection for a static x86-64 compile: walk the dependency prefixes, order the reached routines
# by the shards' link lines and keep only the portable data they reference, never loading the raw routine forms (their
# lazily fixed quote images, merge and per-routine maps cost the critical path milliseconds and megabytes). Returns
# (data routine-names nil nil visited), the shape of `xa-air-m4b-select-rt-raw-indexed` with names in place of forms
# and the visited set (a superset that agrees on every routine name) as the kept-name set, or nil when a shard lacks
# its link line, a reached routine lacks a record, or the template workers would not link the whole runtime. With the
# wave's preparation `prep` the walk starts from its closed set, the data records come pre-parsed and a sixth element
# holds (per-record-closure-lists) for the closure merge.
def xa_air_m4b_select_rt_tmpl(index, u_refs, roots, bclo_tbl, prep, compact_p):
    li = xa_air_m4b_tmpl_standalone_link_info(index, compact_p)
    if (li is None):
        return None
    else:
        rnames = head(li)
        recs = nth(2, li)
        wl0 = xa_air_m4b_tmpl_err_roots(
            rnames,
            xa_rev_prepend(xa_air_rt_shake_core_roots(), xa_rev_prepend(roots, u_refs))
        )
        v0 = xa_air_m4b_tmpl_reach(
            wl0,
            (
                {}
                if ((prep is None) or (al_at(prep, 4) is None) or (not al_eq(compact_p, al_at(prep, 7))))
                else al_at(prep, 4)
            ),
            recs,
            head(tail(li)),
            bclo_tbl,
            index
        )
        v1 = (
            xa_air_m4b_tmpl_reach(["rt_sandbox_worker_main"], v0, recs, head(tail(li)), bclo_tbl, index)
            if ((not (v0 is None)) and
                al_truthy(xa_sb_has_p("rt_b_xa_jit_sandbox_isolated", v0)) and
                (not al_truthy(xa_sb_has_p("rt_sandbox_worker_main", v0))))
            else v0
        )
        kept = (None if (v1 is None) else xa_air_m4b_tmpl_kept(rnames, v1, recs, None))
        if (xa_list_len(kept) < 48):
            return None
        elif (prep is None):
            pal = xa_air_rt_pal_data()
            return [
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
        else:
            live = xa_air_rt_live_data_items(al_at(prep, 1), v1, None, None)
            return [head(live), kept, None, None, v1, [tail(live)]]

# M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
# stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
# collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms).
def xa_air_m4b_stage2_rt_from_refs(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p, compact_p):
    return xa_air_m4b_stage2_rt_prep(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p, None, compact_p)

# Link the selected runtime, reusing the fused wave's prepared index, trampolines, roots and data when available.
# A JIT ELF note moves the code offset, so its link must rebuild the trampoline stream.
def xa_air_m4b_stage2_rt_prep(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p, prep, compact_p):
    bclo_tbl = xa_air_rt_bclo_table()
    index = (xa_comp_tmpl_index(xa_air_m4b_tmpl_texts()) if (prep is None) else al_at(prep, 5))
    raw = xa_air_m4b_select_rt_raw_prep(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, index, prep, compact_p)
    rt_data = nth(0, raw)
    rt_rforms = nth(1, raw)
    rt_fn_lbl_map = nth(3, raw)
    cli_main_p = (xa_air_m4b_main_export_p(cmod0b) if (not al_truthy(uses_jit_p)) else None)
    sst1a = (
        al_at(prep, 0)
        if ((not (prep is None)) and (not al_truthy(jit_note_p)) and al_equal(cli_main_p, al_at(prep, 6)))
        else xa_stream_add_ir(
            xa_air_m4b_trampoline_ir_opts(cli_main_p),
            4194304,
            xa_stream_new((xa_elf_air_jit_code_off() if al_truthy(jit_note_p) else 176), None)
        )
    )
    sst1 = (
        xa_stream_add_ir(xa_air_m4b_jit_compat_ir(), 4194304, sst1a)
        if al_truthy(uses_jit_p)
        else (
            lambda stubs:
                (sst1a if (stubs is None) else xa_stream_add_ir(stubs, 4194304, sst1a))
        )(xa_air_m4b_nonjit_stubs_ir(nth(4, raw)))
    )
    rpr = xa_air_par_lower_compile_rt(rt_rforms, "x86-64", nth(2, raw), (None if al_truthy(uses_jit_p) else bclo_tbl), rt_data, rt_fn_lbl_map, None, cmod0b, sst1, index)
    cmod0d = nth(0, rpr)
    sst2 = nth(1, rpr)
    bclo_refs = (map_keys(bclo_tbl) if al_truthy(uses_jit_p) else (xa_air_m4b_merge_bclos(bclo_refs0, xa_air_rt_bclo_refs_from_lists(nth(2, rpr), head(nth(5, raw)))) if pairp(nth(5, raw)) else xa_air_m4b_merge_bclos(bclo_refs0, xa_air_rt_bclo_refs_from_fn_lists(nth(2, rpr), rt_data, None, bclo_tbl))))
    jit_syms = (
        (
            lambda rt_data0:
                (
                    lambda def_lbls:
                        xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_fn_lbl_map), def_lbls, None)
                )(xa_air_m4b_collect_data_lbls(rt_data0, xa_lbl_put("xa_bss_base", True, nth(1, sst2))))
        )(xa_air_m4b_rt_data_opts(bclo_refs, None))
        if al_truthy(uses_jit_p)
        else None
    )
    return [cmod0d, sst2, bclo_refs, jit_syms]

# Parallel worker lowering one slice of user defs to AIR-H and running H-opt -> H2L -> L-opt for M4b Stage 1.
def xa_air_m4b_par_vhl_chunk(task):
    base_did = nth(0, task)
    chunk_defs = nth(1, task)
    fn_sigs = nth(2, task)
    top_fn = nth(3, task)
    pure_clo = nth(4, task)
    st0 = xa_air_l_mk_st(fn_sigs, {}, None, base_did)
    st0a = xa_air_l_st_set_opts(st0, pure_clo, None, None, top_fn)
    lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None)
    if al_truthy(xa_air_err_p(lr)):
        return lr
    else:
        hfuncs = head(tail(lr))
        chunk_data = tail(tail(lr))
        data_kinds = xa_air_h2l_build_data_kinds(chunk_data, {})
        lfuncs = xa_air_par_vhl_list(hfuncs, data_kinds, None, None)
        return xa_air_ok(cons(lfuncs, chunk_data))

# M4b Stage 1: prepare user module, lower & optimize user functions to AIR-L (parallel when large), and detect JIT/bclo usage.
# !caps: (!jit !io !try)
def xa_air_m4b_stage1_user(forms, caps_str, shk, pure, o2):
    return xa_air_m4b_stage1_user_mt(forms, caps_str, shk, pure, o2, None)

# `xa-air-m4b-stage1-user` for a multi-target object build (`mt-opts` from xa-mt-opts-mk; nil = stock ELF64).
# !caps: (!jit !io !try)
def xa_air_m4b_stage1_user_mt(forms, caps_str, shk, pure, o2, mt_opts):
    cmod0 = (
        xa_air_prep_cmod_opts(forms, caps_str, shk, None, pure, o2, None, None, True)
        if (mt_opts is None)
        else xa_air_prep_cmod_core(forms, caps_str, shk, None, pure, o2, None, None, True, xa_air_cli_tc_mode(), None, None, mt_opts)
    )
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))))
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    sb = xa_cmod_sandbox_p(cmod0)
    verify_p = (sb if al_truthy(sb) else al_bool((not (xa_cmod_caps(cmod0) is None))))
    par_p = (al_bool((sb is None)) and (al_bool((verify_p is None)) and al_bool((n_f0 >= 160))))
    res_pr = (
        (
            lambda sr:
                (
                    raise_err(tail(sr))
                    if al_truthy(xa_air_err_p(sr))
                    else (
                        lambda fn_sigs:
                            (
                                lambda defs:
                                    (
                                        lambda pure_clo:
                                            (
                                                lambda n_defs:
                                                    (
                                                        lambda nworkers:
                                                            (
                                                                lambda qd:
                                                                    (
                                                                        lambda rd:
                                                                            (
                                                                                lambda tasks:
                                                                                    (
                                                                                        lambda res_vec:
                                                                                            (
                                                                                                lambda mpr:
                                                                                                    (
                                                                                                        lambda lfuncs:
                                                                                                            (
                                                                                                                lambda mod_data:
                                                                                                                    (
                                                                                                                        lambda fn_lbl_map:
                                                                                                                            (
                                                                                                                                lambda cmod0b:
                                                                                                                                    (
                                                                                                                                        lambda data_map:
                                                                                                                                            (
                                                                                                                                                lambda lmod:
                                                                                                                                                    [fn_lbl_map, cmod0b, data_map, lmod]
                                                                                                                                            )(xa_air_mk_mod("module", mod_data, lfuncs, ["target-independent"]))
                                                                                                                                    )(xa_air_build_data_map_loop(mod_data, {}))
                                                                                                                            )(xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0))
                                                                                                                    )(xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0))
                                                                                                            )(tail(mpr))
                                                                                                    )(head(mpr))
                                                                                            )(xa_air_merge_lower_chunks(res_vec, 0, None, None))
                                                                                    )(pmap_vec(xa_air_m4b_par_vhl_chunk, tasks))
                                                                            )(xa_air_split_chunks_loop(defs, 0, nworkers, qd, rd, 0, 1000000, fn_sigs, top_fn, pure_clo, None, None, None))
                                                                    )((n_defs % nworkers))
                                                            )(al_div(n_defs, nworkers))
                                                    )(8)
                                            )(xa_list_len(defs))
                                    )(xa_air_l_cmod_pure_clo_p(cmod0, True))
                            )(nth(1, tail(sr)))
                    )(nth(0, tail(sr)))
                )
        )(xa_air_l_scan_cmod(cmod0, top_fn, None))
        if al_truthy(par_p)
        else (
            lambda lr:
                (
                    lambda hmod:
                        (
                            lambda hfuncs0:
                                (
                                    lambda mod_data:
                                        (
                                            lambda fn_lbl_map:
                                                (
                                                    lambda cmod0b:
                                                        (
                                                            lambda data_map:
                                                                (lambda lmod: [fn_lbl_map, cmod0b, data_map, lmod])(xa_air_opt_compile_hmod(None, hmod))
                                                        )(xa_air_build_data_map_loop(mod_data, {}))
                                                )(xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0))
                                        )(xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0))
                                )(xa_air_mod_data(hmod))
                        )(xa_air_mod_funcs(hmod))
                )((raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr)))
        )(xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["module", True, None]))
    )
    fn_lbl_map = nth(0, res_pr)
    cmod0b = nth(1, res_pr)
    data_map = nth(2, res_pr)
    lmod = nth(3, res_pr)
    bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b)
    uses_jit_p = xa_air_m4b_mod_uses_jit_p(lmod, bclo_refs0)
    return [top_fn, fn_lbl_map, cmod0b, data_map, lmod, uses_jit_p, bclo_refs0]

# M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
# compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
def xa_air_m4b_stage2_rt_opts(lmod, cmod0b, uses_jit_p, bclo_refs0, jit_note_p):
    u_refs = (
        None
        if (al_truthy(uses_jit_p) or (lmod is None))
        else xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(lmod), None)
    )
    return xa_air_m4b_stage2_rt_from_refs(u_refs, cmod0b, uses_jit_p, bclo_refs0, None, jit_note_p, al_bool((not al_truthy(xa_cmod_o2_p(cmod0b)))))

# True iff an M4b x86-64 binary is a JIT-capable compiler host (it links the JIT runtime and exports `xa-jit-compile`),
# so it carries the `M4B_X64_JIT_V01` ELF note that `alien --jit-aln` requires.
# Get the named export's membership without rebuilding the full ordered exports list.
def xa_air_m4b_jit_note_p(uses_jit_p, cmod):
    return (
        (
            (
                (
                    lambda exports:
                        (
                            al_bool((xa_sb_get_val("xa-jit-compile", xa_cmod_xcmlocals(cmod)) is None))
                            if (exports is None)
                            else xa_str_in_list_p("xa-jit-compile", exports)
                        )
                )(xa_cmod_xcmexports(cmod))
                if al_truthy(xa_str_in_list_p("xa-jit-compile", xa_cmod_xcmfunord(cmod)))
                else None
            )
            if al_truthy(xa_sb_has_p("xa-jit-compile", xa_cmod_xcmfuns(cmod)))
            else None
        )
        if al_truthy(uses_jit_p)
        else None
    )

# M4b Stage 3: compile user AIR-L functions in parallel and append `xa_init_program`.
def xa_air_m4b_stage3_compile(lfuncs, fn_lbl_map, data_map, cmod0d, top_fn, sst2):
    f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0d), None, None)
    fpr = xa_air_par_compile_fns(head(f_sp), None, fn_lbl_map, data_map, cmod0d, None, sst2)
    cmod1 = xa_cmod_upd(head(fpr), _code, None)
    sst3 = tail(fpr)
    tpr = xa_air_compile_top_irs(tail(f_sp), fn_lbl_map, data_map, cmod1, None, None)
    ipr = xa_air_m4b_compile_init_program(head(tpr), top_fn, sst3)
    modf = head(ipr)
    sstf = xa_air_stream_irs(tail(tpr), tail(ipr))
    return cons(modf, sstf)

# Compile forms into a full-featured M4b x86-64 ELF64 binary backed completely by the AIR-compiled runtime, honoring
# `--profile` (per-function fids; the sequential path also disables inlining), `--check-contracts`, and `--trace`.
# It first tries the overlapped pipeline (`xa-air-m4b-overlap-elf`). If that raises anything, the canonical sequential
# pipeline runs instead, outside the trap, so every error (and which error wins) is exactly the canonical one.
# !caps: (!jit !io !try)
def xa_compile_air_m4b_elf_full_prof(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn):
    hd = xa_air_prep_cmod_head(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, True, xa_air_cli_tc_mode(), None, None, None)
    mod1c = al_at(hd, 0)
    mres0 = al_at(hd, 1)
    r = xa_try((lambda : xa_air_m4b_overlap_elf(mod1c, mres0, o2, prof)))
    if al_equal(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        return xa_compile_air_m4b_cmod_elf(xa_air_prep_cmod_canon_tail(mod1c, mres0, o2), prof)

# Overlapped back half of `xa-compile-air-m4b-elf-full-prof`: the pure validating type check (the `-O2` declared-type
# precheck when it applies, else the final pass's generic checker) is deferred into the parallel codegen wave as one
# more task. Every path runs a pending check before returning, and deferring changes no module, so a returned ELF is
# byte-identical to the canonical one; on any raise the caller falls back to the canonical pipeline.
# !caps: (!jit !try)
def xa_air_m4b_overlap_elf(mod1c, mres0, o2, prof):
    chk0 = (
        [sym("o2pre"), mod1c, mres0]
        if (al_truthy(o2) and al_truthy(xa_o2_precheck_applies_p(mod1c)))
        else None
    )
    tl = xa_air_prep_cmod_tail(mod1c, mres0, o2, al_bool((not (chk0 is None))), al_bool((chk0 is None)))
    chk = (tail(tl) if (chk0 is None) else chk0)
    return xa_compile_air_m4b_cmod_elf_chk(head(tl), prof, chk)

# Test whether a lowercased symbol name is one of the four JIT/sandbox builtins requiring the full runtime.
def xa_air_m4b_jit_bi_name_p(nm):
    return (
        al_equal(nm, "xa-jit-call") or
        (
            al_equal(nm, "xa-jit-sandbox") or
            (al_equal(nm, "xa-jit-sandbox-stats") or al_equal(nm, "xa-jit-sandbox-isolated"))
        )
    )

# Check whether any symbol inside an S-expression binder/pattern tree matches a JIT builtin name.
def xa_air_m4b_sexp_has_jit_bi_p(stk):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            if al_truthy(xa_air_m4b_jit_bi_name_p(str(x))):
                return True
            else:
                return xa_air_m4b_sexp_has_jit_bi_p(rem)
        elif pairp(x):
            return xa_air_m4b_sexp_has_jit_bi_p(cons(head(x), cons(tail(x), rem)))
        else:
            return xa_air_m4b_sexp_has_jit_bi_p(rem)

# Push each element of a proper or dotted expression list onto the scan worklist `stk`.
def xa_air_m4b_push_elems(xs, stk):
    if pairp(xs):
        return xa_air_m4b_push_elems(tail(xs), cons(head(xs), stk))
    else:
        return stk

# Check whether any binder LHS in a `let`/`let*`/`par-let` binding list shadows a JIT builtin name, pushing RHS expressions onto `stk`.
def xa_air_m4b_scan_let_bnds(bnds, stk):
    if (pairp(bnds) is None):
        return cons(None, stk)
    elif pairp(head(bnds)):
        b = head(bnds)
        if al_truthy(xa_air_m4b_sexp_has_jit_bi_p([head(b)])):
            return cons(True, None)
        else:
            return xa_air_m4b_scan_let_bnds(tail(bnds), xa_air_m4b_push_elems(tail(b), stk))
    else:
        return xa_air_m4b_scan_let_bnds(tail(bnds), stk)

# Check whether any `match` arm pattern shadows a JIT builtin name, pushing arm body expressions onto `stk`.
def xa_air_m4b_scan_match_arms(arms, stk):
    if (pairp(arms) is None):
        return cons(None, stk)
    elif pairp(head(arms)):
        arm = head(arms)
        if al_truthy(xa_air_m4b_sexp_has_jit_bi_p([head(arm)])):
            return cons(True, None)
        else:
            return xa_air_m4b_scan_match_arms(tail(arms), xa_air_m4b_push_elems(tail(arm), stk))
    else:
        return xa_air_m4b_scan_match_arms(tail(arms), stk)

# Push test and body expressions of every `cond` clause onto `stk` without treating clauses as call forms.
def xa_air_m4b_push_cond_cls(cls, stk):
    if (pairp(cls) is None):
        return stk
    elif pairp(head(cls)):
        return xa_air_m4b_push_cond_cls(tail(cls), xa_air_m4b_push_elems(head(cls), stk))
    else:
        return xa_air_m4b_push_cond_cls(tail(cls), stk)

# Push body expressions of every `case` clause onto `stk`, skipping quoted datum key heads.
def xa_air_m4b_push_case_cls(cls, stk):
    if (pairp(cls) is None):
        return stk
    elif pairp(head(cls)):
        return xa_air_m4b_push_case_cls(tail(cls), xa_air_m4b_push_elems(tail(head(cls)), stk))
    else:
        return xa_air_m4b_push_case_cls(tail(cls), stk)

# Scan an unquoted expression worklist for unshadowed `(xa-jit-call ...)` / `(xa-jit-sandbox* ...)` calls.
def xa_air_m4b_expr_jit_scan(stk, found):
    if (stk is None):
        return found
    else:
        x = head(stk)
        rem = tail(stk)
        if (not pairp(x)):
            return xa_air_m4b_expr_jit_scan(rem, found)
        else:
            hd = head(x)
            tl = tail(x)
            if (not symbolp(hd)):
                return xa_air_m4b_expr_jit_scan(cons(hd, xa_air_m4b_push_elems(tl, rem)), found)
            elif al_eq(hd, sym("quote")):
                return xa_air_m4b_expr_jit_scan(rem, found)
            elif ((al_eq(hd, sym("let")) or al_eq(hd, sym("let*")) or al_eq(hd, sym("par-let"))) and pairp(tl)):
                br = xa_air_m4b_scan_let_bnds(head(tl), xa_air_m4b_push_elems(tail(tl), rem))
                if al_truthy(head(br)):
                    return None
                else:
                    return xa_air_m4b_expr_jit_scan(tail(br), found)
            elif ((al_eq(hd, sym("lambda")) or al_eq(hd, sym("mv-let")) or al_eq(hd, sym("bind"))) and pairp(tl)):
                if al_truthy(xa_air_m4b_sexp_has_jit_bi_p([head(tl)])):
                    return None
                else:
                    return xa_air_m4b_expr_jit_scan(xa_air_m4b_push_elems(tail(tl), rem), found)
            elif (al_eq(hd, sym("match")) and pairp(tl)):
                mr = xa_air_m4b_scan_match_arms(tail(tl), cons(head(tl), rem))
                if al_truthy(head(mr)):
                    return None
                else:
                    return xa_air_m4b_expr_jit_scan(tail(mr), found)
            elif al_eq(hd, sym("cond")):
                return xa_air_m4b_expr_jit_scan(xa_air_m4b_push_cond_cls(tl, rem), found)
            elif (al_eq(hd, sym("case")) and pairp(tl)):
                return xa_air_m4b_expr_jit_scan(xa_air_m4b_push_case_cls(tail(tl), cons(head(tl), rem)), found)
            else:
                hn = str(hd)
                if al_equal(hn, "__xa_vec_lit"):
                    return xa_air_m4b_expr_jit_scan(rem, found)
                elif ((not al_equal(hn, "xa-jit-call")) and al_truthy(xa_air_m4b_jit_bi_name_p(hn))):
                    return xa_air_m4b_expr_jit_scan(xa_air_m4b_push_elems(tl, rem), True)
                else:
                    return xa_air_m4b_expr_jit_scan(xa_air_m4b_push_elems(tl, rem), found)

# Scan reachable module functions for any unshadowed call to a JIT builtin so full RT linking can overlap user codegen.
def xa_air_m4b_defuns_jit_call_p(names, funs):
    if (names is None):
        return None
    else:
        frec = tail(xa_sb_get(head(names), funs))
        pnames = xa_param_names_list(nth(2, frec), None)
        if ((not al_truthy(xa_air_m4b_sexp_has_jit_bi_p(pnames))) and
            al_truthy(xa_air_m4b_expr_jit_scan(nth(3, frec), None))):
            return True
        else:
            return xa_air_m4b_defuns_jit_call_p(tail(names), funs)

# Conservative zero-false-positive pre-JIT check on `cmod0`: true if a JIT host entrypoint is defined or an unshadowed JIT builtin call exists.
def xa_air_m4b_pre_jit_p(cmod0):
    funs0 = xa_cmod_xcmfuns(cmod0)
    if ((not (xa_sb_get("xa-jit-compile", funs0) is None)) or
        (not (xa_sb_get("xa-jit-compile-sandbox", funs0) is None)) or
        (not (xa_sb_get("xa_jit_compile", funs0) is None)) or
        (not (xa_sb_get("xa_jit_compile_sandbox", funs0) is None))):
        return True
    elif ((not (xa_sb_get("xa-jit-call", funs0) is None)) or
        (not (xa_sb_get("xa-jit-sandbox", funs0) is None)) or
        (not (xa_sb_get("xa-jit-sandbox-stats", funs0) is None)) or
        (not (xa_sb_get("xa-jit-sandbox-isolated", funs0) is None))):
        return None
    elif al_truthy(xa_air_m4b_expr_jit_scan(xa_cmod_xcmtops(cmod0), None)):
        return True
    else:
        return xa_air_m4b_defuns_jit_call_p(xa_cmod_xcmfunord(cmod0), funs0)

# Check whether an AIR operand list contains an `imm-sym` referencing any JIT/sandbox runtime routine or closure.
def xa_air_m4b_ops_jit_p(ops):
    if (ops is None):
        return None
    else:
        o = head(ops)
        if (pairp(o) and
            al_eq(head(o), sym("imm-sym")) and
            al_truthy(xa_air_m4b_full_runtime_ref_p(str(nth(1, o))))):
            return True
        else:
            return xa_air_m4b_ops_jit_p(tail(ops))

# Check whether any instruction in a block instruction vector references a JIT runtime symbol.
def xa_air_m4b_insts_jit_p(insts, i, n):
    if (i >= n):
        return None
    elif al_truthy(xa_air_m4b_ops_jit_p(xa_air_inst_args(al_at(insts, i)))):
        return True
    else:
        return xa_air_m4b_insts_jit_p(insts, al_wrap((i + 1)), n)

# Check whether any block of a lowered AIR function references a JIT runtime symbol.
def xa_air_m4b_blks_jit_p(blks, i, n):
    if (i >= n):
        return None
    else:
        b = al_at(blks, i)
        ins = xa_air_blk_insts(b)
        if (al_truthy(xa_air_m4b_insts_jit_p(ins, 0, al_len(ins))) or
            al_truthy(xa_air_m4b_ops_jit_p(xa_air_term_args(xa_air_blk_term(b))))):
            return True
        else:
            return xa_air_m4b_blks_jit_p(blks, al_wrap((i + 1)), n)

# Exact JIT-requirement check over already-lowered AIR-H functions (exits on first JIT reference).
def xa_air_m4b_hfuncs_jit_p(fns):
    if (fns is None):
        return None
    else:
        fn = head(fns)
        blks = xa_air_fn_blocks(fn)
        if (al_truthy(xa_air_rt_jit_fn_name_p(xa_air_fn_name(fn))) or
            al_truthy(xa_air_m4b_blks_jit_p(blks, 0, al_len(blks)))):
            return True
        else:
            return xa_air_m4b_hfuncs_jit_p(tail(fns))

# Parallel fused worker compiling a slice of already-lowered AIR-H functions (H-opt -> H2L -> L-opt -> BE -> stream).
def xa_air_m4b_par_fused_hfunc_chunk(task):
    base_id = nth(0, task)
    chunk_hfuncs = nth(1, task)
    cmodw = nth(2, task)
    data_kinds = nth(3, task)
    fn_lbl_map = nth(4, task)
    data_map = nth(5, task)
    top_fn = nth(6, task)
    wopts = nth(7, task)
    init_jit_p = nth(0, wopts)
    prof = nth(1, wopts)
    m0 = xa_cmod_upd(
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
    )
    bclo_tbl = ({} if al_truthy(init_jit_p) else xa_air_rt_bclo_table())
    target = xa_air_ra_target_x64()
    pctx = (None if (prof is None) else cons(xa_cmod_xcmfuns(m0), top_fn))
    res = xa_air_m4b_par_fused_chunk_loop(chunk_hfuncs, data_kinds, fn_lbl_map, data_map, bclo_tbl, m0, xa_stream_new(0, None), None, target, init_jit_p, {}, None, {}, None, pctx)
    mf = nth(0, res)
    csst = nth(1, res)
    sdefs = nth(2, res)
    jit0 = nth(3, res)
    bseen0 = nth(4, res)
    bacc0 = nth(5, res)
    rt_refs = nth(6, res)
    b2 = (
        cons(bseen0, bacc0)
        if al_truthy(jit0)
        else xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(mf), bclo_tbl, bseen0, bacc0)
    )
    b3 = (
        b2
        if al_truthy(jit0)
        else xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(mf), bclo_tbl, head(b2), tail(b2))
    )
    bclos = (None if al_truthy(jit0) else reverse(tail(b3)))
    jit_f = (jit0 if al_truthy(jit0) else xa_air_m4b_any_full_runtime_ref_p(bclos))
    cpos0 = head(csst)
    cpad = xa_align16_pad(cpos0)
    cpos = al_wrap((cpos0 + cpad))
    cacc = xa_push_nops(cpad, nth(2, csst))
    packed = xa_par_pack_cacc(cacc, 0, None, None)
    pchunk = [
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
    return [pchunk, jit_f, bclos, (None if al_truthy(jit_f) else rt_refs)]

# Single-worker full-JIT RT compiler running inside the unified `pmap-vec` wave: loads raw RT forms, pre-interns
# RT data, parses the template table, links all routines (with live fallback), packs bytes, and builds JIT sym candidates.
def xa_comp_rt_par_full_worker(task):
    base_id = nth(0, task)
    mod1b = nth(1, task)
    rt_fast = xa_comp_rt_full_fast()
    rt_data = nth(0, rt_fast)
    rt_rforms = nth(1, rt_fast)
    rt_fn_lbl_map = nth(3, rt_fast)
    m0a = xa_cmod_upd(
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
    )
    m0 = xa_air_preintern_data_loop(rt_data, m0a)
    tmpl = xa_comp_tmpl_index(xa_air_m4b_tmpl_texts())
    starts = xa_comp_rt_tmpl_starts(rt_rforms, tmpl, m0, None)
    res = (
        xa_comp_rt_tmpl_chunk_loop(starts, xa_cmod_xcmid(m0), m0, 0, None, None, None, None, tmpl)
        if (not (starts is None))
        else (
            lambda full_forms:
                (
                    lambda sigs:
                        (
                            lambda full_lbl_map:
                                (
                                    lambda rt_dm:
                                        (
                                            lambda target:
                                                xa_air_par_rt_lower_compile_loop(rt_rforms, "x86-64", sigs, None, full_lbl_map, rt_dm, m0, xa_stream_new(0, None), None, target, None, tmpl)
                                        )(xa_air_ra_target_x64())
                                )(xa_be_x64_build_data_map_loop(rt_data, {}))
                        )(xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(full_forms, {})))
                )(xa_air_rt_scan_mod_sigs(full_forms, xa_air_rt_default_sigs()))
        )(xa_air_rt_full_merged_forms())
    )
    mf = nth(0, res)
    csst = nth(1, res)
    cpos0 = head(csst)
    cpad = xa_align16_pad(cpos0)
    cpos = al_wrap((cpos0 + cpad))
    cacc = xa_push_nops(cpad, nth(2, csst))
    packed = xa_par_pack_cacc(cacc, 0, None, None)
    return [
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

# Unified single-wave worker dispatching user def chunks, user AIR-H chunks, the full RT worker, and a deferred
# frontend type check (`tychk`, see `xa-air-run-deferred-chk`) in one `pmap-vec`.
def xa_air_m4b_unified_worker(task):
    tag = head(task)
    if al_eq(tag, sym("tychk")):
        return xa_air_run_deferred_chk(tail(task))
    elif al_eq(tag, sym("rt-full")):
        return xa_comp_rt_par_full_worker(tail(task))
    elif al_eq(tag, sym("rt")):
        return xa_comp_rt_par_tmpl_chunk(tail(task))
    elif al_eq(tag, sym("hfn")):
        return head(xa_air_m4b_par_fused_hfunc_chunk(tail(task)))
    else:
        return head(xa_air_m4b_par_fused_chunk(tail(task)))

# Pack LPT def chunks into a list of `xa-air-m4b-par-fused-chunk` tasks (tagged with `tag` when non-nil).
def xa_air_m4b_mk_def_tasks(chunks, k, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts, tag, acc):
    if (chunks is None):
        return reverse(acc)
    else:
        raw = [
            k,
            (id0 + ((k + 1) * 10000000)),
            ((k + 1) * 1000000),
            head(chunks),
            cmodw,
            fn_sigs,
            fn_lbl_map0,
            top_fn,
            wopts
        ]
        item = (raw if (tag is None) else cons(tag, raw))
        return xa_air_m4b_mk_def_tasks(tail(chunks), al_wrap((k + 1)), id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts, tag, cons(item, acc))

# Pack LPT AIR-H function chunks into a list of `xa-air-m4b-par-fused-hfunc-chunk` tasks (tagged with `tag` when non-nil).
def xa_air_m4b_mk_hfn_tasks(chunks, k, id0, cmodw, data_kinds, fn_lbl_map, data_map, top_fn, wopts, tag, acc):
    if (chunks is None):
        return reverse(acc)
    else:
        raw = [(id0 + ((k + 1) * 10000000)), head(chunks), cmodw, data_kinds, fn_lbl_map, data_map, top_fn, wopts]
        item = (raw if (tag is None) else cons(tag, raw))
        return xa_air_m4b_mk_hfn_tasks(tail(chunks), al_wrap((k + 1)), id0, cmodw, data_kinds, fn_lbl_map, data_map, top_fn, wopts, tag, cons(item, acc))

# `pmap-vec` worker for a non-JIT fused wave: `(tychk . chk)` runs a deferred type check, `(rtprep . task)` the runtime
# preparation (`xa-air-m4b-rt-prep`), and `(hfn . task)` and `(def . task)` return the complete fused AIR-H / def chunk
# results.
def xa_air_m4b_chk_wave_worker(task):
    tag = head(task)
    if al_eq(tag, sym("tychk")):
        return xa_air_run_deferred_chk(tail(task))
    elif al_eq(tag, sym("rtprep")):
        return xa_air_m4b_rt_prep(tail(task))
    elif al_eq(tag, sym("hfn")):
        return xa_air_m4b_par_fused_hfunc_chunk(tail(task))
    else:
        return xa_air_m4b_par_fused_chunk(tail(task))

# Runtime work a shaken static M4b compile needs from no user runtime reference, run as one more task of the fused user
# wave (a worker that finished its chunks takes it while the slowest chunk finishes) instead of on the critical path
# after the wave: the trampoline stream at the static code offset, the parsed non-PAL portable data records with their
# builtin closures, the builtin closures of a module's data and quotes and of AIR data, the template index and the
# template reachability closure of the roots every static ELF keeps (nil without complete templates). Transferring
# them back costs the main thread far less than building them. `task` is (cmodp-or-nil ir-data-or-nil cli-main-p o2-p).
# Returns #(trampoline-sst data-items cmod-bclos data-bclos visited index cli-main-p compact-p).
def xa_air_m4b_rt_prep(task):
    return xa_air_m4b_rt_prep_index(task, xa_comp_tmpl_index(xa_air_m4b_tmpl_texts()))

# `xa-air-m4b-rt-prep` over a given template index (the template generator checks freshly built tables with it).
def xa_air_m4b_rt_prep_index(task, index):
    cmodp = nth(0, task)
    md = nth(1, task)
    cli_main_p = nth(2, task)
    bclo_tbl = xa_air_rt_bclo_table()
    pal = xa_air_rt_pal_data()
    compact_p = al_bool((not al_truthy(nth(3, task))))
    li = xa_air_m4b_tmpl_standalone_link_info(index, compact_p)
    return [
        xa_stream_add_ir(xa_air_m4b_trampoline_ir_opts(cli_main_p), 4194304, xa_stream_new(176, None)),
        xa_air_rt_static_data_items(
            xa_air_rt_full_data_forms_pal(pal),
            xa_air_m4b_static_pal_labels(pal),
            bclo_tbl,
            None
        ),
        (None if (cmodp is None) else xa_air_rt_collect_bclo_refs(None, cmodp)),
        (None if (md is None) else reverse(tail(xa_air_rt_scan_sexp_bclos(md, bclo_tbl, {}, None)))),
        (
            None
            if (li is None)
            else xa_air_m4b_tmpl_reach(
                xa_air_m4b_tmpl_err_roots(
                    head(li),
                    xa_rev_prepend(xa_air_rt_shake_core_roots(), xa_air_m4b_static_rt_roots())
                ),
                {},
                nth(2, li),
                head(tail(li)),
                bclo_tbl,
                index
            )
        ),
        index,
        cli_main_p,
        compact_p
    ]

# The PAL-only data labels a static x86-64 ELF drops unconditionally (keeping `rt_d_ffi_*` gated by `rt_ffi_trap_msg`).
def xa_air_m4b_static_pal_labels(pal):
    if al_truthy(xa_air_rt_static_target_p("x86-64")):
        return xa_air_rt_pal_nonffi_label_set(pal, {})
    else:
        return {}

# Collect `v[i..k)` into a fresh vector, walking `k` down (used to drop the deferred-check slot from wave results).
def xa_air_vec_from_loop(v, i, k, acc):
    if (k <= i):
        return xa_air_list_to_vec(acc)
    else:
        return xa_air_vec_from_loop(v, i, al_wrap((k - 1)), cons(al_at(v, al_wrap((k - 1))), acc))

# Results of a fused wave `tasks` (`hfn` or `def` chunk tasks) plus the runtime preparation task `prep`
# ((cmodp ir-data), see `xa-air-m4b-rt-prep`) queued after the chunks. A pending deferred type check `chk` runs as the
# last task, so the heaviest (first) chunk still starts at once on the calling thread; any wave error sends
# `xa-compile-air-m4b-elf-full-prof` to its canonical fallback, so a type error still outranks every codegen trap.
# Returns (chunk-results . preparation).
def xa_air_m4b_pmap_fused(tasks, tag, chk, prep):
    n = al_len(tasks)
    tail_2 = cons(cons(sym("rtprep"), prep), (None if (chk is None) else [cons(sym("tychk"), chk)]))
    rv = pmap_vec(
        xa_air_m4b_chk_wave_worker,
        xa_air_list_to_vec(xa_air_m4b_tag_tasks_loop(tasks, tag, al_wrap((n - 1)), tail_2))
    )
    return cons(xa_air_vec_from_loop(rv, 0, n, None), al_at(rv, n))

# Tag every task of `tasks[0..i]` with `tag`, preserving order.
def xa_air_m4b_tag_tasks_loop(tasks, tag, i, acc):
    if (i < 0):
        return acc
    else:
        return xa_air_m4b_tag_tasks_loop(tasks, tag, al_wrap((i - 1)), cons(cons(tag, al_at(tasks, i)), acc))

# Execute User chunks, optional Top chunk, and the single full RT worker in ONE `pmap-vec` wave for full-JIT builds,
# hiding all RT loading, template indexing, and linking completely behind user codegen, then emit the deterministic ELF64.
# A pending deferred type check `chk` rides the same wave as its last task (see `xa-air-m4b-pmap-fused`).
def xa_air_m4b_finish_unified_jit(cmodp, top_fn, user_tasks, top_task, k_user, id_base, chk):
    has_top = al_bool((not (top_task is None)))
    rt_off = (al_wrap((k_user + 1)) if al_truthy(has_top) else k_user)
    cmodw_rt = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp))
    id_rt = (id_base + ((rt_off + 3) * 10000000))
    rt_task = cons(sym("rt-full"), [id_rt, cmodw_rt])
    tail_tasks = ([top_task, rt_task] if al_truthy(has_top) else [rt_task])
    all_list = xa_append_fast(user_tasks, tail_tasks)
    res_vec = (
        pmap_vec(xa_air_m4b_unified_worker, xa_air_list_to_vec(all_list))
        if (chk is None)
        else (
            lambda rv:
                xa_air_vec_from_loop(rv, 0, al_wrap((al_len(rv) - 1)), None)
        )(pmap_vec(
                xa_air_m4b_unified_worker,
                xa_air_list_to_vec(xa_append_fast(all_list, [cons(sym("tychk"), chk)]))
            ))
    )
    jit_note_p = xa_air_m4b_jit_note_p(True, cmodp)
    sst0 = xa_stream_new((xa_elf_air_jit_code_off() if al_truthy(jit_note_p) else 176), None)
    sst1a = xa_stream_add_ir(xa_air_m4b_trampoline_ir(), 4194304, sst0)
    sst1 = xa_stream_add_ir(xa_air_m4b_jit_compat_ir(), 4194304, sst1a)
    rpos0 = head(sst1)
    rpad0 = xa_align16_pad(rpos0)
    rpr = xa_par_merge_chunks_range(res_vec, rt_off, al_wrap((rt_off + 1)), cmodp, 4194304, al_wrap((rpos0 + rpad0)), nth(1, sst1), xa_push_nops(rpad0, nth(2, sst1)), xa_cmod_xcmcold(cmodp), xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp), True)
    cmod0d = head(rpr)
    sst2 = tail(rpr)
    rt_jit_cands = nth(11, al_at(res_vec, rt_off))
    bclo_refs = map_keys(xa_air_rt_bclo_table())
    rt_data0 = xa_air_m4b_rt_data_opts(bclo_refs, None)
    def_lbls = xa_air_m4b_collect_data_lbls(rt_data0, xa_lbl_put("xa_bss_base", True, nth(1, sst2)))
    jit_syms = xa_air_rt_filter_defined_syms(rt_jit_cands, def_lbls, None)
    upos0 = head(sst2)
    upad0 = xa_align16_pad(upos0)
    fpr = xa_par_merge_chunks_range(res_vec, 0, k_user, cmod0d, 4194304, al_wrap((upos0 + upad0)), nth(1, sst2), xa_push_nops(upad0, nth(2, sst2)), xa_cmod_xcmcold(cmod0d), xa_cmod_xcmsyms(cmod0d), xa_cmod_xcmsymord(cmod0d), xa_cmod_xcmstrs(cmod0d), xa_cmod_xcmstrord(cmod0d), xa_cmod_xcmbigs(cmod0d), xa_cmod_xcmbigord(cmod0d), xa_cmod_xcmquos(cmod0d), xa_cmod_xcmdata(cmod0d), True)
    top_cres = (al_at(res_vec, k_user) if al_truthy(has_top) else None)
    cmod1a = xa_cmod_upd(head(fpr), _code, None)
    cmod1b = (cmod1a if (top_cres is None) else xa_air_merge_chunk_cmod(top_cres, cmod1a))
    cmod1 = xa_cmod_upd(cmod1b, _id, (id_base + ((rt_off + 5) * 10000000)))
    sst3 = tail(fpr)
    iq = xa_air_m4b_compile_init_program_qs(cmod1, top_fn, sst3)
    ipr = head(iq)
    modf = head(ipr)
    sstf0 = tail(ipr)
    sstf = (sstf0 if (top_cres is None) else xa_air_append_chunk_code(top_cres, 4194304, sstf0))
    rtdata = xa_air_m4b_rt_data_opts(bclo_refs, jit_syms)
    udata = xa_air_m4b_user_data_qs(modf, tail(iq))
    return xa_dwarf_finish_elf(
        modf,
        sstf,
        rtdata,
        udata,
        (("M4B_X64_" + "JIT_V01") if al_truthy(jit_note_p) else None)
    )

# Compile already-lowered AIR-H functions in a parallel fused pipeline (LPT chunks + single-wave RT overlap when JIT),
# running a pending deferred type check `chk` inside the codegen wave.
def xa_air_m4b_finish_hmod_par(cmod0, top_fn, prof, hfuncs, mod_data, chk):
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs, fn_lbl_map0, 0)
    cmod0b = xa_air_emit_lam_clos(hfuncs, fn_lbl_map, top_fn, cmod0)
    data_map = xa_air_build_data_map_loop(mod_data, {})
    data_kinds = xa_air_h2l_build_data_kinds(mod_data, {})
    cmodp = xa_air_preintern_data_loop(mod_data, cmod0b)
    f_sp = xa_air_split_top_fn(hfuncs, top_fn, xa_cmod_xcmfuns(cmodp), None, None)
    u_hfns = head(f_sp)
    top_hfns = tail(f_sp)
    hjit = xa_air_m4b_hfuncs_jit_p(hfuncs)
    cmod_bclos0 = (None if al_truthy(hjit) else xa_air_rt_collect_bclo_refs(None, cmodp))
    pre_jit_p = (hjit if al_truthy(hjit) else xa_air_m4b_any_full_runtime_ref_p(cmod_bclos0))
    cmodw = xa_air_m4b_worker_cmod(cmodp, prof)
    id0 = xa_cmod_xcmid(cmodp)
    n_u = xa_list_len(u_hfns)
    nchunks = xa_air_choose_nchunks(n_u, pre_jit_p)
    u_chunks = xa_air_lpt_partition(xa_air_weight_hfns_loop(u_hfns, None), nchunks)
    k_user = xa_list_len(u_chunks)
    wopts = [pre_jit_p, prof]
    if al_truthy(pre_jit_p):
        u_tasks = xa_air_m4b_mk_hfn_tasks(u_chunks, 0, id0, cmodw, data_kinds, fn_lbl_map, data_map, top_fn, wopts, sym("hfn"), None)
        top_task = (
            None
            if (top_hfns is None)
            else cons(
                sym("hfn"),
                [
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
        )
        return xa_air_m4b_finish_unified_jit(cmodp, top_fn, u_tasks, top_task, k_user, id0, chk)
    else:
        u_tasks = xa_air_m4b_mk_hfn_tasks(u_chunks, 0, id0, cmodw, data_kinds, fn_lbl_map, data_map, top_fn, wopts, None, None)
        has_top = al_bool((not (top_hfns is None)))
        all_tasks = xa_air_list_to_vec(
            (
                xa_append_fast(
                    u_tasks,
                    [
                        [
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
                if al_truthy(has_top)
                else u_tasks
            )
        )
        wave = xa_air_m4b_pmap_fused(all_tasks, sym("hfn"), chk, [None, mod_data, xa_air_m4b_main_export_p(cmodp), xa_cmod_o2_p(cmodp)])
        raw_vec = head(wave)
        prep = tail(wave)
        top_raw = (al_at(raw_vec, k_user) if al_truthy(has_top) else None)
        unp0 = xa_air_m4b_unpack_fused_loop(raw_vec, 0, k_user, None, pre_jit_p, {}, None, {}, None, None)
        unp = (
            unp0
            if (top_raw is None)
            else (
                lambda t_unp:
                    (
                        lambda tj:
                            (
                                lambda tb:
                                    (
                                        lambda tr:
                                            [nth(0, unp0), tj, tb, tr, nth(4, t_unp)]
                                    )((None if al_truthy(tj) else xa_append_fast(nth(3, t_unp), nth(3, unp0))))
                            )((None if al_truthy(tj) else xa_air_m4b_merge_bclos(nth(2, t_unp), nth(2, unp0))))
                    )(nth(1, t_unp))
            )(xa_air_m4b_unpack_fused_loop([top_raw], 0, 1, None, nth(1, unp0), {}, None, {}, None, nth(4, unp0)))
        )
        user_res_vec = nth(0, unp)
        top_cres = (None if (top_raw is None) else nth(0, top_raw))
        jit_chunks = nth(1, unp)
        chunk_bclos = nth(2, unp)
        u_refs = nth(3, unp)
        has_quos_p = nth(4, unp)
        md_bclos = (None if al_truthy(jit_chunks) else al_at(prep, 3))
        cmod_bclos = (None if al_truthy(jit_chunks) else cmod_bclos0)
        bclo_refs0 = (
            None
            if al_truthy(jit_chunks)
            else xa_air_m4b_merge_bclos(chunk_bclos, xa_air_m4b_merge_bclos(md_bclos, cmod_bclos))
        )
        uses_jit_p = (jit_chunks if al_truthy(jit_chunks) else xa_air_m4b_any_full_runtime_ref_p(bclo_refs0))
        jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmodp)
        cmod_rt0 = xa_cmod_upd(cmodp, _id, (id0 + ((k_user + 3) * 10000000)))
        s2 = xa_air_m4b_stage2_rt_prep(u_refs, cmod_rt0, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p, prep, al_bool((not al_truthy(xa_cmod_o2_p(cmod_rt0)))))
        cmod0d = nth(0, s2)
        sst2 = nth(1, s2)
        bclo_refs = nth(2, s2)
        jit_syms = nth(3, s2)
        pos0 = head(sst2)
        pad0 = xa_align16_pad(pos0)
        pos0a = al_wrap((pos0 + pad0))
        acc0a = xa_push_nops(pad0, nth(2, sst2))
        fpr = xa_par_merge_chunks_opts(user_res_vec, 0, cmod0d, 4194304, pos0a, nth(1, sst2), acc0a, xa_cmod_xcmcold(cmod0d), xa_cmod_xcmsyms(cmod0d), xa_cmod_xcmsymord(cmod0d), xa_cmod_xcmstrs(cmod0d), xa_cmod_xcmstrord(cmod0d), xa_cmod_xcmbigs(cmod0d), xa_cmod_xcmbigord(cmod0d), xa_cmod_xcmquos(cmod0d), xa_cmod_xcmdata(cmod0d), True)
        cmod1a = xa_cmod_upd(head(fpr), _code, None)
        cmod1 = (cmod1a if (top_cres is None) else xa_air_merge_chunk_cmod(top_cres, cmod1a))
        sst3 = tail(fpr)
        iq = xa_air_m4b_compile_init_program_qs(cmod1, top_fn, sst3)
        ipr = head(iq)
        modf = head(ipr)
        sstf0 = tail(ipr)
        sstf = (sstf0 if (top_cres is None) else xa_air_append_chunk_code(top_cres, 4194304, sstf0))
        bclo_refs_f = (
            bclo_refs
            if al_truthy(uses_jit_p)
            else xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf))
        )
        rtdata = xa_air_m4b_rt_data_opts(bclo_refs_f, jit_syms)
        udata = xa_air_m4b_user_data_qs(modf, tail(iq))
        return xa_dwarf_finish_elf(
            modf,
            sstf,
            rtdata,
            udata,
            (("M4B_X64_" + "JIT_V01") if al_truthy(jit_note_p) else None)
        )

# Single-pass `-O2` inlining driver: lowers once, applies AIR-H private inlining + 1% AIR-H size guard, and compiles once
# (a pending deferred type check `chk` rides the parallel codegen wave, else runs before sequential codegen).
def xa_air_m4b_o2_inline_single_pass(cmod, plan, chk):
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0)
    sr = xa_air_l_scan_cmod(cmod, top_fn, None)
    sigs = (raise_err(tail(sr)) if al_truthy(xa_air_err_p(sr)) else nth(0, tail(sr)))
    defs = nth(1, tail(sr))
    pure_clo = xa_air_l_cmod_pure_clo_p(cmod, True)
    hd = xa_air_m4b_lower_defs_par(defs, sigs, top_fn, pure_clo)
    fns = head(hd)
    data = tail(hd)
    kinds = xa_air_opt_h_inline_build_data_kinds(data, {})
    cands = xa_air_m4b_inline_air_candidates(fns, plan, sigs, kinds, {})
    picked = (
        cons(cmod, xa_air_opt_h_inline_m4b_fns(fns, kinds))
        if al_num_eq(al_len(cands), 0)
        else (
            lambda orig_insts:
                (
                    lambda rw:
                        (
                            lambda live:
                                (
                                    lambda shaken:
                                        (
                                            lambda hfuncs_inl:
                                                (
                                                    lambda inl_insts:
                                                        (
                                                            lambda delta:
                                                                (
                                                                    lambda rt_est:
                                                                        (
                                                                            (
                                                                                lambda ord:
                                                                                    cons(xa_cmod_upd(cmod, _funord, ord), hfuncs_inl)
                                                                            )(xa_air_m4b_inline_keep_ord(xa_cmod_xcmfunord(cmod), tail(shaken), None))
                                                                            if ((delta <= 0) or ((delta * 100) <= al_wrap((orig_insts + rt_est))))
                                                                            else cons(cmod, xa_air_opt_h_inline_m4b_fns(fns, kinds))
                                                                        )
                                                                )((18000 if al_truthy(xa_air_m4b_hfuncs_jit_p(fns)) else 6000))
                                                        )(al_wrap((inl_insts - orig_insts)))
                                                )(xa_air_m4b_count_fns_insts(hfuncs_inl, 0))
                                        )(xa_air_opt_h_inline_m4b_fns(head(shaken), kinds))
                                )(xa_air_m4b_inline_shake_fns(rw, cands, live, {}, None))
                        )(xa_air_m4b_inline_live_fns(rw, cands, {}))
                )(xa_air_m4b_inline_air_fns(fns, cands, None))
        )(xa_air_m4b_count_fns_insts(fns, 0))
    )
    final_cmod = head(picked)
    final_fns = tail(picked)
    if (xa_list_len(final_fns) >= 16):
        return xa_air_m4b_finish_hmod_par(final_cmod, top_fn, None, final_fns, data, chk)
    else:
        _c = xa_air_run_deferred_chk(chk)
        return xa_air_m4b_finish_hmod(final_cmod, top_fn, None, None, True, xa_air_mk_mod("module", data, final_fns, ["target-independent"]))

# Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
# it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
# Uses single-pass AIR-H inlining + parallel fused codegen at `-O2` when private inline candidates exist.
# !caps: (!jit !try)
def xa_compile_air_m4b_cmod_elf(cmod, prof):
    return xa_compile_air_m4b_cmod_elf_chk(cmod, prof, None)

# `xa-compile-air-m4b-cmod-elf` with a pending deferred frontend type check `chk` (or `nil`), which runs as a task of
# the parallel codegen wave, or before codegen on the sequential paths.
# !caps: (!jit !try)
def xa_compile_air_m4b_cmod_elf_chk(cmod, prof, chk):
    verify_p = al_or(xa_cmod_sandbox_p(cmod), lambda: al_bool((not (xa_cmod_caps(cmod) is None))))
    enabled = (
        (
            al_bool((not al_truthy(verify_p))) and
            al_bool((not al_truthy(xa_air_m4b_no_inline_p(cmod, prof))))
        )
        if al_truthy(xa_cmod_o2_p(cmod))
        else None
    )
    plan = (xa_air_m4b_inline_plan(cmod) if al_truthy(enabled) else {})
    if (al_len(plan) > 0):
        return xa_air_m4b_o2_inline_single_pass(cmod, plan, chk)
    else:
        return xa_compile_air_m4b_cmod_elf_plan(cmod, prof, chk)

# Emit the M4b pipeline using LPT-balanced parallel fused chunks and single-wave RT overlap when JIT is detected; a
# pending deferred type check `chk` rides the codegen wave, else runs before sequential codegen.
# !caps: (!jit !try)
def xa_compile_air_m4b_cmod_elf_plan(cmod0, prof, chk):
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))))
    sb = xa_cmod_sandbox_p(cmod0)
    verify_p = (sb if al_truthy(sb) else al_bool((not (xa_cmod_caps(cmod0) is None))))
    no_inl = xa_air_m4b_no_inline_p(cmod0, prof)
    inline_p = (
        (al_bool((no_inl is None)) and al_bool((verify_p is None)))
        if al_truthy(xa_cmod_o2_p(cmod0))
        else None
    )
    par_fused_p = (al_bool((sb is None)) and (al_bool((verify_p is None)) and al_bool((n_f0 >= 64))))
    if al_truthy(par_fused_p):
        fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
        sr = xa_air_l_scan_cmod(cmod0, top_fn, None)
        if al_truthy(xa_air_err_p(sr)):
            raise RuntimeError(tail(sr))
        else:
            fn_sigs = nth(0, tail(sr))
            d_sp = xa_air_split_top_defs(nth(1, tail(sr)), top_fn, None, None)
            defs = head(d_sp)
            top_defs = tail(d_sp)
            pre_jit_p = xa_air_m4b_pre_jit_p(cmod0)
            cmodp = xa_par_preintern_loop(xa_cmod_xcmtops(cmod0), xa_par_preintern_defuns(xa_cmod_xcmfunord(cmod0), cmod0))
            cmodw = xa_air_m4b_worker_cmod(cmodp, prof)
            id0 = xa_cmod_xcmid(cmodp)
            wopts = [pre_jit_p, prof, inline_p, xa_air_l_cmod_pure_clo_p(cmod0, True)]
            nchunks = xa_air_choose_nchunks(xa_list_len(defs), pre_jit_p)
            u_chunks = xa_air_lpt_partition(xa_air_weight_defs_loop(defs, None), nchunks)
            k_user = xa_list_len(u_chunks)
            if al_truthy(pre_jit_p):
                u_tasks = xa_air_m4b_mk_def_tasks(u_chunks, 0, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts, sym("def"), None)
                top_task = (
                    None
                    if (top_defs is None)
                    else cons(
                        sym("def"),
                        [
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
                )
                return xa_air_m4b_finish_unified_jit(cmodp, top_fn, u_tasks, top_task, k_user, id0, chk)
            else:
                u_tasks = xa_air_m4b_mk_def_tasks(u_chunks, 0, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts, None, None)
                has_top = al_bool((not (top_defs is None)))
                all_tasks = xa_air_list_to_vec(
                    (
                        xa_append_fast(
                            u_tasks,
                            [
                                [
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
                        if al_truthy(has_top)
                        else u_tasks
                    )
                )
                wave = xa_air_m4b_pmap_fused(all_tasks, sym("def"), chk, [cmodp, None, xa_air_m4b_main_export_p(cmodp), xa_cmod_o2_p(cmodp)])
                raw_vec = head(wave)
                prep = tail(wave)
                top_raw = (al_at(raw_vec, k_user) if al_truthy(has_top) else None)
                unp0 = xa_air_m4b_unpack_fused_loop(raw_vec, 0, k_user, None, pre_jit_p, {}, None, {}, None, None)
                unp = (
                    unp0
                    if (top_raw is None)
                    else (
                        lambda t_unp:
                            (
                                lambda tj:
                                    (
                                        lambda tb:
                                            (
                                                lambda tr:
                                                    [nth(0, unp0), tj, tb, tr, nth(4, t_unp)]
                                            )((None if al_truthy(tj) else xa_append_fast(nth(3, t_unp), nth(3, unp0))))
                                    )((None if al_truthy(tj) else xa_air_m4b_merge_bclos(nth(2, t_unp), nth(2, unp0))))
                            )(nth(1, t_unp))
                    )(xa_air_m4b_unpack_fused_loop([top_raw], 0, 1, None, nth(1, unp0), {}, None, {}, None, nth(4, unp0)))
                )
                user_res_vec = nth(0, unp)
                top_cres = (None if (top_raw is None) else nth(0, top_raw))
                jit_chunks = nth(1, unp)
                chunk_bclos = nth(2, unp)
                u_refs = nth(3, unp)
                has_quos_p = nth(4, unp)
                cmod_bclos = (None if al_truthy(jit_chunks) else al_at(prep, 2))
                bclo_refs0 = (None if al_truthy(jit_chunks) else xa_air_m4b_merge_bclos(chunk_bclos, cmod_bclos))
                uses_jit_p = (jit_chunks if al_truthy(jit_chunks) else xa_air_m4b_any_full_runtime_ref_p(bclo_refs0))
                jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmodp)
                cmod_rt0 = xa_cmod_upd(cmodp, _id, (id0 + ((k_user + 3) * 10000000)))
                s2 = xa_air_m4b_stage2_rt_prep(u_refs, cmod_rt0, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p, prep, al_bool((not al_truthy(xa_cmod_o2_p(cmod_rt0)))))
                cmod0d = nth(0, s2)
                sst2 = nth(1, s2)
                bclo_refs = nth(2, s2)
                jit_syms = nth(3, s2)
                pos0 = head(sst2)
                pad0 = xa_align16_pad(pos0)
                pos0a = al_wrap((pos0 + pad0))
                acc0a = xa_push_nops(pad0, nth(2, sst2))
                fpr = xa_par_merge_chunks_opts(user_res_vec, 0, cmod0d, 4194304, pos0a, nth(1, sst2), acc0a, xa_cmod_xcmcold(cmod0d), xa_cmod_xcmsyms(cmod0d), xa_cmod_xcmsymord(cmod0d), xa_cmod_xcmstrs(cmod0d), xa_cmod_xcmstrord(cmod0d), xa_cmod_xcmbigs(cmod0d), xa_cmod_xcmbigord(cmod0d), xa_cmod_xcmquos(cmod0d), xa_cmod_xcmdata(cmod0d), True)
                cmod1a = xa_cmod_upd(head(fpr), _code, None)
                cmod1 = (cmod1a if (top_cres is None) else xa_air_merge_chunk_cmod(top_cres, cmod1a))
                sst3 = tail(fpr)
                iq = xa_air_m4b_compile_init_program_qs(cmod1, top_fn, sst3)
                ipr = head(iq)
                modf = head(ipr)
                sstf0 = tail(ipr)
                sstf = (sstf0 if (top_cres is None) else xa_air_append_chunk_code(top_cres, 4194304, sstf0))
                bclo_refs_f = (
                    bclo_refs
                    if al_truthy(uses_jit_p)
                    else xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf))
                )
                rtdata = xa_air_m4b_rt_data_opts(bclo_refs_f, jit_syms)
                udata = xa_air_m4b_user_data_qs(modf, tail(iq))
                return xa_dwarf_finish_elf(
                    modf,
                    sstf,
                    rtdata,
                    udata,
                    (("M4B_X64_" + "JIT_V01") if al_truthy(jit_note_p) else None)
                )
    else:
        _c = xa_air_run_deferred_chk(chk)
        lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["module", True, None])
        hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
        return xa_air_m4b_finish_hmod(cmod0, top_fn, prof, inline_p, no_inl, hmod)

# Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data.
def xa_air_m4b_finish_hmod(cmod0, top_fn, prof, inline_p, no_inl, hmod):
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    hfuncs0 = xa_air_mod_funcs(hmod)
    mod_data = xa_air_mod_data(hmod)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0)
    cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0)
    data_map = xa_air_build_data_map_loop(mod_data, {})
    hfuncs1 = (
        xa_air_opt_h_inline_m4b_fns(hfuncs0, xa_air_opt_h_inline_build_data_kinds(mod_data, {}))
        if al_truthy(inline_p)
        else hfuncs0
    )
    hmod1 = (
        xa_air_mk_mod(xa_air_mod_name(hmod), mod_data, hfuncs1, xa_air_mod_attrs(hmod))
        if al_truthy(inline_p)
        else hmod
    )
    lmod0 = xa_air_opt_compile_hmod_opts(None, hmod1, (inline_p if al_truthy(inline_p) else no_inl))
    lmod = (
        lmod0
        if (prof is None)
        else xa_air_mk_mod(
            xa_air_mod_name(lmod0),
            xa_air_mod_data(lmod0),
            xa_air_attach_prof_fids_loop(xa_air_mod_funcs(lmod0), xa_cmod_xcmfuns(cmod0b), top_fn, None),
            xa_air_mod_attrs(lmod0)
        )
    )
    bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b)
    uses_jit_p = xa_air_m4b_mod_uses_jit_p(lmod, bclo_refs0)
    jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmod0b)
    s2 = xa_air_m4b_stage2_rt_opts(lmod, cmod0b, uses_jit_p, bclo_refs0, jit_note_p)
    cmod0d = nth(0, s2)
    sst2 = nth(1, s2)
    bclo_refs = nth(2, s2)
    jit_syms = nth(3, s2)
    ipr = xa_air_m4b_stage3_compile(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod0d, top_fn, sst2)
    modf = head(ipr)
    sstf = tail(ipr)
    bclo_refs_f = (
        bclo_refs
        if al_truthy(uses_jit_p)
        else xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf))
    )
    rtdata = xa_air_m4b_rt_data_opts(bclo_refs_f, jit_syms)
    udata = xa_build_user_data_pooled(modf)
    return xa_dwarf_finish_elf(
        modf,
        sstf,
        rtdata,
        udata,
        (("M4B_X64_" + "JIT_V01") if al_truthy(jit_note_p) else None)
    )

# Default-option M4b build (no profiling, contracts, or tracing).
# !caps: (!jit !io !try)
def xa_compile_air_m4b_elf_full(forms, caps_str, shk, pure, o2):
    return xa_compile_air_m4b_elf_full_prof(forms, caps_str, shk, None, pure, o2, None, None)

# Compile forms into a packed shaken M4b AIR-runtime ELF64 binary.
# !caps: (!jit !io !try)
def xa_compile_air_m4b_elf_packed(forms):
    return xa_compile_air_m4b_elf_full(forms, "all", True, True, None)

# Compile forms at `-O2` into a packed shaken M4b AIR-runtime ELF64 binary (the `alien -O2` build).
# !caps: (!jit !io !try)
def xa_compile_air_m4b_elf_o2(forms):
    return xa_compile_air_m4b_elf_full(forms, "all", True, True, True)

# Compile forms into a packed shaken M4b AIR-runtime ELF64 binary with runtime `requires`/`ensures` checks enabled.
# !caps: (!jit !io !try)
def xa_compile_air_m4b_elf_contracts(forms):
    return xa_compile_air_m4b_elf_full_prof(forms, "all", True, None, True, None, True, None)

# `-O2` twin of `xa-compile-air-m4b-elf-contracts` (runtime contract checks on the `-O2` build).
# !caps: (!jit !io !try)
def xa_compile_air_m4b_elf_contracts_o2(forms):
    return xa_compile_air_m4b_elf_full_prof(forms, "all", True, None, True, True, True, None)

# Compile the trusted `tools/xa_eval_ext.aln` evaluator into a packed M4b ELF64 binary with the host actor stash ops
# (`__xa_recv_stash_take` / `__xa_recv_stash_put`) admitted; every other source keeps rejecting them.
# !caps: (!jit !io !try)
def xa_compile_air_m4b_elf_eval(forms):
    tc_mode = (True if al_truthy(xa_cli_no_typecheck_p()) else (sym("strict") if al_truthy(xa_cli_strict_types_p()) else None))
    return xa_compile_air_m4b_cmod_elf(xa_air_prep_cmod_core(forms, "all", True, None, True, None, None, None, True, tc_mode, None, True, None), None)

# Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary.
# !caps: (!jit !io !try)
def xa_compile_air_m4b_elf(forms):
    packed = xa_compile_air_m4b_elf_packed(forms)
    return xa_chunks_to_hex_loop(tail(packed), None)

# Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
# no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
def xa_daemon_prefix():
    return None

# Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
# prefix is unused).
# !caps: (!jit !io !try)
def xa_daemon_compile(forms, _pfx):
    return xa_compile_air_m4b_elf_packed(forms)

# Parse a dotted major.minor[.patch] Apple version string into packed Mach-O LC_BUILD_VERSION u32 (0 if nil/empty).
def xa_obj_parse_ver_parts(s, i, n, cur, parts):
    if (i >= n):
        return reverse(cons(cur, parts))
    else:
        c = al_at(s, i)
        if al_num_eq(c, 46):
            return xa_obj_parse_ver_parts(s, al_wrap((i + 1)), n, 0, cons(cur, parts))
        else:
            return xa_obj_parse_ver_parts(s, al_wrap((i + 1)), n, al_wrap((al_wrap((cur * 10)) + al_wrap((c - 48)))), parts)

# Convert an optional version string ("14.0" / "17.2.1") or integer into Mach-O packed u32 version.
def xa_obj_parse_ver(v):
    if (v is None):
        return 0
    elif numberp(v):
        return v
    elif ((not stringp(v)) or al_num_eq(al_len(v), 0)):
        return 0
    else:
        ps = xa_obj_parse_ver_parts(v, 0, al_len(v), 0, None)
        maj = (head(ps) if pairp(ps) else 0)
        min_2 = (head(tail(ps)) if (pairp(ps) and pairp(tail(ps))) else 0)
        pat = (head(tail(tail(ps))) if (pairp(ps) and pairp(tail(ps)) and pairp(tail(tail(ps)))) else 0)
        return xa_macho_pack_ver(maj, min_2, pat)

# Extract lowercased alien-fn names from export-c declarations so tree-shaking retains all C-exported roots.
def xa_obj_export_fn_names(exps, acc):
    if (exps is None):
        return reverse(acc)
    else:
        afn = string_downcase(str(xa_ffi_exp_alien_fn(head(exps))))
        return xa_obj_export_fn_names(tail(exps), cons(afn, acc))

# Extract C symbol names from export-c declarations for object-file global symbol table export.
def xa_obj_export_c_syms(exps, acc):
    if (exps is None):
        return reverse(acc)
    else:
        return xa_obj_export_c_syms(tail(exps), cons(xa_ffi_exp_c_sym(head(exps)), acc))

# Extract lowercased Alien function names from static ffi-callback descriptors for tree-shaker rooting.
def xa_obj_cb_fn_names(cbs, acc):
    if (cbs is None):
        return reverse(acc)
    else:
        afn = string_downcase(str(nth(1, head(cbs))))
        return xa_obj_cb_fn_names(tail(cbs), cons(afn, acc))

# Prepare a cmod for multi-target --out-obj compilation with mt-opts attached and export-c, callback, and
# standalone C-main entry (`xa-cli-main`/`main` outside --lib) roots preserved; `&rest` calls are normalized before the
# `-O2` arity precheck and the `apply` proper-list guard prelude is kept, exactly as in `xa-air-prep-cmod-head`.
# !caps: (!jit !try)
def xa_air_prep_cmod_mt(forms, caps_str, shk, o2, contracts, tc_mode, mt_opts):
    return xa_air_prep_cmod_mt_stash(forms, caps_str, shk, o2, contracts, tc_mode, mt_opts, None)

# `xa-air-prep-cmod-mt` with `allow-stash` admitting the host actor stash ops (`__xa_recv_stash_take` /
# `__xa_recv_stash_put`) like `xa-compile-air-m4b-elf-eval`, for the trusted `tools/xa_eval_ext.aln` evaluator object.
# !caps: (!jit !try)
def xa_air_prep_cmod_mt_stash(forms, caps_str, shk, o2, contracts, tc_mode, mt_opts, allow_stash):
    cspec = xa_parse_caps_spec(caps_str)
    cflags0 = ([contracts, cspec, None, None] if (al_truthy(contracts) or (not (cspec is None))) else None)
    strict_tc = al_eq(tc_mode, sym("strict"))
    no_tc = (al_bool((not al_truthy(strict_tc))) and al_bool((not (tc_mode is None))))
    cflags1 = xa_cflags_with_tc(cflags0, no_tc, strict_tc)
    cflags = xa_cflags_with_mt(cflags1, mt_opts)
    upm = xa_expand_user_macros_pm(forms, allow_stash, None)
    uforms = head(upm)
    has_user_std = al_bool((not (xa_prep_user_std_defs(uforms, None) is None)))
    hmask = xa_air_needed_hook_mask(uforms, True, has_user_std)
    needs_plp = xa_air_rest_apply_plp_p(uforms)
    need_embed = (
        has_user_std
        if al_truthy(has_user_std)
        else (needs_plp if al_truthy(needs_plp) else al_bool((not al_num_eq((hmask & 96), 0))))
    )
    pforms = xa_mod_localize_gen_privs(xa_prep_forms_opts(uforms, need_embed, allow_stash), tail(upm))
    std_roots0a = xa_air_std_roots(True, (0 if al_truthy(shk) else hmask), None)
    std_roots0 = (cons("xa-std-proper-list-p", std_roots0a) if al_truthy(needs_plp) else std_roots0a)
    mod0a = xa_cmod_new()
    xcmo2 = [o2, None, None, cflags]
    mod0 = xa_cmod_upd(mod0a, _prof, None, _pure, True, _o2, xcmo2)
    mod1 = xa_rstl_lower_cmod(xa_scan_top_loop_pre(pforms, mod0))
    ffi = xa_cmod_ffi(mod1)
    exps = (tail(ffi) if pairp(ffi) else None)
    cbs = xa_ffi_collect_callbacks(mod1)
    exp_roots = xa_obj_export_fn_names(exps, None)
    cb_roots = xa_obj_cb_fn_names(cbs, None)
    ent_roots = (["xa-cli-main", "main"] if (pairp(mt_opts) and (nth(2, mt_opts) is None)) else None)
    std_roots = xa_append_fast(ent_roots, xa_append_fast(cb_roots, xa_append_fast(exp_roots, std_roots0)))
    mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, al_bool((shk is None))))
    mod1s = xa_air_shake_mod(mod1u, shk, std_roots, has_user_std)
    _dead = xa_air_check_dropped_user_fns(mod1u, mod1s)
    mod1c = xa_check_caps_mod(
        (
            mod1s
            if ((shk is None) or (xa_cmod_caps(mod1s) is None))
            else xa_check_fn_caps_mod(mod1s, True)
        )
    )
    mres0 = (
        xa_o2_mres_build(xa_cmod_xcmfunord(mod1c), xa_cmod_xcmfuns(mod1c), None)
        if al_truthy(o2)
        else None
    )
    prety = (xa_o2_precheck_types_with(mod1c, mres0) if al_truthy(o2) else None)
    mod1pre = (xa_o2_precheck_mod_with(mod1c, mres0) if al_truthy(o2) else mod1c)
    mod1t = (
        nth(0, xa_o2_transform_mod_mres_opts(mod1pre, mres0, al_bool((not (prety is None)))))
        if al_truthy(o2)
        else mod1pre
    )
    return xa_trace_cache_retcounts(xa_infer_types_mod_opts(mod1t, al_bool((prety is None)), True))

# Build the extra runtime root list required by --out-obj (--lib lifecycle, FFI marshalers, PAL, and main init).
# BigInt literals and quoted constants (xa_init_program decodes them with rt_cstr_to_num) add that root in
# xa-obj-rt-roots-for; `rt_w2p_alloc_vec_nil` and `rt_rem_slot` build a quoted vector too wide for init-frame staging.
def xa_obj_rt_extra_roots(lib_p, has_ffi_p, bclo_flbls):
    base = [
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
    ]
    ffi_roots = (
        [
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
        if al_truthy(has_ffi_p)
        else None
    )
    mode_roots = (
        [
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
        if al_truthy(lib_p)
        else ["rt_init_main_tc"]
    )
    return xa_append_fast(bclo_flbls, xa_append_fast(mode_roots, xa_append_fast(ffi_roots, base)))

# Extend the --out-obj runtime roots with the xa_init_program roots of xa-obj-init-rt-roots (rt_cstr_to_num whenever
# cmod interned BigInt literals or quoted constants).
def xa_obj_rt_roots_for(cmod, lib_p, has_ffi_p, bclo_flbls):
    return xa_append_fast(xa_obj_init_rt_roots(cmod), xa_obj_rt_extra_roots(lib_p, has_ffi_p, bclo_flbls))

# Build the set of legitimate external symbols of a relocatable object: every libc/libSystem symbol the runtime
# imports (PAL call-ext targets) plus the user's extern-c C symbols.
def xa_obj_allowed_exts(exts):
    m0 = xa_obj_str_set_loop(xa_air_rt_pal_import_names(), {})
    return xa_obj_str_set_loop(xa_obj_extern_c_syms(exts, None), m0)

# Target-aware xa-obj-allowed-exts: Windows objects also import the Win32 PAL symbols (kernel32 and friends) and the
# GetLastError/SetLastError pair the Win64 entry wrappers call to preserve the caller's last-error value.
def xa_obj_allowed_exts_td(exts, td):
    m = xa_obj_allowed_exts(exts)
    if ((not (td is None)) and al_truthy(xa_air_rt_target_windows_p(td))):
        return xa_obj_str_set_loop(cons("GetLastError", cons("SetLastError", xa_air_rt_pal_win_import_names())), m)
    else:
        return m

# Insert every string of xs into map m as a key mapped to t.
def xa_obj_str_set_loop(xs, m):
    if (xs is None):
        return m
    else:
        return xa_obj_str_set_loop(tail(xs), map_put(m, head(xs), True))

# Collect the C symbols of extern-c declarations.
def xa_obj_extern_c_syms(exts, acc):
    if (exts is None):
        return reverse(acc)
    else:
        return xa_obj_extern_c_syms(tail(exts), cons(xa_ffi_ext_c_sym(head(exts)), acc))

# Fail closed at compile time when an undefined reference is not a runtime import or user extern-c symbol: a
# missing internal rt_*/xa_* routine or label must never become an undefined import resolved by the host link.
def xa_obj_check_exts(ext_syms, allowed):
    if (ext_syms is None):
        return True
    elif (head(ext_syms) in allowed):
        return xa_obj_check_exts(tail(ext_syms), allowed)
    else:
        raise RuntimeError(("xa-compile-air-obj: unresolved internal symbol " + (str(head(ext_syms)) + " (not a runtime libc import or extern-c symbol)")))

# Reject extern-c C symbols that name a label defined inside the object: the call would bind to the internal
# routine with the C ABI instead of the foreign function.
def xa_obj_check_extern_collisions(exts, def_m):
    if (exts is None):
        return True
    elif (xa_ffi_ext_c_sym(head(exts)) in def_m):
        raise RuntimeError(("FFI error: extern-c symbol " + (xa_ffi_ext_c_sym(head(exts)) + " collides with an internal symbol of the compiled object")))
    else:
        return xa_obj_check_extern_collisions(tail(exts), def_m)

# Fail closed when an exported global name (export-c or lifecycle/main symbol, the keys of watch) is defined twice
# in a normalized x86-64 IR stream: an export colliding with an internal label would otherwise silently resolve to
# whichever definition the assembler saw last. Returns the updated seen map.
def xa_obj_x64_check_dup_labels(insts, watch, seen):
    if (insts is None):
        return seen
    else:
        ins = head(insts)
        if (pairp(ins) and al_num_eq(head(ins), 0) and (nth(1, ins) in watch)):
            lbl = nth(1, ins)
            if (lbl in seen):
                raise RuntimeError(("FFI error: exported symbol " + (str(lbl) + " collides with an internal symbol")))
            else:
                return xa_obj_x64_check_dup_labels(tail(insts), watch, map_put(seen, lbl, True))
        else:
            return xa_obj_x64_check_dup_labels(tail(insts), watch, seen)

# AArch64 twin of xa-obj-x64-check-dup-labels over `(lbl NAME)` code/data forms.
def xa_obj_a64_check_dup_labels(forms, watch, seen):
    if (forms is None):
        return seen
    else:
        f = head(forms)
        if (pairp(f) and al_eq(head(f), sym("lbl")) and (nth(1, f) in watch)):
            lbl = nth(1, f)
            if (lbl in seen):
                raise RuntimeError(("FFI error: exported symbol " + (str(lbl) + " collides with an internal symbol")))
            else:
                return xa_obj_a64_check_dup_labels(tail(forms), watch, map_put(seen, lbl, True))
        else:
            return xa_obj_a64_check_dup_labels(tail(forms), watch, seen)

# Insert the car of every (label . offset) pair (relocated .bss buffers) into map m as a key mapped to t.
def xa_obj_pair_key_set(pairs, m):
    if (pairs is None):
        return m
    else:
        return xa_obj_pair_key_set(tail(pairs), map_put(m, head(head(pairs)), True))

# Index every `(lbl NAME)` of an AArch64 code/data form list into map m.
def xa_obj_a64_label_set(forms, m):
    if (forms is None):
        return m
    else:
        f = head(forms)
        return xa_obj_a64_label_set(tail(forms), (map_put(m, nth(1, f), True) if (pairp(f) and al_eq(head(f), sym("lbl"))) else m))

# Runtime roots the generated `xa_init_program` needs beyond the user module: `rt_cstr_to_num` parses BigInt literals
# (standalone or inside quoted constants), matching the `--out-elf` root rule.
def xa_obj_init_rt_roots(cmod):
    if ((xa_cmod_xcmbigord(cmod) is None) and (xa_cmod_xcmquos(cmod) is None)):
        return None
    else:
        return ["rt_cstr_to_num"]

# Resolve an export-c alien-fn symbol to its mangled AIR function label from fn-lbl-map.
def xa_obj_resolve_fn_lbl(fname, fn_lbl_map):
    k = string_downcase(str(fname))
    hit = xa_sb_get(k, fn_lbl_map)
    if (hit is None):
        raise RuntimeError(("xa-compile-air-obj: export-c function label not found: " + k))
    else:
        return head(tail(hit))

# Pick standalone C main entry label ("xa-cli-main" or "main") from fn-lbl-map, or nil if none defined.
def xa_obj_pick_entry_lbl(fn_lbl_map):
    h1 = xa_sb_get("xa-cli-main", fn_lbl_map)
    if (not (h1 is None)):
        return head(tail(h1))
    else:
        h2 = xa_sb_get("main", fn_lbl_map)
        if (not (h2 is None)):
            return head(tail(h2))
        else:
            return None

# Compile a list of AIR-L functions to x86-64 peepholed IR lists for target descriptor td, threading cmod.
# local
def xa_obj_x64_compile_fns_td_loop(funcs, fn_lbl_map, data_map, cmod, ra_tgt, td, nogc, acc):
    if (funcs is None):
        return cons(cmod, reverse(acc))
    else:
        res = xa_be_x64_compile_fn_td_nogc(head(funcs), fn_lbl_map, data_map, cmod, None, None, ra_tgt, td, nogc)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            pl = tail(res)
            return xa_obj_x64_compile_fns_td_loop(tail(funcs), fn_lbl_map, data_map, xa_cmod_upd(nth(1, pl), _code, None), ra_tgt, td, nogc, cons(xa_peephole_for_mod(nth(0, pl), nth(1, pl)), acc))

# Compile a list of AIR-L functions to x86-64 IR for td, threading module-wide nogc facts.
def xa_obj_x64_compile_fns_td(funcs, fn_lbl_map, data_map, cmod, ra_tgt, td, acc):
    return xa_obj_x64_compile_fns_td_loop(funcs, fn_lbl_map, data_map, cmod, ra_tgt, td, xa_be_x64_compute_nogc_fns(funcs), acc)

# Compile a list of AIR-L functions to x86-64 peepholed IR lists, threading cmod.
def xa_obj_x64_compile_fns(funcs, fn_lbl_map, data_map, cmod, acc):
    return xa_obj_x64_compile_fns_td(funcs, fn_lbl_map, data_map, cmod, xa_air_ra_target_x64(), None, acc)

# Flatten a list of IR instruction lists into one forward IR list tail-recursively.
def xa_obj_flatten_irs_rev(irs, acc):
    if (irs is None):
        return reverse(acc)
    else:
        return xa_obj_flatten_irs_rev(tail(irs), xa_rev_prepend(head(irs), acc))

# Emit x86-64 export-c trampolines for all exports using resolved AIR function labels from fn-lbl-map and target td.
def xa_obj_x64_emit_tramps_td(exps, lib_pfx, td, fn_lbl_map, acc):
    if (exps is None):
        return xa_obj_flatten_irs_rev(reverse(acc), None)
    else:
        d = head(exps)
        flbl = xa_obj_resolve_fn_lbl(xa_ffi_exp_alien_fn(d), fn_lbl_map)
        tir = xa_be_x64_emit_export_c_tramp_lbl_td(d, lib_pfx, flbl, td)
        return xa_obj_x64_emit_tramps_td(tail(exps), lib_pfx, td, fn_lbl_map, cons(tir, acc))

# Emit x86-64 export-c trampolines for all exports using resolved AIR function labels from fn-lbl-map.
def xa_obj_x64_emit_tramps(exps, lib_pfx, fn_lbl_map, acc):
    return xa_obj_x64_emit_tramps_td(exps, lib_pfx, None, fn_lbl_map, acc)

# Emit a GC-scannable 2-root prologue for tc-r15 mode (pushing tagged nil in slot -32 to preserve -40-slot*8 offsets).
# A frame needing more GC slots than the walkers scan fails the compile (`xa-frame-slots-check`).
def xa_obj_x64_pro_r15(nslots, acc):
    _n = xa_frame_slots_check(nslots)
    buf = xa_asm(acc, push(5))
    buf_2 = xa_asm(buf, mov_rr(5, 4))
    buf_3 = xa_asm(buf_2, push_i(nslots))
    buf_4 = xa_asm(buf_3, push(3))
    buf_5 = xa_asm(buf_4, push(14))
    buf_6 = xa_asm(buf_5, push_i(7))
    return xa_rt_pro_slots((nslots - 3), buf_6)

# Emit a 2-root epilogue for tc-r15 mode restoring r14/rbx/rsp/rbp without touching r15.
def xa_obj_x64_epi_r15(acc):
    return xa_asm(acc, mov_rm(14, 5, -24), mov_rm(3, 5, -16), mov_rr(4, 5), pop(5), ret())

# Emit x86-64 xa_init_program IR list for relocatable object builds with optional tc-r15 2-root mode.
def xa_obj_x64_init_program_ir_opts(cmod, top_fn, tc_r15_p):
    initregs = ([3, 14] if al_truthy(tc_r15_p) else [3, 14, 15])
    ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None)
    qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None)
    rquos = reverse(xa_cmod_xcmquos(qmod0))
    rq = xa_init_quotes_loop(rquos, ctx0, qmod0)
    ctx2 = head(rq)
    qmod1 = tail(rq)
    quocode = reverse(xa_cmod_xcmcode(qmod1))
    smod2 = xa_cmod_upd(qmod1, _code, None)
    objpfx = xa_cmod_xcmobjpfx(smod2)
    nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2))
    nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
    buf = xa_asm(None, label("xa_init_program"))
    buf_2 = (xa_obj_x64_pro_r15(nslots, buf) if al_truthy(tc_r15_p) else xa_rt_pro_with(nslots, 0, buf))
    buf_3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, buf_2)
    buf_4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_3)
    buf_5 = xa_rev_prepend(quocode, buf_4)
    buf_6 = xa_asm(buf_5, call("rt_freeze_const_globals"))
    topcode = (None if (xa_cmod_xcmtops(smod2) is None) else xa_asm(None, call(("xfn_" + top_fn))))
    tpr = xa_emit_init_topcode(topcode, True, smod2, buf_6)
    smod2b = tail(tpr)
    buf_7 = (xa_obj_x64_epi_r15(head(tpr)) if al_truthy(tc_r15_p) else xa_rt_epi_onto(head(tpr)))
    opt = xa_peephole_for_mod(reverse(buf_7), smod2b)
    return cons(xa_cmod_upd(smod2b, _code, None), opt)

# Emit x86-64 xa_init_program IR list for relocatable object builds, returning (cmod . ir-list).
def xa_obj_x64_init_program_ir(cmod, top_fn):
    return xa_obj_x64_init_program_ir_opts(cmod, top_fn, None)

# Index all defined labels in normalized x86-64 IR into a map.
def xa_obj_x64_collect_defs(insts, m):
    if (insts is None):
        return m
    else:
        ins = head(insts)
        if (pairp(ins) and al_num_eq(head(ins), 0)):
            return xa_obj_x64_collect_defs(tail(insts), map_put(m, nth(1, ins), True))
        else:
            return xa_obj_x64_collect_defs(tail(insts), m)

# Scan normalized x86-64 code IR for external undefined symbol references not in def-m.
def xa_obj_x64_collect_exts(insts, def_m, seen, acc):
    if (insts is None):
        return reverse(acc)
    else:
        ins = head(insts)
        op = (head(ins) if pairp(ins) else -1)
        lbl = (nth(1, ins) if (al_num_eq(op, 7) or al_num_eq(op, 9)) else (nth(2, ins) if (al_num_eq(op, 15) or al_num_eq(op, 16)) else (nth(1, ins) if al_num_eq(op, 17) else None)))
        if (stringp(lbl) and (def_m.get(lbl) is None) and (seen.get(lbl) is None)):
            return xa_obj_x64_collect_exts(tail(insts), def_m, map_put(seen, lbl, True), cons(lbl, acc))
        else:
            return xa_obj_x64_collect_exts(tail(insts), def_m, seen, acc)

# Compile a list of AIR-L functions to AArch64 IR lists for tgt-desc, threading cmod.
def xa_obj_a64_compile_fns(funcs, fn_lbl_map, data_map, cmod, ra_tgt, acc):
    if (funcs is None):
        return cons(cmod, reverse(acc))
    else:
        res = xa_be_a64_compile_fn_with_tgt(head(funcs), fn_lbl_map, data_map, cmod, None, None, ra_tgt)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            pl = tail(res)
            ir = nth(0, pl)
            ncmod = xa_be_a64_cmod_reset_code(nth(1, pl))
            return xa_obj_a64_compile_fns(tail(funcs), fn_lbl_map, data_map, ncmod, ra_tgt, cons(ir, acc))

# Emit AArch64 export-c trampolines, optionally replacing the entry with a verified leaf.
def xa_obj_a64_emit_tramps_indexed(exps, lib_pfx, tgt_desc, fn_lbl_map, lib_p, idx, lse_p, acc):
    if (exps is None):
        return xa_obj_flatten_irs_rev(reverse(acc), None)
    else:
        d = head(exps)
        flbl = xa_obj_resolve_fn_lbl(xa_ffi_exp_alien_fn(d), fn_lbl_map)
        tir = xa_be_a64_emit_export_c_tramp_lbl_opts_lse(d, lib_pfx, tgt_desc, flbl, lib_p, lse_p)
        return xa_obj_a64_emit_tramps_indexed(tail(exps), lib_pfx, tgt_desc, fn_lbl_map, lib_p, idx, lse_p, cons(xa_be_a64_leaf_tramp(d, flbl, idx, tir), acc))

# Preserve the general entry at call sites without matched AIR and MIR bodies.
def xa_obj_a64_emit_tramps_opts(exps, lib_pfx, tgt_desc, fn_lbl_map, lib_p, acc):
    return xa_obj_a64_emit_tramps_indexed(exps, lib_pfx, tgt_desc, fn_lbl_map, lib_p, None, (
        al_bool((not (tgt_desc is None))) and
        (al_equal(xa_tgt_os(tgt_desc), "darwin") or al_equal(xa_tgt_os(tgt_desc), "ios-sim"))
    ), acc)

# Emit AArch64 export-c trampolines for all exports using resolved AIR function labels from fn-lbl-map.
def xa_obj_a64_emit_tramps(exps, lib_pfx, tgt_desc, fn_lbl_map, acc):
    return xa_obj_a64_emit_tramps_opts(exps, lib_pfx, tgt_desc, fn_lbl_map, True, acc)

# Report whether an AIR function list defines the routine named nm (used to detect the Apple pthread trampoline
# placeholder that the runtime shaker kept because rt_pal_thread_spawn_tc is reachable).
def xa_obj_a64_has_fn_p(fns, nm):
    if (fns is None):
        return None
    elif al_equal(xa_air_fn_name(head(fns)), nm):
        return True
    else:
        return xa_obj_a64_has_fn_p(tail(fns), nm)

# Apple and Android objects (pthread-p): replace the fail-closed AIR rt_pal_pthread_trampoline placeholder with the
# machine-level trampoline (x28/x27/x26 setup, terminated frame chain, [tc+192] release store, zero TPIDR_EL0 writes).
# Returns (rt-fns . extra-tramp-ir); objects that never start a thread keep their runtime list and get no extra IR.
def xa_obj_a64_apple_pthread_swap(pthread_p, fns):
    if (al_truthy(pthread_p) and al_truthy(xa_obj_a64_has_fn_p(fns, "rt_pal_pthread_trampoline"))):
        return cons(xa_air_rt_pal_drop_fallback_tramp(fns, None), xa_air_rt_pal_a64_pthread_tramp_ir())
    else:
        return cons(fns, None)

# x86-64 Android (tc-r15) objects: replace the fail-closed AIR rt_pal_pthread_trampoline placeholder with the
# machine-level tc-r15 trampoline (r15/r12/r13 setup, terminated frame, [tc+192] store, zero %gs/arch_prctl).
# Returns (rt-fns . extra-tramp-ir); other x86-64 objects keep their runtime list unchanged and get no extra IR.
def xa_obj_x64_android_pthread_swap(android_p, fns):
    if (al_truthy(android_p) and al_truthy(xa_obj_a64_has_fn_p(fns, "rt_pal_pthread_trampoline"))):
        return cons(xa_air_rt_pal_drop_fallback_tramp(fns, None), xa_air_rt_pal_x64_pthread_tramp_ir())
    else:
        return cons(fns, None)

# Add the runtime routines the Darwin C main (xa-be-a64-emit-darwin-main) calls beyond the stock --out-obj roots
# (rt_sigaction_ign_pipe) to roots for Apple executables; libraries and non-Apple objects keep roots unchanged.
def xa_obj_a64_darwin_main_roots(apple_p, lib_p, roots):
    if (al_truthy(apple_p) and (not al_truthy(lib_p))):
        return cons("rt_sigaction_ign_pipe", roots)
    else:
        return roots

# Strip Linux-only rt_clone_thread (containing svc 0 and msr-tpidr) from xa-be-a64-tramp-core-ir on Apple targets.
def xa_obj_a64_strip_clone_loop(ir, acc):
    if (ir is None):
        return reverse(acc)
    elif al_equal(head(ir), [sym("lbl"), "rt_clone_thread"]):
        return reverse(cons([sym("ret")], cons([sym("movn"), 0, 0, 0], cons([sym("lbl"), "rt_clone_thread"], acc))))
    else:
        return xa_obj_a64_strip_clone_loop(tail(ir), cons(head(ir), acc))

# Return AArch64 runtime trampolines without Linux _start; strip-clone-p (Apple, Android) replaces rt_clone_thread with
# a -1 stub (zero svc on Apple, no TPIDR_EL0 write on Android). ffi-p selects the try trampoline that also unwinds
# c-str FFI buffers when a try catches a trap.
def xa_obj_a64_rt_tramps(strip_clone_p, ffi_p):
    core = (
        xa_obj_a64_strip_clone_loop(xa_be_a64_tramp_core_ir(), None)
        if al_truthy(strip_clone_p)
        else xa_be_a64_tramp_core_ir()
    )
    return xa_append_fast(core, xa_append_fast(xa_be_a64_tramp_try_ir_opts(ffi_p), xa_be_a64_tramp_sb_ir()))

# Convert frozen callback param descriptors `(name ty)` to dotted `(name . ty)` pairs for x86-64 trampolines.
def xa_obj_norm_cb_params_loop(ps, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        pair = (cons("a", p) if (not pairp(p)) else (cons(head(p), head(tail(p))) if (pairp(tail(p)) and (tail(tail(p)) is None)) else p))
        return xa_obj_norm_cb_params_loop(tail(ps), cons(pair, acc))

# Normalize frozen `xa-ffi-collect-callbacks` descriptors so `xa-be-x64-emit-callback-tramps` receives `(name . ty)` params.
def xa_obj_norm_cbs_for_x64_loop(cbs, acc):
    if (cbs is None):
        return reverse(acc)
    else:
        cb = head(cbs)
        return xa_obj_norm_cbs_for_x64_loop(tail(cbs), cons([nth(0, cb), nth(1, cb), xa_obj_norm_cb_params_loop(nth(2, cb), None), nth(3, cb)], acc))

# Return t when a standalone (non --lib) object defines export-c or ffi-callback entries needing the main-TC anchor.
def xa_obj_sa_anchor_p(lib_p, exps, cbs):
    return (al_bool((not al_truthy(lib_p))) and (pairp(exps) or pairp(cbs)))

# Return ir with the instruction list ins spliced right after the first instruction equal to pat (error if absent).
def xa_obj_ir_insert_after(ir, pat, ins, acc):
    if (ir is None):
        raise RuntimeError("xa-obj-ir-insert-after: anchor instruction not found")
    elif al_equal(head(ir), pat):
        return xa_rev_prepend(cons(head(ir), acc), xa_append_fast(ins, tail(ir)))
    else:
        return xa_obj_ir_insert_after(tail(ir), pat, ins, cons(head(ir), acc))

# Emit minimal standalone `rt_lib_enter` stub for x86-64 non-`--lib` objects that define export-c or callback entries.
# SysV reads the runtime-owned gs:[0]; tc-r15/Win64 return rt_sa_main_tc only when rsp lies inside the registered
# main-thread stack [TC[504] - 64 KiB, rt_sa_main_sp_hi) and 0 otherwise (never trusts the caller's callee-saved r15).
def xa_obj_x64_standalone_cb_enter_ir(tc_r15_p):
    if al_truthy(tc_r15_p):
        return [
            [0, "rt_lib_enter"],
            [16, 0, "rt_sa_main_tc"],
            [10, 0, 0],
            [5, "e", ".Lrt_sa_enter_fail"],
            [16, 1, "rt_sa_main_sp_hi"],
            [22, 4, 1],
            [5, "ae", ".Lrt_sa_enter_fail"],
            [2, 1, 0, 504],
            [12, 1, 65536],
            [5, "b", ".Lrt_sa_enter_ok"],
            [22, 4, 1],
            [5, "b", ".Lrt_sa_enter_fail"],
            [0, ".Lrt_sa_enter_ok"],
            [21],
            [0, ".Lrt_sa_enter_fail"],
            [4, 0, 0],
            [21]
        ]
    else:
        return [[0, "rt_lib_enter"], [70, 0, 0], [1, 2, 0], [21]]

# Zero-initialized 8-byte-aligned standalone main-TC anchor slots (x86-64 IR data forms).
def xa_obj_x64_sa_anchor_data():
    return [[50], [0, "rt_sa_main_tc"], [46, 0], [0, "rt_sa_main_sp_hi"], [46, 0]]

# Zero-initialized 8-byte-aligned standalone main-TC anchor slots (AArch64 data forms).
def xa_obj_a64_sa_anchor_data():
    return [
        [sym("align8")],
        [sym("lbl"), "rt_sa_main_tc"],
        [sym("u64"), 0],
        [sym("lbl"), "rt_sa_main_sp_hi"],
        [sym("u64"), 0]
    ]

# Register the main TC (r15) and the C main frame rsp as the standalone anchor right after rt_init_main_tc (tc-r15/Win64).
def xa_obj_x64_sa_anchor_main(main_ir):
    return xa_obj_ir_insert_after(main_ir, [9, "rt_init_main_tc"], [[17, "rt_sa_main_tc", 15], [17, "rt_sa_main_sp_hi", 4]], None)

# Register the main TC (x28) and the C main frame sp as the standalone anchor right after rt_init_main_tc (AArch64).
def xa_obj_a64_sa_anchor_main(main_ir):
    return xa_obj_ir_insert_after(main_ir, [sym("bl"), "rt_init_main_tc"], [
        [sym("adr-str-x"), 28, 16, "rt_sa_main_tc"],
        [sym("add-i"), 17, 31, 0],
        [sym("adr-str-x"), 17, 16, "rt_sa_main_sp_hi"]
    ], None)

# Emit x86-64 relocatable ELF64 or PE/COFF .obj bytes from prepared cmod, user lmod, and target options.
def xa_obj_finish_x64(cmod0, lmod, top_fn, fn_lbl_map, data_map, lib_p, lib_pfx, exps, exts, tgt_desc, nursery_bytes):
    tc_r15_p = (xa_tgt_tc_r15_p(tgt_desc) if (not (tgt_desc is None)) else None)
    win64_p = (xa_tgt_win64_abi_p(tgt_desc) if (not (tgt_desc is None)) else None)
    ra_tgt = xa_air_ra_target_for_x64_td(tgt_desc)
    bclo_tbl = xa_air_rt_bclo_table()
    bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0)
    bclo_flbls = xa_be_a64_collect_bclo_flbls(bclo_refs0, bclo_tbl, None)
    cbs = xa_ffi_collect_callbacks(cmod0)
    has_ffi = (
        al_bool((not (exps is None))) or
        (al_bool((not (exts is None))) or al_bool((not (cbs is None))))
    )
    extra_roots = xa_obj_rt_roots_for(cmod0, lib_p, has_ffi, bclo_flbls)
    rt_pr = xa_air_rt_shaken_mod_and_lbl_map_opts(tgt_desc, lmod, extra_roots, None)
    rt_mod = head(rt_pr)
    rt_lbl_map = tail(rt_pr)
    bclo_refs1 = xa_air_m4b_merge_bclos(bclo_refs0, xa_air_rt_collect_bclo_refs(rt_mod, cmod0))
    rt_mod_data = xa_air_mod_data(rt_mod)
    rt_dm = xa_air_build_data_map_loop(rt_mod_data, {})
    cmod1 = cmod0
    ur = xa_obj_x64_compile_fns_td(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod1, ra_tgt, tgt_desc, None)
    cmod2 = head(ur)
    u_irs = tail(ur)
    pswap = xa_obj_x64_android_pthread_swap((xa_tgt_android_p(tgt_desc) if (not (tgt_desc is None)) else None), xa_air_mod_funcs(rt_mod))
    rr = xa_obj_x64_compile_fns_td(head(pswap), rt_lbl_map, rt_dm, cmod2, ra_tgt, tgt_desc, None)
    cmod3 = head(rr)
    rt_irs = tail(rr)
    ipr = xa_obj_x64_init_program_ir_opts(cmod3, top_fn, tc_r15_p)
    modf = head(ipr)
    init_ir = tail(ipr)
    bclo_refs = xa_air_m4b_merge_bclos(bclo_refs1, xa_air_rt_collect_bclo_refs(None, modf))
    t0 = xa_air_m4b_tramp_clo_ir_opts(None, tc_r15_p)
    t1 = xa_air_m4b_tramp_try_unwind_ir_td(t0, tc_r15_p, (lib_p if al_truthy(lib_p) else has_ffi))
    t2 = xa_air_m4b_tramp_par_sb_ir_td(t1, tc_r15_p, (xa_tgt_android_p(tgt_desc) if (not (tgt_desc is None)) else None))
    tramp_ir = xa_append_fast(reverse(xa_air_m4b_tramp_shani_ir(t2)), tail(pswap))
    exp_ir = xa_be_x64_emit_export_c_tramps_td(
        exps,
        lib_pfx,
        tgt_desc,
        fn_lbl_map,
        lib_p,
        xa_air_mod_funcs(lmod),
        u_irs
    )
    cb_ir = xa_be_x64_emit_callback_tramps(xa_obj_norm_cbs_for_x64_loop(cbs, None), tgt_desc, fn_lbl_map)
    sa_p = xa_obj_sa_anchor_p(lib_p, exps, cbs)
    sa_slots_p = ((tc_r15_p if al_truthy(tc_r15_p) else win64_p) if al_truthy(sa_p) else None)
    cb_enter_ir = (
        xa_obj_x64_standalone_cb_enter_ir((tc_r15_p if al_truthy(tc_r15_p) else win64_p))
        if al_truthy(sa_p)
        else None
    )
    main_ir0 = (
        None
        if al_truthy(lib_p)
        else xa_be_x64_emit_x64_c_main_td(xa_obj_pick_entry_lbl(fn_lbl_map), tgt_desc, nursery_bytes)
    )
    entry_ir = (xa_be_x64_emit_lib_lifecycle_wrappers_td(lib_pfx, tgt_desc) if al_truthy(lib_p) else (xa_obj_x64_sa_anchor_main(main_ir0) if al_truthy(sa_slots_p) else main_ir0))
    code_all = xa_obj_flatten_irs_rev([
        entry_ir,
        cb_enter_ir,
        exp_ir,
        cb_ir,
        tramp_ir,
        (None if (al_truthy(tc_r15_p) or al_truthy(win64_p)) else xa_be_x64_emit_pthread_start_tramp()),
        xa_obj_flatten_irs_rev(rt_irs, None),
        xa_obj_flatten_irs_rev(u_irs, None),
        init_ir
    ], None)
    rt_split = xa_rt_bss_split(
        xa_append_fast(xa_air_m4b_rt_data_opts(bclo_refs, None), xa_air_m4b_rt_data_pal_for(tgt_desc)),
        0,
        49
    )
    rt_bss_labels = tail(tail(rt_split))
    udata0 = xa_build_user_data_pooled(modf)
    udata = (xa_append_fast(udata0, xa_obj_x64_sa_anchor_data()) if al_truthy(sa_slots_p) else udata0)
    ncode = xa_norm_insts(code_all)
    ndata = xa_norm_insts(xa_append_fast(head(rt_split), udata))
    watch = xa_obj_str_set_loop((xa_ffi_lifecycle_names(lib_pfx) if al_truthy(lib_p) else ["main"]), xa_obj_str_set_loop(xa_obj_export_c_syms(exps, None), {}))
    _dup = xa_obj_x64_check_dup_labels(ndata, watch, xa_obj_x64_check_dup_labels(ncode, watch, {}))
    def_m = (
        lambda __th_1:
            (
                lambda __th_2:
                    (lambda __th_3: xa_obj_x64_collect_defs(ndata, __th_3))(xa_obj_x64_collect_defs(ncode, __th_2))
            )(xa_rt_bss_bind_labels(rt_bss_labels, 0, __th_1))
    )(map_put({}, "xa_bss_base", True))
    _xcol = xa_obj_check_extern_collisions(exts, def_m)
    ext_syms = xa_obj_x64_collect_exts(ncode, def_m, {}, None)
    _xchk = xa_obj_check_exts(ext_syms, xa_obj_allowed_exts_td(exts, tgt_desc))
    exp_csyms = xa_obj_export_c_syms(exps, None)
    gdefs = (
        xa_append_fast(xa_ffi_lifecycle_names(lib_pfx), exp_csyms)
        if al_truthy(lib_p)
        else cons("main", exp_csyms)
    )
    bopts = [
        cons(sym("lib-p"), lib_p),
        cons(sym("lib-pfx"), (lib_pfx if stringp(lib_pfx) else "")),
        cons(sym("rt-bss-labels"), rt_bss_labels),
        cons(sym("tc-r15"), tc_r15_p),
        cons(sym("win64"), win64_p),
        cons(sym("target"), tgt_desc)
    ]
    bundle = xa_emit_x64_obj_bundle_opts(ncode, ndata, head(tail(rt_split)), gdefs, ext_syms, bopts)
    if ((not (tgt_desc is None)) and al_truthy(xa_tgt_coff_p(tgt_desc))):
        return xa_obj_coff_emit(bundle)
    else:
        return xa_obj_elf_emit(bundle)

# Shaker roots for a JIT host object: the JIT CLI entry points, every `rt_jit_symtab` candidate and the target of
# every builtin closure (all `rt_clo_*` are emitted), so JIT-compiled units, which link against the host runtime by
# name, find the full runtime, matching the `--out-elf` JIT build.
def xa_obj_a64_jit_roots(uses_jit_p, roots):
    if al_truthy(uses_jit_p):
        bclo_tbl = xa_air_rt_bclo_table()
        return cons(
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
    else:
        return roots

# Add the labels of every IR list in `irs` to a membership map.
def xa_obj_a64_irs_label_set(irs, m):
    if (irs is None):
        return m
    else:
        return xa_obj_a64_irs_label_set(tail(irs), xa_obj_a64_label_set(head(irs), m))

# `rt_jit_symtab` entries for a JIT host object: every JIT candidate symbol defined by the runtime trampolines, runtime
# code, runtime data or .bss (the `--out-elf` rule), or nil for non-JIT objects, which keep the empty `(0, 0)` table.
def xa_obj_a64_jit_syms(uses_jit_p, rt_lbl_map, tramp_ir, rt_irs, rt_data0):
    if al_truthy(uses_jit_p):
        def_lbls = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                xa_obj_a64_label_set(rt_data0, __th_3)
                        )(xa_obj_a64_irs_label_set(rt_irs, __th_2))
                )(xa_obj_a64_label_set(tramp_ir, __th_1))
        )(map_put({}, "xa_bss_base", True))
        return xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_lbl_map), def_lbls, None)
    else:
        return None

# Emit AArch64 relocatable ELF64 or Apple Mach-O .o bytes from prepared cmod, user lmod, and target options.
def xa_obj_finish_a64(cmod0, lmod, top_fn, fn_lbl_map, data_map, lib_p, lib_pfx, minos, sdk, exps, exts, tgt_desc, nursery_bytes):
    apple_p = xa_tgt_apple_p(tgt_desc)
    bclo_tbl = xa_air_rt_bclo_table()
    bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0)
    bclo_flbls = xa_be_a64_collect_bclo_flbls(bclo_refs0, bclo_tbl, None)
    cbs = xa_ffi_collect_callbacks(cmod0)
    has_ffi = (
        al_bool((not (exps is None))) or
        (al_bool((not (exts is None))) or al_bool((not (cbs is None))))
    )
    uses_jit_p = xa_air_m4b_mod_uses_jit_p(lmod, bclo_refs0)
    extra_roots = xa_obj_a64_jit_roots(uses_jit_p, xa_obj_a64_darwin_main_roots(apple_p, lib_p, xa_obj_rt_roots_for(cmod0, lib_p, has_ffi, bclo_flbls)))
    rt_pr = xa_air_rt_shaken_mod_and_lbl_map_opts(tgt_desc, lmod, extra_roots, None)
    rt_mod = head(rt_pr)
    rt_lbl_map = tail(rt_pr)
    bclo_refs1 = xa_be_a64_merge_bclos(bclo_refs0, xa_air_rt_collect_bclo_refs(rt_mod, cmod0))
    rt_mod_data = xa_air_mod_data(rt_mod)
    rt_dm = xa_be_a64_build_data_map_loop(rt_mod_data, {})
    cmod1 = cmod0
    ra_tgt = xa_air_ra_target_a64()
    ur = xa_obj_a64_compile_fns(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod1, ra_tgt, None)
    cmod2 = head(ur)
    u_irs = tail(ur)
    pswap = xa_obj_a64_apple_pthread_swap((apple_p if al_truthy(apple_p) else xa_tgt_android_p(tgt_desc)), xa_air_mod_funcs(rt_mod))
    rr = xa_obj_a64_compile_fns(head(pswap), rt_lbl_map, rt_dm, cmod2, ra_tgt, None)
    cmod3 = head(rr)
    rt_irs = tail(rr)
    ipr = xa_be_a64_init_program_ir(cmod3, top_fn, fn_lbl_map)
    modf = head(ipr)
    init_ir = tail(ipr)
    bclo_refs = (
        map_keys(bclo_tbl)
        if al_truthy(uses_jit_p)
        else xa_be_a64_merge_bclos(bclo_refs1, xa_air_rt_collect_bclo_refs(None, modf))
    )
    tramp_ir = xa_append_fast(
        xa_obj_a64_rt_tramps((apple_p if al_truthy(apple_p) else xa_tgt_android_p(tgt_desc)), (lib_p if al_truthy(lib_p) else has_ffi)),
        tail(pswap)
    )
    exp_idx = (
        xa_be_a64_leaf_index(xa_air_mod_funcs(lmod), u_irs, {})
        if (al_truthy(lib_p) and pairp(exps))
        else None
    )
    exp_ir = xa_obj_a64_emit_tramps_indexed(exps, lib_pfx, tgt_desc, fn_lbl_map, lib_p, exp_idx, xa_be_a64_use_lse_p(cmod0), None)
    cb_ir = xa_be_a64_emit_callback_tramps_lse(cbs, lib_p, tgt_desc, fn_lbl_map, xa_be_a64_use_lse_p(cmod0))
    sa_p = xa_obj_sa_anchor_p(lib_p, exps, cbs)
    main_ir0 = (None if al_truthy(lib_p) else (xa_be_a64_emit_darwin_main_sized(xa_obj_pick_entry_lbl(fn_lbl_map), tgt_desc, nursery_bytes) if al_truthy(apple_p) else xa_be_a64_emit_linux_c_main(xa_obj_pick_entry_lbl(fn_lbl_map), nursery_bytes)))
    entry_ir = (xa_be_a64_emit_lib_lifecycle_wrappers(lib_pfx) if al_truthy(lib_p) else (xa_obj_a64_sa_anchor_main(main_ir0) if al_truthy(sa_p) else main_ir0))
    code_all = xa_obj_flatten_irs_rev([
        entry_ir,
        exp_ir,
        cb_ir,
        tramp_ir,
        (None if al_truthy(apple_p) else xa_be_a64_emit_pthread_start_tramp()),
        xa_obj_flatten_irs_rev(rt_irs, None),
        xa_obj_flatten_irs_rev(u_irs, None),
        init_ir
    ], None)
    udata0 = xa_be_a64_x86data_to_a64_loop(xa_build_user_data_pooled(modf), None)
    udata = (xa_append_fast(udata0, xa_obj_a64_sa_anchor_data()) if al_truthy(sa_p) else udata0)
    rt_data_pal = xa_be_a64_rt_data_pal(apple_p)
    jit_syms = xa_obj_a64_jit_syms(uses_jit_p, rt_lbl_map, tramp_ir, rt_irs, xa_append_fast(xa_be_a64_rt_data_for_opts(bclo_refs, None), rt_data_pal))
    rt_split = xa_rt_bss_split(
        xa_append_fast(xa_be_a64_rt_data_for_opts(bclo_refs, jit_syms), rt_data_pal),
        sym("lbl"),
        sym("zeros")
    )
    data_all = xa_append_fast(head(rt_split), udata)
    exp_csyms = xa_obj_export_c_syms(exps, None)
    gdefs = (
        xa_append_fast(xa_ffi_lifecycle_names(lib_pfx), exp_csyms)
        if al_truthy(lib_p)
        else cons("main", exp_csyms)
    )
    watch = xa_obj_str_set_loop(gdefs, {})
    _dup = xa_obj_a64_check_dup_labels(data_all, watch, xa_obj_a64_check_dup_labels(code_all, watch, {}))
    _xcol = xa_obj_check_extern_collisions(exts, xa_obj_a64_label_set(data_all, xa_obj_a64_label_set(code_all, xa_obj_pair_key_set(tail(tail(rt_split)), {}))))
    opts = [
        cons(sym("lib-p"), lib_p),
        cons(sym("lib-pfx"), (lib_pfx if stringp(lib_pfx) else "")),
        cons(sym("minos"), xa_obj_parse_ver(minos)),
        cons(sym("sdk"), xa_obj_parse_ver(sdk)),
        cons(sym("bss-lbls"), tail(tail(rt_split)))
    ]
    bundle = xa_be_a64_emit_obj_bundle(code_all, data_all, head(tail(rt_split)), gdefs, None, tgt_desc, opts)
    _xchk = xa_obj_check_exts(xa_obj_b_exts(bundle), xa_obj_allowed_exts_td(exts, tgt_desc))
    if al_truthy(apple_p):
        return xa_obj_macho_emit(bundle)
    else:
        return xa_obj_elf_emit(bundle)

# Find the last '/' index in path string s, or -1 if none.
def xa_obj_last_slash_loop(s, i, last):
    if (i >= al_len(s)):
        return last
    else:
        return xa_obj_last_slash_loop(s, al_wrap((i + 1)), (i if al_num_eq(al_at(s, i), 47) else last))

# Return the filename basename component of a POSIX path.
def xa_obj_path_basename(p):
    idx = xa_obj_last_slash_loop(p, 0, -1)
    if (idx < 0):
        return p
    else:
        return al_sub(p, al_wrap((idx + 1)), al_len(p))

# Strip trailing underscores from an identifier string for Clang module naming.
def xa_obj_strip_trail_us(s):
    n = al_len(s)
    if ((n > 0) and al_num_eq(al_at(s, al_wrap((n - 1))), 95)):
        return xa_obj_strip_trail_us(al_sub(s, 0, al_wrap((n - 1))))
    else:
        return s

# Sanitize a filename stem into a valid Clang/Swift module identifier.
def xa_obj_sanitize_modname_loop(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        if al_num_eq(c, 46):
            return acc
        elif (((c >= 65) and (c <= 90)) or
            ((c >= 97) and (c <= 122)) or
            ((c >= 48) and (c <= 57)) or
            al_num_eq(c, 95)):
            return xa_obj_sanitize_modname_loop(s, al_wrap((i + 1)), n, (acc + al_sub(s, i, al_wrap((i + 1)))))
        else:
            return xa_obj_sanitize_modname_loop(s, al_wrap((i + 1)), n, (acc + "_"))

# Split a POSIX path into its non-empty, non-"." components (acc is the reversed component list so far).
def xa_obj_path_comps_loop(p, i, seg, acc):
    if (i >= al_len(p)):
        c = al_sub(p, seg, i)
        return reverse((acc if (al_num_eq(al_len(c), 0) or al_equal(c, ".")) else cons(c, acc)))
    elif al_num_eq(al_at(p, i), 47):
        c = al_sub(p, seg, i)
        return xa_obj_path_comps_loop(p, al_wrap((i + 1)), al_wrap((i + 1)), (acc if (al_num_eq(al_len(c), 0) or al_equal(c, ".")) else cons(c, acc)))
    else:
        return xa_obj_path_comps_loop(p, al_wrap((i + 1)), seg, acc)

# Drop the common leading components of two component lists, returning (rest-a . rest-b).
def xa_obj_drop_common(a, b):
    if (pairp(a) and pairp(b) and al_equal(head(a), head(b))):
        return xa_obj_drop_common(tail(a), tail(b))
    else:
        return cons(a, b)

# Prepend one "../" per remaining modulemap-directory component onto the header suffix.
def xa_obj_dotdot_loop(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_obj_dotdot_loop(al_wrap((n - 1)), ("../" + acc))

# Join path components with "/".
def xa_obj_join_comps(cs, acc):
    if (cs is None):
        return acc
    elif al_num_eq(al_len(acc), 0):
        return xa_obj_join_comps(tail(cs), head(cs))
    else:
        return xa_obj_join_comps(tail(cs), (acc + ("/" + head(cs))))

# Return t when string s starts with "/".
def xa_obj_abs_path_p(s):
    return (al_bool((al_len(s) > 0)) and al_bool(al_num_eq(al_at(s, 0), 47)))

# Resolve "." and ".." components lexically (".." above the root stays at the root); returns the normalized list.
def xa_obj_norm_dots_loop(cs, acc):
    if (cs is None):
        return reverse(acc)
    elif al_equal(head(cs), ".."):
        return xa_obj_norm_dots_loop(tail(cs), (tail(acc) if pairp(acc) else acc))
    else:
        return xa_obj_norm_dots_loop(tail(cs), cons(head(cs), acc))

# Absolute normalized component list of path p, joining a relative p onto the absolute cwd first.
def xa_obj_abs_comps(p, cwd):
    return xa_obj_norm_dots_loop((
        xa_obj_path_comps_loop(p, 0, 0, None)
        if al_truthy(xa_obj_abs_path_p(p))
        else xa_append_fast(xa_obj_path_comps_loop(cwd, 0, 0, None), xa_obj_path_comps_loop(p, 0, 0, None))
    ), None)

# Path of the header as written inside module.modulemap (clang resolves it against the modulemap's directory):
# both paths are made absolute against cwd and normalized, then the header is referenced relative to the
# modulemap directory, or by its absolute path when cwd is unknown for a relative input.
def xa_obj_modmap_hdr_ref(modmap_path, hdr_path, cwd):
    cwd_ok = (xa_obj_abs_path_p(cwd) if stringp(cwd) else None)
    if ((not al_truthy(cwd_ok)) and
        (not (al_truthy(xa_obj_abs_path_p(modmap_path)) and al_truthy(xa_obj_abs_path_p(hdr_path))))):
        return hdr_path
    else:
        mm = xa_obj_abs_comps(modmap_path, cwd)
        mm_dir = (reverse(tail(reverse(mm))) if pairp(mm) else None)
        hc = xa_obj_abs_comps(hdr_path, cwd)
        pr = xa_obj_drop_common(mm_dir, hc)
        if pairp(tail(pr)):
            return xa_obj_dotdot_loop(xa_list_len(head(pr)), xa_obj_join_comps(tail(pr), ""))
        else:
            return ("/" + xa_obj_join_comps(hc, ""))

# Current working directory for modulemap header references, or nil when getcwd fails (or under the Stage-0 VM).
# !caps: (!fs-ro !try)
def xa_obj_safe_cwd():
    r = xa_try((lambda : sys_getcwd()))
    if (al_eq(r[0], sym("ok")) and stringp(r[1])):
        return r[1]
    else:
        return None

# Return t when s is a non-empty identifier not starting with a digit (valid Clang/Swift module name).
def xa_obj_modname_ok_p(s):
    return (al_bool((al_len(s) > 0)) and al_bool((not ((al_at(s, 0) >= 48) and (al_at(s, 0) <= 57)))))

# Derive the modulemap module name from the header file stem (Foo.h -> Foo), else lib-pfx, else AlienModule.
def xa_obj_modmap_name(lib_pfx, hdr_path):
    b = xa_obj_path_basename(hdr_path)
    s0 = xa_obj_sanitize_modname_loop(b, 0, al_len(b), "")
    p0 = (xa_obj_strip_trail_us(lib_pfx) if stringp(lib_pfx) else "")
    if al_truthy(xa_obj_modname_ok_p(s0)):
        return s0
    elif al_truthy(xa_obj_modname_ok_p(p0)):
        return p0
    else:
        return "AlienModule"

# End-to-end multi-target object compiler with optional C99 header and Clang/Swift modulemap emission.
# !caps: (!io !fs !try !jit)
def xa_compile_air_obj_opts(forms, tgt_desc, out_obj_path, lib_p, lib_pfx, hdr_path, modmap_path, minos, sdk, caps_str, shk, o2, contracts, tc_mode, nursery_bytes):
    return xa_compile_air_obj_opts_stash(forms, tgt_desc, out_obj_path, lib_p, lib_pfx, hdr_path, modmap_path, minos, sdk, caps_str, shk, o2, contracts, tc_mode, nursery_bytes, None)

# `xa-compile-air-obj-opts` with `allow-stash` (`--eval-host`): admits the host actor stash ops for the trusted
# evaluator, the object-build twin of `xa-compile-air-m4b-elf-eval` (native macOS `build/alien-eval`).
# !caps: (!io !fs !try !jit)
def xa_compile_air_obj_opts_stash(forms, tgt_desc, out_obj_path, lib_p, lib_pfx, hdr_path, modmap_path, minos, sdk, caps_str, shk, o2, contracts, tc_mode, nursery_bytes, allow_stash):
    td = (xa_tgt_lookup(tgt_desc) if stringp(tgt_desc) else tgt_desc)
    _tchk = (raise_err(("Target error: unknown target: " + str(tgt_desc))) if (td is None) else True)
    _ichk = (
        raise_err(("Target error: " + (xa_tgt_name(td) + " requires --lib (iOS targets are library-only)")))
        if (al_truthy(xa_tgt_ios_p(td)) and (not al_truthy(lib_p)))
        else True
    )
    has_hdr = (stringp(hdr_path) and al_bool((al_len(hdr_path) > 0)))
    has_mm = (stringp(modmap_path) and al_bool((al_len(modmap_path) > 0)))
    _mchk = (
        raise_err("Target error: --emit-modulemap requires --emit-header <path>")
        if (al_truthy(has_mm) and (not al_truthy(has_hdr)))
        else True
    )
    pfx = (lib_pfx if stringp(lib_pfx) else "")
    mt_opts = xa_be_a64_mt_opts_with_lse(xa_mt_opts_mk(td, True, lib_p, pfx, minos, sdk), xa_be_a64_cli_lse_p())
    cmod0 = xa_air_prep_cmod_mt_stash(forms, caps_str, shk, o2, contracts, tc_mode, mt_opts, allow_stash)
    ffi = xa_cmod_ffi(cmod0)
    exts = (head(ffi) if pairp(ffi) else None)
    exps = (tail(ffi) if pairp(ffi) else None)
    _hdr = (write_file(hdr_path, xa_ffi_emit_header_ext(exps, exts, pfx)) if al_truthy(has_hdr) else None)
    _mm = (
        write_file(
            modmap_path,
            xa_ffi_emit_modulemap(
                xa_obj_modmap_name(pfx, hdr_path),
                xa_obj_modmap_hdr_ref(modmap_path, hdr_path, xa_obj_safe_cwd())
            )
        )
        if al_truthy(has_mm)
        else None
    )
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["module", True, None])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    hfuncs0 = xa_air_mod_funcs(hmod)
    mod_data = xa_air_mod_data(hmod)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0)
    lam_dacc = xa_air_emit_lam_clos_loop(hfuncs0, fn_lbl_map, top_fn, xa_cmod_xcmfuns(cmod0), xa_cmod_xcmdata(cmod0))
    cmod0b = xa_cmod_upd(cmod0, _data, lam_dacc)
    cmod0p = xa_air_preintern_data_loop(mod_data, cmod0b)
    data_map = xa_air_build_data_map_loop(mod_data, {})
    lmod = xa_air_opt_compile_hmod_opts(None, hmod, None)
    isa = xa_tgt_isa(td)
    obj_bytes = (xa_obj_finish_x64(cmod0p, lmod, top_fn, fn_lbl_map, data_map, lib_p, pfx, exps, exts, td, nursery_bytes) if al_equal(isa, "x86-64") else (xa_obj_finish_a64(cmod0p, lmod, top_fn, fn_lbl_map, data_map, lib_p, pfx, minos, sdk, exps, exts, td, nursery_bytes) if al_equal(isa, "aarch64") else (xa_be_wasm_compile_mod(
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
    ) if al_equal(isa, "wasm32") else raise_err(("xa-compile-air-obj: unsupported target ISA: " + str(isa))))))
    xa_obj_write_file(out_obj_path, obj_bytes)
    return out_obj_path

# End-to-end multi-target object compiler: frontend -> FFI validation -> optional C99 header -> AIR-L -> live RT -> .o/.obj/.wasm.
# !caps: (!io !fs !try !jit)
def xa_compile_air_obj(forms, tgt_desc, out_obj_path, lib_p, lib_pfx, hdr_path, minos, sdk, caps_str, shk, o2, contracts, tc_mode):
    return xa_compile_air_obj_opts(forms, tgt_desc, out_obj_path, lib_p, lib_pfx, hdr_path, None, minos, sdk, caps_str, shk, o2, contracts, tc_mode, 4194304)

# Skip argv tokens up to and including the first "--" delimiter.
def xa_obj_cli_after_dd(av):
    if (av is None):
        return None
    elif al_equal(head(av), "--"):
        return tail(av)
    else:
        return xa_obj_cli_after_dd(tail(av))

# Split a newline-delimited manifest string into trimmed non-empty file path lines.
def xa_obj_split_lines_loop(s, i, n, cur, acc):
    if (i >= n):
        return reverse((cons(cur, acc) if (al_len(cur) > 0) else acc))
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 10) or al_num_eq(c, 13)):
            return xa_obj_split_lines_loop(s, al_wrap((i + 1)), n, "", (cons(cur, acc) if (al_len(cur) > 0) else acc))
        else:
            return xa_obj_split_lines_loop(s, al_wrap((i + 1)), n, (cur + al_sub(s, i, al_wrap((i + 1)))), acc)

# Parse all .aln source files listed in paths and concatenate their S-expression forms in order.
# !caps: !fs-ro
def xa_obj_read_forms_loop(paths, acc):
    if (paths is None):
        return reverse(acc)
    else:
        src = read_file(head(paths))
        fs = xa_std_parse_lisp(src)
        return xa_obj_read_forms_loop(tail(paths), xa_rev_prepend(fs, acc))

# Parse --call xa-compile-air-obj-cli -- ... argv into an options map.
def xa_obj_cli_parse(av, opts):
    if (av is None):
        return opts
    else:
        a = head(av)
        rest = tail(av)
        if al_equal(a, "--target"):
            return xa_obj_cli_parse(tail(rest), map_put(opts, "target", head(rest)))
        elif al_equal(a, "--out-obj"):
            return xa_obj_cli_parse(tail(rest), map_put(opts, "out-obj", head(rest)))
        elif al_equal(a, "--gc-size"):
            if (rest is None):
                raise RuntimeError("xa-compile-air-obj-cli: missing --gc-size value")
            else:
                return xa_obj_cli_parse(tail(rest), map_put(opts, "gc-size", head(rest)))
        elif al_equal(a, "--lib"):
            return xa_obj_cli_parse(rest, map_put(opts, "lib", True))
        elif al_equal(a, "--lib-prefix"):
            return xa_obj_cli_parse(tail(rest), map_put(opts, "lib-prefix", head(rest)))
        elif al_equal(a, "--emit-header"):
            return xa_obj_cli_parse(tail(rest), map_put(opts, "emit-header", head(rest)))
        elif al_equal(a, "--emit-modulemap"):
            return xa_obj_cli_parse(tail(rest), map_put(opts, "emit-modulemap", head(rest)))
        elif al_equal(a, "--minos"):
            return xa_obj_cli_parse(tail(rest), map_put(opts, "minos", head(rest)))
        elif al_equal(a, "--sdk-version"):
            return xa_obj_cli_parse(tail(rest), map_put(opts, "sdk-version", head(rest)))
        elif al_equal(a, "-O1"):
            return xa_obj_cli_parse(rest, map_put(opts, "o2", None))
        elif al_equal(a, "-O2"):
            return xa_obj_cli_parse(rest, map_put(opts, "o2", True))
        elif al_equal(a, "--caps"):
            return xa_obj_cli_parse(tail(rest), map_put(opts, "caps", head(rest)))
        elif al_equal(a, "--no-typecheck"):
            return xa_obj_cli_parse(rest, map_put(opts, "tc", True))
        elif al_equal(a, "--strict-types"):
            return xa_obj_cli_parse(rest, map_put(opts, "tc", sym("strict")))
        elif al_equal(a, "--shake"):
            return xa_obj_cli_parse(rest, map_put(opts, "shake", True))
        elif al_equal(a, "--no-shake"):
            return xa_obj_cli_parse(rest, map_put(opts, "shake", None))
        elif al_equal(a, "--check-contracts"):
            return xa_obj_cli_parse(rest, map_put(opts, "contracts", True))
        elif al_equal(a, "--eval-host"):
            return xa_obj_cli_parse(rest, map_put(opts, "eval-host", True))
        elif (al_equal(a, "--a64-lse") or al_equal(a, "--no-a64-lse")):
            return xa_obj_cli_parse(rest, map_put(opts, "a64-lse", al_equal(a, "--a64-lse")))
        elif al_equal(a, "--file"):
            return xa_obj_cli_parse(tail(rest), map_put(opts, "file", head(rest)))
        elif al_equal(a, "--aln-manifest"):
            return xa_obj_cli_parse(tail(rest), map_put(opts, "manifest", head(rest)))
        else:
            return xa_dwarf_obj_cli_opt(a, rest, opts)

# Validate the decimal size and apply the native startup minimum and page rounding.
def xa_obj_main_nursery_bytes(raw):
    if (raw is None):
        return 4194304
    else:
        n = al_len(raw)
        s = ((raw + ":") if (n <= 18) else ":")
        v = xa_parse_uint_until(s, 0, al_len(s), 58, 0, None)
        if ((v is None) or (v > 4294967296) or (not al_equal(string_find(raw, ":", 0), -1))):
            raise RuntimeError("--gc-size expects a decimal integer from 0 to 4294967296")
        else:
            bounded = (65536 if (v < 65536) else (1073741824 if (v > 1073741824) else v))
            return (al_wrap((bounded + 4095)) & -4096)

# Target-aware --gc-size nursery for an object's process entry point: xa-obj-main-nursery-bytes, rounded up to the
# 16 KiB page of Apple Silicon (Darwin / iOS arm64) so the nursery ends on a page boundary there (the 1 GiB cap and
# the 4 MiB default are already 16 KiB multiples).
def xa_obj_main_nursery_bytes_td(raw, td):
    nb = xa_obj_main_nursery_bytes(raw)
    if (pairp(td) and al_truthy(xa_tgt_apple_p(td))):
        return (al_wrap((nb + 16383)) & -16384)
    else:
        return nb

# 0-arg CLI entrypoint invoked via `alien-compiler --call xa-compile-air-obj-cli -- ...`.
# !caps: (!io !fs !try !jit)
def xa_compile_air_obj_cli():
    av = xa_obj_cli_after_dd(sys_argv())
    defaults = map_put(map_put(map_put(map_put({}, "target", "x86-64-linux"), "caps", "all"), "shake", True), "lib-prefix", "")
    opts = xa_obj_cli_parse(av, defaults)
    out_obj = opts.get("out-obj")
    _ochk = (
        True
        if (stringp(out_obj) and (al_len(out_obj) > 0))
        else raise_err("xa-compile-air-obj-cli: missing --out-obj <path.o>")
    )
    man = opts.get("manifest")
    fpath = opts.get("file")
    paths = (xa_obj_split_lines_loop(read_file(man), 0, al_len(read_file(man)), "", None) if (stringp(man) and (al_len(man) > 0)) else ([fpath] if (stringp(fpath) and (al_len(fpath) > 0)) else raise_err("xa-compile-air-obj-cli: missing --file or --aln-manifest")))
    forms = xa_obj_read_forms_loop(paths, None)
    td = xa_tgt_lookup(opts.get("target"))
    lib_p = al_bool((not (opts.get("lib") is None)))
    lib_pfx = opts.get("lib-prefix")
    hdr = opts.get("emit-header")
    modmap = opts.get("emit-modulemap")
    minos = opts.get("minos")
    sdk = opts.get("sdk-version")
    caps = opts.get("caps")
    shk = al_bool((not (opts.get("shake") is None)))
    o2 = al_bool((not (opts.get("o2") is None)))
    contracts = al_bool((not (opts.get("contracts") is None)))
    tc_mode = opts.get("tc")
    nursery_bytes = xa_obj_main_nursery_bytes_td(opts.get("gc-size"), td)
    xa_compile_air_obj_opts_stash(forms, td, out_obj, lib_p, lib_pfx, hdr, modmap, minos, sdk, caps, shk, o2, contracts, tc_mode, nursery_bytes, al_bool((not (opts.get("eval-host") is None))))
    return xa_dwarf_obj_cli_post(opts, out_obj)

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
    hfuncs0 = xa_air_mod_funcs(hmod)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0)
    cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0)
    data_map = xa_air_build_data_map_loop(xa_air_mod_data(hmod), {})
    sb = al_bool((not (xa_cmod_sandbox_p(cmod0b) is None)))
    lmod = (xa_air_opt_verify_hmod(True, hmod) if al_truthy(sb) else xa_air_opt_compile_hmod(None, hmod))
    target = xa_air_ra_target_x64()
    f_sp = xa_air_split_top_fn(xa_air_mod_funcs(lmod), top_fn, xa_cmod_xcmfuns(cmod0b), None, None)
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
        expanded0 = (xa_expand_macros(modded) if al_truthy(hasmod) else (xa_expand_macros_body(modded, 0) if (not al_equal((flags & 4), 0)) else (xa_expand_macros_body(modded, 0) if al_truthy(xa_tr_needs_p(modded)) else modded)))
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

# Lowercase names of the functions an embedded-stdlib form list defines (the `(__xa_std_begin)` region that
# `xa-prep-std-forms` prepends), so the macro scratch shake can tell stdlib definitions from user roots.
def xa_umac_std_def_names(forms, acc):
    if (pairp(forms) is None):
        return acc
    else:
        f = head(forms)
        nm = (
            xa_def_hdr_name(nth(1, f))
            if (pairp(f) and
                symbolp(head(f)) and
                pairp(tail(f)) and
                al_truthy((
                    lambda hn:
                        (
                            al_equal(hn, "def") or
                            (al_equal(hn, "defun") or (al_equal(hn, "def-") or al_equal(hn, "defun-local")))
                        )
                )(string_downcase(str(head(f))))))
            else None
        )
        return xa_umac_std_def_names(tail(forms), (xa_sb_put(str(nm), True, acc) if ((not (nm is None)) and symbolp(nm)) else acc))

# Reachability roots of a macro scratch module: every function not defined by the embedded stdlib, in order.
def xa_umac_scratch_roots(names, stdset, acc):
    if (names is None):
        return reverse(acc)
    else:
        return xa_umac_scratch_roots(tail(names), stdset, (acc if al_truthy(xa_sb_has_p(head(names), stdset)) else cons(head(names), acc)))

# The defmacro expander's one-shot scratch sandbox (`xa-macro-scratch-caps`) compiles only what the walker and the
# user macros reach: every non-stdlib function stays a root, plus the variadic `apply` guard and the AIR hook-mask
# roots. The host runtime serves the runtime-to-stdlib hooks (`format-sexp`, `parse-lisp`, ...) from its own copies,
# so unreferenced embedded-stdlib functions skip lowering, verification and codegen.
def xa_umac_scratch_shake(mod, uforms, stdforms):
    stdset = xa_umac_std_def_names(stdforms, None)
    hooks = cons(
        "xa-std-proper-list-p",
        xa_air_std_roots(True, xa_air_needed_hook_mask(uforms, None, None), xa_cmod_trace_fn(mod))
    )
    r0 = xa_shake_seed_names(hooks, xa_cmod_xcmfuns(mod), None, None)
    return xa_shake_mod_finish(mod, xa_umac_scratch_roots(xa_cmod_xcmfunord(mod), stdset, None), r0)

# Fail-closed rejection for `xa-expand-module-private-macros-source`: callers treat any error (a non-zero exit) as
# "fall back to whole-bundle expansion", so every unsupported or unprovable shape raises this one prefixed error.
def xa_mpm_reject(why):
    raise RuntimeError(("NOT_PRIVATE_MODULE: " + why))

# Lowercase head name of a list form, or "" for anything that is not a pair headed by a non-nil symbol.
def xa_mpm_head(f):
    if (pairp(f) and symbolp(head(f)) and (not (head(f) is None))):
        return string_downcase(str(head(f)))
    else:
        return ""

# Split a module body into `(headers . rest)`: `(import ...)` / `(export ...)` clauses and every other form, both in
# source order; a nested `(module ...)` is rejected.
def xa_mpm_split_body(body, hdrs, rest):
    if (body is None):
        return cons(reverse(hdrs), reverse(rest))
    elif (pairp(body) is None):
        return xa_mpm_reject("module body is not a proper list")
    else:
        f = head(body)
        hn = xa_mpm_head(f)
        if al_equal(hn, "module"):
            return xa_mpm_reject("nested (module ...) form")
        elif (al_equal(hn, "import") or al_equal(hn, "export")):
            return xa_mpm_split_body(tail(body), cons(f, hdrs), rest)
        else:
            return xa_mpm_split_body(tail(body), hdrs, cons(f, rest))

# AVL set of the lowercase names of the top-level `(defmacro name ...)` forms of a module body.
def xa_mpm_macro_names(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (al_equal(xa_mpm_head(f), "defmacro") and
            pairp(tail(f)) and
            symbolp(nth(1, f)) and
            (not (nth(1, f) is None))):
            return xa_mpm_macro_names(tail(forms), xa_avl_put(string_downcase(str(nth(1, f))), True, acc))
        else:
            return xa_mpm_macro_names(tail(forms), acc)

# Check the symbols of one `(export ...)` clause: `*` or a defined macro name would export a macro (rejected).
def xa_mpm_chk_export_syms(syms, mset):
    if (syms is None):
        return True
    elif (pairp(syms) is None):
        return xa_mpm_reject("malformed (export ...) clause")
    else:
        s = head(syms)
        if (symbolp(s) and (not (s is None)) and al_equal(str(s), "*")):
            return xa_mpm_reject("(export *) may export a macro")
        elif (symbolp(s) and (not (s is None)) and (not (xa_avl_get(string_downcase(str(s)), mset) is None))):
            return xa_mpm_reject(("exported defmacro " + string_downcase(str(s))))
        else:
            return xa_mpm_chk_export_syms(tail(syms), mset)

# Validate the header clauses: no export may name a macro and every clause is a proper list naming its target;
# imports are resolved (non-partially) against the supplied macro-free dependency modules.
def xa_mpm_chk_headers(hdrs, mset):
    if (hdrs is None):
        return True
    else:
        f = head(hdrs)
        hn = xa_mpm_head(f)
        if (xa_proper_list_p(f) is None):
            return xa_mpm_reject(("malformed (" + (hn + " ...) clause")))
        elif al_equal(hn, "export"):
            _c = xa_mpm_chk_export_syms(tail(f), mset)
            return xa_mpm_chk_headers(tail(hdrs), mset)
        elif (pairp(tail(f)) is None):
            return xa_mpm_reject("malformed (import ...) clause")
        else:
            return xa_mpm_chk_headers(tail(hdrs), mset)

# Exported names of the header `(export ...)` clauses, as an AVL set of lowercase strings.
def xa_mpm_export_set(hdrs, acc):
    if (hdrs is None):
        return acc
    else:
        f = head(hdrs)
        if al_equal(xa_mpm_head(f), "export"):
            return xa_mpm_export_set(tail(hdrs), xa_mpm_put_syms(tail(f), acc))
        else:
            return xa_mpm_export_set(tail(hdrs), acc)

# Add every non-nil symbol of a proper list to an AVL set of lowercase names.
def xa_mpm_put_syms(syms, acc):
    if (pairp(syms) is None):
        return acc
    else:
        return xa_mpm_put_syms(tail(syms), (
            xa_avl_put(string_downcase(str(head(syms))), True, acc)
            if (symbolp(head(syms)) and (not (head(syms) is None)))
            else acc
        ))

# AVL set of the lowercase names every top-level def form of `forms` defines.
def xa_mpm_def_names(forms, acc):
    if (forms is None):
        return acc
    else:
        nm = xa_umac_any_def_name(head(forms))
        return xa_mpm_def_names(tail(forms), (acc if (nm is None) else xa_avl_put(nm, True, acc)))

# Exported names defined before expansion that are missing afterwards (an exported helper must never be pruned).
def xa_mpm_chk_exports_kept(names, before, after):
    if (names is None):
        return True
    elif ((not (xa_avl_get(head(names), before) is None)) and (xa_avl_get(head(names), after) is None)):
        return xa_mpm_reject(("expansion dropped exported definition " + head(names)))
    else:
        return xa_mpm_chk_exports_kept(tail(names), before, after)

# Reject any `(module ...)`, `(import ...)` or `(export ...)` form a macro expansion spliced into the module body.
def xa_mpm_chk_no_decls(forms):
    if (forms is None):
        return True
    else:
        hn = xa_mpm_head(head(forms))
        if (al_equal(hn, "module") or al_equal(hn, "import") or al_equal(hn, "export")):
            return xa_mpm_reject(("macro expansion emitted (" + (hn + " ...)")))
        else:
            return xa_mpm_chk_no_decls(tail(forms))

# Pre-expansion checks of an unflattened module body (the `xa-umac-prep-opts` checks minus flattening); returns
# the first free gensym id.
def xa_mpm_body_prep(body):
    _chk = xa_check_no_internal_syms_only_opts(body, None)
    _chkx = xa_umac_chk_no_xam_defs(body)
    _clash = xa_umac_chk_fn_macro_clash(body, xa_umac_top_macro_names(body, None))
    _tmc = xa_tr_chk_macro_collide(body, None)
    return (xa_umac_max_mg_loop([body], 0) + 1)

# Post-expansion checks of the expanded module body (no spliced declarations, no internal ops), then dead private
# macro-helper pruning.
def xa_mpm_body_post(out0, hset):
    _dchk = xa_mpm_chk_no_decls(out0)
    _ichk = xa_check_no_internal_ops_opts(out0, None)
    return xa_umac_prune_dead_helpers(out0, hset)

# Reference prep: the standard frontend's checks and full (non-partial) module flattening, so every import must
# resolve to a supplied module; returns `(start-id . flattened-forms)`.
def xa_mpm_flat_prep(forms):
    _chk = xa_check_no_internal_syms_only_opts(forms, None)
    _chkx = xa_umac_chk_no_xam_defs(forms)
    _nchk = xa_mod_chk_nested_modimp(forms)
    mforms = xa_expand_modules_if_opt(forms, None, None)
    _pchk = xa_mod_enforce_privs(mforms)
    _clash = xa_umac_chk_fn_macro_clash(mforms, xa_umac_top_macro_names(mforms, None))
    _tmc = xa_tr_chk_macro_collide(mforms, None)
    return cons((xa_umac_max_mg_loop([mforms], 0) + 1), mforms)

# Reference post: strip macro-time helper copies, enforce module privacy, check internal ops, prune dead helpers.
def xa_mpm_flat_post(out0, hset):
    out1 = xa_mod_enforce_privs(xa_mh_strip(out0))
    _ichk = xa_check_no_internal_ops_opts(out1, None)
    return xa_umac_prune_dead_helpers(out1, hset)

# Collect every lowercased symbol name appearing anywhere in `stk` into an AVL set.
def xa_mpm_sym_set_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            return xa_mpm_sym_set_loop(rem, xa_avl_put(string_downcase(str(x)), True, acc))
        elif pairp(x):
            return xa_mpm_sym_set_loop(cons(head(x), cons(tail(x), rem)), acc)
        elif vecp(x):
            return xa_mpm_sym_set_loop(xa_umac_push_vec(x, 0, al_len(x), rem), acc)
        else:
            return xa_mpm_sym_set_loop(rem, acc)

# Verify every symbol in a Wave >= 1 form list already appeared in `allowed`, is a gensym, is module-qualified, or
# names an unshadowable syntax keyword; reject dynamically synthesized unqualified symbols before Wave >= 1 runs.
def xa_mpm_chk_wave_syms_loop(stk, allowed):
    if (stk is None):
        return True
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            low = string_downcase(str(x))
            if ((not (xa_avl_get(low, allowed) is None)) or
                (not (xa_mpm_mg_span(low) is None)) or
                (string_find(low, "/", 0) >= 0) or
                al_equal(low, "__xa_vec_lit") or
                al_equal(low, "__xa_mod_top") or
                al_equal(low, "progn") or
                al_equal(low, "quote") or
                al_equal(low, "quasiquote") or
                al_equal(low, "unquote") or
                al_equal(low, "unquote-splicing")):
                return xa_mpm_chk_wave_syms_loop(rem, allowed)
            else:
                raise RuntimeError(("multi-wave macro synthesized new symbol " + low))
        elif pairp(x):
            return xa_mpm_chk_wave_syms_loop(cons(head(x), cons(tail(x), rem)), allowed)
        elif vecp(x):
            return xa_mpm_chk_wave_syms_loop(xa_umac_push_vec(x, 0, al_len(x), rem), allowed)
        else:
            return xa_mpm_chk_wave_syms_loop(rem, allowed)

# Run the sandboxed macro waves over `forms` (sandbox batches cannot nest in `xa-try`, so the daemon-safe
# `xa-umac-run-pass-try-mpm` guards only the host-side steps and rejects multi-wave dynamic symbol synthesis);
# returns `(forms . hset)` or rejects.
# !caps: (!try !jit)
def xa_mpm_run_waves(what, forms, start_id):
    allowed = xa_mpm_sym_set_loop([forms], None)
    res = xa_umac_run_pass_try_mpm(forms, start_id, 0, None, xa_umac_total_fuel(), None, None, allowed)
    if al_truthy(head(res)):
        return tail(res)
    else:
        return xa_mpm_reject((what + (": " + (tail(res) if stringp(tail(res)) else format_sexp(tail(res))))))

# Flatten an already macro-free program exactly as a downstream build would (full non-partial flattening).
def xa_mpm_flatten(forms):
    _chk = xa_check_no_internal_ops(forms)
    _nchk = xa_mod_chk_nested_modimp(forms)
    return xa_mod_enforce_privs(xa_expand_modules_if_opt(forms, None, None))

# Gensym id span of a (lowercased) symbol name: `(start . end)` of `__mg_<digits>` (end at the `_` after the digits),
# or nil when the name carries no gensym.
def xa_mpm_mg_span(s):
    i = string_find(s, "__mg_", 0)
    if (i < 0):
        return None
    else:
        j = xa_mpm_digits_end(s, (i + 5), al_len(s))
        if ((j > (i + 5)) and (j < al_len(s)) and al_equal(al_at(s, j), 95)):
            return cons(i, j)
        else:
            return None

# Index of the first non-digit byte of `s` at or after `i`.
def xa_mpm_digits_end(s, i, n):
    if ((i < n) and (al_at(s, i) >= 48) and (al_at(s, i) <= 57)):
        return xa_mpm_digits_end(s, (i + 1), n)
    else:
        return i

# Flatten an S-expression into canonical tokens (reversed), renumbering gensym ids by first occurrence so two
# expansions that differ only in gensym numbering compare equal; `nid` counts the ids seen so far. Plain symbols
# keep their exact case (tag "s") and renumbered gensyms use their own tag "g" so they never alias a literal name.
def xa_mpm_canon_loop(stk, acc, idmap, nid):
    if (stk is None):
        return acc
    else:
        x = head(stk)
        rem = tail(stk)
        if (x is None):
            return xa_mpm_canon_loop(rem, cons(cons("n", None), acc), idmap, nid)
        elif symbolp(x):
            s = str(x)
            sp = xa_mpm_mg_span(string_downcase(s))
            if (sp is None):
                return xa_mpm_canon_loop(rem, cons(cons("s", s), acc), idmap, nid)
            else:
                id = al_sub(s, (head(sp) + 5), tail(sp))
                hit = xa_avl_get(id, idmap)
                k = (nid if (hit is None) else tail(hit))
                cs = (al_sub(s, 0, head(sp)) + ("__mg_c" + (str(k) + al_sub(s, tail(sp), al_len(s)))))
                return xa_mpm_canon_loop(rem, cons(cons("g", cs), acc), (xa_avl_put(id, k, idmap) if (hit is None) else idmap), ((nid + 1) if (hit is None) else nid))
        elif pairp(x):
            return xa_mpm_canon_loop(cons(head(x), cons(tail(x), rem)), cons(cons("p", None), acc), idmap, nid)
        elif vecp(x):
            return xa_mpm_canon_loop(xa_umac_push_vec(x, 0, al_len(x), rem), cons(cons("v", al_len(x)), acc), idmap, nid)
        else:
            return xa_mpm_canon_loop(rem, cons(cons("a", x), acc), idmap, nid)

# Compare two canonical token lists element by element (tag and payload `equal`).
def xa_mpm_tokens_eq(as_, bs):
    if ((as_ is None) and (bs is None)):
        return True
    elif ((as_ is None) or (bs is None)):
        return None
    elif (al_equal(head(head(as_)), head(head(bs))) and al_equal(tail(head(as_)), tail(head(bs)))):
        return xa_mpm_tokens_eq(tail(as_), tail(bs))
    else:
        return None

# True when two form lists are identical up to a consistent renumbering of gensym ids.
def xa_mpm_alpha_eq(a, b):
    return xa_mpm_tokens_eq(xa_mpm_canon_loop([a], None, None, 0), xa_mpm_canon_loop([b], None, None, 0))

# Unwrap an `xa-try` result vector, turning any failure into a fail-closed `NOT_PRIVATE_MODULE:` rejection.
def xa_mpm_unwrap(what, r):
    if al_equal(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        return xa_mpm_reject((what + (": " + (al_at(r, 1) if stringp(al_at(r, 1)) else format_sexp(al_at(r, 1))))))

# Validate one module form's shape (proper list, valid module name); `what` names it in the rejection.
def xa_mpm_chk_mod_shape(f, what):
    if ((not al_equal(xa_mpm_head(f), "module")) or (xa_proper_list_p(f) is None)):
        return xa_mpm_reject((what + " must be a (module ...) form"))
    elif ((pairp(tail(f)) is None) or
        (symbolp(nth(1, f)) is None) or
        (nth(1, f) is None) or
        (xa_mod_valid_name_p(string_downcase(str(nth(1, f)))) is None)):
        return xa_mpm_reject(("invalid module name in " + what))
    else:
        return True

# Validate the dependency modules preceding the target: each is a well-formed `(module ...)` with no `defmacro`
# and no nested module, so it expands identically in the reference and the module-preserving pipelines.
def xa_mpm_chk_deps(deps):
    if (tail(deps) is None):
        return True
    else:
        d = head(deps)
        _s = xa_mpm_chk_mod_shape(d, "dependency")
        _m = (
            xa_mpm_reject(("dependency module " + (string_downcase(str(nth(1, d))) + " defines a defmacro")))
            if al_truthy(xa_umac_has_defmacro_p([d]))
            else True
        )
        _n = xa_mpm_split_body(tail(tail(d)), None, None)
        return xa_mpm_chk_deps(tail(deps))

# All but the last element of a non-empty proper list, in order.
def xa_mpm_butlast(xs, acc):
    if (tail(xs) is None):
        return reverse(acc)
    else:
        return xa_mpm_butlast(tail(xs), cons(head(xs), acc))

# Last element of a non-empty proper list.
def xa_mpm_last(xs):
    if (tail(xs) is None):
        return head(xs)
    else:
        return xa_mpm_last(tail(xs))

# Expand only the private `defmacro`s of the last module of `(dep_1 ... dep_k target)` while keeping its
# `(module M (import ...) (export ...) ...)` wrapper, so a library module can be pre-expanded and cached
# independently of its importers. The `dep_i` are macro-free modules the target may import; every import must
# resolve against them (full non-partial flattening). Fails closed with `NOT_PRIVATE_MODULE: <reason>` unless the
# target exports no macro and the printed target, read back, prefixed with the deps and flattened, matches the
# standard flatten-then-expand frontend over the whole program up to gensym numbering. Returns only the target text.
# !caps: (!try !jit)
def xa_expand_module_private_macros_source(forms0):
    if ((pairp(forms0) is None) or (xa_proper_list_p(forms0) is None)):
        return xa_mpm_reject("input must be a non-empty list of (module ...) forms ending in exactly one target module")
    else:
        _d = xa_mpm_chk_deps(forms0)
        _t = xa_mpm_chk_mod_shape(xa_mpm_last(forms0), "target")
        forms = xa_mpm_unwrap("reader", xa_try((lambda : xa_norm_vec_lits(forms0))))
        deps = xa_mpm_butlast(forms, None)
        mf = xa_mpm_last(forms)
        mname = nth(1, mf)
        sp = xa_mpm_split_body(tail(tail(mf)), None, None)
        hdrs = head(sp)
        body = tail(sp)
        mset = xa_mpm_macro_names(body, None)
        if (mset is None):
            return xa_mpm_reject("module defines no defmacro")
        else:
            _h = xa_mpm_chk_headers(hdrs, mset)
            rprep = xa_mpm_unwrap("reference expansion", xa_try((lambda : xa_mpm_flat_prep(forms))))
            rres = xa_mpm_run_waves("reference expansion", tail(rprep), head(rprep))
            ref = xa_mpm_unwrap("reference expansion", xa_try((lambda : xa_mpm_flat_post(head(rres), tail(rres)))))
            bstart = xa_mpm_unwrap("private expansion", xa_try((lambda : xa_mpm_body_prep(body))))
            bres = xa_mpm_run_waves("private expansion", body, bstart)
            ebody = xa_mpm_unwrap("private expansion", xa_try((lambda : xa_mpm_body_post(head(bres), tail(bres)))))
            exps = xa_mpm_export_set(hdrs, None)
            _k = xa_mpm_chk_exports_kept(xa_avl_keys_stk([exps], None), xa_mpm_def_names(body, None), xa_mpm_def_names(ebody, None))
            _sv = (
                xa_mpm_reject("macro expansion shares a vector literal")
                if (al_truthy(xa_esq_loop(ebody, {})) or al_truthy(xa_esq_loop(ref, {})))
                else True
            )
            out = cons(sym("module"), cons(mname, xa_append_fast(hdrs, ebody)))
            txt = xa_mpm_unwrap("format", xa_try((lambda : xa_fmt_src_prog_loop([out], None, xa_std_lparen(), xa_std_rparen()))))
            back = xa_mpm_unwrap("re-read", xa_try((lambda : xa_norm_vec_lits(xa_std_parse_lisp(txt)))))
            _one = (
                True
                if (pairp(back) and (tail(back) is None))
                else xa_mpm_reject("re-read yielded more than one form")
            )
            chk = xa_mpm_unwrap("re-flatten", xa_try((lambda : xa_mpm_flatten(xa_append_fast(deps, back)))))
            if al_truthy(xa_mpm_alpha_eq(xa_norm_vec_lits(ref), xa_norm_vec_lits(chk))):
                return txt
            else:
                return xa_mpm_reject("module-preserving expansion differs from the flattened reference expansion")

