# [Alien pure view (python) | 181 fns, 0 structs | 3 effectful]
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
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
# !caps: (!io !fs-ro !try !jit)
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

# Scan one forward unresolved Wasm body for direct call/ref targets (`call`/`return_call`/`ref.func`/`tbr`),
# data-label placeholders (`a32`/`a64`), and lazy thunk-slot placeholders (`tslot`).
def xa_be_wasm_scan_rec_body(xs, oob_fidx, tgs, refs, tns):
    if (xs is None):
        return [tgs, refs, tns]
    elif pairp(head(xs)):
        h = head(head(xs))
        if (al_eq(h, sym("a32")) or al_eq(h, sym("a64"))):
            return xa_be_wasm_scan_rec_body(tail(xs), oob_fidx, tgs, cons(nth(1, head(xs)), refs), tns)
        elif al_eq(h, sym("tslot")):
            return xa_be_wasm_scan_rec_body(tail(xs), oob_fidx, tgs, refs, cons(nth(1, head(xs)), tns))
        elif al_eq(h, sym("tbr")):
            return xa_be_wasm_scan_rec_body(tail(xs), oob_fidx, cons(oob_fidx, tgs), refs, tns)
        else:
            return xa_be_wasm_scan_rec_body(tail(xs), oob_fidx, tgs, refs, tns)
    elif (al_num_eq(head(xs), 16) or al_num_eq(head(xs), 18) or al_num_eq(head(xs), 210)):
        r = xa_obj_wasm_pp_uleb(tail(xs), 0, 1)
        return xa_be_wasm_scan_rec_body(tail(r), oob_fidx, cons(head(r), tgs), refs, tns)
    else:
        return xa_be_wasm_scan_rec_body(head(xa_obj_wasm_pp_copy_imm(head(xs), tail(xs), None)), oob_fidx, tgs, refs, tns)

# Scan all pre-finished records starting at index `idx`, building `(list callmap refmap tslotmap)`.
def xa_be_wasm_scan_recs(recs, idx, oob_fidx, cmap, rmap, tmap):
    if (recs is None):
        return [cmap, rmap, tmap]
    else:
        sr = xa_be_wasm_scan_rec_body(reverse(nth(4, head(recs))), oob_fidx, None, None, None)
        return xa_be_wasm_scan_recs(tail(recs), al_wrap((idx + 1)), oob_fidx, map_put(cmap, idx, nth(0, sr)), map_put(rmap, idx, nth(1, sr)), map_put(tmap, idx, nth(2, sr)))

# First non-label opcode in a forward data block, or -1 if none.
# local
def xa_be_wasm_blk_first_op(ins):
    if (ins is None):
        return -1
    elif al_num_eq(head(head(ins)), 0):
        return xa_be_wasm_blk_first_op(tail(ins))
    else:
        return head(head(ins))

# Finalize one reversed data block with its leading align directives, enforcing align8 before quad/zero payloads.
# local
def xa_be_wasm_finalize_blk(al_rev, body_rev):
    body = reverse(body_rev)
    fop = xa_be_wasm_blk_first_op(body)
    if pairp(al_rev):
        return xa_append_fast(reverse(al_rev), body)
    elif (al_num_eq(fop, 46) or al_num_eq(fop, 47) or al_num_eq(fop, 49)):
        return cons([50], body)
    else:
        return body

# True when reversed block body `body` contains any data payload op (anything other than label/align8/align16).
# local
def xa_be_wasm_body_has_payload_p(body):
    if (body is None):
        return None
    else:
        op = head(head(body))
        if (al_num_eq(op, 0) or al_num_eq(op, 50) or al_num_eq(op, 51)):
            return xa_be_wasm_body_has_payload_p(tail(body))
        else:
            return True

# Split normalized data IR into atomic `(list labels insts)` blocks, keeping `rt_static_roots_start..end` contiguous.
# Fails closed if any data payload appears without a preceding label.
def xa_be_wasm_split_data_blocks(ins, al, lbls, body, in_roots, acc):
    if (ins is None):
        if (pairp(body) and (lbls is None)):
            raise RuntimeError("xa-be-wasm-split-data-blocks: unlabeled data item")
        else:
            return reverse((cons([lbls, xa_be_wasm_finalize_blk(al, body)], acc) if pairp(lbls) else acc))
    else:
        x = head(ins)
        op = head(x)
        if al_truthy(in_roots):
            lbls1 = (cons(nth(1, x), lbls) if al_num_eq(op, 0) else lbls)
            body1 = cons(x, body)
            if (al_num_eq(op, 0) and al_equal(nth(1, x), "rt_static_roots_end")):
                return xa_be_wasm_split_data_blocks(tail(ins), None, None, None, None, cons([lbls1, xa_be_wasm_finalize_blk(al, body1)], acc))
            else:
                return xa_be_wasm_split_data_blocks(tail(ins), al, lbls1, body1, True, acc)
        elif (al_num_eq(op, 50) or al_num_eq(op, 51)):
            if al_truthy(xa_be_wasm_body_has_payload_p(body)):
                if (lbls is None):
                    raise RuntimeError("xa-be-wasm-split-data-blocks: unlabeled data item")
                else:
                    return xa_be_wasm_split_data_blocks(tail(ins), [x], None, None, None, cons([lbls, xa_be_wasm_finalize_blk(al, body)], acc))
            elif pairp(body):
                return xa_be_wasm_split_data_blocks(tail(ins), al, lbls, cons(x, body), None, acc)
            else:
                return xa_be_wasm_split_data_blocks(tail(ins), cons(x, al), lbls, body, None, acc)
        elif al_num_eq(op, 0):
            nm = nth(1, x)
            if al_equal(nm, "rt_static_roots_start"):
                if (pairp(body) and (lbls is None)):
                    raise RuntimeError("xa-be-wasm-split-data-blocks: unlabeled data item")
                else:
                    acc1 = (cons([lbls, xa_be_wasm_finalize_blk(al, body)], acc) if pairp(lbls) else acc)
                    return xa_be_wasm_split_data_blocks(tail(ins), (None if pairp(body) else al), [nm], [x], True, acc1)
            elif al_truthy(xa_be_wasm_body_has_payload_p(body)):
                if (lbls is None):
                    raise RuntimeError("xa-be-wasm-split-data-blocks: unlabeled data item")
                else:
                    return xa_be_wasm_split_data_blocks(tail(ins), None, [nm], [x], None, cons([lbls, xa_be_wasm_finalize_blk(al, body)], acc))
            else:
                return xa_be_wasm_split_data_blocks(tail(ins), al, cons(nm, lbls), cons(x, body), None, acc)
        elif (lbls is None):
            raise RuntimeError(("xa-be-wasm-split-data-blocks: unlabeled data item op " + str(op)))
        else:
            return xa_be_wasm_split_data_blocks(tail(ins), al, lbls, cons(x, body), None, acc)

# True when any label in `lbls` is present in `ref`.
# local
def xa_be_wasm_blk_live_p(lbls, ref):
    if (lbls is None):
        return None
    elif (not (ref.get(head(lbls)) is None)):
        return True
    else:
        return xa_be_wasm_blk_live_p(tail(lbls), ref)

# Collect quad-label references from every block in `blks` that is currently live in `ref`.
# local
def xa_be_wasm_filter_blks_refs(blks, ref):
    if (blks is None):
        return ref
    else:
        b = head(blks)
        return xa_be_wasm_filter_blks_refs(tail(blks), (
            xa_be_wasm_collect_data_refs(nth(1, b), ref)
            if al_truthy(xa_be_wasm_blk_live_p(head(b), ref))
            else ref
        ))

# Flatten instructions of all live blocks in `blks` in original emission order.
def xa_be_wasm_flatten_live_blks(blks, ref, acc):
    if (blks is None):
        return reverse(acc)
    else:
        b = head(blks)
        return xa_be_wasm_flatten_live_blks(tail(blks), ref, (xa_rev_prepend(nth(1, b), acc) if al_truthy(xa_be_wasm_blk_live_p(head(b), ref)) else acc))

# Insert every string in `xs` into label-set map `m`.
# local
def xa_be_wasm_put_lbls(xs, m):
    if (xs is None):
        return m
    else:
        return xa_be_wasm_put_lbls(tail(xs), map_put(m, head(xs), True))

# Add all data-label references of reachable function indices `ks` from `rmap` into `ref`.
# local
def xa_be_wasm_add_fidx_refs(ks, rmap, ref):
    if (ks is None):
        return ref
    else:
        return xa_be_wasm_add_fidx_refs(tail(ks), rmap, xa_be_wasm_put_lbls(rmap.get(head(ks)), ref))

# Compute least-fixpoint data reachability across `rt-blks`, `raw-blks`, `fnclos`, and `strs`.
# local
def xa_be_wasm_data_fix(mod, funord, strord, rt_blks, raw_blks, ref):
    ref1 = xa_be_wasm_filter_blks_refs(rt_blks, ref)
    ref2 = xa_be_wasm_filter_blks_refs(raw_blks, ref1)
    used_clos = xa_be_wasm_used_fnclos(funord, mod, ref2, None)
    used_strs = xa_be_wasm_used_strs(strord, mod, ref2, None)
    ref3 = xa_be_wasm_collect_data_refs(
        xa_norm_insts(reverse(xa_emit_data_fnclos(used_clos, mod, None))),
        ref2
    )
    ref4 = xa_be_wasm_collect_data_refs(xa_norm_insts(reverse(xa_emit_data_strs(used_strs, mod, None))), ref3)
    if (al_len(ref4) > al_len(ref)):
        return xa_be_wasm_data_fix(mod, funord, strord, rt_blks, raw_blks, ref4)
    else:
        return [ref4, used_strs, used_clos]

# Collect all lazy thunk-slot function names referenced by reachable function indices `ks` via `tmap`.
# local
def xa_be_wasm_add_fidx_thunks(ks, tmap, acc):
    if (ks is None):
        return acc
    else:
        return xa_be_wasm_add_fidx_thunks(tail(ks), tmap, xa_rev_prepend(tmap.get(head(ks)), acc))

# Scan closure-thunk bodies for newly reached function names `fnms`, threading `(list seen-th ord-rev tgs refs)`.
# local
def xa_be_wasm_scan_thunks_list(fnms, mc3, oob_fidx, seen_th, ord_rev, tgs, refs):
    if (fnms is None):
        return [seen_th, ord_rev, tgs, refs]
    else:
        fnm = head(fnms)
        if ((fnm is None) or (not (seen_th.get(fnm) is None))):
            return xa_be_wasm_scan_thunks_list(tail(fnms), mc3, oob_fidx, seen_th, ord_rev, tgs, refs)
        else:
            sr = xa_be_wasm_scan_rec_body(reverse(xa_be_wasm_thunk_body(fnm, mc3)), oob_fidx, tgs, refs, None)
            return xa_be_wasm_scan_thunks_list(xa_append_fast(nth(2, sr), tail(fnms)), mc3, oob_fidx, map_put(seen_th, fnm, True), cons(fnm, ord_rev), nth(0, sr), nth(1, sr))

# Map reachable data labels `ks` that name code labels to their AIR function names onto `acc`.
# local
def xa_be_wasm_code_lbls_to_fnms(ks, mc3, acc):
    if (ks is None):
        return acc
    else:
        fnm = xa_be_wasm_code_lbl_name(head(ks), mc3)
        return xa_be_wasm_code_lbls_to_fnms(tail(ks), mc3, (acc if (fnm is None) else cons(fnm, acc)))

# Filter `tgs` to function indices not yet present in `seen`.
# local
def xa_be_wasm_unseen_tgs(tgs, seen, acc):
    if (tgs is None):
        return acc
    elif (not (seen.get(head(tgs)) is None)):
        return xa_be_wasm_unseen_tgs(tail(tgs), seen, acc)
    else:
        return xa_be_wasm_unseen_tgs(tail(tgs), seen, cons(head(tgs), acc))

# Iterate joint function + data + lazy closure-thunk reachability to a fixed point.
# local
def xa_be_wasm_joint_loop(roots, seen, seen_th, ord_rev, ref, cmap, rmap, tmap, mod, funord, strord, rt_blks, raw_blks, mc3, oob_fidx):
    seen1 = xa_obj_wasm_pp_reach(roots, cmap, seen)
    ks = map_keys(seen1)
    ref1 = xa_be_wasm_add_fidx_refs(ks, rmap, ref)
    df = xa_be_wasm_data_fix(mod, funord, strord, rt_blks, raw_blks, ref1)
    ref2 = nth(0, df)
    th_cands = xa_be_wasm_code_lbls_to_fnms(map_keys(ref2), mc3, xa_be_wasm_add_fidx_thunks(ks, tmap, None))
    tr = xa_be_wasm_scan_thunks_list(th_cands, mc3, oob_fidx, seen_th, ord_rev, None, None)
    seen_th2 = nth(0, tr)
    ord_rev2 = nth(1, tr)
    new_tgs = xa_be_wasm_unseen_tgs(nth(2, tr), seen1, None)
    ref3 = xa_be_wasm_put_lbls(nth(3, tr), ref2)
    if (pairp(new_tgs) or (al_len(ref3) > al_len(ref2)) or (al_len(seen_th2) > al_len(seen_th))):
        return xa_be_wasm_joint_loop(new_tgs, seen1, seen_th2, ord_rev2, ref3, cmap, rmap, tmap, mod, funord, strord, rt_blks, raw_blks, mc3, oob_fidx)
    else:
        return [seen1, ref3, nth(1, df), nth(2, df), reverse(ord_rev2)]

# Allocate final closure table slots 1..N in deterministic order for all surviving reached thunks.
# local
def xa_be_wasm_alloc_thunks(fnms, mc):
    if (fnms is None):
        return mc
    else:
        return xa_be_wasm_alloc_thunks(tail(fnms), tail(xa_be_wasm_thunk_slot(head(fnms), mc)))

# Filter public export names to functions whose static closure label is already live in `ref-final`.
# local
def xa_be_wasm_filter_live_exports(names, mod, ref_final, acc):
    if (names is None):
        return reverse(acc)
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        clbl = xa_clo_lbl_of(head(frec), fname, mod)
        return xa_be_wasm_filter_live_exports(tail(names), mod, ref_final, (cons(fname, acc) if (not (ref_final.get(clbl) is None)) else acc))

# Emit zero-initialized 8-byte slots for `xsym_*` / `xq_*` so the active data segment skips the zero run.
# local
def xa_be_wasm_emit_zero_slots(ents, pfx, mod, acc):
    if (ents is None):
        return acc
    else:
        return xa_be_wasm_emit_zero_slots(tail(ents), pfx, mod, xa_asm(acc, label(xa_obj_sym(pfx, head(head(ents)), mod)), quad_data(0)))

# Emit a packed byte blob of `(u32-le len, raw bytes)` entries for startup symbol or BigInt loops.
# local
def xa_be_wasm_emit_packed_blob(ents, acc):
    if (ents is None):
        return acc
    else:
        s = tail(head(ents))
        n = al_len(s)
        b0 = (n & 255)
        b1 = ((n >> 8) & 255)
        b2 = ((n >> 16) & 255)
        b3 = ((n >> 24) & 255)
        hdr = bytes_concat([bytes_byte(b0), bytes_byte(b1), bytes_byte(b2), bytes_byte(b3)])
        return xa_be_wasm_emit_packed_blob(tail(ents), cons([48, s], cons([48, hdr], acc)))

# Build the globals/slots/blobs prefix `d7` for live BigInts, quotes, symbols, static-quote DAGs, and mutable globals.
# local
def xa_be_wasm_build_d7(mod, lbigs, lquos, lsyms, qbss, qdata):
    d0a = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            xa_be_wasm_emit_zero_slots(lsyms, "xsym_", mod, __th_5)
                                    )(xa_asm_lbl("xa_wasm_sym_slots_start", __th_4))
                            )(xa_be_wasm_emit_zero_slots(lquos, "xq_", mod, __th_3))
                    )(xa_be_wasm_emit_zero_slots(lbigs, "xbig_", mod, __th_2))
            )(xa_asm_lbl("xa_wasm_big_slots_start", __th_1))
    )(xa_asm(None, label("xa_user_globals_start"), label("xa_const_globals_start")))
    d0b = (d0a if (qbss is None) else xa_append_fast(qbss, d0a))
    d0 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            xa_asm_lbl("xa_user_globals_end", __th_5)
                                    )(xa_asm_lbl("xa_mut_globals_end", __th_4))
                            )(xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod)), mod, __th_3))
                    )(xa_asm_lbl("xa_mut_globals_start", __th_2))
            )(xa_asm_lbl("xa_const_globals_end", __th_1))
    )(d0b)
    d1 = (
        d0
        if (lsyms is None)
        else cons([50], xa_be_wasm_emit_packed_blob(lsyms, xa_asm(d0, label("xa_wasm_sym_blob"))))
    )
    d2 = (
        d1
        if (lbigs is None)
        else cons([50], xa_be_wasm_emit_packed_blob(lbigs, xa_asm(d1, label("xa_wasm_big_blob"))))
    )
    if (qdata is None):
        return d2
    else:
        return xa_append_fast(qdata, d2)

# Build `xa_exports_table` (only for live static closures) and `xa_prof_table` strictly when referenced in `ref-final`.
# local
def xa_be_wasm_build_tail_rev(mod, ref_final):
    t0 = (
        None
        if (ref_final.get("xa_exports_table") is None)
        else (
            lambda __th_1:
                (
                    lambda __th_2:
                        xa_emit_exports_term_onto(__th_2)
                )(xa_emit_data_exports_body(
                        xa_be_wasm_filter_live_exports(xa_export_names_for(mod), mod, ref_final, None),
                        mod,
                        __th_1
                    ))
        )(xa_asm(None, label("xa_exports_table")))
    )
    if (ref_final.get("xa_prof_table") is None):
        return t0
    else:
        return xa_emit_data_prof_table(mod, t0)

# Jointly shake wasm32 functions, runtime `.data`, pooled raw data, static closures, and interned strings.
# Returns `(list segs amap ffi-base ffi-limit mmap-base mc4 live-seen)`.
def xa_be_wasm_layout_data_shaken(pre_recs, nimp, export_fidxs, bclo_refs, mc3):
    mod = mc3.get("cmod")
    oob_fidx = xa_be_wasm_fidx("rt_wasm_oob_trap", mc3)
    sr = xa_be_wasm_scan_recs(pre_recs, nimp, oob_fidx, {}, {}, {})
    rt_blks = xa_be_wasm_split_data_blocks(xa_norm_insts(xa_be_wasm_rt_data(bclo_refs)), None, None, None, None, None)
    owndata = xa_be_wasm_own_data()
    d7 = xa_be_wasm_build_d7(mod, mc3.get("live-bigs"), mc3.get("live-quos"), mc3.get("live-syms"), mc3.get("qs-bss"), mc3.get("qs-data"))
    raw_blks = xa_be_wasm_split_data_blocks(xa_norm_insts(xa_air_pool_raw_data(xa_cmod_xcmdata(mod))), None, None, None, None, None)
    base_ref = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_wasm_collect_data_refs(xa_norm_insts(reverse(d7)), __th_2)
            )(xa_be_wasm_collect_data_refs(owndata, __th_1))
    )(map_put(map_put(map_put({}, "rt_static_roots_start", True), "rt_str_empty", True), "rt_semi_size", True))
    jf = xa_be_wasm_joint_loop(export_fidxs, {}, {}, None, base_ref, nth(0, sr), nth(1, sr), nth(2, sr), mod, xa_cmod_xcmfunord(mod), reverse(xa_cmod_xcmstrord(mod)), rt_blks, raw_blks, mc3, oob_fidx)
    live_seen = nth(0, jf)
    ref_final = nth(1, jf)
    mc3b = xa_be_wasm_alloc_thunks(nth(4, jf), mc3)
    tail_rev = xa_be_wasm_build_tail_rev(mod, ref_final)
    rtdata = xa_be_wasm_flatten_live_blks(rt_blks, ref_final, None)
    raw_kept = xa_be_wasm_flatten_live_blks(raw_blks, ref_final, None)
    udata = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (
                                        lambda __th_5:
                                            (lambda __th_6: xa_norm_insts(__th_6))(reverse(__th_5))
                                    )(xa_rev_prepend(reverse(tail_rev), __th_4))
                            )(xa_emit_data_fnclos(nth(3, jf), mod, __th_3))
                    )(xa_rev_prepend(raw_kept, __th_2))
            )(xa_emit_data_strs(nth(2, jf), mod, __th_1))
    )(d7)
    data_all = xa_append_fast(rtdata, xa_append_fast(udata, owndata))
    base = xa_be_wasm_data_base(mc3b)
    p1 = xa_be_wasm_data_pass1(data_all, base, {})
    ffi_base = xa_be_wasm_align(head(p1), 65536)
    ffi_limit = (ffi_base + xa_be_wasm_ffi_size(mc3b))
    mmap_base = ffi_limit
    amap = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    xa_be_wasm_mput("rt_wasm_ffi_limit", ffi_limit, __th_4)
                            )(xa_be_wasm_mput("rt_wasm_ffi_base", ffi_base, __th_3))
                    )(xa_be_wasm_mput("rt_wasm_mmap_base", mmap_base, __th_2))
            )(xa_be_wasm_mput("rt_wasm_scratch_cells", xa_be_wasm_scratch(mc3b), __th_1))
    )(tail(p1))
    p2 = xa_be_wasm_data_pass2(data_all, base, amap, mc3b, None)
    segs = xa_be_wasm_segments(reverse(head(p2)), base)
    return [segs, amap, ffi_base, ffi_limit, mmap_base, tail(p2), live_seen]

# Finish live records and thunks into post-processed funcs; provably unreachable pre-recs become empty stubs.
def xa_be_wasm_finish_funcs_live(recs, idx, thunk_base, live_seen, amap, mc, acc, names):
    if (recs is None):
        return [reverse(acc), mc, reverse(names)]
    else:
        r = head(recs)
        if ((idx < thunk_base) and (live_seen.get(idx) is None)):
            return xa_be_wasm_finish_funcs_live(tail(recs), al_wrap((idx + 1)), thunk_base, live_seen, amap, mc, cons([0, None, None, None, None], acc), cons(nth(0, r), names))
        else:
            tr = xa_be_wasm_type_idx(nth(1, r), nth(2, r), mc)
            np = xa_obj_wasm_len(nth(1, r))
            res0 = xa_be_wasm_resolve_body(nth(4, r), amap, mc.get("thunks"), None)
            res1 = xa_be_wasm_peep_setget(res0, np)
            pp = xa_obj_wasm_pp_body(res1, np, nth(3, r), nth(2, r), xa_be_wasm_fidx("rt_wasm_oob_trap", mc))
            return xa_be_wasm_finish_funcs_live(tail(recs), al_wrap((idx + 1)), thunk_base, live_seen, amap, tail(tr), cons([head(tr), nth(2, pp), nth(0, pp), nth(1, pp), nth(3, pp)], acc), cons(nth(0, r), names))

# Map every user function label (flbl and clbl) in `fn-lbl-map` back to its AIR function name.
# local
def xa_be_wasm_ufn_lbl_rev(flm, ks, m):
    if (ks is None):
        return m
    else:
        nm = head(ks)
        h = flm.get(nm)
        if (h is None):
            return xa_be_wasm_ufn_lbl_rev(flm, tail(ks), m)
        else:
            m1 = (map_put(m, nth(0, h), nm) if stringp(nth(0, h)) else m)
            m2 = (map_put(m1, nth(1, h), nm) if stringp(nth(1, h)) else m1)
            return xa_be_wasm_ufn_lbl_rev(flm, tail(ks), m2)

# Resolve an AIR callee or label string `s` to a user function name in `ufn-set`, or nil.
# local
def xa_be_wasm_ufn_resolve(s, ufn_set, lbl_rev):
    if (not stringp(s)):
        return None
    elif (not (ufn_set.get(s) is None)):
        return s
    else:
        hit = lbl_rev.get(s)
        if (stringp(hit) and (not (ufn_set.get(hit) is None))):
            return hit
        else:
            return None

# Collect user function names referenced by instructions `i..n-1` of a block.
# local
def xa_be_wasm_ufn_scan_insts(insts, i, n, ufn_set, lbl_rev, acc):
    if (i >= n):
        return acc
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        cand = (xa_air_v_callee_name(args) if (al_equal(op, "call") or al_equal(op, "call.u") or al_equal(op, "h.clo.new")) else (str(xa_air_v_op_arg1(head(args))) if al_equal(op, "l.sym.addr") else None))
        hit = (None if (cand is None) else xa_be_wasm_ufn_resolve(cand, ufn_set, lbl_rev))
        return xa_be_wasm_ufn_scan_insts(insts, al_wrap((i + 1)), n, ufn_set, lbl_rev, (acc if (hit is None) else cons(hit, acc)))

# Collect user function names referenced by blocks `bi..nb-1` (instructions and terminators).
# local
def xa_be_wasm_ufn_scan_blks(blks, bi, nb, ufn_set, lbl_rev, acc):
    if (bi >= nb):
        return acc
    else:
        b = xa_air_v_blk_at(blks, bi)
        insts = xa_air_blk_insts(b)
        a1 = xa_be_wasm_ufn_scan_insts(insts, 0, xa_air_v_ninsts(insts), ufn_set, lbl_rev, acc)
        tm = xa_air_blk_term(b)
        op = ("" if (tm is None) else str(xa_air_term_op(tm)))
        hit = (
            xa_be_wasm_ufn_resolve(xa_air_v_callee_name(xa_air_term_args(tm)), ufn_set, lbl_rev)
            if (al_equal(op, "tailcall") or al_equal(op, "tailcall.u"))
            else None
        )
        return xa_be_wasm_ufn_scan_blks(blks, al_wrap((bi + 1)), nb, ufn_set, lbl_rev, (a1 if (hit is None) else cons(hit, a1)))

# Worklist DFS marking every user function transitively reachable from `wl`.
# local
def xa_be_wasm_ufn_reach(wl, seen, fn_map, ufn_set, lbl_rev):
    if (wl is None):
        return seen
    elif (not (seen.get(head(wl)) is None)):
        return xa_be_wasm_ufn_reach(tail(wl), seen, fn_map, ufn_set, lbl_rev)
    else:
        nm = head(wl)
        f = fn_map.get(nm)
        blks = (None if (f is None) else xa_air_fn_blocks(f))
        refs = (
            None
            if (blks is None)
            else xa_be_wasm_ufn_scan_blks(blks, 0, xa_air_v_nblks(blks), ufn_set, lbl_rev, None)
        )
        return xa_be_wasm_ufn_reach(xa_rev_prepend(refs, tail(wl)), map_put(seen, nm, True), fn_map, ufn_set, lbl_rev)

# Index AIR functions by name into `(cons name->fn name->t)`.
# local
def xa_be_wasm_index_fns(fns, fn_m, set_m):
    if (fns is None):
        return cons(fn_m, set_m)
    else:
        f = head(fns)
        nm = xa_air_fn_name(f)
        return xa_be_wasm_index_fns(tail(fns), map_put(fn_m, nm, f), map_put(set_m, nm, True))

# Collect export-c Alien target names into root list `acc`.
# local
def xa_be_wasm_exp_targets(exps, acc):
    if (exps is None):
        return acc
    else:
        return xa_be_wasm_exp_targets(tail(exps), cons(xa_ffi_exp_alien_fn(head(exps)), acc))

# Filter AIR functions to those marked in `seen`, preserving module order.
# local
def xa_be_wasm_filter_air_fns(fns, seen, acc):
    if (fns is None):
        return reverse(acc)
    else:
        f = head(fns)
        return xa_be_wasm_filter_air_fns(tail(fns), seen, (acc if (seen.get(xa_air_fn_name(f)) is None) else cons(f, acc)))

# Shake dead user AIR functions from Wasm32 entry roots (`main`/`xa-cli-main`, `top-fn`, `export-c` targets) before
# runtime lowering so dead user modules never pull in runtime routines, symbols, or quotes.
def xa_be_wasm_shake_user_lmod(lmod, cmod, top_fn, fn_lbl_map, lib_p, exps):
    ufns = xa_air_mod_funcs(lmod)
    idx = xa_be_wasm_index_fns(ufns, {}, {})
    fn_m = head(idx)
    ufn_set = tail(idx)
    lbl_rev = xa_be_wasm_ufn_lbl_rev(fn_lbl_map, map_keys(fn_lbl_map), {})
    r0 = xa_be_wasm_exp_targets(exps, None)
    r1 = (
        cons(top_fn, r0)
        if ((not (xa_cmod_xcmtops(cmod) is None)) and
            stringp(top_fn) and
            (not (ufn_set.get(top_fn) is None)))
        else r0
    )
    r2 = (r1 if al_truthy(lib_p) else (cons("xa-cli-main", r1) if (not (ufn_set.get("xa-cli-main") is None)) else (cons("main", r1) if (not (ufn_set.get("main") is None)) else r1)))
    seen = xa_be_wasm_ufn_reach(r2, {}, fn_m, ufn_set, lbl_rev)
    kept = xa_be_wasm_filter_air_fns(ufns, seen, None)
    return xa_air_mk_mod(xa_air_mod_name(lmod), xa_air_mod_data(lmod), kept, xa_air_mod_attrs(lmod))

# True when string `s` contains substring `needle`.
# local
def xa_be_wasm_str_has_p(s, needle):
    return (stringp(s) and al_bool((string_find(s, needle, 0) >= 0)))

# Mark all optional subtypes conservatively present (used when a dynamic allocation header is seen).
# local
def xa_be_wasm_caps_all_subtypes(m):
    __th_1 = m
    __th_2 = xa_be_wasm_mput("uses-heap", True, __th_1)
    __th_3 = xa_be_wasm_mput("has-f64", True, __th_2)
    __th_4 = xa_be_wasm_mput("has-f32v", True, __th_3)
    __th_5 = xa_be_wasm_mput("has-f64v", True, __th_4)
    __th_6 = xa_be_wasm_mput("has-i32v", True, __th_5)
    __th_7 = xa_be_wasm_mput("has-i64v", True, __th_6)
    __th_8 = xa_be_wasm_mput("has-u8v", True, __th_7)
    __th_9 = xa_be_wasm_mput("has-f64s", True, __th_8)
    __th_10 = xa_be_wasm_mput("has-i64s", True, __th_9)
    __th_11 = xa_be_wasm_mput("has-slice", True, __th_10)
    __th_12 = xa_be_wasm_mput("has-map", True, __th_11)
    __th_13 = xa_be_wasm_mput("has-vec", True, __th_12)
    __th_14 = xa_be_wasm_mput("has-big", True, __th_13)
    return xa_be_wasm_mput("has-pid", True, __th_14)

