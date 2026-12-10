// [Alien pure view (rust) | 172 fns, 0 structs | 3 effectful]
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

/// Scan one forward unresolved Wasm body for direct call/ref targets (`call`/`return_call`/`ref.func`/`tbr`),
/// data-label placeholders (`a32`/`a64`), and lazy thunk-slot placeholders (`tslot`).
pub fn xa_be_wasm_scan_rec_body(xs: Val, oob_fidx: Val, tgs: Val, refs: Val, tns: Val) -> Val {
    if xs.is_none() {
        vec![tgs, refs, tns]
    } else if pairp(head(xs)) {
        let h = head(head(xs));
        if (al_eq(h, sym("a32")) || al_eq(h, sym("a64"))) {
            xa_be_wasm_scan_rec_body(tail(xs), oob_fidx, tgs, cons(nth(1, head(xs)), refs), tns)
        } else if al_eq(h, sym("tslot")) {
            xa_be_wasm_scan_rec_body(tail(xs), oob_fidx, tgs, refs, cons(nth(1, head(xs)), tns))
        } else if al_eq(h, sym("tbr")) {
            xa_be_wasm_scan_rec_body(tail(xs), oob_fidx, cons(oob_fidx, tgs), refs, tns)
        } else {
            xa_be_wasm_scan_rec_body(tail(xs), oob_fidx, tgs, refs, tns)
        }
    } else if ((head(xs) == 16) || (head(xs) == 18) || (head(xs) == 210)) {
        let r = xa_obj_wasm_pp_uleb(tail(xs), 0, 1);
        xa_be_wasm_scan_rec_body(tail(r), oob_fidx, cons(head(r), tgs), refs, tns)
    } else {
        xa_be_wasm_scan_rec_body(head(xa_obj_wasm_pp_copy_imm(head(xs), tail(xs), None)), oob_fidx, tgs, refs, tns)
    }
}

/// Scan all pre-finished records starting at index `idx`, building `(list callmap refmap tslotmap)`.
pub fn xa_be_wasm_scan_recs(recs: Val, idx: Val, oob_fidx: Val, cmap: Val, rmap: Val, tmap: Val) -> Val {
    if recs.is_none() {
        vec![cmap, rmap, tmap]
    } else {
        let sr = xa_be_wasm_scan_rec_body(reverse(nth(4, head(recs))), oob_fidx, None, None, None);
        xa_be_wasm_scan_recs(tail(recs), al_wrap((idx + 1)), oob_fidx, map_put(cmap, idx, nth(0, sr)), map_put(rmap, idx, nth(1, sr)), map_put(tmap, idx, nth(2, sr)))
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

/// Collect all lazy thunk-slot function names referenced by reachable function indices `ks` via `tmap`.
// local
fn xa_be_wasm_add_fidx_thunks(ks: Val, tmap: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        xa_be_wasm_add_fidx_thunks(tail(ks), tmap, xa_rev_prepend(tmap.get(head(ks)), acc))
    }
}

/// Scan closure-thunk bodies for newly reached function names `fnms`, threading `(list seen-th ord-rev tgs refs)`.
// local
fn xa_be_wasm_scan_thunks_list(fnms: Val, mc3: Val, oob_fidx: Val, seen_th: Val, ord_rev: Val, tgs: Val, refs: Val) -> Val {
    if fnms.is_none() {
        vec![seen_th, ord_rev, tgs, refs]
    } else {
        let fnm = head(fnms);
        if (fnm.is_none() || (!seen_th.get(fnm).is_none())) {
            xa_be_wasm_scan_thunks_list(tail(fnms), mc3, oob_fidx, seen_th, ord_rev, tgs, refs)
        } else {
            let sr = xa_be_wasm_scan_rec_body(reverse(xa_be_wasm_thunk_body(fnm, mc3)), oob_fidx, tgs, refs, None);
            xa_be_wasm_scan_thunks_list(xa_append_fast(nth(2, sr), tail(fnms)), mc3, oob_fidx, map_put(seen_th, fnm, true), cons(fnm, ord_rev), nth(0, sr), nth(1, sr))
        }
    }
}

/// Map reachable data labels `ks` that name code labels to their AIR function names onto `acc`.
// local
fn xa_be_wasm_code_lbls_to_fnms(ks: Val, mc3: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let fnm = xa_be_wasm_code_lbl_name(head(ks), mc3);
        xa_be_wasm_code_lbls_to_fnms(tail(ks), mc3, (if fnm.is_none() { acc } else { cons(fnm, acc) }))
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

/// Iterate joint function + data + lazy closure-thunk reachability to a fixed point.
// local
fn xa_be_wasm_joint_loop(roots: Val, seen: Val, seen_th: Val, ord_rev: Val, ref_: Val, cmap: Val, rmap: Val, tmap: Val, mod_: Val, funord: Val, strord: Val, rt_blks: Val, raw_blks: Val, mc3: Val, oob_fidx: Val) -> Val {
    let seen1 = xa_obj_wasm_pp_reach(roots, cmap, seen);
    let ks = map_keys(seen1);
    let ref1 = xa_be_wasm_add_fidx_refs(ks, rmap, ref_);
    let df = xa_be_wasm_data_fix(mod_, funord, strord, rt_blks, raw_blks, ref1);
    let ref2 = nth(0, df);
    let th_cands = xa_be_wasm_code_lbls_to_fnms(map_keys(ref2), mc3, xa_be_wasm_add_fidx_thunks(ks, tmap, None));
    let tr = xa_be_wasm_scan_thunks_list(th_cands, mc3, oob_fidx, seen_th, ord_rev, None, None);
    let seen_th2 = nth(0, tr);
    let ord_rev2 = nth(1, tr);
    let new_tgs = xa_be_wasm_unseen_tgs(nth(2, tr), seen1, None);
    let ref3 = xa_be_wasm_put_lbls(nth(3, tr), ref2);
    if (pairp(new_tgs) || (ref3.len() > ref2.len()) || (seen_th2.len() > seen_th.len())) {
        xa_be_wasm_joint_loop(new_tgs, seen1, seen_th2, ord_rev2, ref3, cmap, rmap, tmap, mod_, funord, strord, rt_blks, raw_blks, mc3, oob_fidx)
    } else {
        vec![seen1, ref3, nth(1, df), nth(2, df), reverse(ord_rev2)]
    }
}

/// Allocate final closure table slots 1..N in deterministic order for all surviving reached thunks.
// local
fn xa_be_wasm_alloc_thunks(fnms: Val, mc: Val) -> Val {
    if fnms.is_none() {
        mc
    } else {
        xa_be_wasm_alloc_thunks(tail(fnms), tail(xa_be_wasm_thunk_slot(head(fnms), mc)))
    }
}

/// Filter public export names to functions whose static closure label is already live in `ref-final`.
// local
fn xa_be_wasm_filter_live_exports(names: Val, mod_: Val, ref_final: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let clbl = xa_clo_lbl_of(head(frec), fname, mod_);
        xa_be_wasm_filter_live_exports(tail(names), mod_, ref_final, (if (!ref_final.get(clbl).is_none()) { cons(fname, acc) } else { acc }))
    }
}

/// Emit zero-initialized 8-byte slots for `xsym_*` / `xq_*` so the active data segment skips the zero run.
// local
fn xa_be_wasm_emit_zero_slots(ents: Val, pfx: Val, mod_: Val, acc: Val) -> Val {
    if ents.is_none() {
        acc
    } else {
        xa_be_wasm_emit_zero_slots(tail(ents), pfx, mod_, xa_asm(acc, label(xa_obj_sym(pfx, head(head(ents)), mod_)), quad_data(0)))
    }
}

/// Emit a packed byte blob of `(u32-le len, raw bytes)` entries for startup symbol or BigInt loops.
// local
fn xa_be_wasm_emit_packed_blob(ents: Val, acc: Val) -> Val {
    if ents.is_none() {
        acc
    } else {
        let s = tail(head(ents));
        let n = s.len();
        let b0 = (n & 255);
        let b1 = ((n >> 8) & 255);
        let b2 = ((n >> 16) & 255);
        let b3 = ((n >> 24) & 255);
        let hdr = bytes_concat(vec![bytes_byte(b0), bytes_byte(b1), bytes_byte(b2), bytes_byte(b3)]);
        xa_be_wasm_emit_packed_blob(tail(ents), cons(vec![48, s], cons(vec![48, hdr], acc)))
    }
}

/// Build the globals/slots/blobs prefix `d7` for live BigInts, quotes, symbols, and mutable globals.
// local
fn xa_be_wasm_build_d7(mod_: Val, lbigs: Val, lquos: Val, lsyms: Val) -> Val {
    let d0 = {
        let __th_1 = xa_asm(None, label("xa_user_globals_start"), label("xa_const_globals_start"));
        let __th_2 = xa_asm_lbl("xa_wasm_big_slots_start", __th_1);
        let __th_3 = xa_be_wasm_emit_zero_slots(lbigs, "xbig_", mod_, __th_2);
        let __th_4 = xa_be_wasm_emit_zero_slots(lquos, "xq_", mod_, __th_3);
        let __th_5 = xa_asm_lbl("xa_wasm_sym_slots_start", __th_4);
        let __th_6 = xa_be_wasm_emit_zero_slots(lsyms, "xsym_", mod_, __th_5);
        let __th_7 = xa_asm_lbl("xa_const_globals_end", __th_6);
        let __th_8 = xa_asm_lbl("xa_mut_globals_start", __th_7);
        let __th_9 = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod_)), mod_, __th_8);
        let __th_10 = xa_asm_lbl("xa_mut_globals_end", __th_9);
        xa_asm_lbl("xa_user_globals_end", __th_10)
    };
    let d1 = if lsyms.is_none() {
        d0
    } else {
        cons(vec![50], xa_be_wasm_emit_packed_blob(lsyms, xa_asm(d0, label("xa_wasm_sym_blob"))))
    };
    let d2 = if lbigs.is_none() {
        d1
    } else {
        cons(vec![50], xa_be_wasm_emit_packed_blob(lbigs, xa_asm(d1, label("xa_wasm_big_blob"))))
    };
    d2
}

/// Build `xa_exports_table` (only for live static closures) and `xa_prof_table` strictly when referenced in `ref-final`.
// local
fn xa_be_wasm_build_tail_rev(mod_: Val, ref_final: Val) -> Val {
    let t0 = if ref_final.get("xa_exports_table").is_none() {
        None
    } else {
        {
            let __th_1 = xa_asm(None, label("xa_exports_table"));
            let __th_2 = xa_emit_data_exports_body(
                xa_be_wasm_filter_live_exports(xa_export_names_for(mod_), mod_, ref_final, None),
                mod_,
                __th_1
            );
            xa_emit_exports_term_onto(__th_2)
        }
    };
    if ref_final.get("xa_prof_table").is_none() {
        t0
    } else {
        xa_emit_data_prof_table(mod_, t0)
    }
}

/// Jointly shake wasm32 functions, runtime `.data`, pooled raw data, static closures, and interned strings.
/// Returns `(list segs amap ffi-base ffi-limit mmap-base mc4 live-seen)`.
pub fn xa_be_wasm_layout_data_shaken(pre_recs: Val, nimp: Val, export_fidxs: Val, bclo_refs: Val, mc3: Val) -> Val {
    let mod_ = mc3.get("cmod");
    let oob_fidx = xa_be_wasm_fidx("rt_wasm_oob_trap", mc3);
    let sr = xa_be_wasm_scan_recs(pre_recs, nimp, oob_fidx, HashMap::new(), HashMap::new(), HashMap::new());
    let rt_blks = xa_be_wasm_split_data_blocks(xa_norm_insts(xa_be_wasm_rt_data(bclo_refs)), None, None, None, None, None);
    let owndata = xa_be_wasm_own_data();
    let d7 = xa_be_wasm_build_d7(mod_, mc3.get("live-bigs"), mc3.get("live-quos"), mc3.get("live-syms"));
    let raw_blks = xa_be_wasm_split_data_blocks(xa_norm_insts(xa_air_pool_raw_data(xa_cmod_xcmdata(mod_))), None, None, None, None, None);
    let base_ref = {
        let __th_1 = map_put(map_put(map_put(HashMap::new(), "rt_static_roots_start", true), "rt_str_empty", true), "rt_semi_size", true);
        let __th_2 = xa_be_wasm_collect_data_refs(owndata, __th_1);
        xa_be_wasm_collect_data_refs(xa_norm_insts(reverse(d7)), __th_2)
    };
    let jf = xa_be_wasm_joint_loop(export_fidxs, HashMap::new(), HashMap::new(), None, base_ref, nth(0, sr), nth(1, sr), nth(2, sr), mod_, xa_cmod_xcmfunord(mod_), reverse(xa_cmod_xcmstrord(mod_)), rt_blks, raw_blks, mc3, oob_fidx);
    let live_seen = nth(0, jf);
    let ref_final = nth(1, jf);
    let mc3b = xa_be_wasm_alloc_thunks(nth(4, jf), mc3);
    let tail_rev = xa_be_wasm_build_tail_rev(mod_, ref_final);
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
    let base = xa_be_wasm_data_base(mc3b);
    let p1 = xa_be_wasm_data_pass1(data_all, base, HashMap::new());
    let ffi_base = xa_be_wasm_align(head(p1), 65536);
    let ffi_limit = (ffi_base + xa_be_wasm_ffi_size(mc3b));
    let mmap_base = ffi_limit;
    let amap = {
        let __th_1 = tail(p1);
        let __th_2 = xa_be_wasm_mput("rt_wasm_scratch_cells", xa_be_wasm_scratch(mc3b), __th_1);
        let __th_3 = xa_be_wasm_mput("rt_wasm_mmap_base", mmap_base, __th_2);
        let __th_4 = xa_be_wasm_mput("rt_wasm_ffi_base", ffi_base, __th_3);
        xa_be_wasm_mput("rt_wasm_ffi_limit", ffi_limit, __th_4)
    };
    let p2 = xa_be_wasm_data_pass2(data_all, base, amap, mc3b, None);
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
            let np = xa_obj_wasm_len(nth(1, r));
            let res0 = xa_be_wasm_resolve_body(nth(4, r), amap, mc.get("thunks"), None);
            let res1 = xa_be_wasm_peep_setget(res0, np);
            let pp = xa_obj_wasm_pp_body(res1, np, nth(3, r), nth(2, r), xa_be_wasm_fidx("rt_wasm_oob_trap", mc));
            xa_be_wasm_finish_funcs_live(tail(recs), al_wrap((idx + 1)), thunk_base, live_seen, amap, tail(tr), cons(vec![head(tr), nth(2, pp), nth(0, pp), nth(1, pp), nth(3, pp)], acc), cons(nth(0, r), names))
        }
    }
}

/// Map every user function label (flbl and clbl) in `fn-lbl-map` back to its AIR function name.
// local
fn xa_be_wasm_ufn_lbl_rev(flm: Val, ks: Val, m: Val) -> Val {
    if ks.is_none() {
        m
    } else {
        let nm = head(ks);
        let h = flm.get(nm);
        if h.is_none() {
            xa_be_wasm_ufn_lbl_rev(flm, tail(ks), m)
        } else {
            let m1 = (if stringp(nth(0, h)) { map_put(m, nth(0, h), nm) } else { m });
            let m2 = (if stringp(nth(1, h)) { map_put(m1, nth(1, h), nm) } else { m1 });
            xa_be_wasm_ufn_lbl_rev(flm, tail(ks), m2)
        }
    }
}

/// Resolve an AIR callee or label string `s` to a user function name in `ufn-set`, or nil.
// local
fn xa_be_wasm_ufn_resolve(s: Val, ufn_set: Val, lbl_rev: Val) -> Val {
    if (!stringp(s)) {
        None
    } else if (!ufn_set.get(s).is_none()) {
        s
    } else {
        let hit = lbl_rev.get(s);
        if (stringp(hit) && (!ufn_set.get(hit).is_none())) {
            hit
        } else {
            None
        }
    }
}

/// Collect user function names referenced by instructions `i..n-1` of a block.
// local
fn xa_be_wasm_ufn_scan_insts(insts: Val, i: Val, n: Val, ufn_set: Val, lbl_rev: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        let cand = (if ((op == "call") || (op == "call.u") || (op == "h.clo.new")) { xa_air_v_callee_name(args) } else { (if (op == "l.sym.addr") { xa_air_v_op_arg1(head(args)).to_string() } else { None }) });
        let hit = (if cand.is_none() { None } else { xa_be_wasm_ufn_resolve(cand, ufn_set, lbl_rev) });
        xa_be_wasm_ufn_scan_insts(insts, al_wrap((i + 1)), n, ufn_set, lbl_rev, (if hit.is_none() { acc } else { cons(hit, acc) }))
    }
}

/// Collect user function names referenced by blocks `bi..nb-1` (instructions and terminators).
// local
fn xa_be_wasm_ufn_scan_blks(blks: Val, bi: Val, nb: Val, ufn_set: Val, lbl_rev: Val, acc: Val) -> Val {
    if (bi >= nb) {
        acc
    } else {
        let b = xa_air_v_blk_at(blks, bi);
        let insts = xa_air_blk_insts(b);
        let a1 = xa_be_wasm_ufn_scan_insts(insts, 0, xa_air_v_ninsts(insts), ufn_set, lbl_rev, acc);
        let tm = xa_air_blk_term(b);
        let op = (if tm.is_none() { "" } else { xa_air_term_op(tm).to_string() });
        let hit = if ((op == "tailcall") || (op == "tailcall.u")) {
            xa_be_wasm_ufn_resolve(xa_air_v_callee_name(xa_air_term_args(tm)), ufn_set, lbl_rev)
        } else {
            None
        };
        xa_be_wasm_ufn_scan_blks(blks, al_wrap((bi + 1)), nb, ufn_set, lbl_rev, (if hit.is_none() { a1 } else { cons(hit, a1) }))
    }
}

/// Worklist DFS marking every user function transitively reachable from `wl`.
// local
fn xa_be_wasm_ufn_reach(wl: Val, seen: Val, fn_map: Val, ufn_set: Val, lbl_rev: Val) -> Val {
    if wl.is_none() {
        seen
    } else if (!seen.get(head(wl)).is_none()) {
        xa_be_wasm_ufn_reach(tail(wl), seen, fn_map, ufn_set, lbl_rev)
    } else {
        let nm = head(wl);
        let f = fn_map.get(nm);
        let blks = (if f.is_none() { None } else { xa_air_fn_blocks(f) });
        let refs = if blks.is_none() {
            None
        } else {
            xa_be_wasm_ufn_scan_blks(blks, 0, xa_air_v_nblks(blks), ufn_set, lbl_rev, None)
        };
        xa_be_wasm_ufn_reach(xa_rev_prepend(refs, tail(wl)), map_put(seen, nm, true), fn_map, ufn_set, lbl_rev)
    }
}

/// Index AIR functions by name into `(cons name->fn name->t)`.
// local
fn xa_be_wasm_index_fns(fns: Val, fn_m: Val, set_m: Val) -> Val {
    if fns.is_none() {
        cons(fn_m, set_m)
    } else {
        let f = head(fns);
        let nm = xa_air_fn_name(f);
        xa_be_wasm_index_fns(tail(fns), map_put(fn_m, nm, f), map_put(set_m, nm, true))
    }
}

/// Collect export-c Alien target names into root list `acc`.
// local
fn xa_be_wasm_exp_targets(exps: Val, acc: Val) -> Val {
    if exps.is_none() {
        acc
    } else {
        xa_be_wasm_exp_targets(tail(exps), cons(xa_ffi_exp_alien_fn(head(exps)), acc))
    }
}

/// Filter AIR functions to those marked in `seen`, preserving module order.
// local
fn xa_be_wasm_filter_air_fns(fns: Val, seen: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        let f = head(fns);
        xa_be_wasm_filter_air_fns(tail(fns), seen, (if seen.get(xa_air_fn_name(f)).is_none() { acc } else { cons(f, acc) }))
    }
}

/// Shake dead user AIR functions from Wasm32 entry roots (`main`/`xa-cli-main`, `top-fn`, `export-c` targets) before
/// runtime lowering so dead user modules never pull in runtime routines, symbols, or quotes.
pub fn xa_be_wasm_shake_user_lmod(lmod: Val, cmod: Val, top_fn: Val, fn_lbl_map: Val, lib_p: Val, exps: Val) -> Val {
    let ufns = xa_air_mod_funcs(lmod);
    let idx = xa_be_wasm_index_fns(ufns, HashMap::new(), HashMap::new());
    let fn_m = head(idx);
    let ufn_set = tail(idx);
    let lbl_rev = xa_be_wasm_ufn_lbl_rev(fn_lbl_map, map_keys(fn_lbl_map), HashMap::new());
    let r0 = xa_be_wasm_exp_targets(exps, None);
    let r1 = if ((!xa_cmod_xcmtops(cmod).is_none()) && stringp(top_fn) && (!ufn_set.get(top_fn).is_none())) {
        cons(top_fn, r0)
    } else {
        r0
    };
    let r2 = (if al_truthy(&(lib_p)) { r1 } else { (if (!ufn_set.get("xa-cli-main").is_none()) { cons("xa-cli-main", r1) } else { (if (!ufn_set.get("main").is_none()) { cons("main", r1) } else { r1 }) }) });
    let seen = xa_be_wasm_ufn_reach(r2, HashMap::new(), fn_m, ufn_set, lbl_rev);
    let kept = xa_be_wasm_filter_air_fns(ufns, seen, None);
    xa_air_mk_mod(xa_air_mod_name(lmod), xa_air_mod_data(lmod), kept, xa_air_mod_attrs(lmod))
}

/// True when string `s` contains substring `needle`.
// local
fn xa_be_wasm_str_has_p(s: Val, needle: Val) -> Val {
    (stringp(s) && (string_find(s, needle, 0) >= 0))
}

/// Mark all optional subtypes conservatively present (used when a dynamic allocation header is seen).
// local
fn xa_be_wasm_caps_all_subtypes(m: Val) -> Val {
    let __th_1 = m;
    let __th_2 = xa_be_wasm_mput("uses-heap", true, __th_1);
    let __th_3 = xa_be_wasm_mput("has-f64", true, __th_2);
    let __th_4 = xa_be_wasm_mput("has-f32v", true, __th_3);
    let __th_5 = xa_be_wasm_mput("has-f64v", true, __th_4);
    let __th_6 = xa_be_wasm_mput("has-i32v", true, __th_5);
    let __th_7 = xa_be_wasm_mput("has-i64v", true, __th_6);
    let __th_8 = xa_be_wasm_mput("has-u8v", true, __th_7);
    let __th_9 = xa_be_wasm_mput("has-f64s", true, __th_8);
    let __th_10 = xa_be_wasm_mput("has-i64s", true, __th_9);
    let __th_11 = xa_be_wasm_mput("has-slice", true, __th_10);
    let __th_12 = xa_be_wasm_mput("has-map", true, __th_11);
    let __th_13 = xa_be_wasm_mput("has-vec", true, __th_12);
    xa_be_wasm_mput("has-big", true, __th_13)
}

/// Update capability flags from an immediate `l.alloc` / `l.alloc.fill` header word.
// local
fn xa_be_wasm_caps_alloc_hdr(op_h: Val, m: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(op_h), sym("imm-i")))) {
        xa_be_wasm_caps_all_subtypes(m)
    } else {
        let sub = (xa_air_v_op_arg1(op_h) & 248);
        if (sub == 24) {
            map_put(map_put(m, "uses-heap", true), "uses-syms", true)
        } else if (sub == 56) {
            map_put(map_put(m, "uses-heap", true), "has-f64v", true)
        } else if (sub == 88) {
            map_put(map_put(m, "uses-heap", true), "has-f32v", true)
        } else if (sub == 104) {
            map_put(map_put(m, "uses-heap", true), "has-vec", true)
        } else if (sub == 120) {
            map_put(map_put(map_put(m, "uses-heap", true), "has-f64s", true), "has-f64", true)
        } else if (sub == 136) {
            map_put(map_put(m, "uses-heap", true), "has-i64v", true)
        } else if (sub == 152) {
            map_put(map_put(m, "uses-heap", true), "has-i64s", true)
        } else if (sub == 168) {
            map_put(map_put(m, "uses-heap", true), "has-map", true)
        } else if (sub == 184) {
            map_put(map_put(m, "uses-heap", true), "has-i32v", true)
        } else if (sub == 200) {
            map_put(map_put(m, "uses-heap", true), "has-slice", true)
        } else if (sub == 216) {
            map_put(map_put(m, "uses-heap", true), "has-f64", true)
        } else if (sub == 248) {
            map_put(map_put(m, "uses-heap", true), "has-u8v", true)
        } else {
            map_put(m, "uses-heap", true)
        }
    }
}

