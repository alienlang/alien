% [Alien pure view (erlang) | 112 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_amir_check_inst_bounds/7, xav_amir_check_bounds_loop/7, xav_amir_rw_masks/1, xav_amir_mem_info/1, xav_amir_mk_st/11, xav_amir_entry_st/0, xav_amir_hdr_has_p/2, xav_amir_fx_has_p/2, xav_amir_untag_has_p/2, xav_amir_pack_aux/3, xav_amir_tag_ptr_base_p/4, xav_amir_step_aux/7, xav_amir_fx_slot_load/6, xav_amir_cs_saved_bit/1, xav_amir_cs_dirty_bit/1, xav_amir_nhr_exp_off/2, xav_amir_nhr_saved_p/2, xav_amir_nhr_dirty_p/1, xav_amir_nhr_reg_dirty_p/2, xav_amir_nhr_unsaved_decl_p/1, xav_amir_rt_nhr_safe_p/2, xav_amir_compute_nhr_set/2, xav_amir_nhr_teardown_fpm/1, xav_amir_is_gc_slot_p/4, xav_amir_taint_gc_range/4, xav_amir_taint_store_range/3, xav_amir_rslots_has_gc_loop/5, xav_amir_rslots_has_gc_p/4, xav_amir_soffs_overlap_p/4, xav_amir_soffs_popped_p/3, xav_amir_soffs_eq_loop/3, xav_amir_soffs_eq_p/2, xav_amir_st_eq_p/2, xav_amir_st_merge/4, xav_amir_uninit_below_window/5, xav_amir_uninit_gc_read_p/4, xav_amir_rslots_bad_loop/6, xav_amir_rslots_bad_p/5, xav_amir_count_store/4, xav_tc_value_off_p/1, xav_amir_raw_load_p/7, xav_rt_fx_ret_p/1, xav_amir_load_dst/1, xav_amir_update_vkind/16, xav_amir_escape_src/1, xav_amir_escape_allowed_p/4, xav_amir_escape_err/4, xav_amir_tc_escape_err/2, xav_tc_writable_p/3, xav_amir_tc_write_err/6, xav_amir_cslot_write_err/5, xav_amir_cslot_install_err/1, xav_amir_cslot_fill_step/5, xav_amir_cstack_step/3, xav_amir_hlbl_p/3, xav_amir_gs_store_err/1, xav_amir_implicit_mem_err/2, xav_amir_tcb_mv_write_p/4, xav_amir_pair_fpm/3, xav_fpm_call_clobber/3, xav_amir_deliver_ok_p/2, xav_amir_deliver_err/2, xav_amir_handler_st/3, xav_amir_throw_edge/8, xav_amir_root_word_store_err/4]).

%% True when label `lbl` lies in a namespace the runtime, its M4b trampolines or the assembler define labels in (besides
%% `rt_*`, which xav-check-inst-bounds refuses): `_start` and every `_`-prefixed name, `xa_*`, `m4b_*`, `acr_*`, the
%% trampoline dot-labels `.Lm4b_*`, `.Lrt_*` and `.Lxa_*`, the C `main` wrapper and JIT veneer labels `.Lx64_*`
%% and `.Ljit_*`, and the backend's switch-lowering labels `.Lswd_*` / `.Lswdr_*` (the ACR pass recognizes a dispatch
%% by them) and legacy case tables `.Lctbl_*` (a local code label table, xav-amir-code-ref-p). The direct ELF assembler
%% resolves every label through one table for the whole program, where a later definition overwrites an earlier one
%% (xa-lbl-put), so a dump may define none of them: its block could take over a runtime label (the entry point, an
%% internal jump of rt_unwind_return) or its own jumps could land in the runtime.
% local
% -spec xav_amir_rt_reserved_lbl_p(any()) -> boolean().
xav_amir_rt_reserved_lbl_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case xav_str_starts_with_p(Lbl, "_") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xav_str_starts_with_p(Lbl, "xa_") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xav_str_starts_with_p(Lbl, "m4b_") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case xav_str_starts_with_p(Lbl, "acr_") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case xav_str_starts_with_p(Lbl, ".Lm4b_") of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    case xav_str_starts_with_p(Lbl, ".Lrt_") of
                                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                        _ ->
                                                            case xav_str_starts_with_p(Lbl, ".Lxa_") of
                                                                AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                                _ ->
                                                                    case xav_str_starts_with_p(Lbl, ".Lx64_") of
                                                                        AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                        _ ->
                                                                            case xav_str_starts_with_p(Lbl, ".Ljit_") of
                                                                                AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                                _ ->
                                                                                    case xav_str_starts_with_p(Lbl, ".Lswd_") of
                                                                                        AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                        _ ->
                                                                                            case xav_str_starts_with_p(Lbl, ".Lswdr_") of
                                                                                                AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                                _ ->
                                                                                                    xav_str_starts_with_p(Lbl, ".Lctbl_")
                                                                                            end
                                                                                    end
                                                                            end
                                                                    end
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end;
        false -> nil
    end.

%% True when a dump may define the string label `lbl` in .text: the AIR x86-64 backend names user code only with
%% function entries (`xfn_<id>`, `xfn_lam_<id>`, `xfn___air_top_init`, `xfn:<name>`), the jump-table arm and default
%% labels (`xjta_*`, `xjtd_*`) and numeric block labels, and hand-written MIR may add local `.L*` labels outside the
%% runtime's dot namespaces (xav-amir-rt-reserved-lbl-p) that do not spell a numeric label's `.L#<n>` key; every other
%% name (`main`, `alien_*`, and the .data objects `xstr_*`, `xclo_*`, `xjtbl_*`, `xsym_*`, `xq_*`, `xbig_*`, `xbx_*`,
%% `xpc_*`, ...) would share the one assembler label table with a definition outside the dump.
% local
% -spec xav_amir_text_lbl_ok_p(any()) -> boolean().
xav_amir_text_lbl_ok_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case xav_str_starts_with_p(Lbl, "xfn_") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xav_str_starts_with_p(Lbl, "xfn:") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case xav_str_starts_with_p(Lbl, "xjta_") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case xav_str_starts_with_p(Lbl, "xjtd_") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case al_truthy(xav_str_starts_with_p(Lbl, ".L")) of
                                                true ->
                                                    (not al_truthy(xav_str_contains_p(Lbl, "#")));
                                                false -> nil
                                            end
                                    end
                            end
                    end
            end;
        false -> nil
    end.

%% True when `lbl` names an 8-byte .data slot the AIR backend loads a tagged Alien value from with `mov-rrip` (op 16):
%% the `t` symbol and empty-string singletons and the program's interned symbol, bigint and quoted-constant slots,
%% also behind an XAO object prefix (xav-rrip-nonfx-lbl-p, by exact namespace), never a code label of the dump, a C-ABI
%% or M4b trampoline entry (`alien_*`, `main`, xav-amir-rt-tramp-code-lbl-p) nor a label of a runtime-reserved
%% namespace dressed up as one (`rt_*`, `_*`, `xa_*`, `m4b_*`, `acr_*`, dot-labels).
% local
% -spec xav_amir_rrip_val_lbl_p(any(), xai_str_set()) -> boolean().
xav_amir_rrip_val_lbl_p(Lbl, CodeLbls) ->
    case is_list(Lbl) of
        true ->
            case al_truthy(xav_rrip_nonfx_lbl_p(Lbl)) of
                true ->
                    ((not ((not (CodeLbls =:= nil orelse CodeLbls =:= [])) andalso maps:is_key(Lbl, CodeLbls))) andalso
                        ((Lbl =:= "rt_val_t") orelse
                            (Lbl =:= "rt_val_empty_str") orelse
                            (not (al_truthy(xav_str_starts_with_p(Lbl, "rt_")) orelse
                                al_truthy(xav_amir_rt_reserved_lbl_p(Lbl)) orelse
                                al_truthy(xav_amir_rt_tramp_code_lbl_p(Lbl)) orelse
                                al_truthy(xav_str_starts_with_p(Lbl, "."))))));
                false -> nil
            end;
        false -> nil
    end.

%% True when `lbl` names a raw data word user MIR may read rip-relative (op 16, value kind raw): the CPU feature flags
%% the backend tests before AVX2/FMA and FSGSBASE paths, and the profiling counters `xpc_<fid>_c` / `xpc_<fid>_t`, which
%% are also the only labels mov-ripr (op 17) may write.
% local
% -spec xav_amir_rrip_raw_lbl_p(any(), xai_str_set()) -> boolean().
xav_amir_rrip_raw_lbl_p(Lbl, CodeLbls) ->
    case is_list(Lbl) of
        true ->
            case (not ((not (CodeLbls =:= nil orelse CodeLbls =:= [])) andalso maps:is_key(Lbl, CodeLbls))) of
                true ->
                    case (Lbl =:= "rt_has_avx2_fma") of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (Lbl =:= "rt_has_fsgsbase") of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    xav_str_starts_with_p(Lbl, "xpc_")
                            end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when label `lbl` names code of the M4b trampolines entered only by the runtime itself (`_start`, the `m4b_*`
%% helpers, `xa_init_program` and the static-quote fixups `xa_qs_*`) or a C-ABI entry the backend wraps around the
%% program (`main` and the `--lib` exports `alien_*`), whose address unprivileged MIR may not take.
% local
% -spec xav_amir_rt_tramp_code_lbl_p(any()) -> boolean().
xav_amir_rt_tramp_code_lbl_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case xav_str_starts_with_p(Lbl, "_") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xav_str_starts_with_p(Lbl, "m4b_") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (Lbl =:= "xa_init_program") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case xav_str_starts_with_p(Lbl, "xa_qs_") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case (Lbl =:= "main") of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    xav_str_starts_with_p(Lbl, "alien_")
                                            end
                                    end
                            end
                    end
            end;
        false -> nil
    end.

%% Internal runtime unwind, barrier, catch-hook, thread-start, context-switch and return-guard labels unprivileged MIR
%% may never branch to, call, or address: each runs on a frame, register or thread layout only the runtime sets up
%% (rt_try_catch / rt_sb_catch and the actor catch hooks rt_w2p_actor_catch / rt_acr_actor_catch reload the xa-try,
%% sandbox or actor unwind state; rt_m4b_ur_arena_r15 is rt_unwind_return's arena step on the record in r9; the thread,
%% worker and pool-job entries (`rt_*_entry`, `rt_*_main`, `rt_*_job`), the OS-thread and GC loops (`rt_*_loop`:
%% rt_acr_node_conn_loop, rt_w2p_tcp_accept_loop, rt_w1s_gc_scan_minor_loop, ...) and the ACR worker routines
%% (`rt_*_worker`: rt_acr_par_fut_worker, rt_acr_dio_spawn_worker, rt_acr_signal_worker, ...) expect a fresh stack,
%% start descriptor or worker record; the ACR green-thread switch `rt_acr_ctx_*` and every `rt_lib_*` routine of the
%% `--lib` C ABI (rt_lib_enter, rt_lib_run_init_on_tc, ...) load rsp/rbp/rip from memory, write the GS base or call a
%% code pointer they are handed; the ACR thread-context and descriptor lifecycle wipes, frees, parks or finishes the
%% context it is handed (rt_acr_clear_tc and rt_acr_clear_desc `rep stosq` at rdi, rt_acr_scrub_tc /
%% rt_acr_scrub_qwords, every `rt_acr_tc_*` and `rt_acr_desc_*` routine, rt_acr_init_tc, the parks `rt_acr_park_*`
%% and rt_acr_reactor_wait_park, rt_acr_actor_finish, rt_acr_finish_handoff, and the raw remap wrappers
%% rt_acr_sys_mremap / rt_acr_madvise); the Tier-1 JIT installers (every `rt_w2s_jit_*` routine, such as
%% rt_w2s_jit_cli_exec and rt_w2s_jit_cli_cleanup, rt_w2s_install_jit, rt_w2s_unpack_chunks and
%% rt_w2s_cleanup_jit_chain) write and map code; rt_init_main_tc / rt_init_main_stk / rt_pal_init_fsgsbase set up the
%% thread context), and every runtime-internal sublabel (an `rt_*` label with a dot, such as
%% `rt_acr_ctx_switch.gs_done`). Audited by name against src/xa_acr*.aln and src/xa_air_rt*.aln.
% local
% -spec xav_amir_internal_unwind_p(any()) -> boolean().
xav_amir_internal_unwind_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case (Lbl =:= "rt_catch_barrier") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (Lbl =:= "rt_sb_longjmp") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (Lbl =:= "rt_try_catch") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case (Lbl =:= "rt_sb_catch") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case (Lbl =:= "rt_tail_guard_ret") of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    case (Lbl =:= "rt_w2p_actor_catch") of
                                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                        _ ->
                                                            case (Lbl =:= "rt_acr_actor_catch") of
                                                                AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                                _ ->
                                                                    case (Lbl =:= "rt_thr_pthread_start") of
                                                                        AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                        _ ->
                                                                            case (Lbl =:= "rt_pal_pthread_trampoline") of
                                                                                AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                                _ ->
                                                                                    case (Lbl =:= "rt_pal_pthread_trampoline_prep") of
                                                                                        AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                        _ ->
                                                                                            case (Lbl =:= "rt_pal_pthread_trampoline_fini") of
                                                                                                AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                                _ ->
                                                                                                    case (Lbl =:= "rt_m4b_ur_arena_r15") of
                                                                                                        AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                                                                                        _ ->
                                                                                                            case (Lbl =:= "rt_init_main_tc") of
                                                                                                                AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                                                                                                _ ->
                                                                                                                    case (Lbl =:= "rt_init_main_stk") of
                                                                                                                        AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                                                                                                                        _ ->
                                                                                                                            case (Lbl =:= "rt_pal_init_fsgsbase") of
                                                                                                                                AlOr_15 when AlOr_15 =/= nil, AlOr_15 =/= false -> AlOr_15;
                                                                                                                                _ ->
                                                                                                                                    case (Lbl =:= "rt_acr_clear_tc") of
                                                                                                                                        AlOr_16 when AlOr_16 =/= nil, AlOr_16 =/= false -> AlOr_16;
                                                                                                                                        _ ->
                                                                                                                                            case (Lbl =:= "rt_acr_clear_desc") of
                                                                                                                                                AlOr_17 when AlOr_17 =/= nil, AlOr_17 =/= false -> AlOr_17;
                                                                                                                                                _ ->
                                                                                                                                                    case (Lbl =:= "rt_acr_init_tc") of
                                                                                                                                                        AlOr_18 when AlOr_18 =/= nil, AlOr_18 =/= false -> AlOr_18;
                                                                                                                                                        _ ->
                                                                                                                                                            case (Lbl =:= "rt_acr_reactor_wait_park") of
                                                                                                                                                                AlOr_19 when AlOr_19 =/= nil, AlOr_19 =/= false -> AlOr_19;
                                                                                                                                                                _ ->
                                                                                                                                                                    case (Lbl =:= "rt_acr_actor_finish") of
                                                                                                                                                                        AlOr_20 when AlOr_20 =/= nil, AlOr_20 =/= false -> AlOr_20;
                                                                                                                                                                        _ ->
                                                                                                                                                                            case (Lbl =:= "rt_acr_finish_handoff") of
                                                                                                                                                                                AlOr_21 when AlOr_21 =/= nil, AlOr_21 =/= false -> AlOr_21;
                                                                                                                                                                                _ ->
                                                                                                                                                                                    case (Lbl =:= "rt_acr_sys_mremap") of
                                                                                                                                                                                        AlOr_22 when AlOr_22 =/= nil, AlOr_22 =/= false -> AlOr_22;
                                                                                                                                                                                        _ ->
                                                                                                                                                                                            case (Lbl =:= "rt_acr_madvise") of
                                                                                                                                                                                                AlOr_23 when AlOr_23 =/= nil, AlOr_23 =/= false -> AlOr_23;
                                                                                                                                                                                                _ ->
                                                                                                                                                                                                    case (Lbl =:= "rt_w2s_install_jit") of
                                                                                                                                                                                                        AlOr_24 when AlOr_24 =/= nil, AlOr_24 =/= false -> AlOr_24;
                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                            case (Lbl =:= "rt_w2s_unpack_chunks") of
                                                                                                                                                                                                                AlOr_25 when AlOr_25 =/= nil, AlOr_25 =/= false -> AlOr_25;
                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                    case (Lbl =:= "rt_w2s_cleanup_jit_chain") of
                                                                                                                                                                                                                        AlOr_26 when AlOr_26 =/= nil, AlOr_26 =/= false -> AlOr_26;
                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                            case al_truthy(xav_str_starts_with_p(Lbl, "rt_")) of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case xav_str_starts_with_p(Lbl, "rt_acr_ctx_") of
                                                                                                                                                                                                                                        AlOr_27 when AlOr_27 =/= nil, AlOr_27 =/= false -> AlOr_27;
                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                            case xav_str_starts_with_p(Lbl, "rt_lib_") of
                                                                                                                                                                                                                                                AlOr_28 when AlOr_28 =/= nil, AlOr_28 =/= false -> AlOr_28;
                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                    case xav_str_starts_with_p(Lbl, "rt_acr_tc_") of
                                                                                                                                                                                                                                                        AlOr_29 when AlOr_29 =/= nil, AlOr_29 =/= false -> AlOr_29;
                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                            case xav_str_starts_with_p(Lbl, "rt_acr_desc_") of
                                                                                                                                                                                                                                                                AlOr_30 when AlOr_30 =/= nil, AlOr_30 =/= false -> AlOr_30;
                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                    case xav_str_starts_with_p(Lbl, "rt_acr_scrub_") of
                                                                                                                                                                                                                                                                        AlOr_31 when AlOr_31 =/= nil, AlOr_31 =/= false -> AlOr_31;
                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                            case xav_str_starts_with_p(Lbl, "rt_acr_park_") of
                                                                                                                                                                                                                                                                                AlOr_32 when AlOr_32 =/= nil, AlOr_32 =/= false -> AlOr_32;
                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                    case xav_str_starts_with_p(Lbl, "rt_w2s_jit_") of
                                                                                                                                                                                                                                                                                        AlOr_33 when AlOr_33 =/= nil, AlOr_33 =/= false -> AlOr_33;
                                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                                            case xav_str_contains_p(Lbl, ".") of
                                                                                                                                                                                                                                                                                                AlOr_34 when AlOr_34 =/= nil, AlOr_34 =/= false -> AlOr_34;
                                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                                    case xav_str_ends_with_p(Lbl, "_entry") of
                                                                                                                                                                                                                                                                                                        AlOr_35 when AlOr_35 =/= nil, AlOr_35 =/= false -> AlOr_35;
                                                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                                                            case xav_str_ends_with_p(Lbl, "_main") of
                                                                                                                                                                                                                                                                                                                AlOr_36 when AlOr_36 =/= nil, AlOr_36 =/= false -> AlOr_36;
                                                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                                                    case xav_str_ends_with_p(Lbl, "_job") of
                                                                                                                                                                                                                                                                                                                        AlOr_37 when AlOr_37 =/= nil, AlOr_37 =/= false -> AlOr_37;
                                                                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                                                                            case xav_str_ends_with_p(Lbl, "_loop") of
                                                                                                                                                                                                                                                                                                                                AlOr_38 when AlOr_38 =/= nil, AlOr_38 =/= false -> AlOr_38;
                                                                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                                                                    xav_str_ends_with_p(Lbl, "_worker")
                                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                                    end
                                                                                                                                                                                                                                            end
                                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                                            end
                                                                                                                                                                                                                    end
                                                                                                                                                                                                            end
                                                                                                                                                                                                    end
                                                                                                                                                                                            end
                                                                                                                                                                                    end
                                                                                                                                                                            end
                                                                                                                                                                    end
                                                                                                                                                            end
                                                                                                                                                    end
                                                                                                                                            end
                                                                                                                                    end
                                                                                                                            end
                                                                                                                    end
                                                                                                            end
                                                                                                    end
                                                                                            end
                                                                                    end
                                                                            end
                                                                    end
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end;
        false -> nil
    end.

