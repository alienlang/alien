% [Alien pure view (erlang) | 31 fns, 0 structs | 7 effectful]
-module(alien_mod).
-export([xa_acr_c_par_compile_user_chunk/1, xa_acr_c_drop_dio_epoll_forms/2, xa_acr_c_drop_dio_epoll_sigs/2, xa_acr_compile_elf_packed/1, xa_acr_compile_elf_o2_packed/1, xa_acr_compile_elf_coop_packed/1, xa_acr_c_quad_after_p/3, xa_acr_selftest_frame_guard/0, xa_acr_selftest_all/0]).

%% Verify lowered SSA argument types match the exact expected native ABI parameter types.
% local
xa_acr_c_asm_args_match(Args, Types, Table) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> (Types =:= nil orelse Types =:= []);
        false -> case (Types =:= nil orelse Types =:= []) of
            true -> nil;
            false -> case (xa_air_v_op_type(al_car(Args), Table) =:= al_car(Types)) of
                true -> xa_acr_c_asm_args_match(al_cdr(Args), al_cdr(Types), Table);
                false -> nil
            end
        end
    end.

%% Check a lowered call or tailcall against the indexed handwritten ASM root signature map.
% local
xa_acr_c_asm_sig_ok(Args, Rets, Table, RootsM) ->
    Root = xa_sb_get_val(xa_air_v_callee_name(Args), RootsM),
    case (Root =:= nil orelse Root =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_nth(2, Root) =:= Rets) of
                true ->
                    xa_acr_c_asm_args_match(al_cdr(Args), al_nth(1, Root), Table);
                false -> nil
            end
    end.

%% Walk all instructions in one AIR-L block and fail closed on any ASM root signature mismatch.
% local
xa_acr_c_check_asm_insts(Is, I, N, Table, RootsM) ->
    case (I >= N) of
        true -> true;
        false ->
            Ins = xa_air_v_inst_at(Is, I),
            Op = xa_air_inst_op(Ins),
            case (al_truthy(xa_air_v_any_call_op_p(Op)) andalso
                (not al_truthy(xa_acr_c_asm_sig_ok(
                    xa_air_inst_args(Ins),
                    xa_acr_param_types(xa_air_inst_dsts(Ins), nil),
                    Table,
                    RootsM
                )))) of
                true -> error(("acr-compile: ASM call signature mismatch: " ++ xa_air_v_callee_name(xa_air_inst_args(Ins))));
                false -> xa_acr_c_check_asm_insts(Is, al_wrap((I + 1)), N, Table, RootsM)
            end
    end.

%% Walk all blocks and tailcall terminators of one AIR-L function to verify ASM root signatures.
% local
xa_acr_c_check_asm_blocks(Bs, I, N, Table, Rets, RootsM) ->
    case (I >= N) of
        true -> true;
        false ->
            B = xa_air_v_blk_at(Bs, I),
            Is = xa_air_blk_insts(B),
            Term = xa_air_blk_term(B),
            Op = xa_air_term_op(Term),
            xa_acr_c_check_asm_insts(Is, 0, xa_air_v_ninsts(Is), Table, RootsM),
            case (((Op =:= "tailcall.rt") orelse (Op =:= "tailcall") orelse (Op =:= "tailcall.u")) andalso
                (not al_truthy(xa_acr_c_asm_sig_ok(xa_air_term_args(Term), Rets, Table, RootsM)))) of
                true -> error(("acr-compile: ASM tailcall signature mismatch: " ++ xa_air_v_callee_name(xa_air_term_args(Term))));
                false -> xa_acr_c_check_asm_blocks(Bs, al_wrap((I + 1)), N, Table, Rets, RootsM)
            end
    end.

%% Walk every lowered optional runtime routine against the indexed handwritten ASM root map.
% local
xa_acr_c_check_asm_calls_m(Fs, RootsM) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> true;
        false ->
            F = al_car(Fs),
            Bs = xa_air_fn_blocks(F),
            xa_acr_c_check_asm_blocks(Bs, 0, xa_air_v_nblks(Bs), xa_air_fn_valtbl(F), xa_air_fn_rets(F), RootsM),
            xa_acr_c_check_asm_calls_m(al_cdr(Fs), RootsM)
    end.