/// Update capability flags from a runtime callee or builtin-closure target name `nm`.
// local
fn xa_be_wasm_caps_rt_name(nm: Val, m: Val) -> Val {
    if ((!stringp(nm)) || (!(al_truthy(&(string_eq_at(nm, 0, "rt_")))))) {
        m
    } else {
        let m0 = if (al_truthy(&(xa_be_wasm_rt_nogc_p(nm))) ||
                al_truthy(&(string_eq_at(nm, 0, "rt_err_"))) ||
                (nm == "rt_fatal_str") ||
                (nm == "rt_div_zero") ||
                (nm == "rt_prim_oob") ||
                (nm == "rt_sb_stack_err")) {
            m
        } else {
            map_put(m, "uses-heap", true)
        };
        let m1 = if ((nm == "rt_intern_buf") ||
                (nm == "rt_intern_buf_ptr") ||
                (nm == "rt_b_string_to_symbol") ||
                (nm == "rt_b_sym") ||
                (nm == "rt_str_range_to_sym") ||
                (nm == "rt_b_slice_to_symbol") ||
                al_truthy(&(xa_be_wasm_str_has_p(nm, "parse_lisp"))) ||
                (nm == "rt_b_format_program") ||
                al_truthy(&(xa_be_wasm_str_has_p(nm, "wire_dec")))) {
            map_put(m0, "uses-syms", true)
        } else {
            m0
        };
        let m2 = if (al_truthy(&(string_eq_at(nm, 0, "rt_arena_"))) ||
                (nm == "rt_b_pmap_vec") ||
                (nm == "rt_b_pfold") ||
                (nm == "rt_b_par_run") ||
                (nm == "rt_b_future") ||
                (nm == "rt_b_force")) {
            map_put(m1, "uses-arena", true)
        } else {
            m1
        };
        let m3 = if (al_truthy(&(xa_be_wasm_str_has_p(nm, "ffi_cleanup"))) ||
                al_truthy(&(xa_be_wasm_str_has_p(nm, "val_to_cstr")))) {
            map_put(m2, "uses-ffi-cleanup", true)
        } else {
            m2
        };
        let m4 = if (al_truthy(&(xa_be_wasm_str_has_p(nm, "f64"))) ||
                al_truthy(&(xa_be_wasm_str_has_p(nm, "f32"))) ||
                al_truthy(&(xa_be_wasm_str_has_p(nm, "f16"))) ||
                (nm == "rt_b_sys_wall_seconds") ||
                al_truthy(&(xa_be_wasm_str_has_p(nm, "parse_lisp"))) ||
                al_truthy(&(xa_be_wasm_str_has_p(nm, "wire_dec")))) {
            map_put(m3, "has-f64", true)
        } else {
            m3
        };
        let m5 = if al_truthy(&(xa_be_wasm_str_has_p(nm, "f32_vec"))) {
            map_put(m4, "has-f32v", true)
        } else {
            m4
        };
        let m6 = if al_truthy(&(xa_be_wasm_str_has_p(nm, "f64_vec"))) {
            map_put(m5, "has-f64v", true)
        } else {
            m5
        };
        let m7 = if al_truthy(&(xa_be_wasm_str_has_p(nm, "i32_vec"))) {
            map_put(m6, "has-i32v", true)
        } else {
            m6
        };
        let m8 = if al_truthy(&(xa_be_wasm_str_has_p(nm, "i64_vec"))) {
            map_put(m7, "has-i64v", true)
        } else {
            m7
        };
        let m9 = if (al_truthy(&(xa_be_wasm_str_has_p(nm, "u8_vec"))) || (nm == "rt_b_bytes_from_tvec")) {
            map_put(m8, "has-u8v", true)
        } else {
            m8
        };
        let m10 = if al_truthy(&(xa_be_wasm_str_has_p(nm, "slice"))) {
            map_put(m9, "has-slice", true)
        } else {
            m9
        };
        let m11 = if (al_truthy(&(xa_be_wasm_str_has_p(nm, "_map"))) ||
                (nm == "rt_b_make_map") ||
                al_truthy(&(xa_be_wasm_str_has_p(nm, "parse_lisp"))) ||
                al_truthy(&(xa_be_wasm_str_has_p(nm, "wire_dec")))) {
            map_put(m10, "has-map", true)
        } else {
            m10
        };
        let m12 = if (al_truthy(&(xa_be_wasm_str_has_p(nm, "_vec"))) ||
                al_truthy(&(xa_be_wasm_str_has_p(nm, "vecx"))) ||
                al_truthy(&(xa_be_wasm_str_has_p(nm, "parse_lisp"))) ||
                al_truthy(&(xa_be_wasm_str_has_p(nm, "wire_dec")))) {
            map_put(m11, "has-vec", true)
        } else {
            m11
        };
        let m13 = if al_truthy(&(xa_be_wasm_str_has_p(nm, "wire_dec"))) {
            xa_be_wasm_caps_all_subtypes(m12)
        } else {
            m12
        };
        if (al_truthy(&(xa_be_wasm_str_has_p(nm, "big"))) ||
            (nm == "rt_cstr_to_num") ||
            (nm == "rt_i64_to_val") ||
            (nm == "rt_u64_to_val") ||
            (nm == "rt_w1d_i64_to_val") ||
            (nm == "rt_w1d_raws_at") ||
            (nm == "rt_add2") ||
            (nm == "rt_sub2") ||
            (nm == "rt_mul2") ||
            (nm == "rt_div2") ||
            (nm == "rt_mod2") ||
            (nm == "rt_b_add") ||
            (nm == "rt_b_sub") ||
            (nm == "rt_b_mul") ||
            (nm == "rt_b_int") ||
            (nm == "rt_b_string_to_number") ||
            (nm == "rt_b_f64_to_int") ||
            (nm == "rt_b_f64_to_bits") ||
            (nm == "rt_b_sys_time_ns") ||
            (nm == "rt_b_bytes_u64_at") ||
            (nm == "rt_b_bytes_i64_at") ||
            al_truthy(&(xa_be_wasm_str_has_p(nm, "parse_lisp"))) ||
            al_truthy(&(xa_be_wasm_str_has_p(nm, "wire_dec"))) ||
            (nm == "rt_ffi_i64_to_val") ||
            (nm == "rt_ffi_u64_to_val") ||
            (nm == "rt_ffi_read_i64") ||
            al_truthy(&(xa_be_wasm_str_has_p(nm, "i64_vec")))) {
            map_put(m13, "has-big", true)
        } else {
            m13
        }
    }
}

/// Push vector elements `0..i` of `v` onto worklist `wl`.
// local
fn xa_be_wasm_caps_push_vec(v: Val, i: Val, wl: Val) -> Val {
    if (i < 0) {
        wl
    } else {
        xa_be_wasm_caps_push_vec(v, al_wrap((i - 1)), cons(al_vec_ref(v, i), wl))
    }
}

/// Push map keys and values of `mp` onto worklist `wl`.
// local
fn xa_be_wasm_caps_push_map(ks: Val, mp: Val, wl: Val) -> Val {
    if ks.is_none() {
        wl
    } else {
        let k = head(ks);
        xa_be_wasm_caps_push_map(tail(ks), mp, cons(k, cons(mp.get(k), wl)))
    }
}

/// Recursively scan quoted/data constant payloads on worklist `wl` for floats, BigInts, symbols, vecs, and maps.
// local
fn xa_be_wasm_caps_scan_qval(wl: Val, m: Val) -> Val {
    if wl.is_none() {
        m
    } else {
        let x = head(wl);
        let rem = tail(wl);
        if x.is_none() {
            xa_be_wasm_caps_scan_qval(rem, m)
        } else if f64p(x) {
            xa_be_wasm_caps_scan_qval(rem, map_put(m, "has-f64", true))
        } else if numberp(x) {
            xa_be_wasm_caps_scan_qval(rem, if al_truthy(&(xa_be_a64_fixnum_fits(x))) {
                m
            } else {
                map_put(map_put(m, "has-big", true), "uses-heap", true)
            })
        } else if symbolp(x) {
            xa_be_wasm_caps_scan_qval(rem, if (string_downcase(x.to_string()) == "t") {
                m
            } else {
                map_put(map_put(m, "uses-syms", true), "uses-heap", true)
            })
        } else if pairp(x) {
            xa_be_wasm_caps_scan_qval(cons(head(x), cons(tail(x), rem)), map_put(m, "uses-heap", true))
        } else if vecp(x) {
            xa_be_wasm_caps_scan_qval(xa_be_wasm_caps_push_vec(x, al_wrap((x.len() - 1)), rem), map_put(map_put(m, "has-vec", true), "uses-heap", true))
        } else if mapp(x) {
            xa_be_wasm_caps_scan_qval(xa_be_wasm_caps_push_map(map_keys(x), x, rem), map_put(map_put(m, "has-map", true), "uses-heap", true))
        } else {
            xa_be_wasm_caps_scan_qval(rem, m)
        }
    }
}

/// Update capability flags from an `imm-data` label looked up in `dm` (scanning vector/map/pair payloads recursively).
// local
fn xa_be_wasm_caps_data_lbl(lbl: Val, dm: Val, m: Val) -> Val {
    let e = (if dm.is_none() { None } else { dm.get(lbl) });
    if e.is_none() {
        m
    } else {
        let kd = nth(0, e);
        let pl = nth(1, e);
        if (kd == "symbol") {
            map_put(map_put(m, "uses-syms", true), "uses-heap", true)
        } else if (kd == "bigint") {
            map_put(map_put(m, "has-big", true), "uses-heap", true)
        } else if (kd == "f64") {
            map_put(m, "has-f64", true)
        } else if (kd == "u8-vec") {
            map_put(m, "has-u8v", true)
        } else if (kd == "i32-vec") {
            map_put(m, "has-i32v", true)
        } else if (kd == "i64-vec") {
            map_put(m, "has-i64v", true)
        } else if (kd == "map") {
            xa_be_wasm_caps_scan_qval(vec![pl], map_put(map_put(m, "has-map", true), "uses-heap", true))
        } else if (kd == "vec") {
            xa_be_wasm_caps_scan_qval(vec![pl], map_put(map_put(m, "has-vec", true), "uses-heap", true))
        } else if (kd == "pair") {
            xa_be_wasm_caps_scan_qval(vec![pl], map_put(m, "uses-heap", true))
        } else {
            m
        }
    }
}

/// True when `nm` is a generic arithmetic/formatting dispatcher whose `rt_f64_box` edge only runs if an f64 already exists.
// local
fn xa_be_wasm_generic_f64_hub_p(nm: Val) -> Val {
    xa_be_wasm_str_case(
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
        ))(true),
        else_(None)
    )
}

/// True when instructions `i..n-1` of a runtime block call `rt_f64_box` or `rt_w1d_f64_box`.
// local
fn xa_be_wasm_insts_call_f64box_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let hit = if ((op == "call") || (op == "call.u") || (op == "call.rt")) {
            {
                let cn = xa_air_v_callee_name(xa_air_inst_args(ins));
                ((cn == "rt_f64_box") || (cn == "rt_w1d_f64_box"))
            }
        } else {
            None
        };
        if al_truthy(&(hit)) {
            true
        } else {
            xa_be_wasm_insts_call_f64box_p(insts, al_wrap((i + 1)), n)
        }
    }
}

/// True when any block of runtime AIR function `fn` calls or tailcalls `rt_f64_box` / `rt_w1d_f64_box`.
// local
fn xa_be_wasm_fn_calls_f64box_p(blks: Val, bi: Val, nb: Val) -> Val {
    if (bi >= nb) {
        None
    } else {
        let b = xa_air_v_blk_at(blks, bi);
        let insts = xa_air_blk_insts(b);
        let tm = xa_air_blk_term(b);
        let top = (if tm.is_none() { "" } else { xa_air_term_op(tm).to_string() });
        let thit = if ((top == "tailcall") || (top == "tailcall.u") || (top == "tailcall.rt")) {
            {
                let cn = xa_air_v_callee_name(xa_air_term_args(tm));
                ((cn == "rt_f64_box") || (cn == "rt_w1d_f64_box"))
            }
        } else {
            None
        };
        if (al_truthy(&(thit)) ||
            al_truthy(&(xa_be_wasm_insts_call_f64box_p(insts, 0, xa_air_v_ninsts(insts))))) {
            true
        } else {
            xa_be_wasm_fn_calls_f64box_p(blks, al_wrap((bi + 1)), nb)
        }
    }
}

/// True when any non-hub surviving function in `rt-fns` boxes an `f64`.
// local
fn xa_be_wasm_rt_has_f64_producer_p(rt_fns: Val) -> Val {
    if rt_fns.is_none() {
        None
    } else {
        let f = head(rt_fns);
        let nm = xa_air_fn_name(f);
        let blks = xa_air_fn_blocks(f);
        if ((!al_truthy(&(xa_be_wasm_generic_f64_hub_p(nm)))) &&
            al_truthy(&(xa_be_wasm_fn_calls_f64box_p(blks, 0, xa_air_v_nblks(blks))))) {
            true
        } else {
            xa_be_wasm_rt_has_f64_producer_p(tail(rt_fns))
        }
    }
}

/// True when any routine name in `names` is retained in shaken runtime set `rt-set`.
// local
fn xa_be_wasm_rt_any_p(names: Val, rt_set: Val) -> Val {
    if names.is_none() {
        None
    } else if (!rt_set.get(head(names)).is_none()) {
        true
    } else {
        xa_be_wasm_rt_any_p(tail(names), rt_set)
    }
}

/// Set capability key `k` in `m` when already set or any runtime producer in `prods` survived in `rt-set`.
// local
fn xa_be_wasm_cap_or_rt(m: Val, k: Val, prods: Val, rt_set: Val) -> Val {
    if ((!m.get(k).is_none()) || al_truthy(&(xa_be_wasm_rt_any_p(prods, rt_set)))) {
        map_put(m, k, true)
    } else {
        m
    }
}

/// Refine closed-world capability flags from the shaken runtime call graph (`rt-mod` + `rt-set`), ensuring
/// runtime-constructed BigInts (e.g. `bytes-xxh64`, `i32-vec-dot`), typed vectors (e.g. `i32-vec-mask-range`,
/// `f64-vec-mask-filter`, `f64-vec-filter-sel`, `i32-vec-hist`, `i64-vec-hash-sum`, `rt_ffi_read_bytes`),
/// slices, and floats are never missed.
pub fn xa_be_wasm_refine_caps_from_rt(caps0: Val, rt_mod: Val, rt_set: Val) -> Val {
    let c1 = xa_be_wasm_cap_or_rt(caps0, "has-big", vec![
        "rt_alloc_big",
        "rt_w1n_alloc_big_raw",
        "rt_i64_to_val",
        "rt_u64_to_val",
        "rt_w1d_i64_to_val",
        "rt_big_norm",
        "rt_cstr_to_num"
    ], rt_set);
    let c2 = xa_be_wasm_cap_or_rt(c1, "has-u8v", vec![
        "rt_b_u8_vec_make",
        "rt_b_u8_vec_from_list",
        "rt_w1d_u8_vec_make_slow",
        "rt_b_f64_vec_mask_filter",
        "rt_b_i32_vec_mask_range",
        "rt_b_sys_fd_read_bytes",
        "rt_ffi_read_bytes"
    ], rt_set);
    let c3 = xa_be_wasm_cap_or_rt(c2, "has-i32v", vec![
        "rt_b_i32_vec_make",
        "rt_b_i32_vec_from_list",
        "rt_w1d_i32_vec_make_slow",
        "rt_b_f64_vec_filter_sel",
        "rt_b_i32_vec_filter_range",
        "rt_b_i32_vec_filter_sel",
        "rt_b_i32_vec_pack_cond",
        "rt_b_i32_vec_add"
    ], rt_set);
    let c4 = xa_be_wasm_cap_or_rt(c3, "has-i64v", vec![
        "rt_b_i64_vec_make",
        "rt_b_i64_vec_from_list",
        "rt_w1d_i64_vec_make_slow",
        "rt_b_i32_vec_hist",
        "rt_b_i64_vec_radix_part8",
        "rt_ffi_read_i64_vec"
    ], rt_set);
    let c5 = xa_be_wasm_cap_or_rt(c4, "has-f32v", vec![
        "rt_b_f32_vec_make",
        "rt_b_f32_vec_from_list",
        "rt_w1d_f32_vec_make_slow",
        "rt_b_f32_vec_add",
        "rt_b_f32_vec_scale"
    ], rt_set);
    let c6 = xa_be_wasm_cap_or_rt(c5, "has-f64v", vec![
        "rt_b_f64_vec_make",
        "rt_b_f64_vec_from_list",
        "rt_w1d_f64_vec_make_slow",
        "rt_b_i64_vec_hash_sum",
        "rt_b_i64_vec_radix_part8",
        "rt_ffi_read_f64_vec",
        "rt_b_fd_mmap_read_f64_vec"
    ], rt_set);
    let c7 = xa_be_wasm_cap_or_rt(c6, "has-slice", vec!["rt_b_slice", "rt_w1d_slice_alloc_slow"], rt_set);
    let has_f64 = if (!c7.get("has-f64").is_none()) {
        true
    } else {
        if (!c7.get("has-f64v").is_none()) {
            true
        } else {
            if (!c7.get("has-f32v").is_none()) {
                true
            } else {
                if ((!rt_set.get("rt_f64_box").is_none()) || (!rt_set.get("rt_w1d_f64_box").is_none())) {
                    xa_be_wasm_rt_has_f64_producer_p(xa_air_mod_funcs(rt_mod))
                } else {
                    None
                }
            }
        }
    };
    if al_truthy(&(has_f64)) {
        map_put(c7, "has-f64", true)
    } else {
        c7
    }
}

/// Update capability flags from one operand list `ops`.
// local
fn xa_be_wasm_caps_ops(ops: Val, dm: Val, m: Val) -> Val {
    if ops.is_none() {
        m
    } else {
        let op = head(ops);
        let tg = xa_air_v_op_tag(op);
        let a1 = xa_air_v_op_arg1(op);
        let m1 = (if al_eq(tg, sym("imm-sym")) { if (string_downcase(a1.to_string()) == "t") {
            m
        } else {
            map_put(map_put(m, "uses-syms", true), "uses-heap", true)
        } } else { (if al_eq(tg, sym("imm-f")) { map_put(m, "has-f64", true) } else { (if (al_eq(tg, sym("imm-i")) &&
            numberp(a1) &&
            (!f64p(a1)) &&
            (!al_truthy(&(xa_be_a64_fixnum_fits(a1))))) { map_put(map_put(m, "has-big", true), "uses-heap", true) } else { (if al_eq(tg, sym("imm-data")) { xa_be_wasm_caps_data_lbl(a1, dm, m) } else { m }) }) }) });
        xa_be_wasm_caps_ops(tail(ops), dm, m1)
    }
}

/// Scan instructions `i..n-1` of a user AIR block updating capability flags `m`.
// local
fn xa_be_wasm_caps_insts(insts: Val, i: Val, n: Val, dm: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        let m1 = xa_be_wasm_caps_ops(args, dm, m);
        let m2 = (if ((op == "call") || (op == "call.u") || (op == "call.rt")) { xa_be_wasm_caps_rt_name(xa_air_v_callee_name(args), m1) } else { (if ((op == "l.alloc") || (op == "l.alloc.fill")) { xa_be_wasm_caps_alloc_hdr(nth(1, args), m1) } else { (if (op == "h.clo.new") { {
            let m1b = (if (xa_list_len(args) > 1) { map_put(m1, "uses-heap", true) } else { m1 });
            let bi = xa_builtin_info(xa_air_v_callee_name(args));
            if bi.is_none() {
                m1b
            } else {
                xa_be_wasm_caps_rt_name(nth(1, bi), m1b)
            }
        } } else { (if ((op == "h.arena.enter") || (op == "h.arena.exit")) { map_put(map_put(m1, "uses-arena", true), "uses-heap", true) } else { (if ((op == "call.clo") || (op == "h.mv.call")) { map_put(m1, "uses-heap", true) } else { m1 }) }) }) }) });
        xa_be_wasm_caps_insts(insts, al_wrap((i + 1)), n, dm, m2)
    }
}

/// Scan all blocks and terminators of one user AIR function updating capability flags `m`.
// local
fn xa_be_wasm_caps_blks(blks: Val, bi: Val, nb: Val, dm: Val, m: Val) -> Val {
    if (bi >= nb) {
        m
    } else {
        let b = xa_air_v_blk_at(blks, bi);
        let insts = xa_air_blk_insts(b);
        let m1 = xa_be_wasm_caps_insts(insts, 0, xa_air_v_ninsts(insts), dm, m);
        let tm = xa_air_blk_term(b);
        let op = (if tm.is_none() { "" } else { xa_air_term_op(tm).to_string() });
        let args = (if tm.is_none() { None } else { xa_air_term_args(tm) });
        let m2 = xa_be_wasm_caps_ops(args, dm, m1);
        let m3 = if ((op == "tailcall") || (op == "tailcall.u") || (op == "tailcall.rt")) {
            xa_be_wasm_caps_rt_name(xa_air_v_callee_name(args), m2)
        } else {
            m2
        };
        xa_be_wasm_caps_blks(blks, al_wrap((bi + 1)), nb, dm, m3)
    }
}

/// Scan all user functions `fns` for capability flags.
// local
fn xa_be_wasm_caps_fns(fns: Val, dm: Val, m: Val) -> Val {
    if fns.is_none() {
        m
    } else {
        let blks = xa_air_fn_blocks(head(fns));
        xa_be_wasm_caps_fns(tail(fns), dm, xa_be_wasm_caps_blks(blks, 0, xa_air_v_nblks(blks), dm, m))
    }
}

/// Update capability flags from export-c parameter types (which allocate strings/f64/BigInts on entry).
// local
fn xa_be_wasm_caps_exp_params(ps: Val, m: Val) -> Val {
    if ps.is_none() {
        m
    } else {
        let ty = tail(head(ps)).to_string();
        let m1 = (if ((ty == "f64") || (ty == "f32")) { map_put(map_put(m, "has-f64", true), "uses-heap", true) } else { (if ((ty == "i64") || (ty == "u64") || (ty == "int")) { map_put(map_put(m, "has-big", true), "uses-heap", true) } else { (if (ty == "c-str") { map_put(m, "uses-heap", true) } else { m }) }) });
        xa_be_wasm_caps_exp_params(tail(ps), m1)
    }
}

/// Update capability flags across all export-c descriptors `exps`.
// local
fn xa_be_wasm_caps_exps(exps: Val, m: Val) -> Val {
    if exps.is_none() {
        m
    } else {
        xa_be_wasm_caps_exps(tail(exps), xa_be_wasm_caps_exp_params(xa_ffi_exp_params(head(exps)), m))
    }
}

/// Update capability flags from all referenced builtin-closure target names `flbls`.
// local
fn xa_be_wasm_caps_flbls(flbls: Val, m: Val) -> Val {
    if flbls.is_none() {
        m
    } else {
        xa_be_wasm_caps_flbls(tail(flbls), xa_be_wasm_caps_rt_name(head(flbls), m))
    }
}

/// Update capability flags from extern-c return types (host imports returning f64/f32/i64/u64 can introduce floats/BigInts).
// local
fn xa_be_wasm_caps_exts(exts: Val, m: Val) -> Val {
    if exts.is_none() {
        m
    } else {
        let rt = xa_ffi_ext_ret(head(exts)).to_string();
        let m1 = (if ((rt == "f64") || (rt == "f32")) { map_put(map_put(m, "has-f64", true), "uses-heap", true) } else { (if ((rt == "i64") || (rt == "u64") || (rt == "int")) { map_put(map_put(m, "has-big", true), "uses-heap", true) } else { m }) });
        xa_be_wasm_caps_exts(tail(exts), m1)
    }
}

/// Compute closed-world capability and constructible-subtype flags for a shaken wasm32 user module.
pub fn xa_be_wasm_analyze_caps(lmod: Val, dm: Val, exps: Val, exts: Val, bclo_flbls: Val) -> Val {
    let m0 = if pairp(exts) {
        xa_be_wasm_caps_exts(exts, map_put(HashMap::new(), "uses-ffi-cleanup", true))
    } else {
        HashMap::new()
    };
    let m1 = xa_be_wasm_caps_exps(exps, m0);
    let m2 = xa_be_wasm_caps_flbls(bclo_flbls, m1);
    let m3 = xa_be_wasm_caps_fns(xa_air_mod_funcs(lmod), dm, m2);
    if al_truthy(&(m3.get("uses-syms"))) {
        map_put(m3, "uses-heap", true)
    } else {
        m3
    }
}

/// Build the Wasm32 runtime shaking root list, gating `rt_cstr_to_num` and `rt_u64_to_val` so `rt-set` cleanly
/// detects runtime-internal BigInt producers without false positives.
pub fn xa_be_wasm_extra_roots(has_ffi: Val, bclo_flbls: Val, caps0: Val, cmod: Val) -> Val {
    let r0 = vec![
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
    ];
    let r1 = if (al_truthy(&(has_ffi)) || al_truthy(&(caps0.get("has-big")))) {
        cons("rt_u64_to_val", r0)
    } else {
        r0
    };
    let r2 = if (al_truthy(&(caps0.get("has-big"))) ||
            pairp(xa_cmod_xcmbigord(cmod)) ||
            pairp(xa_cmod_xcmquos(cmod))) {
        cons("rt_cstr_to_num", r1)
    } else {
        r1
    };
    xa_append_fast(xa_obj_rt_extra_roots(None, has_ffi, bclo_flbls), r2)
}

/// Scan compiled record bodies for referenced `xsym_*`, `xbig_*`, and `xq_*` data labels into set `m`.
// local
fn xa_be_wasm_rec_data_lbls(rev: Val, m: Val) -> Val {
    if rev.is_none() {
        m
    } else {
        let x = head(rev);
        xa_be_wasm_rec_data_lbls(tail(rev), if (pairp(x) && (al_eq(head(x), sym("a32")) || al_eq(head(x), sym("a64")))) {
            map_put(m, nth(1, x), true)
        } else {
            m
        })
    }
}

/// Collect referenced data labels across a list of compiled function records.
// local
fn xa_be_wasm_recs_data_lbls(recs: Val, m: Val) -> Val {
    if recs.is_none() {
        m
    } else {
        xa_be_wasm_recs_data_lbls(tail(recs), xa_be_wasm_rec_data_lbls(nth(4, head(recs)), m))
    }
}

/// Filter `(id . val)` entries to those whose `<pfx><id>` label appears in `ref`.
// local
fn xa_be_wasm_filter_id_ents(ents: Val, pfx: Val, mod_: Val, ref_: Val, acc: Val) -> Val {
    if ents.is_none() {
        reverse(acc)
    } else {
        let ent = head(ents);
        let lbl = xa_obj_sym(pfx, head(ent), mod_);
        xa_be_wasm_filter_id_ents(tail(ents), pfx, mod_, ref_, (if ref_.get(lbl).is_none() { acc } else { cons(ent, acc) }))
    }
}

/// Collect symbol and BigInt labels needed by quoted literal `qv` onto set `ref`.
// local
fn xa_be_wasm_quote_refs(qv: Val, mod_: Val, ref_: Val) -> Val {
    if qv.is_none() {
        ref_
    } else if symbolp(qv) {
        let low = string_downcase(qv.to_string());
        if (low == "t") {
            ref_
        } else {
            let hit = xa_sb_get(low, xa_cmod_xcmsyms(mod_));
            if hit.is_none() {
                ref_
            } else {
                map_put(ref_, xa_obj_sym("xsym_", tail(hit), mod_), true)
            }
        }
    } else if (numberp(qv) && (!f64p(qv)) && (!al_truthy(&(xa_be_a64_fixnum_fits(qv))))) {
        let hit = xa_sb_get(number_to_string(qv), xa_cmod_xcmbigs(mod_));
        if hit.is_none() {
            ref_
        } else {
            map_put(ref_, xa_obj_sym("xbig_", tail(hit), mod_), true)
        }
    } else if pairp(qv) {
        xa_be_wasm_quote_refs_list(qv, mod_, ref_)
    } else {
        ref_
    }
}

/// Collect symbol and BigInt labels across a quoted list spine (including dotted tails).
// local
fn xa_be_wasm_quote_refs_list(xs: Val, mod_: Val, ref_: Val) -> Val {
    if xs.is_none() {
        ref_
    } else if pairp(xs) {
        xa_be_wasm_quote_refs_list(tail(xs), mod_, xa_be_wasm_quote_refs(head(xs), mod_, ref_))
    } else {
        xa_be_wasm_quote_refs(xs, mod_, ref_)
    }
}

/// Collect symbol and BigInt labels across all live quotes `quos`.
// local
fn xa_be_wasm_quotes_refs(quos: Val, mod_: Val, ref_: Val) -> Val {
    if quos.is_none() {
        ref_
    } else {
        xa_be_wasm_quotes_refs(tail(quos), mod_, xa_be_wasm_quote_refs(tail(head(quos)), mod_, ref_))
    }
}

