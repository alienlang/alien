// [Alien pure view (rust) | 39 fns, 0 structs | 2 effectful]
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Keep the scaffolding readiness query until all SIMD128 lowering has moved to this shard.
pub fn xa_be_wasm_vec_ready_p() -> Val {
    None
}

/// Select the exact fused helper at the AIR precision; subtraction is a distinct operation, not a negation.
// local
fn xa_be_wasm_fma_helper(f32p: Val, sub_p: Val) -> Val {
    if al_truthy(&(sub_p)) {
        if al_truthy(&(f32p)) {
            "rt_fmsub_soft_f32"
        } else {
            "rt_fmsub_soft_f64"
        }
    } else if al_truthy(&(f32p)) {
        "rt_fma_soft_f32"
    } else {
        "rt_fma_soft_f64"
    }
}

/// Lower scalar fused add or c - a*b without an intermediate floating-point operation or width change.
pub fn xa_be_wasm_emit_fma(ins: Val, sub_p: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let d = head(xa_air_inst_dsts(ins));
    let f32p = (xa_be_wasm_tyname(xa_air_v_dst_type(d)) == "f32");
    let vt = (if al_truthy(&(f32p)) { 125 } else { 124 });
    let r = xa_be_wasm_ops(xa_air_inst_args(ins), vec![vt, vt, vt], fx, mc, acc);
    let a = xa_obj_wasm_call(xa_be_wasm_fidx(xa_be_wasm_fma_helper(f32p, sub_p), tail(r)), head(r));
    cons(xa_be_wasm_set(xa_air_v_dst_name(d), vt, fx, a), tail(r))
}

/// Map both FP16 shapes to the same exact bit-conversion ABI.
// local
fn xa_be_wasm_f16_helper(widen_p: Val) -> Val {
    if al_truthy(&(widen_p)) {
        "rt_f16_to_f32"
    } else {
        "rt_f32_to_f16"
    }
}

/// Convert a raw half word or a binary32 value without routing through binary64.
pub fn xa_be_wasm_emit_f16(ins: Val, widen_p: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let d = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
    let r = xa_be_wasm_op(
        head(xa_air_inst_args(ins)),
        (if al_truthy(&(widen_p)) { 126 } else { 125 }),
        None,
        fx,
        mc,
        acc
    );
    let a = xa_obj_wasm_call(xa_be_wasm_fidx(xa_be_wasm_f16_helper(widen_p), tail(r)), head(r));
    cons(xa_be_wasm_set(d, (if al_truthy(&(widen_p)) { 125 } else { 126 }), fx, a), tail(r))
}

/// Push one native-width lane without promoting f32 or altering its bit pattern.
// local
fn xa_be_wasm_lane(op: Val, code: Val, k: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r = xa_be_wasm_op(op, 123, None, fx, mc, acc);
    cons(xa_obj_wasm_simd_lane(code, k, head(r)), tail(r))
}

/// Rebuild a fused float vector by applying the exact scalar helper independently to each lane.
// local
fn xa_be_wasm_vfma_lanes(args: Val, f32p: Val, k: Val, n: Val, call_idx: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (k >= n) {
        cons(acc, mc)
    } else {
        let code = (if al_truthy(&(f32p)) { 31 } else { 33 });
        let ra = xa_be_wasm_lane(nth(0, args), code, k, fx, mc, acc);
        let rb = xa_be_wasm_lane(nth(1, args), code, k, fx, tail(ra), head(ra));
        let rc = xa_be_wasm_lane(nth(2, args), code, k, fx, tail(rb), head(rb));
        let a = xa_obj_wasm_simd_lane(
            (if al_truthy(&(f32p)) { 32 } else { 34 }),
            k,
            xa_obj_wasm_call(call_idx, head(rc))
        );
        xa_be_wasm_vfma_lanes(args, f32p, al_wrap((k + 1)), n, call_idx, fx, tail(rc), a)
    }
}

/// Lower integer v.fma lanes as a wrapping product and wrapping sum.
// local
fn xa_be_wasm_vfma_int(args: Val, ety: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let a = nth(0, args);
    let b = nth(1, args);
    let r0 = if (ety == "i8") {
        xa_be_wasm_emit_v_i8mul(a, b, fx, mc, acc)
    } else {
        xa_be_wasm_vpush2(a, b, xa_be_wasm_vbin_code("v.mul", ety), fx, mc, acc)
    };
    let r1 = xa_be_wasm_op(nth(2, args), 123, None, fx, tail(r0), head(r0));
    cons(xa_obj_wasm_simd(xa_be_wasm_vbin_code("v.add", ety), head(r1)), tail(r1))
}

