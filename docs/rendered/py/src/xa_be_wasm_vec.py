# [Alien pure view (python) | 172 fns, 0 structs | 3 effectful]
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

# Build the globals/slots/blobs prefix `d7` for live BigInts, quotes, symbols, and mutable globals.
# local
def xa_be_wasm_build_d7(mod, lbigs, lquos, lsyms):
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
                                                                                    xa_asm_lbl("xa_user_globals_end", __th_10)
                                                                            )(xa_asm_lbl("xa_mut_globals_end", __th_9))
                                                                    )(xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod)), mod, __th_8))
                                                            )(xa_asm_lbl("xa_mut_globals_start", __th_7))
                                                    )(xa_asm_lbl("xa_const_globals_end", __th_6))
                                            )(xa_be_wasm_emit_zero_slots(lsyms, "xsym_", mod, __th_5))
                                    )(xa_asm_lbl("xa_wasm_sym_slots_start", __th_4))
                            )(xa_be_wasm_emit_zero_slots(lquos, "xq_", mod, __th_3))
                    )(xa_be_wasm_emit_zero_slots(lbigs, "xbig_", mod, __th_2))
            )(xa_asm_lbl("xa_wasm_big_slots_start", __th_1))
    )(xa_asm(None, label("xa_user_globals_start"), label("xa_const_globals_start")))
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
    return d2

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
    d7 = xa_be_wasm_build_d7(mod, mc3.get("live-bigs"), mc3.get("live-quos"), mc3.get("live-syms"))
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
    return xa_be_wasm_mput("has-big", True, __th_13)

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
        elif al_num_eq(sub, 88):
            return map_put(map_put(m, "uses-heap", True), "has-f32v", True)
        elif al_num_eq(sub, 104):
            return map_put(map_put(m, "uses-heap", True), "has-vec", True)
        elif al_num_eq(sub, 120):
            return map_put(map_put(map_put(m, "uses-heap", True), "has-f64s", True), "has-f64", True)
        elif al_num_eq(sub, 136):
            return map_put(map_put(m, "uses-heap", True), "has-i64v", True)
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
        m11 = (
            map_put(m10, "has-map", True)
            if (al_truthy(xa_be_wasm_str_has_p(nm, "_map")) or
                al_equal(nm, "rt_b_make_map") or
                al_truthy(xa_be_wasm_str_has_p(nm, "parse_lisp")) or
                al_truthy(xa_be_wasm_str_has_p(nm, "wire_dec")))
            else m10
        )
        m12 = (
            map_put(m11, "has-vec", True)
            if (al_truthy(xa_be_wasm_str_has_p(nm, "_vec")) or
                al_truthy(xa_be_wasm_str_has_p(nm, "vecx")) or
                al_truthy(xa_be_wasm_str_has_p(nm, "parse_lisp")) or
                al_truthy(xa_be_wasm_str_has_p(nm, "wire_dec")))
            else m11
        )
        m13 = (xa_be_wasm_caps_all_subtypes(m12) if al_truthy(xa_be_wasm_str_has_p(nm, "wire_dec")) else m12)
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
            return xa_be_wasm_caps_scan_qval(xa_be_wasm_caps_push_vec(x, al_wrap((al_len(x) - 1)), rem), map_put(map_put(m, "has-vec", True), "uses-heap", True))
        elif mapp(x):
            return xa_be_wasm_caps_scan_qval(xa_be_wasm_caps_push_map(map_keys(x), x, rem), map_put(map_put(m, "has-map", True), "uses-heap", True))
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
            return xa_be_wasm_caps_scan_qval([pl], map_put(map_put(m, "has-map", True), "uses-heap", True))
        elif al_equal(kd, "vec"):
            return xa_be_wasm_caps_scan_qval([pl], map_put(map_put(m, "has-vec", True), "uses-heap", True))
        elif al_equal(kd, "pair"):
            return xa_be_wasm_caps_scan_qval([pl], map_put(m, "uses-heap", True))
        else:
            return m

# True when `nm` is a generic arithmetic/formatting dispatcher whose `rt_f64_box` edge only runs if an f64 already exists.
# local
def xa_be_wasm_generic_f64_hub_p(nm):
    return xa_be_wasm_str_case(
        nm,
        ("rt_add2"(
            "rt_sub2",
            "rt_mul2",
            "rt_div2",
            "rt_mod2",
            "rt_w1n_add_slow",
            "rt_w1n_sub_slow",
            "rt_w1n_mul_slow",
            "rt_b_f64_add",
            "rt_b_f64_sub",
            "rt_b_f64_mul",
            "rt_b_f64_div",
            "rt_w1n_f64_add_slow",
            "rt_w1n_f64_sub_slow",
            "rt_w1n_f64_mul_slow",
            "rt_w1n_f64_div_slow",
            "rt_w1d_raws_at",
            "rt_w1d_fmt_inner",
            "rt_f64_box",
            "rt_w1d_f64_box",
            "rt_ffi_box_f64",
            "rt_b_f64_vec_ref",
            "rt_b_f32_vec_ref",
            "rt_vec_ref_raw"
        ))(True),
        else_(None)
    )

# True when instructions `i..n-1` of a runtime block call `rt_f64_box` or `rt_w1d_f64_box`.
# local
def xa_be_wasm_insts_call_f64box_p(insts, i, n):
    if (i >= n):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        hit = (
            (
                lambda cn:
                    (al_equal(cn, "rt_f64_box") or al_equal(cn, "rt_w1d_f64_box"))
            )(xa_air_v_callee_name(xa_air_inst_args(ins)))
            if (al_equal(op, "call") or al_equal(op, "call.u") or al_equal(op, "call.rt"))
            else None
        )
        if al_truthy(hit):
            return True
        else:
            return xa_be_wasm_insts_call_f64box_p(insts, al_wrap((i + 1)), n)

# True when any block of runtime AIR function `fn` calls or tailcalls `rt_f64_box` / `rt_w1d_f64_box`.
# local
def xa_be_wasm_fn_calls_f64box_p(blks, bi, nb):
    if (bi >= nb):
        return None
    else:
        b = xa_air_v_blk_at(blks, bi)
        insts = xa_air_blk_insts(b)
        tm = xa_air_blk_term(b)
        top = ("" if (tm is None) else str(xa_air_term_op(tm)))
        thit = (
            (
                lambda cn:
                    (al_equal(cn, "rt_f64_box") or al_equal(cn, "rt_w1d_f64_box"))
            )(xa_air_v_callee_name(xa_air_term_args(tm)))
            if (al_equal(top, "tailcall") or al_equal(top, "tailcall.u") or al_equal(top, "tailcall.rt"))
            else None
        )
        if (al_truthy(thit) or al_truthy(xa_be_wasm_insts_call_f64box_p(insts, 0, xa_air_v_ninsts(insts)))):
            return True
        else:
            return xa_be_wasm_fn_calls_f64box_p(blks, al_wrap((bi + 1)), nb)

# True when any non-hub surviving function in `rt-fns` boxes an `f64`.
# local
def xa_be_wasm_rt_has_f64_producer_p(rt_fns):
    if (rt_fns is None):
        return None
    else:
        f = head(rt_fns)
        nm = xa_air_fn_name(f)
        blks = xa_air_fn_blocks(f)
        if ((not al_truthy(xa_be_wasm_generic_f64_hub_p(nm))) and
            al_truthy(xa_be_wasm_fn_calls_f64box_p(blks, 0, xa_air_v_nblks(blks)))):
            return True
        else:
            return xa_be_wasm_rt_has_f64_producer_p(tail(rt_fns))

# True when any routine name in `names` is retained in shaken runtime set `rt-set`.
# local
def xa_be_wasm_rt_any_p(names, rt_set):
    if (names is None):
        return None
    elif (not (rt_set.get(head(names)) is None)):
        return True
    else:
        return xa_be_wasm_rt_any_p(tail(names), rt_set)

# Set capability key `k` in `m` when already set or any runtime producer in `prods` survived in `rt-set`.
# local
def xa_be_wasm_cap_or_rt(m, k, prods, rt_set):
    if ((not (m.get(k) is None)) or al_truthy(xa_be_wasm_rt_any_p(prods, rt_set))):
        return map_put(m, k, True)
    else:
        return m

# Refine closed-world capability flags from the shaken runtime call graph (`rt-mod` + `rt-set`), ensuring
# runtime-constructed BigInts (e.g. `bytes-xxh64`, `i32-vec-dot`), typed vectors (e.g. `i32-vec-mask-range`,
# `f64-vec-mask-filter`, `f64-vec-filter-sel`, `i32-vec-hist`, `i64-vec-hash-sum`, `rt_ffi_read_bytes`),
# slices, and floats are never missed.
def xa_be_wasm_refine_caps_from_rt(caps0, rt_mod, rt_set):
    c1 = xa_be_wasm_cap_or_rt(caps0, "has-big", [
        "rt_alloc_big",
        "rt_w1n_alloc_big_raw",
        "rt_i64_to_val",
        "rt_u64_to_val",
        "rt_w1d_i64_to_val",
        "rt_big_norm",
        "rt_cstr_to_num"
    ], rt_set)
    c2 = xa_be_wasm_cap_or_rt(c1, "has-u8v", [
        "rt_b_u8_vec_make",
        "rt_b_u8_vec_from_list",
        "rt_w1d_u8_vec_make_slow",
        "rt_b_f64_vec_mask_filter",
        "rt_b_i32_vec_mask_range",
        "rt_b_sys_fd_read_bytes",
        "rt_ffi_read_bytes"
    ], rt_set)
    c3 = xa_be_wasm_cap_or_rt(c2, "has-i32v", [
        "rt_b_i32_vec_make",
        "rt_b_i32_vec_from_list",
        "rt_w1d_i32_vec_make_slow",
        "rt_b_f64_vec_filter_sel",
        "rt_b_i32_vec_filter_range",
        "rt_b_i32_vec_filter_sel",
        "rt_b_i32_vec_pack_cond",
        "rt_b_i32_vec_add"
    ], rt_set)
    c4 = xa_be_wasm_cap_or_rt(c3, "has-i64v", [
        "rt_b_i64_vec_make",
        "rt_b_i64_vec_from_list",
        "rt_w1d_i64_vec_make_slow",
        "rt_b_i32_vec_hist",
        "rt_b_i64_vec_radix_part8",
        "rt_ffi_read_i64_vec"
    ], rt_set)
    c5 = xa_be_wasm_cap_or_rt(c4, "has-f32v", [
        "rt_b_f32_vec_make",
        "rt_b_f32_vec_from_list",
        "rt_w1d_f32_vec_make_slow",
        "rt_b_f32_vec_add",
        "rt_b_f32_vec_scale"
    ], rt_set)
    c6 = xa_be_wasm_cap_or_rt(c5, "has-f64v", [
        "rt_b_f64_vec_make",
        "rt_b_f64_vec_from_list",
        "rt_w1d_f64_vec_make_slow",
        "rt_b_i64_vec_hash_sum",
        "rt_b_i64_vec_radix_part8",
        "rt_ffi_read_f64_vec",
        "rt_b_fd_mmap_read_f64_vec"
    ], rt_set)
    c7 = xa_be_wasm_cap_or_rt(c6, "has-slice", ["rt_b_slice", "rt_w1d_slice_alloc_slow"], rt_set)
    has_f64 = (
        True
        if (not (c7.get("has-f64") is None))
        else (
            True
            if (not (c7.get("has-f64v") is None))
            else (
                True
                if (not (c7.get("has-f32v") is None))
                else (
                    xa_be_wasm_rt_has_f64_producer_p(xa_air_mod_funcs(rt_mod))
                    if ((not (rt_set.get("rt_f64_box") is None)) or (not (rt_set.get("rt_w1d_f64_box") is None)))
                    else None
                )
            )
        )
    )
    if al_truthy(has_f64):
        return map_put(c7, "has-f64", True)
    else:
        return c7

