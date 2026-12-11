# [Alien pure view (python) | 92 fns, 0 structs | 21 effectful]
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Convert total static quote image cell count `qs-cells` into exact `xa_qs_*` prefault helper roots.
# local
def xa_air_m4b_qs_roots(qs_cells):
    if (qs_cells <= 0):
        return None
    elif (qs_cells >= 65536):
        return ["rt_w2s_qs_prefault", "rt_w2s_qs_pf_kick"]
    else:
        return ["rt_w2s_qs_pf_kick"]

# Unpack parallel fused M4b worker results into chunks while merging JIT flags, static quote cell totals, and
# deduplicated runtime refs (including exact bigint/quote initializer roots discovered per chunk).
def xa_air_m4b_unpack_fused_loop(raw_vec, idx, n, chunks_rev, jit_p, bseen, bacc, rseen, racc, qs_cells):
    if (idx >= n):
        return [xa_air_list_to_vec(reverse(chunks_rev)), jit_p, reverse(bacc), racc, qs_cells]
    else:
        it = al_at(raw_vec, idx)
        pch = nth(0, it)
        cjit = nth(1, it)
        cbclos = nth(2, it)
        crefs = nth(3, it)
        njit = (jit_p if al_truthy(jit_p) else cjit)
        cquos = nth(9, pch)
        nqs = (qs_cells if al_truthy(njit) else xa_air_m4b_qs_cells_sum(cquos, qs_cells))
        qrefs0 = (None if (al_truthy(njit) or (nth(8, pch) is None)) else ["rt_cstr_to_num"])
        qrefs = (None if al_truthy(njit) else xa_air_rt_scan_quos_roots(cquos, None, qrefs0))
        crefs1 = (crefs if (qrefs is None) else xa_rev_prepend(qrefs, crefs))
        br = (cons(bseen, bacc) if al_truthy(njit) else xa_air_m4b_dedup_refs_loop(cbclos, bseen, bacc))
        rr = (cons(rseen, racc) if al_truthy(njit) else xa_air_m4b_dedup_refs_loop(crefs1, rseen, racc))
        return xa_air_m4b_unpack_fused_loop(raw_vec, al_wrap((idx + 1)), n, cons(pch, chunks_rev), njit, head(br), tail(br), head(rr), tail(rr), nqs)

# Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
# runtime when the program can JIT (using single-pass fast loading when templates exist), else shaken routines plus kept-name set.
def xa_air_m4b_select_rt_raw(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl):
    return xa_air_m4b_select_rt_raw_indexed(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, None)

# Use dependency prefixes from the same index used by the linker, falling back to the raw graph for missing records.
# With a complete index (every shard has its link line and every reached routine a record) a non-sandbox compile
# selects, orders and filters the runtime from the tables alone (`xa-air-m4b-select-rt-tmpl`).
def xa_air_m4b_select_rt_raw_indexed(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, index):
    return xa_air_m4b_select_rt_raw_prep(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, index, None, True)

# Select the runtime using the fused wave's preparation `prep` when available.
def xa_air_m4b_select_rt_raw_prep(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, index, prep, compact_p):
    if al_truthy(uses_jit_p):
        if al_truthy(xa_air_m4b_tmpl_have_p()):
            return xa_comp_rt_full_fast()
        else:
            return xa_air_rt_full_raw_and_lbl_map()
    else:
        cli_main_p = xa_air_m4b_main_export_p(cmod0b)
        dd_p = al_or(
            xa_air_rt_in_list_p("rt_b_cli_args", u_refs),
            lambda: xa_air_rt_in_list_p("rt_clo_cli_args", bclo_refs0)
        )
        bclo_fns = xa_air_m4b_bclo_target_fns(bclo_refs0, bclo_tbl, None)
        init_q = xa_air_rt_scan_quos_roots(
            xa_cmod_xcmquos(cmod0b),
            None,
            (None if (xa_cmod_xcmbigord(cmod0b) is None) else ["rt_cstr_to_num"])
        )
        q_extra = (has_quos_p if pairp(has_quos_p) else (None if (has_quos_p is None) else [
            "rt_w2s_qs_prefault",
            "rt_w2s_qs_pf_kick",
            "rt_w2p_alloc_vec_nil",
            "rt_b_cons",
            "rt_b_map_from_pairs",
            "rt_f64_box",
            "rt_cstr_to_num"
        ]))
        u_all = xa_append_fast(bclo_fns, xa_append_fast(init_q, q_extra))
        er0 = (
            (
                lambda sb:
                    (
                        lambda s1:
                            xa_rev_prepend(u_all, s1)
                    )((sb if al_truthy(cli_main_p) else xa_rev_prepend(xa_air_m4b_generic_cli_roots(), sb)))
            )(xa_air_m4b_static_rt_roots_compact(dd_p))
            if al_truthy(compact_p)
            else xa_rev_prepend(
                q_extra,
                cons(
                    "rt_cstr_to_num",
                    cons(
                        "rt_f64_box",
                        cons("rt_w2p_alloc_vec_nil", xa_air_m4b_extra_roots_opts(cmod0b, bclo_refs0, bclo_tbl, None))
                    )
                )
            )
        )
        roots = (
            er0
            if al_truthy(cli_main_p)
            else xa_air_m4b_unbacked_jit_roots(u_refs, bclo_refs0, er0, compact_p)
        )
        daemon_p = xa_air_m4b_daemon_export_p(cmod0b)
        all_zero_p = (xa_air_m4b_exports_all_zero_p(cmod0b) if (not al_truthy(cli_main_p)) else None)
        has_repl_p = (xa_air_m4b_exports_has_repl_step_p(cmod0b) if (not al_truthy(cli_main_p)) else None)
        alts = (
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
            if al_truthy(compact_p)
            else None
        )
        par_p = al_or(xa_air_rt_refs_use_par_p(u_refs), lambda: xa_air_rt_refs_use_par_p(roots))
        link_mode = (cons(sym("compact"), alts) if al_truthy(compact_p) else True)
        fast = (
            None
            if ((index is None) or al_truthy(xa_cmod_sandbox_p(cmod0b)))
            else xa_air_m4b_select_rt_tmpl_alts(index, u_refs, roots, bclo_tbl, prep, compact_p, alts, par_p)
        )
        if (not (fast is None)):
            return fast
        else:
            r1 = xa_air_rt_shaken_raw_from_refs_opts("x86-64", u_refs, roots, link_mode, index)
            v1 = nth(4, r1)
            if (al_truthy(xa_sb_has_p("rt_b_xa_jit_sandbox_isolated", v1)) and
                (not al_truthy(xa_sb_has_p("rt_sandbox_worker_main", v1)))):
                return xa_air_rt_shaken_raw_from_refs_opts(
                    "x86-64",
                    u_refs,
                    cons("rt_sandbox_worker_main", roots),
                    link_mode,
                    index
                )
            else:
                return r1

# Template-only runtime selection for a static x86-64 compile with explicit compact alias list `alts`.
# local
def xa_air_m4b_select_rt_tmpl_alts(index, u_refs, roots, bclo_tbl, prep, compact_p, alts, par_p):
    li = xa_air_m4b_tmpl_standalone_link_info_alts(index, alts)
    if (li is None):
        return None
    else:
        rnames = head(li)
        recs = nth(2, li)
        wl0 = (
            xa_rev_prepend(xa_air_rt_compact_core_roots(), xa_rev_prepend(roots, u_refs))
            if al_truthy(compact_p)
            else xa_air_m4b_tmpl_err_roots(
                rnames,
                xa_rev_prepend(xa_air_rt_shake_core_roots(), xa_rev_prepend(roots, u_refs))
            )
        )
        seed = (
            al_at(prep, 4)
            if ((not al_truthy(compact_p)) and
                (not (prep is None)) and
                (not (al_at(prep, 4) is None)) and
                al_eq(compact_p, al_at(prep, 7)) and
                (not al_truthy(par_p)))
            else {}
        )
        v0 = xa_air_m4b_tmpl_reach(wl0, seed, recs, head(tail(li)), bclo_tbl, index)
        v1 = (
            xa_air_m4b_tmpl_reach(["rt_sandbox_worker_main"], v0, recs, head(tail(li)), bclo_tbl, index)
            if ((not (v0 is None)) and
                al_truthy(xa_sb_has_p("rt_b_xa_jit_sandbox_isolated", v0)) and
                (not al_truthy(xa_sb_has_p("rt_sandbox_worker_main", v0))))
            else v0
        )
        kept = (None if (v1 is None) else xa_air_m4b_tmpl_kept(rnames, v1, recs, None))
        if (xa_list_len(kept) < 2):
            return None
        elif (prep is None):
            return [xa_comp_rt_live_data_select(v1), kept, None, None, v1]
        else:
            live = xa_air_rt_live_data_items(al_at(prep, 1), v1, None, None)
            return [head(live), kept, None, None, v1, [tail(live)]]

# Template-only runtime selection for a static x86-64 compile using the default standalone JIT alias set.
def xa_air_m4b_select_rt_tmpl(index, u_refs, roots, bclo_tbl, prep, compact_p):
    return xa_air_m4b_select_rt_tmpl_alts(index, u_refs, roots, bclo_tbl, prep, compact_p, (xa_air_rt_standalone_jit_alts() if al_truthy(compact_p) else None), True)

