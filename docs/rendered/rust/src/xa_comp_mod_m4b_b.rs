// [Alien pure view (rust) | 92 fns, 0 structs | 21 effectful]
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

/// Convert total static quote image cell count `qs-cells` into exact `xa_qs_*` prefault helper roots.
// local
fn xa_air_m4b_qs_roots(qs_cells: Val) -> Val {
    if (qs_cells <= 0) {
        None
    } else if (qs_cells >= 65536) {
        vec!["rt_w2s_qs_prefault", "rt_w2s_qs_pf_kick"]
    } else {
        vec!["rt_w2s_qs_pf_kick"]
    }
}

/// Unpack parallel fused M4b worker results into chunks while merging JIT flags, static quote cell totals, and
/// deduplicated runtime refs (including exact bigint/quote initializer roots discovered per chunk).
pub fn xa_air_m4b_unpack_fused_loop(raw_vec: Val, idx: Val, n: Val, chunks_rev: Val, jit_p: Val, bseen: Val, bacc: Val, rseen: Val, racc: Val, qs_cells: Val) -> Val {
    if (idx >= n) {
        vec![xa_air_list_to_vec(reverse(chunks_rev)), jit_p, reverse(bacc), racc, qs_cells]
    } else {
        let it = al_at(raw_vec, idx);
        let pch = nth(0, it);
        let cjit = nth(1, it);
        let cbclos = nth(2, it);
        let crefs = nth(3, it);
        let njit = (if al_truthy(&(jit_p)) { jit_p } else { cjit });
        let cquos = nth(9, pch);
        let nqs = (if al_truthy(&(njit)) { qs_cells } else { xa_air_m4b_qs_cells_sum(cquos, qs_cells) });
        let qrefs0 = (if (al_truthy(&(njit)) || (nth(8, pch)).is_none()) { None } else { vec!["rt_cstr_to_num"] });
        let qrefs = (if al_truthy(&(njit)) { None } else { xa_air_rt_scan_quos_roots(cquos, None, qrefs0) });
        let crefs1 = (if qrefs.is_none() { crefs } else { xa_rev_prepend(qrefs, crefs) });
        let br = if al_truthy(&(njit)) {
            cons(bseen, bacc)
        } else {
            xa_air_m4b_dedup_refs_loop(cbclos, bseen, bacc)
        };
        let rr = if al_truthy(&(njit)) {
            cons(rseen, racc)
        } else {
            xa_air_m4b_dedup_refs_loop(crefs1, rseen, racc)
        };
        xa_air_m4b_unpack_fused_loop(raw_vec, al_wrap((idx + 1)), n, cons(pch, chunks_rev), njit, head(br), tail(br), head(rr), tail(rr), nqs)
    }
}

/// Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
/// runtime when the program can JIT (using single-pass fast loading when templates exist), else shaken routines plus kept-name set.
pub fn xa_air_m4b_select_rt_raw(u_refs: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, has_quos_p: Val, bclo_tbl: Val) -> Val {
    xa_air_m4b_select_rt_raw_indexed(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, None)
}

/// Use dependency prefixes from the same index used by the linker, falling back to the raw graph for missing records.
/// With a complete index (every shard has its link line and every reached routine a record) a non-sandbox compile
/// selects, orders and filters the runtime from the tables alone (`xa-air-m4b-select-rt-tmpl`).
pub fn xa_air_m4b_select_rt_raw_indexed(u_refs: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, has_quos_p: Val, bclo_tbl: Val, index: Val) -> Val {
    xa_air_m4b_select_rt_raw_prep(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, index, None, true)
}

/// Select the runtime using the fused wave's preparation `prep` when available.
pub fn xa_air_m4b_select_rt_raw_prep(u_refs: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, has_quos_p: Val, bclo_tbl: Val, index: Val, prep: Val, compact_p: Val) -> Val {
    if al_truthy(&(uses_jit_p)) {
        if al_truthy(&(xa_air_m4b_tmpl_have_p())) {
            xa_comp_rt_full_fast()
        } else {
            xa_air_rt_full_raw_and_lbl_map()
        }
    } else {
        let cli_main_p = xa_air_m4b_main_export_p(cmod0b);
        let dd_p = al_or(
            xa_air_rt_in_list_p("rt_b_cli_args", u_refs),
            || xa_air_rt_in_list_p("rt_clo_cli_args", bclo_refs0)
        );
        let bclo_fns = xa_air_m4b_bclo_target_fns(bclo_refs0, bclo_tbl, None);
        let init_q = xa_air_rt_scan_quos_roots(
            xa_cmod_xcmquos(cmod0b),
            None,
            (if xa_cmod_xcmbigord(cmod0b).is_none() { None } else { vec!["rt_cstr_to_num"] })
        );
        let q_extra = (if pairp(has_quos_p) { has_quos_p } else { (if has_quos_p.is_none() { None } else { vec![
            "rt_w2s_qs_prefault",
            "rt_w2s_qs_pf_kick",
            "rt_w2p_alloc_vec_nil",
            "rt_b_cons",
            "rt_b_map_from_pairs",
            "rt_f64_box",
            "rt_cstr_to_num"
        ] }) });
        let u_all = xa_append_fast(bclo_fns, xa_append_fast(init_q, q_extra));
        let er0 = if al_truthy(&(compact_p)) {
            {
                let sb = xa_air_m4b_static_rt_roots_compact(dd_p);
                let s1 = (if al_truthy(&(cli_main_p)) { sb } else { xa_rev_prepend(xa_air_m4b_generic_cli_roots(), sb) });
                xa_rev_prepend(u_all, s1)
            }
        } else {
            xa_rev_prepend(
                q_extra,
                cons(
                    "rt_cstr_to_num",
                    cons(
                        "rt_f64_box",
                        cons("rt_w2p_alloc_vec_nil", xa_air_m4b_extra_roots_opts(cmod0b, bclo_refs0, bclo_tbl, None))
                    )
                )
            )
        };
        let roots = if al_truthy(&(cli_main_p)) {
            er0
        } else {
            xa_air_m4b_unbacked_jit_roots(u_refs, bclo_refs0, er0, compact_p)
        };
        let daemon_p = xa_air_m4b_daemon_export_p(cmod0b);
        let all_zero_p = (if (!al_truthy(&(cli_main_p))) { xa_air_m4b_exports_all_zero_p(cmod0b) } else { None });
        let has_repl_p = (if (!al_truthy(&(cli_main_p))) { xa_air_m4b_exports_has_repl_step_p(cmod0b) } else { None });
        let alts = if al_truthy(&(compact_p)) {
            xa_air_rt_compact_elf_alts_ext(
                u_refs,
                u_all,
                roots,
                daemon_p,
                cmod0b,
                cli_main_p,
                all_zero_p,
                has_repl_p
            )
        } else {
            None
        };
        let par_p = al_or(xa_air_rt_refs_use_par_p(u_refs), || xa_air_rt_refs_use_par_p(roots));
        let link_mode = (if al_truthy(&(compact_p)) { cons(sym("compact"), alts) } else { true });
        let fast = if (index.is_none() || al_truthy(&(xa_cmod_sandbox_p(cmod0b)))) {
            None
        } else {
            xa_air_m4b_select_rt_tmpl_alts(index, u_refs, roots, bclo_tbl, prep, compact_p, alts, par_p)
        };
        if (!fast.is_none()) {
            fast
        } else {
            let r1 = xa_air_rt_shaken_raw_from_refs_opts("x86-64", u_refs, roots, link_mode, index);
            let v1 = nth(4, r1);
            if (al_truthy(&(xa_sb_has_p("rt_b_xa_jit_sandbox_isolated", v1))) &&
                (!(al_truthy(&(xa_sb_has_p("rt_sandbox_worker_main", v1)))))) {
                xa_air_rt_shaken_raw_from_refs_opts(
                    "x86-64",
                    u_refs,
                    cons("rt_sandbox_worker_main", roots),
                    link_mode,
                    index
                )
            } else {
                r1
            }
        }
    }
}

/// Template-only runtime selection for a static x86-64 compile with explicit compact alias list `alts`.
// local
fn xa_air_m4b_select_rt_tmpl_alts(index: Val, u_refs: Val, roots: Val, bclo_tbl: Val, prep: Val, compact_p: Val, alts: Val, par_p: Val) -> Val {
    let li = xa_air_m4b_tmpl_standalone_link_info_alts(index, alts);
    if li.is_none() {
        None
    } else {
        let rnames = head(li);
        let recs = nth(2, li);
        let wl0 = if al_truthy(&(compact_p)) {
            xa_rev_prepend(xa_air_rt_compact_core_roots(), xa_rev_prepend(roots, u_refs))
        } else {
            xa_air_m4b_tmpl_err_roots(
                rnames,
                xa_rev_prepend(xa_air_rt_shake_core_roots(), xa_rev_prepend(roots, u_refs))
            )
        };
        let seed = if ((!al_truthy(&(compact_p))) &&
                (!prep.is_none()) &&
                (!(al_at(prep, 4)).is_none()) &&
                al_eq(compact_p, al_at(prep, 7)) &&
                (!al_truthy(&(par_p)))) {
            al_at(prep, 4)
        } else {
            HashMap::new()
        };
        let v0 = xa_air_m4b_tmpl_reach(wl0, seed, recs, head(tail(li)), bclo_tbl, index);
        let v1 = if ((!v0.is_none()) &&
                al_truthy(&(xa_sb_has_p("rt_b_xa_jit_sandbox_isolated", v0))) &&
                (!(al_truthy(&(xa_sb_has_p("rt_sandbox_worker_main", v0)))))) {
            xa_air_m4b_tmpl_reach(vec!["rt_sandbox_worker_main"], v0, recs, head(tail(li)), bclo_tbl, index)
        } else {
            v0
        };
        let kept = (if v1.is_none() { None } else { xa_air_m4b_tmpl_kept(rnames, v1, recs, None) });
        if (xa_list_len(kept) < 2) {
            None
        } else if prep.is_none() {
            vec![xa_comp_rt_live_data_select(v1), kept, None, None, v1]
        } else {
            let live = xa_air_rt_live_data_items(al_at(prep, 1), v1, None, None);
            vec![head(live), kept, None, None, v1, vec![tail(live)]]
        }
    }
}

/// Template-only runtime selection for a static x86-64 compile using the default standalone JIT alias set.
pub fn xa_air_m4b_select_rt_tmpl(index: Val, u_refs: Val, roots: Val, bclo_tbl: Val, prep: Val, compact_p: Val) -> Val {
    xa_air_m4b_select_rt_tmpl_alts(index, u_refs, roots, bclo_tbl, prep, compact_p, (if al_truthy(&(compact_p)) { xa_air_rt_standalone_jit_alts() } else { None }), true)
}

/// M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
/// stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
/// collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms cli-main-p rt-kept).
pub fn xa_air_m4b_stage2_rt_from_refs(u_refs: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, has_quos_p: Val, jit_note_p: Val, compact_p: Val) -> Val {
    xa_air_m4b_stage2_rt_prep_tbl(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p, None, compact_p, None)
}

/// Link the selected runtime, reusing the fused wave's prepared index, trampolines, roots and data when available.
/// A JIT ELF note moves the code offset, so its link must rebuild the trampoline stream.
pub fn xa_air_m4b_stage2_rt_prep(u_refs: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, has_quos_p: Val, jit_note_p: Val, prep: Val, compact_p: Val) -> Val {
    xa_air_m4b_stage2_rt_prep_tbl(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p, prep, compact_p, None)
}

/// `xa-air-m4b-stage2-rt-prep` reusing a hoisted `bclo-tbl0` and lazily indexing only the needed template variant/pieces.
// local
fn xa_air_m4b_stage2_rt_prep_tbl(u_refs: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, has_quos_p: Val, jit_note_p: Val, prep: Val, compact_p: Val, bclo_tbl0: Val) -> Val {
    let bclo_tbl = (if bclo_tbl0.is_none() { xa_air_rt_bclo_table() } else { bclo_tbl0 });
    let index = if prep.is_none() {
        xa_comp_tmpl_index_fast(xa_air_m4b_tmpl_texts(), xa_cmod_o2_p(cmod0b))
    } else {
        al_at(prep, 5)
    };
    let raw = xa_air_m4b_select_rt_raw_prep(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, index, prep, compact_p);
    let rt_data = nth(0, raw);
    let rt_rforms = nth(1, raw);
    let rt_fn_lbl_map = nth(3, raw);
    let rt_kept = (if al_truthy(&(uses_jit_p)) { None } else { nth(4, raw) });
    let cli_main_p = (if (!al_truthy(&(uses_jit_p))) { xa_air_m4b_main_export_p(cmod0b) } else { None });
    let tramp_ir = if (al_truthy(&(compact_p)) && (!al_truthy(&(uses_jit_p)))) {
        xa_air_m4b_trampoline_ir_mask(xa_air_m4b_tramp_mask_from_kept(cli_main_p, rt_kept, u_refs, bclo_refs0))
    } else {
        xa_air_m4b_trampoline_ir_opts(cli_main_p)
    };
    let sst1a = xa_stream_add_ir(
        tramp_ir,
        4194304,
        xa_stream_new(
            (if al_truthy(&(jit_note_p)) { xa_elf_air_jit_code_off() } else { xa_elf_code_off() }),
            None
        )
    );
    let sst1 = if al_truthy(&(uses_jit_p)) {
        xa_stream_add_ir(xa_air_m4b_jit_compat_ir(), 4194304, sst1a)
    } else {
        {
            let stubs = xa_air_m4b_nonjit_stubs_ir(rt_kept);
            if stubs.is_none() {
                sst1a
            } else {
                xa_stream_add_ir(stubs, 4194304, sst1a)
            }
        }
    };
    let rpr = xa_air_par_lower_compile_rt(
        rt_rforms,
        "x86-64",
        nth(2, raw),
        (if al_truthy(&(uses_jit_p)) { None } else { bclo_tbl }),
        rt_data,
        rt_fn_lbl_map,
        None,
        cmod0b,
        sst1,
        index
    );
    let cmod0d = nth(0, rpr);
    let sst2a = nth(1, rpr);
    let sst2 = if al_truthy(&(uses_jit_p)) {
        sst2a
    } else {
        vec![
            head(sst2a),
            xa_m4b_apply_zero_stub_lbls(xa_air_rt_zero_stub_alts(), nth(1, sst2a)),
            nth(2, sst2a)
        ]
    };
    let bclo_refs = (if al_truthy(&(uses_jit_p)) { map_keys(bclo_tbl) } else { (if pairp(nth(5, raw)) { xa_air_m4b_merge_bclos(bclo_refs0, xa_air_rt_bclo_refs_from_lists(nth(2, rpr), head(nth(5, raw)))) } else { xa_air_m4b_merge_bclos(
        bclo_refs0,
        xa_air_rt_bclo_refs_from_fn_lists(nth(2, rpr), rt_data, None, bclo_tbl)
    ) }) });
    let jit_syms = if al_truthy(&(uses_jit_p)) {
        {
            let rt_data0 = xa_air_m4b_rt_data_opts_tbl(bclo_refs, None, bclo_tbl);
            let def_lbls = xa_air_m4b_collect_data_lbls(rt_data0, xa_lbl_put("xa_bss_base", true, nth(1, sst2)));
            xa_air_rt_filter_defined_syms(
                xa_air_rt_jit_syms_x64(rt_fn_lbl_map, xa_be_x64_fpx_user_table()),
                def_lbls,
                None
            )
        }
    } else {
        None
    };
    vec![cmod0d, sst2, bclo_refs, jit_syms, cli_main_p, rt_kept]
}