# Update capability flags from an immediate `l.alloc` / `l.alloc.fill` header word.
# local
def xa_be_wasm_caps_alloc_hdr(op_h, m):
    if (not al_eq(xa_air_v_op_tag(op_h), sym("imm-i"))):
        return xa_be_wasm_caps_all_subtypes(m)
    else:
        sub = (xa_air_v_op_arg1(op_h) & 248)
        if al_num_eq(sub, 24):
            return map_put(map_put(m, "uses-heap", True), "uses-syms", True)
        elif al_num_eq(sub, 56):
            return map_put(map_put(m, "uses-heap", True), "has-f64v", True)
        elif al_num_eq(sub, 72):
            return map_put(map_put(m, "uses-heap", True), "has-pid", True)
        elif al_num_eq(sub, 88):
            return map_put(map_put(m, "uses-heap", True), "has-f32v", True)
        elif al_num_eq(sub, 104):
            return map_put(map_put(m, "uses-heap", True), "has-vec", True)
        elif al_num_eq(sub, 120):
            return map_put(map_put(map_put(m, "uses-heap", True), "has-f64s", True), "has-f64", True)
        elif al_num_eq(sub, 136):
            return map_put(map_put(m, "uses-heap", True), "has-i64v", True)
        elif al_num_eq(sub, 64):
            return map_put(map_put(m, "uses-heap", True), "has-ext-bytes", True)
        elif al_num_eq(sub, 152):
            return map_put(map_put(m, "uses-heap", True), "has-i64s", True)
        elif al_num_eq(sub, 168):
            return map_put(map_put(m, "uses-heap", True), "has-map", True)
        elif al_num_eq(sub, 184):
            return map_put(map_put(m, "uses-heap", True), "has-i32v", True)
        elif al_num_eq(sub, 200):
            return map_put(map_put(m, "uses-heap", True), "has-slice", True)
        elif al_num_eq(sub, 216):
            return map_put(map_put(m, "uses-heap", True), "has-f64", True)
        elif al_num_eq(sub, 248):
            return map_put(map_put(m, "uses-heap", True), "has-u8v", True)
        else:
            return map_put(m, "uses-heap", True)

# Update capability flags from a runtime callee or builtin-closure target name `nm`.
# local
def xa_be_wasm_caps_rt_name(nm, m):
    if ((not stringp(nm)) or (not al_truthy(string_eq_at(nm, 0, "rt_")))):
        return m
    else:
        m0 = (
            m
            if (al_truthy(xa_be_wasm_rt_nogc_p(nm)) or
                al_truthy(string_eq_at(nm, 0, "rt_err_")) or
                al_equal(nm, "rt_fatal_str") or
                al_equal(nm, "rt_div_zero") or
                al_equal(nm, "rt_prim_oob") or
                al_equal(nm, "rt_sb_stack_err"))
            else map_put(m, "uses-heap", True)
        )
        m1 = (
            map_put(m0, "uses-syms", True)
            if (al_equal(nm, "rt_intern_buf") or
                al_equal(nm, "rt_intern_buf_ptr") or
                al_equal(nm, "rt_b_string_to_symbol") or
                al_equal(nm, "rt_b_sym") or
                al_equal(nm, "rt_str_range_to_sym") or
                al_equal(nm, "rt_b_slice_to_symbol") or
                al_truthy(xa_be_wasm_str_has_p(nm, "parse_lisp")) or
                al_equal(nm, "rt_b_format_program") or
                al_truthy(xa_be_wasm_str_has_p(nm, "wire_dec")))
            else m0
        )
        m2 = (
            map_put(m1, "uses-arena", True)
            if (al_truthy(string_eq_at(nm, 0, "rt_arena_")) or
                al_equal(nm, "rt_b_pmap_vec") or
                al_equal(nm, "rt_b_pfold") or
                al_equal(nm, "rt_b_par_run") or
                al_equal(nm, "rt_b_future") or
                al_equal(nm, "rt_b_force"))
            else m1
        )
        m3 = (
            map_put(m2, "uses-ffi-cleanup", True)
            if (al_truthy(xa_be_wasm_str_has_p(nm, "ffi_cleanup")) or
                al_truthy(xa_be_wasm_str_has_p(nm, "val_to_cstr")))
            else m2
        )
        m4 = (
            map_put(m3, "has-f64", True)
            if (al_truthy(xa_be_wasm_str_has_p(nm, "f64")) or
                al_truthy(xa_be_wasm_str_has_p(nm, "f32")) or
                al_truthy(xa_be_wasm_str_has_p(nm, "f16")) or
                al_equal(nm, "rt_b_sys_wall_seconds") or
                al_truthy(xa_be_wasm_str_has_p(nm, "parse_lisp")) or
                al_truthy(xa_be_wasm_str_has_p(nm, "wire_dec")))
            else m3
        )
        m5 = (map_put(m4, "has-f32v", True) if al_truthy(xa_be_wasm_str_has_p(nm, "f32_vec")) else m4)
        m6 = (map_put(m5, "has-f64v", True) if al_truthy(xa_be_wasm_str_has_p(nm, "f64_vec")) else m5)
        m7 = (map_put(m6, "has-i32v", True) if al_truthy(xa_be_wasm_str_has_p(nm, "i32_vec")) else m6)
        m8 = (map_put(m7, "has-i64v", True) if al_truthy(xa_be_wasm_str_has_p(nm, "i64_vec")) else m7)
        m9 = (
            map_put(m8, "has-u8v", True)
            if (al_truthy(xa_be_wasm_str_has_p(nm, "u8_vec")) or al_equal(nm, "rt_b_bytes_from_tvec"))
            else m8
        )
        m10 = (map_put(m9, "has-slice", True) if al_truthy(xa_be_wasm_str_has_p(nm, "slice")) else m9)
        m10b = (
            map_put(m10, "has-ext-bytes", True)
            if al_truthy(xa_be_wasm_str_has_p(nm, "ext_bytes"))
            else m10
        )
        m11 = (
            map_put(m10b, "has-map", True)
            if (al_truthy(xa_be_wasm_str_has_p(nm, "_map")) or
                al_equal(nm, "rt_b_make_map") or
                al_truthy(xa_be_wasm_str_has_p(nm, "parse_lisp")) or
                al_truthy(xa_be_wasm_str_has_p(nm, "wire_dec")))
            else m10b
        )
        m12 = (
            map_put(m11, "has-vec", True)
            if (al_truthy(xa_be_wasm_str_has_p(nm, "_vec")) or
                al_truthy(xa_be_wasm_str_has_p(nm, "vecx")) or
                al_truthy(xa_be_wasm_str_has_p(nm, "parse_lisp")) or
                al_truthy(xa_be_wasm_str_has_p(nm, "wire_dec")))
            else m11
        )
        m12b = (
            map_put(m12, "has-pid", True)
            if (al_equal(nm, "rt_b_spawn") or al_equal(nm, "rt_b_self") or al_equal(nm, "rt_b_make_pid"))
            else m12
        )
        m13 = (
            xa_be_wasm_caps_all_subtypes(m12b)
            if al_truthy(xa_be_wasm_str_has_p(nm, "wire_dec"))
            else m12b
        )
        if (al_truthy(xa_be_wasm_str_has_p(nm, "big")) or
            al_equal(nm, "rt_cstr_to_num") or
            al_equal(nm, "rt_i64_to_val") or
            al_equal(nm, "rt_u64_to_val") or
            al_equal(nm, "rt_w1d_i64_to_val") or
            al_equal(nm, "rt_w1d_raws_at") or
            al_equal(nm, "rt_add2") or
            al_equal(nm, "rt_sub2") or
            al_equal(nm, "rt_mul2") or
            al_equal(nm, "rt_div2") or
            al_equal(nm, "rt_mod2") or
            al_equal(nm, "rt_b_add") or
            al_equal(nm, "rt_b_sub") or
            al_equal(nm, "rt_b_mul") or
            al_equal(nm, "rt_b_int") or
            al_equal(nm, "rt_b_string_to_number") or
            al_equal(nm, "rt_b_f64_to_int") or
            al_equal(nm, "rt_b_f64_to_bits") or
            al_equal(nm, "rt_b_sys_time_ns") or
            al_equal(nm, "rt_b_bytes_u64_at") or
            al_equal(nm, "rt_b_bytes_i64_at") or
            al_equal(nm, "rt_ext_bytes_u64_at") or
            al_equal(nm, "rt_ext_bytes_i64_at") or
            al_truthy(xa_be_wasm_str_has_p(nm, "parse_lisp")) or
            al_truthy(xa_be_wasm_str_has_p(nm, "wire_dec")) or
            al_equal(nm, "rt_ffi_i64_to_val") or
            al_equal(nm, "rt_ffi_u64_to_val") or
            al_equal(nm, "rt_ffi_read_i64") or
            al_truthy(xa_be_wasm_str_has_p(nm, "i64_vec"))):
            return map_put(m13, "has-big", True)
        else:
            return m13

# Push vector elements `0..i` of `v` onto worklist `wl`.
# local
def xa_be_wasm_caps_push_vec(v, i, wl):
    if (i < 0):
        return wl
    else:
        return xa_be_wasm_caps_push_vec(v, al_wrap((i - 1)), cons(al_vec_ref(v, i), wl))

# Push map keys and values of `mp` onto worklist `wl`.
# local
def xa_be_wasm_caps_push_map(ks, mp, wl):
    if (ks is None):
        return wl
    else:
        k = head(ks)
        return xa_be_wasm_caps_push_map(tail(ks), mp, cons(k, cons(mp.get(k), wl)))

# Recursively scan quoted/data constant payloads on worklist `wl` for floats, BigInts, symbols, vecs, and maps.
# local
def xa_be_wasm_caps_scan_qval(wl, m):
    if (wl is None):
        return m
    else:
        x = head(wl)
        rem = tail(wl)
        if (x is None):
            return xa_be_wasm_caps_scan_qval(rem, m)
        elif f64p(x):
            return xa_be_wasm_caps_scan_qval(rem, map_put(m, "has-f64", True))
        elif numberp(x):
            return xa_be_wasm_caps_scan_qval(rem, (
                m
                if al_truthy(xa_be_a64_fixnum_fits(x))
                else map_put(map_put(m, "has-big", True), "uses-heap", True)
            ))
        elif symbolp(x):
            return xa_be_wasm_caps_scan_qval(rem, (
                m
                if al_equal(string_downcase(str(x)), "t")
                else map_put(map_put(m, "uses-syms", True), "uses-heap", True)
            ))
        elif pairp(x):
            return xa_be_wasm_caps_scan_qval(cons(head(x), cons(tail(x), rem)), map_put(m, "uses-heap", True))
        elif vecp(x):
            return xa_be_wasm_caps_scan_qval(xa_be_wasm_caps_push_vec(x, al_wrap((al_len(x) - 1)), rem), map_put(map_put(map_put(m, "has-vec", True), "uses-syms", True), "uses-heap", True))
        elif mapp(x):
            return xa_be_wasm_caps_scan_qval(xa_be_wasm_caps_push_map(map_keys(x), x, rem), map_put(map_put(map_put(m, "has-map", True), "uses-syms", True), "uses-heap", True))
        else:
            return xa_be_wasm_caps_scan_qval(rem, m)

# Update capability flags from an `imm-data` label looked up in `dm` (scanning vector/map/pair payloads recursively).
# local
def xa_be_wasm_caps_data_lbl(lbl, dm, m):
    e = (None if (dm is None) else dm.get(lbl))
    if (e is None):
        return m
    else:
        kd = nth(0, e)
        pl = nth(1, e)
        if al_equal(kd, "symbol"):
            return map_put(map_put(m, "uses-syms", True), "uses-heap", True)
        elif al_equal(kd, "bigint"):
            return map_put(map_put(m, "has-big", True), "uses-heap", True)
        elif al_equal(kd, "f64"):
            return map_put(m, "has-f64", True)
        elif al_equal(kd, "u8-vec"):
            return map_put(m, "has-u8v", True)
        elif al_equal(kd, "i32-vec"):
            return map_put(m, "has-i32v", True)
        elif al_equal(kd, "i64-vec"):
            return map_put(m, "has-i64v", True)
        elif al_equal(kd, "map"):
            return xa_be_wasm_caps_scan_qval([pl], map_put(map_put(map_put(m, "has-map", True), "uses-syms", True), "uses-heap", True))
        elif al_equal(kd, "vec"):
            return xa_be_wasm_caps_scan_qval([pl], map_put(map_put(map_put(m, "has-vec", True), "uses-syms", True), "uses-heap", True))
        elif al_equal(kd, "pair"):
            return xa_be_wasm_caps_scan_qval([pl], map_put(m, "uses-heap", True))
        else:
            return m

# Update capability flags from one operand list `ops` (`const-p` true only for `h.const` where `imm-sym`/`imm-i` are values).
# local
def xa_be_wasm_caps_ops(ops, dm, const_p, m):
    if (ops is None):
        return m
    else:
        op = head(ops)
        tg = xa_air_v_op_tag(op)
        a1 = xa_air_v_op_arg1(op)
        m1 = ((
            m
            if al_equal(string_downcase(str(a1)), "t")
            else map_put(map_put(m, "uses-syms", True), "uses-heap", True)
        ) if (al_truthy(const_p) and al_eq(tg, sym("imm-sym"))) else (map_put(m, "has-f64", True) if al_eq(tg, sym("imm-f")) else (map_put(map_put(m, "has-big", True), "uses-heap", True) if (al_truthy(const_p) and
            al_eq(tg, sym("imm-i")) and
            numberp(a1) and
            (not f64p(a1)) and
            (not al_truthy(xa_be_a64_fixnum_fits(a1)))) else (xa_be_wasm_caps_data_lbl(a1, dm, m) if al_eq(tg, sym("imm-data")) else m))))
        return xa_be_wasm_caps_ops(tail(ops), dm, const_p, m1)

# Scan instructions `i..n-1` of a user AIR block updating capability flags `m`.
# local
def xa_be_wasm_caps_insts(insts, i, n, dm, m):
    if (i >= n):
        return m
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        m1 = xa_be_wasm_caps_ops(args, dm, al_equal(op, "h.const"), m)
        m2 = (xa_be_wasm_caps_rt_name(xa_air_v_callee_name(args), m1) if (al_equal(op, "call") or al_equal(op, "call.u") or al_equal(op, "call.rt")) else (xa_be_wasm_caps_alloc_hdr(nth(1, args), m1) if (al_equal(op, "l.alloc") or al_equal(op, "l.alloc.fill")) else ((
            lambda m1b, bi:
                (m1b if (bi is None) else xa_be_wasm_caps_rt_name(nth(1, bi), m1b))
        )((map_put(m1, "uses-heap", True) if (xa_list_len(args) > 1) else m1), xa_builtin_info(xa_air_v_callee_name(args))) if al_equal(op, "h.clo.new") else (map_put(map_put(m1, "uses-arena", True), "uses-heap", True) if (al_equal(op, "h.arena.enter") or al_equal(op, "h.arena.exit")) else (map_put(m1, "uses-heap", True) if (al_equal(op, "call.clo") or al_equal(op, "h.mv.call")) else m1)))))
        return xa_be_wasm_caps_insts(insts, al_wrap((i + 1)), n, dm, m2)

# Scan all blocks and terminators of one user AIR function updating capability flags `m`.
# local
def xa_be_wasm_caps_blks(blks, bi, nb, dm, m):
    if (bi >= nb):
        return m
    else:
        b = xa_air_v_blk_at(blks, bi)
        insts = xa_air_blk_insts(b)
        m1 = xa_be_wasm_caps_insts(insts, 0, xa_air_v_ninsts(insts), dm, m)
        tm = xa_air_blk_term(b)
        op = ("" if (tm is None) else str(xa_air_term_op(tm)))
        args = (None if (tm is None) else xa_air_term_args(tm))
        m2 = xa_be_wasm_caps_ops(args, dm, None, m1)
        m3 = (
            xa_be_wasm_caps_rt_name(xa_air_v_callee_name(args), m2)
            if (al_equal(op, "tailcall") or al_equal(op, "tailcall.u") or al_equal(op, "tailcall.rt"))
            else m2
        )
        return xa_be_wasm_caps_blks(blks, al_wrap((bi + 1)), nb, dm, m3)

# Scan all user functions `fns` for capability flags.
# local
def xa_be_wasm_caps_fns(fns, dm, m):
    if (fns is None):
        return m
    else:
        blks = xa_air_fn_blocks(head(fns))
        return xa_be_wasm_caps_fns(tail(fns), dm, xa_be_wasm_caps_blks(blks, 0, xa_air_v_nblks(blks), dm, m))

# Update capability flags from export-c parameter types (which allocate strings/f64/BigInts on entry).
# local
def xa_be_wasm_caps_exp_params(ps, m):
    if (ps is None):
        return m
    else:
        ty = str(tail(head(ps)))
        m1 = (map_put(map_put(m, "has-f64", True), "uses-heap", True) if (al_equal(ty, "f64") or al_equal(ty, "f32")) else (map_put(map_put(m, "has-big", True), "uses-heap", True) if (al_equal(ty, "i64") or al_equal(ty, "u64") or al_equal(ty, "int")) else (map_put(m, "uses-heap", True) if al_equal(ty, "c-str") else m)))
        return xa_be_wasm_caps_exp_params(tail(ps), m1)

# Update capability flags across all export-c descriptors `exps`.
# local
def xa_be_wasm_caps_exps(exps, m):
    if (exps is None):
        return m
    else:
        return xa_be_wasm_caps_exps(tail(exps), xa_be_wasm_caps_exp_params(xa_ffi_exp_params(head(exps)), m))

# Update capability flags from all referenced builtin-closure target names `flbls`.
# local
def xa_be_wasm_caps_flbls(flbls, m):
    if (flbls is None):
        return m
    else:
        return xa_be_wasm_caps_flbls(tail(flbls), xa_be_wasm_caps_rt_name(head(flbls), m))

# Update capability flags from extern-c return types (host imports returning f64/f32/i64/u64 can introduce floats/BigInts).
# local
def xa_be_wasm_caps_exts(exts, m):
    if (exts is None):
        return m
    else:
        rt = str(xa_ffi_ext_ret(head(exts)))
        m1 = (map_put(map_put(m, "has-f64", True), "uses-heap", True) if (al_equal(rt, "f64") or al_equal(rt, "f32")) else (map_put(map_put(m, "has-big", True), "uses-heap", True) if (al_equal(rt, "i64") or al_equal(rt, "u64") or al_equal(rt, "int")) else m))
        return xa_be_wasm_caps_exts(tail(exts), m1)

# Compute closed-world capability and constructible-subtype flags for a shaken wasm32 user module.
def xa_be_wasm_analyze_caps(lmod, dm, exps, exts, bclo_flbls):
    m0 = (xa_be_wasm_caps_exts(exts, map_put({}, "uses-ffi-cleanup", True)) if pairp(exts) else {})
    m1 = xa_be_wasm_caps_exps(exps, m0)
    m2 = xa_be_wasm_caps_flbls(bclo_flbls, m1)
    m3 = xa_be_wasm_caps_fns(xa_air_mod_funcs(lmod), dm, m2)
    if al_truthy(m3.get("uses-syms")):
        return map_put(m3, "uses-heap", True)
    else:
        return m3

# Scan compiled record bodies for referenced `xsym_*`, `xbig_*`, and `xq_*` data labels into set `m`.
# local
def xa_be_wasm_rec_data_lbls(rev, m):
    if (rev is None):
        return m
    else:
        x = head(rev)
        return xa_be_wasm_rec_data_lbls(tail(rev), (
            map_put(m, nth(1, x), True)
            if (pairp(x) and (al_eq(head(x), sym("a32")) or al_eq(head(x), sym("a64"))))
            else m
        ))

# Collect referenced data labels across a list of compiled function records.
# local
def xa_be_wasm_recs_data_lbls(recs, m):
    if (recs is None):
        return m
    else:
        return xa_be_wasm_recs_data_lbls(tail(recs), xa_be_wasm_rec_data_lbls(nth(4, head(recs)), m))

# Filter `(id . val)` entries to those whose `<pfx><id>` label appears in `ref`.
# local
def xa_be_wasm_filter_id_ents(ents, pfx, mod, ref, acc):
    if (ents is None):
        return reverse(acc)
    else:
        ent = head(ents)
        lbl = xa_obj_sym(pfx, head(ent), mod)
        return xa_be_wasm_filter_id_ents(tail(ents), pfx, mod, ref, (acc if (ref.get(lbl) is None) else cons(ent, acc)))

# Collect symbol and BigInt labels needed by quoted literal `qv` onto set `ref`.
# local
def xa_be_wasm_quote_refs(qv, mod, ref):
    if (qv is None):
        return ref
    elif symbolp(qv):
        low = string_downcase(str(qv))
        if al_equal(low, "t"):
            return ref
        else:
            hit = xa_sb_get(low, xa_cmod_xcmsyms(mod))
            if (hit is None):
                return ref
            else:
                return map_put(ref, xa_obj_sym("xsym_", tail(hit), mod), True)
    elif (numberp(qv) and (not f64p(qv)) and (not al_truthy(xa_be_a64_fixnum_fits(qv)))):
        hit = xa_sb_get(number_to_string(qv), xa_cmod_xcmbigs(mod))
        if (hit is None):
            return ref
        else:
            return map_put(ref, xa_obj_sym("xbig_", tail(hit), mod), True)
    elif pairp(qv):
        return xa_be_wasm_quote_refs_list(qv, mod, ref)
    else:
        return ref

# Collect symbol and BigInt labels across a quoted list spine (including dotted tails).
# local
def xa_be_wasm_quote_refs_list(xs, mod, ref):
    if (xs is None):
        return ref
    elif pairp(xs):
        return xa_be_wasm_quote_refs_list(tail(xs), mod, xa_be_wasm_quote_refs(head(xs), mod, ref))
    else:
        return xa_be_wasm_quote_refs(xs, mod, ref)

# Collect symbol and BigInt labels across all live quotes `quos`.
# local
def xa_be_wasm_quotes_refs(quos, mod, ref):
    if (quos is None):
        return ref
    else:
        return xa_be_wasm_quotes_refs(tail(quos), mod, xa_be_wasm_quote_refs(tail(head(quos)), mod, ref))

# Generate compact `xa_init_program`: loops over packed symbol/BigInt blobs and initializes only live quotes/tops.
# Records `(live-syms live-bigs live-quos has-init)` in `mc3`; returns `(cons record mc3)`.
def xa_be_wasm_gen_init_program_diet(top_fn, recs, mc0):
    ref0 = xa_be_wasm_recs_data_lbls(recs, {})
    cm0 = mc0.get("cmod")
    lquos = xa_be_wasm_filter_id_ents(reverse(xa_cmod_xcmquos(cm0)), "xq_", cm0, ref0, None)
    mc = xa_be_wasm_q_intern_all(lquos, mc0)
    cm = mc.get("cmod")
    ref1 = xa_be_wasm_quotes_refs(lquos, cm, ref0)
    lsyms = xa_be_wasm_filter_id_ents(reverse(xa_cmod_xcmsymord(cm)), "xsym_", cm, ref1, None)
    lbigs = xa_be_wasm_filter_id_ents(reverse(xa_cmod_xcmbigord(cm)), "xbig_", cm, ref1, None)
    has_top = (
        al_bool((not (xa_cmod_xcmtops(cm) is None))) and
        al_bool((not (xa_be_wasm_fn_info(top_fn, mc) is None)))
    )
    nsyms = xa_list_len(lsyms)
    nbigs = xa_list_len(lbigs)
    empty_p = (
        al_bool(al_num_eq(nsyms, 0)) and
        (
            al_bool(al_num_eq(nbigs, 0)) and
            (al_bool((lquos is None)) and al_bool((not al_truthy(has_top))))
        )
    )
    if al_truthy(empty_p):
        return cons(
            ["xa_init_program", None, None, None, None],
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_be_wasm_mput("has-init", None, __th_4)
                                    )(xa_be_wasm_mput("live-quos", None, __th_3))
                            )(xa_be_wasm_mput("live-bigs", None, __th_2))
                    )(xa_be_wasm_mput("live-syms", None, __th_1))
            )(mc)
        )
    else:
        qsr = xa_be_wasm_qs_build(lquos, mc)
        equos = nth(0, qsr)
        qbss = nth(1, qsr)
        qdata = nth(2, qsr)
        qnc = nth(3, qsr)
        qnr = nth(4, qsr)
        mc1 = nth(5, qsr)
        need_q = pairp(equos)
        nslots = (xa_be_wasm_q_need_slots(equos) if al_truthy(need_q) else 0)
        _chk = (xa_be_wasm_q_check_cap(nslots, mc1) if al_truthy(need_q) else True)
        fx = (xa_be_wasm_gen_fx(0, nslots) if al_truthy(need_q) else None)
        a0 = (xa_be_wasm_pro(fx, mc1, None) if al_truthy(need_q) else None)
        a1 = (
            a0
            if al_num_eq(nsyms, 0)
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_obj_wasm_call(xa_be_wasm_fidx("rt_init_syms_wasm", mc1), __th_4)
                                    )(xa_be_wasm_addr64("xa_wasm_sym_blob", 0, __th_3))
                            )(xa_obj_wasm_i64_const(nsyms, __th_2))
                    )(xa_be_wasm_addr64("xa_wasm_sym_slots_start", 0, __th_1))
            )(a0)
        )
        a2 = (
            a1
            if al_num_eq(nbigs, 0)
            else (
                lambda __th_1:
                    (
                        lambda __th_2:
                            (
                                lambda __th_3:
                                    (
                                        lambda __th_4:
                                            xa_obj_wasm_call(xa_be_wasm_fidx("rt_init_bigs_wasm", mc1), __th_4)
                                    )(xa_be_wasm_addr64("xa_wasm_big_blob", 0, __th_3))
                            )(xa_obj_wasm_i64_const(nbigs, __th_2))
                    )(xa_be_wasm_addr64("xa_wasm_big_slots_start", 0, __th_1))
            )(a1)
        )
        a2q = (
            a2
            if al_num_eq(qnc, 0)
            else (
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
                                                                    xa_obj_wasm_call(xa_be_wasm_fidx("rt_wasm_qs_unpack", mc1), __th_7)
                                                            )(xa_obj_wasm_i32_const(qnr, __th_6))
                                                    )(xa_be_wasm_addr32("xa_qs_roots", 0, __th_5))
                                            )(xa_be_wasm_addr32("xa_qs_src", 0, __th_4))
                                    )(xa_obj_wasm_i32_const(qnc, __th_3))
                            )(xa_be_wasm_addr32("xqp_all", 0, __th_2))
                    )(xa_be_wasm_addr32("xa_qs_cells", 0, __th_1))
            )(a2)
        )
        r3 = (xa_be_wasm_init_quotes(equos, fx, mc1, a2q) if al_truthy(need_q) else cons(a2q, mc1))
        mc3 = tail(r3)
        a4 = (
            (
                lambda a:
                    (
                        lambda info:
                            (
                                a
                                if (xa_be_wasm_info_rvt(info) is None)
                                else xa_obj_wasm_drop(xa_be_wasm_call_legacy(info, a))
                            )
                    )(xa_be_wasm_fn_info(top_fn, mc3))
            )(xa_obj_wasm_call(xa_be_wasm_fidx(top_fn, mc3), head(r3)))
            if al_truthy(has_top)
            else head(r3)
        )
        a5 = (xa_be_wasm_epi(fx, mc3, a4) if al_truthy(need_q) else a4)
        return cons(
            ["xa_init_program", None, None, (xa_be_wasm_gen_locals() if al_truthy(need_q) else None), a5],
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
                                                            xa_be_wasm_mput("has-init", True, __th_6)
                                                    )(xa_be_wasm_mput("qs-data", qdata, __th_5))
                                            )(xa_be_wasm_mput("qs-bss", qbss, __th_4))
                                    )(xa_be_wasm_mput("live-quos", lquos, __th_3))
                            )(xa_be_wasm_mput("live-bigs", lbigs, __th_2))
                    )(xa_be_wasm_mput("live-syms", lsyms, __th_1))
            )(mc3)
        )

# Wrap integer `v` to signed two's-complement width of AIR type `ty` (`0`/`1` for `b1`), or nil for other types.
# local
def xa_be_wasm_pconst_wrap(v, ty):
    if al_equal(ty, "b1"):
        if al_num_eq((v % 2), 0):
            return 0
        else:
            return 1
    elif al_equal(ty, "i8"):
        u = (v % 256)
        if (u >= 128):
            return (u - 256)
        else:
            return u
    elif al_equal(ty, "i16"):
        u = (v % 65536)
        if (u >= 32768):
            return (u - 65536)
        else:
            return u
    elif al_equal(ty, "i32"):
        u = (v % 4294967296)
        if (u >= 2147483648):
            return (u - 4294967296)
        else:
            return u
    elif (al_equal(ty, "i64") or al_equal(ty, "ptr") or al_equal(ty, "val")):
        return xa_obj_wasm_norm_i64(v)
    else:
        return None

# AIR type name of operand `op` using function value table `valtbl`.
# local
def xa_be_wasm_pconst_opty(op, valtbl):
    if al_eq(xa_air_v_op_tag(op), sym("var")):
        return xa_be_wasm_vty(xa_air_v_op_arg1(op), valtbl)
    else:
        return xa_be_wasm_tyname(xa_air_v_op_type(op, None))

# Look up signed 64-bit integer constant value of operand `op` under known-constant map `cm`, or nil.
# local
def xa_be_wasm_pconst_of(op, cm):
    tg = xa_air_v_op_tag(op)
    if al_eq(tg, sym("imm-i")):
        v = xa_air_v_op_arg1(op)
        if numberp(v):
            return xa_obj_wasm_norm_i64(v)
        else:
            return None
    elif al_eq(tg, sym("var")):
        return cm.get(xa_air_v_op_arg1(op))
    else:
        return None