/// Generate compact `xa_init_program`: loops over packed symbol/BigInt blobs and initializes only live quotes/tops.
/// Records `(live-syms live-bigs live-quos has-init)` in `mc3`; returns `(cons record mc3)`.
pub fn xa_be_wasm_gen_init_program_diet(top_fn: Val, recs: Val, mc0: Val) -> Val {
    let ref0 = xa_be_wasm_recs_data_lbls(recs, HashMap::new());
    let cm0 = mc0.get("cmod");
    let lquos = xa_be_wasm_filter_id_ents(reverse(xa_cmod_xcmquos(cm0)), "xq_", cm0, ref0, None);
    let mc = xa_be_wasm_q_intern_all(lquos, mc0);
    let cm = mc.get("cmod");
    let ref1 = xa_be_wasm_quotes_refs(lquos, cm, ref0);
    let lsyms = xa_be_wasm_filter_id_ents(reverse(xa_cmod_xcmsymord(cm)), "xsym_", cm, ref1, None);
    let lbigs = xa_be_wasm_filter_id_ents(reverse(xa_cmod_xcmbigord(cm)), "xbig_", cm, ref1, None);
    let has_top = ((!xa_cmod_xcmtops(cm).is_none()) && (!(xa_be_wasm_fn_info(top_fn, mc)).is_none()));
    let nsyms = xa_list_len(lsyms);
    let nbigs = xa_list_len(lbigs);
    let empty_p = ((nsyms == 0) && ((nbigs == 0) && (lquos.is_none() && (!al_truthy(&(has_top))))));
    if al_truthy(&(empty_p)) {
        cons(
            vec!["xa_init_program", None, None, None, None],
            {
                let __th_1 = mc;
                let __th_2 = xa_be_wasm_mput("live-syms", None, __th_1);
                let __th_3 = xa_be_wasm_mput("live-bigs", None, __th_2);
                let __th_4 = xa_be_wasm_mput("live-quos", None, __th_3);
                xa_be_wasm_mput("has-init", None, __th_4)
            }
        )
    } else {
        let need_q = pairp(lquos);
        let fx = (if al_truthy(&(need_q)) { xa_be_wasm_gen_fx(0, 256) } else { None });
        let a0 = (if al_truthy(&(need_q)) { xa_be_wasm_pro(fx, mc, None) } else { None });
        let a1 = if (nsyms == 0) {
            a0
        } else {
            {
                let __th_1 = a0;
                let __th_2 = xa_be_wasm_addr64("xa_wasm_sym_slots_start", 0, __th_1);
                let __th_3 = xa_obj_wasm_i64_const(nsyms, __th_2);
                let __th_4 = xa_be_wasm_addr64("xa_wasm_sym_blob", 0, __th_3);
                xa_obj_wasm_call(xa_be_wasm_fidx("rt_init_syms_wasm", mc), __th_4)
            }
        };
        let a2 = if (nbigs == 0) {
            a1
        } else {
            {
                let __th_1 = a1;
                let __th_2 = xa_be_wasm_addr64("xa_wasm_big_slots_start", 0, __th_1);
                let __th_3 = xa_obj_wasm_i64_const(nbigs, __th_2);
                let __th_4 = xa_be_wasm_addr64("xa_wasm_big_blob", 0, __th_3);
                xa_obj_wasm_call(xa_be_wasm_fidx("rt_init_bigs_wasm", mc), __th_4)
            }
        };
        let r3 = (if al_truthy(&(need_q)) { xa_be_wasm_init_quotes(lquos, fx, mc, a2) } else { cons(a2, mc) });
        let mc3 = tail(r3);
        let a4 = if al_truthy(&(has_top)) {
            {
                let a = xa_obj_wasm_call(xa_be_wasm_fidx(top_fn, mc3), head(r3));
                let info = xa_be_wasm_fn_info(top_fn, mc3);
                if xa_be_wasm_info_rvt(info).is_none() {
                    a
                } else {
                    xa_obj_wasm_drop(xa_be_wasm_call_legacy(info, a))
                }
            }
        } else {
            head(r3)
        };
        let a5 = (if al_truthy(&(need_q)) { xa_be_wasm_epi(fx, mc3, a4) } else { a4 });
        cons(
            vec![
                "xa_init_program",
                None,
                None,
                (if al_truthy(&(need_q)) { xa_be_wasm_gen_locals() } else { None }),
                a5
            ],
            {
                let __th_1 = mc3;
                let __th_2 = xa_be_wasm_mput("live-syms", lsyms, __th_1);
                let __th_3 = xa_be_wasm_mput("live-bigs", lbigs, __th_2);
                let __th_4 = xa_be_wasm_mput("live-quos", lquos, __th_3);
                xa_be_wasm_mput("has-init", true, __th_4)
            }
        )
    }
}

/// Compact Wasm32 no-op Linux/multicore GC hook overrides plus 2-gen weak-symbol sweeper (`rt_w1s_gc_sweep_syms_2gen`).
/// Preserves the portable 2-generation GC (`rt_gc_run`, `rt_alloc_slow`, `rt_gc_grow_for`, `rt_old_alloc`, `rt_rem_slot`)
/// so peak linear memory, large-live-heap churn, and `alien_wasm_gc_stress` match native 2-gen GC.
// local
fn xa_be_wasm_diet_gc_hooks(uses_syms: Val, rt_set: Val) -> Val {
    let h0 = vec![
        if al_truthy(&(uses_syms)) {
            vec![
                sym("routine"),
                "rt_w1s_gc_sweep_syms_2gen",
                vec![
                    vec![sym("tc"), sym("i64")],
                    vec![sym("ns"), sym("i64")],
                    vec![sym("ne"), sym("i64")],
                    vec![sym("os"), sym("i64")],
                    vec![sym("oe"), sym("i64")],
                    vec![sym("is_maj"), sym("i64")]
                ],
                sym("->"),
                None,
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![vec![sym("dirty"), sym("i64"), vec![sym("tc-load"), sym("weak-sym-dirty")]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("is_maj"), 0],
                        vec![sym("if"), vec![sym("=="), vec![sym("and"), sym("dirty"), 1], 0], vec![sym("ret")]],
                        vec![sym("if"), vec![sym("=="), vec![sym("and"), sym("dirty"), 3], 0], vec![sym("ret")]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("bkts"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("bkts"), 0], vec![sym("ret")]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("nsz"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("ns"), 0], vec![sym("u>"), sym("ne"), sym("ns")]],
                                        vec![sym("-"), sym("ne"), sym("ns")],
                                        0
                                    ]
                                ],
                                vec![
                                    sym("osz"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("is_maj"), 0],
                                            vec![sym("!="), sym("os"), 0],
                                            vec![sym("u>"), sym("oe"), sym("os")]
                                        ],
                                        vec![sym("-"), sym("oe"), sym("os")],
                                        0
                                    ]
                                ],
                                vec![sym("bp"), sym("i64"), sym("bkts")],
                                vec![sym("bend"), sym("i64"), vec![sym("+"), sym("bkts"), 131072]],
                                vec![sym("any_surv"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("u<"), sym("bp"), sym("bend")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bp")], 0]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("cur"), 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("pa"), sym("i64"), sym("bp")]],
                                            vec![
                                                sym("while"),
                                                vec![sym("!="), sym("cur"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("or"),
                                                            vec![sym("u<"), vec![sym("-"), sym("cur"), sym("ns")], sym("nsz")],
                                                            vec![sym("u<"), vec![sym("-"), sym("cur"), sym("os")], sym("osz")]
                                                        ],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("!="), vec![sym("and"), sym("hdr"), 1], 0],
                                                                vec![
                                                                    sym("let"),
                                                                    vec![vec![sym("mv"), sym("i64"), vec![sym("-"), sym("hdr"), 1]]],
                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("pa")], 0, sym("mv")],
                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("mv")], 24, sym("nxt")],
                                                                    vec![sym("set!"), sym("pa"), vec![sym("+"), sym("mv"), 24]],
                                                                    vec![sym("set!"), sym("any_surv"), 1]
                                                                ],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("pa")], 0, sym("nxt")]
                                                            ]
                                                        ],
                                                        vec![sym("set!"), sym("pa"), vec![sym("+"), sym("cur"), 24]]
                                                    ],
                                                    vec![sym("set!"), sym("cur"), sym("nxt")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("bp"), vec![sym("+"), sym("bp"), 8]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("is_maj"), 0],
                                vec![
                                    sym("tc-store"),
                                    sym("weak-sym-dirty"),
                                    vec![sym("if"), vec![sym("!="), sym("any_surv"), 0], 2, 0]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("tc-load"), sym("old-start")], 0],
                                    vec![
                                        sym("tc-store"),
                                        sym("weak-sym-dirty"),
                                        vec![sym("if"), vec![sym("!="), sym("any_surv"), 0], 1, 0]
                                    ],
                                    vec![
                                        sym("tc-store"),
                                        sym("weak-sym-dirty"),
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![sym("!="), sym("any_surv"), 0],
                                                vec![sym("!="), vec![sym("and"), sym("dirty"), 2], 0]
                                            ],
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
        } else {
            vec![
                sym("routine"),
                "rt_w1s_gc_sweep_syms_2gen",
                vec![
                    vec![sym("tc"), sym("i64")],
                    vec![sym("ns"), sym("i64")],
                    vec![sym("ne"), sym("i64")],
                    vec![sym("os"), sym("i64")],
                    vec![sym("oe"), sym("i64")],
                    vec![sym("is_maj"), sym("i64")]
                ],
                sym("->"),
                None,
                vec![sym("attrs"), sym("noguard")],
                vec![sym("ret")]
            ]
        },
        vec![
            sym("routine"),
            "rt_w1s_fut_weak_sweep",
            vec![
                vec![sym("tc"), sym("i64")],
                vec![sym("ns"), sym("i64")],
                vec![sym("ne"), sym("i64")],
                vec![sym("os"), sym("i64")],
                vec![sym("oe"), sym("i64")],
                vec![sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_w1s_sbin_sweep",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_w1s_ring_ok",
            vec![vec![sym("ns"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_w1s_ring_leave",
            vec![vec![sym("os"), sym("i64")], vec![sym("oe"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_w1s_ring_cap",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_w1s_thp_hint",
            vec![vec![sym("base"), sym("i64")], vec![sym("sz"), sym("i64")], vec![sym("skip"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_w1s_thp_hint_heap",
            vec![vec![sym("base"), sym("i64")], vec![sym("sz"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_w1s_env_old_va_cap",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), -1]
        ]
    ];
    if (!rt_set.get("rt_w1s_gc_scan_major_loop").is_none()) {
        cons(
            vec![
                sym("routine"),
                "rt_w1s_gc_scan_major_loop_sbin",
                vec![
                    vec![sym("scan_s"), sym("i64")],
                    vec![sym("to_p_in"), sym("i64")],
                    vec![sym("ns"), sym("i64")],
                    vec![sym("nsz"), sym("i64")],
                    vec![sym("os"), sym("i64")],
                    vec![sym("osz"), sym("i64")]
                ],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard")],
                vec![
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
    } else {
        h0
    }
}

/// Compact single-threaded Wasm32 symbol interner core routines (hash, hit probe, arena-safe old-gen alloc, `rt_intern_buf*`).
// local
fn xa_be_wasm_diet_sym_core() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_wasm_sym_hash",
            vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("h"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_hash_seed"]], 0]
                    ],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("c0"),
                                sym("i64"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("i")]
                                ]
                            ],
                            vec![
                                sym("c"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym(">="), sym("c0"), 65], vec![sym("<="), sym("c0"), 90]],
                                    vec![sym("+"), sym("c0"), 32],
                                    sym("c0")
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("h"), vec![sym("*"), vec![sym("xor"), sym("h"), sym("c")], 1099511628211]],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("ret"), vec![sym("xor"), sym("h"), vec![sym("shr"), sym("h"), 33]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_wasm_intern_hit",
            vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")], vec![sym("h"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("bkts"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0]
                    ],
                    vec![
                        sym("cur"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), sym("bkts"), vec![sym("shl"), vec![sym("and"), sym("h"), 16383], 3]]
                            ],
                            0
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16], sym("h")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("nm"),
                                    sym("i64"),
                                    vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8], 2]
                                ],
                                vec![sym("nlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("nm")], 8]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("nlen"), sym("n")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("k"), sym("i64"), 0], vec![sym("eqp"), sym("i64"), 1]],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("k"), sym("n")],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("c0"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("k")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("c"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("and"), vec![sym(">="), sym("c0"), 65], vec![sym("<="), sym("c0"), 90]],
                                                        vec![sym("+"), sym("c0"), 32],
                                                        sym("c0")
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("!="),
                                                    sym("c"),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("nm"), 16]], sym("k")]
                                                    ]
                                                ],
                                                vec![sym("progn"), vec![sym("set!"), sym("eqp"), 0], vec![sym("break")]]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("eqp"), 0],
                                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 3]]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]]
                ],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_intern_str_wasm",
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                vec![sym("tailcall"), "rt_str_alloc", sym("n")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sz"), sym("i64"), vec![sym("and"), vec![sym("+"), vec![sym("+"), sym("n"), 16], 7], -8]],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_old_alloc", sym("sz")]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("sz"), 8], 16]],
                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 2]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_intern_link_wasm",
            vec![vec![sym("nm"), sym("val")], vec![sym("h"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("in_ar"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0], 1, 0]
                    ],
                    vec![
                        sym("p"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("in_ar"), 0],
                            vec![sym("call"), "rt_old_alloc", 32],
                            vec![sym("call"), "rt_alloc", 32]
                        ]
                    ],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![
                        sym("slot_a"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0],
                            vec![sym("shl"), vec![sym("and"), sym("h"), 16383], 3]
                        ]
                    ],
                    vec![
                        sym("head"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot_a")], 0]
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, 8216],
                vec![sym("store"), sym("val"), sym("pp"), 8, sym("nm")],
                vec![sym("store"), sym("i64"), sym("pp"), 16, sym("h")],
                vec![sym("store"), sym("i64"), sym("pp"), 24, sym("head")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("slot_a")], 0, sym("p")],
                vec![
                    sym("tc-store"),
                    sym("weak-sym-dirty"),
                    vec![
                        sym("or"),
                        vec![sym("tc-load"), sym("weak-sym-dirty")],
                        vec![sym("if"), vec![sym("!="), sym("in_ar"), 0], 2, 1]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 3]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_intern_buf_ptr",
            vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("h"), sym("i64"), vec![sym("call"), "rt_wasm_sym_hash", sym("buf"), sym("n")]],
                    vec![
                        sym("hit"),
                        sym("val"),
                        vec![sym("call"), "rt_wasm_intern_hit", sym("buf"), sym("n"), sym("h")]
                    ]
                ],
                vec![sym("if"), vec![sym("!="), vec![sym("val->i64"), sym("hit")], 7], vec![sym("ret"), sym("hit")]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("n"), 0],
                    vec![
                        sym("tailcall"),
                        "rt_intern_link_wasm",
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_val_empty_str"]], 0],
                        sym("h")
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<="), sym("n"), 512],
                    vec![
                        sym("let"),
                        vec![vec![sym("tmp"), sym("ptr"), vec![sym("alloca"), 512]], vec![sym("i"), sym("i64"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("n")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("c0"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("i")]
                                        ]
                                    ],
                                    vec![
                                        sym("c"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym(">="), sym("c0"), 65], vec![sym("<="), sym("c0"), 90]],
                                            vec![sym("+"), sym("c0"), 32],
                                            sym("c0")
                                        ]
                                    ]
                                ],
                                vec![sym("store"), sym("i8"), sym("tmp"), sym("i"), vec![sym("trunc"), sym("i8"), sym("c")]],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("nm"), sym("val"), vec![sym("call"), "rt_intern_str_wasm", sym("n")]]],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("nm")], 2], 16]],
                                sym("tmp"),
                                sym("n")
                            ],
                            vec![sym("tailcall"), "rt_intern_link_wasm", sym("nm"), sym("h")]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("nm"), sym("val"), vec![sym("call"), "rt_intern_str_wasm", sym("n")]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("n")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("c0"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("i")]
                                    ]
                                ],
                                vec![
                                    sym("c"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym(">="), sym("c0"), 65], vec![sym("<="), sym("c0"), 90]],
                                        vec![sym("+"), sym("c0"), 32],
                                        sym("c0")
                                    ]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("nm")], 2], 16]],
                                sym("i"),
                                vec![sym("trunc"), sym("i8"), sym("c")]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_intern_link_wasm", sym("nm"), sym("h")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_intern_buf",
            vec![vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_intern_buf_ptr", sym("buf"), sym("n")]
        ]
    ]
}

/// Compact single-threaded Wasm32 symbol string/range entrypoints and startup blob initializers.
// local
fn xa_be_wasm_diet_sym_routines(has_cstr_num: Val) -> Val {
    let tail_2 = vec![
        vec![
            sym("routine"),
            "rt_b_string_to_symbol",
            vec![vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("slen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<="), sym("slen"), 512],
                        vec![
                            sym("tailcall"),
                            "rt_intern_buf_ptr",
                            vec![sym("+"), vec![sym("-"), sym("ws"), 2], 16],
                            sym("slen")
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("h"),
                                sym("i64"),
                                vec![sym("call"), "rt_wasm_sym_hash", vec![sym("+"), vec![sym("-"), sym("ws"), 2], 16], sym("slen")]
                            ],
                            vec![
                                sym("hit"),
                                sym("val"),
                                vec![
                                    sym("call"),
                                    "rt_wasm_intern_hit",
                                    vec![sym("+"), vec![sym("-"), sym("ws"), 2], 16],
                                    sym("slen"),
                                    sym("h")
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("!="), vec![sym("val->i64"), sym("hit")], 7], vec![sym("ret"), sym("hit")]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("nm"), sym("val"), vec![sym("call"), "rt_intern_str_wasm", sym("slen")]],
                                vec![sym("i"), sym("i64"), 0]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("src"), sym("i64"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2], 16]],
                                    vec![
                                        sym("dst"),
                                        sym("i64"),
                                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("nm")], 2], 16]
                                    ]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("i"), sym("slen")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("c0"),
                                                sym("i64"),
                                                vec![
                                                    sym("zext"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("src")], sym("i")]
                                                ]
                                            ],
                                            vec![
                                                sym("c"),
                                                sym("i64"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("and"), vec![sym(">="), sym("c0"), 65], vec![sym("<="), sym("c0"), 90]],
                                                    vec![sym("+"), sym("c0"), 32],
                                                    sym("c0")
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i8"),
                                            vec![sym("i64->ptr"), sym("dst")],
                                            sym("i"),
                                            vec![sym("trunc"), sym("i8"), sym("c")]
                                        ],
                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                    ]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_intern_link_wasm", sym("nm"), sym("h")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_str_range_to_sym",
            vec![vec![sym("s"), sym("val")], vec![sym("i"), sym("val")], vec![sym("j"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("i")]],
                    vec![sym("wj"), sym("i64"), vec![sym("val->i64"), sym("j")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("wj"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("si"), sym("i64"), vec![sym("sar"), sym("wi"), 3]],
                        vec![sym("sj"), sym("i64"), vec![sym("sar"), sym("wj"), 3]],
                        vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                        vec![sym("ts"), sym("i64"), vec![sym("and"), sym("ws"), 7]],
                        vec![sym("bstr"), sym("val"), sym("s")],
                        vec![sym("off"), sym("i64"), 0],
                        vec![sym("slen"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("ts"), 2],
                        vec![
                            sym("set!"),
                            sym("slen"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("ts"), 5],
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("and"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 5]], 0],
                                        248
                                    ],
                                    200
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 5]]]],
                                vec![sym("set!"), sym("bstr"), vec![sym("load"), sym("val"), sym("sp"), 8]],
                                vec![sym("set!"), sym("off"), vec![sym("load"), sym("i64"), sym("sp"), 16]],
                                vec![sym("set!"), sym("slen"), vec![sym("load"), sym("i64"), sym("sp"), 24]]
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("si"), 0],
                            vec![sym(">"), sym("si"), sym("sj")],
                            vec![sym(">"), sym("sj"), sym("slen")]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("rlen"), sym("i64"), vec![sym("-"), sym("sj"), sym("si")]]],
                        vec![
                            sym("if"),
                            vec![sym("<="), sym("rlen"), 512],
                            vec![
                                sym("tailcall"),
                                "rt_intern_buf_ptr",
                                vec![
                                    sym("+"),
                                    vec![
                                        sym("+"),
                                        vec![sym("-"), vec![sym("val->i64"), sym("bstr")], 2],
                                        vec![sym("+"), 16, sym("off")]
                                    ],
                                    sym("si")
                                ],
                                sym("rlen")
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("tmp"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("rlen")]]],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("tmp")], 2], 16]],
                                vec![
                                    sym("i64->ptr"),
                                    vec![
                                        sym("+"),
                                        vec![
                                            sym("+"),
                                            vec![sym("-"), vec![sym("val->i64"), sym("bstr")], 2],
                                            vec![sym("+"), 16, sym("off")]
                                        ],
                                        sym("si")
                                    ]
                                ],
                                sym("rlen")
                            ],
                            vec![sym("tailcall"), "rt_b_string_to_symbol", sym("tmp")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_init_syms_wasm",
            vec![vec![sym("slots"), sym("i64")], vec![sym("cnt"), sym("i64")], vec![sym("blob"), sym("i64")]],
            sym("->"),
            None,
            vec![
                sym("let"),
                vec![vec![sym("i"), sym("i64"), 0], vec![sym("p"), sym("i64"), sym("blob")]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("cnt")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("n"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 0]]
                            ],
                            vec![
                                sym("sv"),
                                sym("val"),
                                vec![sym("call"), "rt_intern_buf_ptr", vec![sym("+"), sym("p"), 4], sym("n")]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("slots"), vec![sym("shl"), sym("i"), 3]]],
                            0,
                            sym("sv")
                        ],
                        vec![sym("set!"), sym("p"), vec![sym("+"), vec![sym("+"), sym("p"), 4], sym("n")]],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ]
    ];
    xa_append_fast(
        xa_be_wasm_diet_sym_core(),
        if al_truthy(&(has_cstr_num)) {
            cons(
                vec![
                    sym("routine"),
                    "rt_init_bigs_wasm",
                    vec![vec![sym("slots"), sym("i64")], vec![sym("cnt"), sym("i64")], vec![sym("blob"), sym("i64")]],
                    sym("->"),
                    None,
                    vec![
                        sym("let"),
                        vec![vec![sym("i"), sym("i64"), 0], vec![sym("p"), sym("i64"), sym("blob")]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("cnt")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("n"),
                                        sym("i64"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 0]]
                                    ],
                                    vec![
                                        sym("bv"),
                                        sym("val"),
                                        vec![sym("call"), "rt_cstr_to_num", vec![sym("+"), sym("p"), 4], sym("n")]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("slots"), vec![sym("shl"), sym("i"), 3]]],
                                    0,
                                    sym("bv")
                                ],
                                vec![sym("set!"), sym("p"), vec![sym("+"), vec![sym("+"), sym("p"), 4], sym("n")]],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ]
                ],
                tail_2
            )
        } else {
            tail_2
        }
    )
}

/// Compact Wasm32 `rt_init_main_tc` routine: skips `rt_sym_buckets`/`rt_intern_buf` when `uses-syms` is nil
/// and skips unused nursery mmap when `uses-heap` is nil.
// local
fn xa_be_wasm_diet_init_tc_routine(uses_syms: Val, uses_heap: Val) -> Val {
    vec![
        sym("routine"),
        "rt_init_main_tc",
        vec![
            vec![sym("argc"), sym("i64")],
            vec![sym("argv"), sym("i64")],
            vec![sym("nursery_bytes"), sym("i64")]
        ],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        if al_truthy(&(uses_heap)) {
            vec![
                sym("let"),
                vec![vec![sym("nur"), sym("i64"), vec![sym("call"), "rt_pal_mmap_anon_raw", sym("nursery_bytes")]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("nur"), 0], vec![sym("u>"), sym("nur"), -4096]],
                    vec![sym("call-void"), "rt_pal_exit", 1]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_semi_size"]],
                    0,
                    sym("nursery_bytes")
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("end"), sym("i64"), vec![sym("+"), sym("nur"), sym("nursery_bytes")]]],
                    vec![sym("tc-store"), sym("nursery-start"), sym("nur")],
                    vec![sym("tc-store"), sym("nursery-end"), sym("end")],
                    vec![sym("tc-store"), sym("nursery-size"), sym("nursery_bytes")],
                    vec![sym("tc-store"), sym("semi-size"), sym("nursery_bytes")],
                    vec![sym("tc-store"), sym("ffi-saved-hp"), sym("nur")],
                    vec![sym("tc-store"), sym("ffi-saved-hl"), sym("end")],
                    vec![sym("hp-set"), sym("nur")],
                    vec![sym("hl-set"), sym("end")]
                ]
            ]
        } else {
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_semi_size"]],
                0,
                sym("nursery_bytes")
            ]
        },
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_hash_seed"]],
            0,
            -7046029254386353131
        ],
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_val_empty_str"]],
            0,
            vec![sym("+"), vec![sym("sym-addr"), "rt_str_empty"], 2]
        ],
        if al_truthy(&(uses_syms)) {
            vec![
                sym("progn"),
                vec![
                    sym("let"),
                    vec![vec![sym("tab"), sym("i64"), vec![sym("call"), "rt_pal_mmap_anon_raw", 135168]]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<="), sym("tab"), 0], vec![sym("u>"), sym("tab"), -4096]],
                        vec![sym("call-void"), "rt_pal_exit", 1]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]],
                        0,
                        sym("tab")
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("tv"),
                            sym("val"),
                            vec![
                                sym("call"),
                                "rt_intern_buf_ptr",
                                vec![sym("+"), vec![sym("sym-addr"), "rt_wasm_static_str_t"], 16],
                                1
                            ]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("val"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_val_t"]],
                        0,
                        sym("tv")
                    ]
                ]
            ]
        } else {
            vec![
                sym("progn"),
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_wasm_static_sym_t"]],
                    8,
                    vec![sym("+"), vec![sym("sym-addr"), "rt_wasm_static_str_t"], 2]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_val_t"]],
                    0,
                    vec![sym("+"), vec![sym("sym-addr"), "rt_wasm_static_sym_t"], 3]
                ]
            ]
        },
        vec![sym("tc-store"), sym("ffi-saved-hp"), vec![sym("hp-get")]],
        vec![sym("tc-store"), sym("ffi-saved-hl"), vec![sym("hl-get")]],
        vec![sym("tc-store"), sym("ffi-tramp-prev"), 1]
    ]
}

/// Compact `rt_b_number_to_string` keeping fast portable `rt_w1n_fmt_u64` while dropping the 2.4 KiB `rt_d_w1n_i100_strs`
/// table and pruning `rt_w1n_fmt_big` when `has-big` is provably false.
// local
fn xa_be_wasm_diet_fmt_num_routines(has_big: Val) -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_number_to_string",
            vec![vec![sym("n"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("n")]]],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), sym("w"), 7], 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("mask"), sym("i64"), vec![sym("sar"), sym("w"), 63]],
                            vec![sym("x"), sym("i64"), vec![sym("sar"), sym("w"), 3]]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_w1n_fmt_u64",
                            vec![sym("-"), vec![sym("xor"), sym("x"), sym("mask")], sym("mask")],
                            vec![sym("and"), sym("mask"), 1]
                        ]
                    ]
                ],
                if al_truthy(&(has_big)) {
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("and"), sym("w"), 7], 6],
                        vec![sym("tailcall"), "rt_w1n_fmt_big", sym("n")]
                    ]
                } else {
                    vec![sym("set!"), sym("w"), sym("w")]
                },
                vec![sym("call-void"), "rt_err_not_num"],
                vec![sym("ret"), vec![None]]
            ]
        ]
    ]
}

/// Compact Wasm32 `rt_w1d_strbuf_push_i64` and `rt_fbip_strbuf_push_i64` (replaces 4 KiB unrolled SWAR8).
// local
fn xa_be_wasm_diet_strbuf_i64_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_strbuf_push_i64",
            vec![vec![sym("sb"), sym("val")], vec![sym("value"), sym("val")], vec![sym("unique"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("x"), sym("i64"), vec![sym("call"), "rt_w1d_val_to_i64", sym("value")]],
                    vec![sym("neg"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("x"), 0], 1, 0]],
                    vec![
                        sym("u"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("<"), sym("x"), 0], vec![sym("-"), 0, sym("x")], sym("x")]
                    ],
                    vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 24]],
                    vec![sym("idx"), sym("i64"), 24]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("u"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("set!"), sym("idx"), 23],
                        vec![sym("store"), sym("i8"), sym("buf"), 23, vec![sym("trunc"), sym("i8"), 48]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("u"), 0],
                        vec![sym("set!"), sym("idx"), vec![sym("-"), sym("idx"), 1]],
                        vec![
                            sym("store"),
                            sym("i8"),
                            sym("buf"),
                            sym("idx"),
                            vec![sym("trunc"), sym("i8"), vec![sym("+"), vec![sym("urem"), sym("u"), 10], 48]]
                        ],
                        vec![sym("set!"), sym("u"), vec![sym("udiv"), sym("u"), 10]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("neg"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("set!"), sym("idx"), vec![sym("-"), sym("idx"), 1]],
                        vec![sym("store"), sym("i8"), sym("buf"), sym("idx"), vec![sym("trunc"), sym("i8"), 45]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("cnt"), sym("i64"), vec![sym("-"), 24, sym("idx")]]],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("out"), sym("val")], vec![sym("n"), sym("i64")]],
                        vec![sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("cnt"), sym("unique")],
                        vec![
                            sym("let"),
                            vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("out")]]]],
                            vec![
                                sym("memcpy"),
                                vec![sym("ptr+"), sym("p"), vec![sym("+"), sym("n"), 19]],
                                vec![sym("ptr+"), sym("buf"), sym("idx")],
                                sym("cnt")
                            ],
                            vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("cnt")]],
                            vec![sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_push_i64",
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
        ]
    ]
}