/// Parallel worker lowering one slice of user defs to AIR-H and running H-opt -> H2L -> L-opt for M4b Stage 1.
pub fn xa_air_m4b_par_vhl_chunk(task: Val) -> Val {
    let base_did = nth(0, task);
    let chunk_defs = nth(1, task);
    let fn_sigs = nth(2, task);
    let top_fn = nth(3, task);
    let pure_clo = nth(4, task);
    let st0 = xa_air_l_mk_st(fn_sigs, HashMap::new(), None, base_did);
    let st0a = xa_air_l_st_set_opts(st0, pure_clo, None, None, top_fn);
    let lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None);
    if al_truthy(&(xa_air_err_p(lr))) {
        lr
    } else {
        let hfuncs = head(tail(lr));
        let chunk_data = tail(tail(lr));
        let data_kinds = xa_air_h2l_build_data_kinds(chunk_data, HashMap::new());
        let lfuncs = xa_air_par_vhl_list(hfuncs, data_kinds, None, None);
        xa_air_ok(cons(lfuncs, chunk_data))
    }
}

/// M4b Stage 1: prepare user module, lower & optimize user functions to AIR-L (parallel when large), and detect JIT/bclo usage.
// !caps: (!jit !io !try)
pub fn xa_air_m4b_stage1_user(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val) -> Val {
    xa_air_m4b_stage1_user_mt(forms, caps_str, shk, pure, o2, None)
}

/// `xa-air-m4b-stage1-user` for a multi-target object build (`mt-opts` from xa-mt-opts-mk; nil = stock ELF64).
// !caps: (!jit !io !try)
pub fn xa_air_m4b_stage1_user_mt(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val, mt_opts: Val) -> Val {
    xa_air_m4b_stage1_user_mt_opts(forms, caps_str, shk, pure, o2, mt_opts, None)
}

/// Prepare lowered user AIR for multi-target callers, checking it against unprivileged rules under sandboxing or a cap grant.
// !caps: (!jit !io !try)
pub fn xa_air_m4b_stage1_user_mt_opts(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val, mt_opts: Val, preempt_p: Val) -> Val {
    xa_air_m4b_stage1_user_mt_fpc(forms, caps_str, shk, pure, o2, mt_opts, preempt_p, None)
}

/// `xa-air-m4b-stage1-user-mt-opts` threading an explicit `--fp-contract` override (`"fast"`, `"off"`, or `nil` for CLI fallback).
// !caps: (!jit !io !try)
pub fn xa_air_m4b_stage1_user_mt_fpc(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val, mt_opts: Val, preempt_p: Val, fp_contract: Val) -> Val {
    let cmod00 = if mt_opts.is_none() {
        xa_xao_cmod_fp_contract_mode(
            xa_air_prep_cmod_opts(forms, caps_str, shk, None, pure, o2, None, None, true),
            fp_contract
        )
    } else {
        xa_xao_cmod_fp_contract_mode(
            xa_air_prep_cmod_core(
                forms,
                caps_str,
                shk,
                None,
                pure,
                o2,
                None,
                None,
                true,
                xa_air_cli_tc_mode(),
                None,
                None,
                mt_opts
            ),
            fp_contract
        )
    };
    let cmod0 = (if al_truthy(&(preempt_p)) { xa_cmod_with_acr_preempt(cmod00) } else { cmod00 });
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))));
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let sb = xa_cmod_sandbox_p(cmod0);
    let verify_p = (if al_truthy(&(sb)) { sb } else { (!xa_cmod_caps(cmod0).is_none()) });
    let par_p = (
        sb.is_none() &&
        (verify_p.is_none() && ((n_f0 >= 160) && xa_air_wproof_module_proposals_p(cmod0).is_none()))
    );
    let res_pr = if al_truthy(&(par_p)) {
        {
            let sr = xa_air_l_scan_cmod(cmod0, top_fn, None);
            if al_truthy(&(xa_air_err_p(sr))) {
                panic!("{}", tail(sr));
            } else {
                let fn_sigs = nth(0, tail(sr));
                let defs = nth(1, tail(sr));
                let pure_clo = xa_air_l_cmod_pure_clo_p(cmod0, true);
                let n_defs = xa_list_len(defs);
                let nworkers = 8;
                let qd = al_div(n_defs, nworkers);
                let rd = al_mod(n_defs, nworkers);
                let tasks = xa_air_split_chunks_loop(
                    defs,
                    0,
                    nworkers,
                    qd,
                    rd,
                    0,
                    1000000,
                    fn_sigs,
                    top_fn,
                    pure_clo,
                    None,
                    None,
                    None
                );
                let res_vec = pmap_vec(xa_air_m4b_par_vhl_chunk, tasks);
                let mpr = xa_air_merge_lower_chunks(res_vec, 0, None, None);
                let lfuncs = head(mpr);
                let mod_data = tail(mpr);
                let fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0);
                let cmod0b = xa_air_preintern_data_loop(mod_data, xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0));
                let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
                let lmod = xa_air_mk_mod("module", mod_data, lfuncs, vec!["target-independent"]);
                vec![fn_lbl_map, cmod0b, data_map, lmod]
            }
        }
    } else {
        {
            let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["module", true, None]);
            let hmod = (if al_truthy(&(xa_air_err_p(lr))) { panic!("{}", tail(lr)) } else { tail(lr) });
            let mod_data = xa_air_mod_data(hmod);
            let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
            let lmod = xa_air_opt_compile_hmod(None, hmod);
            let lfuncs = xa_air_mod_funcs(lmod);
            let fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0);
            let cmod0b = xa_air_preintern_data_loop(mod_data, xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0));
            vec![fn_lbl_map, cmod0b, data_map, lmod]
        }
    };
    let fn_lbl_map = nth(0, res_pr);
    let cmod0b = nth(1, res_pr);
    let data_map = nth(2, res_pr);
    let lmod = nth(3, res_pr);
    let _verify = (if al_truthy(&(verify_p)) { xa_air_m4b_verify_user(lmod) } else { true });
    let bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b);
    let uses_jit_p = xa_air_m4b_mod_uses_jit_p(lmod, bclo_refs0);
    vec![top_fn, fn_lbl_map, cmod0b, data_map, lmod, uses_jit_p, bclo_refs0]
}

/// Abort before emission if user AIR violates the module verifier's unprivileged rules.
pub fn xa_air_m4b_verify_user(lmod: Val) -> Val {
    xa_air_m4b_require_verified(xa_air_verify_mod_opts(lmod, None))
}

/// Convert a verifier failure into a compiler diagnostic before any user code emission.
pub fn xa_air_m4b_require_verified(res: Val) -> Val {
    if al_truthy(&(head(res))) {
        true
    } else {
        panic!("{}", xa_air_drv_join_errs(nth(1, res), ""));
    }
}

/// Collect exact x86-64 initializer runtime roots required by AIR functions `lfuncs` and module data `mod-data`.
// local
fn xa_air_m4b_mod_init_roots(lfuncs: Val, mod_data: Val) -> Val {
    xa_air_rt_scan_mod_data_roots(
        mod_data,
        true,
        (if al_truthy(&(xa_air_rt_scan_fns_immf_p(lfuncs))) { vec!["rt_b_f64"] } else { None })
    )
}

/// Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` using a pre-built `bclo-tbl`.
// local
fn xa_air_m4b_rt_data_for_live_tbl(bclo_refs: Val, jit_syms: Val, uses_jit_p: Val, sst: Val, udata: Val, bclo_tbl: Val) -> Val {
    let live = if al_truthy(&(uses_jit_p)) {
        None
    } else {
        xa_air_m4b_collect_udata_lbls(udata, xa_air_m4b_collect_codeacc_lbls(nth(2, sst), HashMap::new()))
    };
    xa_air_m4b_rt_data_shaken_tbl(bclo_refs, jit_syms, live, bclo_tbl)
}

/// Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` (full layout for JIT hosts).
// local
fn xa_air_m4b_rt_data_for_live(bclo_refs: Val, jit_syms: Val, uses_jit_p: Val, sst: Val, udata: Val) -> Val {
    xa_air_m4b_rt_data_for_live_tbl(bclo_refs, jit_syms, uses_jit_p, sst, udata, None)
}

/// M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note) reusing a hoisted `bclo-tbl`.
// local
fn xa_air_m4b_stage2_rt_opts_tbl(lmod: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, jit_note_p: Val, bclo_tbl: Val) -> Val {
    let lfuncs = (if (al_truthy(&(uses_jit_p)) || lmod.is_none()) { None } else { xa_air_mod_funcs(lmod) });
    let u_refs = (if lfuncs.is_none() { None } else { xa_air_rt_shake_scan_mod_fns(lfuncs, None) });
    let q_roots = if (al_truthy(&(uses_jit_p)) || lmod.is_none()) {
        None
    } else {
        xa_air_m4b_mod_init_roots(lfuncs, xa_air_mod_data(lmod))
    };
    xa_air_m4b_stage2_rt_prep_tbl(u_refs, cmod0b, uses_jit_p, bclo_refs0, q_roots, jit_note_p, None, true, bclo_tbl)
}

/// M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
/// compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
pub fn xa_air_m4b_stage2_rt_opts(lmod: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, jit_note_p: Val) -> Val {
    xa_air_m4b_stage2_rt_opts_tbl(lmod, cmod0b, uses_jit_p, bclo_refs0, jit_note_p, None)
}

/// True iff an M4b x86-64 binary is a JIT-capable compiler host (it links the JIT runtime and exports `xa-jit-compile`),
/// so it carries the `M4B_X64_JIT_V01` ELF note that `alien --jit-aln` requires.
/// Get the named export's membership without rebuilding the full ordered exports list.
pub fn xa_air_m4b_jit_note_p(uses_jit_p: Val, cmod: Val) -> Val {
    if al_truthy(&(uses_jit_p)) {
        if al_truthy(&(xa_sb_has_p("xa-jit-compile", xa_cmod_xcmfuns(cmod)))) {
            if al_truthy(&(xa_str_in_list_p("xa-jit-compile", xa_cmod_xcmfunord(cmod)))) {
                {
                    let exports = xa_cmod_xcmexports(cmod);
                    if exports.is_none() {
                        (xa_sb_get_val("xa-jit-compile", xa_cmod_xcmlocals(cmod))).is_none()
                    } else {
                        xa_str_in_list_p("xa-jit-compile", exports)
                    }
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

/// M4b Stage 3: compile user AIR-L functions in parallel and append `xa_init_program`.
pub fn xa_air_m4b_stage3_compile(lfuncs: Val, fn_lbl_map: Val, data_map: Val, cmod0d: Val, top_fn: Val, sst2: Val) -> Val {
    let f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0d), None, None);
    let fpr = xa_air_par_compile_fns(head(f_sp), None, fn_lbl_map, data_map, cmod0d, None, sst2);
    let cmod1 = xa_cmod_upd(head(fpr), _code, None);
    let sst3 = tail(fpr);
    let tpr = xa_air_compile_top_irs(tail(f_sp), fn_lbl_map, data_map, cmod1, None, None);
    let ipr = xa_air_m4b_compile_init_program(head(tpr), top_fn, sst3);
    let modf = head(ipr);
    let sstf = xa_air_stream_irs(tail(tpr), tail(ipr));
    cons(modf, sstf)
}

/// Compile forms into a full-featured M4b x86-64 ELF64 binary backed completely by the AIR-compiled runtime, honoring
/// `--profile` (per-function fids; the sequential path also disables inlining), `--check-contracts`, and `--trace`.
/// It first tries the overlapped pipeline (`xa-air-m4b-overlap-elf`). If that raises anything, the canonical sequential
/// pipeline runs instead, outside the trap, so every error (and which error wins) is exactly the canonical one.
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_full_prof(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val) -> Val {
    let hd = xa_air_prep_cmod_head(
        forms,
        caps_str,
        shk,
        prof,
        pure,
        o2,
        contracts,
        trace_fn,
        true,
        xa_air_cli_tc_mode(),
        None,
        None,
        None
    );
    xa_air_m4b_elf_from_prep(al_at(hd, 0), al_at(hd, 1), o2, prof)
}

/// Verified builds materialize a whole user module and never retry with the unchecked fused pipeline.
// !caps: (!jit !io !try)
pub fn xa_air_m4b_elf_from_prep(mod1c: Val, mres0: Val, o2: Val, prof: Val) -> Val {
    let mod_ = xa_xao_cmod_fp_contract(mod1c);
    if al_truthy(&(xa_cli_verify_ir_p())) {
        xa_air_m4b_verified_cmod_elf(xa_air_prep_cmod_canon_tail(mod_, mres0, o2), prof)
    } else {
        let r = xa_try(
            (|| {
                xa_air_m4b_overlap_elf(mod_, mres0, o2, prof)
            })
        );
        if (al_at(r, 0) == sym("ok")) {
            al_at(r, 1)
        } else {
            xa_compile_air_m4b_cmod_elf(xa_air_prep_cmod_canon_tail(mod_, mres0, o2), prof)
        }
    }
}

/// Checked twin of `xa-compile-air-m4b-cmod-elf-chk`: the same `-O2` or `-O1` plan and optimization decisions, then one
/// sequential finish that verifies the optimized user AIR and every function's backend IR before emission.
// !caps: (!jit !try)
pub fn xa_air_m4b_verified_cmod_elf(cmod: Val, prof: Val) -> Val {
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0);
    let o2 = xa_cmod_o2_p(cmod);
    let no_inl = xa_air_m4b_no_inline_p(cmod, prof);
    let can_opt = ((!al_truthy(&(xa_cmod_sandbox_p(cmod)))) && no_inl.is_none());
    let inline_p = (if al_truthy(&(o2)) { can_opt } else { None });
    let o1_opt_p = if (!al_truthy(&(o2))) {
        if al_truthy(&(can_opt)) {
            (
                (al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod)) + xa_list_len(xa_cmod_xcmtops(cmod)))) <= 4096) &&
                (!al_truthy(&(xa_air_m4b_pre_jit_p(cmod))))
            )
        } else {
            None
        }
    } else {
        None
    };
    let plan = (if al_truthy(&(inline_p)) { xa_air_m4b_inline_plan(cmod) } else { (if al_truthy(&(o1_opt_p)) { xa_air_m4b_o1_inline_plan(cmod) } else { HashMap::new() }) });
    if (al_truthy(&(inline_p)) && (plan.len() > 0)) {
        let pk = xa_air_m4b_o2_inline_pick(cmod, plan, top_fn);
        xa_air_m4b_finish_hmod_ir(nth(0, pk), top_fn, None, None, true, xa_air_mk_mod("module", nth(2, pk), nth(1, pk), vec!["target-independent"]), true)
    } else if (al_truthy(&(o1_opt_p)) && ((plan.len() > 0) || al_truthy(&(xa_air_m4b_o1_has_rmv_p(cmod))))) {
        let pk = xa_air_m4b_o1_opt_pick(cmod, plan, top_fn);
        xa_air_m4b_finish_hmod_ir(nth(0, pk), top_fn, None, None, true, xa_air_mk_mod("module", nth(2, pk), nth(1, pk), vec!["target-independent"]), true)
    } else {
        let lr = xa_air_l_lower_mod_cmod_opts(cmod, top_fn, vec!["module", true, None]);
        let hmod = (if al_truthy(&(xa_air_err_p(lr))) { panic!("{}", tail(lr)) } else { tail(lr) });
        xa_air_m4b_finish_hmod_ir(cmod, top_fn, prof, inline_p, no_inl, hmod, true)
    }
}