# Constant-fold binary integer ALU (width-wrapped) and full signed i64 compare ops under Wasm32/AIR semantics.
# local
def xa_be_wasm_pconst_bin(op, ins, args, cm):
    a = xa_be_wasm_pconst_of(nth(0, args), cm)
    b = xa_be_wasm_pconst_of(nth(1, args), cm)
    dt = xa_be_wasm_tyname(xa_air_v_dst_type(head(xa_air_inst_dsts(ins))))
    cmp_p = (
        al_equal(op, "l.eq") or
        (
            al_equal(op, "l.ne") or
            (
                al_equal(op, "l.lt") or
                (al_equal(op, "l.le") or (al_equal(op, "l.gt") or al_equal(op, "l.ge")))
            )
        )
    )
    if (al_equal(op, "l.and") and
        ((numberp(a) and al_num_eq(a, 0)) or (numberp(b) and al_num_eq(b, 0)))):
        return 0
    elif (al_equal(op, "l.or") and
        al_equal(dt, "b1") and
        ((numberp(a) and (not al_num_eq(xa_obj_wasm_norm_i32(a), 0))) or
            (numberp(b) and (not al_num_eq(xa_obj_wasm_norm_i32(b), 0))))):
        return 1
    elif ((not numberp(a)) or (not numberp(b))):
        return None
    elif al_truthy(cmp_p):
        wa = xa_obj_wasm_norm_i64(a)
        wb = xa_obj_wasm_norm_i64(b)
        if al_equal(op, "l.eq"):
            if al_num_eq(wa, wb):
                return 1
            else:
                return 0
        elif al_equal(op, "l.ne"):
            if (not al_num_eq(wa, wb)):
                return 1
            else:
                return 0
        elif al_equal(op, "l.lt"):
            if (wa < wb):
                return 1
            else:
                return 0
        elif al_equal(op, "l.le"):
            if (wa <= wb):
                return 1
            else:
                return 0
        elif al_equal(op, "l.gt"):
            if (wa > wb):
                return 1
            else:
                return 0
        else:
            if (wa >= wb):
                return 1
            else:
                return 0
    elif al_equal(dt, "b1"):
        ba = xa_obj_wasm_norm_i32(a)
        bb = xa_obj_wasm_norm_i32(b)
        if al_equal(op, "l.and"):
            return xa_obj_wasm_norm_i32((ba & bb))
        elif al_equal(op, "l.or"):
            return xa_obj_wasm_norm_i32((ba | bb))
        elif al_equal(op, "l.xor"):
            return xa_obj_wasm_norm_i32((ba ^ bb))
        else:
            return None
    else:
        wa = xa_be_wasm_pconst_wrap(a, dt)
        wb = xa_be_wasm_pconst_wrap(b, dt)
        if ((wa is None) or (wb is None)):
            return None
        elif al_equal(op, "l.add"):
            return xa_be_wasm_pconst_wrap((wa + wb), dt)
        elif al_equal(op, "l.sub"):
            return xa_be_wasm_pconst_wrap((wa - wb), dt)
        elif (al_equal(op, "l.and") and
            al_truthy(xa_be_a64_fixnum_fits(wa)) and
            al_truthy(xa_be_a64_fixnum_fits(wb))):
            return xa_be_wasm_pconst_wrap((wa & wb), dt)
        elif (al_equal(op, "l.or") and
            al_truthy(xa_be_a64_fixnum_fits(wa)) and
            al_truthy(xa_be_a64_fixnum_fits(wb))):
            return xa_be_wasm_pconst_wrap((wa | wb), dt)
        elif (al_equal(op, "l.xor") and
            al_truthy(xa_be_a64_fixnum_fits(wa)) and
            al_truthy(xa_be_a64_fixnum_fits(wb))):
            return xa_be_wasm_pconst_wrap((wa ^ wb), dt)
        else:
            return None

# Evaluate a constant-foldable Wasm32 instruction under `cm` (TC[base]=4096, TC[sandbox]=0, cpu.has=0); returns int or nil.
# local
def xa_be_wasm_pconst_inst(ins, cm, valtbl):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    if al_equal(op, "l.tc.load"):
        ty = xa_be_wasm_imm_type(args)
        rem = (args if (ty is None) else tail(args))
        sn = xa_air_v_tc_slot_name(head(rem))
        if pairp(tail(rem)):
            return None
        elif al_equal(sn, "base"):
            return 4096
        elif al_equal(sn, "sandbox"):
            return 0
        else:
            return None
    elif al_equal(op, "l.cpu.has"):
        return 0
    elif (al_equal(op, "l.load") or
        al_equal(op, "l.load.imm") or
        al_equal(op, "l.load.acq") or
        al_equal(op, "l.load.sc")):
        ty = xa_be_wasm_imm_type(args)
        rem = (args if (ty is None) else tail(args))
        ba = xa_be_wasm_pconst_of(nth(0, rem), cm)
        oa = (xa_be_wasm_pconst_of(nth(1, rem), cm) if pairp(tail(rem)) else 0)
        if (numberp(ba) and numberp(oa) and al_num_eq(xa_obj_wasm_norm_i64((ba + oa)), 4416)):
            return 0
        else:
            return None
    elif (al_equal(op, "l.i64.to.ptr") or al_equal(op, "l.ptr.to.i64") or al_equal(op, "h.refine")):
        return xa_be_wasm_pconst_of(head(args), cm)
    elif (al_equal(op, "l.zext") or al_equal(op, "l.sext") or al_equal(op, "l.trunc")):
        ty = xa_be_wasm_imm_type(args)
        src = (head(args) if (ty is None) else nth(1, args))
        v = xa_be_wasm_pconst_of(src, cm)
        dt = xa_be_wasm_tyname(xa_air_v_dst_type(head(xa_air_inst_dsts(ins))))
        sty = xa_be_wasm_pconst_opty(src, valtbl)
        if (not numberp(v)):
            return None
        elif al_num_eq(v, 0):
            return 0
        elif (al_equal(op, "l.sext") and al_equal(sty, "b1")):
            if al_num_eq(v, 1):
                return -1
            else:
                return None
        elif al_num_eq(v, 1):
            return xa_be_wasm_pconst_wrap(1, dt)
        else:
            return None
    elif al_equal(op, "l.not"):
        d = head(xa_air_inst_dsts(ins))
        dt = xa_be_wasm_tyname(xa_air_v_dst_type(d))
        v = xa_be_wasm_pconst_of(head(args), cm)
        if (al_equal(dt, "b1") and numberp(v)):
            if al_num_eq(v, 0):
                return 1
            else:
                return 0
        else:
            return None
    elif al_equal(op, "l.select"):
        c = xa_be_wasm_pconst_of(nth(0, args), cm)
        if numberp(c):
            v = xa_be_wasm_pconst_of((nth(2, args) if al_num_eq(c, 0) else nth(1, args)), cm)
            if numberp(v):
                return xa_be_wasm_pconst_wrap(v, xa_be_wasm_tyname(xa_air_v_dst_type(head(xa_air_inst_dsts(ins)))))
            else:
                return None
        else:
            return None
    elif (al_equal(op, "l.add") or
        al_equal(op, "l.sub") or
        al_equal(op, "l.and") or
        al_equal(op, "l.or") or
        al_equal(op, "l.xor") or
        al_equal(op, "l.eq") or
        al_equal(op, "l.ne") or
        al_equal(op, "l.lt") or
        al_equal(op, "l.le") or
        al_equal(op, "l.gt") or
        al_equal(op, "l.ge")):
        return xa_be_wasm_pconst_bin(op, ins, args, cm)
    else:
        return None

# Scan instructions `i..n-1` of a block, recording constant results into `cm`.
# local
def xa_be_wasm_pconst_insts(insts, i, n, cm, valtbl):
    if (i >= n):
        return cm
    else:
        ins = xa_air_v_inst_at(insts, i)
        ds = xa_air_inst_dsts(ins)
        v = (xa_be_wasm_pconst_inst(ins, cm, valtbl) if (pairp(ds) and (tail(ds) is None)) else None)
        return xa_be_wasm_pconst_insts(insts, al_wrap((i + 1)), n, (cm if (v is None) else map_put(cm, xa_air_v_dst_name(head(ds)), v)), valtbl)

# Collect known Wasm32 constants across all blocks of a function (instruction defs only, never block params).
# local
def xa_be_wasm_pconst_blks(blks, bi, nb, cm, valtbl):
    if (bi >= nb):
        return cm
    else:
        insts = xa_air_blk_insts(xa_air_v_blk_at(blks, bi))
        return xa_be_wasm_pconst_blks(blks, al_wrap((bi + 1)), nb, xa_be_wasm_pconst_insts(insts, 0, xa_air_v_ninsts(insts), cm, valtbl), valtbl)

# Fold constant `br` terminators to `jump` across blocks `bi..nb-1`; returns `(cons blocks-rev folded-p)`.
# local
def xa_be_wasm_prune_fold_blks(blks, bi, nb, cm, acc, folded):
    if (bi >= nb):
        return cons(acc, folded)
    else:
        b = xa_air_v_blk_at(blks, bi)
        tm = xa_air_blk_term(b)
        if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br")):
            args = xa_air_term_args(tm)
            cv = xa_be_wasm_pconst_of(nth(0, args), cm)
            if numberp(cv):
                tgt = (nth(2, args) if al_num_eq(cv, 0) else nth(1, args))
                ntm = xa_air_mk_term("jump", [tgt], None, xa_air_term_attrs(tm))
                nb1 = xa_air_mk_blk(
                    xa_air_blk_id(b),
                    xa_air_blk_name(b),
                    xa_air_blk_params(b),
                    xa_air_blk_insts(b),
                    ntm,
                    xa_air_blk_attrs(b)
                )
                return xa_be_wasm_prune_fold_blks(blks, al_wrap((bi + 1)), nb, cm, cons(nb1, acc), True)
            else:
                return xa_be_wasm_prune_fold_blks(blks, al_wrap((bi + 1)), nb, cm, cons(b, acc), folded)
        else:
            return xa_be_wasm_prune_fold_blks(blks, al_wrap((bi + 1)), nb, cm, cons(b, acc), folded)

# Index block list by block name.
# local
def xa_be_wasm_prune_blk_map(blks, m):
    if (blks is None):
        return m
    else:
        return xa_be_wasm_prune_blk_map(tail(blks), map_put(m, xa_air_blk_name(head(blks)), head(blks)))

# BFS marking every block name reachable from `wl`.
# local
def xa_be_wasm_prune_reach(wl, seen, bmap):
    if (wl is None):
        return seen
    elif (not (seen.get(head(wl)) is None)):
        return xa_be_wasm_prune_reach(tail(wl), seen, bmap)
    else:
        b = bmap.get(head(wl))
        succs = (None if (b is None) else xa_be_wasm_term_succs(xa_air_blk_term(b)))
        return xa_be_wasm_prune_reach(xa_rev_prepend(succs, tail(wl)), map_put(seen, head(wl), True), bmap)

# Filter block list to those present in `seen`, preserving original order.
# local
def xa_be_wasm_prune_keep_blks(blks, seen, acc):
    if (blks is None):
        return reverse(acc)
    else:
        b = head(blks)
        return xa_be_wasm_prune_keep_blks(tail(blks), seen, (acc if (seen.get(xa_air_blk_name(b)) is None) else cons(b, acc)))

# True when an instruction is pure and safe to delete if its single result has zero uses.
# local
def xa_be_wasm_prune_dce_op_p(ins, cm, valtbl):
    op = str(xa_air_inst_op(ins))
    if (al_equal(op, "l.tc.load") or
        al_equal(op, "l.cpu.has") or
        al_equal(op, "l.add") or
        al_equal(op, "l.sub") or
        al_equal(op, "l.mul") or
        al_equal(op, "l.and") or
        al_equal(op, "l.or") or
        al_equal(op, "l.xor") or
        al_equal(op, "l.eq") or
        al_equal(op, "l.ne") or
        al_equal(op, "l.lt") or
        al_equal(op, "l.le") or
        al_equal(op, "l.gt") or
        al_equal(op, "l.ge") or
        al_equal(op, "l.ult") or
        al_equal(op, "l.ule") or
        al_equal(op, "l.ugt") or
        al_equal(op, "l.uge") or
        al_equal(op, "l.not") or
        al_equal(op, "l.neg") or
        al_equal(op, "l.select") or
        al_equal(op, "l.zext") or
        al_equal(op, "l.sext") or
        al_equal(op, "l.trunc") or
        al_equal(op, "l.i64.to.ptr") or
        al_equal(op, "l.ptr.to.i64") or
        al_equal(op, "l.val.bits") or
        al_equal(op, "l.val.from.i64") or
        al_equal(op, "h.refine") or
        al_equal(op, "h.const")):
        return True
    elif (al_equal(op, "l.load") or
        al_equal(op, "l.load.imm") or
        al_equal(op, "l.load.acq") or
        al_equal(op, "l.load.sc")):
        return al_bool((not (xa_be_wasm_pconst_inst(ins, cm, valtbl) is None)))
    else:
        return None

# Drop dead pure instructions in one block whose single destination has zero uses in `uses`.
# local
def xa_be_wasm_prune_dce_insts(insts, i, n, uses, cm, valtbl, acc):
    if (i >= n):
        return reverse(acc)
    else:
        ins = xa_air_v_inst_at(insts, i)
        ds = xa_air_inst_dsts(ins)
        drop_p = (
            (
                (
                    xa_be_wasm_prune_dce_op_p(ins, cm, valtbl)
                    if (uses.get(xa_air_v_dst_name(head(ds))) is None)
                    else None
                )
                if (tail(ds) is None)
                else None
            )
            if pairp(ds)
            else None
        )
        return xa_be_wasm_prune_dce_insts(insts, al_wrap((i + 1)), n, uses, cm, valtbl, (acc if al_truthy(drop_p) else cons(ins, acc)))

# Run one DCE sweep across block list `blks`.
# local
def xa_be_wasm_prune_dce_pass(blks, uses, cm, valtbl, acc):
    if (blks is None):
        return reverse(acc)
    else:
        b = head(blks)
        insts = xa_air_blk_insts(b)
        ni = xa_be_wasm_prune_dce_insts(insts, 0, xa_air_v_ninsts(insts), uses, cm, valtbl, None)
        nb1 = xa_air_mk_blk(
            xa_air_blk_id(b),
            xa_air_blk_name(b),
            xa_air_blk_params(b),
            xa_air_list_to_vec(ni),
            xa_air_blk_term(b),
            xa_air_blk_attrs(b)
        )
        return xa_be_wasm_prune_dce_pass(tail(blks), uses, cm, valtbl, cons(nb1, acc))

# Prune Wasm32 dead sandbox (`TC[320] == 0`) and CPU-feature (`l.cpu.has == 0`) branches and unreachable blocks.
def xa_be_wasm_prune_fn(fn):
    blks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blks)
    valtbl = xa_air_fn_valtbl(fn)
    if (nb <= 0):
        return fn
    else:
        cm = xa_be_wasm_pconst_blks(blks, 0, nb, {}, valtbl)
        fr = (
            cons(None, None)
            if al_num_eq(al_len(cm), 0)
            else xa_be_wasm_prune_fold_blks(blks, 0, nb, cm, None, None)
        )
        if (not al_truthy(tail(fr))):
            return fn
        else:
            blks1 = reverse(head(fr))
            bmap = xa_be_wasm_prune_blk_map(blks1, {})
            seen = xa_be_wasm_prune_reach([xa_air_blk_name(head(blks1))], {}, bmap)
            kept = xa_be_wasm_prune_keep_blks(blks1, seen, None)
            v1 = xa_air_list_to_vec(kept)
            u1 = xa_be_wasm_kconst_uses(v1, 0, xa_air_v_nblks(v1), {})
            k2 = xa_be_wasm_prune_dce_pass(kept, u1, cm, valtbl, None)
            v2 = xa_air_list_to_vec(k2)
            u2 = xa_be_wasm_kconst_uses(v2, 0, xa_air_v_nblks(v2), {})
            k3 = xa_be_wasm_prune_dce_pass(k2, u2, cm, valtbl, None)
            return xa_air_mk_fn(
                xa_air_fn_name(fn),
                xa_air_fn_params(fn),
                xa_air_fn_rets(fn),
                xa_air_fn_effects(fn),
                xa_air_fn_caps(fn),
                xa_air_list_to_vec(k3),
                valtbl,
                xa_air_fn_valord(fn),
                xa_air_fn_blkidx(fn),
                xa_air_fn_attrs(fn)
            )

# True when `ins` is a zero-temp, pure, non-trapping single-result op safe to tree inline at its sole same-block use.
# local
def xa_be_wasm_treeable_op_p(op):
    return xa_be_wasm_str_case(
        op,
        ("l.add"(
            "l.sub",
            "l.mul",
            "l.and",
            "l.or",
            "l.xor",
            "l.eq",
            "l.ne",
            "l.lt",
            "l.le",
            "l.gt",
            "l.ge",
            "l.ult",
            "l.ule",
            "l.ugt",
            "l.uge",
            "l.shl",
            "l.shr",
            "l.sar",
            "l.not",
            "l.neg",
            "l.clz",
            "l.ctz",
            "l.popcnt",
            "l.zext",
            "l.sext",
            "l.trunc",
            "l.bitcast",
            "l.fadd",
            "l.fsub",
            "l.fmul",
            "l.fdiv",
            "l.fsqrt",
            "l.cvt.f64.i64",
            "l.cvt.f32.f64",
            "l.cvt.f64.f32",
            "l.tag",
            "l.addr",
            "l.fix.word",
            "l.val.bits",
            "l.ptr.to.i64",
            "l.i64.to.ptr",
            "l.val.from.i64",
            "h.refine",
            "l.select",
            "l.rotr32",
            "l.alloca",
            "l.sym.addr",
            "v.add",
            "v.sub",
            "v.mul",
            "v.div",
            "v.sqrt",
            "v.min",
            "v.max",
            "v.and",
            "v.or",
            "v.xor",
            "v.cmpeq",
            "v.cmpgt"
        ))(True),
        else_(None)
    )

# Exclude multi-eval SIMD expansions (`v.mul` on `i8`, `v.min`/`v.max` on `i64`) from expression treeing.
# local
def xa_be_wasm_treeable_inst_p(op, dty):
    return (
        (
            al_bool((not (al_equal(op, "v.mul") and pairp(dty) and al_equal(str(nth(1, dty)), "i8")))) and
            al_bool((not ((al_equal(op, "v.min") or al_equal(op, "v.max")) and
                pairp(dty) and
                al_equal(str(nth(1, dty)), "i64"))))
        )
        if al_truthy(xa_be_wasm_treeable_op_p(op))
        else None
    )

