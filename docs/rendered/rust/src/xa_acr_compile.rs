// [Alien pure view (rust) | 31 fns, 0 structs | 7 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Verify lowered SSA argument types match the exact expected native ABI parameter types.
// local
fn xa_acr_c_asm_args_match(args: Val, types: Val, table: Val) -> Val {
    if args.is_none() {
        types.is_none()
    } else if types.is_none() {
        None
    } else if (xa_air_v_op_type(head(args), table) == head(types)) {
        xa_acr_c_asm_args_match(tail(args), tail(types), table)
    } else {
        None
    }
}

/// Check a lowered call or tailcall against the indexed handwritten ASM root signature map.
// local
fn xa_acr_c_asm_sig_ok(args: Val, rets: Val, table: Val, roots_m: Val) -> Val {
    let root = xa_sb_get_val(xa_air_v_callee_name(args), roots_m);
    if root.is_none() {
        true
    } else {
        if (nth(2, root) == rets) {
            xa_acr_c_asm_args_match(tail(args), nth(1, root), table)
        } else {
            None
        }
    }
}

/// Walk all instructions in one AIR-L block and fail closed on any ASM root signature mismatch.
// local
fn xa_acr_c_check_asm_insts(is: Val, i: Val, n: Val, table: Val, roots_m: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let ins = xa_air_v_inst_at(is, i);
        let op = xa_air_inst_op(ins);
        if (al_truthy(xa_air_v_any_call_op_p(op)) &&
            (!(al_truthy(xa_acr_c_asm_sig_ok(xa_air_inst_args(ins), xa_acr_param_types(xa_air_inst_dsts(ins), None), table, roots_m))))) {
            panic!("{}", concat("acr-compile: ASM call signature mismatch: ", xa_air_v_callee_name(xa_air_inst_args(ins))));
        } else {
            xa_acr_c_check_asm_insts(is, al_wrap((i + 1)), n, table, roots_m)
        }
    }
}

/// Walk all blocks and tailcall terminators of one AIR-L function to verify ASM root signatures.
// local
fn xa_acr_c_check_asm_blocks(bs: Val, i: Val, n: Val, table: Val, rets: Val, roots_m: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let b = xa_air_v_blk_at(bs, i);
        let is = xa_air_blk_insts(b);
        let term = xa_air_blk_term(b);
        let op = xa_air_term_op(term);
        xa_acr_c_check_asm_insts(is, 0, xa_air_v_ninsts(is), table, roots_m);
        if (((op == "tailcall.rt") || (op == "tailcall") || (op == "tailcall.u")) &&
            (!(al_truthy(xa_acr_c_asm_sig_ok(xa_air_term_args(term), rets, table, roots_m))))) {
            panic!("{}", concat("acr-compile: ASM tailcall signature mismatch: ", xa_air_v_callee_name(xa_air_term_args(term))));
        } else {
            xa_acr_c_check_asm_blocks(bs, al_wrap((i + 1)), n, table, rets, roots_m)
        }
    }
}

/// Walk every lowered optional runtime routine against the indexed handwritten ASM root map.
// local
fn xa_acr_c_check_asm_calls_m(fs: Val, roots_m: Val) -> Val {
    if fs.is_none() {
        true
    } else {
        let f = head(fs);
        let bs = xa_air_fn_blocks(f);
        xa_acr_c_check_asm_blocks(bs, 0, xa_air_v_nblks(bs), xa_air_fn_valtbl(f), xa_air_fn_rets(f), roots_m);
        xa_acr_c_check_asm_calls_m(tail(fs), roots_m)
    }
}

/// Check every lowered optional runtime routine against declared handwritten ASM root signatures.
// local
fn xa_acr_c_check_asm_calls(fs: Val, roots: Val) -> Val {
    xa_acr_c_check_asm_calls_m(fs, xa_acr_index_asm_roots(roots, HashMap::new()))
}

/// Optimize one compiled x86-64 user function IR list, matching stock non-sandbox -O2 peephole quality.
// local
fn xa_acr_c_peephole(ir_list: Val, cmod: Val, o2_p: Val) -> Val {
    if (al_truthy(o2_p) || xa_cmod_sandbox_p(cmod).is_none()) {
        xa_peephole_o2(ir_list)
    } else {
        xa_peephole_for_mod(ir_list, cmod)
    }
}