/// Compact Wasm32 `rt_crc32c_sw` building its 4x256 slice-by-4 Castagnoli table lazily in BSS (0 B in `.data`, full speed).
// local
fn xa_be_wasm_diet_crc32c_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_crc32c_sw",
            vec![vec![sym("seed"), sym("i64")], vec![sym("base"), sym("i64")], vec![sym("len"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("tab"), sym("i64"), vec![sym("sym-addr"), "rt_wasm_crc32c_tab"]]],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_wasm_crc32c_init"]],
                            0
                        ],
                        0
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("i"), sym("i64"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), 256],
                            vec![
                                sym("let"),
                                vec![vec![sym("c"), sym("i64"), sym("i")], vec![sym("k"), sym("i64"), 0]],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("k"), 8],
                                    vec![
                                        sym("set!"),
                                        sym("c"),
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("c"), 1], 0],
                                            vec![sym("xor"), vec![sym("shr"), sym("c"), 1], 2197175160],
                                            vec![sym("shr"), sym("c"), 1]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("tab")],
                                    vec![sym("shl"), sym("i"), 2],
                                    vec![sym("trunc"), sym("i32"), sym("c")]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ],
                        vec![sym("set!"), sym("i"), 0],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), 256],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("c0"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("tab")], vec![sym("shl"), sym("i"), 2]]
                                        ]
                                    ],
                                    vec![
                                        sym("c1"),
                                        sym("i64"),
                                        vec![
                                            sym("xor"),
                                            vec![sym("shr"), sym("c0"), 8],
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i32"),
                                                    vec![sym("i64->ptr"), sym("tab")],
                                                    vec![sym("shl"), vec![sym("and"), sym("c0"), 255], 2]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("c2"),
                                        sym("i64"),
                                        vec![
                                            sym("xor"),
                                            vec![sym("shr"), sym("c1"), 8],
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i32"),
                                                    vec![sym("i64->ptr"), sym("tab")],
                                                    vec![sym("shl"), vec![sym("and"), sym("c1"), 255], 2]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("c3"),
                                        sym("i64"),
                                        vec![
                                            sym("xor"),
                                            vec![sym("shr"), sym("c2"), 8],
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i32"),
                                                    vec![sym("i64->ptr"), sym("tab")],
                                                    vec![sym("shl"), vec![sym("and"), sym("c2"), 255], 2]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), 1024]],
                                    vec![sym("shl"), sym("i"), 2],
                                    vec![sym("trunc"), sym("i32"), sym("c1")]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), 2048]],
                                    vec![sym("shl"), sym("i"), 2],
                                    vec![sym("trunc"), sym("i32"), sym("c2")]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), 3072]],
                                    vec![sym("shl"), sym("i"), 2],
                                    vec![sym("trunc"), sym("i32"), sym("c3")]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_wasm_crc32c_init"]],
                            0,
                            1
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("crc"),
                            sym("i64"),
                            vec![sym("xor"), vec![sym("and"), sym("seed"), 4294967295], 4294967295]
                        ],
                        vec![sym("pos"), sym("i64"), 0],
                        vec![sym("lim4"), sym("i64"), vec![sym("-"), sym("len"), 3]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("pos"), sym("lim4")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("w"),
                                    sym("i64"),
                                    vec![
                                        sym("xor"),
                                        sym("crc"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("base")], sym("pos")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("t3"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![
                                            sym("load"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), 3072]],
                                            vec![sym("shl"), vec![sym("and"), sym("w"), 255], 2]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("t2"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![
                                            sym("load"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), 2048]],
                                            vec![sym("shl"), vec![sym("and"), vec![sym("shr"), sym("w"), 8], 255], 2]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("t1"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![
                                            sym("load"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), 1024]],
                                            vec![sym("shl"), vec![sym("and"), vec![sym("shr"), sym("w"), 16], 255], 2]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("t0"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![
                                            sym("load"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), sym("tab")],
                                            vec![sym("shl"), vec![sym("and"), vec![sym("shr"), sym("w"), 24], 255], 2]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("crc"),
                                vec![sym("xor"), vec![sym("xor"), sym("t3"), sym("t2")], vec![sym("xor"), sym("t1"), sym("t0")]]
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 4]]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("pos"), sym("len")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("b"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("base")], sym("pos")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("crc"),
                                vec![
                                    sym("xor"),
                                    vec![sym("shr"), sym("crc"), 8],
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![
                                            sym("load"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), sym("tab")],
                                            vec![sym("shl"), vec![sym("and"), vec![sym("xor"), sym("crc"), sym("b")], 255], 2]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("xor"), vec![sym("and"), sym("crc"), 4294967295], 4294967295]]
                ]
            ]
        ]
    ]
}

/// Compact Wasm32 `rt_b_error` formatting multi-argument user errors without native actor/JIT sandbox hooks.
// local
fn xa_be_wasm_diet_error_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_error",
            vec![vec![sym("argc"), sym("i64")], vec![sym("argv"), sym("ptr")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![
                sym("let"),
                vec![vec![sym("av"), sym("i64"), vec![sym("ptr->i64"), sym("argv")]], vec![sym("i"), sym("i64"), 0]],
                vec![sym("call-void"), "rt_restore_heap_regs"],
                vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_err_pfx"]],
                vec![
                    sym("if"),
                    vec![sym("<="), sym("argc"), 0],
                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_msg_error"]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("argc")],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("i"), 0],
                        vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_sp"]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("a"),
                                sym("val"),
                                vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("av")], sym("i"), 8, 0]
                            ],
                            vec![
                                sym("s"),
                                sym("val"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("a")], 7], 2],
                                    sym("a"),
                                    vec![sym("call"), "rt_b_format_sexp", sym("a")]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_write_cstr", 2, sym("s")]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_nl"]],
                vec![sym("sys-void"), sym("exit_group"), 1],
                vec![sym("ret")]
            ]
        ]
    ]
}

/// Compact Wasm32 `rt_w1d_has_nan` (returns 0 when no float subtypes exist; DAG/cycle-safe compact scan otherwise).
// local
fn xa_be_wasm_diet_has_nan_routines(has_flt: Val) -> Val {
    if (!al_truthy(&(has_flt))) {
        vec![
            vec![
                sym("routine"),
                "rt_w1d_has_nan",
                vec![vec![sym("root_w"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard")],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_w1d_eq_self_fast",
                vec![vec![sym("w"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard")],
                vec![sym("ret"), 1]
            ]
        ]
    } else {
        vec![
            vec![
                sym("routine"),
                "rt_wasm_nan_vis",
                vec![vec![sym("w"), sym("i64")], vec![sym("st"), sym("ptr")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("vp"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 0]],
                        vec![sym("vc"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 8]],
                        vec![sym("vl"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 16]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">="), vec![sym("+"), sym("vl"), sym("vl")], sym("vc")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("nc"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym("=="), sym("vc"), 64], 512, vec![sym("shl"), sym("vc"), 1]]
                                ],
                                vec![
                                    sym("nv"),
                                    sym("i64"),
                                    vec![sym("sys"), sym("mmap"), 0, vec![sym("shl"), sym("nc"), 3], 3, 34, -1, 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<="), sym("nv"), 0], vec![sym("u>"), sym("nv"), -4096]],
                                vec![sym("ret"), -1]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("j"), sym("i64"), 0], vec![sym("nm"), sym("i64"), vec![sym("-"), sym("nc"), 1]]],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("j"), sym("vc")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("k"),
                                                sym("i64"),
                                                vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("vp")], sym("j"), 8, 0]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("k"), 0],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("sl"),
                                                        sym("i64"),
                                                        vec![sym("and"), vec![sym("*"), vec![sym("shr"), sym("k"), 3], -7046029254386353131], sym("nm")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("while"),
                                                    vec![
                                                        sym("!="),
                                                        vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("nv")], sym("sl"), 8, 0],
                                                        0
                                                    ],
                                                    vec![sym("set!"), sym("sl"), vec![sym("and"), vec![sym("+"), sym("sl"), 1], sym("nm")]]
                                                ],
                                                vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("nv")], sym("sl"), 8, 0, sym("k")]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("vc"), 64],
                                vec![sym("sys-void"), sym("munmap"), sym("vp"), vec![sym("shl"), sym("vc"), 3]]
                            ],
                            vec![sym("set!"), sym("vp"), sym("nv")],
                            vec![sym("set!"), sym("vc"), sym("nc")],
                            vec![sym("store"), sym("i64"), sym("st"), 0, sym("vp")],
                            vec![sym("store"), sym("i64"), sym("st"), 8, sym("vc")]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("msk"), sym("i64"), vec![sym("-"), sym("vc"), 1]],
                            vec![
                                sym("sl"),
                                sym("i64"),
                                vec![sym("and"), vec![sym("*"), vec![sym("shr"), sym("w"), 3], -7046029254386353131], sym("msk")]
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("e"),
                                        sym("i64"),
                                        vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("vp")], sym("sl"), 8, 0]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("e"), sym("w")], vec![sym("ret"), 1]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("e"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("vp")], sym("sl"), 8, 0, sym("w")],
                                        vec![sym("store"), sym("i64"), sym("st"), 16, vec![sym("+"), sym("vl"), 1]],
                                        vec![sym("ret"), 0]
                                    ]
                                ],
                                vec![sym("set!"), sym("sl"), vec![sym("and"), vec![sym("+"), sym("sl"), 1], sym("msk")]]
                            ]
                        ],
                        vec![sym("ret"), 0]
                    ]
                ]
            ],
            vec![
                sym("routine"),
                "rt_wasm_nan_push",
                vec![vec![sym("w"), sym("i64")], vec![sym("st"), sym("ptr")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("tg"), 1], vec![sym("!="), sym("tg"), 5]],
                        vec![sym("ret"), 0]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("sp"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 24]],
                            vec![sym("sc"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 32]],
                            vec![sym("sl"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 40]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("sl"), sym("sc")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("nc"),
                                        sym("i64"),
                                        vec![sym("if"), vec![sym("=="), sym("sc"), 64], 512, vec![sym("shl"), sym("sc"), 1]]
                                    ],
                                    vec![
                                        sym("ns"),
                                        sym("i64"),
                                        vec![sym("sys"), sym("mmap"), 0, vec![sym("shl"), sym("nc"), 3], 3, 34, -1, 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("<="), sym("ns"), 0], vec![sym("u>"), sym("ns"), -4096]],
                                    vec![sym("ret"), 1]
                                ],
                                vec![
                                    sym("memcpy"),
                                    vec![sym("i64->ptr"), sym("ns")],
                                    vec![sym("i64->ptr"), sym("sp")],
                                    vec![sym("shl"), sym("sl"), 3]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("sc"), 64],
                                    vec![sym("sys-void"), sym("munmap"), sym("sp"), vec![sym("shl"), sym("sc"), 3]]
                                ],
                                vec![sym("set!"), sym("sp"), sym("ns")],
                                vec![sym("set!"), sym("sc"), sym("nc")],
                                vec![sym("store"), sym("i64"), sym("st"), 24, sym("sp")],
                                vec![sym("store"), sym("i64"), sym("st"), 32, sym("sc")]
                            ]
                        ],
                        vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], sym("sl"), 8, 0, sym("w")],
                        vec![sym("store"), sym("i64"), sym("st"), 40, vec![sym("+"), sym("sl"), 1]],
                        vec![sym("ret"), 0]
                    ]
                ]
            ],
            vec![
                sym("routine"),
                "rt_w1d_has_nan",
                vec![vec![sym("root_w"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![vec![sym("tg0"), sym("i64"), vec![sym("and"), sym("root_w"), 7]]],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("tg0"), 1], vec![sym("!="), sym("tg0"), 5]],
                        vec![sym("ret"), 0]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("vbuf"), sym("ptr"), vec![sym("alloca"), 512]],
                            vec![sym("sbuf"), sym("ptr"), vec![sym("alloca"), 512]],
                            vec![sym("st"), sym("ptr"), vec![sym("alloca"), 48]],
                            vec![sym("res"), sym("i64"), 0]
                        ],
                        vec![sym("memset"), sym("vbuf"), vec![sym("trunc"), sym("i8"), 0], 512],
                        vec![sym("store"), sym("i64"), sym("st"), 0, vec![sym("ptr->i64"), sym("vbuf")]],
                        vec![sym("store"), sym("i64"), sym("st"), 8, 64],
                        vec![sym("store"), sym("i64"), sym("st"), 16, 0],
                        vec![sym("store"), sym("i64"), sym("st"), 24, vec![sym("ptr->i64"), sym("sbuf")]],
                        vec![sym("store"), sym("i64"), sym("st"), 32, 64],
                        vec![sym("store"), sym("i64"), sym("st"), 40, 1],
                        vec![sym("store"), sym("i64"), sym("sbuf"), 0, sym("root_w")],
                        vec![
                            sym("while"),
                            vec![sym(">"), vec![sym("load"), sym("i64"), sym("st"), 40], 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("sl"), sym("i64"), vec![sym("-"), vec![sym("load"), sym("i64"), sym("st"), 40], 1]],
                                    vec![
                                        sym("cur"),
                                        sym("i64"),
                                        vec![
                                            sym("loadx"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("load"), sym("i64"), sym("st"), 24]],
                                            sym("sl"),
                                            8,
                                            0
                                        ]
                                    ],
                                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("cur"), 7]]
                                ],
                                vec![sym("store"), sym("i64"), sym("st"), 40, sym("sl")],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("tg"), 1],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("vr"), sym("i64"), vec![sym("call"), "rt_wasm_nan_vis", sym("cur"), sym("st")]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("vr"), 0],
                                            vec![sym("progn"), vec![sym("set!"), sym("res"), 4], vec![sym("break")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("vr"), 0],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 1]]]],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("or"),
                                                        vec![
                                                            sym("!="),
                                                            vec![sym("call"), "rt_wasm_nan_push", vec![sym("load"), sym("i64"), sym("pp"), 16], sym("st")],
                                                            0
                                                        ],
                                                        vec![
                                                            sym("!="),
                                                            vec![sym("call"), "rt_wasm_nan_push", vec![sym("load"), sym("i64"), sym("pp"), 8], sym("st")],
                                                            0
                                                        ]
                                                    ],
                                                    vec![sym("progn"), vec![sym("set!"), sym("res"), 4], vec![sym("break")]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("tg"), 5],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("cur"), 5]]],
                                                vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), sym("op"), 0]],
                                                vec![sym("sub"), sym("i64"), vec![sym("and"), sym("hdr"), 248]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("sub"), 216],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("fv"), sym("f64"), vec![sym("load"), sym("f64"), sym("op"), 8]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("not"), vec![sym("f-ord"), sym("fv"), sym("fv")]],
                                                        vec![sym("progn"), vec![sym("set!"), sym("res"), 1], vec![sym("break")]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("or"),
                                                        vec![sym("=="), sym("sub"), 56],
                                                        vec![sym("=="), sym("sub"), 88],
                                                        vec![sym("=="), sym("sub"), 120]
                                                    ],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("vr"), sym("i64"), vec![sym("call"), "rt_wasm_nan_vis", sym("cur"), sym("st")]]],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<"), sym("vr"), 0],
                                                            vec![sym("progn"), vec![sym("set!"), sym("res"), 4], vec![sym("break")]]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), sym("vr"), 0],
                                                            vec![
                                                                sym("let"),
                                                                vec![
                                                                    vec![
                                                                        sym("n"),
                                                                        sym("i64"),
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym("=="), sym("sub"), 120],
                                                                            vec![sym("shr"), vec![sym("-"), vec![sym("shr"), sym("hdr"), 8], 16], 3],
                                                                            vec![sym("load"), sym("i64"), sym("op"), 8]
                                                                        ]
                                                                    ],
                                                                    vec![sym("k"), sym("i64"), 0]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![
                                                                        sym("and"),
                                                                        vec![sym("=="), sym("sub"), 120],
                                                                        vec![
                                                                            sym("!="),
                                                                            vec![sym("call"), "rt_wasm_nan_push", vec![sym("load"), sym("i64"), sym("op"), 8], sym("st")],
                                                                            0
                                                                        ]
                                                                    ],
                                                                    vec![sym("progn"), vec![sym("set!"), sym("res"), 4], vec![sym("break")]]
                                                                ],
                                                                vec![
                                                                    sym("while"),
                                                                    vec![sym("<"), sym("k"), sym("n")],
                                                                    vec![
                                                                        sym("let"),
                                                                        vec![
                                                                            vec![
                                                                                sym("fv"),
                                                                                sym("f64"),
                                                                                vec![
                                                                                    sym("if"),
                                                                                    vec![sym("=="), sym("sub"), 88],
                                                                                    vec![sym("f32->f64"), vec![sym("loadx"), sym("f32"), sym("op"), sym("k"), 4, 16]],
                                                                                    vec![sym("loadx"), sym("f64"), sym("op"), sym("k"), 8, 16]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym("not"), vec![sym("f-ord"), sym("fv"), sym("fv")]],
                                                                            vec![sym("progn"), vec![sym("set!"), sym("res"), 1], vec![sym("break")]]
                                                                        ]
                                                                    ],
                                                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                                                ],
                                                                vec![sym("if"), vec![sym("!="), sym("res"), 0], vec![sym("break")]]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("sub"), 168],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("rh"), sym("i64"), vec![sym("load"), sym("i64"), sym("op"), 16]]],
                                                            vec![
                                                                sym("if"),
                                                                vec![
                                                                    sym("and"),
                                                                    vec![sym(">"), vec![sym("load"), sym("i64"), sym("op"), 8], 0],
                                                                    vec![sym("!="), sym("rh"), 7]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("!="), vec![sym("call"), "rt_wasm_nan_push", sym("rh"), sym("st")], 0],
                                                                    vec![sym("progn"), vec![sym("set!"), sym("res"), 4], vec![sym("break")]]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("or"), vec![sym("=="), sym("sub"), 104], vec![sym("=="), sym("sub"), 232]],
                                                            vec![
                                                                sym("let"),
                                                                vec![vec![sym("vr"), sym("i64"), vec![sym("call"), "rt_wasm_nan_vis", sym("cur"), sym("st")]]],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("<"), sym("vr"), 0],
                                                                    vec![sym("progn"), vec![sym("set!"), sym("res"), 4], vec![sym("break")]]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("=="), sym("vr"), 0],
                                                                    vec![
                                                                        sym("let"),
                                                                        vec![
                                                                            vec![
                                                                                sym("n"),
                                                                                sym("i64"),
                                                                                vec![
                                                                                    sym("if"),
                                                                                    vec![sym("=="), sym("sub"), 104],
                                                                                    vec![sym("load"), sym("i64"), sym("op"), 8],
                                                                                    vec![sym("shr"), vec![sym("-"), vec![sym("shr"), sym("hdr"), 8], 16], 3]
                                                                                ]
                                                                            ],
                                                                            vec![sym("k"), sym("i64"), 0]
                                                                        ],
                                                                        vec![
                                                                            sym("while"),
                                                                            vec![sym("<"), sym("k"), sym("n")],
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![
                                                                                    sym("!="),
                                                                                    vec![
                                                                                        sym("call"),
                                                                                        "rt_wasm_nan_push",
                                                                                        vec![sym("loadx"), sym("i64"), sym("op"), sym("k"), 8, 16],
                                                                                        sym("st")
                                                                                    ],
                                                                                    0
                                                                                ],
                                                                                vec![sym("progn"), vec![sym("set!"), sym("res"), 4], vec![sym("break")]]
                                                                            ],
                                                                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                                                        ],
                                                                        vec![sym("if"), vec![sym("!="), sym("res"), 0], vec![sym("break")]]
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
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("st"), 8], 64],
                            vec![
                                sym("sys-void"),
                                sym("munmap"),
                                vec![sym("load"), sym("i64"), sym("st"), 0],
                                vec![sym("shl"), vec![sym("load"), sym("i64"), sym("st"), 8], 3]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("st"), 32], 64],
                            vec![
                                sym("sys-void"),
                                sym("munmap"),
                                vec![sym("load"), sym("i64"), sym("st"), 24],
                                vec![sym("shl"), vec![sym("load"), sym("i64"), sym("st"), 32], 3]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("res"), 4],
                            vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret"), 0]]
                        ],
                        vec![sym("ret"), sym("res")]
                    ]
                ]
            ],
            vec![
                sym("routine"),
                "rt_w1d_eq_self_fast",
                vec![vec![sym("w"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("tg"), 1], vec![sym("!="), sym("tg"), 5]],
                        vec![sym("ret"), 1]
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("if"), vec![sym("=="), vec![sym("call"), "rt_w1d_has_nan", sym("w")], 0], 1, 0]
                    ]
                ]
            ]
        ]
    }
}

/// Subtype-pruned `rt_b_put` omitting unreachable typed-vector / map arms proven unconstructible in `caps`.
// local
fn xa_be_wasm_diet_put_routine(caps: Val, rt_set: Val) -> Val {
    let a0 = if (al_truthy(&(caps.get("has-u8v"))) && (!rt_set.get("rt_b_u8_vec_set").is_none())) {
        vec![
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 248],
                vec![sym("tailcall"), "rt_b_u8_vec_set", sym("col"), sym("k"), sym("v")]
            ]
        ]
    } else {
        None
    };
    let a1 = if (al_truthy(&(caps.get("has-i32v"))) && (!rt_set.get("rt_b_i32_vec_set").is_none())) {
        cons(
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 184],
                vec![sym("tailcall"), "rt_b_i32_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            a0
        )
    } else {
        a0
    };
    let a2 = if (al_truthy(&(caps.get("has-f32v"))) && (!rt_set.get("rt_b_f32_vec_set").is_none())) {
        cons(
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 88],
                vec![sym("tailcall"), "rt_b_f32_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            a1
        )
    } else {
        a1
    };
    let a3 = if (al_truthy(&(caps.get("has-f64v"))) && (!rt_set.get("rt_b_f64_vec_set").is_none())) {
        cons(
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 56],
                vec![sym("tailcall"), "rt_b_f64_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            a2
        )
    } else {
        a2
    };
    let a4 = if (al_truthy(&(caps.get("has-i64v"))) && (!rt_set.get("rt_b_i64_vec_set").is_none())) {
        cons(
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 136],
                vec![sym("tailcall"), "rt_b_i64_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            a3
        )
    } else {
        a3
    };
    let a5 = if ((al_truthy(&(caps.get("has-vec"))) ||
                al_truthy(&(caps.get("has-f64s"))) ||
                al_truthy(&(caps.get("has-i64s")))) &&
            (!rt_set.get("rt_b_vec_set").is_none())) {
        cons(
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("=="), sym("sub"), 104],
                    vec![sym("=="), sym("sub"), 120],
                    vec![sym("=="), sym("sub"), 152]
                ],
                vec![sym("tailcall"), "rt_b_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            a4
        )
    } else {
        a4
    };
    let a6 = if (al_truthy(&(caps.get("has-map"))) && (!rt_set.get("rt_w1d_map_put_unchecked").is_none())) {
        cons(
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 168],
                vec![sym("tailcall"), "rt_w1d_map_put_unchecked", sym("col"), sym("k"), sym("v")]
            ],
            a5
        )
    } else {
        a5
    };
    vec![
        sym("routine"),
        "rt_b_put",
        vec![vec![sym("col"), sym("val")], vec![sym("k"), sym("val")], vec![sym("v"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let*"),
            vec![
                vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("col")]],
                vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
            ],
            if a6.is_none() {
                vec![sym("set!"), sym("tg"), sym("tg")]
            } else {
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 5],
                    cons(
                        sym("let"),
                        cons(
                            vec![
                                vec![
                                    sym("sub"),
                                    sym("i64"),
                                    vec![
                                        sym("and"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                        248
                                    ]
                                ]
                            ],
                            a6
                        )
                    )
                ]
            },
            vec![sym("tailcall"), "rt_w1d_err_expects_val", vec![sym("data"), "rt_d_ef_put"], sym("w")]
        ]
    ]
}

/// Subtype-pruned `rt_b_at` omitting unreachable typed-vector / slice / raw-struct arms proven unconstructible in `caps`.
// local
fn xa_be_wasm_diet_at_routine(caps: Val, rt_set: Val) -> Val {
    let a0 = if (al_truthy(&(caps.get("has-u8v"))) && (!rt_set.get("rt_b_u8_vec_ref").is_none())) {
        vec![
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 248],
                vec![sym("tailcall"), "rt_b_u8_vec_ref", sym("col"), sym("idx")]
            ]
        ]
    } else {
        None
    };
    let a1 = if (al_truthy(&(caps.get("has-i32v"))) && (!rt_set.get("rt_b_i32_vec_ref").is_none())) {
        cons(
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 184],
                vec![sym("tailcall"), "rt_b_i32_vec_ref", sym("col"), sym("idx")]
            ],
            a0
        )
    } else {
        a0
    };
    let a2 = if (al_truthy(&(caps.get("has-f32v"))) && (!rt_set.get("rt_b_f32_vec_ref").is_none())) {
        cons(
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 88],
                vec![sym("tailcall"), "rt_b_f32_vec_ref", sym("col"), sym("idx")]
            ],
            a1
        )
    } else {
        a1
    };
    let a3 = if (al_truthy(&(caps.get("has-f64v"))) && (!rt_set.get("rt_b_f64_vec_ref").is_none())) {
        cons(
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 56],
                vec![sym("tailcall"), "rt_b_f64_vec_ref", sym("col"), sym("idx")]
            ],
            a2
        )
    } else {
        a2
    };
    let a4 = if (al_truthy(&(caps.get("has-i64v"))) && (!rt_set.get("rt_b_i64_vec_ref").is_none())) {
        cons(
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 136],
                vec![sym("tailcall"), "rt_b_i64_vec_ref", sym("col"), sym("idx")]
            ],
            a3
        )
    } else {
        a3
    };
    let a5 = if (al_truthy(&(caps.get("has-slice"))) && (!rt_set.get("rt_b_slice_ref").is_none())) {
        cons(
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 200],
                vec![sym("tailcall"), "rt_b_slice_ref", sym("col"), sym("idx")]
            ],
            a4
        )
    } else {
        a4
    };
    let a6 = if (al_truthy(&(caps.get("has-i64s"))) && (!rt_set.get("rt_w1d_raws_at").is_none())) {
        cons(
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 152],
                vec![sym("tailcall"), "rt_w1d_raws_at", sym("col"), sym("idx"), 1]
            ],
            a5
        )
    } else {
        a5
    };
    let a7 = if (al_truthy(&(caps.get("has-f64s"))) && (!rt_set.get("rt_w1d_raws_at").is_none())) {
        cons(
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 120],
                vec![sym("tailcall"), "rt_w1d_raws_at", sym("col"), sym("idx"), 0]
            ],
            a6
        )
    } else {
        a6
    };
    let a8 = if (al_truthy(&(caps.get("has-vec"))) && (!rt_set.get("rt_b_vec_ref").is_none())) {
        cons(
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 104],
                vec![sym("tailcall"), "rt_b_vec_ref", sym("col"), sym("idx")]
            ],
            a7
        )
    } else {
        a7
    };
    vec![
        sym("routine"),
        "rt_b_at",
        vec![vec![sym("col"), sym("val")], vec![sym("idx"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let*"),
            vec![
                vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("col")]],
                vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("tg"), 2],
                vec![sym("tailcall"), "rt_b_char_code_at", sym("col"), sym("idx")]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("tg"), 1], vec![sym("=="), sym("w"), 7]],
                vec![sym("tailcall"), "rt_b_nth", sym("idx"), sym("col")]
            ],
            if a8.is_none() {
                vec![sym("set!"), sym("tg"), sym("tg")]
            } else {
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 5],
                    cons(
                        sym("let"),
                        cons(
                            vec![
                                vec![
                                    sym("sub"),
                                    sym("i64"),
                                    vec![
                                        sym("and"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                        248
                                    ]
                                ]
                            ],
                            a8
                        )
                    )
                ]
            },
            vec![sym("tailcall"), "rt_w1d_err_expects_val", vec![sym("data"), "rt_d_ef_at"], sym("w")]
        ]
    ]
}