/// Overlapped back half of `xa-compile-air-m4b-elf-full-prof`: the pure validating type check (the `-O2` declared-type
/// precheck when it applies, else the final pass's generic checker) is deferred into the parallel codegen wave as one
/// more task. Every path runs a pending check before returning, and deferring changes no module, so a returned ELF is
/// byte-identical to the canonical one; on any raise the caller falls back to the canonical pipeline.
// !caps: (!jit !try)
pub fn xa_air_m4b_overlap_elf(mod1c: Val, mres0: Val, o2: Val, prof: Val) -> Val {
    let chk0 = if (al_truthy(&(o2)) && al_truthy(&(xa_o2_precheck_applies_p(mod1c)))) {
        vec![sym("o2pre"), mod1c, mres0]
    } else {
        None
    };
    let tl = xa_air_prep_cmod_tail(mod1c, mres0, o2, (!chk0.is_none()), chk0.is_none());
    let chk = (if chk0.is_none() { tail(tl) } else { chk0 });
    xa_compile_air_m4b_cmod_elf_chk(head(tl), prof, chk)
}

/// Test whether a lowercased symbol name is one of the four JIT/sandbox builtins requiring the full runtime.
pub fn xa_air_m4b_jit_bi_name_p(nm: Val) -> Val {
    (
        (nm == "xa-jit-call") ||
        (
            (nm == "xa-jit-sandbox") ||
            ((nm == "xa-jit-sandbox-stats") || (nm == "xa-jit-sandbox-isolated"))
        )
    )
}

/// Check whether any symbol inside an S-expression binder/pattern tree matches a JIT builtin name.
pub fn xa_air_m4b_sexp_has_jit_bi_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            if al_truthy(&(xa_air_m4b_jit_bi_name_p(x.to_string()))) {
                true
            } else {
                xa_air_m4b_sexp_has_jit_bi_p(rem)
            }
        } else if pairp(x) {
            xa_air_m4b_sexp_has_jit_bi_p(cons(head(x), cons(tail(x), rem)))
        } else {
            xa_air_m4b_sexp_has_jit_bi_p(rem)
        }
    }
}

/// Push each element of a proper or dotted expression list onto the scan worklist `stk`.
pub fn xa_air_m4b_push_elems(xs: Val, stk: Val) -> Val {
    if pairp(xs) {
        xa_air_m4b_push_elems(tail(xs), cons(head(xs), stk))
    } else {
        stk
    }
}

/// Check whether any binder LHS in a `let`/`let*`/`par-let` binding list shadows a JIT builtin name, pushing RHS expressions onto `stk`.
pub fn xa_air_m4b_scan_let_bnds(bnds: Val, stk: Val) -> Val {
    if pairp(bnds).is_none() {
        cons(None, stk)
    } else if pairp(head(bnds)) {
        let b = head(bnds);
        if al_truthy(&(xa_air_m4b_sexp_has_jit_bi_p(vec![head(b)]))) {
            cons(true, None)
        } else {
            xa_air_m4b_scan_let_bnds(tail(bnds), xa_air_m4b_push_elems(tail(b), stk))
        }
    } else {
        xa_air_m4b_scan_let_bnds(tail(bnds), stk)
    }
}

/// Check whether any `match` arm pattern shadows a JIT builtin name, pushing arm body expressions onto `stk`.
pub fn xa_air_m4b_scan_match_arms(arms: Val, stk: Val) -> Val {
    if pairp(arms).is_none() {
        cons(None, stk)
    } else if pairp(head(arms)) {
        let arm = head(arms);
        if al_truthy(&(xa_air_m4b_sexp_has_jit_bi_p(vec![head(arm)]))) {
            cons(true, None)
        } else {
            xa_air_m4b_scan_match_arms(tail(arms), xa_air_m4b_push_elems(tail(arm), stk))
        }
    } else {
        xa_air_m4b_scan_match_arms(tail(arms), stk)
    }
}

/// Push test and body expressions of every `cond` clause onto `stk` without treating clauses as call forms.
pub fn xa_air_m4b_push_cond_cls(cls: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        stk
    } else if pairp(head(cls)) {
        xa_air_m4b_push_cond_cls(tail(cls), xa_air_m4b_push_elems(head(cls), stk))
    } else {
        xa_air_m4b_push_cond_cls(tail(cls), stk)
    }
}

/// Push body expressions of every `case` clause onto `stk`, skipping quoted datum key heads.
pub fn xa_air_m4b_push_case_cls(cls: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        stk
    } else if pairp(head(cls)) {
        xa_air_m4b_push_case_cls(tail(cls), xa_air_m4b_push_elems(tail(head(cls)), stk))
    } else {
        xa_air_m4b_push_case_cls(tail(cls), stk)
    }
}

/// Scan an unquoted expression worklist for unshadowed `(xa-jit-call ...)` / `(xa-jit-sandbox* ...)` calls.
pub fn xa_air_m4b_expr_jit_scan(stk: Val, found: Val) -> Val {
    if stk.is_none() {
        found
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if (!pairp(x)) {
            xa_air_m4b_expr_jit_scan(rem, found)
        } else {
            let hd = head(x);
            let tl = tail(x);
            if (!symbolp(hd)) {
                xa_air_m4b_expr_jit_scan(cons(hd, xa_air_m4b_push_elems(tl, rem)), found)
            } else if al_eq(hd, sym("quote")) {
                xa_air_m4b_expr_jit_scan(rem, found)
            } else if ((al_eq(hd, sym("let")) || al_eq(hd, sym("let*")) || al_eq(hd, sym("par-let"))) && pairp(tl)) {
                let br = xa_air_m4b_scan_let_bnds(head(tl), xa_air_m4b_push_elems(tail(tl), rem));
                if al_truthy(&(head(br))) {
                    None
                } else {
                    xa_air_m4b_expr_jit_scan(tail(br), found)
                }
            } else if ((al_eq(hd, sym("lambda")) || al_eq(hd, sym("mv-let")) || al_eq(hd, sym("bind"))) && pairp(tl)) {
                if al_truthy(&(xa_air_m4b_sexp_has_jit_bi_p(vec![head(tl)]))) {
                    None
                } else {
                    xa_air_m4b_expr_jit_scan(xa_air_m4b_push_elems(tail(tl), rem), found)
                }
            } else if (al_eq(hd, sym("match")) && pairp(tl)) {
                let mr = xa_air_m4b_scan_match_arms(tail(tl), cons(head(tl), rem));
                if al_truthy(&(head(mr))) {
                    None
                } else {
                    xa_air_m4b_expr_jit_scan(tail(mr), found)
                }
            } else if al_eq(hd, sym("cond")) {
                xa_air_m4b_expr_jit_scan(xa_air_m4b_push_cond_cls(tl, rem), found)
            } else if (al_eq(hd, sym("case")) && pairp(tl)) {
                xa_air_m4b_expr_jit_scan(xa_air_m4b_push_case_cls(tail(tl), cons(head(tl), rem)), found)
            } else {
                let hn = hd.to_string();
                if (hn == "__xa_vec_lit") {
                    xa_air_m4b_expr_jit_scan(rem, found)
                } else if ((!(hn == "xa-jit-call")) && al_truthy(&(xa_air_m4b_jit_bi_name_p(hn)))) {
                    xa_air_m4b_expr_jit_scan(xa_air_m4b_push_elems(tl, rem), true)
                } else {
                    xa_air_m4b_expr_jit_scan(xa_air_m4b_push_elems(tl, rem), found)
                }
            }
        }
    }
}

/// Scan reachable module functions for any unshadowed call to a JIT builtin so full RT linking can overlap user codegen.
pub fn xa_air_m4b_defuns_jit_call_p(names: Val, funs: Val) -> Val {
    if names.is_none() {
        None
    } else {
        let frec = tail(xa_sb_get(head(names), funs));
        let pnames = xa_param_names_list(nth(2, frec), None);
        if ((!al_truthy(&(xa_air_m4b_sexp_has_jit_bi_p(pnames)))) &&
            al_truthy(&(xa_air_m4b_expr_jit_scan(nth(3, frec), None)))) {
            true
        } else {
            xa_air_m4b_defuns_jit_call_p(tail(names), funs)
        }
    }
}

/// Conservative zero-false-positive pre-JIT check on `cmod0`: true if a JIT host entrypoint is defined or an unshadowed JIT builtin call exists.
pub fn xa_air_m4b_pre_jit_p(cmod0: Val) -> Val {
    let funs0 = xa_cmod_xcmfuns(cmod0);
    if ((!(xa_sb_get("xa-jit-compile", funs0)).is_none()) ||
        (!(xa_sb_get("xa-jit-compile-sandbox", funs0)).is_none()) ||
        (!(xa_sb_get("xa_jit_compile", funs0)).is_none()) ||
        (!(xa_sb_get("xa_jit_compile_sandbox", funs0)).is_none())) {
        true
    } else if ((!(xa_sb_get("xa-jit-call", funs0)).is_none()) ||
        (!(xa_sb_get("xa-jit-sandbox", funs0)).is_none()) ||
        (!(xa_sb_get("xa-jit-sandbox-stats", funs0)).is_none()) ||
        (!(xa_sb_get("xa-jit-sandbox-isolated", funs0)).is_none())) {
        None
    } else if al_truthy(&(xa_air_m4b_expr_jit_scan(xa_cmod_xcmtops(cmod0), None))) {
        true
    } else {
        xa_air_m4b_defuns_jit_call_p(xa_cmod_xcmfunord(cmod0), funs0)
    }
}

/// Check whether an AIR operand list contains an `imm-sym` referencing any JIT/sandbox runtime routine or closure.
pub fn xa_air_m4b_ops_jit_p(ops: Val) -> Val {
    if ops.is_none() {
        None
    } else {
        let o = head(ops);
        if (pairp(o) &&
            al_eq(head(o), sym("imm-sym")) &&
            al_truthy(&(xa_air_m4b_full_runtime_ref_p((nth(1, o)).to_string())))) {
            true
        } else {
            xa_air_m4b_ops_jit_p(tail(ops))
        }
    }
}

/// Check whether any instruction in a block instruction vector references a JIT runtime symbol.
pub fn xa_air_m4b_insts_jit_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_air_m4b_ops_jit_p(xa_air_inst_args(al_at(insts, i))))) {
        true
    } else {
        xa_air_m4b_insts_jit_p(insts, al_wrap((i + 1)), n)
    }
}

/// Check whether any block of a lowered AIR function references a JIT runtime symbol.
pub fn xa_air_m4b_blks_jit_p(blks: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let b = al_at(blks, i);
        let ins = xa_air_blk_insts(b);
        if (al_truthy(&(xa_air_m4b_insts_jit_p(ins, 0, ins.len()))) ||
            al_truthy(&(xa_air_m4b_ops_jit_p(xa_air_term_args(xa_air_blk_term(b)))))) {
            true
        } else {
            xa_air_m4b_blks_jit_p(blks, al_wrap((i + 1)), n)
        }
    }
}

/// Exact JIT-requirement check over already-lowered AIR-H functions (exits on first JIT reference).
pub fn xa_air_m4b_hfuncs_jit_p(fns: Val) -> Val {
    if fns.is_none() {
        None
    } else {
        let fn_ = head(fns);
        let blks = xa_air_fn_blocks(fn_);
        if (al_truthy(&(xa_air_rt_jit_fn_name_p(xa_air_fn_name(fn_)))) ||
            al_truthy(&(xa_air_m4b_blks_jit_p(blks, 0, blks.len())))) {
            true
        } else {
            xa_air_m4b_hfuncs_jit_p(tail(fns))
        }
    }
}

/// Parallel fused worker compiling a slice of already-lowered AIR-H functions (H-opt -> H2L -> L-opt -> BE -> stream).
pub fn xa_air_m4b_par_fused_hfunc_chunk(task: Val) -> Val {
    let base_id = nth(0, task);
    let chunk_hfuncs = nth(1, task);
    let cmodw = nth(2, task);
    let data_kinds = nth(3, task);
    let flm_in = nth(4, task);
    let fn_lbl_map = if ((!flm_in.is_none()) && flm_in.contains_key(sym("xa-fpx-preconditions"))) {
        flm_in
    } else {
        xa_be_x64_fpx_label_map(flm_in)
    };
    let data_map = nth(5, task);
    let top_fn = nth(6, task);
    let wopts = nth(7, task);
    let init_jit_p = nth(0, wopts);
    let prof = nth(1, wopts);
    let wt2 = tail(tail(wopts));
    let hoist_bclo = (if pairp(wt2) { head(wt2) } else { None });
    let hoist_tgt = (if (pairp(wt2) && pairp(tail(wt2))) { head(tail(wt2)) } else { None });
    let kd_ctx = if (pairp(wt2) && pairp(tail(wt2)) && pairp(tail(tail(wt2)))) {
        head(tail(tail(wt2)))
    } else {
        None
    };
    let wt5 = if (pairp(wt2) && pairp(tail(wt2)) && pairp(tail(tail(wt2)))) {
        tail(tail(tail(wt2)))
    } else {
        None
    };
    let ptw_facts = (if pairp(wt5) { head(wt5) } else { None });
    let m0 = xa_cmod_upd(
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
        None,
        _dbg,
        xa_dws_dbg_worker(xa_cmod_xcmdbg(cmodw), base_id)
    );
    let bclo_tbl = (if al_truthy(&(init_jit_p)) { HashMap::new() } else { (if (!hoist_bclo.is_none()) { hoist_bclo } else { xa_air_rt_bclo_table() }) });
    let target = (if hoist_tgt.is_none() { xa_air_ra_target_x64() } else { hoist_tgt });
    let pctx = (if prof.is_none() { None } else { cons(xa_cmod_xcmfuns(m0), top_fn) });
    let res = xa_air_m4b_par_fused_chunk_loop_ex(
        chunk_hfuncs,
        data_kinds,
        fn_lbl_map,
        data_map,
        bclo_tbl,
        m0,
        xa_stream_new(0, None),
        None,
        target,
        init_jit_p,
        HashMap::new(),
        None,
        HashMap::new(),
        None,
        pctx,
        kd_ctx,
        ptw_facts
    );
    let mf = nth(0, res);
    let csst = nth(1, res);
    let sdefs = nth(2, res);
    let jit0 = nth(3, res);
    let bseen0 = nth(4, res);
    let bacc0 = nth(5, res);
    let rt_refs = nth(6, res);
    let mfd = xa_cmod_xcmdata(mf);
    let mfq = xa_cmod_xcmquos(mf);
    let b2 = if (al_truthy(&(jit0)) || mfd.is_none()) {
        cons(bseen0, bacc0)
    } else {
        xa_air_rt_scan_sexp_bclos(mfd, bclo_tbl, bseen0, bacc0)
    };
    let b3 = if (al_truthy(&(jit0)) || mfq.is_none()) {
        b2
    } else {
        xa_air_rt_scan_sexp_bclos(mfq, bclo_tbl, head(b2), tail(b2))
    };
    let bclos = (if al_truthy(&(jit0)) { None } else { reverse(tail(b3)) });
    let jit_f = (if al_truthy(&(jit0)) { jit0 } else { xa_air_m4b_any_full_runtime_ref_p(bclos) });
    let cpos0 = head(csst);
    let cpad = xa_align16_pad(cpos0);
    let cpos = al_wrap((cpos0 + cpad));
    let cacc = xa_push_nops(cpad, nth(2, csst));
    let packed = xa_par_pack_cacc(cacc, 0, None, None);
    let pchunk = vec![
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        sdefs,
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        mfq,
        mfd,
        xa_cmod_xcmdbg(mf)
    ];
    vec![pchunk, jit_f, bclos, (if al_truthy(&(jit_f)) { None } else { rt_refs })]
}