/// Verify post-RA CFG directly on the numeric peephole output; the public entry still normalizes symbolic fixtures.
// local
fn xa_acr_c_verify_user_ir(fname: Val, ir_list: Val, jtbl_map: Val, preempt_p: Val) -> Val {
    if preempt_p.is_none() {
        true
    } else {
        let vr = xa_acr_verify_post_ra_cfg_norm(fname, ir_list, jtbl_map);
        if (pairp(vr) && al_truthy(head(vr))) {
            true
        } else {
            panic!("{}", concat("acr-compile: post-RA CFG verification failed in ", fname));
        }
    }
}

/// Conservative upper bound on the stack bytes one compiled x86-64 function claims below its entry rsp: the return
/// address plus every push / push-i, `sub rsp, +k`, `add rsp, -k`, `lea rsp, [rsp - k]`, and 16 bytes for `and rsp`.
/// Sizes the green-stack guard margin so no guarded entry can step a frame over the guard page (rt_acr_ensure_sched).
// local
fn xa_acr_c_frame_bytes(ir_list: Val, acc: Val) -> Val {
    if ir_list.is_none() {
        acc
    } else {
        let ins = head(ir_list);
        let op = (if pairp(ins) { head(ins) } else { -1 });
        let add = {
            match op {
                18 | 20 => {
                    8
                }
                12 => {
                    let k = nth(2, ins);
                    if ((nth(1, ins) == 4) && numberp(k) && (k > 0)) {
                        k
                    } else {
                        0
                    }
                }
                11 => {
                    let k = nth(2, ins);
                    if ((nth(1, ins) == 4) && numberp(k) && (k < 0)) {
                        (0 - k)
                    } else {
                        0
                    }
                }
                14 => {
                    let k = nth(3, ins);
                    if ((nth(1, ins) == 4) && (nth(2, ins) == 4) && numberp(k) && (k < 0)) {
                        (0 - k)
                    } else {
                        0
                    }
                }
                31 => {
                    if (nth(1, ins) == 4) {
                        16
                    } else {
                        0
                    }
                }
                _ => {
                    0
                }
            }
        };
        xa_acr_c_frame_bytes(tail(ir_list), (acc + add))
    }
}

/// Larger of the running maximum frame claim `mf` and the claim of one compiled function IR list.
// local
fn xa_acr_c_max_frame(mf: Val, ir_list: Val) -> Val {
    let fb = xa_acr_c_frame_bytes(ir_list, 8);
    if (fb > mf) {
        fb
    } else {
        mf
    }
}

/// Compile and check one function with a pre-allocated RA target before handing IR to either assembler path.
// local
fn xa_acr_c_compile_one(afn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, o2_p: Val, preempt_p: Val, target: Val) -> Val {
    let old_data = xa_cmod_xcmdata(cmod);
    let res = xa_be_x64_compile_fn_with_tgt(
        afn,
        fn_lbl_map,
        data_map,
        cmod,
        None,
        (!xa_cmod_sandbox_p(cmod).is_none()),
        target
    );
    if al_truthy(xa_air_err_p(res)) {
        panic!("{}", tail(res));
    } else {
        let payload = tail(res);
        let new_cmod = nth(1, payload);
        let opt = xa_acr_c_peephole(head(payload), new_cmod, o2_p);
        let jtbl_map = if al_truthy(preempt_p) {
            xa_acr_extract_jtbls(xa_cmod_xcmdata(new_cmod), old_data, None, HashMap::new())
        } else {
            None
        };
        xa_acr_c_verify_user_ir(xa_air_fn_name(afn), opt, jtbl_map, preempt_p);
        cons(opt, xa_par_reset_code(new_cmod))
    }
}