/// Select lane-wise exact float fusion or the existing wrapping integer behavior for v.fma.
pub fn xa_be_wasm_emit_vfma(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let d = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
    let vi = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(head(args), fx));
    let ety = head(vi);
    let r = if al_truthy(&(xa_be_wasm_vfl_p(ety))) {
        {
            let f32p = (ety == "f32");
            let idx = xa_be_wasm_fidx(xa_be_wasm_fma_helper(f32p, None), mc);
            let r0 = xa_be_wasm_op(head(args), 123, None, fx, mc, acc);
            xa_be_wasm_vfma_lanes(args, f32p, 0, nth(1, vi), idx, fx, tail(r0), head(r0))
        }
    } else {
        xa_be_wasm_vfma_int(args, ety, fx, mc, acc)
    };
    cons(xa_be_wasm_set(d, 123, fx, head(r)), tail(r))
}

/// Widen four unsigned half-word patterns from the selected half of the source vector.
// local
fn xa_be_wasm_vf16_widen(src: Val, base: Val, k: Val, idx: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (k >= 4) {
        cons(acc, mc)
    } else {
        let r = xa_be_wasm_lane(src, 25, al_wrap((base + k)), fx, mc, acc);
        let a = xa_obj_wasm_simd_lane(32, k, xa_obj_wasm_call(idx, cons(173, head(r))));
        xa_be_wasm_vf16_widen(src, base, al_wrap((k + 1)), idx, fx, tail(r), a)
    }
}

/// Round four binary32 lanes and insert the returned half words at the given result offset.
// local
fn xa_be_wasm_vf16_narrow(src: Val, base: Val, k: Val, idx: Val, fx: Val, mc: Val, acc: Val) -> Val {
    if (k >= 4) {
        cons(acc, mc)
    } else {
        let r = xa_be_wasm_lane(src, 31, k, fx, mc, acc);
        let a = xa_obj_wasm_simd_lane(26, al_wrap((base + k)), cons(167, xa_obj_wasm_call(idx, head(r))));
        xa_be_wasm_vf16_narrow(src, base, al_wrap((k + 1)), idx, fx, tail(r), a)
    }
}

/// Build the FP16 SIMD result entirely on the operand stack, without raw shadow-stack scratch.
pub fn xa_be_wasm_emit_vf16(ins: Val, widen_p: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let d = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
    let idx = xa_be_wasm_fidx(xa_be_wasm_f16_helper(widen_p), mc);
    let a0 = xa_obj_wasm_simd_bytes(12, xa_be_wasm_vconst_rep(0, 8, 2, None), acc);
    let r = if al_truthy(&(widen_p)) {
        xa_be_wasm_vf16_widen(head(args), al_wrap((4 * xa_air_v_op_arg1(nth(1, args)))), 0, idx, fx, mc, a0)
    } else {
        {
            let lo = xa_be_wasm_vf16_narrow(head(args), 0, 0, idx, fx, mc, a0);
            xa_be_wasm_vf16_narrow(nth(1, args), 4, 0, idx, fx, tail(lo), head(lo))
        }
    };
    cons(xa_be_wasm_set(d, 123, fx, head(r)), tail(r))
}

/// Push a signed byte dot's four pair sums from the selected half of both inputs.
// local
fn xa_be_wasm_sdot_byte_half(a: Val, b: Val, extend: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let ra = xa_be_wasm_op(a, 123, None, fx, mc, acc);
    let rb = xa_be_wasm_op(b, 123, None, fx, tail(ra), xa_obj_wasm_simd(extend, head(ra)));
    cons(xa_obj_wasm_simd(186, xa_obj_wasm_simd(extend, head(rb))), tail(rb))
}

/// Combine the selected pair sums across both halves; recompute the dots to avoid scratch locals.
// local
fn xa_be_wasm_sdot_byte_shuffle(a: Val, b: Val, mask: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let lo = xa_be_wasm_sdot_byte_half(a, b, 135, fx, mc, acc);
    let hi = xa_be_wasm_sdot_byte_half(a, b, 136, fx, tail(lo), head(lo));
    cons(xa_obj_wasm_simd_bytes(13, mask, head(hi)), tail(hi))
}

/// Lower signed dot and add the i32x4 accumulator with wrapping SIMD128 addition.
pub fn xa_be_wasm_emit_vsdot(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let a = nth(1, args);
    let b = nth(2, args);
    let d0 = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
    let ety = head(xa_be_wasm_vinfo(xa_be_wasm_vop_ty(a, fx)));
    let r0 = xa_be_wasm_op(head(args), 123, None, fx, mc, acc);
    let r = if (ety == "i16") {
        xa_be_wasm_vpush2(a, b, 186, fx, tail(r0), head(r0))
    } else {
        {
            let ev = xa_be_wasm_sdot_byte_shuffle(a, b, vec![0, 1, 2, 3, 8, 9, 10, 11, 16, 17, 18, 19, 24, 25, 26, 27], fx, tail(r0), head(r0));
            let od = xa_be_wasm_sdot_byte_shuffle(a, b, vec![4, 5, 6, 7, 12, 13, 14, 15, 20, 21, 22, 23, 28, 29, 30, 31], fx, tail(ev), head(ev));
            cons(xa_obj_wasm_simd(174, head(od)), tail(od))
        }
    };
    cons(xa_be_wasm_set(d0, 123, fx, xa_obj_wasm_simd(174, head(r))), tail(r))
}