# True when an instruction is a safepoint barrier for expression treeing.
# local
def xa_be_wasm_tree_barrier_p(op):
    return (
        al_equal(op, "call") or
        (
            al_equal(op, "call.u") or
            (
                al_equal(op, "call.rt") or
                (
                    al_equal(op, "call.clo") or
                    (
                        al_equal(op, "h.mv.call") or
                        (
                            al_equal(op, "call.ext") or
                            (
                                al_equal(op, "call.ext.raw") or
                                (
                                    al_equal(op, "h.clo.new") or
                                    (
                                        al_equal(op, "l.alloc") or
                                        (
                                            al_equal(op, "l.alloc.fill") or
                                            (al_equal(op, "h.arena.enter") or al_equal(op, "h.arena.exit"))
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

# True when an instruction evaluates operands AFTER an embedded safepoint (bump epoch before recording its uses).
# local
def xa_be_wasm_tree_pre_barrier_p(op):
    return (
        al_equal(op, "l.alloc") or
        (al_equal(op, "l.alloc.fill") or (al_equal(op, "h.clo.new") or al_equal(op, "h.arena.exit")))
    )

# Record variable uses `vs` occurring in block `bi` at safepoint epoch `ep` onto `(list ucnt ublk uep)`.
# local
def xa_be_wasm_tree_rec_uses(vs, bi, ep, st):
    if (vs is None):
        return st
    else:
        v = head(vs)
        uc = nth(0, st)
        c = uc.get(v)
        return xa_be_wasm_tree_rec_uses(tail(vs), bi, ep, [
            map_put(uc, v, (1 if (c is None) else al_wrap((c + 1)))),
            map_put(nth(1, st), v, bi),
            map_put(nth(2, st), v, ep)
        ])

# Scan instructions `i..n-1` of block `bi`, recording treeable defs and safepoint-epoch uses.
# local
def xa_be_wasm_tree_scan_insts(insts, i, n, bi, ep, ust, dst):
    if (i >= n):
        return [ep, ust, dst]
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        ep0 = (al_wrap((ep + 1)) if al_truthy(xa_be_wasm_tree_pre_barrier_p(op)) else ep)
        ust1 = xa_be_wasm_tree_rec_uses(xa_be_wasm_ops_vars(xa_air_inst_args(ins), None), bi, ep0, ust)
        ep1 = (al_wrap((ep0 + 1)) if al_truthy(xa_be_wasm_tree_barrier_p(op)) else ep0)
        ds = xa_air_inst_dsts(ins)
        dst1 = (
            (
                lambda nm:
                    [map_put(nth(0, dst), nm, bi), map_put(nth(1, dst), nm, ep1), map_put(nth(2, dst), nm, ins)]
            )(xa_air_v_dst_name(head(ds)))
            if (pairp(ds) and
                (tail(ds) is None) and
                al_truthy(xa_be_wasm_treeable_inst_p(op, xa_air_v_dst_type(head(ds)))))
            else dst
        )
        return xa_be_wasm_tree_scan_insts(insts, al_wrap((i + 1)), n, bi, ep1, ust1, dst1)

# Scan all blocks for single-use same-block same-epoch treeable expressions.
# local
def xa_be_wasm_tree_scan_blks(blks, bi, nb, ust, dst):
    if (bi >= nb):
        return cons(ust, dst)
    else:
        b = xa_air_v_blk_at(blks, bi)
        insts = xa_air_blk_insts(b)
        r = xa_be_wasm_tree_scan_insts(insts, 0, xa_air_v_ninsts(insts), bi, 0, ust, dst)
        tm = xa_air_blk_term(b)
        ep = nth(0, r)
        ust1 = (
            nth(1, r)
            if (tm is None)
            else (
                lambda op:
                    (
                        lambda args:
                            (
                                lambda u0:
                                    (
                                        xa_be_wasm_tree_rec_uses([xa_air_v_op_arg1(head(args))], bi, ep, u0)
                                        if (al_equal(op, "switch") and pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("var")))
                                        else u0
                                    )
                            )(xa_be_wasm_tree_rec_uses(xa_be_wasm_ops_vars(args, None), bi, ep, nth(1, r)))
                    )(xa_air_term_args(tm))
            )(str(xa_air_term_op(tm)))
        )
        return xa_be_wasm_tree_scan_blks(blks, al_wrap((bi + 1)), nb, ust1, nth(2, r))

# Filter candidate defs `ks` to valid treed instructions `(name -> ins)`.
# local
def xa_be_wasm_tree_select(ks, ucnt, ublk, uep, dblk, dep, dins, kc, srm, slots, out):
    if (ks is None):
        return out
    else:
        k = head(ks)
        ok = (
            al_equal(ucnt.get(k), 1) and
            (
                al_equal(dblk.get(k), ublk.get(k)) and
                (
                    al_equal(dep.get(k), uep.get(k)) and
                    (
                        al_bool((kc.get(k) is None)) and
                        (al_bool((srm.get(k) is None)) and al_bool((slots.get(k) is None)))
                    )
                )
            )
        )
        return xa_be_wasm_tree_select(tail(ks), ucnt, ublk, uep, dblk, dep, dins, kc, srm, slots, (map_put(out, k, dins.get(k)) if al_truthy(ok) else out))

# Build intra-block single-use pure expression tree map `(ssa-name -> inst)` for `xa-be-wasm-mk-fx`.
def xa_be_wasm_build_trees(blks, nb, kc, srm, slots):
    sc = xa_be_wasm_tree_scan_blks(blks, 0, nb, [{}, {}, {}], [{}, {}, {}])
    ust = head(sc)
    dst = tail(sc)
    return xa_be_wasm_tree_select(map_keys(nth(2, dst)), nth(0, ust), nth(1, ust), nth(2, ust), nth(0, dst), nth(1, dst), nth(2, dst), kc, srm, slots, {})

# Return the treed defining instruction of SSA name `nm`, or nil.
def xa_be_wasm_tree_of(nm, fx):
    tm = fx.get("tree")
    if (tm is None):
        return None
    else:
        return tm.get(nm)

# Push a binary integer ALU expression onto the Wasm stack (peepholes `& 0xffffffff`, `+ 0`, `- 0`).
def xa_be_wasm_push_alu(ins, op64, op32, fx, mc, acc):
    d = head(xa_air_inst_dsts(ins))
    dt = xa_be_wasm_tyname(xa_air_v_dst_type(d))
    b1p = al_equal(dt, "b1")
    args = xa_air_inst_args(ins)
    a0 = nth(0, args)
    a1 = nth(1, args)
    if al_truthy(b1p):
        r = xa_be_wasm_op2(args, 127, fx, mc, acc)
        return [cons(op32, head(r)), tail(r), 127]
    elif (al_num_eq(op64, 131) and
        al_eq(xa_air_v_op_tag(a1), sym("imm-i")) and
        al_num_eq(xa_air_v_op_arg1(a1), 4294967295)):
        r = xa_be_wasm_op(a0, 126, None, fx, mc, acc)
        return [xa_be_wasm_wrap(dt, cons(173, cons(167, head(r)))), tail(r), 126]
    elif (al_num_eq(op64, 131) and
        al_eq(xa_air_v_op_tag(a0), sym("imm-i")) and
        al_num_eq(xa_air_v_op_arg1(a0), 4294967295)):
        r = xa_be_wasm_op(a1, 126, None, fx, mc, acc)
        return [xa_be_wasm_wrap(dt, cons(173, cons(167, head(r)))), tail(r), 126]
    elif (al_equal(dt, "i64") and
        (al_num_eq(op64, 124) or al_num_eq(op64, 125)) and
        al_eq(xa_air_v_op_tag(a1), sym("imm-i")) and
        al_num_eq(xa_air_v_op_arg1(a1), 0)):
        r = xa_be_wasm_op(a0, 126, None, fx, mc, acc)
        return [head(r), tail(r), 126]
    elif (al_equal(dt, "i64") and
        al_num_eq(op64, 124) and
        al_eq(xa_air_v_op_tag(a0), sym("imm-i")) and
        al_num_eq(xa_air_v_op_arg1(a0), 0)):
        r = xa_be_wasm_op(a1, 126, None, fx, mc, acc)
        return [head(r), tail(r), 126]
    else:
        r = xa_be_wasm_op2(args, 126, fx, mc, acc)
        return [xa_be_wasm_wrap(dt, cons(op64, head(r))), tail(r), 126]

# Push a pure unary op expression onto the Wasm stack; returns `(list acc mc valtype)`.
# local
def xa_be_wasm_push_unary(ins, op, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    src = (head(args) if (ty is None) else nth(1, args))
    d = head(xa_air_inst_dsts(ins))
    dt = xa_be_wasm_tyname(xa_air_v_dst_type(d))
    sty = xa_be_wasm_opty(src, fx)
    return xa_be_wasm_str_case(
        op,
        "l.zext"(
            (
                (lambda r: [cons(173, head(r)), tail(r), 126])(xa_be_wasm_op(src, 127, None, fx, mc, acc))
                if al_equal(sty, "b1")
                else (
                    lambda r:
                        (
                            lambda zm:
                                [
                                    (head(r) if (zm is None) else (cons(173, cons(167, head(r))) if al_num_eq(zm, 4294967295) else cons(131, xa_obj_wasm_i64_const(zm, head(r))))),
                                    tail(r),
                                    126
                                ]
                        )(xa_be_wasm_zmask(sty))
                )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
            )
        ),
        "l.sext"(
            (
                (
                    lambda r:
                        [cons(125, cons(173, head(r))), tail(r), 126]
                )(xa_be_wasm_op(src, 127, None, fx, mc, xa_obj_wasm_i64_const(0, acc)))
                if al_equal(sty, "b1")
                else (
                    lambda r:
                        [xa_be_wasm_wrap(dt, xa_be_wasm_wrap(sty, head(r))), tail(r), 126]
                )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
            )
        ),
        "l.trunc"(
            (
                (
                    lambda r:
                        [cons(113, xa_obj_wasm_i32_const(1, cons(167, head(r)))), tail(r), 127]
                )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
                if al_equal(dt, "b1")
                else (
                    lambda r:
                        [xa_be_wasm_wrap(dt, head(r)), tail(r), 126]
                )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
            )
        ),
        "l.bitcast"(
            (
                lambda svt:
                    (
                        lambda dvt:
                            ([xa_obj_wasm_f64_const_bits(xa_air_v_op_arg1(src), acc), mc, 124] if (al_eq(xa_air_v_op_tag(src), sym("imm-i")) and al_num_eq(dvt, 124)) else ([xa_obj_wasm_f32_const_bits(xa_air_v_op_arg1(src), acc), mc, 125] if (al_eq(xa_air_v_op_tag(src), sym("imm-i")) and al_num_eq(dvt, 125)) else (
                                lambda r:
                                    (
                                        lambda a1:
                                            (
                                                lambda a2:
                                                    [a2, tail(r), dvt]
                                            )((
                                                    cons(196, a1)
                                                    if (al_num_eq(dvt, 126) and al_equal(dt, "i32") and (not al_num_eq(svt, 125)))
                                                    else a1
                                                ))
                                    )((cons(172, cons(188, head(r))) if (al_num_eq(svt, 125) and al_num_eq(dvt, 126)) else (cons(190, cons(167, head(r))) if (al_num_eq(svt, 126) and al_num_eq(dvt, 125)) else xa_be_wasm_conv(svt, dvt, head(r)))))
                            )(xa_be_wasm_op(src, svt, None, fx, mc, acc))))
                    )(xa_be_wasm_vt(dt))
            )(xa_be_wasm_vt(sty))
        ),
        "l.not"(
            (
                (lambda r: [cons(69, head(r)), tail(r), 127])(xa_be_wasm_op(src, 127, None, fx, mc, acc))
                if al_equal(dt, "b1")
                else (
                    lambda r:
                        [xa_be_wasm_wrap(dt, cons(133, xa_obj_wasm_i64_const(-1, head(r)))), tail(r), 126]
                )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
            )
        ),
        "l.neg"(
            (
                lambda r:
                    [xa_be_wasm_wrap(dt, cons(125, head(r))), tail(r), 126]
            )(xa_be_wasm_op(src, 126, None, fx, mc, xa_obj_wasm_i64_const(0, acc)))
        ),
        "l.clz"((lambda r: [cons(121, head(r)), tail(r), 126])(xa_be_wasm_op(src, 126, None, fx, mc, acc))),
        "l.ctz"((lambda r: [cons(122, head(r)), tail(r), 126])(xa_be_wasm_op(src, 126, None, fx, mc, acc))),
        "l.popcnt"(
            (
                lambda r:
                    (
                        lambda zm:
                            (
                                lambda a1:
                                    [cons(123, a1), tail(r), 126]
                            )((head(r) if (zm is None) else cons(131, xa_obj_wasm_i64_const(zm, head(r)))))
                    )(xa_be_wasm_zmask(dt))
            )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
        ),
        "l.fsqrt"(
            (
                lambda f32p:
                    (
                        lambda r:
                            [cons((145 if al_truthy(f32p) else 159), head(r)), tail(r), (125 if al_truthy(f32p) else 124)]
                    )(xa_be_wasm_op(src, (125 if al_truthy(f32p) else 124), None, fx, mc, acc))
            )(al_equal(dt, "f32"))
        ),
        "l.cvt.f64.i64"(
            (
                lambda f32p:
                    (
                        lambda r:
                            [cons((180 if al_truthy(f32p) else 185), head(r)), tail(r), (125 if al_truthy(f32p) else 124)]
                    )(xa_be_wasm_op(src, 126, None, fx, mc, acc))
            )(al_equal(dt, "f32"))
        ),
        "l.cvt.f32.f64"((lambda r: [cons(182, head(r)), tail(r), 125])(xa_be_wasm_op(src, 124, None, fx, mc, acc))),
        "l.cvt.f64.f32"((lambda r: [cons(187, head(r)), tail(r), 124])(xa_be_wasm_op(src, 125, None, fx, mc, acc))),
        else_(raise_err(("xa-be-wasm-push-unary: unexpected op " + op)))
    )

# Push an integer comparison (`l.eq`..`l.uge`, optionally inverted for `br`), emitting 1-byte `i64.eqz`/`i32.eqz` for `== 0`.
def xa_be_wasm_push_cmp(op, args, invert_p, fx, mc, acc):
    eff = (
        op
        if (not al_truthy(invert_p))
        else xa_be_wasm_str_case(
            op,
            "l.eq"("l.ne"),
            "l.ne"("l.eq"),
            "l.lt"("l.ge"),
            "l.ge"("l.lt"),
            "l.le"("l.gt"),
            "l.gt"("l.le"),
            "l.ult"("l.uge"),
            "l.uge"("l.ult"),
            "l.ule"("l.ugt"),
            "l.ugt"("l.ule"),
            else_(op)
        )
    )
    vt = xa_be_wasm_cmp_vt(args, fx)
    a0 = nth(0, args)
    a1 = nth(1, args)
    if (al_equal(eff, "l.eq") and
        al_eq(xa_air_v_op_tag(a1), sym("imm-i")) and
        al_num_eq(xa_air_v_op_arg1(a1), 0)):
        r = xa_be_wasm_op(a0, vt, None, fx, mc, acc)
        return cons(cons((69 if al_num_eq(vt, 127) else 80), head(r)), tail(r))
    elif (al_equal(eff, "l.eq") and
        al_eq(xa_air_v_op_tag(a0), sym("imm-i")) and
        al_num_eq(xa_air_v_op_arg1(a0), 0)):
        r = xa_be_wasm_op(a1, vt, None, fx, mc, acc)
        return cons(cons((69 if al_num_eq(vt, 127) else 80), head(r)), tail(r))
    else:
        r = xa_be_wasm_op2(args, vt, fx, mc, acc)
        o64 = xa_be_wasm_str_case(
            eff,
            "l.eq"(81),
            "l.ne"(82),
            "l.lt"(83),
            "l.le"(87),
            "l.gt"(85),
            "l.ge"(89),
            "l.ult"(84),
            "l.ule"(88),
            "l.ugt"(86),
            else_(90)
        )
        o32 = xa_be_wasm_str_case(
            eff,
            "l.eq"(70),
            "l.ne"(71),
            "l.lt"(72),
            "l.le"(76),
            "l.gt"(74),
            "l.ge"(78),
            "l.ult"(73),
            "l.ule"(77),
            "l.ugt"(75),
            else_(79)
        )
        return cons(cons((o32 if al_num_eq(vt, 127) else o64), head(r)), tail(r))

# Push a branch condition (optionally inverted), folding negated treed comparisons directly into inverted opcodes.
def xa_be_wasm_push_br_cond(cond_op, invert_p, fx, mc, acc):
    tr = (
        xa_be_wasm_tree_of(xa_air_v_op_arg1(cond_op), fx)
        if al_eq(xa_air_v_op_tag(cond_op), sym("var"))
        else None
    )
    top = ("" if (tr is None) else str(xa_air_inst_op(tr)))
    if (al_equal(top, "l.eq") or
        al_equal(top, "l.ne") or
        al_equal(top, "l.lt") or
        al_equal(top, "l.le") or
        al_equal(top, "l.gt") or
        al_equal(top, "l.ge") or
        al_equal(top, "l.ult") or
        al_equal(top, "l.ule") or
        al_equal(top, "l.ugt") or
        al_equal(top, "l.uge")):
        return xa_be_wasm_push_cmp(top, xa_air_inst_args(tr), invert_p, fx, mc, acc)
    else:
        r = xa_be_wasm_op(cond_op, 127, None, fx, mc, acc)
        return cons((cons(69, head(r)) if al_truthy(invert_p) else head(r)), tail(r))

# Emit a treed single-use pure instruction inline onto the Wasm stack, converted to valtype `want`.
def xa_be_wasm_emit_tree(ins, want, fx, mc, acc):
    op = str(xa_air_inst_op(ins))
    args = xa_air_inst_args(ins)
    d = head(xa_air_inst_dsts(ins))
    dn = xa_air_v_dst_name(d)
    dt = xa_be_wasm_tyname(xa_air_v_dst_type(d))
    res = xa_be_wasm_str_case(
        op,
        "l.add"(xa_be_wasm_push_alu(ins, 124, 106, fx, mc, acc)),
        "l.sub"(xa_be_wasm_push_alu(ins, 125, 107, fx, mc, acc)),
        "l.mul"(xa_be_wasm_push_alu(ins, 126, 108, fx, mc, acc)),
        "l.and"(xa_be_wasm_push_alu(ins, 131, 113, fx, mc, acc)),
        "l.or"(xa_be_wasm_push_alu(ins, 132, 114, fx, mc, acc)),
        "l.xor"(xa_be_wasm_push_alu(ins, 133, 115, fx, mc, acc)),
        ("l.eq"("l.ne", "l.lt", "l.le", "l.gt", "l.ge", "l.ult", "l.ule", "l.ugt", "l.uge"))((lambda r: [head(r), tail(r), 127])(xa_be_wasm_push_cmp(op, args, None, fx, mc, acc))),
        ("l.shl"("l.shr", "l.sar"))(
            (
                lambda r0:
                    (
                        lambda zm:
                            (
                                lambda a1:
                                    (
                                        lambda r1:
                                            (
                                                lambda opc:
                                                    [xa_be_wasm_wrap(dt, cons(opc, head(r1))), tail(r1), 126]
                                            )((134 if al_equal(op, "l.shl") else (136 if al_equal(op, "l.shr") else 135)))
                                    )(xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r0), a1))
                            )((
                                    (
                                        cons(173, cons(167, head(r0)))
                                        if al_num_eq(zm, 4294967295)
                                        else cons(131, xa_obj_wasm_i64_const(zm, head(r0)))
                                    )
                                    if (al_equal(op, "l.shr") and (not (zm is None)))
                                    else head(r0)
                                ))
                    )(xa_be_wasm_zmask(dt))
            )(xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc))
        ),
        ("l.fadd"("l.fsub", "l.fmul", "l.fdiv"))(
            (
                lambda f32p:
                    (
                        lambda vt:
                            (
                                lambda r:
                                    (
                                        lambda opc:
                                            [cons(opc, head(r)), tail(r), vt]
                                    )(xa_be_wasm_str_case(
                                            op,
                                            "l.fadd"((146 if al_truthy(f32p) else 160)),
                                            "l.fsub"((147 if al_truthy(f32p) else 161)),
                                            "l.fmul"((148 if al_truthy(f32p) else 162)),
                                            else_((149 if al_truthy(f32p) else 163))
                                        ))
                            )(xa_be_wasm_op2(args, vt, fx, mc, acc))
                    )((125 if al_truthy(f32p) else 124))
            )(al_equal(dt, "f32"))
        ),
        ("l.val.bits"("l.ptr.to.i64", "l.i64.to.ptr", "l.val.from.i64", "h.refine"))(
            (
                lambda vt:
                    (lambda r: [head(r), tail(r), vt])(xa_be_wasm_op(head(args), vt, None, fx, mc, acc))
            )(xa_be_wasm_vt(dt))
        ),
        "l.fix.word"(
            (
                lambda r:
                    [
                        (
                            head(r)
                            if (not (xa_air_v_get_attr(xa_air_inst_attrs(ins), "tag0") is None))
                            else cons(131, xa_obj_wasm_i64_const(-8, head(r)))
                        ),
                        tail(r),
                        126
                    ]
            )(xa_be_wasm_op(head(args), 126, None, fx, mc, acc))
        ),
        "l.tag"(
            (
                lambda r:
                    [cons(124, xa_obj_wasm_i64_const(xa_air_v_op_arg1(nth(1, args)), head(r))), tail(r), 126]
            )(xa_be_wasm_op(head(args), 126, None, fx, mc, acc))
        ),
        "l.addr"(
            (
                lambda r:
                    [cons(131, xa_obj_wasm_i64_const(-8, head(r))), tail(r), 126]
            )(xa_be_wasm_op(head(args), 126, None, fx, mc, acc))
        ),
        "l.select"(
            (
                lambda vt:
                    (
                        lambda r0:
                            (
                                lambda r1:
                                    (
                                        lambda r2:
                                            [xa_obj_wasm_select(head(r2)), tail(r2), vt]
                                    )(xa_be_wasm_op(nth(0, args), 127, None, fx, tail(r1), head(r1)))
                            )(xa_be_wasm_op(nth(2, args), vt, None, fx, tail(r0), head(r0)))
                    )(xa_be_wasm_op(nth(1, args), vt, None, fx, mc, acc))
            )(xa_be_wasm_vt(dt))
        ),
        "l.rotr32"(
            (
                lambda r0:
                    (
                        lambda r1:
                            [cons((172 if al_equal(dt, "i32") else 173), cons(120, head(r1))), tail(r1), 126]
                    )(xa_be_wasm_op(nth(1, args), 127, None, fx, tail(r0), head(r0)))
            )(xa_be_wasm_op(nth(0, args), 127, None, fx, mc, acc))
        ),
        "l.alloca"(
            (
                lambda off:
                    [
                        (
                            xa_be_wasm_asm(acc, lget(fx.get("tlow")), op(173))
                            if al_num_eq(off, 0)
                            else xa_be_wasm_asm(acc, lget(fx.get("tlow")), op(173), i64(off), op(124))
                        ),
                        mc,
                        126
                    ]
            )(fx.get("alloca").get(dn))
        ),
        "l.sym.addr"(
            (
                lambda lbl:
                    (
                        lambda fnm:
                            [(xa_be_wasm_addr64(lbl, 0, acc) if (fnm is None) else cons([sym("tslot"), fnm], acc)), mc, 126]
                    )(xa_be_wasm_code_lbl_name(lbl, mc))
            )(str(xa_air_v_op_arg1(head(args))))
        ),
        ("v.add"("v.sub", "v.mul", "v.div", "v.min", "v.max", "v.and", "v.or", "v.xor", "v.cmpeq", "v.cmpgt"))((lambda r: [head(r), tail(r), 123])(xa_be_wasm_push_vbin(ins, op, fx, mc, acc))),
        "v.sqrt"((lambda r: [head(r), tail(r), 123])(xa_be_wasm_push_vsqrt(ins, fx, mc, acc))),
        else_(xa_be_wasm_push_unary(ins, op, fx, mc, acc))
    )
    return cons(xa_be_wasm_conv(nth(2, res), want, nth(0, res)), nth(1, res))

# Count `local.get` (32), `local.set` (33), and `local.tee` (34) occurrences per local in a resolved body.
# local
def xa_be_wasm_peep_count(xs, gc, sc, tc):
    if (xs is None):
        return [gc, sc, tc]
    elif pairp(head(xs)):
        return xa_be_wasm_peep_count(tail(xs), gc, sc, tc)
    elif al_num_eq(head(xs), 32):
        r = xa_obj_wasm_pp_uleb(tail(xs), 0, 1)
        idx = head(r)
        c = gc.get(idx)
        return xa_be_wasm_peep_count(tail(r), map_put(gc, idx, (1 if (c is None) else al_wrap((c + 1)))), sc, tc)
    elif al_num_eq(head(xs), 33):
        r = xa_obj_wasm_pp_uleb(tail(xs), 0, 1)
        idx = head(r)
        c = sc.get(idx)
        return xa_be_wasm_peep_count(tail(r), gc, map_put(sc, idx, (1 if (c is None) else al_wrap((c + 1)))), tc)
    elif al_num_eq(head(xs), 34):
        r = xa_obj_wasm_pp_uleb(tail(xs), 0, 1)
        idx = head(r)
        c = tc.get(idx)
        return xa_be_wasm_peep_count(tail(r), gc, sc, map_put(tc, idx, (1 if (c is None) else al_wrap((c + 1)))))
    else:
        return xa_be_wasm_peep_count(head(xa_obj_wasm_pp_copy_imm(head(xs), tail(xs), None)), gc, sc, tc)

# Remove adjacent `local.set L; local.get L` pairs whenever `L >= np` has exactly 1 set, 1 get, and 0 tees.
# local
def xa_be_wasm_peep_rw(xs, np, gc, sc, tc, acc):
    if (xs is None):
        return reverse(acc)
    elif pairp(head(xs)):
        return xa_be_wasm_peep_rw(tail(xs), np, gc, sc, tc, cons(head(xs), acc))
    elif al_num_eq(head(xs), 33):
        r1 = xa_obj_wasm_pp_uleb(tail(xs), 0, 1)
        idx = head(r1)
        rest = tail(r1)
        sk = xa_obj_wasm_pp_skip_dbg(rest, acc)
        rest2 = head(sk)
        if ((idx >= np) and
            al_equal(sc.get(idx), 1) and
            al_equal(gc.get(idx), 1) and
            (tc.get(idx) is None) and
            pairp(rest2) and
            (not pairp(head(rest2))) and
            al_num_eq(head(rest2), 32)):
            r2 = xa_obj_wasm_pp_uleb(tail(rest2), 0, 1)
            if al_num_eq(head(r2), idx):
                return xa_be_wasm_peep_rw(tail(r2), np, gc, sc, tc, tail(sk))
            else:
                cp = xa_obj_wasm_pp_copy_imm(33, tail(xs), cons(33, acc))
                return xa_be_wasm_peep_rw(head(cp), np, gc, sc, tc, tail(cp))
        else:
            cp = xa_obj_wasm_pp_copy_imm(33, tail(xs), cons(33, acc))
            return xa_be_wasm_peep_rw(head(cp), np, gc, sc, tc, tail(cp))
    else:
        cp = xa_obj_wasm_pp_copy_imm(head(xs), tail(xs), cons(head(xs), acc))
        return xa_be_wasm_peep_rw(head(cp), np, gc, sc, tc, tail(cp))

# Run the single-use adjacent `local.set L; local.get L` elimination peephole on a resolved forward Wasm body.
def xa_be_wasm_peep_setget(body, np):
    cnt = xa_be_wasm_peep_count(body, {}, {}, {})
    return xa_be_wasm_peep_rw(body, np, nth(0, cnt), nth(1, cnt), nth(2, cnt), None)

# Wave 2 outlined compact helper stub specs (registered at low indices < 128 for 2-byte calls).
def xa_be_wasm_diet_stub_specs():
    return [
        ["__wasm_pro_nat", ["i32"], None, [127], None],
        ["__wasm_pro_nat_ng", ["i32"], None, [127], None],
        ["__wasm_ld32", ["i64"], ["i64"], [126], [126]],
        ["__wasm_ld32_o", ["i64", "i64"], ["i64"], [126, 126], [126]],
        ["__wasm_st32", ["i64", "i64"], None, [126, 126], None],
        ["__wasm_st32_o", ["i64", "i64", "i64"], None, [126, 126, 126], None],
        ["__wasm_ld64_x8", ["i64", "i64", "i64"], ["i64"], [126, 126, 126], [126]],
        ["__wasm_st64_x8", ["i64", "i64", "i64", "i64"], None, [126, 126, 126, 126], None],
        ["__wasm_ld32_x4", ["i64", "i64", "i64"], ["i64"], [126, 126, 126], [126]],
        ["__wasm_st32_x4", ["i64", "i64", "i64", "i64"], None, [126, 126, 126, 126], None],
        ["__wasm_sdiv", ["i64", "i64"], ["i64"], [126, 126], [126]],
        ["__wasm_udiv", ["i64", "i64"], ["i64"], [126, 126], [126]],
        ["__wasm_srem", ["i64", "i64"], ["i64"], [126, 126], [126]],
        ["__wasm_urem", ["i64", "i64"], ["i64"], [126, 126], [126]],
        ["__wasm_f64_to_i64", ["f64"], ["i64"], [124], [126]],
        ["__wasm_memcpy", ["i64", "i64", "i64"], None, [126, 126, 126], None],
        ["__wasm_memset", ["i64", "i32", "i64"], None, [126, 127, 126], None],
        ["__wasm_chk32", ["i64"], ["i32"], [126], [127]],
        ["__wasm_chk32_off", ["i64", "i64"], ["i32"], [126, 126], [127]],
        [
            "rt_wasm_qs_unpack",
            ["i32", "i32", "i32", "i32", "i32", "i32"],
            None,
            [127, 127, 127, 127, 127, 127],
            None
        ]
    ]

# Body of `__wasm_pro_nat` / `__wasm_pro_nat_ng`: 1-arg shadow-frame prologue for framed `N=0, alloca=0` functions.
# local
def xa_be_wasm_pro_nat_body(ng, mc):
    lim = (xa_be_wasm_shadow_lo() if al_truthy(ng) else xa_be_wasm_shadow_soft())
    err = (
        "rt_wasm_stack_trap"
        if (al_truthy(ng) or (xa_be_wasm_fn_info("rt_sb_stack_err", mc) is None))
        else "rt_sb_stack_err"
    )
    return [
        [126, 127],
        xa_be_wasm_asm(
            None,
            gget(xa_be_wasm_g_ssp()),
            lget(0),
            op(173),
            op(125),
            ltee(1),
            i64(lim),
            op(83),
            trap_if(err, mc),
            gget(xa_be_wasm_g_ssp()),
            op(167),
            i32(16),
            op(107),
            ltee(2),
            gget(xa_be_wasm_g_fp()),
            mem(55, 3, 8),
            lget(2),
            i64(0),
            mem(55, 3, 0),
            lget(2),
            i32(8),
            op(106),
            op(173),
            gset(xa_be_wasm_g_fp()),
            lget(1),
            gset(xa_be_wasm_g_ssp())
        )
    ]

# Bodies of Wave 2 outlined compact helper stubs (`pro_nat`, `ld32`/`st32`, `x8`/`x4`, `div`/`rem`, `f64_to_i64`, `memcpy`/`memset`).
def xa_be_wasm_diet_stub_body(nm, mc):
    return xa_be_wasm_str_case(
        nm,
        "rt_wasm_qs_unpack"(xa_be_wasm_qs_unpack_body()),
        "__wasm_pro_nat"(xa_be_wasm_pro_nat_body(None, mc)),
        "__wasm_pro_nat_ng"(xa_be_wasm_pro_nat_body(True, mc)),
        "__wasm_ld32"([None, xa_be_wasm_asm(None, lget(0), call_fn("__wasm_chk4", mc), mem(52, 2, 0))]),
        "__wasm_ld32_o"([None, xa_be_wasm_asm(None, lget(0), lget(1), op(124), call_fn("__wasm_chk4", mc), mem(52, 2, 0))]),
        "__wasm_st32"([None, xa_be_wasm_asm(None, lget(0), call_fn("__wasm_chk4", mc), lget(1), mem(62, 2, 0))]),
        "__wasm_st32_o"(
            [
                None,
                xa_be_wasm_asm(None, lget(0), lget(1), op(124), call_fn("__wasm_chk4", mc), lget(2), mem(62, 2, 0))
            ]
        ),
        "__wasm_ld64_x8"(
            [
                None,
                xa_be_wasm_asm(
                    None,
                    lget(0),
                    lget(1),
                    i64(3),
                    op(134),
                    op(124),
                    lget(2),
                    op(124),
                    rcall(xa_be_wasm_fidx("__wasm_ld64", mc), mc)
                )
            ]
        ),
        "__wasm_st64_x8"(
            [
                None,
                xa_be_wasm_asm(
                    None,
                    lget(0),
                    lget(1),
                    i64(3),
                    op(134),
                    op(124),
                    lget(2),
                    op(124),
                    lget(3),
                    rcall(xa_be_wasm_fidx("__wasm_st64", mc), mc)
                )
            ]
        ),
        "__wasm_ld32_x4"(
            [
                None,
                xa_be_wasm_asm(
                    None,
                    lget(0),
                    lget(1),
                    i64(2),
                    op(134),
                    op(124),
                    lget(2),
                    op(124),
                    rcall(xa_be_wasm_fidx("__wasm_ld32", mc), mc)
                )
            ]
        ),
        "__wasm_st32_x4"(
            [
                None,
                xa_be_wasm_asm(
                    None,
                    lget(0),
                    lget(1),
                    i64(2),
                    op(134),
                    op(124),
                    lget(2),
                    op(124),
                    lget(3),
                    rcall(xa_be_wasm_fidx("__wasm_st32", mc), mc)
                )
            ]
        ),
        "__wasm_udiv"([None, xa_be_wasm_asm(None, lget(1), op(80), trap_if("rt_div_zero", mc), lget(0), lget(1), op(128))]),
        "__wasm_urem"([None, xa_be_wasm_asm(None, lget(1), op(80), trap_if("rt_div_zero", mc), lget(0), lget(1), op(130))]),
        "__wasm_sdiv"(
            [
                None,
                xa_be_wasm_asm(
                    None,
                    lget(1),
                    op(80),
                    trap_if("rt_div_zero", mc),
                    lget(1),
                    i64(-1),
                    op(81),
                    if_(126),
                    i64(0),
                    lget(0),
                    op(125),
                    else_(),
                    lget(0),
                    lget(1),
                    op(127),
                    end()
                )
            ]
        ),
        "__wasm_srem"(
            [
                None,
                xa_be_wasm_asm(
                    None,
                    lget(1),
                    op(80),
                    trap_if("rt_div_zero", mc),
                    lget(1),
                    i64(-1),
                    op(81),
                    if_(126),
                    i64(0),
                    else_(),
                    lget(0),
                    lget(1),
                    op(129),
                    end()
                )
            ]
        ),
        "__wasm_f64_to_i64"(
            [
                None,
                xa_be_wasm_asm(
                    None,
                    lget(0),
                    lget(0),
                    op(97),
                    lget(0),
                    f64b(-4332462841530417152),
                    op(102),
                    op(113),
                    lget(0),
                    f64b(4890909195324358656),
                    op(99),
                    op(113),
                    if_(126),
                    lget(0),
                    op(176),
                    else_(),
                    i64(-9223372036854775808),
                    end()
                )
            ]
        ),
        "__wasm_memcpy"(
            [
                [127, 127],
                xa_be_wasm_asm(
                    None,
                    lget(2),
                    i64(0),
                    op(85),
                    if_(64),
                    lget(2),
                    gget(xa_be_wasm_g_memlim()),
                    op(86),
                    trap_if("rt_wasm_oob_trap", mc),
                    lget(0),
                    call_fn("__wasm_chk1", mc),
                    lset(3),
                    lget(0),
                    i64(4096),
                    op(125),
                    lget(2),
                    op(124),
                    gget(xa_be_wasm_g_memlim()),
                    op(86),
                    trap_if("rt_wasm_oob_trap", mc),
                    lget(1),
                    call_fn("__wasm_chk1", mc),
                    lset(4),
                    lget(1),
                    i64(4096),
                    op(125),
                    lget(2),
                    op(124),
                    gget(xa_be_wasm_g_memlim()),
                    op(86),
                    trap_if("rt_wasm_oob_trap", mc),
                    lget(3),
                    lget(4),
                    lget(2),
                    op(167),
                    mcopy(),
                    end()
                )
            ]
        ),
        "__wasm_memset"(
            [
                [127],
                xa_be_wasm_asm(
                    None,
                    lget(2),
                    i64(0),
                    op(85),
                    if_(64),
                    lget(2),
                    gget(xa_be_wasm_g_memlim()),
                    op(86),
                    trap_if("rt_wasm_oob_trap", mc),
                    lget(0),
                    call_fn("__wasm_chk1", mc),
                    lset(3),
                    lget(0),
                    i64(4096),
                    op(125),
                    lget(2),
                    op(124),
                    gget(xa_be_wasm_g_memlim()),
                    op(86),
                    trap_if("rt_wasm_oob_trap", mc),
                    lget(3),
                    lget(1),
                    lget(2),
                    op(167),
                    mfill(),
                    end()
                )
            ]
        ),
        "__wasm_chk32"(
            [
                None,
                xa_be_wasm_asm(
                    None,
                    lget(0),
                    i64(4096),
                    op(125),
                    gget(xa_be_wasm_g_lim(16)),
                    i64(16),
                    op(125),
                    op(86),
                    trap_if("rt_wasm_oob_trap", mc),
                    lget(0),
                    op(167)
                )
            ]
        ),
        "__wasm_chk32_off"(
            [
                None,
                xa_be_wasm_asm(
                    None,
                    lget(0),
                    lget(1),
                    op(125),
                    gget(xa_be_wasm_g_lim(16)),
                    i64(16),
                    op(125),
                    op(86),
                    trap_if("rt_wasm_oob_trap", mc),
                    lget(0),
                    op(167)
                )
            ]
        ),
        else_(raise_err(("xa-be-wasm: no stub body for " + nm)))
    )

# Normalize a division/remainder operand on the Wasm stack to the signed or unsigned width of `dt`.
def xa_be_wasm_divrem_norm(unsigned, dt, zm, acc):
    if (al_truthy(unsigned) and al_truthy(zm)):
        if al_num_eq(zm, 4294967295):
            return cons(173, cons(167, acc))
        else:
            return cons(131, xa_obj_wasm_i64_const(zm, acc))
    elif ((not al_truthy(unsigned)) and al_truthy(zm)):
        return xa_be_wasm_wrap(dt, acc)
    else:
        return acc

# Compact division/remainder lowering: inline constant non-zero divisors (3B), else call 2-byte outlined stub.
def xa_be_wasm_divrem_diet(ins, kind, fx, mc, acc):
    args = xa_air_inst_args(ins)
    d = head(xa_air_inst_dsts(ins))
    dt = xa_be_wasm_tyname(xa_air_v_dst_type(d))
    zm = xa_be_wasm_zmask(dt)
    unsigned = (al_equal(kind, "udiv") or al_equal(kind, "urem"))
    bop = nth(1, args)
    imm_k0 = (xa_air_v_op_arg1(bop) if al_eq(xa_air_v_op_tag(bop), sym("imm-i")) else None)
    imm_k = (None if (not numberp(imm_k0)) else ((imm_k0 % (zm + 1)) if (al_truthy(unsigned) and al_truthy(zm)) else ((imm_k0 % 18446744073709551616) if al_truthy(unsigned) else xa_be_wasm_pconst_wrap(imm_k0, dt))))
    safe_imm = (
        (
            (unsigned if al_truthy(unsigned) else al_bool((not al_num_eq(imm_k, -1))))
            if (not al_num_eq(imm_k, 0))
            else None
        )
        if numberp(imm_k)
        else None
    )
    stub_nm = ("__wasm_" + kind)
    stub_info = xa_be_wasm_fn_info(stub_nm, mc)
    r0 = xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc)
    a0 = xa_be_wasm_divrem_norm(unsigned, dt, zm, head(r0))
    if al_truthy(safe_imm):
        opc = xa_be_wasm_str_case(kind, "sdiv"(127), "udiv"(128), "srem"(129), else_(130))
        return cons(
            xa_be_wasm_set(
                xa_air_v_dst_name(d),
                126,
                fx,
                xa_be_wasm_wrap(dt, cons(opc, xa_obj_wasm_i64_const(imm_k, a0)))
            ),
            tail(r0)
        )
    elif (not (stub_info is None)):
        r1 = xa_be_wasm_op(bop, 126, None, fx, tail(r0), a0)
        a1 = xa_be_wasm_divrem_norm(unsigned, dt, zm, head(r1))
        return cons(
            xa_be_wasm_set(
                xa_air_v_dst_name(d),
                126,
                fx,
                xa_be_wasm_wrap(dt, xa_obj_wasm_call(nth(0, stub_info), a1))
            ),
            tail(r1)
        )
    else:
        return xa_be_wasm_divrem_fallback(ins, kind, fx, mc, acc)

# Compact `l.loadx` lowering using outlined `__wasm_ld64_x8` / `__wasm_ld32_x4` when scale matches 8 / 4.
def xa_be_wasm_emit_loadx_diet(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rest = (args if (ty is None) else tail(args))
    d = head(xa_air_inst_dsts(ins))
    mty = (xa_be_wasm_tyname(xa_air_v_dst_type(d)) if (ty is None) else ty)
    scale = nth(2, rest)
    off = (nth(3, rest) if (xa_list_len(rest) >= 4) else [sym("imm-i"), 0])
    sk = (xa_air_v_op_arg1(scale) if al_eq(xa_air_v_op_tag(scale), sym("imm-i")) else 0)
    x8_info = (
        xa_be_wasm_fn_info("__wasm_ld64_x8", mc)
        if (al_num_eq(sk, 8) and
            al_num_eq(xa_be_wasm_mem_vt(mty), 126) and
            al_num_eq(xa_be_wasm_mem_width(mty), 8))
        else None
    )
    x4_info = (
        xa_be_wasm_fn_info("__wasm_ld32_x4", mc)
        if (al_num_eq(sk, 4) and al_equal(mty, "i32"))
        else None
    )
    stub = (x8_info if (not (x8_info is None)) else x4_info)
    if (not (stub is None)):
        r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc)
        r1 = xa_be_wasm_op(nth(1, rest), 126, None, fx, tail(r0), head(r0))
        r2 = xa_be_wasm_op(off, 126, None, fx, tail(r1), head(r1))
        return cons(
            xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(nth(0, stub), head(r2))),
            tail(r2)
        )
    else:
        chk_p = al_bool((not (xa_be_wasm_fn_info("__wasm_chk8", mc) is None)))
        if al_truthy(chk_p):
            r = xa_be_wasm_addrx(nth(0, rest), nth(1, rest), scale, off, xa_be_wasm_mem_width(mty), fx, mc, acc)
            return cons(
                xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty(mty, head(r))),
                tail(r)
            )
        else:
            r = xa_be_wasm_addrx_b(nth(0, rest), nth(1, rest), scale, off, xa_be_wasm_mem_width(mty), fx, mc, acc)
            return cons(
                xa_be_wasm_set(
                    xa_air_v_dst_name(d),
                    xa_be_wasm_mem_vt(mty),
                    fx,
                    xa_be_wasm_load_ty_o(mty, xa_be_wasm_moff(off), head(r))
                ),
                tail(r)
            )

# Lower l.fcmp (pred a b) producing b1, directly on the stack for simple IEEE predicates and `ord x x`.
def xa_be_wasm_fcmp_diet(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    has_pred = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))
    p0 = (string_downcase(xa_air_v_op_arg1(head(args))) if al_truthy(has_pred) else "eq")
    pred = xa_be_wasm_str_case(
        p0,
        "=="("eq"),
        "!="("une"),
        "<"("olt"),
        "<="("ole"),
        ">"("ogt"),
        ">="("oge"),
        else_(p0)
    )
    rem = (tail(args) if al_truthy(has_pred) else args)
    f32p = (
        al_equal(xa_be_wasm_opty(nth(0, rem), fx), "f32") or
        al_equal(xa_be_wasm_opty(nth(1, rem), fx), "f32")
    )
    vt = (125 if al_truthy(f32p) else 124)
    o = (-6 if al_truthy(f32p) else 0)
    dn = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)))
    if (al_equal(pred, "eq") or
        al_equal(pred, "oeq") or
        al_equal(pred, "ne") or
        al_equal(pred, "une") or
        al_equal(pred, "lt") or
        al_equal(pred, "olt") or
        al_equal(pred, "gt") or
        al_equal(pred, "ogt") or
        al_equal(pred, "le") or
        al_equal(pred, "ole") or
        al_equal(pred, "ge") or
        al_equal(pred, "oge") or
        al_equal(pred, "ult") or
        al_equal(pred, "ule") or
        al_equal(pred, "ugt") or
        al_equal(pred, "uge")):
        r = xa_be_wasm_op2(rem, vt, fx, mc, acc)
        a2 = xa_be_wasm_str_case(
            pred,
            "eq"("oeq")(cons((97 + o), head(r))),
            "ne"("une")(cons((98 + o), head(r))),
            "lt"("olt")(cons((99 + o), head(r))),
            "gt"("ogt")(cons((100 + o), head(r))),
            "le"("ole")(cons((101 + o), head(r))),
            "ge"("oge")(cons((102 + o), head(r))),
            "ult"(cons(69, cons((102 + o), head(r)))),
            "ule"(cons(69, cons((100 + o), head(r)))),
            "ugt"(cons(69, cons((101 + o), head(r)))),
            else_(cons(69, cons((99 + o), head(r))))
        )
        return cons(xa_be_wasm_set(dn, 127, fx, a2), tail(r))
    elif ((al_equal(pred, "ord") or al_equal(pred, "uno")) and al_equal(nth(0, rem), nth(1, rem))):
        tf = (fx.get("tg") if al_truthy(f32p) else fx.get("tf"))
        r0 = xa_be_wasm_op(nth(0, rem), vt, None, fx, mc, acc)
        a1 = xa_be_wasm_asm(head(r0), ltee(tf), lget(tf), cons(((97 if al_equal(pred, "ord") else 98) + o)))
        return cons(xa_be_wasm_set(dn, 127, fx, a1), tail(r0))
    else:
        tf = (fx.get("tg") if al_truthy(f32p) else fx.get("tf"))
        tf2 = (fx.get("tg2") if al_truthy(f32p) else fx.get("tf2"))
        r0 = xa_be_wasm_op(nth(0, rem), vt, None, fx, mc, acc)
        a0 = xa_obj_wasm_local_set(tf, head(r0))
        r1 = xa_be_wasm_op(nth(1, rem), vt, None, fx, tail(r0), a0)
        a1 = xa_obj_wasm_local_set(tf2, head(r1))
        ord = xa_be_wasm_asm(
            None,
            lget(tf),
            lget(tf),
            cons((97 + o)),
            lget(tf2),
            lget(tf2),
            cons((97 + o)),
            cons(113)
        )
        one = xa_be_wasm_asm(
            None,
            lget(tf),
            lget(tf2),
            cons((99 + o)),
            lget(tf),
            lget(tf2),
            cons((100 + o)),
            cons(114)
        )
        a2 = xa_be_wasm_str_case(
            pred,
            "ord"(xa_be_wasm_acc_append(ord, a1)),
            "uno"(xa_be_wasm_acc_append(cons(69, ord), a1)),
            "one"(xa_be_wasm_acc_append(one, a1)),
            "ueq"(xa_be_wasm_acc_append(cons(69, one), a1)),
            else_(raise_err(("unsupported on wasm32: fcmp predicate " + pred)))
        )
        return cons(xa_be_wasm_set(dn, 127, fx, a2), tail(r1))