/// Stream checked non-top user definitions sequentially, retaining their maximum frame claim.
// local
fn xa_acr_c_compile_user_fns_seq(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, o2_p: Val, preempt_p: Val, target: Val, sst: Val, mf: Val) -> Val {
    if funcs.is_none() {
        vec![cmod, sst, mf]
    } else {
        let r = xa_acr_c_compile_one(head(funcs), fn_lbl_map, data_map, cmod, o2_p, preempt_p, target);
        let ir = head(r);
        xa_acr_c_compile_user_fns_seq(tail(funcs), fn_lbl_map, data_map, tail(r), o2_p, preempt_p, target, xa_stream_add_fn_ir(ir, 4194304, sst), xa_acr_c_max_frame(mf, ir))
    }
}

/// Compile, verify post-RA CFG, and stream one parallel worker's chunk of ACR user functions.
// local
fn xa_acr_c_par_compile_user_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, mod_: Val, o2_p: Val, preempt_p: Val, target: Val, sst: Val, sdefs: Val, mf: Val) -> Val {
    if funcs.is_none() {
        vec![mod_, sst, sdefs, mf]
    } else {
        let r = xa_acr_c_compile_one(head(funcs), fn_lbl_map, data_map, mod_, o2_p, preempt_p, target);
        let opt = head(r);
        let nmod = tail(r);
        let streamed = xa_par_stream_fn(opt, sst, sdefs);
        xa_acr_c_par_compile_user_loop(tail(funcs), fn_lbl_map, data_map, nmod, o2_p, preempt_p, target, head(streamed), tail(streamed), xa_acr_c_max_frame(mf, opt))
    }
}

/// Parallel x86-64 ACR user codegen worker returning a 16-byte-aligned packed chunk plus its max frame claim.
pub fn xa_acr_c_par_compile_user_chunk(task: Val) -> Val {
    let base_id = nth(0, task);
    let chunk_funcs = nth(1, task);
    let mod1b = nth(2, task);
    let fn_lbl_map = nth(3, task);
    let data_map = nth(4, task);
    let o2_p = nth(5, task);
    let preempt_p = nth(6, task);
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
    let res = xa_acr_c_par_compile_user_loop(chunk_funcs, fn_lbl_map, data_map, m0, o2_p, preempt_p, target, xa_stream_new(0, None), None, 0);
    let mf_mod = nth(0, res);
    let csst = nth(1, res);
    let sdefs = nth(2, res);
    let chunk_mf = nth(3, res);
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
        xa_cmod_xcmcold(mf_mod),
        xa_cmod_xcmsymord(mf_mod),
        xa_cmod_xcmstrord(mf_mod),
        xa_cmod_xcmbigord(mf_mod),
        xa_cmod_xcmquos(mf_mod),
        xa_cmod_xcmdata(mf_mod),
        chunk_mf
    ]
}

/// Fold the maximum frame byte claim across all parallel x86-64 worker chunk results.
// local
fn xa_acr_c_fold_chunk_mf(res_vec: Val, i: Val, n: Val, mf: Val) -> Val {
    if (i >= n) {
        mf
    } else {
        let cmf = nth(11, al_at(res_vec, i));
        xa_acr_c_fold_chunk_mf(res_vec, al_wrap((i + 1)), n, (if (cmf > mf) { cmf } else { mf }))
    }
}

/// Compile and post-RA verify non-top user functions using parallel pmap-vec workers when >= 16 functions exist.
// local
fn xa_acr_c_compile_user_fns(funcs: Val, mod_data: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, o2_p: Val, preempt_p: Val, sst: Val, mf: Val) -> Val {
    let n_fns = xa_list_len(funcs);
    if ((n_fns >= 16) && xa_cmod_sandbox_p(cmod).is_none()) {
        let cmodp = xa_air_preintern_data_loop(mod_data, cmod);
        let cmodw = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp));
        let nworkers = (if (n_fns >= 32) { 8 } else { 4 });
        let id0 = xa_cmod_xcmid(cmodp);
        let tasks = xa_air_split_chunks_rr(funcs, nworkers, id0, 10000000, cmodw, fn_lbl_map, data_map, o2_p, preempt_p);
        let res_vec = pmap_vec(xa_acr_c_par_compile_user_chunk, tasks);
        let mf1 = xa_acr_c_fold_chunk_mf(res_vec, 0, res_vec.len(), mf);
        let pos0 = head(sst);
        let pad0 = xa_align16_pad(pos0);
        let pos0a = al_wrap((pos0 + pad0));
        let acc0a = xa_push_nops(pad0, nth(2, sst));
        let merged = xa_par_merge_chunks_opts(
            res_vec,
            0,
            cmodp,
            4194304,
            pos0a,
            nth(1, sst),
            acc0a,
            xa_cmod_xcmcold(cmodp),
            xa_cmod_xcmsyms(cmodp),
            xa_cmod_xcmsymord(cmodp),
            xa_cmod_xcmstrs(cmodp),
            xa_cmod_xcmstrord(cmodp),
            xa_cmod_xcmbigs(cmodp),
            xa_cmod_xcmbigord(cmodp),
            xa_cmod_xcmquos(cmodp),
            xa_cmod_xcmdata(cmodp),
            true
        );
        vec![head(merged), tail(merged), mf1]
    } else {
        xa_acr_c_compile_user_fns_seq(funcs, fn_lbl_map, data_map, cmod, o2_p, preempt_p, xa_air_ra_target_x64(), sst, mf)
    }
}