# Update capability flags from one operand list `ops`.
# local
def xa_be_wasm_caps_ops(ops, dm, m):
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
        ) if al_eq(tg, sym("imm-sym")) else (map_put(m, "has-f64", True) if al_eq(tg, sym("imm-f")) else (map_put(map_put(m, "has-big", True), "uses-heap", True) if (al_eq(tg, sym("imm-i")) and
            numberp(a1) and
            (not f64p(a1)) and
            (not al_truthy(xa_be_a64_fixnum_fits(a1)))) else (xa_be_wasm_caps_data_lbl(a1, dm, m) if al_eq(tg, sym("imm-data")) else m))))
        return xa_be_wasm_caps_ops(tail(ops), dm, m1)

# Scan instructions `i..n-1` of a user AIR block updating capability flags `m`.
# local
def xa_be_wasm_caps_insts(insts, i, n, dm, m):
    if (i >= n):
        return m
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        m1 = xa_be_wasm_caps_ops(args, dm, m)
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
        m2 = xa_be_wasm_caps_ops(args, dm, m1)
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

# Build the Wasm32 runtime shaking root list, gating `rt_cstr_to_num` and `rt_u64_to_val` so `rt-set` cleanly
# detects runtime-internal BigInt producers without false positives.
def xa_be_wasm_extra_roots(has_ffi, bclo_flbls, caps0, cmod):
    r0 = [
        "rt_init_main_tc",
        "rt_intern_buf",
        "rt_old_alloc",
        "rt_b_cons",
        "rt_b_map_from_pairs",
        "rt_b_vec",
        "rt_err_arity_clo",
        "rt_err_notfn",
        "rt_err_not_vec",
        "rt_fatal_str",
        "rt_alloc_clo",
        "rt_rem_slot",
        "rt_arena_enter",
        "rt_arena_exit",
        "rt_arena_exit_mv",
        "rt_arena_unwind_to_depth",
        "rt_ffi_cleanup_unwind",
        "rt_div_zero",
        "rt_err_type",
        "rt_b_error",
        "rt_sb_stack_err",
        "rt_gc_run",
        "rt_w1s_io_err",
        "rt_w1s_chk_cap"
    ]
    r1 = (cons("rt_u64_to_val", r0) if (al_truthy(has_ffi) or al_truthy(caps0.get("has-big"))) else r0)
    r2 = (
        cons("rt_cstr_to_num", r1)
        if (al_truthy(caps0.get("has-big")) or
            pairp(xa_cmod_xcmbigord(cmod)) or
            pairp(xa_cmod_xcmquos(cmod)))
        else r1
    )
    return xa_append_fast(xa_obj_rt_extra_roots(None, has_ffi, bclo_flbls), r2)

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
        need_q = pairp(lquos)
        fx = (xa_be_wasm_gen_fx(0, 256) if al_truthy(need_q) else None)
        a0 = (xa_be_wasm_pro(fx, mc, None) if al_truthy(need_q) else None)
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
                                            xa_obj_wasm_call(xa_be_wasm_fidx("rt_init_syms_wasm", mc), __th_4)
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
                                            xa_obj_wasm_call(xa_be_wasm_fidx("rt_init_bigs_wasm", mc), __th_4)
                                    )(xa_be_wasm_addr64("xa_wasm_big_blob", 0, __th_3))
                            )(xa_obj_wasm_i64_const(nbigs, __th_2))
                    )(xa_be_wasm_addr64("xa_wasm_big_slots_start", 0, __th_1))
            )(a1)
        )
        r3 = (xa_be_wasm_init_quotes(lquos, fx, mc, a2) if al_truthy(need_q) else cons(a2, mc))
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
                                            xa_be_wasm_mput("has-init", True, __th_4)
                                    )(xa_be_wasm_mput("live-quos", lquos, __th_3))
                            )(xa_be_wasm_mput("live-bigs", lbigs, __th_2))
                    )(xa_be_wasm_mput("live-syms", lsyms, __th_1))
            )(mc3)
        )