/// Lower one zero-argument AIR-L SIMD test body with the ordinary function encoder and memory-check stub.
pub fn xa_be_wasm_sdot_fixture_bytes(src: Val) -> Val {
    let parsed = xa_air_parse_str(src);
    let m = (if al_truthy(&(xa_air_err_p(parsed))) { panic!("{}", tail(parsed)) } else { tail(parsed) });
    let ok = xa_air_verify_mod_opts(m, true);
    let fns = if al_truthy(&(head(ok))) {
        xa_air_mod_funcs(m)
    } else {
        panic!("{}", xa_air_drv_join_errs(nth(1, ok), ""))
    };
    let infos = map_put(map_put(map_put(HashMap::new(), "rt_wasm_oob_trap", vec![0]), "rt_wasm_stack_trap", vec![0]), "__wasm_chk16_off", vec![2]);
    let mc = map_put(map_put(HashMap::new(), "nogc", HashMap::new()), "fns", infos);
    let chk = nth(1, xa_be_wasm_stub_body("__wasm_chk16_off", mc));
    xa_obj_wasm_emit(
        vec![
            cons(sym("types"), vec![vec![None, vec![126]], vec![None, None], vec![vec![126, 126], vec![127]]]),
            cons(sym("imports"), vec![vec!["host", "trap", 1], vec!["host", "unused", 1]]),
            cons(sym("funcs"), vec![vec![2, None, reverse(chk)], xa_be_wasm_simd_fn(head(fns), 0, 0, mc)]),
            cons(sym("memory"), vec![19, 19]),
            cons(sym("globals"), xa_be_wasm_globals(1245184, 0, 0, mc)),
            cons(sym("exports"), vec![vec!["check", 0, 3], vec!["memory", 2, 0]])
        ]
    )
}

