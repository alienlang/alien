% [Alien pure view (erlang) | 72 fns, 0 structs | 8 effectful]
-module(alien_mod).
-export([xa_air_lean_code_loop/5, xa_air_lean_concat_rev/2, xa_air_lean_label_sets/3, xa_air_lean_str_ops/2, xa_air_lean_seed_ext/4, xa_dump_air_lean_core/2, xa_dump_air_lean_to/2, xa_dump_air_lean_o2_to/2, xa_air_compile_fns_tgt_loop/7, xa_air_compile_fns_loop/6, xa_air_par_compile_chunk_loop/10, xa_air_par_compile_chunk/1, xa_air_rr_deal_loop/4, xa_air_rr_build_chunks_loop/11, xa_air_split_chunks_rr/9, xa_air_strip_cmod_worker/2, xa_air_par_compile_fns/7, xa_air_par_rt_compile_one/7, xa_air_par_rt_lower_compile_loop/12, xa_air_par_rt_lower_compile_chunk/1, xa_air_rr_unchunk_loop/5, xa_air_rr_chunk_vecs_loop/3, xa_comp_tmpl_skip_to_sp/3, xa_comp_tmpl_words/4, xa_comp_tmpl_run_tail/5, xa_comp_tmpl_run_direct/6, xa_comp_tmpl_pieces/5, xa_comp_tmpl_shard/5, xa_comp_tmpl_index_loop/6, xa_comp_tmpl_index/1, xa_comp_tmpl_defs/8, xa_comp_tmpl_code/9, xa_comp_tmpl_link_fast/7, xa_comp_rt_reg_entry_key_names/2, xa_comp_rt_reg_alias_keys/2, xa_comp_rt_full_fast_loop/4, xa_comp_rt_full_fast/0, xa_comp_rt_tmpl_starts/4, xa_comp_rt_tmpl_chunk_loop/9, xa_comp_rt_par_tmpl_chunk/1, xa_comp_rt_build_tmpl_tasks/9, xa_air_par_lower_compile_rt/10, xa_air_par_vhl_list/4, xa_air_split_chunks_loop/13, xa_air_par_lower_chunk/1, xa_air_merge_lower_chunks/4, xa_air_top_fn_p/3, xa_air_split_top_fn/5, xa_air_split_top_defs/4, xa_air_compile_top_irs/6, xa_air_stream_irs/2, xa_air_merge_chunk_cmod/2, xa_air_append_chunk_code/3, xa_compile_air_a64_to_elf_full_prof/8, xa_compile_air_a64_to_elf_full/5, xa_compile_air_a64_to_elf_packed/1, xa_compile_air_a64_to_elf_o2/1, xa_compile_air_a64_to_elf/1, xa_air_m4b_data_tstr/3, xa_air_m4b_data_bclos/3, xa_air_m4b_data_z/3, xa_air_m4b_rt_data_scalars/1, xa_air_m4b_rt_data_cstrs/1, xa_air_m4b_rt_jsym_strs/3, xa_air_m4b_rt_jsym_ents/3, xa_air_m4b_rt_symtab_onto/2, xa_asm_lbl/2, xa_air_m4b_collect_data_lbls/2, xa_air_m4b_rt_data_opts/2, xa_air_m4b_rt_data_pal/0, xa_air_m4b_rt_data_pal_for/1]).

%% Compile each AIR-L function through the x86-64 backend as the shipped build does (peephole, normalize), returning
%% the reversed list of per-function instruction chunks.
xa_air_lean_code_loop(Funcs, FnLblMap, DataMap, Cmod, Acc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> Acc;
        false ->
            Afn = al_car(Funcs),
            Res = xa_be_x64_compile_fn_opts(Afn, FnLblMap, DataMap, Cmod, nil, true),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    NewCmod = al_nth(1, Payload),
                    Opt = xa_peephole_for_mod(al_nth(0, Payload), NewCmod),
                    xa_air_lean_code_loop(al_cdr(Funcs), FnLblMap, DataMap, NewCmod, al_cons(xa_norm_insts(Opt), Acc))
            end
    end.

%% Concatenate reversed per-function chunks into one forward instruction stream.
xa_air_lean_concat_rev(Chunks, Acc) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> Acc;
        false -> xa_air_lean_concat_rev(al_cdr(Chunks), xa_append_fast(al_car(Chunks), Acc))
    end.

%% Record every string operand of insts as a referenced name and every `(0 lbl)` as a defined label, returning
%% `(refs . defs)` sets (non-label strings such as condition codes are harmless extra references).
xa_air_lean_label_sets(Insts, Refs, Defs) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> al_cons(Refs, Defs);
        false ->
            Ins = al_car(Insts),
            case ((al_car(Ins) =:= 0) andalso is_list(al_nth(1, Ins))) of
                true -> xa_air_lean_label_sets(al_cdr(Insts), Refs, xa_sb_put(al_nth(1, Ins), true, Defs));
                false -> xa_air_lean_label_sets(al_cdr(Insts), xa_air_lean_str_ops(al_cdr(Ins), Refs), Defs)
            end
    end.

%% Add the string operands of one instruction to the reference set.
xa_air_lean_str_ops(Ops, Refs) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Refs;
        false -> case is_list(al_car(Ops)) of
            true -> xa_air_lean_str_ops(al_cdr(Ops), xa_sb_put(al_car(Ops), true, Refs));
            false -> xa_air_lean_str_ops(al_cdr(Ops), Refs)
        end
    end.

%% Seed the label table with a distinct 16-byte-spaced address past the code region for every referenced name the
%% stream does not define (runtime routines, data and runtime-template labels), so external branches stay rel32.
xa_air_lean_seed_ext(Names, Defs, Va, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Tbl;
        false -> case al_truthy(xa_sb_has_p(al_car(Names), Defs)) of
            true -> xa_air_lean_seed_ext(al_cdr(Names), Defs, Va, Tbl);
            false -> xa_air_lean_seed_ext(al_cdr(Names), Defs, al_wrap((Va + 16)), xa_lbl_put(al_car(Names), Va, Tbl))
        end
    end.

%% Lower forms through the shaken `air-m4b` x86-64 pipeline (`-O1` or `-O2`), relax the user code exactly like the
%% ELF writer, and render every MIR instruction as a Lean 4 `RawEncCheck` obligation (`.invalidOp` fails closed for
%% any opcode the model does not cover).
% !caps: (!jit !io !try)
xa_dump_air_lean_core(Forms, O2) ->
    Cmod0 = xa_air_prep_cmod_opts(Forms, "all", true, nil, true, O2, nil, nil, true),
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Lr = xa_air_l_lower_mod_cmod_opts(Cmod0, TopFn, ["module", true, nil]),
    Hmod = case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false -> al_cdr(Lr)
    end,
    DataMap = xa_air_build_data_map_loop(xa_air_mod_data(Hmod), #{}),
    Lmod = xa_air_opt_compile_hmod(nil, Hmod),
    Lfuncs = xa_air_mod_funcs(Lmod),
    FnLblMap = xa_air_reg_lifted_lams_loop(Lfuncs, FnLblMap0, 0),
    Cmod0b = xa_air_emit_lam_clos(Lfuncs, FnLblMap, TopFn, Cmod0),
    Code = xa_air_lean_concat_rev(xa_air_lean_code_loop(Lfuncs, FnLblMap, DataMap, Cmod0b, nil), nil),
    Sets = xa_air_lean_label_sets(Code, #{}, #{}),
    Seed = xa_air_lean_seed_ext(maps:keys(al_car(Sets)), al_cdr(Sets), 71303168, nil),
    Rel = xa_relax_code_chunk(Code, xa_elf_code_off(), 4194304, Seed),
    Tbl = al_nth(1, Rel),
    _Th1 = nil,
    _Th2 = xa_lean_collect_ir_raw(al_nth(2, Rel), xa_elf_code_off(), 4194304, Tbl, _Th1),
    _Th3 = lists:reverse(_Th2),
    xa_lean_format_live_ir(_Th3).

%% Compile forms through AIR at `-O1` and write the generated Lean 4 live-IR verification module to `out-path`.
% !caps: (!fs-rw !jit !io !try)
xa_dump_air_lean_to(Forms, OutPath) ->
    Src = xa_dump_air_lean_core(Forms, nil),
    _ = write_file(OutPath, Src),
    "OK".

%% Compile forms through AIR at `-O2` and write the generated Lean 4 live-IR verification module to `out-path`.
% !caps: (!fs-rw !jit !io !try)
xa_dump_air_lean_o2_to(Forms, OutPath) ->
    Src = xa_dump_air_lean_core(Forms, true),
    _ = write_file(OutPath, Src),
    "OK".

%% Sequentially compile AIR-L functions with hoisted GC and no-heap-regs facts, peephole-optimize, and stream into `sst`.
% local
xa_air_compile_fns_tgt_facts_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, Sst, Target, NogcFns, NhrCtx) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> al_cons(Cmod, Sst);
        false ->
            Afn = al_car(Funcs),
            Res = xa_be_x64_compile_fn_with_facts_nhr(
                Afn,
                FnLblMap,
                DataMap,
                Cmod,
                FastRaP,
                (not al_null(xa_cmod_sandbox_p(Cmod))),
                Target,
                nil,
                NogcFns,
                NhrCtx
            ),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    IrList = al_nth(0, Payload),
                    NewCmod = al_nth(1, Payload),
                    Opt = xa_peephole_for_mod(IrList, NewCmod),
                    Nsst = xa_stream_add_fn_ir(Opt, 4194304, Sst),
                    xa_air_compile_fns_tgt_facts_loop(
                        al_cdr(Funcs),
                        FnLblMap,
                        DataMap,
                        NewCmod,
                        FastRaP,
                        Nsst,
                        Target,
                        NogcFns,
                        NhrCtx
                    )
            end
    end.

%% Sequentially compile AIR-L functions through the x86-64 AIR backend, peephole-optimize, and stream into `sst`.
xa_air_compile_fns_tgt_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, Sst, Target) ->
    xa_air_compile_fns_tgt_facts_loop(
        Funcs,
        FnLblMap,
        DataMap,
        Cmod,
        FastRaP,
        Sst,
        Target,
        xa_be_x64_compute_nogc_fns(Funcs),
        xa_be_x64_mk_nhr_ctx(Funcs, Target)
    ).

%% Sequentially compile AIR-L functions using the default x86-64 RA target.
xa_air_compile_fns_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, Sst) ->
    xa_air_compile_fns_tgt_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, Sst, xa_air_ra_target_x64()).

