% [Alien pure view (erlang) | 249 fns, 0 structs | 4 effectful]
-module(alien_mod).
-export([xa_be_x64_sh_mov_info/1, xa_be_x64_sh_stub/5, xa_be_x64_sh_overlap_p/3, xa_be_x64_sh_slot_touch/3, xa_be_x64_sh_pause_exit_p/2, xa_be_x64_sh_exit_ok_p/3, xa_be_x64_sh_path_body/3, xa_be_x64_sh_moves_dead_p/7, xa_be_x64_sh_gc_lo/2, xa_be_x64_sh_find_push/3, xa_be_x64_sh_hdr_written_p/3, xa_be_x64_sh_flag_src_mask/1, xa_be_x64_sh_hot_arm_p/2, xa_be_x64_sh_cc_class/1, xa_be_x64_sh_moves_wmask/2, xa_be_x64_sh_locs/2, xa_be_x64_sh_any_key_p/2, xa_be_x64_sh_put_keys/2, xa_be_x64_sh_has_sete_p/3, xa_be_x64_sh_moves_reg_store_p/1, xa_be_x64_sh_moves_read_reg_p/1, xa_be_x64_sh_reg_killed_p/4, xa_be_x64_sh_srcs_killed_p/4, xa_be_x64_sh_guard_hazard_p/4, xa_be_x64_sh_first_lbl/3, xa_be_x64_sh_collect/10, xa_be_x64_sh_apply/6, xa_be_x64_sh_maps/3, xa_be_x64_sh_moves_safe_p/2, xa_be_x64_sh_stub_list_p/2, xa_be_x64_stub_hoist/4, xa_be_x64_stub_hoist_run/3, xa_be_x64_jrf_fact/3, xa_be_x64_jrf_all_p/2, xa_be_x64_jrf_rw/5, xa_be_x64_jrf_run_lbls/3, xa_be_x64_jrf_term_p/1, xa_be_x64_jrf_label_facts/3, xa_be_x64_jrf_any_bad_p/1, xa_be_x64_join_reload_fwd/1, xa_be_x64_rtc_ins3_p/4, xa_be_x64_rtc_mv_clear_p/1, xa_be_x64_rtc_epi/3, xa_be_x64_steady_prescan/5, xa_be_x64_sh_rbp_escape_p/1, xa_be_x64_steady_peep/6, xa_be_x64_rt_tailcall_any_p/1, xa_be_x64_rt_tailcall/2, xa_be_x64_gs_grow_p/1, xa_be_x64_gs_pushes/4, xa_be_x64_gs_clobber_ok_p/4, xa_be_x64_gs_local_clobber/6, xa_be_x64_gs_rebuild/5, xa_be_x64_gs_precheck/1, xa_be_x64_gs_has_push_p/1, xa_be_x64_gs_push_rbp_p/1, xa_be_x64_gs_fast_guard_p/3, xa_be_x64_gs_skip_lbls/3, xa_be_x64_guard_sink/2, xa_be_x64_gs_traps_only_p/1, xa_be_x64_fgs_trap_frame_p/1, xa_be_x64_gs_sink_list/3, xa_be_x64_guard_sink_cfg/1, xa_be_x64_nz_ctz_map/1, xa_be_x64_nz_ctz_p/2, xa_be_x64_rmw_map/2, xa_be_x64_rmw_alu_p/1, xa_be_x64_rmw_entry/2, xa_be_x64_rmw_near_p/5, xa_be_x64_emit_rmw/3, xa_be_x64_pred_sets/5, xa_be_x64_pred_add/3, xa_be_x64_ft_align_m/4, xa_be_x64_ft_align_loop/4, xa_be_x64_emit_fn_body_sv_td/20, xa_be_x64_emit_fn_body_sv/19, xa_be_x64_emit_fn_body_ex/18, xa_be_x64_gcd_split/6, xa_be_x64_gcd_skip_nils/3, xa_be_x64_gcd_noreturn_lbl_p/1, xa_be_x64_gcd_mark_traps/3, xa_be_x64_gcd_has_hot_plan_p/2, xa_be_x64_gcd_hot_blks/11, xa_be_x64_gcd_has_back_p/3, xa_be_x64_gcd_seed_back/5, xa_be_x64_gcd_succ_in_loop_p/3, xa_be_x64_gcd_loop_sweep/6, xa_be_x64_gcd_loop_fix/5, xa_be_x64_gcd_max_loop_plan/5, xa_be_x64_gcd_safe_floor/5, xa_be_x64_gcd_filter_plan/4, xa_be_x64_gcd/5, xa_be_x64_gcd_cold_idx/3, xa_be_x64_gcd_set_count/4, xa_be_x64_emit_fn_body/17, xa_be_x64_sv_scan_blks/5, xa_be_x64_sv_init_loop/4, xa_be_x64_sv_deps_ok_p/2, xa_be_x64_sv_prune_pass/4, xa_be_x64_sv_fixpoint/2, xa_be_x64_compute_sv_lbls/2, xa_be_x64_compute_nogc_fns/1, xa_be_x64_rt_nhr_p/1, xa_be_x64_leaf_fns/2, xa_be_x64_leaf_call_p/4, xa_be_x64_compute_nhr_fns/1, xa_be_x64_mk_nhr_ctx/2, xa_be_x64_fn_local_nhr_p/1, xa_be_x64_ipra_init/2, xa_be_x64_ipra_callees/3, xa_be_x64_ipra_callees_blks/5, xa_be_x64_ipra_callees_insts/5, xa_cmod_map_p/1, xa_be_x64_ipra_leaf_set/3, xa_be_x64_ipra_int_ty_p/1, xa_be_x64_ipra_int_tys_p/1, xa_be_x64_ipra_int_params_p/1, xa_be_x64_ipra_int_args_p/2, xa_be_x64_ipra_int_dsts_p/1, xa_be_x64_ipra_record/3, xa_be_x64_ipra_own_lbls/2, xa_be_x64_ipra_put_lbls/3, xa_be_x64_ipra_tgt_mask/3, xa_be_x64_ipra_ins_mask/3, xa_be_x64_ipra_ir_mask/4, xa_be_x64_ipra_gpr_name/1, xa_be_x64_ipra_mask_names/3, xa_be_x64_ipra_arg_mask/1, xa_be_x64_ipra_apply/3, xa_be_x64_ipra_apply_blks/6, xa_be_x64_ipra_apply_insts/6, xa_be_x64_ipra_site_mask/4, xa_be_x64_compile_fn_with_facts_nhr/10, xa_be_x64_compile_fn_with_facts_ipra/11, xa_be_x64_compile_fn_with_tgt/7, xa_be_x64_map_or_nil/1, xa_be_x64_ra_remat/5, xa_be_x64_ra_remat_ipra/6, xa_be_x64_ra_remat_core/6, xa_be_x64_compile_fn_ra_sv_td_nhr/11, xa_be_x64_fpx_label_map/1, xa_be_x64_compile_fn_ra_sv_td_ipra/12, xa_be_x64_compile_fn_legalized/12, xa_be_x64_final_ir_err/3, xa_be_x64_compile_fn_ra_sv_td/10, xa_be_x64_compile_fn_ra_sv/8, xa_be_x64_compile_fn_ra/7, xa_be_x64_compile_fn_opts/6, xa_be_x64_compile_fn/5, xa_be_x64_build_data_map_loop/2, xa_be_x64_data_quote/4, xa_be_x64_ipra_align/3, xa_be_x64_compile_mod_loop_tgt_sv/9, xa_be_x64_compile_mod_loop_tgt/8, xa_be_x64_compile_mod_loop_opts/7, xa_be_x64_compile_mod_loop/6, xa_be_x64_compile_mod_full_opts/7, xa_be_x64_compile_mod_opts/5, xa_be_x64_compile_mod/4, xa_be_x64_nogc_fixture_cli/0, xa_be_x64_emit_air_raw_elf/1, xa_be_x64_jit_ext_tbl/2, xa_be_x64_jit_seed_tbl/3, xa_be_x64_jit_lookup_ext/2, xa_be_x64_jit_rel32_safe_p/2, xa_be_x64_jit_collect_lbls/2, xa_be_x64_jit_collect_irs_lbls/2, xa_be_x64_jit_need_lbls/3, xa_be_x64_jit_need_irs/3, xa_be_x64_jit_ext_need/3, xa_be_x64_jit_norm_irs/2, xa_be_x64_jit_ext_target/2, xa_be_x64_cmod_reset_code/1, xa_be_x64_cmod_reset_hot/1, xa_be_x64_cmod_set_pure_o2/2, xa_be_x64_jit_free_ven_id/3, xa_be_x64_jit_add_veneer/5, xa_be_x64_jit_rw_branch/8, xa_be_x64_jit_rw_ins/6, xa_be_x64_jit_rw_loop/6, xa_be_x64_jit_rewrite_data/4, xa_be_x64_jit_stream_irs/6, xa_be_x64_emit_jit/6, xa_be_x64_jit_init_program_ir/3, xa_be_x64_jit_compile_irs_seq/11, xa_be_x64_jit_par_span/0, xa_be_x64_jit_par_cmod/2, xa_be_x64_jit_par_chunk/1, xa_be_x64_jit_par_tasks/12, xa_be_x64_jit_fn_weight_loop/4, xa_be_x64_jit_fn_weights/2, xa_be_x64_jit_par_next_j/4, xa_be_x64_jit_par_split/8, xa_be_x64_jit_sum/2, xa_be_x64_jit_par_merge_ord/6, xa_be_x64_jit_par_ren_lbl/2, xa_be_x64_jit_par_ren_hit_p/2, xa_be_x64_jit_par_ren_insts/3, xa_be_x64_jit_par_ren_irs/3, xa_be_x64_jit_par_merge/13, xa_be_x64_jit_par_compile_irs/8, xa_be_x64_jit_par_nchunks/1, xa_be_x64_jit_compile_irs/9, xa_be_x64_compile_jit_from_cmod/3, xa_be_x64_jit_frontend/1, xa_be_x64_compile_jit/3, xa_be_x64_compile_jit_sandbox/4]).

%% Classify a hoistable stub move as `(list kind dst read-key)`: kind 'reg (GPR destination) or 'slot (8-byte
%% `[rbp + off]` destination below the GC count header), read-key the GPR id or slot offset it reads (nil for an
%% immediate). Only non-faulting, flag-free moves qualify; anything else is nil.
xa_be_x64_sh_mov_info(Ins) ->
    Op = al_car(Ins),
    case Op of
        1 -> D = al_nth(1, Ins),
        S = al_nth(2, Ins),
        case ((D =:= 4) orelse
            (D =:= 5) orelse
            (D =:= 12) orelse
            (D =:= 13) orelse
            (D =:= S) orelse
            (S =:= 4) orelse
            (S =:= 5)) of
            true -> nil;
            false -> [reg, D, S]
        end;
        2 -> D_1 = al_nth(1, Ins),
        Off = al_nth(3, Ins),
        case ((al_nth(2, Ins) =:= 5) andalso
            (Off < -8) andalso
            ((Off band 7) =:= 0) andalso
            (not (D_1 =:= 4)) andalso
            (not (D_1 =:= 5)) andalso
            (not (D_1 =:= 12)) andalso
            (not (D_1 =:= 13))) of
            true -> [reg, D_1, Off];
            false -> nil
        end;
        3 -> Off_1 = al_nth(2, Ins),
        S_1 = al_nth(3, Ins),
        case ((al_nth(1, Ins) =:= 5) andalso
            (Off_1 < -8) andalso
            ((Off_1 band 7) =:= 0) andalso
            (not (S_1 =:= 4)) andalso
            (not (S_1 =:= 5))) of
            true -> [slot, Off_1, S_1];
            false -> nil
        end;
        4 -> D_2 = al_nth(1, Ins),
        case ((D_2 =:= 4) orelse (D_2 =:= 5) orelse (D_2 =:= 12) orelse (D_2 =:= 13)) of
            true -> nil;
            false -> [reg, D_2, nil]
        end;
        142 -> Off_2 = al_nth(2, Ins),
        case ((al_nth(1, Ins) =:= 5) andalso (Off_2 < -8) andalso ((Off_2 band 7) =:= 0)) of
            true -> [slot, Off_2, nil];
            false -> nil
        end;
        _ -> nil
    end.

%% Return `(cons moves lt)` when the instructions from index `i` are 1..2 hoistable moves then `(7 lt)` to a local
%% label, else nil.
xa_be_x64_sh_stub(Iv, I, N, K, Acc) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Iv, I),
            Op = al_car(Ins),
            case (Op =:= 7) of
                true -> Lt = al_nth(1, Ins),
                case ((K > 0) andalso al_truthy(xa_be_x64_peep_local_lbl_p(Lt))) of
                    true -> al_cons(lists:reverse(Acc), Lt);
                    false -> nil
                end;
                false -> case (K >= 2) of
                    true -> nil;
                    false -> case al_null(xa_be_x64_sh_mov_info(Ins)) of
                        true -> nil;
                        false -> xa_be_x64_sh_stub(Iv, al_wrap((I + 1)), N, al_wrap((K + 1)), al_cons(Ins, Acc))
                    end
                end
            end
    end.

%% True when the access `[disp, disp + w)` overlaps the 8-byte slot at `off`.
xa_be_x64_sh_overlap_p(Disp, W, Off) ->
    ((Disp < al_wrap((Off + 8))) andalso (al_wrap((Disp + W)) > Off)).

%% Classify how `ins` touches the 8-byte frame slot `[rbp + off]`: 'kill (exact full overwrite, or the frame teardown
%% `mov rsp, rbp` after which no slot is read), 'use (any read, partial or wide overlap, rbp-based address escape or
%% copy, rbp as a SIB base or index, indirect call, arena call, or, when `groot` marks a counted GC-root slot, any
%% call: every call is a GC safepoint that scans counted slots), or nil (no interaction).
xa_be_x64_sh_slot_touch(Ins, Off, Groot) ->
    Op = al_car(Ins),
    case Op of
        1 -> case (not (al_nth(2, Ins) =:= 5)) of
            true -> nil;
            false -> case (al_nth(1, Ins) =:= 4) of
                true -> kill;
                false -> use
            end
        end;
        AlCase_1 when AlCase_1 =:= 3; AlCase_1 =:= 142 -> case (al_nth(1, Ins) =:= 5) of
            true ->
                D = al_nth(2, Ins),
                case (D =:= Off) of
                    true -> kill;
                    false -> case al_truthy(xa_be_x64_sh_overlap_p(D, 8, Off)) of
                        true -> use;
                        false -> nil
                    end
                end;
            false -> nil
        end;
        AlCase_2 when AlCase_2 =:= 39; AlCase_2 =:= 136; AlCase_2 =:= 144; AlCase_2 =:= 96; AlCase_2 =:= 115; AlCase_2 =:= 98; AlCase_2 =:= 151; AlCase_2 =:= 107; AlCase_2 =:= 122; AlCase_2 =:= 128 -> case ((al_nth(1, Ins) =:= 5) andalso al_truthy(xa_be_x64_sh_overlap_p(al_nth(2, Ins), 32, Off))) of
            true -> use;
            false -> nil
        end;
        AlCase_3 when AlCase_3 =:= 2; AlCase_3 =:= 38; AlCase_3 =:= 135; AlCase_3 =:= 143; AlCase_3 =:= 95; AlCase_3 =:= 114; AlCase_3 =:= 81; AlCase_3 =:= 97; AlCase_3 =:= 111; AlCase_3 =:= 126; AlCase_3 =:= 134; AlCase_3 =:= 171; AlCase_3 =:= 106; AlCase_3 =:= 121; AlCase_3 =:= 127 -> case ((al_nth(2, Ins) =:= 5) andalso al_truthy(xa_be_x64_sh_overlap_p(al_nth(3, Ins), 32, Off))) of
            true -> use;
            false -> nil
        end;
        14 -> case (al_nth(2, Ins) =:= 5) of
            true -> use;
            false -> nil
        end;
        AlCase_4 when AlCase_4 =:= 148; AlCase_4 =:= 40; AlCase_4 =:= 42; AlCase_4 =:= 44; AlCase_4 =:= 187; AlCase_4 =:= 196; AlCase_4 =:= 197; AlCase_4 =:= 210; AlCase_4 =:= 120 -> case ((al_nth(2, Ins) =:= 5) orelse (al_nth(3, Ins) =:= 5)) of
            true -> use;
            false -> nil
        end;
        AlCase_5 when AlCase_5 =:= 41; AlCase_5 =:= 43; AlCase_5 =:= 45; AlCase_5 =:= 188; AlCase_5 =:= 190; AlCase_5 =:= 211 -> case ((al_nth(1, Ins) =:= 5) orelse (al_nth(2, Ins) =:= 5)) of
            true -> use;
            false -> nil
        end;
        AlCase_6 when AlCase_6 =:= 72; AlCase_6 =:= 73; AlCase_6 =:= 74 -> case (al_nth(1, Ins) =:= 5) of
            true -> use;
            false -> nil
        end;
        9 -> Tgt = al_nth(1, Ins),
        case (al_truthy(Groot) orelse (not is_list(Tgt)) orelse (string_find(Tgt, "arena", 0) >= 0)) of
            true -> use;
            false -> nil
        end;
        AlCase_7 when AlCase_7 =:= 54; AlCase_7 =:= 55; AlCase_7 =:= 59; AlCase_7 =:= 243; AlCase_7 =:= 244 -> use;
        _ -> nil
    end.

%% True when the `pause` at index `i` is the unreachable tail of a noreturn trap call (any other `pause`, such as a
%% spin-wait hint, falls through like an ordinary instruction).
xa_be_x64_sh_pause_exit_p(Iv, I) ->
    case (I > 0) of
        true ->
            begin
                P = al_at(Iv, al_wrap((I - 1))),
                case (al_car(P) =:= 9) of true -> xa_be_x64_gcd_noreturn_lbl_p(al_nth(1, P)); false -> nil end
            end;
        false -> nil
    end.