# M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
# stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
# collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms cli-main-p rt-kept).
def xa_air_m4b_stage2_rt_from_refs(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p, compact_p):
    return xa_air_m4b_stage2_rt_prep_tbl(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p, None, compact_p, None)

# Link the selected runtime, reusing the fused wave's prepared index, trampolines, roots and data when available.
# A JIT ELF note moves the code offset, so its link must rebuild the trampoline stream.
def xa_air_m4b_stage2_rt_prep(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p, prep, compact_p):
    return xa_air_m4b_stage2_rt_prep_tbl(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p, prep, compact_p, None)

# `xa-air-m4b-stage2-rt-prep` reusing a hoisted `bclo-tbl0` and lazily indexing only the needed template variant/pieces.
# local
def xa_air_m4b_stage2_rt_prep_tbl(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p, prep, compact_p, bclo_tbl0):
    bclo_tbl = (xa_air_rt_bclo_table() if (bclo_tbl0 is None) else bclo_tbl0)
    index = (
        xa_comp_tmpl_index_fast(xa_air_m4b_tmpl_texts(), xa_cmod_o2_p(cmod0b))
        if (prep is None)
        else al_at(prep, 5)
    )
    raw = xa_air_m4b_select_rt_raw_prep(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl, index, prep, compact_p)
    rt_data = nth(0, raw)
    rt_rforms = nth(1, raw)
    rt_fn_lbl_map = nth(3, raw)
    rt_kept = (None if al_truthy(uses_jit_p) else nth(4, raw))
    cli_main_p = (xa_air_m4b_main_export_p(cmod0b) if (not al_truthy(uses_jit_p)) else None)
    tramp_ir = (
        xa_air_m4b_trampoline_ir_mask(xa_air_m4b_tramp_mask_from_kept(cli_main_p, rt_kept, u_refs, bclo_refs0))
        if (al_truthy(compact_p) and (not al_truthy(uses_jit_p)))
        else xa_air_m4b_trampoline_ir_opts(cli_main_p)
    )
    sst1a = xa_stream_add_ir(
        tramp_ir,
        4194304,
        xa_stream_new((xa_elf_air_jit_code_off() if al_truthy(jit_note_p) else xa_elf_code_off()), None)
    )
    sst1 = (
        xa_stream_add_ir(xa_air_m4b_jit_compat_ir(), 4194304, sst1a)
        if al_truthy(uses_jit_p)
        else (
            lambda stubs:
                (sst1a if (stubs is None) else xa_stream_add_ir(stubs, 4194304, sst1a))
        )(xa_air_m4b_nonjit_stubs_ir(rt_kept))
    )
    rpr = xa_air_par_lower_compile_rt(
        rt_rforms,
        "x86-64",
        nth(2, raw),
        (None if al_truthy(uses_jit_p) else bclo_tbl),
        rt_data,
        rt_fn_lbl_map,
        None,
        cmod0b,
        sst1,
        index
    )
    cmod0d = nth(0, rpr)
    sst2a = nth(1, rpr)
    sst2 = (
        sst2a
        if al_truthy(uses_jit_p)
        else [head(sst2a), xa_m4b_apply_zero_stub_lbls(xa_air_rt_zero_stub_alts(), nth(1, sst2a)), nth(2, sst2a)]
    )
    bclo_refs = (map_keys(bclo_tbl) if al_truthy(uses_jit_p) else (xa_air_m4b_merge_bclos(bclo_refs0, xa_air_rt_bclo_refs_from_lists(nth(2, rpr), head(nth(5, raw)))) if pairp(nth(5, raw)) else xa_air_m4b_merge_bclos(
        bclo_refs0,
        xa_air_rt_bclo_refs_from_fn_lists(nth(2, rpr), rt_data, None, bclo_tbl)
    )))
    jit_syms = (
        (
            lambda rt_data0:
                (
                    lambda def_lbls:
                        xa_air_rt_filter_defined_syms(
                            xa_air_rt_jit_syms_x64(rt_fn_lbl_map, xa_be_x64_fpx_user_table()),
                            def_lbls,
                            None
                        )
                )(xa_air_m4b_collect_data_lbls(rt_data0, xa_lbl_put("xa_bss_base", True, nth(1, sst2))))
        )(xa_air_m4b_rt_data_opts_tbl(bclo_refs, None, bclo_tbl))
        if al_truthy(uses_jit_p)
        else None
    )
    return [cmod0d, sst2, bclo_refs, jit_syms, cli_main_p, rt_kept]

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
    return xa_air_m4b_stage1_user_mt_opts(forms, caps_str, shk, pure, o2, mt_opts, None)

# Prepare lowered user AIR for multi-target callers, checking it against unprivileged rules under sandboxing or a cap grant.
# !caps: (!jit !io !try)
def xa_air_m4b_stage1_user_mt_opts(forms, caps_str, shk, pure, o2, mt_opts, preempt_p):
    return xa_air_m4b_stage1_user_mt_fpc(forms, caps_str, shk, pure, o2, mt_opts, preempt_p, None)

# `xa-air-m4b-stage1-user-mt-opts` threading an explicit `--fp-contract` override (`"fast"`, `"off"`, or `nil` for CLI fallback).
# !caps: (!jit !io !try)
def xa_air_m4b_stage1_user_mt_fpc(forms, caps_str, shk, pure, o2, mt_opts, preempt_p, fp_contract):
    cmod00 = (
        xa_xao_cmod_fp_contract_mode(
            xa_air_prep_cmod_opts(forms, caps_str, shk, None, pure, o2, None, None, True),
            fp_contract
        )
        if (mt_opts is None)
        else xa_xao_cmod_fp_contract_mode(
            xa_air_prep_cmod_core(
                forms,
                caps_str,
                shk,
                None,
                pure,
                o2,
                None,
                None,
                True,
                xa_air_cli_tc_mode(),
                None,
                None,
                mt_opts
            ),
            fp_contract
        )
    )
    cmod0 = (xa_cmod_with_acr_preempt(cmod00) if al_truthy(preempt_p) else cmod00)
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))))
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    sb = xa_cmod_sandbox_p(cmod0)
    verify_p = (sb if al_truthy(sb) else al_bool((not (xa_cmod_caps(cmod0) is None))))
    par_p = (
        al_bool((sb is None)) and
        (
            al_bool((verify_p is None)) and
            (al_bool((n_f0 >= 160)) and al_bool((xa_air_wproof_module_proposals_p(cmod0) is None)))
        )
    )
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
                                                                                                                            )(xa_air_preintern_data_loop(mod_data, xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0)))
                                                                                                                    )(xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0))
                                                                                                            )(tail(mpr))
                                                                                                    )(head(mpr))
                                                                                            )(xa_air_merge_lower_chunks(res_vec, 0, None, None))
                                                                                    )(pmap_vec(xa_air_m4b_par_vhl_chunk, tasks))
                                                                            )(xa_air_split_chunks_loop(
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
                                                                                ))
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
                            lambda mod_data:
                                (
                                    lambda data_map:
                                        (
                                            lambda lmod:
                                                (
                                                    lambda lfuncs:
                                                        (
                                                            lambda fn_lbl_map:
                                                                (
                                                                    lambda cmod0b:
                                                                        [fn_lbl_map, cmod0b, data_map, lmod]
                                                                )(xa_air_preintern_data_loop(mod_data, xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0)))
                                                        )(xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0))
                                                )(xa_air_mod_funcs(lmod))
                                        )(xa_air_opt_compile_hmod(None, hmod))
                                )(xa_air_build_data_map_loop(mod_data, {}))
                        )(xa_air_mod_data(hmod))
                )((raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr)))
        )(xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["module", True, None]))
    )
    fn_lbl_map = nth(0, res_pr)
    cmod0b = nth(1, res_pr)
    data_map = nth(2, res_pr)
    lmod = nth(3, res_pr)
    _verify = (xa_air_m4b_verify_user(lmod) if al_truthy(verify_p) else True)
    bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b)
    uses_jit_p = xa_air_m4b_mod_uses_jit_p(lmod, bclo_refs0)
    return [top_fn, fn_lbl_map, cmod0b, data_map, lmod, uses_jit_p, bclo_refs0]

# Abort before emission if user AIR violates the module verifier's unprivileged rules.
def xa_air_m4b_verify_user(lmod):
    return xa_air_m4b_require_verified(xa_air_verify_mod_opts(lmod, None))

# Convert a verifier failure into a compiler diagnostic before any user code emission.
def xa_air_m4b_require_verified(res):
    if al_truthy(head(res)):
        return True
    else:
        raise RuntimeError(xa_air_drv_join_errs(nth(1, res), ""))

# Collect exact x86-64 initializer runtime roots required by AIR functions `lfuncs` and module data `mod-data`.
# local
def xa_air_m4b_mod_init_roots(lfuncs, mod_data):
    return xa_air_rt_scan_mod_data_roots(
        mod_data,
        True,
        (["rt_b_f64"] if al_truthy(xa_air_rt_scan_fns_immf_p(lfuncs)) else None)
    )

# Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` using a pre-built `bclo-tbl`.
# local
def xa_air_m4b_rt_data_for_live_tbl(bclo_refs, jit_syms, uses_jit_p, sst, udata, bclo_tbl):
    live = (
        None
        if al_truthy(uses_jit_p)
        else xa_air_m4b_collect_udata_lbls(udata, xa_air_m4b_collect_codeacc_lbls(nth(2, sst), {}))
    )
    return xa_air_m4b_rt_data_shaken_tbl(bclo_refs, jit_syms, live, bclo_tbl)

# Build M4b runtime `.data` shaken directly by all labels referenced by `sst` and `udata` (full layout for JIT hosts).
# local
def xa_air_m4b_rt_data_for_live(bclo_refs, jit_syms, uses_jit_p, sst, udata):
    return xa_air_m4b_rt_data_for_live_tbl(bclo_refs, jit_syms, uses_jit_p, sst, udata, None)

# M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note) reusing a hoisted `bclo-tbl`.
# local
def xa_air_m4b_stage2_rt_opts_tbl(lmod, cmod0b, uses_jit_p, bclo_refs0, jit_note_p, bclo_tbl):
    lfuncs = (None if (al_truthy(uses_jit_p) or (lmod is None)) else xa_air_mod_funcs(lmod))
    u_refs = (None if (lfuncs is None) else xa_air_rt_shake_scan_mod_fns(lfuncs, None))
    q_roots = (
        None
        if (al_truthy(uses_jit_p) or (lmod is None))
        else xa_air_m4b_mod_init_roots(lfuncs, xa_air_mod_data(lmod))
    )
    return xa_air_m4b_stage2_rt_prep_tbl(u_refs, cmod0b, uses_jit_p, bclo_refs0, q_roots, jit_note_p, None, True, bclo_tbl)

# M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
# compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
def xa_air_m4b_stage2_rt_opts(lmod, cmod0b, uses_jit_p, bclo_refs0, jit_note_p):
    return xa_air_m4b_stage2_rt_opts_tbl(lmod, cmod0b, uses_jit_p, bclo_refs0, jit_note_p, None)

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
    hd = xa_air_prep_cmod_head(
        forms,
        caps_str,
        shk,
        prof,
        pure,
        o2,
        contracts,
        trace_fn,
        True,
        xa_air_cli_tc_mode(),
        None,
        None,
        None
    )
    return xa_air_m4b_elf_from_prep(al_at(hd, 0), al_at(hd, 1), o2, prof)

# Verified builds materialize a whole user module and never retry with the unchecked fused pipeline.
# !caps: (!jit !io !try)
def xa_air_m4b_elf_from_prep(mod1c, mres0, o2, prof):
    mod = xa_xao_cmod_fp_contract(mod1c)
    if al_truthy(xa_cli_verify_ir_p()):
        return xa_air_m4b_verified_cmod_elf(xa_air_prep_cmod_canon_tail(mod, mres0, o2), prof)
    else:
        r = xa_try((lambda : xa_air_m4b_overlap_elf(mod, mres0, o2, prof)))
        if al_equal(al_at(r, 0), sym("ok")):
            return al_at(r, 1)
        else:
            return xa_compile_air_m4b_cmod_elf(xa_air_prep_cmod_canon_tail(mod, mres0, o2), prof)