%% Worker inner loop compiling one slice of AIR-L functions into a chunk-relative x86-64 byte stream and label list.
xa_air_par_compile_chunk_loop(Funcs, FnLblMap, DataMap, Mod, FastRaP, Sst, Sdefs, Target, NogcFns, NhrCtx) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> [Mod, Sst, Sdefs];
        false ->
            Afn = al_car(Funcs),
            Res = xa_be_x64_compile_fn_with_facts_nhr(
                Afn,
                FnLblMap,
                DataMap,
                Mod,
                FastRaP,
                (not al_null(xa_cmod_sandbox_p(Mod))),
                Target,
                nil,
                NogcFns,
                NhrCtx
            ),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    IrList = al_nth(0, Payload),
                    NewMod = al_nth(1, Payload),
                    Opt = case al_truthy(xa_cmod_sandbox_p(NewMod)) of
                        true -> xa_peephole_for_mod(IrList, NewMod);
                        false -> xa_peephole_o2(IrList)
                    end,
                    Streamed = xa_par_stream_fn(Opt, Sst, Sdefs),
                    Nsst = al_car(Streamed),
                    Nsdefs = al_cdr(Streamed),
                    xa_air_par_compile_chunk_loop(
                        al_cdr(Funcs),
                        FnLblMap,
                        DataMap,
                        xa_par_reset_code(NewMod),
                        FastRaP,
                        Nsst,
                        Nsdefs,
                        Target,
                        NogcFns,
                        NhrCtx
                    )
            end
    end.

%% Parallel x86-64 AIR codegen worker producing a 16-byte-aligned packed `i64-vec` chunk, relocations, and interned literals.
xa_air_par_compile_chunk(Task) ->
    BaseId = al_nth(0, Task),
    ChunkFuncs = al_nth(1, Task),
    Mod1b = al_nth(2, Task),
    FnLblMap = al_nth(3, Task),
    DataMap = al_nth(4, Task),
    FastRaP = al_nth(5, Task),
    Facts = al_nth(6, Task),
    NogcFns = case (is_list(Facts) andalso Facts =/= []) of
        true -> al_car(Facts);
        false -> nil
    end,
    NhrCtx = case (is_list(Facts) andalso Facts =/= []) of
        true -> al_cdr(Facts);
        false -> local
    end,
    M0 = xa_cmod_upd(
        Mod1b,
        ':code',
        nil,
        ':cold',
        nil,
        ':id',
        BaseId,
        ':lams',
        nil,
        ':symord',
        nil,
        ':strord',
        nil,
        ':bigord',
        nil,
        ':quos',
        nil,
        ':data',
        nil
    ),
    Target = xa_air_ra_target_x64(),
    Res = xa_air_par_compile_chunk_loop(
        ChunkFuncs,
        FnLblMap,
        DataMap,
        M0,
        FastRaP,
        xa_stream_new(0, nil),
        nil,
        Target,
        NogcFns,
        NhrCtx
    ),
    Mf = al_car(Res),
    Csst = al_nth(1, Res),
    Sdefs = al_nth(2, Res),
    Cpos0 = al_car(Csst),
    Cpad = xa_align16_pad(Cpos0),
    Cpos = al_wrap((Cpos0 + Cpad)),
    Cacc = xa_push_nops(Cpad, al_nth(2, Csst)),
    Packed = xa_par_pack_cacc(Cacc, 0, nil, nil),
    [
        Cpos,
        al_nth(0, Packed),
        al_nth(1, Packed),
        al_nth(2, Packed),
        Sdefs,
        xa_cmod_xcmcold(Mf),
        xa_cmod_xcmsymord(Mf),
        xa_cmod_xcmstrord(Mf),
        xa_cmod_xcmbigord(Mf),
        xa_cmod_xcmquos(Mf),
        xa_cmod_xcmdata(Mf)
    ].

%% Deterministic round-robin bucket distributor for balanced parallel compilation chunks
xa_air_rr_deal_loop(Items, K, Nworkers, Bmap) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Bmap;
        false ->
            Cur = xa_sb_get_val(K, Bmap),
            Nbmap = xa_sb_put(K, al_cons(al_car(Items), Cur), Bmap),
            Nk = al_wrap((K + 1)),
            Nk2 = case (Nk >= Nworkers) of
                true -> 0;
                false -> Nk
            end,
            xa_air_rr_deal_loop(al_cdr(Items), Nk2, Nworkers, Nbmap)
    end.

%% Pack round-robin dealt worker buckets into a vector of parallel compile tasks with disjoint label-ID ranges.
xa_air_rr_build_chunks_loop(Bmap, K, Nworkers, Id0, IdStep, A1, A2, A3, A4, A5, Acc) ->
    case (K >= Nworkers) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Task = [(Id0 + ((K + 1) * IdStep)), lists:reverse(xa_sb_get_val(K, Bmap)), A1, A2, A3, A4, A5],
            xa_air_rr_build_chunks_loop(
                Bmap,
                al_wrap((K + 1)),
                Nworkers,
                Id0,
                IdStep,
                A1,
                A2,
                A3,
                A4,
                A5,
                al_cons(Task, Acc)
            )
    end.

%% Split a worklist round-robin across `nworkers` parallel compile tasks with non-overlapping label-ID blocks.
xa_air_split_chunks_rr(Items, Nworkers, Id0, IdStep, A1, A2, A3, A4, A5) ->
    Bmap = xa_air_rr_deal_loop(Items, 0, Nworkers, #{}),
    xa_air_rr_build_chunks_loop(Bmap, 0, Nworkers, Id0, IdStep, A1, A2, A3, A4, A5, nil).

%% Drop bulky `funs`, `tops`, and `typtbl` payloads from `cmod` before cloning it to parallel workers (when profiling is off).
xa_air_strip_cmod_worker(Cmodp, Prof) ->
    case (Prof =:= nil orelse Prof =:= []) of
        true ->
            M1 = xa_cmod_upd(Cmodp, ':funs', nil, ':tops', nil),
            case al_null(xa_cmod_typtbl(M1)) of
                true -> M1;
                false -> xa_cmod_set_typtbl(M1, nil)
            end;
        false -> Cmodp
    end.

%% Compile AIR-L functions via 8-way `pmap-vec` parallelism when `>= 48` non-sandbox functions exist, else sequentially.
xa_air_par_compile_fns(Funcs, ModData, FnLblMap, DataMap, Cmod, FastRaP, Sst0) ->
    NAirFns = xa_list_len(Funcs),
    case ((NAirFns >= 48) andalso al_null(xa_cmod_sandbox_p(Cmod))) of
        true ->
            Cmodp = xa_cmod_prereg_quote_dm(DataMap, xa_air_preintern_data_loop(ModData, Cmod)),
            Cmodw = xa_air_strip_cmod_worker(Cmodp, xa_cmod_xcmprof(Cmodp)),
            Nworkers = 8,
            Id0 = xa_cmod_xcmid(Cmodp),
            Tgt0 = xa_air_ra_target_x64(),
            Facts = al_cons(xa_be_x64_compute_nogc_fns(Funcs), xa_be_x64_mk_nhr_ctx(Funcs, Tgt0)),
            Tasks = xa_air_split_chunks_rr(Funcs, Nworkers, Id0, 10000000, Cmodw, FnLblMap, DataMap, FastRaP, Facts),
            ResVec = pmap_vec(fun xa_air_par_compile_chunk/1, Tasks),
            Pos0 = al_car(Sst0),
            Pad0 = xa_align16_pad(Pos0),
            Pos0a = al_wrap((Pos0 + Pad0)),
            Acc0a = xa_push_nops(Pad0, al_nth(2, Sst0)),
            xa_par_merge_chunks_opts(
                ResVec,
                0,
                Cmodp,
                4194304,
                Pos0a,
                al_nth(1, Sst0),
                Acc0a,
                xa_cmod_xcmcold(Cmodp),
                xa_cmod_xcmsyms(Cmodp),
                xa_cmod_xcmsymord(Cmodp),
                xa_cmod_xcmstrs(Cmodp),
                xa_cmod_xcmstrord(Cmodp),
                xa_cmod_xcmbigs(Cmodp),
                xa_cmod_xcmbigord(Cmodp),
                xa_cmod_xcmquos(Cmodp),
                xa_cmod_xcmdata(Cmodp),
                true
            );
        false -> xa_air_compile_fns_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, Sst0)
    end.

%% Compile one native runtime routine on the live path, keeping the module data it emits. It compiles against an empty
%% data list, then stacks its items on `mod`'s, so FP pool reuse stays routine-local and matches its runtime template.
xa_air_par_rt_compile_one(Form, TargetS, Sigs, FnLblMap, DataMap, Mod, Target) ->
    Afn = xa_air_rt_lower_routine_sigs(Form, TargetS, Sigs),
    OldData = xa_cmod_xcmdata(Mod),
    Res = xa_be_x64_compile_fn_with_tgt(
        Afn,
        FnLblMap,
        DataMap,
        xa_cmod_upd(Mod, ':data', nil),
        nil,
        (not al_null(xa_cmod_sandbox_p(Mod))),
        Target
    ),
    case al_truthy(xa_air_err_p(Res)) of
        true -> error(al_cdr(Res));
        false ->
            Payload = al_cdr(Res),
            FnMod = al_nth(1, Payload),
            NewMod = xa_cmod_upd(FnMod, ':data', xa_append_fast(xa_cmod_xcmdata(FnMod), OldData)),
            Ir = al_car(Payload),
            Opt = case al_truthy(xa_cmod_sandbox_p(NewMod)) of
                true -> xa_peephole_for_mod(Ir, NewMod);
                false -> xa_peephole_o2(Ir)
            end,
            [Opt, xa_par_reset_code(NewMod), Afn]
    end.