# Compact Wasm32 no-op Linux/multicore GC hook overrides plus 2-gen weak-symbol sweeper (`rt_w1s_gc_sweep_syms_2gen`).
# Preserves the portable 2-generation GC (`rt_gc_run`, `rt_alloc_slow`, `rt_gc_grow_for`, `rt_old_alloc`, `rt_rem_slot`)
# so peak linear memory, large-live-heap churn, and `alien_wasm_gc_stress` match native 2-gen GC.
# local
def xa_be_wasm_diet_gc_hooks(uses_syms, rt_set):
    h0 = [
        (
            [
                sym("routine"),
                "rt_w1s_gc_sweep_syms_2gen",
                [
                    [sym("tc"), sym("i64")],
                    [sym("ns"), sym("i64")],
                    [sym("ne"), sym("i64")],
                    [sym("os"), sym("i64")],
                    [sym("oe"), sym("i64")],
                    [sym("is_maj"), sym("i64")]
                ],
                sym("->"),
                None,
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [[sym("dirty"), sym("i64"), [sym("tc-load"), sym("weak-sym-dirty")]]],
                    [
                        sym("if"),
                        [sym("=="), sym("is_maj"), 0],
                        [sym("if"), [sym("=="), [sym("and"), sym("dirty"), 1], 0], [sym("ret")]],
                        [sym("if"), [sym("=="), [sym("and"), sym("dirty"), 3], 0], [sym("ret")]]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("bkts"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("bkts"), 0], [sym("ret")]],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("nsz"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("ns"), 0], [sym("u>"), sym("ne"), sym("ns")]],
                                        [sym("-"), sym("ne"), sym("ns")],
                                        0
                                    ]
                                ],
                                [
                                    sym("osz"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("is_maj"), 0],
                                            [sym("!="), sym("os"), 0],
                                            [sym("u>"), sym("oe"), sym("os")]
                                        ],
                                        [sym("-"), sym("oe"), sym("os")],
                                        0
                                    ]
                                ],
                                [sym("bp"), sym("i64"), sym("bkts")],
                                [sym("bend"), sym("i64"), [sym("+"), sym("bkts"), 131072]],
                                [sym("any_surv"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("u<"), sym("bp"), sym("bend")],
                                [
                                    sym("let"),
                                    [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("cur"), 0],
                                        [
                                            sym("let"),
                                            [[sym("pa"), sym("i64"), sym("bp")]],
                                            [
                                                sym("while"),
                                                [sym("!="), sym("cur"), 0],
                                                [
                                                    sym("let"),
                                                    [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("or"),
                                                            [sym("u<"), [sym("-"), sym("cur"), sym("ns")], sym("nsz")],
                                                            [sym("u<"), [sym("-"), sym("cur"), sym("os")], sym("osz")]
                                                        ],
                                                        [
                                                            sym("let"),
                                                            [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                                                            [
                                                                sym("if"),
                                                                [sym("!="), [sym("and"), sym("hdr"), 1], 0],
                                                                [
                                                                    sym("let"),
                                                                    [[sym("mv"), sym("i64"), [sym("-"), sym("hdr"), 1]]],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0, sym("mv")],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mv")], 24, sym("nxt")],
                                                                    [sym("set!"), sym("pa"), [sym("+"), sym("mv"), 24]],
                                                                    [sym("set!"), sym("any_surv"), 1]
                                                                ],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0, sym("nxt")]
                                                            ]
                                                        ],
                                                        [sym("set!"), sym("pa"), [sym("+"), sym("cur"), 24]]
                                                    ],
                                                    [sym("set!"), sym("cur"), sym("nxt")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("bp"), [sym("+"), sym("bp"), 8]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("is_maj"), 0],
                                [sym("tc-store"), sym("weak-sym-dirty"), [sym("if"), [sym("!="), sym("any_surv"), 0], 2, 0]],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("tc-load"), sym("old-start")], 0],
                                    [sym("tc-store"), sym("weak-sym-dirty"), [sym("if"), [sym("!="), sym("any_surv"), 0], 1, 0]],
                                    [
                                        sym("tc-store"),
                                        sym("weak-sym-dirty"),
                                        [
                                            sym("if"),
                                            [sym("or"), [sym("!="), sym("any_surv"), 0], [sym("!="), [sym("and"), sym("dirty"), 2], 0]],
                                            2,
                                            0
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
            if al_truthy(uses_syms)
            else [
                sym("routine"),
                "rt_w1s_gc_sweep_syms_2gen",
                [
                    [sym("tc"), sym("i64")],
                    [sym("ns"), sym("i64")],
                    [sym("ne"), sym("i64")],
                    [sym("os"), sym("i64")],
                    [sym("oe"), sym("i64")],
                    [sym("is_maj"), sym("i64")]
                ],
                sym("->"),
                None,
                [sym("attrs"), sym("noguard")],
                [sym("ret")]
            ]
        ),
        [
            sym("routine"),
            "rt_w1s_fut_weak_sweep",
            [
                [sym("tc"), sym("i64")],
                [sym("ns"), sym("i64")],
                [sym("ne"), sym("i64")],
                [sym("os"), sym("i64")],
                [sym("oe"), sym("i64")],
                [sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_w1s_sbin_sweep",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_w1s_ring_ok",
            [[sym("ns"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_w1s_ring_leave",
            [[sym("os"), sym("i64")], [sym("oe"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_w1s_ring_cap",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_w1s_thp_hint",
            [[sym("base"), sym("i64")], [sym("sz"), sym("i64")], [sym("skip"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_w1s_thp_hint_heap",
            [[sym("base"), sym("i64")], [sym("sz"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_w1s_env_old_va_cap",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -1]
        ]
    ]
    if (not (rt_set.get("rt_w1s_gc_scan_major_loop") is None)):
        return cons(
            [
                sym("routine"),
                "rt_w1s_gc_scan_major_loop_sbin",
                [
                    [sym("scan_s"), sym("i64")],
                    [sym("to_p_in"), sym("i64")],
                    [sym("ns"), sym("i64")],
                    [sym("nsz"), sym("i64")],
                    [sym("os"), sym("i64")],
                    [sym("osz"), sym("i64")]
                ],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("tailcall"),
                    "rt_w1s_gc_scan_major_loop",
                    sym("scan_s"),
                    sym("to_p_in"),
                    sym("ns"),
                    sym("nsz"),
                    sym("os"),
                    sym("osz")
                ]
            ],
            h0
        )
    else:
        return h0

# Compact single-threaded Wasm32 symbol interner core routines (hash, hit probe, arena-safe old-gen alloc, `rt_intern_buf*`).
# local
def xa_be_wasm_diet_sym_core():
    return [
        [
            sym("routine"),
            "rt_wasm_sym_hash",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("h"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]], 0]
                    ],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                        sym("let*"),
                        [
                            [
                                sym("c0"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
                            ],
                            [
                                sym("c"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">="), sym("c0"), 65], [sym("<="), sym("c0"), 90]],
                                    [sym("+"), sym("c0"), 32],
                                    sym("c0")
                                ]
                            ]
                        ],
                        [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("c")], 1099511628211]],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 33]]]
            ]
        ],
        [
            sym("routine"),
            "rt_wasm_intern_hit",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")], [sym("h"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [
                        sym("bkts"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                    ],
                    [
                        sym("cur"),
                        sym("i64"),
                        [
                            sym("load"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), [sym("and"), sym("h"), 16383], 3]]],
                            0
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], sym("h")],
                        [
                            sym("let*"),
                            [
                                [sym("nm"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8], 2]],
                                [sym("nlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("nm")], 8]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("nlen"), sym("n")],
                                [
                                    sym("let"),
                                    [[sym("k"), sym("i64"), 0], [sym("eqp"), sym("i64"), 1]],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("k"), sym("n")],
                                        [
                                            sym("let*"),
                                            [
                                                [
                                                    sym("c0"),
                                                    sym("i64"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("k")]]
                                                ],
                                                [
                                                    sym("c"),
                                                    sym("i64"),
                                                    [
                                                        sym("if"),
                                                        [sym("and"), [sym(">="), sym("c0"), 65], [sym("<="), sym("c0"), 90]],
                                                        [sym("+"), sym("c0"), 32],
                                                        sym("c0")
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [
                                                    sym("!="),
                                                    sym("c"),
                                                    [
                                                        sym("zext"),
                                                        sym("i64"),
                                                        [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("nm"), 16]], sym("k")]
                                                    ]
                                                ],
                                                [sym("progn"), [sym("set!"), sym("eqp"), 0], [sym("break")]]
                                            ]
                                        ],
                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                    ],
                                    [sym("if"), [sym("!="), sym("eqp"), 0], [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 3]]]]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                ],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_intern_str_wasm",
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                [sym("tailcall"), "rt_str_alloc", sym("n")]
            ],
            [
                sym("let*"),
                [
                    [sym("sz"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), sym("n"), 16], 7], -8]],
                    [sym("p"), sym("i64"), [sym("call"), "rt_old_alloc", sym("sz")]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("sz"), 8], 16]],
                [sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 2]]]
            ]
        ],
        [
            sym("routine"),
            "rt_intern_link_wasm",
            [[sym("nm"), sym("val")], [sym("h"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("in_ar"), sym("i64"), [sym("if"), [sym("!="), [sym("tc-load"), sym("arena-depth")], 0], 1, 0]],
                    [
                        sym("p"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("in_ar"), 0],
                            [sym("call"), "rt_old_alloc", 32],
                            [sym("call"), "rt_alloc", 32]
                        ]
                    ],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                    [
                        sym("slot_a"),
                        sym("i64"),
                        [
                            sym("+"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0],
                            [sym("shl"), [sym("and"), sym("h"), 16383], 3]
                        ]
                    ],
                    [sym("head"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, 8216],
                [sym("store"), sym("val"), sym("pp"), 8, sym("nm")],
                [sym("store"), sym("i64"), sym("pp"), 16, sym("h")],
                [sym("store"), sym("i64"), sym("pp"), 24, sym("head")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0, sym("p")],
                [
                    sym("tc-store"),
                    sym("weak-sym-dirty"),
                    [
                        sym("or"),
                        [sym("tc-load"), sym("weak-sym-dirty")],
                        [sym("if"), [sym("!="), sym("in_ar"), 0], 2, 1]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 3]]]
            ]
        ],
        [
            sym("routine"),
            "rt_intern_buf_ptr",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("h"), sym("i64"), [sym("call"), "rt_wasm_sym_hash", sym("buf"), sym("n")]],
                    [sym("hit"), sym("val"), [sym("call"), "rt_wasm_intern_hit", sym("buf"), sym("n"), sym("h")]]
                ],
                [sym("if"), [sym("!="), [sym("val->i64"), sym("hit")], 7], [sym("ret"), sym("hit")]],
                [
                    sym("if"),
                    [sym("=="), sym("n"), 0],
                    [
                        sym("tailcall"),
                        "rt_intern_link_wasm",
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]], 0],
                        sym("h")
                    ]
                ],
                [
                    sym("if"),
                    [sym("<="), sym("n"), 512],
                    [
                        sym("let"),
                        [[sym("tmp"), sym("ptr"), [sym("alloca"), 512]], [sym("i"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("n")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("c0"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
                                    ],
                                    [
                                        sym("c"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("and"), [sym(">="), sym("c0"), 65], [sym("<="), sym("c0"), 90]],
                                            [sym("+"), sym("c0"), 32],
                                            sym("c0")
                                        ]
                                    ]
                                ],
                                [sym("store"), sym("i8"), sym("tmp"), sym("i"), [sym("trunc"), sym("i8"), sym("c")]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("nm"), sym("val"), [sym("call"), "rt_intern_str_wasm", sym("n")]]],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2], 16]],
                                sym("tmp"),
                                sym("n")
                            ],
                            [sym("tailcall"), "rt_intern_link_wasm", sym("nm"), sym("h")]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("nm"), sym("val"), [sym("call"), "rt_intern_str_wasm", sym("n")]], [sym("i"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("n")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("c0"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
                                ],
                                [
                                    sym("c"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">="), sym("c0"), 65], [sym("<="), sym("c0"), 90]],
                                        [sym("+"), sym("c0"), 32],
                                        sym("c0")
                                    ]
                                ]
                            ],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2], 16]],
                                sym("i"),
                                [sym("trunc"), sym("i8"), sym("c")]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("tailcall"), "rt_intern_link_wasm", sym("nm"), sym("h")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_intern_buf",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_intern_buf_ptr", sym("buf"), sym("n")]
        ]
    ]

# Compact single-threaded Wasm32 symbol string/range entrypoints and startup blob initializers.
# local
def xa_be_wasm_diet_sym_routines(has_cstr_num):
    tail_2 = [
        [
            sym("routine"),
            "rt_b_string_to_symbol",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]]],
                    [
                        sym("if"),
                        [sym("<="), sym("slen"), 512],
                        [sym("tailcall"), "rt_intern_buf_ptr", [sym("+"), [sym("-"), sym("ws"), 2], 16], sym("slen")]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("h"),
                                sym("i64"),
                                [sym("call"), "rt_wasm_sym_hash", [sym("+"), [sym("-"), sym("ws"), 2], 16], sym("slen")]
                            ],
                            [
                                sym("hit"),
                                sym("val"),
                                [sym("call"), "rt_wasm_intern_hit", [sym("+"), [sym("-"), sym("ws"), 2], 16], sym("slen"), sym("h")]
                            ]
                        ],
                        [sym("if"), [sym("!="), [sym("val->i64"), sym("hit")], 7], [sym("ret"), sym("hit")]],
                        [
                            sym("let"),
                            [
                                [sym("nm"), sym("val"), [sym("call"), "rt_intern_str_wasm", sym("slen")]],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("src"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]],
                                    [sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2], 16]]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("slen")],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("c0"),
                                                sym("i64"),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("src")], sym("i")]]
                                            ],
                                            [
                                                sym("c"),
                                                sym("i64"),
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym(">="), sym("c0"), 65], [sym("<="), sym("c0"), 90]],
                                                    [sym("+"), sym("c0"), 32],
                                                    sym("c0")
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i8"),
                                            [sym("i64->ptr"), sym("dst")],
                                            sym("i"),
                                            [sym("trunc"), sym("i8"), sym("c")]
                                        ],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                    ]
                                ]
                            ],
                            [sym("tailcall"), "rt_intern_link_wasm", sym("nm"), sym("h")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_str_range_to_sym",
            [[sym("s"), sym("val")], [sym("i"), sym("val")], [sym("j"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("i")]],
                    [sym("wj"), sym("i64"), [sym("val->i64"), sym("j")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wi"), 7], 0], [sym("!="), [sym("and"), sym("wj"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("si"), sym("i64"), [sym("sar"), sym("wi"), 3]],
                        [sym("sj"), sym("i64"), [sym("sar"), sym("wj"), 3]],
                        [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                        [sym("ts"), sym("i64"), [sym("and"), sym("ws"), 7]],
                        [sym("bstr"), sym("val"), sym("s")],
                        [sym("off"), sym("i64"), 0],
                        [sym("slen"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("ts"), 2],
                        [
                            sym("set!"),
                            sym("slen"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), sym("ts"), 5],
                                [
                                    sym("=="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5]], 0], 248],
                                    200
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5]]]],
                                [sym("set!"), sym("bstr"), [sym("load"), sym("val"), sym("sp"), 8]],
                                [sym("set!"), sym("off"), [sym("load"), sym("i64"), sym("sp"), 16]],
                                [sym("set!"), sym("slen"), [sym("load"), sym("i64"), sym("sp"), 24]]
                            ],
                            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("si"), 0],
                            [sym(">"), sym("si"), sym("sj")],
                            [sym(">"), sym("sj"), sym("slen")]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let"),
                        [[sym("rlen"), sym("i64"), [sym("-"), sym("sj"), sym("si")]]],
                        [
                            sym("if"),
                            [sym("<="), sym("rlen"), 512],
                            [
                                sym("tailcall"),
                                "rt_intern_buf_ptr",
                                [
                                    sym("+"),
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2], [sym("+"), 16, sym("off")]],
                                    sym("si")
                                ],
                                sym("rlen")
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("tmp"), sym("val"), [sym("call"), "rt_str_alloc", sym("rlen")]]],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("tmp")], 2], 16]],
                                [
                                    sym("i64->ptr"),
                                    [
                                        sym("+"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2], [sym("+"), 16, sym("off")]],
                                        sym("si")
                                    ]
                                ],
                                sym("rlen")
                            ],
                            [sym("tailcall"), "rt_b_string_to_symbol", sym("tmp")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_init_syms_wasm",
            [[sym("slots"), sym("i64")], [sym("cnt"), sym("i64")], [sym("blob"), sym("i64")]],
            sym("->"),
            None,
            [
                sym("let"),
                [[sym("i"), sym("i64"), 0], [sym("p"), sym("i64"), sym("blob")]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("cnt")],
                    [
                        sym("let*"),
                        [
                            [
                                sym("n"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0]]
                            ],
                            [sym("sv"), sym("val"), [sym("call"), "rt_intern_buf_ptr", [sym("+"), sym("p"), 4], sym("n")]]
                        ],
                        [
                            sym("store"),
                            sym("val"),
                            [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3]]],
                            0,
                            sym("sv")
                        ],
                        [sym("set!"), sym("p"), [sym("+"), [sym("+"), sym("p"), 4], sym("n")]],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ]
    ]
    return xa_append_fast(
        xa_be_wasm_diet_sym_core(),
        (
            cons(
                [
                    sym("routine"),
                    "rt_init_bigs_wasm",
                    [[sym("slots"), sym("i64")], [sym("cnt"), sym("i64")], [sym("blob"), sym("i64")]],
                    sym("->"),
                    None,
                    [
                        sym("let"),
                        [[sym("i"), sym("i64"), 0], [sym("p"), sym("i64"), sym("blob")]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("cnt")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("n"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0]]
                                    ],
                                    [sym("bv"), sym("val"), [sym("call"), "rt_cstr_to_num", [sym("+"), sym("p"), 4], sym("n")]]
                                ],
                                [
                                    sym("store"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3]]],
                                    0,
                                    sym("bv")
                                ],
                                [sym("set!"), sym("p"), [sym("+"), [sym("+"), sym("p"), 4], sym("n")]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ]
                ],
                tail_2
            )
            if al_truthy(has_cstr_num)
            else tail_2
        )
    )