/// Use the production shaker and emitter for raw SIMD tests that require exact runtime fallbacks.
// local
// !caps: (!io !try !jit)
fn xa_be_wasm_fpx_fixture_bytes(src: Val) -> Val {
    let parsed = xa_air_parse_str(src);
    let raw = (if al_truthy(&(xa_air_err_p(parsed))) { panic!("{}", tail(parsed)) } else { tail(parsed) });
    let verified = xa_air_m4b_require_verified(xa_air_verify_mod_opts(raw, true));
    let td = xa_tgt_lookup("wasm32-unknown-unknown");
    let p = xa_obj_prep_lmod(
        vec![
            vec![sym("extern-c"), sym("dummy"), "dummy", None, sym("->"), sym("i64")],
            vec![sym("def"), sym("noop"), None, sym("!ffi"), vec![sym("dummy")]]
        ],
        td,
        None,
        "",
        None,
        None,
        "all",
        true,
        None,
        None,
        None,
        None
    );
    let prepared = nth(1, p);
    let m = xa_air_mk_mod(
        "fixture",
        xa_air_mod_data(prepared),
        xa_append_fast(xa_air_mod_funcs(raw), xa_air_mod_funcs(prepared)),
        cons("privileged", xa_air_mod_attrs(prepared))
    );
    xa_be_wasm_compile_mod(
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
}

/// Write the signed-dot encoding fixture or a full-runtime FP regression fixture.
// !caps: (!io !fs !try !jit)
pub fn xa_be_wasm_sdot_fixture_cli() -> Val {
    let args = xa_obj_cli_after_dd(sys_argv());
    let src = read_file(head(args));
    xa_obj_write_file(
        nth(1, args),
        if al_truthy(&(nth(2, args))) {
            xa_be_wasm_fpx_fixture_bytes(src)
        } else {
            xa_be_wasm_sdot_fixture_bytes(src)
        }
    );
    0
}

/// Resolve and validate wasm32 linear-memory limits and import mode, returning `(list init-pages max-pages import-p)`.
/// The maximum must hold the static image plus the startup heap (xa-be-wasm-init-heap-pages), and an imported memory
/// owns the `env.memory` import name, which no function import of `imports` may reuse (the module could never link).
/// Placed in this shard to keep xa_be_wasm.aln below the 3,000-line file cap.
pub fn xa_be_wasm_mem_plan(image_pages: Val, wasi: Val, imports: Val, mc: Val) -> Val {
    let raw_max = xa_be_wasm_o(mc, "max-pages");
    let max_pages = (if numberp(raw_max) { raw_max } else { xa_be_wasm_max_pages() });
    let _mchk = if ((max_pages < 1) || (max_pages > 65536)) {
        panic!("{}", concat("xa-be-wasm: invalid max-pages ", max_pages.to_string(), " (expected 1..65536)"))
    } else {
        true
    };
    let imp_mem = (!(xa_be_wasm_o(mc, "import-memory")).is_none());
    let _ichk = if (al_truthy(&(imp_mem)) && al_truthy(&(wasi))) {
        panic!("{}", "xa-be-wasm: --wasm-import-memory is only supported on wasm32-web (wasm32-unknown-unknown)")
    } else {
        true
    };
    let _cchk = if (al_truthy(&(imp_mem)) && al_truthy(&(xa_be_wasm_env_import_p(imports, "memory")))) {
        panic!("{}", concat("xa-be-wasm: --wasm-import-memory reserves the env.memory import, but extern-c symbol ", "\"memory\" also imports env.memory (rename the extern-c symbol)"))
    } else {
        true
    };
    let raw_min = xa_be_wasm_o(mc, "min-pages");
    let min_pages = (if numberp(raw_min) { raw_min } else { (if (max_pages < 128) { max_pages } else { 128 }) });
    let _nchk = if ((min_pages < 1) || (min_pages > max_pages)) {
        panic!("{}", concat("xa-be-wasm: min-pages (", min_pages.to_string(), ") exceeds max-pages (", max_pages.to_string(), ")"))
    } else {
        true
    };
    let init_pages = (if (image_pages > min_pages) { image_pages } else { min_pages });
    let need_pages = al_wrap((image_pages + xa_be_wasm_init_heap_pages(mc)));
    if (image_pages >= max_pages) {
        panic!("{}", concat("xa-be-wasm: static image (", image_pages.to_string(), " pages) meets or exceeds wasm32 memory maximum (", max_pages.to_string(), " pages)"));
    } else if (need_pages > max_pages) {
        panic!("{}", concat("xa-be-wasm: wasm32 memory maximum (", max_pages.to_string(), " pages) cannot hold the static image (", image_pages.to_string(), " pages) plus the runtime startup heap; it needs at least ", need_pages.to_string(), " pages"));
    } else {
        vec![init_pages, max_pages, imp_mem]
    }
}

/// Whole 64 KiB pages the runtime maps above the static image while it starts (rt_init_main_tc): the --gc-size
/// nursery and the 135168-byte symbol table. A smaller maximum builds a module whose initialization always fails.
pub fn xa_be_wasm_init_heap_pages(mc: Val) -> Val {
    let nb = xa_be_wasm_mg(mc, "nursery");
    al_div(al_wrap((al_wrap(((if numberp(nb) { nb } else { 4194304 }) + 135168)) + 65535)), 65536)
}

/// True when an import entry of `imps` (`(module field ...)`) is `env.<field>`.
pub fn xa_be_wasm_env_import_p(imps: Val, field: Val) -> Val {
    if imps.is_none() {
        None
    } else if ((nth(0, head(imps)) == "env") && (nth(1, head(imps)) == field)) {
        true
    } else {
        xa_be_wasm_env_import_p(tail(imps), field)
    }
}

/// Scan one forward unresolved Wasm body for direct call/ref targets (`call`/`return_call`/`ref.func`/`tbr`) and
/// data-label placeholders (`a32`/`a64`), returning `(cons targets refs)`.
pub fn xa_be_wasm_scan_rec_body(xs: Val, oob_fidx: Val, tgs: Val, refs: Val) -> Val {
    if xs.is_none() {
        cons(tgs, refs)
    } else if pairp(head(xs)) {
        let h = head(head(xs));
        if (al_eq(h, sym("a32")) || al_eq(h, sym("a64"))) {
            xa_be_wasm_scan_rec_body(tail(xs), oob_fidx, tgs, cons(nth(1, head(xs)), refs))
        } else if al_eq(h, sym("tbr")) {
            xa_be_wasm_scan_rec_body(tail(xs), oob_fidx, cons(oob_fidx, tgs), refs)
        } else {
            xa_be_wasm_scan_rec_body(tail(xs), oob_fidx, tgs, refs)
        }
    } else if ((head(xs) == 16) || (head(xs) == 18) || (head(xs) == 210)) {
        let r = xa_obj_wasm_pp_uleb(tail(xs), 0, 1);
        xa_be_wasm_scan_rec_body(tail(r), oob_fidx, cons(head(r), tgs), refs)
    } else {
        xa_be_wasm_scan_rec_body(head(xa_obj_wasm_pp_copy_imm(head(xs), tail(xs), None)), oob_fidx, tgs, refs)
    }
}

/// Scan all pre-finished records starting at index `idx`, building `(cons callmap refmap)`.
pub fn xa_be_wasm_scan_recs(recs: Val, idx: Val, oob_fidx: Val, cmap: Val, rmap: Val) -> Val {
    if recs.is_none() {
        cons(cmap, rmap)
    } else {
        let sr = xa_be_wasm_scan_rec_body(reverse(nth(4, head(recs))), oob_fidx, None, None);
        xa_be_wasm_scan_recs(tail(recs), al_wrap((idx + 1)), oob_fidx, map_put(cmap, idx, head(sr)), map_put(rmap, idx, tail(sr)))
    }
}

/// First non-label opcode in a forward data block, or -1 if none.
// local
fn xa_be_wasm_blk_first_op(ins: Val) -> Val {
    if ins.is_none() {
        -1
    } else if (head(head(ins)) == 0) {
        xa_be_wasm_blk_first_op(tail(ins))
    } else {
        head(head(ins))
    }
}

/// Finalize one reversed data block with its leading align directives, enforcing align8 before quad/zero payloads.
// local
fn xa_be_wasm_finalize_blk(al_rev: Val, body_rev: Val) -> Val {
    let body = reverse(body_rev);
    let fop = xa_be_wasm_blk_first_op(body);
    if pairp(al_rev) {
        xa_append_fast(reverse(al_rev), body)
    } else if ((fop == 46) || (fop == 47) || (fop == 49)) {
        cons(vec![50], body)
    } else {
        body
    }
}

/// True when reversed block body `body` contains any data payload op (anything other than label/align8/align16).
// local
fn xa_be_wasm_body_has_payload_p(body: Val) -> Val {
    if body.is_none() {
        None
    } else {
        let op = head(head(body));
        if ((op == 0) || (op == 50) || (op == 51)) {
            xa_be_wasm_body_has_payload_p(tail(body))
        } else {
            true
        }
    }
}

/// Split normalized data IR into atomic `(list labels insts)` blocks, keeping `rt_static_roots_start..end` contiguous.
/// Fails closed if any data payload appears without a preceding label.
pub fn xa_be_wasm_split_data_blocks(ins: Val, al: Val, lbls: Val, body: Val, in_roots: Val, acc: Val) -> Val {
    if ins.is_none() {
        if (pairp(body) && lbls.is_none()) {
            panic!("{}", "xa-be-wasm-split-data-blocks: unlabeled data item");
        } else {
            reverse((if pairp(lbls) { cons(vec![lbls, xa_be_wasm_finalize_blk(al, body)], acc) } else { acc }))
        }
    } else {
        let x = head(ins);
        let op = head(x);
        if al_truthy(&(in_roots)) {
            let lbls1 = (if (op == 0) { cons(nth(1, x), lbls) } else { lbls });
            let body1 = cons(x, body);
            if ((op == 0) && (nth(1, x) == "rt_static_roots_end")) {
                xa_be_wasm_split_data_blocks(tail(ins), None, None, None, None, cons(vec![lbls1, xa_be_wasm_finalize_blk(al, body1)], acc))
            } else {
                xa_be_wasm_split_data_blocks(tail(ins), al, lbls1, body1, true, acc)
            }
        } else if ((op == 50) || (op == 51)) {
            if al_truthy(&(xa_be_wasm_body_has_payload_p(body))) {
                if lbls.is_none() {
                    panic!("{}", "xa-be-wasm-split-data-blocks: unlabeled data item");
                } else {
                    xa_be_wasm_split_data_blocks(tail(ins), vec![x], None, None, None, cons(vec![lbls, xa_be_wasm_finalize_blk(al, body)], acc))
                }
            } else if pairp(body) {
                xa_be_wasm_split_data_blocks(tail(ins), al, lbls, cons(x, body), None, acc)
            } else {
                xa_be_wasm_split_data_blocks(tail(ins), cons(x, al), lbls, body, None, acc)
            }
        } else if (op == 0) {
            let nm = nth(1, x);
            if (nm == "rt_static_roots_start") {
                if (pairp(body) && lbls.is_none()) {
                    panic!("{}", "xa-be-wasm-split-data-blocks: unlabeled data item");
                } else {
                    let acc1 = (if pairp(lbls) { cons(vec![lbls, xa_be_wasm_finalize_blk(al, body)], acc) } else { acc });
                    xa_be_wasm_split_data_blocks(tail(ins), (if pairp(body) { None } else { al }), vec![nm], vec![x], true, acc1)
                }
            } else if al_truthy(&(xa_be_wasm_body_has_payload_p(body))) {
                if lbls.is_none() {
                    panic!("{}", "xa-be-wasm-split-data-blocks: unlabeled data item");
                } else {
                    xa_be_wasm_split_data_blocks(tail(ins), None, vec![nm], vec![x], None, cons(vec![lbls, xa_be_wasm_finalize_blk(al, body)], acc))
                }
            } else {
                xa_be_wasm_split_data_blocks(tail(ins), al, cons(nm, lbls), cons(x, body), None, acc)
            }
        } else if lbls.is_none() {
            panic!("{}", concat("xa-be-wasm-split-data-blocks: unlabeled data item op ", op.to_string()));
        } else {
            xa_be_wasm_split_data_blocks(tail(ins), al, lbls, cons(x, body), None, acc)
        }
    }
}

/// True when any label in `lbls` is present in `ref`.
// local
fn xa_be_wasm_blk_live_p(lbls: Val, ref_: Val) -> Val {
    if lbls.is_none() {
        None
    } else if (!ref_.get(head(lbls)).is_none()) {
        true
    } else {
        xa_be_wasm_blk_live_p(tail(lbls), ref_)
    }
}

/// Collect quad-label references from every block in `blks` that is currently live in `ref`.
// local
fn xa_be_wasm_filter_blks_refs(blks: Val, ref_: Val) -> Val {
    if blks.is_none() {
        ref_
    } else {
        let b = head(blks);
        xa_be_wasm_filter_blks_refs(tail(blks), if al_truthy(&(xa_be_wasm_blk_live_p(head(b), ref_))) {
            xa_be_wasm_collect_data_refs(nth(1, b), ref_)
        } else {
            ref_
        })
    }
}

/// Flatten instructions of all live blocks in `blks` in original emission order.
pub fn xa_be_wasm_flatten_live_blks(blks: Val, ref_: Val, acc: Val) -> Val {
    if blks.is_none() {
        reverse(acc)
    } else {
        let b = head(blks);
        xa_be_wasm_flatten_live_blks(tail(blks), ref_, if al_truthy(&(xa_be_wasm_blk_live_p(head(b), ref_))) {
            xa_rev_prepend(nth(1, b), acc)
        } else {
            acc
        })
    }
}

/// Insert every string in `xs` into label-set map `m`.
// local
fn xa_be_wasm_put_lbls(xs: Val, m: Val) -> Val {
    if xs.is_none() {
        m
    } else {
        xa_be_wasm_put_lbls(tail(xs), map_put(m, head(xs), true))
    }
}

/// Add all data-label references of reachable function indices `ks` from `rmap` into `ref`.
// local
fn xa_be_wasm_add_fidx_refs(ks: Val, rmap: Val, ref_: Val) -> Val {
    if ks.is_none() {
        ref_
    } else {
        xa_be_wasm_add_fidx_refs(tail(ks), rmap, xa_be_wasm_put_lbls(rmap.get(head(ks)), ref_))
    }
}

/// Compute least-fixpoint data reachability across `rt-blks`, `raw-blks`, `fnclos`, and `strs`.
// local
fn xa_be_wasm_data_fix(mod_: Val, funord: Val, strord: Val, rt_blks: Val, raw_blks: Val, ref_: Val) -> Val {
    let ref1 = xa_be_wasm_filter_blks_refs(rt_blks, ref_);
    let ref2 = xa_be_wasm_filter_blks_refs(raw_blks, ref1);
    let used_clos = xa_be_wasm_used_fnclos(funord, mod_, ref2, None);
    let used_strs = xa_be_wasm_used_strs(strord, mod_, ref2, None);
    let ref3 = xa_be_wasm_collect_data_refs(
        xa_norm_insts(reverse(xa_emit_data_fnclos(used_clos, mod_, None))),
        ref2
    );
    let ref4 = xa_be_wasm_collect_data_refs(xa_norm_insts(reverse(xa_emit_data_strs(used_strs, mod_, None))), ref3);
    if (ref4.len() > ref_.len()) {
        xa_be_wasm_data_fix(mod_, funord, strord, rt_blks, raw_blks, ref4)
    } else {
        vec![ref4, used_strs, used_clos]
    }
}

/// Scan closure-thunk bodies for any newly reached code labels in `ks`, collecting new call targets and data refs.
// local
fn xa_be_wasm_scan_code_thunks(ks: Val, mc3: Val, oob_fidx: Val, seen_th: Val, tgs: Val, refs: Val) -> Val {
    if ks.is_none() {
        vec![seen_th, tgs, refs]
    } else {
        let fnm = xa_be_wasm_code_lbl_name(head(ks), mc3);
        if (fnm.is_none() || (!seen_th.get(fnm).is_none())) {
            xa_be_wasm_scan_code_thunks(tail(ks), mc3, oob_fidx, seen_th, tgs, refs)
        } else {
            let sr = xa_be_wasm_scan_rec_body(reverse(xa_be_wasm_thunk_body(fnm, mc3)), oob_fidx, tgs, refs);
            xa_be_wasm_scan_code_thunks(tail(ks), mc3, oob_fidx, map_put(seen_th, fnm, true), head(sr), tail(sr))
        }
    }
}

/// Scan pre-allocated dynamic-closure thunks in `ord` for initial call targets and data refs.
// local
fn xa_be_wasm_scan_dyn_thunks(ord: Val, mc3: Val, oob_fidx: Val, seen_th: Val, tgs: Val, refs: Val) -> Val {
    if ord.is_none() {
        vec![seen_th, tgs, refs]
    } else {
        let fnm = head(ord);
        if (!seen_th.get(fnm).is_none()) {
            xa_be_wasm_scan_dyn_thunks(tail(ord), mc3, oob_fidx, seen_th, tgs, refs)
        } else {
            let sr = xa_be_wasm_scan_rec_body(reverse(xa_be_wasm_thunk_body(fnm, mc3)), oob_fidx, tgs, refs);
            xa_be_wasm_scan_dyn_thunks(tail(ord), mc3, oob_fidx, map_put(seen_th, fnm, true), head(sr), tail(sr))
        }
    }
}

/// Filter `tgs` to function indices not yet present in `seen`.
// local
fn xa_be_wasm_unseen_tgs(tgs: Val, seen: Val, acc: Val) -> Val {
    if tgs.is_none() {
        acc
    } else if (!seen.get(head(tgs)).is_none()) {
        xa_be_wasm_unseen_tgs(tail(tgs), seen, acc)
    } else {
        xa_be_wasm_unseen_tgs(tail(tgs), seen, cons(head(tgs), acc))
    }
}

/// Iterate joint function + data + closure-thunk reachability to a fixed point.
// local
fn xa_be_wasm_joint_loop(roots: Val, seen: Val, seen_th: Val, ref_: Val, cmap: Val, rmap: Val, mod_: Val, funord: Val, strord: Val, rt_blks: Val, raw_blks: Val, mc3: Val, oob_fidx: Val) -> Val {
    let seen1 = xa_obj_wasm_pp_reach(roots, cmap, seen);
    let ref1 = xa_be_wasm_add_fidx_refs(map_keys(seen1), rmap, ref_);
    let df = xa_be_wasm_data_fix(mod_, funord, strord, rt_blks, raw_blks, ref1);
    let ref2 = nth(0, df);
    let tr = xa_be_wasm_scan_code_thunks(map_keys(ref2), mc3, oob_fidx, seen_th, None, None);
    let seen_th2 = nth(0, tr);
    let new_tgs = xa_be_wasm_unseen_tgs(nth(1, tr), seen1, None);
    let ref3 = xa_be_wasm_put_lbls(nth(2, tr), ref2);
    if (pairp(new_tgs) || (ref3.len() > ref2.len())) {
        xa_be_wasm_joint_loop(new_tgs, seen1, seen_th2, ref3, cmap, rmap, mod_, funord, strord, rt_blks, raw_blks, mc3, oob_fidx)
    } else {
        vec![seen1, ref3, nth(1, df), nth(2, df)]
    }
}

/// Jointly shake wasm32 functions, runtime `.data`, pooled raw data, static closures, and interned strings.
/// Returns `(list segs amap ffi-base ffi-limit mmap-base mc4 live-seen)`.
pub fn xa_be_wasm_layout_data_shaken(pre_recs: Val, nimp: Val, export_fidxs: Val, bclo_refs: Val, mc3: Val) -> Val {
    let mod_ = mc3.get("cmod");
    let oob_fidx = xa_be_wasm_fidx("rt_wasm_oob_trap", mc3);
    let sr = xa_be_wasm_scan_recs(pre_recs, nimp, oob_fidx, HashMap::new(), HashMap::new());
    let dt = xa_be_wasm_scan_dyn_thunks(mc3.get("thunk-ord"), mc3, oob_fidx, HashMap::new(), export_fidxs, None);
    let rt_blks = xa_be_wasm_split_data_blocks(xa_norm_insts(xa_be_wasm_rt_data(bclo_refs)), None, None, None, None, None);
    let owndata = xa_be_wasm_own_data();
    let rbigs = reverse(xa_cmod_xcmbigord(mod_));
    let rsyms = reverse(xa_cmod_xcmsymord(mod_));
    let d7 = {
        let __th_1 = xa_asm(None, label("xa_user_globals_start"), label("xa_const_globals_start"));
        let __th_2 = xa_emit_data_bigslots(rbigs, mod_, __th_1);
        let __th_3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod_)), mod_, __th_2);
        let __th_4 = xa_emit_data_symslots(rsyms, mod_, __th_3);
        let __th_5 = xa_asm_lbl("xa_const_globals_end", __th_4);
        let __th_6 = xa_asm_lbl("xa_mut_globals_start", __th_5);
        let __th_7 = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod_)), mod_, __th_6);
        let __th_8 = xa_asm_lbl("xa_mut_globals_end", __th_7);
        let __th_9 = xa_asm_lbl("xa_user_globals_end", __th_8);
        let __th_10 = xa_emit_data_symstrs(rsyms, mod_, __th_9);
        xa_emit_data_bigstrs(rbigs, mod_, __th_10)
    };
    let tail_rev = {
        let __th_1 = xa_asm(None, label("xa_exports_table"));
        let __th_2 = xa_emit_data_exports_body(xa_export_names_for(mod_), mod_, __th_1);
        let __th_3 = xa_emit_exports_term_onto(__th_2);
        xa_emit_data_prof_table(mod_, __th_3)
    };
    let raw_blks = xa_be_wasm_split_data_blocks(xa_norm_insts(xa_air_pool_raw_data(xa_cmod_xcmdata(mod_))), None, None, None, None, None);
    let base_ref = {
        let __th_1 = map_put(map_put(map_put(HashMap::new(), "rt_static_roots_start", true), "rt_str_empty", true), "rt_semi_size", true);
        let __th_2 = xa_be_wasm_put_lbls(nth(2, dt), __th_1);
        let __th_3 = xa_be_wasm_collect_data_refs(owndata, __th_2);
        let __th_4 = xa_be_wasm_collect_data_refs(xa_norm_insts(reverse(d7)), __th_3);
        xa_be_wasm_collect_data_refs(xa_norm_insts(reverse(tail_rev)), __th_4)
    };
    let jf = xa_be_wasm_joint_loop(nth(1, dt), HashMap::new(), nth(0, dt), base_ref, head(sr), tail(sr), mod_, xa_cmod_xcmfunord(mod_), reverse(xa_cmod_xcmstrord(mod_)), rt_blks, raw_blks, mc3, oob_fidx);
    let live_seen = nth(0, jf);
    let ref_final = nth(1, jf);
    let rtdata = xa_be_wasm_flatten_live_blks(rt_blks, ref_final, None);
    let raw_kept = xa_be_wasm_flatten_live_blks(raw_blks, ref_final, None);
    let udata = {
        let __th_1 = d7;
        let __th_2 = xa_emit_data_strs(nth(2, jf), mod_, __th_1);
        let __th_3 = xa_rev_prepend(raw_kept, __th_2);
        let __th_4 = xa_emit_data_fnclos(nth(3, jf), mod_, __th_3);
        let __th_5 = xa_rev_prepend(reverse(tail_rev), __th_4);
        let __th_6 = reverse(__th_5);
        xa_norm_insts(__th_6)
    };
    let data_all = xa_append_fast(rtdata, xa_append_fast(udata, owndata));
    let base = xa_be_wasm_data_base(mc3);
    let p1 = xa_be_wasm_data_pass1(data_all, base, HashMap::new());
    let ffi_base = xa_be_wasm_align(head(p1), 65536);
    let ffi_limit = (ffi_base + xa_be_wasm_ffi_size(mc3));
    let mmap_base = ffi_limit;
    let amap = {
        let __th_1 = tail(p1);
        let __th_2 = xa_be_wasm_mput("rt_wasm_scratch_cells", xa_be_wasm_scratch(mc3), __th_1);
        let __th_3 = xa_be_wasm_mput("rt_wasm_mmap_base", mmap_base, __th_2);
        let __th_4 = xa_be_wasm_mput("rt_wasm_ffi_base", ffi_base, __th_3);
        xa_be_wasm_mput("rt_wasm_ffi_limit", ffi_limit, __th_4)
    };
    let p2 = xa_be_wasm_data_pass2(data_all, base, amap, mc3, None);
    let segs = xa_be_wasm_segments(reverse(head(p2)), base);
    vec![segs, amap, ffi_base, ffi_limit, mmap_base, tail(p2), live_seen]
}