%% At a function exit or noreturn transfer reading GPR mask `mask`, a raw slot is dead and a register is dead unless
%% read; a counted GC-root slot ('groot) is not, since the frame may still be scanned (only the teardown kills it).
xa_be_x64_sh_exit_ok_p(Kind, Dst, Mask) ->
    case (Kind =:= slot) of
        true -> true;
        false -> case (Kind =:= groot) of
            true -> nil;
            false -> ((Mask band al_wrap((1 bsl (Dst band 63)))) =:= 0)
        end
    end.

%% Pop the next unvisited path start from `wl` and walk it, or succeed when every path is proven.
% local
% !unique: Seen: !map
% -spec xa_be_x64_sh_dead_p(any(), any(), any(), any(), any(), any(), any(), map(), any()) -> any().
xa_be_x64_sh_dead_p(Iv, N, LblPos, Kind, Dst, CallArityM, Wl, Seen, Budget) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false -> case maps:is_key(al_car(Wl), Seen) of
            true -> xa_be_x64_sh_dead_p(Iv, N, LblPos, Kind, Dst, CallArityM, al_cdr(Wl), Seen, Budget);
            false -> xa_be_x64_sh_dead_walk(
                Iv,
                N,
                LblPos,
                Kind,
                Dst,
                CallArityM,
                xa_be_x64_sh_path_body(Iv, N, al_car(Wl)),
                al_cdr(Wl),
                al_put(Seen, al_car(Wl), true),
                Budget
            )
        end
    end.

%% First instruction index of a path starting at `s`: a path start at a label (already marked covered) begins at the
%% instruction after it.
xa_be_x64_sh_path_body(Iv, N, S) ->
    case ((S < N) andalso (al_car(al_at(Iv, S)) =:= 0)) of
        true -> al_wrap((S + 1));
        false -> S
    end.

%% Forward walk from index `i` proving that location `dst` ('reg GPR id or 'slot rbp offset) is overwritten before any
%% read on every path or the function exits; local branch targets join the worklist `wl`. The shared instruction
%% budget, unknown transfers and missing labels fail closed (nil).
% local
% !unique: Seen: !map
% -spec xa_be_x64_sh_dead_walk(any(), any(), any(), any(), any(), any(), any(), any(), map(), any()) -> any().
xa_be_x64_sh_dead_walk(Iv, N, LblPos, Kind, Dst, CallArityM, I, Wl, Seen, Budget) ->
    case ((Budget =< 0) orelse (I >= N)) of
        true -> nil;
        false ->
            Ins = al_at(Iv, I),
            Op = al_car(Ins),
            B1 = al_wrap((Budget - 1)),
            case Op of
                0 -> case maps:is_key(I, Seen) of
                    true -> xa_be_x64_sh_dead_p(Iv, N, LblPos, Kind, Dst, CallArityM, Wl, Seen, B1);
                    false ->
                        xa_be_x64_sh_dead_walk(
                            Iv,
                            N,
                            LblPos,
                            Kind,
                            Dst,
                            CallArityM,
                            al_wrap((I + 1)),
                            Wl,
                            al_put(Seen, I, true),
                            B1
                        )
                end;
                AlCase_1 when AlCase_1 =:= 51; AlCase_1 =:= 191 -> xa_be_x64_sh_dead_walk(Iv, N, LblPos, Kind, Dst, CallArityM, al_wrap((I + 1)), Wl, Seen, B1);
                AlCase_2 when AlCase_2 =:= 5; AlCase_2 =:= 6 -> Tgt = al_nth(2, Ins),
                Ti = maps:get(Tgt, LblPos, nil),
                case (not (Ti =:= nil orelse Ti =:= [])) of
                    true -> xa_be_x64_sh_dead_walk(
                        Iv,
                        N,
                        LblPos,
                        Kind,
                        Dst,
                        CallArityM,
                        al_wrap((I + 1)),
                        al_cons(Ti, Wl),
                        Seen,
                        B1
                    );
                    false -> case al_truthy(xa_be_x64_peep_local_lbl_p(Tgt)) of
                        true -> nil;
                        false -> case (((Kind =:= slot) orelse (Kind =:= groot)) andalso (not (Tgt =:= "rt_sb_stack_err"))) of
                            true -> nil;
                            false -> case al_truthy(xa_be_x64_sh_exit_ok_p(
                                Kind,
                                Dst,
                                case (Tgt =:= "rt_sb_stack_err") of
                                    true -> 13360;
                                    false -> 65535
                                end
                            )) of
                                true -> xa_be_x64_sh_dead_walk(Iv, N, LblPos, Kind, Dst, CallArityM, al_wrap((I + 1)), Wl, Seen, B1);
                                false -> nil
                            end
                        end
                    end
                end;
                AlCase_3 when AlCase_3 =:= 7; AlCase_3 =:= 8 -> Tgt_1 = al_nth(1, Ins),
                Ti_1 = maps:get(Tgt_1, LblPos, nil),
                case (not (Ti_1 =:= nil orelse Ti_1 =:= [])) of
                    true -> xa_be_x64_sh_dead_p(Iv, N, LblPos, Kind, Dst, CallArityM, al_cons(Ti_1, Wl), Seen, B1);
                    false -> case al_truthy(xa_be_x64_peep_local_lbl_p(Tgt_1)) of
                        true -> nil;
                        false -> case al_truthy(xa_be_x64_sh_exit_ok_p(Kind, Dst, (49160 bor xa_be_x64_lv_call_use_mask(Tgt_1, CallArityM)))) of
                            true -> xa_be_x64_sh_dead_p(Iv, N, LblPos, Kind, Dst, CallArityM, Wl, Seen, B1);
                            false -> nil
                        end
                    end
                end;
                21 -> case ((Kind =:= groot) orelse al_truthy(xa_be_x64_sh_exit_ok_p(Kind, Dst, 61759))) of
                    true -> xa_be_x64_sh_dead_p(Iv, N, LblPos, Kind, Dst, CallArityM, Wl, Seen, B1);
                    false -> nil
                end;
                60 -> nil;
                75 -> case al_truthy(xa_be_x64_sh_pause_exit_p(Iv, I)) of
                    true -> xa_be_x64_sh_dead_p(Iv, N, LblPos, Kind, Dst, CallArityM, Wl, Seen, B1);
                    false -> xa_be_x64_sh_dead_walk(Iv, N, LblPos, Kind, Dst, CallArityM, al_wrap((I + 1)), Wl, Seen, B1)
                end;
                _ -> case ((Kind =:= slot) orelse (Kind =:= groot)) of
                    true ->
                        Tc = xa_be_x64_sh_slot_touch(Ins, Dst, (Kind =:= groot)),
                        case (Tc =:= use) of
                            true -> nil;
                            false -> case (Tc =:= kill) of
                                true -> xa_be_x64_sh_dead_p(Iv, N, LblPos, Kind, Dst, CallArityM, Wl, Seen, B1);
                                false -> xa_be_x64_sh_dead_walk(Iv, N, LblPos, Kind, Dst, CallArityM, al_wrap((I + 1)), Wl, Seen, B1)
                            end
                        end;
                    false ->
                        Bit = al_wrap((1 bsl (Dst band 63))),
                        U = xa_be_x64_lv_step(Ins, 0, nil, nil, CallArityM, 61759),
                        A = xa_be_x64_lv_step(Ins, 131071, nil, nil, CallArityM, 61759),
                        case (not ((U band Bit) =:= 0)) of
                            true -> nil;
                            false -> case ((A band Bit) =:= 0) of
                                true -> xa_be_x64_sh_dead_p(Iv, N, LblPos, Kind, Dst, CallArityM, Wl, Seen, B1);
                                false -> xa_be_x64_sh_dead_walk(Iv, N, LblPos, Kind, Dst, CallArityM, al_wrap((I + 1)), Wl, Seen, B1)
                            end
                        end
                end
            end
    end.

%% True when every destination of `moves` is dead at instruction index `start`; slot destinations at or above `gc-lo`
%% (the counted GC-root region) are walked as 'groot.
xa_be_x64_sh_moves_dead_p(Moves, Iv, N, LblPos, Start, CallArityM, GcLo) ->
    case (Moves =:= nil orelse Moves =:= []) of
        true -> true;
        false ->
            Mi = xa_be_x64_sh_mov_info(al_car(Moves)),
            K0 = al_car(Mi),
            K = case ((K0 =:= slot) andalso (al_nth(1, Mi) >= GcLo)) of
                true -> groot;
                false -> K0
            end,
            case al_truthy(xa_be_x64_sh_dead_p(Iv, N, LblPos, K, al_nth(1, Mi), CallArityM, [Start], #{}, 96)) of
                true ->
                    xa_be_x64_sh_moves_dead_p(al_cdr(Moves), Iv, N, LblPos, Start, CallArityM, GcLo);
                false -> nil
            end
    end.

%% Lowest offset of the counted GC-root slot region `[rbp - 8 * (count + 1), rbp - 16]` of a framed function, read from
%% its prologue `push rbp; mov rbp, rsp; push count`; fail-closed (every slot counted) when no such prologue is found or
%% the count header `[rbp - 8]` is ever written.
xa_be_x64_sh_gc_lo(Iv, N) ->
    Pidx = xa_be_x64_sh_find_push(
        Iv,
        0,
        case (N < 16) of
            true -> N;
            false -> 16
        end
    ),
    case ((Pidx < 0) orelse
        (al_wrap((Pidx + 2)) >= N) orelse
        (not al_truthy(xa_be_x64_rtc_ins3_p(al_at(Iv, al_wrap((Pidx + 1))), 1, 5, 4))) orelse
        (not (al_car(al_at(Iv, al_wrap((Pidx + 2)))) =:= 20)) orelse
        (not is_number(al_nth(1, al_at(Iv, al_wrap((Pidx + 2)))))) orelse
        (al_nth(1, al_at(Iv, al_wrap((Pidx + 2)))) < 0) orelse
        al_truthy(xa_be_x64_sh_hdr_written_p(Iv, al_wrap((Pidx + 3)), N))) of
        true -> -1000000000;
        false -> al_wrap((-8 - al_wrap((8 * al_nth(1, al_at(Iv, al_wrap((Pidx + 2))))))))
    end.

%% Index of the first frame push `push rbp` in `iv` before index `lim`, or -1.
xa_be_x64_sh_find_push(Iv, I, Lim) ->
    case (I >= Lim) of
        true -> -1;
        false -> case al_truthy(xa_be_x64_gs_push_rbp_p(al_at(Iv, I))) of
            true -> I;
            false -> xa_be_x64_sh_find_push(Iv, al_wrap((I + 1)), Lim)
        end
    end.

%% True when some instruction from index `i` stores to (any byte of) the count header `[rbp - 8]`.
xa_be_x64_sh_hdr_written_p(Iv, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(begin
            Ins = al_at(Iv, I),
            case al_car(Ins) of
                AlCase_1 when AlCase_1 =:= 3; AlCase_1 =:= 142; AlCase_1 =:= 39; AlCase_1 =:= 136; AlCase_1 =:= 144; AlCase_1 =:= 96; AlCase_1 =:= 115; AlCase_1 =:= 98; AlCase_1 =:= 151; AlCase_1 =:= 107; AlCase_1 =:= 122; AlCase_1 =:= 128 -> case (al_nth(1, Ins) =:= 5) of
                    true ->
                        xa_be_x64_sh_overlap_p(al_nth(2, Ins), 32, -8);
                    false -> nil
                end;
                _ -> nil
            end
        end) of
            true -> true;
            false -> xa_be_x64_sh_hdr_written_p(Iv, al_wrap((I + 1)), N)
        end
    end.

%% GPR read mask of a cmp/test flag setter (ops 10/13 read one register, 22/28 two), or -1 for any other op.
xa_be_x64_sh_flag_src_mask(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 10; AlCase_1 =:= 13 -> al_wrap((1 bsl (al_nth(1, Ins) band 63)));
        AlCase_2 when AlCase_2 =:= 22; AlCase_2 =:= 28 -> (al_wrap((1 bsl (al_nth(1, Ins) band 63))) bor al_wrap((1 bsl (al_nth(2, Ins) band 63))));
        _ -> -1
    end.

%% Static branch prediction for hoisting: true when the `jcc cc` after flag setter `fs` is predicted taken. Against a
%% constant (`cmp-ri`) or zero (`test r, r`), equality is predicted false (`ne` taken) and signed orderings taken; a
%% tag/bit-mask test is predicted clean (`e` taken, `ne` not); sign/overflow traps are predicted clear. Register
%% pair equality/ordering and unsigned range checks have no prior and are never hoisted.
xa_be_x64_sh_hot_arm_p(Fs, Cc) ->
    Op = al_car(Fs),
    ZeroTest = ((Op =:= 28) andalso (al_nth(1, Fs) =:= al_nth(2, Fs))),
    MaskTest = ((Op =:= 13) orelse ((Op =:= 28) andalso (not al_truthy(ZeroTest)))),
    VsConst = case (Op =:= 10) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> ZeroTest end,
    K = xa_be_x64_sh_cc_class(Cc),
    case (K =:= 4) of
        true -> true;
        false -> case al_truthy(MaskTest) of
            true -> (K =:= 1);
            false -> case (not al_truthy(VsConst)) of
                true -> nil;
                false -> ((K =:= 2) orelse (K =:= 3))
            end
        end
    end.

%% Classify a condition-code string by its bytes: 1 `e`, 2 `ne`, 3 signed ordering (`g`/`ge`/`l`/`le`), 4 `ns`/`no`,
%% 0 anything else.
xa_be_x64_sh_cc_class(Cc) ->
    N = al_len(Cc),
    case (N =:= 1) of
        true -> C0 = al_at(Cc, 0),
        case (C0 =:= 101) of
            true -> 1;
            false -> case ((C0 =:= 103) orelse (C0 =:= 108)) of
                true -> 3;
                false -> 0
            end
        end;
        false -> case (N =:= 2) of
            true -> C0_1 = al_at(Cc, 0),
            C1 = al_at(Cc, 1),
            case ((C0_1 =:= 110) andalso (C1 =:= 101)) of
                true -> 2;
                false -> case (((C0_1 =:= 103) orelse (C0_1 =:= 108)) andalso (C1 =:= 101)) of
                    true -> 3;
                    false -> case ((C0_1 =:= 110) andalso ((C1 =:= 115) orelse (C1 =:= 111))) of
                        true -> 4;
                        false -> 0
                    end
                end
            end;
            false -> 0
        end
    end.

%% GPR write mask of hoistable `moves`.
xa_be_x64_sh_moves_wmask(Moves, Acc) ->
    case (Moves =:= nil orelse Moves =:= []) of
        true -> Acc;
        false ->
            Mi = xa_be_x64_sh_mov_info(al_car(Moves)),
            xa_be_x64_sh_moves_wmask(
                al_cdr(Moves),
                case (al_car(Mi) =:= reg) of
                    true -> (Acc bor al_wrap((1 bsl (al_nth(1, Mi) band 63))));
                    false -> Acc
                end
            )
    end.

%% Location keys (GPR ids 0..15 and negative slot offsets) that `moves` read or write, prepended onto `acc`.
xa_be_x64_sh_locs(Moves, Acc) ->
    case (Moves =:= nil orelse Moves =:= []) of
        true -> Acc;
        false ->
            Mi = xa_be_x64_sh_mov_info(al_car(Moves)),
            A1 = al_cons(al_nth(1, Mi), Acc),
            xa_be_x64_sh_locs(
                al_cdr(Moves),
                case al_null(al_nth(2, Mi)) of
                    true -> A1;
                    false -> al_cons(al_nth(2, Mi), A1)
                end
            )
    end.

%% True when any key in `ks` is in `m`.
xa_be_x64_sh_any_key_p(Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case maps:is_key(al_car(Ks), M) of
            true -> true;
            false -> xa_be_x64_sh_any_key_p(al_cdr(Ks), M)
        end
    end.

%% Add every key in `ks` to `m`.
xa_be_x64_sh_put_keys(Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false -> xa_be_x64_sh_put_keys(al_cdr(Ks), al_put(M, al_car(Ks), true))
    end.

%% Map each local label to its instruction index.
% local
% !unique: M: !map
% -spec xa_be_x64_sh_lbl_pos(any(), any(), any(), map()) -> map().
xa_be_x64_sh_lbl_pos(Iv, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Ins = al_at(Iv, I),
            xa_be_x64_sh_lbl_pos(
                Iv,
                al_wrap((I + 1)),
                N,
                case ((al_car(Ins) =:= 0) andalso al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, Ins)))) of
                    true -> al_put(M, al_nth(1, Ins), I);
                    false -> M
                end
            )
    end.

%% Map every label defined in `iv` from index `i` onward (both local labels and non-local intra-function labels such as
%% switch `xjta_*` / `xjtd_*` blocks) so CFG walks never mistake an internal target for an external exit.
% local
% !unique: M: !map
% -spec xa_be_x64_sh_body_lbl_pos(any(), any(), any(), map()) -> map().
xa_be_x64_sh_body_lbl_pos(Iv, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Ins = al_at(Iv, I),
            xa_be_x64_sh_body_lbl_pos(
                Iv,
                al_wrap((I + 1)),
                N,
                case (al_car(Ins) =:= 0) of
                    true -> al_put(M, al_nth(1, Ins), I);
                    false -> M
                end
            )
    end.

%% True when `iv` from index `i` contains `(140 "e" _)` (`sete`), the idiom that can seed fixnum-flag implications.
xa_be_x64_sh_has_sete_p(Iv, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(begin
            Ins = al_at(Iv, I),
            ((al_car(Ins) =:= 140) andalso (al_nth(1, Ins) =:= "e"))
        end) of
            true -> true;
            false -> xa_be_x64_sh_has_sete_p(Iv, al_wrap((I + 1)), N)
        end
    end.

%% True when any move in `moves` stores a register into a frame slot (`mov [rbp + off], r`): alien-ir-verify carries
%% fixnum provenance ('fx) through every aligned rbp slot, counted GC root or raw area alike, and a reload restores
%% it, so such a store must stay below the fixnum-proving `test r, 7`.
xa_be_x64_sh_moves_reg_store_p(Moves) ->
    case (Moves =:= nil orelse Moves =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Ins = al_car(Moves),
            ((al_car(Ins) =:= 3) andalso (al_nth(1, Ins) =:= 5))
        end) of
            true -> true;
            false -> xa_be_x64_sh_moves_reg_store_p(al_cdr(Moves))
        end
    end.

%% True when any move in `moves` copies or stores a register (`mov-rr` / `mov-mr`): only those can read the witness
%% register an implied `test f, f` guard proves, since a slot load or an immediate never reads a register.
xa_be_x64_sh_moves_read_reg_p(Moves) ->
    case (Moves =:= nil orelse Moves =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Op = al_car(al_car(Moves)),
            ((Op =:= 1) orelse (Op =:= 3))
        end) of
            true -> true;
            false -> xa_be_x64_sh_moves_read_reg_p(al_cdr(Moves))
        end
    end.

%% True when the straight-line code from index `i` back toward the block start definitely writes register `r` (a
%% plain move, load, lea, cmov or ALU write) or calls out before reaching any `(141 f)` that could complete a `sete`
%% idiom for flag `f`: alien-ir-verify kills an implication `(f . w)` on every write of `f` or `w` and on every call,
%% so with `r` = `f`, or `r` = a would-be witness `w`, no implied proof through it reaches the following `test f, f`.
%% A label, a transfer or `(141 f)` ends the scan with nil (an implication may reach the test).
xa_be_x64_sh_reg_killed_p(Iv, I, R, F) ->
    case (I < 0) of
        true -> nil;
        false ->
            Ins = al_at(Iv, I),
            Op = al_car(Ins),
            case ((Op =:= 0) orelse
                (Op =:= 5) orelse
                (Op =:= 6) orelse
                (Op =:= 7) orelse
                (Op =:= 8) orelse
                (Op =:= 21) orelse
                (Op =:= 60)) of
                true -> nil;
                false -> case (Op =:= 141) of
                    true -> case (al_nth(1, Ins) =:= F) of
                        true -> nil;
                        false -> xa_be_x64_sh_reg_killed_p(Iv, al_wrap((I - 1)), R, F)
                    end;
                    false -> case ((Op =:= 9) orelse (Op =:= 59)) of
                        true -> true;
                        false -> case ((Op =:= 76) andalso (al_nth(2, Ins) =:= R)) of
                            true -> true;
                            false -> case (((Op =:= 1) orelse
                                    (Op =:= 2) orelse
                                    (Op =:= 4) orelse
                                    (Op =:= 14) orelse
                                    (Op =:= 11) orelse
                                    (Op =:= 12) orelse
                                    (Op =:= 23) orelse
                                    (Op =:= 24) orelse
                                    (Op =:= 25) orelse
                                    (Op =:= 26) orelse
                                    (Op =:= 27) orelse
                                    (Op =:= 31) orelse
                                    (Op =:= 32) orelse
                                    (Op =:= 33) orelse
                                    (Op =:= 34) orelse
                                    (Op =:= 35) orelse
                                    (Op =:= 36) orelse
                                    (Op =:= 37)) andalso
                                (al_nth(1, Ins) =:= R)) of
                                true -> true;
                                false -> xa_be_x64_sh_reg_killed_p(Iv, al_wrap((I - 1)), R, F)
                            end
                        end
                    end
                end
            end
    end.

%% True when every register a `mov-rr` / `mov-mr` in `moves` reads is killed before the flag test at `fi`
%% (xa-be-x64-sh-reg-killed-p), so none of them can be the witness of an implied proof on flag `f`.
xa_be_x64_sh_srcs_killed_p(Moves, Iv, Fi, F) ->
    case (Moves =:= nil orelse Moves =:= []) of
        true -> true;
        false -> case al_truthy(begin
            Ins = al_car(Moves),
            Op = al_car(Ins),
            (((Op =:= 1) orelse (Op =:= 3)) andalso
                (not al_truthy(xa_be_x64_sh_reg_killed_p(
                    Iv,
                    al_wrap((Fi - 1)),
                    case (Op =:= 1) of
                        true -> al_nth(2, Ins);
                        false -> al_nth(3, Ins)
                    end,
                    F
                ))))
        end) of
            true -> nil;
            false -> xa_be_x64_sh_srcs_killed_p(al_cdr(Moves), Iv, Fi, F)
        end
    end.

%% True when inserting `moves` before flag setter `iv[fi]` would split a multi-instruction fixnum guard (`or + test 7`,
%% `mov-rm + test 7`, `and 7 + test/cmp 0`), move a register store above a fixnum-proving `test r, 7`, or move a
%% register copy/store above the `test f, f; jne` of a function holding the `sete` idiom when an implied fixnum proof
%% may reach it through a register the move reads: only the `ne` edge carries one (alien-ir-verify
%% xav-impl-guard-edge; `je` is never a hot arm of `test f, f`), and none survives an in-block write of `f` or of the
%% witness (xa-be-x64-sh-reg-killed-p).
xa_be_x64_sh_guard_hazard_p(Iv, Fi, Moves, HasSeteP) ->
    Fs = al_at(Iv, Fi),
    Op = al_car(Fs),
    Prev = case (Fi > 0) of
        true -> al_at(Iv, al_wrap((Fi - 1)));
        false -> nil
    end,
    Pop = case (Prev =:= nil orelse Prev =:= []) of
        true -> -1;
        false -> al_car(Prev)
    end,
    case ((Op =:= 13) andalso (al_nth(2, Fs) =:= 7)) of
        true -> case ((Pop =:= 25) andalso (al_nth(1, Prev) =:= al_nth(1, Fs))) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                case ((Pop =:= 2) andalso (al_nth(1, Prev) =:= al_nth(1, Fs)) andalso (al_nth(2, Prev) =:= 5)) of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        xa_be_x64_sh_moves_reg_store_p(Moves)
                end
        end;
        false -> case (((Op =:= 28) andalso (al_nth(1, Fs) =:= al_nth(2, Fs))) orelse
            ((Op =:= 10) andalso (al_nth(2, Fs) =:= 0))) of
            true -> case ((Pop =:= 31) andalso (al_nth(1, Prev) =:= al_nth(1, Fs)) andalso (al_nth(2, Prev) =:= 7)) of
                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                _ ->
                    case al_truthy(HasSeteP) of
                        true ->
                            case (Op =:= 28) of
                                true ->
                                    case (al_nth(1, al_at(Iv, al_wrap((Fi + 1)))) =:= "ne") of
                                        true ->
                                            case al_truthy(xa_be_x64_sh_moves_read_reg_p(Moves)) of
                                                true ->
                                                    ((not al_truthy(xa_be_x64_sh_reg_killed_p(Iv, al_wrap((Fi - 1)), al_nth(1, Fs), al_nth(1, Fs)))) andalso
                                                        (not al_truthy(xa_be_x64_sh_srcs_killed_p(Moves, Iv, Fi, al_nth(1, Fs)))));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
            end;
            false -> nil
        end
    end.

%% Index of the first local label after the entry label (the end of the straight-line entry prefix), or `n`.
xa_be_x64_sh_first_lbl(Iv, I, N) ->
    case (I >= N) of
        true -> N;
        false -> case ((al_car(al_at(Iv, I)) =:= 0) andalso
            al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, al_at(Iv, I))))) of
            true -> I;
            false -> xa_be_x64_sh_first_lbl(Iv, al_wrap((I + 1)), N)
        end
    end.

%% Collect rewrites `(list flag-idx jcc-idx moves lt)` for every `cmp/test; (5 cc Ls)` past the entry prefix whose
%% stub moves leave the flag setter's inputs intact, preserve fixnum-guard R1 patterns, and are dead on fall-through.
%% A candidate touching a location an earlier accepted candidate touches is skipped, so rewrites stay independent.
xa_be_x64_sh_collect(Iv, I, N, LblPos, CallArityM, SafeMin, GcLo, HasSeteP, Touched, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_at(Iv, I),
            case ((al_car(Ins) =:= 5) andalso al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(2, Ins)))) of
                true ->
                    Fs = al_at(Iv, al_wrap((I - 1))),
                    Fm = case al_truthy(xa_be_x64_sh_hot_arm_p(Fs, al_nth(1, Ins))) of
                        true -> xa_be_x64_sh_flag_src_mask(Fs);
                        false -> -1
                    end,
                    Si = case (Fm < 0) of
                        true -> nil;
                        false -> maps:get(al_nth(2, Ins), LblPos, nil)
                    end,
                    Sb = case (Si =:= nil orelse Si =:= []) of
                        true -> nil;
                        false -> xa_be_x64_sh_stub(Iv, al_wrap((Si + 1)), N, 0, nil)
                    end,
                    Ks = case (Sb =:= nil orelse Sb =:= []) of
                        true -> nil;
                        false -> xa_be_x64_sh_locs(al_car(Sb), nil)
                    end,
                    case ((not (Sb =:= nil orelse Sb =:= [])) andalso
                        (not (al_cdr(Sb) =:= al_nth(2, Ins))) andalso
                        (not al_null(maps:get(al_cdr(Sb), LblPos, nil))) andalso
                        ((Fm band xa_be_x64_sh_moves_wmask(al_car(Sb), 0)) =:= 0) andalso
                        al_truthy(xa_be_x64_sh_moves_safe_p(al_car(Sb), SafeMin)) andalso
                        (not al_truthy(xa_be_x64_sh_guard_hazard_p(Iv, al_wrap((I - 1)), al_car(Sb), HasSeteP))) andalso
                        (not al_truthy(xa_be_x64_sh_any_key_p(Ks, Touched))) andalso
                        al_truthy(xa_be_x64_sh_moves_dead_p(al_car(Sb), Iv, N, LblPos, al_wrap((I + 1)), CallArityM, GcLo))) of
                        true ->
                            xa_be_x64_sh_collect(
                                Iv,
                                al_wrap((I + 1)),
                                N,
                                LblPos,
                                CallArityM,
                                SafeMin,
                                GcLo,
                                HasSeteP,
                                xa_be_x64_sh_put_keys(Ks, Touched),
                                al_cons([al_wrap((I - 1)), I, al_car(Sb), al_cdr(Sb)], Acc)
                            );
                        false ->
                            xa_be_x64_sh_collect(
                                Iv,
                                al_wrap((I + 1)),
                                N,
                                LblPos,
                                CallArityM,
                                SafeMin,
                                GcLo,
                                HasSeteP,
                                Touched,
                                Acc
                            )
                    end;
                false ->
                    xa_be_x64_sh_collect(
                        Iv,
                        al_wrap((I + 1)),
                        N,
                        LblPos,
                        CallArityM,
                        SafeMin,
                        GcLo,
                        HasSeteP,
                        Touched,
                        Acc
                    )
            end
    end.

%% Rebuild the IR inserting each candidate's moves before its flag setter (`ins-m`) and retargeting its branch (`tgt-m`).
xa_be_x64_sh_apply(Iv, I, N, InsM, TgtM, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_at(Iv, I),
            Pre = maps:get(I, InsM, nil),
            Acc1 = case (Pre =:= nil orelse Pre =:= []) of
                true -> Acc;
                false -> xa_rev_prepend(Pre, Acc)
            end,
            Nt = maps:get(I, TgtM, nil),
            xa_be_x64_sh_apply(
                Iv,
                al_wrap((I + 1)),
                N,
                InsM,
                TgtM,
                al_cons(case (Nt =:= nil orelse Nt =:= []) of
                    true -> Ins;
                    false -> [5, al_nth(1, Ins), Nt]
                end, Acc1)
            )
    end.

%% Index candidate rewrites as `(cons flag-idx -> moves, jcc-idx -> lt)` maps.
xa_be_x64_sh_maps(Cands, InsM, TgtM) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> al_cons(InsM, TgtM);
        false ->
            C = al_car(Cands),
            xa_be_x64_sh_maps(
                al_cdr(Cands),
                al_put(InsM, al_nth(0, C), al_nth(2, C)),
                al_put(TgtM, al_nth(1, C), al_nth(3, C))
            )
    end.

%% True when every slot destination among `moves` lies at or above `safe-min` (slots below it may be aliased).
xa_be_x64_sh_moves_safe_p(Moves, SafeMin) ->
    case (Moves =:= nil orelse Moves =:= []) of
        true -> true;
        false -> case al_truthy(begin
            Mi = xa_be_x64_sh_mov_info(al_car(Moves)),
            ((al_car(Mi) =:= slot) andalso (al_nth(1, Mi) < SafeMin))
        end) of
            true -> nil;
            false -> xa_be_x64_sh_moves_safe_p(al_cdr(Moves), SafeMin)
        end
    end.

%% True when the stub starting after a label at `xs` is 1..2 hoistable moves then a jump to a local label.
xa_be_x64_sh_stub_list_p(Xs, K) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Xs)) =:= 7) of
            true -> case (K > 0) of true -> xa_be_x64_peep_local_lbl_p(al_nth(1, al_car(Xs))); false -> nil end;
            false -> case (K >= 2) of
                true -> nil;
                false -> case al_null(xa_be_x64_sh_mov_info(al_car(Xs))) of
                    true -> nil;
                    false -> xa_be_x64_sh_stub_list_p(al_cdr(Xs), al_wrap((K + 1)))
                end
            end
        end
    end.

%% Branch-site edge-stub hoisting over one function's IR; declined when the frame pointer escapes (`l.fp.get`), when
%% the function exits an arena or installs a catch handler, and for slot stores below `safe-min` (alloca region).
xa_be_x64_stub_hoist(Ir, HasFpGetP, CallArityM, SafeMin) ->
    case ((Ir =:= nil orelse Ir =:= []) orelse al_truthy(HasFpGetP)) of
        true -> Ir;
        false ->
            Pf = xa_be_x64_steady_prescan(Ir, nil, nil, nil, 0),
            case (((Pf band 1) =:= 1) andalso ((Pf band 4) =:= 0)) of
                true -> xa_be_x64_stub_hoist_run(Ir, CallArityM, SafeMin);
                false -> Ir
            end
    end.

%% Stub-hoisting machinery for a function whose prechecks passed: label map, candidate collection, rewrite and
%% join-reload forwarding.
xa_be_x64_stub_hoist_run(Ir, CallArityM, SafeMin) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> Ir;
        false ->
            Iv = xa_air_list_to_vec(Ir),
            N = al_len(Iv),
            Body0 = xa_be_x64_gs_skip_lbls(Iv, 0, N),
            LblPos = xa_be_x64_sh_body_lbl_pos(Iv, Body0, N, #{}),
            Start = xa_be_x64_sh_first_lbl(Iv, 1, N),
            Cands = case (Start >= N) of
                true -> nil;
                false ->
                    xa_be_x64_sh_collect(
                        Iv,
                        al_wrap((Start + 1)),
                        N,
                        LblPos,
                        CallArityM,
                        SafeMin,
                        xa_be_x64_sh_gc_lo(Iv, N),
                        xa_be_x64_sh_has_sete_p(Iv, Body0, N),
                        #{},
                        nil
                    )
            end,
            case (Cands =:= nil orelse Cands =:= []) of
                true -> Ir;
                false ->
                    Ms = xa_be_x64_sh_maps(Cands, #{}, #{}),
                    xa_be_x64_join_reload_fwd(xa_be_x64_sh_apply(Iv, 0, N, al_car(Ms), al_cdr(Ms), nil))
            end
    end.

%% The register `r` with `[rbp + off] == r` guaranteed on the edge leaving index `j` (a store at `j`, or a store at
%% `j - 1` followed by a register-only cmp/test at `j`), or nil.
xa_be_x64_jrf_fact(Iv, J, Off) ->
    case (J < 0) of
        true -> nil;
        false ->
            Ins = al_at(Iv, J),
            case ((al_car(Ins) =:= 3) andalso (al_nth(1, Ins) =:= 5) andalso (al_nth(2, Ins) =:= Off)) of
                true -> al_nth(3, Ins);
                false -> case ((xa_be_x64_sh_flag_src_mask(Ins) >= 0) andalso (J > 0)) of
                    true -> P = al_at(Iv, al_wrap((J - 1))),
                    case ((al_car(P) =:= 3) andalso (al_nth(1, P) =:= 5) andalso (al_nth(2, P) =:= Off)) of
                        true -> al_nth(3, P);
                        false -> nil
                    end;
                    false -> nil
                end
            end
    end.

%% Collect, per local label, the list of predecessor facts for jumps (`r`, or 'bad), and mark labels whose address
%% escapes (RIP-relative use or data reference) as 'bad.
% local
% !unique: M: !map
% -spec xa_be_x64_jrf_preds(any(), any(), any(), any(), map()) -> map().
xa_be_x64_jrf_preds(Iv, I, N, LblPos, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Ins = al_at(Iv, I),
            Op = al_car(Ins),
            L = case ((Op =:= 5) orelse (Op =:= 6) orelse (Op =:= 15) orelse (Op =:= 16)) of
                true -> al_nth(2, Ins);
                false -> case ((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 17) orelse (Op =:= 47)) of
                    true -> al_nth(1, Ins);
                    false -> nil
                end
            end,
            case ((L =:= nil orelse L =:= []) orelse (not maps:is_key(L, LblPos))) of
                true -> xa_be_x64_jrf_preds(Iv, al_wrap((I + 1)), N, LblPos, M);
                false ->
                    Tgt = maps:get(L, LblPos, nil),
                    First = xa_be_x64_gs_skip_lbls(Iv, Tgt, N),
                    Ld = case (First < N) of
                        true -> al_at(Iv, First);
                        false -> nil
                    end,
                    Off = case ((is_list(Ld) andalso Ld =/= []) andalso (al_car(Ld) =:= 2) andalso (al_nth(2, Ld) =:= 5)) of
                        true -> al_nth(3, Ld);
                        false -> nil
                    end,
                    F = case (Off =:= nil orelse Off =:= []) of
                        true -> bad;
                        false -> case ((Op =:= 5) orelse (Op =:= 6) orelse (Op =:= 7) orelse (Op =:= 8)) of
                            true -> xa_be_x64_jrf_fact(Iv, al_wrap((I - 1)), Off);
                            false -> bad
                        end
                    end,
                    Old = maps:get(L, M, nil),
                    xa_be_x64_jrf_preds(
                        Iv,
                        al_wrap((I + 1)),
                        N,
                        LblPos,
                        al_put(M, L, al_cons(case (F =:= nil orelse F =:= []) of
                            true -> bad;
                            false -> F
                        end, case (Old =:= nil orelse Old =:= []) of
                            true -> nil;
                            false -> Old
                        end))
                    )
            end
    end.

%% True when every element of `fs` is the register `r`.
xa_be_x64_jrf_all_p(Fs, R) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> true;
        false -> case (al_car(Fs) =:= R) of
            true -> xa_be_x64_jrf_all_p(al_cdr(Fs), R);
            false -> nil
        end
    end.

%% Rewrite pass: for each label run starting a reload `(2 d 5 off)`, forward the agreed register when the fall-through
%% predecessor (if any) and every jump predecessor store the same register to the slot.
xa_be_x64_jrf_rw(Iv, I, N, Pm, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_at(Iv, I),
            case ((al_car(Ins) =:= 2) andalso
                (al_nth(2, Ins) =:= 5) andalso
                (I > 0) andalso
                (al_car(al_at(Iv, al_wrap((I - 1)))) =:= 0)) of
                true ->
                    Ls = xa_be_x64_jrf_run_lbls(Iv, al_wrap((I - 1)), nil),
                    Lstart = al_wrap((I - xa_list_len(Ls))),
                    Prev = case (Lstart > 0) of
                        true -> al_at(Iv, al_wrap((Lstart - 1)));
                        false -> nil
                    end,
                    Falls = ((is_list(Prev) andalso Prev =/= []) andalso (not al_truthy(xa_be_x64_jrf_term_p(Prev)))),
                    Ff = case al_truthy(Falls) of
                        true -> xa_be_x64_jrf_fact(Iv, al_wrap((Lstart - 1)), al_nth(3, Ins));
                        false -> nil
                    end,
                    Jf = xa_be_x64_jrf_label_facts(Ls, Pm, nil),
                    R = case (Jf =:= bad) of
                        true -> nil;
                        false -> case al_truthy(Falls) of
                            true -> Ff;
                            false -> case (is_list(Jf) andalso Jf =/= []) of
                                true -> al_car(Jf);
                                false -> nil
                            end
                        end
                    end,
                    case ((not (R =:= nil orelse R =:= [])) andalso
                        (not (Jf =:= bad)) andalso
                        al_truthy(xa_be_x64_jrf_all_p(Jf, R)) andalso
                        (not (R =:= 4)) andalso
                        (not (R =:= 5)) andalso
                        (not (R =:= 11))) of
                        true ->
                            xa_be_x64_jrf_rw(
                                Iv,
                                al_wrap((I + 1)),
                                N,
                                Pm,
                                case (R =:= al_nth(1, Ins)) of
                                    true -> Acc;
                                    false -> al_cons([1, al_nth(1, Ins), R], Acc)
                                end
                            );
                        false -> xa_be_x64_jrf_rw(Iv, al_wrap((I + 1)), N, Pm, al_cons(Ins, Acc))
                    end;
                false -> xa_be_x64_jrf_rw(Iv, al_wrap((I + 1)), N, Pm, al_cons(Ins, Acc))
            end
    end.

%% Labels of the run of consecutive label instructions ending at index `j` (scanning backwards).
xa_be_x64_jrf_run_lbls(Iv, J, Acc) ->
    case ((J >= 0) andalso (al_car(al_at(Iv, J)) =:= 0)) of
        true -> xa_be_x64_jrf_run_lbls(Iv, al_wrap((J - 1)), al_cons(al_nth(1, al_at(Iv, J)), Acc));
        false -> Acc
    end.

%% True when `ins` never falls through (unconditional jump, return or indirect jump). A `pause` is treated as
%% falling through, which only forgoes forwarding after an unreachable trap tail.
xa_be_x64_jrf_term_p(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 21; AlCase_1 =:= 60 -> true;
        _ -> nil
    end.

%% Concatenate the jump-predecessor facts of labels `ls`; 'bad when any label is non-local or has a bad fact.
xa_be_x64_jrf_label_facts(Ls, Pm, Acc) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> Acc;
        false -> case (not al_truthy(xa_be_x64_peep_local_lbl_p(al_car(Ls)))) of
            true -> bad;
            false -> Fs = maps:get(al_car(Ls), Pm, nil),
            case al_truthy(xa_be_x64_jrf_any_bad_p(Fs)) of
                true -> bad;
                false -> xa_be_x64_jrf_label_facts(al_cdr(Ls), Pm, xa_append_fast(Fs, Acc))
            end
        end
    end.

%% True when the fact list `fs` contains 'bad.
xa_be_x64_jrf_any_bad_p(Fs) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> nil;
        false -> case (al_car(Fs) =:= bad) of
            true -> true;
            false -> xa_be_x64_jrf_any_bad_p(al_cdr(Fs))
        end
    end.

%% Join-reload forwarding over a function's IR.
xa_be_x64_join_reload_fwd(Ir) ->
    Iv = xa_air_list_to_vec(Ir),
    N = al_len(Iv),
    LblPos = xa_be_x64_sh_lbl_pos(Iv, 0, N, #{}),
    Pm = xa_be_x64_jrf_preds(Iv, 0, N, LblPos, #{}),
    xa_be_x64_jrf_rw(Iv, 0, N, Pm, nil).

%% True when `ins` is the 3-field instruction `(op a b)` over fixnum operands (no generic list equality).
xa_be_x64_rtc_ins3_p(Ins, Op, A, B) ->
    ((al_car(Ins) =:= Op) andalso (al_nth(1, Ins) =:= A) andalso (al_nth(2, Ins) =:= B)).

%% True for the MV-marker clear `mov qword gs:[224], 0`.
xa_be_x64_rtc_mv_clear_p(Ins) ->
    ((al_car(Ins) =:= 150) andalso (al_nth(1, Ins) =:= 224) andalso (al_nth(2, Ins) =:= 0)).

%% Return the epilogue instructions starting `xs` (callee-saved restores from rbp slots, `mov rsp, rbp; pop rbp`)
%% when they end in `ret`, as `(cons epi-list rest-after-ret)`, else nil.
xa_be_x64_rtc_epi(Xs, K, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case ((K < 5) andalso
            (al_car(al_car(Xs)) =:= 2) andalso
            (al_nth(2, al_car(Xs)) =:= 5) andalso
            (al_nth(3, al_car(Xs)) < 0) andalso
            al_truthy(begin
                R = al_nth(1, al_car(Xs)),
                ((R =:= 3) orelse (R =:= 12) orelse (R =:= 13) orelse (R =:= 14) orelse (R =:= 15))
            end)) of
            true -> xa_be_x64_rtc_epi(al_cdr(Xs), al_wrap((K + 1)), al_cons(al_car(Xs), Acc));
            false -> case (al_truthy(xa_be_x64_rtc_ins3_p(al_car(Xs), 1, 4, 5)) andalso
                al_pairp(al_cdr(Xs)) andalso
                (al_car(al_nth(1, Xs)) =:= 19) andalso
                (al_nth(1, al_nth(1, Xs)) =:= 5) andalso
                al_pairp(al_cdr(al_cdr(Xs))) andalso
                (al_car(al_nth(2, Xs)) =:= 21)) of
                true -> al_cons(lists:reverse([[19, 5] | al_cons([1, 4, 5], Acc)]), al_cdr(al_cdr(al_cdr(Xs))));
                false -> nil
            end
        end
    end.

%% One combined list scan deciding the steady-state peephole passes for a function, returned as a bit mask:
%% 1 a stub-hoisting candidate (a predicted-taken `cmp/test; jcc` targets a hoistable stub), 2 a convertible runtime
%% call-then-return, 4 an arena call or catch-frame push (stub hoisting declined), 8 a frame-address escape (rbp-based
%% `lea`) or catch-frame push (tail-call conversion declined).
xa_be_x64_steady_prescan(Xs, Prev, Stubs, Jccs, Flags) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case ((is_list(Jccs) andalso Jccs =/= []) andalso
                (is_list(Stubs) andalso Stubs =/= []) andalso
                al_truthy(xa_be_x64_sh_any_key_p(Jccs, xa_be_x64_sh_put_keys(Stubs, #{})))) of
                true -> (Flags bor 1);
                false -> Flags
            end;
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (Op =:= 0) of
                true -> xa_be_x64_steady_prescan(
                    al_cdr(Xs),
                    Ins,
                    case (al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(1, Ins))) andalso
                        al_truthy(xa_be_x64_sh_stub_list_p(al_cdr(Xs), 0))) of
                        true -> al_cons(al_nth(1, Ins), Stubs);
                        false -> Stubs
                    end,
                    Jccs,
                    Flags
                );
                false -> case (Op =:= 5) of
                    true -> xa_be_x64_steady_prescan(
                        al_cdr(Xs),
                        Ins,
                        Stubs,
                        case ((is_list(Prev) andalso Prev =/= []) andalso
                            (xa_be_x64_sh_flag_src_mask(Prev) >= 0) andalso
                            al_truthy(xa_be_x64_peep_local_lbl_p(al_nth(2, Ins))) andalso
                            al_truthy(xa_be_x64_sh_hot_arm_p(Prev, al_nth(1, Ins)))) of
                            true -> al_cons(al_nth(2, Ins), Jccs);
                            false -> Jccs
                        end,
                        Flags
                    );
                    false -> case (Op =:= 9) of
                        true -> Tgt = al_nth(1, Ins),
                        F1 = case ((not is_list(Tgt)) orelse (not (string_find(Tgt, "arena", 0) < 0))) of
                            true -> (Flags bor 4);
                            false -> Flags
                        end,
                        F2 = case (((F1 band 2) =:= 0) andalso
                            al_truthy(xa_be_x64_peep_rt_sv_p(Tgt)) andalso
                            (not al_null(xa_be_x64_rtc_epi(
                                case (al_pairp(al_cdr(Xs)) andalso al_truthy(xa_be_x64_rtc_mv_clear_p(al_nth(1, Xs)))) of
                                    true -> al_cdr(al_cdr(Xs));
                                    false -> al_cdr(Xs)
                                end,
                                0,
                                nil
                            )))) of
                            true -> (F1 bor 2);
                            false -> F1
                        end,
                        xa_be_x64_steady_prescan(al_cdr(Xs), Ins, Stubs, Jccs, F2);
                        false -> case ((Op =:= 71) andalso (al_nth(1, Ins) =:= 208)) of
                            true -> xa_be_x64_steady_prescan(al_cdr(Xs), Ins, Stubs, Jccs, (Flags bor 12));
                            false -> case al_truthy(xa_be_x64_sh_rbp_escape_p(Ins)) of
                                true -> xa_be_x64_steady_prescan(al_cdr(Xs), Ins, Stubs, Jccs, (Flags bor 12));
                                false -> xa_be_x64_steady_prescan(al_cdr(Xs), Ins, Stubs, Jccs, Flags)
                            end
                        end
                    end
                end
            end
    end.

%% True when `ins` lets the frame address escape: an rbp-based `lea` (base or SIB index), a register copy of rbp other
%% than the teardown `mov rsp, rbp`, or rbp stored to memory or thread context.
xa_be_x64_sh_rbp_escape_p(Ins) ->
    case al_car(Ins) of
        14 -> (al_nth(2, Ins) =:= 5);
        148 -> ((al_nth(2, Ins) =:= 5) orelse (al_nth(3, Ins) =:= 5));
        1 -> ((al_nth(2, Ins) =:= 5) andalso (not (al_nth(1, Ins) =:= 4)));
        AlCase_1 when AlCase_1 =:= 3; AlCase_1 =:= 39; AlCase_1 =:= 41; AlCase_1 =:= 43; AlCase_1 =:= 45; AlCase_1 =:= 188; AlCase_1 =:= 190; AlCase_1 =:= 72; AlCase_1 =:= 73; AlCase_1 =:= 74; AlCase_1 =:= 76; AlCase_1 =:= 136; AlCase_1 =:= 144; AlCase_1 =:= 145 -> (al_nth(3, Ins) =:= 5);
        AlCase_2 when AlCase_2 =:= 17; AlCase_2 =:= 56; AlCase_2 =:= 71; AlCase_2 =:= 79 -> (al_nth(2, Ins) =:= 5);
        _ -> nil
    end.

%% Run the steady-state peephole passes a prescan mask selected: stub hoisting (with join-reload forwarding), then
%% the runtime tail-call conversion. Declined wholesale when the frame pointer escapes (`l.fp.get`) and in sandbox or
%% module-less builds.
xa_be_x64_steady_peep(Ir, Fr, HasFpGetP, CallArityM, SafeMin, CmodOut) ->
    case ((Ir =:= nil orelse Ir =:= []) orelse
        al_truthy(HasFpGetP) orelse
        (CmodOut =:= nil orelse CmodOut =:= []) orelse
        al_truthy(xa_cmod_sandbox_p(CmodOut))) of
        true -> Ir;
        false ->
            Pf = xa_be_x64_steady_prescan(Ir, nil, nil, nil, 0),
            Ir1 = case (((Pf band 1) =:= 1) andalso ((Pf band 4) =:= 0)) of
                true -> xa_be_x64_stub_hoist_run(Ir, CallArityM, SafeMin);
                false -> Ir
            end,
            case (((Pf band 2) =:= 2) andalso
                ((Pf band 8) =:= 0) andalso
                (not (xa_be_x64_fr_alloca_base(Fr) < 0)) andalso
                al_truthy(xa_be_x64_rt_tailcall_any_p(Ir1))) of
                true -> xa_be_x64_rt_tailcall(Ir1, nil);
                false -> Ir1
            end
    end.

%% True when `xa-be-x64-rt-tailcall` would rewrite some call of `xs` (its first rewrite site is the first position
%% passing the same test), so a list without one is kept as is.
xa_be_x64_rt_tailcall_any_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Ins = al_car(Xs),
            case (al_car(Ins) =:= 9) of
                true ->
                    case al_truthy(xa_be_x64_peep_rt_sv_p(al_nth(1, Ins))) of
                        true ->
                            begin
                                R1 = case (al_pairp(al_cdr(Xs)) andalso al_truthy(xa_be_x64_rtc_mv_clear_p(al_nth(1, Xs)))) of
                                    true -> al_cdr(al_cdr(Xs));
                                    false -> al_cdr(Xs)
                                end,
                                (not al_null(xa_be_x64_rtc_epi(R1, 0, nil)))
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end) of
            true -> true;
            false -> xa_be_x64_rt_tailcall_any_p(al_cdr(Xs))
        end
    end.

%% Rewrite every eligible runtime call-then-return into a tail jump.
xa_be_x64_rt_tailcall(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            case ((al_car(Ins) =:= 9) andalso al_truthy(xa_be_x64_peep_rt_sv_p(al_nth(1, Ins)))) of
                true ->
                    R1 = case (al_pairp(al_cdr(Xs)) andalso al_truthy(xa_be_x64_rtc_mv_clear_p(al_nth(1, Xs)))) of
                        true -> al_cdr(al_cdr(Xs));
                        false -> al_cdr(Xs)
                    end,
                    Ep = xa_be_x64_rtc_epi(R1, 0, nil),
                    case (Ep =:= nil orelse Ep =:= []) of
                        true -> xa_be_x64_rt_tailcall(al_cdr(Xs), al_cons(Ins, Acc));
                        false -> xa_be_x64_rt_tailcall(al_cdr(Ep), al_cons([7, al_nth(1, Ins)], xa_rev_prepend(al_car(Ep), Acc)))
                    end;
                false -> xa_be_x64_rt_tailcall(al_cdr(Xs), al_cons(Ins, Acc))
            end
    end.

%% True when `ins` may grow the stack: a call, push, push-imm, `sub rsp`, `add rsp` with a negative or unknown
%% immediate, or any other instruction writing rsp (fail closed).
xa_be_x64_gs_grow_p(Ins) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 9; AlCase_1 =:= 59; AlCase_1 =:= 18; AlCase_1 =:= 20 -> true;
        12 -> (al_nth(1, Ins) =:= 4);
        11 -> ((al_nth(1, Ins) =:= 4) andalso (not (is_number(al_nth(2, Ins)) andalso (al_nth(2, Ins) >= 0))));
        AlCase_2 when AlCase_2 =:= 72; AlCase_2 =:= 73 -> (al_nth(3, Ins) =:= 4);
        AlCase_3 when AlCase_3 =:= 76; AlCase_3 =:= 140; AlCase_3 =:= 145 -> (al_nth(2, Ins) =:= 4);
        AlCase_4 when AlCase_4 =:= 1; AlCase_4 =:= 2; AlCase_4 =:= 4; AlCase_4 =:= 14; AlCase_4 =:= 15; AlCase_4 =:= 16; AlCase_4 =:= 19; AlCase_4 =:= 23; AlCase_4 =:= 24; AlCase_4 =:= 25; AlCase_4 =:= 26; AlCase_4 =:= 27; AlCase_4 =:= 29; AlCase_4 =:= 30; AlCase_4 =:= 31; AlCase_4 =:= 32; AlCase_4 =:= 33; AlCase_4 =:= 34; AlCase_4 =:= 35; AlCase_4 =:= 36; AlCase_4 =:= 37; AlCase_4 =:= 38; AlCase_4 =:= 40; AlCase_4 =:= 42; AlCase_4 =:= 44; AlCase_4 =:= 187; AlCase_4 =:= 56; AlCase_4 =:= 57; AlCase_4 =:= 58; AlCase_4 =:= 61; AlCase_4 =:= 62; AlCase_4 =:= 67; AlCase_4 =:= 69; AlCase_4 =:= 70; AlCase_4 =:= 77; AlCase_4 =:= 78; AlCase_4 =:= 189; AlCase_4 =:= 80; AlCase_4 =:= 84; AlCase_4 =:= 93; AlCase_4 =:= 120; AlCase_4 =:= 132; AlCase_4 =:= 135; AlCase_4 =:= 137; AlCase_4 =:= 183; AlCase_4 =:= 138; AlCase_4 =:= 207; AlCase_4 =:= 139; AlCase_4 =:= 141; AlCase_4 =:= 143; AlCase_4 =:= 148; AlCase_4 =:= 163; AlCase_4 =:= 177 -> (al_nth(1, Ins) =:= 4);
        _ -> nil
    end.

%% Worklist walk over instruction indices reachable from the entry without crossing a frame push `(18 5)`: true when
%% none of them grows the stack and every transfer is understood (body labels, external error/tail exits, returns).
% local
% !unique: Seen: !map
% -spec xa_be_x64_gs_reach_ok_p(any(), any(), any(), any(), map(), any()) -> any().
xa_be_x64_gs_reach_ok_p(Iv, N, LblPos, Wl, Seen, Budget) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false -> case maps:is_key(al_car(Wl), Seen) of
            true -> xa_be_x64_gs_reach_ok_p(Iv, N, LblPos, al_cdr(Wl), Seen, Budget);
            false -> xa_be_x64_gs_reach_walk(
                Iv,
                N,
                LblPos,
                xa_be_x64_sh_path_body(Iv, N, al_car(Wl)),
                al_cdr(Wl),
                al_put(Seen, al_car(Wl), true),
                Budget
            )
        end
    end.

%% Straight-line part of `xa-be-x64-gs-reach-ok-p` from index `i`; a label already covered ends the path.
% local
% !unique: Seen: !map
% -spec xa_be_x64_gs_reach_walk(any(), any(), any(), any(), any(), map(), any()) -> any().
xa_be_x64_gs_reach_walk(Iv, N, LblPos, I, Wl, Seen, Budget) ->
    case ((Budget =< 0) orelse (I >= N)) of
        true -> nil;
        false ->
            Ins = al_at(Iv, I),
            Op = al_car(Ins),
            B1 = al_wrap((Budget - 1)),
            case (Op =:= 0) of
                true -> case maps:is_key(I, Seen) of
                    true -> xa_be_x64_gs_reach_ok_p(Iv, N, LblPos, Wl, Seen, B1);
                    false -> xa_be_x64_gs_reach_walk(Iv, N, LblPos, al_wrap((I + 1)), Wl, al_put(Seen, I, true), B1)
                end;
                false -> case al_truthy(xa_be_x64_gs_push_rbp_p(Ins)) of
                    true -> xa_be_x64_gs_reach_ok_p(Iv, N, LblPos, Wl, Seen, B1);
                    false -> case al_truthy(xa_be_x64_gs_grow_p(Ins)) of
                        true -> nil;
                        false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                            true -> Tgt = al_nth(2, Ins),
                            Ti = maps:get(Tgt, LblPos, nil),
                            case (not (Ti =:= nil orelse Ti =:= [])) of
                                true -> xa_be_x64_gs_reach_walk(Iv, N, LblPos, al_wrap((I + 1)), al_cons(Ti, Wl), Seen, B1);
                                false -> case al_truthy(xa_be_x64_peep_local_lbl_p(Tgt)) of
                                    true -> nil;
                                    false -> xa_be_x64_gs_reach_walk(Iv, N, LblPos, al_wrap((I + 1)), Wl, Seen, B1)
                                end
                            end;
                            false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                                true -> Tgt_1 = al_nth(1, Ins),
                                Ti_1 = maps:get(Tgt_1, LblPos, nil),
                                case (not (Ti_1 =:= nil orelse Ti_1 =:= [])) of
                                    true -> xa_be_x64_gs_reach_ok_p(Iv, N, LblPos, al_cons(Ti_1, Wl), Seen, B1);
                                    false -> case al_truthy(xa_be_x64_peep_local_lbl_p(Tgt_1)) of
                                        true -> nil;
                                        false -> xa_be_x64_gs_reach_ok_p(Iv, N, LblPos, Wl, Seen, B1)
                                    end
                                end;
                                false -> case ((Op =:= 21) orelse ((Op =:= 75) andalso al_truthy(xa_be_x64_sh_pause_exit_p(Iv, I)))) of
                                    true -> xa_be_x64_gs_reach_ok_p(Iv, N, LblPos, Wl, Seen, B1);
                                    false -> case (Op =:= 60) of
                                        true -> nil;
                                        false -> xa_be_x64_gs_reach_walk(Iv, N, LblPos, al_wrap((I + 1)), Wl, Seen, B1)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Collect the indices of every frame push `(18 5)` in `iv`, requiring each to be followed by `mov rbp, rsp`;
%% returns -1 on a malformed frame push.
xa_be_x64_gs_pushes(Iv, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> case al_truthy(xa_be_x64_gs_push_rbp_p(al_at(Iv, I))) of
            true -> case ((al_wrap((I + 1)) < N) andalso
                al_truthy(xa_be_x64_rtc_ins3_p(al_at(Iv, al_wrap((I + 1))), 1, 5, 4))) of
                true -> xa_be_x64_gs_pushes(Iv, al_wrap((I + 1)), N, al_cons(I, Acc));
                false -> -1
            end;
            false -> xa_be_x64_gs_pushes(Iv, al_wrap((I + 1)), N, Acc)
        end
    end.

%% True when the flags register is dead at index `i`: every forward path rewrites RFLAGS before a conditional
%% branch, cmov, setcc or carry use reads them (bounded; unknown transfers fail closed).
% local
% !unique: Seen: !map
% -spec xa_be_x64_gs_flags_dead_p(any(), any(), any(), any(), map(), any()) -> any().
xa_be_x64_gs_flags_dead_p(Iv, N, LblPos, Wl, Seen, Budget) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false -> case maps:is_key(al_car(Wl), Seen) of
            true -> xa_be_x64_gs_flags_dead_p(Iv, N, LblPos, al_cdr(Wl), Seen, Budget);
            false -> xa_be_x64_gs_flags_walk(
                Iv,
                N,
                LblPos,
                xa_be_x64_sh_path_body(Iv, N, al_car(Wl)),
                al_cdr(Wl),
                al_put(Seen, al_car(Wl), true),
                Budget
            )
        end
    end.

%% Straight-line part of `xa-be-x64-gs-flags-dead-p` from index `i`; a label already covered ends the path.
% local
% !unique: Seen: !map
% -spec xa_be_x64_gs_flags_walk(any(), any(), any(), any(), any(), map(), any()) -> any().
xa_be_x64_gs_flags_walk(Iv, N, LblPos, I, Wl, Seen, Budget) ->
    case ((Budget =< 0) orelse (I >= N)) of
        true -> nil;
        false ->
            Ins = al_at(Iv, I),
            Op = al_car(Ins),
            B1 = al_wrap((Budget - 1)),
            case (Op =:= 0) of
                true -> case maps:is_key(I, Seen) of
                    true -> xa_be_x64_gs_flags_dead_p(Iv, N, LblPos, Wl, Seen, B1);
                    false -> xa_be_x64_gs_flags_walk(Iv, N, LblPos, al_wrap((I + 1)), Wl, al_put(Seen, I, true), B1)
                end;
                false -> case ((Op =:= 51) orelse (Op =:= 191)) of
                    true -> xa_be_x64_gs_flags_walk(Iv, N, LblPos, al_wrap((I + 1)), Wl, Seen, B1);
                    false -> case ((Op =:= 5) orelse (Op =:= 6) orelse (Op =:= 60)) of
                        true -> nil;
                        false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                            true -> Tgt = al_nth(1, Ins),
                            Ti = maps:get(Tgt, LblPos, nil),
                            case (not (Ti =:= nil orelse Ti =:= [])) of
                                true -> xa_be_x64_gs_flags_dead_p(Iv, N, LblPos, al_cons(Ti, Wl), Seen, B1);
                                false -> case al_truthy(xa_be_x64_peep_local_lbl_p(Tgt)) of
                                    true -> nil;
                                    false -> xa_be_x64_gs_flags_dead_p(Iv, N, LblPos, Wl, Seen, B1)
                                end
                            end;
                            false -> case ((Op =:= 21) orelse ((Op =:= 75) andalso al_truthy(xa_be_x64_sh_pause_exit_p(Iv, I)))) of
                                true -> xa_be_x64_gs_flags_dead_p(Iv, N, LblPos, Wl, Seen, B1);
                                false -> U = xa_be_x64_lv_step(Ins, 0, nil, nil, nil, 61759),
                                A = xa_be_x64_lv_step(Ins, 131071, nil, nil, nil, 61759),
                                case (not ((U band 65536) =:= 0)) of
                                    true -> nil;
                                    false -> case ((A band 65536) =:= 0) of
                                        true -> xa_be_x64_gs_flags_dead_p(Iv, N, LblPos, Wl, Seen, B1);
                                        false -> xa_be_x64_gs_flags_walk(Iv, N, LblPos, al_wrap((I + 1)), Wl, Seen, B1)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% True when r11 and RFLAGS are dead at every frame-push index in `ps`.
xa_be_x64_gs_clobber_ok_p(Ps, Iv, N, LblPos) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false ->
            Lc = xa_be_x64_gs_local_clobber(Iv, al_car(Ps), N, nil, nil, 24),
            case (Lc =:= live) of
                true -> nil;
                false -> case ((not (Lc =:= dead)) andalso
                    (not al_truthy(xa_be_x64_sh_dead_p(Iv, N, LblPos, reg, 11, nil, [al_car(Ps)], #{}, 512)))) of
                    true -> nil;
                    false -> case ((not (Lc =:= dead)) andalso
                        (not al_truthy(xa_be_x64_gs_flags_dead_p(Iv, N, LblPos, [al_car(Ps)], #{}, 512)))) of
                        true -> nil;
                        false -> xa_be_x64_gs_clobber_ok_p(al_cdr(Ps), Iv, N, LblPos)
                    end
                end
            end
    end.

%% Straight-line r11/RFLAGS check from frame push index `i`: 'dead once both are written before any read, 'live on a
%% read first, 'unknown at control flow, a label or after `k` instructions (the caller then runs the CFG walks).
xa_be_x64_gs_local_clobber(Iv, I, N, R11Done, FlDone, K) ->
    case ((I >= N) orelse (K =< 0)) of
        true -> unknown;
        false ->
            Ins = al_at(Iv, I),
            Op = al_car(Ins),
            case al_truthy(case Op of
                AlCase_1 when AlCase_1 =:= 0; AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 21; AlCase_1 =:= 51; AlCase_1 =:= 191; AlCase_1 =:= 60; AlCase_1 =:= 75 -> true;
                _ -> nil
            end) of
                true -> unknown;
                false ->
                    U = xa_be_x64_lv_step(Ins, 0, nil, nil, nil, 61759),
                    A = xa_be_x64_lv_step(Ins, 131071, nil, nil, nil, 61759),
                    case ((not al_truthy(R11Done)) andalso (not ((U band 2048) =:= 0))) of
                        true -> live;
                        false -> case ((not al_truthy(FlDone)) andalso (not ((U band 65536) =:= 0))) of
                            true -> live;
                            false -> R1 = case R11Done of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    ((A band 2048) =:= 0)
                            end,
                            F1 = case FlDone of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    ((A band 65536) =:= 0)
                            end,
                            case (al_truthy(R1) andalso al_truthy(F1)) of
                                true -> dead;
                                false -> xa_be_x64_gs_local_clobber(Iv, al_wrap((I + 1)), N, R1, F1, al_wrap((K - 1)))
                            end
                        end
                    end
            end
    end.

%% Rebuild `iv` from index `i` (dropping the entry guard at `g0 .. g0 + 2`) with the fast guard before each frame push.
xa_be_x64_gs_rebuild(Iv, I, N, G0, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> case ((I >= G0) andalso (I < al_wrap((G0 + 3)))) of
            true -> xa_be_x64_gs_rebuild(Iv, al_wrap((I + 1)), N, G0, Acc);
            false -> case al_truthy(xa_be_x64_gs_push_rbp_p(al_at(Iv, I))) of
                true -> xa_be_x64_gs_rebuild(
                    Iv,
                    al_wrap((I + 1)),
                    N,
                    G0,
                    [al_at(Iv, I) | [[5, "be", "rt_sb_stack_err"] | [[22, 4, 11] | al_cons([70, 11, 504], Acc)]]]
                );
                false -> xa_be_x64_gs_rebuild(Iv, al_wrap((I + 1)), N, G0, al_cons(al_at(Iv, I), Acc))
            end
        end
    end.

%% Cheap list precheck for guard sinking: the entry labels are followed by the fast guard, something other than the
%% frame push comes next, and some frame push exists later.
xa_be_x64_gs_precheck(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Xs)) =:= 0) of
            true -> xa_be_x64_gs_precheck(al_cdr(Xs));
            false -> case al_pairp(al_cdr(Xs)) of
                true ->
                    case al_pairp(al_cdr(al_cdr(Xs))) of
                        true ->
                            case al_pairp(al_cdr(al_cdr(al_cdr(Xs)))) of
                                true ->
                                    case al_truthy(xa_be_x64_gs_fast_guard_p(al_car(Xs), al_nth(1, Xs), al_nth(2, Xs))) of
                                        true ->
                                            case (not al_truthy(xa_be_x64_gs_push_rbp_p(al_nth(3, Xs)))) of
                                                true ->
                                                    xa_be_x64_gs_has_push_p(al_cdr(al_cdr(al_cdr(Xs))));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% True when `xs` contains a frame push `(18 5)`.
xa_be_x64_gs_has_push_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_x64_gs_push_rbp_p(al_car(Xs))) of
            true -> true;
            false -> xa_be_x64_gs_has_push_p(al_cdr(Xs))
        end
    end.

%% True for a frame push `push rbp` `(18 5)`.
xa_be_x64_gs_push_rbp_p(Ins) ->
    ((al_car(Ins) =:= 18) andalso (al_nth(1, Ins) =:= 5)).

%% True when `a b c` are the 3-instruction fast stack guard `mov r11, gs:[504]; cmp rsp, r11; jbe rt_sb_stack_err`.
xa_be_x64_gs_fast_guard_p(A, B, C) ->
    case al_truthy(xa_be_x64_rtc_ins3_p(A, 70, 11, 504)) of
        true ->
            case al_truthy(xa_be_x64_rtc_ins3_p(B, 22, 4, 11)) of
                true ->
                    ((al_car(C) =:= 5) andalso (al_nth(2, C) =:= "rt_sb_stack_err") andalso (al_nth(1, C) =:= "be"));
                false -> nil
            end;
        false -> nil
    end.

%% Index of the first non-label instruction of `iv` from `i`.
xa_be_x64_gs_skip_lbls(Iv, I, N) ->
    case ((I < N) andalso (al_car(al_at(Iv, I)) =:= 0)) of
        true -> xa_be_x64_gs_skip_lbls(Iv, al_wrap((I + 1)), N);
        false -> I
    end.

%% Sink a function's entry fast guard onto its frame pushes when that leaves some path guard-free (outside sandbox
%% builds); otherwise return `ir` unchanged.
xa_be_x64_guard_sink(Ir, Cmod) ->
    case ((Ir =:= nil orelse Ir =:= []) orelse
        (Cmod =:= nil orelse Cmod =:= []) orelse
        al_truthy(xa_cmod_sandbox_p(Cmod)) orelse
        (not al_truthy(xa_be_x64_gs_precheck(Ir)))) of
        true -> Ir;
        false -> case al_truthy(xa_be_x64_gs_traps_only_p(Ir)) of
            true -> xa_be_x64_gs_sink_list(Ir, nil, nil);
            false -> xa_be_x64_guard_sink_cfg(Ir)
        end
    end.

%% True when every stack-growing instruction of `xs` sits inside a trap frame `push rbp; mov rbp, rsp; call trap;
%% pause` (a frameless function whose only growth is its noreturn trap paths): there r11 and RFLAGS are dead at the
%% frame push (the trap call clobbers both and never returns), so the guard moves without any CFG walk.
xa_be_x64_gs_traps_only_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_x64_gs_push_rbp_p(al_car(Xs))) of
            true -> case al_truthy(xa_be_x64_fgs_trap_frame_p(Xs)) of
                true ->
                    xa_be_x64_gs_traps_only_p(al_cdr(al_cdr(al_cdr(al_cdr(Xs)))));
                false -> nil
            end;
            false -> case al_truthy(xa_be_x64_gs_grow_p(al_car(Xs))) of
                true -> nil;
                false -> xa_be_x64_gs_traps_only_p(al_cdr(Xs))
            end
        end
    end.

%% True when `xs` starts with a trap frame `(18 5) (1 5 4) (9 trap) (75)` calling a noreturn runtime trap.
xa_be_x64_fgs_trap_frame_p(Xs) ->
    case al_pairp(al_cdr(Xs)) of
        true ->
            case al_truthy(xa_be_x64_rtc_ins3_p(al_nth(1, Xs), 1, 5, 4)) of
                true ->
                    case al_pairp(al_cdr(al_cdr(Xs))) of
                        true ->
                            case (al_car(al_nth(2, Xs)) =:= 9) of
                                true ->
                                    case al_truthy(xa_be_x64_gcd_noreturn_lbl_p(al_nth(1, al_nth(2, Xs)))) of
                                        true ->
                                            (al_pairp(al_cdr(al_cdr(al_cdr(Xs)))) andalso (al_car(al_nth(3, Xs)) =:= 75));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Rebuild list `xs` without its entry guard (the first one seen, after the entry labels) and with the fast guard in
%% front of every frame push, onto reversed `acc`.
xa_be_x64_gs_sink_list(Xs, Dropped, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((not al_truthy(Dropped)) andalso (al_car(al_car(Xs)) =:= 70)) of
            true -> xa_be_x64_gs_sink_list(al_cdr(al_cdr(al_cdr(Xs))), true, Acc);
            false -> case al_truthy(xa_be_x64_gs_push_rbp_p(al_car(Xs))) of
                true -> xa_be_x64_gs_sink_list(
                    al_cdr(Xs),
                    Dropped,
                    [al_car(Xs) | [[5, "be", "rt_sb_stack_err"] | [[22, 4, 11] | al_cons([70, 11, 504], Acc)]]]
                );
                false -> xa_be_x64_gs_sink_list(al_cdr(Xs), Dropped, al_cons(al_car(Xs), Acc))
            end
        end
    end.

%% Guard sinking for functions with framed regions: CFG walks prove that no stack growth is reachable before a frame
%% push and that r11 and RFLAGS are dead at every frame push.
xa_be_x64_guard_sink_cfg(Ir) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> Ir;
        false ->
            Iv = xa_air_list_to_vec(Ir),
            N = al_len(Iv),
            G0 = xa_be_x64_gs_skip_lbls(Iv, 0, N),
            case (not ((al_wrap((G0 + 3)) < N) andalso
                al_truthy(xa_be_x64_gs_fast_guard_p(al_at(Iv, G0), al_at(Iv, al_wrap((G0 + 1))), al_at(Iv, al_wrap((G0 + 2))))) andalso
                (not al_truthy(xa_be_x64_gs_push_rbp_p(al_at(Iv, al_wrap((G0 + 3)))))))) of
                true -> Ir;
                false ->
                    Ps = xa_be_x64_gs_pushes(Iv, al_wrap((G0 + 3)), N, nil),
                    case ((not (is_list(Ps) andalso Ps =/= [])) orelse (xa_list_len(Ps) > 64)) of
                        true -> Ir;
                        false ->
                            LblPos = xa_be_x64_sh_body_lbl_pos(Iv, al_wrap((G0 + 3)), N, #{}),
                            case (al_truthy(xa_be_x64_gs_reach_ok_p(Iv, N, LblPos, [al_wrap((G0 + 3))], #{}, 4096)) andalso
                                al_truthy(xa_be_x64_gs_clobber_ok_p(Ps, Iv, N, LblPos))) of
                                true -> xa_be_x64_gs_rebuild(Iv, 0, N, G0, nil);
                                false -> Ir
                            end
                    end
            end
    end.

%% Counts the `(blk-ref name ...)` operands naming each block anywhere in the worklist of operand trees, so a block
%% reached by any branch, switch arm or handler edge other than the one being examined is never treated as single-entry.
% local
xa_be_x64_nzc_refs(Stk, M) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> M;
        false -> case (not al_pairp(al_car(Stk))) of
            true -> xa_be_x64_nzc_refs(al_cdr(Stk), M);
            false -> case ((al_car(al_car(Stk)) =:= 'blk-ref') andalso al_pairp(al_cdr(al_car(Stk)))) of
                true -> Nm = al_nth(1, al_car(Stk)),
                xa_be_x64_nzc_refs(
                    al_cons(al_cdr(al_cdr(al_car(Stk))), al_cdr(Stk)),
                    al_put(M, Nm, al_wrap((case maps:is_key(Nm, M) of
                        true -> maps:get(Nm, M, nil);
                        false -> 0
                    end + 1)))
                );
                false -> xa_be_x64_nzc_refs([al_car(al_car(Stk)) | al_cons(al_cdr(al_car(Stk)), al_cdr(Stk))], M)
            end
        end
    end.

%% Pushes every instruction's and terminator's args of blocks i..n-1 onto acc, the worklist xa-be-x64-nzc-refs scans.
% local
xa_be_x64_nzc_all_forms(Blks, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            B = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(B),
            Tm = xa_air_blk_term(B),
            xa_be_x64_nzc_all_forms(
                Blks,
                al_wrap((I + 1)),
                N,
                xa_be_x64_nzc_insts_forms(
                    Insts,
                    0,
                    xa_air_v_ninsts(Insts),
                    case (Tm =:= nil orelse Tm =:= []) of
                        true -> Acc;
                        false -> al_cons(xa_air_term_args(Tm), Acc)
                    end
                )
            )
    end.

%% Pushes the operand lists of instructions i..n-1 of one block onto acc.
% local
xa_be_x64_nzc_insts_forms(Insts, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_be_x64_nzc_insts_forms(
                Insts,
                al_wrap((I + 1)),
                N,
                al_cons(xa_air_inst_args(xa_air_v_inst_at(Insts, I)), Acc)
            )
    end.

%% Maps every single-destination instruction's SSA name to that instruction (AIR-L defines each name once).
% local
xa_be_x64_nzc_defs(Blks, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Insts = xa_air_blk_insts(xa_air_v_blk_at(Blks, I)),
            xa_be_x64_nzc_defs(
                Blks,
                al_wrap((I + 1)),
                N,
                xa_be_x64_nzc_defs_insts(Insts, 0, xa_air_v_ninsts(Insts), M)
            )
    end.

%% Adds the single-destination definitions of instructions i..n-1 to m.
% local
xa_be_x64_nzc_defs_insts(Insts, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Ds = xa_air_inst_dsts(Ins),
            xa_be_x64_nzc_defs_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                case ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))) of
                    true -> al_put(M, xa_air_v_dst_name(al_car(Ds)), Ins);
                    false -> M
                end
            )
    end.

%% Splits an `l.ne`/`l.eq` of an i64 variable and an integer immediate (either order) into (var-name . k), else nil.
% local
xa_be_x64_nzc_var_imm(Args, Valtbl) ->
    A = al_nth(0, Args),
    B = al_nth(1, Args),
    case ((xa_air_v_op_tag(A) =:= var) andalso
        (xa_air_v_op_tag(B) =:= 'imm-i') andalso
        (al_str(xa_air_v_op_type(A, Valtbl)) =:= "i64")) of
        true -> al_cons(xa_air_v_op_arg1(A), xa_air_v_op_arg1(B));
        false -> case ((xa_air_v_op_tag(B) =:= var) andalso
            (xa_air_v_op_tag(A) =:= 'imm-i') andalso
            (al_str(xa_air_v_op_type(B, Valtbl)) =:= "i64")) of
            true -> al_cons(xa_air_v_op_arg1(B), xa_air_v_op_arg1(A));
            false -> nil
        end
    end.

%% True when `v` is `(l.val.bits p)` of a proven fixnum `p` (low 3 bits zero, so `v != 0` iff `(v >> 3) != 0`).
% local
xa_be_x64_nzc_fix_bits_p(V, Defs, Valtbl) ->
    Vd = maps:get(V, Defs, nil),
    Vargs = case ((not (Vd =:= nil orelse Vd =:= [])) andalso (al_str(xa_air_inst_op(Vd)) =:= "l.val.bits")) of
        true -> xa_air_inst_args(Vd);
        false -> nil
    end,
    P = case ((is_list(Vargs) andalso Vargs =/= []) andalso (xa_air_v_op_tag(al_car(Vargs)) =:= var)) of
        true -> xa_air_v_op_arg1(al_car(Vargs));
        false -> nil
    end,
    Vt = case (P =:= nil orelse P =:= []) of
        true -> nil;
        false -> maps:get(P, Valtbl, nil)
    end,
    Fs = case (is_list(Vt) andalso Vt =/= []) of
        true -> al_nth(2, Vt);
        false -> nil
    end,
    Pd = case (P =:= nil orelse P =:= []) of
        true -> nil;
        false -> maps:get(P, Defs, nil)
    end,
    case (not (P =:= nil orelse P =:= [])) of
        true ->
            case xa_air_v_has_fact_p(Fs, "fix") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((not (Pd =:= nil orelse Pd =:= [])) andalso (al_str(xa_air_inst_op(Pd)) =:= "l.fix.word"))
            end;
        false -> nil
    end.

%% True when i64 instruction `ins` computes zero exactly when var v equals k: `v ^ k`, `v - k`, `v + (-k)`,
%% `~v` for k = -1, or `(l.sar v 3)` when `v-fix-p` proves low 3 bits of `v` zero (`k = 0`).
% local
xa_be_x64_nzc_diff_p(Ins, V, K, VFixP) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    A = al_nth(0, Args),
    B = al_nth(1, Args),
    AV = ((xa_air_v_op_tag(A) =:= var) andalso (xa_air_v_op_arg1(A) =:= V)),
    BV = ((xa_air_v_op_tag(B) =:= var) andalso (xa_air_v_op_arg1(B) =:= V)),
    AK = ((xa_air_v_op_tag(A) =:= 'imm-i') andalso (xa_air_v_op_arg1(A) == K)),
    BK = ((xa_air_v_op_tag(B) =:= 'imm-i') andalso (xa_air_v_op_arg1(B) == K)),
    case (not (al_str(xa_air_v_dst_type(al_car(xa_air_inst_dsts(Ins)))) =:= "i64")) of
        true -> nil;
        false -> case (Op =:= "l.xor") of
            true -> case case al_truthy(AV) of true -> BK; false -> nil end of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_truthy(BV) of true -> AK; false -> nil end
            end;
            false -> case (Op =:= "l.sub") of
                true -> case al_truthy(AV) of true -> BK; false -> nil end;
                false -> case (Op =:= "l.add") of
                    true -> case case al_truthy(AV) of
                        true ->
                            ((xa_air_v_op_tag(B) =:= 'imm-i') andalso ((xa_air_v_op_arg1(B) + K) == 0));
                        false -> nil
                    end of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case al_truthy(BV) of
                                true ->
                                    ((xa_air_v_op_tag(A) =:= 'imm-i') andalso ((xa_air_v_op_arg1(A) + K) == 0));
                                false -> nil
                            end
                    end;
                    false -> case (Op =:= "l.not") of
                        true -> case al_truthy(AV) of true -> (K == -1); false -> nil end;
                        false -> case (Op =:= "l.sar") of
                            true -> case al_truthy(VFixP) of
                                true ->
                                    case al_truthy(AV) of
                                        true ->
                                            ((xa_air_v_op_tag(B) =:= 'imm-i') andalso (xa_air_v_op_arg1(B) == 3));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Scans the instructions of a single-entry block in which v != k holds, adding to res the destination of each i64
%% `l.ctz` whose operand is v (k = 0) or an earlier value of the block that is zero only when v = k.
% local
xa_be_x64_nzc_scan(Insts, I, N, V, K, VFixP, Nzs, Res) ->
    case (I >= N) of
        true -> Res;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Ds = xa_air_inst_dsts(Ins),
            D = case ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))) of
                true -> al_car(Ds);
                false -> nil
            end,
            Args = xa_air_inst_args(Ins),
            A = case (is_list(Args) andalso Args =/= []) of
                true -> al_car(Args);
                false -> nil
            end,
            case (D =:= nil orelse D =:= []) of
                true -> xa_be_x64_nzc_scan(Insts, al_wrap((I + 1)), N, V, K, VFixP, Nzs, Res);
                false -> case ((al_str(xa_air_inst_op(Ins)) =:= "l.ctz") andalso
                    (xa_air_v_op_tag(A) =:= var) andalso
                    (al_str(xa_air_v_dst_type(D)) =:= "i64") andalso
                    maps:is_key(xa_air_v_op_arg1(A), Nzs)) of
                    true -> xa_be_x64_nzc_scan(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        V,
                        K,
                        VFixP,
                        Nzs,
                        al_put(Res, xa_air_v_dst_name(D), true)
                    );
                    false -> case al_truthy(xa_be_x64_nzc_diff_p(Ins, V, K, VFixP)) of
                        true -> xa_be_x64_nzc_scan(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            V,
                            K,
                            VFixP,
                            al_put(Nzs, xa_air_v_dst_name(D), true),
                            Res
                        );
                        false -> xa_be_x64_nzc_scan(Insts, al_wrap((I + 1)), N, V, K, VFixP, Nzs, Res)
                    end
                end
            end
    end.

%% For block i ending in `br c T F` with c = `v != k` (or `v == k`), scans the arm where v != k when that arm is not
%% the entry block, is not the other arm too, and has exactly one incoming reference (this branch).
% local
xa_be_x64_nzc_blk(Blks, I, Defs, Refs, Valtbl, Entry, Res) ->
    Tm = xa_air_blk_term(xa_air_v_blk_at(Blks, I)),
    Targs = case (not (Tm =:= nil orelse Tm =:= [])) of
        true -> xa_air_term_args(Tm);
        false -> nil
    end,
    C = case (is_list(Targs) andalso Targs =/= []) of
        true -> al_car(Targs);
        false -> nil
    end,
    Cdef = case ((not (Tm =:= nil orelse Tm =:= [])) andalso
        (al_str(xa_air_term_op(Tm)) =:= "br") andalso
        (xa_air_v_op_tag(C) =:= var) andalso
        maps:is_key(xa_air_v_op_arg1(C), Defs)) of
        true -> maps:get(xa_air_v_op_arg1(C), Defs, nil);
        false -> nil
    end,
    Cop = case (Cdef =:= nil orelse Cdef =:= []) of
        true -> "";
        false -> al_str(xa_air_inst_op(Cdef))
    end,
    Vk = case ((Cop =:= "l.ne") orelse (Cop =:= "l.eq")) of
        true -> xa_be_x64_nzc_var_imm(xa_air_inst_args(Cdef), Valtbl);
        false -> nil
    end,
    Tn = case (Vk =:= nil orelse Vk =:= []) of
        true -> nil;
        false -> xa_air_v_op_arg1(al_nth(1, Targs))
    end,
    Fn = case (Vk =:= nil orelse Vk =:= []) of
        true -> nil;
        false -> xa_air_v_op_arg1(al_nth(2, Targs))
    end,
    Sn = case (Cop =:= "l.ne") of
        true -> Tn;
        false -> Fn
    end,
    case ((Vk =:= nil orelse Vk =:= []) orelse
        (not is_list(Tn)) orelse
        (not is_list(Fn)) orelse
        (Tn =:= Fn) orelse
        (Sn =:= Entry) orelse
        (not maps:is_key(Sn, Refs)) orelse
        (not (maps:get(Sn, Refs, nil) =:= 1))) of
        true -> Res;
        false ->
            xa_be_x64_nzc_target(
                Blks,
                0,
                xa_air_v_nblks(Blks),
                Sn,
                al_car(Vk),
                al_cdr(Vk),
                case (al_cdr(Vk) == 0) of
                    true ->
                        xa_be_x64_nzc_fix_bits_p(al_car(Vk), Defs, Valtbl);
                    false -> nil
                end,
                Res
            )
    end.

%% Finds block sn and scans it with v != k known (an initial nonzero set {v} when k = 0).
% local
xa_be_x64_nzc_target(Blks, J, N, Sn, V, K, VFixP, Res) ->
    case (J >= N) of
        true -> Res;
        false -> case (xa_air_blk_name(xa_air_v_blk_at(Blks, J)) =:= Sn) of
            true -> Insts = xa_air_blk_insts(xa_air_v_blk_at(Blks, J)),
            xa_be_x64_nzc_scan(
                Insts,
                0,
                xa_air_v_ninsts(Insts),
                V,
                K,
                VFixP,
                case (K == 0) of
                    true -> al_put(#{}, V, true);
                    false -> #{}
                end,
                Res
            );
            false -> xa_be_x64_nzc_target(Blks, al_wrap((J + 1)), N, Sn, V, K, VFixP, Res)
        end
    end.

%% Applies xa-be-x64-nzc-blk to blocks i..n-1.
% local
xa_be_x64_nzc_blks(Blks, I, N, Defs, Refs, Valtbl, Entry, Res) ->
    case (I >= N) of
        true -> Res;
        false ->
            xa_be_x64_nzc_blks(
                Blks,
                al_wrap((I + 1)),
                N,
                Defs,
                Refs,
                Valtbl,
                Entry,
                xa_be_x64_nzc_blk(Blks, I, Defs, Refs, Valtbl, Entry, Res)
            )
    end.

%% True when some instruction of blocks i..n-1 is an `l.ctz` (so functions without one skip the analysis).
% local
xa_be_x64_nzc_has_ctz_p(Blks, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_be_x64_nzc_insts_ctz_p(
            xa_air_blk_insts(xa_air_v_blk_at(Blks, I)),
            0,
            xa_air_v_ninsts(xa_air_blk_insts(xa_air_v_blk_at(Blks, I)))
        )) of
            true -> true;
            false -> xa_be_x64_nzc_has_ctz_p(Blks, al_wrap((I + 1)), N)
        end
    end.

%% True when one of instructions i..n-1 is an `l.ctz`.
% local
xa_be_x64_nzc_insts_ctz_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case (al_str(xa_air_inst_op(xa_air_v_inst_at(Insts, I))) =:= "l.ctz") of
            true -> true;
            false -> xa_be_x64_nzc_insts_ctz_p(Insts, al_wrap((I + 1)), N)
        end
    end.

%% Map of the `l.ctz` destinations whose i64 operand is nonzero on every path: the ctz sits in the sole successor
%% reached when a dominating `v != k` branch holds, and its operand is v (k = 0) or a value zero only at v = k.
%% Returns nil for functions without l.ctz. The x86-64 backend then emits a bare tzcnt (op 189).
xa_be_x64_nz_ctz_map(AirFn) ->
    Blks = xa_air_fn_blocks(AirFn),
    N = xa_air_v_nblks(Blks),
    case ((N =:= 0) orelse (not al_truthy(xa_be_x64_nzc_has_ctz_p(Blks, 0, N)))) of
        true -> nil;
        false ->
            Refs = xa_be_x64_nzc_refs(xa_be_x64_nzc_all_forms(Blks, 0, N, nil), #{}),
            Defs = xa_be_x64_nzc_defs(Blks, 0, N, #{}),
            xa_be_x64_nzc_blks(
                Blks,
                0,
                N,
                Defs,
                Refs,
                xa_air_fn_valtbl(AirFn),
                xa_air_blk_name(xa_air_v_blk_at(Blks, 0)),
                #{}
            )
    end.

%% True when ctx (slot 14, xa-be-x64-nz-ctz-map) proves the source of the `l.ctz` with destination d0 nonzero.
xa_be_x64_nz_ctz_p(Ctx, D0) ->
    M = case (al_len(Ctx) > 14) of
        true -> al_at(Ctx, 14);
        false -> nil
    end,
    ((not (M =:= nil orelse M =:= [])) andalso maps:is_key(xa_air_v_dst_name(D0), M)).

%% MIR ALU opcode (23 add, 24 sub, 25 or, 26 and, 27 xor) of an i64 combine whose one operand is var w (the left
%% one for sub), or 0.
% local
xa_be_x64_rmw_op(Ins, W) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    A = al_nth(0, Args),
    B = al_nth(1, Args),
    AW = ((xa_air_v_op_tag(A) =:= var) andalso (xa_air_v_op_arg1(A) =:= W)),
    BW = ((xa_air_v_op_tag(B) =:= var) andalso (xa_air_v_op_arg1(B) =:= W)),
    Code = case (Op =:= "l.add") of
        true -> 23;
        false -> case (Op =:= "l.sub") of
            true -> 24;
            false -> case (Op =:= "l.or") of
                true -> 25;
                false -> case (Op =:= "l.and") of
                    true -> 26;
                    false -> case (Op =:= "l.xor") of
                        true -> 27;
                        false -> 0
                    end
                end
            end
        end
    end,
    case ((Code =:= 0) orelse (al_truthy(AW) andalso al_truthy(BW))) of
        true -> 0;
        false -> case (Code =:= 24) of
            true -> case al_truthy(AW) of
                true -> 24;
                false -> 0
            end;
            false -> case (al_truthy(AW) orelse al_truthy(BW)) of
                true -> Code;
                false -> 0
            end
        end
    end.

%% True for the AIR-L ops that may sit between the fused load and its combine: register-only and unable to trap,
%% store or call, so delaying the load past them changes nothing.
% local
xa_be_x64_rmw_pure_p(Ins) ->
    xa_air_rt_in_list_p(
        al_str(xa_air_inst_op(Ins)),
        [
            "l.add",
            "l.sub",
            "l.mul",
            "l.and",
            "l.or",
            "l.xor",
            "l.shl",
            "l.shr",
            "l.sar",
            "l.not",
            "l.neg",
            "l.ctz",
            "l.clz",
            "l.popcnt",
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
            "l.zext",
            "l.sext",
            "l.trunc"
        ]
    ).

%% Index of the combine using w within the next `fuel` instructions after i (all pure until then), or -1.
% local
xa_be_x64_rmw_find_op(Insts, K, N, W, Fuel) ->
    case ((K >= N) orelse (Fuel =< 0)) of
        true -> -1;
        false -> case (xa_be_x64_rmw_op(xa_air_v_inst_at(Insts, K), W) > 0) of
            true -> K;
            false -> case al_truthy(xa_be_x64_rmw_pure_p(xa_air_v_inst_at(Insts, K))) of
                true -> xa_be_x64_rmw_find_op(Insts, al_wrap((K + 1)), N, W, al_wrap((Fuel - 1)));
                false -> -1
            end
        end
    end.

%% GPR of var operand o under the function's allocation, or -1 when it is not a register-resident var.
% local
xa_be_x64_rmw_gpr(O, Ctx) ->
    case (xa_air_v_op_tag(O) =:= var) of
        true -> xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(O), al_at(Ctx, 2), al_at(Ctx, 3), al_at(Ctx, 4)));
        false -> -1
    end.

%% True when `ins` is a plain i64 `l.load`/`l.store` whose first two non-type operands are vars named p and o.
% local
xa_be_x64_rmw_mem_p(Ins, Opname, P, O) ->
    Args = xa_air_inst_args(Ins),
    ((al_str(xa_air_inst_op(Ins)) =:= Opname) andalso
        (xa_air_v_op_tag(al_car(Args)) =:= 'imm-type') andalso
        (al_str(xa_air_v_op_arg1(al_car(Args))) =:= "i64") andalso
        (xa_air_v_op_tag(al_nth(1, Args)) =:= var) andalso
        (xa_air_v_op_tag(al_nth(2, Args)) =:= var) andalso
        ((P =:= nil orelse P =:= []) orelse
            ((xa_air_v_op_arg1(al_nth(1, Args)) =:= P) andalso (xa_air_v_op_arg1(al_nth(2, Args)) =:= O)))).

%% Records one fusible triple starting at load index i of a block in m: the load and combine are skipped and the
%% store becomes `(op [b+i], x)`. Requires single-use i64 results, the combine directly before the store, the same
%% register-resident base/offset vars on both memory ops, and only pure ops between load and combine.
% local
xa_be_x64_rmw_at(Insts, I, N, Ctx, M) ->
    Ld = xa_air_v_inst_at(Insts, I),
    Ds = xa_air_inst_dsts(Ld),
    case (not ((is_list(Ds) andalso Ds =/= []) andalso
        al_null(al_cdr(Ds)) andalso
        (al_str(xa_air_v_dst_type(al_car(Ds))) =:= "i64") andalso
        al_truthy(xa_be_x64_rmw_mem_p(Ld, "l.load", nil, nil)))) of
        true -> M;
        false ->
            W = xa_air_v_dst_name(al_car(Ds)),
            Args = xa_air_inst_args(Ld),
            P = xa_air_v_op_arg1(al_nth(1, Args)),
            O = xa_air_v_op_arg1(al_nth(2, Args)),
            K = case (xa_be_x64_use_cnt(al_at(Ctx, 8), W) =:= 1) of
                true -> xa_be_x64_rmw_find_op(Insts, al_wrap((I + 1)), N, W, 8);
                false -> -1
            end,
            A = case (K >= 0) of
                true -> xa_air_v_inst_at(Insts, K);
                false -> nil
            end,
            Ads = case (A =:= nil orelse A =:= []) of
                true -> nil;
                false -> xa_air_inst_dsts(A)
            end,
            Nw = case ((is_list(Ads) andalso Ads =/= []) andalso
                al_null(al_cdr(Ads)) andalso
                (al_str(xa_air_v_dst_type(al_car(Ads))) =:= "i64")) of
                true -> xa_air_v_dst_name(al_car(Ads));
                false -> nil
            end,
            S = case ((not (Nw =:= nil orelse Nw =:= [])) andalso (al_wrap((K + 1)) < N)) of
                true -> xa_air_v_inst_at(Insts, al_wrap((K + 1)));
                false -> nil
            end,
            Sv = case (S =:= nil orelse S =:= []) of
                true -> nil;
                false -> al_nth(3, xa_air_inst_args(S))
            end,
            Bg = xa_be_x64_rmw_gpr(al_nth(1, Args), Ctx),
            Ig = xa_be_x64_rmw_gpr(al_nth(2, Args), Ctx),
            case (not ((not (S =:= nil orelse S =:= [])) andalso
                al_truthy(xa_be_x64_rmw_mem_p(S, "l.store", P, O)) andalso
                (xa_air_v_op_tag(Sv) =:= var) andalso
                (xa_air_v_op_arg1(Sv) =:= Nw) andalso
                (xa_be_x64_use_cnt(al_at(Ctx, 8), Nw) =:= 1) andalso
                (al_truthy(xa_be_x64_sib_regs_ok_p(Bg, Ig)) orelse al_truthy(xa_be_x64_sib_regs_ok_p(Ig, Bg))))) of
                true -> M;
                false ->
                    Aargs = xa_air_inst_args(A),
                    X = case ((xa_air_v_op_tag(al_car(Aargs)) =:= var) andalso (xa_air_v_op_arg1(al_car(Aargs)) =:= W)) of
                        true -> al_nth(1, Aargs);
                        false -> al_car(Aargs)
                    end,
                    Swap = (not al_truthy(xa_be_x64_sib_regs_ok_p(Bg, Ig))),
                    case (not ((xa_air_v_op_tag(X) =:= var) orelse
                        ((xa_air_v_op_tag(X) =:= 'imm-i') andalso al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(X)))))) of
                        true -> M;
                        false ->
                            al_put(al_put(al_put(M, ("s:" ++ W), true), ("s:" ++ Nw), true), ("r:" ++ Nw), [
    case al_truthy(Swap) of
        true -> Ig;
        false -> Bg
    end,
    case al_truthy(Swap) of
        true -> Bg;
        false -> Ig
    end,
    X,
    xa_be_x64_rmw_op(A, W)
])
                    end
            end
    end.

%% Scans instructions i..n-1 of one block for fusible read-modify-write triples.
% local
xa_be_x64_rmw_insts(Insts, I, N, Ctx, M) ->
    case (I >= N) of
        true -> M;
        false -> xa_be_x64_rmw_insts(Insts, al_wrap((I + 1)), N, Ctx, xa_be_x64_rmw_at(Insts, I, N, Ctx, M))
    end.

%% Scans blocks i..n-1.
% local
xa_be_x64_rmw_blks(Blks, I, N, Ctx, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Insts = xa_air_blk_insts(xa_air_v_blk_at(Blks, I)),
            xa_be_x64_rmw_blks(
                Blks,
                al_wrap((I + 1)),
                N,
                Ctx,
                xa_be_x64_rmw_insts(Insts, 0, xa_air_v_ninsts(Insts), Ctx, M)
            )
    end.

%% Map of the fused read-modify-write triples of a function (keys "s:<load or combine dst>" are skipped,
%% "r:<combine dst>" gives the store's `(base-gpr idx-gpr x-operand alu-op)`), or nil when there is none.
xa_be_x64_rmw_map(AirFn, Ctx) ->
    Blks = xa_air_fn_blocks(AirFn),
    M = xa_be_x64_rmw_blks(Blks, 0, xa_air_v_nblks(Blks), Ctx, #{}),
    case (al_len(M) =:= 0) of
        true -> nil;
        false -> M
    end.

%% True for the ALU opcodes a read-modify-write (190) may name.
xa_be_x64_rmw_alu_p(Op) ->
    (is_number(Op) andalso (not is_float(Op)) andalso (Op >= 23) andalso (Op =< 27)).

%% The fusion entry of AIR instruction ins (ctx slot 15): 'skip for a fused load or combine, the store's entry for a
%% fused store, else nil.
xa_be_x64_rmw_entry(Ctx, Ins) ->
    M = case (al_len(Ctx) > 15) of
        true -> al_at(Ctx, 15);
        false -> nil
    end,
    case (M =:= nil orelse M =:= []) of
        true -> nil;
        false ->
            Ds = xa_air_inst_dsts(Ins),
            case ((is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                maps:is_key(("s:" ++ xa_air_v_dst_name(al_car(Ds))), M)) of
                true -> skip;
                false -> case ((Ds =:= nil orelse Ds =:= []) andalso
                    (al_str(xa_air_inst_op(Ins)) =:= "l.store") andalso
                    al_pairp(al_cdr(al_cdr(al_cdr(xa_air_inst_args(Ins))))) andalso
                    (xa_air_v_op_tag(al_nth(3, xa_air_inst_args(Ins))) =:= var)) of
                    true -> maps:get(("r:" ++ xa_air_v_op_arg1(al_nth(3, xa_air_inst_args(Ins)))), M, nil);
                    false -> nil
                end
            end
    end.

%% True when one of instructions i..j-1 (below n) belongs to a fused read-modify-write triple, so no lookahead
%% fusion may consume it (its load or combine is skipped and its store reads the operands' registers).
xa_be_x64_rmw_near_p(Ctx, Insts, I, J, N) ->
    case ((I >= J) orelse (I >= N) orelse (not (al_len(Ctx) > 15)) orelse al_null(al_at(Ctx, 15))) of
        true -> nil;
        false -> case (not al_null(xa_be_x64_rmw_entry(Ctx, xa_air_v_inst_at(Insts, I)))) of
            true -> true;
            false -> xa_be_x64_rmw_near_p(Ctx, Insts, al_wrap((I + 1)), J, N)
        end
    end.

%% Emits a fused store `(190 b i x 0 op)`, loading an immediate or spilled combine operand into r11 first.
xa_be_x64_emit_rmw(E, Ctx, St) ->
    X = al_nth(2, E),
    Xg = xa_be_x64_rmw_gpr(X, Ctx),
    case (Xg >= 0) of
        true -> xa_be_x64_emit([190, al_nth(0, E), al_nth(1, E), Xg, 0, al_nth(3, E)], St);
        false ->
            _Th1 = St,
            _Th2 = xa_be_x64_load_op_gpr(X, 11, al_at(Ctx, 2), al_at(Ctx, 3), al_at(Ctx, 4), nil, al_at(Ctx, 1), _Th1),
            xa_be_x64_emit([190, al_nth(0, E), al_nth(1, E), 11, 0, al_nth(3, E)], _Th2)
    end.

%% Map each block id to the ids of its distinct CFG predecessors (terminator and `h.catch.enter` successors).
% !unique: Acc: !map, -> !map
% -spec xa_be_x64_pred_sets(any(), any(), any(), any(), map()) -> map().
xa_be_x64_pred_sets(Blks, B, Nb, Bmap, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            xa_be_x64_pred_sets(
                Blks,
                al_wrap((B + 1)),
                Nb,
                Bmap,
                xa_be_x64_pred_add(B, xa_air_opt_blk_succs(xa_air_v_blk_at(Blks, B), Bmap), Acc)
            )
    end.

%% Record block `b` as a predecessor of every successor id in `ss`.
% !unique: Acc: !map, -> !map
% -spec xa_be_x64_pred_add(any(), any(), map()) -> map().
xa_be_x64_pred_add(B, Ss, Acc) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> Acc;
        false ->
            xa_be_x64_pred_add(
                B,
                al_cdr(Ss),
                al_put(Acc, al_car(Ss), al_cons(B, maps:get(al_car(Ss), Acc, nil)))
            )
    end.

%% Layout align map with fallthrough-only blocks marked `'ft`; skipped when no non-entry block is a loop header.
xa_be_x64_ft_align_m(Ord, Blks, Bmap, AlignM) ->
    Nb = xa_air_v_nblks(Blks),
    case ((Nb =< 1) orelse (not al_truthy(xa_be_x64_blks_has_lh_p(Blks, 1, Nb)))) of
        true -> AlignM;
        false -> xa_be_x64_ft_align_loop(Ord, nil, xa_be_x64_pred_sets(Blks, 0, Nb, Bmap, #{}), AlignM)
    end.

%% Walk the layout order `ord` (previous block id `prev`) marking fallthrough-only blocks with no align record.
xa_be_x64_ft_align_loop(Ord, Prev, Pc, AlignM) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> AlignM;
        false ->
            Bid = al_car(Ord),
            Ps = case maps:is_key(Bid, Pc) of
                true -> maps:get(Bid, Pc, nil);
                false -> nil
            end,
            Ft = ((not (Prev =:= nil orelse Prev =:= [])) andalso
                (is_list(Ps) andalso Ps =/= []) andalso
                al_null(al_cdr(Ps)) andalso
                (al_car(Ps) =:= Prev) andalso
                ((AlignM =:= nil orelse AlignM =:= []) orelse (not maps:is_key(Bid, AlignM)))),
            xa_be_x64_ft_align_loop(
                al_cdr(Ord),
                Bid,
                Pc,
                case al_truthy(Ft) of
                    true ->
                        al_put(case (AlignM =:= nil orelse AlignM =:= []) of
                    true -> #{};
                    false -> AlignM
                end, Bid, ft);
                    false -> AlignM
                end
            )
    end.

%% Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list with optional
%% `sv-m` and `td`, finishing with stack-guard sinking onto the function's frame pushes.
xa_be_x64_emit_fn_body_sv_td(AirLFn, RaRes, LocMap, Vmap, Fr, FnLblMap, DataMap, FnLbl, EntryAliases, NoguardP, BlkLblMap, Bmap, UseCntM, BjoinM, EmitOrd, Target, CloSelfVids, Cmod1, SvM, Td) ->
    Blks = xa_air_fn_blocks(AirLFn),
    FscanFl = case (al_len(Fr) > 26) of
        true -> al_at(Fr, 26);
        false -> nil
    end,
    HasSw = case (FscanFl =:= nil orelse FscanFl =:= []) of
        true -> al_car(xa_be_x64_fn_has_jtbl_or_fp_p(Blks, 0, xa_air_v_nblks(Blks), nil, nil));
        false -> (not ((FscanFl band 8) =:= 0))
    end,
    HasFpGet = case (FscanFl =:= nil orelse FscanFl =:= []) of
        true -> al_cdr(xa_be_x64_fn_has_jtbl_or_fp_p(Blks, 0, xa_air_v_nblks(Blks), nil, nil));
        false -> (not ((FscanFl band 4) =:= 0))
    end,
    JblRes = case al_truthy(HasSw) of
        true ->
            xa_be_x64_alloc_jtbl_blk_lbls(
                AirLFn,
                EmitOrd,
                Bmap,
                BjoinM,
                al_vec([
                    FnLblMap,
                    DataMap,
                    LocMap,
                    Vmap,
                    Fr,
                    RaRes,
                    BlkLblMap,
                    Bmap,
                    UseCntM,
                    BjoinM,
                    nil,
                    nil,
                    nil,
                    Td
                ]),
                Cmod1
            );
        false -> al_cons(nil, Cmod1)
    end,
    JtblBlkM = al_car(JblRes),
    Cmod2 = al_cdr(JblRes),
    Layout = xa_air_opt_loop_layout(EmitOrd, Blks, Bmap, nil, nil),
    Ctx0 = al_vec([
        FnLblMap,
        DataMap,
        LocMap,
        Vmap,
        Fr,
        RaRes,
        BlkLblMap,
        Bmap,
        UseCntM,
        BjoinM,
        xa_be_x64_ft_align_m(al_car(Layout), Blks, Bmap, al_cdr(Layout)),
        xa_be_x64_save_plan_map(xa_air_ra_res_save_plan(RaRes), #{}),
        JtblBlkM,
        Td,
        xa_be_x64_nz_ctz_map(AirLFn),
        nil
    ]),
    Ctx = vec_set(Ctx0, 15, xa_be_x64_rmw_map(AirLFn, Ctx0)),
    St0 = [nil, nil, xa_dws_x64_reset(Cmod2)],
    St1 = xa_be_x64_emit_prologue_opts(FnLbl, EntryAliases, NoguardP, Fr, St0),
    St2 = xa_be_x64_emit_entry_params(AirLFn, RaRes, LocMap, Vmap, Fr, Target, CloSelfVids, St1),
    St3 = xa_be_x64_lower_blks_loop(al_car(Layout), AirLFn, Ctx, St2),
    DbgM = xa_dws_x64_map(St3),
    ColdIr = lists:reverse(al_nth(1, St3)),
    IrRaw = xa_rev_prepend(al_nth(0, St3), ColdIr),
    ColdFirst = case (ColdIr =:= nil orelse ColdIr =:= []) of
        true -> nil;
        false -> al_car(ColdIr)
    end,
    ColdSet0 = xa_be_x64_cold_lbl_set(al_car(Layout), Blks, BjoinM, BlkLblMap, nil),
    GcdColdM = case ((is_list(ColdFirst) andalso ColdFirst =/= []) andalso (al_car(ColdFirst) =:= 0)) of
        true ->
            al_put(case (ColdSet0 =:= nil orelse ColdSet0 =:= []) of
    true -> #{};
    false -> ColdSet0
end, al_nth(1, ColdFirst), true);
        false -> ColdSet0
    end,
    CallArM = case ((case (FscanFl =:= nil orelse FscanFl =:= []) of
        true -> 17;
        false -> FscanFl
    end band 17) =:= 0) of
        true -> nil;
        false -> xa_be_x64_collect_fn_arities(Blks, 0, xa_air_v_nblks(Blks), FnLblMap, #{})
    end,
    IsrP = xa_air_v_has_attr_p(xa_air_fn_attrs(AirLFn), "isr"),
    MvRetP = (xa_be_x64_ret_gpr_count(xa_air_fn_rets(AirLFn), 0) >= 2),
    IrPeep = case al_truthy(IsrP) of
        true -> IrRaw;
        false ->
            xa_be_x64_peephole_sv_ex(
                IrRaw,
                Fr,
                HasSw,
                HasFpGet,
                Cmod1,
                al_nth(2, St3),
                ColdFirst,
                CallArM,
                SvM,
                MvRetP
            )
    end,
    IrRcs = case al_truthy(IsrP) of
        true -> IrPeep;
        false -> xa_be_x64_remap_callee_saved_ex(IrPeep, Fr, CloSelfVids, HasFpGet, CallArM, MvRetP)
    end,
    IrGcd = case al_truthy(IsrP) of
        true -> xa_be_x64_trim_frame(IrRcs, Fr);
        false -> xa_be_x64_gcd(xa_be_x64_trim_frame(IrRcs, Fr), Fr, Cmod1, al_nth(2, St3), GcdColdM)
    end,
    CcwRes = case al_truthy(IsrP) of
        true -> al_cons(IrGcd, al_nth(2, St3));
        false ->
            xa_be_x64_cold_call_wrap(
                IrGcd,
                AirLFn,
                Fr,
                GcdColdM,
                CloSelfVids,
                HasSw,
                HasFpGet,
                CallArM,
                al_nth(2, St3)
            )
    end,
    SwRes = case al_truthy(IsrP) of
        true -> CcwRes;
        false -> xa_be_x64_shrink_wrap_ex(al_car(CcwRes), AirLFn, Fr, FnLbl, NoguardP, SvM, UseCntM, al_cdr(CcwRes))
    end,
    FxRes = xa_be_x64_fix_ext_jcc(al_car(SwRes), Fr, al_cdr(SwRes), (not (IrRcs =:= IrPeep))),
    IrDead = xa_be_x64_drop_dead_blks(al_car(FxRes), nil),
    IrClean = case al_truthy(IsrP) of
        true -> IrDead;
        false -> xa_be_x64_compact_raw_frame(IrDead, AirLFn, Fr, NoguardP, HasFpGet)
    end,
    xa_dws_x64_finish_fn(
        xa_be_x64_guard_sink(IrClean, al_cdr(FxRes)),
        DbgM,
        FnLbl,
        AirLFn,
        LocMap,
        Vmap,
        Fr,
        (not (IrRcs =:= IrPeep)),
        (not (IrClean =:= IrDead)),
        al_cdr(FxRes)
    ).

%% Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list with optional `sv-m`.
xa_be_x64_emit_fn_body_sv(AirLFn, RaRes, LocMap, Vmap, Fr, FnLblMap, DataMap, FnLbl, EntryAliases, NoguardP, BlkLblMap, Bmap, UseCntM, BjoinM, EmitOrd, Target, CloSelfVids, Cmod1, SvM) ->
    xa_be_x64_emit_fn_body_sv_td(
        AirLFn,
        RaRes,
        LocMap,
        Vmap,
        Fr,
        FnLblMap,
        DataMap,
        FnLbl,
        EntryAliases,
        NoguardP,
        BlkLblMap,
        Bmap,
        UseCntM,
        BjoinM,
        EmitOrd,
        Target,
        CloSelfVids,
        Cmod1,
        SvM,
        nil
    ).

%% Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list.
xa_be_x64_emit_fn_body_ex(AirLFn, RaRes, LocMap, Vmap, Fr, FnLblMap, DataMap, FnLbl, EntryAliases, NoguardP, BlkLblMap, Bmap, UseCntM, BjoinM, EmitOrd, Target, CloSelfVids, Cmod1) ->
    xa_be_x64_emit_fn_body_sv(
        AirLFn,
        RaRes,
        LocMap,
        Vmap,
        Fr,
        FnLblMap,
        DataMap,
        FnLbl,
        EntryAliases,
        NoguardP,
        BlkLblMap,
        Bmap,
        UseCntM,
        BjoinM,
        EmitOrd,
        Target,
        CloSelfVids,
        Cmod1,
        nil
    ).

%% Split a counted frame's IR at the end of its prologue: entry labels, optional stack guard, push rbp,
%% mov rbp, rsp, push-i N-TOT, the saved-root pushes ROOTS, exactly N-TOT - |ROOTS| nil pushes, then an optional
%% sub rsp. Returns (reversed-prefix-with-push-i-of-|ROOTS| raw-sub rest), or nil for any other shape.
xa_be_x64_gcd_split(Xs, NTot, Roots, K, Phase, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Xs),
            case Phase of
                0 -> case (al_car(Ins) =:= 0) of
                    true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, Roots, K, 0, al_cons(Ins, Acc));
                    false -> case (Ins =:= [70, 11, 504]) of
                        true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, Roots, K, 0, al_cons(Ins, Acc));
                        false -> case (Ins =:= [22, 4, 11]) of
                            true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, Roots, K, 0, al_cons(Ins, Acc));
                            false -> case (Ins =:= [5, "be", "rt_sb_stack_err"]) of
                                true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, Roots, K, 0, al_cons(Ins, Acc));
                                false -> case (Ins =:= [18, 5]) of
                                    true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, Roots, K, 1, al_cons(Ins, Acc));
                                    false -> nil
                                end
                            end
                        end
                    end
                end;
                1 -> case (Ins =:= [1, 5, 4]) of
                    true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, Roots, K, 2, al_cons(Ins, Acc));
                    false -> nil
                end;
                2 -> case (Ins =:= [20, NTot]) of
                    true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, Roots, K, 3, al_cons([20, K], Acc));
                    false -> nil
                end;
                3 -> case (not (Roots =:= nil orelse Roots =:= [])) of
                    true -> case (Ins =:= [18, xa_be_x64_gpr_id(al_car(Roots))]) of
                        true -> xa_be_x64_gcd_split(al_cdr(Xs), NTot, al_cdr(Roots), K, 3, al_cons(Ins, Acc));
                        false -> nil
                    end;
                    false -> xa_be_x64_gcd_skip_nils(Xs, al_wrap((NTot - K)), Acc)
                end;
                _ -> nil
            end
    end.

%% Drop exactly n nil pushes (push-i 7) and an optional following sub rsp (see xa-be-x64-gcd-split).
xa_be_x64_gcd_skip_nils(Xs, N, Acc) ->
    case (N > 0) of
        true -> case ((not (Xs =:= nil orelse Xs =:= [])) andalso (al_car(Xs) =:= [20, 7])) of
            true -> xa_be_x64_gcd_skip_nils(al_cdr(Xs), al_wrap((N - 1)), Acc);
            false -> nil
        end;
        false -> case ((not (Xs =:= nil orelse Xs =:= [])) andalso
            (al_car(al_car(Xs)) =:= 12) andalso
            (al_nth(1, al_car(Xs)) =:= 4) andalso
            is_number(al_nth(2, al_car(Xs)))) of
            true -> [Acc, al_nth(2, al_car(Xs)), al_cdr(Xs)];
            false -> [Acc, 0, Xs]
        end
    end.

%% True when `lbl` is a machine-checked fatal runtime trap emitted by `xa-be-x64-emit-trap-call*` or fuel tick
%% that never returns to the instruction after `call` (so the trailing `pause` is an unreachable exit for `xa-gcd-run`).
xa_be_x64_gcd_noreturn_lbl_p(Lbl) ->
    (is_list(Lbl) andalso
        (((al_len(Lbl) > 7) andalso (al_sub(Lbl, 0, 7) =:= "rt_err_")) orelse
            (Lbl =:= "rt_prim_oob") orelse
            (Lbl =:= "rt_prim_oob_val") orelse
            (Lbl =:= "rt_div_zero") orelse
            (Lbl =:= "rt_sb_cap_err") orelse
            (Lbl =:= "rt_sb_stack_err") orelse
            (Lbl =:= "rt_sandbox_fuel_err") orelse
            (Lbl =:= "rt_gc_oom") orelse
            (Lbl =:= "rt_fatal_str") orelse
            (Lbl =:= "rt_b_error"))).

%% Produce a 1-to-1 same-index shadow instruction list for `xa-gcd-run` where any `(75)` (`pause`) immediately after
%% a fatal trap call becomes `(46 0)` (an unreachable exit event in `xa-gcd-fwd`), preventing GC-slot liveness from
%% bleeding backward from unrelated cold blocks through `pause` to function entry.
xa_be_x64_gcd_mark_traps(Xs, PrevTrapP, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Xs),
            Op = al_car(Ins),
            case (al_truthy(PrevTrapP) andalso (Op =:= 75)) of
                true -> xa_be_x64_gcd_mark_traps(al_cdr(Xs), nil, al_cons([46, 0], Acc));
                false ->
                    xa_be_x64_gcd_mark_traps(
                        al_cdr(Xs),
                        case (Op =:= 9) of true -> xa_be_x64_gcd_noreturn_lbl_p(al_nth(1, Ins)); false -> nil end,
                        al_cons(Ins, Acc)
                    )
            end
    end.

%% True when any planned dynamic GC count store falls inside hot code (`idx < cold-idx`).
xa_be_x64_gcd_has_hot_plan_p(Plan, ColdIdx) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Plan)) < ColdIdx) of
            true -> true;
            false -> xa_be_x64_gcd_has_hot_plan_p(al_cdr(Plan), ColdIdx)
        end
    end.

%% Split the hot prefix `0 .. cold-idx - 1` into basic blocks `(vec bid max-plan succs ft-p has-ind)`
%% and `lbl -> bid` map, recording the largest planned GC count store inside each hot block.
xa_be_x64_gcd_hot_blks(Xs, I, ColdIdx, Plan, Bid, CurMp, CurSucc, CurInd, HasIns, LblM, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (I >= ColdIdx)) of
        true -> Acc1 = case al_truthy(HasIns) of
            true -> al_cons(al_vec([Bid, CurMp, CurSucc, nil, CurInd]), Acc);
            false -> Acc
        end,
        al_cons(xa_air_list_to_vec(lists:reverse(Acc1)), LblM);
        false -> Ins = al_car(Xs),
        Op = al_car(Ins),
        PHit = ((is_list(Plan) andalso Plan =/= []) andalso (al_car(al_car(Plan)) =:= I)),
        Mp1 = case al_truthy(PHit) of
            true -> xa_be_x64_max2(CurMp, al_nth(2, al_car(Plan)));
            false -> CurMp
        end,
        Plan1 = case al_truthy(PHit) of
            true -> al_cdr(Plan);
            false -> Plan
        end,
        case (Op =:= 0) of
            true -> case (not al_truthy(HasIns)) of
                true ->
                    xa_be_x64_gcd_hot_blks(
                        al_cdr(Xs),
                        al_wrap((I + 1)),
                        ColdIdx,
                        Plan1,
                        Bid,
                        Mp1,
                        CurSucc,
                        CurInd,
                        nil,
                        al_put(LblM, al_nth(1, Ins), Bid),
                        Acc
                    );
                false ->
                    Nbid = al_wrap((Bid + 1)),
                    xa_be_x64_gcd_hot_blks(
                        al_cdr(Xs),
                        al_wrap((I + 1)),
                        ColdIdx,
                        Plan1,
                        Nbid,
                        0,
                        nil,
                        nil,
                        nil,
                        al_put(LblM, al_nth(1, Ins), Nbid),
                        al_cons(al_vec([Bid, CurMp, CurSucc, true, CurInd]), Acc)
                    )
            end;
            false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                true -> xa_be_x64_gcd_hot_blks(
                    al_cdr(Xs),
                    al_wrap((I + 1)),
                    ColdIdx,
                    Plan1,
                    Bid,
                    Mp1,
                    al_cons(al_nth(2, Ins), CurSucc),
                    CurInd,
                    true,
                    LblM,
                    Acc
                );
                false -> case ((Op =:= 7) orelse (Op =:= 8)) of
                    true -> xa_be_x64_gcd_hot_blks(
                        al_cdr(Xs),
                        al_wrap((I + 1)),
                        ColdIdx,
                        Plan1,
                        al_wrap((Bid + 1)),
                        0,
                        nil,
                        nil,
                        nil,
                        LblM,
                        al_cons(al_vec([Bid, Mp1, al_cons(al_nth(1, Ins), CurSucc), nil, CurInd]), Acc)
                    );
                    false -> case ((Op =:= 21) orelse (Op =:= 46)) of
                        true -> xa_be_x64_gcd_hot_blks(
                            al_cdr(Xs),
                            al_wrap((I + 1)),
                            ColdIdx,
                            Plan1,
                            al_wrap((Bid + 1)),
                            0,
                            nil,
                            nil,
                            nil,
                            LblM,
                            al_cons(al_vec([Bid, Mp1, CurSucc, nil, CurInd]), Acc)
                        );
                        false -> case (Op =:= 60) of
                            true -> xa_be_x64_gcd_hot_blks(
                                al_cdr(Xs),
                                al_wrap((I + 1)),
                                ColdIdx,
                                Plan1,
                                al_wrap((Bid + 1)),
                                0,
                                nil,
                                nil,
                                nil,
                                LblM,
                                al_cons(al_vec([Bid, Mp1, CurSucc, nil, true]), Acc)
                            );
                            false -> xa_be_x64_gcd_hot_blks(
                                al_cdr(Xs),
                                al_wrap((I + 1)),
                                ColdIdx,
                                Plan1,
                                Bid,
                                Mp1,
                                CurSucc,
                                CurInd,
                                true,
                                LblM,
                                Acc
                            )
                        end
                    end
                end
            end
        end
    end.

%% Return true if any label in `succs` resolves in `lbl-m` to a hot block id `<= bid` (a hot back-edge).
xa_be_x64_gcd_has_back_p(Succs, Bid, LblM) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Tbid = maps:get(al_car(Succs), LblM, nil),
            ((not (Tbid =:= nil orelse Tbid =:= [])) andalso (Tbid =< Bid))
        end) of
            true -> true;
            false -> xa_be_x64_gcd_has_back_p(al_cdr(Succs), Bid, LblM)
        end
    end.

%% Seed `in-loop` with every hot block containing a direct hot back-edge (`tbid <= bid`).
xa_be_x64_gcd_seed_back(Blks, I, Nb, LblM, M) ->
    case (I >= Nb) of
        true -> M;
        false ->
            B = al_at(Blks, I),
            xa_be_x64_gcd_seed_back(
                Blks,
                al_wrap((I + 1)),
                Nb,
                LblM,
                case al_truthy(xa_be_x64_gcd_has_back_p(al_at(B, 2), I, LblM)) of
                    true -> al_put(M, I, true);
                    false -> M
                end
            )
    end.

%% Return true if any label in `succs` targets a block marked in `in-loop`.
xa_be_x64_gcd_succ_in_loop_p(Succs, LblM, InLoop) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Tbid = maps:get(al_car(Succs), LblM, nil),
            ((not (Tbid =:= nil orelse Tbid =:= [])) andalso maps:is_key(Tbid, InLoop))
        end) of
            true -> true;
            false -> xa_be_x64_gcd_succ_in_loop_p(al_cdr(Succs), LblM, InLoop)
        end
    end.

%% One backward sweep marking every hot block that can reach a hot back-edge (excluding indirect jump-table
%% dispatch targets whose arms exit without looping).
xa_be_x64_gcd_loop_sweep(Blks, I, Nb, LblM, InLoop, Chg) ->
    case (I < 0) of
        true -> al_cons(InLoop, Chg);
        false -> case maps:is_key(I, InLoop) of
            true -> xa_be_x64_gcd_loop_sweep(Blks, al_wrap((I - 1)), Nb, LblM, InLoop, Chg);
            false -> B = al_at(Blks, I),
            Reach = case case al_truthy(al_at(B, 3)) of
                true ->
                    ((al_wrap((I + 1)) < Nb) andalso maps:is_key(al_wrap((I + 1)), InLoop));
                false -> nil
            end of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_be_x64_gcd_succ_in_loop_p(al_at(B, 2), LblM, InLoop)
            end,
            case al_truthy(Reach) of
                true -> xa_be_x64_gcd_loop_sweep(Blks, al_wrap((I - 1)), Nb, LblM, al_put(InLoop, I, true), true);
                false -> xa_be_x64_gcd_loop_sweep(Blks, al_wrap((I - 1)), Nb, LblM, InLoop, Chg)
            end
        end
    end.

%% Iterate backward hot-loop reachability to a fixed point (capped at 24 sweeps; returns nil on non-convergence).
xa_be_x64_gcd_loop_fix(Blks, Nb, LblM, InLoop, Iter) ->
    case (Iter >= 24) of
        true -> nil;
        false ->
            R = xa_be_x64_gcd_loop_sweep(Blks, al_wrap((Nb - 1)), Nb, LblM, InLoop, nil),
            case al_truthy(al_cdr(R)) of
                true -> xa_be_x64_gcd_loop_fix(Blks, Nb, LblM, al_car(R), al_wrap((Iter + 1)));
                false -> al_car(R)
            end
    end.

%% Raise floor `fl` to cover every planned GC count store that sits in a block reaching a hot loop back-edge.
xa_be_x64_gcd_max_loop_plan(Blks, I, Nb, InLoop, Fl) ->
    case (I >= Nb) of
        true -> Fl;
        false ->
            B = al_at(Blks, I),
            Mp = al_at(B, 1),
            xa_be_x64_gcd_max_loop_plan(
                Blks,
                al_wrap((I + 1)),
                Nb,
                InLoop,
                case ((Mp > Fl) andalso maps:is_key(I, InLoop)) of
                    true -> Mp;
                    false -> Fl
                end
            )
    end.

%% Compute a loop-safe prologue GC count floor so hot loops never execute per-iteration `[rbp-8]` count stores.
xa_be_x64_gcd_safe_floor(BodyGcd, ColdIdx, Plan, Fl, NTot) ->
    case (not al_truthy(xa_be_x64_gcd_has_hot_plan_p(Plan, ColdIdx))) of
        true -> Fl;
        false ->
            Hb = xa_be_x64_gcd_hot_blks(BodyGcd, 0, ColdIdx, Plan, 0, 0, nil, nil, nil, #{}, nil),
            Blks = al_car(Hb),
            LblM = al_cdr(Hb),
            Nb = al_len(Blks),
            Seed = xa_be_x64_gcd_seed_back(Blks, 0, Nb, LblM, #{}),
            case (al_len(Seed) =:= 0) of
                true -> Fl;
                false ->
                    InLoop = xa_be_x64_gcd_loop_fix(Blks, Nb, LblM, Seed, 0),
                    case (InLoop =:= nil orelse InLoop =:= []) of
                        true -> NTot;
                        false -> xa_be_x64_gcd_max_loop_plan(Blks, 0, Nb, InLoop, Fl)
                    end
            end
    end.

%% Filter a dynamic GC count plan for a raised prologue floor `fl2`, dropping entries already covered by `fl2`
%% and clearing fill bits for slots `< fl2` already nil-filled in the prologue.
xa_be_x64_gcd_filter_plan(Plan, Fl2, ClearM, Acc) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Plan),
            Cnt = al_nth(2, P),
            case (Cnt =< Fl2) of
                true -> xa_be_x64_gcd_filter_plan(al_cdr(Plan), Fl2, ClearM, Acc);
                false ->
                    xa_be_x64_gcd_filter_plan(
                        al_cdr(Plan),
                        Fl2,
                        ClearM,
                        al_cons([al_nth(0, P), (al_nth(1, P) band ClearM), Cnt], Acc)
                    )
            end
    end.

%% Running GC slot counts for a counted -O2 frame (see xa-gcd-run): the prologue pushes the saved-root count instead
%% of n-tot and reserves the remaining GC slots without nil-filling them; count stores and nil fills precede the
%% safepoints that need them. Returns IR unchanged when the prologue has another shape or the pass declines.
xa_be_x64_gcd(Ir, Fr, CmodIn, CmodOut, ColdFirst) ->
    case ((not al_truthy(xa_be_x64_fr_counted_p(Fr))) orelse
        al_truthy(xa_be_x64_fr_frameless_p(Fr)) orelse
        (not al_truthy(xa_cmod_o2_p(CmodOut)))) of
        true -> Ir;
        false ->
            NTot = xa_be_x64_fr_n_tot(Fr),
            Roots = xa_be_x64_fr_saved_roots(Fr),
            K = xa_list_len(Roots),
            Sp = case (K < NTot) of
                true -> xa_be_x64_gcd_split(Ir, NTot, Roots, K, 0, nil);
                false -> nil
            end,
            BodyGcd = case (Sp =:= nil orelse Sp =:= []) of
                true -> nil;
                false -> xa_be_x64_gcd_mark_traps(al_nth(2, Sp), nil, nil)
            end,
            ColdIdx = case (Sp =:= nil orelse Sp =:= []) of
                true -> 1073741824;
                false -> xa_be_x64_gcd_cold_idx(al_nth(2, Sp), ColdFirst, 0)
            end,
            Dyn = case (Sp =:= nil orelse Sp =:= []) of
                true -> nil;
                false -> xa_gcd_run_ex([BodyGcd], NTot, K, xa_cmod_xcmdata(CmodOut), xa_cmod_xcmdata(CmodIn), #{}, ColdIdx)
            end,
            case (Dyn =:= nil orelse Dyn =:= []) of
                true -> Ir;
                false ->
                    Fl0 = al_nth(2, Dyn),
                    Plan0 = al_nth(1, Dyn),
                    Ekill = al_nth(3, Dyn),
                    Fl = xa_be_x64_gcd_safe_floor(BodyGcd, ColdIdx, Plan0, Fl0, NTot),
                    Init0 = al_car(Dyn),
                    Initm = case (Fl =:= Fl0) of
                        true -> Init0;
                        false -> (((xa_gcd_lowmask(Fl) band (Ekill bxor -1)) bor Init0) band (xa_gcd_lowmask(K) bxor -1))
                    end,
                    Fullm = (xa_gcd_lowmask(NTot) band (xa_gcd_lowmask(K) bxor -1)),
                    case ((Fl >= NTot) andalso (Initm =:= Fullm)) of
                        true -> Ir;
                        false ->
                            Plan = case (Fl >= NTot) of
                                true -> nil;
                                false -> case (Fl =:= Fl0) of
                                    true -> Plan0;
                                    false -> xa_be_x64_gcd_filter_plan(Plan0, Fl, (xa_gcd_lowmask(Fl) bxor -1), nil)
                                end
                            end,
                            Sub = al_wrap((al_wrap((8 * al_wrap((NTot - K)))) + al_nth(1, Sp))),
                            Pre = xa_be_x64_gcd_set_count(al_nth(0, Sp), K, Fl, nil),
                            Acc = case (Sub > 0) of
                                true -> al_cons([12, 4, Sub], Pre);
                                false -> Pre
                            end,
                            lists:reverse(xa_gcd_rewrite(al_nth(2, Sp), nil, 0, Plan, xa_gcd_emit_fills(Initm, 0, Acc)))
                    end
            end
    end.

%% Index in XS of the first label instruction matching COLD-SPEC (a single `(0 lbl)` instruction or a map of cold
%% label names -> t) that starts the out-of-line cold code, or a huge index when absent.
xa_be_x64_gcd_cold_idx(Xs, ColdSpec, I) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (ColdSpec =:= nil orelse ColdSpec =:= [])) of
        true -> 1073741824;
        false -> case (is_list(ColdSpec) andalso ColdSpec =/= []) of
            true -> case (not (al_car(ColdSpec) =:= 0)) of
                true -> 1073741824;
                false -> case ((al_car(al_car(Xs)) =:= 0) andalso (al_car(Xs) =:= ColdSpec)) of
                    true -> I;
                    false -> xa_be_x64_gcd_cold_idx(al_cdr(Xs), ColdSpec, al_wrap((I + 1)))
                end
            end;
            false -> case (al_len(ColdSpec) =:= 0) of
                true -> 1073741824;
                false -> case ((al_car(al_car(Xs)) =:= 0) andalso maps:is_key(al_nth(1, al_car(Xs)), ColdSpec)) of
                    true -> I;
                    false -> xa_be_x64_gcd_cold_idx(al_cdr(Xs), ColdSpec, al_wrap((I + 1)))
                end
            end
        end
    end.

%% Replace the prologue header push-i of the split prefix (a reversed list holding exactly one (20 k)) by the count
%% xa-gcd-run chose (k in running mode, the largest needed count in static mode).
xa_be_x64_gcd_set_count(Xs, K, C, Acc) ->
    case (K =:= C) of
        true -> Xs;
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> lists:reverse(Acc);
            false -> case (al_car(Xs) =:= [20, K]) of
                true -> xa_rev_prepend(Acc, al_cons([20, C], al_cdr(Xs)));
                false -> xa_be_x64_gcd_set_count(al_cdr(Xs), K, C, al_cons(al_car(Xs), Acc))
            end
        end
    end.

%% Emit a function body via `xa-be-x64-emit-fn-body-ex` with boolean-join jump threading disabled.
xa_be_x64_emit_fn_body(AirLFn, RaRes, LocMap, Vmap, Fr, FnLblMap, DataMap, FnLbl, EntryAliases, NoguardP, BlkLblMap, Bmap, UseCntM, EmitOrd, Target, CloSelfVids, Cmod1) ->
    xa_be_x64_emit_fn_body_ex(
        AirLFn,
        RaRes,
        LocMap,
        Vmap,
        Fr,
        FnLblMap,
        DataMap,
        FnLbl,
        EntryAliases,
        NoguardP,
        BlkLblMap,
        Bmap,
        UseCntM,
        nil,
        EmitOrd,
        Target,
        CloSelfVids,
        Cmod1
    ).

%% Scan one AIR-L function's block terminators for single-value return eligibility, returning `(cons ok-p tail-dep-lbls)`.
xa_be_x64_sv_scan_blks(Blks, I, N, FnLblMap, Deps) ->
    case (I >= N) of
        true -> al_cons(true, Deps);
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Tm = xa_air_blk_term(Blk),
            case (Tm =:= nil orelse Tm =:= []) of
                true -> xa_be_x64_sv_scan_blks(Blks, al_wrap((I + 1)), N, FnLblMap, Deps);
                false ->
                    Top0 = xa_air_term_op(Tm),
                    Top = case is_list(Top0) of
                        true -> Top0;
                        false -> case is_atom(Top0) of
                            true -> al_str(Top0);
                            false -> al_str(Top0)
                        end
                    end,
                    Targs = xa_air_term_args(Tm),
                    case (Top =:= "ret") of
                        true -> case (xa_list_len(Targs) > 1) of
                            true -> [nil];
                            false -> xa_be_x64_sv_scan_blks(Blks, al_wrap((I + 1)), N, FnLblMap, Deps)
                        end;
                        false -> case ((Top =:= "tailcall") orelse (Top =:= "tailcall.u")) of
                            true -> Flbl = xa_be_x64_fn_lbl(xa_air_v_callee_name(Targs), FnLblMap),
                            xa_be_x64_sv_scan_blks(Blks, al_wrap((I + 1)), N, FnLblMap, al_cons(Flbl, Deps));
                            false -> case (Top =:= "tailcall.rt") of
                                true -> Rnm = xa_air_v_callee_name(Targs),
                                case al_truthy(xa_be_x64_peep_rt_sv_p(Rnm)) of
                                    true -> xa_be_x64_sv_scan_blks(Blks, al_wrap((I + 1)), N, FnLblMap, Deps);
                                    false -> [nil]
                                end;
                                false -> case ((Top =:= "tailcall.clo") orelse (Top =:= "h.catch-ret")) of
                                    true -> [nil];
                                    false -> xa_be_x64_sv_scan_blks(Blks, al_wrap((I + 1)), N, FnLblMap, Deps)
                                end
                            end
                        end
                    end
            end
    end.

%% Initial optimistic scan over `funcs`, returning `(cons sv-map dep-alist)` for greatest-fixpoint single-value pruning.
xa_be_x64_sv_init_loop(Funcs, FnLblMap, SvM, Deps) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> al_cons(SvM, Deps);
        false ->
            Fn = al_car(Funcs),
            Blks = xa_air_fn_blocks(Fn),
            Flbl = xa_be_x64_fn_lbl(xa_air_fn_name(Fn), FnLblMap),
            Sr = case al_truthy(xa_air_fn_no_sv_clear_p(Fn)) of
                true -> [nil];
                false -> xa_be_x64_sv_scan_blks(Blks, 0, xa_air_v_nblks(Blks), FnLblMap, nil)
            end,
            case al_truthy(al_car(Sr)) of
                true ->
                    xa_be_x64_sv_init_loop(
                        al_cdr(Funcs),
                        FnLblMap,
                        al_put(SvM, Flbl, true),
                        case al_null(al_cdr(Sr)) of
                            true -> Deps;
                            false -> al_cons(al_cons(Flbl, al_cdr(Sr)), Deps)
                        end
                    );
                false -> xa_be_x64_sv_init_loop(al_cdr(Funcs), FnLblMap, SvM, Deps)
            end
    end.

%% Check whether every tailcall dependency label in `ds` remains present in `sv-m`.
xa_be_x64_sv_deps_ok_p(Ds, SvM) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> true;
        false -> case (not maps:is_key(al_car(Ds), SvM)) of
            true -> nil;
            false -> xa_be_x64_sv_deps_ok_p(al_cdr(Ds), SvM)
        end
    end.

%% One pruning pass of greatest-fixpoint single-value analysis over `deps`, returning `(list sv-m1 next-deps changed-p)`.
xa_be_x64_sv_prune_pass(Deps, SvM, Keep, Chg) ->
    case (Deps =:= nil orelse Deps =:= []) of
        true -> [SvM, Keep, Chg];
        false ->
            Ent = al_car(Deps),
            Flbl = al_car(Ent),
            case (not maps:is_key(Flbl, SvM)) of
                true -> xa_be_x64_sv_prune_pass(al_cdr(Deps), SvM, Keep, Chg);
                false -> case al_truthy(xa_be_x64_sv_deps_ok_p(al_cdr(Ent), SvM)) of
                    true -> xa_be_x64_sv_prune_pass(al_cdr(Deps), SvM, al_cons(Ent, Keep), Chg);
                    false -> xa_be_x64_sv_prune_pass(al_cdr(Deps), maps:remove(Flbl, SvM), Keep, true)
                end
            end
    end.

%% Iterate single-value tailcall pruning to a fixed point.
xa_be_x64_sv_fixpoint(Deps, SvM) ->
    Pr = xa_be_x64_sv_prune_pass(Deps, SvM, nil, nil),
    case al_truthy(al_nth(2, Pr)) of
        true -> xa_be_x64_sv_fixpoint(al_nth(1, Pr), al_nth(0, Pr));
        false -> al_nth(0, Pr)
    end.

%% Compute the exact set of module function labels guaranteed to return with `gs:[224] == 0`.
xa_be_x64_compute_sv_lbls(Funcs, FnLblMap) ->
    Ir = xa_be_x64_sv_init_loop(Funcs, FnLblMap, #{}, nil),
    case al_null(al_cdr(Ir)) of
        true -> al_car(Ir);
        false -> xa_be_x64_sv_fixpoint(al_cdr(Ir), al_car(Ir))
    end.

%% Classify a call for transitive GC analysis. Only explicit, audited runtime
%% entries qualify; an instruction-level `nogc` hint is not a transitive proof.
% local
xa_be_x64_nogc_call_deps(Op, Args, Attrs, Deps) ->
    Callee = xa_air_v_callee_name(Args),
    case ((Callee =:= nil orelse Callee =:= []) orelse
        al_truthy(xa_air_v_has_attr_p(Attrs, "safepoint"))) of
        true -> nil;
        false -> case al_truthy(xa_air_v_call_op_p(Op)) of
            true -> al_cons(Callee, case (Deps =:= true) of
    true -> nil;
    false -> Deps
end);
            false -> case (al_truthy(xa_be_x64_rt_nogc_p(Callee)) andalso
                (not al_truthy(string_eq_at(Callee, 0, "rt_arena_"))) andalso
                (not ((Op =:= "tailcall.rt") andalso al_truthy(xa_be_x64_rt_variadic_p(Callee))))) of
                true -> Deps;
                false -> nil
            end
        end
    end.

%% Scan one block's instructions. Dependencies are t (none yet), a nonempty
%% list of callees, or nil for a locally unproved function.
% local
xa_be_x64_nogc_inst_deps(Insts, I, N, Deps) ->
    case ((Deps =:= nil orelse Deps =:= []) orelse (I >= N)) of
        true -> Deps;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            D1 = case (al_truthy(xa_air_v_call_op_p(Op)) orelse (Op =:= "call.rt")) of
                true -> xa_be_x64_nogc_call_deps(Op, xa_air_inst_args(Ins), xa_air_inst_attrs(Ins), Deps);
                false -> case ((Op =:= "h.const") orelse (Op =:= "h.refine")) of
                    true -> Deps;
                    false -> case al_truthy(string_eq_at(Op, 0, "v.")) of
                        true -> Deps;
                        false -> case (al_truthy(string_eq_at(Op, 0, "l.")) andalso
                            (not ((Op =:= "l.alloc") orelse
                                (Op =:= "l.alloc.fill") orelse
                                (Op =:= "l.gc.poll") orelse
                                (Op =:= "l.sys") orelse
                                (Op =:= "l.store.wb")))) of
                            true -> Deps;
                            false -> nil
                        end
                    end
                end
            end,
            xa_be_x64_nogc_inst_deps(Insts, al_wrap((I + 1)), N, D1)
    end.

%% Scan every block, including cold overflow paths and tail jumps that leave
%% no MIR safepoint in this frame but can still allocate in the destination.
% local
xa_be_x64_nogc_blk_deps(Blocks, I, N, Deps) ->
    case ((Deps =:= nil orelse Deps =:= []) orelse (I >= N)) of
        true -> Deps;
        false ->
            Blk = xa_air_v_blk_at(Blocks, I),
            Ins = xa_air_blk_insts(Blk),
            Tm = xa_air_blk_term(Blk),
            Op = al_str(xa_air_term_op(Tm)),
            Args = xa_air_term_args(Tm),
            D1 = case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler")) of
                true -> nil;
                false -> case (al_truthy(xa_air_v_call_op_p(Op)) orelse (Op =:= "tailcall.rt")) of
                    true -> xa_be_x64_nogc_call_deps(Op, Args, xa_air_term_attrs(Tm), Deps);
                    false -> case ((Op =:= "ret") orelse
                        (Op =:= "jump") orelse
                        (Op =:= "br") orelse
                        (Op =:= "switch") orelse
                        (Op =:= "unreachable")) of
                        true -> Deps;
                        false -> case ((Op =:= "trap") andalso (not (al_str(xa_air_v_op_arg1(al_car(Args))) =:= "user"))) of
                            true -> Deps;
                            false -> nil
                        end
                    end
                end
            end,
            xa_be_x64_nogc_blk_deps(
                Blocks,
                al_wrap((I + 1)),
                N,
                xa_be_x64_nogc_inst_deps(Ins, 0, xa_air_v_ninsts(Ins), D1)
            )
    end.

%% Collect optimistic candidates and edges. Calls to missing or GC-capable
%% functions are rejected by pruning, while closed recursive cycles survive.
% local
xa_be_x64_nogc_init(Funcs, Candidates, Edges) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> al_cons(Candidates, Edges);
        false ->
            Fn = al_car(Funcs),
            Nm = xa_air_fn_name(Fn),
            Blocks = xa_air_fn_blocks(Fn),
            Deps = xa_be_x64_nogc_blk_deps(Blocks, 0, xa_air_v_nblks(Blocks), true),
            xa_be_x64_nogc_init(
                al_cdr(Funcs),
                case al_truthy(Deps) of
                    true -> al_put(Candidates, Nm, true);
                    false -> Candidates
                end,
                case (is_list(Deps) andalso Deps =/= []) of
                    true -> al_cons(al_cons(Nm, Deps), Edges);
                    false -> Edges
                end
            )
    end.

%% Prove transitive no-GC over the functions actually supplied to this backend
%% invocation. External callees (including other XAO shards) remain unknown.
xa_be_x64_compute_nogc_fns(Funcs) ->
    Init = xa_be_x64_nogc_init(Funcs, #{}, nil),
    xa_be_x64_map_or_nil(xa_be_x64_sv_fixpoint(al_cdr(Init), al_car(Init))).

%% Whitelist non-allocating runtime entries that never read/write `r12`/`r13` (neither inline nor out-of-line)
%% and never require GC-rooted argv staging.
xa_be_x64_rt_nhr_p(Callee) ->
    case al_truthy(xa_be_x64_rt_nogc_p(Callee)) of
        true ->
            ((not al_truthy(string_eq_at(Callee, 0, "rt_arena_"))) andalso
                (not al_truthy(xa_be_x64_rt_variadic_p(Callee))) andalso
                (not (Callee =:= "rt_rem_slot")) andalso
                (not (Callee =:= "rt_b_recv_stash_put")) andalso
                (not (Callee =:= "rt_ffi_memset")) andalso
                (not (Callee =:= "rt_fatal_str")) andalso
                (not (Callee =:= "rt_w1d_in_nursery")) andalso
                (not (Callee =:= "rt_w1d_vec_writable")) andalso
                (not (Callee =:= "rt_w1d_strbuf_writable")) andalso
                (not (Callee =:= "rt_b_equal")) andalso
                (not (Callee =:= "rt_equal_bool")) andalso
                (not (Callee =:= "rt_b_map_get")) andalso
                (not (Callee =:= "rt_b_map_has")) andalso
                (not (Callee =:= "rt_b_map_get_raw")) andalso
                (not (Callee =:= "rt_b_map_has_raw")) andalso
                (not (Callee =:= "rt_b_map_get_sym_raw")) andalso
                (not (Callee =:= "rt_b_map_has_sym_raw")) andalso
                (not (Callee =:= "rt_map_get_str_range")) andalso
                (not (Callee =:= "rt_b_fx_add")) andalso
                (not (Callee =:= "rt_b_fx_sub")) andalso
                (not (Callee =:= "rt_b_fx_mul")) andalso
                (not (Callee =:= "rt_b_fx_div")) andalso
                (not (Callee =:= "rt_b_fx_mod")));
        false -> nil
    end.

%% Names of the raw-ABI module leaves (`no-tc`, such as Alien-S `call-leaf` targets) among the functions being compiled.
xa_be_x64_leaf_fns(Funcs, M) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> M;
        false -> case al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(al_car(Funcs)), "no-tc")) of
            true -> xa_be_x64_leaf_fns(al_cdr(Funcs), al_put(M, xa_air_fn_name(al_car(Funcs)), true));
            false -> xa_be_x64_leaf_fns(al_cdr(Funcs), M)
        end
    end.

%% A non-safepoint `call.rt` (site `nogc` hint, no GC/alloc/io effects) to a `no-tc` leaf compiled in the same module:
%% the callee runs without an Alien thread context, so it cannot reach the collector, and the caller's analysis may
%% treat the site as an ordinary call-graph edge whose callee body is then checked transitively.
xa_be_x64_leaf_call_p(Op, Callee, Attrs, LeafM) ->
    case (not (LeafM =:= nil orelse LeafM =:= [])) of
        true ->
            case (Op =:= "call.rt") of
                true ->
                    case maps:is_key(Callee, LeafM) of
                        true ->
                            case (is_list(Attrs) andalso Attrs =/= []) of
                                true ->
                                    begin
                                        Ng = xa_air_v_get_attr(Attrs, "nogc"),
                                        ((not (Ng =:= nil orelse Ng =:= [])) andalso
                                            (not al_null(al_cdr(Ng))) andalso
                                            ((al_cdr(xa_air_v_attr_eff_mask(Attrs, 0, nil)) band 28) =:= 0))
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Classify a call for transitive no-heap-regs analysis (strictly stronger than `nogc`: rejects heap-reg RT helpers
%% and variadic staging calls so `r12`/`r13` can be unlocked as callee-saved GPRs in uncounted frames).
% local
xa_be_x64_nhr_call_deps(Op, Args, Attrs, Deps, LeafM) ->
    Callee = xa_air_v_callee_name(Args),
    case ((Callee =:= nil orelse Callee =:= []) orelse
        al_truthy(xa_air_v_has_attr_p(Attrs, "safepoint"))) of
        true -> nil;
        false -> case al_truthy(xa_air_v_call_op_p(Op)) of
            true -> al_cons(Callee, case (Deps =:= true) of
    true -> nil;
    false -> Deps
end);
            false -> case al_truthy(xa_be_x64_rt_nhr_p(Callee)) of
                true -> Deps;
                false -> case al_truthy(xa_be_x64_leaf_call_p(Op, Callee, Attrs, LeafM)) of
                    true -> al_cons(Callee, case (Deps =:= true) of
    true -> nil;
    false -> Deps
end);
                    false -> nil
                end
            end
        end
    end.

%% Scan one block's instructions for no-heap-regs eligibility (excluding alloc, GC, WB, syscall, hp/hl, and fp.get).
% local
xa_be_x64_nhr_inst_deps(Insts, I, N, Deps, LeafM) ->
    case ((Deps =:= nil orelse Deps =:= []) orelse (I >= N)) of
        true -> Deps;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            D1 = case (al_truthy(xa_air_v_call_op_p(Op)) orelse (Op =:= "call.rt")) of
                true -> xa_be_x64_nhr_call_deps(Op, xa_air_inst_args(Ins), xa_air_inst_attrs(Ins), Deps, LeafM);
                false -> case ((Op =:= "h.const") orelse (Op =:= "h.refine")) of
                    true -> Deps;
                    false -> case al_truthy(string_eq_at(Op, 0, "v.")) of
                        true -> Deps;
                        false -> case (al_truthy(string_eq_at(Op, 0, "l.")) andalso
                            (not ((Op =:= "l.alloc") orelse
                                (Op =:= "l.alloc.fill") orelse
                                (Op =:= "l.gc.poll") orelse
                                (Op =:= "l.sys") orelse
                                (Op =:= "l.store.wb") orelse
                                (Op =:= "l.fp.get") orelse
                                (Op =:= "l.arena.enter") orelse
                                (Op =:= "l.arena.exit") orelse
                                (Op =:= "l.hp.get") orelse
                                (Op =:= "l.hp.set") orelse
                                (Op =:= "l.hl.get") orelse
                                (Op =:= "l.hl.set")))) of
                            true -> Deps;
                            false -> nil
                        end
                    end
                end
            end,
            xa_be_x64_nhr_inst_deps(Insts, al_wrap((I + 1)), N, D1, LeafM)
    end.

%% Scan all blocks of one function for no-heap-regs eligibility (rejecting handlers, user traps, and non-nhr calls).
% local
xa_be_x64_nhr_blk_deps(Blocks, I, N, Deps, LeafM) ->
    case ((Deps =:= nil orelse Deps =:= []) orelse (I >= N)) of
        true -> Deps;
        false ->
            Blk = xa_air_v_blk_at(Blocks, I),
            Ins = xa_air_blk_insts(Blk),
            Tm = xa_air_blk_term(Blk),
            Op = al_str(xa_air_term_op(Tm)),
            Args = xa_air_term_args(Tm),
            D1 = case al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler")) of
                true -> nil;
                false -> case (al_truthy(xa_air_v_call_op_p(Op)) orelse (Op =:= "tailcall.rt")) of
                    true -> xa_be_x64_nhr_call_deps(Op, Args, xa_air_term_attrs(Tm), Deps, LeafM);
                    false -> case ((Op =:= "ret") orelse
                        (Op =:= "jump") orelse
                        (Op =:= "br") orelse
                        (Op =:= "switch") orelse
                        (Op =:= "unreachable")) of
                        true -> Deps;
                        false -> case ((Op =:= "trap") andalso (not (al_str(xa_air_v_op_arg1(al_car(Args))) =:= "user"))) of
                            true -> Deps;
                            false -> nil
                        end
                    end
                end
            end,
            xa_be_x64_nhr_blk_deps(
                Blocks,
                al_wrap((I + 1)),
                N,
                xa_be_x64_nhr_inst_deps(Ins, 0, xa_air_v_ninsts(Ins), D1, LeafM),
                LeafM
            )
    end.

%% Collect optimistic no-heap-regs candidates and call-graph edges across `funcs` for GFP pruning.
% local
xa_be_x64_nhr_init(Funcs, Candidates, Edges, LeafM) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> al_cons(Candidates, Edges);
        false ->
            Fn = al_car(Funcs),
            Nm = xa_air_fn_name(Fn),
            Blocks = xa_air_fn_blocks(Fn),
            Deps = xa_be_x64_nhr_blk_deps(Blocks, 0, xa_air_v_nblks(Blocks), true, LeafM),
            xa_be_x64_nhr_init(
                al_cdr(Funcs),
                case al_truthy(Deps) of
                    true -> al_put(Candidates, Nm, true);
                    false -> Candidates
                end,
                case (is_list(Deps) andalso Deps =/= []) of
                    true -> al_cons(al_cons(Nm, Deps), Edges);
                    false -> Edges
                end,
                LeafM
            )
    end.

%% Prove transitive no-heap-regs over `funcs`: functions in the returned map never read/write `r12`/`r13`
%% directly or transitively (even across mutual recursion) and can unlock `r12`/`r13` as callee-saved GPRs.
xa_be_x64_compute_nhr_fns(Funcs) ->
    Init = xa_be_x64_nhr_init(Funcs, #{}, nil, xa_be_x64_leaf_fns(Funcs, #{})),
    xa_be_x64_map_or_nil(xa_be_x64_sv_fixpoint(al_cdr(Init), al_car(Init))).

%% Build a hoisted `(nhr-fns . nhr-target)` context once per module/chunk (or nil when no function qualifies).
xa_be_x64_mk_nhr_ctx(Funcs, Target) ->
    case ((Target =:= nil orelse Target =:= []) orelse (not (xa_air_ra_tgt_name(Target) =:= "x86-64"))) of
        true -> nil;
        false ->
            Nhr = xa_be_x64_compute_nhr_fns(Funcs),
            case (Nhr =:= nil orelse Nhr =:= []) of
                true -> nil;
                false -> al_cons(Nhr, xa_air_ra_target_x64_for_nhr(Target))
            end
    end.

%% True when every callee name in `deps` equals `self-nm` (for single-function self-only no-heap-regs checks).
% local
xa_be_x64_nhr_all_self_p(Deps, SelfNm) ->
    case (Deps =:= nil orelse Deps =:= []) of
        true -> true;
        false -> case (al_car(Deps) =:= SelfNm) of
            true -> xa_be_x64_nhr_all_self_p(al_cdr(Deps), SelfNm);
            false -> nil
        end
    end.

%% Single-function no-heap-regs check for callers without module-wide facts: succeeds on leaf, RT-nhr-only,
%% or purely self-recursive functions.
xa_be_x64_fn_local_nhr_p(AirFn) ->
    Blocks = xa_air_fn_blocks(AirFn),
    Deps = xa_be_x64_nhr_blk_deps(Blocks, 0, xa_air_v_nblks(Blocks), true, nil),
    case (Deps =:= nil orelse Deps =:= []) of
        true -> nil;
        false -> case (Deps =:= true) of
            true -> true;
            false -> xa_be_x64_nhr_all_self_p(Deps, xa_air_fn_name(AirFn))
        end
    end.

%% Initial IPRA state `(vec leaf-m name-m lbl-m callee-m)` (no-tc no-heap-regs leaves; callee name and label -> mask;
%% leaves called from inside the module), or nil.
xa_be_x64_ipra_init(Funcs, NhrCtx) ->
    Nhr = case (is_list(NhrCtx) andalso NhrCtx =/= []) of
        true -> al_car(NhrCtx);
        false -> nil
    end,
    case (not al_truthy(xa_cmod_map_p(Nhr))) of
        true -> nil;
        false ->
            LeafM = xa_be_x64_ipra_leaf_set(Funcs, Nhr, #{}),
            case (al_len(LeafM) =:= 0) of
                true -> nil;
                false -> al_vec([LeafM, #{}, #{}, xa_be_x64_ipra_callees(Funcs, LeafM, #{})])
            end
    end.

%% Leaves in `leaf-m` that some function in `funcs` reaches through a raw leaf call (xa-be-x64-leaf-call-p).
xa_be_x64_ipra_callees(Funcs, LeafM, M) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> M;
        false ->
            Blocks = xa_air_fn_blocks(al_car(Funcs)),
            xa_be_x64_ipra_callees(
                al_cdr(Funcs),
                LeafM,
                xa_be_x64_ipra_callees_blks(Blocks, 0, xa_air_v_nblks(Blocks), LeafM, M)
            )
    end.

%% Block walk of xa-be-x64-ipra-callees.
xa_be_x64_ipra_callees_blks(Blocks, I, N, LeafM, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Insts = xa_air_blk_insts(xa_air_v_blk_at(Blocks, I)),
            xa_be_x64_ipra_callees_blks(
                Blocks,
                al_wrap((I + 1)),
                N,
                LeafM,
                xa_be_x64_ipra_callees_insts(Insts, 0, xa_air_v_ninsts(Insts), LeafM, M)
            )
    end.

%% Instruction walk of xa-be-x64-ipra-callees.
xa_be_x64_ipra_callees_insts(Insts, J, N, LeafM, M) ->
    case (J >= N) of
        true -> M;
        false ->
            Ins = xa_air_v_inst_at(Insts, J),
            Args = xa_air_inst_args(Ins),
            Callee = case (is_list(Args) andalso Args =/= []) of
                true -> xa_air_v_callee_name(Args);
                false -> nil
            end,
            xa_be_x64_ipra_callees_insts(
                Insts,
                al_wrap((J + 1)),
                N,
                LeafM,
                case (is_list(Callee) andalso
                    al_truthy(xa_be_x64_leaf_call_p(al_str(xa_air_inst_op(Ins)), Callee, xa_air_inst_attrs(Ins), LeafM))) of
                    true -> al_put(M, Callee, true);
                    false -> M
                end
            )
    end.

%% True when `m` is a non-empty map (a module-wide fact set rather than a tag like 'local).
xa_cmod_map_p(M) ->
    ((not (M =:= nil orelse M =:= [])) andalso
        (not is_atom(M)) andalso
        (not (is_list(M) andalso M =/= [])) andalso
        (al_len(M) > 0)).

%% Names of the `no-tc` functions in `funcs` that the no-heap-regs analysis proved (their r12/r13 are saved) and
%% whose parameters and results are all integers or raw pointers (an FP/SIMD value crosses the call in XMM registers,
%% which the narrowed clobbers never list).
xa_be_x64_ipra_leaf_set(Funcs, Nhr, M) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> M;
        false -> case (al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(al_car(Funcs)), "no-tc")) andalso
            maps:is_key(xa_air_fn_name(al_car(Funcs)), Nhr) andalso
            al_truthy(xa_be_x64_ipra_int_params_p(xa_air_fn_params(al_car(Funcs)))) andalso
            al_truthy(xa_be_x64_ipra_int_tys_p(xa_air_fn_rets(al_car(Funcs))))) of
            true -> xa_be_x64_ipra_leaf_set(al_cdr(Funcs), Nhr, al_put(M, xa_air_fn_name(al_car(Funcs)), true));
            false -> xa_be_x64_ipra_leaf_set(al_cdr(Funcs), Nhr, M)
        end
    end.

%% True for the integer and raw-pointer AIR types that travel in GPRs only.
xa_be_x64_ipra_int_ty_p(Ty) ->
    T0 = case is_list(Ty) of
        true -> Ty;
        false -> al_str(Ty)
    end,
    ((T0 =:= "i64") orelse
        (T0 =:= "i32") orelse
        (T0 =:= "i16") orelse
        (T0 =:= "i8") orelse
        (T0 =:= "b1") orelse
        (T0 =:= "ptr")).

%% True when every type in the list is an integer or raw pointer type.
xa_be_x64_ipra_int_tys_p(Tys) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_x64_ipra_int_ty_p(al_car(Tys))) of
            true -> xa_be_x64_ipra_int_tys_p(al_cdr(Tys));
            false -> nil
        end
    end.

%% True when every `(name type)` parameter has an integer or raw pointer type.
xa_be_x64_ipra_int_params_p(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case (al_pairp(al_car(Ps)) andalso
            al_pairp(al_cdr(al_car(Ps))) andalso
            al_truthy(xa_be_x64_ipra_int_ty_p(al_nth(1, al_car(Ps))))) of
            true -> xa_be_x64_ipra_int_params_p(al_cdr(Ps));
            false -> nil
        end
    end.

%% True when every call argument is an integer literal or an integer/pointer variable.
xa_be_x64_ipra_int_args_p(Args, Valtbl) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> true;
        false -> case (xa_air_v_op_tag(al_car(Args)) =:= 'imm-i') of
            true -> xa_be_x64_ipra_int_args_p(al_cdr(Args), Valtbl);
            false -> case ((xa_air_v_op_tag(al_car(Args)) =:= var) andalso
                al_truthy(xa_be_x64_ipra_int_ty_p(xa_air_v_op_type(al_car(Args), Valtbl)))) of
                true -> xa_be_x64_ipra_int_args_p(al_cdr(Args), Valtbl);
                false -> nil
            end
        end
    end.

%% True when every `(name type)` destination has an integer or raw pointer type.
xa_be_x64_ipra_int_dsts_p(Ds) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_x64_ipra_int_ty_p(xa_air_v_dst_type(al_car(Ds)))) of
            true -> xa_be_x64_ipra_int_dsts_p(al_cdr(Ds));
            false -> nil
        end
    end.

%% Records the clobber mask of a just-compiled leaf under its name and every entry label of its IR.
xa_be_x64_ipra_record(Ipra, Fn, Ir) ->
    case ((Ipra =:= nil orelse Ipra =:= []) orelse (not maps:is_key(xa_air_fn_name(Fn), al_at(Ipra, 0)))) of
        true -> Ipra;
        false ->
            Mask = xa_be_x64_ipra_ir_mask(Ir, xa_be_x64_ipra_own_lbls(Ir, #{}), al_at(Ipra, 2), 0),
            case (Mask < 0) of
                true -> Ipra;
                false ->
                    al_vec([
                        al_at(Ipra, 0),
                        al_put(al_at(Ipra, 1), xa_air_fn_name(Fn), Mask),
                        xa_be_x64_ipra_put_lbls(Ir, Mask, al_at(Ipra, 2)),
                        al_at(Ipra, 3)
                    ])
            end
    end.

%% String labels defined in a function's IR (its entry label and aliases).
xa_be_x64_ipra_own_lbls(Ir, M) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> M;
        false -> case ((al_car(al_car(Ir)) =:= 0) andalso is_list(al_nth(1, al_car(Ir)))) of
            true -> xa_be_x64_ipra_own_lbls(al_cdr(Ir), al_put(M, al_nth(1, al_car(Ir)), true));
            false -> xa_be_x64_ipra_own_lbls(al_cdr(Ir), M)
        end
    end.

%% Maps every string label defined in `ir` to `mask`.
xa_be_x64_ipra_put_lbls(Ir, Mask, M) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> M;
        false -> case ((al_car(al_car(Ir)) =:= 0) andalso is_list(al_nth(1, al_car(Ir)))) of
            true -> xa_be_x64_ipra_put_lbls(al_cdr(Ir), Mask, al_put(M, al_nth(1, al_car(Ir)), Mask));
            false -> xa_be_x64_ipra_put_lbls(al_cdr(Ir), Mask, M)
        end
    end.

%% Mask contribution of a call or jump target: local numeric labels and the function's own labels add nothing, a
%% no-return runtime error entry never comes back, a recorded leaf adds its mask, anything else is unknown (-1).
xa_be_x64_ipra_tgt_mask(Tgt, Own, LblM) ->
    case is_number(Tgt) of
        true -> 0;
        false -> case (not is_list(Tgt)) of
            true -> -1;
            false -> case maps:is_key(Tgt, Own) of
                true -> 0;
                false -> case al_truthy(xa_be_x64_noreturn_rt_p(Tgt)) of
                    true -> 0;
                    false -> case maps:is_key(Tgt, LblM) of
                        true -> maps:get(Tgt, LblM, nil);
                        false -> -1
                    end
                end
            end
        end
    end.

%% GPRs (read or) written by one final IR instruction for IPRA, or -1 when it is outside the audited set or writes
%% an FP/SIMD register.
xa_be_x64_ipra_ins_mask(Ins, Own, LblM) ->
    Op = al_car(Ins),
    case Op of
        9 -> xa_be_x64_ipra_tgt_mask(al_nth(1, Ins), Own, LblM);
        AlCase_1 when AlCase_1 =:= 5; AlCase_1 =:= 6 -> xa_be_x64_ipra_tgt_mask(al_nth(2, Ins), Own, LblM);
        AlCase_2 when AlCase_2 =:= 7; AlCase_2 =:= 8 -> xa_be_x64_ipra_tgt_mask(al_nth(1, Ins), Own, LblM);
        AlCase_3 when AlCase_3 =:= 20; AlCase_3 =:= 21; AlCase_3 =:= 75 -> 0;
        AlCase_4 when AlCase_4 =:= 18; AlCase_4 =:= 19; AlCase_4 =:= 57 -> al_wrap((1 bsl (al_nth(1, Ins) band 63)));
        AlCase_5 when AlCase_5 =:= 79; AlCase_5 =:= 92 -> -1;
        _ -> xa_be_x64_ccw_ins_gpr_mask(Ins)
    end.

%% Union of the instruction masks of `ir` restricted to the caller-saved GPRs (callee-saved ones are restored by
%% every function's own frame), or -1 as soon as one instruction is unknown.
xa_be_x64_ipra_ir_mask(Ir, Own, LblM, Acc) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> (Acc band 4039);
        false ->
            M = xa_be_x64_ipra_ins_mask(al_car(Ir), Own, LblM),
            case (M < 0) of
                true -> -1;
                false -> xa_be_x64_ipra_ir_mask(al_cdr(Ir), Own, LblM, (Acc bor M))
            end
    end.

%% Caller-saved allocatable GPR names by register number (r11 is the reserved scratch and never allocated).
xa_be_x64_ipra_gpr_name(R) ->
    case R of
        0 -> "rax";
        1 -> "rcx";
        2 -> "rdx";
        6 -> "rsi";
        7 -> "rdi";
        8 -> "r8";
        9 -> "r9";
        10 -> "r10";
        _ -> nil
    end.

%% Register names for the bits of `mask` among `regs`.
xa_be_x64_ipra_mask_names(Regs, Mask, Acc) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((Mask band al_wrap((1 bsl (al_car(Regs) band 63)))) =:= 0) of
            true -> xa_be_x64_ipra_mask_names(al_cdr(Regs), Mask, Acc);
            false -> xa_be_x64_ipra_mask_names(al_cdr(Regs), Mask, al_cons(xa_be_x64_ipra_gpr_name(al_car(Regs)), Acc))
        end
    end.

%% Mask of the first `n` SysV integer argument registers (rdi rsi rdx rcx r8 r9), written by the call setup.
xa_be_x64_ipra_arg_mask(N) ->
    case N of
        0 -> 0;
        1 -> 128;
        2 -> 192;
        3 -> 196;
        4 -> 198;
        5 -> 454;
        _ -> 966
    end.

%% Narrow the MIR clobbers of every eligible raw leaf call (see xa-be-x64-ipra-site-mask) in `mir` (the
%% xa-be-x64-build-mir-nogc result). MIR block i and instruction j mirror AIR block i, instruction j.
xa_be_x64_ipra_apply(Mir, AirFn, IpraM) ->
    Blocks = xa_air_fn_blocks(AirFn),
    case ((IpraM =:= nil orelse IpraM =:= []) orelse
        (al_len(IpraM) =:= 0) orelse
        al_truthy(xa_air_ra_blocks_have_handler_p(Blocks, 0, xa_air_v_nblks(Blocks)))) of
        true -> Mir;
        false ->
            Mfn = al_nth(0, Mir),
            al_cons(vec_set(
    Mfn,
    3,
    xa_be_x64_ipra_apply_blks(
        Blocks,
        0,
        xa_air_v_nblks(Blocks),
        xa_air_ra_mfn_blks(Mfn),
        IpraM,
        xa_air_fn_valtbl(AirFn)
    )
), al_cdr(Mir))
    end.

%% Rewrites the MIR blocks for xa-be-x64-ipra-apply, returning the updated block vector.
xa_be_x64_ipra_apply_blks(Blocks, I, N, Mblks, IpraM, Valtbl) ->
    case (I >= N) of
        true -> Mblks;
        false ->
            Insts = xa_air_blk_insts(xa_air_v_blk_at(Blocks, I)),
            Mb = al_at(Mblks, I),
            Ms = xa_air_ra_mblk_minsts(Mb),
            Ms1 = xa_be_x64_ipra_apply_insts(Insts, 0, xa_air_v_ninsts(Insts), Ms, IpraM, Valtbl),
            xa_be_x64_ipra_apply_blks(
                Blocks,
                al_wrap((I + 1)),
                N,
                case (Ms1 =:= Ms) of
                    true -> Mblks;
                    false -> vec_set(Mblks, I, vec_set(Mb, 4, Ms1))
                end,
                IpraM,
                Valtbl
            )
    end.

%% Replaces each eligible call minst by a plain (non-call) instruction with the narrowed explicit clobbers, returning
%% the updated instruction vector.
xa_be_x64_ipra_apply_insts(Insts, J, N, Minsts, IpraM, Valtbl) ->
    case (J >= N) of
        true -> Minsts;
        false ->
            Mi = al_at(Minsts, J),
            Mask = xa_be_x64_ipra_site_mask(xa_air_v_inst_at(Insts, J), Mi, IpraM, Valtbl),
            xa_be_x64_ipra_apply_insts(
                Insts,
                al_wrap((J + 1)),
                N,
                case (Mask >= 0) of
                    true ->
                        vec_set(
                            Minsts,
                            J,
                            xa_air_ra_mk_minst(
                                al_at(Mi, 0),
                                al_at(Mi, 1),
                                al_at(Mi, 2),
                                al_cons("flags", xa_be_x64_ipra_mask_names([0, 1, 2, 6, 7, 8, 9, 10], Mask, nil)),
                                0
                            )
                        );
                    false -> Minsts
                end,
                IpraM,
                Valtbl
            )
    end.

%% Clobbered GPR mask of an eligible site, or -1: a `nogc` call.rt (no GC/alloc/io effects) with at most six
%% integer/pointer arguments and results to a recorded leaf, whose MIR is a plain call (flag 2 only: no safepoint,
%% cold-call or other bits). Clearing that flag only changes the allocator's crossing and clobber sets: frame layout,
%% stack alignment and frameless decisions come from the AIR scan (xa-be-x64-scan-fn-frame), which still sees the call.
xa_be_x64_ipra_site_mask(Ins, Mi, IpraM, Valtbl) ->
    Args = xa_air_inst_args(Ins),
    Callee = case (is_list(Args) andalso Args =/= []) of
        true -> xa_air_v_callee_name(Args);
        false -> nil
    end,
    case (is_list(Callee) andalso
        maps:is_key(Callee, IpraM) andalso
        (al_at(Mi, 4) =:= 2) andalso
        (xa_list_len(al_cdr(Args)) =< 6) andalso
        al_truthy(xa_be_x64_ipra_int_args_p(al_cdr(Args), Valtbl)) andalso
        al_truthy(xa_be_x64_ipra_int_dsts_p(xa_air_inst_dsts(Ins))) andalso
        al_truthy(xa_be_x64_leaf_call_p(al_str(xa_air_inst_op(Ins)), Callee, xa_air_inst_attrs(Ins), IpraM))) of
        true -> (maps:get(Callee, IpraM, nil) bor (1 bor xa_be_x64_ipra_arg_mask(xa_list_len(al_cdr(Args)))));
        false -> -1
    end.

%% Compile one AIR-L function with optional module-wide single-value, GC, and no-heap-regs facts.
xa_be_x64_compile_fn_with_facts_nhr(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, SvM, NogcFns, NhrCtx) ->
    xa_be_x64_compile_fn_with_facts_ipra(
        AirLFn,
        FnLblMap,
        DataMap,
        Cmod,
        FastRaP,
        CheckP,
        Target,
        SvM,
        NogcFns,
        NhrCtx,
        nil
    ).

%% As xa-be-x64-compile-fn-with-facts-nhr, also narrowing the clobbers of raw leaf calls to the callee masks in `ipra-m`.
xa_be_x64_compile_fn_with_facts_ipra(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, SvM, NogcFns, NhrCtx, IpraM) ->
    WideSite = xa_be_x64_wide_abi_site(AirLFn),
    case (WideSite =:= nil orelse WideSite =:= []) of
        true ->
            xa_be_x64_compile_fn_ra_sv_td_ipra(
                AirLFn,
                FnLblMap,
                DataMap,
                Cmod,
                FastRaP,
                CheckP,
                Target,
                SvM,
                nil,
                NogcFns,
                NhrCtx,
                IpraM
            );
        false -> xa_air_err(("x64 SIMD: 256-bit vector crosses a function boundary as " ++ (WideSite ++ (" in " ++ al_str(xa_air_fn_name(AirLFn))))))
    end.

%% Compile one AIR-L function with optional module-wide single-value and GC facts (using local no-heap-regs check).
% local
xa_be_x64_compile_fn_with_facts(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, SvM, NogcFns) ->
    xa_be_x64_compile_fn_with_facts_nhr(
        AirLFn,
        FnLblMap,
        DataMap,
        Cmod,
        FastRaP,
        CheckP,
        Target,
        SvM,
        NogcFns,
        local
    ).

%% Compile one AIR-L function to x86-64 IR, returning an error value (fail closed) when a 256-bit vector would cross
%% a function boundary, which the SysV lowering cannot carry; otherwise `xa-be-x64-compile-fn-ra` does the work.
xa_be_x64_compile_fn_with_tgt(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target) ->
    xa_be_x64_compile_fn_with_facts(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, nil, nil).

%% An empty map as nil, so the boolean-join consumers (all nil-guarded) skip their per-branch lookups.
xa_be_x64_map_or_nil(M) ->
    case (al_len(M) =:= 0) of
        true -> nil;
        false -> M
    end.

%% MIR build (with the `nogc-fns` callee set) plus allocation `(air-fn mir-res ra-res)`: small constants live across a
%% safepoint are first cloned at their uses (xa-air-ra-remat-presplit); if the allocator still spills one, the function
%% is re-lowered once with the spilled constants rematerialized (xa-air-ra-remat-fn) when that keeps the frame no
%% larger. The O(N) fast allocator does neither.
xa_be_x64_ra_remat(AirFn0, FastRaP, CheckP, Target, NogcFns) ->
    xa_be_x64_ra_remat_ipra(AirFn0, FastRaP, CheckP, Target, NogcFns, nil).

%% xa-be-x64-ra-remat with the raw leaf call clobbers narrowed by `ipra-m` (callee name -> clobbered GPR mask). A
%% function holding a dual-width AVX2 select (xa-air-opt-lv-avx2-p) whose allocation leaves a 256-bit instruction
%% without a register-resident lowering (the fast allocator, or xa-be-x64-wide-unlowered-p: a spilled vector, or a
%% load / store whose base and offset both spilled) is allocated again with every select sent to its 128-bit arm
%% (xa-air-opt-lv-avx2-strip-fn), so it never fails to compile.
xa_be_x64_ra_remat_ipra(AirFn00, FastRaP, CheckP, Target, NogcFns, IpraM) ->
    Dual = xa_air_opt_lv_avx2_p(AirFn00),
    R = case (al_truthy(Dual) andalso al_truthy(FastRaP)) of
        true -> nil;
        false -> xa_be_x64_ra_remat_core(AirFn00, FastRaP, CheckP, Target, NogcFns, IpraM)
    end,
    case (al_truthy(Dual) andalso
        ((R =:= nil orelse R =:= []) orelse
            al_truthy(xa_be_x64_wide_unlowered_p(
                al_nth(0, R),
                al_nth(1, al_nth(1, R)),
                xa_air_ra_res_loc_map(al_nth(2, R))
            )))) of
        true ->
            xa_be_x64_ra_remat_core(
                xa_air_opt_lv_avx2_strip_fn(AirFn00),
                FastRaP,
                CheckP,
                Target,
                NogcFns,
                IpraM
            );
        false -> R
    end.

%% xa-be-x64-ra-remat-ipra without the AVX2 retry: the function's product tags are legalized for GC-root rule R1
%% first (xa-air-l-r1w-fn), then its vector offsets fold into SIB displacements (xa-be-x64-vsib-fold-fn).
xa_be_x64_ra_remat_core(AirFn00, FastRaP, CheckP, Target, NogcFns, IpraM) ->
    AirFn0 = xa_be_x64_vsib_fold_fn(xa_air_l_r1w_fn(AirFn00)),
    AirFn = case al_truthy(FastRaP) of
        true -> AirFn0;
        false -> xa_air_ra_remat_presplit(AirFn0, Target)
    end,
    Mir0 = xa_be_x64_ipra_apply(xa_be_x64_build_mir_nogc(AirFn, Target, NogcFns), AirFn, IpraM),
    Ra0 = case al_truthy(FastRaP) of
        true -> xa_air_ra_allocate_fast_opts(al_nth(0, Mir0), Target, CheckP);
        false -> xa_air_ra_allocate_opts(al_nth(0, Mir0), Target, CheckP)
    end,
    Fn1 = case al_truthy(FastRaP) of
        true -> nil;
        false -> xa_air_ra_remat_fn(AirFn, al_nth(0, Mir0), Ra0, Target)
    end,
    case (Fn1 =:= nil orelse Fn1 =:= []) of
        true -> [AirFn, Mir0, Ra0];
        false ->
            Mir1 = xa_be_x64_ipra_apply(xa_be_x64_build_mir_nogc(Fn1, Target, NogcFns), Fn1, IpraM),
            Ra1 = xa_air_ra_allocate_opts(al_nth(0, Mir1), Target, CheckP),
            case al_truthy(xa_air_ra_remat_better_p(Ra0, Ra1)) of
                true -> [Fn1, Mir1, Ra1];
                false -> [AirFn, Mir0, Ra0]
            end
    end.

%% Lower one ABI-checked AIR-L function with optional module-wide `sv-m`, target descriptor `td`, `nogc-fns`, and
%% `nhr-ctx` (`(nhr-fns . nhr-target)`, `('local . nhr-target)` / `'local` for self-only check, or `nil`).
xa_be_x64_compile_fn_ra_sv_td_nhr(AirLFn0, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target0, SvM, Td, NogcFns, NhrCtx) ->
    xa_be_x64_compile_fn_ra_sv_td_ipra(
        AirLFn0,
        FnLblMap,
        DataMap,
        Cmod,
        FastRaP,
        CheckP,
        Target0,
        SvM,
        Td,
        NogcFns,
        NhrCtx,
        nil
    ).

%% Attach internal proof metadata once per module compilation, never under a user function's string key.
xa_be_x64_fpx_label_map(Labels) ->
    M = case (Labels =:= nil orelse Labels =:= []) of
        true -> #{};
        false -> Labels
    end,
    case maps:is_key('xa-fpx-preconditions', M) of
        true -> M;
        false -> al_put(M, 'xa-fpx-preconditions', xa_be_x64_fpx_user_table())
    end.

%% Legalize before RA. Only the private full-runtime XAO label map carries the trusted proof key.
xa_be_x64_compile_fn_ra_sv_td_ipra(AirLFn0, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target0, SvM, Td, NogcFns, NhrCtx, IpraM) ->
    Rt = case al_truthy(FnLblMap) of
        true ->
            maps:get('xa-fpx-runtime-preconditions', FnLblMap, nil);
        false -> nil
    end,
    P = case Rt of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_truthy(FnLblMap) of
                true ->
                    maps:get('xa-fpx-preconditions', FnLblMap, nil);
                false -> nil
            end
    end,
    xa_be_x64_compile_fn_legalized(
        xa_be_x64_legalize_fpx(AirLFn0, P, (not (Rt =:= nil orelse Rt =:= []))),
        FnLblMap,
        DataMap,
        Cmod,
        FastRaP,
        CheckP,
        Target0,
        SvM,
        Td,
        NogcFns,
        NhrCtx,
        IpraM
    ).

%% Shared post-legalization backend. Runtime callers must apply their trusted whole-module context first.
xa_be_x64_compile_fn_legalized(AirLFn0, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target0, SvM, Td, NogcFns, NhrCtx, IpraM) ->
    case (al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(AirLFn0), "x64-hw-leaf")) andalso
        ((Td =:= nil orelse Td =:= []) orelse (not al_truthy(xa_tgt_windows_p(Td))))) of
        true -> xa_x64_compile_media_leaf(xa_air_fn_name(AirLFn0), Cmod);
        false -> case ((xa_air_fn_name(AirLFn0) =:= "rt_sha1_blocks_shani") andalso
            al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(AirLFn0), "hw-sha1")) andalso
            al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(AirLFn0), "noguard")) andalso
            ((Td =:= nil orelse Td =:= []) orelse (not al_truthy(xa_tgt_windows_p(Td))))) of
            true -> Bl = xa_be_x64_reserve_blk_lbls(2, Cmod),
            xa_air_ok(
                [
                    xa_be_x64_sha1_hw_ir(
                        xa_be_x64_fn_lbl("rt_sha1_blocks_shani", FnLblMap),
                        al_car(Bl),
                        al_wrap((al_car(Bl) + 1))
                    ),
                    al_cdr(Bl),
                    [
                        0,
                        0,
                        0,
                        fast,
                        case al_truthy(CheckP) of
                            true -> [nil, 0, true, 0];
                            false -> nil
                        end
                    ]
                ]
            );
            false -> Fn0Name = xa_air_fn_name(AirLFn0),
            NhrTag = case (is_list(NhrCtx) andalso NhrCtx =/= []) of
                true -> al_car(NhrCtx);
                false -> NhrCtx
            end,
            NhrTgt = case (is_list(NhrCtx) andalso NhrCtx =/= []) of
                true -> al_cdr(NhrCtx);
                false -> nil
            end,
            IsNhr = case (not al_truthy(FastRaP)) of
                true ->
                    case (not al_truthy(xa_cmod_sandbox_p(Cmod))) of
                        true ->
                            case (xa_air_ra_tgt_name(Target0) =:= "x86-64") of
                                true ->
                                    case (NhrTag =:= local) of
                                        true -> xa_be_x64_fn_local_nhr_p(AirLFn0);
                                        false -> case (NhrTag =:= nil orelse NhrTag =:= []) of
                                            true -> nil;
                                            false -> maps:is_key(Fn0Name, NhrTag)
                                        end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            Target = case al_truthy(IsNhr) of
                true ->
                    case (NhrTgt =:= nil orelse NhrTgt =:= []) of
                        true -> xa_air_ra_target_x64_for_nhr(Target0);
                        false -> NhrTgt
                    end;
                false -> Target0
            end,
            EffNogc = case (not al_truthy(IsNhr)) of
                true -> NogcFns;
                false -> case (NogcFns =:= nil orelse NogcFns =:= []) of
                    true -> al_put(#{}, Fn0Name, true);
                    false -> case maps:is_key(Fn0Name, NogcFns) of
                        true -> NogcFns;
                        false -> al_put(NogcFns, Fn0Name, true)
                    end
                end
            end,
            Rm = xa_be_x64_ra_remat_ipra(AirLFn0, FastRaP, CheckP, Target, EffNogc, IpraM),
            AirLFn = al_nth(0, Rm),
            MirRes = al_nth(1, Rm),
            Mfn = al_nth(0, MirRes),
            Vmap = al_nth(1, MirRes),
            VrepM = al_nth(2, MirRes),
            Bmap = al_nth(3, MirRes),
            CloSelfVids = al_nth(4, MirRes),
            RaRes = al_nth(2, Rm),
            RaChk = case al_truthy(CheckP) of
                true -> xa_air_ra_check_result(Mfn, Target, RaRes);
                false -> [true, nil]
            end,
            case al_null(al_nth(0, RaChk)) of
                true -> xa_air_err(("Post-RA check failed in " ++ (xa_air_fn_name(AirLFn) ++ (": " ++ xa_be_x64_join_errs(al_nth(1, RaChk))))));
                false ->
                    Fname = xa_air_fn_name(AirLFn),
                    FnLbl = xa_be_x64_fn_lbl(Fname, FnLblMap),
                    Fattrs = xa_air_fn_attrs(AirLFn),
                    NoguardP = xa_air_v_has_attr_p(Fattrs, "noguard"),
                    EntryAliases = xa_be_x64_fn_entry_aliases(Fattrs, nil),
                    Blks = xa_air_fn_blocks(AirLFn),
                    Nblks = xa_air_v_nblks(Blks),
                    BlRes = xa_be_x64_reserve_blk_lbls(Nblks, Cmod),
                    BlkLblMap = al_car(BlRes),
                    Cmod1 = al_cdr(BlRes),
                    LocMap = xa_air_ra_res_loc_map(RaRes),
                    UseCntM = xa_be_x64_count_fn_uses(Blks, Nblks, Vmap, al_len(xa_air_ra_mfn_vregs(Mfn))),
                    BjoinM = xa_be_x64_map_or_nil(xa_be_x64_build_bool_joins(Blks, 0, Nblks, UseCntM, #{})),
                    EmitOrd = xa_be_x64_partition_cold_order_ex(xa_air_ra_res_order(RaRes), Blks, BjoinM, nil, nil),
                    Fr0 = xa_be_x64_fr_with_scratch(
                        xa_be_x64_build_frame_opts(AirLFn, Mfn, RaRes, VrepM, 'try-frameless'),
                        Target
                    ),
                    Res0 = xa_be_x64_emit_fn_body_sv_td(
                        AirLFn,
                        RaRes,
                        LocMap,
                        Vmap,
                        Fr0,
                        FnLblMap,
                        DataMap,
                        FnLbl,
                        EntryAliases,
                        NoguardP,
                        BlkLblMap,
                        Bmap,
                        UseCntM,
                        BjoinM,
                        EmitOrd,
                        Target,
                        CloSelfVids,
                        Cmod1,
                        SvM,
                        Td
                    ),
                    NeedRetry = case al_truthy(xa_be_x64_fr_frameless_p(Fr0)) of
                        true ->
                            xa_be_x64_ir_uses_neg_rbp_p(al_car(Res0));
                        false -> nil
                    end,
                    Fr = case al_truthy(NeedRetry) of
                        true ->
                            xa_be_x64_fr_with_scratch(
                                xa_be_x64_build_frame_opts(AirLFn, Mfn, RaRes, VrepM, 'force-frame'),
                                Target
                            );
                        false -> Fr0
                    end,
                    Res1 = case al_truthy(NeedRetry) of
                        true ->
                            xa_be_x64_emit_fn_body_sv_td(
                                AirLFn,
                                RaRes,
                                LocMap,
                                Vmap,
                                Fr,
                                FnLblMap,
                                DataMap,
                                FnLbl,
                                EntryAliases,
                                NoguardP,
                                BlkLblMap,
                                Bmap,
                                UseCntM,
                                BjoinM,
                                EmitOrd,
                                Target,
                                CloSelfVids,
                                Cmod1,
                                SvM,
                                Td
                            );
                        false -> Res0
                    end,
                    IrList = al_car(Res1),
                    NewCmod = al_cdr(Res1),
                    NVregs = al_len(xa_air_ra_mfn_vregs(Mfn)),
                    NGcSlots = xa_be_x64_fr_n_tot(Fr),
                    TotBytes = xa_be_x64_fr_tot_bytes(Fr),
                    Pushi0 = xa_be_x64_ir_first_pushi(IrList),
                    NGcMin = case (is_number(Pushi0) andalso (Pushi0 < NGcSlots) andalso al_truthy(xa_cmod_o2_p(Cmod1))) of
                        true -> xa_list_len(xa_be_x64_fr_saved_roots(Fr));
                        false -> NGcSlots
                    end,
                    MinGuard = case al_truthy(xa_be_x64_fr_frameless_p(Fr)) of
                        true -> 0;
                        false -> al_wrap((TotBytes + 16))
                    end,
                    Chk = case al_truthy(CheckP) of
                        true -> xa_be_x64_check_ir_full(IrList, xa_be_x64_fr_counted_p(Fr), NGcMin, NoguardP, MinGuard);
                        false -> [true]
                    end,
                    case al_null(al_car(Chk)) of
                        true -> xa_air_err(("Post-emission IR check failed in " ++ (Fname ++ (": " ++ xa_be_x64_join_errs(al_cdr(Chk))))));
                        false ->
                            xa_air_ok(
                                [
                                    IrList,
                                    NewCmod,
                                    [
                                        NVregs,
                                        NGcSlots,
                                        TotBytes,
                                        xa_air_ra_res_mode(RaRes),
                                        case al_truthy(CheckP) of
                                            true -> [xa_be_x64_fr_counted_p(Fr), NGcMin, NoguardP, MinGuard];
                                            false -> nil
                                        end
                                    ]
                                ]
                            )
                    end
            end
        end
    end.

%% Re-run the post-emission check on a checked function's peepholed IR, the instructions the assembler encodes, with
%% the frame facts its compile meta carries; nil when it passes, else the diagnostic (also when the facts are absent).
xa_be_x64_final_ir_err(Fname, Ir, Meta) ->
    Ca = xa_nth_safe(4, Meta),
    Chk = case (is_list(Ca) andalso Ca =/= []) of
        true -> xa_be_x64_check_ir_full(Ir, al_nth(0, Ca), al_nth(1, Ca), al_nth(2, Ca), al_nth(3, Ca));
        false -> [nil | ["no post-emission frame facts"]]
    end,
    case al_truthy(al_car(Chk)) of
        true -> nil;
        false -> ("Post-peephole IR check failed in " ++ (Fname ++ (": " ++ xa_be_x64_join_errs(al_cdr(Chk)))))
    end.

%% Lower one ABI-checked AIR-L function with optional module-wide single-value map `sv-m` and target descriptor `td`.
xa_be_x64_compile_fn_ra_sv_td(AirLFn0, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, SvM, Td, NogcFns) ->
    xa_be_x64_compile_fn_ra_sv_td_nhr(
        AirLFn0,
        FnLblMap,
        DataMap,
        Cmod,
        FastRaP,
        CheckP,
        Target,
        SvM,
        Td,
        NogcFns,
        local
    ).

%% Lower one ABI-checked AIR-L function with optional module-wide single-value map `sv-m`.
xa_be_x64_compile_fn_ra_sv(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, SvM) ->
    xa_be_x64_compile_fn_ra_sv_td(
        AirLFn,
        FnLblMap,
        DataMap,
        Cmod,
        FastRaP,
        CheckP,
        Target,
        SvM,
        nil,
        nil
    ).

%% Lower one ABI-checked AIR-L function: MIR build, full or fast RA, optional post-RA check, optimistic frameless
%% emission with automatic framed retry on negative-rbp access, and IR check.
xa_be_x64_compile_fn_ra(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target) ->
    xa_be_x64_compile_fn_ra_sv(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, nil).

%% Compile one AIR-L function to x86-64 IR using the default x86-64 RA target descriptor and caller-chosen check flags.
xa_be_x64_compile_fn_opts(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, CheckP) ->
    xa_be_x64_compile_fn_with_tgt(
        AirLFn,
        FnLblMap,
        DataMap,
        Cmod,
        FastRaP,
        CheckP,
        xa_air_ra_target_x64()
    ).

%% Compile one AIR-L function to x86-64 IR with post-RA and post-emission checks enabled.
xa_be_x64_compile_fn(AirLFn, FnLblMap, DataMap, Cmod, FastRaP) ->
    xa_be_x64_compile_fn_opts(AirLFn, FnLblMap, DataMap, Cmod, FastRaP, true).

%% Build a lookup map from AIR module `(data name kind payload)` entries for constant lowering.
xa_be_x64_build_data_map_loop(Entries, Dm) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> Dm;
        false ->
            D = al_car(Entries),
            xa_be_x64_build_data_map_loop(
                al_cdr(Entries),
                al_put(Dm, al_str(al_nth(0, D)), [al_str(al_nth(1, D)), al_nth(2, D)])
            )
    end.

%% `(qid . cm)` for the quote of data label `lbl`: one shared quote per `vec` or finite `f64` label so out-of-line
%% and every inlined `h.const` load the same `eq`-identical object; `pair`/`map` data get one per reference.
xa_be_x64_data_quote(Kind, Lbl, Payload, Cm) ->
    case ((Kind =:= "vec") orelse
        ((Kind =:= "f64") andalso
            is_float(Payload) andalso
            al_null(xa_be_x64_float_special_bits(al_str(Payload))))) of
        true ->
            Hit = xa_cmod_quote_lbl_get(Lbl, Payload, Cm),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xa_cmod_add_quote_lbl(Lbl, Payload, xa_be_x64_norm_qval(Payload), Cm);
                false -> al_cons(Hit, Cm)
            end;
        false -> xa_cmod_add_quote(xa_be_x64_norm_qval(Payload), Cm)
    end.

%% Compile each function with the same module facts, while threading updated intern tables and, for raw-ABI leaves,
%% the interprocedural clobber facts (`ipra`, see xa-be-x64-ipra-init) that later call sites in the module reuse. The
%% caller peepholes the returned IR, so checked builds also check that peepholed form (xa-be-x64-final-ir-err).
% local
xa_be_x64_compile_mod_loop_facts(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, SvM, NogcFns, NhrCtx, Ipra, Acc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> xa_air_ok([lists:reverse(Acc), Cmod]);
        false ->
            Res = xa_be_x64_compile_fn_with_facts_ipra(
                al_car(Funcs),
                FnLblMap,
                DataMap,
                Cmod,
                FastRaP,
                CheckP,
                Target,
                SvM,
                NogcFns,
                NhrCtx,
                case (Ipra =:= nil orelse Ipra =:= []) of
                    true -> nil;
                    false -> al_at(Ipra, 1)
                end
            ),
            case al_truthy(xa_air_err_p(Res)) of
                true -> Res;
                false ->
                    Payload = al_cdr(Res),
                    FnIr = al_nth(0, Payload),
                    Cmod1 = al_nth(1, Payload),
                    E = case al_truthy(CheckP) of
                        true ->
                            xa_be_x64_final_ir_err(
                                xa_air_fn_name(al_car(Funcs)),
                                xa_peephole_for_mod(FnIr, Cmod1),
                                al_nth(2, Payload)
                            );
                        false -> nil
                    end,
                    case al_truthy(E) of
                        true -> xa_air_err(E);
                        false ->
                            xa_be_x64_compile_mod_loop_facts(
                                al_cdr(Funcs),
                                FnLblMap,
                                DataMap,
                                Cmod1,
                                FastRaP,
                                CheckP,
                                Target,
                                SvM,
                                NogcFns,
                                NhrCtx,
                                xa_be_x64_ipra_record(Ipra, al_car(Funcs), FnIr),
                                al_cons(xa_be_x64_ipra_align(Ipra, al_car(Funcs), FnIr), Acc)
                            )
                    end
            end
    end.

%% Starts each raw module leaf that other module functions call on a 32-byte boundary (`align32`, op 191): small hot
%% leaves at a 48 mod 64 start measurably starve the front end; entry points called only from outside stay packed.
xa_be_x64_ipra_align(Ipra, Fn, Ir) ->
    case ((Ipra =:= nil orelse Ipra =:= []) orelse (not maps:is_key(xa_air_fn_name(Fn), al_at(Ipra, 3)))) of
        true -> Ir;
        false -> al_cons([191], Ir)
    end.

%% Compute the GC and no-heap-regs facts once for all functions supplied to the module backend.
xa_be_x64_compile_mod_loop_tgt_sv(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, SvM, Acc) ->
    NhrCtx = xa_be_x64_mk_nhr_ctx(Funcs, Target),
    xa_be_x64_compile_mod_loop_facts(
        Funcs,
        xa_be_x64_fpx_label_map(FnLblMap),
        DataMap,
        Cmod,
        FastRaP,
        CheckP,
        Target,
        SvM,
        xa_be_x64_compute_nogc_fns(Funcs),
        NhrCtx,
        case al_truthy(FastRaP) of
            true -> nil;
            false -> xa_be_x64_ipra_init(Funcs, NhrCtx)
        end,
        Acc
    ).

%% Compile every function in an AIR-L module sequentially using a hoisted target descriptor.
xa_be_x64_compile_mod_loop_tgt(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, Acc) ->
    xa_be_x64_compile_mod_loop_tgt_sv(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Target, nil, Acc).

%% Compile every function in an AIR-L module sequentially while threading updated cmod intern tables.
xa_be_x64_compile_mod_loop_opts(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, Acc) ->
    xa_be_x64_compile_mod_loop_tgt_sv(
        Funcs,
        FnLblMap,
        DataMap,
        Cmod,
        FastRaP,
        CheckP,
        xa_air_ra_target_x64(),
        xa_be_x64_compute_sv_lbls(Funcs, FnLblMap),
        Acc
    ).

%% Compile a module's function list with post-RA and post-emission checks enabled.
xa_be_x64_compile_mod_loop(Funcs, FnLblMap, DataMap, Cmod, FastRaP, Acc) ->
    xa_be_x64_compile_mod_loop_opts(Funcs, FnLblMap, DataMap, Cmod, FastRaP, true, Acc).

%% Verify and compile an entire AIR-L module to x86-64 IR lists with explicit privilege and check flags.
xa_be_x64_compile_mod_full_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP, VerifyP, CheckP) ->
    Vres = case al_truthy(VerifyP) of
        true -> xa_air_verify_mod_opts(AirLMod, AllowPrivP);
        false -> [true, nil]
    end,
    case al_null(al_nth(0, Vres)) of
        true -> xa_air_err(("AIR module verification failed: " ++ xa_be_x64_join_errs(al_nth(1, Vres))));
        false ->
            Dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(AirLMod), #{}),
            xa_be_x64_compile_mod_loop_opts(xa_air_mod_funcs(AirLMod), FnLblMap, Dm, Cmod, FastRaP, CheckP, nil)
    end.

%% Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
xa_be_x64_compile_mod_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP) ->
    xa_be_x64_compile_mod_full_opts(AirLMod, FnLblMap, Cmod, FastRaP, AllowPrivP, true, true).

%% Public entry point to verify and compile a standard (non-privileged) AIR-L module to x86-64 IR.
xa_be_x64_compile_mod(AirLMod, FnLblMap, Cmod, FastRaP) ->
    xa_be_x64_compile_mod_opts(AirLMod, FnLblMap, Cmod, FastRaP, nil).

%% Emit a verified AIR-L fixture as ELF64 so tests can inspect the module
%% backend (exercising module-wide nogc propagation).
% !caps: (!io !fs-rw)
xa_be_x64_nogc_fixture_cli() ->
    Args = xa_obj_cli_after_dd(sys_argv()),
    Parsed = xa_air_parse_str(read_file(al_car(Args))),
    Md = case al_truthy(xa_air_err_p(Parsed)) of
        true -> error(al_cdr(Parsed));
        false -> al_cdr(Parsed)
    end,
    Cm = xa_cmod_new(),
    R = xa_be_x64_compile_mod_opts(Md, #{}, Cm, nil, true),
    Irs = case al_truthy(xa_air_err_p(R)) of
        true -> error(al_cdr(R));
        false -> al_car(al_cdr(R))
    end,
    Code = xa_norm_insts(xa_obj_flatten_irs_rev(Irs, nil)),
    Defs = xa_obj_x64_collect_defs(Code, #{}),
    Exts = xa_obj_x64_collect_exts(Code, Defs, #{}, nil),
    Obj = xa_emit_x64_obj_bundle(Code, nil, 0, nil, Exts, nil),
    xa_obj_write_file(al_car(al_cdr(Args)), xa_obj_elf_emit(Obj)),
    0.

%% Compile an AIR-L module form + raw x86-64 driver + data forms into a standalone Linux x86-64 ELF64 binary.
xa_be_x64_emit_air_raw_elf(Forms) ->
    Pr = xa_air_parse_mod(al_car(Forms)),
    Unit = case (al_truthy(al_car(Pr)) andalso al_truthy(al_nth(3, Forms))) of
        true -> xa_air_rt_link_fixture(al_cdr(Pr));
        false -> al_cons(al_cdr(Pr), #{})
    end,
    Cr = case al_truthy(al_car(Pr)) of
        true -> xa_be_x64_compile_mod_opts(al_car(Unit), al_cdr(Unit), xa_cmod_new(), nil, true);
        false -> xa_air_err(("parse: " ++ al_str(al_cdr(Pr))))
    end,
    case al_truthy(xa_air_err_p(Cr)) of
        true -> error(("xa-be-x64-emit-air-raw-elf: " ++ al_str(al_cdr(Cr))));
        false ->
            Drv = xa_norm_insts(al_car(al_cdr(Forms))),
            Dat = xa_append_fast(
                xa_norm_insts(al_nth(2, Forms)),
                xa_norm_insts(lists:reverse(xa_cmod_xcmdata(al_nth(1, al_cdr(Cr)))))
            ),
            Code = xa_append_fast(Drv, xa_norm_insts(xa_obj_flatten_irs_rev(al_nth(0, al_cdr(Cr)), nil))),
            xa_emit_elf_packed(Code, Dat, 0)
    end.

%% Build the external-symbol map (host runtime name -> absolute address) from the `rt_jit_symtab` alist.
xa_be_x64_jit_ext_tbl(Symalist, Tbl) ->
    case (Symalist =:= nil orelse Symalist =:= []) of
        true -> Tbl;
        false ->
            Ent = al_car(Symalist),
            xa_be_x64_jit_ext_tbl(al_cdr(Symalist), al_put(Tbl, al_car(Ent), al_cdr(Ent)))
    end.

%% Seed the assembler's global label table with host symbols not shadowed by a unit-local label, so a forward
%% reference to a local definition can never be pre-bound to a same-named runtime address.
xa_be_x64_jit_seed_tbl(Symalist, LocalLbls, Tbl) ->
    case (Symalist =:= nil orelse Symalist =:= []) of
        true -> Tbl;
        false ->
            Ent = al_car(Symalist),
            xa_be_x64_jit_seed_tbl(
                al_cdr(Symalist),
                LocalLbls,
                case maps:is_key(al_car(Ent), LocalLbls) of
                    true -> Tbl;
                    false -> xa_lbl_put(al_car(Ent), al_cdr(Ent), Tbl)
                end
            )
    end.

%% Look up an external host symbol address, failing closed on names missing from `rt_jit_symtab`.
xa_be_x64_jit_lookup_ext(Sym, ExtTbl) ->
    Hit = maps:get(Sym, ExtTbl, nil),
    case (Hit =:= nil orelse Hit =:= []) of
        true -> error(("Unknown x86-64 JIT symbol: " ++ al_str(Sym)));
        false -> Hit
    end.

%% True iff a rel32/RIP-relative reference from anywhere inside the 32 MiB (+64 KiB) JIT buffer at `jitvbase`
%% reaches `addr` without signed 32-bit displacement overflow.
xa_be_x64_jit_rel32_safe_p(Addr, Jitvbase) ->
    (((Addr - (Jitvbase + 33619968)) >= -2147483648) andalso ((Addr - Jitvbase) =< 2147483647)).

%% Record every string label defined in a normalized IR/data list (numeric labels stay function-local).
xa_be_x64_jit_collect_lbls(Insts, Tbl) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Tbl;
        false ->
            Ins = al_car(Insts),
            case ((is_list(Ins) andalso Ins =/= []) andalso (al_car(Ins) =:= 0) andalso is_list(al_nth(1, Ins))) of
                true -> xa_be_x64_jit_collect_lbls(al_cdr(Insts), al_put(Tbl, al_nth(1, Ins), true));
                false -> xa_be_x64_jit_collect_lbls(al_cdr(Insts), Tbl)
            end
    end.

%% Record the string labels of every normalized function IR in `irs`.
xa_be_x64_jit_collect_irs_lbls(Irs, Tbl) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> Tbl;
        false -> xa_be_x64_jit_collect_irs_lbls(al_cdr(Irs), xa_be_x64_jit_collect_lbls(al_car(Irs), Tbl))
    end.

%% Add to `need` every string label that a label-referencing opcode in the normalized list `insts` names and the unit
%% does not define: `jmp`/`jmps`/`call`/`mov-ripr`/`quad-label` keep it in slot 1, `jcc`/`jccs`/`lea-rip`/`mov-rrip`
%% in slot 2 (exactly the forms `xa-be-x64-jit-rw-ins` and `xa-be-x64-jit-rewrite-data` resolve against the host).
xa_be_x64_jit_need_lbls(Insts, LocalLbls, Need) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Need;
        false ->
            Ins = al_car(Insts),
            Lbl = case al_car(Ins) of
                AlCase_1 when AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 9; AlCase_1 =:= 17; AlCase_1 =:= 47 -> al_nth(1, Ins);
                AlCase_2 when AlCase_2 =:= 5; AlCase_2 =:= 6; AlCase_2 =:= 15; AlCase_2 =:= 16; AlCase_2 =:= 180 -> al_nth(2, Ins);
                _ -> nil
            end,
            xa_be_x64_jit_need_lbls(
                al_cdr(Insts),
                LocalLbls,
                case (is_list(Lbl) andalso (not maps:is_key(Lbl, LocalLbls)) andalso (not maps:is_key(Lbl, Need))) of
                    true -> al_put(Need, Lbl, true);
                    false -> Need
                end
            )
    end.

%% Collect the external labels referenced by every normalized function IR in `irs`.
xa_be_x64_jit_need_irs(Irs, LocalLbls, Need) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> Need;
        false ->
            xa_be_x64_jit_need_irs(
                al_cdr(Irs),
                LocalLbls,
                xa_be_x64_jit_need_lbls(al_car(Irs), LocalLbls, Need)
            )
    end.

%% Bind the host symbols a unit references to their `rt_jit_symtab` addresses in one pass over the alist. Only names in
%% `need` are inserted (a later duplicate wins, as in a full-table build), so a unit pays one hash probe per host
%% symbol instead of two full 1,100+ entry map builds; the result is both the external table and the assembler seed.
xa_be_x64_jit_ext_need(Symalist, Need, Tbl) ->
    case (Symalist =:= nil orelse Symalist =:= []) of
        true -> Tbl;
        false ->
            Ent = al_car(Symalist),
            xa_be_x64_jit_ext_need(
                al_cdr(Symalist),
                Need,
                case maps:is_key(al_car(Ent), Need) of
                    true -> al_put(Tbl, al_car(Ent), al_cdr(Ent));
                    false -> Tbl
                end
            )
    end.

%% Normalize every function IR in `irs` to numeric opcodes, preserving order.
xa_be_x64_jit_norm_irs(Irs, Acc) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_x64_jit_norm_irs(al_cdr(Irs), al_cons(xa_norm_insts(al_car(Irs)), Acc))
    end.

%% External target of a label operand: a string label not defined by the unit itself, else nil.
xa_be_x64_jit_ext_target(Lbl, LocalLbls) ->
    case (is_list(Lbl) andalso (not maps:is_key(Lbl, LocalLbls))) of
        true -> Lbl;
        false -> nil
    end.

%% Clear the hot and cold code accumulators of an xa-cmod. Plain functions stand in for `xa-cmod-upd` here: that
%% macro is defined in a later module, which the single-pass Stage-0 VM cannot expand inside this file.
xa_be_x64_cmod_reset_code(Mod) ->
    [nil | al_cons(nil, al_cdr(al_cdr(Mod)))].

%% Clear only the hot code accumulator of an xa-cmod, keeping its cold code, id counter, and metadata.
xa_be_x64_cmod_reset_hot(Mod) ->
    al_cons(nil, al_cdr(Mod)).

%% Set the pure flag (metadata slot 20) and `xcmo2` (slot 21) of an xa-cmod, as for sandboxed JIT modules.
xa_be_x64_cmod_set_pure_o2(Mod, O2val) ->
    xa_cmod_with_v(Mod, al_put(al_put(al_cdr(al_cdr(al_cdr(Mod))), 20, true), 21, O2val)).

%% First veneer id at or after `id` whose `.Ljit_ven_<id>` label collides with no unit-local or external label.
xa_be_x64_jit_free_ven_id(Id, LocalLbls, ExtTbl) ->
    Vlbl = (".Ljit_ven_" ++ al_str(Id)),
    case (maps:is_key(Vlbl, LocalLbls) orelse maps:is_key(Vlbl, ExtTbl)) of
        true -> xa_be_x64_jit_free_ven_id(al_wrap((Id + 1)), LocalLbls, ExtTbl);
        false -> Id
    end.

%% Return (label next-id ven-map ven-rev) for the deduplicated register-free far veneer
%% `jmp qword ptr [rip + 2]; ud2; .quad addr` (`FF 25 02 00 00 00 0F 0B` = 796855659068007935 LE + 8-byte addr).
%% Preserves every GPR (including r11 live into rt_tail_guard / rt_tail_guard_chk), flags, and stack.
xa_be_x64_jit_add_veneer(Sym, Jc, NextId, VenMap, VenRev) ->
    Hit = maps:get(Sym, VenMap, nil),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> [Hit, NextId, VenMap, VenRev];
        false ->
            Addr = xa_be_x64_jit_lookup_ext(Sym, al_nth(1, Jc)),
            Vid = xa_be_x64_jit_free_ven_id(NextId, al_nth(0, Jc), al_nth(1, Jc)),
            Vlbl = (".Ljit_ven_" ++ al_str(Vid)),
            VenRev2 = [[46, Addr] | [[46, 796855659068007935] | al_cons([0, Vlbl], VenRev)]],
            [Vlbl, al_wrap((Vid + 1)), al_put(VenMap, Sym, Vlbl), VenRev2]
    end.

%% Rewrite one branch (`op`/`cc` prefix + external `ext`) as a rel32 form when near, else through a far veneer;
%% short rel8 forms are widened since external targets are never within rel8 range.
xa_be_x64_jit_rw_branch(Wop, Cc, Ext, Jc, NextId, VenMap, VenRev, Acc) ->
    Addr = xa_be_x64_jit_lookup_ext(Ext, al_nth(1, Jc)),
    case al_truthy(xa_be_x64_jit_rel32_safe_p(Addr, al_nth(2, Jc))) of
        true ->
            [
                al_cons(case (Cc =:= nil orelse Cc =:= []) of
                    true -> [Wop, Ext];
                    false -> [Wop, Cc, Ext]
                end, Acc),
                NextId,
                VenMap,
                VenRev
            ];
        false ->
            Vr = xa_be_x64_jit_add_veneer(Ext, Jc, NextId, VenMap, VenRev),
            Vlbl = al_nth(0, Vr),
            [
                al_cons(case (Cc =:= nil orelse Cc =:= []) of
                    true -> [Wop, Vlbl];
                    false -> [Wop, Cc, Vlbl]
                end, Acc),
                al_nth(1, Vr),
                al_nth(2, Vr),
                al_nth(3, Vr)
            ]
    end.

%% Rewrite one normalized instruction against the JIT link context `jc` = (local-lbls ext-tbl jitvbase), returning
%% (acc next-id ven-map ven-rev): far `lea-rip`/`mov-rrip` become `movabs` (+ load), far `mov-ripr` stores go
%% through r11, and external `quad-label` words become absolute quads.
xa_be_x64_jit_rw_ins(Ins, Jc, NextId, VenMap, VenRev, Acc) ->
    Op = al_car(Ins),
    LocalLbls = al_nth(0, Jc),
    ExtTbl = al_nth(1, Jc),
    Jitvbase = al_nth(2, Jc),
    case ((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 9)) of
        true -> Ext = xa_be_x64_jit_ext_target(al_nth(1, Ins), LocalLbls),
        case (Ext =:= nil orelse Ext =:= []) of
            true -> [al_cons(Ins, Acc), NextId, VenMap, VenRev];
            false ->
                xa_be_x64_jit_rw_branch(
                    case (Op =:= 9) of
                        true -> 9;
                        false -> 7
                    end,
                    nil,
                    Ext,
                    Jc,
                    NextId,
                    VenMap,
                    VenRev,
                    Acc
                )
        end;
        false -> case ((Op =:= 5) orelse (Op =:= 6)) of
            true -> Ext_1 = xa_be_x64_jit_ext_target(al_nth(2, Ins), LocalLbls),
            case (Ext_1 =:= nil orelse Ext_1 =:= []) of
                true -> [al_cons(Ins, Acc), NextId, VenMap, VenRev];
                false -> xa_be_x64_jit_rw_branch(5, al_nth(1, Ins), Ext_1, Jc, NextId, VenMap, VenRev, Acc)
            end;
            false -> case ((Op =:= 15) orelse (Op =:= 16)) of
                true -> Ext_2 = xa_be_x64_jit_ext_target(al_nth(2, Ins), LocalLbls),
                case (Ext_2 =:= nil orelse Ext_2 =:= []) of
                    true -> [al_cons(Ins, Acc), NextId, VenMap, VenRev];
                    false ->
                        Addr = xa_be_x64_jit_lookup_ext(Ext_2, ExtTbl),
                        Reg = al_nth(1, Ins),
                        case al_truthy(xa_be_x64_jit_rel32_safe_p(Addr, Jitvbase)) of
                            true -> [al_cons(Ins, Acc), NextId, VenMap, VenRev];
                            false -> case (Op =:= 15) of
                                true -> [al_cons([4, Reg, Addr], Acc), NextId, VenMap, VenRev];
                                false -> [[[2, Reg, Reg, 0] | al_cons([4, Reg, Addr], Acc)], NextId, VenMap, VenRev]
                            end
                        end
                end;
                false -> case (Op =:= 17) of
                    true -> Ext_3 = xa_be_x64_jit_ext_target(al_nth(1, Ins), LocalLbls),
                    case (Ext_3 =:= nil orelse Ext_3 =:= []) of
                        true -> [al_cons(Ins, Acc), NextId, VenMap, VenRev];
                        false ->
                            Addr_1 = xa_be_x64_jit_lookup_ext(Ext_3, ExtTbl),
                            Reg_1 = al_nth(2, Ins),
                            case al_truthy(xa_be_x64_jit_rel32_safe_p(Addr_1, Jitvbase)) of
                                true -> [al_cons(Ins, Acc), NextId, VenMap, VenRev];
                                false -> case (Reg_1 =:= 11) of
                                    true -> error("x86-64 JIT far mov-ripr from r11 unsupported");
                                    false -> [[[3, 11, 0, Reg_1] | al_cons([4, 11, Addr_1], Acc)], NextId, VenMap, VenRev]
                                end
                            end
                    end;
                    false -> case (Op =:= 180) of
                        true -> Ext_4 = xa_be_x64_jit_ext_target(al_nth(2, Ins), LocalLbls),
                        case (Ext_4 =:= nil orelse Ext_4 =:= []) of
                            true -> [al_cons(Ins, Acc), NextId, VenMap, VenRev];
                            false ->
                                Addr_2 = xa_be_x64_jit_lookup_ext(Ext_4, ExtTbl),
                                Reg_2 = al_nth(1, Ins),
                                case al_truthy(xa_be_x64_jit_rel32_safe_p(Addr_2, Jitvbase)) of
                                    true -> [al_cons(Ins, Acc), NextId, VenMap, VenRev];
                                    false -> [[[81, Reg_2, 11, 0] | al_cons([4, 11, Addr_2], Acc)], NextId, VenMap, VenRev]
                                end
                        end;
                        false -> case (Op =:= 47) of
                            true -> Ext_5 = xa_be_x64_jit_ext_target(al_nth(1, Ins), LocalLbls),
                            case (Ext_5 =:= nil orelse Ext_5 =:= []) of
                                true -> [al_cons(Ins, Acc), NextId, VenMap, VenRev];
                                false -> [al_cons([46, xa_be_x64_jit_lookup_ext(Ext_5, ExtTbl)], Acc), NextId, VenMap, VenRev]
                            end;
                            false -> [al_cons(Ins, Acc), NextId, VenMap, VenRev]
                        end
                    end
                end
            end
        end
    end.

%% Rewrite normalized function IR, threading veneer state only for opcodes with possible external references.
xa_be_x64_jit_rw_loop(Insts, Jc, NextId, VenMap, VenRev, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> [lists:reverse(Acc), NextId, VenMap, VenRev];
        false ->
            Ins = al_car(Insts),
            case al_car(Ins) of
                AlCase_1 when AlCase_1 =:= 5; AlCase_1 =:= 6; AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 9; AlCase_1 =:= 15; AlCase_1 =:= 16; AlCase_1 =:= 17; AlCase_1 =:= 47; AlCase_1 =:= 180 -> R = xa_be_x64_jit_rw_ins(Ins, Jc, NextId, VenMap, VenRev, Acc),
                xa_be_x64_jit_rw_loop(al_cdr(Insts), Jc, al_nth(1, R), al_nth(2, R), al_nth(3, R), al_nth(0, R));
                _ -> xa_be_x64_jit_rw_loop(al_cdr(Insts), Jc, NextId, VenMap, VenRev, al_cons(Ins, Acc))
            end
    end.

%% Resolve external `quad-label` words in JIT data to absolute host addresses (all data references are absolute).
xa_be_x64_jit_rewrite_data(Dforms, LocalLbls, ExtTbl, Acc) ->
    case (Dforms =:= nil orelse Dforms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Dforms),
            Ext = case (al_car(Ins) =:= 47) of
                true -> xa_be_x64_jit_ext_target(al_nth(1, Ins), LocalLbls);
                false -> nil
            end,
            xa_be_x64_jit_rewrite_data(
                al_cdr(Dforms),
                LocalLbls,
                ExtTbl,
                al_cons(case (Ext =:= nil orelse Ext =:= []) of
                    true -> Ins;
                    false -> [46, xa_be_x64_jit_lookup_ext(Ext, ExtTbl)]
                end, Acc)
            )
    end.

%% Rewrite and stream each function IR into `sst` (per-function numeric label scopes), threading veneer state;
%% returns (sst next-id ven-map ven-rev).
xa_be_x64_jit_stream_irs(Irs, Jc, NextId, VenMap, VenRev, Sst) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> [Sst, NextId, VenMap, VenRev];
        false ->
            Rw = xa_be_x64_jit_rw_loop(al_car(Irs), Jc, NextId, VenMap, VenRev, nil),
            xa_be_x64_jit_stream_irs(
                al_cdr(Irs),
                Jc,
                al_nth(1, Rw),
                al_nth(2, Rw),
                al_nth(3, Rw),
                xa_stream_add_fn_ir(al_nth(0, Rw), al_nth(2, Jc), Sst)
            )
    end.

%% Link user, init, and top-level IR plus data into a W^X JIT package at `jitvbase`: user functions precede
%% `xa_init_program` (the backtrace symbolization bound), top-level code and far veneers follow it. The host-symbol
%% table holds only the externals the unit references (per call, so nothing is shared or stale across threads or
%% units); it doubles as the assembler seed since no referenced external is a unit-local label.
xa_be_x64_emit_jit(UIrs, InitIr, TopIrs, Udata, Symalist, Jitvbase) ->
    UN = xa_be_x64_jit_norm_irs(UIrs, nil),
    InitN = xa_norm_insts(InitIr),
    TopN = xa_be_x64_jit_norm_irs(TopIrs, nil),
    UdataN = xa_norm_insts(Udata),
    LocalLbls = begin
        _Th1 = #{},
        _Th2 = xa_be_x64_jit_collect_irs_lbls(UN, _Th1),
        _Th3 = xa_be_x64_jit_collect_lbls(InitN, _Th2),
        _Th4 = xa_be_x64_jit_collect_irs_lbls(TopN, _Th3),
        xa_be_x64_jit_collect_lbls(UdataN, _Th4)
    end,
    Need = begin
        _Th1_1 = #{},
        _Th2_1 = xa_be_x64_jit_need_irs(UN, LocalLbls, _Th1_1),
        _Th3_1 = xa_be_x64_jit_need_lbls(InitN, LocalLbls, _Th2_1),
        _Th4_1 = xa_be_x64_jit_need_irs(TopN, LocalLbls, _Th3_1),
        xa_be_x64_jit_need_lbls(UdataN, LocalLbls, _Th4_1)
    end,
    ExtTbl = case (al_len(Need) =:= 0) of
        true -> #{};
        false -> xa_be_x64_jit_ext_need(Symalist, Need, #{})
    end,
    Jc = [LocalLbls, ExtTbl, Jitvbase],
    Sst0 = xa_stream_new(0, ExtTbl),
    R1 = xa_be_x64_jit_stream_irs(UN, Jc, 0, #{}, nil, Sst0),
    R2 = xa_be_x64_jit_stream_irs([InitN], Jc, al_nth(1, R1), al_nth(2, R1), al_nth(3, R1), al_nth(0, R1)),
    R3 = xa_be_x64_jit_stream_irs(TopN, Jc, al_nth(1, R2), al_nth(2, R2), al_nth(3, R2), al_nth(0, R2)),
    VenRev = al_nth(3, R3),
    Sst4 = case (VenRev =:= nil orelse VenRev =:= []) of
        true -> al_nth(0, R3);
        false -> xa_stream_add_ir(lists:reverse(VenRev), Jitvbase, al_nth(0, R3))
    end,
    xa_stream_finish_jit(Sst4, xa_be_x64_jit_rewrite_data(UdataN, LocalLbls, ExtTbl, nil), Jitvbase).

%% Synthesize the JIT unit's `xa_init_program`: frame-sized gs:[504] stack check, sandbox fuel tick, counted frame,
%% symbol/bigint/quote init, the rt_w2s_jit_init_freeze hook (non-sandbox units: a multicore CLI unit's constants go
%% to the perm heap before any top-level form runs), then a call to the post-init top-level function (no standalone
%% const freeze or sandbox-worker skip: those belong to the host binary); returns (cmod . peepholed-ir).
xa_be_x64_jit_init_program_ir(Cmod, TopFn, FnLblMap) ->
    Initregs = [3, 14, 15],
    Ctx0 = make_xa_fnctx("", "", nil, nil, 0, 0, nil, nil, nil, nil, nil, Initregs, 0, nil),
    Qmod0 = xa_be_x64_cmod_reset_code(Cmod),
    Rq = xa_init_quotes_loop(lists:reverse(xa_cmod_xcmquos(Qmod0)), Ctx0, Qmod0),
    Qmod1 = al_cdr(Rq),
    Quocode = lists:reverse(xa_cmod_xcmcode(Qmod1)),
    Smod2 = xa_be_x64_cmod_reset_hot(Qmod1),
    Objpfx = xa_cmod_xcmobjpfx(Smod2),
    Nslots0 = al_wrap((3 + xa_fnctx_xfcmaxslot(al_car(Rq)))),
    Nslots = case ((Nslots0 band 1) =:= 0) of
        true -> al_wrap((Nslots0 + 1));
        false -> Nslots0
    end,
    SbP = xa_cmod_sandbox_p(Smod2),
    _SbFchk = case (al_truthy(SbP) andalso (Nslots > 4096)) of
        true -> error("Sandbox frame size limit exceeded");
        false -> true
    end,
    SgSt = xa_be_x64_emit_stack_guard(
        al_wrap((8 * al_wrap((Nslots + 4)))),
        [[[0, "xa_init_program"]], nil, Smod2]
    ),
    B0 = al_nth(0, SgSt),
    Smod3 = al_nth(2, SgSt),
    B1 = case al_truthy(SbP) of
        true -> xa_asm(B0, mov_rgs(11, 328), sub_ri(11, 1), mov_gsr(328, 11), jcc("l", "rt_sandbox_fuel_err"));
        false -> B0
    end,
    B2 = xa_rt_pro_with(Nslots, 0, B1),
    B3 = xa_init_syms_buf(lists:reverse(xa_cmod_xcmsymord(Smod3)), Objpfx, B2),
    B4 = xa_init_bigs_buf(lists:reverse(xa_cmod_xcmbigord(Smod3)), Objpfx, B3),
    B5 = xa_rev_prepend(Quocode, B4),
    B5f = case al_truthy(SbP) of
        true -> B5;
        false -> xa_asm(B5, call("rt_w2s_jit_init_freeze"))
    end,
    B6 = case al_null(xa_cmod_xcmtops(Smod3)) of
        true -> B5f;
        false -> xa_asm(B5f, call(xa_be_x64_fn_lbl(TopFn, FnLblMap)))
    end,
    B7 = xa_rt_epi_onto(B6),
    al_cons(Smod3, xa_peephole_for_mod(lists:reverse(B7), Smod3)).

%% Compile AIR-L functions to peepholed x86-64 IR lists one after another (`o2-peep-p`: the AOT O2 peephole used for
%% non-sandbox user code, else the module peephole), threading cmod intern tables; returns (irs . cmod).
xa_be_x64_jit_compile_irs_seq(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, O2PeepP, Target, NogcFns, NhrCtx, Acc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> al_cons(lists:reverse(Acc), Cmod);
        false ->
            Res = xa_be_x64_compile_fn_with_facts_nhr(
                al_car(Funcs),
                FnLblMap,
                DataMap,
                Cmod,
                FastRaP,
                CheckP,
                Target,
                nil,
                NogcFns,
                NhrCtx
            ),
            case al_truthy(xa_air_err_p(Res)) of
                true -> error(al_cdr(Res));
                false ->
                    Payload = al_cdr(Res),
                    Cmod1 = xa_be_x64_cmod_reset_hot(al_nth(1, Payload)),
                    Ir = al_nth(0, Payload),
                    Opt = case al_truthy(O2PeepP) of
                        true -> xa_peephole_o2(Ir);
                        false -> xa_peephole_for_mod(Ir, Cmod1)
                    end,
                    xa_be_x64_jit_compile_irs_seq(
                        al_cdr(Funcs),
                        FnLblMap,
                        DataMap,
                        Cmod1,
                        FastRaP,
                        CheckP,
                        O2PeepP,
                        Target,
                        NogcFns,
                        NhrCtx,
                        al_cons(Opt, Acc)
                    )
            end
    end.

%% Label-id span reserved for each parallel JIT codegen chunk (chunk k counts up from `id0 + (k+1) * span`), so worker
%% labels never collide; a chunk that would outgrow it fails closed in `xa-be-x64-jit-par-merge`.
xa_be_x64_jit_par_span() ->
    10000000.

%% Worker cmod for one chunk: the fork-time module (its intern maps resolve what earlier code interned) with empty code,
%% cold code, intern order lists, quotes and data, and the chunk's private label-id base.
xa_be_x64_jit_par_cmod(Mod, BaseId) ->
    V = al_cdr(al_cdr(al_cdr(Mod))),
    [nil | [nil | al_cons(BaseId, al_put(al_put(al_put(al_put(al_put(V, 7, nil), 9, nil), 11, nil), 12, nil), 13, nil))]].

%% `pmap-vec` worker: compile one contiguous chunk of functions in order, exactly as the sequential loop would from the
%% fork-time module; returns #(irs symord strord bigord quos data cold base-id final-id), the lists holding only
%% what the chunk added (newest first).
xa_be_x64_jit_par_chunk(Task) ->
    R = xa_be_x64_jit_compile_irs_seq(
        al_at(Task, 1),
        al_at(Task, 3),
        al_at(Task, 4),
        al_at(Task, 2),
        al_at(Task, 5),
        al_at(Task, 6),
        al_at(Task, 7),
        xa_air_ra_target_x64(),
        al_at(Task, 8),
        al_at(Task, 9),
        nil
    ),
    Cm = al_cdr(R),
    al_vec([
        al_car(R),
        xa_cmod_xcmsymord(Cm),
        xa_cmod_xcmstrord(Cm),
        xa_cmod_xcmbigord(Cm),
        xa_cmod_xcmquos(Cm),
        xa_cmod_xcmdata(Cm),
        xa_cmod_xcmcold(Cm),
        al_at(Task, 0),
        xa_cmod_xcmid(Cm)
    ]).

%% Build the contiguous, order-preserving chunk tasks from the chunk lists of `xa-be-x64-jit-par-split`.
xa_be_x64_jit_par_tasks(Chunks, K, Id0, Cmod, FnLblMap, DataMap, FastRaP, CheckP, O2PeepP, NogcFns, NhrCtx, Acc) ->
    case (Chunks =:= nil orelse Chunks =:= []) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Base = al_wrap((Id0 + al_wrap((al_wrap((K + 1)) * xa_be_x64_jit_par_span())))),
            xa_be_x64_jit_par_tasks(
                al_cdr(Chunks),
                al_wrap((K + 1)),
                Id0,
                Cmod,
                FnLblMap,
                DataMap,
                FastRaP,
                CheckP,
                O2PeepP,
                NogcFns,
                NhrCtx,
                al_cons(al_vec([
                    Base,
                    al_car(Chunks),
                    xa_be_x64_jit_par_cmod(Cmod, Base),
                    FnLblMap,
                    DataMap,
                    FastRaP,
                    CheckP,
                    O2PeepP,
                    NogcFns,
                    NhrCtx
                ]), Acc)
            )
    end.

%% Codegen cost proxy of one AIR-L function: its instruction count plus one per block.
xa_be_x64_jit_fn_weight_loop(Blks, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_be_x64_jit_fn_weight_loop(
                Blks,
                al_wrap((I + 1)),
                N,
                al_wrap((Acc + al_wrap((1 + xa_air_v_ninsts(xa_air_blk_insts(xa_air_v_blk_at(Blks, I)))))))
            )
    end.

%% Weights of `funcs` in order.
xa_be_x64_jit_fn_weights(Funcs, Acc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Blks = xa_air_fn_blocks(al_car(Funcs)),
            xa_be_x64_jit_fn_weights(
                al_cdr(Funcs),
                al_cons(xa_be_x64_jit_fn_weight_loop(Blks, 0, xa_air_v_nblks(Blks), 0), Acc)
            )
    end.

%% Index of the first chunk boundary `j*wt/k` (j <= k) that cumulative weight `c` has not reached.
xa_be_x64_jit_par_next_j(C, K, Wt, J) ->
    case ((J < K) andalso (al_wrap((C * K)) >= al_wrap((J * Wt)))) of
        true -> xa_be_x64_jit_par_next_j(C, K, Wt, al_wrap((J + 1)));
        false -> J
    end.

%% Cut `funcs` (weights `ws`, total `wt`) into at most `k` contiguous non-empty chunks of about `wt/k` weight each,
%% closing a chunk once the running weight `c` passes the next boundary; deterministic in the input alone.
xa_be_x64_jit_par_split(Funcs, Ws, K, Wt, C, J, Cur, Acc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true ->
            lists:reverse(case (Cur =:= nil orelse Cur =:= []) of
    true -> Acc;
    false -> al_cons(lists:reverse(Cur), Acc)
end);
        false ->
            C1 = al_wrap((C + al_car(Ws))),
            Cur1 = al_cons(al_car(Funcs), Cur),
            case ((J < K) andalso (al_wrap((C1 * K)) >= al_wrap((J * Wt)))) of
                true ->
                    xa_be_x64_jit_par_split(
                        al_cdr(Funcs),
                        al_cdr(Ws),
                        K,
                        Wt,
                        C1,
                        xa_be_x64_jit_par_next_j(C1, K, Wt, J),
                        nil,
                        al_cons(lists:reverse(Cur1), Acc)
                    );
                false -> xa_be_x64_jit_par_split(al_cdr(Funcs), al_cdr(Ws), K, Wt, C1, J, Cur1, Acc)
            end
    end.

%% Sum of a weight list.
xa_be_x64_jit_sum(Ws, Acc) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> Acc;
        false -> xa_be_x64_jit_sum(al_cdr(Ws), al_wrap((Acc + al_car(Ws))))
    end.

%% Fold one chunk's new intern entries (`fwd`, oldest first) into the module table `tbl` and order list `mord`: a key
%% that an earlier chunk already interned keeps the module's id, and the chunk's label (`pfx` + id) for it is mapped to
%% the module label in `ren`, exactly the dedup a sequential compile performs; returns (tbl mord ren).
xa_be_x64_jit_par_merge_ord(Fwd, Pfx, Mod, Tbl, Mord, Ren) ->
    case (Fwd =:= nil orelse Fwd =:= []) of
        true -> [Tbl, Mord, Ren];
        false ->
            It = al_car(Fwd),
            Hit = xa_sb_get_val(al_cdr(It), Tbl),
            case (Hit =:= nil orelse Hit =:= []) of
                true ->
                    xa_be_x64_jit_par_merge_ord(
                        al_cdr(Fwd),
                        Pfx,
                        Mod,
                        xa_sb_put(al_cdr(It), al_car(It), Tbl),
                        al_cons(It, Mord),
                        Ren
                    );
                false ->
                    xa_be_x64_jit_par_merge_ord(
                        al_cdr(Fwd),
                        Pfx,
                        Mod,
                        Tbl,
                        Mord,
                        al_put(Ren, xa_obj_sym(Pfx, al_car(It), Mod), xa_obj_sym(Pfx, Hit, Mod))
                    )
            end
    end.

%% The renamed label operand of one IR instruction (label-bearing opcodes as in `xa-be-x64-jit-need-lbls`, symbolic or
%% numeric), or nil when it carries no label from `ren`.
xa_be_x64_jit_par_ren_lbl(Ins, Ren) ->
    Op = case is_number(al_car(Ins)) of
        true -> al_car(Ins);
        false -> xa_op_id(al_car(Ins))
    end,
    case Op of
        AlCase_1 when AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 9; AlCase_1 =:= 17; AlCase_1 =:= 47 -> maps:get(al_nth(1, Ins), Ren, nil);
        AlCase_2 when AlCase_2 =:= 5; AlCase_2 =:= 6; AlCase_2 =:= 15; AlCase_2 =:= 16 -> maps:get(al_nth(2, Ins), Ren, nil);
        _ -> nil
    end.

%% True when some instruction of `insts` references a label renamed in `ren`.
xa_be_x64_jit_par_ren_hit_p(Insts, Ren) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> nil;
        false -> case al_null(xa_be_x64_jit_par_ren_lbl(al_car(Insts), Ren)) of
            true -> xa_be_x64_jit_par_ren_hit_p(al_cdr(Insts), Ren);
            false -> true
        end
    end.

%% Rewrite the label operands of `insts` through `ren` (renamed instructions come out in numeric-opcode form).
xa_be_x64_jit_par_ren_insts(Insts, Ren, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Insts),
            Nl = xa_be_x64_jit_par_ren_lbl(Ins, Ren),
            Op = case is_number(al_car(Ins)) of
                true -> al_car(Ins);
                false -> xa_op_id(al_car(Ins))
            end,
            xa_be_x64_jit_par_ren_insts(
                al_cdr(Insts),
                Ren,
                al_cons(case (Nl =:= nil orelse Nl =:= []) of
                    true -> Ins;
                    false -> case al_truthy(case Op of
                        AlCase_1 when AlCase_1 =:= 7; AlCase_1 =:= 8; AlCase_1 =:= 9; AlCase_1 =:= 17; AlCase_1 =:= 47 -> true;
                        _ -> nil
                    end) of
                        true -> [Op | al_cons(Nl, al_cdr(al_cdr(Ins)))];
                        false -> [Op | [al_nth(1, Ins) | al_cons(Nl, al_cdr(al_cdr(al_cdr(Ins))))]]
                    end
                end, Acc)
            )
    end.

%% Apply `ren` to each function IR of a chunk, copying only the IRs that reference a renamed label.
xa_be_x64_jit_par_ren_irs(Irs, Ren, Acc) ->
    case (Irs =:= nil orelse Irs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_be_x64_jit_par_ren_irs(
                al_cdr(Irs),
                Ren,
                al_cons(case al_truthy(xa_be_x64_jit_par_ren_hit_p(al_car(Irs), Ren)) of
                    true -> xa_be_x64_jit_par_ren_insts(al_car(Irs), Ren, nil);
                    false -> al_car(Irs)
                end, Acc)
            )
    end.

%% Merge chunk results in chunk order into the fork-time module `mod`: intern entries are deduplicated and renamed as
%% above, quotes, data and cold code are prepended chunk by chunk, so the module and every IR match what the
%% sequential loop produces up to label names; returns (irs . cmod) with the id counter past every chunk's span.
xa_be_x64_jit_par_merge(ResVec, Idx, Mod, Syms, Symord, Strs, Strord, Bigs, Bigord, Quos, Data, Cold, IrsRev) ->
    case (Idx >= al_len(ResVec)) of
        true ->
            V = al_cdr(al_cdr(al_cdr(Mod))),
            [lists:reverse(IrsRev) | [nil | [Cold | al_cons(al_wrap((xa_cmod_xcmid(Mod) + al_wrap((al_wrap((Idx + 1)) * xa_be_x64_jit_par_span())))), al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(V, 6, Syms), 7, Symord), 8, Strs), 9, Strord), 10, Bigs), 11, Bigord), 12, Quos), 13, Data))]]];
        false ->
            Res = al_at(ResVec, Idx),
            case (al_at(Res, 8) >= al_wrap((al_at(Res, 7) + xa_be_x64_jit_par_span()))) of
                true -> error("x86-64 JIT parallel codegen: chunk label-id span exhausted");
                false ->
                    Ms = xa_be_x64_jit_par_merge_ord(lists:reverse(al_at(Res, 1)), "xsym_", Mod, Syms, Symord, #{}),
                    Mt = xa_be_x64_jit_par_merge_ord(lists:reverse(al_at(Res, 2)), "xstr_", Mod, Strs, Strord, al_nth(2, Ms)),
                    Mb = xa_be_x64_jit_par_merge_ord(lists:reverse(al_at(Res, 3)), "xbig_", Mod, Bigs, Bigord, al_nth(2, Mt)),
                    Ren = al_nth(2, Mb),
                    DupP = (al_len(Ren) > 0),
                    Cirs = case al_truthy(DupP) of
                        true -> xa_be_x64_jit_par_ren_irs(al_at(Res, 0), Ren, nil);
                        false -> al_at(Res, 0)
                    end,
                    Cdata = case al_truthy(DupP) of
                        true -> xa_be_x64_jit_par_ren_insts(al_at(Res, 5), Ren, nil);
                        false -> al_at(Res, 5)
                    end,
                    xa_be_x64_jit_par_merge(
                        ResVec,
                        al_wrap((Idx + 1)),
                        Mod,
                        al_nth(0, Ms),
                        al_nth(1, Ms),
                        al_nth(0, Mt),
                        al_nth(1, Mt),
                        al_nth(0, Mb),
                        al_nth(1, Mb),
                        xa_append_fast(al_at(Res, 4), Quos),
                        xa_append_fast(Cdata, Data),
                        xa_append_fast(al_at(Res, 6), Cold),
                        xa_rev_prepend(Cirs, IrsRev)
                    )
            end
    end.

%% Compile `n` (>= the parallel threshold) non-sandbox functions as up to `k` weight-balanced contiguous chunks over
%% `pmap-vec` (the pool claims chunks dynamically; the runtime runs them inline inside an `xa-jit-call`, a sandbox or a
%% non-main thread), then merge them deterministically. Quoted data labels are registered on the parent module first,
%% so chunks never build a second quote object for a label another chunk also references.
xa_be_x64_jit_par_compile_irs(Funcs, N, FnLblMap, DataMap, Cmod0, FastRaP, CheckP, O2PeepP) ->
    Cmod = xa_cmod_prereg_quote_dm(DataMap, Cmod0),
    Ws = xa_be_x64_jit_fn_weights(Funcs, nil),
    K = xa_be_x64_jit_par_nchunks(N),
    Chunks = xa_be_x64_jit_par_split(Funcs, Ws, K, xa_be_x64_jit_sum(Ws, 0), 0, 1, nil, nil),
    Tasks = xa_be_x64_jit_par_tasks(
        Chunks,
        0,
        xa_cmod_xcmid(Cmod),
        Cmod,
        FnLblMap,
        DataMap,
        FastRaP,
        CheckP,
        O2PeepP,
        xa_be_x64_compute_nogc_fns(Funcs),
        xa_be_x64_mk_nhr_ctx(Funcs, xa_air_ra_target_x64()),
        nil
    ),
    ResVec = pmap_vec(fun xa_be_x64_jit_par_chunk/1, Tasks),
    xa_be_x64_jit_par_merge(
        ResVec,
        0,
        Cmod,
        xa_cmod_xcmsyms(Cmod),
        xa_cmod_xcmsymord(Cmod),
        xa_cmod_xcmstrs(Cmod),
        xa_cmod_xcmstrord(Cmod),
        xa_cmod_xcmbigs(Cmod),
        xa_cmod_xcmbigord(Cmod),
        xa_cmod_xcmquos(Cmod),
        xa_cmod_xcmdata(Cmod),
        xa_cmod_xcmcold(Cmod),
        nil
    ).

%% Chunk count for `n` functions: about three functions per chunk, between 8 and 24, so the 8-thread pool can balance.
xa_be_x64_jit_par_nchunks(N) ->
    K = al_wrap(al_div(N, 3)),
    case (K < 8) of
        true -> 8;
        false -> case (K > 24) of
            true -> 24;
            false -> K
        end
    end.

%% Compile AIR-L functions to peepholed x86-64 IR lists, returning (irs . cmod). From 24 functions, non-sandbox units
%% fan out over parallel chunk workers whose deterministic merge yields the sequential loop's IRs and module tables up
%% to label names (so the linked package bytes are identical); sandbox units and smaller lists stay sequential.
xa_be_x64_jit_compile_irs(Funcs, FnLblMap, DataMap, Cmod, FastRaP, CheckP, O2PeepP, Target, Acc) ->
    N = case ((Acc =:= nil orelse Acc =:= []) andalso al_null(xa_cmod_sandbox_p(Cmod))) of
        true -> xa_list_len(Funcs);
        false -> 0
    end,
    case (N >= 24) of
        true -> xa_be_x64_jit_par_compile_irs(Funcs, N, FnLblMap, DataMap, Cmod, FastRaP, CheckP, O2PeepP);
        false ->
            xa_be_x64_jit_compile_irs_seq(
                Funcs,
                FnLblMap,
                DataMap,
                Cmod,
                FastRaP,
                CheckP,
                O2PeepP,
                Target,
                xa_be_x64_compute_nogc_fns(Funcs),
                xa_be_x64_mk_nhr_ctx(Funcs, Target),
                Acc
            )
    end.

%% Lower a prepared cmod through AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for
%% sandboxes) to x86-64 and link a W^X JIT package; the top-level function and its lifted lambdas are split past
%% `xa_init_program` exactly like the AOT layout so top-level quotes and backtraces behave identically.
xa_be_x64_compile_jit_from_cmod(Cmod0, Symalist, Jitvbase) ->
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    FnLblMap0 = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    Lr = xa_air_l_lower_mod_cmod_opts(Cmod0, TopFn, ["jit", true, nil]),
    Hmod = case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false -> al_cdr(Lr)
    end,
    DataMap = xa_air_build_data_map_loop(xa_air_mod_data(Hmod), #{}),
    Sb = (not al_null(xa_cmod_sandbox_p(Cmod0))),
    Lmod = case al_truthy(Sb) of
        true -> xa_air_opt_verify_hmod(true, Hmod);
        false -> xa_air_opt_compile_hmod(nil, Hmod)
    end,
    Lfuncs = xa_air_mod_funcs(Lmod),
    FnLblMap = xa_air_reg_lifted_lams_loop(Lfuncs, FnLblMap0, 0),
    Cmod0b = xa_air_emit_lam_clos(Lfuncs, FnLblMap, TopFn, Cmod0),
    Target = xa_air_ra_target_x64(),
    FSp = xa_air_split_top_fn(Lfuncs, TopFn, xa_cmod_xcmfuns(Cmod0b), nil, nil),
    Upr = xa_be_x64_jit_compile_irs(
        al_car(FSp),
        FnLblMap,
        DataMap,
        Cmod0b,
        Sb,
        Sb,
        (not al_truthy(Sb)),
        Target,
        nil
    ),
    Tpr = xa_be_x64_jit_compile_irs(al_cdr(FSp), FnLblMap, DataMap, al_cdr(Upr), Sb, Sb, nil, Target, nil),
    Ipr = xa_be_x64_jit_init_program_ir(al_cdr(Tpr), TopFn, FnLblMap),
    xa_be_x64_emit_jit(
        al_car(Upr),
        al_cdr(Ipr),
        al_car(Tpr),
        xa_build_user_data(al_car(Ipr)),
        Symalist,
        Jitvbase
    ).

%% Run the x86-64 JIT front end over raw Alien forms on the whole program (user macros, std prelude, scan, &rest
%% lowering, export uniqueness, function caps, uniqueness, shake, fixparams and type inference), so every checked
%% error is raised before any codegen; returns `(cmod . uforms)` with the user-macro-expanded forms.
% !caps: (!jit !io !try)
xa_be_x64_jit_frontend(Forms) ->
    Upm = xa_expand_user_macros_pm(Forms, nil, nil),
    Uforms = al_car(Upm),
    Mforms = xa_mod_localize_gen_privs(
        xa_prep_forms_with(
            Uforms,
            case xa_forms_use_std_p([Uforms]) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_rest_apply_plp_p(Uforms)
            end
        ),
        al_cdr(Upm)
    ),
    NoTc = xa_cli_no_typecheck_p(),
    StrictTc = xa_cli_strict_types_p(),
    Mod0a = xa_cmod_new(),
    Mod0 = case (al_truthy(NoTc) orelse al_truthy(StrictTc)) of
        true -> xa_cmod_set_o2(Mod0a, [nil, nil, nil, xa_cflags_with_tc(nil, NoTc, StrictTc)]);
        false -> Mod0a
    end,
    Mod1r = xa_scan_top_loop_pre(Mforms, Mod0),
    _Ffi = xa_ffi_validate_mod(Mod1r),
    Mod1 = xa_rstl_lower_cmod(Mod1r),
    Mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(Mod1), nil)), nil),
    Mod1f = xa_infer_fixparams(Mod1s),
    Mod1ty = xa_infer_types_mod(Mod1f),
    al_cons(Mod1ty, Uforms).

%% Compile raw Alien forms (user macros, std prelude, scan, shake, fixparam and type inference) into an x86-64
%% AIR W^X JIT package linked against the host runtime symbols in `symalist`.
% !caps: (!jit !io !try)
xa_be_x64_compile_jit(Forms, Symalist, Jitvbase) ->
    xa_be_x64_compile_jit_from_cmod(al_car(xa_be_x64_jit_frontend(Forms)), Symalist, Jitvbase).

%% Hardened sandbox front end (AST shape/cost budget, purity, no defmacro, no std redefinition, static caps) that
%% compiles untrusted forms into a fuel-ticked x86-64 AIR W^X JIT package. Macros expand once, under the node
%% budget, and the scan takes that output as is: a second expansion would rerun trait Pass A over its own
%% `__xat_` helpers and reject them. The defmacro expander's scratch unit compiles only the functions its walker and
%% user macros reach (`xa-umac-scratch-shake`), and when its helpers shadow builtins its generated code calls them by
%% their `__xa_b_` aliases (`xa-umac-shield-forms`).
% !caps: !io
xa_be_x64_compile_jit_sandbox(Forms0, Symalist, Jitvbase, Caps) ->
    Forms = xa_norm_vec_lits(Forms0),
    Mscratch = xa_macro_scratch_caps_p(Caps),
    _Dchk = case al_truthy(Mscratch) of
        true -> true;
        false -> xa_sbx_check_depth(Forms)
    end,
    _Chk = xa_check_no_internal_ops(Forms),
    _Pchk = xa_check_pure_syntax(Forms),
    _Sbok = case al_truthy(Mscratch) of
        true -> true;
        false -> xa_sb_validate_ast(Forms)
    end,
    _Nchk = xa_mod_chk_nested_modimp(Forms),
    Mforms = case al_truthy(xa_mod_has_forms_p(Forms)) of
        true -> xa_expand_modules(Forms);
        false -> Forms
    end,
    _Nomac = case al_truthy(xa_umac_has_defmacro_p(Mforms)) of
        true -> error("defmacro is not supported inside xa-jit-sandbox; pre-expand macros first");
        false -> true
    end,
    Expanded = xa_expand_macros_lim(
        Mforms,
        case al_truthy(Mscratch) of
            true -> 0;
            false -> 20000
        end
    ),
    _Dchk2 = case al_truthy(Mscratch) of
        true -> true;
        false -> xa_sbx_check_depth(Expanded)
    end,
    _Nstd = xa_sb_check_no_std_redef(Expanded),
    Snames = xa_prep_shadow_names(Expanded, nil),
    Uforms = case (al_truthy(Mscratch) andalso (not (Snames =:= nil orelse Snames =:= []))) of
        true -> xa_umac_shield_forms(Expanded, Snames);
        false -> Expanded
    end,
    Stdforms = xa_prep_std_forms_sn(Snames),
    Pforms = xa_append_fast(Stdforms, Uforms),
    Cspec = xa_sandbox_caps_spec(Caps),
    Cf = xa_cflags_with_tc(
        [nil, Cspec, true],
        xa_cli_no_typecheck_direct_p(),
        xa_cli_strict_types_direct_p()
    ),
    Mod0a = xa_cmod_new(),
    Mod0 = xa_be_x64_cmod_set_pure_o2(Mod0a, [nil, nil, nil, Cf]),
    Mod1 = xa_rstl_lower_cmod(xa_scan_top_loop_pre(Pforms, Mod0)),
    Mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(Mod1), true)),
    Mod1s = case al_truthy(Mscratch) of
        true -> xa_umac_scratch_shake(Mod1u, Uforms, Stdforms);
        false -> xa_shake_mod(Mod1u, nil)
    end,
    Mod1c = xa_check_caps_mod(xa_check_fn_caps_mod(Mod1s, true)),
    Mod1f = xa_infer_fixparams(Mod1c),
    Mod1ty = xa_infer_types_mod(Mod1f),
    xa_be_x64_compile_jit_from_cmod(Mod1ty, Symalist, Jitvbase).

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

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