# Compact Wasm32 `rt_init_main_tc` routine: skips `rt_sym_buckets`/`rt_intern_buf` when `uses-syms` is nil
# and skips unused nursery mmap when `uses-heap` is nil.
# local
def xa_be_wasm_diet_init_tc_routine(uses_syms, uses_heap):
    return [
        sym("routine"),
        "rt_init_main_tc",
        [[sym("argc"), sym("i64")], [sym("argv"), sym("i64")], [sym("nursery_bytes"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        (
            [
                sym("let"),
                [[sym("nur"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", sym("nursery_bytes")]]],
                [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("nur"), 0], [sym("u>"), sym("nur"), -4096]],
                    [sym("call-void"), "rt_pal_exit", 1]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("sym-addr"), "rt_semi_size"]],
                    0,
                    sym("nursery_bytes")
                ],
                [
                    sym("let"),
                    [[sym("end"), sym("i64"), [sym("+"), sym("nur"), sym("nursery_bytes")]]],
                    [sym("tc-store"), sym("nursery-start"), sym("nur")],
                    [sym("tc-store"), sym("nursery-end"), sym("end")],
                    [sym("tc-store"), sym("nursery-size"), sym("nursery_bytes")],
                    [sym("tc-store"), sym("semi-size"), sym("nursery_bytes")],
                    [sym("tc-store"), sym("ffi-saved-hp"), sym("nur")],
                    [sym("tc-store"), sym("ffi-saved-hl"), sym("end")],
                    [sym("hp-set"), sym("nur")],
                    [sym("hl-set"), sym("end")]
                ]
            ]
            if al_truthy(uses_heap)
            else [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("sym-addr"), "rt_semi_size"]],
                0,
                sym("nursery_bytes")
            ]
        ),
        [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]],
            0,
            -7046029254386353131
        ],
        [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]],
            0,
            [sym("+"), [sym("sym-addr"), "rt_str_empty"], 2]
        ],
        (
            [
                sym("progn"),
                [
                    sym("let"),
                    [[sym("tab"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 135168]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("tab"), 0], [sym("u>"), sym("tab"), -4096]],
                        [sym("call-void"), "rt_pal_exit", 1]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0, sym("tab")]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("tv"),
                            sym("val"),
                            [sym("call"), "rt_intern_buf_ptr", [sym("+"), [sym("sym-addr"), "rt_wasm_static_str_t"], 16], 1]
                        ]
                    ],
                    [sym("store"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]], 0, sym("tv")]
                ]
            ]
            if al_truthy(uses_syms)
            else [
                sym("progn"),
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_static_sym_t"]],
                    8,
                    [sym("+"), [sym("sym-addr"), "rt_wasm_static_str_t"], 2]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]],
                    0,
                    [sym("+"), [sym("sym-addr"), "rt_wasm_static_sym_t"], 3]
                ]
            ]
        ),
        [sym("tc-store"), sym("ffi-saved-hp"), [sym("hp-get")]],
        [sym("tc-store"), sym("ffi-saved-hl"), [sym("hl-get")]],
        [sym("tc-store"), sym("ffi-tramp-prev"), 1]
    ]

# Compact `rt_b_number_to_string` keeping fast portable `rt_w1n_fmt_u64` while dropping the 2.4 KiB `rt_d_w1n_i100_strs`
# table and pruning `rt_w1n_fmt_big` when `has-big` is provably false.
# local
def xa_be_wasm_diet_fmt_num_routines(has_big):
    return [
        [
            sym("routine"),
            "rt_b_number_to_string",
            [[sym("n"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("n")]]],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("w"), 7], 0],
                    [
                        sym("let"),
                        [
                            [sym("mask"), sym("i64"), [sym("sar"), sym("w"), 63]],
                            [sym("x"), sym("i64"), [sym("sar"), sym("w"), 3]]
                        ],
                        [
                            sym("tailcall"),
                            "rt_w1n_fmt_u64",
                            [sym("-"), [sym("xor"), sym("x"), sym("mask")], sym("mask")],
                            [sym("and"), sym("mask"), 1]
                        ]
                    ]
                ],
                (
                    [
                        sym("if"),
                        [sym("=="), [sym("and"), sym("w"), 7], 6],
                        [sym("tailcall"), "rt_w1n_fmt_big", sym("n")]
                    ]
                    if al_truthy(has_big)
                    else [sym("set!"), sym("w"), sym("w")]
                ),
                [sym("call-void"), "rt_err_not_num"],
                [sym("ret"), [None]]
            ]
        ]
    ]

# Compact Wasm32 `rt_w1d_strbuf_push_i64` and `rt_fbip_strbuf_push_i64` (replaces 4 KiB unrolled SWAR8).
# local
def xa_be_wasm_diet_strbuf_i64_routines():
    return [
        [
            sym("routine"),
            "rt_w1d_strbuf_push_i64",
            [[sym("sb"), sym("val")], [sym("value"), sym("val")], [sym("unique"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("x"), sym("i64"), [sym("call"), "rt_w1d_val_to_i64", sym("value")]],
                    [sym("neg"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0], 1, 0]],
                    [sym("u"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0], [sym("-"), 0, sym("x")], sym("x")]],
                    [sym("buf"), sym("ptr"), [sym("alloca"), 24]],
                    [sym("idx"), sym("i64"), 24]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("u"), 0],
                    [
                        sym("progn"),
                        [sym("set!"), sym("idx"), 23],
                        [sym("store"), sym("i8"), sym("buf"), 23, [sym("trunc"), sym("i8"), 48]]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("u"), 0],
                        [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1]],
                        [
                            sym("store"),
                            sym("i8"),
                            sym("buf"),
                            sym("idx"),
                            [sym("trunc"), sym("i8"), [sym("+"), [sym("urem"), sym("u"), 10], 48]]
                        ],
                        [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("neg"), 0],
                    [
                        sym("progn"),
                        [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1]],
                        [sym("store"), sym("i8"), sym("buf"), sym("idx"), [sym("trunc"), sym("i8"), 45]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("cnt"), sym("i64"), [sym("-"), 24, sym("idx")]]],
                    [
                        sym("let-mv"),
                        [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
                        [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("cnt"), sym("unique")],
                        [
                            sym("let"),
                            [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]]],
                            [
                                sym("memcpy"),
                                [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19]],
                                [sym("ptr+"), sym("buf"), sym("idx")],
                                sym("cnt")
                            ],
                            [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("cnt")]],
                            [sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_i64",
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
        ]
    ]

# Compact Wasm32 `rt_crc32c_sw` building its 4x256 slice-by-4 Castagnoli table lazily in BSS (0 B in `.data`, full speed).
# local
def xa_be_wasm_diet_crc32c_routines():
    return [
        [
            sym("routine"),
            "rt_crc32c_sw",
            [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tab"), sym("i64"), [sym("sym-addr"), "rt_wasm_crc32c_tab"]]],
                [
                    sym("if"),
                    [
                        sym("=="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_crc32c_init"]], 0],
                        0
                    ],
                    [
                        sym("let"),
                        [[sym("i"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 256],
                            [
                                sym("let"),
                                [[sym("c"), sym("i64"), sym("i")], [sym("k"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("k"), 8],
                                    [
                                        sym("set!"),
                                        sym("c"),
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), sym("c"), 1], 0],
                                            [sym("xor"), [sym("shr"), sym("c"), 1], 2197175160],
                                            [sym("shr"), sym("c"), 1]
                                        ]
                                    ],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                ],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("tab")],
                                    [sym("shl"), sym("i"), 2],
                                    [sym("trunc"), sym("i32"), sym("c")]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [sym("set!"), sym("i"), 0],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 256],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("c0"),
                                        sym("i64"),
                                        [
                                            sym("zext"),
                                            sym("i64"),
                                            [sym("load"), sym("i32"), [sym("i64->ptr"), sym("tab")], [sym("shl"), sym("i"), 2]]
                                        ]
                                    ],
                                    [
                                        sym("c1"),
                                        sym("i64"),
                                        [
                                            sym("xor"),
                                            [sym("shr"), sym("c0"), 8],
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [
                                                    sym("load"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), sym("tab")],
                                                    [sym("shl"), [sym("and"), sym("c0"), 255], 2]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("c2"),
                                        sym("i64"),
                                        [
                                            sym("xor"),
                                            [sym("shr"), sym("c1"), 8],
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [
                                                    sym("load"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), sym("tab")],
                                                    [sym("shl"), [sym("and"), sym("c1"), 255], 2]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("c3"),
                                        sym("i64"),
                                        [
                                            sym("xor"),
                                            [sym("shr"), sym("c2"), 8],
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [
                                                    sym("load"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), sym("tab")],
                                                    [sym("shl"), [sym("and"), sym("c2"), 255], 2]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), [sym("+"), sym("tab"), 1024]],
                                    [sym("shl"), sym("i"), 2],
                                    [sym("trunc"), sym("i32"), sym("c1")]
                                ],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), [sym("+"), sym("tab"), 2048]],
                                    [sym("shl"), sym("i"), 2],
                                    [sym("trunc"), sym("i32"), sym("c2")]
                                ],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), [sym("+"), sym("tab"), 3072]],
                                    [sym("shl"), sym("i"), 2],
                                    [sym("trunc"), sym("i32"), sym("c3")]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_crc32c_init"]], 0, 1]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("crc"), sym("i64"), [sym("xor"), [sym("and"), sym("seed"), 4294967295], 4294967295]],
                        [sym("pos"), sym("i64"), 0],
                        [sym("lim4"), sym("i64"), [sym("-"), sym("len"), 3]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("pos"), sym("lim4")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("w"),
                                    sym("i64"),
                                    [
                                        sym("xor"),
                                        sym("crc"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("base")], sym("pos")]]
                                    ]
                                ],
                                [
                                    sym("t3"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("tab"), 3072]],
                                            [sym("shl"), [sym("and"), sym("w"), 255], 2]
                                        ]
                                    ]
                                ],
                                [
                                    sym("t2"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("tab"), 2048]],
                                            [sym("shl"), [sym("and"), [sym("shr"), sym("w"), 8], 255], 2]
                                        ]
                                    ]
                                ],
                                [
                                    sym("t1"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("tab"), 1024]],
                                            [sym("shl"), [sym("and"), [sym("shr"), sym("w"), 16], 255], 2]
                                        ]
                                    ]
                                ],
                                [
                                    sym("t0"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), sym("tab")],
                                            [sym("shl"), [sym("and"), [sym("shr"), sym("w"), 24], 255], 2]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("crc"),
                                [sym("xor"), [sym("xor"), sym("t3"), sym("t2")], [sym("xor"), sym("t1"), sym("t0")]]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 4]]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("pos"), sym("len")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("b"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base")], sym("pos")]]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("crc"),
                                [
                                    sym("xor"),
                                    [sym("shr"), sym("crc"), 8],
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), sym("tab")],
                                            [sym("shl"), [sym("and"), [sym("xor"), sym("crc"), sym("b")], 255], 2]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                        ]
                    ],
                    [sym("ret"), [sym("xor"), [sym("and"), sym("crc"), 4294967295], 4294967295]]
                ]
            ]
        ]
    ]