/// Subtype-pruned `rt_b_str` omitting `rt_b_f64_to_str` and `rt_b_slice_to_string` when unconstructible.
// local
fn xa_be_wasm_diet_str_routine(caps: Val, rt_set: Val) -> Val {
    let a0 = if (al_truthy(&(caps.get("has-f64"))) && (!rt_set.get("rt_b_f64_to_str").is_none())) {
        vec![
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 216],
                vec![sym("tailcall"), "rt_b_f64_to_str", sym("x")]
            ]
        ]
    } else {
        None
    };
    let a1 = if (al_truthy(&(caps.get("has-slice"))) && (!rt_set.get("rt_b_slice_to_string").is_none())) {
        cons(
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 200],
                vec![sym("tailcall"), "rt_b_slice_to_string", sym("x")]
            ],
            a0
        )
    } else {
        a0
    };
    vec![
        sym("routine"),
        "rt_b_str",
        vec![vec![sym("x"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let*"),
            vec![
                vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
            ],
            vec![sym("if"), vec![sym("=="), sym("tg"), 2], vec![sym("ret"), sym("x")]],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("tg"), 0], vec![sym("=="), sym("tg"), 6]],
                vec![sym("tailcall"), "rt_b_number_to_string", sym("x")]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("tg"), 3], vec![sym("=="), sym("w"), 7]],
                vec![sym("tailcall"), "rt_b_symbol_to_string", sym("x")]
            ],
            if a1.is_none() {
                vec![sym("set!"), sym("tg"), sym("tg")]
            } else {
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 5],
                    cons(
                        sym("let"),
                        cons(
                            vec![
                                vec![
                                    sym("sub"),
                                    sym("i64"),
                                    vec![
                                        sym("and"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                        248
                                    ]
                                ]
                            ],
                            a1
                        )
                    )
                ]
            },
            vec![sym("tailcall"), "rt_b_format_sexp", sym("x")]
        ]
    ]
}

/// Subtype-pruned `rt_w1d_fmt_inner` omitting `rt_b_f64_to_str` / `rt_f64_box` when `has-f64` is nil.
// local
fn xa_be_wasm_diet_fmt_inner_routine(caps: Val, rt_set: Val) -> Val {
    let f64_arm = if (al_truthy(&(caps.get("has-f64"))) && (!rt_set.get("rt_b_f64_to_str").is_none())) {
        vec![
            sym("if"),
            vec![sym("=="), sym("sub"), 216],
            vec![sym("ret"), vec![sym("call-rt"), "rt_b_f64_to_str", sym("x")]]
        ]
    } else {
        vec![sym("set!"), sym("sub"), sym("sub")]
    };
    let raws_arm = if ((al_truthy(&(caps.get("has-f64s"))) || al_truthy(&(caps.get("has-i64s")))) &&
            (!rt_set.get("rt_w1d_i64_to_val").is_none())) {
        vec![
            sym("if"),
            vec![sym("or"), vec![sym("=="), sym("sub"), 120], vec![sym("=="), sym("sub"), 152]],
            vec![
                sym("let"),
                vec![
                    vec![sym("n"), sym("i64"), vec![sym("shr"), vec![sym("-"), vec![sym("shr"), sym("hdr"), 8], 8], 3]],
                    vec![
                        sym("rchunks"),
                        sym("val"),
                        vec![sym("call"), "rt_b_cons", vec![sym("data"), "rt_d_vec_open"], vec![None]]
                    ],
                    vec![sym("tot"), sym("i64"), 2],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("i"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("set!"),
                                sym("rchunks"),
                                vec![sym("call"), "rt_b_cons", vec![sym("data"), "rt_d_sp"], sym("rchunks")]
                            ],
                            vec![sym("set!"), sym("tot"), vec![sym("+"), sym("tot"), 1]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("oc"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("x")], 5]],
                            vec![
                                sym("el"),
                                sym("val"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("i"), 0],
                                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("oc")], 8],
                                    if (al_truthy(&(caps.get("has-f64s"))) && (!rt_set.get("rt_f64_box").is_none())) {
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("sub"), 120],
                                            vec![
                                                sym("call"),
                                                "rt_f64_box",
                                                vec![sym("loadx"), sym("f64"), vec![sym("i64->ptr"), sym("oc")], sym("i"), 8, 8]
                                            ],
                                            vec![
                                                sym("call"),
                                                "rt_w1d_i64_to_val",
                                                vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("oc")], sym("i"), 8, 8]
                                            ]
                                        ]
                                    } else {
                                        vec![
                                            sym("call"),
                                            "rt_w1d_i64_to_val",
                                            vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("oc")], sym("i"), 8, 8]
                                        ]
                                    }
                                ]
                            ],
                            vec![sym("es"), sym("val"), vec![sym("call"), "rt_b_format_sexp", sym("el")]]
                        ],
                        vec![sym("set!"), sym("rchunks"), vec![sym("call"), "rt_b_cons", sym("es"), sym("rchunks")]],
                        vec![
                            sym("set!"),
                            sym("tot"),
                            vec![
                                sym("+"),
                                sym("tot"),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("es")], 2]],
                                    8
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("rchunks"),
                    vec![sym("call"), "rt_b_cons", vec![sym("data"), "rt_d_rparen"], sym("rchunks")]
                ],
                vec![sym("tailcall"), "rt_w1d_join_rev_chunks", sym("rchunks"), vec![sym("+"), sym("tot"), 1]]
            ]
        ]
    } else {
        vec![sym("set!"), sym("sub"), sym("sub")]
    };
    vec![
        sym("routine"),
        "rt_w1d_fmt_inner",
        vec![vec![sym("x"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("let*"),
            vec![
                vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                vec![sym("tg"), sym("i64"), vec![sym("and"), sym("w"), 7]]
            ],
            vec![sym("if"), vec![sym("=="), sym("w"), 7], vec![sym("ret"), vec![sym("data"), "rt_d_nil"]]],
            vec![
                sym("if"),
                vec![sym("=="), sym("w"), vec![sym("val->i64"), vec![sym("true")]]],
                vec![sym("ret"), vec![sym("data"), "rt_d_t"]]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("tg"), 0], vec![sym("=="), sym("tg"), 6]],
                vec![sym("tailcall"), "rt_b_number_to_string", sym("x")]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("tg"), 2],
                vec![sym("tailcall"), "rt_w1d_quote_bytes", sym("x"), 0]
            ],
            vec![sym("if"), vec![sym("=="), sym("tg"), 3], vec![sym("tailcall"), "rt_w1d_fmt_sym", sym("x")]],
            vec![sym("if"), vec![sym("=="), sym("tg"), 4], vec![sym("ret"), vec![sym("data"), "rt_d_clo_str"]]],
            vec![sym("if"), vec![sym("=="), sym("tg"), 1], vec![sym("tailcall"), "rt_w1d_fmt_list", sym("x")]],
            vec![
                sym("if"),
                vec![sym("=="), sym("tg"), 5],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("op_i"), sym("i64"), vec![sym("-"), sym("w"), 5]],
                        vec![sym("hdr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("op_i")], 0]],
                        vec![sym("sub"), sym("i64"), vec![sym("and"), sym("hdr"), 248]]
                    ],
                    f64_arm,
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 200],
                        vec![sym("tailcall"), "rt_w1d_quote_bytes", sym("x"), 1]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 168],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_fmt_tag_len",
                            vec![sym("data"), "rt_d_fmt_map_pfx"],
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("op_i")], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 136],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_fmt_tag_len",
                            vec![sym("data"), "rt_d_fmt_i64v_pfx"],
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("op_i")], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 56],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_fmt_tag_len",
                            vec![sym("data"), "rt_d_fmt_f64v_pfx"],
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("op_i")], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 88],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_fmt_tag_len",
                            vec![sym("data"), "rt_d_fmt_f32v_pfx"],
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("op_i")], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 184],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_fmt_tag_len",
                            vec![sym("data"), "rt_d_fmt_i32v_pfx"],
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("op_i")], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 248],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_fmt_tag_len",
                            vec![sym("data"), "rt_d_fmt_u8v_pfx"],
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("op_i")], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 176],
                        vec![sym("ret"), vec![sym("data"), "rt_d_fmt_fut"]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 72],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("pv"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("op_i")], 8]],
                                vec![sym("ns"), sym("val"), vec![sym("call"), "rt_w1d_u64_to_str", vec![sym("shr"), sym("pv"), 32]]],
                                vec![
                                    sym("ls"),
                                    sym("val"),
                                    vec![sym("call"), "rt_w1d_u64_to_str", vec![sym("and"), sym("pv"), 4294967295]]
                                ],
                                vec![
                                    sym("s1"),
                                    sym("val"),
                                    vec![sym("call"), "rt_str_append2", vec![sym("data"), "rt_d_fmt_pid_pfx"], sym("ns")]
                                ],
                                vec![
                                    sym("s2"),
                                    sym("val"),
                                    vec![sym("call"), "rt_str_append2", sym("s1"), vec![sym("data"), "rt_d_fmt_dotch"]]
                                ],
                                vec![sym("s3"), sym("val"), vec![sym("call"), "rt_str_append2", sym("s2"), sym("ls")]]
                            ],
                            vec![sym("tailcall"), "rt_str_append2", sym("s3"), vec![sym("data"), "rt_d_fmt_gt"]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 104],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("op_i")], 8]],
                                vec![
                                    sym("rchunks"),
                                    sym("val"),
                                    vec![sym("call"), "rt_b_cons", vec![sym("data"), "rt_d_vec_open"], vec![None]]
                                ],
                                vec![sym("tot"), sym("i64"), 2],
                                vec![sym("i"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("n")],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("i"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("set!"),
                                            sym("rchunks"),
                                            vec![sym("call"), "rt_b_cons", vec![sym("data"), "rt_d_sp"], sym("rchunks")]
                                        ],
                                        vec![sym("set!"), sym("tot"), vec![sym("+"), sym("tot"), 1]]
                                    ]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("el"),
                                            sym("val"),
                                            vec![
                                                sym("loadx"),
                                                sym("val"),
                                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("x")], 5]],
                                                sym("i"),
                                                8,
                                                16
                                            ]
                                        ],
                                        vec![sym("es"), sym("val"), vec![sym("call"), "rt_b_format_sexp", sym("el")]]
                                    ],
                                    vec![sym("set!"), sym("rchunks"), vec![sym("call"), "rt_b_cons", sym("es"), sym("rchunks")]],
                                    vec![
                                        sym("set!"),
                                        sym("tot"),
                                        vec![
                                            sym("+"),
                                            sym("tot"),
                                            vec![
                                                sym("load"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("es")], 2]],
                                                8
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("rchunks"),
                                vec![sym("call"), "rt_b_cons", vec![sym("data"), "rt_d_rparen"], sym("rchunks")]
                            ],
                            vec![sym("tailcall"), "rt_w1d_join_rev_chunks", sym("rchunks"), vec![sym("+"), sym("tot"), 1]]
                        ]
                    ],
                    raws_arm
                ]
            ],
            vec![sym("ret"), vec![sym("data"), "rt_d_obj_str"]]
        ]
    ]
}

/// Build one zero-float stub routine `(a val) (b val) -> val` raising `rt_err_not_num`.
// local
fn xa_be_wasm_diet_no_f64_one(nm: Val) -> Val {
    vec![
        sym("routine"),
        nm,
        vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![sym("call-void"), "rt_err_not_num"],
        vec![sym("ret"), vec![None]]
    ]
}

/// Zero-float stubs for `rt_b_f64_{add,sub,mul,div}` when `has-f64` is provably false.
// local
fn xa_be_wasm_diet_no_f64_arith(rt_set: Val) -> Val {
    let r0 = if (!rt_set.get("rt_b_f64_div").is_none()) {
        vec![xa_be_wasm_diet_no_f64_one("rt_b_f64_div")]
    } else {
        None
    };
    let r1 = if (!rt_set.get("rt_b_f64_mul").is_none()) {
        cons(xa_be_wasm_diet_no_f64_one("rt_b_f64_mul"), r0)
    } else {
        r0
    };
    let r2 = if (!rt_set.get("rt_b_f64_sub").is_none()) {
        cons(xa_be_wasm_diet_no_f64_one("rt_b_f64_sub"), r1)
    } else {
        r1
    };
    if (!rt_set.get("rt_b_f64_add").is_none()) {
        cons(xa_be_wasm_diet_no_f64_one("rt_b_f64_add"), r2)
    } else {
        r2
    }
}

/// Compact HAMT map entrypoints delegating to the generic `rt_w1d_map_put_slow` / `rt_w1d_map_find_slow` routines,
/// dropping ~16 KiB of duplicated 2-level unrolled native-x64 HAMT specializations while keeping exact semantics.
// local
fn xa_be_wasm_diet_hamt_routines(rt_set: Val) -> Val {
    let has_err = (!rt_set.get("rt_w1d_err_not_map_val").is_none());
    let p0 = if (al_truthy(&(has_err)) && (!rt_set.get("rt_w1d_map_put_slow").is_none())) {
        vec![
            vec![
                sym("routine"),
                "rt_w1d_map_put_unchecked",
                vec![vec![sym("m"), sym("val")], vec![sym("k"), sym("val")], vec![sym("v"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![sym("tailcall"), "rt_w1d_map_put_slow", sym("m"), sym("k"), sym("v")]
            ],
            vec![
                sym("routine"),
                "rt_b_map_put",
                vec![vec![sym("m"), sym("val")], vec![sym("k"), sym("val")], vec![sym("v"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("m")]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                            vec![
                                sym("!="),
                                vec![
                                    sym("and"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                                    248
                                ],
                                168
                            ]
                        ],
                        vec![sym("tailcall"), "rt_w1d_err_not_map_val"]
                    ],
                    vec![sym("tailcall"), "rt_w1d_map_put_slow", sym("m"), sym("k"), sym("v")]
                ]
            ],
            vec![
                sym("routine"),
                "rt_fbip_map_put",
                vec![vec![sym("m"), sym("val")], vec![sym("k"), sym("val")], vec![sym("v"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![sym("tailcall"), "rt_b_map_put", sym("m"), sym("k"), sym("v")]
            ]
        ]
    } else {
        None
    };
    let g0 = if (al_truthy(&(has_err)) && (!rt_set.get("rt_w1d_map_find_slow").is_none())) {
        vec![
            vec![
                sym("routine"),
                "rt_b_map_get_raw",
                vec![vec![sym("m"), sym("val")], vec![sym("k"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("r"),
                            sym("val"),
                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("m")]], 11]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("r")], 7], vec![sym("ret"), vec![None]]],
                    vec![sym("tailcall"), "rt_w1d_map_find_slow", sym("r"), sym("k"), 1]
                ]
            ],
            vec![
                sym("routine"),
                "rt_b_map_has_raw",
                vec![vec![sym("m"), sym("val")], vec![sym("k"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("r"),
                            sym("val"),
                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("m")]], 11]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("r")], 7], vec![sym("ret"), vec![None]]],
                    vec![sym("tailcall"), "rt_w1d_map_find_slow", sym("r"), sym("k"), 2]
                ]
            ],
            vec![
                sym("routine"),
                "rt_b_map_get",
                vec![vec![sym("m"), sym("val")], vec![sym("k"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("m")]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                            vec![
                                sym("!="),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], -5], 248],
                                168
                            ]
                        ],
                        vec![sym("tailcall"), "rt_w1d_err_not_map_val"]
                    ],
                    vec![sym("tailcall"), "rt_b_map_get_raw", sym("m"), sym("k")]
                ]
            ],
            vec![
                sym("routine"),
                "rt_b_map_has",
                vec![vec![sym("m"), sym("val")], vec![sym("k"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("m")]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                            vec![
                                sym("!="),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], -5], 248],
                                168
                            ]
                        ],
                        vec![sym("tailcall"), "rt_w1d_err_not_map_val"]
                    ],
                    vec![sym("tailcall"), "rt_b_map_has_raw", sym("m"), sym("k")]
                ]
            ]
        ]
    } else {
        None
    };
    xa_append_fast(p0, g0)
}

/// Keep only Alien-S override forms whose routine name was retained in shaken `rt-set`.
pub fn xa_be_wasm_filter_present_forms(forms: Val, rt_set: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        let nm = xa_air_rt_routine_name(f);
        xa_be_wasm_filter_present_forms(tail(forms), rt_set, (if rt_set.get(nm).is_none() { acc } else { cons(f, acc) }))
    }
}

/// Assemble all compact Wasm32 runtime overrides gated on presence in `rt-set` and closed-world `caps`.
pub fn xa_be_wasm_rt_diet_overrides(caps: Val, rt_set: Val) -> Val {
    let uses_syms = (!caps.get("uses-syms").is_none());
    let uses_heap = (!caps.get("uses-heap").is_none());
    let has_cstr_num = (!rt_set.get("rt_cstr_to_num").is_none());
    let has_big = ((!caps.get("has-big").is_none()) && (!rt_set.get("rt_w1n_fmt_big").is_none()));
    let has_flt = (
        (!caps.get("has-f64").is_none()) ||
        (
            (!caps.get("has-f64v").is_none()) ||
            ((!caps.get("has-f32v").is_none()) || (!caps.get("has-f64s").is_none()))
        )
    );
    let r0 = cons(
        vec![
            sym("routine"),
            "rt_restore_heap_regs",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret")]
        ],
        cons(
            xa_be_wasm_diet_init_tc_routine(uses_syms, uses_heap),
            xa_append_fast(
                xa_be_wasm_diet_gc_hooks(uses_syms, rt_set),
                xa_append_fast(xa_be_wasm_diet_hamt_routines(rt_set), xa_be_wasm_diet_sym_routines(has_cstr_num))
            )
        )
    );
    let r0b = if al_truthy(&(has_flt)) {
        r0
    } else {
        xa_append_fast(xa_be_wasm_diet_no_f64_arith(rt_set), r0)
    };
    let r0c = if ((!rt_set.get("rt_f64_parse_fast_raw").is_none()) &&
            (!rt_set.get("rt_w1n_f64_parse_general").is_none())) {
        cons(
            vec![
                sym("routine"),
                "rt_f64_parse_fast_raw",
                vec![vec![sym("s"), sym("val")], vec![sym("slen"), sym("i64")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
            ],
            r0b
        )
    } else {
        r0b
    };
    let r1 = if ((!rt_set.get("rt_b_number_to_string").is_none()) && (!rt_set.get("rt_w1n_fmt_u64").is_none())) {
        xa_append_fast(xa_be_wasm_diet_fmt_num_routines(has_big), r0c)
    } else {
        r0c
    };
    let r2 = if (!rt_set.get("rt_w1d_strbuf_push_i64").is_none()) {
        xa_append_fast(xa_be_wasm_diet_strbuf_i64_routines(), r1)
    } else {
        r1
    };
    let r3 = if (!rt_set.get("rt_crc32c_sw").is_none()) {
        xa_append_fast(xa_be_wasm_diet_crc32c_routines(), r2)
    } else {
        r2
    };
    let r4 = if ((!rt_set.get("rt_b_error").is_none()) && (!rt_set.get("rt_b_format_sexp").is_none())) {
        xa_append_fast(xa_be_wasm_diet_error_routines(), r3)
    } else {
        r3
    };
    let r5 = if (!rt_set.get("rt_w1d_has_nan").is_none()) {
        xa_append_fast(xa_be_wasm_diet_has_nan_routines(has_flt), r4)
    } else {
        r4
    };
    let r6 = if ((!rt_set.get("rt_b_put").is_none()) && (!rt_set.get("rt_w1d_err_expects_val").is_none())) {
        cons(xa_be_wasm_diet_put_routine(caps, rt_set), r5)
    } else {
        r5
    };
    let r7 = if ((!rt_set.get("rt_b_at").is_none()) &&
            (!rt_set.get("rt_w1d_err_expects_val").is_none()) &&
            (!rt_set.get("rt_b_char_code_at").is_none()) &&
            (!rt_set.get("rt_b_nth").is_none())) {
        cons(xa_be_wasm_diet_at_routine(caps, rt_set), r6)
    } else {
        r6
    };
    let r8 = if ((!rt_set.get("rt_b_str").is_none()) &&
            (!rt_set.get("rt_b_number_to_string").is_none()) &&
            (!rt_set.get("rt_b_symbol_to_string").is_none()) &&
            (!rt_set.get("rt_b_format_sexp").is_none())) {
        cons(xa_be_wasm_diet_str_routine(caps, rt_set), r7)
    } else {
        r7
    };
    if ((!rt_set.get("rt_w1d_fmt_inner").is_none()) &&
        (!rt_set.get("rt_w1d_fmt_sym").is_none()) &&
        (!rt_set.get("rt_w1d_fmt_list").is_none()) &&
        (!rt_set.get("rt_w1d_fmt_tag_len").is_none()) &&
        (!rt_set.get("rt_w1d_quote_bytes").is_none()) &&
        (!rt_set.get("rt_w1d_join_rev_chunks").is_none()) &&
        (!rt_set.get("rt_w1d_u64_to_str").is_none())) {
        cons(xa_be_wasm_diet_fmt_inner_routine(caps, rt_set), r8)
    } else {
        r8
    }
}

/// Wrap integer `v` to signed two's-complement width of AIR type `ty` (`0`/`1` for `b1`), or nil for other types.
// local
fn xa_be_wasm_pconst_wrap(v: Val, ty: Val) -> Val {
    if (ty == "b1") {
        if (al_mod(v, 2) == 0) {
            0
        } else {
            1
        }
    } else if (ty == "i8") {
        let u = al_mod(v, 256);
        if (u >= 128) {
            (u - 256)
        } else {
            u
        }
    } else if (ty == "i16") {
        let u = al_mod(v, 65536);
        if (u >= 32768) {
            (u - 65536)
        } else {
            u
        }
    } else if (ty == "i32") {
        let u = al_mod(v, 4294967296);
        if (u >= 2147483648) {
            (u - 4294967296)
        } else {
            u
        }
    } else if ((ty == "i64") || (ty == "ptr") || (ty == "val")) {
        xa_obj_wasm_norm_i64(v)
    } else {
        None
    }
}

/// AIR type name of operand `op` using function value table `valtbl`.
// local
fn xa_be_wasm_pconst_opty(op: Val, valtbl: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        xa_be_wasm_vty(xa_air_v_op_arg1(op), valtbl)
    } else {
        xa_be_wasm_tyname(xa_air_v_op_type(op, None))
    }
}

/// Look up signed 64-bit integer constant value of operand `op` under known-constant map `cm`, or nil.
// local
fn xa_be_wasm_pconst_of(op: Val, cm: Val) -> Val {
    let tg = xa_air_v_op_tag(op);
    if al_eq(tg, sym("imm-i")) {
        let v = xa_air_v_op_arg1(op);
        if numberp(v) {
            xa_obj_wasm_norm_i64(v)
        } else {
            None
        }
    } else if al_eq(tg, sym("var")) {
        cm.get(xa_air_v_op_arg1(op))
    } else {
        None
    }
}

/// Constant-fold binary integer ALU (width-wrapped) and full signed i64 compare ops under Wasm32/AIR semantics.
// local
fn xa_be_wasm_pconst_bin(op: Val, ins: Val, args: Val, cm: Val) -> Val {
    let a = xa_be_wasm_pconst_of(nth(0, args), cm);
    let b = xa_be_wasm_pconst_of(nth(1, args), cm);
    let dt = xa_be_wasm_tyname(xa_air_v_dst_type(head(xa_air_inst_dsts(ins))));
    let cmp_p = (
        (op == "l.eq") ||
        ((op == "l.ne") || ((op == "l.lt") || ((op == "l.le") || ((op == "l.gt") || (op == "l.ge")))))
    );
    if ((op == "l.and") && ((numberp(a) && (a == 0)) || (numberp(b) && (b == 0)))) {
        0
    } else if ((op == "l.or") &&
        (dt == "b1") &&
        ((numberp(a) && (!(xa_obj_wasm_norm_i32(a) == 0))) ||
            (numberp(b) && (!(xa_obj_wasm_norm_i32(b) == 0))))) {
        1
    } else if ((!numberp(a)) || (!numberp(b))) {
        None
    } else if al_truthy(&(cmp_p)) {
        let wa = xa_obj_wasm_norm_i64(a);
        let wb = xa_obj_wasm_norm_i64(b);
        if (op == "l.eq") {
            if (wa == wb) {
                1
            } else {
                0
            }
        } else if (op == "l.ne") {
            if (!(wa == wb)) {
                1
            } else {
                0
            }
        } else if (op == "l.lt") {
            if (wa < wb) {
                1
            } else {
                0
            }
        } else if (op == "l.le") {
            if (wa <= wb) {
                1
            } else {
                0
            }
        } else if (op == "l.gt") {
            if (wa > wb) {
                1
            } else {
                0
            }
        } else {
            if (wa >= wb) {
                1
            } else {
                0
            }
        }
    } else if (dt == "b1") {
        let ba = xa_obj_wasm_norm_i32(a);
        let bb = xa_obj_wasm_norm_i32(b);
        if (op == "l.and") {
            xa_obj_wasm_norm_i32((ba & bb))
        } else if (op == "l.or") {
            xa_obj_wasm_norm_i32((ba | bb))
        } else if (op == "l.xor") {
            xa_obj_wasm_norm_i32((ba ^ bb))
        } else {
            None
        }
    } else {
        let wa = xa_be_wasm_pconst_wrap(a, dt);
        let wb = xa_be_wasm_pconst_wrap(b, dt);
        if (wa.is_none() || wb.is_none()) {
            None
        } else if (op == "l.add") {
            xa_be_wasm_pconst_wrap((wa + wb), dt)
        } else if (op == "l.sub") {
            xa_be_wasm_pconst_wrap((wa - wb), dt)
        } else if ((op == "l.and") &&
            al_truthy(&(xa_be_a64_fixnum_fits(wa))) &&
            al_truthy(&(xa_be_a64_fixnum_fits(wb)))) {
            xa_be_wasm_pconst_wrap((wa & wb), dt)
        } else if ((op == "l.or") &&
            al_truthy(&(xa_be_a64_fixnum_fits(wa))) &&
            al_truthy(&(xa_be_a64_fixnum_fits(wb)))) {
            xa_be_wasm_pconst_wrap((wa | wb), dt)
        } else if ((op == "l.xor") &&
            al_truthy(&(xa_be_a64_fixnum_fits(wa))) &&
            al_truthy(&(xa_be_a64_fixnum_fits(wb)))) {
            xa_be_wasm_pconst_wrap((wa ^ wb), dt)
        } else {
            None
        }
    }
}

/// Evaluate a constant-foldable Wasm32 instruction under `cm` (TC[base]=4096, TC[sandbox]=0, cpu.has=0); returns int or nil.
// local
fn xa_be_wasm_pconst_inst(ins: Val, cm: Val, valtbl: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    if (op == "l.tc.load") {
        let ty = xa_be_wasm_imm_type(args);
        let rem = (if ty.is_none() { args } else { tail(args) });
        let sn = xa_air_v_tc_slot_name(head(rem));
        if pairp(tail(rem)) {
            None
        } else if (sn == "base") {
            4096
        } else if (sn == "sandbox") {
            0
        } else {
            None
        }
    } else if (op == "l.cpu.has") {
        0
    } else if ((op == "l.load") || (op == "l.load.imm") || (op == "l.load.acq") || (op == "l.load.sc")) {
        let ty = xa_be_wasm_imm_type(args);
        let rem = (if ty.is_none() { args } else { tail(args) });
        let ba = xa_be_wasm_pconst_of(nth(0, rem), cm);
        let oa = (if pairp(tail(rem)) { xa_be_wasm_pconst_of(nth(1, rem), cm) } else { 0 });
        if (numberp(ba) && numberp(oa) && (xa_obj_wasm_norm_i64((ba + oa)) == 4416)) {
            0
        } else {
            None
        }
    } else if ((op == "l.i64.to.ptr") || (op == "l.ptr.to.i64") || (op == "h.refine")) {
        xa_be_wasm_pconst_of(head(args), cm)
    } else if ((op == "l.zext") || (op == "l.sext") || (op == "l.trunc")) {
        let ty = xa_be_wasm_imm_type(args);
        let src = (if ty.is_none() { head(args) } else { nth(1, args) });
        let v = xa_be_wasm_pconst_of(src, cm);
        let dt = xa_be_wasm_tyname(xa_air_v_dst_type(head(xa_air_inst_dsts(ins))));
        let sty = xa_be_wasm_pconst_opty(src, valtbl);
        if (!numberp(v)) {
            None
        } else if (v == 0) {
            0
        } else if ((op == "l.sext") && (sty == "b1")) {
            if (v == 1) {
                -1
            } else {
                None
            }
        } else if (v == 1) {
            xa_be_wasm_pconst_wrap(1, dt)
        } else {
            None
        }
    } else if (op == "l.not") {
        let d = head(xa_air_inst_dsts(ins));
        let dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
        let v = xa_be_wasm_pconst_of(head(args), cm);
        if ((dt == "b1") && numberp(v)) {
            if (v == 0) {
                1
            } else {
                0
            }
        } else {
            None
        }
    } else if (op == "l.select") {
        let c = xa_be_wasm_pconst_of(nth(0, args), cm);
        if numberp(c) {
            let v = xa_be_wasm_pconst_of((if (c == 0) { nth(2, args) } else { nth(1, args) }), cm);
            if numberp(v) {
                xa_be_wasm_pconst_wrap(v, xa_be_wasm_tyname(xa_air_v_dst_type(head(xa_air_inst_dsts(ins)))))
            } else {
                None
            }
        } else {
            None
        }
    } else if ((op == "l.add") ||
        (op == "l.sub") ||
        (op == "l.and") ||
        (op == "l.or") ||
        (op == "l.xor") ||
        (op == "l.eq") ||
        (op == "l.ne") ||
        (op == "l.lt") ||
        (op == "l.le") ||
        (op == "l.gt") ||
        (op == "l.ge")) {
        xa_be_wasm_pconst_bin(op, ins, args, cm)
    } else {
        None
    }
}

/// Scan instructions `i..n-1` of a block, recording constant results into `cm`.
// local
fn xa_be_wasm_pconst_insts(insts: Val, i: Val, n: Val, cm: Val, valtbl: Val) -> Val {
    if (i >= n) {
        cm
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let ds = xa_air_inst_dsts(ins);
        let v = (if (pairp(ds) && tail(ds).is_none()) { xa_be_wasm_pconst_inst(ins, cm, valtbl) } else { None });
        xa_be_wasm_pconst_insts(insts, al_wrap((i + 1)), n, (if v.is_none() { cm } else { map_put(cm, xa_air_v_dst_name(head(ds)), v) }), valtbl)
    }
}

/// Collect known Wasm32 constants across all blocks of a function (instruction defs only, never block params).
// local
fn xa_be_wasm_pconst_blks(blks: Val, bi: Val, nb: Val, cm: Val, valtbl: Val) -> Val {
    if (bi >= nb) {
        cm
    } else {
        let insts = xa_air_blk_insts(xa_air_v_blk_at(blks, bi));
        xa_be_wasm_pconst_blks(blks, al_wrap((bi + 1)), nb, xa_be_wasm_pconst_insts(insts, 0, xa_air_v_ninsts(insts), cm, valtbl), valtbl)
    }
}

/// Fold constant `br` terminators to `jump` across blocks `bi..nb-1`; returns `(cons blocks-rev folded-p)`.
// local
fn xa_be_wasm_prune_fold_blks(blks: Val, bi: Val, nb: Val, cm: Val, acc: Val, folded: Val) -> Val {
    if (bi >= nb) {
        cons(acc, folded)
    } else {
        let b = xa_air_v_blk_at(blks, bi);
        let tm = xa_air_blk_term(b);
        if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "br")) {
            let args = xa_air_term_args(tm);
            let cv = xa_be_wasm_pconst_of(nth(0, args), cm);
            if numberp(cv) {
                let tgt = (if (cv == 0) { nth(2, args) } else { nth(1, args) });
                let ntm = xa_air_mk_term("jump", vec![tgt], None, xa_air_term_attrs(tm));
                let nb1 = xa_air_mk_blk(
                    xa_air_blk_id(b),
                    xa_air_blk_name(b),
                    xa_air_blk_params(b),
                    xa_air_blk_insts(b),
                    ntm,
                    xa_air_blk_attrs(b)
                );
                xa_be_wasm_prune_fold_blks(blks, al_wrap((bi + 1)), nb, cm, cons(nb1, acc), true)
            } else {
                xa_be_wasm_prune_fold_blks(blks, al_wrap((bi + 1)), nb, cm, cons(b, acc), folded)
            }
        } else {
            xa_be_wasm_prune_fold_blks(blks, al_wrap((bi + 1)), nb, cm, cons(b, acc), folded)
        }
    }
}