/// Finish live records and thunks into post-processed funcs; provably unreachable pre-recs become empty stubs.
pub fn xa_be_wasm_finish_funcs_live(recs: Val, idx: Val, thunk_base: Val, live_seen: Val, amap: Val, mc: Val, acc: Val, names: Val) -> Val {
    if recs.is_none() {
        vec![reverse(acc), mc, reverse(names)]
    } else {
        let r = head(recs);
        if ((idx < thunk_base) && live_seen.get(idx).is_none()) {
            xa_be_wasm_finish_funcs_live(tail(recs), al_wrap((idx + 1)), thunk_base, live_seen, amap, mc, cons(vec![0, None, None, None, None], acc), cons(nth(0, r), names))
        } else {
            let tr = xa_be_wasm_type_idx(nth(1, r), nth(2, r), mc);
            let pp = xa_obj_wasm_pp_body(
                xa_be_wasm_resolve_body(nth(4, r), amap, None),
                xa_obj_wasm_len(nth(1, r)),
                nth(3, r),
                nth(2, r),
                xa_be_wasm_fidx("rt_wasm_oob_trap", mc)
            );
            xa_be_wasm_finish_funcs_live(tail(recs), al_wrap((idx + 1)), thunk_base, live_seen, amap, tail(tr), cons(vec![head(tr), nth(2, pp), nth(0, pp), nth(1, pp), nth(3, pp)], acc), cons(nth(0, r), names))
        }
    }
}