/// Compile shaken optional ACR runtime routines in parallel via pmap-vec when >= 16 routines survive.
// local
fn xa_acr_c_compile_opt_fns(opt_fns: Val, opt_data: Val, merged_lbls: Val, opt_dm: Val, cmod0d: Val, sst2: Val) -> Val {
    let n_opt = xa_list_len(opt_fns);
    if ((n_opt >= 16) && xa_cmod_sandbox_p(cmod0d).is_none()) {
        let cmodp = xa_air_preintern_data_loop(opt_data, cmod0d);
        let cmodw = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp));
        let nworkers = (if (n_opt >= 32) { 8 } else { 4 });
        let id0 = xa_cmod_xcmid(cmodp);
        let tasks = xa_air_split_chunks_rr(opt_fns, nworkers, id0, 10000000, cmodw, merged_lbls, opt_dm, None, None);
        let res_vec = pmap_vec(xa_air_par_compile_chunk, tasks);
        let pos0 = head(sst2);
        let pad0 = xa_align16_pad(pos0);
        let pos0a = al_wrap((pos0 + pad0));
        let acc0a = xa_push_nops(pad0, nth(2, sst2));
        xa_par_merge_chunks_opts(
            res_vec,
            0,
            cmodp,
            4194304,
            pos0a,
            nth(1, sst2),
            acc0a,
            xa_cmod_xcmcold(cmodp),
            xa_cmod_xcmsyms(cmodp),
            xa_cmod_xcmsymord(cmodp),
            xa_cmod_xcmstrs(cmodp),
            xa_cmod_xcmstrord(cmodp),
            xa_cmod_xcmbigs(cmodp),
            xa_cmod_xcmbigord(cmodp),
            xa_cmod_xcmquos(cmodp),
            xa_cmod_xcmdata(cmodp),
            true
        )
    } else {
        xa_air_compile_fns_loop(opt_fns, merged_lbls, opt_dm, cmod0d, None, sst2)
    }
}

/// Collect sequential top-init IR while retaining its contribution to the frame guard.
// local
fn xa_acr_c_compile_top_fns(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, o2_p: Val, preempt_p: Val, target: Val, acc: Val, mf: Val) -> Val {
    if funcs.is_none() {
        vec![cmod, reverse(acc), mf]
    } else {
        let r = xa_acr_c_compile_one(head(funcs), fn_lbl_map, data_map, cmod, o2_p, preempt_p, target);
        let ir = head(r);
        xa_acr_c_compile_top_fns(tail(funcs), fn_lbl_map, data_map, tail(r), o2_p, preempt_p, target, cons(ir, acc), xa_acr_c_max_frame(mf, ir))
    }
}