# Checked twin of `xa-compile-air-m4b-cmod-elf-chk`: the same `-O2` or `-O1` plan and optimization decisions, then one
# sequential finish that verifies the optimized user AIR and every function's backend IR before emission.
# !caps: (!jit !try)
def xa_air_m4b_verified_cmod_elf(cmod, prof):
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0)
    o2 = xa_cmod_o2_p(cmod)
    no_inl = xa_air_m4b_no_inline_p(cmod, prof)
    can_opt = (al_bool((not al_truthy(xa_cmod_sandbox_p(cmod)))) and al_bool((no_inl is None)))
    inline_p = (can_opt if al_truthy(o2) else None)
    o1_opt_p = (
        (
            (
                al_bool((al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod)) + xa_list_len(xa_cmod_xcmtops(cmod)))) <= 4096)) and
                al_bool((not al_truthy(xa_air_m4b_pre_jit_p(cmod))))
            )
            if al_truthy(can_opt)
            else None
        )
        if (not al_truthy(o2))
        else None
    )
    plan = (xa_air_m4b_inline_plan(cmod) if al_truthy(inline_p) else (xa_air_m4b_o1_inline_plan(cmod) if al_truthy(o1_opt_p) else {}))
    if (al_truthy(inline_p) and (al_len(plan) > 0)):
        pk = xa_air_m4b_o2_inline_pick(cmod, plan, top_fn)
        return xa_air_m4b_finish_hmod_ir(nth(0, pk), top_fn, None, None, True, xa_air_mk_mod("module", nth(2, pk), nth(1, pk), ["target-independent"]), True)
    elif (al_truthy(o1_opt_p) and ((al_len(plan) > 0) or al_truthy(xa_air_m4b_o1_has_rmv_p(cmod)))):
        pk = xa_air_m4b_o1_opt_pick(cmod, plan, top_fn)
        return xa_air_m4b_finish_hmod_ir(nth(0, pk), top_fn, None, None, True, xa_air_mk_mod("module", nth(2, pk), nth(1, pk), ["target-independent"]), True)
    else:
        lr = xa_air_l_lower_mod_cmod_opts(cmod, top_fn, ["module", True, None])
        hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
        return xa_air_m4b_finish_hmod_ir(cmod, top_fn, prof, inline_p, no_inl, hmod, True)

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
    flm_in = nth(4, task)
    fn_lbl_map = (
        flm_in
        if ((not (flm_in is None)) and (sym("xa-fpx-preconditions") in flm_in))
        else xa_be_x64_fpx_label_map(flm_in)
    )
    data_map = nth(5, task)
    top_fn = nth(6, task)
    wopts = nth(7, task)
    init_jit_p = nth(0, wopts)
    prof = nth(1, wopts)
    wt2 = tail(tail(wopts))
    hoist_bclo = (head(wt2) if pairp(wt2) else None)
    hoist_tgt = (head(tail(wt2)) if (pairp(wt2) and pairp(tail(wt2))) else None)
    kd_ctx = (
        head(tail(tail(wt2)))
        if (pairp(wt2) and pairp(tail(wt2)) and pairp(tail(tail(wt2))))
        else None
    )
    wt5 = (
        tail(tail(tail(wt2)))
        if (pairp(wt2) and pairp(tail(wt2)) and pairp(tail(tail(wt2))))
        else None
    )
    ptw_facts = (head(wt5) if pairp(wt5) else None)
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
        None,
        _dbg,
        xa_dws_dbg_worker(xa_cmod_xcmdbg(cmodw), base_id)
    )
    bclo_tbl = ({} if al_truthy(init_jit_p) else (hoist_bclo if (not (hoist_bclo is None)) else xa_air_rt_bclo_table()))
    target = (xa_air_ra_target_x64() if (hoist_tgt is None) else hoist_tgt)
    pctx = (None if (prof is None) else cons(xa_cmod_xcmfuns(m0), top_fn))
    res = xa_air_m4b_par_fused_chunk_loop_ex(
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
        {},
        None,
        {},
        None,
        pctx,
        kd_ctx,
        ptw_facts
    )
    mf = nth(0, res)
    csst = nth(1, res)
    sdefs = nth(2, res)
    jit0 = nth(3, res)
    bseen0 = nth(4, res)
    bacc0 = nth(5, res)
    rt_refs = nth(6, res)
    mfd = xa_cmod_xcmdata(mf)
    mfq = xa_cmod_xcmquos(mf)
    b2 = (
        cons(bseen0, bacc0)
        if (al_truthy(jit0) or (mfd is None))
        else xa_air_rt_scan_sexp_bclos(mfd, bclo_tbl, bseen0, bacc0)
    )
    b3 = (
        b2
        if (al_truthy(jit0) or (mfq is None))
        else xa_air_rt_scan_sexp_bclos(mfq, bclo_tbl, head(b2), tail(b2))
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
        mfq,
        mfd,
        xa_cmod_xcmdbg(mf)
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
        xa_air_rt_jit_syms_x64(rt_fn_lbl_map, xa_be_x64_fpx_user_table())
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
    compact_p = True
    prep_alts = cons(cons("rt_sb_unlock_locks", "rt_sb_unlock_locks_nopar"), xa_air_rt_standalone_jit_alts())
    li = xa_air_m4b_tmpl_standalone_link_info_alts(index, prep_alts)
    return [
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

# Scan a `cmod`'s data and quote lists for builtin-closure references using a pre-built `bclo-tbl`.
# local
def xa_air_m4b_cmod_bclos_tbl(cmod, bclo_tbl):
    d = xa_cmod_xcmdata(cmod)
    q = xa_cmod_xcmquos(cmod)
    if ((d is None) and (q is None)):
        return None
    else:
        r0 = (cons({}, None) if (d is None) else xa_air_rt_scan_sexp_bclos(d, bclo_tbl, {}, None))
        r1 = (r0 if (q is None) else xa_air_rt_scan_sexp_bclos(q, bclo_tbl, head(r0), tail(r0)))
        return reverse(tail(r1))

# Results of a fused wave `tasks` (`hfn` or `def` chunk tasks) plus optional runtime preparation task `prep`
# and deferred type check `chk`. When `prep` is nil, no heavy runtime index or data graph crosses the worker
# transfer buffer (`rt_w2p_xfer_pack_opt`), and an unchecked wave dispatches `pmap-vec` directly without tagging.
# Returns (chunk-results . preparation).
def xa_air_m4b_pmap_fused(tasks, tag, chk, prep):
    n = al_len(tasks)
    if ((prep is None) and (chk is None)):
        return cons(
            pmap_vec(
                (xa_air_m4b_par_fused_hfunc_chunk if al_eq(tag, sym("hfn")) else xa_air_m4b_par_fused_chunk),
                tasks
            ),
            None
        )
    elif (prep is None):
        rv = pmap_vec(
            xa_air_m4b_chk_wave_worker,
            xa_air_list_to_vec(xa_air_m4b_tag_tasks_loop(tasks, tag, al_wrap((n - 1)), [cons(sym("tychk"), chk)]))
        )
        return cons(xa_air_vec_from_loop(rv, 0, n, None), None)
    else:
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
    sst0 = xa_stream_new((xa_elf_air_jit_code_off() if al_truthy(jit_note_p) else xa_elf_code_off()), None)
    sst1a = xa_stream_add_ir(xa_air_m4b_trampoline_ir(), 4194304, sst0)
    sst1 = xa_stream_add_ir(xa_air_m4b_jit_compat_ir(), 4194304, sst1a)
    rpos0 = head(sst1)
    rpad0 = xa_align16_pad(rpos0)
    rpr = xa_par_merge_chunks_range(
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
        True
    )
    cmod0d = head(rpr)
    sst2 = tail(rpr)
    rt_jit_cands = nth(11, al_at(res_vec, rt_off))
    bclo_refs = map_keys(xa_air_rt_bclo_table())
    rt_data0 = xa_air_m4b_rt_data_opts(bclo_refs, None)
    def_lbls = xa_air_m4b_collect_data_lbls(rt_data0, xa_lbl_put("xa_bss_base", True, nth(1, sst2)))
    jit_syms = xa_air_rt_filter_defined_syms(rt_jit_cands, def_lbls, None)
    upos0 = head(sst2)
    upad0 = xa_align16_pad(upos0)
    fpr = xa_par_merge_chunks_range(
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
        True
    )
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
    dk0 = xa_air_h2l_build_data_kinds(mod_data, {})
    hfuncs0 = (
        xa_air_w13b_promote_mod(hfuncs, dk0)
        if (al_truthy(xa_air_m4b_rmv_any_p(hfuncs)) and (not al_truthy(xa_air_m4b_any_raw_mv_p(hfuncs))))
        else hfuncs
    )
    wcr = xa_air_wproof_certify_fns_opt(hfuncs0, dk0)
    data_kinds = tail(wcr)
    kd_ctx = xa_air_opt_kd_collect_seeds(head(wcr), mod_data)
    ptw = (
        xa_air_pwf_ptw_par_prep(head(wcr), data_kinds, mod_data, fn_lbl_map0)
        if (al_truthy(xa_cmod_o2_p(cmod0)) and (prof is None))
        else [head(wcr), None, None]
    )
    reg_fns = (hfuncs0 if (nth(2, ptw) is None) else xa_append_fast(hfuncs0, nth(2, ptw)))
    fn_lbl_map1 = xa_air_reg_lifted_lams_loop(reg_fns, fn_lbl_map0, 0)
    cmod0b = xa_air_emit_lam_clos(reg_fns, fn_lbl_map1, top_fn, cmod0)
    fn_lbl_map = xa_be_x64_fpx_label_map(fn_lbl_map1)
    data_map = xa_air_build_data_map_loop(mod_data, {})
    cmodp = xa_air_preintern_data_loop(mod_data, cmod0b)
    f_sp = xa_air_split_top_fn(nth(0, ptw), top_fn, xa_cmod_xcmfuns(cmodp), None, None)
    l_sp = (
        cons(None, None)
        if (nth(1, ptw) is None)
        else xa_air_split_top_fn(nth(1, ptw), top_fn, xa_cmod_xcmfuns(cmodp), None, None)
    )
    u_hfns = (
        head(f_sp)
        if (head(l_sp) is None)
        else xa_append_fast(head(f_sp), xa_air_pwf_ptw_tag(head(l_sp), None))
    )
    top_hfns = (
        tail(f_sp)
        if (tail(l_sp) is None)
        else xa_append_fast(tail(f_sp), xa_air_pwf_ptw_tag(tail(l_sp), None))
    )
    hjit = xa_air_m4b_hfuncs_jit_p(hfuncs0)
    bclo_tbl = (None if al_truthy(hjit) else xa_air_rt_bclo_table())
    cmod_bclos0 = (None if al_truthy(hjit) else xa_air_m4b_cmod_bclos_tbl(cmodp, bclo_tbl))
    pre_jit_p = (hjit if al_truthy(hjit) else xa_air_m4b_any_full_runtime_ref_p(cmod_bclos0))
    cmodw = xa_air_m4b_worker_cmod(cmodp, prof)
    id0 = xa_cmod_xcmid(cmodp)
    n_u = xa_list_len(u_hfns)
    nchunks = xa_air_choose_nchunks(n_u, pre_jit_p)
    u_weighted = (
        xa_air_weight_hfns_loop(u_hfns, None)
        if al_truthy(xa_sb_has_p(xa_air_wproof_tbl_key(), data_kinds))
        else xa_air_weight_hfns_orig_loop(u_hfns, xa_air_hfn_weight_map(hfuncs0, {}), None)
    )
    u_chunks = xa_air_lpt_partition(u_weighted, nchunks)
    k_user = xa_list_len(u_chunks)
    target = xa_air_ra_target_x64()
    ptw_facts = (
        None
        if (head(l_sp) is None)
        else cons(xa_be_x64_compute_nogc_fns(head(l_sp)), xa_be_x64_compute_nhr_fns(head(l_sp)))
    )
    wopts = [pre_jit_p, prof, bclo_tbl, target, kd_ctx, ptw_facts]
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
        wave = xa_air_m4b_pmap_fused(all_tasks, sym("hfn"), chk, None)
        raw_vec = head(wave)
        top_raw = (al_at(raw_vec, k_user) if al_truthy(has_top) else None)
        unp0 = xa_air_m4b_unpack_fused_loop(raw_vec, 0, k_user, None, pre_jit_p, {}, None, {}, None, 0)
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
        qs_roots = xa_air_m4b_qs_roots(nth(4, unp))
        md_bclos = (
            None
            if (al_truthy(jit_chunks) or (mod_data is None))
            else reverse(tail(xa_air_rt_scan_sexp_bclos(mod_data, bclo_tbl, {}, None)))
        )
        cmod_bclos = (None if al_truthy(jit_chunks) else cmod_bclos0)
        bclo_refs0 = (
            None
            if al_truthy(jit_chunks)
            else xa_air_m4b_merge_bclos(chunk_bclos, xa_air_m4b_merge_bclos(md_bclos, cmod_bclos))
        )
        uses_jit_p = (jit_chunks if al_truthy(jit_chunks) else xa_air_m4b_any_full_runtime_ref_p(bclo_refs0))
        jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmodp)
        cmod_rt0 = xa_cmod_upd(cmodp, _id, (id0 + ((k_user + 3) * 10000000)))
        s2 = xa_air_m4b_stage2_rt_prep_tbl(u_refs, cmod_rt0, uses_jit_p, bclo_refs0, qs_roots, jit_note_p, None, True, bclo_tbl)
        cmod0d = nth(0, s2)
        sst2 = nth(1, s2)
        bclo_refs = nth(2, s2)
        jit_syms = nth(3, s2)
        pos0 = head(sst2)
        pad0 = xa_align16_pad(pos0)
        pos0a = al_wrap((pos0 + pad0))
        acc0a = xa_push_nops(pad0, nth(2, sst2))
        fpr = xa_par_merge_chunks_opts(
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
            True
        )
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
            else xa_air_m4b_merge_bclos(bclo_refs, xa_air_m4b_cmod_bclos_tbl(modf, bclo_tbl))
        )
        udata = xa_air_m4b_user_data_qs(modf, tail(iq))
        rtdata = xa_air_m4b_rt_data_for_live_tbl(bclo_refs_f, jit_syms, uses_jit_p, sstf, udata, bclo_tbl)
        return xa_dwarf_finish_elf(
            modf,
            sstf,
            rtdata,
            udata,
            (("M4B_X64_" + "JIT_V01") if al_truthy(jit_note_p) else None)
        )

# The candidates of `cands` the private screen picked (plan count >= 1).
# local
def xa_air_m4b_inline_private_cands(names, cands, plan, acc):
    if (names is None):
        return acc
    elif (plan.get(head(names)) > 0):
        return xa_air_m4b_inline_private_cands(tail(names), cands, plan, map_put(acc, head(names), cands.get(head(names))))
    else:
        return xa_air_m4b_inline_private_cands(tail(names), cands, plan, acc)