# Compact `l.storex` lowering using outlined `__wasm_st64_x8` / `__wasm_st32_x4` when scale matches 8 / 4.
def xa_be_wasm_emit_storex_diet(ins, fx, mc, acc):
    args = xa_air_inst_args(ins)
    ty = xa_be_wasm_imm_type(args)
    rest = (args if (ty is None) else tail(args))
    n = xa_list_len(rest)
    vop = nth(al_wrap((n - 1)), rest)
    scale = nth(2, rest)
    off = (nth(3, rest) if (n >= 5) else [sym("imm-i"), 0])
    mty = (xa_be_wasm_opty(vop, fx) if (ty is None) else ty)
    sk = (xa_air_v_op_arg1(scale) if al_eq(xa_air_v_op_tag(scale), sym("imm-i")) else 0)
    x8_info = (
        xa_be_wasm_fn_info("__wasm_st64_x8", mc)
        if (al_num_eq(sk, 8) and
            al_num_eq(xa_be_wasm_mem_vt(mty), 126) and
            al_num_eq(xa_be_wasm_mem_width(mty), 8))
        else None
    )
    x4_info = (
        xa_be_wasm_fn_info("__wasm_st32_x4", mc)
        if (al_num_eq(sk, 4) and al_equal(mty, "i32"))
        else None
    )
    stub = (x8_info if (not (x8_info is None)) else x4_info)
    if (not (stub is None)):
        r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc)
        r1 = xa_be_wasm_op(nth(1, rest), 126, None, fx, tail(r0), head(r0))
        r2 = xa_be_wasm_op(off, 126, None, fx, tail(r1), head(r1))
        r3 = xa_be_wasm_op(vop, 126, None, fx, tail(r2), head(r2))
        return cons(xa_obj_wasm_call(nth(0, stub), head(r3)), tail(r3))
    else:
        chk_p = al_bool((not (xa_be_wasm_fn_info("__wasm_chk8", mc) is None)))
        if al_truthy(chk_p):
            r0 = xa_be_wasm_addrx(nth(0, rest), nth(1, rest), scale, off, xa_be_wasm_mem_width(mty), fx, mc, acc)
            r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0))
            return cons(xa_be_wasm_store_ty(mty, head(r1)), tail(r1))
        else:
            r0 = xa_be_wasm_addrx_b(nth(0, rest), nth(1, rest), scale, off, xa_be_wasm_mem_width(mty), fx, mc, acc)
            r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0))
            return cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), head(r1)), tail(r1))

# True when a wide vector instruction `ins` uses only ops Wasm32 SIMD128 can lower after 2x128-bit splitting.
# local
def xa_be_wasm_w256_inst_ok_p(ins, valtbl, mc):
    op = str(xa_air_inst_op(ins))
    ds = xa_air_inst_dsts(ins)
    d0 = (head(ds) if pairp(ds) else None)
    dty = (None if (d0 is None) else xa_air_v_dst_type(d0))
    has_w = al_or(xa_be_a64_v_wide_ty_p(dty), lambda: xa_be_a64_v_wide_ops_p(xa_air_inst_args(ins), valtbl))
    if (not al_truthy(has_w)):
        return True
    elif (al_equal(op, "v.div") or al_equal(op, "v.sqrt")):
        return (xa_be_wasm_vfl_p(str(nth(1, dty))) if pairp(dty) else None)
    elif al_equal(op, "v.fma"):
        if (pairp(dty) and al_truthy(xa_be_wasm_vfl_p(str(nth(1, dty))))):
            return al_bool((not (xa_be_wasm_fn_info(xa_be_wasm_fma_helper(al_equal(str(nth(1, dty)), "f32"), None), mc) is None)))
        else:
            return True
    else:
        return True

# Check Wasm32 SIMD128 lowering support across instructions `i..n-1` of one block.
# local
def xa_be_wasm_w256_insts_ok_p(insts, i, n, valtbl, mc):
    if (i >= n):
        return True
    elif al_truthy(xa_be_wasm_w256_inst_ok_p(xa_air_v_inst_at(insts, i), valtbl, mc)):
        return xa_be_wasm_w256_insts_ok_p(insts, al_wrap((i + 1)), n, valtbl, mc)
    else:
        return None

# Check Wasm32 SIMD128 lowering support across all blocks `b..nb-1` before 2x128-bit legalization.
# local
def xa_be_wasm_w256_blks_ok_p(blks, b, nb, valtbl, mc):
    if (b >= nb):
        return True
    else:
        insts = xa_air_blk_insts(xa_air_v_blk_at(blks, b))
        if al_truthy(xa_be_wasm_w256_insts_ok_p(insts, 0, xa_air_v_ninsts(insts), valtbl, mc)):
            return xa_be_wasm_w256_blks_ok_p(blks, al_wrap((b + 1)), nb, valtbl, mc)
        else:
            return None

# Legalize dual-width `lv-avx2` 256-bit arms into 2x128-bit Wasm32 SIMD128 loops via `xa-be-a64-neon-w256-fn`,
# failing closed to `xa-air-opt-lv-avx2-strip-fn` on any unsupported op or malformed select.
def xa_be_wasm_w256_fn(fn, mc):
    if (not al_truthy(xa_air_opt_lv_avx2_p(fn))):
        return fn
    else:
        blks = xa_air_fn_blocks(fn)
        if al_truthy(xa_be_wasm_w256_blks_ok_p(blks, 0, xa_air_v_nblks(blks), xa_air_fn_valtbl(fn), mc)):
            return xa_be_a64_neon_w256_fn(fn)
        else:
            return xa_air_opt_lv_avx2_strip_fn(fn)

# True when operand `op` has an i64-backed Wasm representation suitable for offset+16 matching.
# local
def xa_be_wasm_vpair_i64_op_p(op, lvt):
    tg = xa_air_v_op_tag(op)
    return (
        True
        if al_eq(tg, sym("imm-i"))
        else (
            (lambda v: (al_bool((v is None)) or al_bool(al_num_eq(v, 126))))(lvt.get(xa_air_v_op_arg1(op)))
            if al_eq(tg, sym("var"))
            else None
        )
    )

# Collect same-block `v = l.add off0 (imm-i 16)` definitions of i64 type into `m` (`v -> off0`).
# local
def xa_be_wasm_vpair_blk_add16(insts, i, n, lvt, m):
    if (i >= n):
        return m
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        ds = xa_air_inst_dsts(ins)
        args = xa_air_inst_args(ins)
        m1 = (
            (
                lambda a0, a1, dn:
                    (map_put(m, dn, a0) if (al_eq(xa_air_v_op_tag(a1), sym("imm-i")) and
                        al_num_eq(xa_air_v_op_arg1(a1), 16) and
                        al_truthy(xa_be_wasm_vpair_i64_op_p(a0, lvt))) else (map_put(m, dn, a1) if (al_eq(xa_air_v_op_tag(a0), sym("imm-i")) and
                        al_num_eq(xa_air_v_op_arg1(a0), 16) and
                        al_truthy(xa_be_wasm_vpair_i64_op_p(a1, lvt))) else m))
            )(nth(0, args), nth(1, args), xa_air_v_dst_name(head(ds)))
            if (al_equal(op, "l.add") and
                pairp(ds) and
                (tail(ds) is None) and
                al_equal(xa_be_wasm_tyname(xa_air_v_dst_type(head(ds))), "i64") and
                pairp(args) and
                pairp(tail(args)))
            else m
        )
        return xa_be_wasm_vpair_blk_add16(insts, al_wrap((i + 1)), n, lvt, m1)

# True when offset `off1` equals `off0 + 16` via immediate arithmetic or a same-block `add16` definition.
# local
def xa_be_wasm_vpair_off16_p(off0, off1, add16):
    if (al_eq(xa_air_v_op_tag(off0), sym("imm-i")) and al_eq(xa_air_v_op_tag(off1), sym("imm-i"))):
        k0 = xa_air_v_op_arg1(off0)
        k1 = xa_air_v_op_arg1(off1)
        return (
            al_bool((k0 >= -9223372036854775808)) and
            (al_bool((k0 <= 9223372036854775791)) and al_bool(al_num_eq(k1, (k0 + 16))))
        )
    elif al_eq(xa_air_v_op_tag(off1), sym("var")):
        src = add16.get(xa_air_v_op_arg1(off1))
        return (al_bool((not (src is None))) and al_equal(src, off0))
    else:
        return None

# True when consecutive instructions `ins0` and `ins1` form a fusible 2x128-bit `v.load` or `v.store` pair.
# local
def xa_be_wasm_vpair_match_p(ins0, ins1, add16, valtbl):
    op0 = str(xa_air_inst_op(ins0))
    op1 = str(xa_air_inst_op(ins1))
    a0 = xa_air_inst_args(ins0)
    a1 = xa_air_inst_args(ins1)
    if (al_equal(op0, "v.load") and al_equal(op1, "v.load")):
        d0 = head(xa_air_inst_dsts(ins0))
        d1 = head(xa_air_inst_dsts(ins1))
        return (
            (
                (
                    (
                        al_bool((not al_equal(xa_air_v_dst_name(d0), xa_air_v_dst_name(d1))))
                        if al_truthy(xa_be_wasm_v128_ty_p(xa_air_v_dst_type(d1)))
                        else None
                    )
                    if al_truthy(xa_be_wasm_v128_ty_p(xa_air_v_dst_type(d0)))
                    else None
                )
                if al_truthy(xa_be_wasm_vpair_off16_p(nth(2, a0), nth(2, a1), add16))
                else None
            )
            if al_equal(nth(1, a0), nth(1, a1))
            else None
        )
    elif (al_equal(op0, "v.store") and al_equal(op1, "v.store")):
        return (
            (
                (
                    xa_be_wasm_v128_ty_p(xa_air_v_op_type(nth(3, a1), valtbl))
                    if al_truthy(xa_be_wasm_v128_ty_p(xa_air_v_op_type(nth(3, a0), valtbl)))
                    else None
                )
                if al_truthy(xa_be_wasm_vpair_off16_p(nth(2, a0), nth(2, a1), add16))
                else None
            )
            if al_equal(nth(1, a0), nth(1, a1))
            else None
        )
    else:
        return None

# Greedily match adjacent 2x128-bit load/store pairs in block `bi`, recording pair positions and fused `add16` uses.
# local
def xa_be_wasm_vpair_scan_insts(insts, i, n, bi, add16, valtbl, ppos, fused):
    if (i >= n):
        return cons(ppos, fused)
    elif ((al_wrap((i + 1)) < n) and
        al_truthy(xa_be_wasm_vpair_match_p(xa_air_v_inst_at(insts, i), xa_air_v_inst_at(insts, al_wrap((i + 1))), add16, valtbl))):
        off1 = nth(2, xa_air_inst_args(xa_air_v_inst_at(insts, al_wrap((i + 1)))))
        v1 = (xa_air_v_op_arg1(off1) if al_eq(xa_air_v_op_tag(off1), sym("var")) else None)
        fused1 = (
            (lambda c: map_put(fused, v1, (1 if (c is None) else al_wrap((c + 1)))))(fused.get(v1))
            if ((not (v1 is None)) and (not (add16.get(v1) is None)))
            else fused
        )
        return xa_be_wasm_vpair_scan_insts(insts, al_wrap((i + 2)), n, bi, add16, valtbl, map_put(ppos, al_wrap((al_wrap((bi * 4294967296)) + i)), True), fused1)
    else:
        return xa_be_wasm_vpair_scan_insts(insts, al_wrap((i + 1)), n, bi, add16, valtbl, ppos, fused)

# Scan all blocks `bi..nb-1` for paired 2x128-bit accesses, accumulating `(ppos . fused)`.
# local
def xa_be_wasm_vpair_scan_blks(blks, bi, nb, lvt, valtbl, ppos, fused):
    if (bi >= nb):
        return cons(ppos, fused)
    else:
        insts = xa_air_blk_insts(xa_air_v_blk_at(blks, bi))
        n = xa_air_v_ninsts(insts)
        add16 = xa_be_wasm_vpair_blk_add16(insts, 0, n, lvt, {})
        r = xa_be_wasm_vpair_scan_insts(insts, 0, n, bi, add16, valtbl, ppos, fused)
        return xa_be_wasm_vpair_scan_blks(blks, al_wrap((bi + 1)), nb, lvt, valtbl, head(r), tail(r))

# Select `add16` variables whose every use across the function was absorbed into paired `offset=16` accesses.
# local
def xa_be_wasm_vpair_dead(ks, fused, uses, srm, slots, dead):
    if (ks is None):
        return dead
    else:
        k = head(ks)
        ok = (
            al_equal(fused.get(k), uses.get(k)) and
            (al_bool((srm.get(k) is None)) and al_bool((slots.get(k) is None)))
        )
        return xa_be_wasm_vpair_dead(tail(ks), fused, uses, srm, slots, (map_put(dead, k, True) if al_truthy(ok) else dead))

# Plan paired 2x128-bit `v.load`/`v.store` fusion for a function: returns `(cons pair-positions dead-add16-set)`.
def xa_be_wasm_vpair_plan(blks, nb, lvt, valtbl, uses, srm, slots):
    r = xa_be_wasm_vpair_scan_blks(blks, 0, nb, lvt, valtbl, {}, {})
    fused = tail(r)
    return cons(head(r), xa_be_wasm_vpair_dead(map_keys(fused), fused, uses, srm, slots, {}))

# Check a 32-byte vector access span `[base + off, base + off + 32)` once, folding `1..4080` into memarg offsets.
# local
def xa_be_wasm_vmem_addr32(base, off, fx, mc, acc):
    k = (xa_air_v_op_arg1(off) if al_eq(xa_air_v_op_tag(off), sym("imm-i")) else 0)
    ioff = xa_be_wasm_fn_info("__wasm_chk32_off", mc)
    ichk = xa_be_wasm_fn_info("__wasm_chk32", mc)
    if ((not (ioff is None)) and (1 <= k) and (k <= 4080)):
        r = xa_be_wasm_op(base, 126, None, fx, mc, acc)
        return [xa_obj_wasm_call(nth(0, ioff), xa_obj_wasm_i64_const((4096 - k), head(r))), tail(r), k]
    else:
        r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc)
        r1 = (
            r0
            if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) and al_num_eq(xa_air_v_op_arg1(off), 0))
            else (
                lambda r:
                    cons(cons(124, head(r)), tail(r))
            )(xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0)))
        )
        a = (
            xa_obj_wasm_call(nth(0, ichk), head(r1))
            if (not (ichk is None))
            else xa_be_wasm_chk_addr(32, fx, tail(r1), head(r1))
        )
        return [a, tail(r1), 0]

# Emit a fused 2x128-bit `v.load` or `v.store` pair sharing one checked i32 pointer and `offset=mo` / `offset=mo+16`.
def xa_be_wasm_emit_vpair(ins0, ins1, fx, mc, acc):
    op = str(xa_air_inst_op(ins0))
    a0 = xa_air_inst_args(ins0)
    a1 = xa_air_inst_args(ins1)
    ti = fx.get("ti")
    r0 = xa_be_wasm_vmem_addr32(nth(1, a0), nth(2, a0), fx, mc, acc)
    mo = nth(2, r0)
    if al_equal(op, "v.load"):
        d0 = xa_air_v_dst_name(head(xa_air_inst_dsts(ins0)))
        d1 = xa_air_v_dst_name(head(xa_air_inst_dsts(ins1)))
        a = (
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
                                                        xa_be_wasm_set(d1, 123, fx, __th_6)
                                                )(xa_be_wasm_load_ty_o("vec", al_wrap((mo + 16)), __th_5))
                                        )(xa_obj_wasm_local_get(ti, __th_4))
                                )(xa_be_wasm_set(d0, 123, fx, __th_3))
                        )(xa_be_wasm_load_ty_o("vec", mo, __th_2))
                )(xa_obj_wasm_local_tee(ti, __th_1))
        )(nth(0, r0))
        return cons(a, nth(1, r0))
    else:
        r1 = xa_be_wasm_op(nth(3, a0), 123, None, fx, nth(1, r0), xa_obj_wasm_local_tee(ti, nth(0, r0)))
        a_st0 = xa_obj_wasm_local_get(ti, xa_be_wasm_store_ty_o("vec", mo, head(r1)))
        r2 = xa_be_wasm_op(nth(3, a1), 123, None, fx, tail(r1), a_st0)
        return cons(xa_be_wasm_store_ty_o("vec", al_wrap((mo + 16)), head(r2)), tail(r2))

# True when every predecessor `p` of loop header `h` is either a forward entry `< h` or the loop body `b`.
# local
def xa_be_wasm_nloop_preds_ok_p(ps, h, b):
    if (ps is None):
        return True
    elif ((head(ps) < h) or al_num_eq(head(ps), b)):
        return xa_be_wasm_nloop_preds_ok_p(tail(ps), h, b)
    else:
        return None

# Detect consecutive 2-block natural loops `(h, h+1)` eligible for a native reducible Wasm `loop ... br 0 ... end`.
# local
def xa_be_wasm_nloops_scan(blks, bidx, preds, h, nb, hdrs, bodies):
    if (al_wrap((h + 1)) >= nb):
        return cons(hdrs, bodies)
    else:
        b = al_wrap((h + 1))
        bh = xa_air_v_blk_at(blks, h)
        bb = xa_air_v_blk_at(blks, b)
        th = xa_air_blk_term(bh)
        tb = xa_air_blk_term(bb)
        ok_t = (
            (
                (
                    (
                        (
                            (
                                (xa_be_wasm_nloop_preds_ok_p(preds.get(h), h, b) if al_equal(preds.get(b), [h]) else None)
                                if al_num_eq(bidx.get(xa_air_v_op_arg1(head(xa_air_term_args(tb)))), h)
                                else None
                            )
                            if al_equal(str(xa_air_term_op(tb)), "jump")
                            else None
                        )
                        if (not (tb is None))
                        else None
                    )
                    if (xa_air_blk_params(bb) is None)
                    else None
                )
                if al_equal(str(xa_air_term_op(th)), "br")
                else None
            )
            if (not (th is None))
            else None
        )
        if (not al_truthy(ok_t)):
            return xa_be_wasm_nloops_scan(blks, bidx, preds, al_wrap((h + 1)), nb, hdrs, bodies)
        else:
            targs = xa_air_term_args(th)
            bt = nth(1, targs)
            bf = nth(2, targs)
            ti = bidx.get(xa_air_v_op_arg1(bt))
            fi = bidx.get(xa_air_v_op_arg1(bf))
            is_t = (
                al_bool(al_num_eq(ti, b)) and
                (al_bool((xa_air_v_op_arg2(bt) is None)) and (al_bool((fi < h)) or al_bool((fi > b))))
            )
            is_f = (
                al_bool(al_num_eq(fi, b)) and
                (al_bool((xa_air_v_op_arg2(bf) is None)) and (al_bool((ti < h)) or al_bool((ti > b))))
            )
            if (al_truthy(is_t) or al_truthy(is_f)):
                return xa_be_wasm_nloops_scan(blks, bidx, preds, al_wrap((h + 2)), nb, map_put(hdrs, h, cons(b, is_t)), map_put(bodies, b, h))
            else:
                return xa_be_wasm_nloops_scan(blks, bidx, preds, al_wrap((h + 1)), nb, hdrs, bodies)

# Plan native reducible 2-block Wasm loops for a function: returns `(cons hdr-map body-map)`.
def xa_be_wasm_nloops(blks, infos, bidx, nb):
    return xa_be_wasm_nloops_scan(blks, bidx, xa_be_wasm_ssync_preds(infos, 0, nb, {}), 0, nb, {}, {})

# Emit the header branch of a native 2-block loop, exiting out of `loop` (depth +1/+2) and falling through to body `h+1`.
def xa_be_wasm_emit_nloop_br(tm, bi, fx, mc, acc):
    args = xa_air_term_args(tm)
    c0 = nth(0, args)
    bt = nth(1, args)
    bf = nth(2, args)
    body_is_t = tail(fx.get("nloop-hdr").get(bi))
    ex = (bf if al_truthy(body_is_t) else bt)
    j = xa_be_wasm_edge_idx(ex, fx)
    if ((j > bi) and (xa_air_v_op_arg2(ex) is None)):
        r0 = xa_be_wasm_push_br_cond(c0, body_is_t, fx, mc, acc)
        return cons(xa_be_wasm_brif(ex, bi, 1, fx, head(r0)), tail(r0))
    else:
        r0 = xa_be_wasm_push_br_cond(c0, body_is_t, fx, mc, acc)
        r1 = xa_be_wasm_edge(ex, bi, 2, fx, tail(r0), xa_obj_wasm_if(64, head(r0)))
        return cons(xa_obj_wasm_end(head(r1)), tail(r1))

# Emit the back-edge jump of a native 2-block loop body directly to its enclosing `loop` (`br 0`).
def xa_be_wasm_emit_nloop_back(tm, h, fx, mc, acc):
    r = xa_be_wasm_edge_copy(head(xa_air_term_args(tm)), h, fx, mc, acc)
    return cons(xa_obj_wasm_br(0, head(r)), tail(r))

# True when forward Wasm byte list `bs` contains contiguous 4-byte sequence `(b0 b1 b2 b3)`.
# local
def xa_be_wasm_bytes_has4_p(bs, b0, b1, b2, b3):
    if ((bs is None) or
        (tail(bs) is None) or
        (tail(tail(bs)) is None) or
        (tail(tail(tail(bs))) is None)):
        return None
    elif (al_equal(nth(0, bs), b0) and
        al_equal(nth(1, bs), b1) and
        al_equal(nth(2, bs), b2) and
        al_equal(nth(3, bs), b3)):
        return True
    else:
        return xa_be_wasm_bytes_has4_p(tail(bs), b0, b1, b2, b3)

# True when forward Wasm byte list `bs` contains contiguous 3-byte sequence `(b0 b1 b2)`.
# local
def xa_be_wasm_bytes_has3_p(bs, b0, b1, b2):
    if ((bs is None) or (tail(bs) is None) or (tail(tail(bs)) is None)):
        return None
    elif (al_equal(nth(0, bs), b0) and al_equal(nth(1, bs), b1) and al_equal(nth(2, bs), b2)):
        return True
    else:
        return xa_be_wasm_bytes_has3_p(tail(bs), b0, b1, b2)

# Minimal `f32` `v.div` + `v.sqrt` AIR-L module verifying `f32x4.div` (231) and `f32x4.sqrt` (227) emission.
# local
def xa_be_wasm_f32_divsqrt_src():
    return ("(air-module wasm_f32_ds\n" + "  (func f32_ds ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec)))) -> (val)\n" + "    (attrs (effects read write) loop-opt)\n" + "    (block entry ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec))))\n" + "      (= (va (vec f32 4)) (v.load (type (vec f32 4)) a (i 11)))\n" + "      (= (vb (vec f32 4)) (v.load (type (vec f32 4)) b (i 11)))\n" + "      (= (vs (vec f32 4)) (v.sqrt va))\n" + "      (= (vr (vec f32 4)) (v.div vs vb))\n" + "      (v.store (type (vec f32 4)) d (i 11) vr)\n" + "      (ret d))))\n")

# Minimal dual-width `lv-avx2` f64 add map fixture for `xa-be-wasm-w256-selftest`.
# local
def xa_be_wasm_w256_st_src():
    return ("(air-module wasm_w256\n" + "  (func w256_add ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n" + "    (attrs (effects read write div sync) loop-opt)\n" + "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n" + "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n" + "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx (h4 (i 0)) (h2 (i 0))))\n" + "    (block h4 ((i4 i64)) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n" + "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11)))\n" + "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (= (vb (vec f64 4)) (v.load (type (vec f64 4)) b o4))\n" + "      (= (vr (vec f64 4)) (v.add va vb)) (v.store (type (vec f64 4)) d o4 vr) (= (n4 i64) (l.add i4 (i 4))) (jump h4 n4))\n" + "    (block vz () (v.zeroupper) (jump done i4))\n" + "    (block h2 ((i2 i64)) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done i2)))\n" + "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11)))\n" + "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (= (vb2 (vec f64 2)) (v.load (type (vec f64 2)) b o2))\n" + "      (= (vr2 (vec f64 2)) (v.add va2 vb2)) (v.store (type (vec f64 2)) d o2 vr2) (= (n2 i64) (l.add i2 (i 2))) (jump h2 n2))\n" + "    (block done ((ix i64)) (ret d))))\n")

# Mismatched-exit `lv-avx2` fixture (`vz` exits to `done`, `h2` exits to `done2`): must fail closed to 128-bit strip.
# local
def xa_be_wasm_w256_bad_src():
    return ("(air-module wasm_w256_bad\n" + "  (func w256_bad ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n" + "    (attrs (effects read write div sync) loop-opt)\n" + "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n" + "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n" + "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx (h4 (i 0)) (h2 (i 0))))\n" + "    (block h4 ((i4 i64)) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n" + "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11)))\n" + "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (v.store (type (vec f64 4)) d o4 va) (= (n4 i64) (l.add i4 (i 4))) (jump h4 n4))\n" + "    (block vz () (v.zeroupper) (jump done i4))\n" + "    (block h2 ((i2 i64)) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done2 i2)))\n" + "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11)))\n" + "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (v.store (type (vec f64 2)) d o2 va2) (= (n2 i64) (l.add i2 (i 2))) (jump h2 n2))\n" + "    (block done ((ix i64)) (ret d))\n" + "    (block done2 ((iy i64)) (ret a))))\n")