%% Labels whose address unprivileged MIR may never materialize via `lea-rip` (op 15) or a quad-label data word (op 47):
%% non-returning trap/unwind trampolines (including `rt_unwind_return`, `rt_bad_ret`, `rt_b_error`, `rt_err_*`,
%% `rt_sb_do_longjmp`), internal unwind/barrier/catch-hook/thread-start/return-guard labels, the trampolines that
%% transfer to a code address passed in a register (xav-amir-tramp-target-reg, so no indirect call bypasses that
%% register's check), M4b trampoline code only the runtime enters (xav-amir-rt-tramp-code-lbl-p), and non-local
%% dot-labels (e.g. `.Lm4b_ur_noar` inside `rt_unwind_return`).
% local
% -spec xav_amir_forbid_lrip_p(any(), xai_str_set()) -> boolean().
xav_amir_forbid_lrip_p(Lbl, LocalLbls) ->
    case al_truthy(xav_trap_label_p(Lbl)) of
        true -> true;
        false -> case al_truthy(xav_amir_internal_unwind_p(Lbl)) of
            true -> true;
            false -> case (not is_list(Lbl)) of
                true -> nil;
                false -> case ((Lbl =:= "rt_tail_guard") orelse (Lbl =:= "rt_tail_guard_chk")) of
                    true -> true;
                    false -> case al_truthy(xav_amir_rt_tramp_code_lbl_p(Lbl)) of
                        true -> true;
                        false -> case (xav_amir_tramp_target_reg(Lbl) >= 0) of
                            true -> true;
                            false -> case (al_truthy(xav_str_starts_with_p(Lbl, ".")) andalso
                                (not maps:is_key(xav_lbl_key(Lbl), LocalLbls))) of
                                true -> true;
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% True when `lbl` is a code label some function of the dump defines in its instruction stream (code-lbls) that is
%% neither a function entry nor defined in the current function (local-lbls): the inside of another function, which
%% no rip-relative reference may name (its blocks are verified only in that function's own states).
% local
% -spec xav_amir_foreign_code_lbl_p(any(), xai_str_set(), xai_str_set(), xai_str_set()) -> boolean().
xav_amir_foreign_code_lbl_p(Lbl, LocalLbls, FnEntries, CodeLbls) ->
    case (is_list(Lbl) orelse is_number(Lbl)) of
        true ->
            begin
                K = xav_lbl_key(Lbl),
                (maps:is_key(K, CodeLbls) andalso
                    (not maps:is_key(K, FnEntries)) andalso
                    (not maps:is_key(K, LocalLbls)))
            end;
        false -> nil
    end.

%% True when byte `c` is an ASCII letter or digit, the bytes of an XAO object prefix (xav-amir-objpfx-len).
% local
% -spec xav_amir_alnum_byte_p(integer()) -> boolean().
xav_amir_alnum_byte_p(C) ->
    (((C >= 48) andalso (C =< 57)) orelse
        ((C >= 65) andalso (C =< 90)) orelse
        ((C >= 97) andalso (C =< 122))).

%% Index of the first byte of `s` at or after `i` (below `n`) that is no ASCII letter or digit, or `n`.
% local
% -spec xav_amir_alnum_end(string(), integer(), integer()) -> integer().
xav_amir_alnum_end(S, I, N) ->
    case ((I < N) andalso al_truthy(xav_amir_alnum_byte_p(al_at(S, I)))) of
        true -> xav_amir_alnum_end(S, al_wrap((I + 1)), N);
        false -> I
    end.

%% Index of the first byte of `s` at or after `i` (below `n`) that is no ASCII digit, or `n`.
% local
% -spec xav_amir_digit_end(string(), integer(), integer()) -> integer().
xav_amir_digit_end(S, I, N) ->
    case ((I < N) andalso (al_at(S, I) >= 48) andalso (al_at(S, I) =< 57)) of
        true -> xav_amir_digit_end(S, al_wrap((I + 1)), N);
        false -> I
    end.

%% Index past the `_`-ended all-digit groups of `s` from `i` (below `n`): the `<idx>_` suffix the linker appends to an
%% object prefix whose hash another unit already took (`o<hash>_<idx>_`).
% local
% -spec xav_amir_digit_groups_end(string(), integer(), integer()) -> integer().
xav_amir_digit_groups_end(S, I, N) ->
    E = xav_amir_digit_end(S, I, N),
    case ((E > I) andalso (E < N) andalso (al_at(S, E) =:= 95)) of
        true -> xav_amir_digit_groups_end(S, al_wrap((E + 1)), N);
        false -> I
    end.

%% Length of the XAO object prefix label `lbl` starts with, or 0 when it has none: xa-obj-sym, xa-fn-lbl-of and
%% xa-clo-lbl-of spell a unit's labels `<prefix><ns><rest>` with an object prefix of letters and digits ended by `_`,
%% behind at most one leading `_` and followed by any `_`-ended all-digit groups (`std_`, `o<hash>_`, `o<hash>_2_`,
%% `_rt_`). A prefix never holds the `:` that ends a function namespace (`xfn:<name>`, `xclo:<name>`), never starts
%% with `x` (a namespace of its own: `xfn_<id>`, `xclo_lam_*`) and is never the C export namespace `alien_`, whose rest
%% is a user function name.
% local
% -spec xav_amir_objpfx_len(string()) -> integer().
xav_amir_objpfx_len(Lbl) ->
    N = al_len(Lbl),
    S = case ((N > 0) andalso (al_at(Lbl, 0) =:= 95)) of
        true -> 1;
        false -> 0
    end,
    E = xav_amir_alnum_end(Lbl, S, N),
    case ((E > S) andalso
        (E < N) andalso
        (al_at(Lbl, E) =:= 95) andalso
        (not (al_at(Lbl, S) =:= 120)) andalso
        (not ((al_wrap((E - S)) =:= 5) andalso al_truthy(string_eq_at(Lbl, S, "alien"))))) of
        true -> xav_amir_digit_groups_end(Lbl, al_wrap((E + 1)), N);
        false -> 0
    end.

%% True when label `lbl` lies in the user namespace `ns` (`xstr_`, `xfn_`, `xfn:`, ...): `ns` starts the label, bare or
%% right behind its XAO object prefix (xav-amir-objpfx-len). A namespace spelled anywhere else, inside a user function
%% name (`xclo:foo_xfn_1`, `xfn:foo_xsym_1`, `alien_xq_1`) or after another namespace (`xfn_foo_xbig_1`), never counts,
%% so a label lies in one namespace at most.
% local
% -spec xav_amir_user_ns_p(string(), string()) -> boolean().
xav_amir_user_ns_p(Lbl, Ns) ->
    string_eq_at(Lbl, xav_amir_objpfx_len(Lbl), Ns).

%% True when label `lbl` names a static data object the AIR backend materializes with lea-rip only to tag it at once: a
%% string or byte vector `xstr_*` / `xbx_*` (the raw `xbx_dr_*` bytes included, which are never tagged), a closure
%% `xclo_*` / `xclo:*` (by exact namespace, xav-amir-user-ns-p, so the closure `xclo:foo_xfn_1` of a function named
%% `foo_xfn_1` is one) or a static builtin closure `rt_clo_*` (but the code routines rt_clo_name and
%% rt_clo_name_in_table), never a code label of the dump, a function entry name or another runtime-reserved label. Its
%% raw address counts as a local code label (fpm key 36, xav-amir-llbl-step) until its static-object tag
%% (xav-static-data-tag-p) makes it a value, so no call, jump, trampoline, store, delivery or catch handler takes it
%% as code and every word read through it is marked too (data bytes are never code).
% local
% -spec xav_amir_static_obj_lbl_p(any(), xai_str_set()) -> boolean().
xav_amir_static_obj_lbl_p(Lbl, CodeLbls) ->
    case is_list(Lbl) of
        true ->
            case (not ((not (CodeLbls =:= nil orelse CodeLbls =:= [])) andalso
                maps:is_key(xav_lbl_key(Lbl), CodeLbls))) of
                true ->
                    case (not al_truthy(xav_amir_user_ns_p(Lbl, "xfn_"))) of
                        true ->
                            case (not al_truthy(xav_amir_user_ns_p(Lbl, "xfn:"))) of
                                true ->
                                    case case al_truthy(xav_str_starts_with_p(Lbl, "rt_clo_")) of
                                        true ->
                                            ((not (Lbl =:= "rt_clo_name")) andalso (not (Lbl =:= "rt_clo_name_in_table")));
                                        false -> nil
                                    end of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            case (not al_truthy(xav_str_starts_with_p(Lbl, "rt_"))) of
                                                true ->
                                                    case (not al_truthy(xav_str_starts_with_p(Lbl, "."))) of
                                                        true ->
                                                            case (not al_truthy(xav_amir_rt_reserved_lbl_p(Lbl))) of
                                                                true ->
                                                                    case xav_amir_user_ns_p(Lbl, "xstr_") of
                                                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                                        _ ->
                                                                            case xav_amir_user_ns_p(Lbl, "xbx_") of
                                                                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                                                                _ ->
                                                                                    case xav_amir_user_ns_p(Lbl, "xclo_") of
                                                                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                                                        _ ->
                                                                                            xav_amir_user_ns_p(Lbl, "xclo:")
                                                                                    end
                                                                            end
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when lea-rip (op 15) may materialize label `lbl`, the classes AIR MIR takes the address of: a label of the
%% current function (local-lbls: a catch handler, jump-table arm or the own entry), a function entry of the dump or, by
%% name, of another unit (`xfn_*` / `xfn:*`), a jump table (`xjtbl_*`), a static data object
%% (xav-amir-static-obj-lbl-p) and the two dispatchers a ret-guarded `tailcall.rt` hands rt_tail_guard in r11
%% (rt_b_apply, rt_b_funcall). Never any other runtime routine or data word (`rt_sa_main_tc`, `rt_val_t`,
%% `rt_has_fsgsbase`, `rt_b_cons`, ...), a value slot or counter (`xsym_*`, `xq_*`, `xpc_*`), a runtime-reserved
%% namespace (`acr_*`, `xa_*`, `m4b_*`, `_*`, dot-labels) or a numeric label the current function does not define.
% local
% -spec xav_amir_lrip_lbl_ok_p(any(), xai_str_set(), xai_str_set(), xai_str_set()) -> boolean().
xav_amir_lrip_lbl_ok_p(Lbl, LocalLbls, FnEntries, CodeLbls) ->
    case (not (is_list(Lbl) orelse is_number(Lbl))) of
        true -> nil;
        false -> case maps:is_key(xav_lbl_key(Lbl), LocalLbls) of
            true -> true;
            false -> case maps:is_key(xav_lbl_key(Lbl), FnEntries) of
                true -> true;
                false -> case is_number(Lbl) of
                    true -> nil;
                    false -> case ((Lbl =:= "rt_b_apply") orelse (Lbl =:= "rt_b_funcall")) of
                        true -> true;
                        false -> case al_truthy(xav_amir_static_obj_lbl_p(Lbl, CodeLbls)) of
                            true -> true;
                            false -> case (al_truthy(xav_str_starts_with_p(Lbl, "rt_")) orelse
                                al_truthy(xav_str_starts_with_p(Lbl, ".")) orelse
                                al_truthy(xav_amir_rt_reserved_lbl_p(Lbl))) of
                                true -> nil;
                                false -> case xav_amir_user_ns_p(Lbl, "xfn_") of
                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                    _ ->
                                        case xav_amir_user_ns_p(Lbl, "xfn:") of
                                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                            _ ->
                                                xav_amir_user_ns_p(Lbl, "xjtbl_")
                                        end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% True when string `s` is an element of the string list `xs`.
% local
% -spec xav_amir_str_in_p(string(), list()) -> boolean().
xav_amir_str_in_p(S, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= S) of
            true -> true;
            false -> xav_amir_str_in_p(S, al_cdr(Xs))
        end
    end.

%% The runtime .data/.bss words outside the data families of xav-amir-rt-data-lbl-p: the globals the JIT symbol table
%% exports (xa-air-rt-jit-syms-from in src/xa_air_rt.aln), the other `'data` words of src/xa_air_rt_pal.aln and the
%% data quads of src/xa_comp_mod*.aln.
% local
% -spec xav_amir_rt_data_globals() -> list().
xav_amir_rt_data_globals() ->
    [
        "rt_static_roots_start",
        "rt_static_roots_end",
        "rt_str_empty",
        "rt_user_cli_list",
        "rt_cli_call_args",
        "rt_cli_argc",
        "rt_cli_argv",
        "rt_cli_envp",
        "rt_jit_symtab",
        "rt_dyn_roots_head",
        "rt_mut_roots_head",
        "rt_const_roots_head",
        "rt_arena_stack",
        "rt_rem_head",
        "rt_main_stk_limit",
        "rt_const_frozen",
        "rt_perm_lock",
        "rt_perm_ptr",
        "rt_perm_end",
        "rt_perm_chunk_head",
        "rt_sym_lock",
        "rt_sym_buckets",
        "rt_hash_seed",
        "rt_semi_size",
        "rt_multicore_active",
        "rt_weak_swept",
        "rt_node_id",
        "rt_next_local_id",
        "rt_actor_lock",
        "rt_actor_buckets",
        "rt_mon_fl_lock",
        "rt_mon_freelist",
        "rt_msg_slab_lock",
        "rt_msg_slab_head",
        "rt_msg_slab_cnt",
        "rt_xf_blk_lock",
        "rt_xf_blk_head",
        "rt_xf_blk_cnt",
        "rt_dead_thr_lock",
        "rt_dead_thr_head",
        "rt_nur_rsv_base",
        "rt_nur_rsv_end",
        "rt_pool_lock",
        "rt_pool_inited",
        "rt_pool_nworkers",
        "rt_pool_wake_seq",
        "rt_pool_stop",
        "rt_pool_l0_lock",
        "rt_pool_l0_job",
        "rt_pool_l0_gen",
        "rt_pool_l0_done",
        "rt_pool_l0_scratch",
        "rt_pool_l0_inline_job",
        "rt_pool_l1_lock",
        "rt_pool_l1_job",
        "rt_pool_l1_done",
        "rt_pool_l1_helpers",
        "rt_pool_l1_inline_job",
        "rt_pool_fut_lock",
        "rt_pool_fut_ring",
        "rt_pool_fut_head",
        "rt_pool_fut_tail",
        "rt_peer_lock",
        "rt_peer_buckets",
        "rt_listen_fd",
        "rt_listen_port",
        "rt_tcp_conn_cnt",
        "rt_remote_pend",
        "rt_cpend_next",
        "rt_conn_pend",
        "rt_hs_next",
        "rt_hs_slots",
        "rt_ux_fd_lock",
        "rt_ux_fd_generation",
        "rt_unix_fd_tab",
        "rt_shm_generation",
        "rt_shm_tab",
        "rt_proc_lock",
        "rt_proc_generation",
        "rt_rl_stdin_poison",
        "rt_proc_tab",
        "rt_mmap_tab",
        "rt_uring_tab",
        "rt_pal_futex_table"
    ].

%% True when label `lbl` names a runtime data word or static object rather than code, which no direct call or jump may
%% target (its bytes are no instructions): the data tables `rt_d_*` (every `'data` declaration of the AIR runtime), the
%% feature flags `rt_has_*`, the main thread-context saves `rt_sa_*`, the option words `rt_opt_*`, the static builtin
%% closures `rt_clo_*` (but the code routines rt_clo_name and rt_clo_name_in_table) and `rt_acr_clo_*`, the value
%% slots rt_val_t and rt_val_empty_str, and the globals of xav-amir-rt-data-globals (`rt_lib_*` data is internal
%% already, xav-amir-internal-unwind-p). Audited by name against src/xa_air_rt*.aln, src/xa_acr_runtime.aln and
%% src/xa_comp_mod*.aln.
% local
% -spec xav_amir_rt_data_lbl_p(any()) -> boolean().
xav_amir_rt_data_lbl_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case al_truthy(xav_str_starts_with_p(Lbl, "rt_")) of
                true ->
                    case xav_str_starts_with_p(Lbl, "rt_d_") of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case xav_str_starts_with_p(Lbl, "rt_has_") of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case xav_str_starts_with_p(Lbl, "rt_sa_") of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            case xav_str_starts_with_p(Lbl, "rt_opt_") of
                                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                _ ->
                                                    case xav_str_starts_with_p(Lbl, "rt_acr_clo_") of
                                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                        _ ->
                                                            case case al_truthy(xav_str_starts_with_p(Lbl, "rt_clo_")) of
                                                                true ->
                                                                    ((not (Lbl =:= "rt_clo_name")) andalso (not (Lbl =:= "rt_clo_name_in_table")));
                                                                false -> nil
                                                            end of
                                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                                _ ->
                                                                    case (Lbl =:= "rt_val_t") of
                                                                        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                                        _ ->
                                                                            case (Lbl =:= "rt_val_empty_str") of
                                                                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                                _ ->
                                                                                    xav_amir_str_in_p(Lbl, xav_amir_rt_data_globals())
                                                                            end
                                                                    end
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Check structure and operand bounds for AIR-emitted x86-64 MIR, including extended opcodes (AIR SIMD 164..176,
%% FSGSBASE 177..178, paddb 179, movdqu-xrip 180, pcmpgtb 181, ror r64 183; never the Win64 page probe 182);
%% `code-lbls` holds every code label of the dump (xav-amir-collect-code-lbls); `strict-p` enables Tier B policy.
% -spec xav_amir_check_inst_bounds(any(), string(), integer(), xai_str_set(), xai_str_set(), xai_str_set(), boolean()) -> any().
xav_amir_check_inst_bounds(Ins, FnName, Idx, LocalLbls, FnEntries, CodeLbls, StrictP) ->
    case (not (is_list(Ins) andalso Ins =/= [])) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": MIR instruction is not a list");
        false ->
            Op = al_car(Ins),
            Alen = xav_list_len(Ins),
            case ((not is_number(Op)) orelse
                (Op < 0) orelse
                (Op > 183) orelse
                (Op =:= 146) orelse
                (Op =:= 147) orelse
                (Op =:= 149) orelse
                (Op =:= 182)) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": MIR opcode out of range 0..183: " ++ al_str(Op));
                false -> case ((Op =:= 177) orelse (Op =:= 178)) of
                    true -> case (not ((Alen =:= 2) andalso al_truthy(xav_reg_ok_p(al_nth(1, Ins))))) of
                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid FSGSBASE reg operand in op " ++ al_str(Op));
                        false -> case (Op =:= 177) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden rdgsbase: the GS base is the thread-context pointer");
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden wrgsbase: the GS base is the thread-context pointer")
                        end
                    end;
                    false -> case (((Op >= 164) andalso (Op =< 170)) orelse (Op =:= 173)) of
                        true -> case ((Alen =:= 3) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_reg_ok_p(al_nth(2, Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid SIMD reg-reg operand in op " ++ al_str(Op))
                        end;
                        false -> case (Op =:= 171) of
                            true -> case ((Alen =:= 4) andalso
                                al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                al_truthy(xav_i32_ok_p(al_nth(3, Ins)))) of
                                true -> nil;
                                false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid vpmovsxdq-ym operand in op 171")
                            end;
                            false -> case ((Op =:= 172) orelse (Op =:= 174) orelse (Op =:= 175) orelse (Op =:= 176)) of
                                true -> case ((Alen =:= 4) andalso
                                    al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                    al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                    al_truthy(xav_reg_ok_p(al_nth(3, Ins)))) of
                                    true -> nil;
                                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid VEX yyy operand in op " ++ al_str(Op))
                                end;
                                false -> case ((Op =:= 40) orelse (Op =:= 42) orelse (Op =:= 44) orelse (Op =:= 120)) of
                                    true -> case (not (((Alen =:= 4) orelse (Alen =:= 5)) andalso
                                        al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                        al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                        al_truthy(xav_reg_ok_p(al_nth(3, Ins))) andalso
                                        ((Alen =:= 4) orelse al_truthy(xav_i32_ok_p(al_nth(4, Ins)))))) of
                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid SIB load operand in op " ++ al_str(Op));
                                        false -> case (al_nth(3, Ins) =:= 4) of
                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden rsp (reg 4) as SIB index in op " ++ al_str(Op));
                                            false -> nil
                                        end
                                    end;
                                    false -> case ((Op =:= 41) orelse (Op =:= 43) orelse (Op =:= 45)) of
                                        true -> case (not (((Alen =:= 4) orelse (Alen =:= 5)) andalso
                                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                            al_truthy(xav_reg_ok_p(al_nth(3, Ins))) andalso
                                            ((Alen =:= 4) orelse al_truthy(xav_i32_ok_p(al_nth(4, Ins)))))) of
                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid SIB store operand in op " ++ al_str(Op));
                                            false -> case (al_nth(2, Ins) =:= 4) of
                                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden rsp (reg 4) as SIB index in op " ++ al_str(Op));
                                                false -> nil
                                            end
                                        end;
                                        false -> case (Op =:= 140) of
                                            true -> case ((Alen =:= 3) andalso
                                                al_truthy(xav_valid_cc_p(al_nth(1, Ins))) andalso
                                                al_truthy(xav_reg_ok_p(al_nth(2, Ins)))) of
                                                true -> nil;
                                                false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid setcc operand in op 140")
                                            end;
                                            false -> case (Op =:= 141) of
                                                true -> case ((Alen =:= 2) andalso al_truthy(xav_reg_ok_p(al_nth(1, Ins)))) of
                                                    true -> nil;
                                                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid movzx-rb operand in op 141")
                                                end;
                                                false -> case (Op =:= 142) of
                                                    true -> case ((Alen =:= 4) andalso
                                                        al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                        al_truthy(xav_i32_ok_p(al_nth(2, Ins))) andalso
                                                        al_truthy(xav_i32_ok_p(al_nth(3, Ins)))) of
                                                        true -> nil;
                                                        false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mov-mi64 operand in op 142")
                                                    end;
                                                    false -> case (Op =:= 143) of
                                                        true -> case ((Alen =:= 4) andalso
                                                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                                            al_truthy(xav_i32_ok_p(al_nth(3, Ins)))) of
                                                            true -> nil;
                                                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid movzx-rm16 operand in op 143")
                                                        end;
                                                        false -> case (Op =:= 144) of
                                                            true -> case ((Alen =:= 4) andalso
                                                                al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                                al_truthy(xav_i32_ok_p(al_nth(2, Ins))) andalso
                                                                al_truthy(xav_reg_ok_p(al_nth(3, Ins)))) of
                                                                true -> nil;
                                                                false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mov-mr16 operand in op 144")
                                                            end;
                                                            false -> case (Op =:= 145) of
                                                                true -> case ((Alen =:= 4) andalso
                                                                    is_number(al_nth(1, Ins)) andalso
                                                                    ((al_nth(1, Ins) =:= 8) orelse (al_nth(1, Ins) =:= 16) orelse (al_nth(1, Ins) =:= 32)) andalso
                                                                    al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                                                    al_truthy(xav_reg_ok_p(al_nth(3, Ins)))) of
                                                                    true -> nil;
                                                                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid movsx-rr operand in op 145")
                                                                end;
                                                                false -> case (Op =:= 148) of
                                                                    true -> case (not ((Alen =:= 6) andalso
                                                                        al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                                        al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                                                        al_truthy(xav_reg_ok_p(al_nth(3, Ins))) andalso
                                                                        is_number(al_nth(4, Ins)) andalso
                                                                        (al_nth(4, Ins) >= 0) andalso
                                                                        (al_nth(4, Ins) =< 3) andalso
                                                                        al_truthy(xav_i32_ok_p(al_nth(5, Ins))))) of
                                                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid lea-sib operand in op 148");
                                                                        false -> case (al_nth(3, Ins) =:= 4) of
                                                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden rsp (reg 4) as lea-sib index in op 148");
                                                                            false -> nil
                                                                        end
                                                                    end;
                                                                    false -> case (Op =:= 150) of
                                                                        true -> case ((Alen =:= 3) andalso
                                                                            al_truthy(xav_i32_ok_p(al_nth(1, Ins))) andalso
                                                                            al_truthy(xav_i32_ok_p(al_nth(2, Ins)))) of
                                                                            true -> nil;
                                                                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mov-gsi64 operand in op 150")
                                                                        end;
                                                                        false -> case (Op =:= 151) of
                                                                            true -> case ((Alen =:= 4) andalso
                                                                                al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                                                al_truthy(xav_i32_ok_p(al_nth(2, Ins))) andalso
                                                                                al_truthy(xav_reg_ok_p(al_nth(3, Ins)))) of
                                                                                true -> nil;
                                                                                false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid movdqu-mx operand in op 151")
                                                                            end;
                                                                            false -> case ((Op =:= 152) orelse
                                                                                (Op =:= 153) orelse
                                                                                (Op =:= 154) orelse
                                                                                (Op =:= 156) orelse
                                                                                (Op =:= 158) orelse
                                                                                (Op =:= 159) orelse
                                                                                (Op =:= 160) orelse
                                                                                (Op =:= 179) orelse
                                                                                (Op =:= 181)) of
                                                                                true -> case ((Alen =:= 3) andalso
                                                                                    al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                                                    al_truthy(xav_reg_ok_p(al_nth(2, Ins)))) of
                                                                                    true -> nil;
                                                                                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid SSE/SHA-NI reg-reg operand in op " ++ al_str(Op))
                                                                                end;
                                                                                false -> case ((Op =:= 155) orelse (Op =:= 157)) of
                                                                                    true -> case ((Alen =:= 4) andalso
                                                                                        al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                                                        al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                                                                        is_number(al_nth(3, Ins)) andalso
                                                                                        (al_nth(3, Ins) >= 0) andalso
                                                                                        (al_nth(3, Ins) =< 255)) of
                                                                                        true -> nil;
                                                                                        false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid SSE/SSSE3 xxi imm8 operand in op " ++ al_str(Op))
                                                                                    end;
                                                                                    false -> case ((Op =:= 161) orelse (Op =:= 162)) of
                                                                                        true -> case ((Alen =:= 4) andalso
                                                                                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                                                            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
                                                                                            al_truthy(xav_reg_ok_p(al_nth(3, Ins)))) of
                                                                                            true -> nil;
                                                                                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid scalar FMA operands")
                                                                                        end;
                                                                                        false -> case (Op =:= 163) of
                                                                                            true -> case ((Alen =:= 3) andalso
                                                                                                al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                                                                al_truthy(xav_reg_ok_p(al_nth(2, Ins)))) of
                                                                                                true -> nil;
                                                                                                false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid xor-rr32 operands")
                                                                                            end;
                                                                                            false -> case (Op =:= 183) of
                                                                                                true -> case ((Alen =:= 3) andalso
                                                                                                    al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                                                                                                    is_number(al_nth(2, Ins)) andalso
                                                                                                    (al_nth(2, Ins) >= 0) andalso
                                                                                                    (al_nth(2, Ins) =< 63)) of
                                                                                                    true -> nil;
                                                                                                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": rotate immediate out of 0..63 in op 183")
                                                                                                end;
                                                                                                false -> xav_amir_check_inst_labels(Ins, FnName, Idx, LocalLbls, FnEntries, CodeLbls, StrictP, Op, Alen)
                                                                                            end
                                                                                        end
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Label, branch-target and rip-relative checks of xav-amir-check-inst-bounds; other shapes fall to xav-check-inst-bounds.
% local
% -spec xav_amir_check_inst_labels(list(), string(), integer(), xai_str_set(), xai_str_set(), xai_str_set(), boolean(), any(), integer()) -> any().
xav_amir_check_inst_labels(Ins, FnName, Idx, LocalLbls, FnEntries, CodeLbls, StrictP, Op, Alen) ->
    case ((Op =:= 0) andalso (Alen =:= 2) andalso al_truthy(xav_amir_rt_reserved_lbl_p(al_nth(1, Ins)))) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden label definition in a runtime-reserved namespace: " ++ al_str(al_nth(1, Ins)));
        false -> case ((Op =:= 0) andalso
            (Alen =:= 2) andalso
            is_list(al_nth(1, Ins)) andalso
            (not al_truthy(xav_str_starts_with_p(al_nth(1, Ins), "rt_"))) andalso
            (not al_truthy(xav_amir_text_lbl_ok_p(al_nth(1, Ins))))) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden label definition outside the user code namespaces: " ++ al_str(al_nth(1, Ins)));
            false -> case (((Op =:= 5) orelse (Op =:= 6)) andalso
                (Alen =:= 3) andalso
                al_truthy(xav_valid_cc_p(al_nth(1, Ins))) andalso
                al_truthy(xav_lbl_operand_ok_p(al_nth(2, Ins))) andalso
                (not maps:is_key(xav_lbl_key(al_nth(2, Ins)), LocalLbls)) andalso
                maps:is_key(xav_lbl_key(al_nth(2, Ins)), FnEntries)) of
                true -> nil;
                false -> case (Op =:= 15) of
                    true -> case (not ((Alen =:= 3) andalso
                        al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                        al_truthy(xav_lbl_operand_ok_p(al_nth(2, Ins))))) of
                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid rip-load operand in op 15");
                        false -> case al_truthy(xav_amir_forbid_lrip_p(al_nth(2, Ins), LocalLbls)) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden lea-rip of trap/unwind/non-local label: " ++ al_str(al_nth(2, Ins)));
                            false -> case al_truthy(xav_amir_foreign_code_lbl_p(al_nth(2, Ins), LocalLbls, FnEntries, CodeLbls)) of
                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": rip-relative reference to another function's internal code label: " ++ al_str(al_nth(2, Ins)));
                                false -> case (not al_truthy(xav_amir_lrip_lbl_ok_p(al_nth(2, Ins), LocalLbls, FnEntries, CodeLbls))) of
                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden lea-rip of a label outside the user code and static data namespaces: " ++ al_str(al_nth(2, Ins)));
                                    false -> case (al_truthy(StrictP) andalso (not al_truthy(xav_amir_clo_strict_unpriv_p(al_nth(2, Ins))))) of
                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden lea-rip of effectful builtin closure under --strict-unpriv: " ++ al_str(al_nth(2, Ins)));
                                        false -> case (al_truthy(StrictP) andalso
                                            is_list(al_nth(2, Ins)) andalso
                                            (al_truthy(xav_amir_user_ns_p(al_nth(2, Ins), "xfn_")) orelse
                                                al_truthy(xav_amir_user_ns_p(al_nth(2, Ins), "xfn:"))) andalso
                                            (not maps:is_key(xav_lbl_key(al_nth(2, Ins)), FnEntries))) of
                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden cross-unit lea-rip under --strict-unpriv: " ++ al_str(al_nth(2, Ins)));
                                            false -> nil
                                        end
                                    end
                                end
                            end
                        end
                    end;
                    false -> case (Op =:= 180) of
                        true -> case (not ((Alen =:= 3) andalso
                            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                            al_truthy(xav_lbl_operand_ok_p(al_nth(2, Ins))))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid movdqu-xrip operand in op 180");
                            false -> case (not al_truthy(xav_amir_static_obj_lbl_p(al_nth(2, Ins), CodeLbls))) of
                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden movdqu-xrip of a non-static-data label: " ++ al_str(al_nth(2, Ins)));
                                false -> nil
                            end
                        end;
                        false -> case ((Op =:= 16) andalso
                            (Alen =:= 3) andalso
                            al_truthy(xav_amir_foreign_code_lbl_p(al_nth(2, Ins), LocalLbls, FnEntries, CodeLbls))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": rip-relative reference to another function's internal code label: " ++ al_str(al_nth(2, Ins)));
                            false -> case ((Op =:= 17) andalso
                                (Alen =:= 3) andalso
                                al_truthy(xav_amir_foreign_code_lbl_p(al_nth(1, Ins), LocalLbls, FnEntries, CodeLbls))) of
                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": rip-relative reference to another function's internal code label: " ++ al_str(al_nth(1, Ins)));
                                false -> case ((Op =:= 16) andalso
                                    (Alen =:= 3) andalso
                                    (not al_truthy(xav_amir_rrip_val_lbl_p(al_nth(2, Ins), CodeLbls))) andalso
                                    (not al_truthy(xav_amir_rrip_raw_lbl_p(al_nth(2, Ins), CodeLbls)))) of
                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden mov-rrip of a label that is no value slot, flag or counter: " ++ al_str(al_nth(2, Ins)));
                                    false -> case ((Op =:= 17) andalso
                                        (Alen =:= 3) andalso
                                        (not (is_list(al_nth(1, Ins)) andalso al_truthy(xav_str_starts_with_p(al_nth(1, Ins), "xpc_"))))) of
                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden mov-ripr to a label that is no profiling counter: " ++ al_str(al_nth(1, Ins)));
                                        false -> case ((Op =:= 47) andalso
                                            (Alen =:= 2) andalso
                                            al_truthy(xav_lbl_operand_ok_p(al_nth(1, Ins))) andalso
                                            (al_truthy(begin
                                                    K = xav_lbl_key(al_nth(1, Ins)),
                                                    (maps:is_key(K, CodeLbls) andalso (not maps:is_key(K, FnEntries)))
                                                end) orelse
                                                al_truthy(xav_amir_forbid_lrip_p(al_nth(1, Ins), LocalLbls)) orelse
                                                (not al_truthy(xav_amir_lrip_lbl_ok_p(al_nth(1, Ins), LocalLbls, FnEntries, CodeLbls))) orelse
                                                (al_truthy(StrictP) andalso (not al_truthy(xav_amir_clo_strict_unpriv_p(al_nth(1, Ins))))) orelse
                                                (al_truthy(StrictP) andalso
                                                    is_list(al_nth(1, Ins)) andalso
                                                    (al_truthy(xav_amir_user_ns_p(al_nth(1, Ins), "xfn_")) orelse
                                                        al_truthy(xav_amir_user_ns_p(al_nth(1, Ins), "xfn:"))) andalso
                                                    (not maps:is_key(xav_lbl_key(al_nth(1, Ins)), FnEntries))))) of
                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": quad-label data word names a non-entry code label or forbidden runtime label: " ++ al_str(al_nth(1, Ins)));
                                            false -> case (((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 9)) andalso
                                                (Alen =:= 2) andalso
                                                al_truthy(xav_amir_internal_unwind_p(al_nth(1, Ins)))) of
                                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden branch/call to internal runtime unwind trampoline: " ++ al_str(al_nth(1, Ins)));
                                                false -> case (((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 9)) andalso
                                                    (Alen =:= 2) andalso
                                                    al_truthy(xav_amir_rt_data_lbl_p(al_nth(1, Ins)))) of
                                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden branch/call to a runtime data label: " ++ al_str(al_nth(1, Ins)));
                                                    false -> case (((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 9)) andalso
                                                        (Alen =:= 2) andalso
                                                        is_list(al_nth(1, Ins)) andalso
                                                        al_truthy(xav_str_starts_with_p(al_nth(1, Ins), "rt_")) andalso
                                                        (not al_truthy(xav_amir_rt_callable_p(al_nth(1, Ins))))) of
                                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden branch/call to non-user-callable runtime routine: " ++ al_str(al_nth(1, Ins)));
                                                        false -> case (al_truthy(StrictP) andalso
                                                            ((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 9)) andalso
                                                            (Alen =:= 2) andalso
                                                            is_list(al_nth(1, Ins)) andalso
                                                            al_truthy(xav_str_starts_with_p(al_nth(1, Ins), "rt_")) andalso
                                                            (not al_truthy(xav_amir_rt_strict_unpriv_p(al_nth(1, Ins))))) of
                                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden effectful runtime routine under --strict-unpriv: " ++ al_str(al_nth(1, Ins)));
                                                            false -> case (al_truthy(StrictP) andalso
                                                                ((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 9)) andalso
                                                                (Alen =:= 2) andalso
                                                                is_list(al_nth(1, Ins)) andalso
                                                                (al_truthy(xav_amir_user_ns_p(al_nth(1, Ins), "xfn_")) orelse
                                                                    al_truthy(xav_amir_user_ns_p(al_nth(1, Ins), "xfn:"))) andalso
                                                                (not maps:is_key(xav_lbl_key(al_nth(1, Ins)), FnEntries))) of
                                                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden cross-unit call/jump under --strict-unpriv: " ++ al_str(al_nth(1, Ins)));
                                                                false -> case (((Op =:= 5) orelse (Op =:= 6)) andalso
                                                                    (Alen =:= 3) andalso
                                                                    is_list(al_nth(2, Ins)) andalso
                                                                    al_truthy(xav_str_starts_with_p(al_nth(2, Ins), "rt_")) andalso
                                                                    (not al_truthy(case al_truthy(StrictP) of
                                                                        true -> xav_amir_rt_strict_unpriv_p(al_nth(2, Ins));
                                                                        false -> xav_amir_rt_callable_p(al_nth(2, Ins))
                                                                    end))) of
                                                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden conditional branch to non-user-callable runtime routine: " ++ al_str(al_nth(2, Ins)));
                                                                    false -> case (al_truthy(StrictP) andalso
                                                                        ((Op =:= 5) orelse (Op =:= 6)) andalso
                                                                        (Alen =:= 3) andalso
                                                                        is_list(al_nth(2, Ins)) andalso
                                                                        (al_truthy(xav_amir_user_ns_p(al_nth(2, Ins), "xfn_")) orelse
                                                                            al_truthy(xav_amir_user_ns_p(al_nth(2, Ins), "xfn:"))) andalso
                                                                        (not maps:is_key(xav_lbl_key(al_nth(2, Ins)), FnEntries))) of
                                                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden cross-unit conditional branch under --strict-unpriv: " ++ al_str(al_nth(2, Ins)));
                                                                        false -> xav_check_inst_bounds(Ins, FnName, Idx, LocalLbls, FnEntries)
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Validate register indices, immediates, and jump/call targets for every lowered x86-64 MIR instruction in a function.
% -spec xav_amir_check_bounds_loop(list(), integer(), string(), xai_str_set(), xai_str_set(), xai_str_set(), boolean()) -> any().
xav_amir_check_bounds_loop(Insts, Idx, FnName, LocalLbls, FnEntries, CodeLbls, StrictP) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> nil;
        false ->
            E = xav_amir_check_inst_bounds(al_car(Insts), FnName, Idx, LocalLbls, FnEntries, CodeLbls, StrictP),
            case (not (E =:= nil orelse E =:= [])) of
                true -> E;
                false ->
                    xav_amir_check_bounds_loop(
                        al_cdr(Insts),
                        al_wrap((Idx + 1)),
                        FnName,
                        LocalLbls,
                        FnEntries,
                        CodeLbls,
                        StrictP
                    )
            end
    end.