# The private names (plan entry >= 0) among `names`: only those may be dropped once nothing references them.
# local
def xa_air_m4b_inline_shakeable(names, plan, acc):
    if (names is None):
        return acc
    elif (plan.get(head(names)) >= 0):
        return xa_air_m4b_inline_shakeable(tail(names), plan, map_put(acc, head(names), True))
    else:
        return xa_air_m4b_inline_shakeable(tail(names), plan, acc)

# True when a block of `bs` from `i` on is a loop header.
# local
def xa_air_m4b_blks_loop_p(bs, i, n):
    if (i >= n):
        return None
    elif al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(al_vec_ref(bs, i)), "loop-header")):
        return True
    else:
        return xa_air_m4b_blks_loop_p(bs, al_wrap((i + 1)), n)

# AIR-H instruction count of `fn`, the thin budget's size measure (blocks cost nothing there: the straight-line blocks
# an inlined site leaves behind are merged or fall through after legalization).
# local
def xa_air_m4b_fn_insts(fn):
    bs = xa_air_fn_blocks(fn)
    return xa_air_opt_h_inline_count_insts_blks(bs, 0, al_len(bs), 0)

# Summed AIR-H instruction count of `fns`.
# local
def xa_air_m4b_fns_insts(fns, acc):
    if (fns is None):
        return acc
    else:
        return xa_air_m4b_fns_insts(tail(fns), al_wrap((acc + xa_air_m4b_fn_insts(head(fns)))))

# One thin pass over `fns`: rewrite each function whose loop-carrying status equals `loops` with the thin callees `tc`,
# keeping a rewrite only while the summed instruction growth fits `room`. Returns `(fns room changed)`.
# local
def xa_air_m4b_thin_pass(fns, tc, thin, loops, room, changed, acc):
    if (fns is None):
        return [reverse(acc), room, changed]
    else:
        fn = head(fns)
        bs = xa_air_fn_blocks(fn)
        take = (al_bool((room > 0)) and al_eq(loops, xa_air_m4b_blks_loop_p(bs, 0, al_len(bs))))
        nf = (head(xa_air_m4b_inline_air_fns([fn], tc, thin, None)) if al_truthy(take) else fn)
        d = (0 if al_eq(nf, fn) else al_wrap((xa_air_m4b_fn_insts(nf) - xa_air_m4b_fn_insts(fn))))
        ok = (al_bool((not al_eq(nf, fn))) and al_bool((d <= room)))
        return xa_air_m4b_thin_pass(tail(fns), tc, thin, loops, (al_wrap((room - d)) if al_truthy(ok) else room), (changed if al_truthy(changed) else ok), cons((nf if al_truthy(ok) else fn), acc))

# Thin phase: inline the thin callees `tc` (thin set `thin`) outside cold blocks, loop-carrying functions first, while the
# summed AIR-H instruction growth stays within 6% of the module's instructions plus the runtime estimate (thin sites
# mostly fold away: each replaces a call, and with it the boxes of its `f64` arguments and result). Returns the
# rewritten functions, or nil when nothing changed.
# local
def xa_air_m4b_inline_thin_phase(fns, tc, thin, rt_est):
    if al_num_eq(al_len(tc), 0):
        return None
    else:
        room = al_wrap((al_wrap((6 * al_wrap((xa_air_m4b_fns_insts(fns, 0) + rt_est)))) // 100))
        p1 = xa_air_m4b_thin_pass(fns, tc, thin, True, room, None, None)
        p2 = xa_air_m4b_thin_pass(nth(0, p1), tc, thin, None, nth(1, p1), nth(2, p1), None)
        if al_truthy(nth(2, p2)):
            return nth(0, p2)
        else:
            return None

# Rewrite `fns` with the private candidates `pc` (at most 3 sites per caller), drop the names of `shk` left
# unreferenced and run the generic AIR-H inliner. Returns `(cmod . fns)`.
# local
def xa_air_m4b_inline_apply(cmod, fns, pc, shk, kinds):
    rw = (fns if al_num_eq(al_len(pc), 0) else xa_air_m4b_inline_air_fns(fns, pc, {}, None))
    shaken = xa_air_m4b_inline_shake_fns(rw, shk, xa_air_m4b_inline_live_fns(rw, shk, {}), {}, None)
    return cons(
        xa_cmod_upd(cmod, _funord, xa_air_m4b_inline_keep_ord(xa_cmod_xcmfunord(cmod), tail(shaken), None)),
        xa_air_opt_h_inline_m4b_fns(head(shaken), kinds)
    )

# Inline the candidates of `ct` `(cands . thin)` into `fns`: the budgeted thin phase first, then the private picks at
# their remaining sites under the original 1% guard measured from the thin result, so thin inlining never costs the
# private picks their place; private names left unreferenced are dropped. Returns `(cmod . fns)`.
# local
def xa_air_m4b_inline_phases(cmod, fns, ct, plan, kinds):
    cands = head(ct)
    thin = tail(ct)
    rt_est = (18000 if al_truthy(xa_air_m4b_hfuncs_jit_p(fns)) else 6000)
    fns_t = xa_air_m4b_inline_thin_phase(fns, xa_air_m4b_inline_sub_map(map_keys(cands), cands, thin, {}), thin, rt_est)
    thin_ok = al_bool((not (fns_t is None)))
    fns1 = (fns_t if al_truthy(thin_ok) else fns)
    pc = xa_air_m4b_inline_private_cands(map_keys(cands), cands, plan, {})
    tshk = (xa_air_m4b_inline_shakeable(map_keys(thin), plan, {}) if al_truthy(thin_ok) else {})
    shk = xa_air_m4b_inline_shakeable(map_keys(pc), plan, tshk)
    base = xa_air_m4b_count_fns_insts(fns1, 0)
    r = (None if al_num_eq(al_len(pc), 0) else xa_air_m4b_inline_apply(cmod, fns1, pc, shk, kinds))
    delta = (0 if (r is None) else al_wrap((xa_air_m4b_count_fns_insts(tail(r), 0) - base)))
    if ((not (r is None)) and ((delta <= 0) or ((delta * 100) <= al_wrap((base + rt_est))))):
        return r
    elif al_truthy(thin_ok):
        return xa_air_m4b_inline_apply(cmod, fns_t, {}, tshk, kinds)
    else:
        return cons(cmod, xa_air_opt_h_inline_m4b_fns(fns, kinds))

# Single-pass `-O2` inlining driver: lowers once, applies AIR-H private inlining + 1% AIR-H size guard, and compiles once
# (a pending deferred type check `chk` rides the parallel codegen wave, else runs before sequential codegen).
def xa_air_m4b_o2_inline_single_pass(cmod, plan0, chk):
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0)
    pk = xa_air_m4b_o2_inline_pick(cmod, plan0, top_fn)
    final_cmod = nth(0, pk)
    final_fns = nth(1, pk)
    data = nth(2, pk)
    if (xa_list_len(final_fns) >= 64):
        return xa_air_m4b_finish_hmod_par(final_cmod, top_fn, None, final_fns, data, chk)
    else:
        _c = xa_air_run_deferred_chk(chk)
        return xa_air_m4b_finish_hmod(final_cmod, top_fn, None, None, True, xa_air_mk_mod("module", data, final_fns, ["target-independent"]))

# Lower once and apply the `-O2` inline plan, returning `(cmod fns data)`; shared by the stock and checked builds so
# both inline identically. The plan gains the raw worker of each dual-entry candidate (xa-air-m4b-inline-plan-duals).
def xa_air_m4b_o2_inline_pick(cmod, plan0, top_fn):
    sr = xa_air_l_scan_cmod(cmod, top_fn, None)
    sigs = (raise_err(tail(sr)) if al_truthy(xa_air_err_p(sr)) else nth(0, tail(sr)))
    plan = xa_air_m4b_inline_plan_duals(map_keys(plan0), sigs, plan0)
    defs = nth(1, tail(sr))
    pure_clo = xa_air_l_cmod_pure_clo_p(cmod, True)
    hd = xa_air_m4b_lower_defs_par(defs, sigs, top_fn, pure_clo)
    fns = xa_air_l_tag_mod_locals(head(hd), cmod, top_fn, None)
    data = tail(hd)
    kinds = xa_air_opt_h_inline_build_data_kinds(data, {})
    ct = xa_air_m4b_inline_final_cands(
        xa_air_m4b_inline_air_candidates(fns, plan, sigs, kinds, xa_air_l_build_fn_map(fns, {}), {}),
        plan
    )
    picked = (
        cons(cmod, xa_air_opt_h_inline_m4b_fns(fns, kinds))
        if al_num_eq(al_len(head(ct)), 0)
        else xa_air_m4b_inline_phases(cmod, fns, ct, plan, kinds)
    )
    return [head(picked), tail(picked), data]

# Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
# it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
# Uses single-pass AIR-H inlining + parallel fused codegen at `-O2` when private inline candidates exist.
# !caps: (!jit !try)
def xa_compile_air_m4b_cmod_elf(cmod, prof):
    return xa_compile_air_m4b_cmod_elf_chk(cmod, prof, None)

# Single-pass `-O1` optimizer driver: lowers once, applies bounded tiny leaf `def-` inlining and closed-world in-place
# `_rmv` unboxing + `raw-mv` promotion, and compiles once (parallel LPT codegen for >= 64 functions).
def xa_air_m4b_o1_opt_single_pass(cmod, plan0, chk):
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0)
    pk = xa_air_m4b_o1_opt_pick(cmod, plan0, top_fn)
    final_cmod = nth(0, pk)
    final_fns = nth(1, pk)
    data = nth(2, pk)
    if (xa_list_len(final_fns) >= 64):
        return xa_air_m4b_finish_hmod_par(final_cmod, top_fn, None, final_fns, data, chk)
    else:
        _c = xa_air_run_deferred_chk(chk)
        return xa_air_m4b_finish_hmod(final_cmod, top_fn, None, None, True, xa_air_mk_mod("module", data, final_fns, ["target-independent"]))