# Compact Wasm32 `rt_b_error` formatting multi-argument user errors without native actor/JIT sandbox hooks.
# local
def xa_be_wasm_diet_error_routines():
    return [
        [
            sym("routine"),
            "rt_b_error",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("let"),
                [[sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]], [sym("i"), sym("i64"), 0]],
                [sym("call-void"), "rt_restore_heap_regs"],
                [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_err_pfx"]],
                [
                    sym("if"),
                    [sym("<="), sym("argc"), 0],
                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_msg_error"]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("if"),
                        [sym(">"), sym("i"), 0],
                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_sp"]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("a"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8, 0]],
                            [
                                sym("s"),
                                sym("val"),
                                [
                                    sym("if"),
                                    [sym("=="), [sym("and"), [sym("val->i64"), sym("a")], 7], 2],
                                    sym("a"),
                                    [sym("call"), "rt_b_format_sexp", sym("a")]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_write_cstr", 2, sym("s")]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_nl"]],
                [sym("sys-void"), sym("exit_group"), 1],
                [sym("ret")]
            ]
        ]
    ]

# Compact Wasm32 `rt_w1d_has_nan` (returns 0 when no float subtypes exist; DAG/cycle-safe compact scan otherwise).
# local
def xa_be_wasm_diet_has_nan_routines(has_flt):
    if (not al_truthy(has_flt)):
        return [
            [
                sym("routine"),
                "rt_w1d_has_nan",
                [[sym("root_w"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_w1d_eq_self_fast",
                [[sym("w"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard")],
                [sym("ret"), 1]
            ]
        ]
    else:
        return [
            [
                sym("routine"),
                "rt_wasm_nan_vis",
                [[sym("w"), sym("i64")], [sym("st"), sym("ptr")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let*"),
                    [
                        [sym("vp"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0]],
                        [sym("vc"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8]],
                        [sym("vl"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 16]]
                    ],
                    [
                        sym("if"),
                        [sym(">="), [sym("+"), sym("vl"), sym("vl")], sym("vc")],
                        [
                            sym("let*"),
                            [
                                [sym("nc"), sym("i64"), [sym("if"), [sym("=="), sym("vc"), 64], 512, [sym("shl"), sym("vc"), 1]]],
                                [sym("nv"), sym("i64"), [sym("sys"), sym("mmap"), 0, [sym("shl"), sym("nc"), 3], 3, 34, -1, 0]]
                            ],
                            [sym("if"), [sym("or"), [sym("<="), sym("nv"), 0], [sym("u>"), sym("nv"), -4096]], [sym("ret"), -1]],
                            [
                                sym("let"),
                                [[sym("j"), sym("i64"), 0], [sym("nm"), sym("i64"), [sym("-"), sym("nc"), 1]]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("j"), sym("vc")],
                                    [
                                        sym("let"),
                                        [[sym("k"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("vp")], sym("j"), 8, 0]]],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("k"), 0],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("sl"),
                                                        sym("i64"),
                                                        [sym("and"), [sym("*"), [sym("shr"), sym("k"), 3], -7046029254386353131], sym("nm")]
                                                    ]
                                                ],
                                                [
                                                    sym("while"),
                                                    [sym("!="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("nv")], sym("sl"), 8, 0], 0],
                                                    [sym("set!"), sym("sl"), [sym("and"), [sym("+"), sym("sl"), 1], sym("nm")]]
                                                ],
                                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("nv")], sym("sl"), 8, 0, sym("k")]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("vc"), 64],
                                [sym("sys-void"), sym("munmap"), sym("vp"), [sym("shl"), sym("vc"), 3]]
                            ],
                            [sym("set!"), sym("vp"), sym("nv")],
                            [sym("set!"), sym("vc"), sym("nc")],
                            [sym("store"), sym("i64"), sym("st"), 0, sym("vp")],
                            [sym("store"), sym("i64"), sym("st"), 8, sym("vc")]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("msk"), sym("i64"), [sym("-"), sym("vc"), 1]],
                            [
                                sym("sl"),
                                sym("i64"),
                                [sym("and"), [sym("*"), [sym("shr"), sym("w"), 3], -7046029254386353131], sym("msk")]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("let"),
                                [[sym("e"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("vp")], sym("sl"), 8, 0]]],
                                [sym("if"), [sym("=="), sym("e"), sym("w")], [sym("ret"), 1]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("e"), 0],
                                    [
                                        sym("progn"),
                                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("vp")], sym("sl"), 8, 0, sym("w")],
                                        [sym("store"), sym("i64"), sym("st"), 16, [sym("+"), sym("vl"), 1]],
                                        [sym("ret"), 0]
                                    ]
                                ],
                                [sym("set!"), sym("sl"), [sym("and"), [sym("+"), sym("sl"), 1], sym("msk")]]
                            ]
                        ],
                        [sym("ret"), 0]
                    ]
                ]
            ],
            [
                sym("routine"),
                "rt_wasm_nan_push",
                [[sym("w"), sym("i64")], [sym("st"), sym("ptr")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]],
                    [sym("if"), [sym("and"), [sym("!="), sym("tg"), 1], [sym("!="), sym("tg"), 5]], [sym("ret"), 0]],
                    [
                        sym("let"),
                        [
                            [sym("sp"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 24]],
                            [sym("sc"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 32]],
                            [sym("sl"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 40]]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("sl"), sym("sc")],
                            [
                                sym("let*"),
                                [
                                    [sym("nc"), sym("i64"), [sym("if"), [sym("=="), sym("sc"), 64], 512, [sym("shl"), sym("sc"), 1]]],
                                    [sym("ns"), sym("i64"), [sym("sys"), sym("mmap"), 0, [sym("shl"), sym("nc"), 3], 3, 34, -1, 0]]
                                ],
                                [sym("if"), [sym("or"), [sym("<="), sym("ns"), 0], [sym("u>"), sym("ns"), -4096]], [sym("ret"), 1]],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), sym("ns")],
                                    [sym("i64->ptr"), sym("sp")],
                                    [sym("shl"), sym("sl"), 3]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("sc"), 64],
                                    [sym("sys-void"), sym("munmap"), sym("sp"), [sym("shl"), sym("sc"), 3]]
                                ],
                                [sym("set!"), sym("sp"), sym("ns")],
                                [sym("set!"), sym("sc"), sym("nc")],
                                [sym("store"), sym("i64"), sym("st"), 24, sym("sp")],
                                [sym("store"), sym("i64"), sym("st"), 32, sym("sc")]
                            ]
                        ],
                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("sp")], sym("sl"), 8, 0, sym("w")],
                        [sym("store"), sym("i64"), sym("st"), 40, [sym("+"), sym("sl"), 1]],
                        [sym("ret"), 0]
                    ]
                ]
            ],
            [
                sym("routine"),
                "rt_w1d_has_nan",
                [[sym("root_w"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [[sym("tg0"), sym("i64"), [sym("and"), sym("root_w"), 7]]],
                    [sym("if"), [sym("and"), [sym("!="), sym("tg0"), 1], [sym("!="), sym("tg0"), 5]], [sym("ret"), 0]],
                    [
                        sym("let*"),
                        [
                            [sym("vbuf"), sym("ptr"), [sym("alloca"), 512]],
                            [sym("sbuf"), sym("ptr"), [sym("alloca"), 512]],
                            [sym("st"), sym("ptr"), [sym("alloca"), 48]],
                            [sym("res"), sym("i64"), 0]
                        ],
                        [sym("memset"), sym("vbuf"), [sym("trunc"), sym("i8"), 0], 512],
                        [sym("store"), sym("i64"), sym("st"), 0, [sym("ptr->i64"), sym("vbuf")]],
                        [sym("store"), sym("i64"), sym("st"), 8, 64],
                        [sym("store"), sym("i64"), sym("st"), 16, 0],
                        [sym("store"), sym("i64"), sym("st"), 24, [sym("ptr->i64"), sym("sbuf")]],
                        [sym("store"), sym("i64"), sym("st"), 32, 64],
                        [sym("store"), sym("i64"), sym("st"), 40, 1],
                        [sym("store"), sym("i64"), sym("sbuf"), 0, sym("root_w")],
                        [
                            sym("while"),
                            [sym(">"), [sym("load"), sym("i64"), sym("st"), 40], 0],
                            [
                                sym("let*"),
                                [
                                    [sym("sl"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("st"), 40], 1]],
                                    [
                                        sym("cur"),
                                        sym("i64"),
                                        [
                                            sym("loadx"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("load"), sym("i64"), sym("st"), 24]],
                                            sym("sl"),
                                            8,
                                            0
                                        ]
                                    ],
                                    [sym("tg"), sym("i64"), [sym("and"), sym("cur"), 7]]
                                ],
                                [sym("store"), sym("i64"), sym("st"), 40, sym("sl")],
                                [
                                    sym("if"),
                                    [sym("=="), sym("tg"), 1],
                                    [
                                        sym("let"),
                                        [[sym("vr"), sym("i64"), [sym("call"), "rt_wasm_nan_vis", sym("cur"), sym("st")]]],
                                        [sym("if"), [sym("<"), sym("vr"), 0], [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("vr"), 0],
                                            [
                                                sym("let"),
                                                [[sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]]]],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("or"),
                                                        [
                                                            sym("!="),
                                                            [sym("call"), "rt_wasm_nan_push", [sym("load"), sym("i64"), sym("pp"), 16], sym("st")],
                                                            0
                                                        ],
                                                        [
                                                            sym("!="),
                                                            [sym("call"), "rt_wasm_nan_push", [sym("load"), sym("i64"), sym("pp"), 8], sym("st")],
                                                            0
                                                        ]
                                                    ],
                                                    [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("tg"), 5],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 5]]],
                                                [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0]],
                                                [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("sub"), 216],
                                                [
                                                    sym("let"),
                                                    [[sym("fv"), sym("f64"), [sym("load"), sym("f64"), sym("op"), 8]]],
                                                    [
                                                        sym("if"),
                                                        [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                                                        [sym("progn"), [sym("set!"), sym("res"), 1], [sym("break")]]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("or"), [sym("=="), sym("sub"), 56], [sym("=="), sym("sub"), 88], [sym("=="), sym("sub"), 120]],
                                                    [
                                                        sym("let"),
                                                        [[sym("vr"), sym("i64"), [sym("call"), "rt_wasm_nan_vis", sym("cur"), sym("st")]]],
                                                        [sym("if"), [sym("<"), sym("vr"), 0], [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]],
                                                        [
                                                            sym("if"),
                                                            [sym("=="), sym("vr"), 0],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [
                                                                        sym("n"),
                                                                        sym("i64"),
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), sym("sub"), 120],
                                                                            [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8], 16], 3],
                                                                            [sym("load"), sym("i64"), sym("op"), 8]
                                                                        ]
                                                                    ],
                                                                    [sym("k"), sym("i64"), 0]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym("=="), sym("sub"), 120],
                                                                        [
                                                                            sym("!="),
                                                                            [sym("call"), "rt_wasm_nan_push", [sym("load"), sym("i64"), sym("op"), 8], sym("st")],
                                                                            0
                                                                        ]
                                                                    ],
                                                                    [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym("<"), sym("k"), sym("n")],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [
                                                                                sym("fv"),
                                                                                sym("f64"),
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("=="), sym("sub"), 88],
                                                                                    [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("op"), sym("k"), 4, 16]],
                                                                                    [sym("loadx"), sym("f64"), sym("op"), sym("k"), 8, 16]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                                                                            [sym("progn"), [sym("set!"), sym("res"), 1], [sym("break")]]
                                                                        ]
                                                                    ],
                                                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                                ],
                                                                [sym("if"), [sym("!="), sym("res"), 0], [sym("break")]]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("sub"), 168],
                                                        [
                                                            sym("let"),
                                                            [[sym("rh"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 16]]],
                                                            [
                                                                sym("if"),
                                                                [sym("and"), [sym(">"), [sym("load"), sym("i64"), sym("op"), 8], 0], [sym("!="), sym("rh"), 7]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("call"), "rt_wasm_nan_push", sym("rh"), sym("st")], 0],
                                                                    [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("or"), [sym("=="), sym("sub"), 104], [sym("=="), sym("sub"), 232]],
                                                            [
                                                                sym("let"),
                                                                [[sym("vr"), sym("i64"), [sym("call"), "rt_wasm_nan_vis", sym("cur"), sym("st")]]],
                                                                [sym("if"), [sym("<"), sym("vr"), 0], [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("vr"), 0],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [
                                                                                sym("n"),
                                                                                sym("i64"),
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("=="), sym("sub"), 104],
                                                                                    [sym("load"), sym("i64"), sym("op"), 8],
                                                                                    [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8], 16], 3]
                                                                                ]
                                                                            ],
                                                                            [sym("k"), sym("i64"), 0]
                                                                        ],
                                                                        [
                                                                            sym("while"),
                                                                            [sym("<"), sym("k"), sym("n")],
                                                                            [
                                                                                sym("if"),
                                                                                [
                                                                                    sym("!="),
                                                                                    [sym("call"), "rt_wasm_nan_push", [sym("loadx"), sym("i64"), sym("op"), sym("k"), 8, 16], sym("st")],
                                                                                    0
                                                                                ],
                                                                                [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]
                                                                            ],
                                                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                                        ],
                                                                        [sym("if"), [sym("!="), sym("res"), 0], [sym("break")]]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), sym("st"), 8], 64],
                            [
                                sym("sys-void"),
                                sym("munmap"),
                                [sym("load"), sym("i64"), sym("st"), 0],
                                [sym("shl"), [sym("load"), sym("i64"), sym("st"), 8], 3]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), sym("st"), 32], 64],
                            [
                                sym("sys-void"),
                                sym("munmap"),
                                [sym("load"), sym("i64"), sym("st"), 24],
                                [sym("shl"), [sym("load"), sym("i64"), sym("st"), 32], 3]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("res"), 4],
                            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0]]
                        ],
                        [sym("ret"), sym("res")]
                    ]
                ]
            ],
            [
                sym("routine"),
                "rt_w1d_eq_self_fast",
                [[sym("w"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]],
                    [sym("if"), [sym("and"), [sym("!="), sym("tg"), 1], [sym("!="), sym("tg"), 5]], [sym("ret"), 1]],
                    [sym("ret"), [sym("if"), [sym("=="), [sym("call"), "rt_w1d_has_nan", sym("w")], 0], 1, 0]]
                ]
            ]
        ]