# Unit self-test for Wasm32 2x128-bit SIMD128 legalization, `offset=16` fusion, fail-closed bad-exit, and f32 div/sqrt.
def xa_be_wasm_w256_selftest():
    infos = map_put(map_put(map_put(map_put({}, "rt_wasm_oob_trap", [0]), "__wasm_chk16", [1]), "__wasm_chk32", [2]), "__wasm_chk32_off", [3])
    mc = map_put(map_put({}, "nogc", {}), "fns", infos)
    pr = xa_air_parse_str(xa_be_wasm_w256_st_src())
    fn0 = (head(xa_air_mod_funcs(tail(pr))) if al_truthy(head(pr)) else None)
    fn1 = (None if (fn0 is None) else xa_be_wasm_w256_fn(fn0, mc))
    rec = (None if (fn1 is None) else head(xa_be_wasm_compile_fn(fn0, None, None, None, mc)))
    body = (None if (rec is None) else reverse(nth(4, rec)))
    has_ld16 = xa_be_wasm_bytes_has4_p(body, 253, 0, 4, 16)
    has_st16 = xa_be_wasm_bytes_has4_p(body, 253, 11, 4, 16)
    has_nloop = xa_be_wasm_bytes_has3_p(body, 12, 0, 11)
    bpr = xa_air_parse_str(xa_be_wasm_w256_bad_src())
    bfn0 = (head(xa_air_mod_funcs(tail(bpr))) if al_truthy(head(bpr)) else None)
    bfn1 = (None if (bfn0 is None) else xa_be_wasm_w256_fn(bfn0, mc))
    bad_ok = (
        al_bool((not (bfn1 is None))) and
        (
            al_bool((not al_truthy(xa_air_opt_lv_avx2_p(bfn1)))) and
            al_bool((xa_air_fn_blkidx(bfn1).get("h4") is None))
        )
    )
    dpr = xa_air_parse_str(xa_be_wasm_f32_divsqrt_src())
    dfn0 = (head(xa_air_mod_funcs(tail(dpr))) if al_truthy(head(dpr)) else None)
    drec = (None if (dfn0 is None) else head(xa_be_wasm_compile_fn(dfn0, None, None, None, mc)))
    dbody = (None if (drec is None) else reverse(nth(4, drec)))
    has_f32_sqrt = xa_be_wasm_bytes_has3_p(dbody, 253, 227, 1)
    has_f32_div = xa_be_wasm_bytes_has3_p(dbody, 253, 231, 1)
    ok = (
        (
            (
                (
                    (
                        ((has_f32_div if al_truthy(has_f32_sqrt) else None) if al_truthy(bad_ok) else None)
                        if al_truthy(has_nloop)
                        else None
                    )
                    if al_truthy(has_st16)
                    else None
                )
                if al_truthy(has_ld16)
                else None
            )
            if (not al_truthy(xa_air_opt_lv_avx2_p(fn1)))
            else None
        )
        if (not (fn1 is None))
        else None
    )
    if al_truthy(ok):
        return True
    else:
        raise RuntimeError(("wasm-w256 selftest: " + format_sexp(
    [
        sym("ld16"),
        has_ld16,
        sym("st16"),
        has_st16,
        sym("nloop"),
        has_nloop,
        sym("bad"),
        bad_ok,
        sym("f32-sqrt"),
        has_f32_sqrt,
        sym("f32-div"),
        has_f32_div
    ]
)))

# CLI entry point for `xa-be-wasm-w256-selftest` (`--call xa-be-wasm-w256-selftest-cli`).
# !caps: !io
def xa_be_wasm_w256_selftest_cli():
    xa_be_wasm_w256_selftest()
    print("[PASS] wasm32 2x128 SIMD128 legalization, offset=16 fusion, native loop, bad-exit & f32 div/sqrt")
    return 0

# Count SSA var uses in operand worklist `stk` into map `uc` (100% tail-recursive).
# local
def xa_be_wasm_gd_use_ops(stk, uc):
    if (not pairp(stk)):
        return uc
    else:
        x = head(stk)
        rem = tail(stk)
        if (not pairp(x)):
            return xa_be_wasm_gd_use_ops(rem, uc)
        elif al_eq(head(x), sym("var")):
            vn = nth(1, x)
            c = uc.get(vn)
            return xa_be_wasm_gd_use_ops(rem, map_put(uc, vn, (1 if (c is None) else al_wrap((c + 1)))))
        elif al_eq(head(x), sym("blk-ref")):
            return xa_be_wasm_gd_use_ops(cons(nth(2, x), rem), uc)
        elif symbolp(head(x)):
            return xa_be_wasm_gd_use_ops(cons(tail(x), rem), uc)
        else:
            return xa_be_wasm_gd_use_ops(cons(head(x), cons(tail(x), rem)), uc)

# Count SSA var uses across instructions `i..n-1` into map `uc`.
# local
def xa_be_wasm_gd_use_insts(insts, i, n, uc):
    if (i >= n):
        return uc
    else:
        return xa_be_wasm_gd_use_insts(insts, al_wrap((i + 1)), n, xa_be_wasm_gd_use_ops(xa_air_inst_args(xa_air_v_inst_at(insts, i)), uc))

# Count SSA var uses and build `bmap` (`blk-name -> blk`) across `blks[bi..nb-1]`.
def xa_be_wasm_gd_scan_blks(blks, bi, nb, bmap, uc):
    if (bi >= nb):
        return cons(bmap, uc)
    else:
        b = xa_air_v_blk_at(blks, bi)
        insts = xa_air_blk_insts(b)
        uc1 = xa_be_wasm_gd_use_insts(insts, 0, xa_air_v_ninsts(insts), uc)
        tm = xa_air_blk_term(b)
        uc2 = (uc1 if (tm is None) else xa_be_wasm_gd_use_ops(xa_air_term_args(tm), uc1))
        return xa_be_wasm_gd_scan_blks(blks, al_wrap((bi + 1)), nb, map_put(bmap, xa_air_blk_name(b), b), uc2)

# Return single destination var name of instruction `ins`, or nil.
def xa_be_wasm_gd_dst(ins):
    ds = xa_air_inst_dsts(ins)
    if (pairp(ds) and (tail(ds) is None)):
        return xa_air_v_dst_name(head(ds))
    else:
        return None

# True when `dm[dlbl]` is the canonical `"Runtime type error\n"` string.
# local
def xa_be_wasm_gd_is_rtype_err_p(dlbl, dm):
    e = (None if (dm is None) else dm.get(dlbl))
    return (pairp(e) and (al_equal(nth(0, e), "string") and al_equal(nth(1, e), "Runtime type error\n")))

# Return `(list v bv av cv K)` if `insts[ni-3..ni-1]` is `(l.val.bits v) / (l.and bv 7) / (l.eq av K)`, else nil.
def xa_be_wasm_gd_tag_tail(insts, ni):
    if (ni < 3):
        return None
    else:
        i0 = xa_air_v_inst_at(insts, al_wrap((ni - 3)))
        i1 = xa_air_v_inst_at(insts, al_wrap((ni - 2)))
        i2 = xa_air_v_inst_at(insts, al_wrap((ni - 1)))
        bv = xa_be_wasm_gd_dst(i0)
        av = xa_be_wasm_gd_dst(i1)
        cv = xa_be_wasm_gd_dst(i2)
        a0 = xa_air_inst_args(i0)
        a1 = xa_air_inst_args(i1)
        a2 = xa_air_inst_args(i2)
        if (al_truthy(bv) and
            al_truthy(av) and
            al_truthy(cv) and
            al_equal(str(xa_air_inst_op(i0)), "l.val.bits") and
            pairp(a0) and
            al_eq(xa_air_v_op_tag(head(a0)), sym("var")) and
            al_equal(str(xa_air_inst_op(i1)), "l.and") and
            al_num_eq(xa_list_len(a1), 2) and
            al_eq(xa_air_v_op_tag(nth(0, a1)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, a1)), bv) and
            al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(1, a1)), 7) and
            al_equal(str(xa_air_inst_op(i2)), "l.eq") and
            al_num_eq(xa_list_len(a2), 2) and
            al_eq(xa_air_v_op_tag(nth(0, a2)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, a2)), av) and
            al_eq(xa_air_v_op_tag(nth(1, a2)), sym("imm-i"))):
            return [xa_air_v_op_arg1(head(a0)), bv, av, cv, xa_air_v_op_arg1(nth(1, a2))]
        else:
            return None

# Return `imm-data` label if `eb` is a 0-param non-handler block doing `h.const (imm-data K)` + `trap user_str`, else nil.
# local
def xa_be_wasm_gd_err_str(eb):
    if ((eb is None) or
        pairp(xa_air_blk_params(eb)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(eb), "handler"))):
        return None
    else:
        is_ = xa_air_blk_insts(eb)
        tm = xa_air_blk_term(eb)
        if (al_num_eq(xa_air_v_ninsts(is_), 1) and
            (not (tm is None)) and
            al_equal(str(xa_air_term_op(tm)), "trap")):
            i0 = xa_air_v_inst_at(is_, 0)
            dn = xa_be_wasm_gd_dst(i0)
            a0 = xa_air_inst_args(i0)
            ta = xa_air_term_args(tm)
            if (al_truthy(dn) and
                al_equal(str(xa_air_inst_op(i0)), "h.const") and
                pairp(a0) and
                al_eq(xa_air_v_op_tag(head(a0)), sym("imm-data")) and
                al_num_eq(xa_list_len(ta), 2) and
                al_equal(str(xa_air_v_op_arg1(nth(0, ta))), "user_str") and
                al_eq(xa_air_v_op_tag(nth(1, ta)), sym("var")) and
                al_equal(xa_air_v_op_arg1(nth(1, ta)), dn)):
                return xa_air_v_op_arg1(head(a0))
            else:
                return None
        else:
            return None

# True when `blk` is a 0-param non-handler block with 0 instructions whose terminator is `(jump (blk-ref tgt nil))`.
# local
def xa_be_wasm_gd_jump_only_p(blk, tgt):
    return (
        (
            (
                (
                    (
                        lambda tm:
                            (
                                lambda ta:
                                    (
                                        al_bool(al_num_eq(xa_list_len(ta), 1)) and
                                        (
                                            al_eq(head(head(ta)), sym("blk-ref")) and
                                            (al_equal(nth(1, head(ta)), tgt) and al_bool((nth(2, head(ta)) is None)))
                                        )
                                    )
                            )((
                                    xa_air_term_args(tm)
                                    if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "jump"))
                                    else None
                                ))
                    )(xa_air_blk_term(blk))
                    if al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(blk)), 0)
                    else None
                )
                if (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")))
                else None
            )
            if (xa_air_blk_params(blk) is None)
            else None
        )
        if (not (blk is None))
        else None
    )

# Return `b_len_name` if `b_sub` is the exact `sub == 104` guard for `v` -> `err` (accepting `-O2` direct collapse,
# `-O1` post-CFG-collapse `b_s152 -> (jump err)`, or legacy `b_s120 -> b_s152` chains), else nil.
# local
def xa_be_wasm_gd_match_sub104(b_sub, v, err, bmap, uc):
    if ((b_sub is None) or
        pairp(xa_air_blk_params(b_sub)) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b_sub)), 3))):
        return None
    else:
        is_ = xa_air_blk_insts(b_sub)
        tm = xa_air_blk_term(b_sub)
        i0 = xa_air_v_inst_at(is_, 0)
        i1 = xa_air_v_inst_at(is_, 1)
        i2 = xa_air_v_inst_at(is_, 2)
        hv = xa_be_wasm_gd_dst(i0)
        sv = xa_be_wasm_gd_dst(i1)
        c1 = xa_be_wasm_gd_dst(i2)
        a0 = xa_air_inst_args(i0)
        a1 = xa_air_inst_args(i1)
        a2 = xa_air_inst_args(i2)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        svu = (0 if (sv is None) else uc.get(sv))
        if (al_truthy(hv) and
            al_truthy(sv) and
            al_truthy(c1) and
            al_equal(uc.get(hv), 1) and
            al_equal(uc.get(c1), 1) and
            al_equal(str(xa_air_inst_op(i0)), "l.load") and
            al_num_eq(xa_list_len(a0), 3) and
            al_equal(xa_air_v_op_arg1(nth(0, a0)), "i64") and
            al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(1, a0)), v) and
            al_equal(xa_air_v_op_arg1(nth(2, a0)), -5) and
            al_equal(str(xa_air_inst_op(i1)), "l.and") and
            al_equal(xa_air_v_op_arg1(nth(0, a1)), hv) and
            al_equal(xa_air_v_op_arg1(nth(1, a1)), 248) and
            al_equal(str(xa_air_inst_op(i2)), "l.eq") and
            al_equal(xa_air_v_op_arg1(nth(0, a2)), sv) and
            al_equal(xa_air_v_op_arg1(nth(1, a2)), 104) and
            al_num_eq(xa_list_len(ta), 3) and
            al_equal(xa_air_v_op_arg1(nth(0, ta)), c1) and
            (nth(2, nth(1, ta)) is None) and
            (nth(2, nth(2, ta)) is None)):
            ok_nm = nth(1, nth(1, ta))
            f1 = nth(1, nth(2, ta))
            if (al_equal(svu, 1) and
                (al_equal(f1, err) or al_truthy(xa_be_wasm_gd_jump_only_p(bmap.get(f1), err)))):
                return ok_nm
            elif (al_equal(svu, 2) or al_equal(svu, 3)):
                b120 = bmap.get(f1)
                if ((not (b120 is None)) and
                    (xa_air_blk_params(b120) is None) and
                    al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b120)), 1) and
                    al_equal(str(xa_air_term_op(xa_air_blk_term(b120))), "br")):
                    j0 = xa_air_v_inst_at(xa_air_blk_insts(b120), 0)
                    c2 = xa_be_wasm_gd_dst(j0)
                    ja = xa_air_inst_args(j0)
                    jta = xa_air_term_args(xa_air_blk_term(b120))
                    f2 = (
                        nth(1, nth(2, jta))
                        if (al_truthy(c2) and
                            al_equal(uc.get(c2), 1) and
                            al_equal(str(xa_air_inst_op(j0)), "l.eq") and
                            al_equal(xa_air_v_op_arg1(nth(0, ja)), sv) and
                            al_equal(xa_air_v_op_arg1(nth(1, ja)), 120) and
                            al_num_eq(xa_list_len(jta), 3) and
                            al_equal(xa_air_v_op_arg1(nth(0, jta)), c2) and
                            al_equal(nth(1, nth(1, jta)), err) and
                            (nth(2, nth(1, jta)) is None) and
                            (nth(2, nth(2, jta)) is None))
                        else None
                    )
                    if (f2 is None):
                        return None
                    elif al_equal(svu, 2):
                        if (al_equal(f2, err) or al_truthy(xa_be_wasm_gd_jump_only_p(bmap.get(f2), err))):
                            return ok_nm
                        else:
                            return None
                    else:
                        b152 = bmap.get(f2)
                        if ((not (b152 is None)) and
                            (xa_air_blk_params(b152) is None) and
                            al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b152)), 1) and
                            al_equal(str(xa_air_term_op(xa_air_blk_term(b152))), "br")):
                            k0 = xa_air_v_inst_at(xa_air_blk_insts(b152), 0)
                            c3 = xa_be_wasm_gd_dst(k0)
                            ka = xa_air_inst_args(k0)
                            kta = xa_air_term_args(xa_air_blk_term(b152))
                            if (al_truthy(c3) and
                                al_equal(uc.get(c3), 1) and
                                al_equal(str(xa_air_inst_op(k0)), "l.eq") and
                                al_equal(xa_air_v_op_arg1(nth(0, ka)), sv) and
                                al_equal(xa_air_v_op_arg1(nth(1, ka)), 152) and
                                al_num_eq(xa_list_len(kta), 3) and
                                al_equal(xa_air_v_op_arg1(nth(0, kta)), c3) and
                                al_equal(nth(1, nth(1, kta)), err) and
                                al_equal(nth(1, nth(2, kta)), err)):
                                return ok_nm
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

# Match struct guard tail `(b_len -> b_tag -> ok)` for `v` and `err` (supporting both `l.shl 3 + l.eq` and `-O2`
# strength-reduced unshifted `l.eq`); return `(list len_fx sym ok)` or nil.
# local
def xa_be_wasm_gd_match_struct(b_len, v, err, bmap, uc):
    ni = (
        -1
        if ((b_len is None) or pairp(xa_air_blk_params(b_len)))
        else xa_air_v_ninsts(xa_air_blk_insts(b_len))
    )
    if ((not al_num_eq(ni, 3)) and (not al_num_eq(ni, 2))):
        return None
    else:
        is_ = xa_air_blk_insts(b_len)
        tm = xa_air_blk_term(b_len)
        i0 = xa_air_v_inst_at(is_, 0)
        a0 = xa_air_inst_args(i0)
        lv = xa_be_wasm_gd_dst(i0)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        len_fx = (
            (
                (
                    lambda i1:
                        (
                            lambda i2:
                                (
                                    lambda lfx:
                                        (
                                            lambda cl:
                                                (
                                                    lambda a1:
                                                        (
                                                            lambda a2:
                                                                (
                                                                    xa_air_v_op_arg1(nth(1, a2))
                                                                    if (al_truthy(lfx) and
                                                                        al_truthy(cl) and
                                                                        al_equal(uc.get(lfx), 1) and
                                                                        al_equal(uc.get(cl), 1) and
                                                                        al_equal(str(xa_air_inst_op(i1)), "l.shl") and
                                                                        al_equal(xa_air_v_op_arg1(nth(0, a1)), lv) and
                                                                        al_equal(xa_air_v_op_arg1(nth(1, a1)), 3) and
                                                                        al_equal(str(xa_air_inst_op(i2)), "l.eq") and
                                                                        al_equal(xa_air_v_op_arg1(nth(0, a2)), lfx) and
                                                                        al_eq(xa_air_v_op_tag(nth(1, a2)), sym("imm-i")) and
                                                                        al_equal(xa_air_v_op_arg1(nth(0, ta)), cl))
                                                                    else None
                                                                )
                                                        )(xa_air_inst_args(i2))
                                                )(xa_air_inst_args(i1))
                                        )(xa_be_wasm_gd_dst(i2))
                                )(xa_be_wasm_gd_dst(i1))
                        )(xa_air_v_inst_at(is_, 2))
                )(xa_air_v_inst_at(is_, 1))
                if al_num_eq(ni, 3)
                else (
                    lambda i1:
                        (
                            lambda cl:
                                (
                                    lambda a1:
                                        (
                                            lambda rl:
                                                (
                                                    al_wrap((rl << 3))
                                                    if (al_truthy(cl) and
                                                        al_equal(uc.get(cl), 1) and
                                                        al_equal(str(xa_air_inst_op(i1)), "l.eq") and
                                                        al_equal(xa_air_v_op_arg1(nth(0, a1)), lv) and
                                                        al_eq(xa_air_v_op_tag(nth(1, a1)), sym("imm-i")) and
                                                        numberp(rl) and
                                                        (rl >= 0) and
                                                        (rl < 1048576) and
                                                        al_equal(xa_air_v_op_arg1(nth(0, ta)), cl))
                                                    else None
                                                )
                                        )((xa_air_v_op_arg1(nth(1, a1)) if al_num_eq(xa_list_len(a1), 2) else None))
                                )(xa_air_inst_args(i1))
                        )(xa_be_wasm_gd_dst(i1))
                )(xa_air_v_inst_at(is_, 1))
            )
            if (al_truthy(lv) and
                al_equal(uc.get(lv), 1) and
                al_equal(str(xa_air_inst_op(i0)), "l.load") and
                al_equal(xa_air_v_op_arg1(nth(0, a0)), "i64") and
                al_equal(xa_air_v_op_arg1(nth(1, a0)), v) and
                al_equal(xa_air_v_op_arg1(nth(2, a0)), 3) and
                al_num_eq(xa_list_len(ta), 3) and
                (nth(2, nth(1, ta)) is None) and
                al_equal(nth(1, nth(2, ta)), err))
            else None
        )
        if (not (len_fx is None)):
            bt = bmap.get(nth(1, nth(1, ta)))
            if ((not (bt is None)) and
                (xa_air_blk_params(bt) is None) and
                al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(bt)), 5) and
                al_equal(str(xa_air_term_op(xa_air_blk_term(bt))), "br")):
                tis = xa_air_blk_insts(bt)
                tta = xa_air_term_args(xa_air_blk_term(bt))
                t0 = xa_air_v_inst_at(tis, 0)
                t1 = xa_air_v_inst_at(tis, 1)
                t2 = xa_air_v_inst_at(tis, 2)
                t3 = xa_air_v_inst_at(tis, 3)
                t4 = xa_air_v_inst_at(tis, 4)
                tv = xa_be_wasm_gd_dst(t0)
                sv = xa_be_wasm_gd_dst(t1)
                tb = xa_be_wasm_gd_dst(t2)
                sb = xa_be_wasm_gd_dst(t3)
                ct = xa_be_wasm_gd_dst(t4)
                if (al_truthy(tv) and
                    al_truthy(sv) and
                    al_truthy(tb) and
                    al_truthy(sb) and
                    al_truthy(ct) and
                    al_equal(uc.get(tv), 1) and
                    al_equal(uc.get(sv), 1) and
                    al_equal(uc.get(tb), 1) and
                    al_equal(uc.get(sb), 1) and
                    al_equal(uc.get(ct), 1) and
                    al_equal(str(xa_air_inst_op(t0)), "l.load") and
                    al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(t0))), "val") and
                    al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(t0))), v) and
                    al_equal(xa_air_v_op_arg1(nth(2, xa_air_inst_args(t0))), 11) and
                    al_equal(str(xa_air_inst_op(t1)), "h.const") and
                    al_eq(xa_air_v_op_tag(head(xa_air_inst_args(t1))), sym("imm-sym")) and
                    al_equal(str(xa_air_inst_op(t2)), "l.val.bits") and
                    al_equal(xa_air_v_op_arg1(head(xa_air_inst_args(t2))), tv) and
                    al_equal(str(xa_air_inst_op(t3)), "l.val.bits") and
                    al_equal(xa_air_v_op_arg1(head(xa_air_inst_args(t3))), sv) and
                    al_equal(str(xa_air_inst_op(t4)), "l.eq") and
                    al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(t4))), tb) and
                    al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(t4))), sb) and
                    al_num_eq(xa_list_len(tta), 3) and
                    al_equal(xa_air_v_op_arg1(nth(0, tta)), ct) and
                    (nth(2, nth(1, tta)) is None) and
                    al_equal(nth(1, nth(2, tta)), err)):
                    return [len_fx, xa_air_v_op_arg1(head(xa_air_inst_args(t1))), nth(1, nth(1, tta))]
                else:
                    return None
            else:
                return None
        else:
            return None

# Verify ADT slow BigInt range check blocks (`b_big -> b_j -> b_a13 -> {b12,b_ge} -> b14 -> {b15,b_lt}`) only
# compare against `(lo_w, hi_w)` with no side effects; since normalized tag-6 BigInts are always outside `[-2^60, 2^60)`,
# the tag-6 path is provably unreachable for fixnum bounds `0 <= lo <= hi < 2^60`, preserving exact parity with `rt_wasm_chk_adt`.
# local
def xa_be_wasm_gd_adt_slow_ok_p(b_big, b_j, ta, lo_w, hi_w, ok, err, bmap):
    if ((b_big is None) or
        (b_j is None) or
        pairp(xa_air_blk_params(b_big)) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b_big)), 1)) or
        (not al_num_eq(xa_list_len(xa_air_blk_params(b_j)), 1)) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b_j)), 0))):
        return None
    else:
        j0 = xa_air_v_inst_at(xa_air_blk_insts(b_big), 0)
        tm1 = xa_air_blk_term(b_big)
        tm2 = xa_air_blk_term(b_j)
        j0d = xa_be_wasm_gd_dst(j0)
        tm1_op = ("" if (tm1 is None) else str(xa_air_term_op(tm1)))
        tm2_ok = (
            al_bool((not (tm2 is None))) and
            (
                al_equal(str(xa_air_term_op(tm2)), "br") and
                al_equal(nth(1, nth(2, xa_air_term_args(tm2))), err)
            )
        )
        a13_nm = (nth(1, nth(1, xa_air_term_args(tm2))) if al_truthy(tm2_ok) else None)
        tm1_ok = (
            al_equal(tm1_op, "jump") or
            (
                al_equal(tm1_op, "br") and
                (
                    al_bool((not (j0d is None))) and
                    (
                        al_equal(xa_air_v_op_arg1(nth(0, xa_air_term_args(tm1))), j0d) and
                        (
                            al_equal(nth(1, nth(1, xa_air_term_args(tm1))), a13_nm) and
                            al_equal(nth(1, nth(2, xa_air_term_args(tm1))), err)
                        )
                    )
                )
            )
        )
        b_a13 = (
            bmap.get(a13_nm)
            if (al_truthy(tm1_ok) and
                al_truthy(tm2_ok) and
                al_equal(str(xa_air_inst_op(j0)), "l.eq") and
                al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(j0))), ta) and
                al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(j0))), 6))
            else None
        )
        if ((not (b_a13 is None)) and
            (xa_air_blk_params(b_a13) is None) and
            al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b_a13)), 1)):
            k0 = xa_air_v_inst_at(xa_air_blk_insts(b_a13), 0)
            tm3 = xa_air_blk_term(b_a13)
            return (
                (
                    (
                        (
                            (
                                lambda b12:
                                    (
                                        lambda bge:
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    lambda b14:
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                lambda b15:
                                                                                                                                    (
                                                                                                                                        lambda blt:
                                                                                                                                            (
                                                                                                                                                al_bool((not (b15 is None))) and
                                                                                                                                                (
                                                                                                                                                    al_bool((not (blt is None))) and
                                                                                                                                                    (
                                                                                                                                                        al_bool(al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b15)), 1)) and
                                                                                                                                                        (
                                                                                                                                                            al_equal(str(xa_air_inst_op(xa_air_v_inst_at(xa_air_blk_insts(b15), 0))), "l.lt") and
                                                                                                                                                            (
                                                                                                                                                                al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(xa_air_v_inst_at(xa_air_blk_insts(b15), 0)))), hi_w) and
                                                                                                                                                                (
                                                                                                                                                                    al_equal(str(xa_air_term_op(xa_air_blk_term(b15))), "br") and
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(nth(1, nth(1, xa_air_term_args(xa_air_blk_term(b15)))), ok) and
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(nth(1, nth(2, xa_air_term_args(xa_air_blk_term(b15)))), err) and
                                                                                                                                                                            (
                                                                                                                                                                                al_bool(al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(blt)), 3)) and
                                                                                                                                                                                (
                                                                                                                                                                                    al_equal(str(xa_air_inst_op(xa_air_v_inst_at(xa_air_blk_insts(blt), 0))), "call.rt") and
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(xa_air_v_op_arg1(head(xa_air_inst_args(xa_air_v_inst_at(xa_air_blk_insts(blt), 0)))), "rt_b_lt") and
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(str(xa_air_term_op(xa_air_blk_term(blt))), "br") and
                                                                                                                                                                                            (
                                                                                                                                                                                                al_equal(nth(1, nth(1, xa_air_term_args(xa_air_blk_term(blt)))), ok) and
                                                                                                                                                                                                al_equal(nth(1, nth(2, xa_air_term_args(xa_air_blk_term(blt)))), err)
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
                                                                                                                                    )(bmap.get(nth(1, nth(2, xa_air_term_args(xa_air_blk_term(b14))))))
                                                                                                                            )(bmap.get(nth(1, nth(1, xa_air_term_args(xa_air_blk_term(b14))))))
                                                                                                                            if al_equal(str(xa_air_term_op(xa_air_blk_term(b14))), "br")
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_equal(xa_air_v_op_arg1(head(xa_air_inst_args(xa_air_v_inst_at(xa_air_blk_insts(b14), 0)))), (hi_w >> 3))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_equal(str(xa_air_inst_op(xa_air_v_inst_at(xa_air_blk_insts(b14), 0))), "h.const")
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b14)), 4)
                                                                                                                else None
                                                                                                            )
                                                                                                            if (not (b14 is None))
                                                                                                            else None
                                                                                                        )
                                                                                                )(bmap.get(nth(1, nth(1, xa_air_term_args(xa_air_blk_term(b12))))))
                                                                                                if al_equal(nth(1, nth(2, xa_air_term_args(xa_air_blk_term(bge)))), err)
                                                                                                else None
                                                                                            )
                                                                                            if al_equal(nth(1, nth(1, xa_air_term_args(xa_air_blk_term(bge)))), nth(1, nth(1, xa_air_term_args(xa_air_blk_term(b12)))))
                                                                                            else None
                                                                                        )
                                                                                        if al_equal(str(xa_air_term_op(xa_air_blk_term(bge))), "br")
                                                                                        else None
                                                                                    )
                                                                                    if al_equal(xa_air_v_op_arg1(head(xa_air_inst_args(xa_air_v_inst_at(xa_air_blk_insts(bge), 0)))), "rt_b_ge")
                                                                                    else None
                                                                                )
                                                                                if al_equal(str(xa_air_inst_op(xa_air_v_inst_at(xa_air_blk_insts(bge), 0))), "call.rt")
                                                                                else None
                                                                            )
                                                                            if al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(bge)), 3)
                                                                            else None
                                                                        )
                                                                        if al_equal(nth(1, nth(2, xa_air_term_args(xa_air_blk_term(b12)))), err)
                                                                        else None
                                                                    )
                                                                    if al_equal(str(xa_air_term_op(xa_air_blk_term(b12))), "br")
                                                                    else None
                                                                )
                                                                if al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(xa_air_v_inst_at(xa_air_blk_insts(b12), 0)))), lo_w)
                                                                else None
                                                            )
                                                            if al_equal(str(xa_air_inst_op(xa_air_v_inst_at(xa_air_blk_insts(b12), 0))), "l.ge")
                                                            else None
                                                        )
                                                        if al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b12)), 1)
                                                        else None
                                                    )
                                                    if (not (bge is None))
                                                    else None
                                                )
                                                if (not (b12 is None))
                                                else None
                                            )
                                    )(bmap.get(nth(1, nth(2, xa_air_term_args(tm3)))))
                            )(bmap.get(nth(1, nth(1, xa_air_term_args(tm3)))))
                            if al_equal(str(xa_air_term_op(tm3)), "br")
                            else None
                        )
                        if al_equal(xa_air_v_op_arg1(head(xa_air_inst_args(k0))), (lo_w >> 3))
                        else None
                    )
                    if al_eq(xa_air_v_op_tag(head(xa_air_inst_args(k0))), sym("imm-i"))
                    else None
                )
                if al_equal(str(xa_air_inst_op(k0)), "h.const")
                else None
            )
        else:
            return None