/// Rewrite the normalized ACR .data so the quad after (label "acr_max_frame") holds `mf`; fails closed when the
/// label or its quad is missing (the runtime would otherwise size the guard margin for a zero-byte frame).
// local
fn xa_acr_c_patch_max_frame(xs: Val, mf: Val, acc: Val) -> Val {
    if xs.is_none() {
        panic!("{}", "acr-compile: acr_max_frame missing from the ACR runtime .data");
    } else if (pairp(head(xs)) && (head(head(xs)) == 0) && (nth(1, head(xs)) == "acr_max_frame")) {
        if (pairp(tail(xs)) && pairp(head(tail(xs))) && (head(head(tail(xs))) == 46)) {
            xa_append_fast(reverse(acc), cons(head(xs), cons(vec![46, mf], tail(tail(xs)))))
        } else {
            panic!("{}", "acr-compile: acr_max_frame is not followed by a quad");
        }
    } else {
        xa_acr_c_patch_max_frame(tail(xs), mf, cons(head(xs), acc))
    }
}

/// Filter out legacy rt_acr_epoll_wait_fd from dirty-io forms (replaced by acr-reactor.aln).
pub fn xa_acr_c_drop_dio_epoll_forms(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        let is_ep = (
            pairp(f) &&
            (
                (xa_air_rt_kw_str(head(f)) == "routine") &&
                (pairp(tail(f)) && (nth(1, f) == "rt_acr_epoll_wait_fd"))
            )
        );
        xa_acr_c_drop_dio_epoll_forms(tail(forms), (if al_truthy(is_ep) { acc } else { cons(f, acc) }))
    }
}

/// Filter out legacy rt_acr_epoll_wait_fd from dirty-io expected-sigs (replaced by acr-reactor.aln).
pub fn xa_acr_c_drop_dio_epoll_sigs(sigs: Val, acc: Val) -> Val {
    if sigs.is_none() {
        reverse(acc)
    } else {
        let s = head(sigs);
        xa_acr_c_drop_dio_epoll_sigs(tail(sigs), (if (head(s) == "rt_acr_epoll_wait_fd") { acc } else { cons(s, acc) }))
    }
}

/// Emit legacy x86-64 rt_acr_sys_epoll_wait stub solely to satisfy dead op 9 in untouched acr-dirty-io.aln.
// local
fn xa_acr_c_legacy_epoll_wait_asm() -> Val {
    reverse(xa_asm(None, label("rt_acr_sys_epoll_wait"), mov_rr(10, 1), mov_ri(0, 232), syscall(), ret()))
}

/// Construct the combined ACR runtime + dirty I/O + epoll reactor + par manifest for x86-64 compilation.
// local
fn xa_acr_c_full_manifest() -> Val {
    let dio_forms = xa_acr_c_drop_dio_epoll_forms(xa_acr_dio_forms(), None);
    let dio_sigs = xa_acr_c_drop_dio_epoll_sigs(xa_acr_dio_expected_sigs(), None);
    let all_forms = xa_append_fast(
        xa_acr_rt_forms(),
        xa_append_fast(dio_forms, xa_append_fast(xa_acr_reactor_forms(), xa_acr_par_forms()))
    );
    let all_sigs = xa_append_fast(
        xa_acr_rt_expected_sigs(),
        xa_append_fast(dio_sigs, xa_append_fast(xa_acr_reactor_expected_sigs(), xa_acr_par_expected_sigs()))
    );
    let all_asm = xa_append_fast(
        xa_acr_rt_asm_ir(),
        xa_append_fast(xa_acr_reactor_x64_asm_ir(), xa_acr_c_legacy_epoll_wait_asm())
    );
    let all_roots = xa_append_fast(
        xa_acr_rt_asm_roots(),
        xa_append_fast(
            xa_acr_reactor_asm_roots(),
            vec![vec!["rt_acr_sys_epoll_wait", vec!["i64", "i64", "i64", "i64"], vec!["i64"]]]
        )
    );
    let all_data = xa_append_fast(
        xa_acr_rt_data_ir(),
        xa_append_fast(xa_acr_dio_data_ir(), xa_append_fast(xa_acr_reactor_data_ir(), xa_acr_par_data_ir()))
    );
    let all_dlbls = xa_append_fast(
        xa_acr_rt_data_labels(),
        xa_append_fast(
            xa_acr_dio_data_labels(),
            xa_append_fast(xa_acr_reactor_data_labels(), xa_acr_par_data_labels())
        )
    );
    let all_relocs = xa_append_fast(
        xa_acr_rt_reloc_targets(),
        xa_append_fast(
            xa_acr_dio_reloc_targets(),
            xa_append_fast(xa_acr_reactor_reloc_targets(), xa_acr_par_reloc_targets())
        )
    );
    xa_acr_mk_manifest(
        "xa_acr_runtime_dio_reactor_par",
        all_forms,
        all_sigs,
        None,
        all_asm,
        all_roots,
        all_data,
        all_dlbls,
        all_relocs
    )
}