# Lower once and apply `-O1` strictly trap-free tiny leaf inlining (without shaking helpers or cloning generic local
# wrappers) plus closed-world in-place `_rmv` `f64` slot unboxing and `raw-mv` promotion. Returns `(cmod fns data)`.
def xa_air_m4b_o1_opt_pick(cmod, plan0, top_fn):
    sr = xa_air_l_scan_cmod(cmod, top_fn, None)
    sigs = (raise_err(tail(sr)) if al_truthy(xa_air_err_p(sr)) else nth(0, tail(sr)))
    plan = (
        plan0
        if al_num_eq(al_len(plan0), 0)
        else xa_air_m4b_inline_plan_duals(map_keys(plan0), sigs, plan0)
    )
    defs = nth(1, tail(sr))
    pure_clo = xa_air_l_cmod_pure_clo_p(cmod, True)
    hd = xa_air_m4b_lower_defs_par(defs, sigs, top_fn, pure_clo)
    fns0 = xa_air_l_tag_mod_locals(head(hd), cmod, top_fn, None)
    data = tail(hd)
    kinds = xa_air_opt_h_inline_build_data_kinds(data, {})
    cands0 = (
        {}
        if al_num_eq(al_len(plan), 0)
        else xa_air_m4b_inline_air_candidates(fns0, plan, sigs, kinds, xa_air_l_build_fn_map(fns0, {}), {})
    )
    cp = (
        cons({}, {})
        if al_num_eq(al_len(cands0), 0)
        else xa_air_m4b_o1_leaf_cands(map_keys(cands0), cands0, plan, {}, {})
    )
    cands = head(cp)
    micro = tail(cp)
    fns1 = (
        fns0
        if al_num_eq(al_len(cands), 0)
        else (
            lambda thin:
                (
                    lambda room:
                        (
                            lambda p1:
                                (
                                    lambda p2:
                                        (xa_air_m4b_f64_clean_changed(fns0, nth(0, p2), kinds, None) if al_truthy(nth(2, p2)) else fns0)
                                )((
                                        p1
                                        if al_num_eq(al_len(micro), 0)
                                        else xa_air_m4b_thin_pass(nth(0, p1), micro, xa_air_m4b_name_set(map_keys(micro), {}), None, nth(1, p1), nth(2, p1), None)
                                    ))
                        )(xa_air_m4b_thin_pass(fns0, cands, thin, True, room, None, None))
                )(al_wrap((al_wrap((15 * al_wrap((xa_air_m4b_fns_insts(fns0, 0) + 200)))) // 1000)))
        )(xa_air_m4b_name_set(map_keys(cands), {}))
    )
    fns1b = (
        xa_air_opt_h_inline_local_fns(fns1, map_put(kinds, sym("keep-frames"), True))
        if (xa_list_len(fns1) < 64)
        else fns1
    )
    fns2 = xa_air_ipa_plist_mod(xa_air_m4b_o1_unbox_rmv_fns(fns1b, kinds), kinds)
    return [cmod, fns2, data]

# `xa-compile-air-m4b-cmod-elf` with a pending deferred frontend type check `chk` (or `nil`), which runs as a task of
# the parallel codegen wave, or before codegen on the sequential paths. A `--caps` build inlines like any other: the
# frontend has already checked the whole program against its grant, and every inlinee is capability-free
# (xa-air-m4b-inline-capfree-p); only the sandbox (whose step budget counts calls) keeps its calls.
# !caps: (!jit !try)
def xa_compile_air_m4b_cmod_elf_chk(cmod, prof, chk):
    o2 = xa_cmod_o2_p(cmod)
    can_opt = (
        al_bool((not al_truthy(xa_cmod_sandbox_p(cmod)))) and
        al_bool((not al_truthy(xa_air_m4b_no_inline_p(cmod, prof))))
    )
    n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod)) + xa_list_len(xa_cmod_xcmtops(cmod))))
    o1_small_p = (
        (
            (al_bool((n_f0 < 64)) and al_bool((not al_truthy(xa_air_m4b_pre_jit_p(cmod)))))
            if al_truthy(can_opt)
            else None
        )
        if (not al_truthy(o2))
        else None
    )
    plan = (xa_air_m4b_inline_plan(cmod) if (al_truthy(o2) and al_truthy(can_opt)) else (xa_air_m4b_o1_inline_plan(cmod) if al_truthy(o1_small_p) else {}))
    if (al_truthy(o2) and (al_len(plan) > 0)):
        return xa_air_m4b_o2_inline_single_pass(cmod, plan, chk)
    elif (al_truthy(o1_small_p) and ((al_len(plan) > 0) or al_truthy(xa_air_m4b_o1_has_rmv_p(cmod)))):
        return xa_air_m4b_o1_opt_single_pass(cmod, plan, chk)
    else:
        return xa_compile_air_m4b_cmod_elf_plan(cmod, prof, chk)