/// Index block list by block name.
// local
fn xa_be_wasm_prune_blk_map(blks: Val, m: Val) -> Val {
    if blks.is_none() {
        m
    } else {
        xa_be_wasm_prune_blk_map(tail(blks), map_put(m, xa_air_blk_name(head(blks)), head(blks)))
    }
}

/// BFS marking every block name reachable from `wl`.
// local
fn xa_be_wasm_prune_reach(wl: Val, seen: Val, bmap: Val) -> Val {
    if wl.is_none() {
        seen
    } else if (!seen.get(head(wl)).is_none()) {
        xa_be_wasm_prune_reach(tail(wl), seen, bmap)
    } else {
        let b = bmap.get(head(wl));
        let succs = (if b.is_none() { None } else { xa_be_wasm_term_succs(xa_air_blk_term(b)) });
        xa_be_wasm_prune_reach(xa_rev_prepend(succs, tail(wl)), map_put(seen, head(wl), true), bmap)
    }
}

/// Filter block list to those present in `seen`, preserving original order.
// local
fn xa_be_wasm_prune_keep_blks(blks: Val, seen: Val, acc: Val) -> Val {
    if blks.is_none() {
        reverse(acc)
    } else {
        let b = head(blks);
        xa_be_wasm_prune_keep_blks(tail(blks), seen, (if seen.get(xa_air_blk_name(b)).is_none() { acc } else { cons(b, acc) }))
    }
}

/// True when an instruction is pure and safe to delete if its single result has zero uses.
// local
fn xa_be_wasm_prune_dce_op_p(ins: Val, cm: Val, valtbl: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    if ((op == "l.tc.load") ||
        (op == "l.cpu.has") ||
        (op == "l.add") ||
        (op == "l.sub") ||
        (op == "l.mul") ||
        (op == "l.and") ||
        (op == "l.or") ||
        (op == "l.xor") ||
        (op == "l.eq") ||
        (op == "l.ne") ||
        (op == "l.lt") ||
        (op == "l.le") ||
        (op == "l.gt") ||
        (op == "l.ge") ||
        (op == "l.ult") ||
        (op == "l.ule") ||
        (op == "l.ugt") ||
        (op == "l.uge") ||
        (op == "l.not") ||
        (op == "l.neg") ||
        (op == "l.select") ||
        (op == "l.zext") ||
        (op == "l.sext") ||
        (op == "l.trunc") ||
        (op == "l.i64.to.ptr") ||
        (op == "l.ptr.to.i64") ||
        (op == "l.val.bits") ||
        (op == "l.val.from.i64") ||
        (op == "h.refine") ||
        (op == "h.const")) {
        true
    } else if ((op == "l.load") || (op == "l.load.imm") || (op == "l.load.acq") || (op == "l.load.sc")) {
        (!(xa_be_wasm_pconst_inst(ins, cm, valtbl)).is_none())
    } else {
        None
    }
}

/// Drop dead pure instructions in one block whose single destination has zero uses in `uses`.
// local
fn xa_be_wasm_prune_dce_insts(insts: Val, i: Val, n: Val, uses: Val, cm: Val, valtbl: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let ds = xa_air_inst_dsts(ins);
        let drop_p = if pairp(ds) {
            if tail(ds).is_none() {
                if uses.get(xa_air_v_dst_name(head(ds))).is_none() {
                    xa_be_wasm_prune_dce_op_p(ins, cm, valtbl)
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        xa_be_wasm_prune_dce_insts(insts, al_wrap((i + 1)), n, uses, cm, valtbl, (if al_truthy(&(drop_p)) { acc } else { cons(ins, acc) }))
    }
}

/// Run one DCE sweep across block list `blks`.
// local
fn xa_be_wasm_prune_dce_pass(blks: Val, uses: Val, cm: Val, valtbl: Val, acc: Val) -> Val {
    if blks.is_none() {
        reverse(acc)
    } else {
        let b = head(blks);
        let insts = xa_air_blk_insts(b);
        let ni = xa_be_wasm_prune_dce_insts(insts, 0, xa_air_v_ninsts(insts), uses, cm, valtbl, None);
        let nb1 = xa_air_mk_blk(
            xa_air_blk_id(b),
            xa_air_blk_name(b),
            xa_air_blk_params(b),
            xa_air_list_to_vec(ni),
            xa_air_blk_term(b),
            xa_air_blk_attrs(b)
        );
        xa_be_wasm_prune_dce_pass(tail(blks), uses, cm, valtbl, cons(nb1, acc))
    }
}

/// Prune Wasm32 dead sandbox (`TC[320] == 0`) and CPU-feature (`l.cpu.has == 0`) branches and unreachable blocks.
pub fn xa_be_wasm_prune_fn(fn_: Val) -> Val {
    let blks = xa_air_fn_blocks(fn_);
    let nb = xa_air_v_nblks(blks);
    let valtbl = xa_air_fn_valtbl(fn_);
    if (nb <= 0) {
        fn_
    } else {
        let cm = xa_be_wasm_pconst_blks(blks, 0, nb, HashMap::new(), valtbl);
        let fr = if (cm.len() == 0) {
            cons(None, None)
        } else {
            xa_be_wasm_prune_fold_blks(blks, 0, nb, cm, None, None)
        };
        if (!al_truthy(&(tail(fr)))) {
            fn_
        } else {
            let blks1 = reverse(head(fr));
            let bmap = xa_be_wasm_prune_blk_map(blks1, HashMap::new());
            let seen = xa_be_wasm_prune_reach(vec![xa_air_blk_name(head(blks1))], HashMap::new(), bmap);
            let kept = xa_be_wasm_prune_keep_blks(blks1, seen, None);
            let v1 = xa_air_list_to_vec(kept);
            let u1 = xa_be_wasm_kconst_uses(v1, 0, xa_air_v_nblks(v1), HashMap::new());
            let k2 = xa_be_wasm_prune_dce_pass(kept, u1, cm, valtbl, None);
            let v2 = xa_air_list_to_vec(k2);
            let u2 = xa_be_wasm_kconst_uses(v2, 0, xa_air_v_nblks(v2), HashMap::new());
            let k3 = xa_be_wasm_prune_dce_pass(k2, u2, cm, valtbl, None);
            xa_air_mk_fn(
                xa_air_fn_name(fn_),
                xa_air_fn_params(fn_),
                xa_air_fn_rets(fn_),
                xa_air_fn_effects(fn_),
                xa_air_fn_caps(fn_),
                xa_air_list_to_vec(k3),
                valtbl,
                xa_air_fn_valord(fn_),
                xa_air_fn_blkidx(fn_),
                xa_air_fn_attrs(fn_)
            )
        }
    }
}

/// True when `ins` is a zero-temp, pure, non-trapping single-result op safe to tree inline at its sole same-block use.
// local
fn xa_be_wasm_treeable_op_p(op: Val) -> Val {
    xa_be_wasm_str_case(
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
        ))(true),
        else_(None)
    )
}

/// Exclude multi-eval SIMD expansions (`v.mul` on `i8`, `v.min`/`v.max` on `i64`) from expression treeing.
// local
fn xa_be_wasm_treeable_inst_p(op: Val, dty: Val) -> Val {
    if al_truthy(&(xa_be_wasm_treeable_op_p(op))) {
        (
            (!((op == "v.mul") && pairp(dty) && ((nth(1, dty)).to_string() == "i8"))) &&
            (!(((op == "v.min") || (op == "v.max")) && pairp(dty) && ((nth(1, dty)).to_string() == "i64")))
        )
    } else {
        None
    }
}