# Match ADT guard tail `(b_len -> b_t0 -> b_lo -> b_hi -> ok)` for `v` and `err` (supporting `-O1` `l.ge lfx 8`
# and `-O2` strength-reduced `l.ge lv 1` with or without live `lfx`); return `(list lfx-or-nil lo_w hi_w ok)` or nil.
# local
def xa_be_wasm_gd_match_adt(b_len, v, err, bmap, uc):
    ni = (
        -1
        if ((b_len is None) or pairp(xa_air_blk_params(b_len)))
        else xa_air_v_ninsts(xa_air_blk_insts(b_len))
    )
    if ((not al_num_eq(ni, 3)) and (not al_num_eq(ni, 2))):
        return None
    else:
        is_ = xa_air_blk_insts(b_len)
        tm = xa_air_blk_term(b_len)
        i0 = xa_air_v_inst_at(is_, 0)
        a0 = xa_air_inst_args(i0)
        lv = xa_be_wasm_gd_dst(i0)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        len_ok = (
            (
                al_equal(str(xa_air_inst_op(i0)), "l.load") and
                (
                    al_equal(xa_air_v_op_arg1(nth(0, a0)), "i64") and
                    (
                        al_equal(xa_air_v_op_arg1(nth(1, a0)), v) and
                        (
                            al_equal(xa_air_v_op_arg1(nth(2, a0)), 3) and
                            (
                                al_bool(al_num_eq(xa_list_len(ta), 3)) and
                                (al_bool((nth(2, nth(1, ta)) is None)) and al_equal(nth(1, nth(2, ta)), err))
                            )
                        )
                    )
                )
            )
            if al_truthy(lv)
            else None
        )
        lfx_res = (None if (not al_truthy(len_ok)) else ((
            lambda i1:
                (
                    lambda i2:
                        (
                            lambda lfx:
                                (
                                    lambda cl:
                                        (
                                            lambda a1:
                                                (
                                                    lambda a2:
                                                        (
                                                            cons(True, lfx)
                                                            if (al_truthy(lfx) and
                                                                al_truthy(cl) and
                                                                al_equal(uc.get(cl), 1) and
                                                                al_equal(str(xa_air_inst_op(i1)), "l.shl") and
                                                                al_equal(xa_air_v_op_arg1(nth(0, a1)), lv) and
                                                                al_equal(xa_air_v_op_arg1(nth(1, a1)), 3) and
                                                                al_equal(str(xa_air_inst_op(i2)), "l.ge") and
                                                                al_equal(xa_air_v_op_arg1(nth(0, ta)), cl) and
                                                                ((al_equal(uc.get(lv), 1) and
                                                                        al_equal(xa_air_v_op_arg1(nth(0, a2)), lfx) and
                                                                        al_equal(xa_air_v_op_arg1(nth(1, a2)), 8)) or
                                                                    (al_equal(uc.get(lv), 2) and
                                                                        al_equal(xa_air_v_op_arg1(nth(0, a2)), lv) and
                                                                        al_equal(xa_air_v_op_arg1(nth(1, a2)), 1))))
                                                            else None
                                                        )
                                                )(xa_air_inst_args(i2))
                                        )(xa_air_inst_args(i1))
                                )(xa_be_wasm_gd_dst(i2))
                        )(xa_be_wasm_gd_dst(i1))
                )(xa_air_v_inst_at(is_, 2))
        )(xa_air_v_inst_at(is_, 1)) if al_num_eq(ni, 3) else (
            lambda i1:
                (
                    lambda cl:
                        (
                            lambda a1:
                                (
                                    cons(True, None)
                                    if (al_truthy(cl) and
                                        al_equal(uc.get(lv), 1) and
                                        al_equal(uc.get(cl), 1) and
                                        al_equal(str(xa_air_inst_op(i1)), "l.ge") and
                                        al_equal(xa_air_v_op_arg1(nth(0, a1)), lv) and
                                        al_equal(xa_air_v_op_arg1(nth(1, a1)), 1) and
                                        al_equal(xa_air_v_op_arg1(nth(0, ta)), cl))
                                    else None
                                )
                        )(xa_air_inst_args(i1))
                )(xa_be_wasm_gd_dst(i1))
        )(xa_air_v_inst_at(is_, 1))))
        if (not (lfx_res is None)):
            lfx = tail(lfx_res)
            bt0 = bmap.get(nth(1, nth(1, ta)))
            if ((not (bt0 is None)) and
                (xa_air_blk_params(bt0) is None) and
                al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(bt0)), 4) and
                al_equal(str(xa_air_term_op(xa_air_blk_term(bt0))), "br")):
                tis = xa_air_blk_insts(bt0)
                tta = xa_air_term_args(xa_air_blk_term(bt0))
                t0 = xa_air_v_inst_at(tis, 0)
                t1 = xa_air_v_inst_at(tis, 1)
                t2 = xa_air_v_inst_at(tis, 2)
                t3 = xa_air_v_inst_at(tis, 3)
                tv = xa_be_wasm_gd_dst(t0)
                tb = xa_be_wasm_gd_dst(t1)
                ta_v = xa_be_wasm_gd_dst(t2)
                ct0 = xa_be_wasm_gd_dst(t3)
                blo = (
                    bmap.get(nth(1, nth(1, tta)))
                    if (al_truthy(tv) and
                        al_truthy(tb) and
                        al_truthy(ta_v) and
                        al_truthy(ct0) and
                        al_equal(uc.get(tv), 4) and
                        al_equal(uc.get(tb), 4) and
                        al_equal(uc.get(ta_v), 2) and
                        al_equal(uc.get(ct0), 4) and
                        al_equal(str(xa_air_inst_op(t0)), "l.load") and
                        al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(t0))), "val") and
                        al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(t0))), v) and
                        al_equal(xa_air_v_op_arg1(nth(2, xa_air_inst_args(t0))), 11) and
                        al_equal(str(xa_air_inst_op(t1)), "l.val.bits") and
                        al_equal(xa_air_v_op_arg1(head(xa_air_inst_args(t1))), tv) and
                        al_equal(str(xa_air_inst_op(t2)), "l.and") and
                        al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(t2))), tb) and
                        al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(t2))), 7) and
                        al_equal(str(xa_air_inst_op(t3)), "l.eq") and
                        al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(t3))), ta_v) and
                        al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(t3))), 0) and
                        al_equal(xa_air_v_op_arg1(nth(0, tta)), ct0))
                    else None
                )
                if ((not (blo is None)) and
                    (xa_air_blk_params(blo) is None) and
                    al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(blo)), 1) and
                    al_equal(str(xa_air_term_op(xa_air_blk_term(blo))), "br")):
                    lo0 = xa_air_v_inst_at(xa_air_blk_insts(blo), 0)
                    clo = xa_be_wasm_gd_dst(lo0)
                    lota = xa_air_term_args(xa_air_blk_term(blo))
                    lo_w = xa_air_v_op_arg1(nth(1, xa_air_inst_args(lo0)))
                    bhi = (
                        bmap.get(nth(1, nth(1, lota)))
                        if (al_truthy(clo) and
                            al_equal(uc.get(clo), 1) and
                            al_equal(str(xa_air_inst_op(lo0)), "l.ge") and
                            al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(lo0))), tb) and
                            al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(lo0))), sym("imm-i")) and
                            numberp(lo_w) and
                            (lo_w >= 0) and
                            al_num_eq((lo_w & 7), 0) and
                            al_equal(xa_air_v_op_arg1(nth(0, lota)), clo))
                        else None
                    )
                    if ((not (bhi is None)) and
                        (xa_air_blk_params(bhi) is None) and
                        al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(bhi)), 1) and
                        al_equal(str(xa_air_term_op(xa_air_blk_term(bhi))), "br")):
                        hi0 = xa_air_v_inst_at(xa_air_blk_insts(bhi), 0)
                        chi = xa_be_wasm_gd_dst(hi0)
                        hita = xa_air_term_args(xa_air_blk_term(bhi))
                        hi_w = xa_air_v_op_arg1(nth(1, xa_air_inst_args(hi0)))
                        ok = nth(1, nth(1, hita))
                        bj_nm = nth(1, nth(2, hita))
                        if (al_truthy(chi) and
                            al_equal(uc.get(chi), 1) and
                            al_equal(str(xa_air_inst_op(hi0)), "l.lt") and
                            al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(hi0))), tb) and
                            al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(hi0))), sym("imm-i")) and
                            numberp(hi_w) and
                            (hi_w >= lo_w) and
                            al_num_eq((hi_w & 7), 0) and
                            al_equal(xa_air_v_op_arg1(nth(0, hita)), chi) and
                            (nth(2, nth(1, hita)) is None) and
                            al_equal(bj_nm, nth(1, nth(2, lota))) and
                            al_truthy(xa_be_wasm_gd_adt_slow_ok_p(bmap.get(nth(1, nth(2, tta))), bmap.get(bj_nm), ta_v, lo_w, hi_w, ok, err, bmap))):
                            return [lfx, lo_w, hi_w, ok]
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

# Copy `insts[0..end-1]` into a reversed list `acc`.
def xa_be_wasm_gd_prefix_rev(insts, i, end, acc):
    if (i >= end):
        return acc
    else:
        return xa_be_wasm_gd_prefix_rev(insts, al_wrap((i + 1)), end, cons(xa_air_v_inst_at(insts, i), acc))

# Keep any of the last 3 tag-tail instructions (`bv`, `av`, `cv`) whose SSA def has external uses, preserving backward dependency closure.
def xa_be_wasm_gd_keep_tail(insts, ni, bv, av, cv, uc, acc):
    kcv = al_bool(((lambda c: (0 if (c is None) else c))(uc.get(cv)) > 1))
    kav = (kcv if al_truthy(kcv) else al_bool(((lambda c: (0 if (c is None) else c))(uc.get(av)) > 1)))
    kbv = (kav if al_truthy(kav) else al_bool(((lambda c: (0 if (c is None) else c))(uc.get(bv)) > 1)))
    a0 = (cons(xa_air_v_inst_at(insts, al_wrap((ni - 3))), acc) if al_truthy(kbv) else acc)
    a1 = (cons(xa_air_v_inst_at(insts, al_wrap((ni - 2))), a0) if al_truthy(kav) else a0)
    if al_truthy(kcv):
        return cons(xa_air_v_inst_at(insts, al_wrap((ni - 1))), a1)
    else:
        return a1

# Match `k` consecutive `(l.store (type val) p (off) (var v_j))` starting at `insts[idx]` with offsets `off, off+8, ...`.
# Returns `(cons vals-list t)` on match, else nil.
# local
def xa_be_wasm_gd_match_vstores(insts, idx, k, p, off, acc):
    if (k <= 0):
        return reverse(acc)
    else:
        ins = xa_air_v_inst_at(insts, idx)
        args = xa_air_inst_args(ins)
        if (al_equal(str(xa_air_inst_op(ins)), "l.store") and
            al_num_eq(xa_list_len(args), 4) and
            al_equal(xa_air_v_op_arg1(nth(0, args)), "val") and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(1, args)), p) and
            al_eq(xa_air_v_op_tag(nth(2, args)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(2, args)), off) and
            al_eq(xa_air_v_op_tag(nth(3, args)), sym("var"))):
            return xa_be_wasm_gd_match_vstores(insts, al_wrap((idx + 1)), al_wrap((k - 1)), p, al_wrap((off + 8)), cons(nth(3, args), acc))
        else:
            return None

# Return runtime helper name for fixed-size plain vector allocation `k` (`1..8`).
# local
def xa_be_wasm_gd_vec_rt_name(k):
    if al_num_eq(k, 1):
        return "rt_alloc_vec1_wasm"
    elif al_num_eq(k, 2):
        return "rt_alloc_vec2_wasm"
    elif al_num_eq(k, 3):
        return "rt_alloc_vec3_wasm"
    elif al_num_eq(k, 4):
        return "rt_alloc_vec4_wasm"
    elif al_num_eq(k, 5):
        return "rt_alloc_vec5_wasm"
    elif al_num_eq(k, 6):
        return "rt_alloc_vec6_wasm"
    elif al_num_eq(k, 7):
        return "rt_alloc_vec7_wasm"
    else:
        return "rt_alloc_vec8_wasm"

# Outline inline `cons` and 1..8-slot `vec` allocations in `insts[i..n-1]` into `rt_b_cons` / `rt_alloc_vec{1..8}_wasm`.
# local
def xa_be_wasm_gd_alloc_insts(insts, i, n, uc, acc):
    if (i >= n):
        return xa_air_list_to_vec(reverse(acc))
    else:
        i0 = xa_air_v_inst_at(insts, i)
        op0 = str(xa_air_inst_op(i0))
        p = (xa_be_wasm_gd_dst(i0) if al_equal(op0, "l.alloc") else None)
        a0 = (None if (p is None) else xa_air_inst_args(i0))
        sz = (
            xa_air_v_op_arg1(nth(0, a0))
            if (al_num_eq(xa_list_len(a0), 2) and
                al_eq(xa_air_v_op_tag(nth(0, a0)), sym("imm-i")) and
                al_eq(xa_air_v_op_tag(nth(1, a0)), sym("imm-i")))
            else -1
        )
        hdr = (xa_air_v_op_arg1(nth(1, a0)) if (sz >= 0) else -1)
        if (al_num_eq(sz, 24) and
            al_num_eq(hdr, 6152) and
            (al_wrap((i + 4)) <= n) and
            al_equal(uc.get(p), 3)):
            vs = xa_be_wasm_gd_match_vstores(insts, al_wrap((i + 1)), 2, p, 8, None)
            it = xa_air_v_inst_at(insts, al_wrap((i + 3)))
            ta = xa_air_inst_args(it)
            if ((not (vs is None)) and
                al_equal(str(xa_air_inst_op(it)), "l.tag") and
                al_num_eq(xa_list_len(ta), 2) and
                al_equal(xa_air_v_op_arg1(nth(0, ta)), p) and
                al_equal(xa_air_v_op_arg1(nth(1, ta)), 1)):
                return xa_be_wasm_gd_alloc_insts(insts, al_wrap((i + 4)), n, uc, cons(
                    xa_air_mk_inst(
                        xa_air_inst_dsts(it),
                        "call.rt",
                        cons([sym("imm-sym"), "rt_b_cons"], vs),
                        xa_air_inst_facts(it),
                        xa_air_inst_src(it),
                        xa_air_inst_attrs(it)
                    ),
                    acc
                ))
            else:
                return xa_be_wasm_gd_alloc_insts(insts, al_wrap((i + 1)), n, uc, cons(i0, acc))
        elif ((sz >= 24) and
            (sz <= 80) and
            al_num_eq((sz & 7), 0) and
            al_num_eq(hdr, (al_wrap((sz << 8)) | 104))):
            k = (al_wrap((sz - 16)) >> 3)
            end = al_wrap((i + al_wrap((k + 3))))
            if ((end <= n) and al_equal(uc.get(p), al_wrap((k + 2)))):
                i1 = xa_air_v_inst_at(insts, al_wrap((i + 1)))
                a1 = xa_air_inst_args(i1)
                vs = (
                    xa_be_wasm_gd_match_vstores(insts, al_wrap((i + 2)), k, p, 16, None)
                    if (al_equal(str(xa_air_inst_op(i1)), "l.store") and
                        al_num_eq(xa_list_len(a1), 4) and
                        al_equal(xa_air_v_op_arg1(nth(0, a1)), "i64") and
                        al_equal(xa_air_v_op_arg1(nth(1, a1)), p) and
                        al_equal(xa_air_v_op_arg1(nth(2, a1)), 8) and
                        al_eq(xa_air_v_op_tag(nth(3, a1)), sym("imm-i")) and
                        al_equal(xa_air_v_op_arg1(nth(3, a1)), k))
                    else None
                )
                it = xa_air_v_inst_at(insts, al_wrap((end - 1)))
                ta = xa_air_inst_args(it)
                if ((not (vs is None)) and
                    al_equal(str(xa_air_inst_op(it)), "l.tag") and
                    al_num_eq(xa_list_len(ta), 2) and
                    al_equal(xa_air_v_op_arg1(nth(0, ta)), p) and
                    al_equal(xa_air_v_op_arg1(nth(1, ta)), 5)):
                    return xa_be_wasm_gd_alloc_insts(insts, end, n, uc, cons(
                        xa_air_mk_inst(
                            xa_air_inst_dsts(it),
                            "call.rt",
                            cons([sym("imm-sym"), xa_be_wasm_gd_vec_rt_name(k)], vs),
                            xa_air_inst_facts(it),
                            xa_air_inst_src(it),
                            xa_air_inst_attrs(it)
                        ),
                        acc
                    ))
                else:
                    return xa_be_wasm_gd_alloc_insts(insts, al_wrap((i + 1)), n, uc, cons(i0, acc))
            else:
                return xa_be_wasm_gd_alloc_insts(insts, al_wrap((i + 1)), n, uc, cons(i0, acc))
        else:
            return xa_be_wasm_gd_alloc_insts(insts, al_wrap((i + 1)), n, uc, cons(i0, acc))

# Outline struct, ADT, scalar tag guards, and inline cons/vec1..5 allocations across `blks[bi..nb-1]`.
# local
def xa_be_wasm_gd_outline_blks(blks, bi, nb, bmap, uc, dm, vt, nid, acc):
    if (bi >= nb):
        return [xa_air_list_to_vec(reverse(acc)), vt, nid]
    else:
        b = xa_air_v_blk_at(blks, bi)
        bn = xa_air_blk_name(b)
        insts0 = xa_air_blk_insts(b)
        insts = xa_be_wasm_gd_alloc_insts(insts0, 0, xa_air_v_ninsts(insts0), uc, None)
        ni = xa_air_v_ninsts(insts)
        tm = xa_air_blk_term(b)
        top = ("" if (tm is None) else str(xa_air_term_op(tm)))
        ta = (None if (tm is None) else xa_air_term_args(tm))
        tsrc = (None if (tm is None) else xa_air_term_src(tm))
        tt = (
            xa_be_wasm_gd_tag_tail(insts, ni)
            if (al_equal(top, "br") and
                al_num_eq(xa_list_len(ta), 3) and
                (nth(2, nth(1, ta)) is None) and
                (nth(2, nth(2, ta)) is None))
            else None
        )
        if (al_equal(top, "br") and al_num_eq(xa_list_len(ta), 3) and al_equal(nth(1, ta), nth(2, ta))):
            return xa_be_wasm_gd_outline_blks(blks, al_wrap((bi + 1)), nb, bmap, uc, dm, vt, nid, cons(
                xa_air_mk_blk(
                    xa_air_blk_id(b),
                    bn,
                    xa_air_blk_params(b),
                    insts,
                    xa_air_mk_term("jump", [nth(1, ta)], tsrc, xa_air_term_attrs(tm)),
                    xa_air_blk_attrs(b)
                ),
                acc
            ))
        elif ((not (tt is None)) and
            al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) and
            al_equal(xa_air_v_op_arg1(nth(0, ta)), nth(3, tt))):
            v = nth(0, tt)
            bv = nth(1, tt)
            av = nth(2, tt)
            cv = nth(3, tt)
            k = nth(4, tt)
            ok = nth(1, nth(1, ta))
            err = nth(1, nth(2, ta))
            eb = bmap.get(err)
            estr = xa_be_wasm_gd_err_str(eb)
            rtype_p = (xa_be_wasm_gd_is_rtype_err_p(estr, dm) if (not (estr is None)) else None)
            sub_len = (
                xa_be_wasm_gd_match_sub104(bmap.get(ok), v, err, bmap, uc)
                if (al_num_eq(k, 5) and al_truthy(rtype_p))
                else None
            )
            st_m = (None if (sub_len is None) else xa_be_wasm_gd_match_struct(bmap.get(sub_len), v, err, bmap, uc))
            adt_m = (
                None
                if ((sub_len is None) or (not (st_m is None)))
                else xa_be_wasm_gd_match_adt(bmap.get(sub_len), v, err, bmap, uc)
            )
            etrap = (
                xa_air_term_args(xa_air_blk_term(eb))
                if ((not (eb is None)) and
                    (xa_air_blk_params(eb) is None) and
                    al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(eb)), 0) and
                    (not (xa_air_blk_term(eb) is None)) and
                    al_equal(str(xa_air_term_op(xa_air_blk_term(eb))), "trap"))
                else None
            )
            ekind = (str(xa_air_v_op_arg1(head(etrap))) if pairp(etrap) else "")
            if (not (st_m is None)):
                svar = ("__wgd_" + str(nid))
                p0 = xa_be_wasm_gd_keep_tail(insts, ni, bv, av, cv, uc, xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - 3)), None))
                p1 = cons(
                    xa_air_mk_inst(
                        None,
                        "call.rt",
                        [
                            [sym("imm-sym"), "rt_wasm_chk_struct"],
                            [sym("var"), v],
                            [sym("imm-i"), nth(0, st_m)],
                            [sym("var"), svar]
                        ],
                        None,
                        tsrc,
                        None
                    ),
                    cons(
                        xa_air_mk_inst([[svar, "val"]], "h.const", [[sym("imm-sym"), nth(1, st_m)]], None, tsrc, None),
                        p0
                    )
                )
                return xa_be_wasm_gd_outline_blks(blks, al_wrap((bi + 1)), nb, bmap, uc, dm, map_put(vt, svar, [svar, "val", None]), al_wrap((nid + 1)), cons(
                    xa_air_mk_blk(
                        xa_air_blk_id(b),
                        bn,
                        xa_air_blk_params(b),
                        xa_air_list_to_vec(reverse(p1)),
                        xa_air_mk_term("jump", [[sym("blk-ref"), nth(2, st_m), None]], tsrc, None),
                        xa_air_blk_attrs(b)
                    ),
                    acc
                ))
            elif (not (adt_m is None)):
                lfx0 = nth(0, adt_m)
                dvar = (("__wgd_" + str(nid)) if (lfx0 is None) else lfx0)
                vt1 = (map_put(vt, dvar, [dvar, "i64", None]) if (lfx0 is None) else vt)
                nid1 = (al_wrap((nid + 1)) if (lfx0 is None) else nid)
                p0 = xa_be_wasm_gd_keep_tail(insts, ni, bv, av, cv, uc, xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - 3)), None))
                p1 = cons(
                    xa_air_mk_inst(
                        [[dvar, "i64"]],
                        "call.rt",
                        [
                            [sym("imm-sym"), "rt_wasm_chk_adt"],
                            [sym("var"), v],
                            [sym("imm-i"), nth(1, adt_m)],
                            [sym("imm-i"), nth(2, adt_m)]
                        ],
                        None,
                        tsrc,
                        None
                    ),
                    p0
                )
                return xa_be_wasm_gd_outline_blks(blks, al_wrap((bi + 1)), nb, bmap, uc, dm, vt1, nid1, cons(
                    xa_air_mk_blk(
                        xa_air_blk_id(b),
                        bn,
                        xa_air_blk_params(b),
                        xa_air_list_to_vec(reverse(p1)),
                        xa_air_mk_term("jump", [[sym("blk-ref"), nth(3, adt_m), None]], tsrc, None),
                        xa_air_blk_attrs(b)
                    ),
                    acc
                ))
            elif ((al_num_eq(k, 2) and al_equal(ekind, "type")) or
                (al_num_eq(k, 1) and al_equal(ekind, "pair")) or
                (al_num_eq(k, 0) and al_equal(ekind, "int")) or
                (al_num_eq(k, 0) and
                    al_equal(ekind, "i64") and
                    al_num_eq(xa_list_len(etrap), 2) and
                    al_eq(xa_air_v_op_tag(nth(1, etrap)), sym("var")) and
                    al_equal(xa_air_v_op_arg1(nth(1, etrap)), v))):
                rnm = ("rt_wasm_chk_tag2" if al_num_eq(k, 2) else ("rt_wasm_chk_pair" if al_num_eq(k, 1) else ("rt_wasm_chk_i64" if al_equal(ekind, "i64") else "rt_wasm_chk_int")))
                p0 = xa_be_wasm_gd_keep_tail(insts, ni, bv, av, cv, uc, xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - 3)), None))
                p1 = cons(
                    xa_air_mk_inst(None, "call.rt", [[sym("imm-sym"), rnm], [sym("var"), v]], None, tsrc, None),
                    p0
                )
                return xa_be_wasm_gd_outline_blks(blks, al_wrap((bi + 1)), nb, bmap, uc, dm, vt, nid, cons(
                    xa_air_mk_blk(
                        xa_air_blk_id(b),
                        bn,
                        xa_air_blk_params(b),
                        xa_air_list_to_vec(reverse(p1)),
                        xa_air_mk_term("jump", [[sym("blk-ref"), ok, None]], tsrc, None),
                        xa_air_blk_attrs(b)
                    ),
                    acc
                ))
            elif (al_num_eq(k, 5) and
                al_equal(ekind, "type") and
                (not (xa_be_wasm_gd_match_chk_sub(bmap.get(ok), v, err, uc) is None))):
                sm = xa_be_wasm_gd_match_chk_sub(bmap.get(ok), v, err, uc)
                p0 = xa_be_wasm_gd_keep_tail(insts, ni, bv, av, cv, uc, xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - 3)), None))
                p1 = cons(
                    xa_air_mk_inst(
                        None,
                        "call.rt",
                        [[sym("imm-sym"), "rt_wasm_chk_sub"], [sym("var"), v], [sym("imm-i"), head(sm)]],
                        None,
                        tsrc,
                        None
                    ),
                    p0
                )
                return xa_be_wasm_gd_outline_blks(blks, al_wrap((bi + 1)), nb, bmap, uc, dm, vt, nid, cons(
                    xa_air_mk_blk(
                        xa_air_blk_id(b),
                        bn,
                        xa_air_blk_params(b),
                        xa_air_list_to_vec(reverse(p1)),
                        xa_air_mk_term("jump", [[sym("blk-ref"), tail(sm), None]], tsrc, None),
                        xa_air_blk_attrs(b)
                    ),
                    acc
                ))
            elif ((not (estr is None)) and (not al_num_eq(k, 5))):
                mvar = ("__wgd_" + str(nid))
                p0 = xa_be_wasm_gd_keep_tail(insts, ni, bv, av, cv, uc, xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - 3)), None))
                p1 = cons(
                    xa_air_mk_inst(
                        None,
                        "call.rt",
                        [[sym("imm-sym"), "rt_wasm_chk_tag_msg"], [sym("var"), v], [sym("imm-i"), k], [sym("var"), mvar]],
                        None,
                        tsrc,
                        None
                    ),
                    cons(xa_air_mk_inst([[mvar, "val"]], "h.const", [[sym("imm-data"), estr]], None, tsrc, None), p0)
                )
                return xa_be_wasm_gd_outline_blks(blks, al_wrap((bi + 1)), nb, bmap, uc, dm, map_put(vt, mvar, [mvar, "val", None]), al_wrap((nid + 1)), cons(
                    xa_air_mk_blk(
                        xa_air_blk_id(b),
                        bn,
                        xa_air_blk_params(b),
                        xa_air_list_to_vec(reverse(p1)),
                        xa_air_mk_term("jump", [[sym("blk-ref"), ok, None]], tsrc, None),
                        xa_air_blk_attrs(b)
                    ),
                    acc
                ))
            else:
                return xa_be_wasm_gd_outline_blks(blks, al_wrap((bi + 1)), nb, bmap, uc, dm, vt, nid, cons(xa_air_mk_blk(xa_air_blk_id(b), bn, xa_air_blk_params(b), insts, tm, xa_air_blk_attrs(b)), acc))
        else:
            return xa_be_wasm_gd_outline_blks(blks, al_wrap((bi + 1)), nb, bmap, uc, dm, vt, nid, cons(xa_air_mk_blk(xa_air_blk_id(b), bn, xa_air_blk_params(b), insts, tm, xa_air_blk_attrs(b)), acc))

# Match a 0-param 1-inst jump block doing `(= (r val) (l.load (type val) v (i off)))` + `(jump j r)`; return `(list v off j)` or nil.
def xa_be_wasm_dm_load_jump(blk):
    if ((blk is None) or
        pairp(xa_air_blk_params(blk)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(blk)), 1))):
        return None
    else:
        i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), 0)
        dn = xa_be_wasm_gd_dst(i0)
        a0 = xa_air_inst_args(i0)
        tm = xa_air_blk_term(blk)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "jump"))
            else None
        )
        if (al_truthy(dn) and
            al_equal(str(xa_air_inst_op(i0)), "l.load") and
            al_num_eq(xa_list_len(a0), 3) and
            al_equal(xa_air_v_op_arg1(nth(0, a0)), "val") and
            al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(2, a0)), sym("imm-i")) and
            al_num_eq(xa_list_len(ta), 1) and
            al_eq(head(head(ta)), sym("blk-ref")) and
            al_num_eq(xa_list_len(nth(2, head(ta))), 1) and
            al_equal(xa_air_v_op_arg1(head(nth(2, head(ta)))), dn)):
            return [xa_air_v_op_arg1(nth(1, a0)), xa_air_v_op_arg1(nth(2, a0)), nth(1, head(ta))]
        else:
            return None

# Match a 0-param 1-inst jump block doing `(= (r val) (call.rt (sym rnm) args...))` + `(jump j r [(i 0)])`;
# return `(list rnm args j extra-jargs)` or nil.
def xa_be_wasm_dm_rt_jump(blk):
    if ((blk is None) or
        pairp(xa_air_blk_params(blk)) or
        al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(blk)), 1))):
        return None
    else:
        i0 = xa_air_v_inst_at(xa_air_blk_insts(blk), 0)
        dn = xa_be_wasm_gd_dst(i0)
        a0 = xa_air_inst_args(i0)
        tm = xa_air_blk_term(blk)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "jump"))
            else None
        )
        ja = (
            nth(2, head(ta))
            if (al_num_eq(xa_list_len(ta), 1) and al_eq(head(head(ta)), sym("blk-ref")))
            else None
        )
        ex = (tail(ja) if pairp(ja) else None)
        if (al_truthy(dn) and
            al_equal(str(xa_air_inst_op(i0)), "call.rt") and
            pairp(a0) and
            al_eq(xa_air_v_op_tag(head(a0)), sym("imm-sym")) and
            pairp(ja) and
            al_equal(xa_air_v_op_arg1(head(ja)), dn) and
            ((ex is None) or
                ((tail(ex) is None) and
                    al_eq(xa_air_v_op_tag(head(ex)), sym("imm-i")) and
                    al_equal(xa_air_v_op_arg1(head(ex)), 0)))):
            return [str(xa_air_v_op_arg1(head(a0))), tail(a0), nth(1, head(ta)), ex]
        else:
            return None