/// Single-worker full-JIT RT compiler running inside the unified `pmap-vec` wave: loads raw RT forms, pre-interns
/// RT data, parses the template table, links all routines (with live fallback), packs bytes, and builds JIT sym candidates.
pub fn xa_comp_rt_par_full_worker(task: Val) -> Val {
    let base_id = nth(0, task);
    let mod1b = nth(1, task);
    let rt_fast = xa_comp_rt_full_fast();
    let rt_data = nth(0, rt_fast);
    let rt_rforms = nth(1, rt_fast);
    let rt_fn_lbl_map = nth(3, rt_fast);
    let m0a = xa_cmod_upd(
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
    let m0 = xa_air_preintern_data_loop(rt_data, m0a);
    let tmpl = xa_comp_tmpl_index(xa_air_m4b_tmpl_texts());
    let starts = xa_comp_rt_tmpl_starts(rt_rforms, tmpl, m0, None);
    let res = if (!starts.is_none()) {
        xa_comp_rt_tmpl_chunk_loop(starts, xa_cmod_xcmid(m0), m0, 0, None, None, None, None, tmpl)
    } else {
        {
            let full_forms = xa_air_rt_full_merged_forms();
            let sigs = xa_air_rt_scan_mod_sigs(full_forms, xa_air_rt_default_sigs());
            let full_lbl_map = xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(full_forms, HashMap::new()));
            let rt_dm = xa_be_x64_build_data_map_loop(rt_data, HashMap::new());
            let target = xa_air_ra_target_x64();
            xa_air_par_rt_lower_compile_loop(
                rt_rforms,
                "x86-64",
                sigs,
                None,
                full_lbl_map,
                rt_dm,
                m0,
                xa_stream_new(0, None),
                None,
                target,
                None,
                tmpl
            )
        }
    };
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
        xa_air_rt_jit_syms_x64(rt_fn_lbl_map, xa_be_x64_fpx_user_table())
    ]
}

/// Unified single-wave worker dispatching user def chunks, user AIR-H chunks, the full RT worker, and a deferred
/// frontend type check (`tychk`, see `xa-air-run-deferred-chk`) in one `pmap-vec`.
pub fn xa_air_m4b_unified_worker(task: Val) -> Val {
    let tag = head(task);
    if al_eq(tag, sym("tychk")) {
        xa_air_run_deferred_chk(tail(task))
    } else if al_eq(tag, sym("rt-full")) {
        xa_comp_rt_par_full_worker(tail(task))
    } else if al_eq(tag, sym("rt")) {
        xa_comp_rt_par_tmpl_chunk(tail(task))
    } else if al_eq(tag, sym("hfn")) {
        head(xa_air_m4b_par_fused_hfunc_chunk(tail(task)))
    } else {
        head(xa_air_m4b_par_fused_chunk(tail(task)))
    }
}

/// Pack LPT def chunks into a list of `xa-air-m4b-par-fused-chunk` tasks (tagged with `tag` when non-nil).
pub fn xa_air_m4b_mk_def_tasks(chunks: Val, k: Val, id0: Val, cmodw: Val, fn_sigs: Val, fn_lbl_map0: Val, top_fn: Val, wopts: Val, tag: Val, acc: Val) -> Val {
    if chunks.is_none() {
        reverse(acc)
    } else {
        let raw = vec![
            k,
            (id0 + ((k + 1) * 10000000)),
            ((k + 1) * 1000000),
            head(chunks),
            cmodw,
            fn_sigs,
            fn_lbl_map0,
            top_fn,
            wopts
        ];
        let item = (if tag.is_none() { raw } else { cons(tag, raw) });
        xa_air_m4b_mk_def_tasks(tail(chunks), al_wrap((k + 1)), id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts, tag, cons(item, acc))
    }
}

/// Pack LPT AIR-H function chunks into a list of `xa-air-m4b-par-fused-hfunc-chunk` tasks (tagged with `tag` when non-nil).
pub fn xa_air_m4b_mk_hfn_tasks(chunks: Val, k: Val, id0: Val, cmodw: Val, data_kinds: Val, fn_lbl_map: Val, data_map: Val, top_fn: Val, wopts: Val, tag: Val, acc: Val) -> Val {
    if chunks.is_none() {
        reverse(acc)
    } else {
        let raw = vec![
            (id0 + ((k + 1) * 10000000)),
            head(chunks),
            cmodw,
            data_kinds,
            fn_lbl_map,
            data_map,
            top_fn,
            wopts
        ];
        let item = (if tag.is_none() { raw } else { cons(tag, raw) });
        xa_air_m4b_mk_hfn_tasks(tail(chunks), al_wrap((k + 1)), id0, cmodw, data_kinds, fn_lbl_map, data_map, top_fn, wopts, tag, cons(item, acc))
    }
}

/// `pmap-vec` worker for a non-JIT fused wave: `(tychk . chk)` runs a deferred type check, `(rtprep . task)` the runtime
/// preparation (`xa-air-m4b-rt-prep`), and `(hfn . task)` and `(def . task)` return the complete fused AIR-H / def chunk
/// results.
pub fn xa_air_m4b_chk_wave_worker(task: Val) -> Val {
    let tag = head(task);
    if al_eq(tag, sym("tychk")) {
        xa_air_run_deferred_chk(tail(task))
    } else if al_eq(tag, sym("rtprep")) {
        xa_air_m4b_rt_prep(tail(task))
    } else if al_eq(tag, sym("hfn")) {
        xa_air_m4b_par_fused_hfunc_chunk(tail(task))
    } else {
        xa_air_m4b_par_fused_chunk(tail(task))
    }
}

/// Runtime work a shaken static M4b compile needs from no user runtime reference, run as one more task of the fused user
/// wave (a worker that finished its chunks takes it while the slowest chunk finishes) instead of on the critical path
/// after the wave: the trampoline stream at the static code offset, the parsed non-PAL portable data records with their
/// builtin closures, the builtin closures of a module's data and quotes and of AIR data, the template index and the
/// template reachability closure of the roots every static ELF keeps (nil without complete templates). Transferring
/// them back costs the main thread far less than building them. `task` is (cmodp-or-nil ir-data-or-nil cli-main-p o2-p).
/// Returns #(trampoline-sst data-items cmod-bclos data-bclos visited index cli-main-p compact-p).
pub fn xa_air_m4b_rt_prep(task: Val) -> Val {
    xa_air_m4b_rt_prep_index(task, xa_comp_tmpl_index(xa_air_m4b_tmpl_texts()))
}

/// `xa-air-m4b-rt-prep` over a given template index (the template generator checks freshly built tables with it).
pub fn xa_air_m4b_rt_prep_index(task: Val, index: Val) -> Val {
    let cmodp = nth(0, task);
    let md = nth(1, task);
    let cli_main_p = nth(2, task);
    let bclo_tbl = xa_air_rt_bclo_table();
    let pal = xa_air_rt_pal_data();
    let compact_p = true;
    let prep_alts = cons(cons("rt_sb_unlock_locks", "rt_sb_unlock_locks_nopar"), xa_air_rt_standalone_jit_alts());
    let li = xa_air_m4b_tmpl_standalone_link_info_alts(index, prep_alts);
    vec![
        xa_stream_add_ir(
            xa_air_m4b_trampoline_ir_opts(cli_main_p),
            4194304,
            xa_stream_new(xa_elf_code_off(), None)
        ),
        xa_air_rt_static_data_items(
            xa_air_rt_full_data_forms_pal(pal),
            xa_air_m4b_static_pal_labels(pal),
            bclo_tbl,
            None
        ),
        (if cmodp.is_none() { None } else { xa_air_rt_collect_bclo_refs(None, cmodp) }),
        if md.is_none() {
            None
        } else {
            reverse(tail(xa_air_rt_scan_sexp_bclos(md, bclo_tbl, HashMap::new(), None)))
        },
        if li.is_none() {
            None
        } else {
            xa_air_m4b_tmpl_reach(
                xa_air_m4b_tmpl_err_roots(
                    head(li),
                    xa_rev_prepend(xa_air_rt_shake_core_roots(), xa_air_m4b_static_rt_roots())
                ),
                HashMap::new(),
                nth(2, li),
                head(tail(li)),
                bclo_tbl,
                index
            )
        },
        index,
        cli_main_p,
        compact_p
    ]
}

/// The PAL-only data labels a static x86-64 ELF drops unconditionally (keeping `rt_d_ffi_*` gated by `rt_ffi_trap_msg`).
pub fn xa_air_m4b_static_pal_labels(pal: Val) -> Val {
    if al_truthy(&(xa_air_rt_static_target_p("x86-64"))) {
        xa_air_rt_pal_nonffi_label_set(pal, HashMap::new())
    } else {
        HashMap::new()
    }
}

/// Collect `v[i..k)` into a fresh vector, walking `k` down (used to drop the deferred-check slot from wave results).
pub fn xa_air_vec_from_loop(v: Val, i: Val, k: Val, acc: Val) -> Val {
    if (k <= i) {
        xa_air_list_to_vec(acc)
    } else {
        xa_air_vec_from_loop(v, i, al_wrap((k - 1)), cons(al_at(v, al_wrap((k - 1))), acc))
    }
}

/// Scan a `cmod`'s data and quote lists for builtin-closure references using a pre-built `bclo-tbl`.
// local
fn xa_air_m4b_cmod_bclos_tbl(cmod: Val, bclo_tbl: Val) -> Val {
    let d = xa_cmod_xcmdata(cmod);
    let q = xa_cmod_xcmquos(cmod);
    if (d.is_none() && q.is_none()) {
        None
    } else {
        let r0 = if d.is_none() {
            cons(HashMap::new(), None)
        } else {
            xa_air_rt_scan_sexp_bclos(d, bclo_tbl, HashMap::new(), None)
        };
        let r1 = (if q.is_none() { r0 } else { xa_air_rt_scan_sexp_bclos(q, bclo_tbl, head(r0), tail(r0)) });
        reverse(tail(r1))
    }
}

/// Results of a fused wave `tasks` (`hfn` or `def` chunk tasks) plus optional runtime preparation task `prep`
/// and deferred type check `chk`. When `prep` is nil, no heavy runtime index or data graph crosses the worker
/// transfer buffer (`rt_w2p_xfer_pack_opt`), and an unchecked wave dispatches `pmap-vec` directly without tagging.
/// Returns (chunk-results . preparation).
pub fn xa_air_m4b_pmap_fused(tasks: Val, tag: Val, chk: Val, prep: Val) -> Val {
    let n = tasks.len();
    if (prep.is_none() && chk.is_none()) {
        cons(
            pmap_vec(
                if al_eq(tag, sym("hfn")) {
                    xa_air_m4b_par_fused_hfunc_chunk
                } else {
                    xa_air_m4b_par_fused_chunk
                },
                tasks
            ),
            None
        )
    } else if prep.is_none() {
        let rv = pmap_vec(
            xa_air_m4b_chk_wave_worker,
            xa_air_list_to_vec(xa_air_m4b_tag_tasks_loop(tasks, tag, al_wrap((n - 1)), vec![cons(sym("tychk"), chk)]))
        );
        cons(xa_air_vec_from_loop(rv, 0, n, None), None)
    } else {
        let tail_2 = cons(cons(sym("rtprep"), prep), (if chk.is_none() { None } else { vec![cons(sym("tychk"), chk)] }));
        let rv = pmap_vec(
            xa_air_m4b_chk_wave_worker,
            xa_air_list_to_vec(xa_air_m4b_tag_tasks_loop(tasks, tag, al_wrap((n - 1)), tail_2))
        );
        cons(xa_air_vec_from_loop(rv, 0, n, None), al_at(rv, n))
    }
}

/// Tag every task of `tasks[0..i]` with `tag`, preserving order.
pub fn xa_air_m4b_tag_tasks_loop(tasks: Val, tag: Val, i: Val, acc: Val) -> Val {
    if (i < 0) {
        acc
    } else {
        xa_air_m4b_tag_tasks_loop(tasks, tag, al_wrap((i - 1)), cons(cons(tag, al_at(tasks, i)), acc))
    }
}

