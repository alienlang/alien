// [Alien pure view (rust) | 72 fns, 0 structs | 8 effectful]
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
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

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
    let data_map = xa_air_build_data_map_loop(xa_air_mod_data(hmod), HashMap::new());
    let lmod = xa_air_opt_compile_hmod(None, hmod);
    let lfuncs = xa_air_mod_funcs(lmod);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0);
    let cmod0b = xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0);
    let code = xa_air_lean_concat_rev(xa_air_lean_code_loop(lfuncs, fn_lbl_map, data_map, cmod0b, None), None);
    let sets = xa_air_lean_label_sets(code, HashMap::new(), HashMap::new());
    let seed = xa_air_lean_seed_ext(map_keys(head(sets)), tail(sets), 71303168, None);
    let rel = xa_relax_code_chunk(code, xa_elf_code_off(), 4194304, seed);
    let tbl = nth(1, rel);
    let __th_1 = None;
    let __th_2 = xa_lean_collect_ir_raw(nth(2, rel), xa_elf_code_off(), 4194304, tbl, __th_1);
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

/// Sequentially compile AIR-L functions with hoisted GC and no-heap-regs facts, peephole-optimize, and stream into `sst`.
// local
fn xa_air_compile_fns_tgt_facts_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, sst: Val, target: Val, nogc_fns: Val, nhr_ctx: Val) -> Val {
    if funcs.is_none() {
        cons(cmod, sst)
    } else {
        let afn = head(funcs);
        let res = xa_be_x64_compile_fn_with_facts_nhr(
            afn,
            fn_lbl_map,
            data_map,
            cmod,
            fast_ra_p,
            (!xa_cmod_sandbox_p(cmod).is_none()),
            target,
            None,
            nogc_fns,
            nhr_ctx
        );
        if al_truthy(&(xa_air_err_p(res))) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let ir_list = nth(0, payload);
            let new_cmod = nth(1, payload);
            let opt = xa_peephole_for_mod(ir_list, new_cmod);
            let nsst = xa_stream_add_fn_ir(opt, 4194304, sst);
            xa_air_compile_fns_tgt_facts_loop(tail(funcs), fn_lbl_map, data_map, new_cmod, fast_ra_p, nsst, target, nogc_fns, nhr_ctx)
        }
    }
}

/// Sequentially compile AIR-L functions through the x86-64 AIR backend, peephole-optimize, and stream into `sst`.
pub fn xa_air_compile_fns_tgt_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, sst: Val, target: Val) -> Val {
    xa_air_compile_fns_tgt_facts_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst, target, xa_be_x64_compute_nogc_fns(funcs), xa_be_x64_mk_nhr_ctx(funcs, target))
}

/// Sequentially compile AIR-L functions using the default x86-64 RA target.
pub fn xa_air_compile_fns_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, sst: Val) -> Val {
    xa_air_compile_fns_tgt_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst, xa_air_ra_target_x64())
}

/// Worker inner loop compiling one slice of AIR-L functions into a chunk-relative x86-64 byte stream and label list.
pub fn xa_air_par_compile_chunk_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, mod_: Val, fast_ra_p: Val, sst: Val, sdefs: Val, target: Val, nogc_fns: Val, nhr_ctx: Val) -> Val {
    if funcs.is_none() {
        vec![mod_, sst, sdefs]
    } else {
        let afn = head(funcs);
        let res = xa_be_x64_compile_fn_with_facts_nhr(
            afn,
            fn_lbl_map,
            data_map,
            mod_,
            fast_ra_p,
            (!xa_cmod_sandbox_p(mod_).is_none()),
            target,
            None,
            nogc_fns,
            nhr_ctx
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
            xa_air_par_compile_chunk_loop(tail(funcs), fn_lbl_map, data_map, xa_par_reset_code(new_mod), fast_ra_p, nsst, nsdefs, target, nogc_fns, nhr_ctx)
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
    let facts = nth(6, task);
    let nogc_fns = (if pairp(facts) { head(facts) } else { None });
    let nhr_ctx = (if pairp(facts) { tail(facts) } else { sym("local") });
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
    let res = xa_air_par_compile_chunk_loop(chunk_funcs, fn_lbl_map, data_map, m0, fast_ra_p, xa_stream_new(0, None), None, target, nogc_fns, nhr_ctx);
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
        let tgt0 = xa_air_ra_target_x64();
        let facts = cons(xa_be_x64_compute_nogc_fns(funcs), xa_be_x64_mk_nhr_ctx(funcs, tgt0));
        let tasks = xa_air_split_chunks_rr(funcs, nworkers, id0, 10000000, cmodw, fn_lbl_map, data_map, fast_ra_p, facts);
        let res_vec = pmap_vec(xa_air_par_compile_chunk, tasks);
        let pos0 = head(sst0);
        let pad0 = xa_align16_pad(pos0);
        let pos0a = al_wrap((pos0 + pad0));
        let acc0a = xa_push_nops(pad0, nth(2, sst0));
        xa_par_merge_chunks_opts(
            res_vec,
            0,
            cmodp,
            4194304,
            pos0a,
            nth(1, sst0),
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
        xa_air_compile_fns_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst0)
    }
}

/// Compile one native runtime routine on the live path, keeping the module data it emits. It compiles against an empty
/// data list, then stacks its items on `mod`'s, so FP pool reuse stays routine-local and matches its runtime template.
pub fn xa_air_par_rt_compile_one(form: Val, target_s: Val, sigs: Val, fn_lbl_map: Val, data_map: Val, mod_: Val, target: Val) -> Val {
    let afn = xa_air_rt_lower_routine_sigs(form, target_s, sigs);
    let old_data = xa_cmod_xcmdata(mod_);
    let res = xa_be_x64_compile_fn_with_tgt(
        afn,
        fn_lbl_map,
        data_map,
        xa_cmod_upd(mod_, _data, None),
        None,
        (!xa_cmod_sandbox_p(mod_).is_none()),
        target
    );
    if al_truthy(&(xa_air_err_p(res))) {
        panic!("{}", tail(res));
    } else {
        let payload = tail(res);
        let fn_mod = nth(1, payload);
        let new_mod = xa_cmod_upd(fn_mod, _data, xa_append_fast(xa_cmod_xcmdata(fn_mod), old_data));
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
        let mpr = xa_par_merge_chunks_opts(
            res_vec,
            0,
            cmodp,
            4194304,
            pos0a,
            nth(1, sst0),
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
        let afn1 = xa_air_opt_h_fn_dk(head(fns), data_kinds);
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
        if (al_truthy(&(xa_air_top_fn_p(xa_air_fn_name(afn), top_fn, funs))) ||
            (xa_air_fn_bt_owner(afn, funs) == top_fn)) {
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

/// Compile forms through the AIR AArch64 backend and serialize the ELF64 binary to hex (string or chunk list).
// !caps: (!jit !io !try)
pub fn xa_compile_air_a64_to_elf(forms: Val) -> Val {
    let packed = xa_compile_air_a64_to_elf_packed(forms);
    xa_chunks_to_hex_safe(tail(packed))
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
    let __th_78 = xa_rt_data_q("rt_has_sse42", 0, __th_77);
    let __th_79 = xa_rt_data_q("rt_nur_rsv_base", 0, __th_78);
    xa_rt_data_q("rt_nur_rsv_end", 0, __th_79)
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
        label("rt_ffi_state_root"),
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