# Match `tag == 5` subtype guard `b_sub` (`[h.refine v] + l.load -5 + l.and 248 + l.eq sub -> br ok err`); return `(cons sub ok)` or nil.
# local
def xa_be_wasm_gd_match_chk_sub(b_sub, v, err, uc):
    ni = (
        -1
        if ((b_sub is None) or pairp(xa_air_blk_params(b_sub)))
        else xa_air_v_ninsts(xa_air_blk_insts(b_sub))
    )
    if ((not al_num_eq(ni, 3)) and (not al_num_eq(ni, 4))):
        return None
    else:
        is_ = xa_air_blk_insts(b_sub)
        tm = xa_air_blk_term(b_sub)
        o = al_wrap((ni - 3))
        rf = (xa_air_v_inst_at(is_, 0) if al_num_eq(ni, 4) else None)
        rfd = (v if (rf is None) else xa_be_wasm_gd_dst(rf))
        rf_ok = (
            True
            if (rf is None)
            else (
                (
                    al_equal(uc.get(rfd), 1) and
                    (
                        al_equal(str(xa_air_inst_op(rf)), "h.refine") and
                        (pairp(xa_air_inst_args(rf)) and al_equal(xa_air_v_op_arg1(head(xa_air_inst_args(rf))), v))
                    )
                )
                if al_truthy(rfd)
                else None
            )
        )
        i0 = xa_air_v_inst_at(is_, o)
        i1 = xa_air_v_inst_at(is_, al_wrap((o + 1)))
        i2 = xa_air_v_inst_at(is_, al_wrap((o + 2)))
        hv = xa_be_wasm_gd_dst(i0)
        sv = xa_be_wasm_gd_dst(i1)
        c1 = xa_be_wasm_gd_dst(i2)
        a0 = xa_air_inst_args(i0)
        a1 = xa_air_inst_args(i1)
        a2 = xa_air_inst_args(i2)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        if (al_truthy(rf_ok) and
            al_truthy(hv) and
            al_truthy(sv) and
            al_truthy(c1) and
            al_equal(uc.get(hv), 1) and
            al_equal(uc.get(sv), 1) and
            al_equal(uc.get(c1), 1) and
            al_equal(str(xa_air_inst_op(i0)), "l.load") and
            al_equal(xa_air_v_op_arg1(nth(0, a0)), "i64") and
            al_equal(xa_air_v_op_arg1(nth(1, a0)), rfd) and
            al_equal(xa_air_v_op_arg1(nth(2, a0)), -5) and
            al_equal(str(xa_air_inst_op(i1)), "l.and") and
            al_equal(xa_air_v_op_arg1(nth(0, a1)), hv) and
            al_equal(xa_air_v_op_arg1(nth(1, a1)), 248) and
            al_equal(str(xa_air_inst_op(i2)), "l.eq") and
            al_equal(xa_air_v_op_arg1(nth(0, a2)), sv) and
            al_eq(xa_air_v_op_tag(nth(1, a2)), sym("imm-i")) and
            al_num_eq(xa_list_len(ta), 3) and
            al_equal(xa_air_v_op_arg1(nth(0, ta)), c1) and
            (nth(2, nth(1, ta)) is None) and
            al_equal(nth(1, nth(2, ta)), err)):
            return cons(xa_air_v_op_arg1(nth(1, a2)), nth(1, nth(1, ta)))
        else:
            return None

# Return canonical string key for a non-float `h.const` operand, or nil if unsupported.
# local
def xa_be_wasm_gd_const_op_key(op):
    tg = xa_air_v_op_tag(op)
    if al_eq(tg, sym("imm-i")):
        return ("i:" + str(xa_air_v_op_arg1(op)))
    elif al_eq(tg, sym("imm-data")):
        return ("d:" + str(xa_air_v_op_arg1(op)))
    elif al_eq(tg, sym("imm-sym")):
        return ("s:" + str(xa_air_v_op_arg1(op)))
    elif al_eq(tg, sym("imm-nil")):
        return "nil"
    elif al_eq(tg, sym("imm-t")):
        return "t"
    else:
        return None

# Collect `h.const` keys across `insts[i..end-1]` into map `cm`; return `cm` or nil if any inst is non-const.
# local
def xa_be_wasm_gd_collect_hconsts(insts, i, end, cm):
    if (i >= end):
        return cm
    else:
        ins = xa_air_v_inst_at(insts, i)
        dn = xa_be_wasm_gd_dst(ins)
        a = xa_air_inst_args(ins)
        k = (
            xa_be_wasm_gd_const_op_key(head(a))
            if (al_truthy(dn) and
                al_equal(str(xa_air_inst_op(ins)), "h.const") and
                al_num_eq(xa_list_len(a), 1))
            else None
        )
        if (k is None):
            return None
        else:
            return xa_be_wasm_gd_collect_hconsts(insts, al_wrap((i + 1)), end, map_put(cm, dn, k))

# Join const-map keys for every `(var d)` operand in `ops`, returning joined string or nil if any operand is non-const.
# local
def xa_be_wasm_gd_join_const_args(ops, cm, acc):
    if (ops is None):
        return acc
    else:
        op = head(ops)
        k = (cm.get(xa_air_v_op_arg1(op)) if al_eq(xa_air_v_op_tag(op), sym("var")) else None)
        if (k is None):
            return None
        else:
            return xa_be_wasm_gd_join_const_args(tail(ops), cm, (acc + ("," + k)))

# Return canonical key for a 0-param pure-constant `(ret (var rv))` block (direct const or `rt_b_cons`/`rt_alloc_vec*`), else nil.
# local
def xa_be_wasm_gd_const_ret_key(b):
    tm = xa_air_blk_term(b)
    is_ = xa_air_blk_insts(b)
    ni = xa_air_v_ninsts(is_)
    ta = (
        xa_air_term_args(tm)
        if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "ret"))
        else None
    )
    rv = (
        xa_air_v_op_arg1(head(ta))
        if (al_num_eq(xa_list_len(ta), 1) and al_eq(xa_air_v_op_tag(head(ta)), sym("var")))
        else None
    )
    if ((rv is None) or (ni <= 0) or (ni > 9)):
        return None
    elif al_num_eq(ni, 1):
        cm = xa_be_wasm_gd_collect_hconsts(is_, 0, 1, {})
        if ((not (cm is None)) and (not (cm.get(rv) is None))):
            return ("cret:" + cm.get(rv))
        else:
            return None
    else:
        cm = xa_be_wasm_gd_collect_hconsts(is_, 0, al_wrap((ni - 1)), {})
        last = (None if (cm is None) else xa_air_v_inst_at(is_, al_wrap((ni - 1))))
        la = (None if (last is None) else xa_air_inst_args(last))
        rnm = (
            str(xa_air_v_op_arg1(head(la)))
            if ((not (last is None)) and
                al_equal(xa_be_wasm_gd_dst(last), rv) and
                al_equal(str(xa_air_inst_op(last)), "call.rt") and
                pairp(la) and
                al_eq(xa_air_v_op_tag(head(la)), sym("imm-sym")))
            else None
        )
        if ((rnm is None) or
            ((not al_equal(rnm, "rt_b_cons")) and (not al_truthy(string_eq_at(rnm, 0, "rt_alloc_vec"))))):
            return None
        else:
            ak = xa_be_wasm_gd_join_const_args(tail(la), cm, "")
            if (ak is None):
                return None
            else:
                return ("calret:" + (rnm + ak))

# Return canonical signature key for a 0-param cold trap or pure-constant return block `b`, or nil if not deduplicable.
# local
def xa_be_wasm_gd_trap_key(b):
    if (pairp(xa_air_blk_params(b)) or al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "handler"))):
        return None
    else:
        es = xa_be_wasm_gd_err_str(b)
        if (not (es is None)):
            return ("ustr:" + str(es))
        else:
            tm = xa_air_blk_term(b)
            if (al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b)), 0) and
                (not (tm is None)) and
                al_equal(str(xa_air_term_op(tm)), "trap") and
                al_num_eq(xa_list_len(xa_air_term_args(tm)), 1)):
                return ("trap:" + str(xa_air_v_op_arg1(head(xa_air_term_args(tm)))))
            else:
                return xa_be_wasm_gd_const_ret_key(b)

# Build redirect map `redir` scanning from `bi` down to 0 so the canonical trap block is always the highest-index copy.
# local
def xa_be_wasm_gd_trap_redir(blks, bi, entry, seen, redir):
    if (bi < 0):
        return redir
    else:
        b = xa_air_v_blk_at(blks, bi)
        bn = xa_air_blk_name(b)
        k = (None if al_equal(bn, entry) else xa_be_wasm_gd_trap_key(b))
        if (k is None):
            return xa_be_wasm_gd_trap_redir(blks, al_wrap((bi - 1)), entry, seen, redir)
        else:
            c = seen.get(k)
            if (c is None):
                return xa_be_wasm_gd_trap_redir(blks, al_wrap((bi - 1)), entry, map_put(seen, k, bn), redir)
            else:
                return xa_be_wasm_gd_trap_redir(blks, al_wrap((bi - 1)), entry, seen, map_put(redir, bn, c))

# Rewrite `(blk-ref tgt args)` targets in operand list `ops` using redirect map `redir`.
# local
def xa_be_wasm_gd_rew_ops(ops, redir, acc):
    if (ops is None):
        return reverse(acc)
    else:
        x = head(ops)
        return xa_be_wasm_gd_rew_ops(tail(ops), redir, cons(
            (
                (lambda r: (x if (r is None) else [sym("blk-ref"), r, nth(2, x)]))(redir.get(nth(1, x)))
                if (pairp(x) and al_eq(head(x), sym("blk-ref")))
                else x
            ),
            acc
        ))

# Apply trap-block redirect map `redir` to terminators of `blks[bi..nb-1]`.
# local
def xa_be_wasm_gd_apply_redir(blks, bi, nb, redir, acc):
    if (bi >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        b = xa_air_v_blk_at(blks, bi)
        tm = xa_air_blk_term(b)
        return xa_be_wasm_gd_apply_redir(blks, al_wrap((bi + 1)), nb, redir, cons(
            (
                b
                if (tm is None)
                else xa_air_mk_blk(
                    xa_air_blk_id(b),
                    xa_air_blk_name(b),
                    xa_air_blk_params(b),
                    xa_air_blk_insts(b),
                    xa_air_mk_term(
                        xa_air_term_op(tm),
                        xa_be_wasm_gd_rew_ops(xa_air_term_args(tm), redir, None),
                        xa_air_term_src(tm),
                        xa_air_term_attrs(tm)
                    ),
                    xa_air_blk_attrs(b)
                )
            ),
            acc
        ))

# Merge linear jump chain starting from `head-b` (currently at `cur-b`) into `(cons merged-blk consumed-set)`.
# local
def xa_be_wasm_gd_merge_chain(head_b, cur_b, entry, bmap, in_cnt, emitted, consumed, irev):
    tm = xa_air_blk_term(cur_b)
    ta = (
        xa_air_term_args(tm)
        if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "jump"))
        else None
    )
    tn = (
        nth(1, head(ta))
        if (al_num_eq(xa_list_len(ta), 1) and
            al_eq(head(head(ta)), sym("blk-ref")) and
            (nth(2, head(ta)) is None))
        else None
    )
    tb = (
        bmap.get(tn)
        if ((not (tn is None)) and
            (not al_equal(tn, entry)) and
            (not al_equal(tn, xa_air_blk_name(cur_b))) and
            (not al_equal(tn, xa_air_blk_name(head_b))) and
            (emitted.get(tn) is None) and
            (consumed.get(tn) is None) and
            al_equal(in_cnt.get(tn), 1))
        else None
    )
    if ((not (tb is None)) and
        (xa_air_blk_params(tb) is None) and
        (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(tb), "handler")))):
        tis = xa_air_blk_insts(tb)
        irev1 = xa_be_wasm_gd_prefix_rev(tis, 0, xa_air_v_ninsts(tis), irev)
        return xa_be_wasm_gd_merge_chain(head_b, tb, entry, bmap, in_cnt, emitted, map_put(consumed, tn, True), irev1)
    else:
        return cons(
            xa_air_mk_blk(
                xa_air_blk_id(head_b),
                xa_air_blk_name(head_b),
                xa_air_blk_params(head_b),
                xa_air_list_to_vec(reverse(irev)),
                tm,
                xa_air_blk_attrs(head_b)
            ),
            consumed
        )

# Filter `blks[bi..nb-1]` to reachable non-consumed blocks and merge single-predecessor jump chains.
# local
def xa_be_wasm_gd_prune_merge(blks, bi, nb, entry, reach, bmap, in_cnt, emitted, consumed, acc):
    if (bi >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        b = xa_air_v_blk_at(blks, bi)
        bn = xa_air_blk_name(b)
        if ((reach.get(bn) is None) or (not (consumed.get(bn) is None))):
            return xa_be_wasm_gd_prune_merge(blks, al_wrap((bi + 1)), nb, entry, reach, bmap, in_cnt, emitted, consumed, acc)
        else:
            is_ = xa_air_blk_insts(b)
            pr = xa_be_wasm_gd_merge_chain(b, b, entry, bmap, in_cnt, map_put(emitted, bn, True), consumed, xa_be_wasm_gd_prefix_rev(is_, 0, xa_air_v_ninsts(is_), None))
            return xa_be_wasm_gd_prune_merge(blks, al_wrap((bi + 1)), nb, entry, reach, bmap, in_cnt, map_put(emitted, bn, True), tail(pr), cons(head(pr), acc))

# Collapse 2-arm 1-field ADT `match` (`l.val.bits vlen; l.ge 8 -> rt_wasm_vref0 -> ==t0/==16 | ==t1/==16`)
# into one `rt_wasm_match_adt2` call across `blks[bi..nb-1]`.
# local
def xa_be_wasm_gd_match2_blks(blks, bi, nb, bmap, uc, vt, nid, acc):
    if (bi >= nb):
        return [xa_air_list_to_vec(reverse(acc)), vt, nid]
    else:
        b = xa_air_v_blk_at(blks, bi)
        is_ = xa_air_blk_insts(b)
        ni = xa_air_v_ninsts(is_)
        tm = xa_air_blk_term(b)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        m2 = (
            (
                lambda i0:
                    (
                        lambda i1:
                            (
                                lambda lb:
                                    (
                                        lambda c0:
                                            (
                                                lambda a0:
                                                    (
                                                        lambda a1:
                                                            (
                                                                lambda rt0:
                                                                    (
                                                                        lambda mf:
                                                                            (
                                                                                lambda bt:
                                                                                    (
                                                                                        (
                                                                                            lambda tis:
                                                                                                (
                                                                                                    lambda tta:
                                                                                                        (
                                                                                                            lambda t0:
                                                                                                                (
                                                                                                                    lambda t1:
                                                                                                                        (
                                                                                                                            lambda eb:
                                                                                                                                (
                                                                                                                                    lambda ce0:
                                                                                                                                        (
                                                                                                                                            lambda ch0:
                                                                                                                                                (
                                                                                                                                                    lambda cx1:
                                                                                                                                                        (
                                                                                                                                                            (
                                                                                                                                                                lambda ci0:
                                                                                                                                                                    (
                                                                                                                                                                        lambda cta0:
                                                                                                                                                                            (
                                                                                                                                                                                lambda xi1:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda xta1:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda ch1:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda ma0:
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    lambda ci1:
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            lambda cta1:
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    lambda ma1:
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            [
                                                                                                                                                                                                                                                head(nth(1, rt0)),
                                                                                                                                                                                                                                                head(a0),
                                                                                                                                                                                                                                                xa_air_v_op_arg1(nth(1, xa_air_inst_args(t1))),
                                                                                                                                                                                                                                                xa_air_v_op_arg1(nth(1, xa_air_inst_args(xi1))),
                                                                                                                                                                                                                                                ma0,
                                                                                                                                                                                                                                                mf,
                                                                                                                                                                                                                                                nth(1, nth(1, cta0)),
                                                                                                                                                                                                                                                nth(1, nth(1, cta1))
                                                                                                                                                                                                                                            ]
                                                                                                                                                                                                                                            if (al_equal(ma1, ma0) and
                                                                                                                                                                                                                                                al_equal(str(xa_air_inst_op(ci1)), "l.eq") and
                                                                                                                                                                                                                                                al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(ci1))), lb) and
                                                                                                                                                                                                                                                al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(ci1))), 16) and
                                                                                                                                                                                                                                                al_equal(xa_air_v_op_arg1(nth(0, cta1)), xa_be_wasm_gd_dst(ci1)) and
                                                                                                                                                                                                                                                (nth(2, nth(1, cta1)) is None))
                                                                                                                                                                                                                                            else None
                                                                                                                                                                                                                                        )
                                                                                                                                                                                                                                )(xa_be_wasm_gd_err_str(bmap.get(nth(1, nth(2, cta1)))))
                                                                                                                                                                                                                        )(xa_air_term_args(xa_air_blk_term(ch1)))
                                                                                                                                                                                                                )(xa_air_v_inst_at(xa_air_blk_insts(ch1), 0))
                                                                                                                                                                                                                if (al_truthy(ma0) and
                                                                                                                                                                                                                    al_equal(str(xa_air_inst_op(ci0)), "l.eq") and
                                                                                                                                                                                                                    al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(ci0))), lb) and
                                                                                                                                                                                                                    al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(ci0))), 16) and
                                                                                                                                                                                                                    al_equal(xa_air_v_op_arg1(nth(0, cta0)), xa_be_wasm_gd_dst(ci0)) and
                                                                                                                                                                                                                    (nth(2, nth(1, cta0)) is None) and
                                                                                                                                                                                                                    al_equal(str(xa_air_inst_op(xi1)), "l.eq") and
                                                                                                                                                                                                                    al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(xi1))), eb) and
                                                                                                                                                                                                                    al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(xi1))), sym("imm-i")) and
                                                                                                                                                                                                                    al_equal(xa_air_v_op_arg1(nth(0, xta1)), xa_be_wasm_gd_dst(xi1)) and
                                                                                                                                                                                                                    (nth(2, nth(1, xta1)) is None) and
                                                                                                                                                                                                                    al_equal(nth(1, nth(2, xta1)), nth(1, nth(2, ta))) and
                                                                                                                                                                                                                    (not (ch1 is None)) and
                                                                                                                                                                                                                    (xa_air_blk_params(ch1) is None) and
                                                                                                                                                                                                                    al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(ch1)), 1) and
                                                                                                                                                                                                                    al_equal(str(xa_air_term_op(xa_air_blk_term(ch1))), "br"))
                                                                                                                                                                                                                else None
                                                                                                                                                                                                            )
                                                                                                                                                                                                    )(xa_be_wasm_gd_err_str(bmap.get(nth(1, nth(2, cta0)))))
                                                                                                                                                                                            )(bmap.get(nth(1, nth(1, xta1))))
                                                                                                                                                                                    )(xa_air_term_args(xa_air_blk_term(cx1)))
                                                                                                                                                                            )(xa_air_v_inst_at(xa_air_blk_insts(cx1), 0))
                                                                                                                                                                    )(xa_air_term_args(xa_air_blk_term(ch0)))
                                                                                                                                                            )(xa_air_v_inst_at(xa_air_blk_insts(ch0), 0))
                                                                                                                                                            if (al_truthy(eb) and
                                                                                                                                                                al_truthy(ce0) and
                                                                                                                                                                al_equal(uc.get(eb), 2) and
                                                                                                                                                                al_equal(uc.get(ce0), 1) and
                                                                                                                                                                al_equal(str(xa_air_inst_op(t0)), "l.val.bits") and
                                                                                                                                                                al_equal(xa_air_v_op_arg1(head(xa_air_inst_args(t0))), head(head(xa_air_blk_params(bt)))) and
                                                                                                                                                                al_equal(str(xa_air_inst_op(t1)), "l.eq") and
                                                                                                                                                                al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(t1))), eb) and
                                                                                                                                                                al_eq(xa_air_v_op_tag(nth(1, xa_air_inst_args(t1))), sym("imm-i")) and
                                                                                                                                                                al_equal(xa_air_v_op_arg1(nth(0, tta)), ce0) and
                                                                                                                                                                (nth(2, nth(1, tta)) is None) and
                                                                                                                                                                (nth(2, nth(2, tta)) is None) and
                                                                                                                                                                (not (ch0 is None)) and
                                                                                                                                                                (xa_air_blk_params(ch0) is None) and
                                                                                                                                                                al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(ch0)), 1) and
                                                                                                                                                                al_equal(str(xa_air_term_op(xa_air_blk_term(ch0))), "br") and
                                                                                                                                                                (not (cx1 is None)) and
                                                                                                                                                                (xa_air_blk_params(cx1) is None) and
                                                                                                                                                                al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(cx1)), 1) and
                                                                                                                                                                al_equal(str(xa_air_term_op(xa_air_blk_term(cx1))), "br"))
                                                                                                                                                            else None
                                                                                                                                                        )
                                                                                                                                                )(bmap.get(nth(1, nth(2, tta))))
                                                                                                                                        )(bmap.get(nth(1, nth(1, tta))))
                                                                                                                                )(xa_be_wasm_gd_dst(t1))
                                                                                                                        )(xa_be_wasm_gd_dst(t0))
                                                                                                                )(xa_air_v_inst_at(tis, 1))
                                                                                                        )(xa_air_v_inst_at(tis, 0))
                                                                                                )(xa_air_term_args(xa_air_blk_term(bt)))
                                                                                        )(xa_air_blk_insts(bt))
                                                                                        if ((not (bt is None)) and
                                                                                            al_num_eq(xa_list_len(xa_air_blk_params(bt)), 1) and
                                                                                            al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(bt)), 2) and
                                                                                            al_equal(str(xa_air_term_op(xa_air_blk_term(bt))), "br"))
                                                                                        else None
                                                                                    )
                                                                            )((
                                                                                    bmap.get(nth(2, rt0))
                                                                                    if (al_truthy(lb) and
                                                                                        al_truthy(c0) and
                                                                                        al_truthy(rt0) and
                                                                                        al_truthy(mf) and
                                                                                        al_equal(uc.get(lb), 3) and
                                                                                        al_equal(uc.get(c0), 1) and
                                                                                        al_equal(str(xa_air_inst_op(i0)), "l.val.bits") and
                                                                                        al_eq(xa_air_v_op_tag(head(a0)), sym("var")) and
                                                                                        al_equal(str(xa_air_inst_op(i1)), "l.ge") and
                                                                                        al_equal(xa_air_v_op_arg1(nth(0, a1)), lb) and
                                                                                        al_equal(xa_air_v_op_arg1(nth(1, a1)), 8) and
                                                                                        al_equal(xa_air_v_op_arg1(nth(0, ta)), c0) and
                                                                                        al_equal(nth(0, rt0), "rt_wasm_vref0") and
                                                                                        al_num_eq(xa_list_len(nth(1, rt0)), 1) and
                                                                                        (nth(3, rt0) is None))
                                                                                    else None
                                                                                ))
                                                                    )(xa_be_wasm_gd_err_str(bmap.get(nth(1, nth(2, ta)))))
                                                            )(xa_be_wasm_dm_rt_jump(bmap.get(nth(1, nth(1, ta)))))
                                                    )(xa_air_inst_args(i1))
                                            )(xa_air_inst_args(i0))
                                    )(xa_be_wasm_gd_dst(i1))
                            )(xa_be_wasm_gd_dst(i0))
                    )(xa_air_v_inst_at(is_, al_wrap((ni - 1))))
            )(xa_air_v_inst_at(is_, al_wrap((ni - 2))))
            if ((ni >= 2) and
                al_num_eq(xa_list_len(ta), 3) and
                (nth(2, nth(1, ta)) is None) and
                (nth(2, nth(2, ta)) is None))
            else None
        )
        if (m2 is None):
            return xa_be_wasm_gd_match2_blks(blks, al_wrap((bi + 1)), nb, bmap, uc, vt, nid, cons(b, acc))
        else:
            tsrc = xa_air_term_src(tm)
            vma = ("__wm2a_" + str(nid))
            vmf = ("__wm2f_" + str(nid))
            vr = ("__wm2r_" + str(nid))
            vc = ("__wm2c_" + str(nid))
            p0 = xa_be_wasm_gd_prefix_rev(is_, 0, al_wrap((ni - 2)), None)
            p1 = cons(
                xa_air_mk_inst([[vc, "b1"]], "l.ne", [[sym("var"), vr], [sym("imm-i"), 0]], None, tsrc, None),
                cons(
                    xa_air_mk_inst(
                        [[vr, "i64"]],
                        "call.rt",
                        [
                            [sym("imm-sym"), "rt_wasm_match_adt2"],
                            nth(0, m2),
                            nth(1, m2),
                            [sym("imm-i"), nth(2, m2)],
                            [sym("imm-i"), nth(3, m2)],
                            [sym("var"), vma],
                            [sym("var"), vmf]
                        ],
                        None,
                        tsrc,
                        None
                    ),
                    cons(
                        xa_air_mk_inst([[vmf, "val"]], "h.const", [[sym("imm-data"), nth(5, m2)]], None, tsrc, None),
                        cons(
                            xa_air_mk_inst([[vma, "val"]], "h.const", [[sym("imm-data"), nth(4, m2)]], None, tsrc, None),
                            p0
                        )
                    )
                )
            )
            vt1 = map_put(map_put(map_put(map_put(vt, vma, [vma, "val", None]), vmf, [vmf, "val", None]), vr, [vr, "i64", None]), vc, [vc, "b1", None])
            return xa_be_wasm_gd_match2_blks(blks, al_wrap((bi + 1)), nb, bmap, uc, vt1, al_wrap((nid + 1)), cons(
                xa_air_mk_blk(
                    xa_air_blk_id(b),
                    xa_air_blk_name(b),
                    xa_air_blk_params(b),
                    xa_air_list_to_vec(reverse(p1)),
                    xa_air_mk_term(
                        "br",
                        [[sym("var"), vc], [sym("blk-ref"), nth(6, m2), None], [sym("blk-ref"), nth(7, m2), None]],
                        tsrc,
                        None
                    ),
                    xa_air_blk_attrs(b)
                ),
                acc
            ))

# Run guard/alloc outlining, 2-arm ADT match outlining, cold-trap/const-ret dedup, and jump-chain merging on `fn`.
# local
def xa_be_wasm_diet_guards_fn(fn, dm):
    blks0 = xa_air_fn_blocks(fn)
    nb0 = xa_air_v_nblks(blks0)
    if (nb0 <= 0):
        return fn
    else:
        sc = xa_be_wasm_gd_scan_blks(blks0, 0, nb0, {}, {})
        vt0 = (lambda v: ({} if (v is None) else v))(xa_air_fn_valtbl(fn))
        ol = xa_be_wasm_gd_outline_blks(blks0, 0, nb0, head(sc), tail(sc), dm, vt0, 0, None)
        blks1 = nth(0, ol)
        vt1 = nth(1, ol)
        entry = xa_air_blk_name(xa_air_v_blk_at(blks1, 0))
        redir = xa_be_wasm_gd_trap_redir(blks1, al_wrap((nb0 - 1)), entry, {}, {})
        blks2 = (
            blks1
            if al_num_eq(al_len(redir), 0)
            else xa_be_wasm_gd_apply_redir(blks1, 0, nb0, redir, None)
        )
        st = xa_be_wasm_sf_blks(blks2, 0, nb0, None, {}, {}, {}, {})
        reach = xa_be_wasm_cfg_reach([entry], {}, nth(3, st))
        rcfg = xa_be_wasm_build_reach_cfg(blks2, 0, nb0, reach, nth(3, st), {}, {}, {})
        blks3 = xa_be_wasm_gd_prune_merge(blks2, 0, nb0, entry, reach, nth(2, st), nth(0, rcfg), {}, {}, None)
        nb3 = xa_air_v_nblks(blks3)
        sc3 = xa_be_wasm_gd_scan_blks(blks3, 0, nb3, {}, {})
        m2r = xa_be_wasm_gd_match2_blks(blks3, 0, nb3, head(sc3), tail(sc3), vt1, 0, None)
        blks4 = nth(0, m2r)
        vt2 = nth(1, m2r)
        blks5 = (
            blks4
            if al_num_eq(nth(2, m2r), 0)
            else (
                lambda st4:
                    (
                        lambda r4:
                            (
                                lambda rc4:
                                    xa_be_wasm_gd_prune_merge(blks4, 0, nb3, entry, r4, nth(2, st4), nth(0, rc4), {}, {}, None)
                            )(xa_be_wasm_build_reach_cfg(blks4, 0, nb3, r4, nth(3, st4), {}, {}, {}))
                    )(xa_be_wasm_cfg_reach([entry], {}, nth(3, st4)))
            )(xa_be_wasm_sf_blks(blks4, 0, nb3, None, {}, {}, {}, {}))
        )
        return xa_air_mk_fn(
            xa_air_fn_name(fn),
            xa_air_fn_params(fn),
            xa_air_fn_rets(fn),
            xa_air_fn_effects(fn),
            xa_air_fn_caps(fn),
            blks5,
            vt2,
            xa_air_fn_valord(fn),
            xa_air_fn_blkidx(fn),
            xa_air_fn_attrs(fn)
        )

# Map `xa-be-wasm-diet-guards-fn` over function list `fns`.
# local
def xa_be_wasm_diet_guards_fns(fns, dm, acc):
    if (fns is None):
        return reverse(acc)
    else:
        return xa_be_wasm_diet_guards_fns(tail(fns), dm, cons(xa_be_wasm_diet_guards_fn(head(fns), dm), acc))

# Apply compact Wasm32 guard/alloc outlining, cold-trap dedup, and jump-chain merging across module `lmod`.
def xa_be_wasm_diet_guards_mod(lmod, dm):
    return xa_air_mk_mod(
        xa_air_mod_name(lmod),
        xa_air_mod_data(lmod),
        xa_be_wasm_diet_guards_fns(xa_air_mod_funcs(lmod), dm, None),
        xa_air_mod_attrs(lmod)
    )