/// Execute User chunks, optional Top chunk, and the single full RT worker in ONE `pmap-vec` wave for full-JIT builds,
/// hiding all RT loading, template indexing, and linking completely behind user codegen, then emit the deterministic ELF64.
/// A pending deferred type check `chk` rides the same wave as its last task (see `xa-air-m4b-pmap-fused`).
pub fn xa_air_m4b_finish_unified_jit(cmodp: Val, top_fn: Val, user_tasks: Val, top_task: Val, k_user: Val, id_base: Val, chk: Val) -> Val {
    let has_top = (!top_task.is_none());
    let rt_off = (if al_truthy(&(has_top)) { al_wrap((k_user + 1)) } else { k_user });
    let cmodw_rt = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp));
    let id_rt = (id_base + ((rt_off + 3) * 10000000));
    let rt_task = cons(sym("rt-full"), vec![id_rt, cmodw_rt]);
    let tail_tasks = (if al_truthy(&(has_top)) { vec![top_task, rt_task] } else { vec![rt_task] });
    let all_list = xa_append_fast(user_tasks, tail_tasks);
    let res_vec = if chk.is_none() {
        pmap_vec(xa_air_m4b_unified_worker, xa_air_list_to_vec(all_list))
    } else {
        {
            let rv = pmap_vec(
                xa_air_m4b_unified_worker,
                xa_air_list_to_vec(xa_append_fast(all_list, vec![cons(sym("tychk"), chk)]))
            );
            xa_air_vec_from_loop(rv, 0, al_wrap((rv.len() - 1)), None)
        }
    };
    let jit_note_p = xa_air_m4b_jit_note_p(true, cmodp);
    let sst0 = xa_stream_new(
        (if al_truthy(&(jit_note_p)) { xa_elf_air_jit_code_off() } else { xa_elf_code_off() }),
        None
    );
    let sst1a = xa_stream_add_ir(xa_air_m4b_trampoline_ir(), 4194304, sst0);
    let sst1 = xa_stream_add_ir(xa_air_m4b_jit_compat_ir(), 4194304, sst1a);
    let rpos0 = head(sst1);
    let rpad0 = xa_align16_pad(rpos0);
    let rpr = xa_par_merge_chunks_range(
        res_vec,
        rt_off,
        al_wrap((rt_off + 1)),
        cmodp,
        4194304,
        al_wrap((rpos0 + rpad0)),
        nth(1, sst1),
        xa_push_nops(rpad0, nth(2, sst1)),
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
    let cmod0d = head(rpr);
    let sst2 = tail(rpr);
    let rt_jit_cands = nth(11, al_at(res_vec, rt_off));
    let bclo_refs = map_keys(xa_air_rt_bclo_table());
    let rt_data0 = xa_air_m4b_rt_data_opts(bclo_refs, None);
    let def_lbls = xa_air_m4b_collect_data_lbls(rt_data0, xa_lbl_put("xa_bss_base", true, nth(1, sst2)));
    let jit_syms = xa_air_rt_filter_defined_syms(rt_jit_cands, def_lbls, None);
    let upos0 = head(sst2);
    let upad0 = xa_align16_pad(upos0);
    let fpr = xa_par_merge_chunks_range(
        res_vec,
        0,
        k_user,
        cmod0d,
        4194304,
        al_wrap((upos0 + upad0)),
        nth(1, sst2),
        xa_push_nops(upad0, nth(2, sst2)),
        xa_cmod_xcmcold(cmod0d),
        xa_cmod_xcmsyms(cmod0d),
        xa_cmod_xcmsymord(cmod0d),
        xa_cmod_xcmstrs(cmod0d),
        xa_cmod_xcmstrord(cmod0d),
        xa_cmod_xcmbigs(cmod0d),
        xa_cmod_xcmbigord(cmod0d),
        xa_cmod_xcmquos(cmod0d),
        xa_cmod_xcmdata(cmod0d),
        true
    );
    let top_cres = (if al_truthy(&(has_top)) { al_at(res_vec, k_user) } else { None });
    let cmod1a = xa_cmod_upd(head(fpr), _code, None);
    let cmod1b = (if top_cres.is_none() { cmod1a } else { xa_air_merge_chunk_cmod(top_cres, cmod1a) });
    let cmod1 = xa_cmod_upd(cmod1b, _id, (id_base + ((rt_off + 5) * 10000000)));
    let sst3 = tail(fpr);
    let iq = xa_air_m4b_compile_init_program_qs(cmod1, top_fn, sst3);
    let ipr = head(iq);
    let modf = head(ipr);
    let sstf0 = tail(ipr);
    let sstf = (if top_cres.is_none() { sstf0 } else { xa_air_append_chunk_code(top_cres, 4194304, sstf0) });
    let rtdata = xa_air_m4b_rt_data_opts(bclo_refs, jit_syms);
    let udata = xa_air_m4b_user_data_qs(modf, tail(iq));
    xa_dwarf_finish_elf(
        modf,
        sstf,
        rtdata,
        udata,
        (if al_truthy(&(jit_note_p)) { concat("M4B_X64_", "JIT_V01") } else { None })
    )
}

/// Compile already-lowered AIR-H functions in a parallel fused pipeline (LPT chunks + single-wave RT overlap when JIT),
/// running a pending deferred type check `chk` inside the codegen wave.
pub fn xa_air_m4b_finish_hmod_par(cmod0: Val, top_fn: Val, prof: Val, hfuncs: Val, mod_data: Val, chk: Val) -> Val {
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let dk0 = xa_air_h2l_build_data_kinds(mod_data, HashMap::new());
    let hfuncs0 = if (al_truthy(&(xa_air_m4b_rmv_any_p(hfuncs))) && (!al_truthy(&(xa_air_m4b_any_raw_mv_p(hfuncs))))) {
        xa_air_w13b_promote_mod(hfuncs, dk0)
    } else {
        hfuncs
    };
    let wcr = xa_air_wproof_certify_fns_opt(hfuncs0, dk0);
    let data_kinds = tail(wcr);
    let kd_ctx = xa_air_opt_kd_collect_seeds(head(wcr), mod_data);
    let ptw = if (al_truthy(&(xa_cmod_o2_p(cmod0))) && prof.is_none()) {
        xa_air_pwf_ptw_par_prep(head(wcr), data_kinds, mod_data, fn_lbl_map0)
    } else {
        vec![head(wcr), None, None]
    };
    let reg_fns = (if (nth(2, ptw)).is_none() { hfuncs0 } else { xa_append_fast(hfuncs0, nth(2, ptw)) });
    let fn_lbl_map1 = xa_air_reg_lifted_lams_loop(reg_fns, fn_lbl_map0, 0);
    let cmod0b = xa_air_emit_lam_clos(reg_fns, fn_lbl_map1, top_fn, cmod0);
    let fn_lbl_map = xa_be_x64_fpx_label_map(fn_lbl_map1);
    let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
    let cmodp = xa_air_preintern_data_loop(mod_data, cmod0b);
    let f_sp = xa_air_split_top_fn(nth(0, ptw), top_fn, xa_cmod_xcmfuns(cmodp), None, None);
    let l_sp = if (nth(1, ptw)).is_none() {
        cons(None, None)
    } else {
        xa_air_split_top_fn(nth(1, ptw), top_fn, xa_cmod_xcmfuns(cmodp), None, None)
    };
    let u_hfns = if head(l_sp).is_none() {
        head(f_sp)
    } else {
        xa_append_fast(head(f_sp), xa_air_pwf_ptw_tag(head(l_sp), None))
    };
    let top_hfns = if tail(l_sp).is_none() {
        tail(f_sp)
    } else {
        xa_append_fast(tail(f_sp), xa_air_pwf_ptw_tag(tail(l_sp), None))
    };
    let hjit = xa_air_m4b_hfuncs_jit_p(hfuncs0);
    let bclo_tbl = (if al_truthy(&(hjit)) { None } else { xa_air_rt_bclo_table() });
    let cmod_bclos0 = (if al_truthy(&(hjit)) { None } else { xa_air_m4b_cmod_bclos_tbl(cmodp, bclo_tbl) });
    let pre_jit_p = (if al_truthy(&(hjit)) { hjit } else { xa_air_m4b_any_full_runtime_ref_p(cmod_bclos0) });
    let cmodw = xa_air_m4b_worker_cmod(cmodp, prof);
    let id0 = xa_cmod_xcmid(cmodp);
    let n_u = xa_list_len(u_hfns);
    let nchunks = xa_air_choose_nchunks(n_u, pre_jit_p);
    let u_weighted = if al_truthy(&(xa_sb_has_p(xa_air_wproof_tbl_key(), data_kinds))) {
        xa_air_weight_hfns_loop(u_hfns, None)
    } else {
        xa_air_weight_hfns_orig_loop(u_hfns, xa_air_hfn_weight_map(hfuncs0, HashMap::new()), None)
    };
    let u_chunks = xa_air_lpt_partition(u_weighted, nchunks);
    let k_user = xa_list_len(u_chunks);
    let target = xa_air_ra_target_x64();
    let ptw_facts = if head(l_sp).is_none() {
        None
    } else {
        cons(xa_be_x64_compute_nogc_fns(head(l_sp)), xa_be_x64_compute_nhr_fns(head(l_sp)))
    };
    let wopts = vec![pre_jit_p, prof, bclo_tbl, target, kd_ctx, ptw_facts];
    if al_truthy(&(pre_jit_p)) {
        let u_tasks = xa_air_m4b_mk_hfn_tasks(u_chunks, 0, id0, cmodw, data_kinds, fn_lbl_map, data_map, top_fn, wopts, sym("hfn"), None);
        let top_task = if top_hfns.is_none() {
            None
        } else {
            cons(
                sym("hfn"),
                vec![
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
        };
        xa_air_m4b_finish_unified_jit(cmodp, top_fn, u_tasks, top_task, k_user, id0, chk)
    } else {
        let u_tasks = xa_air_m4b_mk_hfn_tasks(u_chunks, 0, id0, cmodw, data_kinds, fn_lbl_map, data_map, top_fn, wopts, None, None);
        let has_top = (!top_hfns.is_none());
        let all_tasks = xa_air_list_to_vec(
            if al_truthy(&(has_top)) {
                xa_append_fast(
                    u_tasks,
                    vec![
                        vec![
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
            } else {
                u_tasks
            }
        );
        let wave = xa_air_m4b_pmap_fused(all_tasks, sym("hfn"), chk, None);
        let raw_vec = head(wave);
        let top_raw = (if al_truthy(&(has_top)) { al_at(raw_vec, k_user) } else { None });
        let unp0 = xa_air_m4b_unpack_fused_loop(raw_vec, 0, k_user, None, pre_jit_p, HashMap::new(), None, HashMap::new(), None, 0);
        let unp = if top_raw.is_none() {
            unp0
        } else {
            {
                let t_unp = xa_air_m4b_unpack_fused_loop(vec![top_raw], 0, 1, None, nth(1, unp0), HashMap::new(), None, HashMap::new(), None, nth(4, unp0));
                let tj = nth(1, t_unp);
                let tb = (if al_truthy(&(tj)) { None } else { xa_air_m4b_merge_bclos(nth(2, t_unp), nth(2, unp0)) });
                let tr = (if al_truthy(&(tj)) { None } else { xa_append_fast(nth(3, t_unp), nth(3, unp0)) });
                vec![nth(0, unp0), tj, tb, tr, nth(4, t_unp)]
            }
        };
        let user_res_vec = nth(0, unp);
        let top_cres = (if top_raw.is_none() { None } else { nth(0, top_raw) });
        let jit_chunks = nth(1, unp);
        let chunk_bclos = nth(2, unp);
        let u_refs = nth(3, unp);
        let qs_roots = xa_air_m4b_qs_roots(nth(4, unp));
        let md_bclos = if (al_truthy(&(jit_chunks)) || mod_data.is_none()) {
            None
        } else {
            reverse(tail(xa_air_rt_scan_sexp_bclos(mod_data, bclo_tbl, HashMap::new(), None)))
        };
        let cmod_bclos = (if al_truthy(&(jit_chunks)) { None } else { cmod_bclos0 });
        let bclo_refs0 = if al_truthy(&(jit_chunks)) {
            None
        } else {
            xa_air_m4b_merge_bclos(chunk_bclos, xa_air_m4b_merge_bclos(md_bclos, cmod_bclos))
        };
        let uses_jit_p = if al_truthy(&(jit_chunks)) {
            jit_chunks
        } else {
            xa_air_m4b_any_full_runtime_ref_p(bclo_refs0)
        };
        let jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmodp);
        let cmod_rt0 = xa_cmod_upd(cmodp, _id, (id0 + ((k_user + 3) * 10000000)));
        let s2 = xa_air_m4b_stage2_rt_prep_tbl(u_refs, cmod_rt0, uses_jit_p, bclo_refs0, qs_roots, jit_note_p, None, true, bclo_tbl);
        let cmod0d = nth(0, s2);
        let sst2 = nth(1, s2);
        let bclo_refs = nth(2, s2);
        let jit_syms = nth(3, s2);
        let pos0 = head(sst2);
        let pad0 = xa_align16_pad(pos0);
        let pos0a = al_wrap((pos0 + pad0));
        let acc0a = xa_push_nops(pad0, nth(2, sst2));
        let fpr = xa_par_merge_chunks_opts(
            user_res_vec,
            0,
            cmod0d,
            4194304,
            pos0a,
            nth(1, sst2),
            acc0a,
            xa_cmod_xcmcold(cmod0d),
            xa_cmod_xcmsyms(cmod0d),
            xa_cmod_xcmsymord(cmod0d),
            xa_cmod_xcmstrs(cmod0d),
            xa_cmod_xcmstrord(cmod0d),
            xa_cmod_xcmbigs(cmod0d),
            xa_cmod_xcmbigord(cmod0d),
            xa_cmod_xcmquos(cmod0d),
            xa_cmod_xcmdata(cmod0d),
            true
        );
        let cmod1a = xa_cmod_upd(head(fpr), _code, None);
        let cmod1 = (if top_cres.is_none() { cmod1a } else { xa_air_merge_chunk_cmod(top_cres, cmod1a) });
        let sst3 = tail(fpr);
        let iq = xa_air_m4b_compile_init_program_qs(cmod1, top_fn, sst3);
        let ipr = head(iq);
        let modf = head(ipr);
        let sstf0 = tail(ipr);
        let sstf = (if top_cres.is_none() { sstf0 } else { xa_air_append_chunk_code(top_cres, 4194304, sstf0) });
        let bclo_refs_f = if al_truthy(&(uses_jit_p)) {
            bclo_refs
        } else {
            xa_air_m4b_merge_bclos(bclo_refs, xa_air_m4b_cmod_bclos_tbl(modf, bclo_tbl))
        };
        let udata = xa_air_m4b_user_data_qs(modf, tail(iq));
        let rtdata = xa_air_m4b_rt_data_for_live_tbl(bclo_refs_f, jit_syms, uses_jit_p, sstf, udata, bclo_tbl);
        xa_dwarf_finish_elf(
            modf,
            sstf,
            rtdata,
            udata,
            (if al_truthy(&(jit_note_p)) { concat("M4B_X64_", "JIT_V01") } else { None })
        )
    }
}

/// The candidates of `cands` the private screen picked (plan count >= 1).
// local
fn xa_air_m4b_inline_private_cands(names: Val, cands: Val, plan: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else if (plan.get(head(names)) > 0) {
        xa_air_m4b_inline_private_cands(tail(names), cands, plan, map_put(acc, head(names), cands.get(head(names))))
    } else {
        xa_air_m4b_inline_private_cands(tail(names), cands, plan, acc)
    }
}

/// The private names (plan entry >= 0) among `names`: only those may be dropped once nothing references them.
// local
fn xa_air_m4b_inline_shakeable(names: Val, plan: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else if (plan.get(head(names)) >= 0) {
        xa_air_m4b_inline_shakeable(tail(names), plan, map_put(acc, head(names), true))
    } else {
        xa_air_m4b_inline_shakeable(tail(names), plan, acc)
    }
}

/// True when a block of `bs` from `i` on is a loop header.
// local
fn xa_air_m4b_blks_loop_p(bs: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(bs, i)), "loop-header"))) {
        true
    } else {
        xa_air_m4b_blks_loop_p(bs, al_wrap((i + 1)), n)
    }
}