/// True when an instruction is a safepoint barrier for expression treeing.
// local
fn xa_be_wasm_tree_barrier_p(op: Val) -> Val {
    (
        (op == "call") ||
        (
            (op == "call.u") ||
            (
                (op == "call.rt") ||
                (
                    (op == "call.clo") ||
                    (
                        (op == "h.mv.call") ||
                        (
                            (op == "call.ext") ||
                            (
                                (op == "call.ext.raw") ||
                                (
                                    (op == "h.clo.new") ||
                                    (
                                        (op == "l.alloc") ||
                                        ((op == "l.alloc.fill") || ((op == "h.arena.enter") || (op == "h.arena.exit")))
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

/// True when an instruction evaluates operands AFTER an embedded safepoint (bump epoch before recording its uses).
// local
fn xa_be_wasm_tree_pre_barrier_p(op: Val) -> Val {
    (
        (op == "l.alloc") ||
        ((op == "l.alloc.fill") || ((op == "h.clo.new") || (op == "h.arena.exit")))
    )
}

/// Record variable uses `vs` occurring in block `bi` at safepoint epoch `ep` onto `(list ucnt ublk uep)`.
// local
fn xa_be_wasm_tree_rec_uses(vs: Val, bi: Val, ep: Val, st: Val) -> Val {
    if vs.is_none() {
        st
    } else {
        let v = head(vs);
        let uc = nth(0, st);
        let c = uc.get(v);
        xa_be_wasm_tree_rec_uses(tail(vs), bi, ep, vec![
            map_put(uc, v, (if c.is_none() { 1 } else { al_wrap((c + 1)) })),
            map_put(nth(1, st), v, bi),
            map_put(nth(2, st), v, ep)
        ])
    }
}

/// Scan instructions `i..n-1` of block `bi`, recording treeable defs and safepoint-epoch uses.
// local
fn xa_be_wasm_tree_scan_insts(insts: Val, i: Val, n: Val, bi: Val, ep: Val, ust: Val, dst: Val) -> Val {
    if (i >= n) {
        vec![ep, ust, dst]
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let ep0 = (if al_truthy(&(xa_be_wasm_tree_pre_barrier_p(op))) { al_wrap((ep + 1)) } else { ep });
        let ust1 = xa_be_wasm_tree_rec_uses(xa_be_wasm_ops_vars(xa_air_inst_args(ins), None), bi, ep0, ust);
        let ep1 = (if al_truthy(&(xa_be_wasm_tree_barrier_p(op))) { al_wrap((ep0 + 1)) } else { ep0 });
        let ds = xa_air_inst_dsts(ins);
        let dst1 = if (pairp(ds) &&
                tail(ds).is_none() &&
                al_truthy(&(xa_be_wasm_treeable_inst_p(op, xa_air_v_dst_type(head(ds)))))) {
            {
                let nm = xa_air_v_dst_name(head(ds));
                vec![map_put(nth(0, dst), nm, bi), map_put(nth(1, dst), nm, ep1), map_put(nth(2, dst), nm, ins)]
            }
        } else {
            dst
        };
        xa_be_wasm_tree_scan_insts(insts, al_wrap((i + 1)), n, bi, ep1, ust1, dst1)
    }
}

/// Scan all blocks for single-use same-block same-epoch treeable expressions.
// local
fn xa_be_wasm_tree_scan_blks(blks: Val, bi: Val, nb: Val, ust: Val, dst: Val) -> Val {
    if (bi >= nb) {
        cons(ust, dst)
    } else {
        let b = xa_air_v_blk_at(blks, bi);
        let insts = xa_air_blk_insts(b);
        let r = xa_be_wasm_tree_scan_insts(insts, 0, xa_air_v_ninsts(insts), bi, 0, ust, dst);
        let tm = xa_air_blk_term(b);
        let ep = nth(0, r);
        let ust1 = if tm.is_none() {
            nth(1, r)
        } else {
            {
                let op = xa_air_term_op(tm).to_string();
                let args = xa_air_term_args(tm);
                let u0 = xa_be_wasm_tree_rec_uses(xa_be_wasm_ops_vars(args, None), bi, ep, nth(1, r));
                if ((op == "switch") && pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("var"))) {
                    xa_be_wasm_tree_rec_uses(vec![xa_air_v_op_arg1(head(args))], bi, ep, u0)
                } else {
                    u0
                }
            }
        };
        xa_be_wasm_tree_scan_blks(blks, al_wrap((bi + 1)), nb, ust1, nth(2, r))
    }
}

/// Filter candidate defs `ks` to valid treed instructions `(name -> ins)`.
// local
fn xa_be_wasm_tree_select(ks: Val, ucnt: Val, ublk: Val, uep: Val, dblk: Val, dep: Val, dins: Val, kc: Val, srm: Val, slots: Val, out: Val) -> Val {
    if ks.is_none() {
        out
    } else {
        let k = head(ks);
        let ok = (
            (ucnt.get(k) == 1) &&
            (
                (dblk.get(k) == ublk.get(k)) &&
                (
                    (dep.get(k) == uep.get(k)) &&
                    (kc.get(k).is_none() && (srm.get(k).is_none() && slots.get(k).is_none()))
                )
            )
        );
        xa_be_wasm_tree_select(tail(ks), ucnt, ublk, uep, dblk, dep, dins, kc, srm, slots, (if al_truthy(&(ok)) { map_put(out, k, dins.get(k)) } else { out }))
    }
}

/// Build intra-block single-use pure expression tree map `(ssa-name -> inst)` for `xa-be-wasm-mk-fx`.
pub fn xa_be_wasm_build_trees(blks: Val, nb: Val, kc: Val, srm: Val, slots: Val) -> Val {
    let sc = xa_be_wasm_tree_scan_blks(blks, 0, nb, vec![HashMap::new(), HashMap::new(), HashMap::new()], vec![HashMap::new(), HashMap::new(), HashMap::new()]);
    let ust = head(sc);
    let dst = tail(sc);
    xa_be_wasm_tree_select(map_keys(nth(2, dst)), nth(0, ust), nth(1, ust), nth(2, ust), nth(0, dst), nth(1, dst), nth(2, dst), kc, srm, slots, HashMap::new())
}

/// Return the treed defining instruction of SSA name `nm`, or nil.
pub fn xa_be_wasm_tree_of(nm: Val, fx: Val) -> Val {
    let tm = fx.get("tree");
    if tm.is_none() {
        None
    } else {
        tm.get(nm)
    }
}

/// Push a binary integer ALU expression onto the Wasm stack (peepholes `& 0xffffffff`, `+ 0`, `- 0`).
pub fn xa_be_wasm_push_alu(ins: Val, op64: Val, op32: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let d = head(xa_air_inst_dsts(ins));
    let dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
    let b1p = (dt == "b1");
    let args = xa_air_inst_args(ins);
    let a0 = nth(0, args);
    let a1 = nth(1, args);
    if al_truthy(&(b1p)) {
        let r = xa_be_wasm_op2(args, 127, fx, mc, acc);
        vec![cons(op32, head(r)), tail(r), 127]
    } else if ((op64 == 131) &&
        al_eq(xa_air_v_op_tag(a1), sym("imm-i")) &&
        (xa_air_v_op_arg1(a1) == 4294967295)) {
        let r = xa_be_wasm_op(a0, 126, None, fx, mc, acc);
        vec![xa_be_wasm_wrap(dt, cons(173, cons(167, head(r)))), tail(r), 126]
    } else if ((op64 == 131) &&
        al_eq(xa_air_v_op_tag(a0), sym("imm-i")) &&
        (xa_air_v_op_arg1(a0) == 4294967295)) {
        let r = xa_be_wasm_op(a1, 126, None, fx, mc, acc);
        vec![xa_be_wasm_wrap(dt, cons(173, cons(167, head(r)))), tail(r), 126]
    } else if ((dt == "i64") &&
        ((op64 == 124) || (op64 == 125)) &&
        al_eq(xa_air_v_op_tag(a1), sym("imm-i")) &&
        (xa_air_v_op_arg1(a1) == 0)) {
        let r = xa_be_wasm_op(a0, 126, None, fx, mc, acc);
        vec![head(r), tail(r), 126]
    } else if ((dt == "i64") &&
        (op64 == 124) &&
        al_eq(xa_air_v_op_tag(a0), sym("imm-i")) &&
        (xa_air_v_op_arg1(a0) == 0)) {
        let r = xa_be_wasm_op(a1, 126, None, fx, mc, acc);
        vec![head(r), tail(r), 126]
    } else {
        let r = xa_be_wasm_op2(args, 126, fx, mc, acc);
        vec![xa_be_wasm_wrap(dt, cons(op64, head(r))), tail(r), 126]
    }
}

/// Push a pure unary op expression onto the Wasm stack; returns `(list acc mc valtype)`.
// local
fn xa_be_wasm_push_unary(ins: Val, op: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let src = (if ty.is_none() { head(args) } else { nth(1, args) });
    let d = head(xa_air_inst_dsts(ins));
    let dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
    let sty = xa_be_wasm_opty(src, fx);
    xa_be_wasm_str_case(
        op,
        "l.zext"(
            if (sty == "b1") {
                {
                    let r = xa_be_wasm_op(src, 127, None, fx, mc, acc);
                    vec![cons(173, head(r)), tail(r), 126]
                }
            } else {
                {
                    let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                    let zm = xa_be_wasm_zmask(sty);
                    vec![
                        (if zm.is_none() { head(r) } else { (if (zm == 4294967295) { cons(173, cons(167, head(r))) } else { cons(131, xa_obj_wasm_i64_const(zm, head(r))) }) }),
                        tail(r),
                        126
                    ]
                }
            }
        ),
        "l.sext"(
            if (sty == "b1") {
                {
                    let r = xa_be_wasm_op(src, 127, None, fx, mc, xa_obj_wasm_i64_const(0, acc));
                    vec![cons(125, cons(173, head(r))), tail(r), 126]
                }
            } else {
                {
                    let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                    vec![xa_be_wasm_wrap(dt, xa_be_wasm_wrap(sty, head(r))), tail(r), 126]
                }
            }
        ),
        "l.trunc"(
            if (dt == "b1") {
                {
                    let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                    vec![cons(113, xa_obj_wasm_i32_const(1, cons(167, head(r)))), tail(r), 127]
                }
            } else {
                {
                    let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                    vec![xa_be_wasm_wrap(dt, head(r)), tail(r), 126]
                }
            }
        ),
        "l.bitcast"(
            {
                let svt = xa_be_wasm_vt(sty);
                let dvt = xa_be_wasm_vt(dt);
                let r = xa_be_wasm_op(src, svt, None, fx, mc, acc);
                let a1 = (if ((svt == 125) && (dvt == 126)) { cons(172, cons(188, head(r))) } else { (if ((svt == 126) && (dvt == 125)) { cons(190, cons(167, head(r))) } else { xa_be_wasm_conv(svt, dvt, head(r)) }) });
                let a2 = (if ((dvt == 126) && (dt == "i32") && (!(svt == 125))) { cons(196, a1) } else { a1 });
                vec![a2, tail(r), dvt]
            }
        ),
        "l.not"(
            if (dt == "b1") {
                {
                    let r = xa_be_wasm_op(src, 127, None, fx, mc, acc);
                    vec![cons(69, head(r)), tail(r), 127]
                }
            } else {
                {
                    let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                    vec![xa_be_wasm_wrap(dt, cons(133, xa_obj_wasm_i64_const(-1, head(r)))), tail(r), 126]
                }
            }
        ),
        "l.neg"(
            {
                let r = xa_be_wasm_op(src, 126, None, fx, mc, xa_obj_wasm_i64_const(0, acc));
                vec![xa_be_wasm_wrap(dt, cons(125, head(r))), tail(r), 126]
            }
        ),
        "l.clz"(
            {
                let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                vec![cons(121, head(r)), tail(r), 126]
            }
        ),
        "l.ctz"(
            {
                let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                vec![cons(122, head(r)), tail(r), 126]
            }
        ),
        "l.popcnt"(
            {
                let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                let zm = xa_be_wasm_zmask(dt);
                let a1 = (if zm.is_none() { head(r) } else { cons(131, xa_obj_wasm_i64_const(zm, head(r))) });
                vec![cons(123, a1), tail(r), 126]
            }
        ),
        "l.fsqrt"(
            {
                let f32p = (dt == "f32");
                let r = xa_be_wasm_op(src, (if al_truthy(&(f32p)) { 125 } else { 124 }), None, fx, mc, acc);
                vec![
                    cons((if al_truthy(&(f32p)) { 145 } else { 159 }), head(r)),
                    tail(r),
                    (if al_truthy(&(f32p)) { 125 } else { 124 })
                ]
            }
        ),
        "l.cvt.f64.i64"(
            {
                let f32p = (dt == "f32");
                let r = xa_be_wasm_op(src, 126, None, fx, mc, acc);
                vec![
                    cons((if al_truthy(&(f32p)) { 180 } else { 185 }), head(r)),
                    tail(r),
                    (if al_truthy(&(f32p)) { 125 } else { 124 })
                ]
            }
        ),
        "l.cvt.f32.f64"(
            {
                let r = xa_be_wasm_op(src, 124, None, fx, mc, acc);
                vec![cons(182, head(r)), tail(r), 125]
            }
        ),
        "l.cvt.f64.f32"(
            {
                let r = xa_be_wasm_op(src, 125, None, fx, mc, acc);
                vec![cons(187, head(r)), tail(r), 124]
            }
        ),
        else_(panic!("{}", concat("xa-be-wasm-push-unary: unexpected op ", op)))
    )
}

/// Push an integer comparison (`l.eq`..`l.uge`, optionally inverted for `br`), emitting 1-byte `i64.eqz`/`i32.eqz` for `== 0`.
pub fn xa_be_wasm_push_cmp(op: Val, args: Val, invert_p: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let eff = if (!al_truthy(&(invert_p))) {
        op
    } else {
        xa_be_wasm_str_case(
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
    };
    let vt = xa_be_wasm_cmp_vt(args, fx);
    let a0 = nth(0, args);
    let a1 = nth(1, args);
    if ((eff == "l.eq") && al_eq(xa_air_v_op_tag(a1), sym("imm-i")) && (xa_air_v_op_arg1(a1) == 0)) {
        let r = xa_be_wasm_op(a0, vt, None, fx, mc, acc);
        cons(cons((if (vt == 127) { 69 } else { 80 }), head(r)), tail(r))
    } else if ((eff == "l.eq") && al_eq(xa_air_v_op_tag(a0), sym("imm-i")) && (xa_air_v_op_arg1(a0) == 0)) {
        let r = xa_be_wasm_op(a1, vt, None, fx, mc, acc);
        cons(cons((if (vt == 127) { 69 } else { 80 }), head(r)), tail(r))
    } else {
        let r = xa_be_wasm_op2(args, vt, fx, mc, acc);
        let o64 = xa_be_wasm_str_case(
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
        );
        let o32 = xa_be_wasm_str_case(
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
        );
        cons(cons((if (vt == 127) { o32 } else { o64 }), head(r)), tail(r))
    }
}

/// Push a branch condition (optionally inverted), folding negated treed comparisons directly into inverted opcodes.
pub fn xa_be_wasm_push_br_cond(cond_op: Val, invert_p: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let tr = if al_eq(xa_air_v_op_tag(cond_op), sym("var")) {
        xa_be_wasm_tree_of(xa_air_v_op_arg1(cond_op), fx)
    } else {
        None
    };
    let top = (if tr.is_none() { "" } else { xa_air_inst_op(tr).to_string() });
    if ((top == "l.eq") ||
        (top == "l.ne") ||
        (top == "l.lt") ||
        (top == "l.le") ||
        (top == "l.gt") ||
        (top == "l.ge") ||
        (top == "l.ult") ||
        (top == "l.ule") ||
        (top == "l.ugt") ||
        (top == "l.uge")) {
        xa_be_wasm_push_cmp(top, xa_air_inst_args(tr), invert_p, fx, mc, acc)
    } else {
        let r = xa_be_wasm_op(cond_op, 127, None, fx, mc, acc);
        cons((if al_truthy(&(invert_p)) { cons(69, head(r)) } else { head(r) }), tail(r))
    }
}

/// Emit a treed single-use pure instruction inline onto the Wasm stack, converted to valtype `want`.
pub fn xa_be_wasm_emit_tree(ins: Val, want: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    let d = head(xa_air_inst_dsts(ins));
    let dn = xa_air_v_dst_name(d);
    let dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
    let res = xa_be_wasm_str_case(
        op,
        "l.add"(xa_be_wasm_push_alu(ins, 124, 106, fx, mc, acc)),
        "l.sub"(xa_be_wasm_push_alu(ins, 125, 107, fx, mc, acc)),
        "l.mul"(xa_be_wasm_push_alu(ins, 126, 108, fx, mc, acc)),
        "l.and"(xa_be_wasm_push_alu(ins, 131, 113, fx, mc, acc)),
        "l.or"(xa_be_wasm_push_alu(ins, 132, 114, fx, mc, acc)),
        "l.xor"(xa_be_wasm_push_alu(ins, 133, 115, fx, mc, acc)),
        ("l.eq"("l.ne", "l.lt", "l.le", "l.gt", "l.ge", "l.ult", "l.ule", "l.ugt", "l.uge"))(
            {
                let r = xa_be_wasm_push_cmp(op, args, None, fx, mc, acc);
                vec![head(r), tail(r), 127]
            }
        ),
        ("l.shl"("l.shr", "l.sar"))(
            {
                let r0 = xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc);
                let zm = xa_be_wasm_zmask(dt);
                let a1 = if ((op == "l.shr") && (!zm.is_none())) {
                    if (zm == 4294967295) {
                        cons(173, cons(167, head(r0)))
                    } else {
                        cons(131, xa_obj_wasm_i64_const(zm, head(r0)))
                    }
                } else {
                    head(r0)
                };
                let r1 = xa_be_wasm_op(nth(1, args), 126, None, fx, tail(r0), a1);
                let opc = (if (op == "l.shl") { 134 } else { (if (op == "l.shr") { 136 } else { 135 }) });
                vec![xa_be_wasm_wrap(dt, cons(opc, head(r1))), tail(r1), 126]
            }
        ),
        ("l.fadd"("l.fsub", "l.fmul", "l.fdiv"))(
            {
                let f32p = (dt == "f32");
                let vt = (if al_truthy(&(f32p)) { 125 } else { 124 });
                let r = xa_be_wasm_op2(args, vt, fx, mc, acc);
                let opc = xa_be_wasm_str_case(
                    op,
                    "l.fadd"((if al_truthy(&(f32p)) { 146 } else { 160 })),
                    "l.fsub"((if al_truthy(&(f32p)) { 147 } else { 161 })),
                    "l.fmul"((if al_truthy(&(f32p)) { 148 } else { 162 })),
                    else_((if al_truthy(&(f32p)) { 149 } else { 163 }))
                );
                vec![cons(opc, head(r)), tail(r), vt]
            }
        ),
        ("l.val.bits"("l.ptr.to.i64", "l.i64.to.ptr", "l.val.from.i64", "h.refine"))(
            {
                let vt = xa_be_wasm_vt(dt);
                let r = xa_be_wasm_op(head(args), vt, None, fx, mc, acc);
                vec![head(r), tail(r), vt]
            }
        ),
        "l.fix.word"(
            {
                let r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc);
                vec![
                    if (!(xa_air_v_get_attr(xa_air_inst_attrs(ins), "tag0")).is_none()) {
                        head(r)
                    } else {
                        cons(131, xa_obj_wasm_i64_const(-8, head(r)))
                    },
                    tail(r),
                    126
                ]
            }
        ),
        "l.tag"(
            {
                let r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc);
                vec![cons(124, xa_obj_wasm_i64_const(xa_air_v_op_arg1(nth(1, args)), head(r))), tail(r), 126]
            }
        ),
        "l.addr"(
            {
                let r = xa_be_wasm_op(head(args), 126, None, fx, mc, acc);
                vec![cons(131, xa_obj_wasm_i64_const(-8, head(r))), tail(r), 126]
            }
        ),
        "l.select"(
            {
                let vt = xa_be_wasm_vt(dt);
                let r0 = xa_be_wasm_op(nth(1, args), vt, None, fx, mc, acc);
                let r1 = xa_be_wasm_op(nth(2, args), vt, None, fx, tail(r0), head(r0));
                let r2 = xa_be_wasm_op(nth(0, args), 127, None, fx, tail(r1), head(r1));
                vec![xa_obj_wasm_select(head(r2)), tail(r2), vt]
            }
        ),
        "l.rotr32"(
            {
                let r0 = xa_be_wasm_op(nth(0, args), 127, None, fx, mc, acc);
                let r1 = xa_be_wasm_op(nth(1, args), 127, None, fx, tail(r0), head(r0));
                vec![cons((if (dt == "i32") { 172 } else { 173 }), cons(120, head(r1))), tail(r1), 126]
            }
        ),
        "l.alloca"(
            {
                let off = fx.get("alloca").get(dn);
                vec![
                    if (off == 0) {
                        xa_be_wasm_asm(acc, lget(fx.get("tlow")), op(173))
                    } else {
                        xa_be_wasm_asm(acc, lget(fx.get("tlow")), op(173), i64(off), op(124))
                    },
                    mc,
                    126
                ]
            }
        ),
        "l.sym.addr"(
            {
                let lbl = xa_air_v_op_arg1(head(args)).to_string();
                let fnm = xa_be_wasm_code_lbl_name(lbl, mc);
                vec![
                    if fnm.is_none() {
                        xa_be_wasm_addr64(lbl, 0, acc)
                    } else {
                        cons(vec![sym("tslot"), fnm], acc)
                    },
                    mc,
                    126
                ]
            }
        ),
        ("v.add"("v.sub", "v.mul", "v.div", "v.min", "v.max", "v.and", "v.or", "v.xor", "v.cmpeq", "v.cmpgt"))(
            {
                let r = xa_be_wasm_push_vbin(ins, op, fx, mc, acc);
                vec![head(r), tail(r), 123]
            }
        ),
        "v.sqrt"(
            {
                let r = xa_be_wasm_push_vsqrt(ins, fx, mc, acc);
                vec![head(r), tail(r), 123]
            }
        ),
        else_(xa_be_wasm_push_unary(ins, op, fx, mc, acc))
    );
    cons(xa_be_wasm_conv(nth(2, res), want, nth(0, res)), nth(1, res))
}

/// Count `local.get` (32), `local.set` (33), and `local.tee` (34) occurrences per local in a resolved body.
// local
fn xa_be_wasm_peep_count(xs: Val, gc: Val, sc: Val, tc: Val) -> Val {
    if xs.is_none() {
        vec![gc, sc, tc]
    } else if pairp(head(xs)) {
        xa_be_wasm_peep_count(tail(xs), gc, sc, tc)
    } else if (head(xs) == 32) {
        let r = xa_obj_wasm_pp_uleb(tail(xs), 0, 1);
        let idx = head(r);
        let c = gc.get(idx);
        xa_be_wasm_peep_count(tail(r), map_put(gc, idx, (if c.is_none() { 1 } else { al_wrap((c + 1)) })), sc, tc)
    } else if (head(xs) == 33) {
        let r = xa_obj_wasm_pp_uleb(tail(xs), 0, 1);
        let idx = head(r);
        let c = sc.get(idx);
        xa_be_wasm_peep_count(tail(r), gc, map_put(sc, idx, (if c.is_none() { 1 } else { al_wrap((c + 1)) })), tc)
    } else if (head(xs) == 34) {
        let r = xa_obj_wasm_pp_uleb(tail(xs), 0, 1);
        let idx = head(r);
        let c = tc.get(idx);
        xa_be_wasm_peep_count(tail(r), gc, sc, map_put(tc, idx, (if c.is_none() { 1 } else { al_wrap((c + 1)) })))
    } else {
        xa_be_wasm_peep_count(head(xa_obj_wasm_pp_copy_imm(head(xs), tail(xs), None)), gc, sc, tc)
    }
}

/// Remove adjacent `local.set L; local.get L` pairs whenever `L >= np` has exactly 1 set, 1 get, and 0 tees.
// local
fn xa_be_wasm_peep_rw(xs: Val, np: Val, gc: Val, sc: Val, tc: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if pairp(head(xs)) {
        xa_be_wasm_peep_rw(tail(xs), np, gc, sc, tc, cons(head(xs), acc))
    } else if (head(xs) == 33) {
        let r1 = xa_obj_wasm_pp_uleb(tail(xs), 0, 1);
        let idx = head(r1);
        let rest = tail(r1);
        if ((idx >= np) &&
            (sc.get(idx) == 1) &&
            (gc.get(idx) == 1) &&
            tc.get(idx).is_none() &&
            pairp(rest) &&
            (!pairp(head(rest))) &&
            (head(rest) == 32)) {
            let r2 = xa_obj_wasm_pp_uleb(tail(rest), 0, 1);
            if (head(r2) == idx) {
                xa_be_wasm_peep_rw(tail(r2), np, gc, sc, tc, acc)
            } else {
                let cp = xa_obj_wasm_pp_copy_imm(33, tail(xs), cons(33, acc));
                xa_be_wasm_peep_rw(head(cp), np, gc, sc, tc, tail(cp))
            }
        } else {
            let cp = xa_obj_wasm_pp_copy_imm(33, tail(xs), cons(33, acc));
            xa_be_wasm_peep_rw(head(cp), np, gc, sc, tc, tail(cp))
        }
    } else {
        let cp = xa_obj_wasm_pp_copy_imm(head(xs), tail(xs), cons(head(xs), acc));
        xa_be_wasm_peep_rw(head(cp), np, gc, sc, tc, tail(cp))
    }
}

/// Run the single-use adjacent `local.set L; local.get L` elimination peephole on a resolved forward Wasm body.
pub fn xa_be_wasm_peep_setget(body: Val, np: Val) -> Val {
    let cnt = xa_be_wasm_peep_count(body, HashMap::new(), HashMap::new(), HashMap::new());
    xa_be_wasm_peep_rw(body, np, nth(0, cnt), nth(1, cnt), nth(2, cnt), None)
}

/// Wave 2 outlined compact helper stub specs (registered at low indices < 128 for 2-byte calls).
pub fn xa_be_wasm_diet_stub_specs() -> Val {
    vec![
        vec!["__wasm_pro_nat", vec!["i32"], None, vec![127], None],
        vec!["__wasm_pro_nat_ng", vec!["i32"], None, vec![127], None],
        vec!["__wasm_ld32", vec!["i64"], vec!["i64"], vec![126], vec![126]],
        vec!["__wasm_ld32_o", vec!["i64", "i64"], vec!["i64"], vec![126, 126], vec![126]],
        vec!["__wasm_st32", vec!["i64", "i64"], None, vec![126, 126], None],
        vec!["__wasm_st32_o", vec!["i64", "i64", "i64"], None, vec![126, 126, 126], None],
        vec!["__wasm_ld64_x8", vec!["i64", "i64", "i64"], vec!["i64"], vec![126, 126, 126], vec![126]],
        vec!["__wasm_st64_x8", vec!["i64", "i64", "i64", "i64"], None, vec![126, 126, 126, 126], None],
        vec!["__wasm_ld32_x4", vec!["i64", "i64", "i64"], vec!["i64"], vec![126, 126, 126], vec![126]],
        vec!["__wasm_st32_x4", vec!["i64", "i64", "i64", "i64"], None, vec![126, 126, 126, 126], None],
        vec!["__wasm_sdiv", vec!["i64", "i64"], vec!["i64"], vec![126, 126], vec![126]],
        vec!["__wasm_udiv", vec!["i64", "i64"], vec!["i64"], vec![126, 126], vec![126]],
        vec!["__wasm_srem", vec!["i64", "i64"], vec!["i64"], vec![126, 126], vec![126]],
        vec!["__wasm_urem", vec!["i64", "i64"], vec!["i64"], vec![126, 126], vec![126]],
        vec!["__wasm_f64_to_i64", vec!["f64"], vec!["i64"], vec![124], vec![126]],
        vec!["__wasm_memcpy", vec!["i64", "i64", "i64"], None, vec![126, 126, 126], None],
        vec!["__wasm_memset", vec!["i64", "i32", "i64"], None, vec![126, 127, 126], None],
        vec!["__wasm_chk32", vec!["i64"], vec!["i32"], vec![126], vec![127]],
        vec!["__wasm_chk32_off", vec!["i64", "i64"], vec!["i32"], vec![126, 126], vec![127]]
    ]
}

/// Body of `__wasm_pro_nat` / `__wasm_pro_nat_ng`: 1-arg shadow-frame prologue for framed `N=0, alloca=0` functions.
// local
fn xa_be_wasm_pro_nat_body(ng: Val, mc: Val) -> Val {
    let lim = (if al_truthy(&(ng)) { xa_be_wasm_shadow_lo() } else { xa_be_wasm_shadow_soft() });
    let err = (if al_truthy(&(ng)) { "rt_wasm_stack_trap" } else { "rt_sb_stack_err" });
    vec![
        vec![126, 127],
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
}

/// Bodies of Wave 2 outlined compact helper stubs (`pro_nat`, `ld32`/`st32`, `x8`/`x4`, `div`/`rem`, `f64_to_i64`, `memcpy`/`memset`).
pub fn xa_be_wasm_diet_stub_body(nm: Val, mc: Val) -> Val {
    xa_be_wasm_str_case(
        nm,
        "__wasm_pro_nat"(xa_be_wasm_pro_nat_body(None, mc)),
        "__wasm_pro_nat_ng"(xa_be_wasm_pro_nat_body(true, mc)),
        "__wasm_ld32"(vec![None, xa_be_wasm_asm(None, lget(0), call_fn("__wasm_chk4", mc), mem(52, 2, 0))]),
        "__wasm_ld32_o"(
            vec![
                None,
                xa_be_wasm_asm(None, lget(0), lget(1), op(124), call_fn("__wasm_chk4", mc), mem(52, 2, 0))
            ]
        ),
        "__wasm_st32"(vec![None, xa_be_wasm_asm(None, lget(0), call_fn("__wasm_chk4", mc), lget(1), mem(62, 2, 0))]),
        "__wasm_st32_o"(
            vec![
                None,
                xa_be_wasm_asm(None, lget(0), lget(1), op(124), call_fn("__wasm_chk4", mc), lget(2), mem(62, 2, 0))
            ]
        ),
        "__wasm_ld64_x8"(
            vec![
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
            vec![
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
            vec![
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
            vec![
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
        "__wasm_udiv"(
            vec![
                None,
                xa_be_wasm_asm(None, lget(1), op(80), trap_if("rt_div_zero", mc), lget(0), lget(1), op(128))
            ]
        ),
        "__wasm_urem"(
            vec![
                None,
                xa_be_wasm_asm(None, lget(1), op(80), trap_if("rt_div_zero", mc), lget(0), lget(1), op(130))
            ]
        ),
        "__wasm_sdiv"(
            vec![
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
            vec![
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
            vec![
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
            vec![
                vec![127, 127],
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
            vec![
                vec![127],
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
            vec![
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
            vec![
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
        else_(panic!("{}", concat("xa-be-wasm: no stub body for ", nm)))
    )
}

/// Normalize a division/remainder operand on the Wasm stack to the signed or unsigned width of `dt`.
pub fn xa_be_wasm_divrem_norm(unsigned: Val, dt: Val, zm: Val, acc: Val) -> Val {
    if (al_truthy(&(unsigned)) && al_truthy(&(zm))) {
        if (zm == 4294967295) {
            cons(173, cons(167, acc))
        } else {
            cons(131, xa_obj_wasm_i64_const(zm, acc))
        }
    } else if ((!al_truthy(&(unsigned))) && al_truthy(&(zm))) {
        xa_be_wasm_wrap(dt, acc)
    } else {
        acc
    }
}

/// Compact division/remainder lowering: inline constant non-zero divisors (3B), else call 2-byte outlined stub.
pub fn xa_be_wasm_divrem_diet(ins: Val, kind: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let d = head(xa_air_inst_dsts(ins));
    let dt = xa_be_wasm_tyname(xa_air_v_dst_type(d));
    let zm = xa_be_wasm_zmask(dt);
    let unsigned = ((kind == "udiv") || (kind == "urem"));
    let bop = nth(1, args);
    let imm_k0 = (if al_eq(xa_air_v_op_tag(bop), sym("imm-i")) { xa_air_v_op_arg1(bop) } else { None });
    let imm_k = (if (!numberp(imm_k0)) { None } else { (if (al_truthy(&(unsigned)) && al_truthy(&(zm))) { al_mod(imm_k0, (zm + 1)) } else { (if al_truthy(&(unsigned)) { al_mod(imm_k0, 18446744073709551616i128) } else { xa_be_wasm_pconst_wrap(imm_k0, dt) }) }) });
    let safe_imm = if numberp(imm_k) {
        if (!(imm_k == 0)) {
            (if al_truthy(&(unsigned)) { unsigned } else { (!(imm_k == -1)) })
        } else {
            None
        }
    } else {
        None
    };
    let stub_nm = concat("__wasm_", kind);
    let stub_info = xa_be_wasm_fn_info(stub_nm, mc);
    let r0 = xa_be_wasm_op(nth(0, args), 126, None, fx, mc, acc);
    let a0 = xa_be_wasm_divrem_norm(unsigned, dt, zm, head(r0));
    if al_truthy(&(safe_imm)) {
        let opc = xa_be_wasm_str_case(kind, "sdiv"(127), "udiv"(128), "srem"(129), else_(130));
        cons(
            xa_be_wasm_set(
                xa_air_v_dst_name(d),
                126,
                fx,
                xa_be_wasm_wrap(dt, cons(opc, xa_obj_wasm_i64_const(imm_k, a0)))
            ),
            tail(r0)
        )
    } else if (!stub_info.is_none()) {
        let r1 = xa_be_wasm_op(bop, 126, None, fx, tail(r0), a0);
        let a1 = xa_be_wasm_divrem_norm(unsigned, dt, zm, head(r1));
        cons(
            xa_be_wasm_set(
                xa_air_v_dst_name(d),
                126,
                fx,
                xa_be_wasm_wrap(dt, xa_obj_wasm_call(nth(0, stub_info), a1))
            ),
            tail(r1)
        )
    } else {
        xa_be_wasm_divrem_fallback(ins, kind, fx, mc, acc)
    }
}

/// Compact `l.loadx` lowering using outlined `__wasm_ld64_x8` / `__wasm_ld32_x4` when scale matches 8 / 4.
pub fn xa_be_wasm_emit_loadx_diet(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rest = (if ty.is_none() { args } else { tail(args) });
    let d = head(xa_air_inst_dsts(ins));
    let mty = (if ty.is_none() { xa_be_wasm_tyname(xa_air_v_dst_type(d)) } else { ty });
    let scale = nth(2, rest);
    let off = (if (xa_list_len(rest) >= 4) { nth(3, rest) } else { vec![sym("imm-i"), 0] });
    let sk = (if al_eq(xa_air_v_op_tag(scale), sym("imm-i")) { xa_air_v_op_arg1(scale) } else { 0 });
    let x8_info = if ((sk == 8) && (xa_be_wasm_mem_vt(mty) == 126) && (xa_be_wasm_mem_width(mty) == 8)) {
        xa_be_wasm_fn_info("__wasm_ld64_x8", mc)
    } else {
        None
    };
    let x4_info = (if ((sk == 4) && (mty == "i32")) { xa_be_wasm_fn_info("__wasm_ld32_x4", mc) } else { None });
    let stub = (if (!x8_info.is_none()) { x8_info } else { x4_info });
    if (!stub.is_none()) {
        let r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc);
        let r1 = xa_be_wasm_op(nth(1, rest), 126, None, fx, tail(r0), head(r0));
        let r2 = xa_be_wasm_op(off, 126, None, fx, tail(r1), head(r1));
        cons(
            xa_be_wasm_set(xa_air_v_dst_name(d), 126, fx, xa_obj_wasm_call(nth(0, stub), head(r2))),
            tail(r2)
        )
    } else {
        let chk_p = (!(xa_be_wasm_fn_info("__wasm_chk8", mc)).is_none());
        if al_truthy(&(chk_p)) {
            let r = xa_be_wasm_addrx(nth(0, rest), nth(1, rest), scale, off, xa_be_wasm_mem_width(mty), fx, mc, acc);
            cons(
                xa_be_wasm_set(xa_air_v_dst_name(d), xa_be_wasm_mem_vt(mty), fx, xa_be_wasm_load_ty(mty, head(r))),
                tail(r)
            )
        } else {
            let r = xa_be_wasm_addrx_b(nth(0, rest), nth(1, rest), scale, off, xa_be_wasm_mem_width(mty), fx, mc, acc);
            cons(
                xa_be_wasm_set(
                    xa_air_v_dst_name(d),
                    xa_be_wasm_mem_vt(mty),
                    fx,
                    xa_be_wasm_load_ty_o(mty, xa_be_wasm_moff(off), head(r))
                ),
                tail(r)
            )
        }
    }
}

/// Lower l.fcmp (pred a b) producing b1, directly on the stack for simple IEEE predicates and `ord x x`.
pub fn xa_be_wasm_fcmp_diet(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let has_pred = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")));
    let p0 = (if al_truthy(&(has_pred)) { string_downcase(xa_air_v_op_arg1(head(args))) } else { "eq" });
    let pred = xa_be_wasm_str_case(
        p0,
        "=="("eq"),
        "!="("une"),
        "<"("olt"),
        "<="("ole"),
        ">"("ogt"),
        ">="("oge"),
        else_(p0)
    );
    let rem = (if al_truthy(&(has_pred)) { tail(args) } else { args });
    let f32p = ((xa_be_wasm_opty(nth(0, rem), fx) == "f32") || (xa_be_wasm_opty(nth(1, rem), fx) == "f32"));
    let vt = (if al_truthy(&(f32p)) { 125 } else { 124 });
    let o = (if al_truthy(&(f32p)) { -6 } else { 0 });
    let dn = xa_air_v_dst_name(head(xa_air_inst_dsts(ins)));
    if ((pred == "eq") ||
        (pred == "oeq") ||
        (pred == "ne") ||
        (pred == "une") ||
        (pred == "lt") ||
        (pred == "olt") ||
        (pred == "gt") ||
        (pred == "ogt") ||
        (pred == "le") ||
        (pred == "ole") ||
        (pred == "ge") ||
        (pred == "oge") ||
        (pred == "ult") ||
        (pred == "ule") ||
        (pred == "ugt") ||
        (pred == "uge")) {
        let r = xa_be_wasm_op2(rem, vt, fx, mc, acc);
        let a2 = xa_be_wasm_str_case(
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
        );
        cons(xa_be_wasm_set(dn, 127, fx, a2), tail(r))
    } else if (((pred == "ord") || (pred == "uno")) && (nth(0, rem) == nth(1, rem))) {
        let tf = (if al_truthy(&(f32p)) { fx.get("tg") } else { fx.get("tf") });
        let r0 = xa_be_wasm_op(nth(0, rem), vt, None, fx, mc, acc);
        let a1 = xa_be_wasm_asm(head(r0), ltee(tf), lget(tf), cons(((if (pred == "ord") { 97 } else { 98 }) + o)));
        cons(xa_be_wasm_set(dn, 127, fx, a1), tail(r0))
    } else {
        let tf = (if al_truthy(&(f32p)) { fx.get("tg") } else { fx.get("tf") });
        let tf2 = (if al_truthy(&(f32p)) { fx.get("tg2") } else { fx.get("tf2") });
        let r0 = xa_be_wasm_op(nth(0, rem), vt, None, fx, mc, acc);
        let a0 = xa_obj_wasm_local_set(tf, head(r0));
        let r1 = xa_be_wasm_op(nth(1, rem), vt, None, fx, tail(r0), a0);
        let a1 = xa_obj_wasm_local_set(tf2, head(r1));
        let ord = xa_be_wasm_asm(
            None,
            lget(tf),
            lget(tf),
            cons((97 + o)),
            lget(tf2),
            lget(tf2),
            cons((97 + o)),
            cons(113)
        );
        let one = xa_be_wasm_asm(
            None,
            lget(tf),
            lget(tf2),
            cons((99 + o)),
            lget(tf),
            lget(tf2),
            cons((100 + o)),
            cons(114)
        );
        let a2 = xa_be_wasm_str_case(
            pred,
            "ord"(xa_be_wasm_acc_append(ord, a1)),
            "uno"(xa_be_wasm_acc_append(cons(69, ord), a1)),
            "one"(xa_be_wasm_acc_append(one, a1)),
            "ueq"(xa_be_wasm_acc_append(cons(69, one), a1)),
            else_(panic!("{}", concat("unsupported on wasm32: fcmp predicate ", pred)))
        );
        cons(xa_be_wasm_set(dn, 127, fx, a2), tail(r1))
    }
}

/// Compact `l.storex` lowering using outlined `__wasm_st64_x8` / `__wasm_st32_x4` when scale matches 8 / 4.
pub fn xa_be_wasm_emit_storex_diet(ins: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let ty = xa_be_wasm_imm_type(args);
    let rest = (if ty.is_none() { args } else { tail(args) });
    let n = xa_list_len(rest);
    let vop = nth(al_wrap((n - 1)), rest);
    let scale = nth(2, rest);
    let off = (if (n >= 5) { nth(3, rest) } else { vec![sym("imm-i"), 0] });
    let mty = (if ty.is_none() { xa_be_wasm_opty(vop, fx) } else { ty });
    let sk = (if al_eq(xa_air_v_op_tag(scale), sym("imm-i")) { xa_air_v_op_arg1(scale) } else { 0 });
    let x8_info = if ((sk == 8) && (xa_be_wasm_mem_vt(mty) == 126) && (xa_be_wasm_mem_width(mty) == 8)) {
        xa_be_wasm_fn_info("__wasm_st64_x8", mc)
    } else {
        None
    };
    let x4_info = (if ((sk == 4) && (mty == "i32")) { xa_be_wasm_fn_info("__wasm_st32_x4", mc) } else { None });
    let stub = (if (!x8_info.is_none()) { x8_info } else { x4_info });
    if (!stub.is_none()) {
        let r0 = xa_be_wasm_op(nth(0, rest), 126, None, fx, mc, acc);
        let r1 = xa_be_wasm_op(nth(1, rest), 126, None, fx, tail(r0), head(r0));
        let r2 = xa_be_wasm_op(off, 126, None, fx, tail(r1), head(r1));
        let r3 = xa_be_wasm_op(vop, 126, None, fx, tail(r2), head(r2));
        cons(xa_obj_wasm_call(nth(0, stub), head(r3)), tail(r3))
    } else {
        let chk_p = (!(xa_be_wasm_fn_info("__wasm_chk8", mc)).is_none());
        if al_truthy(&(chk_p)) {
            let r0 = xa_be_wasm_addrx(nth(0, rest), nth(1, rest), scale, off, xa_be_wasm_mem_width(mty), fx, mc, acc);
            let r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0));
            cons(xa_be_wasm_store_ty(mty, head(r1)), tail(r1))
        } else {
            let r0 = xa_be_wasm_addrx_b(nth(0, rest), nth(1, rest), scale, off, xa_be_wasm_mem_width(mty), fx, mc, acc);
            let r1 = xa_be_wasm_op(vop, xa_be_wasm_mem_vt(mty), None, fx, tail(r0), head(r0));
            cons(xa_be_wasm_store_ty_o(mty, xa_be_wasm_moff(off), head(r1)), tail(r1))
        }
    }
}

/// True when a wide vector instruction `ins` uses only ops Wasm32 SIMD128 can lower after 2x128-bit splitting.
// local
fn xa_be_wasm_w256_inst_ok_p(ins: Val, valtbl: Val, mc: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let ds = xa_air_inst_dsts(ins);
    let d0 = (if pairp(ds) { head(ds) } else { None });
    let dty = (if d0.is_none() { None } else { xa_air_v_dst_type(d0) });
    let has_w = al_or(xa_be_a64_v_wide_ty_p(dty), || xa_be_a64_v_wide_ops_p(xa_air_inst_args(ins), valtbl));
    if (!al_truthy(&(has_w))) {
        true
    } else if ((op == "v.div") || (op == "v.sqrt")) {
        (if pairp(dty) { xa_be_wasm_vfl_p((nth(1, dty)).to_string()) } else { None })
    } else if (op == "v.fma") {
        if (pairp(dty) && al_truthy(&(xa_be_wasm_vfl_p((nth(1, dty)).to_string())))) {
            (!(xa_be_wasm_fn_info(xa_be_wasm_fma_helper(((nth(1, dty)).to_string() == "f32"), None), mc)).is_none())
        } else {
            true
        }
    } else {
        true
    }
}

/// Check Wasm32 SIMD128 lowering support across instructions `i..n-1` of one block.
// local
fn xa_be_wasm_w256_insts_ok_p(insts: Val, i: Val, n: Val, valtbl: Val, mc: Val) -> Val {
    if (i >= n) {
        true
    } else if al_truthy(&(xa_be_wasm_w256_inst_ok_p(xa_air_v_inst_at(insts, i), valtbl, mc))) {
        xa_be_wasm_w256_insts_ok_p(insts, al_wrap((i + 1)), n, valtbl, mc)
    } else {
        None
    }
}

/// Check Wasm32 SIMD128 lowering support across all blocks `b..nb-1` before 2x128-bit legalization.
// local
fn xa_be_wasm_w256_blks_ok_p(blks: Val, b: Val, nb: Val, valtbl: Val, mc: Val) -> Val {
    if (b >= nb) {
        true
    } else {
        let insts = xa_air_blk_insts(xa_air_v_blk_at(blks, b));
        if al_truthy(&(xa_be_wasm_w256_insts_ok_p(insts, 0, xa_air_v_ninsts(insts), valtbl, mc))) {
            xa_be_wasm_w256_blks_ok_p(blks, al_wrap((b + 1)), nb, valtbl, mc)
        } else {
            None
        }
    }
}

/// Legalize dual-width `lv-avx2` 256-bit arms into 2x128-bit Wasm32 SIMD128 loops via `xa-be-a64-neon-w256-fn`,
/// failing closed to `xa-air-opt-lv-avx2-strip-fn` on any unsupported op or malformed select.
pub fn xa_be_wasm_w256_fn(fn_: Val, mc: Val) -> Val {
    if (!al_truthy(&(xa_air_opt_lv_avx2_p(fn_)))) {
        fn_
    } else {
        let blks = xa_air_fn_blocks(fn_);
        if al_truthy(&(xa_be_wasm_w256_blks_ok_p(blks, 0, xa_air_v_nblks(blks), xa_air_fn_valtbl(fn_), mc))) {
            xa_be_a64_neon_w256_fn(fn_)
        } else {
            xa_air_opt_lv_avx2_strip_fn(fn_)
        }
    }
}

/// True when operand `op` has an i64-backed Wasm representation suitable for offset+16 matching.
// local
fn xa_be_wasm_vpair_i64_op_p(op: Val, lvt: Val) -> Val {
    let tg = xa_air_v_op_tag(op);
    if al_eq(tg, sym("imm-i")) {
        true
    } else {
        if al_eq(tg, sym("var")) {
            {
                let v = lvt.get(xa_air_v_op_arg1(op));
                (v.is_none() || (v == 126))
            }
        } else {
            None
        }
    }
}

/// Collect same-block `v = l.add off0 (imm-i 16)` definitions of i64 type into `m` (`v -> off0`).
// local
fn xa_be_wasm_vpair_blk_add16(insts: Val, i: Val, n: Val, lvt: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let ds = xa_air_inst_dsts(ins);
        let args = xa_air_inst_args(ins);
        let m1 = if ((op == "l.add") &&
                pairp(ds) &&
                tail(ds).is_none() &&
                (xa_be_wasm_tyname(xa_air_v_dst_type(head(ds))) == "i64") &&
                pairp(args) &&
                pairp(tail(args))) {
            {
                let a0 = nth(0, args);
                let a1 = nth(1, args);
                let dn = xa_air_v_dst_name(head(ds));
                if (al_eq(xa_air_v_op_tag(a1), sym("imm-i")) &&
                    (xa_air_v_op_arg1(a1) == 16) &&
                    al_truthy(&(xa_be_wasm_vpair_i64_op_p(a0, lvt)))) {
                    map_put(m, dn, a0)
                } else if (al_eq(xa_air_v_op_tag(a0), sym("imm-i")) &&
                    (xa_air_v_op_arg1(a0) == 16) &&
                    al_truthy(&(xa_be_wasm_vpair_i64_op_p(a1, lvt)))) {
                    map_put(m, dn, a1)
                } else {
                    m
                }
            }
        } else {
            m
        };
        xa_be_wasm_vpair_blk_add16(insts, al_wrap((i + 1)), n, lvt, m1)
    }
}

/// True when offset `off1` equals `off0 + 16` via immediate arithmetic or a same-block `add16` definition.
// local
fn xa_be_wasm_vpair_off16_p(off0: Val, off1: Val, add16: Val) -> Val {
    if (al_eq(xa_air_v_op_tag(off0), sym("imm-i")) && al_eq(xa_air_v_op_tag(off1), sym("imm-i"))) {
        let k0 = xa_air_v_op_arg1(off0);
        let k1 = xa_air_v_op_arg1(off1);
        ((k0 >= -9223372036854775808) && ((k0 <= 9223372036854775791) && (k1 == (k0 + 16))))
    } else if al_eq(xa_air_v_op_tag(off1), sym("var")) {
        let src = add16.get(xa_air_v_op_arg1(off1));
        ((!src.is_none()) && (src == off0))
    } else {
        None
    }
}

/// True when consecutive instructions `ins0` and `ins1` form a fusible 2x128-bit `v.load` or `v.store` pair.
// local
fn xa_be_wasm_vpair_match_p(ins0: Val, ins1: Val, add16: Val, valtbl: Val) -> Val {
    let op0 = xa_air_inst_op(ins0).to_string();
    let op1 = xa_air_inst_op(ins1).to_string();
    let a0 = xa_air_inst_args(ins0);
    let a1 = xa_air_inst_args(ins1);
    if ((op0 == "v.load") && (op1 == "v.load")) {
        let d0 = head(xa_air_inst_dsts(ins0));
        let d1 = head(xa_air_inst_dsts(ins1));
        if (nth(1, a0) == nth(1, a1)) {
            if al_truthy(&(xa_be_wasm_vpair_off16_p(nth(2, a0), nth(2, a1), add16))) {
                if al_truthy(&(xa_be_wasm_v128_ty_p(xa_air_v_dst_type(d0)))) {
                    if al_truthy(&(xa_be_wasm_v128_ty_p(xa_air_v_dst_type(d1)))) {
                        (!(xa_air_v_dst_name(d0) == xa_air_v_dst_name(d1)))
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
    } else if ((op0 == "v.store") && (op1 == "v.store")) {
        if (nth(1, a0) == nth(1, a1)) {
            if al_truthy(&(xa_be_wasm_vpair_off16_p(nth(2, a0), nth(2, a1), add16))) {
                if al_truthy(&(xa_be_wasm_v128_ty_p(xa_air_v_op_type(nth(3, a0), valtbl)))) {
                    xa_be_wasm_v128_ty_p(xa_air_v_op_type(nth(3, a1), valtbl))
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

/// Greedily match adjacent 2x128-bit load/store pairs in block `bi`, recording pair positions and fused `add16` uses.
// local
fn xa_be_wasm_vpair_scan_insts(insts: Val, i: Val, n: Val, bi: Val, add16: Val, valtbl: Val, ppos: Val, fused: Val) -> Val {
    if (i >= n) {
        cons(ppos, fused)
    } else if ((al_wrap((i + 1)) < n) &&
        al_truthy(&(xa_be_wasm_vpair_match_p(xa_air_v_inst_at(insts, i), xa_air_v_inst_at(insts, al_wrap((i + 1))), add16, valtbl)))) {
        let off1 = nth(2, xa_air_inst_args(xa_air_v_inst_at(insts, al_wrap((i + 1)))));
        let v1 = (if al_eq(xa_air_v_op_tag(off1), sym("var")) { xa_air_v_op_arg1(off1) } else { None });
        let fused1 = if ((!v1.is_none()) && (!add16.get(v1).is_none())) {
            {
                let c = fused.get(v1);
                map_put(fused, v1, (if c.is_none() { 1 } else { al_wrap((c + 1)) }))
            }
        } else {
            fused
        };
        xa_be_wasm_vpair_scan_insts(insts, al_wrap((i + 2)), n, bi, add16, valtbl, map_put(ppos, al_wrap((al_wrap((bi * 4294967296)) + i)), true), fused1)
    } else {
        xa_be_wasm_vpair_scan_insts(insts, al_wrap((i + 1)), n, bi, add16, valtbl, ppos, fused)
    }
}

/// Scan all blocks `bi..nb-1` for paired 2x128-bit accesses, accumulating `(ppos . fused)`.
// local
fn xa_be_wasm_vpair_scan_blks(blks: Val, bi: Val, nb: Val, lvt: Val, valtbl: Val, ppos: Val, fused: Val) -> Val {
    if (bi >= nb) {
        cons(ppos, fused)
    } else {
        let insts = xa_air_blk_insts(xa_air_v_blk_at(blks, bi));
        let n = xa_air_v_ninsts(insts);
        let add16 = xa_be_wasm_vpair_blk_add16(insts, 0, n, lvt, HashMap::new());
        let r = xa_be_wasm_vpair_scan_insts(insts, 0, n, bi, add16, valtbl, ppos, fused);
        xa_be_wasm_vpair_scan_blks(blks, al_wrap((bi + 1)), nb, lvt, valtbl, head(r), tail(r))
    }
}

/// Select `add16` variables whose every use across the function was absorbed into paired `offset=16` accesses.
// local
fn xa_be_wasm_vpair_dead(ks: Val, fused: Val, uses: Val, srm: Val, slots: Val, dead: Val) -> Val {
    if ks.is_none() {
        dead
    } else {
        let k = head(ks);
        let ok = ((fused.get(k) == uses.get(k)) && (srm.get(k).is_none() && slots.get(k).is_none()));
        xa_be_wasm_vpair_dead(tail(ks), fused, uses, srm, slots, (if al_truthy(&(ok)) { map_put(dead, k, true) } else { dead }))
    }
}

/// Plan paired 2x128-bit `v.load`/`v.store` fusion for a function: returns `(cons pair-positions dead-add16-set)`.
pub fn xa_be_wasm_vpair_plan(blks: Val, nb: Val, lvt: Val, valtbl: Val, uses: Val, srm: Val, slots: Val) -> Val {
    let r = xa_be_wasm_vpair_scan_blks(blks, 0, nb, lvt, valtbl, HashMap::new(), HashMap::new());
    let fused = tail(r);
    cons(head(r), xa_be_wasm_vpair_dead(map_keys(fused), fused, uses, srm, slots, HashMap::new()))
}

/// Check a 32-byte vector access span `[base + off, base + off + 32)` once, folding `1..4080` into memarg offsets.
// local
fn xa_be_wasm_vmem_addr32(base: Val, off: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let k = (if al_eq(xa_air_v_op_tag(off), sym("imm-i")) { xa_air_v_op_arg1(off) } else { 0 });
    let ioff = xa_be_wasm_fn_info("__wasm_chk32_off", mc);
    let ichk = xa_be_wasm_fn_info("__wasm_chk32", mc);
    if ((!ioff.is_none()) && (1 <= k) && (k <= 4080)) {
        let r = xa_be_wasm_op(base, 126, None, fx, mc, acc);
        vec![xa_obj_wasm_call(nth(0, ioff), xa_obj_wasm_i64_const((4096 - k), head(r))), tail(r), k]
    } else {
        let r0 = xa_be_wasm_op(base, 126, None, fx, mc, acc);
        let r1 = if (al_eq(xa_air_v_op_tag(off), sym("imm-i")) && (xa_air_v_op_arg1(off) == 0)) {
            r0
        } else {
            {
                let r = xa_be_wasm_op(off, 126, None, fx, tail(r0), head(r0));
                cons(cons(124, head(r)), tail(r))
            }
        };
        let a = if (!ichk.is_none()) {
            xa_obj_wasm_call(nth(0, ichk), head(r1))
        } else {
            xa_be_wasm_chk_addr(32, fx, tail(r1), head(r1))
        };
        vec![a, tail(r1), 0]
    }
}

/// Emit a fused 2x128-bit `v.load` or `v.store` pair sharing one checked i32 pointer and `offset=mo` / `offset=mo+16`.
pub fn xa_be_wasm_emit_vpair(ins0: Val, ins1: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let op = xa_air_inst_op(ins0).to_string();
    let a0 = xa_air_inst_args(ins0);
    let a1 = xa_air_inst_args(ins1);
    let ti = fx.get("ti");
    let r0 = xa_be_wasm_vmem_addr32(nth(1, a0), nth(2, a0), fx, mc, acc);
    let mo = nth(2, r0);
    if (op == "v.load") {
        let d0 = xa_air_v_dst_name(head(xa_air_inst_dsts(ins0)));
        let d1 = xa_air_v_dst_name(head(xa_air_inst_dsts(ins1)));
        let a = {
            let __th_1 = nth(0, r0);
            let __th_2 = xa_obj_wasm_local_tee(ti, __th_1);
            let __th_3 = xa_be_wasm_load_ty_o("vec", mo, __th_2);
            let __th_4 = xa_be_wasm_set(d0, 123, fx, __th_3);
            let __th_5 = xa_obj_wasm_local_get(ti, __th_4);
            let __th_6 = xa_be_wasm_load_ty_o("vec", al_wrap((mo + 16)), __th_5);
            xa_be_wasm_set(d1, 123, fx, __th_6)
        };
        cons(a, nth(1, r0))
    } else {
        let r1 = xa_be_wasm_op(nth(3, a0), 123, None, fx, nth(1, r0), xa_obj_wasm_local_tee(ti, nth(0, r0)));
        let a_st0 = xa_obj_wasm_local_get(ti, xa_be_wasm_store_ty_o("vec", mo, head(r1)));
        let r2 = xa_be_wasm_op(nth(3, a1), 123, None, fx, tail(r1), a_st0);
        cons(xa_be_wasm_store_ty_o("vec", al_wrap((mo + 16)), head(r2)), tail(r2))
    }
}

/// True when every predecessor `p` of loop header `h` is either a forward entry `< h` or the loop body `b`.
// local
fn xa_be_wasm_nloop_preds_ok_p(ps: Val, h: Val, b: Val) -> Val {
    if ps.is_none() {
        true
    } else if ((head(ps) < h) || (head(ps) == b)) {
        xa_be_wasm_nloop_preds_ok_p(tail(ps), h, b)
    } else {
        None
    }
}

/// Detect consecutive 2-block natural loops `(h, h+1)` eligible for a native reducible Wasm `loop ... br 0 ... end`.
// local
fn xa_be_wasm_nloops_scan(blks: Val, bidx: Val, preds: Val, h: Val, nb: Val, hdrs: Val, bodies: Val) -> Val {
    if (al_wrap((h + 1)) >= nb) {
        cons(hdrs, bodies)
    } else {
        let b = al_wrap((h + 1));
        let bh = xa_air_v_blk_at(blks, h);
        let bb = xa_air_v_blk_at(blks, b);
        let th = xa_air_blk_term(bh);
        let tb = xa_air_blk_term(bb);
        let ok_t = if (!th.is_none()) {
            if (xa_air_term_op(th).to_string() == "br") {
                if xa_air_blk_params(bb).is_none() {
                    if (!tb.is_none()) {
                        if (xa_air_term_op(tb).to_string() == "jump") {
                            if (bidx.get(xa_air_v_op_arg1(head(xa_air_term_args(tb)))) == h) {
                                (if (preds.get(b) == vec![h]) { xa_be_wasm_nloop_preds_ok_p(preds.get(h), h, b) } else { None })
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
        };
        if (!al_truthy(&(ok_t))) {
            xa_be_wasm_nloops_scan(blks, bidx, preds, al_wrap((h + 1)), nb, hdrs, bodies)
        } else {
            let targs = xa_air_term_args(th);
            let bt = nth(1, targs);
            let bf = nth(2, targs);
            let ti = bidx.get(xa_air_v_op_arg1(bt));
            let fi = bidx.get(xa_air_v_op_arg1(bf));
            let is_t = ((ti == b) && (xa_air_v_op_arg2(bt).is_none() && ((fi < h) || (fi > b))));
            let is_f = ((fi == b) && (xa_air_v_op_arg2(bf).is_none() && ((ti < h) || (ti > b))));
            if (al_truthy(&(is_t)) || al_truthy(&(is_f))) {
                xa_be_wasm_nloops_scan(blks, bidx, preds, al_wrap((h + 2)), nb, map_put(hdrs, h, cons(b, is_t)), map_put(bodies, b, h))
            } else {
                xa_be_wasm_nloops_scan(blks, bidx, preds, al_wrap((h + 1)), nb, hdrs, bodies)
            }
        }
    }
}

/// Plan native reducible 2-block Wasm loops for a function: returns `(cons hdr-map body-map)`.
pub fn xa_be_wasm_nloops(blks: Val, infos: Val, bidx: Val, nb: Val) -> Val {
    xa_be_wasm_nloops_scan(blks, bidx, xa_be_wasm_ssync_preds(infos, 0, nb, HashMap::new()), 0, nb, HashMap::new(), HashMap::new())
}

/// Emit the header branch of a native 2-block loop, exiting out of `loop` (depth +1/+2) and falling through to body `h+1`.
pub fn xa_be_wasm_emit_nloop_br(tm: Val, bi: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let args = xa_air_term_args(tm);
    let c0 = nth(0, args);
    let bt = nth(1, args);
    let bf = nth(2, args);
    let body_is_t = tail(fx.get("nloop-hdr").get(bi));
    let ex = (if al_truthy(&(body_is_t)) { bf } else { bt });
    let j = xa_be_wasm_edge_idx(ex, fx);
    if ((j > bi) && xa_air_v_op_arg2(ex).is_none()) {
        let r0 = xa_be_wasm_push_br_cond(c0, body_is_t, fx, mc, acc);
        cons(xa_be_wasm_brif(ex, bi, 1, fx, head(r0)), tail(r0))
    } else {
        let r0 = xa_be_wasm_push_br_cond(c0, body_is_t, fx, mc, acc);
        let r1 = xa_be_wasm_edge(ex, bi, 2, fx, tail(r0), xa_obj_wasm_if(64, head(r0)));
        cons(xa_obj_wasm_end(head(r1)), tail(r1))
    }
}

/// Emit the back-edge jump of a native 2-block loop body directly to its enclosing `loop` (`br 0`).
pub fn xa_be_wasm_emit_nloop_back(tm: Val, h: Val, fx: Val, mc: Val, acc: Val) -> Val {
    let r = xa_be_wasm_edge_copy(head(xa_air_term_args(tm)), h, fx, mc, acc);
    cons(xa_obj_wasm_br(0, head(r)), tail(r))
}

/// True when forward Wasm byte list `bs` contains contiguous 4-byte sequence `(b0 b1 b2 b3)`.
// local
fn xa_be_wasm_bytes_has4_p(bs: Val, b0: Val, b1: Val, b2: Val, b3: Val) -> Val {
    if (bs.is_none() ||
        tail(bs).is_none() ||
        tail(tail(bs)).is_none() ||
        tail(tail(tail(bs))).is_none()) {
        None
    } else if ((nth(0, bs) == b0) && (nth(1, bs) == b1) && (nth(2, bs) == b2) && (nth(3, bs) == b3)) {
        true
    } else {
        xa_be_wasm_bytes_has4_p(tail(bs), b0, b1, b2, b3)
    }
}

/// True when forward Wasm byte list `bs` contains contiguous 3-byte sequence `(b0 b1 b2)`.
// local
fn xa_be_wasm_bytes_has3_p(bs: Val, b0: Val, b1: Val, b2: Val) -> Val {
    if (bs.is_none() || tail(bs).is_none() || tail(tail(bs)).is_none()) {
        None
    } else if ((nth(0, bs) == b0) && (nth(1, bs) == b1) && (nth(2, bs) == b2)) {
        true
    } else {
        xa_be_wasm_bytes_has3_p(tail(bs), b0, b1, b2)
    }
}

/// Minimal `f32` `v.div` + `v.sqrt` AIR-L module verifying `f32x4.div` (231) and `f32x4.sqrt` (227) emission.
// local
fn xa_be_wasm_f32_divsqrt_src() -> Val {
    concat("(air-module wasm_f32_ds\n", "  (func f32_ds ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec)))) -> (val)\n", "    (attrs (effects read write) loop-opt)\n", "    (block entry ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec))))\n", "      (= (va (vec f32 4)) (v.load (type (vec f32 4)) a (i 11)))\n", "      (= (vb (vec f32 4)) (v.load (type (vec f32 4)) b (i 11)))\n", "      (= (vs (vec f32 4)) (v.sqrt va))\n", "      (= (vr (vec f32 4)) (v.div vs vb))\n", "      (v.store (type (vec f32 4)) d (i 11) vr)\n", "      (ret d))))\n")
}

/// Minimal dual-width `lv-avx2` f64 add map fixture for `xa-be-wasm-w256-selftest`.
// local
fn xa_be_wasm_w256_st_src() -> Val {
    concat("(air-module wasm_w256\n", "  (func w256_add ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write div sync) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n", "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n", "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx (h4 (i 0)) (h2 (i 0))))\n", "    (block h4 ((i4 i64)) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n", "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11)))\n", "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (= (vb (vec f64 4)) (v.load (type (vec f64 4)) b o4))\n", "      (= (vr (vec f64 4)) (v.add va vb)) (v.store (type (vec f64 4)) d o4 vr) (= (n4 i64) (l.add i4 (i 4))) (jump h4 n4))\n", "    (block vz () (v.zeroupper) (jump done i4))\n", "    (block h2 ((i2 i64)) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done i2)))\n", "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11)))\n", "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (= (vb2 (vec f64 2)) (v.load (type (vec f64 2)) b o2))\n", "      (= (vr2 (vec f64 2)) (v.add va2 vb2)) (v.store (type (vec f64 2)) d o2 vr2) (= (n2 i64) (l.add i2 (i 2))) (jump h2 n2))\n", "    (block done ((ix i64)) (ret d))))\n")
}

/// Mismatched-exit `lv-avx2` fixture (`vz` exits to `done`, `h2` exits to `done2`): must fail closed to 128-bit strip.
// local
fn xa_be_wasm_w256_bad_src() -> Val {
    concat("(air-module wasm_w256_bad\n", "  (func w256_bad ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n", "    (attrs (effects read write div sync) loop-opt)\n", "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n", "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n", "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx (h4 (i 0)) (h2 (i 0))))\n", "    (block h4 ((i4 i64)) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n", "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11)))\n", "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (v.store (type (vec f64 4)) d o4 va) (= (n4 i64) (l.add i4 (i 4))) (jump h4 n4))\n", "    (block vz () (v.zeroupper) (jump done i4))\n", "    (block h2 ((i2 i64)) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done2 i2)))\n", "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11)))\n", "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (v.store (type (vec f64 2)) d o2 va2) (= (n2 i64) (l.add i2 (i 2))) (jump h2 n2))\n", "    (block done ((ix i64)) (ret d))\n", "    (block done2 ((iy i64)) (ret a))))\n")
}

/// Unit self-test for Wasm32 2x128-bit SIMD128 legalization, `offset=16` fusion, fail-closed bad-exit, and f32 div/sqrt.
pub fn xa_be_wasm_w256_selftest() -> Val {
    let infos = map_put(map_put(map_put(map_put(HashMap::new(), "rt_wasm_oob_trap", vec![0]), "__wasm_chk16", vec![1]), "__wasm_chk32", vec![2]), "__wasm_chk32_off", vec![3]);
    let mc = map_put(map_put(HashMap::new(), "nogc", HashMap::new()), "fns", infos);
    let pr = xa_air_parse_str(xa_be_wasm_w256_st_src());
    let fn0 = (if al_truthy(&(head(pr))) { head(xa_air_mod_funcs(tail(pr))) } else { None });
    let fn1 = (if fn0.is_none() { None } else { xa_be_wasm_w256_fn(fn0, mc) });
    let rec = (if fn1.is_none() { None } else { head(xa_be_wasm_compile_fn(fn0, None, None, None, mc)) });
    let body = (if rec.is_none() { None } else { reverse(nth(4, rec)) });
    let has_ld16 = xa_be_wasm_bytes_has4_p(body, 253, 0, 4, 16);
    let has_st16 = xa_be_wasm_bytes_has4_p(body, 253, 11, 4, 16);
    let has_nloop = xa_be_wasm_bytes_has3_p(body, 12, 0, 11);
    let bpr = xa_air_parse_str(xa_be_wasm_w256_bad_src());
    let bfn0 = (if al_truthy(&(head(bpr))) { head(xa_air_mod_funcs(tail(bpr))) } else { None });
    let bfn1 = (if bfn0.is_none() { None } else { xa_be_wasm_w256_fn(bfn0, mc) });
    let bad_ok = (
        (!bfn1.is_none()) &&
        ((!al_truthy(&(xa_air_opt_lv_avx2_p(bfn1)))) && xa_air_fn_blkidx(bfn1).get("h4").is_none())
    );
    let dpr = xa_air_parse_str(xa_be_wasm_f32_divsqrt_src());
    let dfn0 = (if al_truthy(&(head(dpr))) { head(xa_air_mod_funcs(tail(dpr))) } else { None });
    let drec = (if dfn0.is_none() { None } else { head(xa_be_wasm_compile_fn(dfn0, None, None, None, mc)) });
    let dbody = (if drec.is_none() { None } else { reverse(nth(4, drec)) });
    let has_f32_sqrt = xa_be_wasm_bytes_has3_p(dbody, 253, 227, 1);
    let has_f32_div = xa_be_wasm_bytes_has3_p(dbody, 253, 231, 1);
    let ok = if (!fn1.is_none()) {
        if (!al_truthy(&(xa_air_opt_lv_avx2_p(fn1)))) {
            if al_truthy(&(has_ld16)) {
                if al_truthy(&(has_st16)) {
                    if al_truthy(&(has_nloop)) {
                        if al_truthy(&(bad_ok)) {
                            (if al_truthy(&(has_f32_sqrt)) { has_f32_div } else { None })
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
    };
    if al_truthy(&(ok)) {
        true
    } else {
        panic!("{}", concat("wasm-w256 selftest: ", format_sexp(
    vec![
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
)));
    }
}

/// CLI entry point for `xa-be-wasm-w256-selftest` (`--call xa-be-wasm-w256-selftest-cli`).
// !caps: !io
pub fn xa_be_wasm_w256_selftest_cli() -> Val {
    xa_be_wasm_w256_selftest();
    print("[PASS] wasm32 2x128 SIMD128 legalization, offset=16 fusion, native loop, bad-exit & f32 div/sqrt");
    0
}

