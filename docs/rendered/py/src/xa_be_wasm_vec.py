# [Alien pure view (python) | 21 fns, 0 structs | 2 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Keep the scaffolding readiness query until all SIMD128 lowering has moved to this shard.
def xa_be_wasm_vec_ready_p():
    return None

# Select the exact fused helper at the AIR precision; subtraction is a distinct operation, not a negation.
# local
def xa_be_wasm_fma_helper(f32p, sub_p):
    if al_truthy(sub_p):
        if al_truthy(f32p):
            return "rt_fmsub_soft_f32"
        else:
            return "rt_fmsub_soft_f64"
    elif al_truthy(f32p):
        return "rt_fma_soft_f32"
    else:
        return "rt_fma_soft_f64"

# Lower scalar fused add or c - a*b without an intermediate floating-point operation or width change.
def xa_be_wasm_emit_fma(ins, sub_p, fx, mc, acc):
    d = head(xa_air_inst_dsts(ins))
    f32p = al_equal(xa_be_wasm_tyname(xa_air_v_dst_type(d)), "f32")
    vt = (125 if al_truthy(f32p) else 124)
    r = xa_be_wasm_ops(xa_air_inst_args(ins), [vt, vt, vt], fx, mc, acc)
    a = xa_obj_wasm_call(xa_be_wasm_fidx(xa_be_wasm_fma_helper(f32p, sub_p), tail(r)), head(r))
    return cons(xa_be_wasm_set(xa_air_v_dst_name(d), vt, fx, a), tail(r))

# Map both FP16 shapes to the same exact bit-conversion ABI.
# local
def xa_be_wasm_f16_helper(widen_p):
    if al_truthy(widen_p):
        return "rt_f16_to_f32"
    else:
        return "rt_f32_to_f16"

# Convert a raw half word or a binary32 value without routing through binary64.
def xa_be_wasm_emit_f16(ins, widen_p, fx, mc, acc):
    d = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
    r = xa_be_wasm_op(head(xa_air_inst_args(ins)), (126 if al_truthy(widen_p) else 125), None, fx, mc, acc)
    a = xa_obj_wasm_call(xa_be_wasm_fidx(xa_be_wasm_f16_helper(widen_p), tail(r)), head(r))
    return cons(xa_be_wasm_set(d, (125 if al_truthy(widen_p) else 126), fx, a), tail(r))

# Push one native-width lane without promoting f32 or altering its bit pattern.
# local
def xa_be_wasm_lane(op, code, k, fx, mc, acc):
    r = xa_be_wasm_op(op, 123, None, fx, mc, acc)
    return cons(xa_obj_wasm_simd_lane(code, k, head(r)), tail(r))

# Rebuild a fused float vector by applying the exact scalar helper independently to each lane.
# local
def xa_be_wasm_vfma_lanes(args, f32p, k, n, call_idx, fx, mc, acc):
    if (k >= n):
        return cons(acc, mc)
    else:
        code = (31 if al_truthy(f32p) else 33)
        ra = xa_be_wasm_lane(nth(0, args), code, k, fx, mc, acc)
        rb = xa_be_wasm_lane(nth(1, args), code, k, fx, tail(ra), head(ra))
        rc = xa_be_wasm_lane(nth(2, args), code, k, fx, tail(rb), head(rb))
        a = xa_obj_wasm_simd_lane((32 if al_truthy(f32p) else 34), k, xa_obj_wasm_call(call_idx, head(rc)))
        return xa_be_wasm_vfma_lanes(args, f32p, al_wrap((k + 1)), n, call_idx, fx, tail(rc), a)

# Lower integer v.fma lanes as a wrapping product and wrapping sum.
# local
def xa_be_wasm_vfma_int(args, ety, fx, mc, acc):
    a = nth(0, args)
    b = nth(1, args)
    r0 = (
        xa_be_wasm_emit_v_i8mul(a, b, fx, mc, acc)
        if al_equal(ety, "i8")
        else xa_be_wasm_vpush2(a, b, xa_be_wasm_vbin_code("v.mul", ety), fx, mc, acc)
    )
    r1 = xa_be_wasm_op(nth(2, args), 123, None, fx, tail(r0), head(r0))
    return cons(xa_obj_wasm_simd(xa_be_wasm_vbin_code("v.add", ety), head(r1)), tail(r1))