/// Compile user forms with the bundled ACR green-actor runtime into a packed static ELF64 binary.
/// Rejects JIT-host programs fail-closed, runs audit/rewrite + preemption poll pass, live-lowers the
/// validated ACR runtime manifest, tree-shakes stock runtime via merged refs, verifies every user
/// function post-RA CFG when preempt-p is truthy, and emits extended static .data.
// local
// !caps: (!jit !io !try)
fn xa_acr_compile_user_forms(forms: Val, o2_p: Val, preempt_p: Val) -> Val {
    let s1 = xa_air_m4b_stage1_user(forms, "all", true, true, o2_p);
    let top_fn = nth(0, s1);
    let fn_lbl_map0 = nth(1, s1);
    let cmod0b = nth(2, s1);
    let data_map = nth(3, s1);
    let lmod0 = nth(4, s1);
    let uses_jit_p = nth(5, s1);
    let bclo_refs0 = nth(6, s1);
    if al_truthy(uses_jit_p) {
        panic!("{}", "acr-compile: JIT-host compilation is not supported by the ACR runtime");
    } else {
        let pass_res = xa_acr_audit_and_rewrite_mod(lmod0, cmod0b, bclo_refs0, preempt_p);
        let lmod1 = nth(0, pass_res);
        let bclo_refs1 = nth(1, pass_res);
        let fn_lbl_map = xa_acr_par_bclo_fn_lbls(xa_acr_reactor_bclo_fn_lbls(xa_acr_dio_bclo_fn_lbls(xa_acr_rt_bclo_fn_lbls(fn_lbl_map0))));
        let man = xa_acr_c_full_manifest();
        let manifest = xa_acr_prepare_manifest(man);
        let stock_raw = tail(manifest);
        let vr = head(manifest);
        if (!al_truthy(xa_acr_ok_p(vr))) {
            panic!("{}", tail(vr));
        } else if (!xa_acr_man_bridge_map(man).is_none()) {
            panic!("{}", "acr-compile: unexpected bridge-map in bundled ACR runtime manifest");
        } else {
            let vv = tail(vr);
            let opt_data = nth(0, vv);
            let opt_rforms0 = nth(1, vv);
            let opt_sigs = nth(2, vv);
            let opt_lbls = nth(3, vv);
            let asm_norm = nth(4, vv);
            let data_norm0 = nth(5, vv);
            let user_lfuncs = xa_air_mod_funcs(lmod1);
            let u_refs0 = xa_air_rt_shake_scan_mod_fns(user_lfuncs, None);
            let opt_user_refs = (if bclo_refs1.is_none() { u_refs0 } else { xa_rev_prepend(bclo_refs1, u_refs0) });
            let asm_opt_refs = xa_acr_scan_x64_asm_refs(asm_norm, None);
            let shaken = xa_acr_shake_opt_bundle(opt_rforms0, data_norm0, asm_opt_refs, opt_user_refs, fn_lbl_map, "x86-64");
            let opt_rforms = nth(0, shaken);
            let data_norm = nth(1, shaken);
            let merged_sigs = xa_acr_merge_map(opt_sigs, nth(2, stock_raw));
            let merged_lbls = xa_acr_merge_map(opt_lbls, nth(3, stock_raw));
            let opt_fns0 = xa_air_rt_lower_routines(opt_rforms, "x86-64", merged_sigs);
            let opt_fns = xa_air_l_fix_effects_opts(opt_fns0, true);
            let _asm_ok = xa_acr_c_check_asm_calls(opt_fns, xa_acr_man_asm_roots(man));
            let opt_lmod = xa_air_mk_mod(xa_acr_man_name(man), opt_data, opt_fns, vec!["privileged"]);
            let ver = xa_air_verify_mod_opts(opt_lmod, true);
            if (nth(0, ver)).is_none() {
                panic!("{}", concat("acr-compile: optional AIR verification failed: ", xa_be_x64_join_errs(nth(1, ver))));
            } else {
                let u_refs1 = xa_air_rt_shake_scan_mod_fns(opt_fns, u_refs0);
                let asm_refs = xa_acr_rt_stock_asm_refs();
                let u_refs = (if asm_refs.is_none() { u_refs1 } else { xa_append_fast(asm_refs, u_refs1) });
                let s2 = xa_air_m4b_stage2_rt_from_refs(u_refs, cmod0b, None, bclo_refs1, None, None);
                let cmod0d = nth(0, s2);
                let sst2 = nth(1, s2);
                let bclo_refs = nth(2, s2);
                let opt_dm = xa_be_x64_build_data_map_loop(opt_data, HashMap::new());
                let opr = xa_acr_c_compile_opt_fns(opt_fns, opt_data, merged_lbls, opt_dm, cmod0d, sst2);
                let cmod_opt = xa_cmod_upd(head(opr), _code, None);
                let sst_opt0 = tail(opr);
                let sst_opt = (if asm_norm.is_none() { sst_opt0 } else { xa_stream_add_ir(asm_norm, 4194304, sst_opt0) });
                let f_sp = xa_air_split_top_fn(user_lfuncs, top_fn, xa_cmod_xcmfuns(cmod_opt), None, None);
                let fpr = xa_acr_c_compile_user_fns(head(f_sp), xa_air_mod_data(lmod1), fn_lbl_map, data_map, cmod_opt, o2_p, preempt_p, sst_opt, 0);
                let cmod1 = xa_cmod_upd(nth(0, fpr), _code, None);
                let sst3 = nth(1, fpr);
                let tpr = xa_acr_c_compile_top_fns(tail(f_sp), fn_lbl_map, data_map, cmod1, o2_p, preempt_p, xa_air_ra_target_x64(), None, nth(2, fpr));
                let ipr = xa_air_m4b_compile_init_program(nth(0, tpr), top_fn, sst3);
                let modf = head(ipr);
                let sstf = xa_air_stream_irs(nth(1, tpr), tail(ipr));
                let bclo_refs_f = xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf));
                let rtdata0 = xa_air_m4b_rt_data_opts(bclo_refs_f, None);
                let mf = nth(2, tpr);
                let rtdata = if data_norm.is_none() {
                    rtdata0
                } else {
                    xa_append_fast(
                        rtdata0,
                        cons(vec![xa_op_id("align8")], xa_acr_c_patch_max_frame(data_norm, mf, None))
                    )
                };
                let udata = xa_build_user_data(modf);
                xa_stream_finish_elf_opts(sstf, rtdata, udata, 0, None)
            }
        }
    }
}