# Subtype-pruned `rt_b_put` omitting unreachable typed-vector / map arms proven unconstructible in `caps`.
# local
def xa_be_wasm_diet_put_routine(caps, rt_set):
    a0 = (
        [
            [
                sym("if"),
                [sym("=="), sym("sub"), 248],
                [sym("tailcall"), "rt_b_u8_vec_set", sym("col"), sym("k"), sym("v")]
            ]
        ]
        if (al_truthy(caps.get("has-u8v")) and (not (rt_set.get("rt_b_u8_vec_set") is None)))
        else None
    )
    a1 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 184],
                [sym("tailcall"), "rt_b_i32_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            a0
        )
        if (al_truthy(caps.get("has-i32v")) and (not (rt_set.get("rt_b_i32_vec_set") is None)))
        else a0
    )
    a2 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 88],
                [sym("tailcall"), "rt_b_f32_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            a1
        )
        if (al_truthy(caps.get("has-f32v")) and (not (rt_set.get("rt_b_f32_vec_set") is None)))
        else a1
    )
    a3 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 56],
                [sym("tailcall"), "rt_b_f64_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            a2
        )
        if (al_truthy(caps.get("has-f64v")) and (not (rt_set.get("rt_b_f64_vec_set") is None)))
        else a2
    )
    a4 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 136],
                [sym("tailcall"), "rt_b_i64_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            a3
        )
        if (al_truthy(caps.get("has-i64v")) and (not (rt_set.get("rt_b_i64_vec_set") is None)))
        else a3
    )
    a5 = (
        cons(
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("=="), sym("sub"), 104],
                    [sym("=="), sym("sub"), 120],
                    [sym("=="), sym("sub"), 152]
                ],
                [sym("tailcall"), "rt_b_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            a4
        )
        if ((al_truthy(caps.get("has-vec")) or
                al_truthy(caps.get("has-f64s")) or
                al_truthy(caps.get("has-i64s"))) and
            (not (rt_set.get("rt_b_vec_set") is None)))
        else a4
    )
    a6 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 168],
                [sym("tailcall"), "rt_w1d_map_put_unchecked", sym("col"), sym("k"), sym("v")]
            ],
            a5
        )
        if (al_truthy(caps.get("has-map")) and (not (rt_set.get("rt_w1d_map_put_unchecked") is None)))
        else a5
    )
    return [
        sym("routine"),
        "rt_b_put",
        [[sym("col"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
                [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
            ],
            (
                [sym("set!"), sym("tg"), sym("tg")]
                if (a6 is None)
                else [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    cons(
                        sym("let"),
                        cons(
                            [
                                [
                                    sym("sub"),
                                    sym("i64"),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                                ]
                            ],
                            a6
                        )
                    )
                ]
            ),
            [sym("tailcall"), "rt_w1d_err_expects_val", [sym("data"), "rt_d_ef_put"], sym("w")]
        ]
    ]

# Subtype-pruned `rt_b_at` omitting unreachable typed-vector / slice / raw-struct arms proven unconstructible in `caps`.
# local
def xa_be_wasm_diet_at_routine(caps, rt_set):
    a0 = (
        [
            [
                sym("if"),
                [sym("=="), sym("sub"), 248],
                [sym("tailcall"), "rt_b_u8_vec_ref", sym("col"), sym("idx")]
            ]
        ]
        if (al_truthy(caps.get("has-u8v")) and (not (rt_set.get("rt_b_u8_vec_ref") is None)))
        else None
    )
    a1 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 184],
                [sym("tailcall"), "rt_b_i32_vec_ref", sym("col"), sym("idx")]
            ],
            a0
        )
        if (al_truthy(caps.get("has-i32v")) and (not (rt_set.get("rt_b_i32_vec_ref") is None)))
        else a0
    )
    a2 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 88],
                [sym("tailcall"), "rt_b_f32_vec_ref", sym("col"), sym("idx")]
            ],
            a1
        )
        if (al_truthy(caps.get("has-f32v")) and (not (rt_set.get("rt_b_f32_vec_ref") is None)))
        else a1
    )
    a3 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 56],
                [sym("tailcall"), "rt_b_f64_vec_ref", sym("col"), sym("idx")]
            ],
            a2
        )
        if (al_truthy(caps.get("has-f64v")) and (not (rt_set.get("rt_b_f64_vec_ref") is None)))
        else a2
    )
    a4 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 136],
                [sym("tailcall"), "rt_b_i64_vec_ref", sym("col"), sym("idx")]
            ],
            a3
        )
        if (al_truthy(caps.get("has-i64v")) and (not (rt_set.get("rt_b_i64_vec_ref") is None)))
        else a3
    )
    a5 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 200],
                [sym("tailcall"), "rt_b_slice_ref", sym("col"), sym("idx")]
            ],
            a4
        )
        if (al_truthy(caps.get("has-slice")) and (not (rt_set.get("rt_b_slice_ref") is None)))
        else a4
    )
    a6 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 152],
                [sym("tailcall"), "rt_w1d_raws_at", sym("col"), sym("idx"), 1]
            ],
            a5
        )
        if (al_truthy(caps.get("has-i64s")) and (not (rt_set.get("rt_w1d_raws_at") is None)))
        else a5
    )
    a7 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 120],
                [sym("tailcall"), "rt_w1d_raws_at", sym("col"), sym("idx"), 0]
            ],
            a6
        )
        if (al_truthy(caps.get("has-f64s")) and (not (rt_set.get("rt_w1d_raws_at") is None)))
        else a6
    )
    a8 = (
        cons(
            [sym("if"), [sym("=="), sym("sub"), 104], [sym("tailcall"), "rt_b_vec_ref", sym("col"), sym("idx")]],
            a7
        )
        if (al_truthy(caps.get("has-vec")) and (not (rt_set.get("rt_b_vec_ref") is None)))
        else a7
    )
    return [
        sym("routine"),
        "rt_b_at",
        [[sym("col"), sym("val")], [sym("idx"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
                [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
            ],
            [
                sym("if"),
                [sym("=="), sym("tg"), 2],
                [sym("tailcall"), "rt_b_char_code_at", sym("col"), sym("idx")]
            ],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("tg"), 1], [sym("=="), sym("w"), 7]],
                [sym("tailcall"), "rt_b_nth", sym("idx"), sym("col")]
            ],
            (
                [sym("set!"), sym("tg"), sym("tg")]
                if (a8 is None)
                else [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    cons(
                        sym("let"),
                        cons(
                            [
                                [
                                    sym("sub"),
                                    sym("i64"),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                                ]
                            ],
                            a8
                        )
                    )
                ]
            ),
            [sym("tailcall"), "rt_w1d_err_expects_val", [sym("data"), "rt_d_ef_at"], sym("w")]
        ]
    ]