/// AIR-H instruction count of `fn`, the thin budget's size measure (blocks cost nothing there: the straight-line blocks
/// an inlined site leaves behind are merged or fall through after legalization).
// local
fn xa_air_m4b_fn_insts(fn_: Val) -> Val {
    let bs = xa_air_fn_blocks(fn_);
    xa_air_opt_h_inline_count_insts_blks(bs, 0, bs.len(), 0)
}

/// Summed AIR-H instruction count of `fns`.
// local
fn xa_air_m4b_fns_insts(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        xa_air_m4b_fns_insts(tail(fns), al_wrap((acc + xa_air_m4b_fn_insts(head(fns)))))
    }
}

/// One thin pass over `fns`: rewrite each function whose loop-carrying status equals `loops` with the thin callees `tc`,
/// keeping a rewrite only while the summed instruction growth fits `room`. Returns `(fns room changed)`.
// local
fn xa_air_m4b_thin_pass(fns: Val, tc: Val, thin: Val, loops: Val, room: Val, changed: Val, acc: Val) -> Val {
    if fns.is_none() {
        vec![reverse(acc), room, changed]
    } else {
        let fn_ = head(fns);
        let bs = xa_air_fn_blocks(fn_);
        let take = ((room > 0) && al_eq(loops, xa_air_m4b_blks_loop_p(bs, 0, bs.len())));
        let nf = if al_truthy(&(take)) {
            head(xa_air_m4b_inline_air_fns(vec![fn_], tc, thin, None))
        } else {
            fn_
        };
        let d = (if al_eq(nf, fn_) { 0 } else { al_wrap((xa_air_m4b_fn_insts(nf) - xa_air_m4b_fn_insts(fn_))) });
        let ok = ((!(al_eq(nf, fn_))) && (d <= room));
        xa_air_m4b_thin_pass(tail(fns), tc, thin, loops, (if al_truthy(&(ok)) { al_wrap((room - d)) } else { room }), (if al_truthy(&(changed)) { changed } else { ok }), cons((if al_truthy(&(ok)) { nf } else { fn_ }), acc))
    }
}

/// Thin phase: inline the thin callees `tc` (thin set `thin`) outside cold blocks, loop-carrying functions first, while the
/// summed AIR-H instruction growth stays within 6% of the module's instructions plus the runtime estimate (thin sites
/// mostly fold away: each replaces a call, and with it the boxes of its `f64` arguments and result). Returns the
/// rewritten functions, or nil when nothing changed.
// local
fn xa_air_m4b_inline_thin_phase(fns: Val, tc: Val, thin: Val, rt_est: Val) -> Val {
    if (tc.len() == 0) {
        None
    } else {
        let room = al_wrap(al_div(al_wrap((6 * al_wrap((xa_air_m4b_fns_insts(fns, 0) + rt_est)))), 100));
        let p1 = xa_air_m4b_thin_pass(fns, tc, thin, true, room, None, None);
        let p2 = xa_air_m4b_thin_pass(nth(0, p1), tc, thin, None, nth(1, p1), nth(2, p1), None);
        if al_truthy(&(nth(2, p2))) {
            nth(0, p2)
        } else {
            None
        }
    }
}

/// Rewrite `fns` with the private candidates `pc` (at most 3 sites per caller), drop the names of `shk` left
/// unreferenced and run the generic AIR-H inliner. Returns `(cmod . fns)`.
// local
fn xa_air_m4b_inline_apply(cmod: Val, fns: Val, pc: Val, shk: Val, kinds: Val) -> Val {
    let rw = (if (pc.len() == 0) { fns } else { xa_air_m4b_inline_air_fns(fns, pc, HashMap::new(), None) });
    let shaken = xa_air_m4b_inline_shake_fns(
        rw,
        shk,
        xa_air_m4b_inline_live_fns(rw, shk, HashMap::new()),
        HashMap::new(),
        None
    );
    cons(
        xa_cmod_upd(cmod, _funord, xa_air_m4b_inline_keep_ord(xa_cmod_xcmfunord(cmod), tail(shaken), None)),
        xa_air_opt_h_inline_m4b_fns(head(shaken), kinds)
    )
}

/// Inline the candidates of `ct` `(cands . thin)` into `fns`: the budgeted thin phase first, then the private picks at
/// their remaining sites under the original 1% guard measured from the thin result, so thin inlining never costs the
/// private picks their place; private names left unreferenced are dropped. Returns `(cmod . fns)`.
// local
fn xa_air_m4b_inline_phases(cmod: Val, fns: Val, ct: Val, plan: Val, kinds: Val) -> Val {
    let cands = head(ct);
    let thin = tail(ct);
    let rt_est = (if al_truthy(&(xa_air_m4b_hfuncs_jit_p(fns))) { 18000 } else { 6000 });
    let fns_t = xa_air_m4b_inline_thin_phase(fns, xa_air_m4b_inline_sub_map(map_keys(cands), cands, thin, HashMap::new()), thin, rt_est);
    let thin_ok = (!fns_t.is_none());
    let fns1 = (if al_truthy(&(thin_ok)) { fns_t } else { fns });
    let pc = xa_air_m4b_inline_private_cands(map_keys(cands), cands, plan, HashMap::new());
    let tshk = if al_truthy(&(thin_ok)) {
        xa_air_m4b_inline_shakeable(map_keys(thin), plan, HashMap::new())
    } else {
        HashMap::new()
    };
    let shk = xa_air_m4b_inline_shakeable(map_keys(pc), plan, tshk);
    let base = xa_air_m4b_count_fns_insts(fns1, 0);
    let r = (if (pc.len() == 0) { None } else { xa_air_m4b_inline_apply(cmod, fns1, pc, shk, kinds) });
    let delta = (if r.is_none() { 0 } else { al_wrap((xa_air_m4b_count_fns_insts(tail(r), 0) - base)) });
    if ((!r.is_none()) && ((delta <= 0) || ((delta * 100) <= al_wrap((base + rt_est))))) {
        r
    } else if al_truthy(&(thin_ok)) {
        xa_air_m4b_inline_apply(cmod, fns_t, HashMap::new(), tshk, kinds)
    } else {
        cons(cmod, xa_air_opt_h_inline_m4b_fns(fns, kinds))
    }
}

/// Single-pass `-O2` inlining driver: lowers once, applies AIR-H private inlining + 1% AIR-H size guard, and compiles once
/// (a pending deferred type check `chk` rides the parallel codegen wave, else runs before sequential codegen).
pub fn xa_air_m4b_o2_inline_single_pass(cmod: Val, plan0: Val, chk: Val) -> Val {
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0);
    let pk = xa_air_m4b_o2_inline_pick(cmod, plan0, top_fn);
    let final_cmod = nth(0, pk);
    let final_fns = nth(1, pk);
    let data = nth(2, pk);
    if (xa_list_len(final_fns) >= 64) {
        xa_air_m4b_finish_hmod_par(final_cmod, top_fn, None, final_fns, data, chk)
    } else {
        let _c = xa_air_run_deferred_chk(chk);
        xa_air_m4b_finish_hmod(final_cmod, top_fn, None, None, true, xa_air_mk_mod("module", data, final_fns, vec!["target-independent"]))
    }
}

/// Lower once and apply the `-O2` inline plan, returning `(cmod fns data)`; shared by the stock and checked builds so
/// both inline identically. The plan gains the raw worker of each dual-entry candidate (xa-air-m4b-inline-plan-duals).
pub fn xa_air_m4b_o2_inline_pick(cmod: Val, plan0: Val, top_fn: Val) -> Val {
    let sr = xa_air_l_scan_cmod(cmod, top_fn, None);
    let sigs = (if al_truthy(&(xa_air_err_p(sr))) { panic!("{}", tail(sr)) } else { nth(0, tail(sr)) });
    let plan = xa_air_m4b_inline_plan_duals(map_keys(plan0), sigs, plan0);
    let defs = nth(1, tail(sr));
    let pure_clo = xa_air_l_cmod_pure_clo_p(cmod, true);
    let hd = xa_air_m4b_lower_defs_par(defs, sigs, top_fn, pure_clo);
    let fns = xa_air_l_tag_mod_locals(head(hd), cmod, top_fn, None);
    let data = tail(hd);
    let kinds = xa_air_opt_h_inline_build_data_kinds(data, HashMap::new());
    let ct = xa_air_m4b_inline_final_cands(
        xa_air_m4b_inline_air_candidates(
            fns,
            plan,
            sigs,
            kinds,
            xa_air_l_build_fn_map(fns, HashMap::new()),
            HashMap::new()
        ),
        plan
    );
    let picked = if (head(ct).len() == 0) {
        cons(cmod, xa_air_opt_h_inline_m4b_fns(fns, kinds))
    } else {
        xa_air_m4b_inline_phases(cmod, fns, ct, plan, kinds)
    };
    vec![head(picked), tail(picked), data]
}

/// Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
/// it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
/// Uses single-pass AIR-H inlining + parallel fused codegen at `-O2` when private inline candidates exist.
// !caps: (!jit !try)
pub fn xa_compile_air_m4b_cmod_elf(cmod: Val, prof: Val) -> Val {
    xa_compile_air_m4b_cmod_elf_chk(cmod, prof, None)
}

/// Single-pass `-O1` optimizer driver: lowers once, applies bounded tiny leaf `def-` inlining and closed-world in-place
/// `_rmv` unboxing + `raw-mv` promotion, and compiles once (parallel LPT codegen for >= 64 functions).
pub fn xa_air_m4b_o1_opt_single_pass(cmod: Val, plan0: Val, chk: Val) -> Val {
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0);
    let pk = xa_air_m4b_o1_opt_pick(cmod, plan0, top_fn);
    let final_cmod = nth(0, pk);
    let final_fns = nth(1, pk);
    let data = nth(2, pk);
    if (xa_list_len(final_fns) >= 64) {
        xa_air_m4b_finish_hmod_par(final_cmod, top_fn, None, final_fns, data, chk)
    } else {
        let _c = xa_air_run_deferred_chk(chk);
        xa_air_m4b_finish_hmod(final_cmod, top_fn, None, None, true, xa_air_mk_mod("module", data, final_fns, vec!["target-independent"]))
    }
}

/// Lower once and apply `-O1` strictly trap-free tiny leaf inlining (without shaking helpers or cloning generic local
/// wrappers) plus closed-world in-place `_rmv` `f64` slot unboxing and `raw-mv` promotion. Returns `(cmod fns data)`.
pub fn xa_air_m4b_o1_opt_pick(cmod: Val, plan0: Val, top_fn: Val) -> Val {
    let sr = xa_air_l_scan_cmod(cmod, top_fn, None);
    let sigs = (if al_truthy(&(xa_air_err_p(sr))) { panic!("{}", tail(sr)) } else { nth(0, tail(sr)) });
    let plan = if (plan0.len() == 0) {
        plan0
    } else {
        xa_air_m4b_inline_plan_duals(map_keys(plan0), sigs, plan0)
    };
    let defs = nth(1, tail(sr));
    let pure_clo = xa_air_l_cmod_pure_clo_p(cmod, true);
    let hd = xa_air_m4b_lower_defs_par(defs, sigs, top_fn, pure_clo);
    let fns0 = xa_air_l_tag_mod_locals(head(hd), cmod, top_fn, None);
    let data = tail(hd);
    let kinds = xa_air_opt_h_inline_build_data_kinds(data, HashMap::new());
    let cands0 = if (plan.len() == 0) {
        HashMap::new()
    } else {
        xa_air_m4b_inline_air_candidates(
            fns0,
            plan,
            sigs,
            kinds,
            xa_air_l_build_fn_map(fns0, HashMap::new()),
            HashMap::new()
        )
    };
    let cp = if (cands0.len() == 0) {
        cons(HashMap::new(), HashMap::new())
    } else {
        xa_air_m4b_o1_leaf_cands(map_keys(cands0), cands0, plan, HashMap::new(), HashMap::new())
    };
    let cands = head(cp);
    let micro = tail(cp);
    let fns1 = if (cands.len() == 0) {
        fns0
    } else {
        {
            let thin = xa_air_m4b_name_set(map_keys(cands), HashMap::new());
            let room = al_wrap(al_div(al_wrap((15 * al_wrap((xa_air_m4b_fns_insts(fns0, 0) + 200)))), 1000));
            let p1 = xa_air_m4b_thin_pass(fns0, cands, thin, true, room, None, None);
            let p2 = if (micro.len() == 0) {
                p1
            } else {
                xa_air_m4b_thin_pass(nth(0, p1), micro, xa_air_m4b_name_set(map_keys(micro), HashMap::new()), None, nth(1, p1), nth(2, p1), None)
            };
            if al_truthy(&(nth(2, p2))) {
                xa_air_m4b_f64_clean_changed(fns0, nth(0, p2), kinds, None)
            } else {
                fns0
            }
        }
    };
    let fns1b = if (xa_list_len(fns1) < 64) {
        xa_air_opt_h_inline_local_fns(fns1, map_put(kinds, sym("keep-frames"), true))
    } else {
        fns1
    };
    let fns2 = xa_air_ipa_plist_mod(xa_air_m4b_o1_unbox_rmv_fns(fns1b, kinds), kinds);
    vec![cmod, fns2, data]
}

/// `xa-compile-air-m4b-cmod-elf` with a pending deferred frontend type check `chk` (or `nil`), which runs as a task of
/// the parallel codegen wave, or before codegen on the sequential paths. A `--caps` build inlines like any other: the
/// frontend has already checked the whole program against its grant, and every inlinee is capability-free
/// (xa-air-m4b-inline-capfree-p); only the sandbox (whose step budget counts calls) keeps its calls.
// !caps: (!jit !try)
pub fn xa_compile_air_m4b_cmod_elf_chk(cmod: Val, prof: Val, chk: Val) -> Val {
    let o2 = xa_cmod_o2_p(cmod);
    let can_opt = (
        (!al_truthy(&(xa_cmod_sandbox_p(cmod)))) &&
        (!(al_truthy(&(xa_air_m4b_no_inline_p(cmod, prof)))))
    );
    let n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod)) + xa_list_len(xa_cmod_xcmtops(cmod))));
    let o1_small_p = if (!al_truthy(&(o2))) {
        if al_truthy(&(can_opt)) {
            ((n_f0 < 64) && (!al_truthy(&(xa_air_m4b_pre_jit_p(cmod)))))
        } else {
            None
        }
    } else {
        None
    };
    let plan = (if (al_truthy(&(o2)) && al_truthy(&(can_opt))) { xa_air_m4b_inline_plan(cmod) } else { (if al_truthy(&(o1_small_p)) { xa_air_m4b_o1_inline_plan(cmod) } else { HashMap::new() }) });
    if (al_truthy(&(o2)) && (plan.len() > 0)) {
        xa_air_m4b_o2_inline_single_pass(cmod, plan, chk)
    } else if (al_truthy(&(o1_small_p)) && ((plan.len() > 0) || al_truthy(&(xa_air_m4b_o1_has_rmv_p(cmod))))) {
        xa_air_m4b_o1_opt_single_pass(cmod, plan, chk)
    } else {
        xa_compile_air_m4b_cmod_elf_plan(cmod, prof, chk)
    }
}