# Emit the M4b pipeline using LPT-balanced parallel fused chunks and single-wave RT overlap when JIT is detected; a
# pending deferred type check `chk` rides the codegen wave, else runs before sequential codegen. Only the sandbox
# selects the sequential uninlined path; a `--caps` grant changes no code generation.
# !caps: (!jit !try)
def xa_compile_air_m4b_cmod_elf_plan(cmod0, prof, chk):
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))))
    sb = xa_cmod_sandbox_p(cmod0)
    no_inl = xa_air_m4b_no_inline_p(cmod0, prof)
    inline_p = (
        (al_bool((no_inl is None)) and al_bool((sb is None)))
        if al_truthy(xa_cmod_o2_p(cmod0))
        else None
    )
    wp_p = (
        (
            al_or(
                xa_air_wproof_module_proposals_p(cmod0),
                lambda: (
                    (
                        (xa_air_pwf_utbl_pvec_p(xa_cmod_utbl(cmod0)) if (n_f0 <= 2048) else None)
                        if (prof is None)
                        else None
                    )
                    if al_truthy(xa_cmod_o2_p(cmod0))
                    else None
                )
            )
            if (n_f0 >= 64)
            else None
        )
        if (sb is None)
        else None
    )
    par_fused_p = (al_bool((sb is None)) and (al_bool((n_f0 >= 64)) and al_bool((wp_p is None))))
    if al_truthy(par_fused_p):
        sr = xa_air_l_scan_cmod(cmod0, top_fn, None)
        fn_lbl_map0 = xa_be_x64_fpx_label_map(xa_air_add_scan_def_lbls(sr, xa_air_build_fn_lbl_map(cmod0, top_fn)))
        if al_truthy(xa_air_err_p(sr)):
            raise RuntimeError(tail(sr))
        else:
            fn_sigs = nth(0, tail(sr))
            d_sp = xa_air_split_top_defs(nth(1, tail(sr)), top_fn, None, None)
            defs = head(d_sp)
            top_defs = tail(d_sp)
            pre_jit_p = xa_air_m4b_pre_jit_p(cmod0)
            cmodp = xa_par_preintern_loop(
                xa_cmod_xcmtops(cmod0),
                xa_par_preintern_defuns(xa_cmod_xcmfunord(cmod0), cmod0)
            )
            cmodw = xa_air_m4b_worker_cmod(cmodp, prof)
            id0 = xa_cmod_xcmid(cmodp)
            bclo_tbl = (None if al_truthy(pre_jit_p) else xa_air_rt_bclo_table())
            target = xa_air_ra_target_x64()
            pure_clo = xa_air_l_cmod_pure_clo_p(cmod0, True)
            nchunks = xa_air_choose_nchunks(xa_list_len(defs), pre_jit_p)
            o1_par_p = (
                al_bool((not al_truthy(xa_cmod_o2_p(cmod0)))) and
                (al_bool((sb is None)) and (al_bool((no_inl is None)) and al_bool((not al_truthy(pre_jit_p)))))
            )
            o1_prep = (
                xa_air_m4b_o1_par_prep(cmod0, fn_sigs, defs, top_defs, top_fn, pure_clo, nchunks)
                if al_truthy(o1_par_p)
                else None
            )
            u_chunks = (
                xa_air_lpt_partition(xa_air_weight_defs_loop(defs, None), nchunks)
                if (o1_prep is None)
                else nth(0, o1_prep)
            )
            has_rc = (nth(1, o1_prep) if (not (o1_prep is None)) else None)
            o1_std_ctx = (
                [nth(2, o1_prep), nth(3, o1_prep), nth(4, o1_prep), None, None]
                if ((not (o1_prep is None)) and (al_len(nth(2, o1_prep)) > 0))
                else None
            )
            o1_rmv_ctx = (
                [nth(2, o1_prep), nth(3, o1_prep), nth(4, o1_prep), True, nth(5, o1_prep)]
                if al_truthy(has_rc)
                else None
            )
            wopts = (
                [pre_jit_p, prof, inline_p, pure_clo, bclo_tbl, target]
                if (o1_std_ctx is None)
                else [pre_jit_p, prof, inline_p, pure_clo, bclo_tbl, target, o1_std_ctx]
            )
            wopts_rc = (
                wopts
                if (o1_rmv_ctx is None)
                else [pre_jit_p, prof, inline_p, pure_clo, bclo_tbl, target, o1_rmv_ctx]
            )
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
                u_tasks = (
                    cons(
                        [0, (id0 + 10000000), 1000000, head(u_chunks), cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts_rc],
                        xa_air_m4b_mk_def_tasks(tail(u_chunks), 1, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts, None, None)
                    )
                    if al_truthy(has_rc)
                    else xa_air_m4b_mk_def_tasks(u_chunks, 0, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts, None, None)
                )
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
                wave = xa_air_m4b_pmap_fused(all_tasks, sym("def"), chk, None)
                raw_vec = head(wave)
                top_raw = (al_at(raw_vec, k_user) if al_truthy(has_top) else None)
                unp0 = xa_air_m4b_unpack_fused_loop(raw_vec, 0, k_user, None, pre_jit_p, {}, None, {}, None, 0)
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
                qs_roots = xa_air_m4b_qs_roots(nth(4, unp))
                cmod_bclos = (None if al_truthy(jit_chunks) else xa_air_m4b_cmod_bclos_tbl(cmodp, bclo_tbl))
                bclo_refs0 = (None if al_truthy(jit_chunks) else xa_air_m4b_merge_bclos(chunk_bclos, cmod_bclos))
                uses_jit_p = (jit_chunks if al_truthy(jit_chunks) else xa_air_m4b_any_full_runtime_ref_p(bclo_refs0))
                jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmodp)
                cmod_rt0 = xa_cmod_upd(cmodp, _id, (id0 + ((k_user + 3) * 10000000)))
                s2 = xa_air_m4b_stage2_rt_prep_tbl(u_refs, cmod_rt0, uses_jit_p, bclo_refs0, qs_roots, jit_note_p, None, True, bclo_tbl)
                cmod0d = nth(0, s2)
                sst2 = nth(1, s2)
                bclo_refs = nth(2, s2)
                jit_syms = nth(3, s2)
                pos0 = head(sst2)
                pad0 = xa_align16_pad(pos0)
                pos0a = al_wrap((pos0 + pad0))
                acc0a = xa_push_nops(pad0, nth(2, sst2))
                fpr = xa_par_merge_chunks_opts(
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
                    True
                )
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
                    else xa_air_m4b_merge_bclos(bclo_refs, xa_air_m4b_cmod_bclos_tbl(modf, bclo_tbl))
                )
                udata = xa_air_m4b_user_data_qs(modf, tail(iq))
                rtdata = xa_air_m4b_rt_data_for_live_tbl(bclo_refs_f, jit_syms, uses_jit_p, sstf, udata, bclo_tbl)
                return xa_dwarf_finish_elf(
                    modf,
                    sstf,
                    rtdata,
                    udata,
                    (("M4B_X64_" + "JIT_V01") if al_truthy(jit_note_p) else None)
                )
    elif al_truthy(wp_p):
        return xa_air_m4b_wproof_route(cmod0, top_fn, prof, chk)
    else:
        _c = xa_air_run_deferred_chk(chk)
        lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["module", True, None])
        hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
        return xa_air_m4b_finish_hmod(cmod0, top_fn, prof, inline_p, no_inl, hmod)

# Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data.
def xa_air_m4b_finish_hmod(cmod0, top_fn, prof, inline_p, no_inl, hmod):
    return xa_air_m4b_finish_hmod_ir(cmod0, top_fn, prof, inline_p, no_inl, hmod, None)

# Verify the fully optimized module before emission and request post-RA checks for every user function.
def xa_air_m4b_finish_hmod_ir(cmod0, top_fn, prof, inline_p, no_inl, hmod, verify_ir):
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    hfuncs0 = xa_air_mod_funcs(hmod)
    mod_data = xa_air_mod_data(hmod)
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
    lfuncs0 = xa_air_mod_funcs(lmod0)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs0, fn_lbl_map0, 0)
    cmod0b = xa_air_preintern_data_loop(mod_data, xa_air_emit_lam_clos(lfuncs0, fn_lbl_map, top_fn, cmod0))
    lmod = (
        lmod0
        if (prof is None)
        else xa_air_mk_mod(
            xa_air_mod_name(lmod0),
            xa_air_mod_data(lmod0),
            xa_air_attach_prof_fids_loop(lfuncs0, xa_cmod_xcmfuns(cmod0b), top_fn, None),
            xa_air_mod_attrs(lmod0)
        )
    )
    _verify = (xa_air_m4b_verify_user(lmod) if al_truthy(verify_ir) else True)
    bclo_tbl = xa_air_rt_bclo_table()
    bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b)
    uses_jit_p = xa_air_m4b_mod_uses_jit_p(lmod, bclo_refs0)
    jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmod0b)
    s2 = xa_air_m4b_stage2_rt_opts_tbl(lmod, cmod0b, uses_jit_p, bclo_refs0, jit_note_p, bclo_tbl)
    cmod0d = nth(0, s2)
    sst2 = nth(1, s2)
    bclo_refs = nth(2, s2)
    jit_syms = nth(3, s2)
    ipr = (
        xa_air_m4b_stage3_verified(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod0d, top_fn, sst2)
        if al_truthy(verify_ir)
        else xa_air_m4b_stage3_compile(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod0d, top_fn, sst2)
    )
    modf = head(ipr)
    sstf = tail(ipr)
    bclo_refs_f = (
        bclo_refs
        if al_truthy(uses_jit_p)
        else xa_air_m4b_merge_bclos(bclo_refs, xa_air_m4b_cmod_bclos_tbl(modf, bclo_tbl))
    )
    udata = xa_build_user_data_pooled(modf)
    rtdata = xa_air_m4b_rt_data_for_live_tbl(bclo_refs_f, jit_syms, uses_jit_p, sstf, udata, bclo_tbl)
    return xa_dwarf_finish_elf(
        modf,
        sstf,
        rtdata,
        udata,
        (("M4B_X64_" + "JIT_V01") if al_truthy(jit_note_p) else None)
    )

# Emit checked functions and top-level initialization in the same order as the stock ELF path.
# Compile user AIR-L functions with the verified single-threaded IR pipeline, returning `(list modf sstf user-irs pre-init)`.
# local
def xa_air_m4b_stage3_verified_irs(funcs, fn_lbl_map, data_map, cmod, top_fn, sst):
    split = xa_air_split_top_fn(funcs, top_fn, xa_cmod_xcmfuns(cmod), None, None)
    tgt = xa_air_ra_target_x64()
    user = xa_obj_x64_compile_fns_td_ir(head(split), fn_lbl_map, data_map, cmod, tgt, None, True, None)
    top = xa_obj_x64_compile_fns_td_ir(tail(split), fn_lbl_map, data_map, head(user), tgt, None, True, None)
    init = xa_air_m4b_compile_init_program(head(top), top_fn, xa_air_stream_irs(tail(user), sst))
    return [
        head(init),
        xa_air_stream_irs(tail(top), tail(init)),
        xa_append_fast(tail(user), tail(top)),
        head(top)
    ]

# local
def xa_air_m4b_stage3_verified(funcs, fn_lbl_map, data_map, cmod, top_fn, sst):
    r = xa_air_m4b_stage3_verified_irs(funcs, fn_lbl_map, data_map, cmod, top_fn, sst)
    return cons(nth(0, r), nth(1, r))

# A distinct native ELF entry prevents older compilers from silently accepting a verified build request.
# !caps: (!jit !io !fs-ro !try)
def xa_compile_air_elf_verified(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, a64, dbg):
    if (xa_cli_verify_ir_p() is None):
        raise RuntimeError("Missing --verify-ir for the verified ELF entry")
    elif (al_truthy(a64) and al_truthy(dbg)):
        return xa_compile_air_a64_elf_dbg(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, dbg)
    elif al_truthy(a64):
        return xa_be_a64_build_elf_from_air_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn)
    elif al_truthy(dbg):
        return xa_compile_air_m4b_elf_dbg(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, dbg)
    else:
        return xa_compile_air_m4b_elf_full_prof(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn)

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
    return xa_compile_air_m4b_cmod_elf(xa_air_prep_cmod_core(
        forms,
        "all",
        True,
        None,
        True,
        None,
        None,
        None,
        True,
        tc_mode,
        None,
        True,
        None
    ), None)

# Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary (string <= 32 MiB, or chunk list > 32 MiB).
# !caps: (!jit !io !try)
def xa_compile_air_m4b_elf(forms):
    packed = xa_compile_air_m4b_elf_packed(forms)
    return xa_chunks_to_hex_safe(tail(packed))

# Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
# no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
def xa_daemon_prefix():
    return None

# Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
# prefix is unused).
# !caps: (!jit !io !try)
def xa_daemon_compile(forms, _pfx):
    return xa_compile_air_m4b_elf_packed(forms)

# Resolve stub `(name . kind)` pairs against the final label table `tbl` into `(name kind start-va nil)`.
# local
def xa_m4b_img_stubs(pairs, tbl, acc):
    if (pairs is None):
        return acc
    else:
        nm = head(head(pairs))
        va = xa_lbl_get_val(nm, tbl)
        return xa_m4b_img_stubs(tail(pairs), tbl, (cons([nm, sym("stub"), va, None], acc) if numberp(va) else acc))

# Resolve linked runtime routine names in `[4194496, code-end-va)` against `tbl` and the whole-runtime `fpre` table.
# local
def xa_m4b_img_rts(rnames, fpre, tbl, code_end_va, seen, acc):
    if (rnames is None):
        return acc
    else:
        nm = head(rnames)
        va = xa_lbl_get_val(nm, tbl)
        if (numberp(va) and (va >= 4194496) and (va < code_end_va) and (not (nm in seen))):
            return xa_m4b_img_rts(tail(rnames), fpre, tbl, code_end_va, map_put(seen, nm, True), cons([nm, sym("rt"), va, al_bool((not (xa_sb_get_val(nm, fpre) is None)))], acc))
        else:
            return xa_m4b_img_rts(tail(rnames), fpre, tbl, code_end_va, seen, acc)

# Resolve user AIR-L functions against `fn-lbl-map` and `tbl` into `(lbl 'user start-va air-name)`.
# local
def xa_m4b_img_users(lfuncs, fn_lbl_map, tbl, seen, acc):
    if (lfuncs is None):
        return acc
    else:
        nm = xa_air_fn_name(head(lfuncs))
        ent = fn_lbl_map.get(nm)
        lbl = (head(ent) if pairp(ent) else None)
        va = (xa_lbl_get_val(lbl, tbl) if stringp(lbl) else None)
        if (numberp(va) and (not (lbl in seen))):
            return xa_m4b_img_users(tail(lfuncs), fn_lbl_map, tbl, map_put(seen, lbl, True), cons([lbl, sym("user"), va, nm], acc))
        else:
            return xa_m4b_img_users(tail(lfuncs), fn_lbl_map, tbl, seen, acc)

# Collect all top-level tiled items (stubs, runtime routines, user functions, `xa_init_program`) for `(rt-air-v1 ...)`.
# local
def xa_m4b_img_collect_items(tramp_ir, stub_ir, rt_kept_map, lfuncs, fn_lbl_map, fpre, tbl, code_end_va):
    s0 = xa_m4b_ir_top_labels(tramp_ir, sym("stub"), {}, None)
    s1 = xa_m4b_ir_top_labels(stub_ir, sym("stub"), head(s0), tail(s0))
    s2 = (
        cons(cons("xa_init_program", sym("stub")), tail(s1))
        if numberp(xa_lbl_get_val("xa_init_program", tbl))
        else tail(s1)
    )
    seen1 = map_put(head(s1), "xa_init_program", True)
    a0 = xa_m4b_img_stubs(s2, tbl, None)
    rnames = (None if (rt_kept_map is None) else map_keys(rt_kept_map))
    a1 = xa_m4b_img_rts(rnames, fpre, tbl, code_end_va, seen1, a0)
    return xa_m4b_img_users(lfuncs, fn_lbl_map, tbl, seen1, a1)

# Compile `forms` to a verified production M4b x86-64 ELF at `elf-path` and write its matching `(rt-air-v1 ...)`
# AIR-H/AIR-L/MIR verification dump to `dump-path` for offline `alien-ir-verify --image` verification.
# !caps: (!fs-rw !jit !io !try)
def xa_dump_air_m4b_image_to(forms, elf_path, dump_path, o2):
    cmod0 = xa_xao_cmod_fp_contract(xa_air_prep_cmod_opts(forms, "all", True, None, True, o2, None, None, True))
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["module", True, None])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    mod_data = xa_air_mod_data(hmod)
    data_map = xa_air_build_data_map_loop(mod_data, {})
    lmod = xa_air_opt_compile_hmod(None, hmod)
    lfuncs = xa_air_mod_funcs(lmod)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0)
    cmod0b = xa_air_preintern_data_loop(mod_data, xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0))
    _verify = xa_air_m4b_verify_user(lmod)
    bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b)
    bclo_tbl = xa_air_rt_bclo_table()
    index = xa_comp_tmpl_index(xa_air_m4b_tmpl_texts())
    u_refs = xa_air_rt_shake_scan_mod_fns(lfuncs, None)
    q_roots = xa_air_m4b_mod_init_roots(lfuncs, mod_data)
    raw = xa_air_m4b_select_rt_raw_prep(u_refs, cmod0b, None, bclo_refs0, q_roots, bclo_tbl, index, None, True)
    cli_main_p = xa_air_m4b_main_export_p(cmod0b)
    tramp_ir = xa_air_m4b_trampoline_ir_mask(xa_air_m4b_tramp_mask_from_kept(cli_main_p, nth(4, raw), u_refs, bclo_refs0))
    stub_ir = xa_air_m4b_nonjit_stubs_ir(nth(4, raw))
    sst1a = xa_stream_add_ir(tramp_ir, 4194304, xa_stream_new(xa_elf_code_off(), None))
    sst1 = (sst1a if (stub_ir is None) else xa_stream_add_ir(stub_ir, 4194304, sst1a))
    rpr = xa_air_par_lower_compile_rt(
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
    )
    sst2a = nth(1, rpr)
    sst2 = [head(sst2a), xa_m4b_apply_zero_stub_lbls(xa_air_rt_zero_stub_alts(), nth(1, sst2a)), nth(2, sst2a)]
    bclo_refs = (
        xa_air_m4b_merge_bclos(bclo_refs0, xa_air_rt_bclo_refs_from_lists(nth(2, rpr), head(nth(5, raw))))
        if pairp(nth(5, raw))
        else xa_air_m4b_merge_bclos(
            bclo_refs0,
            xa_air_rt_bclo_refs_from_fn_lists(nth(2, rpr), nth(0, raw), None, bclo_tbl)
        )
    )
    ipr3 = xa_air_m4b_stage3_verified_irs(lfuncs, fn_lbl_map, data_map, nth(0, rpr), top_fn, sst2)
    modf = nth(0, ipr3)
    sstf = nth(1, ipr3)
    user_irs = nth(2, ipr3)
    pre_init = nth(3, ipr3)
    init_quos = reverse(xa_cmod_xcmquos(pre_init))
    init_args = [
        xa_cmod_xcmid(pre_init),
        top_fn,
        al_bool((not (xa_cmod_xcmtops(pre_init) is None))),
        reverse(xa_cmod_xcmsymord(pre_init)),
        reverse(xa_cmod_xcmbigord(pre_init)),
        (None if (init_quos is None) else reverse(xa_cmod_xcmstrord(pre_init))),
        init_quos
    ]
    jtbl_m = xa_m4b_jtbls_to_map(xa_dump_air_mir_extract_jtbls(xa_cmod_xcmdata(modf), None, None, {}, None), {})
    bclo_refs_f = xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf))
    udata = xa_build_user_data_pooled(modf)
    rtdata = xa_air_m4b_rt_data_for_live(bclo_refs_f, None, None, sstf, udata)
    bsssize = 0
    parts = xa_stream_finish_elf_parts(sstf, rtdata, udata, bsssize, None)
    elf_bytes = xa_chunks_to_bytes(tail(al_at(parts, 0)))
    _welf = xa_obj_write_file(elf_path, elf_bytes)
    tbl3 = al_at(parts, 1)
    fpre = xa_be_x64_fpx_user_table()
    raw_items = xa_m4b_img_collect_items(tramp_ir, stub_ir, nth(4, raw), lfuncs, fn_lbl_map, fpre, tbl3, al_wrap((4194304 + al_at(parts, 2))))
    core_roots = xa_air_rt_compact_core_roots()
    err_roots = xa_air_m4b_tmpl_err_roots(core_roots, None)
    ctx = [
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
    ]
    smir = xa_m4b_fmt_user_mir_irs(
        user_irs,
        lfuncs,
        fn_lbl_map,
        jtbl_m,
        xa_cmod_xcmdata(modf),
        cons("(\n", None)
    )
    dump = xa_cat5(
        xa_cat5(
            "(",
            xa_be_x64_mir_dump_root(),
            (" \"air-m4b-o2\"" if al_truthy(o2) else " \"air-m4b\""),
            "\n",
            xa_air_print_mod(hmod)
        ),
        "\n",
        xa_air_print_mod(lmod),
        "\n",
        xa_cat3(smir, xa_be_x64_mir_dump_rt_air(ctx), ")\n")
    )
    write_file(dump_path, dump)
    return "OK"