# Subtype-pruned `rt_b_str` omitting `rt_b_f64_to_str` and `rt_b_slice_to_string` when unconstructible.
# local
def xa_be_wasm_diet_str_routine(caps, rt_set):
    a0 = (
        [[sym("if"), [sym("=="), sym("sub"), 216], [sym("tailcall"), "rt_b_f64_to_str", sym("x")]]]
        if (al_truthy(caps.get("has-f64")) and (not (rt_set.get("rt_b_f64_to_str") is None)))
        else None
    )
    a1 = (
        cons(
            [sym("if"), [sym("=="), sym("sub"), 200], [sym("tailcall"), "rt_b_slice_to_string", sym("x")]],
            a0
        )
        if (al_truthy(caps.get("has-slice")) and (not (rt_set.get("rt_b_slice_to_string") is None)))
        else a0
    )
    return [
        sym("routine"),
        "rt_b_str",
        [[sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
            ],
            [sym("if"), [sym("=="), sym("tg"), 2], [sym("ret"), sym("x")]],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("tg"), 6]],
                [sym("tailcall"), "rt_b_number_to_string", sym("x")]
            ],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("tg"), 3], [sym("=="), sym("w"), 7]],
                [sym("tailcall"), "rt_b_symbol_to_string", sym("x")]
            ],
            (
                [sym("set!"), sym("tg"), sym("tg")]
                if (a1 is None)
                else [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    cons(
                        sym("let"),
                        cons(
                            [
                                [
                                    sym("sub"),
                                    sym("i64"),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                                ]
                            ],
                            a1
                        )
                    )
                ]
            ),
            [sym("tailcall"), "rt_b_format_sexp", sym("x")]
        ]
    ]

# Subtype-pruned `rt_w1d_fmt_inner` omitting `rt_b_f64_to_str` / `rt_f64_box` when `has-f64` is nil.
# local
def xa_be_wasm_diet_fmt_inner_routine(caps, rt_set):
    f64_arm = (
        [
            sym("if"),
            [sym("=="), sym("sub"), 216],
            [sym("ret"), [sym("call-rt"), "rt_b_f64_to_str", sym("x")]]
        ]
        if (al_truthy(caps.get("has-f64")) and (not (rt_set.get("rt_b_f64_to_str") is None)))
        else [sym("set!"), sym("sub"), sym("sub")]
    )
    raws_arm = (
        [
            sym("if"),
            [sym("or"), [sym("=="), sym("sub"), 120], [sym("=="), sym("sub"), 152]],
            [
                sym("let"),
                [
                    [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8], 8], 3]],
                    [sym("rchunks"), sym("val"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_vec_open"], [None]]],
                    [sym("tot"), sym("i64"), 2],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                        sym("if"),
                        [sym(">"), sym("i"), 0],
                        [
                            sym("progn"),
                            [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_sp"], sym("rchunks")]],
                            [sym("set!"), sym("tot"), [sym("+"), sym("tot"), 1]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("oc"), sym("i64"), [sym("-"), [sym("val->i64"), sym("x")], 5]],
                            [
                                sym("el"),
                                sym("val"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("i"), 0],
                                    [sym("load"), sym("val"), [sym("i64->ptr"), sym("oc")], 8],
                                    (
                                        [
                                            sym("if"),
                                            [sym("=="), sym("sub"), 120],
                                            [
                                                sym("call"),
                                                "rt_f64_box",
                                                [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8, 8]
                                            ],
                                            [
                                                sym("call"),
                                                "rt_w1d_i64_to_val",
                                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8, 8]
                                            ]
                                        ]
                                        if (al_truthy(caps.get("has-f64s")) and (not (rt_set.get("rt_f64_box") is None)))
                                        else [
                                            sym("call"),
                                            "rt_w1d_i64_to_val",
                                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8, 8]
                                        ]
                                    )
                                ]
                            ],
                            [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("el")]]
                        ],
                        [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", sym("es"), sym("rchunks")]],
                        [
                            sym("set!"),
                            sym("tot"),
                            [
                                sym("+"),
                                sym("tot"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("es")], 2]], 8]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [
                    sym("set!"),
                    sym("rchunks"),
                    [sym("call"), "rt_b_cons", [sym("data"), "rt_d_rparen"], sym("rchunks")]
                ],
                [sym("tailcall"), "rt_w1d_join_rev_chunks", sym("rchunks"), [sym("+"), sym("tot"), 1]]
            ]
        ]
        if ((al_truthy(caps.get("has-f64s")) or al_truthy(caps.get("has-i64s"))) and
            (not (rt_set.get("rt_w1d_i64_to_val") is None)))
        else [sym("set!"), sym("sub"), sym("sub")]
    )
    return [
        sym("routine"),
        "rt_w1d_fmt_inner",
        [[sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
            sym("let*"),
            [
                [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
            ],
            [sym("if"), [sym("=="), sym("w"), 7], [sym("ret"), [sym("data"), "rt_d_nil"]]],
            [
                sym("if"),
                [sym("=="), sym("w"), [sym("val->i64"), [sym("true")]]],
                [sym("ret"), [sym("data"), "rt_d_t"]]
            ],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("tg"), 6]],
                [sym("tailcall"), "rt_b_number_to_string", sym("x")]
            ],
            [sym("if"), [sym("=="), sym("tg"), 2], [sym("tailcall"), "rt_w1d_quote_bytes", sym("x"), 0]],
            [sym("if"), [sym("=="), sym("tg"), 3], [sym("tailcall"), "rt_w1d_fmt_sym", sym("x")]],
            [sym("if"), [sym("=="), sym("tg"), 4], [sym("ret"), [sym("data"), "rt_d_clo_str"]]],
            [sym("if"), [sym("=="), sym("tg"), 1], [sym("tailcall"), "rt_w1d_fmt_list", sym("x")]],
            [
                sym("if"),
                [sym("=="), sym("tg"), 5],
                [
                    sym("let*"),
                    [
                        [sym("op_i"), sym("i64"), [sym("-"), sym("w"), 5]],
                        [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 0]],
                        [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]]
                    ],
                    f64_arm,
                    [sym("if"), [sym("=="), sym("sub"), 200], [sym("tailcall"), "rt_w1d_quote_bytes", sym("x"), 1]],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 168],
                        [
                            sym("tailcall"),
                            "rt_w1d_fmt_tag_len",
                            [sym("data"), "rt_d_fmt_map_pfx"],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 136],
                        [
                            sym("tailcall"),
                            "rt_w1d_fmt_tag_len",
                            [sym("data"), "rt_d_fmt_i64v_pfx"],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 56],
                        [
                            sym("tailcall"),
                            "rt_w1d_fmt_tag_len",
                            [sym("data"), "rt_d_fmt_f64v_pfx"],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 88],
                        [
                            sym("tailcall"),
                            "rt_w1d_fmt_tag_len",
                            [sym("data"), "rt_d_fmt_f32v_pfx"],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 184],
                        [
                            sym("tailcall"),
                            "rt_w1d_fmt_tag_len",
                            [sym("data"), "rt_d_fmt_i32v_pfx"],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 248],
                        [
                            sym("tailcall"),
                            "rt_w1d_fmt_tag_len",
                            [sym("data"), "rt_d_fmt_u8v_pfx"],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("sub"), 176], [sym("ret"), [sym("data"), "rt_d_fmt_fut"]]],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 72],
                        [
                            sym("let*"),
                            [
                                [sym("pv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]],
                                [sym("ns"), sym("val"), [sym("call"), "rt_w1d_u64_to_str", [sym("shr"), sym("pv"), 32]]],
                                [sym("ls"), sym("val"), [sym("call"), "rt_w1d_u64_to_str", [sym("and"), sym("pv"), 4294967295]]],
                                [
                                    sym("s1"),
                                    sym("val"),
                                    [sym("call"), "rt_str_append2", [sym("data"), "rt_d_fmt_pid_pfx"], sym("ns")]
                                ],
                                [sym("s2"), sym("val"), [sym("call"), "rt_str_append2", sym("s1"), [sym("data"), "rt_d_fmt_dotch"]]],
                                [sym("s3"), sym("val"), [sym("call"), "rt_str_append2", sym("s2"), sym("ls")]]
                            ],
                            [sym("tailcall"), "rt_str_append2", sym("s3"), [sym("data"), "rt_d_fmt_gt"]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 104],
                        [
                            sym("let"),
                            [
                                [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]],
                                [sym("rchunks"), sym("val"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_vec_open"], [None]]],
                                [sym("tot"), sym("i64"), 2],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("n")],
                                [
                                    sym("if"),
                                    [sym(">"), sym("i"), 0],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_sp"], sym("rchunks")]],
                                        [sym("set!"), sym("tot"), [sym("+"), sym("tot"), 1]]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("el"),
                                            sym("val"),
                                            [
                                                sym("loadx"),
                                                sym("val"),
                                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("x")], 5]],
                                                sym("i"),
                                                8,
                                                16
                                            ]
                                        ],
                                        [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("el")]]
                                    ],
                                    [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", sym("es"), sym("rchunks")]],
                                    [
                                        sym("set!"),
                                        sym("tot"),
                                        [
                                            sym("+"),
                                            sym("tot"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("es")], 2]], 8]
                                        ]
                                    ],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("rchunks"),
                                [sym("call"), "rt_b_cons", [sym("data"), "rt_d_rparen"], sym("rchunks")]
                            ],
                            [sym("tailcall"), "rt_w1d_join_rev_chunks", sym("rchunks"), [sym("+"), sym("tot"), 1]]
                        ]
                    ],
                    raws_arm
                ]
            ],
            [sym("ret"), [sym("data"), "rt_d_obj_str"]]
        ]
    ]