# Select lane-wise exact float fusion or the existing wrapping integer behavior for v.fma.
def xa_be_wasm_emit_vfma(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    d = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
    vi = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(head(args), fx))
    ety = head(vi)
    r = (
        (
            lambda f32p:
                (
                    lambda idx:
                        (
                            lambda r0:
                                xa_be_wasm_vfma_lanes(args, f32p, 0, nth(1, vi), idx, fx, tail(r0), head(r0))
                        )(xa_be_wasm_op(head(args), 123, None, fx, mc, acc))
                )(xa_be_wasm_fidx(xa_be_wasm_fma_helper(f32p, None), mc))
        )(al_equal(ety, "f32"))
        if al_truthy(xa_be_wasm_vfl_p(ety))
        else xa_be_wasm_vfma_int(args, ety, fx, mc, acc)
    )
    return cons(xa_be_wasm_set(d, 123, fx, head(r)), tail(r))

# Widen four unsigned half-word patterns from the selected half of the source vector.
# local
def xa_be_wasm_vf16_widen(src, base, k, idx, fx, mc, acc):
    if (k >= 4):
        return cons(acc, mc)
    else:
        r = xa_be_wasm_lane(src, 25, al_wrap((base + k)), fx, mc, acc)
        a = xa_obj_wasm_simd_lane(32, k, xa_obj_wasm_call(idx, cons(173, head(r))))
        return xa_be_wasm_vf16_widen(src, base, al_wrap((k + 1)), idx, fx, tail(r), a)

# Round four binary32 lanes and insert the returned half words at the given result offset.
# local
def xa_be_wasm_vf16_narrow(src, base, k, idx, fx, mc, acc):
    if (k >= 4):
        return cons(acc, mc)
    else:
        r = xa_be_wasm_lane(src, 31, k, fx, mc, acc)
        a = xa_obj_wasm_simd_lane(26, al_wrap((base + k)), cons(167, xa_obj_wasm_call(idx, head(r))))
        return xa_be_wasm_vf16_narrow(src, base, al_wrap((k + 1)), idx, fx, tail(r), a)

# Build the FP16 SIMD result entirely on the operand stack, without raw shadow-stack scratch.
def xa_be_wasm_emit_vf16(ins, widen_p, fx, mc, acc):
    args = xa_air_inst_args(ins)
    d = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
    idx = xa_be_wasm_fidx(xa_be_wasm_f16_helper(widen_p), mc)
    a0 = xa_obj_wasm_simd_bytes(12, xa_be_wasm_vconst_rep(0, 8, 2, None), acc)
    r = (
        xa_be_wasm_vf16_widen(head(args), al_wrap((4 * xa_air_v_op_arg1(nth(1, args)))), 0, idx, fx, mc, a0)
        if al_truthy(widen_p)
        else (
            lambda lo:
                xa_be_wasm_vf16_narrow(nth(1, args), 4, 0, idx, fx, tail(lo), head(lo))
        )(xa_be_wasm_vf16_narrow(head(args), 0, 0, idx, fx, mc, a0))
    )
    return cons(xa_be_wasm_set(d, 123, fx, head(r)), tail(r))

# Push a signed byte dot's four pair sums from the selected half of both inputs.
# local
def xa_be_wasm_sdot_byte_half(a, b, extend, fx, mc, acc):
    ra = xa_be_wasm_op(a, 123, None, fx, mc, acc)
    rb = xa_be_wasm_op(b, 123, None, fx, tail(ra), xa_obj_wasm_simd(extend, head(ra)))
    return cons(xa_obj_wasm_simd(186, xa_obj_wasm_simd(extend, head(rb))), tail(rb))

# Combine the selected pair sums across both halves; recompute the dots to avoid scratch locals.
# local
def xa_be_wasm_sdot_byte_shuffle(a, b, mask, fx, mc, acc):
    lo = xa_be_wasm_sdot_byte_half(a, b, 135, fx, mc, acc)
    hi = xa_be_wasm_sdot_byte_half(a, b, 136, fx, tail(lo), head(lo))
    return cons(xa_obj_wasm_simd_bytes(13, mask, head(hi)), tail(hi))