%% Check every lowered optional runtime routine against declared handwritten ASM root signatures.
% local
xa_acr_c_check_asm_calls(Fs, Roots) ->
    xa_acr_c_check_asm_calls_m(Fs, xa_acr_index_asm_roots(Roots, #{})).

%% Optimize one compiled x86-64 user function IR list, matching stock non-sandbox -O2 peephole quality.
% local
xa_acr_c_peephole(IrList, Cmod, O2P) ->
    case (al_truthy(O2P) orelse al_null(xa_cmod_sandbox_p(Cmod))) of
        true -> xa_peephole_o2(IrList);
        false -> xa_peephole_for_mod(IrList, Cmod)
    end.

%% Verify post-RA CFG directly on the numeric peephole output; the public entry still normalizes symbolic fixtures.
% local
xa_acr_c_verify_user_ir(Fname, IrList, JtblMap, PreemptP) ->
    case (PreemptP =:= nil orelse PreemptP =:= []) of
        true -> true;
        false ->
            Vr = xa_acr_verify_post_ra_cfg_norm(Fname, IrList, JtblMap),
            case ((is_list(Vr) andalso Vr =/= []) andalso al_truthy(al_car(Vr))) of
                true -> true;
                false -> error(("acr-compile: post-RA CFG verification failed in " ++ Fname))
            end
    end.

%% Conservative upper bound on the stack bytes one compiled x86-64 function claims below its entry rsp: the return
%% address plus every push / push-i, `sub rsp, +k`, `add rsp, -k`, `lea rsp, [rsp - k]`, and 16 bytes for `and rsp`.
%% Sizes the green-stack guard margin so no guarded entry can step a frame over the guard page (rt_acr_ensure_sched).
% local
xa_acr_c_frame_bytes(IrList, Acc) ->
    case (IrList =:= nil orelse IrList =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(IrList),
            Op = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_car(Ins);
                false -> -1
            end,
            Add = case Op of
                AlCase_1 when AlCase_1 =:= 18; AlCase_1 =:= 20 -> 8;
                12 -> K = al_nth(2, Ins),
                case ((al_nth(1, Ins) =:= 4) andalso is_number(K) andalso (K > 0)) of
                    true -> K;
                    false -> 0
                end;
                11 -> K_1 = al_nth(2, Ins),
                case ((al_nth(1, Ins) =:= 4) andalso is_number(K_1) andalso (K_1 < 0)) of
                    true -> (0 - K_1);
                    false -> 0
                end;
                14 -> K_2 = al_nth(3, Ins),
                case ((al_nth(1, Ins) =:= 4) andalso (al_nth(2, Ins) =:= 4) andalso is_number(K_2) andalso (K_2 < 0)) of
                    true -> (0 - K_2);
                    false -> 0
                end;
                31 -> case (al_nth(1, Ins) =:= 4) of
                    true -> 16;
                    false -> 0
                end;
                _ -> 0
            end,
            xa_acr_c_frame_bytes(al_cdr(IrList), (Acc + Add))
    end.

%% Larger of the running maximum frame claim `mf` and the claim of one compiled function IR list.
% local
xa_acr_c_max_frame(Mf, IrList) ->
    Fb = xa_acr_c_frame_bytes(IrList, 8),
    case (Fb > Mf) of
        true -> Fb;
        false -> Mf
    end.

%% Compile and check one function with a pre-allocated RA target before handing IR to either assembler path.
% local
xa_acr_c_compile_one(Afn, FnLblMap, DataMap, Cmod, O2P, PreemptP, Target) ->
    OldData = xa_cmod_xcmdata(Cmod),
    Res = xa_be_x64_compile_fn_with_tgt(
        Afn,
        FnLblMap,
        DataMap,
        Cmod,
        nil,
        (not al_null(xa_cmod_sandbox_p(Cmod))),
        Target
    ),
    case al_truthy(xa_air_err_p(Res)) of
        true -> error(al_cdr(Res));
        false ->
            Payload = al_cdr(Res),
            NewCmod = al_nth(1, Payload),
            Opt = xa_acr_c_peephole(al_car(Payload), NewCmod, O2P),
            JtblMap = case al_truthy(PreemptP) of
                true -> xa_acr_extract_jtbls(xa_cmod_xcmdata(NewCmod), OldData, nil, #{});
                false -> nil
            end,
            xa_acr_c_verify_user_ir(xa_air_fn_name(Afn), Opt, JtblMap, PreemptP),
            al_cons(Opt, xa_par_reset_code(NewCmod))
    end.

%% Stream checked non-top user definitions sequentially, retaining their maximum frame claim.
% local
xa_acr_c_compile_user_fns_seq(Funcs, FnLblMap, DataMap, Cmod, O2P, PreemptP, Target, Sst, Mf) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> [Cmod, Sst, Mf];
        false ->
            R = xa_acr_c_compile_one(al_car(Funcs), FnLblMap, DataMap, Cmod, O2P, PreemptP, Target),
            Ir = al_car(R),
            xa_acr_c_compile_user_fns_seq(
                al_cdr(Funcs),
                FnLblMap,
                DataMap,
                al_cdr(R),
                O2P,
                PreemptP,
                Target,
                xa_stream_add_fn_ir(Ir, 4194304, Sst),
                xa_acr_c_max_frame(Mf, Ir)
            )
    end.

%% Compile, verify post-RA CFG, and stream one parallel worker's chunk of ACR user functions.
% local
xa_acr_c_par_compile_user_loop(Funcs, FnLblMap, DataMap, Mod, O2P, PreemptP, Target, Sst, Sdefs, Mf) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> [Mod, Sst, Sdefs, Mf];
        false ->
            R = xa_acr_c_compile_one(al_car(Funcs), FnLblMap, DataMap, Mod, O2P, PreemptP, Target),
            Opt = al_car(R),
            Nmod = al_cdr(R),
            Streamed = xa_par_stream_fn(Opt, Sst, Sdefs),
            xa_acr_c_par_compile_user_loop(
                al_cdr(Funcs),
                FnLblMap,
                DataMap,
                Nmod,
                O2P,
                PreemptP,
                Target,
                al_car(Streamed),
                al_cdr(Streamed),
                xa_acr_c_max_frame(Mf, Opt)
            )
    end.

%% Parallel x86-64 ACR user codegen worker returning a 16-byte-aligned packed chunk plus its max frame claim.
xa_acr_c_par_compile_user_chunk(Task) ->
    BaseId = al_nth(0, Task),
    ChunkFuncs = al_nth(1, Task),
    Mod1b = al_nth(2, Task),
    FnLblMap = al_nth(3, Task),
    DataMap = al_nth(4, Task),
    O2P = al_nth(5, Task),
    PreemptP = al_nth(6, Task),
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
    Res = xa_acr_c_par_compile_user_loop(
        ChunkFuncs,
        FnLblMap,
        DataMap,
        M0,
        O2P,
        PreemptP,
        Target,
        xa_stream_new(0, nil),
        nil,
        0
    ),
    MfMod = al_nth(0, Res),
    Csst = al_nth(1, Res),
    Sdefs = al_nth(2, Res),
    ChunkMf = al_nth(3, Res),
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
        xa_cmod_xcmcold(MfMod),
        xa_cmod_xcmsymord(MfMod),
        xa_cmod_xcmstrord(MfMod),
        xa_cmod_xcmbigord(MfMod),
        xa_cmod_xcmquos(MfMod),
        xa_cmod_xcmdata(MfMod),
        ChunkMf
    ].

%% Fold the maximum frame byte claim across all parallel x86-64 worker chunk results.
% local
xa_acr_c_fold_chunk_mf(ResVec, I, N, Mf) ->
    case (I >= N) of
        true -> Mf;
        false ->
            Cmf = al_nth(11, al_at(ResVec, I)),
            xa_acr_c_fold_chunk_mf(
                ResVec,
                al_wrap((I + 1)),
                N,
                case (Cmf > Mf) of
                    true -> Cmf;
                    false -> Mf
                end
            )
    end.

%% Compile and post-RA verify non-top user functions using parallel pmap-vec workers when >= 16 functions exist.
% local
xa_acr_c_compile_user_fns(Funcs, ModData, FnLblMap, DataMap, Cmod, O2P, PreemptP, Sst, Mf) ->
    NFns = xa_list_len(Funcs),
    case ((NFns >= 16) andalso al_null(xa_cmod_sandbox_p(Cmod))) of
        true ->
            Cmodp = xa_air_preintern_data_loop(ModData, Cmod),
            Cmodw = xa_air_strip_cmod_worker(Cmodp, xa_cmod_xcmprof(Cmodp)),
            Nworkers = case (NFns >= 32) of
                true -> 8;
                false -> 4
            end,
            Id0 = xa_cmod_xcmid(Cmodp),
            Tasks = xa_air_split_chunks_rr(Funcs, Nworkers, Id0, 10000000, Cmodw, FnLblMap, DataMap, O2P, PreemptP),
            ResVec = pmap_vec(fun xa_acr_c_par_compile_user_chunk/1, Tasks),
            Mf1 = xa_acr_c_fold_chunk_mf(ResVec, 0, al_len(ResVec), Mf),
            Pos0 = al_car(Sst),
            Pad0 = xa_align16_pad(Pos0),
            Pos0a = al_wrap((Pos0 + Pad0)),
            Acc0a = xa_push_nops(Pad0, al_nth(2, Sst)),
            Merged = xa_par_merge_chunks_opts(
                ResVec,
                0,
                Cmodp,
                4194304,
                Pos0a,
                al_nth(1, Sst),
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
            [al_car(Merged), al_cdr(Merged), Mf1];
        false ->
            xa_acr_c_compile_user_fns_seq(
                Funcs,
                FnLblMap,
                DataMap,
                Cmod,
                O2P,
                PreemptP,
                xa_air_ra_target_x64(),
                Sst,
                Mf
            )
    end.

%% Compile shaken optional ACR runtime routines in parallel via pmap-vec when >= 16 routines survive.
% local
xa_acr_c_compile_opt_fns(OptFns, OptData, MergedLbls, OptDm, Cmod0d, Sst2) ->
    NOpt = xa_list_len(OptFns),
    case ((NOpt >= 16) andalso al_null(xa_cmod_sandbox_p(Cmod0d))) of
        true ->
            Cmodp = xa_air_preintern_data_loop(OptData, Cmod0d),
            Cmodw = xa_air_strip_cmod_worker(Cmodp, xa_cmod_xcmprof(Cmodp)),
            Nworkers = case (NOpt >= 32) of
                true -> 8;
                false -> 4
            end,
            Id0 = xa_cmod_xcmid(Cmodp),
            Tasks = xa_air_split_chunks_rr(OptFns, Nworkers, Id0, 10000000, Cmodw, MergedLbls, OptDm, nil, nil),
            ResVec = pmap_vec('xa-air-par-compile-chunk', Tasks),
            Pos0 = al_car(Sst2),
            Pad0 = xa_align16_pad(Pos0),
            Pos0a = al_wrap((Pos0 + Pad0)),
            Acc0a = xa_push_nops(Pad0, al_nth(2, Sst2)),
            xa_par_merge_chunks_opts(
                ResVec,
                0,
                Cmodp,
                4194304,
                Pos0a,
                al_nth(1, Sst2),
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
        false -> xa_air_compile_fns_loop(OptFns, MergedLbls, OptDm, Cmod0d, nil, Sst2)
    end.

%% Collect sequential top-init IR while retaining its contribution to the frame guard.
% local
xa_acr_c_compile_top_fns(Funcs, FnLblMap, DataMap, Cmod, O2P, PreemptP, Target, Acc, Mf) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> [Cmod, lists:reverse(Acc), Mf];
        false ->
            R = xa_acr_c_compile_one(al_car(Funcs), FnLblMap, DataMap, Cmod, O2P, PreemptP, Target),
            Ir = al_car(R),
            xa_acr_c_compile_top_fns(
                al_cdr(Funcs),
                FnLblMap,
                DataMap,
                al_cdr(R),
                O2P,
                PreemptP,
                Target,
                al_cons(Ir, Acc),
                xa_acr_c_max_frame(Mf, Ir)
            )
    end.

%% Rewrite the normalized ACR .data so the quad after (label "acr_max_frame") holds `mf`; fails closed when the
%% label or its quad is missing (the runtime would otherwise size the guard margin for a zero-byte frame).
% local
xa_acr_c_patch_max_frame(Xs, Mf, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> error("acr-compile: acr_max_frame missing from the ACR runtime .data");
        false -> case (al_pairp(al_car(Xs)) andalso
            (al_car(al_car(Xs)) =:= 0) andalso
            (al_nth(1, al_car(Xs)) =:= "acr_max_frame")) of
            true -> case (al_pairp(al_cdr(Xs)) andalso
                al_pairp(al_car(al_cdr(Xs))) andalso
                (al_car(al_car(al_cdr(Xs))) =:= 46)) of
                true -> xa_append_fast(lists:reverse(Acc), [al_car(Xs) | al_cons([46, Mf], al_cdr(al_cdr(Xs)))]);
                false -> error("acr-compile: acr_max_frame is not followed by a quad")
            end;
            false -> xa_acr_c_patch_max_frame(al_cdr(Xs), Mf, al_cons(al_car(Xs), Acc))
        end
    end.

%% Filter out legacy rt_acr_epoll_wait_fd from dirty-io forms (replaced by acr-reactor.aln).
xa_acr_c_drop_dio_epoll_forms(Forms, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            IsEp = ((is_list(F) andalso F =/= []) andalso
                (xa_air_rt_kw_str(al_car(F)) =:= "routine") andalso
                al_pairp(al_cdr(F)) andalso
                (al_nth(1, F) =:= "rt_acr_epoll_wait_fd")),
            xa_acr_c_drop_dio_epoll_forms(
                al_cdr(Forms),
                case al_truthy(IsEp) of
                    true -> Acc;
                    false -> al_cons(F, Acc)
                end
            )
    end.

%% Filter out legacy rt_acr_epoll_wait_fd from dirty-io expected-sigs (replaced by acr-reactor.aln).
xa_acr_c_drop_dio_epoll_sigs(Sigs, Acc) ->
    case (Sigs =:= nil orelse Sigs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            S = al_car(Sigs),
            xa_acr_c_drop_dio_epoll_sigs(
                al_cdr(Sigs),
                case (al_car(S) =:= "rt_acr_epoll_wait_fd") of
                    true -> Acc;
                    false -> al_cons(S, Acc)
                end
            )
    end.

%% Emit legacy x86-64 rt_acr_sys_epoll_wait stub solely to satisfy dead op 9 in untouched acr-dirty-io.aln.
% local
xa_acr_c_legacy_epoll_wait_asm() ->
    lists:reverse(xa_asm(nil, label("rt_acr_sys_epoll_wait"), mov_rr(10, 1), mov_ri(0, 232), syscall(), ret())).

%% Construct the combined ACR runtime + dirty I/O + epoll reactor + par manifest for x86-64 compilation.
% local
xa_acr_c_full_manifest() ->
    DioForms = xa_acr_c_drop_dio_epoll_forms(xa_acr_dio_forms(), nil),
    DioSigs = xa_acr_c_drop_dio_epoll_sigs(xa_acr_dio_expected_sigs(), nil),
    AllForms = xa_append_fast(
        xa_acr_rt_forms(),
        xa_append_fast(DioForms, xa_append_fast(xa_acr_reactor_forms(), xa_acr_par_forms()))
    ),
    AllSigs = xa_append_fast(
        xa_acr_rt_expected_sigs(),
        xa_append_fast(DioSigs, xa_append_fast(xa_acr_reactor_expected_sigs(), xa_acr_par_expected_sigs()))
    ),
    AllAsm = xa_append_fast(
        xa_acr_rt_asm_ir(),
        xa_append_fast(xa_acr_reactor_x64_asm_ir(), xa_acr_c_legacy_epoll_wait_asm())
    ),
    AllRoots = xa_append_fast(
        xa_acr_rt_asm_roots(),
        xa_append_fast(
            xa_acr_reactor_asm_roots(),
            [["rt_acr_sys_epoll_wait", ["i64", "i64", "i64", "i64"], ["i64"]]]
        )
    ),
    AllData = xa_append_fast(
        xa_acr_rt_data_ir(),
        xa_append_fast(xa_acr_dio_data_ir(), xa_append_fast(xa_acr_reactor_data_ir(), xa_acr_par_data_ir()))
    ),
    AllDlbls = xa_append_fast(
        xa_acr_rt_data_labels(),
        xa_append_fast(
            xa_acr_dio_data_labels(),
            xa_append_fast(xa_acr_reactor_data_labels(), xa_acr_par_data_labels())
        )
    ),
    AllRelocs = xa_append_fast(
        xa_acr_rt_reloc_targets(),
        xa_append_fast(
            xa_acr_dio_reloc_targets(),
            xa_append_fast(xa_acr_reactor_reloc_targets(), xa_acr_par_reloc_targets())
        )
    ),
    xa_acr_mk_manifest(
        "xa_acr_runtime_dio_reactor_par",
        AllForms,
        AllSigs,
        nil,
        AllAsm,
        AllRoots,
        AllData,
        AllDlbls,
        AllRelocs
    ).

%% Compile user forms with the bundled ACR green-actor runtime into a packed static ELF64 binary.
%% Rejects JIT-host programs fail-closed, runs audit/rewrite + preemption poll pass, live-lowers the
%% validated ACR runtime manifest, tree-shakes stock runtime via merged refs, verifies every user
%% function post-RA CFG when preempt-p is truthy, and emits extended static .data.
% local
% !caps: (!jit !io !try)
xa_acr_compile_user_forms(Forms, O2P, PreemptP) ->
    S1 = xa_air_m4b_stage1_user(Forms, "all", true, true, O2P),
    TopFn = al_nth(0, S1),
    FnLblMap0 = al_nth(1, S1),
    Cmod0b = al_nth(2, S1),
    DataMap = al_nth(3, S1),
    Lmod0 = al_nth(4, S1),
    UsesJitP = al_nth(5, S1),
    BcloRefs0 = al_nth(6, S1),
    case al_truthy(UsesJitP) of
        true -> error("acr-compile: JIT-host compilation is not supported by the ACR runtime");
        false ->
            PassRes = xa_acr_audit_and_rewrite_mod(Lmod0, Cmod0b, BcloRefs0, PreemptP),
            Lmod1 = al_nth(0, PassRes),
            BcloRefs1 = al_nth(1, PassRes),
            FnLblMap = xa_acr_par_bclo_fn_lbls(xa_acr_reactor_bclo_fn_lbls(xa_acr_dio_bclo_fn_lbls(xa_acr_rt_bclo_fn_lbls(FnLblMap0)))),
            Man = xa_acr_c_full_manifest(),
            Manifest = xa_acr_prepare_manifest(Man),
            StockRaw = al_cdr(Manifest),
            Vr = al_car(Manifest),
            case (not al_truthy(xa_acr_ok_p(Vr))) of
                true -> error(al_cdr(Vr));
                false -> case (not al_null(xa_acr_man_bridge_map(Man))) of
                    true -> error("acr-compile: unexpected bridge-map in bundled ACR runtime manifest");
                    false -> Vv = al_cdr(Vr),
                    OptData = al_nth(0, Vv),
                    OptRforms0 = al_nth(1, Vv),
                    OptSigs = al_nth(2, Vv),
                    OptLbls = al_nth(3, Vv),
                    AsmNorm = al_nth(4, Vv),
                    DataNorm0 = al_nth(5, Vv),
                    UserLfuncs = xa_air_mod_funcs(Lmod1),
                    URefs0 = xa_air_rt_shake_scan_mod_fns(UserLfuncs, nil),
                    OptUserRefs = case (BcloRefs1 =:= nil orelse BcloRefs1 =:= []) of
                        true -> URefs0;
                        false -> xa_rev_prepend(BcloRefs1, URefs0)
                    end,
                    AsmOptRefs = xa_acr_scan_x64_asm_refs(AsmNorm, nil),
                    Shaken = xa_acr_shake_opt_bundle(OptRforms0, DataNorm0, AsmOptRefs, OptUserRefs, FnLblMap, "x86-64"),
                    OptRforms = al_nth(0, Shaken),
                    DataNorm = al_nth(1, Shaken),
                    MergedSigs = xa_acr_merge_map(OptSigs, al_nth(2, StockRaw)),
                    MergedLbls = xa_acr_merge_map(OptLbls, al_nth(3, StockRaw)),
                    OptFns0 = xa_air_rt_lower_routines(OptRforms, "x86-64", MergedSigs),
                    OptFns = xa_air_l_fix_effects_opts(OptFns0, true),
                    _AsmOk = xa_acr_c_check_asm_calls(OptFns, xa_acr_man_asm_roots(Man)),
                    OptLmod = xa_air_mk_mod(xa_acr_man_name(Man), OptData, OptFns, ["privileged"]),
                    Ver = xa_air_verify_mod_opts(OptLmod, true),
                    case al_null(al_nth(0, Ver)) of
                        true -> error(("acr-compile: optional AIR verification failed: " ++ xa_be_x64_join_errs(al_nth(1, Ver))));
                        false ->
                            URefs1 = xa_air_rt_shake_scan_mod_fns(OptFns, URefs0),
                            AsmRefs = xa_acr_rt_stock_asm_refs(),
                            URefs = case (AsmRefs =:= nil orelse AsmRefs =:= []) of
                                true -> URefs1;
                                false -> xa_append_fast(AsmRefs, URefs1)
                            end,
                            S2 = xa_air_m4b_stage2_rt_from_refs(URefs, Cmod0b, nil, BcloRefs1, nil, nil),
                            Cmod0d = al_nth(0, S2),
                            Sst2 = al_nth(1, S2),
                            BcloRefs = al_nth(2, S2),
                            OptDm = xa_be_x64_build_data_map_loop(OptData, #{}),
                            Opr = xa_acr_c_compile_opt_fns(OptFns, OptData, MergedLbls, OptDm, Cmod0d, Sst2),
                            CmodOpt = xa_cmod_upd(al_car(Opr), ':code', nil),
                            SstOpt0 = al_cdr(Opr),
                            SstOpt = case (AsmNorm =:= nil orelse AsmNorm =:= []) of
                                true -> SstOpt0;
                                false -> xa_stream_add_ir(AsmNorm, 4194304, SstOpt0)
                            end,
                            FSp = xa_air_split_top_fn(UserLfuncs, TopFn, xa_cmod_xcmfuns(CmodOpt), nil, nil),
                            Fpr = xa_acr_c_compile_user_fns(
                                al_car(FSp),
                                xa_air_mod_data(Lmod1),
                                FnLblMap,
                                DataMap,
                                CmodOpt,
                                O2P,
                                PreemptP,
                                SstOpt,
                                0
                            ),
                            Cmod1 = xa_cmod_upd(al_nth(0, Fpr), ':code', nil),
                            Sst3 = al_nth(1, Fpr),
                            Tpr = xa_acr_c_compile_top_fns(
                                al_cdr(FSp),
                                FnLblMap,
                                DataMap,
                                Cmod1,
                                O2P,
                                PreemptP,
                                xa_air_ra_target_x64(),
                                nil,
                                al_nth(2, Fpr)
                            ),
                            Ipr = xa_air_m4b_compile_init_program(al_nth(0, Tpr), TopFn, Sst3),
                            Modf = al_car(Ipr),
                            Sstf = xa_air_stream_irs(al_nth(1, Tpr), al_cdr(Ipr)),
                            BcloRefsF = xa_air_m4b_merge_bclos(BcloRefs, xa_air_rt_collect_bclo_refs(nil, Modf)),
                            Rtdata0 = xa_air_m4b_rt_data_opts(BcloRefsF, nil),
                            Mf = al_nth(2, Tpr),
                            Rtdata = case (DataNorm =:= nil orelse DataNorm =:= []) of
                                true -> Rtdata0;
                                false -> xa_append_fast(Rtdata0, al_cons([xa_op_id("align8")], xa_acr_c_patch_max_frame(DataNorm, Mf, nil)))
                            end,
                            Udata = xa_build_user_data(Modf),
                            xa_stream_finish_elf_opts(Sstf, Rtdata, Udata, 0, nil)
                    end
                end
            end
    end.

%% Compile user Alien forms with the preemptive ACR green-actor runtime at -O1 into a packed ELF64.
% !caps: (!jit !io !try)
xa_acr_compile_elf_packed(Forms) ->
    xa_acr_compile_user_forms(Forms, nil, true).

%% Compile user Alien forms with the preemptive ACR green-actor runtime at -O2 into a packed ELF64.
% !caps: (!jit !io !try)
xa_acr_compile_elf_o2_packed(Forms) ->
    xa_acr_compile_user_forms(Forms, true, true).

%% Compile user Alien forms with the cooperative (no-preempt ablation) ACR runtime at -O1 into a packed ELF64.
% !caps: (!jit !io !try)
xa_acr_compile_elf_coop_packed(Forms) ->
    xa_acr_compile_user_forms(Forms, nil, nil).

%% Print one self-test result line cleanly regardless of whether the check returned a string or value.
% local
% !caps: !io
xa_acr_c_show_selftest(Res) ->
    print(
        case is_list(Res) of
            true -> Res;
            false -> al_str(Res)
        end
    ).

%% True when the quad right after (label lbl) in normalized .data xs holds exactly v.
xa_acr_c_quad_after_p(Xs, Lbl, V) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> nil;
        false -> case ((al_car(al_car(Xs)) =:= 0) andalso (al_nth(1, al_car(Xs)) =:= Lbl)) of
            true -> ((al_car(al_car(al_cdr(Xs))) =:= 46) andalso (al_nth(1, al_car(al_cdr(Xs))) =:= V));
            false -> xa_acr_c_quad_after_p(al_cdr(Xs), Lbl, V)
        end
    end.

%% Self-test the green-stack frame accounting behind the guard margin: pushes, `sub rsp, +k`, `add rsp, -k`,
%% `lea rsp, [rsp - k]`, `and rsp`, ignoring positive stack restores, running max, and fail-closed .data patching.
% !caps: (!try)
xa_acr_selftest_frame_guard() ->
    Ir = [
        [0, "xfn_fg"],
        [70, 11, 504],
        [22, 4, 11],
        [5, "be", "rt_sb_stack_err"],
        [18, 5],
        [1, 5, 4],
        [20, 3],
        [18, 3],
        [20, 7],
        [12, 4, 4096],
        [11, 4, -64],
        [11, 4, 64],
        [14, 4, 4, -128],
        [14, 4, 4, 128],
        [31, 4, -16],
        [9, "rt_acr_poll"],
        [1, 4, 5],
        [19, 5],
        [21]
    ],
    Fb = xa_acr_c_frame_bytes(Ir, 8),
    Mf = xa_acr_c_max_frame(xa_acr_c_max_frame(0, Ir), [[21]]),
    Dn = xa_norm_insts(xa_acr_rt_data_ir()),
    Pd = xa_acr_c_patch_max_frame(Dn, 12345, nil),
    Miss = al_try(fun() -> xa_acr_c_patch_max_frame([[0, "acr_other"], [46, 0]], 1, nil) end),
    case (not (Fb =:= 4344)) of
        true -> error(("acr-frame-guard-selftest: frame bytes " ++ al_str(Fb) ++ " != 4344"));
        false -> case (not (Mf =:= 4344)) of
            true -> error(("acr-frame-guard-selftest: max frame " ++ al_str(Mf) ++ " != 4344"));
            false -> case (not al_truthy(xa_acr_c_quad_after_p(Pd, "acr_max_frame", 12345))) of
                true -> error("acr-frame-guard-selftest: acr_max_frame was not patched");
                false -> case (not (xa_list_len(Pd) =:= xa_list_len(Dn))) of
                    true -> error("acr-frame-guard-selftest: patch changed the .data length");
                    false -> case ((is_tuple(Miss) andalso element(1, Miss) =:= al_vec) andalso (al_at(Miss, 0) =:= ok)) of
                        true -> error("acr-frame-guard-selftest: missing acr_max_frame label accepted");
                        false -> "acr-frame-guard-selftest ok (frame=4344, patch + fail-closed)"
                    end
                end
            end
        end
    end.

%% Run all ACR compiler self-tests (manifest validation, ASM signatures, runtime, dirty-io, reactor, pass,
%% par, green-stack frame-guard accounting, and opt-in soft-real-time QoS).
% !caps: (!jit !io !try)
xa_acr_selftest_all() ->
    R1 = xa_acr_selftest_manifest(),
    _1 = xa_acr_c_show_selftest(R1),
    R2 = xa_acr_selftest_asm_signature(),
    _2 = xa_acr_c_show_selftest(R2),
    R3 = xa_acr_selftest_runtime(),
    _3 = xa_acr_c_show_selftest(R3),
    R4 = xa_acr_selftest_dirty_io(),
    _4 = xa_acr_c_show_selftest(R4),
    R5 = xa_acr_selftest_reactor(),
    _5 = xa_acr_c_show_selftest(R5),
    R6 = xa_acr_selftest_pass(),
    _6 = xa_acr_c_show_selftest(R6),
    R7 = xa_acr_selftest_par(),
    _7 = xa_acr_c_show_selftest(R7),
    R8 = xa_acr_selftest_frame_guard(),
    _8 = xa_acr_c_show_selftest(R8),
    R9 = xa_acr_selftest_rt_qos(),
    _9 = xa_acr_c_show_selftest(R9),
    "acr-selftest-all ok (9/9)".

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