%% Emit one runtime chunk in the original round-robin order, linking the preassembled template of each routine that
%% has one (index from `xa-air-m4b-tmpl-index`). Both paths start routines with alignment directives on a 16-byte
%% boundary, so a single template layout reproduces the live bytes at any chunk position.
xa_air_par_rt_lower_compile_loop(Rforms, TargetS, Sigs, BcloTbl, FnLblMap, DataMap, Mod, Sst, Sdefs, Target, Bacc, Tmpl) ->
    case (Rforms =:= nil orelse Rforms =:= []) of
        true -> [Mod, Sst, Sdefs, lists:reverse(Bacc)];
        false ->
            Form = al_car(Rforms),
            Start = xa_air_m4b_tmpl_find(Tmpl, xa_air_rt_routine_name(Form), Mod),
            case (Start =:= nil orelse Start =:= []) of
                true ->
                    Res = xa_air_par_rt_compile_one(Form, TargetS, Sigs, FnLblMap, DataMap, Mod, Target),
                    Opt = al_car(Res),
                    Sst1 = case al_truthy(xa_air_m4b_tmpl_align_p(Opt)) of
                        true -> xa_air_m4b_tmpl_align(Sst);
                        false -> Sst
                    end,
                    Nsst = xa_stream_add_fn_ir(Opt, 0, Sst1),
                    Nsdefs = xa_par_collect_str_defs(Opt, al_nth(1, Nsst), Sdefs),
                    Nbacc = case (BcloTbl =:= nil orelse BcloTbl =:= []) of
                        true -> Bacc;
                        false -> al_cons(xa_air_rt_fn_bclo_list(al_nth(2, Res), BcloTbl), Bacc)
                    end,
                    xa_air_par_rt_lower_compile_loop(
                        al_cdr(Rforms),
                        TargetS,
                        Sigs,
                        BcloTbl,
                        FnLblMap,
                        DataMap,
                        al_nth(1, Res),
                        Nsst,
                        Nsdefs,
                        Target,
                        Nbacc,
                        Tmpl
                    );
                false ->
                    Res_1 = xa_air_m4b_tmpl_link(Tmpl, Start, Mod, Sst, Sdefs),
                    xa_air_par_rt_lower_compile_loop(
                        al_cdr(Rforms),
                        TargetS,
                        Sigs,
                        BcloTbl,
                        FnLblMap,
                        DataMap,
                        al_car(Res_1),
                        al_nth(1, Res_1),
                        al_nth(2, Res_1),
                        Target,
                        case (BcloTbl =:= nil orelse BcloTbl =:= []) of
                            true -> Bacc;
                            false -> al_cons(al_nth(3, Res_1), Bacc)
                        end,
                        Tmpl
                    )
            end
    end.

%% Parallel worker fusing runtime routine lowering with x86-64 codegen; returns the `xa-air-par-compile-chunk`
%% record plus a 12th element: the chunk's per-routine builtin-closure label lists (nil when not collected).
xa_air_par_rt_lower_compile_chunk(Task) ->
    BaseId = al_nth(0, Task),
    ChunkRforms = al_nth(1, Task),
    Mod1b = al_nth(2, Task),
    FnLblMap = al_nth(3, Task),
    DataMap = al_nth(4, Task),
    Sigs = al_nth(5, Task),
    Opts = al_nth(6, Task),
    M0 = xa_cmod_upd(
        Mod1b,
        ':code',
        nil,
        ':cold',
        nil,
        ':id',
        BaseId,
        ':lams',
        nil,
        ':symord',
        nil,
        ':strord',
        nil,
        ':bigord',
        nil,
        ':quos',
        nil,
        ':data',
        nil
    ),
    Target = xa_air_ra_target_x64(),
    Res = xa_air_par_rt_lower_compile_loop(
        ChunkRforms,
        al_nth(0, Opts),
        Sigs,
        al_nth(1, Opts),
        FnLblMap,
        DataMap,
        M0,
        xa_stream_new(0, nil),
        nil,
        Target,
        nil,
        al_nth(2, Opts)
    ),
    Mf = al_nth(0, Res),
    Csst = al_nth(1, Res),
    Cpos0 = al_car(Csst),
    Cpad = xa_align16_pad(Cpos0),
    Cpos = al_wrap((Cpos0 + Cpad)),
    Cacc = xa_push_nops(Cpad, al_nth(2, Csst)),
    Packed = xa_par_pack_cacc(Cacc, 0, nil, nil),
    [
        Cpos,
        al_nth(0, Packed),
        al_nth(1, Packed),
        al_nth(2, Packed),
        al_nth(2, Res),
        xa_cmod_xcmcold(Mf),
        xa_cmod_xcmsymord(Mf),
        xa_cmod_xcmstrord(Mf),
        xa_cmod_xcmbigord(Mf),
        xa_cmod_xcmquos(Mf),
        xa_cmod_xcmdata(Mf),
        al_nth(3, Res)
    ].

%% Re-interleaves the per-chunk lists (element 11 of each round-robin worker result) back into module order.
xa_air_rr_unchunk_loop(Cvecs, J, N, Nworkers, Acc) ->
    case (J >= N) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_rr_unchunk_loop(
                Cvecs,
                al_wrap((J + 1)),
                N,
                Nworkers,
                al_cons(al_at(al_at(Cvecs, al_mod(J, Nworkers)), al_div(J, Nworkers)), Acc)
            )
    end.

%% Collects element 11 of every worker result as a vector per chunk (index = round-robin position).
xa_air_rr_chunk_vecs_loop(ResVec, Idx, Acc) ->
    case (Idx >= al_len(ResVec)) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_rr_chunk_vecs_loop(
                ResVec,
                al_wrap((Idx + 1)),
                al_cons(xa_air_list_to_vec(al_nth(11, al_at(ResVec, Idx))), Acc)
            )
    end.

%% Scan forward to the next space delimiter (byte 32) or `end` without calling `string-find`.
xa_comp_tmpl_skip_to_sp(S, I, End) ->
    case ((I >= End) orelse (al_at(S, I) =:= 32)) of
        true -> I;
        false -> xa_comp_tmpl_skip_to_sp(S, al_wrap((I + 1)), End)
    end.

%% Split line 0 of the template table into a label dictionary vector using inline byte scanning.
xa_comp_tmpl_words(S, I, End, Acc) ->
    case (I >= End) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            J = xa_comp_tmpl_skip_to_sp(S, I, End),
            xa_comp_tmpl_words(S, al_wrap((J + 1)), End, al_cons(al_sub(S, I, J), Acc))
    end.

%% Decode the final 0..7 bytes `[i, j)` of a template base64 code run, enforcing identical corruption checks.
xa_comp_tmpl_run_tail(Lut, S, I, J, Acc) ->
    Nc = al_wrap((J - I)),
    case (Nc =:= 0) of
        true -> al_cons(0, Acc);
        false ->
            Nb = (al_wrap((Nc * 3)) bsr 2),
            W = xa_air_m4b_tmpl_wpart(Lut, S, I, J, 0, 0),
            case ((Nb =:= (al_wrap((al_wrap((Nc - 1)) * 3)) bsr 2)) orelse
                (W >= al_wrap((1 bsl (al_wrap((Nb * 8)) band 63))))) of
                true -> xa_air_m4b_tmpl_corrupt();
                false -> [Nb | al_cons((al_wrap((Nb bsl 56)) bor W), Acc)]
            end
    end.

%% Single-pass base64 code-run decoder consuming 8 chars per step directly from `s` without pre-scanning for space.
xa_comp_tmpl_run_direct(Lut, S, I, End, Pos, Acc) ->
    case (al_wrap((I + 8)) =< End) of
        true ->
            V0 = al_at(Lut, al_at(S, I)),
            V1 = al_at(Lut, al_at(S, al_wrap((I + 1)))),
            V2 = al_at(Lut, al_at(S, al_wrap((I + 2)))),
            V3 = al_at(Lut, al_at(S, al_wrap((I + 3)))),
            V4 = al_at(Lut, al_at(S, al_wrap((I + 4)))),
            V5 = al_at(Lut, al_at(S, al_wrap((I + 5)))),
            V6 = al_at(Lut, al_at(S, al_wrap((I + 6)))),
            V7 = al_at(Lut, al_at(S, al_wrap((I + 7)))),
            case ((V0 bor (V1 bor (V2 bor (V3 bor (V4 bor (V5 bor (V6 bor V7))))))) =< 63) of
                true ->
                    W = (432345564227567616 bor (V0 bor (al_wrap((V1 bsl 6)) bor (al_wrap((V2 bsl 12)) bor (al_wrap((V3 bsl 18)) bor (al_wrap((V4 bsl 24)) bor (al_wrap((V5 bsl 30)) bor (al_wrap((V6 bsl 36)) bor al_wrap((V7 bsl 42)))))))))),
                    xa_comp_tmpl_run_direct(Lut, S, al_wrap((I + 8)), End, al_wrap((Pos + 6)), al_cons(W, Acc));
                false ->
                    J = xa_comp_tmpl_skip_to_sp(S, I, al_wrap((I + 8))),
                    Rt = xa_comp_tmpl_run_tail(Lut, S, I, J, Acc),
                    [al_wrap((J + 1)), al_wrap((Pos + al_car(Rt))), al_cdr(Rt)]
            end;
        false ->
            J_1 = xa_comp_tmpl_skip_to_sp(S, I, End),
            Rt_1 = xa_comp_tmpl_run_tail(Lut, S, I, J_1, Acc),
            [al_wrap((J_1 + 1)), al_wrap((Pos + al_car(Rt_1))), al_cdr(Rt_1)]
    end.

%% Decode line 1 reusable pool pieces in a single pass per piece into `(byte-len . fwd-words-list)` entries.
xa_comp_tmpl_pieces(Lut, S, I, End, Acc) ->
    case (I >= End) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            R = xa_comp_tmpl_run_direct(Lut, S, I, End, 0, nil),
            xa_comp_tmpl_pieces(
                Lut,
                S,
                al_nth(0, R),
                End,
                al_cons(al_cons(al_nth(1, R), lists:reverse(al_nth(2, R))), Acc)
            )
    end.

%% Fast drop-in replacement for `xa-air-m4b-tmpl-shard` returning the identical 4-element shard sub-index.
xa_comp_tmpl_shard(Lut, Text, Shard, O1, O2) ->
    N = al_len(Text),
    case (N =:= 0) of
        true -> [al_vec([Text, al_vec([]), al_vec([]), -1]), O1, O2];
        false ->
            E1 = string_find(Text, "\n", 0),
            E2 = case (E1 < 0) of
                true -> -1;
                false -> string_find(Text, "\n", al_wrap((E1 + 1)))
            end,
            case ((E2 < 0) orelse (not (al_at(Text, al_wrap((N - 1))) =:= 10))) of
                true -> xa_air_m4b_tmpl_corrupt();
                false ->
                    Lk = xa_air_m4b_tmpl_link_at(Text, al_wrap((E2 + 1)), N),
                    R0 = case (Lk < 0) of
                        true -> al_wrap((E2 + 1));
                        false -> al_wrap((string_find(Text, "\n", Lk) + 1))
                    end,
                    Dict = xa_comp_tmpl_words(Text, 0, E1, nil),
                    Recs = xa_air_m4b_tmpl_records(Lut, Text, R0, N, Dict, Shard, O1, O2),
                    [
                        al_vec([Text, Dict, xa_comp_tmpl_pieces(Lut, Text, al_wrap((E1 + 1)), E2, nil), Lk]),
                        al_car(Recs),
                        al_cdr(Recs)
                    ]
            end
    end.