%% RW masks extending xav-inst-rw-masks for R5 opcodes 140..150: setcc (140) writes only the low byte of its register
%% and keeps bits 8..63, so it reads that register as well (like movzx-rb 141).
xav_amir_rw_masks(Ins) ->
    Op = al_car(Ins),
    case Op of
        140 -> B = xav_bit(al_nth(2, Ins)),
        {values, B, B, 0, 0};
        141 -> B_1 = xav_bit(al_nth(1, Ins)),
        {values, B_1, B_1, 0, 0};
        142 -> {values, xav_bit(al_nth(1, Ins)), 0, 0, 0};
        143 -> {values, xav_bit(al_nth(2, Ins)), xav_bit(al_nth(1, Ins)), 0, 0};
        144 -> {values, (xav_bit(al_nth(1, Ins)) bor xav_bit(al_nth(3, Ins))), 0, 0, 0};
        145 -> {values, xav_bit(al_nth(3, Ins)), xav_bit(al_nth(2, Ins)), 0, 0};
        148 -> {values, (xav_bit(al_nth(2, Ins)) bor xav_bit(al_nth(3, Ins))), xav_bit(al_nth(1, Ins)), 0, 0};
        150 -> {values, 0, 0, 0, 0};
        _ -> xav_inst_rw_masks(Ins)
    end.

%% Memory access classification extending xav-mem-access-info for R5 opcodes 142..144
xav_amir_mem_info(Ins) ->
    Op = al_car(Ins),
    case Op of
        142 -> {values, 3, al_nth(1, Ins), al_nth(2, Ins), 8};
        143 -> {values, 1, al_nth(2, Ins), al_nth(3, Ins), 2};
        144 -> {values, 4, al_nth(1, Ins), al_nth(2, Ins), 2};
        _ -> xav_mem_access_info(Ins)
    end.

%% AIR MIR abstract state (10-element list):
%%   0: rsp           (int <= 0, multiple of 8)
%%   1: nslots        (int >= 0 from prologue push-i)
%%   2: flags         (bit 0=framed, 1=has-pushi, 2=rbp-saved, 3=rbx-saved, 4=r14-saved, 5=r15-saved,
%%                     6=rbx-dirty, 7=r14-dirty, 8=r15-dirty, 9=in-gc-pro, 10=running-count frame: prologue
%%                     header below meta-ngc, count stores (142 rbp -8 c) before safepoints, see xa-be-x64-gcd;
%%                     11=r9-catch-ptr: r9 holds a checked non-null catch-frame pointer from gs:[208];
%%                     12=mv-marker-ok: gs:[224]==rsp proven; 13=r11-mv-cnt: r11==gs:[216] while bit 12 set;
%%                     14=mv-regs-clean: rdx/rcx/r8 untouched since user call or catch-handler entry)
%%   3: alloc-mask    (16-bit mask of GPRs holding fresh heap ptrs from r12/rt_alloc or r12+8k)
%%   4: r12-bump      (16-bit mask of GPRs holding r12+8k / alloc+8k)
%%   5: vk            (32-bit packed value-kind: 0=uninit, 1=tagged, 2=raw, 3=any)
%%   6: raw-slots     (HAMT map of rbp-off -> t|'nfx for raw/uninit or non-fixnum stack slots)
%%   7: saved-offs    (HAMT map of reg-id -> rbp-off where callee-saved reg was saved)
%%   8: aux           (48-bit packed provenance masks: bits 0..15 = hdr-mask, bits 16..31 = fx-mask, bits 32..47 = untag-mask)
%%   9: nfx           (16-bit mask of GPRs holding known non-fixnum tagged values: nil=7, pointers, symbols)
%%  10: fp-map        (HAMT map of GPR -> entry_rsp-relative i64 offset or 'raw for rbp/rsp-derived pointer copies;
%%                     keys 16..31 hold the catch-record provenance of GPR key-16, see xav-fpm-tc-kind; keys 32..34
%%                     the catch-chain facts, xav-fpm-drop-catch-facts; key 35 the catch stack, xav-amir-cstack-step;
%%                     keys 36 and 37 the local-code-label and exact-label-address GPR masks, xav-amir-llbl-step)
% -spec xav_amir_mk_st(integer(), integer(), integer(), integer(), integer(), integer(), xai_rslots_map(), xai_int_int_map(), integer(), integer(), xai_fp_map()) -> list().
xav_amir_mk_st(Rsp, Nslots, Flags, Amask, R12b, Vk, Rslots, Soffs, Aux, Nfx, Fpm) ->
    [Rsp, Nslots, Flags, Amask, R12b, Vk, Rslots, Soffs, Aux, Nfx, Fpm].

%% Construct the initial AIR MIR abstract state at function entry: `rsp=0`, `r12` marked alloc-pointer, `rsp`/`rbp`/`r12`/`r13` raw (`2`) and all other GPRs tagged (`1`), and empty raw/saved/fp maps.
% -spec xav_amir_entry_st() -> list().
xav_amir_entry_st() ->
    xav_amir_mk_st(0, 0, 0, 4096, 0, 1515543125, #{}, #{}, 0, 0, #{}).

%% Test whether register `r` is marked as holding a loaded heap-object header word in packed provenance mask `aux`.
% -spec xav_amir_hdr_has_p(integer(), integer()) -> boolean().
xav_amir_hdr_has_p(Aux, R) ->
    (not ((Aux band xav_bit(R)) =:= 0)).

%% Test whether register `r` is proven to hold a fixnum (low 3 bits zero) in packed provenance mask `aux`.
% -spec xav_amir_fx_has_p(integer(), integer()) -> boolean().
xav_amir_fx_has_p(Aux, R) ->
    (not (((Aux bsr 16) band xav_bit(R)) =:= 0)).

%% Test whether register `r` holds a proven untagged heap-object header pointer (`obj - 5|-2|-1`) in packed provenance mask `aux`.
% -spec xav_amir_untag_has_p(integer(), integer()) -> boolean().
xav_amir_untag_has_p(Aux, R) ->
    (not (((Aux bsr 32) band xav_bit(R)) =:= 0)).

%% Pack 16-bit header-word (`hdr`), proven-fixnum (`fx`), and untagged header-pointer (`untag`) masks into one 48-bit `aux` word.
% -spec xav_amir_pack_aux(integer(), integer(), integer()) -> integer().
xav_amir_pack_aux(Hdr, Fx, Untag) ->
    ((Hdr band 65535) bor (al_wrap(((Fx band 65535) bsl 16)) bor al_wrap(((Untag band 65535) bsl 32)))).

%% Check whether register `r` is a valid tagged heap-object pointer base for header untagging: tagged (1) or any (3)
%% kind (raw-classified non-heap words, see xav-amir-raw-load-p, never qualify) and not a stack, nursery or limit
%% register, a fresh allocation, a proven fixnum, a loaded header word or an already-untagged header pointer (R2-03).
% -spec xav_amir_tag_ptr_base_p(integer(), integer(), integer(), integer()) -> boolean().
xav_amir_tag_ptr_base_p(R, Vk, Amask, Aux) ->
    K = xav_vk_get(Vk, R),
    ((not (R =:= 4)) andalso
        (not (R =:= 5)) andalso
        (not (R =:= 12)) andalso
        (not (R =:= 13)) andalso
        ((Amask band xav_bit(R)) =:= 0) andalso
        ((K =:= 1) orelse (K =:= 3)) andalso
        (not al_truthy(xav_amir_hdr_has_p(Aux, R))) andalso
        (not al_truthy(xav_amir_untag_has_p(Aux, R))) andalso
        (not al_truthy(xav_amir_fx_has_p(Aux, R)))).

%% Update packed header-word (`hdr`), proven-fixnum (`fx`), and untagged header-pointer (`untag`) register provenance masks across one MIR instruction to soundly allow fixnum math while blocking tag laundering.
% -spec xav_amir_step_aux(list(), any(), integer(), integer(), integer(), integer(), integer()) -> integer().
xav_amir_step_aux(Ins, PrevIns, PrevAux, Aux, Vk, Amask, Wmask) ->
    Op = al_car(Ins),
    Notw = ((Wmask bxor 65535) band 65535),
    H0 = (Aux band Notw),
    Fx0 = ((Aux bsr 16) band Notw),
    U0 = ((Aux bsr 32) band Notw),
    H1 = case ((Op =:= 2) andalso
        ((al_nth(3, Ins) =:= -5) orelse (al_nth(3, Ins) =:= -2) orelse (al_nth(3, Ins) =:= -1)) andalso
        al_truthy(xav_amir_tag_ptr_base_p(al_nth(2, Ins), Vk, Amask, Aux))) of
        true -> (H0 bor xav_bit(al_nth(1, Ins)));
        false -> case ((Op =:= 2) andalso
            (al_nth(3, Ins) =:= 0) andalso
            al_truthy(xav_amir_untag_has_p(Aux, al_nth(2, Ins)))) of
            true -> (H0 bor xav_bit(al_nth(1, Ins)));
            false -> case ((Op =:= 1) andalso al_truthy(xav_amir_hdr_has_p(Aux, al_nth(2, Ins)))) of
                true -> (H0 bor xav_bit(al_nth(1, Ins)));
                false -> H0
            end
        end
    end,
    U1 = case ((Op =:= 11) andalso
        ((al_nth(2, Ins) =:= -5) orelse (al_nth(2, Ins) =:= -2) orelse (al_nth(2, Ins) =:= -1)) andalso
        al_truthy(xav_amir_tag_ptr_base_p(al_nth(1, Ins), Vk, Amask, Aux))) of
        true -> (U0 bor xav_bit(al_nth(1, Ins)));
        false -> case ((Op =:= 12) andalso
            ((al_nth(2, Ins) =:= 5) orelse (al_nth(2, Ins) =:= 2) orelse (al_nth(2, Ins) =:= 1)) andalso
            al_truthy(xav_amir_tag_ptr_base_p(al_nth(1, Ins), Vk, Amask, Aux))) of
            true -> (U0 bor xav_bit(al_nth(1, Ins)));
            false -> case ((Op =:= 14) andalso
                ((al_nth(3, Ins) =:= -5) orelse (al_nth(3, Ins) =:= -2) orelse (al_nth(3, Ins) =:= -1)) andalso
                al_truthy(xav_amir_tag_ptr_base_p(al_nth(2, Ins), Vk, Amask, Aux))) of
                true -> (U0 bor xav_bit(al_nth(1, Ins)));
                false -> case ((Op =:= 1) andalso al_truthy(xav_amir_untag_has_p(Aux, al_nth(2, Ins)))) of
                    true -> (U0 bor xav_bit(al_nth(1, Ins)));
                    false -> U0
                end
            end
        end
    end,
    Fx1 = case ((Op =:= 34) andalso
        (((al_nth(2, Ins) band 63) >= 3) orelse al_truthy(xav_amir_fx_has_p(Aux, al_nth(1, Ins))))) of
        true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
        false -> case ((Op =:= 4) andalso (al_mod(al_nth(2, Ins), 8) =:= 0)) of
            true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
            false -> case ((Op =:= 31) andalso ((al_nth(2, Ins) band 7) =:= 0)) of
                true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                false -> case (((Op =:= 24) orelse (Op =:= 27) orelse (Op =:= 163)) andalso
                    (al_nth(1, Ins) =:= al_nth(2, Ins))) of
                    true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                    false -> case ((Op =:= 77) andalso
                        ((al_mod(al_nth(3, Ins), 8) =:= 0) orelse al_truthy(xav_amir_fx_has_p(Aux, al_nth(2, Ins))))) of
                        true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                        false -> case ((Op =:= 1) andalso al_truthy(xav_amir_fx_has_p(Aux, al_nth(2, Ins)))) of
                            true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                            false -> case ((Op =:= 37) andalso
                                (al_truthy(xav_amir_fx_has_p(Aux, al_nth(1, Ins))) orelse
                                    al_truthy(xav_amir_fx_has_p(Aux, al_nth(2, Ins))))) of
                                true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                                false -> case ((Op =:= 26) andalso
                                    (al_truthy(xav_amir_fx_has_p(Aux, al_nth(1, Ins))) orelse
                                        al_truthy(xav_amir_fx_has_p(Aux, al_nth(2, Ins))))) of
                                    true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                                    false -> case (((Op =:= 23) orelse (Op =:= 24) orelse (Op =:= 25) orelse (Op =:= 27)) andalso
                                        al_truthy(xav_amir_fx_has_p(Aux, al_nth(1, Ins))) andalso
                                        al_truthy(xav_amir_fx_has_p(Aux, al_nth(2, Ins)))) of
                                        true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                                        false -> case (((Op =:= 11) orelse (Op =:= 12)) andalso
                                            ((al_nth(2, Ins) band 7) =:= 0) andalso
                                            al_truthy(xav_amir_fx_has_p(Aux, al_nth(1, Ins)))) of
                                            true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                                            false -> case ((Op =:= 14) andalso
                                                ((al_nth(3, Ins) band 7) =:= 0) andalso
                                                al_truthy(xav_amir_fx_has_p(Aux, al_nth(2, Ins)))) of
                                                true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                                                false -> case ((Op =:= 148) andalso
                                                    ((al_nth(5, Ins) band 7) =:= 0) andalso
                                                    al_truthy(xav_amir_fx_has_p(Aux, al_nth(2, Ins))) andalso
                                                    ((al_nth(4, Ins) =:= 3) orelse al_truthy(xav_amir_fx_has_p(Aux, al_nth(3, Ins))))) of
                                                    true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                                                    false -> case ((Op =:= 12) andalso
                                                        (al_nth(2, Ins) =:= 8) andalso
                                                        (not (PrevIns =:= nil orelse PrevIns =:= [])) andalso
                                                        (al_car(PrevIns) =:= 35) andalso
                                                        (al_nth(1, PrevIns) =:= al_nth(1, Ins)) andalso
                                                        (al_nth(2, PrevIns) =:= 8) andalso
                                                        al_truthy(xav_amir_hdr_has_p(PrevAux, al_nth(1, Ins)))) of
                                                        true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                                                        false -> case ((Op =:= 14) andalso
                                                            (al_nth(3, Ins) =:= -8) andalso
                                                            (not (PrevIns =:= nil orelse PrevIns =:= [])) andalso
                                                            (al_car(PrevIns) =:= 35) andalso
                                                            (al_nth(1, PrevIns) =:= al_nth(2, Ins)) andalso
                                                            (al_nth(2, PrevIns) =:= 8) andalso
                                                            al_truthy(xav_amir_hdr_has_p(PrevAux, al_nth(2, Ins)))) of
                                                            true -> (Fx0 bor xav_bit(al_nth(1, Ins)));
                                                            false -> Fx0
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end,
    xav_amir_pack_aux(H1, Fx1, U1).

%% Proven-fixnum provenance through the frame: an 8-byte `mov-rm` reload of an aligned slot tagged 'fx (last written
%% with a proven fixnum, see the AIR mov-mr rule) sets the destination's `fx` bit in packed provenance mask `aux`.
% -spec xav_amir_fx_slot_load(integer(), list(), integer(), boolean(), xai_rslots_map(), xai_fp_map()) -> integer().
xav_amir_fx_slot_load(Aux, Ins, Rsp, Framed, Rslots, Fpm) ->
    case ((not al_truthy(Framed)) orelse (not (al_car(Ins) =:= 2)) orelse (al_len(Rslots) =:= 0)) of
        true -> Aux;
        false ->
            Be = xav_fp_base_ea(al_nth(2, Ins), Rsp, Framed, Fpm),
            case (not is_number(Be)) of
                true -> Aux;
                false ->
                    Roff = al_wrap((al_wrap((Be + al_nth(3, Ins))) + 8)),
                    case (((Roff band 7) =:= 0) andalso (maps:get(Roff, Rslots, nil) =:= fx)) of
                        true -> (Aux bor al_wrap((xav_bit(al_nth(1, Ins)) bsl 16)));
                        false -> Aux
                    end
            end
    end.

%% Map a callee-saved root register (`rbx`=3, `r14`=14, `r15`=15) to its saved-status bit in the MIR abstract state flags.
% -spec xav_amir_cs_saved_bit(integer()) -> integer().
xav_amir_cs_saved_bit(R) ->
    case R of
        3 -> 8;
        14 -> 16;
        15 -> 32;
        _ -> 0
    end.

%% Map a callee-saved root register (`rbx`=3, `r14`=14, `r15`=15) to its dirty-status bit in the MIR abstract state flags.
% -spec xav_amir_cs_dirty_bit(integer()) -> integer().
xav_amir_cs_dirty_bit(R) ->
    case R of
        3 -> 64;
        14 -> 128;
        15 -> 256;
        _ -> 0
    end.

%% Expected negative rbp save offset for `r12` or `r13` declared by `fpm` key 38 (`nhr-meta`), or `0` when undeclared.
% -spec xav_amir_nhr_exp_off(xai_fp_map(), integer()) -> integer().
xav_amir_nhr_exp_off(Fpm, R) ->
    Meta = al_map_get_or(Fpm, 38, 0),
    Q = case (R =:= 12) of
        true -> ((Meta bsr 4) band 15);
        false -> case (R =:= 13) of
            true -> (Meta band 15);
            false -> 0
        end
    end,
    case (Q =:= 0) of
        true -> 0;
        false -> al_wrap((0 - al_wrap((Q bsl 3))))
    end.

%% True when `r12` (`r=12`) or `r13` (`r=13`) has been saved into its declared no-heap-regs frame slot.
% -spec xav_amir_nhr_saved_p(xai_fp_map(), integer()) -> boolean().
xav_amir_nhr_saved_p(Fpm, R) ->
    (not ((al_map_get_or(Fpm, 39, 0) band case (R =:= 12) of
    true -> 1;
    false -> 2
end) =:= 0)).

%% True when either `r12` or `r13` is currently dirty (written since save and not yet restored).
% -spec xav_amir_nhr_dirty_p(xai_fp_map()) -> boolean().
xav_amir_nhr_dirty_p(Fpm) ->
    (not ((al_map_get_or(Fpm, 39, 0) band 12) =:= 0)).

%% True when `r` (`12` or `13`) is currently dirty in `fpm` key 39.
% -spec xav_amir_nhr_reg_dirty_p(xai_fp_map(), integer()) -> boolean().
xav_amir_nhr_reg_dirty_p(Fpm, R) ->
    (not ((al_map_get_or(Fpm, 39, 0) band case (R =:= 12) of
    true -> 4;
    false -> 8
end) =:= 0)).

%% True when `fpm` declares an `r12` or `r13` no-heap-regs save slot (`fpm` key 38) that has not yet been saved.
% -spec xav_amir_nhr_unsaved_decl_p(xai_fp_map()) -> boolean().
xav_amir_nhr_unsaved_decl_p(Fpm) ->
    (maps:is_key(38, Fpm) andalso
        (((not (xav_amir_nhr_exp_off(Fpm, 12) =:= 0)) andalso
                (not al_truthy(xav_amir_nhr_saved_p(Fpm, 12)))) orelse
            ((not (xav_amir_nhr_exp_off(Fpm, 13) =:= 0)) andalso
                (not al_truthy(xav_amir_nhr_saved_p(Fpm, 13)))))).

%% True when runtime symbol `tgt` is proven non-allocating and free of `r12`/`r13` reads/writes.
% -spec xav_amir_rt_nhr_safe_p(string(), xai_str_set()) -> boolean().
xav_amir_rt_nhr_safe_p(Tgt, StrictNoalloc) ->
    case (al_len(Tgt) >= 3) of
        true ->
            case al_truthy(string_eq_at(Tgt, 0, "rt_")) of
                true ->
                    (maps:is_key(Tgt, StrictNoalloc) andalso
                        (not (Tgt =:= "rt_rem_slot")) andalso
                        (not (Tgt =:= "rt_w1d_in_nursery")) andalso
                        (not (Tgt =:= "rt_w1d_vec_writable")) andalso
                        (not al_truthy(string_eq_at(Tgt, 0, "rt_arena_"))));
                false -> nil
            end;
        false -> nil
    end.

%% Collect local label definitions `(0 lbl)` of one MIR function into a lookup map.
% local
% -spec xav_amir_nhr_local_lbls(list(), xai_str_set()) -> xai_str_set().
xav_amir_nhr_local_lbls(Insts, M) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> M;
        false ->
            Ins = al_car(Insts),
            xav_amir_nhr_local_lbls(
                al_cdr(Insts),
                case ((is_list(Ins) andalso Ins =/= []) andalso (al_car(Ins) =:= 0)) of
                    true -> al_put(M, xav_lbl_key(al_nth(1, Ins)), true);
                    false -> M
                end
            )
    end.

%% True when `insts` contains a prologue `(20 imm)` carrying a valid `0x5A5A5A__` no-heap-regs header tag.
% local
% -spec xav_amir_nhr_has_hdr_p(list()) -> boolean().
xav_amir_nhr_has_hdr_p(Insts) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Insts)) andalso
            (al_car(al_car(Insts)) =:= 20) andalso
            is_number(al_nth(1, al_car(Insts))) andalso
            (xav_amir_nhr_hdr_meta(al_nth(1, al_car(Insts))) > 0)) of
            true -> true;
            false -> xav_amir_nhr_has_hdr_p(al_cdr(Insts))
        end
    end.