/// Emit the M4b pipeline using LPT-balanced parallel fused chunks and single-wave RT overlap when JIT is detected; a
/// pending deferred type check `chk` rides the codegen wave, else runs before sequential codegen. Only the sandbox
/// selects the sequential uninlined path; a `--caps` grant changes no code generation.
// !caps: (!jit !try)
pub fn xa_compile_air_m4b_cmod_elf_plan(cmod0: Val, prof: Val, chk: Val) -> Val {
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))));
    let sb = xa_cmod_sandbox_p(cmod0);
    let no_inl = xa_air_m4b_no_inline_p(cmod0, prof);
    let inline_p = (if al_truthy(&(xa_cmod_o2_p(cmod0))) { (no_inl.is_none() && sb.is_none()) } else { None });
    let wp_p = if sb.is_none() {
        if (n_f0 >= 64) {
            al_or(
                xa_air_wproof_module_proposals_p(cmod0),
                || if al_truthy(&(xa_cmod_o2_p(cmod0))) {
                    if prof.is_none() {
                        (if (n_f0 <= 2048) { xa_air_pwf_utbl_pvec_p(xa_cmod_utbl(cmod0)) } else { None })
                    } else {
                        None
                    }
                } else {
                    None
                }
            )
        } else {
            None
        }
    } else {
        None
    };
    let par_fused_p = (sb.is_none() && ((n_f0 >= 64) && wp_p.is_none()));
    if al_truthy(&(par_fused_p)) {
        let sr = xa_air_l_scan_cmod(cmod0, top_fn, None);
        let fn_lbl_map0 = xa_be_x64_fpx_label_map(xa_air_add_scan_def_lbls(sr, xa_air_build_fn_lbl_map(cmod0, top_fn)));
        if al_truthy(&(xa_air_err_p(sr))) {
            panic!("{}", tail(sr));
        } else {
            let fn_sigs = nth(0, tail(sr));
            let d_sp = xa_air_split_top_defs(nth(1, tail(sr)), top_fn, None, None);
            let defs = head(d_sp);
            let top_defs = tail(d_sp);
            let pre_jit_p = xa_air_m4b_pre_jit_p(cmod0);
            let cmodp = xa_par_preintern_loop(
                xa_cmod_xcmtops(cmod0),
                xa_par_preintern_defuns(xa_cmod_xcmfunord(cmod0), cmod0)
            );
            let cmodw = xa_air_m4b_worker_cmod(cmodp, prof);
            let id0 = xa_cmod_xcmid(cmodp);
            let bclo_tbl = (if al_truthy(&(pre_jit_p)) { None } else { xa_air_rt_bclo_table() });
            let target = xa_air_ra_target_x64();
            let pure_clo = xa_air_l_cmod_pure_clo_p(cmod0, true);
            let nchunks = xa_air_choose_nchunks(xa_list_len(defs), pre_jit_p);
            let o1_par_p = (
                (!al_truthy(&(xa_cmod_o2_p(cmod0)))) &&
                (sb.is_none() && (no_inl.is_none() && (!al_truthy(&(pre_jit_p)))))
            );
            let o1_prep = if al_truthy(&(o1_par_p)) {
                xa_air_m4b_o1_par_prep(cmod0, fn_sigs, defs, top_defs, top_fn, pure_clo, nchunks)
            } else {
                None
            };
            let u_chunks = if o1_prep.is_none() {
                xa_air_lpt_partition(xa_air_weight_defs_loop(defs, None), nchunks)
            } else {
                nth(0, o1_prep)
            };
            let has_rc = (if (!o1_prep.is_none()) { nth(1, o1_prep) } else { None });
            let o1_std_ctx = if ((!o1_prep.is_none()) && ((nth(2, o1_prep)).len() > 0)) {
                vec![nth(2, o1_prep), nth(3, o1_prep), nth(4, o1_prep), None, None]
            } else {
                None
            };
            let o1_rmv_ctx = if al_truthy(&(has_rc)) {
                vec![nth(2, o1_prep), nth(3, o1_prep), nth(4, o1_prep), true, nth(5, o1_prep)]
            } else {
                None
            };
            let wopts = if o1_std_ctx.is_none() {
                vec![pre_jit_p, prof, inline_p, pure_clo, bclo_tbl, target]
            } else {
                vec![pre_jit_p, prof, inline_p, pure_clo, bclo_tbl, target, o1_std_ctx]
            };
            let wopts_rc = if o1_rmv_ctx.is_none() {
                wopts
            } else {
                vec![pre_jit_p, prof, inline_p, pure_clo, bclo_tbl, target, o1_rmv_ctx]
            };
            let k_user = xa_list_len(u_chunks);
            if al_truthy(&(pre_jit_p)) {
                let u_tasks = xa_air_m4b_mk_def_tasks(u_chunks, 0, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts, sym("def"), None);
                let top_task = if top_defs.is_none() {
                    None
                } else {
                    cons(
                        sym("def"),
                        vec![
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
                };
                xa_air_m4b_finish_unified_jit(cmodp, top_fn, u_tasks, top_task, k_user, id0, chk)
            } else {
                let u_tasks = if al_truthy(&(has_rc)) {
                    cons(
                        vec![0, (id0 + 10000000), 1000000, head(u_chunks), cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts_rc],
                        xa_air_m4b_mk_def_tasks(tail(u_chunks), 1, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts, None, None)
                    )
                } else {
                    xa_air_m4b_mk_def_tasks(u_chunks, 0, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts, None, None)
                };
                let has_top = (!top_defs.is_none());
                let all_tasks = xa_air_list_to_vec(
                    if al_truthy(&(has_top)) {
                        xa_append_fast(
                            u_tasks,
                            vec![
                                vec![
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
                    } else {
                        u_tasks
                    }
                );
                let wave = xa_air_m4b_pmap_fused(all_tasks, sym("def"), chk, None);
                let raw_vec = head(wave);
                let top_raw = (if al_truthy(&(has_top)) { al_at(raw_vec, k_user) } else { None });
                let unp0 = xa_air_m4b_unpack_fused_loop(raw_vec, 0, k_user, None, pre_jit_p, HashMap::new(), None, HashMap::new(), None, 0);
                let unp = if top_raw.is_none() {
                    unp0
                } else {
                    {
                        let t_unp = xa_air_m4b_unpack_fused_loop(vec![top_raw], 0, 1, None, nth(1, unp0), HashMap::new(), None, HashMap::new(), None, nth(4, unp0));
                        let tj = nth(1, t_unp);
                        let tb = (if al_truthy(&(tj)) { None } else { xa_air_m4b_merge_bclos(nth(2, t_unp), nth(2, unp0)) });
                        let tr = (if al_truthy(&(tj)) { None } else { xa_append_fast(nth(3, t_unp), nth(3, unp0)) });
                        vec![nth(0, unp0), tj, tb, tr, nth(4, t_unp)]
                    }
                };
                let user_res_vec = nth(0, unp);
                let top_cres = (if top_raw.is_none() { None } else { nth(0, top_raw) });
                let jit_chunks = nth(1, unp);
                let chunk_bclos = nth(2, unp);
                let u_refs = nth(3, unp);
                let qs_roots = xa_air_m4b_qs_roots(nth(4, unp));
                let cmod_bclos = (if al_truthy(&(jit_chunks)) { None } else { xa_air_m4b_cmod_bclos_tbl(cmodp, bclo_tbl) });
                let bclo_refs0 = (if al_truthy(&(jit_chunks)) { None } else { xa_air_m4b_merge_bclos(chunk_bclos, cmod_bclos) });
                let uses_jit_p = if al_truthy(&(jit_chunks)) {
                    jit_chunks
                } else {
                    xa_air_m4b_any_full_runtime_ref_p(bclo_refs0)
                };
                let jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmodp);
                let cmod_rt0 = xa_cmod_upd(cmodp, _id, (id0 + ((k_user + 3) * 10000000)));
                let s2 = xa_air_m4b_stage2_rt_prep_tbl(u_refs, cmod_rt0, uses_jit_p, bclo_refs0, qs_roots, jit_note_p, None, true, bclo_tbl);
                let cmod0d = nth(0, s2);
                let sst2 = nth(1, s2);
                let bclo_refs = nth(2, s2);
                let jit_syms = nth(3, s2);
                let pos0 = head(sst2);
                let pad0 = xa_align16_pad(pos0);
                let pos0a = al_wrap((pos0 + pad0));
                let acc0a = xa_push_nops(pad0, nth(2, sst2));
                let fpr = xa_par_merge_chunks_opts(
                    user_res_vec,
                    0,
                    cmod0d,
                    4194304,
                    pos0a,
                    nth(1, sst2),
                    acc0a,
                    xa_cmod_xcmcold(cmod0d),
                    xa_cmod_xcmsyms(cmod0d),
                    xa_cmod_xcmsymord(cmod0d),
                    xa_cmod_xcmstrs(cmod0d),
                    xa_cmod_xcmstrord(cmod0d),
                    xa_cmod_xcmbigs(cmod0d),
                    xa_cmod_xcmbigord(cmod0d),
                    xa_cmod_xcmquos(cmod0d),
                    xa_cmod_xcmdata(cmod0d),
                    true
                );
                let cmod1a = xa_cmod_upd(head(fpr), _code, None);
                let cmod1 = (if top_cres.is_none() { cmod1a } else { xa_air_merge_chunk_cmod(top_cres, cmod1a) });
                let sst3 = tail(fpr);
                let iq = xa_air_m4b_compile_init_program_qs(cmod1, top_fn, sst3);
                let ipr = head(iq);
                let modf = head(ipr);
                let sstf0 = tail(ipr);
                let sstf = (if top_cres.is_none() { sstf0 } else { xa_air_append_chunk_code(top_cres, 4194304, sstf0) });
                let bclo_refs_f = if al_truthy(&(uses_jit_p)) {
                    bclo_refs
                } else {
                    xa_air_m4b_merge_bclos(bclo_refs, xa_air_m4b_cmod_bclos_tbl(modf, bclo_tbl))
                };
                let udata = xa_air_m4b_user_data_qs(modf, tail(iq));
                let rtdata = xa_air_m4b_rt_data_for_live_tbl(bclo_refs_f, jit_syms, uses_jit_p, sstf, udata, bclo_tbl);
                xa_dwarf_finish_elf(
                    modf,
                    sstf,
                    rtdata,
                    udata,
                    (if al_truthy(&(jit_note_p)) { concat("M4B_X64_", "JIT_V01") } else { None })
                )
            }
        }
    } else if al_truthy(&(wp_p)) {
        xa_air_m4b_wproof_route(cmod0, top_fn, prof, chk)
    } else {
        let _c = xa_air_run_deferred_chk(chk);
        let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["module", true, None]);
        let hmod = (if al_truthy(&(xa_air_err_p(lr))) { panic!("{}", tail(lr)) } else { tail(lr) });
        xa_air_m4b_finish_hmod(cmod0, top_fn, prof, inline_p, no_inl, hmod)
    }
}

/// Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data.
pub fn xa_air_m4b_finish_hmod(cmod0: Val, top_fn: Val, prof: Val, inline_p: Val, no_inl: Val, hmod: Val) -> Val {
    xa_air_m4b_finish_hmod_ir(cmod0, top_fn, prof, inline_p, no_inl, hmod, None)
}

/// Verify the fully optimized module before emission and request post-RA checks for every user function.
pub fn xa_air_m4b_finish_hmod_ir(cmod0: Val, top_fn: Val, prof: Val, inline_p: Val, no_inl: Val, hmod: Val, verify_ir: Val) -> Val {
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let hfuncs0 = xa_air_mod_funcs(hmod);
    let mod_data = xa_air_mod_data(hmod);
    let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
    let hfuncs1 = if al_truthy(&(inline_p)) {
        xa_air_opt_h_inline_m4b_fns(hfuncs0, xa_air_opt_h_inline_build_data_kinds(mod_data, HashMap::new()))
    } else {
        hfuncs0
    };
    let hmod1 = if al_truthy(&(inline_p)) {
        xa_air_mk_mod(xa_air_mod_name(hmod), mod_data, hfuncs1, xa_air_mod_attrs(hmod))
    } else {
        hmod
    };
    let lmod0 = xa_air_opt_compile_hmod_opts(None, hmod1, (if al_truthy(&(inline_p)) { inline_p } else { no_inl }));
    let lfuncs0 = xa_air_mod_funcs(lmod0);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs0, fn_lbl_map0, 0);
    let cmod0b = xa_air_preintern_data_loop(mod_data, xa_air_emit_lam_clos(lfuncs0, fn_lbl_map, top_fn, cmod0));
    let lmod = if prof.is_none() {
        lmod0
    } else {
        xa_air_mk_mod(
            xa_air_mod_name(lmod0),
            xa_air_mod_data(lmod0),
            xa_air_attach_prof_fids_loop(lfuncs0, xa_cmod_xcmfuns(cmod0b), top_fn, None),
            xa_air_mod_attrs(lmod0)
        )
    };
    let _verify = (if al_truthy(&(verify_ir)) { xa_air_m4b_verify_user(lmod) } else { true });
    let bclo_tbl = xa_air_rt_bclo_table();
    let bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b);
    let uses_jit_p = xa_air_m4b_mod_uses_jit_p(lmod, bclo_refs0);
    let jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmod0b);
    let s2 = xa_air_m4b_stage2_rt_opts_tbl(lmod, cmod0b, uses_jit_p, bclo_refs0, jit_note_p, bclo_tbl);
    let cmod0d = nth(0, s2);
    let sst2 = nth(1, s2);
    let bclo_refs = nth(2, s2);
    let jit_syms = nth(3, s2);
    let ipr = if al_truthy(&(verify_ir)) {
        xa_air_m4b_stage3_verified(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod0d, top_fn, sst2)
    } else {
        xa_air_m4b_stage3_compile(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod0d, top_fn, sst2)
    };
    let modf = head(ipr);
    let sstf = tail(ipr);
    let bclo_refs_f = if al_truthy(&(uses_jit_p)) {
        bclo_refs
    } else {
        xa_air_m4b_merge_bclos(bclo_refs, xa_air_m4b_cmod_bclos_tbl(modf, bclo_tbl))
    };
    let udata = xa_build_user_data_pooled(modf);
    let rtdata = xa_air_m4b_rt_data_for_live_tbl(bclo_refs_f, jit_syms, uses_jit_p, sstf, udata, bclo_tbl);
    xa_dwarf_finish_elf(
        modf,
        sstf,
        rtdata,
        udata,
        (if al_truthy(&(jit_note_p)) { concat("M4B_X64_", "JIT_V01") } else { None })
    )
}