# Build one zero-float stub routine `(a val) (b val) -> val` raising `rt_err_not_num`.
# local
def xa_be_wasm_diet_no_f64_one(nm):
    return [
        sym("routine"),
        nm,
        [[sym("a"), sym("val")], [sym("b"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [sym("call-void"), "rt_err_not_num"],
        [sym("ret"), [None]]
    ]

# Zero-float stubs for `rt_b_f64_{add,sub,mul,div}` when `has-f64` is provably false.
# local
def xa_be_wasm_diet_no_f64_arith(rt_set):
    r0 = (
        [xa_be_wasm_diet_no_f64_one("rt_b_f64_div")]
        if (not (rt_set.get("rt_b_f64_div") is None))
        else None
    )
    r1 = (
        cons(xa_be_wasm_diet_no_f64_one("rt_b_f64_mul"), r0)
        if (not (rt_set.get("rt_b_f64_mul") is None))
        else r0
    )
    r2 = (
        cons(xa_be_wasm_diet_no_f64_one("rt_b_f64_sub"), r1)
        if (not (rt_set.get("rt_b_f64_sub") is None))
        else r1
    )
    if (not (rt_set.get("rt_b_f64_add") is None)):
        return cons(xa_be_wasm_diet_no_f64_one("rt_b_f64_add"), r2)
    else:
        return r2

# Compact HAMT map entrypoints delegating to the generic `rt_w1d_map_put_slow` / `rt_w1d_map_find_slow` routines,
# dropping ~16 KiB of duplicated 2-level unrolled native-x64 HAMT specializations while keeping exact semantics.
# local
def xa_be_wasm_diet_hamt_routines(rt_set):
    has_err = al_bool((not (rt_set.get("rt_w1d_err_not_map_val") is None)))
    p0 = (
        [
            [
                sym("routine"),
                "rt_w1d_map_put_unchecked",
                [[sym("m"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [sym("tailcall"), "rt_w1d_map_put_slow", sym("m"), sym("k"), sym("v")]
            ],
            [
                sym("routine"),
                "rt_b_map_put",
                [[sym("m"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("w"), 7], 5],
                            [
                                sym("!="),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                                168
                            ]
                        ],
                        [sym("tailcall"), "rt_w1d_err_not_map_val"]
                    ],
                    [sym("tailcall"), "rt_w1d_map_put_slow", sym("m"), sym("k"), sym("v")]
                ]
            ],
            [
                sym("routine"),
                "rt_fbip_map_put",
                [[sym("m"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [sym("tailcall"), "rt_b_map_put", sym("m"), sym("k"), sym("v")]
            ]
        ]
        if (al_truthy(has_err) and (not (rt_set.get("rt_w1d_map_put_slow") is None)))
        else None
    )
    g0 = (
        [
            [
                sym("routine"),
                "rt_b_map_get_raw",
                [[sym("m"), sym("val")], [sym("k"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [
                        [
                            sym("r"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("m")]], 11]
                        ]
                    ],
                    [sym("if"), [sym("=="), [sym("val->i64"), sym("r")], 7], [sym("ret"), [None]]],
                    [sym("tailcall"), "rt_w1d_map_find_slow", sym("r"), sym("k"), 1]
                ]
            ],
            [
                sym("routine"),
                "rt_b_map_has_raw",
                [[sym("m"), sym("val")], [sym("k"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [
                        [
                            sym("r"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("m")]], 11]
                        ]
                    ],
                    [sym("if"), [sym("=="), [sym("val->i64"), sym("r")], 7], [sym("ret"), [None]]],
                    [sym("tailcall"), "rt_w1d_map_find_slow", sym("r"), sym("k"), 2]
                ]
            ],
            [
                sym("routine"),
                "rt_b_map_get",
                [[sym("m"), sym("val")], [sym("k"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("w"), 7], 5],
                            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 168]
                        ],
                        [sym("tailcall"), "rt_w1d_err_not_map_val"]
                    ],
                    [sym("tailcall"), "rt_b_map_get_raw", sym("m"), sym("k")]
                ]
            ],
            [
                sym("routine"),
                "rt_b_map_has",
                [[sym("m"), sym("val")], [sym("k"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("w"), 7], 5],
                            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 168]
                        ],
                        [sym("tailcall"), "rt_w1d_err_not_map_val"]
                    ],
                    [sym("tailcall"), "rt_b_map_has_raw", sym("m"), sym("k")]
                ]
            ]
        ]
        if (al_truthy(has_err) and (not (rt_set.get("rt_w1d_map_find_slow") is None)))
        else None
    )
    return xa_append_fast(p0, g0)

# Keep only Alien-S override forms whose routine name was retained in shaken `rt-set`.
def xa_be_wasm_filter_present_forms(forms, rt_set, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        nm = xa_air_rt_routine_name(f)
        return xa_be_wasm_filter_present_forms(tail(forms), rt_set, (acc if (rt_set.get(nm) is None) else cons(f, acc)))

# Assemble all compact Wasm32 runtime overrides gated on presence in `rt-set` and closed-world `caps`.
def xa_be_wasm_rt_diet_overrides(caps, rt_set):
    uses_syms = al_bool((not (caps.get("uses-syms") is None)))
    uses_heap = al_bool((not (caps.get("uses-heap") is None)))
    has_cstr_num = al_bool((not (rt_set.get("rt_cstr_to_num") is None)))
    has_big = (
        al_bool((not (caps.get("has-big") is None))) and
        al_bool((not (rt_set.get("rt_w1n_fmt_big") is None)))
    )
    has_flt = (
        al_bool((not (caps.get("has-f64") is None))) or
        (
            al_bool((not (caps.get("has-f64v") is None))) or
            (al_bool((not (caps.get("has-f32v") is None))) or al_bool((not (caps.get("has-f64s") is None))))
        )
    )
    r0 = cons(
        [
            sym("routine"),
            "rt_restore_heap_regs",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
        ],
        cons(
            xa_be_wasm_diet_init_tc_routine(uses_syms, uses_heap),
            xa_append_fast(
                xa_be_wasm_diet_gc_hooks(uses_syms, rt_set),
                xa_append_fast(xa_be_wasm_diet_hamt_routines(rt_set), xa_be_wasm_diet_sym_routines(has_cstr_num))
            )
        )
    )
    r0b = (r0 if al_truthy(has_flt) else xa_append_fast(xa_be_wasm_diet_no_f64_arith(rt_set), r0))
    r0c = (
        cons(
            [
                sym("routine"),
                "rt_f64_parse_fast_raw",
                [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
            ],
            r0b
        )
        if ((not (rt_set.get("rt_f64_parse_fast_raw") is None)) and
            (not (rt_set.get("rt_w1n_f64_parse_general") is None)))
        else r0b
    )
    r1 = (
        xa_append_fast(xa_be_wasm_diet_fmt_num_routines(has_big), r0c)
        if ((not (rt_set.get("rt_b_number_to_string") is None)) and
            (not (rt_set.get("rt_w1n_fmt_u64") is None)))
        else r0c
    )
    r2 = (
        xa_append_fast(xa_be_wasm_diet_strbuf_i64_routines(), r1)
        if (not (rt_set.get("rt_w1d_strbuf_push_i64") is None))
        else r1
    )
    r3 = (
        xa_append_fast(xa_be_wasm_diet_crc32c_routines(), r2)
        if (not (rt_set.get("rt_crc32c_sw") is None))
        else r2
    )
    r4 = (
        xa_append_fast(xa_be_wasm_diet_error_routines(), r3)
        if ((not (rt_set.get("rt_b_error") is None)) and (not (rt_set.get("rt_b_format_sexp") is None)))
        else r3
    )
    r5 = (
        xa_append_fast(xa_be_wasm_diet_has_nan_routines(has_flt), r4)
        if (not (rt_set.get("rt_w1d_has_nan") is None))
        else r4
    )
    r6 = (
        cons(xa_be_wasm_diet_put_routine(caps, rt_set), r5)
        if ((not (rt_set.get("rt_b_put") is None)) and
            (not (rt_set.get("rt_w1d_err_expects_val") is None)))
        else r5
    )
    r7 = (
        cons(xa_be_wasm_diet_at_routine(caps, rt_set), r6)
        if ((not (rt_set.get("rt_b_at") is None)) and
            (not (rt_set.get("rt_w1d_err_expects_val") is None)) and
            (not (rt_set.get("rt_b_char_code_at") is None)) and
            (not (rt_set.get("rt_b_nth") is None)))
        else r6
    )
    r8 = (
        cons(xa_be_wasm_diet_str_routine(caps, rt_set), r7)
        if ((not (rt_set.get("rt_b_str") is None)) and
            (not (rt_set.get("rt_b_number_to_string") is None)) and
            (not (rt_set.get("rt_b_symbol_to_string") is None)) and
            (not (rt_set.get("rt_b_format_sexp") is None)))
        else r7
    )
    if ((not (rt_set.get("rt_w1d_fmt_inner") is None)) and
        (not (rt_set.get("rt_w1d_fmt_sym") is None)) and
        (not (rt_set.get("rt_w1d_fmt_list") is None)) and
        (not (rt_set.get("rt_w1d_fmt_tag_len") is None)) and
        (not (rt_set.get("rt_w1d_quote_bytes") is None)) and
        (not (rt_set.get("rt_w1d_join_rev_chunks") is None)) and
        (not (rt_set.get("rt_w1d_u64_to_str") is None))):
        return cons(xa_be_wasm_diet_fmt_inner_routine(caps, rt_set), r8)
    else:
        return r8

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
                            (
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
                            )(xa_be_wasm_op(src, svt, None, fx, mc, acc))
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
        if ((idx >= np) and
            al_equal(sc.get(idx), 1) and
            al_equal(gc.get(idx), 1) and
            (tc.get(idx) is None) and
            pairp(rest) and
            (not pairp(head(rest))) and
            al_num_eq(head(rest), 32)):
            r2 = xa_obj_wasm_pp_uleb(tail(rest), 0, 1)
            if al_num_eq(head(r2), idx):
                return xa_be_wasm_peep_rw(tail(r2), np, gc, sc, tc, acc)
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
        ["__wasm_chk32_off", ["i64", "i64"], ["i32"], [126, 126], [127]]
    ]

# Body of `__wasm_pro_nat` / `__wasm_pro_nat_ng`: 1-arg shadow-frame prologue for framed `N=0, alloca=0` functions.
# local
def xa_be_wasm_pro_nat_body(ng, mc):
    lim = (xa_be_wasm_shadow_lo() if al_truthy(ng) else xa_be_wasm_shadow_soft())
    err = ("rt_wasm_stack_trap" if al_truthy(ng) else "rt_sb_stack_err")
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