%% Scan one MIR function's instruction stream for independent MIR-level no-heap-regs eligibility;
%% returns `t` (no user-call deps), a list of callee user-function labels, or `nil` if disqualified.
% local
% -spec xav_amir_nhr_scan_insts(list(), xai_str_set(), xai_str_set(), boolean(), boolean(), any()) -> any().
xav_amir_nhr_scan_insts(Insts, L2b, StrictNoalloc, HasHdr, HasJtbl, Deps) ->
    case ((Deps =:= nil orelse Deps =:= []) orelse (Insts =:= nil orelse Insts =:= [])) of
        true -> Deps;
        false ->
            Ins = al_car(Insts),
            Op = al_car(Ins),
            {values, Rmask, Wmask, _Xrm, _Xwm} = xav_amir_rw_masks(Ins),
            D1 = case ((Op =:= 53) orelse (Op =:= 59)) of
                true -> nil;
                false -> case ((Op =:= 60) andalso (not al_truthy(HasJtbl))) of
                    true -> nil;
                    false -> case ((Op =:= 20) andalso
                        is_number(al_nth(1, Ins)) andalso
                        (al_nth(1, Ins) > 0) andalso
                        (al_nth(1, Ins) < 65536)) of
                        true -> nil;
                        false -> case ((not al_truthy(HasHdr)) andalso (not (((Rmask bor Wmask) band 12288) =:= 0))) of
                            true -> nil;
                            false -> case (((Op =:= 71) orelse (Op =:= 150)) andalso
                                is_number(al_nth(1, Ins)) andalso
                                ((al_nth(1, Ins) =:= 208) orelse (al_nth(1, Ins) =:= 70016) orelse (al_nth(1, Ins) =:= 70024))) of
                                true -> nil;
                                false -> case ((Op =:= 9) orelse (Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 5) orelse (Op =:= 6)) of
                                    true -> Tgt = case ((Op =:= 5) orelse (Op =:= 6)) of
                                        true -> al_nth(2, Ins);
                                        false -> al_nth(1, Ins)
                                    end,
                                    case ((not (Op =:= 9)) andalso maps:is_key(xav_lbl_key(Tgt), L2b)) of
                                        true -> Deps;
                                        false -> case (is_list(Tgt) andalso al_truthy(xav_trap_label_p(Tgt))) of
                                            true -> Deps;
                                            false -> case (not is_list(Tgt)) of
                                                true -> nil;
                                                false -> case ((al_len(Tgt) >= 3) andalso al_truthy(string_eq_at(Tgt, 0, "rt_"))) of
                                                    true -> case al_truthy(xav_amir_rt_nhr_safe_p(Tgt, StrictNoalloc)) of
                                                        true -> Deps;
                                                        false -> nil
                                                    end;
                                                    false -> al_cons(Tgt, case (Deps =:= true) of
    true -> nil;
    false -> Deps
end)
                                                end
                                            end
                                        end
                                    end;
                                    false -> Deps
                                end
                            end
                        end
                    end
                end
            end,
            xav_amir_nhr_scan_insts(al_cdr(Insts), L2b, StrictNoalloc, HasHdr, HasJtbl, D1)
    end.