%% Parse the shard tables in order with the single-pass decoders, numbering them as the record starts encode them.
xa_comp_tmpl_index_loop(Lut, Texts, Shard, Subs, O1, O2) ->
    case (Texts =:= nil orelse Texts =:= []) of
        true -> al_vec([xa_air_list_to_vec(lists:reverse(Subs)), nil, nil, O1, Lut, O2]);
        false -> case (Shard >= xa_air_m4b_tmpl_max_shards()) of
            true -> xa_air_m4b_tmpl_corrupt();
            false -> R = xa_comp_tmpl_shard(Lut, al_car(Texts), Shard, O1, O2),
            xa_comp_tmpl_index_loop(
                Lut,
                al_cdr(Texts),
                al_wrap((Shard + 1)),
                al_cons(al_car(R), Subs),
                al_nth(1, R),
                al_nth(2, R)
            )
        end
    end.

%% Fast drop-in replacement for `xa-air-m4b-tmpl-index` returning the identical 6-element template index vector.
xa_comp_tmpl_index(Texts) ->
    xa_comp_tmpl_index_loop(xa_air_m4b_tmpl_lut(255, nil), Texts, 0, nil, #{}, #{}).

%% Fast template string-label definition decoder appending `(label . addr)` directly to `sdefs` (workers do not use `gtbl`).
xa_comp_tmpl_defs(Lut, S, I, End, Dict, Labels, Pos, Sdefs) ->
    case ((I >= End) orelse (not (al_at(S, I) =:= 33))) of
        true -> al_cons(I, Sdefs);
        false -> case (al_wrap((I + 3)) > End) of
            true -> xa_air_m4b_tmpl_corrupt();
            false -> J = xa_comp_tmpl_skip_to_sp(S, al_wrap((I + 3)), End),
            G = al_at(Dict, xa_air_m4b_tmpl_idx(Lut, S, al_wrap((I + 1)))),
            Label = case (Labels =:= nil orelse Labels =:= []) of
                true -> G;
                false ->
                    H = xa_sb_get_val(G, Labels),
                    case (H =:= nil orelse H =:= []) of
                        true -> G;
                        false -> H
                    end
            end,
            Addr = al_wrap((Pos + xa_air_m4b_tmpl_num(S, al_wrap((I + 3)), J))),
            xa_comp_tmpl_defs(
                Lut,
                S,
                al_wrap((J + 1)),
                End,
                Dict,
                Labels,
                Pos,
                al_cons(al_cons(Label, Addr), Sdefs)
            )
        end
    end.

%% Fast template code decoder handling fixed-width `@XX`/`#XX` tokens and single-pass base64 runs with zero `string-find` calls.
xa_comp_tmpl_code(Lut, S, I, End, Sdict, Pieces, Pos, Labels, Acc) ->
    case (I >= End) of
        true -> al_cons(Pos, Acc);
        false ->
            C = al_at(S, I),
            case (C =:= 64) of
                true -> J = al_wrap((I + 3)),
                case ((J =< End) andalso ((J =:= End) orelse (al_at(S, J) =:= 32))) of
                    true ->
                        G = al_at(Sdict, xa_air_m4b_tmpl_idx(Lut, S, al_wrap((I + 1)))),
                        Label = case (Labels =:= nil orelse Labels =:= []) of
                            true -> G;
                            false ->
                                H = xa_sb_get_val(G, Labels),
                                case (H =:= nil orelse H =:= []) of
                                    true -> G;
                                    false -> H
                                end
                        end,
                        Next = al_wrap((Pos + 4)),
                        xa_comp_tmpl_code(
                            Lut,
                            S,
                            al_wrap((J + 1)),
                            End,
                            Sdict,
                            Pieces,
                            Next,
                            Labels,
                            al_cons(al_cons(Label, Next), Acc)
                        );
                    false -> xa_air_m4b_tmpl_corrupt()
                end;
                false -> case (C =:= 35) of
                    true -> J_1 = al_wrap((I + 3)),
                    case ((J_1 =< End) andalso ((J_1 =:= End) orelse (al_at(S, J_1) =:= 32))) of
                        true ->
                            Piece = al_at(Pieces, xa_air_m4b_tmpl_idx(Lut, S, al_wrap((I + 1)))),
                            xa_comp_tmpl_code(
                                Lut,
                                S,
                                al_wrap((J_1 + 1)),
                                End,
                                Sdict,
                                Pieces,
                                al_wrap((Pos + al_car(Piece))),
                                Labels,
                                xa_rev_prepend(al_cdr(Piece), Acc)
                            );
                        false -> xa_air_m4b_tmpl_corrupt()
                    end;
                    false -> R = xa_comp_tmpl_run_direct(Lut, S, I, End, Pos, Acc),
                    xa_comp_tmpl_code(Lut, S, al_nth(0, R), End, Sdict, Pieces, al_nth(1, R), Labels, al_nth(2, R))
                end
            end
    end.

%% Fast bit-identical template linker for RT chunks, threading `cur-id`, `pos`, and `acc` directly without dead `gtbl` updates.
xa_comp_tmpl_link_fast(Index, Start, CurId, Mod, Pos, Acc, Sdefs) ->
    Sub = al_at(al_at(Index, 0), (Start band 15)),
    S = al_at(Sub, 0),
    Dict = al_at(Sub, 1),
    Pieces = al_at(Sub, 2),
    Lut = al_at(Index, 4),
    Off = (Start bsr 4),
    End = string_find(S, "\n", Off),
    H = al_wrap((Off + 3)),
    Hend = xa_comp_tmpl_skip_to_sp(S, H, End),
    Kind = al_at(S, H),
    I0 = xa_air_m4b_tmpl_skip_deps(S, al_wrap((Hend + 1)), End),
    C0 = case (I0 < End) of
        true -> al_at(S, I0);
        false -> 0
    end,
    HasEv = ((C0 =:= 36) orelse (C0 =:= 39) orelse (C0 =:= 38)),
    Ev = case al_truthy(HasEv) of
        true -> xa_air_m4b_tmpl_events(Lut, S, I0, End, Dict, 1, xa_air_m4b_cmod_set_id(Mod, CurId), nil);
        false -> nil
    end,
    I1 = case al_truthy(HasEv) of
        true -> al_car(Ev);
        false -> I0
    end,
    M0 = case al_truthy(HasEv) of
        true -> al_nth(1, Ev);
        false -> Mod
    end,
    Id1 = case al_truthy(HasEv) of
        true -> xa_cmod_xcmid(M0);
        false -> CurId
    end,
    Labels = case al_truthy(HasEv) of
        true -> al_nth(2, Ev);
        false -> nil
    end,
    NextId = case al_truthy(HasEv) of
        true -> al_nth(3, Ev);
        false -> 1
    end,
    HasBc = ((I1 < End) andalso (al_at(S, I1) =:= 37)),
    Bc = case al_truthy(HasBc) of
        true -> xa_air_m4b_tmpl_bclos(Lut, S, I1, End, Dict, nil);
        false -> nil
    end,
    I2 = case al_truthy(HasBc) of
        true -> al_car(Bc);
        false -> I1
    end,
    Bclos = case al_truthy(HasBc) of
        true -> al_cdr(Bc);
        false -> nil
    end,
    Pad = case (Kind =:= 65) of
        true -> xa_align16_pad(Pos);
        false -> case (Kind =:= 85) of
            true -> 0;
            false -> xa_air_m4b_tmpl_corrupt()
        end
    end,
    Pos1 = al_wrap((Pos + Pad)),
    Acc1 = case (Pad =:= 0) of
        true -> Acc;
        false -> xa_push_nops_raw(Pad, Acc)
    end,
    Df = xa_comp_tmpl_defs(Lut, S, I2, End, Dict, Labels, Pos1, Sdefs),
    I3 = al_car(Df),
    HasDt = ((I3 < End) andalso (al_at(S, I3) =:= 46)),
    Dt = case al_truthy(HasDt) of
        true -> xa_air_m4b_tmpl_data(Lut, S, I3, End, Dict, Labels, M0);
        false -> nil
    end,
    I4 = case al_truthy(HasDt) of
        true -> al_car(Dt);
        false -> I3
    end,
    M1 = case al_truthy(HasDt) of
        true -> al_cdr(Dt);
        false -> M0
    end,
    Code = xa_comp_tmpl_code(Lut, S, I4, End, Dict, Pieces, Pos1, Labels, Acc1),
    Gap = al_wrap((xa_air_m4b_tmpl_num(S, al_wrap((H + 1)), Hend) - NextId)),
    case (Gap < 0) of
        true -> xa_air_m4b_tmpl_corrupt();
        false -> [al_wrap((Id1 + Gap)), M1, al_car(Code), al_cdr(Code), al_cdr(Df), Bclos]
    end.

%% Insert every alternate entry-point symbol from an `(entry name ...)` attribute into `acc`.
xa_comp_rt_reg_entry_key_names(Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false -> xa_comp_rt_reg_entry_key_names(al_cdr(Names), xa_sb_put(al_str(al_car(Names)), true, Acc))
    end.

%% Record alternate `(entry name ...)` labels from routine attributes as `name -> t` keys without allocating descriptor tuples.
xa_comp_rt_reg_alias_keys(Attrs, Acc) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> Acc;
        false ->
            It = al_car(Attrs),
            case ((is_list(It) andalso It =/= []) andalso (al_str(al_car(It)) =:= "entry")) of
                true -> xa_comp_rt_reg_alias_keys(al_cdr(Attrs), xa_comp_rt_reg_entry_key_names(al_cdr(It), Acc));
                false -> xa_comp_rt_reg_alias_keys(al_cdr(Attrs), Acc)
            end
    end.

%% Single-pass walk over `xa-air-rt-full-merged-forms` extracting `(data rforms key-map)` without scanning `sigs` or arities.
xa_comp_rt_full_fast_loop(Forms, DataRev, RformsRev, KeyM) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> [lists:reverse(DataRev), lists:reverse(RformsRev), xa_air_rt_add_tramp_lbls(KeyM)];
        false ->
            F = al_car(Forms),
            case ((is_list(F) andalso F =/= []) andalso (xa_air_rt_kw_str(al_car(F)) =:= "data")) of
                true -> Dr = xa_air_parse_data(F),
                case al_truthy(xa_air_err_p(Dr)) of
                    true -> error(al_cdr(Dr));
                    false -> xa_comp_rt_full_fast_loop(al_cdr(Forms), al_cons(al_cdr(Dr), DataRev), RformsRev, KeyM)
                end;
                false -> case ((is_list(F) andalso F =/= []) andalso (xa_air_rt_kw_str(al_car(F)) =:= "routine")) of
                    true -> Hdr = xa_air_rt_parse_routine_hdr(F),
                    Nm = al_nth(0, Hdr),
                    Km1 = xa_comp_rt_reg_alias_keys(al_nth(3, Hdr), xa_sb_put(Nm, true, KeyM)),
                    xa_comp_rt_full_fast_loop(al_cdr(Forms), DataRev, al_cons(F, RformsRev), Km1);
                    false -> error("xa-air-rt: unknown module form")
                end
            end
    end.

%% Fast replacement for `xa-air-rt-full-raw-and-lbl-map` returning `(data rforms nil key-map)` in one pass (sigs lazy).
xa_comp_rt_full_fast() ->
    R = xa_comp_rt_full_fast_loop(xa_air_rt_full_merged_forms(), nil, nil, #{}),
    [al_nth(0, R), al_nth(1, R), nil, al_nth(2, R)].

%% Resolve every routine (a raw form, or the name a template-selected runtime carries) to its template byte offset;
%% returns nil if any routine lacks a template.
xa_comp_rt_tmpl_starts(Rforms, Tmpl, Mod, Acc) ->
    case (Rforms =:= nil orelse Rforms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Rforms),
            St = xa_air_m4b_tmpl_find(
                Tmpl,
                case is_list(F) of
                    true -> F;
                    false -> xa_air_rt_routine_name(F)
                end,
                Mod
            ),
            case (St =:= nil orelse St =:= []) of
                true -> nil;
                false -> xa_comp_rt_tmpl_starts(al_cdr(Rforms), Tmpl, Mod, al_cons(St, Acc))
            end
    end.

%% Link one slice of pre-resolved template start offsets into `(mod (pos nil acc) sdefs bclos)` without dead `gtbl` work.
xa_comp_rt_tmpl_chunk_loop(Starts, CurId, Mod, Pos, Acc, Sdefs, CollectBcP, Bacc, Tmpl) ->
    case (Starts =:= nil orelse Starts =:= []) of
        true ->
            [
                xa_air_m4b_cmod_set_id(Mod, CurId),
                [Pos, nil, Acc],
                Sdefs,
                case al_truthy(CollectBcP) of
                    true -> lists:reverse(Bacc);
                    false -> nil
                end
            ];
        false ->
            Res = xa_comp_tmpl_link_fast(Tmpl, al_car(Starts), CurId, Mod, Pos, Acc, Sdefs),
            xa_comp_rt_tmpl_chunk_loop(
                al_cdr(Starts),
                al_nth(0, Res),
                al_nth(1, Res),
                al_nth(2, Res),
                al_nth(3, Res),
                al_nth(4, Res),
                CollectBcP,
                case al_truthy(CollectBcP) of
                    true -> al_cons(al_nth(5, Res), Bacc);
                    false -> Bacc
                end,
                Tmpl
            )
    end.

%% Lean parallel worker linking a chunk of pre-resolved runtime template offsets into a packed 12-element chunk record.
xa_comp_rt_par_tmpl_chunk(Task) ->
    BaseId = al_nth(0, Task),
    ChunkStarts = al_nth(1, Task),
    Mod1b = al_nth(2, Task),
    Tmpl = al_nth(3, Task),
    CollectBcP = al_nth(4, Task),
    M0 = xa_cmod_upd(
        Mod1b,
        ':code',
        nil,
        ':cold',
        nil,
        ':id',
        BaseId,
        ':lams',
        nil,
        ':symord',
        nil,
        ':strord',
        nil,
        ':bigord',
        nil,
        ':quos',
        nil,
        ':data',
        nil
    ),
    Res = xa_comp_rt_tmpl_chunk_loop(ChunkStarts, BaseId, M0, 0, nil, nil, CollectBcP, nil, Tmpl),
    Mf = al_nth(0, Res),
    Csst = al_nth(1, Res),
    Cpos0 = al_car(Csst),
    Cpad = xa_align16_pad(Cpos0),
    Cpos = al_wrap((Cpos0 + Cpad)),
    Cacc = xa_push_nops(Cpad, al_nth(2, Csst)),
    Packed = xa_par_pack_cacc(Cacc, 0, nil, nil),
    [
        Cpos,
        al_nth(0, Packed),
        al_nth(1, Packed),
        al_nth(2, Packed),
        al_nth(2, Res),
        xa_cmod_xcmcold(Mf),
        xa_cmod_xcmsymord(Mf),
        xa_cmod_xcmstrord(Mf),
        xa_cmod_xcmbigord(Mf),
        xa_cmod_xcmquos(Mf),
        xa_cmod_xcmdata(Mf),
        al_nth(3, Res)
    ].

%% Build a vector of lean template-only RT worker tasks from round-robin buckets of start offsets.
xa_comp_rt_build_tmpl_tasks(Bmap, K, Nworkers, Id0, IdStep, Cmodw, Tmpl, CollectBcP, Acc) ->
    case (K >= Nworkers) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Task = [(Id0 + ((K + 1) * IdStep)), lists:reverse(xa_sb_get_val(K, Bmap)), Cmodw, Tmpl, CollectBcP],
            xa_comp_rt_build_tmpl_tasks(
                Bmap,
                al_wrap((K + 1)),
                Nworkers,
                Id0,
                IdStep,
                Cmodw,
                Tmpl,
                CollectBcP,
                al_cons(Task, Acc)
            )
    end.

%% Lower raw runtime routines and compile them like `xa-air-par-compile-fns` (identical code, IDs and chunking),
%% preferring fast template-only workers when every routine hits the template table and falling back lazily otherwise.
%% `rforms` holds raw forms or, from the template-only selection, routine names (mapped back to forms before lowering).
%% Returns (cmod sst per-routine-bclo-lists-in-module-order); the lists are nil when `bclo-tbl` is nil.
xa_air_par_lower_compile_rt(Rforms, TargetS, Sigs, BcloTbl, ModData, FnLblMap, DataMap, Cmod, Sst0, Tmpl) ->
    N = xa_list_len(Rforms),
    case ((N >= 48) andalso al_null(xa_cmod_sandbox_p(Cmod))) of
        true ->
            Cmodp = xa_air_preintern_data_loop(ModData, Cmod),
            Cmodw = xa_air_strip_cmod_worker(Cmodp, xa_cmod_xcmprof(Cmodp)),
            Nworkers = 8,
            Id0 = xa_cmod_xcmid(Cmodp),
            Starts = xa_comp_rt_tmpl_starts(Rforms, Tmpl, Cmodp, nil),
            ResVec = case (not (Starts =:= nil orelse Starts =:= [])) of
                true ->
                    Bmap = xa_air_rr_deal_loop(Starts, 0, Nworkers, #{}),
                    Tasks = xa_comp_rt_build_tmpl_tasks(
                        Bmap,
                        0,
                        Nworkers,
                        Id0,
                        10000000,
                        Cmodw,
                        Tmpl,
                        (not (BcloTbl =:= nil orelse BcloTbl =:= [])),
                        nil
                    ),
                    pmap_vec(fun xa_comp_rt_par_tmpl_chunk/1, Tasks);
                false ->
                    FullForms = xa_air_rt_full_merged_forms(),
                    Sigs1 = case (Sigs =:= nil orelse Sigs =:= []) of
                        true -> xa_air_rt_scan_mod_sigs(FullForms, xa_air_rt_default_sigs());
                        false -> Sigs
                    end,
                    Flm1 = case (Sigs =:= nil orelse Sigs =:= []) of
                        true -> xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(FullForms, #{}));
                        false -> FnLblMap
                    end,
                    Dm1 = case (DataMap =:= nil orelse DataMap =:= []) of
                        true -> xa_be_x64_build_data_map_loop(ModData, #{});
                        false -> DataMap
                    end,
                    Tasks_1 = xa_air_split_chunks_rr(
                        xa_air_rt_named_forms(Rforms),
                        Nworkers,
                        Id0,
                        10000000,
                        Cmodw,
                        Flm1,
                        Dm1,
                        Sigs1,
                        [TargetS, BcloTbl, Tmpl]
                    ),
                    pmap_vec(fun xa_air_par_rt_lower_compile_chunk/1, Tasks_1)
            end,
            Pos0 = al_car(Sst0),
            Pad0 = xa_align16_pad(Pos0),
            Pos0a = al_wrap((Pos0 + Pad0)),
            Acc0a = xa_push_nops(Pad0, al_nth(2, Sst0)),
            Mpr = xa_par_merge_chunks_opts(
                ResVec,
                0,
                Cmodp,
                4194304,
                Pos0a,
                al_nth(1, Sst0),
                Acc0a,
                xa_cmod_xcmcold(Cmodp),
                xa_cmod_xcmsyms(Cmodp),
                xa_cmod_xcmsymord(Cmodp),
                xa_cmod_xcmstrs(Cmodp),
                xa_cmod_xcmstrord(Cmodp),
                xa_cmod_xcmbigs(Cmodp),
                xa_cmod_xcmbigord(Cmodp),
                xa_cmod_xcmquos(Cmodp),
                xa_cmod_xcmdata(Cmodp),
                true
            ),
            [
                al_car(Mpr),
                al_cdr(Mpr),
                case (BcloTbl =:= nil orelse BcloTbl =:= []) of
                    true -> nil;
                    false -> xa_air_rr_unchunk_loop(xa_air_rr_chunk_vecs_loop(ResVec, 0, nil), 0, N, Nworkers, nil)
                end
            ];
        false ->
            FullForms_1 = case (Sigs =:= nil orelse Sigs =:= []) of
                true -> xa_air_rt_full_merged_forms();
                false -> nil
            end,
            Sigs1_1 = case (Sigs =:= nil orelse Sigs =:= []) of
                true -> xa_air_rt_scan_mod_sigs(FullForms_1, xa_air_rt_default_sigs());
                false -> Sigs
            end,
            Flm1_1 = case (Sigs =:= nil orelse Sigs =:= []) of
                true -> xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(FullForms_1, #{}));
                false -> FnLblMap
            end,
            Dm1_1 = case (DataMap =:= nil orelse DataMap =:= []) of
                true -> xa_be_x64_build_data_map_loop(ModData, #{});
                false -> DataMap
            end,
            Fns = xa_air_rt_lower_routines(xa_air_rt_named_forms(Rforms), TargetS, Sigs1_1),
            Cpr = xa_air_compile_fns_loop(Fns, Flm1_1, Dm1_1, Cmod, nil, Sst0),
            [
                al_car(Cpr),
                al_cdr(Cpr),
                case (BcloTbl =:= nil orelse BcloTbl =:= []) of
                    true -> nil;
                    false -> xa_air_rt_fns_bclo_lists(Fns, BcloTbl, nil)
                end
            ]
    end.

%% Run AIR-H opt, optional AIR-H verification, H-to-L lowering, and AIR-L opt over one chunk of functions.
xa_air_par_vhl_list(Fns, DataKinds, Vctx, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Afn1 = xa_air_opt_h_fn_dk(al_car(Fns), DataKinds),
            _Vr1 = case (Vctx =:= nil orelse Vctx =:= []) of
                true -> nil;
                false ->
                    Vr = xa_air_v_verify_fn_opts(Afn1, al_nth(0, Vctx), al_nth(1, Vctx), al_nth(2, Vctx), nil),
                    case al_null(al_car(Vr)) of
                        true -> error(xa_air_drv_join_errs(al_nth(1, Vr), ""));
                        false -> nil
                    end
            end,
            Afn2 = xa_air_h2l_fn_with_data(Afn1, DataKinds),
            Afn3 = xa_air_opt_l_fn(Afn2),
            xa_air_par_vhl_list(al_cdr(Fns), DataKinds, Vctx, al_cons(Afn3, Acc))
    end.

%% Partition `items` evenly across `nworkers` tasks with disjoint base IDs for `pmap-vec` execution.
xa_air_split_chunks_loop(Items, K, Nworkers, Q, R, Id0, IdStep, A1, A2, A3, A4, A5, Acc) ->
    case (K >= Nworkers) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ck = (Q + case (K < R) of
    true -> 1;
    false -> 0
end),
            Pr = xa_take_drop(Items, Ck, nil),
            Task = [(Id0 + ((K + 1) * IdStep)), al_car(Pr), A1, A2, A3, A4, A5],
            xa_air_split_chunks_loop(
                al_cdr(Pr),
                (K + 1),
                Nworkers,
                Q,
                R,
                Id0,
                IdStep,
                A1,
                A2,
                A3,
                A4,
                A5,
                al_cons(Task, Acc)
            )
    end.

%% Parallel worker lowering one slice of scanned top-level definitions into AIR-H functions and module data.
xa_air_par_lower_chunk(Task) ->
    BaseDid = al_nth(0, Task),
    ChunkDefs = al_nth(1, Task),
    FnSigs = al_nth(2, Task),
    TopFn = al_nth(3, Task),
    PureCloP = al_nth(4, Task),
    St0 = xa_air_l_mk_st(FnSigs, #{}, nil, BaseDid),
    St0a = xa_air_l_st_set_opts(St0, PureCloP, nil, nil, TopFn),
    xa_air_l_lower_defs_loop(ChunkDefs, St0a, nil).

%% Merge parallel lowering worker results into flat `(funcs . data)` lists, propagating any worker error.
xa_air_merge_lower_chunks(ResVec, Idx, FaccRev, DaccRev) ->
    case (Idx >= al_len(ResVec)) of
        true -> al_cons(lists:reverse(FaccRev), lists:reverse(DaccRev));
        false ->
            Cr = al_at(ResVec, Idx),
            case al_truthy(xa_air_err_p(Cr)) of
                true -> error(al_cdr(Cr));
                false ->
                    Payload = al_cdr(Cr),
                    xa_air_merge_lower_chunks(
                        ResVec,
                        al_wrap((Idx + 1)),
                        xa_rev_prepend(al_car(Payload), FaccRev),
                        xa_rev_prepend(al_cdr(Payload), DaccRev)
                    )
            end
    end.

%% Predicate recognizing the synthetic `top-fn` or its non-user-defined lifted lambdas so they emit after `xa_init_program`.
xa_air_top_fn_p(Fname, TopFn, Funs) ->
    case (Fname =:= TopFn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_null(xa_sb_get(Fname, Funs)) of
                true ->
                    begin
                        Pfx = ("__air_lam_" ++ (TopFn ++ "_")),
                        Pl = al_len(Pfx),
                        ((al_len(Fname) >= Pl) andalso (al_sub(Fname, 0, Pl) =:= Pfx))
                    end;
                false -> nil
            end
    end.

%% Partition lowered AIR functions into `(non-top . top)` lists so top-level init code sits past `xa_init_program`.
xa_air_split_top_fn(Funcs, TopFn, Funs, NonAcc, TopAcc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> al_cons(lists:reverse(NonAcc), lists:reverse(TopAcc));
        false ->
            Afn = al_car(Funcs),
            case (al_truthy(xa_air_top_fn_p(xa_air_fn_name(Afn), TopFn, Funs)) orelse
                (xa_air_fn_bt_owner(Afn, Funs) =:= TopFn)) of
                true -> xa_air_split_top_fn(al_cdr(Funcs), TopFn, Funs, NonAcc, al_cons(Afn, TopAcc));
                false -> xa_air_split_top_fn(al_cdr(Funcs), TopFn, Funs, al_cons(Afn, NonAcc), TopAcc)
            end
    end.

%% Partition scanned user def records into `(non-top . top)` for fused parallel AIR compilation.
xa_air_split_top_defs(Defs, TopFn, NonAcc, TopAcc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> al_cons(lists:reverse(NonAcc), lists:reverse(TopAcc));
        false ->
            D = al_car(Defs),
            case (al_nth(0, D) =:= TopFn) of
                true -> xa_air_split_top_defs(al_cdr(Defs), TopFn, NonAcc, al_cons(D, TopAcc));
                false -> xa_air_split_top_defs(al_cdr(Defs), TopFn, al_cons(D, NonAcc), TopAcc)
            end
    end.

%% Compile separated top-init AIR functions to peepholed x86-64 IR while accumulating their interned constants in `cmod`.
xa_air_compile_top_irs(Funcs, FnLblMap, DataMap, Cmod, FastRaP, Acc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> al_cons(Cmod, lists:reverse(Acc));
        false ->
            Res = xa_be_x64_compile_fn_opts(
                al_car(Funcs),
                FnLblMap,
                DataMap,
                Cmod,
                FastRaP,
                (not al_null(xa_cmod_sandbox_p(Cmod)))
            ),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    IrList = al_nth(0, Payload),
                    NewCmod = al_nth(1, Payload),
                    xa_air_compile_top_irs(
                        al_cdr(Funcs),
                        FnLblMap,
                        DataMap,
                        xa_cmod_upd(NewCmod, ':code', nil),
                        FastRaP,
                        al_cons(xa_peephole_for_mod(IrList, NewCmod), Acc)
                    )
            end
    end.

%% Stream a list of compiled x86-64 IR functions into the ELF stream state `sst`.
xa_air_stream_irs(Irs, Sst) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> Sst;
        false -> xa_air_stream_irs(al_cdr(Irs), xa_stream_add_fn_ir(al_car(Irs), 4194304, Sst))
    end.

%% Merge a fused worker chunk's interned symbols, strings, bigints, quotes, and cold/data items into `mod`.
xa_air_merge_chunk_cmod(Cres, Mod) ->
    Csyms = al_nth(6, Cres),
    Cstrs = al_nth(7, Cres),
    Cbigs = al_nth(8, Cres),
    xa_cmod_upd(
        Mod,
        ':code',
        nil,
        ':cold',
        xa_append_fast(al_nth(5, Cres), xa_cmod_xcmcold(Mod)),
        ':id',
        (xa_cmod_xcmid(Mod) + 10000000),
        ':syms',
        xa_par_merge_intern_map(Csyms, xa_cmod_xcmsyms(Mod)),
        ':symord',
        xa_append_fast(Csyms, xa_cmod_xcmsymord(Mod)),
        ':strs',
        xa_par_merge_intern_map(Cstrs, xa_cmod_xcmstrs(Mod)),
        ':strord',
        xa_append_fast(Cstrs, xa_cmod_xcmstrord(Mod)),
        ':bigs',
        xa_par_merge_intern_map(Cbigs, xa_cmod_xcmbigs(Mod)),
        ':bigord',
        xa_append_fast(Cbigs, xa_cmod_xcmbigord(Mod)),
        ':quos',
        xa_append_fast(al_nth(9, Cres), xa_cmod_xcmquos(Mod)),
        ':data',
        xa_append_fast(al_nth(10, Cres), xa_cmod_xcmdata(Mod))
    ).

%% Append a compiled worker chunk's aligned machine bytes and shifted symbol definitions onto `sst`.
xa_air_append_chunk_code(Cres, Vbase, Sst) ->
    Pos0 = al_car(Sst),
    Pad0 = xa_align16_pad(Pos0),
    Pos0a = al_wrap((Pos0 + Pad0)),
    Acc0a = xa_push_nops(Pad0, al_nth(2, Sst)),
    Cpos = al_nth(0, Cres),
    Plen = al_nth(1, Cres),
    Pvec = al_nth(2, Cres),
    Rels = al_nth(3, Cres),
    Sdefs = al_nth(4, Cres),
    Cvbase = al_wrap((Vbase + Pos0a)),
    Gtbl1 = xa_par_shift_defs(Sdefs, Cvbase, al_nth(1, Sst)),
    Acc1 = case (Plen =:= 0) of
        true -> Acc0a;
        false -> al_cons(al_vec([Pvec, Plen, Rels, Cvbase]), Acc0a)
    end,
    [al_wrap((Pos0a + Cpos)), Gtbl1, Acc1].

%% Compile forms through the AIR AArch64 backend with full flags plus `--profile`, `--check-contracts`, and `--trace`.
% !caps: (!jit !io !try)
xa_compile_air_a64_to_elf_full_prof(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn) ->
    xa_be_a64_build_elf_from_air_opts(Forms, CapsStr, Shk, Prof, Pure, O2, Contracts, TraceFn).

%% Compile forms through the AIR AArch64 backend into an AArch64 ELF64 binary with full option flags.
% !caps: (!jit !io !try)
xa_compile_air_a64_to_elf_full(Forms, CapsStr, Shk, Pure, O2) ->
    xa_be_a64_build_elf_from_air(Forms, CapsStr, Shk, Pure, O2).

%% Compile forms through the AIR AArch64 backend into a packed AArch64 ELF64 binary.
% !caps: (!jit !io !try)
xa_compile_air_a64_to_elf_packed(Forms) ->
    xa_be_a64_compile_elf_packed(Forms).

%% Compile forms at `-O2` through the AIR AArch64 backend into a packed shaken AArch64 ELF64 binary.
% !caps: (!jit !io !try)
xa_compile_air_a64_to_elf_o2(Forms) ->
    xa_compile_air_a64_to_elf_full(Forms, "all", true, true, true).

%% Compile forms through the AIR AArch64 backend and serialize the ELF64 binary to hex (string or chunk list).
% !caps: (!jit !io !try)
xa_compile_air_a64_to_elf(Forms) ->
    Packed = xa_compile_air_a64_to_elf_packed(Forms),
    xa_chunks_to_hex_safe(al_cdr(Packed)).

%% Emit an 8-byte-aligned tagged static heap string object (header tag 16) for M4b runtime diagnostic messages.
xa_air_m4b_data_tstr(Lbl, Sval, Acc) ->
    Slen = al_len(Sval),
    Rawlen = (17 + Slen),
    Pad8 = xa_align8_pad(Rawlen),
    Aligned = (Rawlen + Pad8),
    Hdr = ((Aligned * 256) + 16),
    Zpad = (1 + Pad8),
    xa_asm(Acc, align8(), label(Lbl), quad_data(Hdr), quad_data(Slen), ascii(Sval), zero_bytes(Zpad)).

%% Emit static builtin closure objects (`rt_clo_*`) referenced by the program or runtime in M4b `.data`.
xa_air_m4b_data_bclos(Refs, Tbl, Acc) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> Acc;
        false ->
            Clbl = al_car(Refs),
            Hit = xa_sb_get(Clbl, Tbl),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_air_m4b_data_bclos(al_cdr(Refs), Tbl, Acc);
                false ->
                    Spec = al_cdr(Hit),
                    Flbl = al_nth(0, Spec),
                    Arity = al_nth(1, Spec),
                    xa_air_m4b_data_bclos(al_cdr(Refs), Tbl, xa_rt_data_bclo(Clbl, Flbl, Arity, Acc))
            end
    end.

%% Emit a labeled zero-initialized byte block of size `n` in M4b `.data`.
xa_air_m4b_data_z(Lbl, N, Acc) ->
    xa_asm(Acc, label(Lbl), zero_bytes(N)).

%% Emit all mutable runtime global scalars, spinlocks, actor/pool/networking state, and CLI option slots for M4b.
xa_air_m4b_rt_data_scalars(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_data_q("rt_cli_argc", 0, _Th1),
    _Th3 = xa_rt_data_q("rt_cli_argv", 0, _Th2),
    _Th4 = xa_rt_data_q("rt_cli_envp", 0, _Th3),
    _Th5 = xa_rt_data_q("rt_main_stk_limit", 0, _Th4),
    _Th6 = xa_rt_data_q("rt_const_frozen", 0, _Th5),
    _Th7 = xa_rt_data_q("rt_perm_lock", 0, _Th6),
    _Th8 = xa_rt_data_q("rt_perm_ptr", 0, _Th7),
    _Th9 = xa_rt_data_q("rt_perm_end", 0, _Th8),
    _Th10 = xa_rt_data_q("rt_sym_lock", 0, _Th9),
    _Th11 = xa_rt_data_q("rt_hash_seed", 0, _Th10),
    _Th12 = xa_rt_data_q("rt_semi_size", 33554432, _Th11),
    _Th13 = xa_rt_data_q("rt_multicore_active", 0, _Th12),
    _Th14 = xa_rt_data_q("rt_weak_swept", 0, _Th13),
    _Th15 = xa_rt_data_q("rt_node_id", 0, _Th14),
    _Th16 = xa_rt_data_q("rt_next_local_id", 2, _Th15),
    _Th17 = xa_rt_data_q("rt_actor_lock", 0, _Th16),
    _Th18 = xa_rt_data_q("rt_mon_fl_lock", 0, _Th17),
    _Th19 = xa_rt_data_q("rt_mon_freelist", 0, _Th18),
    _Th20 = xa_rt_data_q("rt_msg_slab_lock", 0, _Th19),
    _Th21 = xa_rt_data_q("rt_msg_slab_head", 0, _Th20),
    _Th22 = xa_rt_data_q("rt_msg_slab_cnt", 0, _Th21),
    _Th23 = xa_rt_data_q("rt_xf_blk_lock", 0, _Th22),
    _Th24 = xa_air_m4b_data_z("rt_xf_blk_head", 40, _Th23),
    _Th25 = xa_air_m4b_data_z("rt_xf_blk_cnt", 40, _Th24),
    _Th26 = xa_rt_data_q("rt_dead_thr_lock", 0, _Th25),
    _Th27 = xa_rt_data_q("rt_dead_thr_head", 0, _Th26),
    _Th28 = xa_rt_data_q("rt_pool_lock", 0, _Th27),
    _Th29 = xa_rt_data_q("rt_pool_inited", 0, _Th28),
    _Th30 = xa_rt_data_q("rt_pool_nworkers", 0, _Th29),
    _Th31 = xa_rt_data_q("rt_pool_wake_seq", 0, _Th30),
    _Th32 = xa_rt_data_q("rt_pool_l0_lock", 0, _Th31),
    _Th33 = xa_rt_data_q("rt_pool_l0_job", 0, _Th32),
    _Th34 = xa_rt_data_q("rt_pool_l0_gen", 0, _Th33),
    _Th35 = xa_rt_data_q("rt_pool_l0_done", 0, _Th34),
    _Th36 = xa_rt_data_q("rt_pool_l0_scratch", 0, _Th35),
    _Th37 = xa_rt_data_q("rt_pool_l1_lock", 0, _Th36),
    _Th38 = xa_rt_data_q("rt_pool_l1_job", 0, _Th37),
    _Th39 = xa_rt_data_q("rt_pool_l1_done", 0, _Th38),
    _Th40 = xa_rt_data_q("rt_pool_l1_helpers", 0, _Th39),
    _Th41 = xa_rt_data_q("rt_pool_fut_lock", 0, _Th40),
    _Th42 = xa_rt_data_q("rt_pool_fut_ring", 0, _Th41),
    _Th43 = xa_rt_data_q("rt_pool_fut_head", 0, _Th42),
    _Th44 = xa_rt_data_q("rt_pool_fut_tail", 0, _Th43),
    _Th45 = xa_rt_data_q("rt_peer_lock", 0, _Th44),
    _Th46 = xa_rt_data_q("rt_listen_fd", -1, _Th45),
    _Th47 = xa_rt_data_q("rt_listen_port", 0, _Th46),
    _Th48 = xa_rt_data_q("rt_tcp_conn_cnt", 0, _Th47),
    _Th49 = xa_rt_data_q("rt_remote_pend", 0, _Th48),
    _Th50 = xa_rt_data_q("rt_cpend_next", 0, _Th49),
    _Th51 = xa_rt_data_q("rt_hs_next", 0, _Th50),
    _Th52 = xa_rt_data_q("rt_ux_fd_lock", 0, _Th51),
    _Th53 = xa_rt_data_q("rt_ux_fd_generation", 0, _Th52),
    _Th54 = xa_rt_data_q("rt_shm_generation", 0, _Th53),
    _Th55 = xa_rt_data_q("rt_proc_lock", 0, _Th54),
    _Th56 = xa_rt_data_q("rt_proc_generation", 0, _Th55),
    _Th57 = xa_rt_data_q("rt_rl_stdin_poison", 0, _Th56),
    _Th58 = xa_rt_data_q("rt_opt_sbworker", 0, _Th57),
    _Th59 = xa_rt_data_q("m4b_opt_call_cstr", 0, _Th58),
    _Th60 = xa_rt_data_q("m4b_opt_out_cstr", 0, _Th59),
    _Th61 = xa_rt_data_q("m4b_opt_outelf_cstr", 0, _Th60),
    _Th62 = xa_rt_data_q("m4b_opt_outelfhex_cstr", 0, _Th61),
    _Th63 = xa_rt_data_q("m4b_opt_jit_cstr", 0, _Th62),
    _Th64 = xa_rt_data_q("m4b_opt_bench", 0, _Th63),
    _Th65 = xa_rt_data_q("m4b_opt_gcstats", 0, _Th64),
    _Th66 = xa_rt_data_q("m4b_opt_raw", 0, _Th65),
    _Th67 = xa_rt_data_q("m4b_opt_fmtprog", 0, _Th66),
    _Th68 = xa_rt_data_q("m4b_opt_profile", 0, _Th67),
    _Th69 = xa_rt_data_q("m4b_opt_profjson", 0, _Th68),
    _Th70 = xa_rt_data_q("m4b_opt_compd", 0, _Th69),
    _Th71 = xa_rt_data_q("m4b_opt_rinit", 0, _Th70),
    _Th72 = xa_rt_data_q("m4b_opt_rstep", 0, _Th71),
    _Th73 = xa_rt_data_q("m4b_opt_rreply", 0, _Th72),
    _Th74 = xa_rt_data_q("m4b_opt_tsep", 0, _Th73),
    _Th75 = xa_rt_data_q("m4b_opt_sfile", 0, _Th74),
    _Th76 = xa_rt_data_q("rt_has_avx2_fma", 0, _Th75),
    _Th77 = xa_rt_data_q("rt_has_sha_ni", 0, _Th76),
    _Th78 = xa_rt_data_q("rt_has_sse42", 0, _Th77),
    _Th79 = xa_rt_data_q("rt_nur_rsv_base", 0, _Th78),
    xa_rt_data_q("rt_nur_rsv_end", 0, _Th79).

%% Pack byte-addressed CLI C strings without inter-string padding; tagged diagnostics still self-align.
xa_air_m4b_rt_data_cstrs(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_data_packed_cstr("m4b_str_t_raw", "t", _Th1),
    _Th3 = xa_rt_data_packed_cstr("m4b_str_ok_raw", "ok", _Th2),
    _Th4 = xa_rt_data_packed_cstr("m4b_str_err_raw", "err", _Th3),
    _Th5 = xa_rt_data_packed_cstr("m4b_cstr_xa_cli_main", "xa-cli-main", _Th4),
    _Th6 = xa_rt_data_packed_cstr(
        "m4b_msg_init_oom",
        "Out of memory: cannot map the GC heap (try a smaller --gc-size)\n",
        _Th5
    ),
    _Th7 = xa_rt_data_packed_cstr("m4b_fl_dashdash", "--", _Th6),
    _Th8 = xa_rt_data_packed_cstr("m4b_fl_gcsize", "--gc-size", _Th7),
    _Th9 = xa_rt_data_packed_cstr("m4b_fl_gcthresh", "--gc-thresh", _Th8),
    _Th10 = xa_rt_data_packed_cstr("m4b_fl_gcs", "-s", _Th9),
    _Th11 = xa_rt_data_packed_cstr("m4b_fl_sbworker", "--sandbox-worker", _Th10),
    _Th12 = xa_rt_data_packed_cstr("m4b_fl_call", "--call", _Th11),
    _Th13 = xa_rt_data_packed_cstr("m4b_fl_arg", "--arg", _Th12),
    _Th14 = xa_rt_data_packed_cstr("m4b_fl_intarg", "--int-arg", _Th13),
    _Th15 = xa_rt_data_packed_cstr("m4b_fl_args", "--args", _Th14),
    _Th16 = xa_rt_data_packed_cstr("m4b_fl_filearg", "--file-arg", _Th15),
    _Th17 = xa_rt_data_packed_cstr("m4b_fl_filearg2", "--file-arg2", _Th16),
    _Th18 = xa_rt_data_packed_cstr("m4b_fl_alnfilearg", "--aln-file-arg", _Th17),
    _Th19 = xa_rt_data_packed_cstr("m4b_fl_alnmanifest", "--aln-manifest", _Th18),
    _Th20 = xa_rt_data_packed_cstr("m4b_fl_out", "--out", _Th19),
    _Th21 = xa_rt_data_packed_cstr("m4b_fl_outelf", "--out-elf", _Th20),
    _Th22 = xa_rt_data_packed_cstr("m4b_fl_outelfhex", "--out-elf-hex", _Th21),
    _Th23 = xa_rt_data_packed_cstr("m4b_fl_jitaln", "--jit-aln", _Th22),
    _Th24 = xa_rt_data_packed_cstr("m4b_fl_bench", "--bench", _Th23),
    _Th25 = xa_rt_data_packed_cstr("m4b_fl_gcstats", "--gc-stats", _Th24),
    _Th26 = xa_rt_data_packed_cstr("m4b_fl_raw", "--raw", _Th25),
    _Th27 = xa_rt_data_packed_cstr("m4b_fl_fmtprog", "--format-program", _Th26),
    _Th28 = xa_rt_data_packed_cstr("m4b_fl_profile", "--profile", _Th27),
    _Th29 = xa_rt_data_packed_cstr("m4b_fl_profjson", "--profile-json", _Th28),
    _Th30 = xa_rt_data_packed_cstr("m4b_fl_compd", "--compile-daemon", _Th29),
    _Th31 = xa_rt_data_packed_cstr("m4b_fl_rinit", "--repl-init", _Th30),
    _Th32 = xa_rt_data_packed_cstr("m4b_fl_rstep", "--repl-step", _Th31),
    _Th33 = xa_rt_data_packed_cstr("m4b_fl_rreply", "--repl-reply", _Th32),
    _Th34 = xa_rt_data_packed_cstr("m4b_fl_tsep", "--turn-sep", _Th33),
    _Th35 = xa_rt_data_packed_cstr("m4b_fl_sfile", "--script-file", _Th34),
    _Th36 = xa_rt_data_packed_cstr("m4b_env_no_shani", "ALIEN_NO_SHA_NI=", _Th35),
    _Th37 = xa_air_m4b_data_tstr("m4b_msg_bad_try", "xa-try expects a 0-arg function\n", _Th36),
    _Th38 = xa_air_m4b_data_tstr("m4b_msg_sb_try", "xa-try is not available inside a sandbox", _Th37),
    _Th39 = xa_air_m4b_data_tstr("m4b_msg_bad_ret", "return-val outside catch-return\n", _Th38),
    _Th40 = xa_air_m4b_data_tstr("m4b_msg_bad_call", "Unknown exported function\n", _Th39),
    _Th41 = xa_air_m4b_data_tstr("m4b_msg_bad_cli", "Invalid CLI option\n", _Th40),
    _Th42 = xa_air_m4b_data_tstr("m4b_msg_nl", "\n", _Th41),
    _Th43 = xa_air_m4b_data_tstr("m4b_msg_dot", ".", _Th42),
    _Th44 = xa_air_m4b_data_tstr("m4b_msg_bench_pfx", "BENCH_MS=", _Th43),
    _Th45 = xa_air_m4b_data_tstr("m4b_msg_gc_pfx", "GC_COLLECTIONS=", _Th44),
    _Th46 = xa_air_m4b_data_tstr("m4b_msg_gc_peak", " PEAK_LIVE=", _Th45),
    _Th47 = xa_air_m4b_data_tstr("m4b_msg_gc_alloc", " ALLOC_BYTES=", _Th46),
    _Th48 = xa_air_m4b_data_tstr("m4b_msg_gc_minor", " MINOR=", _Th47),
    _Th49 = xa_air_m4b_data_tstr("m4b_msg_gc_major", " MAJOR=", _Th48),
    xa_air_m4b_data_tstr("m4b_msg_gc_wswept", " WEAK_SWEPT=", _Th49).

%% Emit NUL-terminated symbol-name C-strings (`rt_js_<idx>`) for the M4b W^X JIT symbol table.
xa_air_m4b_rt_jsym_strs(Syms, Idx, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> Acc;
        false ->
            xa_air_m4b_rt_jsym_strs(
                al_cdr(Syms),
                (Idx + 1),
                xa_rt_data_cstr(("rt_js_" ++ al_str(Idx)), al_car(Syms), Acc)
            )
    end.

%% Emit `(name-ptr, symbol-addr)` entries terminated by `(0, 0)` for `rt_jit_symtab`.
xa_air_m4b_rt_jsym_ents(Syms, Idx, Acc) ->
    case (Syms =:= nil orelse Syms =:= []) of
        true -> xa_asm(Acc, quad_data(0), quad_data(0));
        false ->
            Lbl = ("rt_js_" ++ al_str(Idx)),
            xa_asm(
                Acc,
                quad_label(Lbl),
                quad_label(al_car(Syms)),
                xa_air_m4b_rt_jsym_ents(al_cdr(Syms), (Idx + 1))
            )
    end.

%% Emit the `rt_jit_symtab` lookup table: an `__xa_arch_x64_air` sentinel entry (routing `xa-jit-compile` to the
%% AIR x86-64 JIT) then `(name-ptr, addr)` entries for every linkable M4b runtime symbol.
xa_air_m4b_rt_symtab_onto(JitSyms, Acc) ->
    case (JitSyms =:= nil orelse JitSyms =:= []) of
        true -> xa_asm(Acc, label("rt_jit_symtab"), quad_data(0), quad_data(0));
        false ->
            Acc1 = xa_asm(Acc, label("rt_js_arch"), ascii("__xa_arch_x64_air"), zero_bytes(1), align8()),
            _Th1 = Acc1,
            _Th2 = xa_air_m4b_rt_jsym_strs(JitSyms, 0, _Th1),
            _Th3 = xa_asm_lbl("rt_jit_symtab", _Th2),
            _Th4 = xa_op1("quad-label", "rt_js_arch", _Th3),
            _Th5 = xa_op1("quad-data", 1, _Th4),
            xa_air_m4b_rt_jsym_ents(JitSyms, 0, _Th5)
    end.

%% Emit a bare label pseudo-instruction `(0 nm)` onto an IR accumulator (pipeline helper).
xa_asm_lbl(Nm, Acc) ->
    al_cons([0, Nm], Acc).

%% Record all string-named label definitions from an IR data list into an assembler label table.
xa_air_m4b_collect_data_lbls(Xs, Tbl) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Tbl;
        false ->
            F = al_car(Xs),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= 0) andalso is_list(al_nth(1, F))) of
                true -> xa_air_m4b_collect_data_lbls(al_cdr(Xs), xa_lbl_put(al_nth(1, F), true, Tbl));
                false -> xa_air_m4b_collect_data_lbls(al_cdr(Xs), Tbl)
            end
    end.

%% Assemble the complete M4b runtime `.data` section: GC root ranges, hash buckets, scalars, strings, builtin closures, and JIT symtab.
xa_air_m4b_rt_data_opts(BcloRefs, JitSyms) ->
    _Th1 = xa_asm(
        nil,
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
        xa_rt_act_emit_u32s_onto([66051, 67438087, 134810123, 202182159]),
        label("m4b_shani_k32"),
        xa_rt_act_emit_u32s_onto(xa_rt_act_sha_k_list()),
        align8()
    ),
    _Th2 = xa_air_m4b_rt_data_scalars(_Th1),
    _Th3 = xa_air_m4b_rt_data_cstrs(_Th2),
    _Th4 = xa_air_m4b_data_bclos(BcloRefs, xa_air_rt_bclo_table(), _Th3),
    _Th5 = xa_air_m4b_rt_symtab_onto(JitSyms, _Th4),
    lists:reverse(_Th5).

%% Emit the PAL-only `.data` globals (tracked perm slabs, --lib lifecycle and library-thread state, pool worker
%% handle table, init error buffer) appended only to relocatable x86-64-linux objects: static zero-libc ELF binaries
%% never reference them, and the 8 KiB Darwin futex table is never needed on Linux.
xa_air_m4b_rt_data_pal() ->
    lists:reverse(begin
    _Th1 = xa_asm(nil, align8()),
    _Th2 = xa_rt_data_q("rt_perm_chunk_head", 0, _Th1),
    _Th3 = xa_rt_data_q("rt_lib_lifecycle_lock", 0, _Th2),
    _Th4 = xa_rt_data_q("rt_lib_init_state", 0, _Th3),
    _Th5 = xa_rt_data_q("rt_lib_err_active", 0, _Th4),
    _Th6 = xa_rt_data_q("rt_lib_init_owner", 0, _Th5),
    _Th7 = xa_rt_data_q("rt_lib_tc_count", 0, _Th6),
    _Th8 = xa_rt_data_q("rt_lib_tc_key", 0, _Th7),
    _Th9 = xa_rt_data_q("rt_lib_thr_live", 0, _Th8),
    _Th10 = xa_rt_data_q("rt_lib_stopping", 0, _Th9),
    _Th11 = xa_rt_data_q("rt_pool_stop", 0, _Th10),
    _Th12 = xa_rt_data_q("rt_lib_orphan_msgs", 0, _Th11),
    _Th13 = xa_rt_data_q("rt_has_fsgsbase", 0, _Th12),
    _Th14 = xa_air_m4b_data_z("rt_lib_pool_thr", 128, _Th13),
    xa_air_m4b_data_z("rt_lib_init_errbuf", 256, _Th14)
end).

%% PAL-only `.data` globals of a relocatable x86-64 object for target descriptor td: xa-air-m4b-rt-data-pal plus, on
%% Windows, the 8 KiB rt_pal_futex_table that holds all Win32 PAL state (SRW locks, condition variables, fd table).
xa_air_m4b_rt_data_pal_for(Td) ->
    case ((not (Td =:= nil orelse Td =:= [])) andalso al_truthy(xa_air_rt_target_windows_p(Td))) of
        true ->
            xa_append_fast(
                xa_air_m4b_rt_data_pal(),
                lists:reverse(xa_air_m4b_data_z("rt_pal_futex_table", 8192, xa_asm(nil, align8())))
            );
        false -> xa_air_m4b_rt_data_pal()
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