/// Emit checked functions and top-level initialization in the same order as the stock ELF path.
/// Compile user AIR-L functions with the verified single-threaded IR pipeline, returning `(list modf sstf user-irs pre-init)`.
// local
fn xa_air_m4b_stage3_verified_irs(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, top_fn: Val, sst: Val) -> Val {
    let split = xa_air_split_top_fn(funcs, top_fn, xa_cmod_xcmfuns(cmod), None, None);
    let tgt = xa_air_ra_target_x64();
    let user = xa_obj_x64_compile_fns_td_ir(head(split), fn_lbl_map, data_map, cmod, tgt, None, true, None);
    let top = xa_obj_x64_compile_fns_td_ir(tail(split), fn_lbl_map, data_map, head(user), tgt, None, true, None);
    let init = xa_air_m4b_compile_init_program(head(top), top_fn, xa_air_stream_irs(tail(user), sst));
    vec![
        head(init),
        xa_air_stream_irs(tail(top), tail(init)),
        xa_append_fast(tail(user), tail(top)),
        head(top)
    ]
}

// local
fn xa_air_m4b_stage3_verified(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, top_fn: Val, sst: Val) -> Val {
    let r = xa_air_m4b_stage3_verified_irs(funcs, fn_lbl_map, data_map, cmod, top_fn, sst);
    cons(nth(0, r), nth(1, r))
}

/// A distinct native ELF entry prevents older compilers from silently accepting a verified build request.
// !caps: (!jit !io !fs-ro !try)
pub fn xa_compile_air_elf_verified(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val, a64: Val, dbg: Val) -> Val {
    if xa_cli_verify_ir_p().is_none() {
        panic!("{}", "Missing --verify-ir for the verified ELF entry");
    } else if (al_truthy(&(a64)) && al_truthy(&(dbg))) {
        xa_compile_air_a64_elf_dbg(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, dbg)
    } else if al_truthy(&(a64)) {
        xa_be_a64_build_elf_from_air_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn)
    } else if al_truthy(&(dbg)) {
        xa_compile_air_m4b_elf_dbg(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, dbg)
    } else {
        xa_compile_air_m4b_elf_full_prof(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn)
    }
}

/// Default-option M4b build (no profiling, contracts, or tracing).
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_full(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val) -> Val {
    xa_compile_air_m4b_elf_full_prof(forms, caps_str, shk, None, pure, o2, None, None)
}

/// Compile forms into a packed shaken M4b AIR-runtime ELF64 binary.
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_packed(forms: Val) -> Val {
    xa_compile_air_m4b_elf_full(forms, "all", true, true, None)
}

/// Compile forms at `-O2` into a packed shaken M4b AIR-runtime ELF64 binary (the `alien -O2` build).
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_o2(forms: Val) -> Val {
    xa_compile_air_m4b_elf_full(forms, "all", true, true, true)
}

/// Compile forms into a packed shaken M4b AIR-runtime ELF64 binary with runtime `requires`/`ensures` checks enabled.
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_contracts(forms: Val) -> Val {
    xa_compile_air_m4b_elf_full_prof(forms, "all", true, None, true, None, true, None)
}

/// `-O2` twin of `xa-compile-air-m4b-elf-contracts` (runtime contract checks on the `-O2` build).
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_contracts_o2(forms: Val) -> Val {
    xa_compile_air_m4b_elf_full_prof(forms, "all", true, None, true, true, true, None)
}

/// Compile the trusted `tools/xa_eval_ext.aln` evaluator into a packed M4b ELF64 binary with the host actor stash ops
/// (`__xa_recv_stash_take` / `__xa_recv_stash_put`) admitted; every other source keeps rejecting them.
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_eval(forms: Val) -> Val {
    let tc_mode = (if al_truthy(&(xa_cli_no_typecheck_p())) { true } else { (if al_truthy(&(xa_cli_strict_types_p())) { sym("strict") } else { None }) });
    xa_compile_air_m4b_cmod_elf(xa_air_prep_cmod_core(
        forms,
        "all",
        true,
        None,
        true,
        None,
        None,
        None,
        true,
        tc_mode,
        None,
        true,
        None
    ), None)
}

/// Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary (string <= 32 MiB, or chunk list > 32 MiB).
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf(forms: Val) -> Val {
    let packed = xa_compile_air_m4b_elf_packed(forms);
    xa_chunks_to_hex_safe(tail(packed))
}

/// Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
/// no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
pub fn xa_daemon_prefix() -> Val {
    None
}

/// Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
/// prefix is unused).
// !caps: (!jit !io !try)
pub fn xa_daemon_compile(forms: Val, _pfx: Val) -> Val {
    xa_compile_air_m4b_elf_packed(forms)
}

/// Resolve stub `(name . kind)` pairs against the final label table `tbl` into `(name kind start-va nil)`.
// local
fn xa_m4b_img_stubs(pairs: Val, tbl: Val, acc: Val) -> Val {
    if pairs.is_none() {
        acc
    } else {
        let nm = head(head(pairs));
        let va = xa_lbl_get_val(nm, tbl);
        xa_m4b_img_stubs(tail(pairs), tbl, (if numberp(va) { cons(vec![nm, sym("stub"), va, None], acc) } else { acc }))
    }
}

/// Resolve linked runtime routine names in `[4194496, code-end-va)` against `tbl` and the whole-runtime `fpre` table.
// local
fn xa_m4b_img_rts(rnames: Val, fpre: Val, tbl: Val, code_end_va: Val, seen: Val, acc: Val) -> Val {
    if rnames.is_none() {
        acc
    } else {
        let nm = head(rnames);
        let va = xa_lbl_get_val(nm, tbl);
        if (numberp(va) && (va >= 4194496) && (va < code_end_va) && (!seen.contains_key(nm))) {
            xa_m4b_img_rts(tail(rnames), fpre, tbl, code_end_va, map_put(seen, nm, true), cons(vec![nm, sym("rt"), va, (!(xa_sb_get_val(nm, fpre)).is_none())], acc))
        } else {
            xa_m4b_img_rts(tail(rnames), fpre, tbl, code_end_va, seen, acc)
        }
    }
}

/// Resolve user AIR-L functions against `fn-lbl-map` and `tbl` into `(lbl 'user start-va air-name)`.
// local
fn xa_m4b_img_users(lfuncs: Val, fn_lbl_map: Val, tbl: Val, seen: Val, acc: Val) -> Val {
    if lfuncs.is_none() {
        acc
    } else {
        let nm = xa_air_fn_name(head(lfuncs));
        let ent = fn_lbl_map.get(nm);
        let lbl = (if pairp(ent) { head(ent) } else { None });
        let va = (if stringp(lbl) { xa_lbl_get_val(lbl, tbl) } else { None });
        if (numberp(va) && (!seen.contains_key(lbl))) {
            xa_m4b_img_users(tail(lfuncs), fn_lbl_map, tbl, map_put(seen, lbl, true), cons(vec![lbl, sym("user"), va, nm], acc))
        } else {
            xa_m4b_img_users(tail(lfuncs), fn_lbl_map, tbl, seen, acc)
        }
    }
}

/// Collect all top-level tiled items (stubs, runtime routines, user functions, `xa_init_program`) for `(rt-air-v1 ...)`.
// local
fn xa_m4b_img_collect_items(tramp_ir: Val, stub_ir: Val, rt_kept_map: Val, lfuncs: Val, fn_lbl_map: Val, fpre: Val, tbl: Val, code_end_va: Val) -> Val {
    let s0 = xa_m4b_ir_top_labels(tramp_ir, sym("stub"), HashMap::new(), None);
    let s1 = xa_m4b_ir_top_labels(stub_ir, sym("stub"), head(s0), tail(s0));
    let s2 = if numberp(xa_lbl_get_val("xa_init_program", tbl)) {
        cons(cons("xa_init_program", sym("stub")), tail(s1))
    } else {
        tail(s1)
    };
    let seen1 = map_put(head(s1), "xa_init_program", true);
    let a0 = xa_m4b_img_stubs(s2, tbl, None);
    let rnames = (if rt_kept_map.is_none() { None } else { map_keys(rt_kept_map) });
    let a1 = xa_m4b_img_rts(rnames, fpre, tbl, code_end_va, seen1, a0);
    xa_m4b_img_users(lfuncs, fn_lbl_map, tbl, seen1, a1)
}

/// Compile `forms` to a verified production M4b x86-64 ELF at `elf-path` and write its matching `(rt-air-v1 ...)`
/// AIR-H/AIR-L/MIR verification dump to `dump-path` for offline `alien-ir-verify --image` verification.
// !caps: (!fs-rw !jit !io !try)
pub fn xa_dump_air_m4b_image_to(forms: Val, elf_path: Val, dump_path: Val, o2: Val) -> Val {
    let cmod0 = xa_xao_cmod_fp_contract(xa_air_prep_cmod_opts(forms, "all", true, None, true, o2, None, None, true));
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["module", true, None]);
    let hmod = (if al_truthy(&(xa_air_err_p(lr))) { panic!("{}", tail(lr)) } else { tail(lr) });
    let mod_data = xa_air_mod_data(hmod);
    let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
    let lmod = xa_air_opt_compile_hmod(None, hmod);
    let lfuncs = xa_air_mod_funcs(lmod);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0);
    let cmod0b = xa_air_preintern_data_loop(mod_data, xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0));
    let _verify = xa_air_m4b_verify_user(lmod);
    let bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b);
    let bclo_tbl = xa_air_rt_bclo_table();
    let index = xa_comp_tmpl_index(xa_air_m4b_tmpl_texts());
    let u_refs = xa_air_rt_shake_scan_mod_fns(lfuncs, None);
    let q_roots = xa_air_m4b_mod_init_roots(lfuncs, mod_data);
    let raw = xa_air_m4b_select_rt_raw_prep(u_refs, cmod0b, None, bclo_refs0, q_roots, bclo_tbl, index, None, true);
    let cli_main_p = xa_air_m4b_main_export_p(cmod0b);
    let tramp_ir = xa_air_m4b_trampoline_ir_mask(xa_air_m4b_tramp_mask_from_kept(cli_main_p, nth(4, raw), u_refs, bclo_refs0));
    let stub_ir = xa_air_m4b_nonjit_stubs_ir(nth(4, raw));
    let sst1a = xa_stream_add_ir(tramp_ir, 4194304, xa_stream_new(xa_elf_code_off(), None));
    let sst1 = (if stub_ir.is_none() { sst1a } else { xa_stream_add_ir(stub_ir, 4194304, sst1a) });
    let rpr = xa_air_par_lower_compile_rt(
        nth(1, raw),
        "x86-64",
        nth(2, raw),
        bclo_tbl,
        nth(0, raw),
        nth(3, raw),
        None,
        cmod0b,
        sst1,
        index
    );
    let sst2a = nth(1, rpr);
    let sst2 = vec![
        head(sst2a),
        xa_m4b_apply_zero_stub_lbls(xa_air_rt_zero_stub_alts(), nth(1, sst2a)),
        nth(2, sst2a)
    ];
    let bclo_refs = if pairp(nth(5, raw)) {
        xa_air_m4b_merge_bclos(bclo_refs0, xa_air_rt_bclo_refs_from_lists(nth(2, rpr), head(nth(5, raw))))
    } else {
        xa_air_m4b_merge_bclos(
            bclo_refs0,
            xa_air_rt_bclo_refs_from_fn_lists(nth(2, rpr), nth(0, raw), None, bclo_tbl)
        )
    };
    let ipr3 = xa_air_m4b_stage3_verified_irs(lfuncs, fn_lbl_map, data_map, nth(0, rpr), top_fn, sst2);
    let modf = nth(0, ipr3);
    let sstf = nth(1, ipr3);
    let user_irs = nth(2, ipr3);
    let pre_init = nth(3, ipr3);
    let init_quos = reverse(xa_cmod_xcmquos(pre_init));
    let init_args = vec![
        xa_cmod_xcmid(pre_init),
        top_fn,
        (!xa_cmod_xcmtops(pre_init).is_none()),
        reverse(xa_cmod_xcmsymord(pre_init)),
        reverse(xa_cmod_xcmbigord(pre_init)),
        (if init_quos.is_none() { None } else { reverse(xa_cmod_xcmstrord(pre_init)) }),
        init_quos
    ];
    let jtbl_m = xa_m4b_jtbls_to_map(
        xa_dump_air_mir_extract_jtbls(xa_cmod_xcmdata(modf), None, None, HashMap::new(), None),
        HashMap::new()
    );
    let bclo_refs_f = xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf));
    let udata = xa_build_user_data_pooled(modf);
    let rtdata = xa_air_m4b_rt_data_for_live(bclo_refs_f, None, None, sstf, udata);
    let bsssize = 0;
    let parts = xa_stream_finish_elf_parts(sstf, rtdata, udata, bsssize, None);
    let elf_bytes = xa_chunks_to_bytes(tail(al_at(parts, 0)));
    let _welf = xa_obj_write_file(elf_path, elf_bytes);
    let tbl3 = al_at(parts, 1);
    let fpre = xa_be_x64_fpx_user_table();
    let raw_items = xa_m4b_img_collect_items(tramp_ir, stub_ir, nth(4, raw), lfuncs, fn_lbl_map, fpre, tbl3, al_wrap((4194304 + al_at(parts, 2))));
    let core_roots = xa_air_rt_compact_core_roots();
    let err_roots = xa_air_m4b_tmpl_err_roots(core_roots, None);
    let ctx = vec![
        sym("rt-air-ctx"),
        elf_bytes,
        tbl3,
        al_at(parts, 2),
        al_at(parts, 3),
        al_at(parts, 4),
        al_at(parts, 5),
        bclo_refs_f,
        None,
        rtdata,
        udata,
        bsssize,
        raw_items,
        core_roots,
        err_roots,
        None,
        nth(2, sstf),
        user_irs,
        init_args
    ];
    let smir = xa_m4b_fmt_user_mir_irs(
        user_irs,
        lfuncs,
        fn_lbl_map,
        jtbl_m,
        xa_cmod_xcmdata(modf),
        cons("(\n", None)
    );
    let dump = xa_cat5(
        xa_cat5(
            "(",
            xa_be_x64_mir_dump_root(),
            (if al_truthy(&(o2)) { " \"air-m4b-o2\"" } else { " \"air-m4b\"" }),
            "\n",
            xa_air_print_mod(hmod)
        ),
        "\n",
        xa_air_print_mod(lmod),
        "\n",
        xa_cat3(smir, xa_be_x64_mir_dump_rt_air(ctx), ")\n")
    );
    write_file(dump_path, dump);
    "OK"
}