%% Collect optimistic MIR no-heap-regs candidates and user-callee edges across `fents`.
% local
% -spec xav_amir_nhr_init(list(), xai_str_set(), xai_str_set(), list()) -> any().
xav_amir_nhr_init(Fents, StrictNoalloc, Cands, Edges) ->
    case (Fents =:= nil orelse Fents =:= []) of
        true -> al_cons(Cands, Edges);
        false ->
            Fe = al_car(Fents),
            Flen = case (is_list(Fe) andalso Fe =/= []) of
                true -> xav_list_len(Fe);
                false -> -1
            end,
            Nm = case (Flen >= 5) of
                true -> al_str(al_nth(0, Fe));
                false -> nil
            end,
            Ngc = case (Flen >= 5) of
                true -> al_nth(1, Fe);
                false -> 1
            end,
            Insts = case (Flen >= 5) of
                true -> al_nth(4, Fe);
                false -> nil
            end,
            Deps = case ((Nm =:= nil orelse Nm =:= []) orelse (not (Ngc =:= 0))) of
                true -> nil;
                false ->
                    xav_amir_nhr_scan_insts(
                        Insts,
                        xav_amir_nhr_local_lbls(Insts, #{}),
                        StrictNoalloc,
                        xav_amir_nhr_has_hdr_p(Insts),
                        (Flen =:= 6),
                        true
                    )
            end,
            xav_amir_nhr_init(
                al_cdr(Fents),
                StrictNoalloc,
                case al_truthy(Deps) of
                    true -> al_put(Cands, Nm, true);
                    false -> Cands
                end,
                case (is_list(Deps) andalso Deps =/= []) of
                    true -> al_cons(al_cons(Nm, Deps), Edges);
                    false -> Edges
                end
            )
    end.

%% True when every callee label in `ds` remains in `cands`.
% local
% -spec xav_amir_nhr_deps_ok_p(list(), xai_str_set()) -> boolean().
xav_amir_nhr_deps_ok_p(Ds, Cands) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> true;
        false -> case (not maps:is_key(al_car(Ds), Cands)) of
            true -> nil;
            false -> xav_amir_nhr_deps_ok_p(al_cdr(Ds), Cands)
        end
    end.

%% One GFP pruning sweep over MIR no-heap-regs call-graph edges.
% local
% -spec xav_amir_nhr_prune_pass(list(), xai_str_set(), list(), boolean()) -> any().
xav_amir_nhr_prune_pass(Edges, Cands, Keep, Chg) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> [Cands, Keep, Chg];
        false ->
            E = al_car(Edges),
            Nm = al_car(E),
            case (not maps:is_key(Nm, Cands)) of
                true -> xav_amir_nhr_prune_pass(al_cdr(Edges), Cands, Keep, Chg);
                false -> case al_truthy(xav_amir_nhr_deps_ok_p(al_cdr(E), Cands)) of
                    true -> xav_amir_nhr_prune_pass(al_cdr(Edges), Cands, al_cons(E, Keep), Chg);
                    false -> xav_amir_nhr_prune_pass(al_cdr(Edges), maps:remove(Nm, Cands), Keep, true)
                end
            end
    end.

%% Iterate MIR no-heap-regs GFP pruning to convergence.
% local
% -spec xav_amir_nhr_fix(list(), xai_str_set()) -> xai_str_set().
xav_amir_nhr_fix(Edges, Cands) ->
    Pr = xav_amir_nhr_prune_pass(Edges, Cands, nil, nil),
    case al_truthy(al_nth(2, Pr)) of
        true -> xav_amir_nhr_fix(al_nth(1, Pr), al_nth(0, Pr));
        false -> al_nth(0, Pr)
    end.

%% Independently compute the set of MIR functions in `fents` proven free of allocation and unsaved `r12`/`r13` use.
% -spec xav_amir_compute_nhr_set(list(), xai_str_set()) -> xai_str_set().
xav_amir_compute_nhr_set(Fents, StrictNoalloc) ->
    Init = xav_amir_nhr_init(Fents, StrictNoalloc, #{}, nil),
    case al_null(al_cdr(Init)) of
        true -> al_car(Init);
        false -> xav_amir_nhr_fix(al_cdr(Init), al_car(Init))
    end.

%% Drop frame-local no-heap-regs metadata on frame teardown while retaining any unrestored `r12`/`r13` dirty bits.
% -spec xav_amir_nhr_teardown_fpm(xai_fp_map()) -> xai_fp_map().
xav_amir_nhr_teardown_fpm(Fpm) ->
    F1 = case maps:is_key(38, Fpm) of
        true -> maps:remove(38, Fpm);
        false -> Fpm
    end,
    Cs = (al_map_get_or(F1, 39, 0) band 12),
    case (Cs =:= 0) of
        true ->
            case maps:is_key(39, F1) of
                true -> maps:remove(39, F1);
                false -> F1
            end;
        false -> al_put(F1, 39, Cs)
    end.

%% AIR GC-slot range: [-8*(nslots+1) .. -16] (slots 0..nslots-1; saved roots occupy first k slots!)
% -spec xav_amir_is_gc_slot_p(boolean(), boolean(), integer(), integer()) -> boolean().
xav_amir_is_gc_slot_p(Framed, HasPushi, Nslots, Off) ->
    case al_truthy(Framed) of
        true ->
            case al_truthy(HasPushi) of
                true ->
                    ((Nslots > 0) andalso (Off =< -16) andalso (Off >= al_wrap((-8 * al_wrap((Nslots + 1))))));
                false -> nil
            end;
        false -> nil
    end.

%% Taint every 8-byte aligned GC root slot overlapping `[lo, hi)` within `[gc-lo, -8)` as holding raw/unrooted data.
% -spec xav_amir_taint_gc_range(integer(), integer(), integer(), xai_rslots_map()) -> xai_rslots_map().
xav_amir_taint_gc_range(Lo, Hi, GcLo, Rslots) ->
    Alo = case (Lo > GcLo) of
        true -> Lo;
        false -> GcLo
    end,
    Ahi = case (Hi < -8) of
        true -> Hi;
        false -> -8
    end,
    case (Alo >= Ahi) of
        true -> Rslots;
        false -> xav_taint_gc_loop(xav_align_down_8(Alo), xav_align_down_8(al_wrap((Ahi - 1))), Rslots)
    end.

%% Clip an AIR stack store span [lo, hi) below the frame header (-8) and apply coverage-aware raw tainting at any depth
%% (no floor: a raw spill far below the GC window must not leave a stale clean tag that a later 8-byte reload trusts).
% -spec xav_amir_taint_store_range(integer(), integer(), xai_rslots_map()) -> xai_rslots_map().
xav_amir_taint_store_range(Lo, Hi, Rslots) ->
    Ahi = case (Hi < -8) of
        true -> Hi;
        false -> -8
    end,
    case (Lo >= Ahi) of
        true -> Rslots;
        false -> xav_taint_store_loop(xav_align_down_8(Lo), xav_align_down_8(al_wrap((Ahi - 1))), Lo, Hi, Rslots)
    end.

%% Check whether any tainted stack offset in `ks` falls inside the active GC root-slot range.
% -spec xav_amir_rslots_has_gc_loop(xai_int_list(), xai_rslots_map(), boolean(), boolean(), integer()) -> boolean().
xav_amir_rslots_has_gc_loop(Ks, Rslots, Framed, HasPushi, Nslots) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case ((not (maps:get(al_car(Ks), Rslots, nil) =:= nfx)) andalso
            (not (maps:get(al_car(Ks), Rslots, nil) =:= fx)) andalso
            al_truthy(xav_amir_is_gc_slot_p(Framed, HasPushi, Nslots, al_car(Ks)))) of
            true -> true;
            false -> xav_amir_rslots_has_gc_loop(al_cdr(Ks), Rslots, Framed, HasPushi, Nslots)
        end
    end.

%% Fast-path check for whether any active GC root slot is currently tainted with raw/uninitialized data at a safepoint.
% -spec xav_amir_rslots_has_gc_p(xai_rslots_map(), boolean(), boolean(), integer()) -> boolean().
xav_amir_rslots_has_gc_p(Rslots, Framed, HasPushi, Nslots) ->
    case ((not al_truthy(Framed)) orelse
        (not al_truthy(HasPushi)) orelse
        (Nslots =< 0) orelse
        (al_len(Rslots) =:= 0)) of
        true -> nil;
        false -> xav_amir_rslots_has_gc_loop(maps:keys(Rslots), Rslots, Framed, HasPushi, Nslots)
    end.

%% Check whether a stack write spanning `[lo, hi)` overlaps any 8-byte slot holding a saved callee-saved register.
% -spec xav_amir_soffs_overlap_p(xai_int_list(), xai_int_int_map(), integer(), integer()) -> boolean().
xav_amir_soffs_overlap_p(Ks, Soffs, Lo, Hi) ->
    xav_list_any_p(
        fun(K) -> Off = maps:get(K, Soffs, nil),
            ((Lo < al_wrap((Off + 8))) andalso (Hi > Off)) end,
        Ks
    ).

%% True if any saved callee-saved slot [rbp+off..off+8) lies below nrsp (i.e. off < nrsp + 8).
% -spec xav_amir_soffs_popped_p(xai_int_list(), xai_int_int_map(), integer()) -> boolean().
xav_amir_soffs_popped_p(Ks, Soffs, NrspRbp) ->
    xav_list_any_p(fun(K) -> (maps:get(K, Soffs, nil) < NrspRbp) end, Ks).

%% Compare every key in `ks` for identical saved-register stack offsets across two `soffs` maps.
% -spec xav_amir_soffs_eq_loop(xai_int_list(), xai_int_int_map(), xai_int_int_map()) -> boolean().
xav_amir_soffs_eq_loop(Ks, A, B) ->
    xav_list_all_p(
        fun(K) -> (maps:is_key(K, B) andalso (maps:get(K, A, nil) =:= maps:get(K, B, nil))) end,
        Ks
    ).

%% Return true when two callee-saved register offset maps have identical entries.
% -spec xav_amir_soffs_eq_p(xai_int_int_map(), xai_int_int_map()) -> boolean().
xav_amir_soffs_eq_p(A, B) ->
    case (al_len(A) =:= al_len(B)) of
        true ->
            xav_amir_soffs_eq_loop(maps:keys(A), A, B);
        false -> nil
    end.

%% Check structural equality of two 11-field AIR MIR abstract states to detect worklist fixed-point convergence.
% -spec xav_amir_st_eq_p(list(), list()) -> boolean().
xav_amir_st_eq_p(S1, S2) ->
    case (al_nth(0, S1) =:= al_nth(0, S2)) of
        true ->
            case (al_nth(1, S1) =:= al_nth(1, S2)) of
                true ->
                    case (al_nth(2, S1) =:= al_nth(2, S2)) of
                        true ->
                            case (al_nth(3, S1) =:= al_nth(3, S2)) of
                                true ->
                                    case (al_nth(4, S1) =:= al_nth(4, S2)) of
                                        true ->
                                            case (al_nth(5, S1) =:= al_nth(5, S2)) of
                                                true ->
                                                    case (al_nth(8, S1) =:= al_nth(8, S2)) of
                                                        true ->
                                                            case (al_nth(9, S1) =:= al_nth(9, S2)) of
                                                                true ->
                                                                    case (al_nth(6, S1) =:= al_nth(6, S2)) of
                                                                        true ->
                                                                            case al_truthy(xav_amir_soffs_eq_p(al_nth(7, S1), al_nth(7, S2))) of
                                                                                true ->
                                                                                    (al_nth(10, S1) =:= al_nth(10, S2));
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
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

%% Merge AIR MIR states at CFG join: rsp, framed(1), has-pushi(2), rbp-saved(4), saved-cs(56), nslots and the catch
%% records this function installed (fpm key 35) MUST match!
% -spec xav_amir_st_merge(list(), list(), string(), integer()) -> {boolean(), any()}.
xav_amir_st_merge(Old, New, FnName, Blk) ->
    Rsp1 = al_nth(0, Old),
    Rsp2 = al_nth(0, New),
    Ns1 = al_nth(1, Old),
    Ns2 = al_nth(1, New),
    Fl1 = al_nth(2, Old),
    Fl2 = al_nth(2, New),
    case (not (Rsp1 =:= Rsp2)) of
        true -> {values, nil, (FnName ++ " blk#" ++ al_str(Blk) ++ ": MIR stack depth mismatch at merge (" ++ al_str(Rsp1) ++ " vs " ++ al_str(Rsp2) ++ ")")};
        false -> case (not ((Fl1 band 1087) =:= (Fl2 band 1087))) of
            true -> {values, nil, (FnName ++ " blk#" ++ al_str(Blk) ++ ": MIR frame state mismatch at merge (" ++ al_str((Fl1 band 1087)) ++ " vs " ++ al_str((Fl2 band 1087)) ++ ")")};
            false -> case (al_truthy(xav_flag_p(Fl1, 2)) andalso
                (not (Ns1 =:= Ns2)) andalso
                (not al_truthy(xav_flag_p(Fl1, 1024)))) of
                true -> {values, nil, (FnName ++ " blk#" ++ al_str(Blk) ++ ": MIR nslots mismatch at merge (" ++ al_str(Ns1) ++ " vs " ++ al_str(Ns2) ++ ")")};
                false -> case (not al_truthy(xav_amir_soffs_eq_p(al_nth(7, Old), al_nth(7, New)))) of
                    true -> {values, nil, (FnName ++ " blk#" ++ al_str(Blk) ++ ": MIR saved-root slot offsets mismatch at merge")};
                    false -> case (not (al_map_get_or(al_nth(10, Old), 35, nil) =:= al_map_get_or(al_nth(10, New), 35, nil))) of
                        true -> {values, nil, (FnName ++ " blk#" ++ al_str(Blk) ++ ": MIR catch record nesting mismatch at merge")};
                        false -> case (not (al_map_get_or(al_nth(10, Old), 38, 0) =:= al_map_get_or(al_nth(10, New), 38, 0))) of
                            true -> {values, nil, (FnName ++ " blk#" ++ al_str(Blk) ++ ": MIR no-heap-regs frame header mismatch at merge")};
                            false -> case (not ((al_map_get_or(al_nth(10, Old), 39, 0) band 3) =:= (al_map_get_or(al_nth(10, New), 39, 0) band 3))) of
                                true -> {values, nil, (FnName ++ " blk#" ++ al_str(Blk) ++ ": MIR no-heap-regs saved-reg state mismatch at merge")};
                                false -> StructFl = (Fl1 band 1087),
                                DirtyFl = ((Fl1 bor Fl2) band 448),
                                ProFl = ((Fl1 band Fl2) band 31232),
                                Mfl = ((StructFl bor (DirtyFl bor ProFl)) bor al_wrap((case (xav_hi(Fl1) > xav_hi(Fl2)) of
    true -> xav_hi(Fl1);
    false -> xav_hi(Fl2)
end bsl 16))),
                                {values, true, xav_amir_mk_st(
    Rsp1,
    case (Ns2 < Ns1) of
        true -> Ns2;
        false -> Ns1
    end,
    Mfl,
    (al_nth(3, Old) band al_nth(3, New)),
    (al_nth(4, Old) band al_nth(4, New)),
    xav_vk_join(al_nth(5, Old), al_nth(5, New)),
    xav_rslots_merge(al_nth(6, Old), al_nth(6, New)),
    al_nth(7, Old),
    (al_nth(8, Old) band al_nth(8, New)),
    (al_nth(9, Old) bor al_nth(9, New)),
    xav_fpm_merge(al_nth(10, Old), al_nth(10, New))
)}
                            end
                        end
                    end
                end
            end
        end
    end.

%% Running-count AIR frames (xa-be-x64-gcd, flag bit 1024): mark the slots of rbp-offset range [lo, hi) below the
%% active GC window (slots start at -16) and no deeper than -408 as 'uninit, freshly reserved or left unscanned across
%% a GC-capable call; with KEEP-RAW, slots known raw stay raw.
xav_amir_uninit_below_window(Lo, Hi, Nslots, Rslots, KeepRaw) ->
    Top = case (Nslots > 0) of
        true -> al_wrap((-8 * al_wrap((Nslots + 1))));
        false -> -8
    end,
    H = case (Hi < Top) of
        true -> Hi;
        false -> Top
    end,
    L = case (Lo > -408) of
        true -> Lo;
        false -> -408
    end,
    case (L >= H) of
        true -> Rslots;
        false ->
            xav_uninit_range_loop(
                xav_align_down_8(al_wrap((H - 1))),
                (al_wrap((L + 7)) band -8),
                Rslots,
                KeepRaw
            )
    end.

%% True when the rbp-offset byte range [lo, lo+w) overlaps a GC slot of an n-slot AIR frame (slot i at -16-8i)
%% marked 'uninit: never written since reserved, or left unscanned across a GC-capable call.
xav_amir_uninit_gc_read_p(Rslots, Lo, W, N) ->
    S = xav_align_down_8(Lo),
    case (S >= al_wrap((Lo + W))) of
        true -> nil;
        false -> case ((S =< -16) andalso
            (S >= al_wrap((-8 * al_wrap((N + 1))))) andalso
            (maps:get(S, Rslots, nil) =:= uninit)) of
            true -> true;
            false -> xav_amir_uninit_gc_read_p(
                Rslots,
                al_wrap((S + 8)),
                al_wrap((W - al_wrap((al_wrap((S + 8)) - Lo)))),
                N
            )
        end
    end.

%% AIR GC-root window check at a GC call: a raw-tagged slot below HI (scanned on some path) or an 'uninit slot below
%% LO (scanned on every path) holds a value the GC must not see.
xav_amir_rslots_bad_loop(Ks, Rslots, Framed, HasPushi, Lo, Hi) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            V = maps:get(al_car(Ks), Rslots, nil),
            case ((V =:= nfx) orelse (V =:= fx)) of
                true -> nil;
                false -> case (V =:= uninit) of
                    true -> xav_amir_is_gc_slot_p(Framed, HasPushi, Lo, al_car(Ks));
                    false -> xav_amir_is_gc_slot_p(Framed, HasPushi, Hi, al_car(Ks))
                end
            end
        end) of
            true -> true;
            false -> xav_amir_rslots_bad_loop(al_cdr(Ks), Rslots, Framed, HasPushi, Lo, Hi)
        end
    end.

%% True when an AIR GC call would scan a bad slot (see xav-amir-rslots-bad-loop); HI below LO counts as LO.
xav_amir_rslots_bad_p(Rslots, Framed, HasPushi, Lo, Hi) ->
    H = case (Hi > Lo) of
        true -> Hi;
        false -> Lo
    end,
    case ((not al_truthy(Framed)) orelse
        (not al_truthy(HasPushi)) orelse
        (H =< 0) orelse
        (al_len(Rslots) =:= 0)) of
        true -> nil;
        false -> xav_amir_rslots_bad_loop(maps:keys(Rslots), Rslots, Framed, HasPushi, Lo, H)
    end.

%% AIR running GC slot count store (142 rbp -8 c): only in a running-count frame body (bit 1024, prologue done), never
%% below its saved callee roots, within the allocated stack, and never covering a raw/uninit slot (all slots below the
%% new count must hold GC-safe values).
xav_amir_count_store(Ins, St, FnName, Idx) ->
    C = al_nth(3, Ins),
    Rsp = al_nth(0, St),
    Flags = al_nth(2, St),
    Soffs = al_nth(7, St),
    Framed = xav_flag_p(Flags, 1),
    HasPushi = xav_flag_p(Flags, 2),
    case (not (al_truthy(Framed) andalso
        al_truthy(HasPushi) andalso
        al_truthy(xav_flag_p(Flags, 1024)) andalso
        (not al_truthy(xav_flag_p(Flags, 512))))) of
        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC slot count store outside a running-count frame body")};
        false -> case (C < al_len(Soffs)) of
            true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC slot count " ++ al_str(C) ++ " below the saved callee roots")};
            false -> case (C > 50) of
                true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC slot count " ++ al_str(C) ++ " above the running-count limit 50")};
                false -> case (Rsp > al_wrap((-8 * al_wrap((C + 2))))) of
                    true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC slot count " ++ al_str(C) ++ " exceeds allocated stack rsp=" ++ al_str(Rsp))};
                    false -> case al_truthy(xav_amir_rslots_has_gc_p(al_nth(6, St), Framed, HasPushi, C)) of
                        true -> {values, nil, St, (FnName ++ "@" ++ al_str(Idx) ++ ": GC slot count " ++ al_str(C) ++ " covers a raw/uninit slot")};
                        false -> {values, true, xav_amir_mk_st(
    Rsp,
    C,
    xav_hi_set(Flags, C),
    al_nth(3, St),
    al_nth(4, St),
    al_nth(5, St),
    al_nth(6, St),
    Soffs,
    al_nth(8, St),
    al_nth(9, St),
    al_nth(10, St)
), nil}
                    end
                end
            end
        end
    end.

%% Thread-context words that hold Alien values: aligned 8-byte slots in the GC-scanned mv-roots (232..263), root-stash
%% (65480) and JEV/parse cache (69744..69799) regions plus the extra-args buffer (512..8703). Every unaligned offset
%% and every other gs: word (TC base, nursery/old-space bounds, stack limit, catch chain, MV count/marker, JIT root
%% table pointers, sandbox state, counters) is a raw machine word (R2-03).
% -spec xav_tc_value_off_p(integer()) -> boolean().
xav_tc_value_off_p(Off) ->
    (((Off band 7) =:= 0) andalso
        (((Off >= 232) andalso (Off < 264)) orelse
            ((Off >= 512) andalso (Off < 8704)) orelse
            ((Off >= 65480) andalso (Off < 65488)) orelse
            ((Off >= 69744) andalso (Off < 69800)))).

%% True when a 64-bit load of `[base+disp]` through TC provenance `p` does not read an aligned Alien-value word
%% (xav-tc-value-off-p through the exact TC base 'tcb): raw TC words (gs:[328] fuel, gs:[216] mv-count, nursery/FFI
%% heap bounds, catch-record fields including `[ctop+24]`), unaligned TC slices and unknown offsets all load raw (2).
% local
% -spec xav_tc_raw_load_p(any(), any()) -> boolean().
xav_tc_raw_load_p(P, Disp) ->
    case (P =:= nil orelse P =:= []) of
        true -> nil;
        false -> case ((is_list(P) andalso P =/= []) andalso
            (al_car(P) =:= tcb) andalso
            is_number(al_cdr(P)) andalso
            is_number(Disp) andalso
            (Disp >= -1000000000) andalso
            (Disp =< 1000000000)) of
            true -> (not al_truthy(xav_tc_value_off_p(al_wrap((al_cdr(P) + Disp)))));
            false -> true
        end
    end.

%% True when an AIR MIR load leaves a word that is never an Alien value in its destination, which must then be raw (2)
%% rather than "any" (3), so it can neither enter a GC root nor serve as a header-untag base (R2-03): a frame header or
%% caller-frame word (the [rbp-8] slot count, saved rbp, return address, anything above, an unaligned frame word, or any
%% unframed rbp/rsp/fp-copy stack load), a frame slot still marked 'uninit since `sub rsp` reserved it (`rc-frame` nil:
%% outside running-count frames, where 'uninit only ever means never written; a running-count frame also marks slots
%% left unscanned across a GC call 'uninit, and the compiler legitimately keeps fixnums there), a loaded heap-object
%% header word (`aux1`: provenance after the load), or a thread-context word outside xav-tc-value-off-p (both direct
%% gs: and 'tcb-based loads, unaligned offsets, catch-record words and unknown TC offsets included, plus any SIB load
%% with a frame- or TC-derived base or index). Covers mov-rm (2), mov-rgs (70), SIB loads (44) and lock xadd / xchg /
%% cmpxchg (72..74). A load through any other raw base stays "any": the backend addresses heap fields through raw
%% `lea r, [obj + off - tag]` pointers.
% -spec xav_amir_raw_load_p(list(), integer(), boolean(), boolean(), xai_rslots_map(), integer(), xai_fp_map()) -> boolean().
xav_amir_raw_load_p(Ins, Rsp, Framed, RcFrame, Rslots, Aux1, Fpm) ->
    Op = al_car(Ins),
    case (Op =:= 70) of
        true -> (not al_truthy(xav_tc_value_off_p(al_nth(2, Ins))));
        false -> case (Op =:= 2) of
            true -> Base = al_nth(2, Ins),
            Off = al_nth(3, Ins),
            Be = xav_fp_base_ea(Base, Rsp, Framed, Fpm),
            case (Be =:= raw) of
                true -> true;
                false -> case (al_truthy(Framed) andalso is_number(Be)) of
                    true -> Roff = al_wrap((al_wrap((Be + Off)) + 8)),
                    ((not ((Roff band 7) =:= 0)) orelse
                        (Roff > -16) orelse
                        ((not al_truthy(RcFrame)) andalso (maps:get(Roff, Rslots, nil) =:= uninit)));
                    false -> case is_number(Be) of
                        true -> true;
                        false -> case al_truthy(xav_tc_raw_load_p(xav_fpm_tc_prov(Fpm, Base), Off)) of
                            true -> true;
                            false -> xav_amir_hdr_has_p(Aux1, al_nth(1, Ins))
                        end
                    end
                end
            end;
            false -> case (Op =:= 44) of
                true -> ((not al_null(xav_fp_base_ea(al_nth(2, Ins), Rsp, Framed, Fpm))) orelse
                    (not al_null(xav_fp_base_ea(al_nth(3, Ins), Rsp, Framed, Fpm))) orelse
                    (not al_null(xav_fpm_tc_prov(Fpm, al_nth(2, Ins)))) orelse
                    (not al_null(xav_fpm_tc_prov(Fpm, al_nth(3, Ins)))));
                false -> case ((Op =:= 72) orelse (Op =:= 73) orelse (Op =:= 74)) of
                    true -> case (not al_null(xav_fp_base_ea(al_nth(1, Ins), Rsp, Framed, Fpm))) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xav_tc_raw_load_p(xav_fpm_tc_prov(Fpm, al_nth(1, Ins)), al_nth(2, Ins))
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Runtime helpers proven to always return a tagged 61-bit fixnum (low 3 bits == 0, never nil, pointer, or BigInt),
%% so AIR MIR sets `aux.fx` on `rax` after calling them (allowing `imul` by an odd immediate to stay tagged).
% -spec xav_rt_fx_ret_p(any()) -> boolean().
xav_rt_fx_ret_p(Tgt) ->
    (is_list(Tgt) andalso
        ((Tgt =:= "rt_b_len") orelse
            (Tgt =:= "rt_b_length") orelse
            (Tgt =:= "rt_b_string_length") orelse
            (Tgt =:= "rt_b_vec_len") orelse
            (Tgt =:= "rt_b_map_len") orelse
            (Tgt =:= "rt_b_pvec_len") orelse
            (Tgt =:= "rt_b_slice_len") orelse
            (Tgt =:= "rt_b_f64_vec_len") orelse
            (Tgt =:= "rt_b_i64_vec_len") orelse
            (Tgt =:= "rt_b_f32_vec_len") orelse
            (Tgt =:= "rt_b_i32_vec_len") orelse
            (Tgt =:= "rt_b_u8_vec_len") orelse
            (Tgt =:= "rt_b_char_code_at") orelse
            (Tgt =:= "rt_b_slice_ref") orelse
            (Tgt =:= "rt_b_u8_vec_ref") orelse
            (Tgt =:= "rt_b_i32_vec_ref") orelse
            (Tgt =:= "rt_b_fx_add") orelse
            (Tgt =:= "rt_b_fx_sub") orelse
            (Tgt =:= "rt_b_fx_mul") orelse
            (Tgt =:= "rt_b_fx_div") orelse
            (Tgt =:= "rt_b_fx_mod") orelse
            (Tgt =:= "rt_b_fxand") orelse
            (Tgt =:= "rt_b_fxor") orelse
            (Tgt =:= "rt_b_fxxor") orelse
            (Tgt =:= "rt_b_fxshl") orelse
            (Tgt =:= "rt_b_fxshr"))).

%% Destination register of an xav-amir-raw-load-p load: cmpxchg (74) leaves the old value in rax.
% -spec xav_amir_load_dst(list()) -> integer().
xav_amir_load_dst(Ins) ->
    case al_car(Ins) of
        74 -> 0;
        AlCase_1 when AlCase_1 =:= 72; AlCase_1 =:= 73 -> al_nth(3, Ins);
        _ -> al_nth(1, Ins)
    end.

%% Update value-kind, raw-slots & nfx for AIR MIR non-call instructions (handles R5 140..150 & l.tag add-ri on alloc-ptr!)
% -spec xav_amir_update_vkind(list(), any(), integer(), integer(), integer(), integer(), boolean(), boolean(), integer(), integer(), integer(), integer(), xai_rslots_map(), integer(), xai_str_set(), xai_fp_map()) -> any().
xav_amir_update_vkind(Ins, PrevIns, PrevVk, PrevAux, PrevNfx, Rsp, Framed, HasPushi, Nslots, Amask, Aux, Vk, Rslots, Nfx, CodeLbls, Fpm) ->
    Op = al_car(Ins),
    case Op of
        140 -> D = al_nth(2, Ins),
        {values, xav_vk_set(Vk, D, 2), Rslots, xav_nfx_clr(Nfx, D)};
        AlCase_1 when AlCase_1 =:= 141; AlCase_1 =:= 143 -> D_1 = al_nth(1, Ins),
        {values, xav_vk_set(Vk, D_1, 2), Rslots, xav_nfx_clr(Nfx, D_1)};
        145 -> D_2 = al_nth(2, Ins),
        {values, xav_vk_set(Vk, D_2, 2), Rslots, xav_nfx_clr(Nfx, D_2)};
        16 -> D_3 = al_nth(1, Ins),
        Lbl = al_nth(2, Ins),
        case al_truthy(xav_amir_rrip_val_lbl_p(Lbl, CodeLbls)) of
            true ->
                xav_update_vkind(
                    Ins,
                    PrevIns,
                    PrevVk,
                    PrevNfx,
                    Rsp,
                    Framed,
                    Nslots,
                    Vk,
                    Rslots,
                    nil,
                    Nfx,
                    CodeLbls,
                    Fpm
                );
            false -> {values, xav_vk_set(Vk, D_3, 2), Rslots, xav_nfx_clr(Nfx, D_3)}
        end;
        142 -> Base = al_nth(1, Ins),
        Off = al_nth(2, Ins),
        Imm = al_nth(3, Ins),
        Be = xav_fp_base_ea(Base, Rsp, Framed, Fpm),
        case (al_truthy(Framed) andalso is_number(Be)) of
            true ->
                Roff = al_wrap((al_wrap((Be + Off)) + 8)),
                case (((Roff band 7) =:= 0) andalso (Roff =< -16)) of
                    true -> case (Imm =:= 7) of
                        true -> {values, Vk, al_put(Rslots, Roff, nfx), Nfx};
                        false -> case (al_mod(Imm, 8) =:= 0) of
                            true -> {values, Vk, al_put(Rslots, Roff, fx), Nfx};
                            false -> {values, Vk, al_put(Rslots, Roff, true), Nfx}
                        end
                    end;
                    false -> {values, Vk, xav_amir_taint_store_range(Roff, al_wrap((Roff + 8)), Rslots), Nfx}
                end;
            false -> {values, Vk, Rslots, Nfx}
        end;
        144 -> Base_1 = al_nth(1, Ins),
        Off_1 = al_nth(2, Ins),
        Be_1 = xav_fp_base_ea(Base_1, Rsp, Framed, Fpm),
        case (al_truthy(Framed) andalso is_number(Be_1)) of
            true ->
                Roff_1 = al_wrap((al_wrap((Be_1 + Off_1)) + 8)),
                {values, Vk, xav_amir_taint_store_range(Roff_1, al_wrap((Roff_1 + 2)), Rslots), Nfx};
            false -> {values, Vk, Rslots, Nfx}
        end;
        148 -> Dst = al_nth(1, Ins),
        Base_2 = al_nth(2, Ins),
        Idx = al_nth(3, Ins),
        Scale = al_nth(4, Ins),
        Disp = al_nth(5, Ins),
        Bk = xav_vk_get(Vk, Base_2),
        Ik = case (Scale =:= 3) of
            true -> 1;
            false -> xav_vk_get(Vk, Idx)
        end,
        Infx = case (Scale =:= 3) of
            true -> nil;
            false -> xav_nfx_p(Nfx, Idx)
        end,
        K = case ((Bk =:= 2) orelse
            (Ik =:= 2) orelse
            al_truthy(xav_nfx_p(Nfx, Base_2)) orelse
            al_truthy(Infx) orelse
            (not ((Disp band 7) =:= 0))) of
            true -> 2;
            false -> case ((Bk =:= 1) andalso (Ik =:= 1)) of
                true -> 1;
                false -> 3
            end
        end,
        {values, xav_vk_set(Vk, Dst, K), Rslots, xav_nfx_clr(Nfx, Dst)};
        150 -> {values, Vk, Rslots, Nfx};
        177 -> D_4 = al_nth(1, Ins),
        {values, xav_vk_set(Vk, D_4, 2), Rslots, xav_nfx_clr(Nfx, D_4)};
        12 -> Dst_1 = al_nth(1, Ins),
        Imm_1 = al_nth(2, Ins),
        case ((Imm_1 =:= 8) andalso
            (not (PrevIns =:= nil orelse PrevIns =:= [])) andalso
            (al_car(PrevIns) =:= 35) andalso
            (al_nth(1, PrevIns) =:= Dst_1) andalso
            (al_nth(2, PrevIns) =:= 8) andalso
            al_truthy(xav_amir_hdr_has_p(PrevAux, Dst_1))) of
            true -> {values, xav_vk_set(Vk, Dst_1, 1), Rslots, xav_nfx_clr(Nfx, Dst_1)};
            false ->
                xav_update_vkind(
                    Ins,
                    PrevIns,
                    PrevVk,
                    PrevNfx,
                    Rsp,
                    Framed,
                    Nslots,
                    Vk,
                    Rslots,
                    nil,
                    Nfx,
                    CodeLbls,
                    Fpm
                )
        end;
        26 -> D_5 = al_nth(1, Ins),
        S = al_nth(2, Ins),
        IsFxAnd = case xav_amir_fx_has_p(Aux, D_5) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                xav_amir_fx_has_p(Aux, S)
        end,
        case al_truthy(IsFxAnd) of
            true -> {values, xav_vk_set(Vk, D_5, 1), Rslots, xav_nfx_clr(Nfx, D_5)};
            false ->
                xav_update_vkind(
                    Ins,
                    PrevIns,
                    PrevVk,
                    PrevNfx,
                    Rsp,
                    Framed,
                    Nslots,
                    Vk,
                    Rslots,
                    nil,
                    Nfx,
                    CodeLbls,
                    Fpm
                )
        end;
        37 -> D_6 = al_nth(1, Ins),
        S_1 = al_nth(2, Ins),
        IsFxProd = case xav_amir_fx_has_p(Aux, D_6) of
            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
            _ ->
                xav_amir_fx_has_p(Aux, S_1)
        end,
        case al_truthy(IsFxProd) of
            true -> {values, xav_vk_set(Vk, D_6, 1), Rslots, xav_nfx_clr(Nfx, D_6)};
            false ->
                xav_update_vkind(
                    Ins,
                    PrevIns,
                    PrevVk,
                    PrevNfx,
                    Rsp,
                    Framed,
                    Nslots,
                    Vk,
                    Rslots,
                    nil,
                    Nfx,
                    CodeLbls,
                    Fpm
                )
        end;
        11 -> Dst_2 = al_nth(1, Ins),
        Imm_2 = al_nth(2, Ins),
        case ((not ((Amask band xav_bit(Dst_2)) =:= 0)) andalso (Imm_2 >= 1) andalso (Imm_2 =< 6)) of
            true -> {values, xav_vk_set(Vk, Dst_2, 1), Rslots, xav_nfx_set(Nfx, Dst_2)};
            false ->
                xav_update_vkind(
                    Ins,
                    PrevIns,
                    PrevVk,
                    PrevNfx,
                    Rsp,
                    Framed,
                    Nslots,
                    Vk,
                    Rslots,
                    nil,
                    Nfx,
                    CodeLbls,
                    Fpm
                )
        end;
        14 -> Dst_3 = al_nth(1, Ins),
        Base_3 = al_nth(2, Ins),
        Disp_1 = al_nth(3, Ins),
        case ((not ((Amask band xav_bit(Base_3)) =:= 0)) andalso (not ((Disp_1 band 7) =:= 0))) of
            true -> {values, xav_vk_set(Vk, Dst_3, 1), Rslots, xav_nfx_set(Nfx, Dst_3)};
            false -> case ((Disp_1 =:= -8) andalso
                (not (PrevIns =:= nil orelse PrevIns =:= [])) andalso
                (al_car(PrevIns) =:= 35) andalso
                (al_nth(1, PrevIns) =:= Base_3) andalso
                (al_nth(2, PrevIns) =:= 8) andalso
                al_truthy(xav_amir_hdr_has_p(PrevAux, Base_3))) of
                true -> {values, xav_vk_set(Vk, Dst_3, 1), Rslots, xav_nfx_clr(Nfx, Dst_3)};
                false -> xav_update_vkind(
                    Ins,
                    PrevIns,
                    PrevVk,
                    PrevNfx,
                    Rsp,
                    Framed,
                    Nslots,
                    Vk,
                    Rslots,
                    nil,
                    Nfx,
                    CodeLbls,
                    Fpm
                )
            end
        end;
        2 -> Dst_4 = al_nth(1, Ins),
        Base_4 = al_nth(2, Ins),
        Off_2 = al_nth(3, Ins),
        Be_2 = xav_fp_base_ea(Base_4, Rsp, Framed, Fpm),
        case (Be_2 =:= raw) of
            true -> {values, xav_vk_set(Vk, Dst_4, 2), Rslots, xav_nfx_clr(Nfx, Dst_4)};
            false -> case (al_truthy(Framed) andalso is_number(Be_2)) of
                true -> Roff_2 = al_wrap((al_wrap((Be_2 + Off_2)) + 8)),
                {values, xav_vk_set(
    Vk,
    Dst_4,
    xav_frame_load_kind(Roff_2, -16, Rslots, xav_amir_is_gc_slot_p(Framed, HasPushi, Nslots, Roff_2))
), Rslots, xav_nfx_put(Nfx, Dst_4, (((Roff_2 band 7) =:= 0) andalso (maps:get(Roff_2, Rslots, nil) =:= nfx)))};
                false -> case is_number(Be_2) of
                    true -> {values, xav_vk_set(Vk, Dst_4, 2), Rslots, xav_nfx_clr(Nfx, Dst_4)};
                    false -> {values, xav_vk_set(Vk, Dst_4, 3), Rslots, xav_nfx_clr(Nfx, Dst_4)}
                end
            end
        end;
        3 -> Base_5 = al_nth(1, Ins),
        Off_3 = al_nth(2, Ins),
        Src = al_nth(3, Ins),
        Be_3 = xav_fp_base_ea(Base_5, Rsp, Framed, Fpm),
        case (al_truthy(Framed) andalso is_number(Be_3)) of
            true ->
                Roff_3 = al_wrap((al_wrap((Be_3 + Off_3)) + 8)),
                case (((Roff_3 band 7) =:= 0) andalso (Roff_3 =< -16)) of
                    true -> Sk = xav_vk_get(Vk, Src),
                    case ((Sk =:= 1) andalso al_truthy(xav_amir_fx_has_p(Aux, Src))) of
                        true -> {values, Vk, al_put(Rslots, Roff_3, fx), Nfx};
                        false -> case ((Sk =:= 2) orelse (Sk =:= 0)) of
                            true -> {values, Vk, al_put(Rslots, Roff_3, true), Nfx};
                            false -> case al_truthy(xav_nfx_p(Nfx, Src)) of
                                true -> {values, Vk, al_put(Rslots, Roff_3, nfx), Nfx};
                                false -> {values, Vk, case maps:is_key(Roff_3, Rslots) of
    true -> maps:remove(Roff_3, Rslots);
    false -> Rslots
end, Nfx}
                            end
                        end
                    end;
                    false -> {values, Vk, xav_amir_taint_store_range(Roff_3, al_wrap((Roff_3 + 8)), Rslots), Nfx}
                end;
            false -> {values, Vk, Rslots, Nfx}
        end;
        _ -> xav_amir_update_vkind_b(
            Ins,
            PrevIns,
            PrevVk,
            PrevAux,
            PrevNfx,
            Rsp,
            Framed,
            HasPushi,
            Nslots,
            Amask,
            Aux,
            Vk,
            Rslots,
            Nfx,
            CodeLbls,
            Fpm
        )
    end.

%% Continues xav-amir-update-vkind for partial, lock RMW and float/SIMD stores over AIR slots; others defer to xav-update-vkind.
% local
% -spec xav_amir_update_vkind_b(list(), any(), integer(), integer(), integer(), integer(), boolean(), boolean(), integer(), integer(), integer(), integer(), xai_rslots_map(), integer(), xai_str_set(), xai_fp_map()) -> any().
xav_amir_update_vkind_b(Ins, PrevIns, PrevVk, PrevAux, PrevNfx, Rsp, Framed, HasPushi, Nslots, Amask, Aux, Vk, Rslots, Nfx, CodeLbls, Fpm) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= 39; AlCase_1 =:= 136 -> Base = al_nth(1, Ins),
        Off = al_nth(2, Ins),
        Width = case (Op =:= 136) of
            true -> 4;
            false -> 1
        end,
        Be = xav_fp_base_ea(Base, Rsp, Framed, Fpm),
        case (al_truthy(Framed) andalso is_number(Be)) of
            true ->
                Roff = al_wrap((al_wrap((Be + Off)) + 8)),
                {values, Vk, xav_amir_taint_store_range(Roff, al_wrap((Roff + Width)), Rslots), Nfx};
            false -> {values, Vk, Rslots, Nfx}
        end;
        AlCase_2 when AlCase_2 =:= 72; AlCase_2 =:= 73; AlCase_2 =:= 74 -> Base_1 = al_nth(1, Ins),
        Off_1 = al_nth(2, Ins),
        D = case (Op =:= 74) of
            true -> 0;
            false -> al_nth(3, Ins)
        end,
        Be_1 = xav_fp_base_ea(Base_1, Rsp, Framed, Fpm),
        Fp = case al_truthy(Framed) of true -> is_number(Be_1); false -> nil end,
        Roff_1 = case al_truthy(Fp) of
            true -> al_wrap((al_wrap((Be_1 + Off_1)) + 8));
            false -> 0
        end,
        Lk = case (Be_1 =:= raw) of
            true -> 2;
            false -> case al_truthy(Fp) of
                true -> xav_frame_load_kind(Roff_1, -16, Rslots, xav_amir_is_gc_slot_p(Framed, HasPushi, Nslots, Roff_1));
                false -> case is_number(Be_1) of
                    true -> 2;
                    false -> 3
                end
            end
        end,
        Dk = case (Op =:= 74) of
            true -> xav_vk_join1(Lk, xav_vk_get(Vk, 0));
            false -> Lk
        end,
        Ln = case al_truthy(Fp) of
            true ->
                (((Roff_1 band 7) =:= 0) andalso (maps:get(Roff_1, Rslots, nil) =:= nfx));
            false -> nil
        end,
        Dnfx = case (Op =:= 74) of
            true -> case Ln of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xav_nfx_p(Nfx, 0) end;
            false -> Ln
        end,
        Nrslots = case al_truthy(Fp) of
            true -> xav_amir_taint_store_range(Roff_1, al_wrap((Roff_1 + 8)), Rslots);
            false -> Rslots
        end,
        {values, xav_vk_set(Vk, D, Dk), Nrslots, xav_nfx_put(Nfx, D, Dnfx)};
        AlCase_3 when AlCase_3 =:= 96; AlCase_3 =:= 98; AlCase_3 =:= 107; AlCase_3 =:= 115; AlCase_3 =:= 122; AlCase_3 =:= 128; AlCase_3 =:= 151 -> Base_2 = al_nth(1, Ins),
        Off_2 = al_nth(2, Ins),
        Width_1 = case Op of
            115 -> 4;
            96 -> 8;
            AlCase_4 when AlCase_4 =:= 98; AlCase_4 =:= 151 -> 16;
            _ -> 32
        end,
        Be_2 = xav_fp_base_ea(Base_2, Rsp, Framed, Fpm),
        case (al_truthy(Framed) andalso is_number(Be_2)) of
            true ->
                Roff_2 = al_wrap((al_wrap((Be_2 + Off_2)) + 8)),
                {values, Vk, xav_amir_taint_store_range(Roff_2, al_wrap((Roff_2 + Width_1)), Rslots), Nfx};
            false -> {values, Vk, Rslots, Nfx}
        end;
        _ -> xav_update_vkind(
            Ins,
            PrevIns,
            PrevVk,
            PrevNfx,
            Rsp,
            Framed,
            Nslots,
            Vk,
            Rslots,
            nil,
            Nfx,
            CodeLbls,
            Fpm
        )
    end.

%% GPR whose value `ins` copies out of the general registers into memory, a push slot or an XMM register, or -1:
%% every GPR store (qword, dword, word and byte, rip-relative, gs:, indexed, xadd/xchg/cmpxchg), push, and the
%% GPR-to-XMM movq/cvtsi2sd (79/92). A frame address copied there would reload with no frame provenance.
% -spec xav_amir_escape_src(list()) -> integer().
xav_amir_escape_src(Ins) ->
    case al_car(Ins) of
        AlCase_1 when AlCase_1 =:= 3; AlCase_1 =:= 39; AlCase_1 =:= 41; AlCase_1 =:= 43; AlCase_1 =:= 45; AlCase_1 =:= 72; AlCase_1 =:= 73; AlCase_1 =:= 74; AlCase_1 =:= 136; AlCase_1 =:= 144 -> al_nth(3, Ins);
        AlCase_2 when AlCase_2 =:= 17; AlCase_2 =:= 71; AlCase_2 =:= 79; AlCase_2 =:= 92 -> al_nth(2, Ins);
        18 -> al_nth(1, Ins);
        _ -> -1
    end.

%% The only frame addresses a GPR may hand out: the canonical prologue `push rbp` (the caller's frame pointer, checked
%% by the push rules), rbp and rsp saved into the free catch record h.catch.enter fills (`[slot+8]` and `[slot+16]`
%% through an exact 'cslot base, see xav-fpm-tc-kind; never a copy, a lea result or another register), and the
%% multi-value marker `gs:[224]` set to the caller's post-return rsp (exactly entry_rsp + 8).
% -spec xav_amir_escape_allowed_p(list(), integer(), boolean(), xai_fp_map()) -> boolean().
xav_amir_escape_allowed_p(Ins, Rsp, Framed, Fpm) ->
    Op = al_car(Ins),
    case (Op =:= 18) of
        true -> (al_nth(1, Ins) =:= 5);
        false -> case (Op =:= 3) of
            true -> ((xav_fpm_tc_kind(Fpm, al_nth(1, Ins)) =:= cslot) andalso
                (((al_nth(2, Ins) =:= 8) andalso (al_nth(3, Ins) =:= 5)) orelse
                    ((al_nth(2, Ins) =:= 16) andalso (al_nth(3, Ins) =:= 4))));
            false -> case (Op =:= 71) of
                true -> ((al_nth(1, Ins) =:= 224) andalso (xav_fp_base_ea(al_nth(2, Ins), Rsp, Framed, Fpm) =:= 8));
                false -> nil
            end
        end
    end.

%% Frame-escape check: "", or why `ins` copies a frame-derived GPR out of the register file outside
%% xav-amir-escape-allowed-p (its reload, pop or XMM round trip would carry no frame provenance).
% -spec xav_amir_escape_err(list(), integer(), boolean(), xai_fp_map()) -> string().
xav_amir_escape_err(Ins, Rsp, Framed, Fpm) ->
    Src = xav_amir_escape_src(Ins),
    case (Src < 0) of
        true -> "";
        false -> case al_null(xav_fp_base_ea(Src, Rsp, Framed, Fpm)) of
            true -> "";
            false -> case al_truthy(xav_amir_escape_allowed_p(Ins, Rsp, Framed, Fpm)) of
                true -> "";
                false -> case (al_car(Ins) =:= 18) of
                    true -> "frame-derived address escapes through push";
                    false -> case ((al_car(Ins) =:= 79) orelse (al_car(Ins) =:= 92)) of
                        true -> "frame-derived address escapes into an XMM register";
                        false -> "frame-derived address escapes through a memory store"
                    end
                end
            end
        end
    end.

%% TC escape check: "" or why `ins` copies a TC-derived GPR (any kind, offset or 'raw) out of the register file,
%% where a reload, pop or XMM round trip would carry no TC provenance. The only exits are the h.catch.enter prev link
%% (an exact 'ctop stored at `[cslot+0]`) and gs:[208] (xav-amir-implicit-mem-err admits only an exact 'cslot or
%% 'cprev there).
% -spec xav_amir_tc_escape_err(list(), xai_fp_map()) -> string().
xav_amir_tc_escape_err(Ins, Fpm) ->
    Src = xav_amir_escape_src(Ins),
    Op = al_car(Ins),
    case (Src < 0) of
        true -> "";
        false -> case al_null(xav_fpm_tc_prov(Fpm, Src)) of
            true -> "";
            false -> case ((Op =:= 3) andalso
                (xav_fpm_tc_kind(Fpm, al_nth(1, Ins)) =:= cslot) andalso
                (al_nth(2, Ins) =:= 0) andalso
                (xav_fpm_tc_kind(Fpm, Src) =:= ctop)) of
                true -> "";
                false -> case ((Op =:= 71) andalso (al_nth(1, Ins) =:= 208)) of
                    true -> "";
                    false -> case (Op =:= 18) of
                        true -> "thread-context address escapes through push";
                        false -> case ((Op =:= 79) orelse (Op =:= 92)) of
                            true -> "thread-context address escapes into an XMM register";
                            false -> "thread-context address escapes through a memory store"
                        end
                    end
                end
            end
        end
    end.

%% True when unprivileged MIR store `ins` (through a 'tcb base, or directly with `gs:` op 71/150) may write the
%% thread-context bytes `[off, off+w)`: mv-count and mv-marker gs:[216..232) (a write there forgets the multi-value
%% proofs, xav-amir-step-inst), mv-roots gs:[232..264), the sandbox fuel gs:[328], extra-args gs:[512..8704),
%% extra-argc gs:[200] only as an immediate qword count in 0..1024 (every collection scans gs:[512 .. 512 + 8*count) as
%% roots, so a larger count would make it scan the catch records, the arena stack and memory past the TC block), and,
%% as the direct qword stores of exactly r12 / r13 that `call.ext` makes, the FFI heap pointer and limit gs:[70016] /
%% gs:[70024]. Every other byte is runtime state no unprivileged code may write: the TC base, the GC heap words, the
%% sandbox mode, budgets and xa-try / rt_sb_longjmp unwind record gs:[320..512) (saved rbp, rsp, rip, rbx, r14, r15),
%% the capability mask, the stack limits, the actor hook and arena words, both catch-record stacks and the FFI frame
%% chain; gs:[208] has its own catch-record rules.
% -spec xav_tc_writable_p(list(), integer(), integer()) -> boolean().
xav_tc_writable_p(Ins, Off, W) ->
    Op = al_car(Ins),
    End = al_wrap((Off + W)),
    Imm = case (Op =:= 150) of
        true -> al_nth(2, Ins);
        false -> case (Op =:= 142) of
            true -> al_nth(3, Ins);
            false -> nil
        end
    end,
    (((Off >= 216) andalso (End =< 264)) orelse
        ((Off >= 328) andalso (End =< 336)) orelse
        ((Off >= 512) andalso (End =< 8704)) orelse
        ((Off =:= 200) andalso
            (W =:= 8) andalso
            is_number(Imm) andalso
            (Imm >= 0) andalso
            (Imm =< 1024)) orelse
        ((Op =:= 71) andalso (Off =:= 70016) andalso (al_nth(2, Ins) =:= 12)) orelse
        ((Op =:= 71) andalso (Off =:= 70024) andalso (al_nth(2, Ins) =:= 13))).

%% True when the `w` thread-context bytes at `off` overlap extra-argc gs:[200], the GC root count of extra-args.
% local
% -spec xav_tc_argc_overlap_p(integer(), integer()) -> boolean().
xav_tc_argc_overlap_p(Off, W) ->
    ((Off < 208) andalso (al_wrap((Off + W)) > 200)).

%% Write check for a `w`-byte store at `[base+disp]` through a TC-derived base: "" or why it is refused. An unknown
%% base, offset or displacement fails closed, and so does any write into an active catch record ('ctop, 'cprev);
%% through 'tcb a write may not touch gs:[0], the catch chain gs:[208], either catch-record stack, bytes outside the
%% 128 KiB TC block or any other word outside xav-tc-writable-p; through 'cslot it must fill one field of the free
%% record as h.catch.enter does (xav-amir-cslot-write-err).
% -spec xav_amir_tc_write_err(list(), integer(), any(), integer(), xai_fp_map(), boolean()) -> string().
xav_amir_tc_write_err(Ins, Base, Disp, W, Fpm, HlblP) ->
    P = xav_fpm_tc_prov(Fpm, Base),
    case (P =:= nil orelse P =:= []) of
        true -> "";
        false -> case ((not (is_list(P) andalso P =/= [])) orelse
            (not is_number(al_cdr(P))) orelse
            (not (is_number(Disp) andalso (Disp >= -1000000000) andalso (Disp =< 1000000000)))) of
            true -> "store through thread-context address of unknown offset";
            false -> E = al_wrap((al_cdr(P) + Disp)),
            End = al_wrap((E + W)),
            case (al_car(P) =:= tcb) of
                true -> case ((E < 8) andalso (End > 0)) of
                    true -> "forbidden write to thread-context base gs:[0]";
                    false -> case ((E < 216) andalso (End > 208)) of
                        true -> "catch chain gs:[208] set to a value that is not a catch record";
                        false -> case al_truthy(xav_tc_catch_stack_overlap_p(E, W)) of
                            true -> "forbidden write into the catch-record stack through gs:[0]";
                            false -> case ((E < 0) orelse (End > 131072)) of
                                true -> "store through thread-context address outside the TC block";
                                false -> case al_truthy(xav_tc_writable_p(Ins, E, W)) of
                                    true -> "";
                                    false -> case al_truthy(xav_tc_argc_overlap_p(E, W)) of
                                        true -> "extra-argc gs:[200] set to anything but an immediate count in 0..1024";
                                        false -> ("forbidden write to private thread-context slot gs:[" ++ al_str(E) ++ "] through gs:[0]")
                                    end
                                end
                            end
                        end
                    end
                end;
                false -> case (al_car(P) =:= cslot) of
                    true -> xav_amir_cslot_write_err(Ins, E, W, Fpm, HlblP);
                    false -> "forbidden write into an active catch record"
                end
            end
        end
    end.

%% Free catch-record write check at record offset `e` (`w` bytes) through 'cslot: only a qword `mov` filling one of the
%% four h.catch.enter fields with its value, the prev link (an exact 'ctop), rbp, rsp or the handler (`hlbl-p`: a local
%% code label materialized by lea-rip earlier in the block, which xav-amir-exec-blk gives a catch edge), so an unwind
%% can neither restore a forged rbp/rsp nor resume at an unverified address on this frame's stack; and only once the
%% free slot is proven inside the catch-record stack (fpm key 34 'cbound: the chain is empty, or the h.catch.enter
%% depth check passed, xav-amir-cbound-blk), so a record never lands on the TC words past the stack's end.
% -spec xav_amir_cslot_write_err(list(), integer(), integer(), xai_fp_map(), boolean()) -> string().
xav_amir_cslot_write_err(Ins, E, W, Fpm, HlblP) ->
    Src = case (al_car(Ins) =:= 3) of
        true -> al_nth(3, Ins);
        false -> -1
    end,
    case ((Src < 0) orelse (not (W =:= 8))) of
        true -> "malformed write into the free catch record";
        false -> case ((E =:= 0) andalso (not (xav_fpm_tc_kind(Fpm, Src) =:= ctop))) of
            true -> "catch record prev link is not the catch chain top";
            false -> case ((E =:= 8) andalso (not (Src =:= 5))) of
                true -> "catch record saved rbp is not rbp";
                false -> case ((E =:= 16) andalso (not (Src =:= 4))) of
                    true -> "catch record saved rsp is not rsp";
                    false -> case ((E =:= 24) andalso (not al_truthy(HlblP))) of
                        true -> "catch record handler is not a local code label";
                        false -> case (not ((E =:= 0) orelse (E =:= 8) orelse (E =:= 16) orelse (E =:= 24))) of
                            true -> "malformed write into the free catch record";
                            false -> case (not (al_map_get_or(Fpm, 34, nil) =:= cbound)) of
                                true -> "catch record slot not proven inside the catch-record stack (missing catch depth check)";
                                false -> ""
                            end
                        end
                    end
                end
            end
        end
    end.

%% Install check for gs:[208] := the free 'cslot: "" when all four h.catch.enter fields of this record were written
%% since gs:[208] last changed (fpm key 33, xav-amir-cslot-fill-step) and its saved rsp is the rsp at the lea-rip of
%% its handler; else why not, since an unwind would restore a stale rbp/rsp/handler or an rsp the handler was not
%% materialized for.
% -spec xav_amir_cslot_install_err(xai_fp_map()) -> string().
xav_amir_cslot_install_err(Fpm) ->
    Fs = al_map_get_or(Fpm, 33, nil),
    case (not ((is_list(Fs) andalso Fs =/= []) andalso (al_nth(0, Fs) =:= 15))) of
        true -> "catch record installed before its four h.catch.enter fields were written";
        false -> case (not (al_nth(1, Fs) =:= al_nth(2, Fs))) of
            true -> "catch record saved rsp differs from the rsp of its handler's catch edge";
            false -> ""
        end
    end.

%% Fill state of the free catch record after `ins` (fpm key 33, `(mask saved-rsp handler-rsp handler-label)`), from the
%% state `fpm` before it into `fpm1`: a `mov` through a 'cslot base (already checked by xav-amir-cslot-write-err)
%% records the h.catch.enter field it filled (bit 1 prev link, 2 rbp, 4 rsp, 8 handler), the rsp it saved, and for the
%% handler the rsp at its lea-rip and its local label (the 4th and 3rd elements of the synthetic lea-rip `prev-ins`,
%% xav-amir-lrip-prev), which xav-amir-cstack-step pushes on the catch stack at the install.
% -spec xav_amir_cslot_fill_step(list(), any(), integer(), xai_fp_map(), xai_fp_map()) -> xai_fp_map().
xav_amir_cslot_fill_step(Ins, PrevIns, Rsp, Fpm, Fpm1) ->
    P = case (al_car(Ins) =:= 3) of
        true -> xav_fpm_tc_prov(Fpm, al_nth(1, Ins));
        false -> nil
    end,
    Disp = al_nth(2, Ins),
    case (not ((is_list(P) andalso P =/= []) andalso
        (al_car(P) =:= cslot) andalso
        is_number(al_cdr(P)) andalso
        is_number(Disp) andalso
        (Disp >= -1000000000) andalso
        (Disp =< 1000000000))) of
        true -> Fpm1;
        false ->
            E = al_wrap((al_cdr(P) + Disp)),
            Old = al_map_get_or(Fpm, 33, nil),
            Fs = case (is_list(Old) andalso Old =/= []) of
                true -> Old;
                false -> [0, nil, nil, nil]
            end,
            Mask = al_nth(0, Fs),
            case (E =:= 0) of
                true -> al_put(Fpm1, 33, [(Mask bor 1), al_nth(1, Fs), al_nth(2, Fs), al_nth(3, Fs)]);
                false -> case (E =:= 8) of
                    true -> al_put(Fpm1, 33, [(Mask bor 2), al_nth(1, Fs), al_nth(2, Fs), al_nth(3, Fs)]);
                    false -> case (E =:= 16) of
                        true -> al_put(Fpm1, 33, [(Mask bor 4), Rsp, al_nth(2, Fs), al_nth(3, Fs)]);
                        false -> case (E =:= 24) of
                            true -> al_put(Fpm1, 33, [
    (Mask bor 8),
    al_nth(1, Fs),
    case ((is_list(PrevIns) andalso PrevIns =/= []) andalso (xav_list_len(PrevIns) >= 4)) of
        true -> al_nth(3, PrevIns);
        false -> Rsp
    end,
    case (is_list(PrevIns) andalso PrevIns =/= []) of
        true -> al_nth(2, PrevIns);
        false -> nil
    end
]);
                            false -> Fpm1
                        end
                    end
                end
            end
    end.

%% Catch stack after `ins` (fpm key 35: the records this function installed and has not popped, innermost first, each
%% `(handler-label . saved-rsp)`), from the state `fpm` before it into `fpm1`: gs:[208] := the free 'cslot (its install
%% check passed) pushes the record, gs:[208] := 'cprev pops the innermost one (xav-amir-implicit-mem-err refuses a pop
%% of a record this function did not install). Every verified function returns or tail-jumps with an empty catch stack,
%% so a call leaves gs:[208] as it was and an unwind into a handler of this function comes only from its own throw
%% points (xav-amir-throw-edge).
% -spec xav_amir_cstack_step(list(), xai_fp_map(), xai_fp_map()) -> xai_fp_map().
xav_amir_cstack_step(Ins, Fpm, Fpm1) ->
    case (not ((al_car(Ins) =:= 71) andalso (al_nth(1, Ins) =:= 208))) of
        true -> Fpm1;
        false ->
            Kind = xav_fpm_tc_kind(Fpm, al_nth(2, Ins)),
            Cs = al_map_get_or(Fpm, 35, nil),
            case (Kind =:= cslot) of
                true -> Fs = al_map_get_or(Fpm, 33, nil),
                al_put(Fpm1, 35, al_cons(al_cons(al_nth(3, Fs), al_nth(1, Fs)), Cs));
                false -> case ((Kind =:= cprev) andalso (is_list(Cs) andalso Cs =/= [])) of
                    true -> case al_pairp(al_cdr(Cs)) of
                        true -> al_put(Fpm1, 35, al_cdr(Cs));
                        false -> case maps:is_key(35, Fpm1) of
                            true -> maps:remove(35, Fpm1);
                            false -> Fpm1
                        end
                    end;
                    false -> Fpm1
                end
            end
    end.

%% True when mov-mr `ins` stores the register that `prev-ins` (the same-block lea-rip provenance, xav-amir-lrip-prev)
%% just loaded with the address of a non-entry local block label: the only handler a catch record may name (the entry
%% block is entered only by calls and tail transfers, so it gets no handler registration edge, xav-amir-exec-blk).
% -spec xav_amir_hlbl_p(list(), any(), xai_str_int_map()) -> boolean().
xav_amir_hlbl_p(Ins, PrevIns, L2b) ->
    case (al_car(Ins) =:= 3) of
        true ->
            case (is_list(PrevIns) andalso PrevIns =/= []) of
                true ->
                    case (al_car(PrevIns) =:= 15) of
                        true ->
                            case (al_nth(1, PrevIns) =:= al_nth(3, Ins)) of
                                true ->
                                    case (is_list(al_nth(2, PrevIns)) orelse is_number(al_nth(2, PrevIns))) of
                                        true ->
                                            begin
                                                K = xav_lbl_key(al_nth(2, PrevIns)),
                                                (maps:is_key(K, L2b) andalso (maps:get(K, L2b, nil) > 0))
                                            end;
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

%% Direct `gs:` store check (op 71/150) at an offset outside gs:[0..8) and the catch chain gs:[201..216), which
%% xav-amir-implicit-mem-err checks first: "" or why it is refused (either catch-record stack, bytes outside the TC
%% block, or any word outside xav-tc-writable-p).
% -spec xav_amir_gs_store_err(list()) -> string().
xav_amir_gs_store_err(Ins) ->
    Off = al_nth(1, Ins),
    case (not is_number(Off)) of
        true -> "direct gs: write at a non-constant offset";
        false -> case al_truthy(xav_tc_catch_stack_overlap_p(Off, 8)) of
            true -> "forbidden direct gs: write into the catch-record stack";
            false -> case ((Off < 0) orelse (al_wrap((Off + 8)) > 131072)) of
                true -> "direct gs: write outside the 128 KiB thread-context block";
                false -> case al_truthy(xav_tc_writable_p(Ins, Off, 8)) of
                    true -> "";
                    false -> case al_truthy(xav_tc_argc_overlap_p(Off, 8)) of
                        true -> "extra-argc gs:[200] set to anything but an immediate count in 0..1024";
                        false -> ("forbidden direct gs: write to private thread-context slot gs:[" ++ al_str(Off) ++ "]")
                    end
                end
            end
        end
    end.

%% Memory written behind the frame checks' back: a frame or thread-context address, or a local code label or jump-table
%% address (fpm key 36), handed to an instruction that copies or writes through it on its own (`rep movs` via rsi and
%% rdi; `syscall` via the pointer arguments rdi, rsi, rdx, r10, r8 and r9), an exact label address (fpm key 37) as a
%% `rep movs` pointer (the destination rdi or the source rsi) or a `syscall` argument (whose result the kernel may set
%% to it, unmarked), and direct `gs:` stores (op 71/150),
%% checked like stores through 'tcb: never the thread-context self-pointer `gs:[0]`, a catch chain `gs:[208]` written
%% unaligned or set to anything but a catch record ('cprev popping a record this function installed, or a 'cslot
%% record whose four fields are written and consistent, xav-amir-cslot-install-err; never 0, which would drop the
%% callers' records), which would turn the catch-record save of rbp/rsp into a store anywhere, and no other word
%% outside xav-tc-writable-p (xav-amir-gs-store-err). "", or why.
% -spec xav_amir_implicit_mem_err(list(), xai_fp_map()) -> string().
xav_amir_implicit_mem_err(Ins, Fpm) ->
    Op = al_car(Ins),
    case (((Op =:= 54) orelse (Op =:= 55)) andalso (not ((xav_fp_mask(Fpm) band 192) =:= 0))) of
        true -> "rep movs through a frame-derived rsi/rdi";
        false -> case ((Op =:= 53) andalso (not ((xav_fp_mask(Fpm) band 1988) =:= 0))) of
            true -> "frame-derived address passed to syscall";
            false -> case (((Op =:= 54) orelse (Op =:= 55)) andalso al_truthy(xav_tc_any_p(Fpm, 192, 0))) of
                true -> "rep movs through a thread-context rsi/rdi";
                false -> case ((Op =:= 53) andalso al_truthy(xav_tc_any_p(Fpm, 1988, 0))) of
                    true -> "thread-context address passed to syscall";
                    false -> case (((Op =:= 54) orelse (Op =:= 55)) andalso (not ((al_map_get_or(Fpm, 36, 0) band 192) =:= 0))) of
                        true -> "rep movs through a local code label or jump-table rsi/rdi";
                        false -> case (((Op =:= 54) orelse (Op =:= 55)) andalso (not ((al_map_get_or(Fpm, 37, 0) band 128) =:= 0))) of
                            true -> "rep movs writes through a rip-relative label address in rdi";
                            false -> case (((Op =:= 54) orelse (Op =:= 55)) andalso (not ((al_map_get_or(Fpm, 37, 0) band 64) =:= 0))) of
                                true -> "rep movs reads through a rip-relative label address in rsi";
                                false -> case ((Op =:= 53) andalso (not ((al_map_get_or(Fpm, 36, 0) band 1988) =:= 0))) of
                                    true -> "local code label passed to syscall";
                                    false -> case ((Op =:= 53) andalso (not ((al_map_get_or(Fpm, 37, 0) band 1988) =:= 0))) of
                                        true -> "rip-relative label address passed to syscall";
                                        false -> case (not ((Op =:= 71) orelse (Op =:= 150))) of
                                            true -> "";
                                            false -> case al_truthy(begin
                                                Off = al_nth(1, Ins),
                                                (is_number(Off) andalso (Off > -8) andalso (Off < 8))
                                            end) of
                                                true -> "forbidden write to thread-context base gs:[0]";
                                                false -> case ((Op =:= 71) andalso
                                                    al_truthy(begin
                                                        Off_1 = al_nth(1, Ins),
                                                        (is_number(Off_1) andalso (Off_1 > 200) andalso (Off_1 < 216))
                                                    end) andalso
                                                    ((not (al_nth(1, Ins) =:= 208)) orelse
                                                        ((not (xav_fpm_tc_kind(Fpm, al_nth(2, Ins)) =:= cslot)) andalso
                                                            (not (xav_fpm_tc_kind(Fpm, al_nth(2, Ins)) =:= cprev))))) of
                                                    true -> "catch chain gs:[208] set to a value that is not a catch record";
                                                    false -> case ((Op =:= 150) andalso
                                                        al_truthy(begin
                                                            Off_2 = al_nth(1, Ins),
                                                            (is_number(Off_2) andalso (Off_2 > 200) andalso (Off_2 < 216))
                                                        end)) of
                                                        true -> "catch chain gs:[208] cleared or set to a value that is not a catch record";
                                                        false -> case ((Op =:= 71) andalso
                                                            (al_nth(1, Ins) =:= 208) andalso
                                                            (xav_fpm_tc_kind(Fpm, al_nth(2, Ins)) =:= cslot)) of
                                                            true -> xav_amir_cslot_install_err(Fpm);
                                                            false -> case ((Op =:= 71) andalso (al_nth(1, Ins) =:= 208) andalso al_null(al_map_get_or(Fpm, 35, nil))) of
                                                                true -> "catch chain gs:[208] popped below the catch records this function installed";
                                                                false -> case (al_nth(1, Ins) =:= 208) of
                                                                    true -> "";
                                                                    false -> xav_amir_gs_store_err(Ins)
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Running-count frames: return the rbp-relative offset if `ins` computes an address inside an uncounted GC slot
%% `[-8*(meta-ngc+1) .. gc-lo)` in a non-rbp/rsp GPR via `lea` (14), `add` (11), `sub` (12), `mov` (1), or `cmovcc` (76).
% local
% -spec xav_amir_uncounted_gc_addr_off(list(), integer(), boolean(), xai_fp_map(), integer(), integer()) -> integer() | nil.
xav_amir_uncounted_gc_addr_off(Ins, Rsp, Framed, Fpm, MetaNgc, GcLo) ->
    Op = al_car(Ins),
    Fea = case Op of
        14 -> D = al_nth(1, Ins),
        case ((D =:= 4) orelse (D =:= 5)) of
            true -> nil;
            false ->
                Be = xav_fp_base_ea(al_nth(2, Ins), Rsp, Framed, Fpm),
                case is_number(Be) of
                    true -> xav_fpm_add_off(Be, al_nth(3, Ins));
                    false -> nil
                end
        end;
        11 -> D_1 = al_nth(1, Ins),
        case ((not (D_1 =:= 4)) andalso (not (D_1 =:= 5)) andalso maps:is_key(D_1, Fpm)) of
            true ->
                Be_1 = maps:get(D_1, Fpm, nil),
                case is_number(Be_1) of
                    true -> xav_fpm_add_off(Be_1, al_nth(2, Ins));
                    false -> nil
                end;
            false -> nil
        end;
        12 -> D_2 = al_nth(1, Ins),
        Imm = al_nth(2, Ins),
        case ((not (D_2 =:= 4)) andalso
            (not (D_2 =:= 5)) andalso
            maps:is_key(D_2, Fpm) andalso
            is_number(Imm) andalso
            (Imm >= -1000000000) andalso
            (Imm =< 1000000000)) of
            true ->
                Be_2 = maps:get(D_2, Fpm, nil),
                case is_number(Be_2) of
                    true -> xav_fpm_add_off(Be_2, al_wrap((0 - Imm)));
                    false -> nil
                end;
            false -> nil
        end;
        1 -> D_3 = al_nth(1, Ins),
        case ((D_3 =:= 4) orelse (D_3 =:= 5)) of
            true -> nil;
            false -> xav_fp_base_ea(al_nth(2, Ins), Rsp, Framed, Fpm)
        end;
        76 -> D_4 = al_nth(2, Ins),
        case ((D_4 =:= 4) orelse (D_4 =:= 5)) of
            true -> nil;
            false -> xav_fp_base_ea(al_nth(3, Ins), Rsp, Framed, Fpm)
        end;
        _ -> nil
    end,
    case is_number(Fea) of
        true ->
            Loff = al_wrap((Fea + 8)),
            case ((Loff >= al_wrap((-8 * al_wrap((MetaNgc + 1))))) andalso (Loff < GcLo)) of
                true -> Loff;
                false -> nil
            end;
        false -> nil
    end.

%% Running-count frames: return an error suffix (or `""`) if any GPR in `fpm` points into an uncounted GC slot
%% `[-8*(meta-ngc+1) .. gc-lo)` (address formed at a higher count and kept across a count-lowering store) or if a
%% SysV call-argument register (`rax/rcx/rdx/rsi/rdi/r8/r9`) holds a frame address of unknown offset (`'raw`) while
%% uncounted GC slots exist (`nslots < meta-ngc`), blocking ALU/`lea-sib` bypasses of the uncounted GC-slot check.
% local
% -spec xav_amir_fpm_uncounted_gc_err(xai_fp_map(), integer(), integer(), integer(), integer()) -> string().
xav_amir_fpm_uncounted_gc_err(Fpm, R, Nslots, MetaNgc, GcLo) ->
    case ((R >= 16) orelse (al_len(Fpm) =:= 0)) of
        true -> "";
        false -> case maps:is_key(R, Fpm) of
            true -> V = maps:get(R, Fpm, nil),
            case is_number(V) of
                true -> Loff = al_wrap((V + 8)),
                case ((Loff >= al_wrap((-8 * al_wrap((MetaNgc + 1))))) andalso (Loff < GcLo)) of
                    true -> ("address of GC slot [rbp" ++ al_str(Loff) ++ "] escapes outside the counted window (nslots=" ++ al_str(Nslots) ++ ")");
                    false -> xav_amir_fpm_uncounted_gc_err(Fpm, al_wrap((R + 1)), Nslots, MetaNgc, GcLo)
                end;
                false -> case ((V =:= raw) andalso (Nslots < MetaNgc) andalso (not ((967 band xav_bit(R)) =:= 0))) of
                    true -> ("frame-derived address of unknown offset in " ++ xav_reg_name(R) ++ " escapes at GC call outside the counted window (nslots=" ++ al_str(Nslots) ++ ")");
                    false -> xav_amir_fpm_uncounted_gc_err(Fpm, al_wrap((R + 1)), Nslots, MetaNgc, GcLo)
                end
            end;
            false -> xav_amir_fpm_uncounted_gc_err(Fpm, al_wrap((R + 1)), Nslots, MetaNgc, GcLo)
        end
    end.

%% True when a `w`-byte store at `[base+disp]` goes through a 'tcb base into the multi-value words gs:[208..232)
%% (mv-count gs:[216], mv-marker gs:[224]), whose proofs (flags 4096/8192/16384) assume only a callee's return set
%% them, so the store must forget them like a direct `gs:` store does.
% -spec xav_amir_tcb_mv_write_p(xai_fp_map(), integer(), any(), integer()) -> boolean().
xav_amir_tcb_mv_write_p(Fpm, Base, Disp, W) ->
    P = xav_fpm_tc_prov(Fpm, Base),
    case (is_list(P) andalso P =/= []) of
        true ->
            case (al_car(P) =:= tcb) of
                true ->
                    case is_number(al_cdr(P)) of
                        true ->
                            case is_number(Disp) of
                                true ->
                                    case (Disp >= -1000000000) of
                                        true ->
                                            case (Disp =< 1000000000) of
                                                true ->
                                                    begin
                                                        E = al_wrap((al_cdr(P) + Disp)),
                                                        ((E < 232) andalso (al_wrap((E + W)) > 208))
                                                    end;
                                                false -> nil
                                            end;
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

%% Provenance state in which `ins` is stepped when it completes a pair whose result never depends on the old value of
%% its destination `d`: `setcc d` + `movzx d` (0 or 1), and `bsf`/`bsr d, s` + `cmove d, t` with `s` and `t` both
%% distinct from `d` (a zero source, the only case where bsf/bsr keep `d`, takes `t`). `d` then carries only what the
%% first instruction derived from `s` ('raw of each kind `s` has), so the destination read of xav-amir-rw-masks taints
%% only where the old value can survive; any other instruction is stepped in `fpm` itself.
% -spec xav_amir_pair_fpm(list(), any(), xai_fp_map()) -> xai_fp_map().
xav_amir_pair_fpm(Ins, PrevIns, Fpm) ->
    Op = al_car(Ins),
    case (not (is_list(PrevIns) andalso PrevIns =/= [])) of
        true -> Fpm;
        false -> case ((Op =:= 141) andalso (al_car(PrevIns) =:= 140) andalso (al_nth(2, PrevIns) =:= al_nth(1, Ins))) of
            true -> xav_fpm_del_mask(Fpm, xav_bit(al_nth(1, Ins)));
            false -> case ((Op =:= 76) andalso
                (al_nth(1, Ins) =:= "e") andalso
                ((al_car(PrevIns) =:= 78) orelse (al_car(PrevIns) =:= 139)) andalso
                (al_nth(1, PrevIns) =:= al_nth(2, Ins)) andalso
                (not (al_nth(2, PrevIns) =:= al_nth(1, PrevIns))) andalso
                (not (al_nth(3, Ins) =:= al_nth(2, Ins)))) of
                true -> D = al_nth(2, Ins),
                S = al_nth(2, PrevIns),
                F0 = xav_fpm_del_mask(Fpm, xav_bit(D)),
                F1 = case ((xav_fp_mask(Fpm) band xav_bit(S)) =:= 0) of
                    true -> F0;
                    false -> al_put(F0, D, raw)
                end,
                case maps:is_key(al_wrap((S + 16)), Fpm) of
                    true -> al_put(F1, al_wrap((D + 16)), raw);
                    false -> F1
                end;
                false -> Fpm
            end
        end
    end.

%% `fpm` at an unwind for every GPR of `mask` from `r` up (the caller-saved GPRs a runtime call on the unwind path may
%% write): such a register holds either its old value or a runtime one, so one that held a frame or TC pointer becomes
%% a pointer of that kind and unknown offset ('raw) rather than untracked (a handler must not receive an rbp copy or the
%% TC base laundered), and an untracked one stays untracked.
% -spec xav_fpm_call_clobber(xai_fp_map(), integer(), integer()) -> xai_fp_map().
xav_fpm_call_clobber(Fpm, Mask, R) ->
    case ((R >= 16) orelse (al_len(Fpm) =:= 0)) of
        true -> Fpm;
        false -> case ((Mask band xav_bit(R)) =:= 0) of
            true -> xav_fpm_call_clobber(Fpm, Mask, al_wrap((R + 1)));
            false -> F1 = case maps:is_key(R, Fpm) of
                true -> al_put(Fpm, R, raw);
                false -> Fpm
            end,
            F2 = case maps:is_key(al_wrap((R + 16)), F1) of
                true -> al_put(F1, al_wrap((R + 16)), raw);
                false -> F1
            end,
            xav_fpm_call_clobber(F2, Mask, al_wrap((R + 1)))
        end
    end.

%% True when GPR `r` of state `st` may be handed to a catch handler as a catch-return value: no frame or TC provenance,
%% no local code label or exact label address (fpm keys 36, 37: the handler receives it in an unmarked rax, see
%% xav-amir-handler-st) and a value the handler may root (tagged or any), never a raw or uninitialized word.
% -spec xav_amir_deliver_ok_p(list(), integer()) -> boolean().
xav_amir_deliver_ok_p(St, R) ->
    Fpm = al_nth(10, St),
    K = xav_vk_get(al_nth(5, St), R),
    ((not maps:is_key(R, Fpm)) andalso
        (not maps:is_key(al_wrap((R + 16)), Fpm)) andalso
        (((al_map_get_or(Fpm, 36, 0) bor al_map_get_or(Fpm, 37, 0)) band xav_bit(R)) =:= 0) andalso
        ((K =:= 1) orelse (K =:= 3))).

%% "" or why state `st` may not deliver a `k`-value h.catch-ret: the handler takes rdi (copied into rax) as a tagged
%% value with no provenance or code-label mark and, once its multi-value count check passes, rdx, rcx and r8 as the
%% 2nd..4th values (xav-amir-handler-st), so each delivered register must pass xav-amir-deliver-ok-p (rt_unwind_return
%% delivers rdi alone and clears the multi-value marker).
% -spec xav_amir_deliver_err(list(), integer()) -> string().
xav_amir_deliver_err(St, K) ->
    R = case (not al_truthy(xav_amir_deliver_ok_p(St, 7))) of
        true -> 7;
        false -> case ((K >= 2) andalso (not al_truthy(xav_amir_deliver_ok_p(St, 2)))) of
            true -> 2;
            false -> case ((K >= 3) andalso (not al_truthy(xav_amir_deliver_ok_p(St, 1)))) of
                true -> 1;
                false -> case ((K >= 4) andalso (not al_truthy(xav_amir_deliver_ok_p(St, 8)))) of
                    true -> 8;
                    false -> -1
                end
            end
        end
    end,
    case (R < 0) of
        true -> "";
        false -> case (not (((al_map_get_or(al_nth(10, St), 36, 0) bor al_map_get_or(al_nth(10, St), 37, 0)) band xav_bit(R)) =:= 0)) of
            true -> ("catch-return value " ++ xav_reg_name(R) ++ " is a local code label or label address");
            false -> ("catch-return value " ++ xav_reg_name(R) ++ " is a frame or thread-context pointer or a raw word")
        end
    end.

%% Clear the GPR bits of `mask` from the local-code-label and exact-label-address register masks (fpm keys 36 and 37),
%% removing a key when it becomes zero.
% local
% -spec xav_amir_llbl_clr(xai_fp_map(), integer()) -> xai_fp_map().
xav_amir_llbl_clr(Fpm, Mask) ->
    Keep = ((Mask bxor 65535) band 65535),
    M0 = al_map_get_or(Fpm, 36, 0),
    E0 = al_map_get_or(Fpm, 37, 0),
    M1 = (M0 band Keep),
    E1 = (E0 band Keep),
    F1 = case (M0 =:= M1) of
        true -> Fpm;
        false -> case (M1 =:= 0) of
            true -> maps:remove(36, Fpm);
            false -> al_put(Fpm, 36, M1)
        end
    end,
    case (E0 =:= E1) of
        true -> F1;
        false -> case (E1 =:= 0) of
            true -> maps:remove(37, F1);
            false -> al_put(F1, 37, E1)
        end
    end.

%% True when GPR `r` holds a local code label or a pointer into a jump table or a local label (fpm key 36): such a
%% register may not reach an indirect transfer, be stored, or serve as a load or store address (xav-amir-llbl-step).
% local
% -spec xav_amir_llbl_reg_p(xai_fp_map(), any()) -> boolean().
xav_amir_llbl_reg_p(Fpm, R) ->
    (is_number(R) andalso
        (R >= 0) andalso
        (R < 16) andalso
        (not ((al_map_get_or(Fpm, 36, 0) band xav_bit(R)) =:= 0))).

%% True when GPR `r` may hold the exact address of a rip-relative label (fpm key 37): user code never reads or writes
%% through one (xav-amir-step-inst; AIR MIR reads a static object only through its tagged pointer), so no runtime
%% `.data`/`.bss` word, static object header or code byte is a user load or store target.
% local
% -spec xav_amir_elbl_reg_p(xai_fp_map(), any()) -> boolean().
xav_amir_elbl_reg_p(Fpm, R) ->
    (is_number(R) andalso
        (R >= 0) andalso
        (R < 16) andalso
        (not ((al_map_get_or(Fpm, 37, 0) band xav_bit(R)) =:= 0))).

%% State `st` with every GPR that holds a local code label or exact label address (fpm keys 36, 37) raw: value kind 2
%% and no non-fixnum, header, fixnum or untag proof. A code or label address is never an Alien value, so no fixnum
%% guard, GC root slot or callee-saved root, header untag or catch-return delivery may treat it as one (a jump-table
%% word or a syscall's rcx would otherwise keep the kind its register had before).
% local
% -spec xav_amir_llbl_raw_st(list()) -> list().
xav_amir_llbl_raw_st(St) ->
    Fpm = al_nth(10, St),
    M = (al_map_get_or(Fpm, 36, 0) bor al_map_get_or(Fpm, 37, 0)),
    case (M =:= 0) of
        true -> St;
        false ->
            Keep = ((M bxor 65535) band 65535),
            Aux = al_nth(8, St),
            xav_amir_mk_st(
                al_nth(0, St),
                al_nth(1, St),
                al_nth(2, St),
                al_nth(3, St),
                al_nth(4, St),
                xav_vk_clobber_mask_loop(al_nth(5, St), M, 0),
                al_nth(6, St),
                al_nth(7, St),
                xav_amir_pack_aux((Aux band Keep), ((Aux bsr 16) band Keep), ((Aux bsr 32) band Keep)),
                (al_nth(9, St) band Keep),
                Fpm
            )
    end.

%% True when the rip-relative label `lbl` names a non-entry local block label (`l2b[lbl] > 0`, e.g. a catch handler)
%% or a jump table (`xjtbl_*`, bare or behind an XAO object prefix such as `std_xjtbl_1` (xav-amir-user-ns-p), whose
%% words are local block labels of the function that dispatches through it, and the legacy `.Lctbl_*` case tables,
%% which AIR MIR never emits), so its address and every word read through it count as local code labels (fpm key 36).
% local
% -spec xav_amir_code_ref_p(any(), xai_str_int_map()) -> boolean().
xav_amir_code_ref_p(Lbl, L2b) ->
    case (not (is_list(Lbl) orelse is_number(Lbl))) of
        true -> nil;
        false -> case (is_list(Lbl) andalso
            (al_truthy(xav_amir_user_ns_p(Lbl, "xjtbl_")) orelse
                al_truthy(xav_str_contains_p(Lbl, ".Lctbl_")))) of
            true -> true;
            false -> K = xav_lbl_key(Lbl),
            (maps:is_key(K, L2b) andalso (maps:get(K, L2b, nil) > 0))
        end
    end.

%% Runtime trampolines that transfer control to a code address passed in a register (`rt_tail_guard`: r11, the target
%% it jumps or calls after the epilogue; `rt_clone_thread`, `rt_jit_invoke_tramp` and the PAL thread wrappers around
%% rt_clone_thread / pthread_create, `rt_pal_spawn_thread` and every `rt_pal_thread_spawn*` routine
%% (rt_pal_thread_spawn, rt_pal_thread_spawn_tc, rt_pal_thread_spawn_tc_opts, which rt_pal_thread_spawn_tc tail-calls,
%% and rt_pal_thread_spawn_tc_lib, each taking its entry first): rdi, the entry they run; `rt_alloc_clo`: rdi, the code
%% pointer of the closure it returns, which rt_call_clo jumps to and which reloads unmarked from the closure), or -1: a
%% direct call or jump to one is an indirect transfer through that register (xav-amir-step-inst), and none of them may
%% be materialized (xav-amir-forbid-lrip-p).
% local
% -spec xav_amir_tramp_target_reg(any()) -> integer().
xav_amir_tramp_target_reg(Lbl) ->
    case (not is_list(Lbl)) of
        true -> -1;
        false -> case (Lbl =:= "rt_tail_guard") of
            true -> 11;
            false -> case ((Lbl =:= "rt_clone_thread") orelse
                (Lbl =:= "rt_jit_invoke_tramp") orelse
                (Lbl =:= "rt_pal_spawn_thread") orelse
                al_truthy(xav_str_starts_with_p(Lbl, "rt_pal_thread_spawn")) orelse
                (Lbl =:= "rt_alloc_clo")) of
                true -> 7;
                false -> -1
            end
        end
    end.

%% True when the TC bytes `[off, off+w)` lie inside one word that never holds a code address, so a load of them may
%% leave fpm key 36 clear: the plain-data words (xav-tc-clean-p), the TC self pointer gs:[0], the catch chain
%% gs:[208], the multi-value marker gs:[224] (a stack address) and the stack limit gs:[504]. Every other word may: the
%% xa-try / sandbox unwind rip gs:[360] (rt_try_catch or rt_sb_catch), the actor catch hook gs:[63392]
%% (rt_w2p_actor_catch or rt_acr_actor_catch), the handlers of both catch-record stacks, and any word not audited.
% local
% -spec xav_tc_code_free_p(integer(), integer()) -> boolean().
xav_tc_code_free_p(Off, W) ->
    End = al_wrap((Off + W)),
    case xav_tc_clean_p(Off, W) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (((Off >= 0) andalso (End =< 8)) orelse
                ((Off >= 208) andalso (End =< 216)) orelse
                ((Off >= 224) andalso (End =< 232)) orelse
                ((Off >= 504) andalso (End =< 512)))
    end.

%% True when loading `w` bytes at `[base+disp]` through TC provenance `p` may read a code address: any byte outside
%% `[0..24)` of a catch record (its handler word `[24..32)`, and the neighbouring records of the contiguous
%% catch-record stack, e.g. `[cslot-8]` is `[ctop+24]` and `[ctop-8]` the previous record's handler), any TC word
%% outside xav-tc-code-free-p through the TC base, and an unknown TC base, kind or offset.
% local
% -spec xav_tc_handler_load_p(any(), any(), integer()) -> boolean().
xav_tc_handler_load_p(P, Disp, W) ->
    case (P =:= nil orelse P =:= []) of
        true -> nil;
        false -> case ((not (is_list(P) andalso P =/= [])) orelse
            (not is_number(al_cdr(P))) orelse
            (not (is_number(Disp) andalso (Disp >= -1000000000) andalso (Disp =< 1000000000)))) of
            true -> true;
            false -> E = al_wrap((al_cdr(P) + Disp)),
            case (al_car(P) =:= tcb) of
                true -> (not al_truthy(xav_tc_code_free_p(E, W)));
                false -> ((E < 0) orelse (al_wrap((E + W)) > 24))
            end
        end
    end.

%% True when the direct `gs:` load `(70 d off)` may read a code address (fpm key 36): an offset that is not an i32
%% constant or a word outside xav-tc-code-free-p.
% local
% -spec xav_tc_gs_code_load_p(any()) -> boolean().
xav_tc_gs_code_load_p(Off) ->
    (not (is_number(Off) andalso
    (Off >= -2147483648) andalso
    (Off =< 2147483647) andalso
    al_truthy(xav_tc_code_free_p(Off, 8)))).

%% Advance the internal-local-label register mask (fpm key 36) across one non-call instruction: a rip-relative `lea` or
%% `mov` (15/16) of a non-entry local block label or a jump table (xav-amir-code-ref-p) or a `lea` of a static data
%% object (xav-amir-static-obj-lbl-p), a load that may read a code address from the thread context (a catch-record
%% handler or neighbouring record, xav-tc-handler-load-p, or a direct `gs:` word outside xav-tc-code-free-p), any GPR
%% load (plain, partial or indexed) whose base or index is itself marked (a word of a jump table, of a local label or
%% of an untagged static object), and arithmetic on an exact label address (fpm key 37, below) set bit `d`;
%% copies/ALU propagate any read bit into `wmask`, constants/clean loads/zeroing idioms clear `wmask`, and the
%% static-object tag right after a static object's `lea` (xav-static-data-tag-p via the synthetic lea-rip `prev-ins`)
%% makes an ordinary value. Key 37 marks a register that may hold the exact address of a rip-relative `lea` label that
%% is not itself marked (a function entry, or rt_b_apply / rt_b_funcall for rt_tail_guard): copies and `cmovcc` keep
%% it, and every other computation from it marks its result with key 36 instead, so `entry + offset` never reaches an
%% indirect transfer. No XMM register ever holds a marked word: xav-amir-step-inst rejects an XMM load of a handler
%% word or through a marked base, and xav-amir-llbl-escape-err a GPR-to-XMM move of a marked GPR.
% local
% -spec xav_amir_llbl_step(list(), any(), xai_fp_map(), xai_fp_map(), xai_str_int_map(), integer(), integer(), xai_str_set()) -> xai_fp_map().
xav_amir_llbl_step(Ins, PrevIns, Fpm, Fpm1, L2b, Rmask, Wmask, CodeLbls) ->
    Op = al_car(Ins),
    M0 = al_map_get_or(Fpm, 36, 0),
    M1 = case ((Op =:= 15) orelse (Op =:= 16)) of
        true -> B = xav_bit(al_nth(1, Ins)),
        case (al_truthy(xav_amir_code_ref_p(al_nth(2, Ins), L2b)) orelse
            ((Op =:= 15) andalso al_truthy(xav_amir_static_obj_lbl_p(al_nth(2, Ins), CodeLbls)))) of
            true -> (M0 bor B);
            false -> (M0 band ((B bxor 65535) band 65535))
        end;
        false -> case (Op =:= 70) of
            true -> B_1 = xav_bit(al_nth(1, Ins)),
            case al_truthy(xav_tc_gs_code_load_p(al_nth(2, Ins))) of
                true -> (M0 bor B_1);
                false -> (M0 band ((B_1 bxor 65535) band 65535))
            end;
            false -> case ((Op =:= 2) orelse (Op =:= 38) orelse (Op =:= 135) orelse (Op =:= 143)) of
                true -> B_2 = xav_bit(al_nth(1, Ins)),
                W = case Op of
                    38 -> 1;
                    143 -> 2;
                    135 -> 4;
                    _ -> 8
                end,
                case (al_truthy(xav_amir_llbl_reg_p(Fpm, al_nth(2, Ins))) orelse
                    al_truthy(xav_tc_handler_load_p(xav_fpm_tc_prov(Fpm, al_nth(2, Ins)), al_nth(3, Ins), W))) of
                    true -> (M0 bor B_2);
                    false -> (M0 band ((B_2 bxor 65535) band 65535))
                end;
                false -> case ((Op =:= 40) orelse (Op =:= 42) orelse (Op =:= 44) orelse (Op =:= 120)) of
                    true -> B_3 = xav_bit(al_nth(1, Ins)),
                    case (al_truthy(xav_amir_llbl_reg_p(Fpm, al_nth(2, Ins))) orelse
                        al_truthy(xav_amir_llbl_reg_p(Fpm, al_nth(3, Ins))) orelse
                        (not al_null(xav_fpm_tc_prov(Fpm, al_nth(2, Ins)))) orelse
                        (not al_null(xav_fpm_tc_prov(Fpm, al_nth(3, Ins))))) of
                        true -> (M0 bor B_3);
                        false -> (M0 band ((B_3 bxor 65535) band 65535))
                    end;
                    false -> case (Op =:= 53) of
                        true -> ((M0 band ((2051 bxor 65535) band 65535)) bor 2);
                        false -> case ((M0 =:= 0) orelse (Wmask =:= 0)) of
                            true -> M0;
                            false -> case ((Op =:= 9) orelse (Op =:= 59)) of
                                true -> M0;
                                false -> case ((Op =:= 4) orelse
                                    (Op =:= 80) orelse
                                    (Op =:= 93) orelse
                                    (((Op =:= 24) orelse (Op =:= 27) orelse (Op =:= 163)) andalso
                                        (al_nth(1, Ins) =:= al_nth(2, Ins)))) of
                                    true -> (M0 band ((Wmask bxor 65535) band 65535));
                                    false -> case (((Op =:= 11) andalso
                                            al_truthy(xav_amir_static_tag_p(PrevIns, al_nth(1, Ins), al_nth(2, Ins), CodeLbls))) orelse
                                        ((Op =:= 14) andalso
                                            al_truthy(xav_amir_static_tag_p(PrevIns, al_nth(2, Ins), al_nth(3, Ins), CodeLbls)))) of
                                        true -> (M0 band ((Wmask bxor 65535) band 65535));
                                        false -> case (Op =:= 1) of
                                            true -> B_4 = xav_bit(al_nth(1, Ins)),
                                            case ((M0 band xav_bit(al_nth(2, Ins))) =:= 0) of
                                                true -> (M0 band ((B_4 bxor 65535) band 65535));
                                                false -> (M0 bor B_4)
                                            end;
                                            false -> case (Op =:= 76) of
                                                true -> D = al_nth(2, Ins),
                                                S = al_nth(3, Ins),
                                                case ((not ((M0 band xav_bit(D)) =:= 0)) orelse (not ((M0 band xav_bit(S)) =:= 0))) of
                                                    true -> (M0 bor xav_bit(D));
                                                    false -> M0
                                                end;
                                                false -> case (not ((Rmask band M0) =:= 0)) of
                                                    true -> (M0 bor Wmask);
                                                    false -> (M0 band ((Wmask bxor 65535) band 65535))
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end,
    E0 = al_map_get_or(Fpm, 37, 0),
    {values, E1, Pm} = xav_amir_elbl_step(Ins, E0, Rmask, Wmask, L2b, CodeLbls),
    M2 = (M1 bor Pm),
    E2 = (E1 band ((M2 bxor 65535) band 65535)),
    F1 = case (M2 =:= 0) of
        true ->
            case maps:is_key(36, Fpm1) of
                true -> maps:remove(36, Fpm1);
                false -> Fpm1
            end;
        false -> al_put(Fpm1, 36, M2)
    end,
    case (E2 =:= 0) of
        true ->
            case maps:is_key(37, F1) of
                true -> maps:remove(37, F1);
                false -> F1
            end;
        false -> al_put(F1, 37, E2)
    end.

%% True when `ins` reads GPRs only as memory addresses or leaves its written GPRs independent of their values (loads
%% of every width, xadd / xchg, which load their register from memory, pop, syscall): such a read of an exact label
%% address (fpm key 37) computes no code address in a register (a load or store through one is rejected outright,
%% xav-amir-step-inst, and a word stored or modified in memory is untracked, docs/internals.md). Never `rep movs`
%% (54/55), which leaves `rsi + n*rcx` and `rdi + n*rcx` in rsi and rdi (the
%% marked address itself with rcx = 0, touching no memory), so a marked rcx, rsi or rdi marks all three key 36, nor
%% `lock cmpxchg` (74), which keeps rax when the memory word equals it (xav-amir-elbl-step keeps rax's own mark).
% local
% -spec xav_amir_addr_read_op_p(integer()) -> boolean().
xav_amir_addr_read_op_p(Op) ->
    ((Op =:= 2) orelse
        (Op =:= 16) orelse
        (Op =:= 19) orelse
        (Op =:= 38) orelse
        (Op =:= 40) orelse
        (Op =:= 42) orelse
        (Op =:= 44) orelse
        (Op =:= 53) orelse
        (Op =:= 70) orelse
        (Op =:= 72) orelse
        (Op =:= 73) orelse
        (Op =:= 120) orelse
        (Op =:= 135) orelse
        (Op =:= 143)).

%% True when `prev-ins` (the synthetic same-block lea-rip of xav-amir-lrip-prev) shows register `r` still holding the
%% raw address of a static .rodata object that `tag` tags (xav-static-data-tag-p): the only arithmetic AIR code does on
%% a rip-relative label address, which turns the object's raw address (fpm key 36, xav-amir-static-obj-lbl-p) into a
%% value.
% local
% -spec xav_amir_static_tag_p(any(), integer(), any(), xai_str_set()) -> boolean().
xav_amir_static_tag_p(PrevIns, R, Tag, CodeLbls) ->
    case (is_list(PrevIns) andalso PrevIns =/= []) of
        true ->
            case (al_car(PrevIns) =:= 15) of
                true ->
                    case (al_nth(1, PrevIns) =:= R) of
                        true ->
                            case is_number(Tag) of
                                true ->
                                    case (Tag >= 1) of
                                        true ->
                                            case (Tag =< 7) of
                                                true ->
                                                    xav_static_data_tag_p(al_nth(2, PrevIns), Tag, CodeLbls);
                                                false -> nil
                                            end;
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

%% Exact-label-address mask (fpm key 37) after `ins` from `e0`, with the GPRs whose result must be marked a local code
%% label (key 36) instead: (values e1 promoted). A rip-relative `lea` of a label that is neither a local code label nor
%% a static data object (both key 36, xav-amir-llbl-step) sets its register, `mov`, `cmovcc` and `lea r, [s+0]` copy
%% the bit, `lock cmpxchg` keeps rax's own bit (rax is unchanged when the memory word equals it, else that untracked
%% word), every write that does not compute from a marked register clears it, and every other computation from a marked
%% register (add/sub of any immediate, `lea` with a displacement, reg-reg ALU, partial moves, shifts, lea-sib,
%% `rep movs`, ...) promotes its written GPRs to key 36.
% local
% -spec xav_amir_elbl_step(list(), integer(), integer(), integer(), xai_str_int_map(), xai_str_set()) -> any().
xav_amir_elbl_step(Ins, E0, Rmask, Wmask, L2b, CodeLbls) ->
    Op = al_car(Ins),
    Notw = ((Wmask bxor 65535) band 65535),
    case (Op =:= 15) of
        true -> B = xav_bit(al_nth(1, Ins)),
        case (al_truthy(xav_amir_code_ref_p(al_nth(2, Ins), L2b)) orelse
            al_truthy(xav_amir_static_obj_lbl_p(al_nth(2, Ins), CodeLbls))) of
            true -> {values, (E0 band ((B bxor 65535) band 65535)), 0};
            false -> {values, ((E0 band ((B bxor 65535) band 65535)) bor B), 0}
        end;
        false -> case (E0 =:= 0) of
            true -> {values, 0, 0};
            false -> case (Op =:= 74) of
                true -> {values, E0, 0};
                false -> case (Op =:= 1) of
                    true -> B_1 = xav_bit(al_nth(1, Ins)),
                    E1 = (E0 band Notw),
                    {values, case ((E0 band xav_bit(al_nth(2, Ins))) =:= 0) of
    true -> E1;
    false -> (E1 bor B_1)
end, 0};
                    false -> case (Op =:= 76) of
                        true -> B_2 = xav_bit(al_nth(2, Ins)),
                        {values, case ((E0 band (B_2 bor xav_bit(al_nth(3, Ins)))) =:= 0) of
    true -> E0;
    false -> (E0 bor B_2)
end, 0};
                        false -> case ((Op =:= 14) andalso (not ((E0 band xav_bit(al_nth(2, Ins))) =:= 0))) of
                            true -> B_3 = xav_bit(al_nth(1, Ins)),
                            E1_1 = (E0 band Notw),
                            case (al_nth(3, Ins) =:= 0) of
                                true -> {values, (E1_1 bor B_3), 0};
                                false -> {values, E1_1, B_3}
                            end;
                            false -> case (((Op =:= 11) orelse (Op =:= 12)) andalso (not ((E0 band xav_bit(al_nth(1, Ins))) =:= 0))) of
                                true -> case (al_nth(2, Ins) =:= 0) of
                                    true -> {values, E0, 0};
                                    false -> {values, (E0 band Notw), xav_bit(al_nth(1, Ins))}
                                end;
                                false -> case ((Wmask =:= 0) orelse ((Rmask band E0) =:= 0) orelse al_truthy(xav_amir_addr_read_op_p(Op))) of
                                    true -> {values, (E0 band Notw), 0};
                                    false -> {values, (E0 band Notw), Wmask}
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Local-code-label escape check: "", or why `ins` copies a local code label (fpm key 36) out of the register file
%% outside the h.catch.enter handler slot `[cslot+24]`, preventing spill-and-reload indirect jumps to local labels.
% local
% -spec xav_amir_llbl_escape_err(list(), any(), xai_fp_map(), xai_str_int_map()) -> string().
xav_amir_llbl_escape_err(Ins, PrevIns, Fpm, L2b) ->
    Src = xav_amir_escape_src(Ins),
    M0 = al_map_get_or(Fpm, 36, 0),
    case ((Src < 0) orelse ((M0 band xav_bit(Src)) =:= 0)) of
        true -> "";
        false -> case ((al_car(Ins) =:= 3) andalso
            (xav_fpm_tc_kind(Fpm, al_nth(1, Ins)) =:= cslot) andalso
            (al_nth(2, Ins) =:= 24) andalso
            al_truthy(xav_amir_hlbl_p(Ins, PrevIns, L2b))) of
            true -> "";
            false -> "local code label escapes register file outside h.catch.enter handler slot"
        end
    end.

%% Exact-label-address escape check: "", or why `ins` copies an exact label address (fpm key 37) where the verifier
%% would lose its mark although it tracks the destination: an XMM register, a frame slot (push, or a store whose base
%% is rbp, rsp or a frame copy, `be` non-nil) or a thread-context word (a direct `gs:` store, or a store through a TC
%% pointer, `tcbp` non-nil: the fuel and multi-value words take any value and reload unmarked from the code-free
%% allowlist), from which a reload or round trip could take arithmetic unmarked (MED-1: `entry + offset`), or a global
%% (mov-ripr, whose only target, a profiling counter, mov-rrip reloads raw and unmarked). A store to other memory is
%% allowed (a closure's code pointer) and reloads untracked, like every word read through an untracked pointer
%% (docs/internals.md).
% local
% -spec xav_amir_elbl_escape_err(list(), any(), any(), xai_fp_map()) -> string().
xav_amir_elbl_escape_err(Ins, Be, Tcbp, Fpm) ->
    Src = xav_amir_escape_src(Ins),
    Op = al_car(Ins),
    case ((Src < 0) orelse ((al_map_get_or(Fpm, 37, 0) band xav_bit(Src)) =:= 0)) of
        true -> "";
        false -> case ((Op =:= 79) orelse (Op =:= 92)) of
            true -> "rip-relative label address escapes into an XMM register";
            false -> case ((Op =:= 18) orelse (not (Be =:= nil orelse Be =:= []))) of
                true -> "rip-relative label address escapes into a frame slot";
                false -> case ((Op =:= 71) orelse (not (Tcbp =:= nil orelse Tcbp =:= []))) of
                    true -> "rip-relative label address escapes into the thread context";
                    false -> case (Op =:= 17) of
                        true -> "rip-relative label address escapes into a global";
                        false -> ""
                    end
                end
            end
        end
    end.

%% Entry state of the handler of the catch record `(label . rsp-h)` on top of this function's catch stack for an unwind
%% from throw state `s` (xav-amir-throw-edge): the frame as `s` holds it (slots, GC count, saved roots), rsp and rbp
%% restored from the record (rsp-h), the record popped (catch stack `rest`); rax the delivered value (tagged and
%% unmarked: both unwind paths copy rdi into rax, and every delivery site refuses an rdi with provenance or an fpm key
%% 36/37 mark, xav-amir-deliver-err), r9 and r10 the popped record and its prev link (TC pointers of unknown
%% offset), r11 the handler address (both unwind paths enter through `jmp r11`, so r11 is a local code label, fpm key
%% 36, and the handler can never call or jump back into itself in an unchecked state), rbx/r14/r15 what the thrower
%% left (raw, dirty, frame and TC pointers of unknown offset), the other caller-saved GPRs raw with the provenance `s`
%% gives them, and the multi-value registers clean for the receiver's count check (rt_unwind_return clears the marker;
%% a catch-ret tail checks every value it delivers).
% -spec xav_amir_handler_st(list(), integer(), list()) -> list().
xav_amir_handler_st(S, RspH, Rest) ->
    Fc = xav_amir_llbl_clr(xav_fpm_catch_changed(al_nth(10, S)), 1537),
    F0 = al_put(Fc, 36, (al_map_get_or(Fc, 36, 0) bor 2048)),
    F1 = xav_fpm_tc_taint_mask(xav_fpm_del_mask(F0, 3585), 1536, 0),
    F2 = xav_fpm_tc_taint_mask(xav_fpm_taint_mask(F1, 49160, 0), 49160, 0),
    F3 = xav_ubnd_clear_all(
        case (is_list(Rest) andalso Rest =/= []) of
            true -> al_put(F2, 35, Rest);
            false -> case maps:is_key(35, F2) of
                true -> maps:remove(35, F2);
                false -> F2
            end
        end
    ),
    xav_amir_mk_st(
        RspH,
        al_nth(1, S),
        xav_flag_set(xav_flag_set(xav_flag_clr(al_nth(2, S), 14848), 16384), 448),
        4096,
        0,
        xav_vk_set(xav_vk_clobber_mask_loop(al_nth(5, S), 53198, 0), 0, 1),
        al_nth(6, S),
        al_nth(7, S),
        xav_amir_pack_aux(0, 0, 0),
        (al_nth(9, S) band 4096),
        F3
    ).

%% Catch edge of throw point `ins` at index `idx`, stepped from `st` to `nst`: when this function's catch stack (fpm key
%% 35, xav-amir-cstack-step) is non-empty, every call (a callee may execute h.catch-ret) and every call, jump or
%% conditional jump to a trap label (rt_unwind_return unwinds; the others are fatal, counted all the same) may unwind
%% into the handler of the innermost record, which is entered in xav-amir-handler-st of the state after the call (or at
%% the trap), with each caller-saved GPR that held a frame or TC pointer before it tainted (the thrower may leave it as
%% it was, xav-fpm-call-clobber); the inline catch-ret tail passes its own state as `nst` with `tail-p`. The throw
%% point's rsp may not lie above the record's saved rsp, whose frame the call's return address, a callee's frame or
%% rt_unwind_return's saves would overwrite, nor may the record's saved rsp lie above the active GC root window
%% `-8*(nhi+2)` (running-count HI). Returns (values ok edges err).
% -spec xav_amir_throw_edge(list(), list(), list(), boolean(), xai_str_int_map(), string(), integer(), xai_edge_list()) -> any().
xav_amir_throw_edge(Ins, St, Nst, TailP, L2b, FnName, Idx, Edges) ->
    Cs = al_map_get_or(al_nth(10, St), 35, nil),
    case (not (is_list(Cs) andalso Cs =/= [])) of
        true -> {values, true, Edges, ""};
        false ->
            Op = al_car(Ins),
            Tgt = case ((Op =:= 9) orelse (Op =:= 7) orelse (Op =:= 8)) of
                true -> al_nth(1, Ins);
                false -> case ((Op =:= 5) orelse (Op =:= 6)) of
                    true -> al_nth(2, Ins);
                    false -> nil
                end
            end,
            Trap = case (not (Tgt =:= nil orelse Tgt =:= [])) of true -> xav_trap_label_p(Tgt); false -> nil end,
            S = case al_truthy(TailP) of
                true -> Nst;
                false -> case (al_truthy(Trap) orelse (Op =:= 9) orelse (Op =:= 59)) of
                    true -> xav_amir_mk_st(
                        al_nth(0, Nst),
                        al_nth(1, Nst),
                        al_nth(2, Nst),
                        al_nth(3, Nst),
                        al_nth(4, Nst),
                        al_nth(5, Nst),
                        al_nth(6, Nst),
                        al_nth(7, Nst),
                        al_nth(8, Nst),
                        al_nth(9, Nst),
                        xav_fpm_call_clobber(al_nth(10, St), 4039, 0)
                    );
                    false -> nil
                end
            end,
            Top = al_car(Cs),
            SNs = case (S =:= nil orelse S =:= []) of
                true -> 0;
                false -> al_nth(1, S)
            end,
            SFl = case (S =:= nil orelse S =:= []) of
                true -> 0;
                false -> al_nth(2, S)
            end,
            SNhi = case (xav_hi(SFl) > SNs) of
                true -> xav_hi(SFl);
                false -> SNs
            end,
            case (S =:= nil orelse S =:= []) of
                true -> {values, true, Edges, ""};
                false -> case (al_nth(0, St) > al_cdr(Top)) of
                    true -> {values, nil, Edges, (FnName ++ "@" ++ al_str(Idx) ++ ": unwind from rsp=" ++ al_str(al_nth(0, St)) ++ " above the saved rsp=" ++ al_str(al_cdr(Top)) ++ " of the catch record it targets")};
                    false -> case (al_truthy(xav_flag_p(SFl, 1)) andalso
                        al_truthy(xav_flag_p(SFl, 2)) andalso
                        (SNhi > 0) andalso
                        (al_cdr(Top) > al_wrap((-8 * al_wrap((SNhi + 2)))))) of
                        true -> {values, nil, Edges, (FnName ++ "@" ++ al_str(Idx) ++ ": unwind to saved rsp=" ++ al_str(al_cdr(Top)) ++ " above active GC root slots (nhi=" ++ al_str(SNhi) ++ ")")};
                        false -> {values, true, al_cons(al_cons(maps:get(xav_lbl_key(al_car(Top)), L2b, nil), xav_amir_handler_st(S, al_cdr(Top), al_cdr(Cs))), Edges), ""}
                    end
                end
            end
    end.

%% GC-root check of a store of `w` bytes into the thread context at offset `off` (direct gs: or through the exact TC
%% base) by `ins` in value-kind state `vk`: every collection scans mv-roots gs:[232..264) and extra-args
%% gs:[512 .. 512 + 8*gs:[200]) as roots, and multi-value receivers, catch handlers and callees load them as tagged
%% values, so a store overlapping gs:[232..264) or gs:[512..8704) must be an aligned qword of a value (a GPR of kind
%% tagged or any, an immediate fixnum or nil), never a raw or uninitialized word or a partial, XMM or atomic store.
%% "" or why.
% -spec xav_amir_root_word_store_err(list(), any(), integer(), integer()) -> string().
xav_amir_root_word_store_err(Ins, Off, W, Vk) ->
    Rgn = case (not is_number(Off)) of
        true -> "";
        false -> case ((Off < 264) andalso (al_wrap((Off + W)) > 232)) of
            true -> "mv-roots gs:[232..264)";
            false -> case ((Off < 8704) andalso (al_wrap((Off + W)) > 512)) of
                true -> "extra-args gs:[512..8704)";
                false -> ""
            end
        end
    end,
    case (Rgn =:= "") of
        true -> "";
        false -> case (not ((W =:= 8) andalso ((Off band 7) =:= 0))) of
            true -> ("partial or unaligned store into the GC-scanned " ++ Rgn);
            false -> Op = al_car(Ins),
            case ((Op =:= 71) orelse (Op =:= 3)) of
                true -> K = xav_vk_get(
                    Vk,
                    case (Op =:= 71) of
                        true -> al_nth(2, Ins);
                        false -> al_nth(3, Ins)
                    end
                ),
                case ((K =:= 1) orelse (K =:= 3)) of
                    true -> "";
                    false -> ("raw word stored into the GC-scanned " ++ Rgn)
                end;
                false -> case ((Op =:= 150) orelse (Op =:= 142)) of
                    true -> Imm = case (Op =:= 150) of
                        true -> al_nth(2, Ins);
                        false -> al_nth(3, Ins)
                    end,
                    case ((Imm =:= 7) orelse (al_mod(Imm, 8) =:= 0)) of
                        true -> "";
                        false -> ("raw immediate stored into the GC-scanned " ++ Rgn)
                    end;
                    false -> ("XMM or atomic store into the GC-scanned " ++ Rgn)
                end
            end
        end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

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