/// Compile user Alien forms with the preemptive ACR green-actor runtime at -O1 into a packed ELF64.
// !caps: (!jit !io !try)
pub fn xa_acr_compile_elf_packed(forms: Val) -> Val {
    xa_acr_compile_user_forms(forms, None, true)
}

/// Compile user Alien forms with the preemptive ACR green-actor runtime at -O2 into a packed ELF64.
// !caps: (!jit !io !try)
pub fn xa_acr_compile_elf_o2_packed(forms: Val) -> Val {
    xa_acr_compile_user_forms(forms, true, true)
}

/// Compile user Alien forms with the cooperative (no-preempt ablation) ACR runtime at -O1 into a packed ELF64.
// !caps: (!jit !io !try)
pub fn xa_acr_compile_elf_coop_packed(forms: Val) -> Val {
    xa_acr_compile_user_forms(forms, None, None)
}

/// Print one self-test result line cleanly regardless of whether the check returned a string or value.
// local
// !caps: !io
fn xa_acr_c_show_selftest(res: Val) -> Val {
    print((if stringp(res) { res } else { res.to_string() }))
}

/// True when the quad right after (label lbl) in normalized .data xs holds exactly v.
pub fn xa_acr_c_quad_after_p(xs: Val, lbl: Val, v: Val) -> Val {
    if (xs.is_none() || tail(xs).is_none()) {
        None
    } else if ((head(head(xs)) == 0) && (nth(1, head(xs)) == lbl)) {
        ((head(head(tail(xs))) == 46) && (nth(1, head(tail(xs))) == v))
    } else {
        xa_acr_c_quad_after_p(tail(xs), lbl, v)
    }
}