# Lower signed dot and add the i32x4 accumulator with wrapping SIMD128 addition.
def xa_be_wasm_emit_vsdot(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    a = nth(1, args)
    b = nth(2, args)
    d0 = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
    ety = head(xa_be_wasm_vinfo(xa_be_wasm_vop_ty(a, fx)))
    r0 = xa_be_wasm_op(head(args), 123, None, fx, mc, acc)
    r = (
        xa_be_wasm_vpush2(a, b, 186, fx, tail(r0), head(r0))
        if al_equal(ety, "i16")
        else (
            lambda ev:
                (
                    lambda od:
                        cons(xa_obj_wasm_simd(174, head(od)), tail(od))
                )(xa_be_wasm_sdot_byte_shuffle(a, b, [4, 5, 6, 7, 12, 13, 14, 15, 20, 21, 22, 23, 28, 29, 30, 31], fx, tail(ev), head(ev)))
        )(xa_be_wasm_sdot_byte_shuffle(a, b, [0, 1, 2, 3, 8, 9, 10, 11, 16, 17, 18, 19, 24, 25, 26, 27], fx, tail(r0), head(r0)))
    )
    return cons(xa_be_wasm_set(d0, 123, fx, xa_obj_wasm_simd(174, head(r))), tail(r))

# Lower one zero-argument AIR-L SIMD test body with the ordinary function encoder and memory-check stub.
def xa_be_wasm_sdot_fixture_bytes(src):
    parsed = xa_air_parse_str(src)
    m = (raise_err(tail(parsed)) if al_truthy(xa_air_err_p(parsed)) else tail(parsed))
    ok = xa_air_verify_mod_opts(m, True)
    fns = (
        xa_air_mod_funcs(m)
        if al_truthy(head(ok))
        else raise_err(xa_air_drv_join_errs(nth(1, ok), ""))
    )
    infos = map_put(map_put(map_put({}, "rt_wasm_oob_trap", [0]), "rt_wasm_stack_trap", [0]), "__wasm_chk16_off", [2])
    mc = map_put(map_put({}, "nogc", {}), "fns", infos)
    chk = nth(1, xa_be_wasm_stub_body("__wasm_chk16_off", mc))
    return xa_obj_wasm_emit(
        [
            cons(sym("types"), [[None, [126]], [None, None], [[126, 126], [127]]]),
            cons(sym("imports"), [["host", "trap", 1], ["host", "unused", 1]]),
            cons(sym("funcs"), [[2, None, reverse(chk)], xa_be_wasm_simd_fn(head(fns), 0, 0, mc)]),
            cons(sym("memory"), [19, 19]),
            cons(sym("globals"), xa_be_wasm_globals(1245184, 0, 0, mc)),
            cons(sym("exports"), [["check", 0, 3], ["memory", 2, 0]])
        ]
    )

# Use the production shaker and emitter for raw SIMD tests that require exact runtime fallbacks.
# local
# !caps: (!io !try !jit)
def xa_be_wasm_fpx_fixture_bytes(src):
    parsed = xa_air_parse_str(src)
    raw = (raise_err(tail(parsed)) if al_truthy(xa_air_err_p(parsed)) else tail(parsed))
    verified = xa_air_m4b_require_verified(xa_air_verify_mod_opts(raw, True))
    td = xa_tgt_lookup("wasm32-unknown-unknown")
    p = xa_obj_prep_lmod(
        [
            [sym("extern-c"), sym("dummy"), "dummy", None, sym("->"), sym("i64")],
            [sym("def"), sym("noop"), None, sym("!ffi"), [sym("dummy")]]
        ],
        td,
        None,
        "",
        None,
        None,
        "all",
        True,
        None,
        None,
        None,
        None
    )
    prepared = nth(1, p)
    m = xa_air_mk_mod(
        "fixture",
        xa_air_mod_data(prepared),
        xa_append_fast(xa_air_mod_funcs(raw), xa_air_mod_funcs(prepared)),
        cons("privileged", xa_air_mod_attrs(prepared))
    )
    return xa_be_wasm_compile_mod(
        nth(0, p),
        m,
        nth(2, p),
        nth(3, p),
        nth(4, p),
        None,
        "",
        None,
        nth(6, p),
        td,
        65536
    )

# Write the signed-dot encoding fixture or a full-runtime FP regression fixture.
# !caps: (!io !fs !try !jit)
def xa_be_wasm_sdot_fixture_cli():
    args = xa_obj_cli_after_dd(sys_argv())
    src = read_file(head(args))
    xa_obj_write_file(
        nth(1, args),
        (
            xa_be_wasm_fpx_fixture_bytes(src)
            if al_truthy(nth(2, args))
            else xa_be_wasm_sdot_fixture_bytes(src)
        )
    )
    return 0

# Resolve and validate wasm32 linear-memory limits and import mode, returning `(list init-pages max-pages import-p)`.
# The maximum must hold the static image plus the startup heap (xa-be-wasm-init-heap-pages), and an imported memory
# owns the `env.memory` import name, which no function import of `imports` may reuse (the module could never link).
# Placed in this shard to keep xa_be_wasm.aln below the 3,000-line file cap.
def xa_be_wasm_mem_plan(image_pages, wasi, imports, mc):
    raw_max = xa_be_wasm_o(mc, "max-pages")
    max_pages = (raw_max if numberp(raw_max) else xa_be_wasm_max_pages())
    _mchk = (
        raise_err(("xa-be-wasm: invalid max-pages " + str(max_pages) + " (expected 1..65536)"))
        if ((max_pages < 1) or (max_pages > 65536))
        else True
    )
    imp_mem = al_bool((not (xa_be_wasm_o(mc, "import-memory") is None)))
    _ichk = (
        raise_err("xa-be-wasm: --wasm-import-memory is only supported on wasm32-web (wasm32-unknown-unknown)")
        if (al_truthy(imp_mem) and al_truthy(wasi))
        else True
    )
    _cchk = (
        raise_err(("xa-be-wasm: --wasm-import-memory reserves the env.memory import, but extern-c symbol " + "\"memory\" also imports env.memory (rename the extern-c symbol)"))
        if (al_truthy(imp_mem) and al_truthy(xa_be_wasm_env_import_p(imports, "memory")))
        else True
    )
    raw_min = xa_be_wasm_o(mc, "min-pages")
    min_pages = (raw_min if numberp(raw_min) else (max_pages if (max_pages < 128) else 128))
    _nchk = (
        raise_err(("xa-be-wasm: min-pages (" + str(min_pages) + ") exceeds max-pages (" + str(max_pages) + ")"))
        if ((min_pages < 1) or (min_pages > max_pages))
        else True
    )
    init_pages = (image_pages if (image_pages > min_pages) else min_pages)
    need_pages = al_wrap((image_pages + xa_be_wasm_init_heap_pages(mc)))
    if (image_pages >= max_pages):
        raise RuntimeError(("xa-be-wasm: static image (" + str(image_pages) + " pages) meets or exceeds wasm32 memory maximum (" + str(max_pages) + " pages)"))
    elif (need_pages > max_pages):
        raise RuntimeError(("xa-be-wasm: wasm32 memory maximum (" + str(max_pages) + " pages) cannot hold the static image (" + str(image_pages) + " pages) plus the runtime startup heap; it needs at least " + str(need_pages) + " pages"))
    else:
        return [init_pages, max_pages, imp_mem]

# Whole 64 KiB pages the runtime maps above the static image while it starts (rt_init_main_tc): the --gc-size
# nursery and the 135168-byte symbol table. A smaller maximum builds a module whose initialization always fails.
def xa_be_wasm_init_heap_pages(mc):
    nb = xa_be_wasm_mg(mc, "nursery")
    return al_div(al_wrap((al_wrap(((nb if numberp(nb) else 4194304) + 135168)) + 65535)), 65536)

# True when an import entry of `imps` (`(module field ...)`) is `env.<field>`.
def xa_be_wasm_env_import_p(imps, field):
    if (imps is None):
        return None
    elif (al_equal(nth(0, head(imps)), "env") and al_equal(nth(1, head(imps)), field)):
        return True
    else:
        return xa_be_wasm_env_import_p(tail(imps), field)