/// Self-test the green-stack frame accounting behind the guard margin: pushes, `sub rsp, +k`, `add rsp, -k`,
/// `lea rsp, [rsp - k]`, `and rsp`, ignoring positive stack restores, running max, and fail-closed .data patching.
// !caps: (!try)
pub fn xa_acr_selftest_frame_guard() -> Val {
    let ir = vec![
        vec![0, "xfn_fg"],
        vec![70, 11, 504],
        vec![22, 4, 11],
        vec![5, "be", "rt_sb_stack_err"],
        vec![18, 5],
        vec![1, 5, 4],
        vec![20, 3],
        vec![18, 3],
        vec![20, 7],
        vec![12, 4, 4096],
        vec![11, 4, -64],
        vec![11, 4, 64],
        vec![14, 4, 4, -128],
        vec![14, 4, 4, 128],
        vec![31, 4, -16],
        vec![9, "rt_acr_poll"],
        vec![1, 4, 5],
        vec![19, 5],
        vec![21]
    ];
    let fb = xa_acr_c_frame_bytes(ir, 8);
    let mf = xa_acr_c_max_frame(xa_acr_c_max_frame(0, ir), vec![vec![21]]);
    let dn = xa_norm_insts(xa_acr_rt_data_ir());
    let pd = xa_acr_c_patch_max_frame(dn, 12345, None);
    let miss = xa_try(
        (|| {
            xa_acr_c_patch_max_frame(vec![vec![0, "acr_other"], vec![46, 0]], 1, None)
        })
    );
    if (!(fb == 4344)) {
        panic!("{}", concat("acr-frame-guard-selftest: frame bytes ", fb.to_string(), " != 4344"));
    } else if (!(mf == 4344)) {
        panic!("{}", concat("acr-frame-guard-selftest: max frame ", mf.to_string(), " != 4344"));
    } else if (!(al_truthy(xa_acr_c_quad_after_p(pd, "acr_max_frame", 12345)))) {
        panic!("{}", "acr-frame-guard-selftest: acr_max_frame was not patched");
    } else if (!(xa_list_len(pd) == xa_list_len(dn))) {
        panic!("{}", "acr-frame-guard-selftest: patch changed the .data length");
    } else if (vecp(miss) && al_eq(al_at(miss, 0), sym("ok"))) {
        panic!("{}", "acr-frame-guard-selftest: missing acr_max_frame label accepted");
    } else {
        "acr-frame-guard-selftest ok (frame=4344, patch + fail-closed)"
    }
}

/// Run all ACR compiler self-tests (manifest validation, ASM signatures, runtime, dirty-io, reactor, pass,
/// par, green-stack frame-guard accounting, and opt-in soft-real-time QoS).
// !caps: (!jit !io !try)
pub fn xa_acr_selftest_all() -> Val {
    let r1 = xa_acr_selftest_manifest();
    let _1 = xa_acr_c_show_selftest(r1);
    let r2 = xa_acr_selftest_asm_signature();
    let _2 = xa_acr_c_show_selftest(r2);
    let r3 = xa_acr_selftest_runtime();
    let _3 = xa_acr_c_show_selftest(r3);
    let r4 = xa_acr_selftest_dirty_io();
    let _4 = xa_acr_c_show_selftest(r4);
    let r5 = xa_acr_selftest_reactor();
    let _5 = xa_acr_c_show_selftest(r5);
    let r6 = xa_acr_selftest_pass();
    let _6 = xa_acr_c_show_selftest(r6);
    let r7 = xa_acr_selftest_par();
    let _7 = xa_acr_c_show_selftest(r7);
    let r8 = xa_acr_selftest_frame_guard();
    let _8 = xa_acr_c_show_selftest(r8);
    let r9 = xa_acr_selftest_rt_qos();
    let _9 = xa_acr_c_show_selftest(r9);
    "acr-selftest-all ok (9/9)"
}

