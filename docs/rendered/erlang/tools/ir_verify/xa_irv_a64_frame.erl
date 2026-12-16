% [Alien pure view (erlang) | 167 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_t2_fn_in_bytes/2, xav_t2_in_bytes_map/3, xav_t2_a64_air_maps/2, xav_a64_link_load_p/3, xav_a64_link_taint_mask/4, xav_a64_d4a_priv_op_p/1, xav_a64_fs_priv_op_p/1, xav_a64_chk_d4a_op/5, xav_a64_check_unpriv_d4a_fns/1, xav_a64_staged_window_err/6, xav_a64_gc_err_val_bad_p/2, xav_a64_clo_disp_ok_p/2, xav_a64_sink_err/6, xav_a64_cd_own_spill_p/2, xav_a64_check_ptr_escape/6, xav_a64_cd_stp_pre_p/1, xav_a64_check_store/7, xav_a64_step_cd/4, xav_a64_inst_policy_err/9, xav_a64_exit_ptr_err/3, xav_a64_build_mv_pub_set/2, xav_a64_fn_reads_mv_p/3, xav_a64_flags_merge/3, xav_a64_build_mv_sets/2, xav_a64_step_mv_flags/6, xav_a64_mir_fail_msg/5, xav_a64_hdl_unk_m/2, xav_a64_hdl_sa_m/2, xav_a64_hdl_hdlv/1, xav_a64_dead_spill_p/2, xav_a64_hdl_elig_m/2, xav_a64_k48_p/1, xav_a64_off_ok_p/1, xav_a64_off_add/2, xav_a64_put_k48/4, xav_a64_movw_lo/3, xav_a64_movw_hi/3, xav_a64_movw_k48/3, xav_a64_movk_k48/3, xav_a64_unwind_deliver_err/2, xav_a64_trap_unwind_edges/4, xav_a64_catch_unwind_len/3, xav_a64_catch_tail_err/4, xav_a64_rmv_tail_err/5, xav_a64_gc_lsel_fix_p/3, xav_a64_gc_entry_fix_guards/2, xav_a64_sa_spoff_ub_store/4, xav_a64_sa_step_u8idx/4, xav_a64_sa_top_sum/1, xav_a64_sa_sum_or/2, xav_a64_sa_alu1_sp_p/1, xav_a64_sa_fail_closed/2, xav_a64_sa_ldp_tcm/7, xav_a64_sa_find_x1_spill/3, xav_a64_sa_tsink_mask/1, xav_a64_sa_generic_spoff/10, xav_a64_sa_str_base_mark_p/1, xav_a64_sa_vec_base_mark_p/1, xav_a64_sa_reg_shifted_p/2, xav_a64_sa_sh_set/3, xav_a64_sa_sh_alu1/6, xav_a64_sa_sh_alu2/7, xav_a64_sa_sh_movk/8, xav_a64_sa_sh_store/7, xav_a64_sa_blk_gen_post/14, xav_a64_sa_sh_generic/8, xav_a64_sa_alu1_x0k/7, xav_a64_sa_ret_errk/2, xav_a64_sa_sh_load_mem/9, xav_a64_sa_ret_sh_bits/5, xav_a64_sa_acc_sh/2, xav_a64_sa_call_ret_sh/6, xav_a64_sa_sh_apply_call/2, xav_a64_sa_str_len_ld_k/10, xav_a64_sa_oc_record/3, xav_a64_sa_sum_p10_union/2, xav_a64_sa_finalize_oc/2, xav_a64_sa_call_oc/15, xav_a64_sa_oc_bad_mask/5, xav_a64_sa_oc_hit/6, xav_a64_sa_oc_pack/6, xav_a64_sa_oc_ataken_stin/1, xav_a64_merge_oc_consts/5, xav_a64_sa_oc_ataken_gen/1]).

%% True when GPR `r` (0..30) holds a frame, TC or catch-record pointer of unknown offset (`unk-m`, `ctop-m`, `ccand-m`,
%% `crec-m`).
% local
% -spec xav_a64_unk_ptr_reg_p(integer(), list()) -> boolean().
xav_a64_unk_ptr_reg_p(R, St) ->
    ((R >= 0) andalso
        (R < 31) andalso
        (not (((al_at(St, 16) bor (al_at(St, 17) bor (al_at(St, 18) bor al_at(St, 19)))) band xav_bit(R)) =:= 0))).

%% True when GPR `r` is the TC register x28 or an exact TC pointer (`tc-ptrs`).
% local
% -spec xav_a64_tc_reg_p(integer(), list()) -> boolean().
xav_a64_tc_reg_p(R, St) ->
    ((R =:= 28) orelse maps:is_key(R, al_at(St, 14))).

%% True when register-offset address register `r` points into a frame (sp, x29 or an exact stack pointer) or the thread
%% context (x28 or an exact TC pointer), or is an unknown-offset frame, TC or catch-record pointer: the word such a load
%% reads is unknown, so it may hold a saved frame link or a private TC word.
% local
% -spec xav_a64_frame_addr_reg_p(integer(), list()) -> boolean().
xav_a64_frame_addr_reg_p(R, St) ->
    case (R =:= 31) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (R =:= 29) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (R =:= 30) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xav_a64_tc_reg_p(R, St) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case maps:is_key(R, al_at(St, 15)) of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            xav_a64_unk_ptr_reg_p(R, St)
                                    end
                            end
                    end
            end
    end.

%% True when TC bytes `[lo, hi)` lie inside one plain-data range of the thread context, which never holds an address:
%% the GC counters [144, 176), extra-argc [200, 208), mv-count [216, 224), mv-roots [232, 264), the sandbox mode, fuel
%% and memory budget [320, 344), the capability mask [496, 504), extra-args [512, 8704) and the arena depth
%% [65496, 65504). Every other byte may hold a pointer: the TC base 0, the catch top 208, the multi-value marker 224
%% (the caller's frame pointer), the xa-try / sandbox unwind record [344, 400) (the host x29, sp and catch address),
%% the stack limit 504, the catch-record and arena stacks.
% local
% -spec xav_a64_tc_plain_span_p(integer(), integer()) -> boolean().
xav_a64_tc_plain_span_p(Lo, Hi) ->
    ((Lo < Hi) andalso
        (((Lo >= 144) andalso (Hi =< 176)) orelse
            ((Lo >= 200) andalso (Hi =< 208)) orelse
            ((Lo >= 216) andalso (Hi =< 224)) orelse
            ((Lo >= 232) andalso (Hi =< 264)) orelse
            ((Lo >= 320) andalso (Hi =< 344)) orelse
            ((Lo >= 496) andalso (Hi =< 504)) orelse
            ((Lo >= 512) andalso (Hi =< 8704)) orelse
            ((Lo >= 65496) andalso (Hi =< 65504)))).

%% True when immediate-offset load `ins` (GPR or FP/SIMD, single, pair or acquire) through a TC base at exact offset
%% `toff` reads only plain-data TC bytes over its whole width (xav-a64-tc-plain-span-p).
% local
% -spec xav_a64_tc_plain_load_p(list(), integer()) -> boolean().
xav_a64_tc_plain_load_p(Ins, Toff) ->
    Lo = al_wrap((Toff + xav_a64_load_off(Ins))),
    xav_a64_tc_plain_span_p(Lo, al_wrap((Lo + xav_a64_load_width(al_car(Ins))))).

%% Return incoming Tier-2 stack-argument byte count `8 * M-IN` for MIR entry `fent` when `lmod` is present (so
%% `xav-tier2-verify-mod` validates `M-IN` against the bound AIR-L signature and every caller's out-slot stores),
%% or 0 otherwise.
% -spec xav_t2_fn_in_bytes(any(), any()) -> integer().
xav_t2_fn_in_bytes(Fent, Lmod) ->
    RawLmod = xav_a64_csp_raw_lmod(Lmod),
    case ((RawLmod =:= nil orelse RawLmod =:= []) orelse
        (not ((is_list(Fent) andalso Fent =/= []) andalso (xav_list_len(Fent) =:= 7)))) of
        true -> 0;
        false ->
            T2 = xav_t2_find_section(al_nth(6, Fent)),
            case ((is_list(T2) andalso T2 =/= []) andalso
                (xav_list_len(T2) =:= 7) andalso
                al_truthy(fixnump(al_nth(3, T2))) andalso
                (al_nth(3, T2) > 0) andalso
                (al_nth(3, T2) =< 4096)) of
                true -> al_wrap((8 * al_nth(3, T2)));
                false -> 0
            end
    end.

%% Build `fn-name -> t2-in-bytes` map across MIR entries `fents` when `lmod` is present (empty map otherwise).
xav_t2_in_bytes_map(Fents, Lmod, Acc) ->
    case ((Lmod =:= nil orelse Lmod =:= []) orelse (not (is_list(Fents) andalso Fents =/= []))) of
        true -> Acc;
        false ->
            Fe = al_car(Fents),
            Nb = xav_t2_fn_in_bytes(Fe, Lmod),
            xav_t2_in_bytes_map(
                al_cdr(Fents),
                Lmod,
                case ((Nb > 0) andalso is_list(al_nth(0, Fe))) of
                    true -> al_put(Acc, al_nth(0, Fe), Nb);
                    false -> Acc
                end
            )
    end.

%% Count GPR (non-FP, non-SIMD) types in an AIR-L `(params ...)` or `(rets ...)` list, capped at 8 (`x0..x7`).
% local
% -spec xav_t2_a64_count_gprs(any(), integer()) -> integer().
xav_t2_a64_count_gprs(Tys, N) ->
    case ((not (is_list(Tys) andalso Tys =/= [])) orelse (N >= 8)) of
        true -> N;
        false -> case (al_truthy(xav_t2_rep_fp_p(al_car(Tys))) orelse al_truthy(xav_t2_rep_simd_p(al_car(Tys)))) of
            true -> xav_t2_a64_count_gprs(al_cdr(Tys), N);
            false -> xav_t2_a64_count_gprs(al_cdr(Tys), al_wrap((N + 1)))
        end
    end.

%% Collect bound AIR-L `(values rmv-m t2-pm-map)` over MIR entries `fents`: `t2-pm-map` maps each bound MIR function to
%% its AIR-L declared GPR parameter mask `(1 << ng) - 1`, and `rmv-m` maps each bound AIR-L `raw-mv` function with
%% `K >= 2` GPR returns to `(1 << K) - 1` (never trusts dumped MIR `tier2-v1` headers; verified at every `ret`/tail).
% local
% -spec xav_t2_a64_air_maps_loop(any(), any(), any(), xai_str_int_map(), xai_str_int_map()) -> {xai_str_int_map(), xai_str_int_map()}.
xav_t2_a64_air_maps_loop(Fents, PosAfns, Fmap, RmvM, PmM) ->
    case (not (is_list(Fents) andalso Fents =/= [])) of
        true -> {values, RmvM, PmM};
        false ->
            Fe = al_car(Fents),
            Pafn = case (is_list(PosAfns) andalso PosAfns =/= []) of
                true -> al_car(PosAfns);
                false -> nil
            end,
            NextP = case (is_list(PosAfns) andalso PosAfns =/= []) of
                true -> al_cdr(PosAfns);
                false -> nil
            end,
            FnName = case ((is_list(Fe) andalso Fe =/= []) andalso is_list(al_nth(0, Fe))) of
                true -> al_nth(0, Fe);
                false -> nil
            end,
            case (not is_list(FnName)) of
                true -> xav_t2_a64_air_maps_loop(al_cdr(Fents), NextP, Fmap, RmvM, PmM);
                false ->
                    {values, Ok, _Msg, Afn} = xav_t2_bind_one_air_fn(Fe, FnName, Fmap, Pafn, true),
                    case ((not al_truthy(Ok)) orelse (Afn =:= nil orelse Afn =:= [])) of
                        true -> xav_t2_a64_air_maps_loop(al_cdr(Fents), NextP, Fmap, RmvM, PmM);
                        false ->
                            Parts = xav_t2_air_fn_parts(Afn),
                            Ng = case (Parts =:= nil orelse Parts =:= []) of
                                true -> 8;
                                false -> xav_t2_a64_count_gprs(al_nth(0, Parts), 0)
                            end,
                            Pm = al_wrap((xav_bit(Ng) - 1)),
                            Conv = case (Parts =:= nil orelse Parts =:= []) of
                                true -> "legacy";
                                false -> xav_t2_air_conv(al_nth(2, Parts))
                            end,
                            Kr = case ((not (Parts =:= nil orelse Parts =:= [])) andalso al_truthy(xav_t2_conv_has_p(Conv, "raw-mv"))) of
                                true -> xav_t2_a64_count_gprs(al_nth(1, Parts), 0);
                                false -> 0
                            end,
                            xav_t2_a64_air_maps_loop(
                                al_cdr(Fents),
                                NextP,
                                Fmap,
                                case (Kr >= 2) of
                                    true -> al_put(RmvM, FnName, al_wrap((xav_bit(Kr) - 1)));
                                    false -> RmvM
                                end,
                                al_put(PmM, FnName, Pm)
                            )
                    end
            end
    end.

%% Build `(values rmv-m t2-pm-map)` from bound AIR-L module `lmod` (empty maps when `lmod` is absent).
% -spec xav_t2_a64_air_maps(any(), any()) -> {xai_str_int_map(), xai_str_int_map()}.
xav_t2_a64_air_maps(Fents, Lmod) ->
    Afns = case (Lmod =:= nil orelse Lmod =:= []) of
        true -> nil;
        false -> xav_t2_lmod_funcs(Lmod)
    end,
    case ((Afns =:= nil orelse Afns =:= []) orelse (not (is_list(Fents) andalso Fents =/= []))) of
        true -> {values, #{}, #{}};
        false ->
            xav_t2_a64_air_maps_loop(
                Fents,
                case (xav_list_len(Fents) =:= xav_list_len(Afns)) of
                    true -> Afns;
                    false -> nil
                end,
                xav_t2_air_fn_map(Afns, #{}),
                #{},
                #{}
            )
    end.

%% Why load `ins` (GPR or FP/SIMD, single, pair, register-offset or acquire) may read an address that no register map
%% follows: 1 a saved frame link (the own saved x29 `[fp, fp+8)` while the frame record is pushed, any word of the
%% caller's frame at or above the entry sp outside the verified `[0, t2-in-b)` Tier-2 incoming stack-argument window,
%% a stale word below sp, where a returned callee's frame record holds this function's x29, an own stack word holding a
%% spilled dead scratch register (eslots bit 4, xav-a64-dead-spill-p), any word through x29 of an unframed function, the
%% caller's frame record, or through an unknown-offset frame, TC or catch-record pointer, or a register-offset load
%% with a frame base or index); 2 a private thread-context word (TC bytes outside the plain-data ranges of
%% xav-a64-tc-plain-span-p, such as the multi-value marker [x28 + 224] that holds the caller's frame pointer, or a
%% register-offset load with an x28 or TC pointer base or index); 0 neither.
% local
% -spec xav_a64_link_load_kind(list(), list(), integer()) -> integer().
xav_a64_link_load_kind(Ins, St, T2InB) ->
    Op = al_car(Ins),
    W = xav_a64_load_width(Op),
    Di = xav_a64_dyn_index(Ins),
    case (W =:= 0) of
        true -> 0;
        false -> case (Di >= 0) of
            true -> B = xav_i2(Ins),
            Ix = case (Di < 31) of
                true -> Di;
                false -> -1
            end,
            case (al_truthy(xav_a64_tc_reg_p(B, St)) orelse
                ((Ix >= 0) andalso al_truthy(xav_a64_tc_reg_p(Ix, St)))) of
                true -> 2;
                false -> case (al_truthy(xav_a64_frame_addr_reg_p(B, St)) orelse
                    ((Ix >= 0) andalso al_truthy(xav_a64_frame_addr_reg_p(Ix, St)))) of
                    true -> 1;
                    false -> 0
                end
            end;
            false -> B_1 = case ((Op =:= 'ldp-off') orelse
                (Op =:= 'ldp-post') orelse
                (Op =:= 'ldp-d-off') orelse
                (Op =:= 'ldp-q-off')) of
                true -> xav_i3(Ins);
                false -> xav_i2(Ins)
            end,
            Off = xav_a64_load_off(Ins),
            {values, IsStk, Boff} = xav_a64_stk_base_off(B_1, St),
            {values, IsTc, Toff} = xav_a64_tc_base_off(B_1, al_at(St, 14)),
            case al_truthy(IsStk) of
                true -> Lo = al_wrap((Boff + Off)),
                Hi = al_wrap((Lo + W)),
                case (((Hi > 0) andalso ((Lo < 0) orelse (Hi > T2InB))) orelse
                    (Lo < al_at(St, 0)) orelse
                    (al_truthy(al_at(St, 2)) andalso
                        (Lo < al_wrap((al_at(St, 3) + 16))) andalso
                        (Hi > al_at(St, 3))) orelse
                    ((al_at(St, 21) < 0) andalso (Lo < al_wrap((al_at(St, 21) + 16))) andalso (Hi > al_at(St, 21))) orelse
                    al_truthy(xav_a64_word_bit_overlap_p(al_at(St, 23), Lo, Hi, 4))) of
                    true -> 1;
                    false -> 0
                end;
                false -> case al_truthy(IsTc) of
                    true -> case al_truthy(xav_a64_tc_plain_load_p(Ins, Toff)) of
                        true -> 0;
                        false -> 2
                    end;
                    false -> case ((B_1 =:= 29) orelse (B_1 =:= 30) orelse al_truthy(xav_a64_unk_ptr_reg_p(B_1, St))) of
                        true -> 1;
                        false -> 0
                    end
                end
            end
        end
    end.

%% True when load `ins` may read a saved frame link or a private thread-context word (xav-a64-link-load-kind), a stack,
%% frame or TC address that no register map follows.
% -spec xav_a64_link_load_p(list(), list(), integer()) -> boolean().
xav_a64_link_load_p(Ins, St, T2InB) ->
    (not (xav_a64_link_load_kind(Ins, St, T2InB) =:= 0)).

%% GPR mask (x0..x28) that the frame-link taint marks as unknown-offset frame pointers after `ins`, or 0: every GPR a
%% load that may read a saved frame link or a private TC word (xav-a64-link-load-p) writes, so the loaded word can be
%% neither written through, stored, moved into an FP/SIMD register nor returned.
% -spec xav_a64_link_taint_mask(list(), list(), integer(), integer()) -> integer().
xav_a64_link_taint_mask(Ins, St, Wmask, T2InB) ->
    case ((not ((Wmask band 536870911) =:= 0)) andalso al_truthy(xav_a64_link_load_p(Ins, St, T2InB))) of
        true -> (Wmask band 536870911);
        false -> 0
    end.

%% True when `op` loads an FP/SIMD register (single, pair or register-offset).
% local
% -spec xav_a64_fp_load_op_p(any()) -> boolean().
xav_a64_fp_load_op_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 'ldr-d'; AlCase_1 =:= 'ldur-d'; AlCase_1 =:= 'ldr-s'; AlCase_1 =:= 'ldur-s'; AlCase_1 =:= 'ldr-q'; AlCase_1 =:= 'ldur-q'; AlCase_1 =:= 'ldr-rd'; AlCase_1 =:= 'ldr-rs'; AlCase_1 =:= 'ldr-rq'; AlCase_1 =:= 'ldp-d-off'; AlCase_1 =:= 'ldp-q-off' -> true;
        _ -> nil
    end.

%% Return true when `op` is a D4a privileged AArch64 ISA instruction allowed in non-strict MIR and rejected under `--strict-unpriv`.
% -spec xav_a64_d4a_priv_op_p(any()) -> boolean().
xav_a64_d4a_priv_op_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 'mrs-sysreg'; AlCase_1 =:= 'msr-sysreg'; AlCase_1 =:= hvc; AlCase_1 =:= smc; AlCase_1 =:= wfi; AlCase_1 =:= 'dc-cvac'; AlCase_1 =:= 'dc-civac'; AlCase_1 =:= 'dc-ivac'; AlCase_1 =:= 'ic-ivau'; AlCase_1 =:= 'tlbi-aside1is'; AlCase_1 =:= 'tlbi-vae1is'; AlCase_1 =:= 'msr-daifset'; AlCase_1 =:= 'msr-daifclr' -> true;
        _ -> nil
    end.

%% Return true when `op` is in the narrow Typed Alien-S `l.isa` privileged AArch64 MIR allowlist (excludes TLBI and DAIF).
% -spec xav_a64_fs_priv_op_p(any()) -> boolean().
xav_a64_fs_priv_op_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 'mrs-sysreg'; AlCase_1 =:= 'msr-sysreg'; AlCase_1 =:= hvc; AlCase_1 =:= smc; AlCase_1 =:= wfi; AlCase_1 =:= 'dc-cvac'; AlCase_1 =:= 'dc-civac'; AlCase_1 =:= 'dc-ivac'; AlCase_1 =:= 'ic-ivau' -> true;
        _ -> nil
    end.

%% True when 15-bit AArch64 sysreg encoding `enc` is readable (`ro` or `rw`) in the exact 27-entry `xa-air-a64-sysreg-info` table.
% local
% -spec xav_a64_fs_sysreg_readable_p(integer()) -> boolean().
xav_a64_fs_sysreg_readable_p(Enc) ->
    case Enc of
        AlCase_1 when AlCase_1 =:= 16389; AlCase_1 =:= 16432; AlCase_1 =:= 16944; AlCase_1 =:= 17984; AlCase_1 =:= 17986; AlCase_1 =:= 17987; AlCase_1 =:= 18011; AlCase_1 =:= 18016; AlCase_1 =:= 18018; AlCase_1 =:= 18019; AlCase_1 =:= 18020; AlCase_1 =:= 18021; AlCase_1 =:= 18022; AlCase_1 =:= 18023; AlCase_1 =:= 22816; AlCase_1 =:= 22817; AlCase_1 =:= 24320; AlCase_1 =:= 24322; AlCase_1 =:= 24344; AlCase_1 =:= 24345; AlCase_1 =:= 24346 -> true;
        _ -> nil
    end.

%% True when 15-bit AArch64 sysreg encoding `enc` is writable (`wo` or `rw`) in the exact 27-entry `xa-air-a64-sysreg-info` table.
% local
% -spec xav_a64_fs_sysreg_writable_p(integer()) -> boolean().
xav_a64_fs_sysreg_writable_p(Enc) ->
    case Enc of
        AlCase_1 when AlCase_1 =:= 16944; AlCase_1 =:= 17985; AlCase_1 =:= 17987; AlCase_1 =:= 18009; AlCase_1 =:= 18013; AlCase_1 =:= 18014; AlCase_1 =:= 18015; AlCase_1 =:= 18017; AlCase_1 =:= 18019; AlCase_1 =:= 18020; AlCase_1 =:= 18021; AlCase_1 =:= 18022; AlCase_1 =:= 18023; AlCase_1 =:= 24344; AlCase_1 =:= 24345; AlCase_1 =:= 24346 -> true;
        _ -> nil
    end.

%% True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry non-strict D4a allowlist (27 `xa-air-a64-sysreg-info` plus TTBR0_EL1 16640) with read access.
% local
% -spec xav_a64_sysreg_readable_p(integer()) -> boolean().
xav_a64_sysreg_readable_p(Enc) ->
    case (Enc =:= 16640) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xav_a64_fs_sysreg_readable_p(Enc)
    end.

%% True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry non-strict D4a allowlist (27 `xa-air-a64-sysreg-info` plus TTBR0_EL1 16640) with write access.
% local
% -spec xav_a64_sysreg_writable_p(integer()) -> boolean().
xav_a64_sysreg_writable_p(Enc) ->
    case (Enc =:= 16640) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xav_a64_fs_sysreg_writable_p(Enc)
    end.

%% Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op;
%% reject every D4a op under plain `--strict-unpriv`, and permit only the narrow Typed Alien-S `l.isa` matrix under `--strict-unpriv --allow-priv-isa`.
% -spec xav_a64_chk_d4a_op(list(), string(), integer(), boolean(), boolean()) -> string().
xav_a64_chk_d4a_op(Ins, FnName, Idx, StrictP, AllowPriv) ->
    case (al_truthy(StrictP) andalso (not al_truthy(AllowPriv))) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden privileged/system instruction under --strict-unpriv: " ++ al_str(al_car(Ins)));
        false -> case (al_truthy(StrictP) andalso
            al_truthy(AllowPriv) andalso
            (not al_truthy(xav_a64_fs_priv_op_p(al_car(Ins))))) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden privileged/system instruction under --strict-unpriv --allow-priv-isa: " ++ al_str(al_car(Ins)));
            false -> Op = al_car(Ins),
            N = xav_list_len(Ins),
            FsP = case al_truthy(StrictP) of true -> AllowPriv; false -> nil end,
            case Op of
                'mrs-sysreg' -> case (not ((N =:= 3) andalso
                    al_truthy(xav_a64_gpr30_p(xav_i1(Ins))) andalso
                    al_truthy(xav_a64_fx_p(xav_i2(Ins))) andalso
                    (xav_i2(Ins) >= 0) andalso
                    (xav_i2(Ins) =< 65535))) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mrs-sysreg operands");
                    false -> case (not al_truthy(case al_truthy(FsP) of
                        true -> xav_a64_fs_sysreg_readable_p(xav_i2(Ins));
                        false -> xav_a64_sysreg_readable_p(xav_i2(Ins))
                    end)) of
                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": disallowed mrs-sysreg encoding: " ++ al_str(xav_i2(Ins)));
                        false -> ""
                    end
                end;
                'msr-sysreg' -> case (not ((N =:= 3) andalso
                    al_truthy(xav_a64_reg31_p(xav_i1(Ins))) andalso
                    al_truthy(xav_a64_fx_p(xav_i2(Ins))) andalso
                    (xav_i2(Ins) >= 0) andalso
                    (xav_i2(Ins) =< 65535))) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid msr-sysreg operands");
                    false -> case (xav_i1(Ins) =:= 28) of
                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden msr-sysreg from x28");
                        false -> case (not al_truthy(case al_truthy(FsP) of
                            true -> xav_a64_fs_sysreg_writable_p(xav_i2(Ins));
                            false -> xav_a64_sysreg_writable_p(xav_i2(Ins))
                        end)) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": disallowed msr-sysreg encoding: " ++ al_str(xav_i2(Ins)));
                            false -> ""
                        end
                    end
                end;
                AlCase_1 when AlCase_1 =:= hvc; AlCase_1 =:= smc -> case (not ((N =:= 2) andalso
                    al_truthy(xav_a64_fx_p(xav_i1(Ins))) andalso
                    (xav_i1(Ins) >= 0) andalso
                    (xav_i1(Ins) =< 65535))) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid " ++ al_str(Op) ++ " immediate");
                    false -> case (al_truthy(FsP) andalso (not (xav_i1(Ins) =:= 0))) of
                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": disallowed " ++ al_str(Op) ++ " immediate under --allow-priv-isa (only #0 allowed): " ++ al_str(xav_i1(Ins)));
                        false -> ""
                    end
                end;
                wfi -> case (N =:= 1) of
                    true -> "";
                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": unexpected operand on wfi")
                end;
                AlCase_2 when AlCase_2 =:= 'dc-cvac'; AlCase_2 =:= 'dc-civac'; AlCase_2 =:= 'dc-ivac'; AlCase_2 =:= 'ic-ivau' -> case (not ((N =:= 2) andalso al_truthy(xav_a64_gpr30_p(xav_i1(Ins))))) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid " ++ al_str(Op) ++ " register operand");
                    false -> case (xav_i1(Ins) =:= 28) of
                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden " ++ al_str(Op) ++ " from x28");
                        false -> case ((Op =:= 'dc-ivac') andalso (xav_i1(Ins) =:= 29)) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden dc-ivac from frame pointer x29");
                            false -> ""
                        end
                    end
                end;
                AlCase_3 when AlCase_3 =:= 'tlbi-aside1is'; AlCase_3 =:= 'tlbi-vae1is' -> case (not ((N =:= 2) andalso al_truthy(xav_a64_gpr30_p(xav_i1(Ins))))) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid " ++ al_str(Op) ++ " register operand");
                    false -> case (xav_i1(Ins) =:= 28) of
                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden " ++ al_str(Op) ++ " from x28");
                        false -> ""
                    end
                end;
                AlCase_4 when AlCase_4 =:= 'msr-daifset'; AlCase_4 =:= 'msr-daifclr' -> case (not ((N =:= 2) andalso
                    al_truthy(xav_a64_fx_p(xav_i1(Ins))) andalso
                    (xav_i1(Ins) >= 0) andalso
                    (xav_i1(Ins) =< 15))) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid " ++ al_str(Op) ++ " immediate");
                    false -> case (not (xav_i1(Ins) =:= 2)) of
                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": disallowed " ++ al_str(Op) ++ " immediate (only #2 IRQ mask allowed): " ++ al_str(xav_i1(Ins)));
                        false -> ""
                    end
                end;
                _ -> (FnName ++ "@" ++ al_str(Idx) ++ ": unknown D4a privileged opcode: " ++ al_str(Op))
            end
        end
    end.

%% Scan one AArch64 MIR instruction list `insts` for D4a privileged/system opcodes in an unprivileged AIR-bound dump.
% local
% -spec xav_a64_unpriv_d4a_insts(any(), string(), integer()) -> string() | nil.
xav_a64_unpriv_d4a_insts(Insts, FnName, Idx) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> nil;
        false ->
            Ins = al_car(Insts),
            case ((is_list(Ins) andalso Ins =/= []) andalso al_truthy(xav_a64_d4a_priv_op_p(al_car(Ins)))) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden privileged/system instruction in unprivileged AIR-bound MIR: " ++ al_str(al_car(Ins)));
                false -> xav_a64_unpriv_d4a_insts(al_cdr(Insts), FnName, al_wrap((Idx + 1)))
            end
    end.

%% Reject any D4a privileged/system opcode across all AArch64 MIR entries of an unprivileged AIR-bound dump.
% -spec xav_a64_check_unpriv_d4a_fns(any()) -> string() | nil.
xav_a64_check_unpriv_d4a_fns(MirFns) ->
    case (MirFns =:= nil orelse MirFns =:= []) of
        true -> nil;
        false ->
            Fe = al_car(MirFns),
            E = case ((is_list(Fe) andalso Fe =/= []) andalso
                (xav_list_len(Fe) >= 5) andalso
                al_pairp(al_nth(4, Fe))) of
                true -> xav_a64_unpriv_d4a_insts(al_nth(4, Fe), al_str(al_nth(0, Fe)), 0);
                false -> nil
            end,
            case (not (E =:= nil orelse E =:= [])) of
                true -> E;
                false -> xav_a64_check_unpriv_d4a_fns(al_cdr(MirFns))
            end
    end.

%% Resolve a base register to its exact `x28` TC offset if it is `x28` or in `tc-ptrs`, else `(values nil 0)`.
% local
% -spec xav_a64_tc_base_off(integer(), xai_int_int_map()) -> {boolean(), integer()}.
xav_a64_tc_base_off(Base, TcPtrs) ->
    case (Base =:= 28) of
        true -> {values, true, 0};
        false -> case maps:is_key(Base, TcPtrs) of
            true -> {values, true, maps:get(Base, TcPtrs, nil)};
            false -> {values, nil, 0}
        end
    end.

%% Verify heap/TC register (`x26`, `x27`, `x28`) and platform register (`x18`) write legality, returning
%% `(values err new-hp-rem)` where every bump of `x27` must prove `x27' <= x26` via `hp-cand` or `hp-rem`.
% local
% -spec xav_a64_check_reserved_writes(list(), list(), integer(), boolean(), string(), integer()) -> {string(), integer()}.
xav_a64_check_reserved_writes(Ins, St, Wmask, StrictP, FnName, Idx) ->
    Op = al_car(Ins),
    HpRem = al_at(St, 10),
    Consts = al_at(St, 13),
    TcPtrs = al_at(St, 14),
    Flags = al_at(St, 20),
    case (not ((Wmask band xav_bit(18)) =:= 0)) of
        true -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden write to platform register x18"), 0};
        false -> case (not ((Wmask band xav_bit(28)) =:= 0)) of
            true -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden modification of TC register x28"), 0};
            false -> case (not ((Wmask band xav_bit(26)) =:= 0)) of
                true -> case ((not al_truthy(StrictP)) andalso
                    ((Op =:= 'ldr-x') orelse (Op =:= 'ldur-x')) andalso
                    (xav_i1(Ins) =:= 26)) of
                    true ->
                        {values, IsTc, Toff} = xav_a64_tc_base_off(xav_i2(Ins), TcPtrs),
                        case (al_truthy(IsTc) andalso (al_wrap((Toff + xav_i3(Ins))) =:= 70024)) of
                            true -> {values, "", 0};
                            false -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden modification of heap-limit register x26"), 0}
                        end;
                    false -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden modification of heap-limit register x26"), 0}
                end;
                false -> case (not ((Wmask band xav_bit(27)) =:= 0)) of
                    true -> case (((Op =:= 'add-i') orelse (Op =:= 'add-i12')) andalso
                        (xav_i1(Ins) =:= 27) andalso
                        (xav_i2(Ins) =:= 27)) of
                        true -> Step = case (Op =:= 'add-i12') of
                            true -> al_wrap((xav_i3(Ins) * 4096));
                            false -> xav_i3(Ins)
                        end,
                        case ((Step =< 0) orelse (not ((Step band 7) =:= 0))) of
                            true -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": unaligned or non-positive heap pointer bump on x27"), 0};
                            false -> case (Step > HpRem) of
                                true -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": unchecked heap pointer bump on x27 without x26 limit proof"), 0};
                                false -> {values, "", al_wrap((HpRem - Step))}
                            end
                        end;
                        false -> case (((Op =:= 'add-r') orelse (Op =:= 'add-ext')) andalso
                            (xav_i1(Ins) =:= 27) andalso
                            (xav_i2(Ins) =:= 27) andalso
                            maps:is_key(xav_i3(Ins), Consts)) of
                            true -> Step_1 = maps:get(xav_i3(Ins), Consts, nil),
                            case ((Step_1 > 0) andalso ((Step_1 band 7) =:= 0) andalso (Step_1 =< HpRem)) of
                                true -> {values, "", al_wrap((HpRem - Step_1))};
                                false -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": unchecked heap pointer bump on x27 without x26 limit proof"), 0}
                            end;
                            false -> case ((Op =:= 'mov-rr') andalso
                                (xav_i1(Ins) =:= 27) andalso
                                (xav_i2(Ins) < 31) andalso
                                (not ((al_at(St, 9) band xav_bit(xav_i2(Ins))) =:= 0))) of
                                true -> {values, "", 0};
                                false -> case (((Op =:= 'add-i') orelse (Op =:= 'add-i12')) andalso
                                    (xav_i1(Ins) =:= 27) andalso
                                    (xav_i2(Ins) =:= 0) andalso
                                    (not ((Flags band 1) =:= 0))) of
                                    true -> Step_2 = case (Op =:= 'add-i12') of
                                        true -> al_wrap((xav_i3(Ins) * 4096));
                                        false -> xav_i3(Ins)
                                    end,
                                    case ((Step_2 > 0) andalso ((Step_2 band 7) =:= 0) andalso (Step_2 =< HpRem)) of
                                        true -> {values, "", al_wrap((HpRem - Step_2))};
                                        false -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0}
                                    end;
                                    false -> case ((Op =:= 'add-r') andalso
                                        (xav_i1(Ins) =:= 27) andalso
                                        (xav_i2(Ins) =:= 0) andalso
                                        (not ((Flags band 1) =:= 0)) andalso
                                        maps:is_key(xav_i3(Ins), Consts)) of
                                        true -> Step_3 = maps:get(xav_i3(Ins), Consts, nil),
                                        case ((Step_3 > 0) andalso ((Step_3 band 7) =:= 0) andalso (Step_3 =< HpRem)) of
                                            true -> {values, "", al_wrap((HpRem - Step_3))};
                                            false -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0}
                                        end;
                                        false -> case ((not al_truthy(StrictP)) andalso
                                            ((Op =:= 'ldr-x') orelse (Op =:= 'ldur-x')) andalso
                                            (xav_i1(Ins) =:= 27)) of
                                            true -> {values, IsTc_1, Toff_1} = xav_a64_tc_base_off(xav_i2(Ins), TcPtrs),
                                            case (al_truthy(IsTc_1) andalso (al_wrap((Toff_1 + xav_i3(Ins))) =:= 70016)) of
                                                true -> {values, "", 0};
                                                false -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": corrupted heap pointer x27"), 0}
                                            end;
                                            false -> {values, (FnName ++ "@" ++ al_str(Idx) ++ ": corrupted heap pointer x27"), 0}
                                        end
                                    end
                                end
                            end
                        end
                    end;
                    false -> case ((Op =:= bl) andalso (xav_i1(Ins) =:= "rt_alloc")) of
                        true -> K = case maps:is_key(0, Consts) of
                            true -> maps:get(0, Consts, nil);
                            false -> 0
                        end,
                        {values, "", case ((K > 0) andalso (K =< 32768) andalso ((K band 7) =:= 0)) of
    true -> K;
    false -> 0
end};
                        false -> case ((Op =:= bl) orelse (Op =:= blr)) of
                            true -> {values, "", 0};
                            false -> {values, "", HpRem}
                        end
                    end
                end
            end
        end
    end.

%% Reject any own-frame stack load (GPR or FP/SIMD, single or pair, other than the verified epilogue/catch-spill
%% `ldp-post`) that reads stack bytes allocated in this frame and never written since (state slot 32). "" or why.
% local
% -spec xav_a64_unwritten_read_err(list(), list(), string(), integer()) -> string().
xav_a64_unwritten_read_err(Ins, St, FnName, Idx) ->
    U = al_at(St, 32),
    case (U =:= nil orelse U =:= []) of
        true -> "";
        false ->
            Op = al_car(Ins),
            case Op of
                AlCase_1 when AlCase_1 =:= 'ldur-x'; AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'ldur-w'; AlCase_1 =:= 'ldr-w'; AlCase_1 =:= 'ldursw-x'; AlCase_1 =:= 'ldrsw-x'; AlCase_1 =:= 'ldur-h'; AlCase_1 =:= 'ldr-h'; AlCase_1 =:= 'ldursh-x'; AlCase_1 =:= 'ldrsh-x'; AlCase_1 =:= 'ldur-b'; AlCase_1 =:= 'ldr-b'; AlCase_1 =:= 'ldursb-x'; AlCase_1 =:= 'ldrsb-x'; AlCase_1 =:= 'ldur-d'; AlCase_1 =:= 'ldr-d'; AlCase_1 =:= 'ldur-s'; AlCase_1 =:= 'ldr-s'; AlCase_1 =:= 'ldur-q'; AlCase_1 =:= 'ldr-q'; AlCase_1 =:= 'ldp-off'; AlCase_1 =:= 'ldp-post'; AlCase_1 =:= 'ldp-d-off'; AlCase_1 =:= 'ldp-q-off'; AlCase_1 =:= 'ldar-x'; AlCase_1 =:= 'ldar-w'; AlCase_1 =:= 'ldar-h'; AlCase_1 =:= 'ldar-b'; AlCase_1 =:= 'ldaxr-x'; AlCase_1 =:= 'ldaxr-w'; AlCase_1 =:= 'ldaxr-h'; AlCase_1 =:= 'ldaxr-b' -> case ((Ins =:= ['ldp-post', 29, 30, 31, 2]) orelse (Ins =:= ['ldp-post', 9, 30, 31, 2])) of
                    true -> "";
                    false ->
                        B = case ((Op =:= 'ldp-off') orelse
                            (Op =:= 'ldp-post') orelse
                            (Op =:= 'ldp-d-off') orelse
                            (Op =:= 'ldp-q-off')) of
                            true -> xav_i3(Ins);
                            false -> xav_i2(Ins)
                        end,
                        Off = xav_a64_load_off(Ins),
                        W = xav_a64_load_width(Op),
                        {values, IsStk, Boff} = xav_a64_stk_base_off(B, St),
                        case (not al_truthy(IsStk)) of
                            true -> "";
                            false ->
                                Lo = al_wrap((Boff + Off)),
                                Hi = al_wrap((Lo + W)),
                                case al_truthy(xav_us_hit_p(U, Lo, Hi)) of
                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": read of unwritten stack bytes [" ++ al_str(Lo) ++ ".." ++ al_str(Hi) ++ ")");
                                    false -> ""
                                end
                        end
                end;
                _ -> ""
            end
    end.

%% Proven upper bound `N >= 0` of staged-array count GPR `r` (from `ubnds`/`um` and non-negative `consts <= 65536`),
%% or `-1` when `r` has no proven bound.
% local
% -spec xav_a64_staged_max_cnt(list(), integer()) -> integer().
xav_a64_staged_max_cnt(St, R) ->
    HasU = (not ((al_at(St, 7) band xav_bit(R)) =:= 0)),
    U1 = case al_truthy(HasU) of
        true -> al_wrap((maps:get(R, al_at(St, 6), nil) - 1));
        false -> -1
    end,
    HasC = (maps:is_key(R, al_at(St, 13)) andalso
        (maps:get(R, al_at(St, 13), nil) >= 0) andalso
        (maps:get(R, al_at(St, 13), nil) =< 65536)),
    U2 = case al_truthy(HasC) of
        true -> maps:get(R, al_at(St, 13), nil);
        false -> -1
    end,
    case (al_truthy(HasU) andalso al_truthy(HasC)) of
        true -> case (U1 < U2) of
            true -> U1;
            false -> U2
        end;
        false -> case al_truthy(HasU) of
            true -> U1;
            false -> case al_truthy(HasC) of
                true -> U2;
                false -> -1
            end
        end
    end.

%% Check the AArch64 staged-argument array `(cnt-reg = argc, base-reg = argv)` for variadic `rt_b_*` (`x0, x1`) and
%% `rt_call_clo` (`x1, x2`): `cnt-reg` must be non-pointer and live (not call-clobbered-dead) with a proven upper bound
%% `N`; when `N > 0`, `base-reg` must be an aligned own-frame stack pointer whose entire `[boff, boff + 8*N)` footprint
%% lies within `[sp, lim)`, avoids saved `x9`/`x30`, holds only written bytes (`us`) and contains no dead spill
%% (`eslots` bits 4 or 8). "" or why.
% -spec xav_a64_staged_window_err(list(), integer(), integer(), string(), string(), integer()) -> string().
xav_a64_staged_window_err(St, CntReg, BaseReg, Tgt, FnName, Idx) ->
    Pm = (xav_a64_all_ptr_mask(St) bor al_at(St, 33)),
    MaxCnt = xav_a64_staged_max_cnt(St, CntReg),
    case (not ((Pm band xav_bit(CntReg)) =:= 0)) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": frame/stack/TC pointer passed as staged-array count in x" ++ al_str(CntReg) ++ " to " ++ Tgt);
        false -> case (MaxCnt < 0) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array count in x" ++ al_str(CntReg) ++ " has no proven upper bound for " ++ Tgt);
            false -> case (MaxCnt =< 0) of
                true -> "";
                false -> {values, IsStk, Boff} = xav_a64_stk_base_off(BaseReg, St),
                case (not al_truthy(IsStk)) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array base in x" ++ al_str(BaseReg) ++ " is not a tracked own-stack pointer for " ++ Tgt);
                    false ->
                        End = al_wrap((Boff + al_wrap((8 * MaxCnt)))),
                        Lim = case (al_truthy(al_at(St, 1)) orelse al_truthy(al_at(St, 2))) of
                            true -> al_at(St, 3);
                            false -> 0
                        end,
                        X9s = al_at(St, 21),
                        case (not ((Boff band 7) =:= 0)) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array base [" ++ al_str(Boff) ++ "] is not 8-byte aligned for " ++ Tgt);
                            false -> case (Boff < al_at(St, 0)) of
                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array base [" ++ al_str(Boff) ++ "] below allocated stack sp for " ++ Tgt);
                                false -> case (End > Lim) of
                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array footprint [" ++ al_str(Boff) ++ ".." ++ al_str(End) ++ ") overlaps saved x29/x30 or caller frame for " ++ Tgt);
                                    false -> case ((X9s < 0) andalso (Boff < al_wrap((X9s + 16))) andalso (End > X9s)) of
                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array footprint [" ++ al_str(Boff) ++ ".." ++ al_str(End) ++ ") overlaps saved x9/x30 spill for " ++ Tgt);
                                        false -> case al_truthy(xav_us_hit_p(al_at(St, 32), Boff, End)) of
                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array footprint [" ++ al_str(Boff) ++ ".." ++ al_str(End) ++ ") contains unwritten stack bytes for " ++ Tgt);
                                            false -> case al_truthy(xav_a64_word_bit_overlap_p(al_at(St, 23), Boff, End, 12)) of
                                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": staged-array footprint [" ++ al_str(Boff) ++ ".." ++ al_str(End) ++ ") contains dead scratch spill for " ++ Tgt);
                                                false -> ""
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

%% Format the diagnostic for passing a pointer or call-clobbered dead register in `bad` (`x0..x30`) to `tgt`.
% local
% -spec xav_a64_arg_bad_msg(integer(), integer(), string(), string(), integer()) -> string().
xav_a64_arg_bad_msg(Bad, PmPtr, Tgt, FnName, Idx) ->
    R = xav_first_bit_loop(Bad, 0),
    (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ case (not ((PmPtr band xav_bit(R)) =:= 0)) of
    true -> "frame/stack/TC pointer passed in x";
    false -> "call-clobbered dead register passed in x"
end ++ al_str(R) ++ " to " ++ Tgt).

%% True when `tgt` is `rt_err_val`/`rt_err_i64_val` and `x0` holds a raw/unboxed/forged-tag value (`rr` bit 0).
% -spec xav_a64_gc_err_val_bad_p(any(), list()) -> boolean().
xav_a64_gc_err_val_bad_p(Tgt, St) ->
    (is_list(Tgt) andalso
        ((Tgt =:= "rt_err_val") orelse (Tgt =:= "rt_err_i64_val")) andalso
        (not ((al_at(St, 4) band 1) =:= 0))).

%% True when `st` proves `x0` holds an exact integer constant (`k48`) with a forged heap-pointer tag (`1..6`, excl. `nil`=7; `t` is `rt_val_t`).
% local
% -spec xav_a64_forged_val_p(list()) -> boolean().
xav_a64_forged_val_p(St) ->
    case maps:is_key(0, al_at(St, 13)) of
        true ->
            begin
                V = maps:get(0, al_at(St, 13), nil),
                Tg = (V band 7),
                case al_truthy(xav_a64_k48_p(V)) of
                    true ->
                        ((not (Tg =:= 0)) andalso (not (V =:= 7)));
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Check argument pointer and call-clobbered-dead provenance for direct `rt_*` and user calls/tail branches on AArch64:
%% enforces staged-array windows on variadic `rt_b_*` and `rt_call_clo`, verified catch-top on `rt_arena_unwind_to`, and
%% rejects frame/stack/TC/catch pointers or call-clobbered dead values in active argument GPRs of fixed-arity `rt_*`
%% helpers and user callees (`ctx` holds `(vec arg-masks raw-mv-map cfgm)`). "" or why.
% local
% -spec xav_a64_rt_arg_err(string(), list(), list(), string(), integer()) -> string().
xav_a64_rt_arg_err(Tgt, St, Ctx, FnName, Idx) ->
    PmPtr = xav_a64_all_ptr_mask(St),
    Pm = (PmPtr bor (al_at(St, 33) band 2147483647)),
    Pm8 = (Pm band 255),
    case (not al_truthy(xav_str_starts_with_p(Tgt, "rt_"))) of
        true -> Pe = case (Pm8 =:= 0) of
            true -> "";
            false ->
                Am = al_at(Ctx, 0),
                RmvM = al_at(Ctx, 1),
                Cfgm = al_at(Ctx, 2),
                T2Pm = al_at(Ctx, 5),
                HasT2 = ((not (T2Pm =:= nil orelse T2Pm =:= [])) andalso maps:is_key(Tgt, T2Pm)),
                PmCap = case al_truthy(HasT2) of
                    true -> maps:get(Tgt, T2Pm, nil);
                    false -> 255
                end,
                Need = case (al_truthy(HasT2) andalso
                    (not (RmvM =:= nil orelse RmvM =:= [])) andalso
                    maps:is_key(Tgt, RmvM)) of
                    true -> PmCap;
                    false -> case ((not (Am =:= nil orelse Am =:= [])) andalso maps:is_key(Tgt, Am)) of
                        true -> (maps:get(Tgt, Am, nil) band PmCap);
                        false -> case ((Am =:= nil orelse Am =:= []) andalso
                            (not (Cfgm =:= nil orelse Cfgm =:= [])) andalso
                            maps:is_key(Tgt, Cfgm)) of
                            true -> case ((Pm8 band PmCap) =:= 0) of
                                true -> 0;
                                false -> (xav_a64_arg_mask_for(Tgt, Cfgm) band PmCap)
                            end;
                            false -> PmCap
                        end
                    end
                end,
                Bad = (Pm8 band Need),
                case (Bad =:= 0) of
                    true -> "";
                    false -> xav_a64_arg_bad_msg(Bad, PmPtr, Tgt, FnName, Idx)
                end
        end,
        case (Pe =:= "") of
            true -> xav_a64_sa_param_store_err(Tgt, St, Ctx, FnName, Idx);
            false -> Pe
        end;
        false -> case (Tgt =:= "rt_call_clo") of
            true -> We = xav_a64_staged_window_err(St, 1, 2, Tgt, FnName, Idx),
            case (not (We =:= "")) of
                true -> We;
                false -> case (not ((Pm8 band 1) =:= 0)) of
                    true -> xav_a64_arg_bad_msg(1, PmPtr, Tgt, FnName, Idx);
                    false -> xav_a64_sa_ind_disp_err(Tgt, St, Ctx, 1, 2, 0, FnName, Idx)
                end
            end;
            false -> case al_truthy(xav_rt_variadic_name_p(Tgt)) of
                true -> We_1 = xav_a64_staged_window_err(St, 0, 1, Tgt, FnName, Idx),
                case ((We_1 =:= "") andalso ((Tgt =:= "rt_b_funcall") orelse (Tgt =:= "rt_b_apply"))) of
                    true -> xav_a64_sa_ind_disp_err(Tgt, St, Ctx, 0, 1, 1, FnName, Idx);
                    false -> We_1
                end;
                false -> case (Tgt =:= "rt_arena_unwind_to") of
                    true -> case ((not ((al_at(St, 20) band 2) =:= 0)) andalso (not ((al_at(St, 17) band 2) =:= 0))) of
                        true -> "";
                        false -> (FnName ++ "@" ++ al_str(Idx) ++ ": rt_arena_unwind_to called without verified non-null catch top in x1")
                    end;
                    false -> case (Tgt =:= "rt_alloc_clo") of
                        true -> Bad_1 = (Pm8 band 15),
                        case (Bad_1 =:= 0) of
                            true -> "";
                            false -> xav_a64_arg_bad_msg(Bad_1, PmPtr, Tgt, FnName, Idx)
                        end;
                        false -> case (Tgt =:= "rt_tail_guard_chk") of
                            true -> Bad_2 = (Pm band 2049),
                            case (Bad_2 =:= 0) of
                                true -> "";
                                false -> xav_a64_arg_bad_msg(Bad_2, PmPtr, Tgt, FnName, Idx)
                            end;
                            false -> case ((Tgt =:= "rt_err_i64_val") orelse (Tgt =:= "rt_err_val")) of
                                true -> case (not ((Pm8 band 1) =:= 0)) of
                                    true -> xav_a64_arg_bad_msg(1, PmPtr, Tgt, FnName, Idx);
                                    false -> case al_truthy(xav_a64_forged_val_p(St)) of
                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forged tagged constant in x0 passed to " ++ Tgt);
                                        false -> ""
                                    end
                                end;
                                false -> case (Pm8 =:= 0) of
                                    true -> "";
                                    false -> case ((Tgt =:= "rt_tail_guard") orelse
                                        (Tgt =:= "rt_unwind_return") orelse
                                        al_truthy(xav_a64_trap_lbl_p(Tgt))) of
                                        true -> "";
                                        false -> Ar = xav_amir_rt_arity(Tgt),
                                        Bad_3 = case (Ar =< 0) of
                                            true -> 0;
                                            false -> (Pm8 band al_wrap((al_wrap((1 bsl (Ar band 63))) - 1)))
                                        end,
                                        case (Bad_3 =:= 0) of
                                            true -> "";
                                            false -> xav_a64_arg_bad_msg(Bad_3, PmPtr, Tgt, FnName, Idx)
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

%% True when a closure dispatcher of kind `k` (xav-a64-clo-disp-kind) receives a closure-eligible target: x0 eligible
%% (kind 1), or for the variadic kind 2 either argc x0 = 0 or `argv[0]` (x1 an exact stack pointer) an eligible word.
% local
% -spec xav_a64_clo_elig_ok_p(integer(), list()) -> boolean().
xav_a64_clo_elig_ok_p(K, St) ->
    case (K =:= 1) of
        true -> xav_a64_elig_reg_p(0, al_at(St, 22));
        false ->
            ((maps:is_key(0, al_at(St, 13)) andalso (maps:get(0, al_at(St, 13), nil) =:= 0)) orelse
                (maps:is_key(1, al_at(St, 15)) andalso
                    ((al_map_get_or(al_at(St, 23), maps:get(1, al_at(St, 15), nil), 0) band 1) =:= 1)))
    end.

%% True when a closure dispatcher of kind `k` (xav-a64-clo-disp-kind) receives both a verified closure and a valid
%% staged-array window (used for `rt_tail_guard` targets).
% -spec xav_a64_clo_disp_ok_p(integer(), list()) -> boolean().
xav_a64_clo_disp_ok_p(K, St) ->
    case al_truthy(xav_a64_clo_elig_ok_p(K, St)) of
        true ->
            case (K =:= 1) of
                true ->
                    ((((xav_a64_all_ptr_mask(St) bor al_at(St, 33)) band 1) =:= 0) andalso
                        (xav_a64_staged_window_err(St, 1, 2, "rt_call_clo", "", 0) =:= ""));
                false -> (xav_a64_staged_window_err(St, 0, 1, "rt_b_funcall", "", 0) =:= "")
            end;
        false -> nil
    end.

%% Check `x0..x7` and guard-kind `x11` forwarded through a verified `rt_tail_guard` transfer (closure code word in `x10`
%% checks the guarded closure's arity mask; direct function entry in `x10` checks that callee's argument mask). "" or why.
% local
% -spec xav_a64_tg_arg_err(list(), list(), integer(), string(), integer()) -> string().
xav_a64_tg_arg_err(St, Ctx, M10, FnName, Idx) ->
    PmPtr = xav_a64_all_ptr_mask(St),
    Pm = (PmPtr bor (al_at(St, 33) band 2147483647)),
    Pm8 = (Pm band 255),
    case (not ((Pm band 2048) =:= 0)) of
        true -> xav_a64_arg_bad_msg(2048, PmPtr, "rt_tail_guard", FnName, Idx);
        false -> case (M10 =:= xav_a64_disp_mark(1)) of
            true -> xav_a64_sa_ind_disp_err("rt_call_clo", St, Ctx, 1, 2, 0, FnName, Idx);
            false -> case (M10 =:= xav_a64_disp_mark(2)) of
                true -> xav_a64_sa_ind_disp_err("rt_b_funcall", St, Ctx, 0, 1, 1, FnName, Idx);
                false -> case ((not ((al_at(St, 12) band xav_bit(10)) =:= 0)) andalso
                    (not ((al_at(St, 11) band xav_bit(9)) =:= 0)) andalso
                    al_truthy(xav_a64_env_wr_p(St, 10))) of
                    true -> Am = case ((not (Pm8 =:= 0)) orelse (not (al_at(al_at(Ctx, 9), 4) =:= 0))) of
                        true -> xav_env_a_clo_use(al_at(Ctx, 3), al_wrap((Idx - 1)), 32, 10, true);
                        false -> 0
                    end,
                    Bad = (Pm8 band Am),
                    case (not (Bad =:= 0)) of
                        true -> xav_a64_arg_bad_msg(Bad, PmPtr, "rt_tail_guard", FnName, Idx);
                        false -> xav_a64_sa_ind_store_err(St, Ctx, Am, FnName, Idx, "rt_tail_guard")
                    end;
                    false -> Tg = case al_null(al_at(Ctx, 3)) of
                        true -> nil;
                        false -> xav_a64_blk_reg_src(al_at(Ctx, 3), al_wrap((Idx - 1)), 10, 256, true)
                    end,
                    case is_list(Tg) of
                        true -> xav_a64_rt_arg_err(Tg, St, Ctx, FnName, Idx);
                        false -> case (not (Pm8 =:= 0)) of
                            true -> xav_a64_arg_bad_msg(Pm8, PmPtr, "rt_tail_guard", FnName, Idx);
                            false -> xav_a64_sa_ind_store_err(St, Ctx, 255, FnName, Idx, "rt_tail_guard")
                        end
                    end
                end
            end
        end
    end.

%% Check a direct call or tail branch to a runtime routine or closure/environment sink (A7 + staged-array + pointer args).
% -spec xav_a64_sink_err(any(), list(), xai_str_set(), list(), string(), integer()) -> string().
xav_a64_sink_err(Tgt, St, FnEntries, Ctx, FnName, Idx) ->
    Consts = al_at(St, 13),
    case (not is_list(Tgt)) of
        true -> "";
        false -> case (al_truthy(xav_a64_env_fn_p(Tgt, FnEntries)) andalso
            (not ((Tgt =:= FnName) andalso al_truthy(xav_a64_env_en_p(St))))) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": function " ++ Tgt ++ " reads x9 as its closure environment but is entered " ++ xav_a64_env_entry_why(St, (Tgt =:= FnName)));
            false -> case ((Tgt =:= "rt_tail_guard") andalso
                (al_map_get_or(Consts, 10, 0) =:= xav_a64_env_entry_mark()) andalso
                al_truthy(xav_a64_env_x9_ok_p(St))) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": rt_tail_guard target x10 is the entry of another function that reads x9 as its closure" ++ " environment, entered directly, not through the code word of its own closure");
                false -> case (xav_a64_clo_disp_kind(Tgt) > 0) of
                    true -> case (not al_truthy(xav_a64_clo_elig_ok_p(xav_a64_clo_disp_kind(Tgt), St))) of
                        true ->
                            (FnName ++ "@" ++ al_str(Idx) ++ ": closure dispatcher " ++ Tgt ++ " called with an unverified closure value in " ++ case (xav_a64_clo_disp_kind(Tgt) =:= 1) of
    true -> "x0";
    false -> "argv[0]"
end);
                        false -> xav_a64_rt_arg_err(Tgt, St, Ctx, FnName, Idx)
                    end;
                    false -> case (Tgt =:= "rt_alloc_clo") of
                        true -> Ae = xav_a64_rt_arg_err(Tgt, St, Ctx, FnName, Idx),
                        case (not (Ae =:= "")) of
                            true -> Ae;
                            false -> case (maps:is_key(0, Consts) andalso
                                ((maps:get(0, Consts, nil) =:= xav_a64_fn_entry_mark()) orelse
                                    (maps:get(0, Consts, nil) =:= xav_a64_env_entry_mark()) orelse
                                    (maps:get(0, Consts, nil) =:= xav_a64_self_entry_mark()))) of
                                true -> "";
                                false -> (FnName ++ "@" ++ al_str(Idx) ++ ": rt_alloc_clo code pointer x0 is not a verified function entry")
                            end
                        end;
                        false -> case ((Tgt =:= "rt_tail_guard") andalso
                            (not ((al_at(St, 12) band xav_bit(10)) =:= 0)) andalso
                            (not ((al_at(St, 11) band xav_bit(9)) =:= 0)) andalso
                            (not al_truthy(xav_a64_env_wr_p(St, 10)))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": rt_tail_guard through x10 with the code word of a guarded closure other than the" ++ " closure environment x9 (mixed closure code word and environment)");
                            false -> case (Tgt =:= "rt_tail_guard") of
                                true -> M10 = al_map_get_or(Consts, 10, 0),
                                case (((not ((al_at(St, 12) band xav_bit(10)) =:= 0)) andalso
                                        (not ((al_at(St, 11) band xav_bit(9)) =:= 0)) andalso
                                        al_truthy(xav_a64_env_wr_p(St, 10))) orelse
                                    (M10 =:= xav_a64_fn_entry_mark()) orelse
                                    ((M10 =:= xav_a64_self_entry_mark()) andalso al_truthy(xav_a64_env_en_p(St))) orelse
                                    ((M10 =:= xav_a64_disp_mark(1)) andalso al_truthy(xav_a64_clo_disp_ok_p(1, St))) orelse
                                    ((M10 =:= xav_a64_disp_mark(2)) andalso al_truthy(xav_a64_clo_disp_ok_p(2, St)))) of
                                    true -> xav_a64_tg_arg_err(St, Ctx, M10, FnName, Idx);
                                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": rt_tail_guard target x10 is not a verified closure code word or function entry")
                                end;
                                false -> xav_a64_rt_arg_err(Tgt, St, Ctx, FnName, Idx)
                            end
                        end
                    end
                end
            end
        end
    end.

%% True when `ins` is a whole-word GPR store (`str-x`, `stur-x`, `stp-off`) whose stored reg(s) hit `cd-m` and target
%% an own aligned stack word inside `[sp, lim)`.
% -spec xav_a64_cd_own_spill_p(list(), list()) -> boolean().
xav_a64_cd_own_spill_p(Ins, St) ->
    Op = al_car(Ins),
    case ((Op =:= 'str-x') orelse (Op =:= 'stur-x') orelse (Op =:= 'stp-off')) of
        true ->
            case al_truthy(begin
                Cd = al_at(St, 33),
                R1 = xav_i1(Ins),
                (((R1 >= 0) andalso (R1 < 31) andalso (not ((Cd band xav_bit(R1)) =:= 0))) orelse
                    ((Op =:= 'stp-off') andalso
                        (xav_i2(Ins) >= 0) andalso
                        (xav_i2(Ins) < 31) andalso
                        (not ((Cd band xav_bit(xav_i2(Ins))) =:= 0))))
            end) of
                true ->
                    begin
                        {values, IsSt, Sb, Lo, Hi} = xav_a64_store_span(Ins),
                        case al_truthy(IsSt) of
                            true ->
                                case al_truthy(fixnump(Sb)) of
                                    true ->
                                        begin
                                            {values, IsStk, Boff} = xav_a64_stk_base_off(Sb, St),
                                            Elo = al_wrap((Boff + Lo)),
                                            Ehi = al_wrap((Boff + Hi)),
                                            Lim = case (al_truthy(al_at(St, 1)) orelse al_truthy(al_at(St, 2))) of
                                                true -> al_at(St, 3);
                                                false -> 0
                                            end,
                                            case al_truthy(IsStk) of
                                                true ->
                                                    (((Elo band 7) =:= 0) andalso (Elo >= al_at(St, 0)) andalso (Ehi =< Lim));
                                                false -> nil
                                            end
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Mark the own-stack words of a `cd`-dead whole-word GPR store with `eslots` bit 8 and set sticky bit 31 in `cd-m`.
% local
% -spec xav_a64_mark_cd_own(list(), list(), list()) -> list().
xav_a64_mark_cd_own(Ins, St, Nst) ->
    {values, _S, Sb, Lo, _Hi} = xav_a64_store_span(Ins),
    {values, _K, Boff} = xav_a64_stk_base_off(Sb, St),
    Cd = al_at(St, 33),
    W0 = al_wrap((Boff + Lo)),
    Es0 = al_at(Nst, 23),
    R1 = xav_i1(Ins),
    Es1 = case ((R1 < 31) andalso (not ((Cd band xav_bit(R1)) =:= 0))) of
        true -> al_put(Es0, W0, (al_map_get_or(Es0, W0, 0) bor 8));
        false -> Es0
    end,
    Es2 = case ((al_car(Ins) =:= 'stp-off') andalso
        (xav_i2(Ins) < 31) andalso
        (not ((Cd band xav_bit(xav_i2(Ins))) =:= 0))) of
        true -> al_put(Es1, al_wrap((W0 + 8)), (al_map_get_or(Es1, al_wrap((W0 + 8)), 0) bor 8));
        false -> Es1
    end,
    case (Es2 =:= Es0) of
        true -> Nst;
        false -> al_put(al_put(Nst, 23, Es2), 33, (al_at(Nst, 33) bor 2147483648))
    end.

%% Check whether a memory store attempts to leak a tracked TC/frame/stack/catch pointer or call-clobbered dead register
%% into unchecked memory (dead scratch or `cd`-dead registers may only be spilled whole to an own aligned stack word).
% -spec xav_a64_check_ptr_escape(list(), list(), integer(), integer(), string(), integer()) -> string().
xav_a64_check_ptr_escape(Ins, St, Base, Lo, FnName, Idx) ->
    Op = al_car(Ins),
    Vrm = case Op of
        AlCase_1 when AlCase_1 =:= 'casal-x'; AlCase_1 =:= 'casal-w'; AlCase_1 =:= 'casal-h'; AlCase_1 =:= 'casal-b' -> xav_a64_reg_bit(xav_i2(Ins), nil);
        _ -> xav_a64_gpr_val_read_mask(Ins)
    end,
    Pm = xav_a64_all_ptr_mask(St),
    Esc = (Vrm band Pm),
    CdEsc = (Vrm band al_at(St, 33)),
    case ((Esc =:= 0) andalso (CdEsc =:= 0)) of
        true -> "";
        false -> case ((Esc =:= 0) andalso
            (al_truthy(xav_a64_cd_stp_pre_p(Ins)) orelse al_truthy(xav_a64_cd_own_spill_p(Ins, St)))) of
            true -> "";
            false -> case (Esc =:= 0) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden store of call-clobbered dead register to memory");
                false -> TcPtrs = al_at(St, 14),
                CrecM = al_at(St, 19),
                IsTc = ((Base =:= 28) orelse maps:is_key(Base, TcPtrs)),
                TcOff = case al_truthy(IsTc) of
                    true ->
                        al_wrap((case (Base =:= 28) of
    true -> 0;
    false -> maps:get(Base, TcPtrs, nil)
end + Lo));
                    false -> -1
                end,
                IsCrec = case ((Base < 31) andalso (not ((CrecM band xav_bit(Base)) =:= 0))) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case al_truthy(IsTc) of true -> ((TcOff >= 8704) andalso (TcOff =< 8728)); false -> nil end
                end,
                case ((al_car(Ins) =:= 'stp-pre') andalso (Ins =:= ['stp-pre', 29, 30, 31, -2])) of
                    true -> "";
                    false -> case ((al_car(Ins) =:= 'stp-pre') andalso
                        (Ins =:= ['stp-pre', 9, 30, 31, -2]) andalso
                        (not ((al_at(St, 20) band 2) =:= 0))) of
                        true -> "";
                        false -> case ((Op =:= 'str-x') andalso
                            al_truthy(IsTc) andalso
                            (TcOff =:= 224) andalso
                            (maps:is_key(xav_i1(Ins), al_at(St, 15)) orelse
                                (xav_i1(Ins) =:= 29) orelse
                                al_truthy(xav_a64_unk_ptr_reg_p(xav_i1(Ins), St)))) of
                            true -> "";
                            false -> case ((Op =:= 'str-x') andalso
                                al_truthy(IsTc) andalso
                                (TcOff =:= 208) andalso
                                ((not (((CrecM bor al_at(St, 17)) band xav_bit(xav_i1(Ins))) =:= 0)) orelse
                                    (maps:is_key(xav_i1(Ins), TcPtrs) andalso (maps:get(xav_i1(Ins), TcPtrs, nil) =:= 8704)))) of
                                true -> "";
                                false -> case ((Op =:= 'str-x') andalso
                                    al_truthy(IsCrec) andalso
                                    (((Lo =:= 0) andalso (not ((al_at(St, 17) band xav_bit(xav_i1(Ins))) =:= 0))) orelse
                                        ((Lo =:= 8) andalso (xav_i1(Ins) =:= 29)) orelse
                                        ((Lo =:= 16) andalso maps:is_key(xav_i1(Ins), al_at(St, 15))))) of
                                    true -> "";
                                    false -> case al_truthy(xav_a64_dead_spill_p(Ins, St)) of
                                        true -> "";
                                        false -> case ((Op =:= 'stp-off') andalso
                                            al_truthy(IsCrec) andalso
                                            (((Lo =:= 0) andalso
                                                    (xav_i2(Ins) =:= 29) andalso
                                                    (not ((al_at(St, 17) band xav_bit(xav_i1(Ins))) =:= 0))) orelse
                                                ((Lo =:= 16) andalso
                                                    maps:is_key(xav_i1(Ins), al_at(St, 15)) andalso
                                                    maps:is_key(xav_i2(Ins), al_at(St, 13)) andalso
                                                    (maps:get(xav_i2(Ins), al_at(St, 13), nil) =:= xav_a64_code_lbl_mark())))) of
                                            true -> "";
                                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden store escaping TC/frame/stack pointer to memory")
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

%% True when `ins` is an own-stack `stp-pre r1 r2 31 -2` saving `x0..x15` (`rt_arena_unwind_to` or LL/SC atomic scratch
%% save/restore): `esc == 0` blocks tracked pointers and `xav-a64-mark-cd-stp` taints the pushed stack words with bit 8.
% -spec xav_a64_cd_stp_pre_p(list()) -> boolean().
xav_a64_cd_stp_pre_p(Ins) ->
    case (al_car(Ins) =:= 'stp-pre') of
        true ->
            case (xav_i3(Ins) =:= 31) of
                true ->
                    case (xav_i4(Ins) =:= -2) of
                        true ->
                            case al_truthy(fixnump(xav_i1(Ins))) of
                                true ->
                                    case al_truthy(fixnump(xav_i2(Ins))) of
                                        true ->
                                            ((xav_i1(Ins) >= 0) andalso
                                                (xav_i1(Ins) < 16) andalso
                                                (xav_i2(Ins) >= 0) andalso
                                                (xav_i2(Ins) < 16));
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

%% Check a store through `sp` (31), `x29` (29), `x28` (28), `stk-ptrs`, `tc-ptrs`, `crec-m`, `unk-m`, `sa-m`, or `cd-m`
%% for below-SP writes, saved FP/LR/caller-frame clobber, private TC writes, non-x28 MV stores, and pointer escape.
% -spec xav_a64_check_store(list(), list(), boolean(), string(), integer(), boolean(), boolean()) -> string().
xav_a64_check_store(Ins, St, StrictP, FnName, Idx, InPat, RawMvP) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= movz; AlCase_1 =:= 'mov-rr'; AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'cmp-i'; AlCase_1 =:= 'cmp-r'; AlCase_1 =:= 'ldur-x'; AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'ldp-off'; AlCase_1 =:= lbl; AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= 'tst-bm'; AlCase_1 =:= 'and-bm'; AlCase_1 =:= cset; AlCase_1 =:= movk; AlCase_1 =:= ubfm; AlCase_1 =:= sbfm -> "";
        _ -> TcPtrs = al_at(St, 14),
        StkPtrs = al_at(St, 15),
        UnkM = al_at(St, 16),
        CrecM = al_at(St, 19),
        Dbase = xav_a64_dyn_store_base(Ins),
        Didx = case (Dbase >= 0) of
            true -> xav_a64_dyn_index(Ins);
            false -> -1
        end,
        SaRaw = al_at(St, 25),
        SaAll = case (SaRaw =:= 0) of
            true -> 0;
            false -> ((SaRaw band 1073741823) bor (SaRaw bsr 30))
        end,
        case ((Didx >= 0) andalso (Didx < 31) andalso (not ((SaAll band xav_bit(Didx)) =:= 0))) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden store through static code/data label address x" ++ al_str(Didx));
            false -> case ((Didx >= 0) andalso (Didx < 31) andalso (not ((al_at(St, 33) band xav_bit(Didx)) =:= 0))) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden store through call-clobbered dead register x" ++ al_str(Didx));
                false -> case ((Didx >= 0) andalso (Didx < 31) andalso al_truthy(xav_a64_frame_ptr_reg_p(Didx, St))) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden indexed store with frame/stack/TC index x" ++ al_str(Didx));
                    false -> case (Dbase >= 0) of
                        true -> case ((Dbase < 31) andalso (not ((SaAll band xav_bit(Dbase)) =:= 0))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden store through static code/data label address x" ++ al_str(Dbase));
                            false -> case ((Dbase < 31) andalso (not ((al_at(St, 33) band xav_bit(Dbase)) =:= 0))) of
                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden store through call-clobbered dead register x" ++ al_str(Dbase));
                                false -> case ((Dbase =:= 31) orelse al_truthy(xav_a64_frame_ptr_reg_p(Dbase, St))) of
                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden indexed/atomic store through frame/stack/TC base x" ++ al_str(Dbase));
                                    false -> xav_a64_check_ptr_escape(Ins, St, Dbase, 0, FnName, Idx)
                                end
                            end
                        end;
                        false -> {values, IsSt, Base, Lo, Hi} = xav_a64_store_span(Ins),
                        case (not al_truthy(IsSt)) of
                            true -> "";
                            false -> case ((Base >= 0) andalso (Base < 31) andalso (not ((SaAll band xav_bit(Base)) =:= 0))) of
                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden store through static code/data label address x" ++ al_str(Base));
                                false -> EEsc = xav_a64_check_ptr_escape(Ins, St, Base, Lo, FnName, Idx),
                                case (not (EEsc =:= "")) of
                                    true -> EEsc;
                                    false -> case ((Op =:= 'stp-pre') andalso (Ins =:= ['stp-pre', 29, 30, 31, -2])) of
                                        true -> "";
                                        false -> case ((Op =:= 'stp-pre') andalso (Base =:= 31)) of
                                            true -> Nsp = al_wrap((al_at(St, 0) + Lo)),
                                            Lim = case (al_truthy(al_at(St, 1)) orelse al_truthy(al_at(St, 2))) of
                                                true -> al_at(St, 3);
                                                false -> 0
                                            end,
                                            case ((Lo < 0) andalso ((Nsp band 15) =:= 0) andalso (al_wrap((Nsp + 16)) =< Lim)) of
                                                true -> "";
                                                false -> (FnName ++ "@" ++ al_str(Idx) ++ ": unbalanced or out-of-frame stp-pre on sp")
                                            end;
                                            false -> case ((Base =:= 31) orelse (Base =:= 29) orelse maps:is_key(Base, StkPtrs)) of
                                                true -> case ((Base =:= 29) andalso (not al_truthy(al_at(St, 1)))) of
                                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": store through x29 in unframed function");
                                                    false ->
                                                        {values, Okb, Boff} = xav_a64_stk_base_off(Base, St),
                                                        Elo = al_wrap((Boff + Lo)),
                                                        Ehi = al_wrap((Boff + Hi)),
                                                        Lim_1 = case (al_truthy(al_at(St, 1)) orelse al_truthy(al_at(St, 2))) of
                                                            true -> al_at(St, 3);
                                                            false -> 0
                                                        end,
                                                        case ((Base =:= 31) andalso (not ((al_at(St, 0) band 15) =:= 0))) of
                                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": unaligned stack pointer sp on sp-relative store");
                                                            false -> case (Elo < al_at(St, 0)) of
                                                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": write below stack pointer sp at offset " ++ al_str(Elo));
                                                                false -> case (Ehi > Lim_1) of
                                                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": store overwrites saved x29/x30 or caller frame");
                                                                    false -> ""
                                                                end
                                                            end
                                                        end
                                                end;
                                                false -> case ((Base =:= 28) orelse maps:is_key(Base, TcPtrs)) of
                                                    true -> Boff_1 = case (Base =:= 28) of
                                                        true -> 0;
                                                        false -> maps:get(Base, TcPtrs, nil)
                                                    end,
                                                    Elo_1 = al_wrap((Boff_1 + Lo)),
                                                    Ehi_1 = al_wrap((Boff_1 + Hi)),
                                                    case ((not (Base =:= 28)) andalso (Elo_1 < 232) andalso (Ehi_1 > 216)) of
                                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden MV count/marker store through non-x28 TC copy [x28 + " ++ al_str(Elo_1) ++ "]");
                                                        false -> case (al_truthy(RawMvP) andalso (not (Base =:= 28)) andalso (Elo_1 < 264) andalso (Ehi_1 > 216)) of
                                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": raw-mv function must not write TC mv-count/mv-marker/mv-roots through non-x28 TC copy [x28 + " ++ al_str(Elo_1) ++ "]");
                                                            false -> case ((Elo_1 < 232) andalso (Ehi_1 > 216) andalso (not ((Op =:= 'str-x') orelse (Op =:= 'stur-x')))) of
                                                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden non-qword-GPR store to MV count/marker [x28 + " ++ al_str(Elo_1) ++ "]");
                                                                false -> case (not al_truthy(xav_a64_tc_store_span_ok_p(Elo_1, Ehi_1, StrictP))) of
                                                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden write to private TC slot [x28 + " ++ al_str(Elo_1) ++ "]");
                                                                    false -> case ((Elo_1 < 336) andalso
                                                                        (Ehi_1 > 328) andalso
                                                                        (not al_truthy(xav_a64_fuel_store_ok_p(Ins, St, Elo_1)))) of
                                                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": sandbox fuel [x28 + 328] written with a value that is not the current" ++ " fuel minus a positive immediate");
                                                                        false -> case ((Elo_1 < 8736) andalso
                                                                            (Ehi_1 > 8704) andalso
                                                                            (not al_truthy(xav_a64_crec_store_ok_p(Ins, al_wrap((Elo_1 - 8704)), St)))) of
                                                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": unverified catch record field store at [x28 + " ++ al_str(Elo_1) ++ "]");
                                                                            false -> case ((Elo_1 < 8736) andalso (Ehi_1 > 8704) andalso (not al_truthy(InPat))) of
                                                                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": catch record field store outside the verified catch-enter sequence");
                                                                                false -> case ((Elo_1 < 216) andalso
                                                                                    (Ehi_1 > 208) andalso
                                                                                    ((not (Elo_1 =:= 208)) orelse
                                                                                        (not (Ehi_1 =:= 216)) orelse
                                                                                        (not al_truthy(xav_a64_catch_top_src_ok_p(Ins, St))))) of
                                                                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": catch top [x28 + 208] set to an unverified catch record");
                                                                                    false -> case ((Elo_1 =:= 208) andalso
                                                                                        (not al_truthy(InPat)) andalso
                                                                                        al_truthy(xav_a64_crec_install_src_p(xav_i1(Ins), St))) of
                                                                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": catch record installed outside the verified catch-enter sequence");
                                                                                        false -> ""
                                                                                    end
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end;
                                                    false -> case ((Base < 31) andalso (not ((CrecM band xav_bit(Base)) =:= 0))) of
                                                        true -> case (not al_truthy(xav_a64_crec_store_ok_p(Ins, Lo, St))) of
                                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": unverified catch record field store at offset " ++ al_str(Lo));
                                                            false -> case (not al_truthy(InPat)) of
                                                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": catch record field store outside the verified catch-enter sequence");
                                                                false -> ""
                                                            end
                                                        end;
                                                        false -> case ((Base < 31) andalso
                                                            ((Base =:= 30) orelse
                                                                (not (((UnkM bor (al_at(St, 17) bor al_at(St, 18))) band xav_bit(Base)) =:= 0)))) of
                                                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": store through unknown-offset frame/TC pointer x" ++ al_str(Base));
                                                            false -> case ((Base >= 0) andalso (Base < 31) andalso (not ((al_at(St, 33) band xav_bit(Base)) =:= 0))) of
                                                                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden store through call-clobbered dead register x" ++ al_str(Base));
                                                                false -> ""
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

%% Reject any memory load whose base or index register is call-clobbered-dead (`cd-m`, slot 33) or any FP/SIMD load
%% reading a stack word holding a spilled call-clobbered-dead register (`eslots` bit 8; sticky bit 31 in `cd-m`).
% local
% -spec xav_a64_cd_load_err(list(), list(), string(), integer()) -> string().
xav_a64_cd_load_err(Ins, St, FnName, Idx) ->
    Cd = al_at(St, 33),
    case (Cd =:= 0) of
        true -> "";
        false ->
            Op = al_car(Ins),
            W = xav_a64_load_width(Op),
            case (W =:= 0) of
                true -> "";
                false ->
                    Di = xav_a64_dyn_index(Ins),
                    B = case ((Di < 0) andalso
                        ((Op =:= 'ldp-off') orelse
                            (Op =:= 'ldp-post') orelse
                            (Op =:= 'ldp-d-off') orelse
                            (Op =:= 'ldp-q-off'))) of
                        true -> xav_i3(Ins);
                        false -> xav_i2(Ins)
                    end,
                    case ((B >= 0) andalso (B < 31) andalso (not ((Cd band xav_bit(B)) =:= 0))) of
                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": memory load through call-clobbered dead register x" ++ al_str(B));
                        false -> case ((Di >= 0) andalso (Di < 31) andalso (not ((Cd band xav_bit(Di)) =:= 0))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": memory load through call-clobbered dead index register x" ++ al_str(Di));
                            false -> case ((Di < 0) andalso
                                (not ((Cd band 2147483648) =:= 0)) andalso
                                al_truthy(xav_a64_fp_load_op_p(Op))) of
                                true -> {values, IsStk, Boff} = xav_a64_stk_base_off(B, St),
                                Lo = al_wrap((Boff + xav_a64_load_off(Ins))),
                                case (al_truthy(IsStk) andalso
                                    al_truthy(xav_a64_word_bit_overlap_p(al_at(St, 23), Lo, al_wrap((Lo + W)), 8))) of
                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": call-clobbered dead register escapes into an FP/SIMD register");
                                    false -> ""
                                end;
                                false -> ""
                            end
                        end
                    end
            end
    end.

%% Advance the AArch64 call-clobbered-dead GPR mask (state slot 33, `cd-m`, mirroring x86-64 slot 13; bit 31 is a
%% sticky marker that some `eslots` word holds a bit-8 `cd-m` spill): on `bl`/`blr`, EVERY caller-saved `x0..x15` is
%% marked dead unless overwritten by a guaranteed return lane (`x0`, except void `rt_arena_enter`/`rt_arena_unwind_to`,
%% plus AIR-L bound and `ret`-verified `raw-mv` GPR return lanes `rmv-m`), while callee-saved `cd-m` bits and bit 31 survive.
% -spec xav_a64_step_cd(list(), list(), integer(), xai_str_int_map()) -> integer().
xav_a64_step_cd(Ins, St, Wmask, RmvM) ->
    Op = al_car(Ins),
    Cd0 = al_at(St, 33),
    case ((Op =:= bl) orelse (Op =:= blr)) of
        true -> CdHi = ((Cd0 band 2147483648) bor (Cd0 band (262143 bxor 2147483647))),
        Tgt = case (Op =:= bl) of
            true -> xav_i1(Ins);
            false -> nil
        end,
        RetM = case (not is_list(Tgt)) of
            true -> 1;
            false -> case ((Tgt =:= "rt_arena_enter") orelse (Tgt =:= "rt_arena_unwind_to")) of
                true -> 0;
                false -> case maps:is_key(Tgt, RmvM) of
                    true -> maps:get(Tgt, RmvM, nil);
                    false -> 1
                end
            end
        end,
        CdLo = (65535 band (RetM bxor 65535)),
        (CdHi bor CdLo);
        false -> case (Cd0 =:= 0) of
            true -> 0;
            false -> case ((Wmask band 2147483647) =:= 0) of
                true -> Cd0;
                false -> SpBit = (Cd0 band 2147483648),
                CdGpr = (Cd0 band 2147483647),
                CdKeep = (SpBit bor (CdGpr band (Wmask bxor 2147483647))),
                case (SpBit =:= 0) of
                    true -> case Op of
                        AlCase_1 when AlCase_1 =:= movz; AlCase_1 =:= movn; AlCase_1 =:= 'adr-lbl'; AlCase_1 =:= 'adr-lbl-add'; AlCase_1 =:= 'adr-ldr-x'; AlCase_1 =:= cset; AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'ldur-x'; AlCase_1 =:= 'ldp-off'; AlCase_1 =:= 'ldp-post'; AlCase_1 =:= 'ldr-w'; AlCase_1 =:= 'ldur-w'; AlCase_1 =:= 'ldrsw-x'; AlCase_1 =:= 'ldursw-x'; AlCase_1 =:= 'ldr-h'; AlCase_1 =:= 'ldur-h'; AlCase_1 =:= 'ldrsh-x'; AlCase_1 =:= 'ldursh-x'; AlCase_1 =:= 'ldr-b'; AlCase_1 =:= 'ldur-b'; AlCase_1 =:= 'ldrsb-x'; AlCase_1 =:= 'ldursb-x'; AlCase_1 =:= 'fmov-xd'; AlCase_1 =:= 'fmov-xs'; AlCase_1 =:= 'fcvtzs-xd'; AlCase_1 =:= 'v-umov-b'; AlCase_1 =:= 'v-umov-h'; AlCase_1 =:= 'v-umov-s'; AlCase_1 =:= 'v-umov-d' -> CdKeep;
                        AlCase_2 when AlCase_2 =:= 'mov-rr'; AlCase_2 =:= 'add-i'; AlCase_2 =:= 'sub-i'; AlCase_2 =:= 'add-i12'; AlCase_2 =:= 'sub-i12'; AlCase_2 =:= 'adds-i'; AlCase_2 =:= 'subs-i'; AlCase_2 =:= 'and-bm'; AlCase_2 =:= 'orr-bm'; AlCase_2 =:= 'eor-bm'; AlCase_2 =:= ubfm; AlCase_2 =:= sbfm; AlCase_2 =:= 'neg-r'; AlCase_2 =:= 'mvn-r' -> S = xav_i2(Ins),
                        case ((S >= 0) andalso (S < 31) andalso (not ((CdGpr band xav_bit(S)) =:= 0))) of
                            true -> (CdKeep bor (Wmask band 2147483647));
                            false -> CdKeep
                        end;
                        movk -> S_1 = xav_i1(Ins),
                        case ((S_1 >= 0) andalso (S_1 < 31) andalso (not ((CdGpr band xav_bit(S_1)) =:= 0))) of
                            true -> (CdKeep bor (Wmask band 2147483647));
                            false -> CdKeep
                        end;
                        AlCase_3 when AlCase_3 =:= 'add-r'; AlCase_3 =:= 'sub-r'; AlCase_3 =:= 'orr-r'; AlCase_3 =:= 'eor-r'; AlCase_3 =:= 'and-r'; AlCase_3 =:= csel; AlCase_3 =:= mul -> S1 = xav_i2(Ins),
                        S2 = xav_i3(Ins),
                        case (((Op =:= 'eor-r') orelse (Op =:= 'sub-r')) andalso (S1 =:= S2)) of
                            true -> CdKeep;
                            false -> case (((S1 >= 0) andalso (S1 < 31) andalso (not ((CdGpr band xav_bit(S1)) =:= 0))) orelse
                                ((S2 >= 0) andalso (S2 < 31) andalso (not ((CdGpr band xav_bit(S2)) =:= 0)))) of
                                true -> (CdKeep bor (Wmask band 2147483647));
                                false -> CdKeep
                            end
                        end;
                        _ -> case (not ((xav_a64_gpr_val_read_mask(Ins) band CdGpr) =:= 0)) of
                            true -> (CdKeep bor (Wmask band 2147483647));
                            false -> CdKeep
                        end
                    end;
                    false -> case ((Op =:= 'ldp-post') orelse (Op =:= 'ldp-off')) of
                        true -> {values, IsStk, Boff} = xav_a64_stk_base_off(xav_i3(Ins), St),
                        case (not al_truthy(IsStk)) of
                            true -> CdKeep;
                            false ->
                                Es = al_at(St, 23),
                                Lo = al_wrap((Boff + case (Op =:= 'ldp-off') of
    true -> al_wrap((8 * xav_i4(Ins)));
    false -> 0
end)),
                                R1 = xav_i1(Ins),
                                R2 = xav_i2(Ins),
                                B1 = case ((R1 >= 0) andalso
                                    (R1 < 31) andalso
                                    al_truthy(xav_a64_word_bit_overlap_p(Es, Lo, al_wrap((Lo + 8)), 8))) of
                                    true -> xav_bit(R1);
                                    false -> 0
                                end,
                                B2 = case ((R2 >= 0) andalso
                                    (R2 < 31) andalso
                                    al_truthy(xav_a64_word_bit_overlap_p(Es, al_wrap((Lo + 8)), al_wrap((Lo + 16)), 8))) of
                                    true -> xav_bit(R2);
                                    false -> 0
                                end,
                                (CdKeep bor (B1 bor B2))
                        end;
                        false -> case ((xav_a64_load_width(Op) > 0) andalso (xav_a64_dyn_index(Ins) < 0)) of
                            true -> {values, IsStk_1, Boff_1} = xav_a64_stk_base_off(xav_i2(Ins), St),
                            Lo_1 = al_wrap((Boff_1 + xav_a64_load_off(Ins))),
                            case (al_truthy(IsStk_1) andalso
                                al_truthy(xav_a64_word_bit_overlap_p(al_at(St, 23), Lo_1, al_wrap((Lo_1 + xav_a64_load_width(Op))), 8))) of
                                true -> (CdKeep bor (Wmask band 2147483647));
                                false -> CdKeep
                            end;
                            false -> case (CdGpr =:= 0) of
                                true -> SpBit;
                                false -> case (((Op =:= 'eor-r') orelse (Op =:= 'sub-r')) andalso (xav_i2(Ins) =:= xav_i3(Ins))) of
                                    true -> CdKeep;
                                    false -> case (not ((xav_a64_gpr_val_read_mask(Ins) band CdGpr) =:= 0)) of
                                        true -> (CdKeep bor (Wmask band 2147483647));
                                        false -> CdKeep
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Per-instruction policy of the AArch64 step: single opcode dispatch covering D4a privileged ops under `--strict-unpriv`,
%% unwritten stack reads, call-clobbered dead load bases/FP spills, FP/SIMD frame-link/TC loads, `rt_unwind_return`
%% delivery, and `xav-a64-check-inst-policy`. "" or why.
% -spec xav_a64_inst_policy_err(list(), list(), xai_str_set(), xai_str_set(), boolean(), string(), integer(), integer(), list()) -> string().
xav_a64_inst_policy_err(Ins, St, FnEntries, LocalLbls, StrictP, FnName, Idx, T2InB, Ctx) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= movz; AlCase_1 =:= 'mov-rr'; AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'cmp-i'; AlCase_1 =:= 'cmp-r'; AlCase_1 =:= lbl; AlCase_1 =:= 'stp-off'; AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'str-x'; AlCase_1 =:= 'stp-pre'; AlCase_1 =:= 'tst-bm'; AlCase_1 =:= 'and-bm'; AlCase_1 =:= cset; AlCase_1 =:= movk; AlCase_1 =:= ubfm; AlCase_1 =:= sbfm; AlCase_1 =:= 'add-r'; AlCase_1 =:= 'sub-r'; AlCase_1 =:= 'orr-r'; AlCase_1 =:= 'eor-r'; AlCase_1 =:= 'and-r'; AlCase_1 =:= mul; AlCase_1 =:= csel; AlCase_1 =:= 'add-i12'; AlCase_1 =:= 'sub-i12'; AlCase_1 =:= 'adds-i'; AlCase_1 =:= 'subs-i'; AlCase_1 =:= movn; AlCase_1 =:= 'neg-r'; AlCase_1 =:= 'mvn-r'; AlCase_1 =:= 'orr-bm'; AlCase_1 =:= 'eor-bm'; AlCase_1 =:= 'bic-r' -> "";
        AlCase_2 when AlCase_2 =:= bl; AlCase_2 =:= blr; AlCase_2 =:= 'adr-lbl'; AlCase_2 =:= 'adr-lbl-add'; AlCase_2 =:= 'adr-ldr-x'; AlCase_2 =:= 'adr-str-x'; AlCase_2 =:= 'fmov-dx'; AlCase_2 =:= 'fmov-sx'; AlCase_2 =:= 'scvtf-dx'; AlCase_2 =:= 'v-dup-gpr' -> case ((Op =:= bl) andalso (not (xav_a64_unwind_deliver_err(xav_i1(Ins), St) =:= ""))) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ xav_a64_unwind_deliver_err(xav_i1(Ins), St));
            false -> xav_a64_check_inst_policy(Ins, St, FnEntries, LocalLbls, StrictP, FnName, Idx, Ctx)
        end;
        AlCase_3 when AlCase_3 =:= 'ldur-x'; AlCase_3 =:= 'ldr-x'; AlCase_3 =:= 'ldur-w'; AlCase_3 =:= 'ldr-w'; AlCase_3 =:= 'ldursw-x'; AlCase_3 =:= 'ldrsw-x'; AlCase_3 =:= 'ldur-h'; AlCase_3 =:= 'ldr-h'; AlCase_3 =:= 'ldursh-x'; AlCase_3 =:= 'ldrsh-x'; AlCase_3 =:= 'ldur-b'; AlCase_3 =:= 'ldr-b'; AlCase_3 =:= 'ldursb-x'; AlCase_3 =:= 'ldrsb-x'; AlCase_3 =:= 'ldar-x'; AlCase_3 =:= 'ldar-w'; AlCase_3 =:= 'ldar-h'; AlCase_3 =:= 'ldar-b'; AlCase_3 =:= 'ldaxr-x'; AlCase_3 =:= 'ldaxr-w'; AlCase_3 =:= 'ldaxr-h'; AlCase_3 =:= 'ldaxr-b' -> Ue = case al_null(al_at(St, 32)) of
            true -> "";
            false -> xav_a64_unwritten_read_err(Ins, St, FnName, Idx)
        end,
        B = xav_i2(Ins),
        case (not (Ue =:= "")) of
            true -> Ue;
            false -> case ((B >= 0) andalso (B < 31) andalso (not ((al_at(St, 33) band xav_bit(B)) =:= 0))) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": memory load through call-clobbered dead register x" ++ al_str(B));
                false -> ""
            end
        end;
        AlCase_4 when AlCase_4 =:= 'ldp-off'; AlCase_4 =:= 'ldp-post' -> Ue_1 = case al_null(al_at(St, 32)) of
            true -> "";
            false -> xav_a64_unwritten_read_err(Ins, St, FnName, Idx)
        end,
        B_1 = xav_i3(Ins),
        case (not (Ue_1 =:= "")) of
            true -> Ue_1;
            false -> case ((B_1 >= 0) andalso (B_1 < 31) andalso (not ((al_at(St, 33) band xav_bit(B_1)) =:= 0))) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": memory load through call-clobbered dead register x" ++ al_str(B_1));
                false -> ""
            end
        end;
        AlCase_5 when AlCase_5 =:= 'ldr-rx'; AlCase_5 =:= 'ldr-rw'; AlCase_5 =:= 'ldrsw-rx'; AlCase_5 =:= 'ldr-rh'; AlCase_5 =:= 'ldrsh-rx'; AlCase_5 =:= 'ldr-rb'; AlCase_5 =:= 'ldrsb-rx' -> case (al_at(St, 33) =:= 0) of
            true -> "";
            false -> xav_a64_cd_load_err(Ins, St, FnName, Idx)
        end;
        AlCase_6 when AlCase_6 =:= 'ldr-d'; AlCase_6 =:= 'ldur-d'; AlCase_6 =:= 'ldr-s'; AlCase_6 =:= 'ldur-s'; AlCase_6 =:= 'ldr-q'; AlCase_6 =:= 'ldur-q'; AlCase_6 =:= 'ldr-rd'; AlCase_6 =:= 'ldr-rs'; AlCase_6 =:= 'ldr-rq'; AlCase_6 =:= 'ldp-d-off'; AlCase_6 =:= 'ldp-q-off' -> Ue_2 = case al_null(al_at(St, 32)) of
            true -> "";
            false -> xav_a64_unwritten_read_err(Ins, St, FnName, Idx)
        end,
        Ce = case (al_at(St, 33) =:= 0) of
            true -> "";
            false -> xav_a64_cd_load_err(Ins, St, FnName, Idx)
        end,
        K = xav_a64_link_load_kind(Ins, St, T2InB),
        case (not (Ue_2 =:= "")) of
            true -> Ue_2;
            false -> case (K =:= 1) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": saved frame link escapes into an FP/SIMD register");
                false -> case (K =:= 2) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": private thread-context word escapes into an FP/SIMD register");
                    false -> case (not (Ce =:= "")) of
                        true -> Ce;
                        false -> ""
                    end
                end
            end
        end;
        AlCase_7 when AlCase_7 =:= 'mrs-sysreg'; AlCase_7 =:= 'msr-sysreg'; AlCase_7 =:= hvc; AlCase_7 =:= smc; AlCase_7 =:= wfi; AlCase_7 =:= 'dc-cvac'; AlCase_7 =:= 'dc-civac'; AlCase_7 =:= 'dc-ivac'; AlCase_7 =:= 'ic-ivau'; AlCase_7 =:= 'tlbi-aside1is'; AlCase_7 =:= 'tlbi-vae1is'; AlCase_7 =:= 'msr-daifset'; AlCase_7 =:= 'msr-daifclr' -> AllowPriv = ((al_len(Ctx) > 11) andalso (not al_null(al_at(Ctx, 11)))),
        case (al_truthy(StrictP) andalso
            ((not al_truthy(AllowPriv)) orelse (not al_truthy(xav_a64_fs_priv_op_p(Op))))) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden privileged/system instruction under --strict-unpriv: " ++ al_str(Op));
            false -> case ((Op =:= 'dc-ivac') andalso al_truthy(xav_a64_frame_addr_reg_p(xav_i1(Ins), St))) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden dc-ivac from frame/stack/TC/unknown pointer x" ++ al_str(xav_i1(Ins)));
                false -> case (((Op =:= 'msr-sysreg') orelse
                        (Op =:= 'tlbi-aside1is') orelse
                        (Op =:= 'tlbi-vae1is') orelse
                        (Op =:= 'dc-cvac') orelse
                        (Op =:= 'dc-civac') orelse
                        (Op =:= 'ic-ivau')) andalso
                    (al_truthy(xav_a64_tc_reg_p(xav_i1(Ins), St)) orelse
                        al_truthy(xav_a64_unk_ptr_reg_p(xav_i1(Ins), St)))) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden " ++ al_str(Op) ++ " from TC/unknown pointer x" ++ al_str(xav_i1(Ins)));
                    false -> ""
                end
            end
        end;
        _ -> ""
    end.

%% Result and multi-value publication check at a function exit `what` (`ret-m` is the function's verified GPR return lane
%% mask, 1 for single-value or `(1 << K) - 1` for bound AIR-L `raw-mv`): non-`ret` exits reject any active MV publication;
%% `ret` rejects `mv-bad-pub` and checks every returned lane (`x0`, published MV lanes, forwarded overwritten lanes
%% `fwd-chk`, and `raw-mv` lanes) holds neither a tracked pointer nor a call-clobbered dead register (`cd-m`).
% -spec xav_a64_exit_ptr_err(list(), string(), integer()) -> string().
xav_a64_exit_ptr_err(St, What, RetM) ->
    case (not (What =:= "ret")) of
        true ->
            case ((al_at(St, 20) band 98336) =:= 0) of
                true -> "";
                false -> (What ++ " after unchecked multi-value marker [x28 + 224] publication")
            end;
        false ->
            Fl = al_at(St, 20),
            BadPub = (((RetM band 255) =< 1) andalso (not ((Fl band 32) =:= 0))),
            PubP = (not ((Fl band 32768) =:= 0)),
            K = case al_truthy(PubP) of
                true -> ((Fl bsr 6) band 15);
                false -> 0
            end,
            PubM = case (not al_truthy(PubP)) of
                true -> 0;
                false -> case ((K >= 1) andalso (K =< 8)) of
                    true -> al_wrap((xav_bit(K) - 1));
                    false -> 255
                end
            end,
            FwdM = case (not ((Fl band 65536) =:= 0)) of
                true -> ((Fl bsr 17) band 255);
                false -> 0
            end,
            MvM = (PubM bor FwdM),
            ChkM = ((1 bor (RetM band 255)) bor MvM),
            Pm = (ChkM band xav_a64_all_ptr_mask(St)),
            Cm = (ChkM band al_at(St, 33)),
            case (not (Pm =:= 0)) of
                true -> (What ++ " returns a frame/stack/TC pointer in x" ++ al_str(xav_first_bit_loop(Pm, 0)));
                false -> case (not (Cm =:= 0)) of
                    true -> (What ++ " returns a call-clobbered dead register in x" ++ al_str(xav_first_bit_loop(Cm, 0)));
                    false -> case al_truthy(BadPub) of
                        true -> "ret returns after unverified multi-value marker [x28 + 224] publication";
                        false -> ""
                    end
                end
            end
    end.

%% Scan one AArch64 function `imap[i..n)` (`l2b` its local labels) for direct MV-marker publication (`str-x`/`stur-x` of
%% non-`xzr` to `[x28 + 224]`, non-jtbl non-catch-tail `br`, or tail branch to an MV dispatcher / unknown external) and
%% collect local tail-call targets `(values direct-pub tail-tgts)`.
% local
% -spec xav_a64_scan_mv_pub(list(), integer(), integer(), xai_str_int_map(), map(), boolean(), list()) -> {boolean(), list()}.
xav_a64_scan_mv_pub(Imap, I, N, L2b, Cfgm, Pub, Ttgts) ->
    case (al_truthy(Pub) orelse (I >= N)) of
        true -> {values, Pub, Ttgts};
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            case Op of
                AlCase_1 when AlCase_1 =:= 'str-x'; AlCase_1 =:= 'stur-x' -> case ((xav_i3(Ins) =:= 224) andalso (not (xav_i1(Ins) =:= 31))) of
                    true -> {values, true, Ttgts};
                    false -> xav_a64_scan_mv_pub(Imap, al_wrap((I + 1)), N, L2b, Cfgm, Pub, Ttgts)
                end;
                AlCase_2 when AlCase_2 =:= 'str-d'; AlCase_2 =:= 'stur-d'; AlCase_2 =:= 'str-s'; AlCase_2 =:= 'stur-s'; AlCase_2 =:= 'str-q'; AlCase_2 =:= 'stur-q'; AlCase_2 =:= 'stp-off'; AlCase_2 =:= 'stp-d-off'; AlCase_2 =:= 'stp-q-off'; AlCase_2 =:= 'str-w'; AlCase_2 =:= 'stur-w'; AlCase_2 =:= 'str-h'; AlCase_2 =:= 'stur-h'; AlCase_2 =:= 'str-b'; AlCase_2 =:= 'stur-b' -> {values, IsSt, B, Lo, Hi} = xav_a64_store_span(Ins),
                case (al_truthy(IsSt) andalso (B =:= 28) andalso (Lo < 232) andalso (Hi > 224)) of
                    true -> {values, true, Ttgts};
                    false -> xav_a64_scan_mv_pub(Imap, al_wrap((I + 1)), N, L2b, Cfgm, Pub, Ttgts)
                end;
                AlCase_3 when AlCase_3 =:= b; AlCase_3 =:= bcond; AlCase_3 =:= cbz; AlCase_3 =:= cbnz; AlCase_3 =:= tbz; AlCase_3 =:= tbnz -> Tgt = case Op of
                    b -> xav_i1(Ins);
                    AlCase_4 when AlCase_4 =:= tbz; AlCase_4 =:= tbnz -> xav_i3(Ins);
                    _ -> xav_i2(Ins)
                end,
                case (is_list(Tgt) andalso
                    (not maps:is_key(xav_lbl_key(Tgt), L2b)) andalso
                    (not al_truthy(xav_a64_trap_lbl_p(Tgt)))) of
                    true ->
                        Tg = case (Tgt =:= "rt_tail_guard") of
                            true -> xav_a64_blk_reg_src(Imap, al_wrap((I - 1)), 10, 256, true);
                            false -> Tgt
                        end,
                        case ((not is_list(Tg)) orelse
                            (Tg =:= "rt_call_clo") orelse
                            (Tg =:= "rt_b_funcall") orelse
                            (Tg =:= "rt_b_apply") orelse
                            (Tg =:= "rt_tail_guard")) of
                            true -> {values, true, Ttgts};
                            false -> case al_truthy(xav_str_starts_with_p(Tg, "rt_")) of
                                true -> xav_a64_scan_mv_pub(Imap, al_wrap((I + 1)), N, L2b, Cfgm, Pub, Ttgts);
                                false -> case (not maps:is_key(Tg, Cfgm)) of
                                    true -> {values, true, Ttgts};
                                    false -> xav_a64_scan_mv_pub(Imap, al_wrap((I + 1)), N, L2b, Cfgm, Pub, al_cons(Tg, Ttgts))
                                end
                            end
                        end;
                    false -> xav_a64_scan_mv_pub(Imap, al_wrap((I + 1)), N, L2b, Cfgm, Pub, Ttgts)
                end;
                br -> case (al_truthy(xav_a64_match_jtbl_br_p(Imap, I, xav_i1(Ins))) orelse
                    (xav_a64_catch_unwind_len(
                        Imap,
                        case (I > 5) of
                            true -> al_wrap((I - 5));
                            false -> 0
                        end,
                        al_wrap((I + 1))
                    ) > 0)) of
                    true -> xav_a64_scan_mv_pub(Imap, al_wrap((I + 1)), N, L2b, Cfgm, Pub, Ttgts);
                    false -> {values, true, Ttgts}
                end;
                _ -> xav_a64_scan_mv_pub(Imap, al_wrap((I + 1)), N, L2b, Cfgm, Pub, Ttgts)
            end
    end.

%% Collect initial `(values pub-set tail-edges)` across `cfgs` for module-wide O(1) MV-publication lookup.
% local
% -spec xav_a64_mv_pub_init(list(), map(), xai_str_set(), list()) -> {xai_str_set(), list()}.
xav_a64_mv_pub_init(Cfgs, Cfgm, Pubs, Edges) ->
    case (Cfgs =:= nil orelse Cfgs =:= []) of
        true -> {values, Pubs, Edges};
        false ->
            C = al_car(Cfgs),
            Nm = al_car(C),
            Cfg = al_cdr(C),
            case (not (is_list(Cfg) andalso Cfg =/= [])) of
                true -> xav_a64_mv_pub_init(al_cdr(Cfgs), Cfgm, al_put(Pubs, Nm, true), Edges);
                false ->
                    {values, Pub, Tt} = xav_a64_scan_mv_pub(al_nth(0, Cfg), 0, al_len(al_nth(0, Cfg)), al_nth(3, Cfg), Cfgm, nil, nil),
                    xav_a64_mv_pub_init(
                        al_cdr(Cfgs),
                        Cfgm,
                        case al_truthy(Pub) of
                            true -> al_put(Pubs, Nm, true);
                            false -> Pubs
                        end,
                        case (al_truthy(Pub) orelse (Tt =:= nil orelse Tt =:= [])) of
                            true -> Edges;
                            false -> al_cons(al_cons(Nm, Tt), Edges)
                        end
                    )
            end
    end.

%% True when any target in `ts` is already in `pubs`.
% local
% -spec xav_a64_any_in_set_p(list(), xai_str_set()) -> boolean().
xav_a64_any_in_set_p(Ts, Pubs) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> nil;
        false -> case maps:is_key(al_car(Ts), Pubs) of
            true -> true;
            false -> xav_a64_any_in_set_p(al_cdr(Ts), Pubs)
        end
    end.

%% One propagation pass over tail-call edges `edges` for `xav-a64-build-mv-pub-set`.
% local
% -spec xav_a64_mv_pub_pass(list(), xai_str_set(), list(), boolean()) -> {xai_str_set(), list(), boolean()}.
xav_a64_mv_pub_pass(Edges, Pubs, Rem, Chg) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> {values, Pubs, Rem, Chg};
        false ->
            E = al_car(Edges),
            case al_truthy(xav_a64_any_in_set_p(al_cdr(E), Pubs)) of
                true -> xav_a64_mv_pub_pass(al_cdr(Edges), al_put(Pubs, al_car(E), true), Rem, true);
                false -> xav_a64_mv_pub_pass(al_cdr(Edges), Pubs, al_cons(E, Rem), Chg)
            end
    end.

%% Fixpoint closure of `xav-a64-mv-pub-pass` (bounded by `k` rounds; fails closed by adding remaining edges on exhaustion).
% local
% -spec xav_a64_mv_pub_fix(list(), xai_str_set(), integer()) -> xai_str_set().
xav_a64_mv_pub_fix(Edges, Pubs, K) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> Pubs;
        false -> case (K =< 0) of
            true -> xav_list_fold(fun(Acc, E) -> al_put(Acc, al_car(E), true) end, Pubs, Edges);
            false -> {values, P2, R2, Chg} = xav_a64_mv_pub_pass(Edges, Pubs, nil, nil),
            case al_truthy(Chg) of
                true -> xav_a64_mv_pub_fix(R2, P2, al_wrap((K - 1)));
                false -> P2
            end
        end
    end.

%% Precompute once per module the set of AArch64 functions that may write a non-zero marker to `[x28 + 224]` directly or
%% through a chain of tail calls.
% -spec xav_a64_build_mv_pub_set(list(), map()) -> xai_str_set().
xav_a64_build_mv_pub_set(Cfgs, Cfgm) ->
    {values, Pubs, Edges} = xav_a64_mv_pub_init(Cfgs, Cfgm, #{}, nil),
    xav_a64_mv_pub_fix(Edges, Pubs, al_wrap((2 + xav_list_len(Edges)))).

%% True when function `imap[i..n)` loads the TC multi-value marker `[tc + 224]` (via `ldp-off _ _ _ 27` or
%% `ldr-x`/`ldur-x _ _ 224`), the only way `xav-a64-hdlv-revive-p` can ever revive call-clobbered MV lanes.
% -spec xav_a64_fn_reads_mv_p(list(), integer(), integer()) -> boolean().
xav_a64_fn_reads_mv_p(Imap, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            case ((Op =:= 'ldp-off') andalso (xav_i4(Ins) =:= 27)) of
                true -> true;
                false -> case (((Op =:= 'ldr-x') orelse (Op =:= 'ldur-x')) andalso (xav_i3(Ins) =:= 224)) of
                    true -> true;
                    false -> xav_a64_fn_reads_mv_p(Imap, al_wrap((I + 1)), N)
                end
            end
    end.

%% Helper returning true when `br r` at `imap[i]` is a verified jump-table dispatch (scanning back to block start).
% local
% -spec xav_a64_match_jtbl_br_p(list(), integer(), any()) -> boolean().
xav_a64_match_jtbl_br_p(Imap, I, R) ->
    {values, Jt, _L, _R} = xav_a64_match_jtbl_br(
        Imap,
        case (I > 16) of
            true -> al_wrap((I - 16));
            false -> 0
        end,
        I,
        R
    ),
    Jt.

%% Merge `flags` (slot 20, bits 0..24) at a CFG join: bits 0..4 (`after-rt-alloc`, `x9-ctop`, `x9-spilled`, `ztop`,
%% `mv-clean`) intersect; bits 5 (`mv-bad-pub`), 15 (`mv-pub-chk`), 16 (`mv-fwd`), and 17..24 (`fwd-chk`) union;
%% `mv-cnt` (bits 6..9) keeps max when `mv-pub-chk` holds else exact match; `cfp-reg` (bits 10..14) keeps match else 31.
% -spec xav_a64_flags_merge(integer(), integer(), boolean()) -> integer().
xav_a64_flags_merge(Fa, Fb, SameX9s) ->
    Lo0 = ((Fa band Fb) band 31),
    Lo1 = case al_truthy(SameX9s) of
        true -> Lo0;
        false -> (Lo0 band (4 bxor 31))
    end,
    Bad = ((Fa bor Fb) band 32),
    Pub = ((Fa bor Fb) band 32768),
    Fwd = ((Fa bor Fb) band 33488896),
    Ca = ((Fa bsr 6) band 15),
    Cb = ((Fb bsr 6) band 15),
    Cnt = case (Ca =:= Cb) of
        true -> Ca;
        false -> case (not (Pub =:= 0)) of
            true -> case (Ca > Cb) of
                true -> Ca;
                false -> Cb
            end;
            false -> 0
        end
    end,
    Ra = ((Fa bsr 10) band 31),
    Rb = ((Fb bsr 10) band 31),
    Cr = case (Ra =:= Rb) of
        true -> Ra;
        false -> 31
    end,
    (Lo1 bor (Bad bor (Pub bor (Fwd bor (al_wrap((Cnt bsl 6)) bor al_wrap((Cr bsl 10))))))).

%% True when `tgt` may publish `[x28 + 224] == caller.x29` using precomputed module set `mv-pub` and `cfgm`.
% local
% -spec xav_a64_tgt_may_mv_p(any(), xai_str_set(), any()) -> boolean().
xav_a64_tgt_may_mv_p(Tgt, MvPub, Cfgm) ->
    case (not is_list(Tgt)) of
        true -> true;
        false -> case ((Tgt =:= "rt_call_clo") orelse
            (Tgt =:= "rt_b_funcall") orelse
            (Tgt =:= "rt_b_apply") orelse
            (Tgt =:= "rt_tail_guard")) of
            true -> true;
            false -> case al_truthy(xav_str_starts_with_p(Tgt, "rt_")) of
                true -> nil;
                false -> case maps:is_key(Tgt, MvPub) of
                    true -> true;
                    false -> case ((not (Cfgm =:= nil orelse Cfgm =:= [])) andalso maps:is_key(Tgt, Cfgm)) of
                        true -> nil;
                        false -> true
                    end
                end
            end
        end
    end.

%% Return true for single-value AIR runtime routines whose epilogue is guaranteed to leave `[x28 + 224] == 0`
%% (mirroring `xa-be-a64-peep-rt-sv-p` in the AArch64 backend).
% local
% -spec xav_a64_rt_mv_clr_p(any()) -> boolean().
xav_a64_rt_mv_clr_p(Lbl) ->
    case is_list(Lbl) of
        true ->
            case (al_len(Lbl) >= 6) of
                true ->
                    case (al_at(Lbl, 0) =:= 114) of
                        true ->
                            case (al_at(Lbl, 1) =:= 116) of
                                true ->
                                    case (al_at(Lbl, 2) =:= 95) of
                                        true ->
                                            case al_at(Lbl, 3) of
                                                97 -> ((Lbl =:= "rt_add2") orelse
                                                    (Lbl =:= "rt_add2_fold") orelse
                                                    (Lbl =:= "rt_alloc") orelse
                                                    (Lbl =:= "rt_alloc_slow"));
                                                98 -> ((Lbl =:= "rt_b_vec_ref") orelse
                                                    (Lbl =:= "rt_b_at") orelse
                                                    (Lbl =:= "rt_b_cons") orelse
                                                    (Lbl =:= "rt_b_vec2") orelse
                                                    (Lbl =:= "rt_b_equal") orelse
                                                    (Lbl =:= "rt_b_str_eq") orelse
                                                    (Lbl =:= "rt_b_bytes_skip_ws") orelse
                                                    (Lbl =:= "rt_b_bytes_find_html_special") orelse
                                                    (Lbl =:= "rt_b_bytes_scan_atom") orelse
                                                    (Lbl =:= "rt_b_bytes_find_byte") orelse
                                                    (Lbl =:= "rt_b_map_get") orelse
                                                    (Lbl =:= "rt_b_map_put") orelse
                                                    (Lbl =:= "rt_b_map_get_raw") orelse
                                                    (Lbl =:= "rt_b_map_get_sym_raw") orelse
                                                    (Lbl =:= "rt_b_map_get_id_sub") orelse
                                                    (Lbl =:= "rt_b_map_get_str_sub") orelse
                                                    (Lbl =:= "rt_b_map_has") orelse
                                                    (Lbl =:= "rt_b_map_del") orelse
                                                    (Lbl =:= "rt_b_map_keys") orelse
                                                    (Lbl =:= "rt_b_make_map") orelse
                                                    (Lbl =:= "rt_b_reverse") orelse
                                                    (Lbl =:= "rt_b_substring") orelse
                                                    (Lbl =:= "rt_b_lt") orelse
                                                    (Lbl =:= "rt_b_gt") orelse
                                                    (Lbl =:= "rt_b_le") orelse
                                                    (Lbl =:= "rt_b_ge") orelse
                                                    (Lbl =:= "rt_b_num_eq") orelse
                                                    (Lbl =:= "rt_b_char_code_at") orelse
                                                    (Lbl =:= "rt_b_char_code") orelse
                                                    (Lbl =:= "rt_b_int") orelse
                                                    (Lbl =:= "rt_b_string_ref") orelse
                                                    (Lbl =:= "rt_b_car") orelse
                                                    (Lbl =:= "rt_b_cdr") orelse
                                                    (Lbl =:= "rt_b_bytes_concat") orelse
                                                    (Lbl =:= "rt_b_string_append") orelse
                                                    (Lbl =:= "rt_b_string_downcase") orelse
                                                    (Lbl =:= "rt_b_format_sexp") orelse
                                                    (Lbl =:= "rt_b_str") orelse
                                                    (Lbl =:= "rt_b_sym") orelse
                                                    (Lbl =:= "rt_b_len") orelse
                                                    (Lbl =:= "rt_b_length") orelse
                                                    (Lbl =:= "rt_b_nth") orelse
                                                    (Lbl =:= "rt_b_elt") orelse
                                                    (Lbl =:= "rt_b_member") orelse
                                                    (Lbl =:= "rt_b_append") orelse
                                                    (Lbl =:= "rt_b_assoc") orelse
                                                    (Lbl =:= "rt_b_put"));
                                                99 -> (Lbl =:= "rt_cmp");
                                                100 -> (Lbl =:= "rt_div2");
                                                101 -> (Lbl =:= "rt_equal_bool");
                                                102 -> ((Lbl =:= "rt_fbip_reverse") orelse (Lbl =:= "rt_fbip_map_put"));
                                                109 -> ((Lbl =:= "rt_mul2") orelse (Lbl =:= "rt_mod2") orelse (Lbl =:= "rt_mul2_fold"));
                                                110 -> (Lbl =:= "rt_neg");
                                                115 -> ((Lbl =:= "rt_sub2") orelse
                                                    (Lbl =:= "rt_str_append2") orelse
                                                    (Lbl =:= "rt_sub2_fold") orelse
                                                    (Lbl =:= "rt_str_range_to_sym") orelse
                                                    (Lbl =:= "rt_str_range_to_str"));
                                                116 -> ((Lbl =:= "rt_tail_guard_chk") orelse (Lbl =:= "rt_tail_guard"));
                                                _ -> nil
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

%% Step must-clear `[x28 + 224] == 0` state `clr` over block `imap[i..e)` under candidate must-clear set `sv`:
%% returns `(values ok out-clr dead-p)` where `ok` is nil if a `ret` or non-trap tail branch fails must-clear.
% local
% -spec xav_a64_mv_clr_blk(list(), integer(), integer(), integer(), xai_str_int_map(), xai_str_set(), boolean()) -> {boolean(), boolean(), boolean()}.
xav_a64_mv_clr_blk(Imap, S, I, E, L2b, Sv, Clr) ->
    case (I >= E) of
        true -> {values, true, Clr, nil};
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            case Op of
                ret -> {values, Clr, Clr, true};
                brk -> {values, true, Clr, true};
                bl -> Tgt = xav_i1(Ins),
                case (is_list(Tgt) andalso al_truthy(xav_a64_trap_lbl_p(Tgt))) of
                    true -> {values, true, Clr, true};
                    false -> case (al_truthy(xav_a64_rt_mv_clr_p(Tgt)) orelse (is_list(Tgt) andalso maps:is_key(Tgt, Sv))) of
                        true -> xav_a64_mv_clr_blk(Imap, S, al_wrap((I + 1)), E, L2b, Sv, true);
                        false -> xav_a64_mv_clr_blk(Imap, S, al_wrap((I + 1)), E, L2b, Sv, nil)
                    end
                end;
                blr -> xav_a64_mv_clr_blk(Imap, S, al_wrap((I + 1)), E, L2b, Sv, nil);
                AlCase_1 when AlCase_1 =:= 'str-x'; AlCase_1 =:= 'stur-x' -> case (xav_i3(Ins) =:= 224) of
                    true ->
                        xav_a64_mv_clr_blk(
                            Imap,
                            S,
                            al_wrap((I + 1)),
                            E,
                            L2b,
                            Sv,
                            ((xav_i1(Ins) =:= 31) andalso (xav_i2(Ins) =:= 28))
                        );
                    false -> xav_a64_mv_clr_blk(Imap, S, al_wrap((I + 1)), E, L2b, Sv, Clr)
                end;
                AlCase_2 when AlCase_2 =:= 'str-d'; AlCase_2 =:= 'stur-d'; AlCase_2 =:= 'str-s'; AlCase_2 =:= 'stur-s'; AlCase_2 =:= 'str-q'; AlCase_2 =:= 'stur-q'; AlCase_2 =:= 'stp-off'; AlCase_2 =:= 'stp-d-off'; AlCase_2 =:= 'stp-q-off'; AlCase_2 =:= 'str-w'; AlCase_2 =:= 'stur-w'; AlCase_2 =:= 'str-h'; AlCase_2 =:= 'stur-h'; AlCase_2 =:= 'str-b'; AlCase_2 =:= 'stur-b' -> {values, IsSt, B, Lo, Hi} = xav_a64_store_span(Ins),
                case (al_truthy(IsSt) andalso (B =:= 28) andalso (Lo < 232) andalso (Hi > 224)) of
                    true -> xav_a64_mv_clr_blk(Imap, S, al_wrap((I + 1)), E, L2b, Sv, nil);
                    false -> xav_a64_mv_clr_blk(Imap, S, al_wrap((I + 1)), E, L2b, Sv, Clr)
                end;
                AlCase_3 when AlCase_3 =:= b; AlCase_3 =:= bcond; AlCase_3 =:= cbz; AlCase_3 =:= cbnz; AlCase_3 =:= tbz; AlCase_3 =:= tbnz -> Tgt_1 = case Op of
                    b -> xav_i1(Ins);
                    AlCase_4 when AlCase_4 =:= tbz; AlCase_4 =:= tbnz -> xav_i3(Ins);
                    _ -> xav_i2(Ins)
                end,
                case (is_list(Tgt_1) andalso
                    (not maps:is_key(xav_lbl_key(Tgt_1), L2b)) andalso
                    (not al_truthy(xav_a64_trap_lbl_p(Tgt_1)))) of
                    true ->
                        Tg = case (Tgt_1 =:= "rt_tail_guard") of
                            true -> xav_a64_blk_reg_src(Imap, al_wrap((I - 1)), 10, 256, true);
                            false -> Tgt_1
                        end,
                        case (is_list(Tg) andalso (al_truthy(xav_a64_rt_mv_clr_p(Tg)) orelse maps:is_key(Tg, Sv))) of
                            true -> {values, true, Clr, (Op =:= b)};
                            false -> {values, nil, Clr, true}
                        end;
                    false -> {values, true, Clr, (Op =:= b)}
                end;
                br -> case (al_truthy(xav_a64_match_jtbl_br_p(Imap, I, xav_i1(Ins))) orelse
                    (xav_a64_catch_unwind_len(Imap, S, al_wrap((I + 1))) > 0)) of
                    true -> {values, true, Clr, true};
                    false -> {values, nil, Clr, true}
                end;
                _ -> xav_a64_mv_clr_blk(Imap, S, al_wrap((I + 1)), E, L2b, Sv, Clr)
            end
    end.

%% Propagate must-clear `out` to successor blocks `succs` (intersecting on revisit, seeding address-taken blocks as nil).
% local
% -spec xav_a64_mv_clr_push(list(), boolean(), list(), map(), list()) -> {map(), list()}.
xav_a64_mv_clr_push(Succs, Out, Addr, InM, Wl) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> {values, InM, Wl};
        false ->
            Sb = al_car(Succs),
            V = case al_truthy(xav_amir_has_blk_p(Addr, Sb)) of
                true -> nil;
                false -> Out
            end,
            case (not maps:is_key(Sb, InM)) of
                true -> xav_a64_mv_clr_push(al_cdr(Succs), Out, Addr, al_put(InM, Sb, V), al_cons(Sb, Wl));
                false ->
                    Ov = maps:get(Sb, InM, nil),
                    case (al_truthy(Ov) andalso (not al_truthy(V))) of
                        true -> xav_a64_mv_clr_push(al_cdr(Succs), Out, Addr, al_put(InM, Sb, nil), al_cons(Sb, Wl));
                        false -> xav_a64_mv_clr_push(al_cdr(Succs), Out, Addr, InM, Wl)
                    end
            end
    end.

%% Forward must-clear worklist over one function's CFG `cfg` under candidate set `sv`.
% local
% -spec xav_a64_mv_clr_wl(list(), map(), list(), xai_str_set(), integer()) -> boolean().
xav_a64_mv_clr_wl(Wl, InM, Cfg, Sv, Fuel) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false -> case (Fuel =< 0) of
            true -> nil;
            false -> B = al_car(Wl),
            Imap = al_nth(0, Cfg),
            Bmap = al_nth(1, Cfg),
            Br = al_at(Bmap, B),
            {values, Ok, Out, Dead} = xav_a64_mv_clr_blk(
                Imap,
                al_car(Br),
                al_car(Br),
                al_cdr(Br),
                al_nth(3, Cfg),
                Sv,
                maps:get(B, InM, nil)
            ),
            case (not al_truthy(Ok)) of
                true -> nil;
                false -> case al_truthy(Dead) of
                    true -> xav_a64_mv_clr_wl(al_cdr(Wl), InM, Cfg, Sv, al_wrap((Fuel - 1)));
                    false -> Succs = xav_a64_x9_succs(Imap, Bmap, B, al_nth(2, Cfg), al_nth(3, Cfg), al_nth(4, Cfg), al_nth(5, Cfg)),
                    {values, M1, W1} = xav_a64_mv_clr_push(Succs, Out, al_nth(4, Cfg), InM, al_cdr(Wl)),
                    xav_a64_mv_clr_wl(W1, M1, Cfg, Sv, al_wrap((Fuel - 1)))
                end
            end
        end
    end.

%% Seed address-taken blocks (catch handlers) as nil in `in-m`/`wl` so must-clear checks handler paths too.
% local
% -spec xav_a64_mv_clr_seed(list(), map(), list()) -> {map(), list()}.
xav_a64_mv_clr_seed(Addr, InM, Wl) ->
    case (Addr =:= nil orelse Addr =:= []) of
        true -> {values, InM, Wl};
        false ->
            B = al_car(Addr),
            case maps:is_key(B, InM) of
                true -> xav_a64_mv_clr_seed(al_cdr(Addr), InM, Wl);
                false -> xav_a64_mv_clr_seed(al_cdr(Addr), al_put(InM, B, nil), al_cons(B, Wl))
            end
    end.

%% One greatest-fixpoint pruning pass over `cfgs` removing functions not proven to return with `[x28 + 224] == 0`.
%% After round 0 (`dirty` non-nil), only re-checks functions whose `tgts` (slot 6) intersect `dirty`.
% local
% -spec xav_a64_mv_clr_pass(list(), xai_str_set(), any(), xai_str_set()) -> {xai_str_set(), xai_str_set()}.
xav_a64_mv_clr_pass(Cfgs, Sv, Dirty, Dropped) ->
    case (Cfgs =:= nil orelse Cfgs =:= []) of
        true -> {values, Sv, Dropped};
        false ->
            C = al_car(Cfgs),
            Nm = al_car(C),
            Cfg = al_cdr(C),
            case (not maps:is_key(Nm, Sv)) of
                true -> xav_a64_mv_clr_pass(al_cdr(Cfgs), Sv, Dirty, Dropped);
                false -> case ((not (is_list(Cfg) andalso Cfg =/= [])) orelse (al_nth(2, Cfg) =< 0)) of
                    true -> xav_a64_mv_clr_pass(al_cdr(Cfgs), maps:remove(Nm, Sv), Dirty, al_put(Dropped, Nm, true));
                    false -> case ((not (Dirty =:= nil orelse Dirty =:= [])) andalso
                        (not al_truthy(xav_a64_any_in_set_p(al_nth(6, Cfg), Dirty)))) of
                        true -> xav_a64_mv_clr_pass(al_cdr(Cfgs), Sv, Dirty, Dropped);
                        false -> {values, Im0, Wl0} = xav_a64_mv_clr_seed(al_nth(4, Cfg), al_put(#{}, 0, nil), [0]),
                        case al_truthy(xav_a64_mv_clr_wl(Wl0, Im0, Cfg, Sv, al_wrap((32 + al_wrap((al_nth(2, Cfg) * 8)))))) of
                            true -> xav_a64_mv_clr_pass(al_cdr(Cfgs), Sv, Dirty, Dropped);
                            false -> xav_a64_mv_clr_pass(al_cdr(Cfgs), maps:remove(Nm, Sv), Dirty, al_put(Dropped, Nm, true))
                        end
                    end
                end
            end
    end.

%% Greatest-fixpoint loop for `xav-a64-build-mv-clr-set` (fails closed to empty set on step exhaustion).
% local
% -spec xav_a64_mv_clr_fix(list(), xai_str_set(), any(), integer()) -> xai_str_set().
xav_a64_mv_clr_fix(Cfgs, Sv, Dirty, K) ->
    case (K =< 0) of
        true -> #{};
        false ->
            {values, Sv2, Dropped} = xav_a64_mv_clr_pass(Cfgs, Sv, Dirty, #{}),
            case (al_len(Dropped) > 0) of
                true -> xav_a64_mv_clr_fix(Cfgs, Sv2, Dropped, al_wrap((K - 1)));
                false -> Sv2
            end
    end.

%% Precompute once per module `(vec mv-pub-set mv-clr-set mv-reads-set)`: functions that may publish `[x28 + 224]`,
%% functions proven (by greatest fixpoint) to return with `[x28 + 224] == 0` along every path (only when some function
%% reads `[x28 + 224]`), and functions containing a `[x28 + 224]` multi-value receive load.
% -spec xav_a64_build_mv_sets(list(), map()) -> list().
xav_a64_build_mv_sets(Cfgs, Cfgm) ->
    Pubs = xav_a64_build_mv_pub_set(Cfgs, Cfgm),
    Rds = xav_list_fold(
        fun(Acc, C) -> case (al_pairp(al_cdr(C)) andalso
                al_truthy(xav_a64_fn_reads_mv_p(al_nth(0, al_cdr(C)), 0, al_len(al_nth(0, al_cdr(C)))))) of
                true -> al_put(Acc, al_car(C), true);
                false -> Acc
            end end,
        #{},
        Cfgs
    ),
    case (al_len(Rds) =:= 0) of
        true -> al_vec([Pubs, #{}, Rds]);
        false ->
            Cand = xav_list_fold(
                fun(Acc_1, C_1) -> case (al_pairp(al_cdr(C_1)) andalso (not maps:is_key(al_car(C_1), Pubs))) of
                        true -> al_put(Acc_1, al_car(C_1), true);
                        false -> Acc_1
                    end end,
                #{},
                Cfgs
            ),
            al_vec([Pubs, xav_a64_mv_clr_fix(Cfgs, Cand, nil, 16), Rds])
    end.

%% Update `flags` bits 4..24 (`mv-clean` [4], `mv-bad-pub` [5], `mv-cnt` [6..9], `cfp-reg` [10..14], `mv-pub-chk` [15],
%% `mv-fwd` [16], `fwd-chk` [17..24]) across one instruction: obligations stay sticky across non-clear calls, count
%% re-stores, and post-forward lane writes (`x0..x7` writes add to `fwd-chk`), clearing only on `[x28+224]=0` or a
%% proven `mv-clr`/`rt-mv-clr` call.
% -spec xav_a64_step_mv_flags(list(), list(), integer(), integer(), list(), any()) -> integer().
xav_a64_step_mv_flags(Ins, St, F1, Wmask, MvSets, Cfgm) ->
    Op = al_car(Ins),
    Cr0 = ((F1 bsr 10) band 31),
    Cr1 = case (((Op =:= 'ldr-x') orelse (Op =:= 'ldur-x')) andalso
        al_truthy(al_at(St, 1)) andalso
        al_truthy(al_at(St, 2)) andalso
        (xav_i2(Ins) =:= 29) andalso
        (xav_i3(Ins) =:= 0) andalso
        al_truthy(fixnump(xav_i1(Ins))) andalso
        (xav_i1(Ins) < 30)) of
        true -> xav_i1(Ins);
        false -> case ((Op =:= 'ldp-post') andalso (Ins =:= ['ldp-post', 29, 30, 31, 2])) of
            true -> 31;
            false -> case ((Cr0 < 30) andalso (not ((Wmask band xav_bit(Cr0)) =:= 0))) of
                true -> 31;
                false -> Cr0
            end
        end
    end,
    F2 = case (Cr1 =:= Cr0) of
        true -> F1;
        false -> ((F1 band 67077119) bor al_wrap((Cr1 bsl 10)))
    end,
    W8 = (Wmask band 255),
    F2b = case ((not ((F2 band 65536) =:= 0)) andalso (not (W8 =:= 0))) of
        true -> (F2 bor al_wrap((W8 bsl 17)));
        false -> F2
    end,
    case (Op =:= blr) of
        true -> (F2b band (16 bxor 67108863));
        false -> case (Op =:= bl) of
            true -> Tgt = xav_i1(Ins),
            MvPub = al_at(MvSets, 0),
            MvClr = al_at(MvSets, 1),
            case (al_truthy(xav_a64_rt_mv_clr_p(Tgt)) orelse (is_list(Tgt) andalso maps:is_key(Tgt, MvClr))) of
                true -> ((F2 band (33522656 bxor 67108863)) bor 16);
                false -> case ((not ((F2b band 16) =:= 0)) andalso al_truthy(xav_a64_tgt_may_mv_p(Tgt, MvPub, Cfgm))) of
                    true -> (F2b band (16 bxor 67108863));
                    false -> F2b
                end
            end;
            false -> case (((Op =:= 'str-x') orelse (Op =:= 'stur-x')) andalso
                (xav_i2(Ins) =:= 28) andalso
                (xav_i3(Ins) =:= 216)) of
                true -> R = xav_i1(Ins),
                K = case (al_truthy(fixnump(R)) andalso maps:is_key(R, al_at(St, 13))) of
                    true -> maps:get(R, al_at(St, 13), nil);
                    false -> 0
                end,
                Kc = case ((K >= 1) andalso (K =< 8)) of
                    true -> K;
                    false -> 0
                end,
                case (not ((F2b band 65536) =:= 0)) of
                    true -> ((F2b band (960 bxor 67108863)) bor (960 bor 33423360));
                    false -> case ((F2b band 32768) =:= 0) of
                        true -> ((F2b band (33728 bxor 67108863)) bor al_wrap((Kc bsl 6)));
                        false -> Ko = ((F2b bsr 6) band 15),
                        Kn = case ((Kc =:= 0) orelse (Ko =:= 0)) of
                            true -> 15;
                            false -> case (Kc > Ko) of
                                true -> Kc;
                                false -> Ko
                            end
                        end,
                        ((F2b band (960 bxor 67108863)) bor al_wrap((Kn bsl 6)))
                    end
                end;
                false -> case (((Op =:= 'str-x') orelse (Op =:= 'stur-x')) andalso
                    (xav_i2(Ins) =:= 28) andalso
                    (xav_i3(Ins) =:= 224)) of
                    true -> R_1 = xav_i1(Ins),
                    IsCfp = case ((not al_truthy(al_at(St, 1))) andalso (not al_truthy(al_at(St, 2))) andalso (R_1 =:= 29)) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case al_truthy(al_at(St, 1)) of
                                true ->
                                    case al_truthy(al_at(St, 2)) of true -> ((Cr0 < 30) andalso (R_1 =:= Cr0)); false -> nil end;
                                false -> nil
                            end
                    end,
                    case (R_1 =:= 31) of
                        true -> ((F2 band (33522672 bxor 67108863)) bor 16);
                        false -> case (al_truthy(IsCfp) andalso (((F2 bsr 6) band 15) > 0)) of
                            true -> ((F2 band (33488944 bxor 67108863)) bor 32768);
                            false -> case (al_truthy(IsCfp) andalso
                                ((al_at(St, 31) band 768) =:= 768) andalso
                                al_truthy(begin
                                    Ovw = (255 band ((al_at(St, 31) band 254) bxor 255)),
                                    ((Ovw band (xav_a64_all_ptr_mask(St) bor al_at(St, 33))) =:= 0)
                                end)) of
                                true -> Ovw_1 = (255 band ((al_at(St, 31) band 254) bxor 255)),
                                ((F2 band (33522672 bxor 67108863)) bor (65536 bor al_wrap((Ovw_1 bsl 17))));
                                false -> ((F2 band (33522672 bxor 67108863)) bor 32)
                            end
                        end
                    end;
                    false -> F2b
                end
            end
        end
    end.

%% Format the final AArch64 MIR failure message, mirroring x86-64 `xav-amir-mir-fail-msg`: when verification failed on
%% an unwritten-stack read while AIR-L Tier-2 evidence is present and itself fails, report the Tier-2 diagnostic so
%% layout/slot mismatches are never masked while staying strictly fail-closed.
% -spec xav_a64_mir_fail_msg(list(), any(), boolean(), string(), string()) -> string().
xav_a64_mir_fail_msg(MirFns, Lmod, V2P, Mode, MsgM) ->
    case ((not (Lmod =:= nil orelse Lmod =:= [])) andalso
        (string_find(MsgM, ": read of unwritten stack bytes ", 0) >= 0)) of
        true ->
            {values, OkT2, MsgT2} = xav_a64_tier2_verify_mod(MirFns, Lmod, V2P),
            case al_truthy(OkT2) of
                true -> ("[" ++ Mode ++ " A64-MIR] " ++ MsgM);
                false -> ("[" ++ Mode ++ " A64-MIR-T2] " ++ MsgT2)
            end;
        false -> ("[" ++ Mode ++ " A64-MIR] " ++ MsgM)
    end.

%% unk-m of a catch-handler entry from throw state `st` (xav-a64-unwind-edges): every x1..x25 is an unknown-offset
%% pointer. The multi-value lanes x1..x7 are dead until a verified multi-value receive revives them (xav-a64-hdlv-post):
%% the thrower, the unwinder (whose rt_arena_unwind_to call may leave the popped record in x1) or this function may have
%% left anything there. x9 and x10 hold the popped record and its prev link (rt_unwind_return leaves the live outer
%% record in x10), x19..x25 what the thrower left, and the other caller-saved x8 and x11..x18 whatever the thrower or the
%% unwinder left: rt_arena_unwind_to leaves the TC pointer x28 + 61440 in x17, a thrower may leave x28 or its catcher's
%% x29 in any of them, and x16 is the handler address. Every x26/x27, and on a trap edge (`trap-p`, whose x0 is this
%% function's own) x0, that held a frame, stack, TC or catch pointer at the throw stays one.
% -spec xav_a64_hdl_unk_m(list(), boolean()) -> integer().
xav_a64_hdl_unk_m(St, TrapP) ->
    (67108862 bor (xav_a64_all_ptr_mask(St) band case al_truthy(TrapP) of
    true -> 268435201;
    false -> 268435200
end)).

%% sa-m of a catch-handler entry: x16 (the handler address) and every x8..x27, and on a trap edge x0, that held a static
%% label address at the throw (a callee or a trap may leave it as it was).
% -spec xav_a64_hdl_sa_m(list(), boolean()) -> integer().
xav_a64_hdl_sa_m(St, TrapP) ->
    Km = case al_truthy(TrapP) of
        true -> 268435201;
        false -> 268435200
    end,
    Sa = al_at(St, 25),
    (65536 bor ((Sa band Km) bor al_wrap((((Sa bsr 30) band Km) bsl 30)))).

%% hdlv of a catch-handler entry (xav-a64-hdlv-post): the dead lanes x1..x7 with FRESH (510), and as dead scratch every
%% x8 and x11..x17 that held no frame, stack, TC or catch pointer at the throw (xav-a64-dead-spill-p).
% -spec xav_a64_hdl_hdlv(list()) -> integer().
xav_a64_hdl_hdlv(St) ->
    (510 bor xav_a64_dead_bits((260352 band (xav_a64_all_ptr_mask(St) bxor -1)))).

%% GPR mask of the dead scratch registers x8 and x11..x17 that the facts `h` record (hdlv bit 51 for x8, bits 52..58 for
%% x11..x17).
% local
% -spec xav_a64_dead_m(integer()) -> integer().
xav_a64_dead_m(H) ->
    (case ((H band xav_bit(51)) =:= 0) of
    true -> 0;
    false -> 256
end bor al_wrap((((H bsr 52) band 127) bsl 11))).

%% hdlv bits (51..58) recording the dead scratch registers of GPR mask `m` (its x8 and x11..x17, xav-a64-dead-m).
% local
% -spec xav_a64_dead_bits(integer()) -> integer().
xav_a64_dead_bits(M) ->
    (case ((M band 256) =:= 0) of
    true -> 0;
    false -> xav_bit(51)
end bor al_wrap((((M bsr 11) band 127) bsl 52))).

%% True when `ins` spills a dead scratch register whole into an own stack word: a `str-x` / `stur-x` of a register in
%% the dead scratch set (xav-a64-dead-m) whose only pointer fact is its unknown-offset taint, through sp, x29 or an exact
%% stack pointer, to an aligned word at or above sp. The compiler's call staging saves and restores x11 around a TC
%% extra-argument store this way after a handler joins; the word is marked (eslots bit 4), its reloads stay dead
%% unknown-offset pointers (xav-a64-link-load-kind, xav-a64-hdlv-dead) and no other store of a dead register passes.
% -spec xav_a64_dead_spill_p(list(), list()) -> boolean().
xav_a64_dead_spill_p(Ins, St) ->
    case ((al_car(Ins) =:= 'str-x') orelse (al_car(Ins) =:= 'stur-x')) of
        true ->
            begin
                R = xav_i1(Ins),
                case al_truthy(fixnump(R)) of
                    true ->
                        case (R >= 0) of
                            true ->
                                case (R < 18) of
                                    true ->
                                        case (not ((xav_a64_dead_m(al_at(St, 31)) band xav_bit(R)) =:= 0)) of
                                            true ->
                                                case (not ((al_at(St, 16) band xav_bit(R)) =:= 0)) of
                                                    true ->
                                                        case (((al_at(St, 17) bor (al_at(St, 18) bor al_at(St, 19))) band xav_bit(R)) =:= 0) of
                                                            true ->
                                                                case (not maps:is_key(R, al_at(St, 14))) of
                                                                    true ->
                                                                        case (not maps:is_key(R, al_at(St, 15))) of
                                                                            true ->
                                                                                case al_truthy(fixnump(xav_i2(Ins))) of
                                                                                    true ->
                                                                                        case al_truthy(fixnump(xav_i3(Ins))) of
                                                                                            true ->
                                                                                                begin
                                                                                                    {values, IsStk, Boff} = xav_a64_stk_base_off(xav_i2(Ins), St),
                                                                                                    W = al_wrap((Boff + xav_i3(Ins))),
                                                                                                    case al_truthy(IsStk) of
                                                                                                        true ->
                                                                                                            (((W band 7) =:= 0) andalso (W >= al_at(St, 0)));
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
                end
            end;
        false -> nil
    end.

%% elig-m of a catch-handler entry: only x0, the delivered value, which on a trap edge is this function's own x0 and
%% eligible only if it was at the throw; a dead lane x1..x7 becomes eligible only when a verified receive revives it.
% -spec xav_a64_hdl_elig_m(list(), boolean()) -> integer().
xav_a64_hdl_elig_m(St, TrapP) ->
    case al_truthy(TrapP) of
        true -> (al_at(St, 22) band 1);
        false -> 1
    end.

%% True when `c` is an exact `consts` value (xav-a64-step-consts): a 64-bit word whose bits 48..63 all equal its sign,
%% which keeps it clear of the far-negative code-address markers.
% -spec xav_a64_k48_p(integer()) -> boolean().
xav_a64_k48_p(C) ->
    ((C >= -281474976710656) andalso (C < 281474976710656)).

%% True when a tracked stack/TC byte offset lies inside `[-10^9, 10^9]`, preventing 61-bit fixnum wraparound.
% -spec xav_a64_off_ok_p(integer()) -> boolean().
xav_a64_off_ok_p(X) ->
    ((X >= -1000000000) andalso (X =< 1000000000)).

%% Add signed byte offsets `bo` and `delta`, returning `bo + delta` when both inputs and sum fit `[-10^9, 10^9]`, else nil.
% -spec xav_a64_off_add(integer(), integer()) -> integer() | nil.
xav_a64_off_add(Bo, Delta) ->
    case (al_truthy(xav_a64_off_ok_p(Bo)) andalso al_truthy(xav_a64_off_ok_p(Delta))) of
        true ->
            S = al_wrap((Bo + Delta)),
            case al_truthy(xav_a64_off_ok_p(S)) of
                true -> S;
                false -> nil
            end;
        false -> nil
    end.

%% `consts` with GPR `rd` set to the 64-bit word of low 48 bits `lo` and high 16 bits `hi` when that word is exact
%% (xav-a64-k48-p: `hi` 0 or 65535, such as `movn rd 3 0`, -4, or a `movk rd 0 3` on a 48-bit constant), else
%% without `rd`.
% -spec xav_a64_put_k48(xai_int_int_map(), integer(), integer(), integer()) -> xai_int_int_map().
xav_a64_put_k48(Consts, Rd, Lo, Hi) ->
    case (Hi =:= 0) of
        true -> al_put(Consts, Rd, Lo);
        false -> case (Hi =:= 65535) of
            true -> al_put(Consts, Rd, al_wrap((Lo - 281474976710656)));
            false -> maps:remove(Rd, Consts)
        end
    end.

%% Low 48 bits of the word `movz` / `movn` `op` writes from the 16-bit `imm` at halfword `hw`.
% -spec xav_a64_movw_lo(any(), integer(), integer()) -> integer().
xav_a64_movw_lo(Op, Imm, Hw) ->
    W = case (Hw =< 2) of
        true -> al_wrap((Imm bsl (al_wrap((Hw * 16)) band 63)));
        false -> 0
    end,
    case (Op =:= movn) of
        true -> (W bxor 281474976710655);
        false -> W
    end.

%% High 16 bits (48..63) of the word `movz` / `movn` `op` writes from the 16-bit `imm` at halfword `hw`.
% -spec xav_a64_movw_hi(any(), integer(), integer()) -> integer().
xav_a64_movw_hi(Op, Imm, Hw) ->
    W = case (Hw =< 2) of
        true -> 0;
        false -> Imm
    end,
    case (Op =:= movn) of
        true -> (W bxor 65535);
        false -> W
    end.

%% Exact signed 48-bit constant (`[-2^48, 2^48 - 1]`) written by `movz`/`movn` (`imm` in 0..65535, `hw` in 0..3),
%% or nil when bits 48..63 are neither all-0 nor all-1 (preventing 61-bit `fxshl` wrap on `hw = 3`).
% -spec xav_a64_movw_k48(any(), integer(), integer()) -> integer() | nil.
xav_a64_movw_k48(Op, Imm, Hw) ->
    case (not ((Imm >= 0) andalso (Imm =< 65535) andalso (Hw >= 0) andalso (Hw =< 3))) of
        true -> nil;
        false ->
            Lo = xav_a64_movw_lo(Op, Imm, Hw),
            Hi = xav_a64_movw_hi(Op, Imm, Hw),
            case (Hi =:= 0) of
                true -> Lo;
                false -> case (Hi =:= 65535) of
                    true -> al_wrap((Lo - 281474976710656));
                    false -> nil
                end
            end
    end.

%% Exact signed 48-bit constant after `movk` (`imm` in 0..65535, `hw` in 0..3) onto prior `k48` value `old`, or nil
%% when the resulting 64-bit word leaves `[-2^48, 2^48 - 1]` (preventing 61-bit `fxshl` wrap on `hw = 3`).
% -spec xav_a64_movk_k48(integer(), integer(), integer()) -> integer() | nil.
xav_a64_movk_k48(Old, Imm, Hw) ->
    case (not (al_truthy(xav_a64_k48_p(Old)) andalso
        (Imm >= 0) andalso
        (Imm =< 65535) andalso
        (Hw >= 0) andalso
        (Hw =< 3))) of
        true -> nil;
        false ->
            Lo0 = (Old band 281474976710655),
            case (Hw =< 2) of
                true -> Sh = al_wrap((Hw * 16)),
                Lo = ((Lo0 band (al_wrap((65535 bsl (Sh band 63))) bxor 281474976710655)) bor al_wrap((Imm bsl (Sh band 63)))),
                case (Old < 0) of
                    true -> al_wrap((Lo - 281474976710656));
                    false -> Lo
                end;
                false -> case (Imm =:= 0) of
                    true -> Lo0;
                    false -> case (Imm =:= 65535) of
                        true -> al_wrap((Lo0 - 281474976710656));
                        false -> nil
                    end
                end
            end
    end.

%% True when GPR `r` of `st` holds an exact constant (consts, slot 13, xav-a64-k48-p) whose low 3 bits are the closure
%% tag 4: a forged closure, which no allocation made and which a handler would dispatch as a delivered value.
% local
% -spec xav_a64_forged_clo_const_p(integer(), list()) -> boolean().
xav_a64_forged_clo_const_p(R, St) ->
    case maps:is_key(R, al_at(St, 13)) of
        true ->
            begin
                C = maps:get(R, al_at(St, 13), nil),
                case al_truthy(xav_a64_k48_p(C)) of true -> ((C band 7) =:= 4); false -> nil end
            end;
        false -> nil
    end.

%% Mask of the lanes x0..x7 of `st` from lane `r` on that hold a forged closure constant (xav-a64-forged-clo-const-p).
% local
% -spec xav_a64_forged_lanes(list(), integer(), integer()) -> integer().
xav_a64_forged_lanes(St, R, Acc) ->
    case (R > 7) of
        true -> Acc;
        false ->
            xav_a64_forged_lanes(
                St,
                al_wrap((R + 1)),
                case al_truthy(xav_a64_forged_clo_const_p(R, St)) of
                    true -> (Acc bor xav_bit(R));
                    false -> Acc
                end
            )
    end.

%% "" or why branch or call target `tgt` hands a frame, stack, TC or catch pointer or a forged closure constant
%% (xav-a64-forged-clo-const-p) to a catch handler: rt_unwind_return delivers x0 as the caught value, which the handler
%% takes as a plain value it may dispatch as a closure, as a caller takes `ret`'s x0. Any other value is trusted like a
%% returned one (the call-boundary model; an ALU result may be a fixnum or a tagged fresh allocation).
% -spec xav_a64_unwind_deliver_err(any(), list()) -> string().
xav_a64_unwind_deliver_err(Tgt, St) ->
    case (not (Tgt =:= "rt_unwind_return")) of
        true -> "";
        false -> case (not ((1 band xav_a64_all_ptr_mask(St)) =:= 0)) of
            true -> "catch-return value x0 is a frame/stack/TC pointer";
            false -> case (not ((1 band al_at(St, 33)) =:= 0)) of
                true -> "catch-return value x0 is a call-clobbered dead register";
                false -> case al_truthy(xav_a64_forged_clo_const_p(0, St)) of
                    true -> "catch-return value x0 is a forged closure (an exact tag-4 constant)";
                    false -> ""
                end
            end
        end
    end.

%% Unwind edges of a trap branch to `tgt` in state `st` (xav-a64-term-throw-edges): the delivered x0 is checked
%% (xav-a64-unwind-deliver-err), then the edge to the innermost own handler is a trap edge (x0 is this function's own).
% -spec xav_a64_trap_unwind_edges(list(), any(), string(), integer()) -> {boolean(), list(), string()}.
xav_a64_trap_unwind_edges(St, Tgt, FnName, Idx) ->
    De = xav_a64_unwind_deliver_err(Tgt, St),
    case (De =:= "") of
        true -> xav_a64_unwind_edges(St, al_at(St, 26), FnName, Idx, true);
        false -> {values, nil, nil, (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ De)}
    end.

%% Return the length of the exact atomic `h.catch-ret` unwind tail ending block `[s, e)`, or 0: the 5-instruction
%% `ldr-x 29 9 8; ldr-x 16 9 16; mov-rr 31 16; ldr-x 16 9 24; br 16`, or the 4-instruction form whose first two
%% loads the AArch64 peephole fused into `ldp-off 29 16 9 1` (the same two words [x9 + 8] and [x9 + 16]), which the
%% multi-value catch-return path emits after publishing its values.
% -spec xav_a64_catch_unwind_len(list(), integer(), integer()) -> integer().
xav_a64_catch_unwind_len(Imap, S, E) ->
    case (not ((al_wrap((E - S)) >= 4) andalso
        (al_at(Imap, al_wrap((E - 3))) =:= ['mov-rr', 31, 16]) andalso
        (al_at(Imap, al_wrap((E - 2))) =:= ['ldr-x', 16, 9, 24]) andalso
        (al_at(Imap, al_wrap((E - 1))) =:= [br, 16]))) of
        true -> 0;
        false -> case ((al_wrap((E - S)) >= 5) andalso
            (al_at(Imap, al_wrap((E - 5))) =:= ['ldr-x', 29, 9, 8]) andalso
            (al_at(Imap, al_wrap((E - 4))) =:= ['ldr-x', 16, 9, 16])) of
            true -> 5;
            false -> case (al_at(Imap, al_wrap((E - 4))) =:= ['ldp-off', 29, 16, 9, 1]) of
                true -> 4;
                false -> 0
            end
        end
    end.

%% Delivered multi-value lane bitmask (`x0..x(K-1)`) published by `[x28 + 216]` in `imap[s..e)`, or `255` when unknown.
% local
% -spec xav_a64_catch_deliv_mask(list(), integer(), integer(), integer()) -> integer().
xav_a64_catch_deliv_mask(Imap, S, I, Acc) ->
    case (I < S) of
        true -> Acc;
        false ->
            Ins = al_at(Imap, I),
            case ((is_list(Ins) andalso Ins =/= []) andalso
                ((al_car(Ins) =:= 'str-x') orelse (al_car(Ins) =:= 'stur-x')) andalso
                (xav_i2(Ins) =:= 28) andalso
                (xav_i3(Ins) =:= 216)) of
                true ->
                    K = case (I > S) of
                        true -> xav_a64_blk_reg_src(Imap, al_wrap((I - 1)), xav_i1(Ins), 64, nil);
                        false -> nil
                    end,
                    case (al_truthy(fixnump(K)) andalso (K >= 1) andalso (K =< 8)) of
                        true -> al_wrap((xav_bit(K) - 1));
                        false -> 255
                    end;
                false -> xav_a64_catch_deliv_mask(Imap, S, al_wrap((I - 1)), Acc)
            end
    end.

%% "" or why the inline catch unwind tail (xav-a64-catch-unwind-len) of block `[s, body-end)` in state `st` may not
%% transfer: x9 must be a verified non-null catch top, no own record may still be installed, `x0..x7` may hold no
%% frame/stack/TC/catch pointer or forged closure constant, and delivered lanes `x0..x(K-1)` may hold no
%% call-clobbered dead register.
% -spec xav_a64_catch_tail_err(list(), list(), integer(), integer()) -> string().
xav_a64_catch_tail_err(St, Imap, S, BodyEnd) ->
    Pm = (255 band xav_a64_all_ptr_mask(St)),
    Cm = (xav_a64_catch_deliv_mask(Imap, S, al_wrap((BodyEnd - 1)), 255) band al_at(St, 33)),
    Fm = xav_a64_forged_lanes(St, 0, 0),
    case (not ((not ((al_at(St, 20) band 2) =:= 0)) andalso (not ((al_at(St, 17) band xav_bit(9)) =:= 0)))) of
        true -> "catch unwind tail without verified non-null catch-top in x9";
        false -> case al_truthy(xav_a64_hstk_live_p(al_at(St, 26))) of
            true -> "catch unwind tail with own catch record still installed";
            false -> case (not (Pm =:= 0)) of
                true -> ("catch unwind tail delivers a frame/stack/TC pointer in x" ++ al_str(xav_first_bit_loop(Pm, 0)));
                false -> case (not (Cm =:= 0)) of
                    true -> ("catch unwind tail delivers a call-clobbered dead register in x" ++ al_str(xav_first_bit_loop(Cm, 0)));
                    false -> case (not (Fm =:= 0)) of
                        true -> ("catch unwind tail delivers a forged closure (an exact tag-4 constant) in x" ++ al_str(xav_first_bit_loop(Fm, 0)));
                        false -> ""
                    end
                end
            end
        end
    end.

%% Mark stack words `[nsp, nsp+8)` and `[nsp+8, nsp+16)` with `eslots` bit 8 for whichever registers of an own-stack
%% `stp-pre` save (`rt_arena_unwind_to` or LL/SC atomic scratch) held call-clobbered-dead values (`cd-m`), setting bit 31.
% local
% -spec xav_a64_mark_cd_stp(list(), list(), list()) -> list().
xav_a64_mark_cd_stp(Ins, St, Nst) ->
    Cd = al_at(St, 33),
    Es0 = al_at(Nst, 23),
    Nsp = al_at(Nst, 0),
    R1 = xav_i1(Ins),
    R2 = xav_i2(Ins),
    Es1 = case (not ((Cd band xav_bit(R1)) =:= 0)) of
        true -> al_put(Es0, Nsp, (al_map_get_or(Es0, Nsp, 0) bor 8));
        false -> Es0
    end,
    Es2 = case (not ((Cd band xav_bit(R2)) =:= 0)) of
        true -> al_put(Es1, al_wrap((Nsp + 8)), (al_map_get_or(Es1, al_wrap((Nsp + 8)), 0) bor 8));
        false -> Es1
    end,
    case (Es2 =:= Es0) of
        true -> Nst;
        false -> al_put(al_put(Nst, 23, Es2), 33, (al_at(Nst, 33) bor 2147483648))
    end.

%% Check whether a `raw-mv` function (`ret-m > 1`) may tail-transfer to `tgt` (must be in `rmv-m` covering `ret-m`).
% -spec xav_a64_rmv_tail_err(any(), xai_str_int_map(), integer(), string(), integer()) -> string().
xav_a64_rmv_tail_err(Tgt, RmvM, RetM, FnName, Idx) ->
    case ((RetM =< 1) orelse (is_list(Tgt) andalso al_truthy(xav_a64_trap_lbl_p(Tgt)))) of
        true -> "";
        false -> case (is_list(Tgt) andalso
            maps:is_key(Tgt, RmvM) andalso
            ((maps:get(Tgt, RmvM, nil) band RetM) =:= RetM)) of
            true -> "";
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": raw-mv function tail-transfers to target " ++ al_str(Tgt) ++ " that does not return all required GPR lanes")
        end
    end.

%% True when AIR-L operand `a` is a proven tagged fixnum for `l.select` (`(i 0)` or an SSA var already in `acc`).
% local
% -spec xav_a64_gc_lsel_arm_fix_p(any(), xai_str_set()) -> boolean().
xav_a64_gc_lsel_arm_fix_p(A, Acc) ->
    case ((is_list(A) andalso A =/= []) andalso
        (xav_air_id(al_car(A)) =:= "i") andalso
        al_pairp(al_cdr(A)) andalso
        (al_nth(1, A) =:= 0)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                Sn = xav_air_id(A),
                (is_list(Sn) andalso maps:is_key(Sn, Acc))
            end
    end.

%% True when `dst = rhs` is a `val`-typed `(l.select cond t-val f-val)` whose two value arms are both proven fixnums.
% -spec xav_a64_gc_lsel_fix_p(any(), any(), xai_str_set()) -> boolean().
xav_a64_gc_lsel_fix_p(Dst, Rhs, Acc) ->
    case (is_list(Dst) andalso Dst =/= []) of
        true ->
            case al_pairp(al_cdr(Dst)) of
                true ->
                    case (xav_air_id(al_nth(1, Dst)) =:= "val") of
                        true ->
                            case (is_list(Rhs) andalso Rhs =/= []) of
                                true ->
                                    case (xav_air_id(al_car(Rhs)) =:= "l.select") of
                                        true ->
                                            case (xav_list_len(Rhs) =:= 4) of
                                                true ->
                                                    case al_truthy(xav_a64_gc_lsel_arm_fix_p(al_nth(2, Rhs), Acc)) of
                                                        true ->
                                                            xav_a64_gc_lsel_arm_fix_p(al_nth(3, Rhs), Acc);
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

%% True when any block in AIR-L block list `blks` carries a `(attrs ... handler ...)` clause.
% local
% -spec xav_a64_gc_any_handler_p(any()) -> boolean().
xav_a64_gc_any_handler_p(Blks) ->
    case (not (is_list(Blks) andalso Blks =/= [])) of
        true -> nil;
        false -> case al_truthy(begin
            B = al_car(Blks),
            Body = case ((is_list(B) andalso B =/= []) andalso
                (xav_air_id(al_car(B)) =:= "block") andalso
                (xav_list_len(B) >= 4)) of
                true -> al_cdr(al_cdr(al_cdr(B)));
                false -> nil
            end,
            case (is_list(Body) andalso Body =/= []) of
                true ->
                    case al_pairp(al_car(Body)) of
                        true ->
                            case (xav_air_id(al_car(al_car(Body))) =:= "attrs") of
                                true ->
                                    xav_a64_gc_attrs_has_p(al_cdr(al_car(Body)), "handler");
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end) of
            true -> true;
            false -> xav_a64_gc_any_handler_p(al_cdr(Blks))
        end
    end.

%% Build `(values entry-name bmap pred-cnt)` across AIR-L `blks` (counting incoming terminator/operand edges per block).
% local
% -spec xav_a64_gc_entry_cfg(any(), any(), map(), xai_str_int_map()) -> {any(), map(), xai_str_int_map()}.
xav_a64_gc_entry_cfg(Blks, Entry, Bm, Pc) ->
    case (not (is_list(Blks) andalso Blks =/= [])) of
        true -> {values, Entry, Bm, Pc};
        false ->
            B = al_car(Blks),
            case ((is_list(B) andalso B =/= []) andalso
                (xav_air_id(al_car(B)) =:= "block") andalso
                (xav_list_len(B) >= 4)) of
                true ->
                    Bn = xav_air_id(al_nth(1, B)),
                    Body = al_cdr(al_cdr(al_cdr(B))),
                    Tm = xav_a64_gc_last_elem(Body),
                    Pc1 = xav_a64_gc_inc_refs(xav_a64_gc_bparam_term_edges(Tm), Pc),
                    xav_a64_gc_entry_cfg(
                        al_cdr(Blks),
                        case (Entry =:= nil orelse Entry =:= []) of
                            true -> Bn;
                            false -> Entry
                        end,
                        case is_list(Bn) of
                            true -> al_put(Bm, Bn, B);
                            false -> Bm
                        end,
                        Pc1
                    );
                false -> xav_a64_gc_entry_cfg(al_cdr(Blks), Entry, Bm, Pc)
            end
    end.

%% Increment incoming-edge counts in `pc` for each `(bname . args)` edge in `refs`.
% local
% -spec xav_a64_gc_inc_refs(list(), xai_str_int_map()) -> xai_str_int_map().
xav_a64_gc_inc_refs(Refs, Pc) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> Pc;
        false ->
            Bn = al_car(al_car(Refs)),
            xav_a64_gc_inc_refs(
                al_cdr(Refs),
                case is_list(Bn) of
                    true -> al_put(Pc, Bn, al_wrap((al_map_get_or(Pc, Bn, 0) + 1)));
                    false -> Pc
                end
            )
    end.

%% True when block `bn` in `bm` is a pure trap block with zero instructions before `(trap ...)`.
% local
% -spec xav_a64_gc_pure_trap_p(map(), string()) -> boolean().
xav_a64_gc_pure_trap_p(Bm, Bn) ->
    B = al_map_get_or(Bm, Bn, nil),
    case (not ((is_list(B) andalso B =/= []) andalso (xav_list_len(B) >= 4))) of
        true -> nil;
        false ->
            Body0 = al_cdr(al_cdr(al_cdr(B))),
            Body = case ((is_list(Body0) andalso Body0 =/= []) andalso
                al_pairp(al_car(Body0)) andalso
                (xav_air_id(al_car(al_car(Body0))) =:= "attrs")) of
                true -> al_cdr(Body0);
                false -> Body0
            end,
            ((is_list(Body) andalso Body =/= []) andalso
                al_null(al_cdr(Body)) andalso
                al_pairp(al_car(Body)) andalso
                (xav_air_id(al_car(al_car(Body))) =:= "trap"))
    end.

%% True when block body `insts` (excluding its terminator) contains no calls or catch-enter ops.
% local
% -spec xav_a64_gc_guard_body_pure_p(any()) -> boolean().
xav_a64_gc_guard_body_pure_p(Insts) ->
    case ((not (is_list(Insts) andalso Insts =/= [])) orelse al_null(al_cdr(Insts))) of
        true -> true;
        false -> It = al_car(Insts),
        Rhs = case ((is_list(It) andalso It =/= []) andalso
            (xav_air_id(al_car(It)) =:= "=") andalso
            (xav_list_len(It) >= 3)) of
            true -> al_nth(2, It);
            false -> It
        end,
        Op = case (is_list(Rhs) andalso Rhs =/= []) of
            true -> xav_air_id(al_car(Rhs));
            false -> ""
        end,
        case ((Op =:= "call") orelse
            (Op =:= "call.u") orelse
            (Op =:= "call.clo") orelse
            (Op =:= "call.rt") orelse
            (Op =:= "h.catch.enter") orelse
            (Op =:= "l.catch.enter")) of
            true -> nil;
            false -> xav_a64_gc_guard_body_pure_p(al_cdr(Insts))
        end
    end.

%% Extract the plain block name of a zero-argument `br` target `ref` (`bname` or `(bname)`), else nil.
% local
% -spec xav_a64_gc_plain_bref(any()) -> any().
xav_a64_gc_plain_bref(Ref) ->
    case (is_list(Ref) andalso Ref =/= []) of
        true -> case al_null(al_cdr(Ref)) of
            true -> xav_air_id(al_car(Ref));
            false -> nil
        end;
        false -> xav_air_id(Ref)
    end.

%% Match `(= (cond-nm b1) (want-op (l.and (l.val.bits V) (i 7)) (i 0)))` in `defs`, returning SSA var `V` or nil.
% local
% -spec xav_a64_gc_match_fix_guard(map(), string(), string()) -> any().
xav_a64_gc_match_fix_guard(Defs, CondNm, WantOp) ->
    P1 = al_map_get_or(Defs, CondNm, nil),
    case (not ((is_list(P1) andalso P1 =/= []) andalso
        (xav_air_id(al_car(P1)) =:= WantOp) andalso
        (xav_list_len(P1) =:= 3))) of
        true -> nil;
        false ->
            A1 = al_nth(1, P1),
            A2 = al_nth(2, P1),
            Mnm = case ((is_list(A2) andalso A2 =/= []) andalso
                (xav_air_id(al_car(A2)) =:= "i") andalso
                (al_nth(1, A2) =:= 0)) of
                true -> xav_air_id(A1);
                false -> case ((is_list(A1) andalso A1 =/= []) andalso
                    (xav_air_id(al_car(A1)) =:= "i") andalso
                    (al_nth(1, A1) =:= 0)) of
                    true -> xav_air_id(A2);
                    false -> nil
                end
            end,
            P2 = case is_list(Mnm) of
                true -> al_map_get_or(Defs, Mnm, nil);
                false -> nil
            end,
            case (not ((is_list(P2) andalso P2 =/= []) andalso
                (xav_air_id(al_car(P2)) =:= "l.and") andalso
                (xav_list_len(P2) =:= 3))) of
                true -> nil;
                false ->
                    B1 = al_nth(1, P2),
                    B2 = al_nth(2, P2),
                    Bnm = case ((is_list(B2) andalso B2 =/= []) andalso
                        (xav_air_id(al_car(B2)) =:= "i") andalso
                        (al_nth(1, B2) =:= 7)) of
                        true -> xav_air_id(B1);
                        false -> case ((is_list(B1) andalso B1 =/= []) andalso
                            (xav_air_id(al_car(B1)) =:= "i") andalso
                            (al_nth(1, B1) =:= 7)) of
                            true -> xav_air_id(B2);
                            false -> nil
                        end
                    end,
                    P3 = case is_list(Bnm) of
                        true -> al_map_get_or(Defs, Bnm, nil);
                        false -> nil
                    end,
                    case ((is_list(P3) andalso P3 =/= []) andalso
                        (xav_air_id(al_car(P3)) =:= "l.val.bits") andalso
                        (xav_list_len(P3) =:= 2)) of
                        true -> xav_air_id(al_nth(1, P3));
                        false -> nil
                    end
            end
    end.

%% Collect `dnm -> rhs` map over non-terminator instructions of block body `insts`.
% local
% -spec xav_a64_gc_blk_defs(any(), map()) -> map().
xav_a64_gc_blk_defs(Insts, M) ->
    case ((not (is_list(Insts) andalso Insts =/= [])) orelse al_null(al_cdr(Insts))) of
        true -> M;
        false ->
            It = al_car(Insts),
            M1 = case ((is_list(It) andalso It =/= []) andalso
                (xav_air_id(al_car(It)) =:= "=") andalso
                (xav_list_len(It) >= 3) andalso
                al_pairp(al_nth(1, It)) andalso
                (not al_pairp(al_car(al_nth(1, It))))) of
                true ->
                    Dnm = xav_air_id(al_car(al_nth(1, It))),
                    case is_list(Dnm) of
                        true -> al_put(M, Dnm, al_nth(2, It));
                        false -> M
                    end;
                false -> M
            end,
            xav_a64_gc_blk_defs(al_cdr(Insts), M1)
    end.

%% Walk the straight-line single-predecessor entry trap-guard chain from `bn`, adding guarded fixnum vars to `acc`.
% local
% -spec xav_a64_gc_entry_guards_loop(map(), xai_str_int_map(), any(), xai_str_set(), integer(), xai_str_set()) -> xai_str_set().
xav_a64_gc_entry_guards_loop(Bm, Pc, Bn, Vis, Fuel, Acc) ->
    case ((Fuel =< 0) orelse
        (not is_list(Bn)) orelse
        maps:is_key(Bn, Vis) orelse
        (not maps:is_key(Bn, Bm))) of
        true -> Acc;
        false ->
            B = maps:get(Bn, Bm, nil),
            Body0 = al_cdr(al_cdr(al_cdr(B))),
            Body = case ((is_list(Body0) andalso Body0 =/= []) andalso
                al_pairp(al_car(Body0)) andalso
                (xav_air_id(al_car(al_car(Body0))) =:= "attrs")) of
                true -> al_cdr(Body0);
                false -> Body0
            end,
            Tm = xav_a64_gc_last_elem(Body),
            case (not (al_truthy(xav_a64_gc_guard_body_pure_p(Body)) andalso
                (is_list(Tm) andalso Tm =/= []) andalso
                (xav_air_id(al_car(Tm)) =:= "br") andalso
                (xav_list_len(Tm) =:= 4))) of
                true -> Acc;
                false ->
                    Cn = xav_air_id(al_nth(1, Tm)),
                    T0 = xav_a64_gc_plain_bref(al_nth(2, Tm)),
                    T1 = xav_a64_gc_plain_bref(al_nth(3, Tm)),
                    Tr0 = case is_list(T0) of true -> xav_a64_gc_pure_trap_p(Bm, T0); false -> nil end,
                    Tr1 = case is_list(T1) of true -> xav_a64_gc_pure_trap_p(Bm, T1); false -> nil end,
                    Defs = case (is_list(Cn) andalso (al_truthy(Tr0) orelse al_truthy(Tr1))) of
                        true -> xav_a64_gc_blk_defs(Body, #{});
                        false -> #{}
                    end,
                    case (al_truthy(Tr1) andalso
                        (not al_truthy(Tr0)) andalso
                        is_list(T0) andalso
                        (al_map_get_or(Pc, T0, 0) =:= 1)) of
                        true -> V = case is_list(Cn) of
                            true -> xav_a64_gc_match_fix_guard(Defs, Cn, "l.eq");
                            false -> nil
                        end,
                        xav_a64_gc_entry_guards_loop(
                            Bm,
                            Pc,
                            T0,
                            al_put(Vis, Bn, true),
                            al_wrap((Fuel - 1)),
                            case is_list(V) of
                                true -> al_put(Acc, V, true);
                                false -> Acc
                            end
                        );
                        false -> case (al_truthy(Tr0) andalso
                            (not al_truthy(Tr1)) andalso
                            is_list(T1) andalso
                            (al_map_get_or(Pc, T1, 0) =:= 1)) of
                            true -> V_1 = case is_list(Cn) of
                                true -> xav_a64_gc_match_fix_guard(Defs, Cn, "l.ne");
                                false -> nil
                            end,
                            xav_a64_gc_entry_guards_loop(
                                Bm,
                                Pc,
                                T1,
                                al_put(Vis, Bn, true),
                                al_wrap((Fuel - 1)),
                                case is_list(V_1) of
                                    true -> al_put(Acc, V_1, true);
                                    false -> Acc
                                end
                            );
                            false -> Acc
                        end
                    end
            end
    end.

%% Add entry-dominating fixnum trap-guard variables of AIR-L `blks` into `acc` (skipped when any `handler` block exists).
% -spec xav_a64_gc_entry_fix_guards(any(), xai_str_set()) -> xai_str_set().
xav_a64_gc_entry_fix_guards(Blks, Acc) ->
    case ((not (is_list(Blks) andalso Blks =/= [])) orelse al_truthy(xav_a64_gc_any_handler_p(Blks))) of
        true -> Acc;
        false ->
            {values, Entry, Bm, Pc} = xav_a64_gc_entry_cfg(Blks, nil, #{}, #{}),
            case (is_list(Entry) andalso (al_map_get_or(Pc, Entry, 0) =:= 0)) of
                true -> xav_a64_gc_entry_guards_loop(Bm, Pc, Entry, #{}, 16, Acc);
                false -> Acc
            end
    end.

%% Save spilled `500+r` unsigned upper bounds into `7000+off` (`6000..6999`) across `x29` frame stores (`-1000 <= off < 0`).
% -spec xav_a64_sa_spoff_ub_store(atom(), list(), any(), any()) -> any().
xav_a64_sa_spoff_ub_store(Op, Ins, SoIn, SoOut) ->
    case (SoIn =:= nil orelse SoIn =:= []) of
        true -> SoOut;
        false -> case (((Op =:= 'stur-x') orelse (Op =:= 'str-x')) andalso
            (xav_i2(Ins) =:= 29) andalso
            (xav_i3(Ins) < 0) andalso
            (xav_i3(Ins) >= -1000) andalso
            al_truthy(fixnump(xav_i1(Ins))) andalso
            maps:is_key(al_wrap((500 + xav_i1(Ins))), SoIn)) of
            true -> al_put(case (SoOut =:= nil orelse SoOut =:= []) of
    true -> #{};
    false -> SoOut
end, al_wrap((7000 + xav_i3(Ins))), maps:get(al_wrap((500 + xav_i1(Ins))), SoIn, nil));
            false -> case ((Op =:= 'stp-off') andalso
                (xav_i3(Ins) =:= 29) andalso
                al_truthy(fixnump(xav_i4(Ins))) andalso
                (xav_i4(Ins) < 0) andalso
                (xav_i4(Ins) >= -125)) of
                true -> O1 = al_wrap((8 * xav_i4(Ins))),
                O2 = al_wrap((O1 + 8)),
                R1 = xav_i1(Ins),
                R2 = xav_i2(Ins),
                S1 = case (al_truthy(fixnump(R1)) andalso maps:is_key(al_wrap((500 + R1)), SoIn)) of
                    true ->
                        al_put(case (SoOut =:= nil orelse SoOut =:= []) of
    true -> #{};
    false -> SoOut
end, al_wrap((7000 + O1)), maps:get(al_wrap((500 + R1)), SoIn, nil));
                    false -> SoOut
                end,
                case (al_truthy(fixnump(R2)) andalso maps:is_key(al_wrap((500 + R2)), SoIn)) of
                    true ->
                        al_put(case (S1 =:= nil orelse S1 =:= []) of
    true -> #{};
    false -> S1
end, al_wrap((7000 + O2)), maps:get(al_wrap((500 + R2)), SoIn, nil));
                    false -> S1
                end;
                false -> SoOut
            end
        end
    end.

%% Record raw 1-byte unsigned load marker `550+d -> 1` (`0..255`, preserved only across `mov-rr`, cleared on any other op).
% -spec xav_a64_sa_step_u8idx(atom(), list(), any(), any()) -> any().
xav_a64_sa_step_u8idx(Op, Ins, SoIn, SoOut) ->
    D = xav_i1(Ins),
    case (not (al_truthy(fixnump(D)) andalso (D >= 0) andalso (D < 30))) of
        true -> SoOut;
        false -> case ((Op =:= 'ldr-b') orelse (Op =:= 'ldur-b') orelse (Op =:= 'ldr-rb')) of
            true -> al_put(case (SoOut =:= nil orelse SoOut =:= []) of
    true -> #{};
    false -> SoOut
end, al_wrap((550 + D)), 1);
            false -> case ((Op =:= 'mov-rr') andalso
                (not (SoIn =:= nil orelse SoIn =:= [])) andalso
                al_truthy(fixnump(xav_i2(Ins))) andalso
                maps:is_key(al_wrap((550 + xav_i2(Ins))), SoIn)) of
                true -> al_put(case (SoOut =:= nil orelse SoOut =:= []) of
    true -> #{};
    false -> SoOut
end, al_wrap((550 + D)), 1);
                false -> SoOut
            end
        end
    end.

%% Full fail-closed 10-element top summary for GPR return mask `rm` (taints every return lane, FP, TC, may-t5, sinks, TC & CS).
% -spec xav_a64_sa_top_sum(integer()) -> list().
xav_a64_sa_top_sum(Rm) ->
    al_vec([
        (Rm bor (al_wrap((4294902015 bsl 8)) bor (1099511627776 bor 6597069766656))),
        1099511627775,
        1099511627775,
        1099511627775,
        1099511627775,
        (1048575 bor (al_wrap((1023 bsl 20)) bor al_wrap((65535 bsl 30)))),
        -281474976710657,
        8589934591,
        561850441793536,
        126100789566636031
    ]).

%% Pointwise union of two 10-element function summaries (preserves exact TC-sink bits 33..50 only when both sides agree).
% -spec xav_a64_sa_sum_or(list(), list()) -> list().
xav_a64_sa_sum_or(A, B) ->
    Ta = al_at(A, 7),
    Tb = al_at(B, 7),
    Ha = ((Ta bsr 51) band 255),
    Hb = ((Tb bsr 51) band 255),
    Tlo = (((Ta band 8589934591) bor (Tb band 8589934591)) bor al_wrap((case (Ha > Hb) of
    true -> Ha;
    false -> Hb
end bsl 51))),
    Pa = (not ((Ta band 2199023255552) =:= 0)),
    Pb = (not ((Tb band 2199023255552) =:= 0)),
    Qa = (not ((Ta band 1125899906842624) =:= 0)),
    Qb = (not ((Tb band 1125899906842624) =:= 0)),
    T7a = case (al_truthy(Pa) andalso al_truthy(Pb) andalso ((Tlo band 4294967296) =:= 0)) of
        true -> (Tlo bor (2199023255552 bor al_wrap(((((Ta bsr 33) band 255) bor ((Tb bsr 33) band 255)) bsl 33))));
        false -> Tlo
    end,
    T7 = case (al_truthy(Qa) andalso al_truthy(Qb) andalso ((Tlo band 4294967296) =:= 0)) of
        true -> (T7a bor (1125899906842624 bor al_wrap(((((Ta bsr 42) band 255) bor ((Tb bsr 42) band 255)) bsl 42))));
        false -> T7a
    end,
    al_vec([
        (al_at(A, 0) bor al_at(B, 0)),
        (al_at(A, 1) bor al_at(B, 1)),
        (al_at(A, 2) bor al_at(B, 2)),
        (al_at(A, 3) bor al_at(B, 3)),
        (al_at(A, 4) bor al_at(B, 4)),
        (al_at(A, 5) bor al_at(B, 5)),
        xav_a64_sa_errk_join(al_at(A, 6), al_at(B, 6)),
        T7,
        (al_at(A, 8) bor al_at(B, 8)),
        (al_at(A, 9) bor al_at(B, 9))
    ]).

%% True when 1-source ALU opcode `op` reads `SP` (rather than `XZR`) for register operand `31`.
% -spec xav_a64_sa_alu1_sp_p(atom()) -> boolean().
xav_a64_sa_alu1_sp_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 'mov-rr'; AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'add-i12'; AlCase_1 =:= 'sub-i12'; AlCase_1 =:= 'adds-i'; AlCase_1 =:= 'subs-i' -> true;
        _ -> nil
    end.

%% Fail-closed top-summary fill for every function in `order` when the module fixpoint exhausts its step fuel.
% -spec xav_a64_sa_fail_closed(list(), map()) -> {map(), integer(), integer(), xai_int_int_map(), integer()}.
xav_a64_sa_fail_closed(Order, Sums) ->
    Top = xav_a64_sa_top_sum(255),
    {values, xav_list_fold(fun(Acc, Nm) -> al_put(Acc, Nm, Top) end, Sums, Order), al_at(Top, 0), 1023, al_put(#{}, -1, 1023), al_at(Top, 9)}.

%% Update `tcm[30..58]` across `(ldp-off/ldp-post r1 r2 b imm)`, clearing overwritten `r1`/`r2` bits and restoring `380`.
% -spec xav_a64_sa_ldp_tcm(atom(), integer(), integer(), integer(), integer(), any(), integer()) -> integer().
xav_a64_sa_ldp_tcm(Op, R1, R2, B, Off, SpOff, Tcm0) ->
    T1 = xav_a64_tcm_set_nt5(xav_a64_tcm_set_nt5(Tcm0, R1, nil), R2, nil),
    case ((Op =:= 'ldp-off') andalso
        (B =:= 29) andalso
        (not (SpOff =:= nil orelse SpOff =:= [])) andalso
        maps:is_key(380, SpOff)) of
        true ->
            case (maps:get(380, SpOff, nil) =:= Off) of
                true -> xav_a64_tcm_set_nt5(T1, R1, true);
                false -> case (maps:get(380, SpOff, nil) =:= al_wrap((Off + 8))) of
                    true -> xav_a64_tcm_set_nt5(T1, R2, true);
                    false -> T1
                end
            end;
        false -> T1
    end.

%% Scan backward from `j` down to `s` (stopping at any label, call, or write to `x1`) to find a spill `(stur-x 1 29 off)`
%% matching `off < 0` so a `:ok`/`:err` MV-discriminant clearing `x1` also clears its spilled frame copy.
% -spec xav_a64_sa_find_x1_spill(list(), integer(), integer()) -> integer().
xav_a64_sa_find_x1_spill(Imap, S, J) ->
    case (J < S) of
        true -> 0;
        false ->
            Ins = al_at(Imap, J),
            Op = al_car(Ins),
            case (((Op =:= 'stur-x') orelse (Op =:= 'str-x')) andalso
                (xav_i1(Ins) =:= 1) andalso
                (xav_i2(Ins) =:= 29) andalso
                al_truthy(fixnump(xav_i3(Ins))) andalso
                (xav_i3(Ins) < 0)) of
                true -> xav_i3(Ins);
                false -> case ((Op =:= lbl) orelse
                    (Op =:= bl) orelse
                    (Op =:= blr) orelse
                    (Op =:= b) orelse
                    (Op =:= br) orelse
                    (Op =:= ret)) of
                    true -> 0;
                    false -> case (not ((xav_a64_gpr_write_mask(Ins) band 2) =:= 0)) of
                        true -> 0;
                        false -> xav_a64_sa_find_x1_spill(Imap, S, al_wrap((J - 1)))
                    end
                end
            end
    end.

%% Extract the effective TC store-sink mask from summary slot `tr` (using probed `tsink[0..7]` when bit 41 is set,
%% probed `tsink[8..15]` when bit 50 is set, preserving high slot count `hi-n` in bits 51..58, and falling back otherwise).
% -spec xav_a64_sa_tsink_mask(integer()) -> integer().
xav_a64_sa_tsink_mask(Tr) ->
    Lo = case (not ((Tr band 2199023255552) =:= 0)) of
        true -> ((Tr bsr 33) band 255);
        false -> (Tr band 255)
    end,
    Hi = case (not ((Tr band 1125899906842624) =:= 0)) of
        true -> al_wrap((((Tr bsr 42) band 255) bsl 8));
        false -> (Tr band 65280)
    end,
    Hn = al_wrap((((Tr bsr 51) band 255) bsl 51)),
    (Lo bor (Hi bor (Hn bor (Tr band 8589869056)))).

%% Update `sp-off` across generic `stp-off` frame-slot spills for `380` (`may-t5 == 0` slot), only recording `380` when
%% the spilled register actually carries `gen` (bit 10) AND `nt5` in `tcm`.
% -spec xav_a64_sa_generic_spoff(atom(), list(), any(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> any().
xav_a64_sa_generic_spoff(Op, Ins, SpOff, Tcm, P0, P1, P2, P3, P4, P5) ->
    case ((Op =:= 'stp-off') andalso
        (xav_i3(Ins) =:= 29) andalso
        al_truthy(fixnump(xav_i4(Ins))) andalso
        (xav_i4(Ins) < 0)) of
        true ->
            O1 = al_wrap((8 * xav_i4(Ins))),
            O2 = al_wrap((O1 + 8)),
            R1 = xav_i1(Ins),
            R2 = xav_i2(Ins),
            K2 = case al_truthy(fixnump(R2)) of
                true ->
                    case al_truthy(xav_a64_tcm_nt5_p(Tcm, R2)) of
                        true ->
                            (not ((xav_a64_p_get(R2, P0, P1, P2, P3, P4, P5) band 1024) =:= 0));
                        false -> nil
                    end;
                false -> nil
            end,
            K1 = case al_truthy(fixnump(R1)) of
                true ->
                    case al_truthy(xav_a64_tcm_nt5_p(Tcm, R1)) of
                        true ->
                            (not ((xav_a64_p_get(R1, P0, P1, P2, P3, P4, P5) band 1024) =:= 0));
                        false -> nil
                    end;
                false -> nil
            end,
            case al_truthy(K2) of
                true -> al_put(case (SpOff =:= nil orelse SpOff =:= []) of
    true -> #{};
    false -> SpOff
end, 380, O2);
                false -> case al_truthy(K1) of
                    true -> al_put(case (SpOff =:= nil orelse SpOff =:= []) of
    true -> #{};
    false -> SpOff
end, 380, O1);
                    false -> case ((not (SpOff =:= nil orelse SpOff =:= [])) andalso
                        maps:is_key(380, SpOff) andalso
                        ((maps:get(380, SpOff, nil) =:= O1) orelse (maps:get(380, SpOff, nil) =:= O2))) of
                        true -> maps:remove(380, SpOff);
                        false -> SpOff
                    end
                end
            end;
        false -> SpOff
    end.

%% True when `c` is an exact unshifted `xstr_* + 2` tagged-base marker (verified length, empty `bl == 0`, or unshifted `xstr_* + 2`).
% -spec xav_a64_sa_str_base_mark_p(integer()) -> boolean().
xav_a64_sa_str_base_mark_p(C) ->
    ((C =:= -281474976720000) orelse (C =:= -281474976710668) orelse (xav_a64_xstr_base_len(C) > 0)).

%% True when `c` is an exact unshifted tagged static object literal marker (`xstr_* + 2`, `xclo* + 4`, or merged vec-base).
% -spec xav_a64_sa_vec_base_mark_p(integer()) -> boolean().
xav_a64_sa_vec_base_mark_p(C) ->
    case xav_a64_sa_str_base_mark_p(C) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xav_a64_sclo_mark_p(C) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    (C =:= -281474976710669)
            end
    end.

%% True when GPR `r` (0..29) has been modified by ALU arithmetic on static provenance (`sp-off[395]` bit `r`).
% -spec xav_a64_sa_reg_shifted_p(any(), integer()) -> boolean().
xav_a64_sa_reg_shifted_p(SpOff, R) ->
    ((not (SpOff =:= nil orelse SpOff =:= [])) andalso
        (R >= 0) andalso
        (R < 30) andalso
        (not ((al_map_get_or(SpOff, 395, 0) band xav_bit(R)) =:= 0))).

%% Update bit `b` (0..32) of `so[395]` (shifted GPRs `0..29`, TC-shifted `30`, unknown-stack-shifted `31`, any-slot-shifted `32`).
% -spec xav_a64_sa_sh_set(any(), integer(), boolean()) -> any().
xav_a64_sa_sh_set(So, B, Flag) ->
    Cur = case (So =:= nil orelse So =:= []) of
        true -> 0;
        false -> al_map_get_or(So, 395, 0)
    end,
    case ((not al_truthy(Flag)) andalso (Cur =:= 0)) of
        true -> So;
        false -> case al_truthy(Flag) of
            true -> Nv = (Cur bor xav_bit(B)),
            case (Nv =:= Cur) of
                true -> So;
                false ->
                    al_put(case (So =:= nil orelse So =:= []) of
    true -> #{};
    false -> So
end, 395, Nv)
            end;
            false -> Nv_1 = (Cur band (xav_bit(B) bxor 8589934591)),
            case (Nv_1 =:= Cur) of
                true -> So;
                false -> case (Nv_1 =:= 0) of
                    true -> M = maps:remove(395, So),
                    case (al_len(M) =:= 0) of
                        true -> nil;
                        false -> M
                    end;
                    false -> al_put(So, 395, Nv_1)
                end
            end
        end
    end.

%% Track shifted-pointer state in `so-out[395]` across a 1-source GPR ALU op writing `d` from `sr` with provenance `v`.
% -spec xav_a64_sa_sh_alu1(atom(), integer(), any(), integer(), any(), any()) -> any().
xav_a64_sa_sh_alu1(Op, D, Sr, V, SoIn, SoOut) ->
    case ((D < 0) orelse (D >= 30)) of
        true -> SoOut;
        false -> case (V =:= 0) of
            true -> xav_a64_sa_sh_set(SoOut, D, nil);
            false -> case (Op =:= 'mov-rr') of
                true -> xav_a64_sa_sh_set(
                    SoOut,
                    D,
                    case al_truthy(fixnump(Sr)) of true -> xav_a64_sa_reg_shifted_p(SoIn, Sr); false -> nil end
                );
                false -> xav_a64_sa_sh_set(SoOut, D, true)
            end
        end
    end.

%% Track shifted-pointer state in `so-out[395]` across a 2-source GPR ALU/`csel` op writing `d` with provenance `v`.
% -spec xav_a64_sa_sh_alu2(atom(), integer(), any(), any(), integer(), any(), any()) -> any().
xav_a64_sa_sh_alu2(Op, D, S1, S2, V, SoIn, SoOut) ->
    case ((D < 0) orelse (D >= 30)) of
        true -> SoOut;
        false -> case (V =:= 0) of
            true -> xav_a64_sa_sh_set(SoOut, D, nil);
            false -> case (Op =:= csel) of
                true -> xav_a64_sa_sh_set(
                    SoOut,
                    D,
                    case case al_truthy(fixnump(S1)) of true -> xav_a64_sa_reg_shifted_p(SoIn, S1); false -> nil end of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case al_truthy(fixnump(S2)) of true -> xav_a64_sa_reg_shifted_p(SoIn, S2); false -> nil end
                    end
                );
                false -> xav_a64_sa_sh_set(SoOut, D, true)
            end
        end
    end.

%% Track shifted-pointer state in `so-out[395]` across `movk d imm hw`.
% -spec xav_a64_sa_sh_movk(any(), any(), integer(), integer(), integer(), integer(), integer(), integer()) -> any().
xav_a64_sa_sh_movk(D, SoOut, P0, P1, P2, P3, P4, P5) ->
    case (al_truthy(fixnump(D)) andalso
        (D >= 0) andalso
        (D < 30) andalso
        (not (xav_a64_p_get(D, P0, P1, P2, P3, P4, P5) =:= 0))) of
        true -> xav_a64_sa_sh_set(SoOut, D, true);
        false -> SoOut
    end.

%% Mark every 8-byte aligned frame word in `[w..hi)` (`w < 0`, `w >= -1000`) as shifted in `so` (`8000+w -> 1`).
% local
% -spec xav_a64_sa_sh_mark_span(any(), integer(), integer()) -> any().
xav_a64_sa_sh_mark_span(So, W, Hi) ->
    case ((W >= Hi) orelse (W >= 0) orelse (W < -1000)) of
        true -> So;
        false -> xav_a64_sa_sh_mark_span(al_put(So, al_wrap((8000 + W)), 1), al_wrap((W + 8)), Hi)
    end.

%% Record per-slot (`7000..7999` + bit 32), unknown-stack (bit 31), or TC (bit 30) shifted-spill state for store `ins`.
%% Treats all FP/SIMD stores (`fp-st`) as shifted-tainted, covering fixed-offset, multi-word, sub-word, indexed, and atomic stores.
% -spec xav_a64_sa_sh_store(atom(), list(), integer(), integer(), integer(), any(), any()) -> any().
xav_a64_sa_sh_store(Op, Ins, SpRel, Spm, Tcm, SoIn, SoOut) ->
    Sh = case (SoIn =:= nil orelse SoIn =:= []) of
        true -> 0;
        false -> al_map_get_or(SoIn, 395, 0)
    end,
    FpSt = case xav_a64_fp_store_op_p(Op) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((Op =:= 'str-rd') orelse (Op =:= 'str-rs') orelse (Op =:= 'str-rq'))
    end,
    R1 = case al_truthy(FpSt) of
        true -> -1;
        false -> xav_i1(Ins)
    end,
    R2 = case ((Op =:= 'stp-off') orelse
        (Op =:= 'stp-pre') orelse
        al_truthy(case Op of
            AlCase_1 when AlCase_1 =:= 'stlxr-x'; AlCase_1 =:= 'stlxr-w'; AlCase_1 =:= 'stlxr-h'; AlCase_1 =:= 'stlxr-b'; AlCase_1 =:= 'casal-x'; AlCase_1 =:= 'casal-w'; AlCase_1 =:= 'casal-h'; AlCase_1 =:= 'casal-b' -> true;
            _ -> nil
        end)) of
        true -> xav_i2(Ins);
        false -> -1
    end,
    H1 = case FpSt of
        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
        _ ->
            case al_truthy(fixnump(R1)) of
                true ->
                    ((R1 >= 0) andalso (R1 < 30) andalso (not ((Sh band xav_bit(R1)) =:= 0)));
                false -> nil
            end
    end,
    H2 = case FpSt of
        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
        _ ->
            case al_truthy(fixnump(R2)) of
                true ->
                    ((R2 >= 0) andalso (R2 < 30) andalso (not ((Sh band xav_bit(R2)) =:= 0)));
                false -> nil
            end
    end,
    case (not (al_truthy(H1) orelse al_truthy(H2))) of
        true -> SoOut;
        false ->
            Db = xav_a64_dyn_store_base(Ins),
            case (Db >= 0) of
                true ->
                    Di = xav_a64_dyn_index(Ins),
                    SpHit = ((Db =:= 29) orelse
                        (Db =:= 31) orelse
                        ((Db >= 0) andalso (Db < 31) andalso (not ((Spm band xav_bit(Db)) =:= 0))) orelse
                        (Di =:= 29) orelse
                        (Di =:= 31) orelse
                        ((Di >= 0) andalso (Di < 31) andalso (not ((Spm band xav_bit(Di)) =:= 0)))),
                    TcHit = ((Db =:= 28) orelse
                        ((Db >= 0) andalso (Db < 31) andalso (not ((Tcm band xav_bit(Db)) =:= 0))) orelse
                        (Di =:= 28) orelse
                        ((Di >= 0) andalso (Di < 31) andalso (not ((Tcm band xav_bit(Di)) =:= 0)))),
                    S1 = case al_truthy(SpHit) of
                        true -> xav_a64_sa_sh_set(SoOut, 31, true);
                        false -> SoOut
                    end,
                    case al_truthy(TcHit) of
                        true -> xav_a64_sa_sh_set(S1, 30, true);
                        false -> S1
                    end;
                false ->
                    {values, IsSt, Base, Lo, Hi} = xav_a64_store_span(Ins),
                    case (not al_truthy(IsSt)) of
                        true -> SoOut;
                        false ->
                            HasX = ((Base =:= 29) orelse
                                ((Base =:= 31) andalso (SpRel =< 0)) orelse
                                ((not (SoIn =:= nil orelse SoIn =:= [])) andalso maps:is_key(Base, SoIn))),
                            Xlo = case (Base =:= 29) of
                                true -> Lo;
                                false -> case (Base =:= 31) of
                                    true -> al_wrap((SpRel + Lo));
                                    false -> case al_truthy(HasX) of
                                        true -> al_wrap((maps:get(Base, SoIn, nil) + Lo));
                                        false -> 0
                                    end
                                end
                            end,
                            Xhi = al_wrap((Xlo + al_wrap((Hi - Lo)))),
                            W0 = (Xlo band -8),
                            case (al_truthy(HasX) andalso (Xlo < 0) andalso (W0 >= -1000) andalso (Xhi =< 0)) of
                                true -> S0 = xav_a64_sa_sh_set(SoOut, 32, true),
                                case ((not al_truthy(FpSt)) andalso
                                    ((Op =:= 'stp-off') orelse (Op =:= 'stp-pre')) andalso
                                    ((Xlo band 7) =:= 0)) of
                                    true ->
                                        S1_1 = case al_truthy(H1) of
                                            true -> al_put(S0, al_wrap((8000 + Xlo)), 1);
                                            false -> S0
                                        end,
                                        case (al_truthy(H2) andalso (al_wrap((Xlo + 8)) < 0)) of
                                            true -> al_put(S1_1, al_wrap((8008 + Xlo)), 1);
                                            false -> S1_1
                                        end;
                                    false ->
                                        S1_2 = xav_a64_sa_sh_mark_span(S0, W0, Xhi),
                                        case ((Xlo band 7) =:= 0) of
                                            true -> S1_2;
                                            false -> al_put(S1_2, al_wrap((8000 + Xlo)), 1)
                                        end
                                end;
                                false -> case (al_truthy(HasX) orelse
                                    (Base =:= 31) orelse
                                    ((Base >= 0) andalso (Base < 31) andalso (not ((Spm band xav_bit(Base)) =:= 0)))) of
                                    true -> xav_a64_sa_sh_set(SoOut, 31, true);
                                    false -> case ((Base =:= 28) orelse
                                        ((Base >= 0) andalso (Base < 31) andalso (not ((Tcm band xav_bit(Base)) =:= 0)))) of
                                        true -> xav_a64_sa_sh_set(SoOut, 30, true);
                                        false -> SoOut
                                    end
                                end
                            end
                    end
            end
    end.

%% Mark every GPR written by generic op `ins` as shifted in `so1[395]` when its resulting provenance in `nv` is non-zero.
% local
% -spec xav_a64_sa_sh_gen_loop(integer(), list(), any()) -> any().
xav_a64_sa_sh_gen_loop(W30, Nv, So) ->
    case (W30 =:= 0) of
        true -> So;
        false ->
            R = xav_a64_first_bit(W30, 0),
            V = xav_a64_p_get(R, al_at(Nv, 0), al_at(Nv, 1), al_at(Nv, 2), al_at(Nv, 3), al_at(Nv, 4), al_at(Nv, 5)),
            xav_a64_sa_sh_gen_loop(
                (W30 band al_wrap((W30 - 1))),
                Nv,
                case (V =:= 0) of
                    true -> So;
                    false -> xav_a64_sa_sh_set(So, R, true)
                end
            )
    end.

%% Compute `(values so1 acc1 xk1)` for the `else` generic-instruction arm of `xav-a64-sa-blk-step`.
% -spec xav_a64_sa_blk_gen_post(atom(), list(), list(), integer(), boolean(), any(), integer(), list(), integer(), integer(), integer(), integer(), integer(), list()) -> any().
xav_a64_sa_blk_gen_post(Op, Ins, Imap, I, IsRo, SpOff, SpRel, Nv, St1, Tr1, Pk, Vb0, X0k, Acc) ->
    StM = ((St1 band 1023) bor case ((St1 band 2048) =:= 0) of
    true -> 0;
    false -> 512
end),
    TrM = case ((St1 band 2048) =:= 0) of
        true -> Tr1;
        false -> (Tr1 bor 4294967296)
    end,
    Acc0a = case (Pk =:= 2) of
        true -> xav_a64_sa_oc_record(Acc, 1, Vb0);
        false -> Acc
    end,
    Acc0 = case (StM =:= 0) of
        true -> Acc0a;
        false -> al_put(Acc0a, 5, (al_at(Acc0a, 5) bor StM))
    end,
    Acc1 = case (TrM =:= 0) of
        true -> Acc0;
        false -> al_put(Acc0, 7, xav_a64_sa_tr_or(al_at(Acc0, 7), TrM))
    end,
    So0 = xav_a64_sa_step_u8idx(
        Op,
        Ins,
        SpOff,
        case al_truthy(IsRo) of
            true -> xav_a64_sa_step_ro_ubnd(Op, Ins, Imap, I, SpOff, al_at(Nv, 15));
            false -> al_at(Nv, 15)
        end
    ),
    So1 = xav_a64_sa_sh_generic(Op, Ins, SpRel, al_at(Nv, 9), al_at(Nv, 10), SpOff, So0, Nv),
    Xk1 = case ((xav_a64_gpr_write_mask(Ins) band 1) =:= 0) of
        true -> X0k;
        false -> -281474976710657
    end,
    {values, So1, Acc1, Xk1}.

%% Track shifted-pointer state across generic `step-generic` instructions (`madd`, `fmov-xd`, `ldr-rx`, `stp-pre`, etc.).
% -spec xav_a64_sa_sh_generic(atom(), list(), integer(), integer(), integer(), any(), any(), list()) -> any().
xav_a64_sa_sh_generic(Op, Ins, SpRel, Spm, Tcm, SoIn, SoOut, Nv) ->
    S1 = xav_a64_sa_sh_store(Op, Ins, SpRel, Spm, Tcm, SoIn, SoOut),
    W30 = (xav_a64_gpr_write_mask(Ins) band 1073741823),
    case (W30 =:= 0) of
        true -> S1;
        false -> xav_a64_sa_sh_gen_loop(W30, Nv, S1)
    end.

%% Compute `x0k` after a 1-source ALU op writing `d` from `sr` (propagating `sp-off[390]` on `mov-rr 0 1` across blocks).
% -spec xav_a64_sa_alu1_x0k(atom(), integer(), any(), list(), integer(), any(), integer()) -> integer().
xav_a64_sa_alu1_x0k(Op, D, Sr, Imap, I, SpOff, X0k) ->
    case (not (D =:= 0)) of
        true -> X0k;
        false -> case ((Op =:= 'mov-rr') andalso
            (Sr =:= 1) andalso
            (not (SpOff =:= nil orelse SpOff =:= [])) andalso
            maps:is_key(390, SpOff)) of
            true -> maps:get(390, SpOff, nil);
            false -> case ((Op =:= 'mov-rr') andalso al_truthy(fixnump(Sr)) andalso (Sr >= 0) andalso (Sr < 30)) of
                true -> xav_a64_sa_find_k48(
                    Imap,
                    al_wrap((I - 1)),
                    case (al_wrap((I - 12)) > 0) of
                        true -> al_wrap((I - 12));
                        false -> 0
                    end,
                    Sr
                );
                false -> -281474976710657
            end
        end
    end.

%% Resolve `x1` error-discriminant `x0` constant at `ret`: direct `x0k`, else `sp-off[391]` when `(391, 392, 393=0)` covers `x1`.
% -spec xav_a64_sa_ret_errk(integer(), any()) -> integer().
xav_a64_sa_ret_errk(X0k, SpOff) ->
    case al_truthy(xav_a64_k48_p(X0k)) of
        true -> X0k;
        false -> case ((not (SpOff =:= nil orelse SpOff =:= [])) andalso
            maps:is_key(391, SpOff) andalso
            maps:is_key(392, SpOff) andalso
            (al_map_get_or(SpOff, 393, 1) =:= 0) andalso
            (not ((maps:get(392, SpOff, nil) band 2) =:= 0))) of
            true -> maps:get(391, SpOff, nil);
            false -> X0k
        end
    end.

%% Track shifted-pointer state across a memory load `(ldur-x/ldp d rb off)`: exact `[x29+off]` frame reloads check
%% per-slot `8000+off` (and overlapping aligned words, or bit 31), unknown stack checks bits 31|32, TC checks bit 30,
%% and heap loads always mark `d` shifted.
% -spec xav_a64_sa_sh_load_mem(any(), any(), integer(), integer(), integer(), integer(), integer(), any(), any()) -> any().
xav_a64_sa_sh_load_mem(D, Rb, Off, V, SpRel, Spm, Tcm, SoIn, SoOut) ->
    case ((not al_truthy(fixnump(D))) orelse (D < 0) orelse (D >= 30) orelse (V =:= 0)) of
        true -> SoOut;
        false ->
            Sh = case (SoIn =:= nil orelse SoIn =:= []) of
                true -> 0;
                false -> al_map_get_or(SoIn, 395, 0)
            end,
            HasX = case (Rb =:= 29) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case ((Rb =:= 31) andalso (SpRel =< 0)) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (not (SoIn =:= nil orelse SoIn =:= [])) of
                                true ->
                                    case al_truthy(fixnump(Rb)) of true -> maps:is_key(Rb, SoIn); false -> nil end;
                                false -> nil
                            end
                    end
            end,
            case al_truthy(HasX) of
                true -> Xlo = case (Rb =:= 29) of
                    true -> Off;
                    false -> case (Rb =:= 31) of
                        true -> al_wrap((SpRel + Off));
                        false -> al_wrap((maps:get(Rb, SoIn, nil) + Off))
                    end
                end,
                W0 = (Xlo band -8),
                case ((not ((Sh band 2147483648) =:= 0)) orelse
                    ((not (SoIn =:= nil orelse SoIn =:= [])) andalso
                        (((Xlo < 0) andalso (Xlo >= -1000) andalso maps:is_key(al_wrap((8000 + Xlo)), SoIn)) orelse
                            ((W0 < 0) andalso (W0 >= -1000) andalso maps:is_key(al_wrap((8000 + W0)), SoIn)) orelse
                            ((not ((Xlo band 7) =:= 0)) andalso
                                (al_wrap((W0 + 8)) < 0) andalso
                                (al_wrap((W0 + 8)) >= -1000) andalso
                                maps:is_key(al_wrap((8008 + W0)), SoIn))))) of
                    true -> xav_a64_sa_sh_set(SoOut, D, true);
                    false -> SoOut
                end;
                false -> case ((Rb =:= 31) orelse
                    (al_truthy(fixnump(Rb)) andalso
                        (Rb >= 0) andalso
                        (Rb < 31) andalso
                        (not ((Spm band xav_bit(Rb)) =:= 0)))) of
                    true -> case (not ((Sh band 6442450944) =:= 0)) of
                        true -> xav_a64_sa_sh_set(SoOut, D, true);
                        false -> SoOut
                    end;
                    false -> case ((Rb =:= 28) orelse
                        (al_truthy(fixnump(Rb)) andalso
                            (Rb >= 0) andalso
                            (Rb < 31) andalso
                            (not ((Tcm band xav_bit(Rb)) =:= 0)))) of
                        true -> case (not ((Sh band 1073741824) =:= 0)) of
                            true -> xav_a64_sa_sh_set(SoOut, D, true);
                            false -> SoOut
                        end;
                        false -> xav_a64_sa_sh_set(SoOut, D, true)
                    end
                end
            end
    end.

%% Collect return-GPR shifted bits `0..7` for `r` in `ret-m` with both `sp-off[395]` bit `r` and non-zero provenance.
% local
% -spec xav_a64_sa_ret_sh_loop(integer(), integer(), integer(), integer(), integer(), integer()) -> integer().
xav_a64_sa_ret_sh_loop(R, RetM, Sh, P0, P1, Acc) ->
    case (R >= 8) of
        true -> Acc;
        false ->
            Rb = xav_bit(R),
            Hit = ((not ((RetM band Rb) =:= 0)) andalso
                (not ((Sh band Rb) =:= 0)) andalso
                (not (xav_a64_p_get(R, P0, P1, 0, 0, 0, 0) =:= 0))),
            xav_a64_sa_ret_sh_loop(
                al_wrap((R + 1)),
                RetM,
                Sh,
                P0,
                P1,
                case al_truthy(Hit) of
                    true -> (Acc bor Rb);
                    false -> Acc
                end
            )
    end.

%% Compute `sv[8]` bits `40..48` (`ret-sh-gpr` + `ret-sh-tc`) for a `ret` instruction.
% -spec xav_a64_sa_ret_sh_bits(integer(), integer(), any(), any(), integer()) -> integer().
xav_a64_sa_ret_sh_bits(P0, P1, Tc, SpOff, RetM) ->
    Sh = case (SpOff =:= nil orelse SpOff =:= []) of
        true -> 0;
        false -> al_map_get_or(SpOff, 395, 0)
    end,
    case (Sh =:= 0) of
        true -> 0;
        false ->
            G = xav_a64_sa_ret_sh_loop(0, RetM, Sh, P0, P1, 0),
            Tcb = case ((not ((Sh band 1073741824) =:= 0)) andalso (not (xav_a64_sa_tc_out(Tc) =:= 0))) of
                true -> 256;
                false -> 0
            end,
            al_wrap(((G bor Tcb) bsl 40))
    end.

%% OR `bits` into `acc[8]` when non-zero (returns `acc` unchanged when `bits == 0`).
% -spec xav_a64_sa_acc_sh(list(), integer()) -> list().
xav_a64_sa_acc_sh(Acc, Bits) ->
    case (Bits =:= 0) of
        true -> Acc;
        false -> al_put(Acc, 8, (al_at(Acc, 8) bor Bits))
    end.

%% Loop over return GPRs `0..7` marking `r` shifted when callee shifted `x_r` or returned a caller-shifted input.
% local
% -spec xav_a64_sa_call_ret_sh_loop(integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> integer().
xav_a64_sa_call_ret_sh_loop(R, Rsh, ShIn, G0, G1, Np0, Np1, Acc) ->
    case (R >= 8) of
        true -> Acc;
        false ->
            Rb = xav_bit(R),
            Npr = xav_a64_p_get(R, Np0, Np1, 0, 0, 0, 0),
            Hit = case (not (Npr =:= 0)) of
                true ->
                    case (not ((Rsh band Rb) =:= 0)) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            begin
                                Dep = case (R < 5) of
                                    true -> ((G0 bsr (al_wrap((R * 10)) band 63)) band 1023);
                                    false -> ((G1 bsr (al_wrap((al_wrap((R - 5)) * 10)) band 63)) band 1023)
                                end,
                                (not ((Dep band ShIn) =:= 0))
                            end
                    end;
                false -> nil
            end,
            xav_a64_sa_call_ret_sh_loop(
                al_wrap((R + 1)),
                Rsh,
                ShIn,
                G0,
                G1,
                Np0,
                Np1,
                case al_truthy(Hit) of
                    true -> (Acc bor Rb);
                    false -> Acc
                end
            )
    end.

%% Compute 9-bit post-call shifted mask (`0..7` = return GPRs, bit `8` = TC-out) across a direct, tail, or `rt_*` call.
% -spec xav_a64_sa_call_ret_sh(any(), integer(), any(), integer(), integer(), any()) -> integer().
xav_a64_sa_call_ret_sh(Sv, RtPm, SpOff, Np0, Np1, Ntc) ->
    case (not (is_tuple(Sv) andalso element(1, Sv) =:= al_vec)) of
        true ->
            case ((not (RtPm =:= 0)) andalso (not ((Np0 band 4095) =:= 0))) of
                true -> 1;
                false -> 0
            end;
        false ->
            Sh0 = case (SpOff =:= nil orelse SpOff =:= []) of
                true -> 0;
                false -> al_map_get_or(SpOff, 395, 0)
            end,
            ShIn = ((Sh0 band 255) bor case ((Sh0 band 1073741824) =:= 0) of
    true -> 0;
    false -> 768
end),
            Rsh = case (al_len(Sv) >= 9) of
                true -> ((al_at(Sv, 8) bsr 40) band 511);
                false -> 0
            end,
            case ((Rsh =:= 0) andalso (ShIn =:= 0)) of
                true -> 0;
                false ->
                    G = xav_a64_sa_call_ret_sh_loop(0, Rsh, ShIn, al_at(Sv, 1), al_at(Sv, 2), Np0, Np1, 0),
                    TcoDep = ((al_at(Sv, 5) bsr 10) band 1023),
                    Tcb = case ((not (xav_a64_sa_tc_out(Ntc) =:= 0)) andalso
                        ((not ((Rsh band 256) =:= 0)) orelse (not ((TcoDep band ShIn) =:= 0)))) of
                        true -> 256;
                        false -> 0
                    end,
                    (G bor Tcb)
            end
    end.

%% Apply 9-bit post-call shifted mask `out-sh` into `so[395]` (bits `0..7` directly; bit `8` sets spilled-shift bit 30).
% -spec xav_a64_sa_sh_apply_call(any(), integer()) -> any().
xav_a64_sa_sh_apply_call(So, OutSh) ->
    case (OutSh =:= 0) of
        true -> So;
        false ->
            M = ((OutSh band 255) bor case ((OutSh band 256) =:= 0) of
    true -> 0;
    false -> 1073741824
end),
            Cur = case (So =:= nil orelse So =:= []) of
                true -> 0;
                false -> al_map_get_or(So, 395, 0)
            end,
            Nv = (Cur bor M),
            case (Nv =:= Cur) of
                true -> So;
                false ->
                    al_put(case (So =:= nil orelse So =:= []) of
    true -> #{};
    false -> So
end, 395, Nv)
            end
    end.

%% Classify whether `(ldur-x d rb off)` cleanly reads a string length (`1`) or guarded tag-5 vector length (`2`), else `0`.
%% Rejects shifted bases (`sp-off[395]`), frame/TC bases, and locally generated non-object static addresses (`v0 & 1024`).
% -spec xav_a64_sa_str_len_ld_k(atom(), integer(), any(), integer(), xai_str_int_map(), integer(), integer(), any(), list(), integer()) -> integer().
xav_a64_sa_str_len_ld_k(Op, Off, Rb, V0, Xlens, Spm, Tcm, SpOff, Imap, Idx) ->
    case (not ((Op =:= 'ldur-x') andalso
        al_truthy(fixnump(Rb)) andalso
        (Rb >= 0) andalso
        (Rb < 28) andalso
        (((Spm bor Tcm) band xav_bit(Rb)) =:= 0) andalso
        ((SpOff =:= nil orelse SpOff =:= []) orelse (not maps:is_key(Rb, SpOff))) andalso
        (not al_truthy(xav_a64_sa_reg_shifted_p(SpOff, Rb))))) of
        true -> 0;
        false ->
            GenP = (not ((V0 band 1024) =:= 0)),
            Bc = case (SpOff =:= nil orelse SpOff =:= []) of
                true -> 0;
                false -> al_map_get_or(SpOff, al_wrap((300 + Rb)), 0)
            end,
            case ((Off =:= 6) andalso
                (al_len(Xlens) > 0) andalso
                ((not al_truthy(GenP)) orelse al_truthy(xav_a64_sa_str_base_mark_p(Bc)))) of
                true -> 1;
                false -> case ((Off =:= 3) andalso
                    (Idx > 5) andalso
                    al_truthy(xav_a64_sa_vec_len_guard_p(
                        Imap,
                        al_wrap((Idx - 1)),
                        case (al_wrap((Idx - 24)) > 0) of
                            true -> al_wrap((Idx - 24));
                            false -> 0
                        end,
                        Rb,
                        nil
                    )) andalso
                    ((not al_truthy(GenP)) orelse al_truthy(xav_a64_sa_vec_base_mark_p(Bc)))) of
                    true -> 2;
                    false -> 0
                end
            end
    end.

%% Record object-cleansed parameter bits (`1`: `oc-str` bits 0..9; `2`: `oc-vec` bits 10..19) into summary slot `acc[8]`.
% -spec xav_a64_sa_oc_record(list(), integer(), integer()) -> list().
xav_a64_sa_oc_record(Acc, OcK, V0) ->
    P = (V0 band 1023),
    case ((OcK =:= 0) orelse (P =:= 0)) of
        true -> Acc;
        false ->
            Bits = case (OcK =:= 1) of
                true -> P;
                false -> al_wrap((P bsl 10))
            end,
            al_put(Acc, 8, (al_at(Acc, 8) bor Bits))
    end.

%% Union all 10-bit parameter dependency lanes packed in summary words `w0` (lanes 0..4) and `w1` (lanes 5..7).
% -spec xav_a64_sa_sum_p10_union(integer(), integer()) -> integer().
xav_a64_sa_sum_p10_union(W0, W1) ->
    A = ((W0 band 1023) bor (((W0 bsr 10) band 1023) bor (((W0 bsr 20) band 1023) bor (((W0 bsr 30) band 1023) bor ((W0 bsr 40) band 1023))))),
    B = ((W1 band 1023) bor (((W1 bsr 10) band 1023) bor ((W1 bsr 20) band 1023))),
    (A bor B).

%% Finalize `res[8]` using the no-cleansing probe summary `rno`, keeping only `oc` params reaching a store or return.
% -spec xav_a64_sa_finalize_oc(list(), list()) -> list().
xav_a64_sa_finalize_oc(Res, Rno) ->
    Oc0 = al_at(Res, 8),
    OcS = (Oc0 band 1023),
    OcV = ((Oc0 bsr 10) band 1023),
    OcAll = (OcS bor OcV),
    Rsh = (Oc0 band 561850441793536),
    OcWr = ((al_at(Rno, 5) band 1023) band OcAll),
    RetG = xav_a64_sa_sum_p10_union(al_at(Rno, 1), al_at(Rno, 2)),
    RetF = (xav_a64_sa_sum_p10_union(al_at(Rno, 3), al_at(Rno, 4)) bor ((al_at(Rno, 5) bsr 20) band 1023)),
    RetTc = ((al_at(Rno, 5) bsr 10) band 1023),
    OcRet = ((RetG bor (RetF bor RetTc)) band OcAll),
    Keep = (OcWr bor OcRet),
    Rfp = case ((RetF band OcAll) =:= 0) of
        true -> 0;
        false -> 562949953421312
    end,
    Rtc = case ((RetTc band OcAll) =:= 0) of
        true -> 0;
        false -> 1125899906842624
    end,
    Oc1 = ((OcS band Keep) bor (al_wrap(((OcV band Keep) bsl 10)) bor (al_wrap((OcWr bsl 20)) bor (al_wrap((OcRet bsl 30)) bor (Rsh bor (Rfp bor Rtc)))))),
    case (Oc1 =:= Oc0) of
        true -> Res;
        false -> al_put(Res, 8, Oc1)
    end.

%% Fold `oc` from callee `sv[8]` across caller args `k..7` in summary pass, returning `(values bwr bret ns nv)`.
% local
% -spec xav_a64_sa_call_oc_loop(integer(), integer(), integer(), integer(), integer(), integer(), integer(), any(), boolean(), integer(), integer(), integer(), integer()) -> {integer(), integer(), integer(), integer()}.
xav_a64_sa_call_oc_loop(K, OcS, OcV, OcWr, OcRet, P0, P1, SpOff, NoOc, Bwr, Bret, Ns, Nv) ->
    case (K >= 8) of
        true -> {values, Bwr, Bret, Ns, Nv};
        false ->
            Kb = xav_bit(K),
            InS = (not ((OcS band Kb) =:= 0)),
            InV = (not ((OcV band Kb) =:= 0)),
            InWr = (not ((OcWr band Kb) =:= 0)),
            InRet = (not ((OcRet band Kb) =:= 0)),
            case (not ((al_truthy(InS) orelse al_truthy(InV)) andalso (al_truthy(InWr) orelse al_truthy(InRet)))) of
                true ->
                    xav_a64_sa_call_oc_loop(
                        al_wrap((K + 1)),
                        OcS,
                        OcV,
                        OcWr,
                        OcRet,
                        P0,
                        P1,
                        SpOff,
                        NoOc,
                        Bwr,
                        Bret,
                        Ns,
                        Nv
                    );
                false ->
                    Pk = xav_a64_p_get(K, P0, P1, 0, 0, 0, 0),
                    P10 = (Pk band 1023),
                    GenP = (not ((Pk band 1024) =:= 0)),
                    Ck = case (SpOff =:= nil orelse SpOff =:= []) of
                        true -> 0;
                        false -> al_map_get_or(SpOff, al_wrap((300 + K)), 0)
                    end,
                    GenBad = case al_truthy(GenP) of
                        true ->
                            case case al_truthy(InS) of true -> (not al_truthy(xav_a64_sa_str_base_mark_p(Ck))); false -> nil end of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case al_truthy(InV) of true -> (not al_truthy(xav_a64_sa_vec_base_mark_p(Ck))); false -> nil end
                            end;
                        false -> nil
                    end,
                    ShP = case (not (P10 =:= 0)) of
                        true ->
                            case NoOc of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    xav_a64_sa_reg_shifted_p(SpOff, K)
                            end;
                        false -> nil
                    end,
                    Bk = (case al_truthy(GenBad) of
    true -> 1024;
    false -> 0
end bor case al_truthy(ShP) of
    true -> P10;
    false -> 0
end),
                    Bwr1 = case al_truthy(InWr) of
                        true -> (Bwr bor (Bk band 1023));
                        false -> Bwr
                    end,
                    Bret1 = case al_truthy(InRet) of
                        true -> (Bret bor Bk);
                        false -> Bret
                    end,
                    Ns1 = case ((not al_truthy(NoOc)) andalso al_truthy(InS) andalso (not al_truthy(ShP))) of
                        true -> (Ns bor P10);
                        false -> Ns
                    end,
                    Nv1 = case ((not al_truthy(NoOc)) andalso al_truthy(InV) andalso (not al_truthy(ShP))) of
                        true -> (Nv bor P10);
                        false -> Nv
                    end,
                    xav_a64_sa_call_oc_loop(
                        al_wrap((K + 1)),
                        OcS,
                        OcV,
                        OcWr,
                        OcRet,
                        P0,
                        P1,
                        SpOff,
                        NoOc,
                        Bwr1,
                        Bret1,
                        Ns1,
                        Nv1
                    )
            end
    end.

%% Propagate callee `sv[8]` object-cleansing contract in summary pass, scoping store/return taint strictly to `oc-wr`/`oc-ret`.
% -spec xav_a64_sa_call_oc(any(), integer(), integer(), integer(), integer(), integer(), any(), any(), integer(), integer(), integer(), integer(), any(), boolean(), list()) -> {integer(), integer(), integer(), integer(), {xai_int_int_map(), integer()} | nil, list()}.
xav_a64_sa_call_oc(Sv, P0, P1, Fp0, Fp1, Fph, Tc, SpOff, Np0, Np1, Nfp0, Nfp1, Ntc, NoOc, Acc) ->
    case (not ((is_tuple(Sv) andalso element(1, Sv) =:= al_vec) andalso
        (al_len(Sv) >= 9) andalso
        (not ((al_at(Sv, 8) band 1048575) =:= 0)))) of
        true -> {values, Np0, Np1, Nfp0, Nfp1, Ntc, Acc};
        false ->
            Oc = al_at(Sv, 8),
            OcS = (Oc band 1023),
            OcV = ((Oc bsr 10) band 1023),
            OcWr = ((Oc bsr 20) band 1023),
            OcRet = ((Oc bsr 30) band 1023),
            OcEff = (OcWr bor OcRet),
            case (OcEff =:= 0) of
                true -> {values, Np0, Np1, Nfp0, Nfp1, Ntc, Acc};
                false ->
                    {values, Bwr0, Bret0, Ns0, Nv0} = xav_a64_sa_call_oc_loop(0, OcS, OcV, OcWr, OcRet, P0, P1, SpOff, NoOc, 0, 0, 0, 0),
                    FpIn = case ((not ((OcEff band 256) =:= 0)) andalso
                        ((not (Fp0 =:= 0)) orelse (not (Fp1 =:= 0)) orelse (not (Fph =:= 0)))) of
                        true -> xav_a64_fp_caller_union(Fp0, Fp1, Fph);
                        false -> 0
                    end,
                    TcIn = case (not ((OcEff band 512) =:= 0)) of
                        true -> xav_a64_sa_tc_out(Tc);
                        false -> 0
                    end,
                    TcP10 = (TcIn band 1023),
                    TcSh = case (not (TcP10 =:= 0)) of
                        true ->
                            case NoOc of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    ((not (SpOff =:= nil orelse SpOff =:= [])) andalso
                                        (not ((al_map_get_or(SpOff, 395, 0) band 1073741824) =:= 0)))
                            end;
                        false -> nil
                    end,
                    TcBad = ((TcIn band 1024) bor case al_truthy(TcSh) of
    true -> TcP10;
    false -> 0
end),
                    Ns = case ((not al_truthy(NoOc)) andalso (not al_truthy(TcSh)) andalso (not ((OcS band 512) =:= 0))) of
                        true -> (Ns0 bor TcP10);
                        false -> Ns0
                    end,
                    Nv = case ((not al_truthy(NoOc)) andalso (not al_truthy(TcSh)) andalso (not ((OcV band 512) =:= 0))) of
                        true -> (Nv0 bor TcP10);
                        false -> Nv0
                    end,
                    Bwr = (Bwr0 bor (case ((OcWr band 256) =:= 0) of
    true -> 0;
    false -> (FpIn band 1023)
end bor case ((OcWr band 512) =:= 0) of
    true -> 0;
    false -> (TcBad band 1023)
end)),
                    Bret = (Bret0 bor (case ((OcRet band 256) =:= 0) of
    true -> 0;
    false -> FpIn
end bor case ((OcRet band 512) =:= 0) of
    true -> 0;
    false -> TcBad
end)),
                    P5 = case (Bret =:= 0) of
                        true -> 0;
                        false -> (Bret bor (al_wrap((Bret bsl 12)) bor (al_wrap((Bret bsl 24)) bor (al_wrap((Bret bsl 36)) bor al_wrap((Bret bsl 48))))))
                    end,
                    P3 = case (Bret =:= 0) of
                        true -> 0;
                        false -> (Bret bor (al_wrap((Bret bsl 12)) bor al_wrap((Bret bsl 24))))
                    end,
                    T0 = case (Bret =:= 0) of
                        true -> Np0;
                        false -> (Np0 bor P5)
                    end,
                    T1 = case (Bret =:= 0) of
                        true -> Np1;
                        false -> (Np1 bor P3)
                    end,
                    Tfp0 = case ((not (Bret =:= 0)) andalso (not ((Oc band 562949953421312) =:= 0))) of
                        true -> (Nfp0 bor P5);
                        false -> Nfp0
                    end,
                    Tfp1 = case ((not (Bret =:= 0)) andalso (not ((Oc band 562949953421312) =:= 0))) of
                        true -> (Nfp1 bor P3);
                        false -> Nfp1
                    end,
                    Ttc = case ((not (Bret =:= 0)) andalso (not ((Oc band 1125899906842624) =:= 0))) of
                        true -> xav_a64_sa_tc_or_unk(Ntc, Bret);
                        false -> Ntc
                    end,
                    Acc0 = case (Bwr =:= 0) of
                        true -> Acc;
                        false -> al_put(Acc, 5, (al_at(Acc, 5) bor Bwr))
                    end,
                    Noc = case al_truthy(NoOc) of
                        true -> 0;
                        false -> (Ns bor al_wrap((Nv bsl 10)))
                    end,
                    Acc1 = case (Noc =:= 0) of
                        true -> Acc0;
                        false -> al_put(Acc0, 8, (al_at(Acc0, 8) bor Noc))
                    end,
                    {values, T0, T1, Tfp0, Tfp1, Ttc, Acc1}
            end
    end.

%% Compute bitmask of caller inputs `0..9` violating callee `sv[8]` unshifted static-object cleansing contract in main pass.
% local
% -spec xav_a64_sa_oc_bad_loop(integer(), integer(), integer(), integer(), xai_int_int_map(), integer()) -> integer().
xav_a64_sa_oc_bad_loop(K, Sa8, OcS, OcV, Consts, Bad) ->
    case (K >= 8) of
        true -> Bad;
        false ->
            Kb = xav_bit(K),
            case ((Sa8 band Kb) =:= 0) of
                true -> xav_a64_sa_oc_bad_loop(al_wrap((K + 1)), Sa8, OcS, OcV, Consts, Bad);
                false ->
                    Ck = al_map_get_or(Consts, K, 0),
                    Fail = (((not ((OcS band Kb) =:= 0)) andalso (not al_truthy(xav_a64_sa_str_base_mark_p(Ck)))) orelse
                        ((not ((OcV band Kb) =:= 0)) andalso (not al_truthy(xav_a64_sa_vec_base_mark_p(Ck))))),
                    xav_a64_sa_oc_bad_loop(
                        al_wrap((K + 1)),
                        Sa8,
                        OcS,
                        OcV,
                        Consts,
                        case al_truthy(Fail) of
                            true -> (Bad bor Kb);
                            false -> Bad
                        end
                    )
            end
    end.

%% Non-zero mask of caller inputs violating `sv[8]` object-cleansing contract (0 when satisfied or `sv[8] == 0`).
% -spec xav_a64_sa_oc_bad_mask(any(), list(), integer(), integer(), integer()) -> integer().
xav_a64_sa_oc_bad_mask(Sv, St, Sa8, Fsa, Tcin) ->
    case (not ((is_tuple(Sv) andalso element(1, Sv) =:= al_vec) andalso
        (al_len(Sv) >= 9) andalso
        (not ((al_at(Sv, 8) band 1048575) =:= 0)))) of
        true -> 0;
        false ->
            Oc = al_at(Sv, 8),
            OcS = (Oc band 1023),
            OcV = ((Oc bsr 10) band 1023),
            OcAll = (OcS bor OcV),
            B0 = xav_a64_sa_oc_bad_loop(0, Sa8, OcS, OcV, al_at(St, 13), 0),
            B1 = case ((not (Fsa =:= 0)) andalso (not ((OcAll band 256) =:= 0))) of
                true -> (B0 bor 256);
                false -> B0
            end,
            case ((not (Tcin =:= 0)) andalso (not ((OcAll band 512) =:= 0))) of
                true -> (B1 bor 512);
                false -> B1
            end
    end.

%% Effective store-sink mask of `sv` in `xav-a64-sa-param-store-err`: adds `oc` violation bits strictly within `oc-wr`.
% -spec xav_a64_sa_oc_hit(any(), list(), integer(), integer(), integer(), integer()) -> integer().
xav_a64_sa_oc_hit(Sv, St, Sa8, Fsa, TcinOc, Hit0) ->
    case (not (Hit0 =:= 0)) of
        true -> Hit0;
        false ->
            OcW = case ((is_tuple(Sv) andalso element(1, Sv) =:= al_vec) andalso (al_len(Sv) >= 9)) of
                true -> ((al_at(Sv, 8) bsr 20) band 1023);
                false -> 0
            end,
            case (OcW =:= 0) of
                true -> 0;
                false -> (xav_a64_sa_oc_bad_mask(Sv, St, Sa8, Fsa, TcinOc) band OcW)
            end
    end.

%% Fail-closed return taint override for `xav-a64-call-sa-pack` when caller violates an `oc-ret` lane of callee `sv[8]`.
% -spec xav_a64_sa_oc_pack(any(), list(), integer(), integer(), integer(), integer()) -> integer().
xav_a64_sa_oc_pack(Sv, St, Sa8, Fsa, Tcin, Pack) ->
    case (not ((is_tuple(Sv) andalso element(1, Sv) =:= al_vec) andalso (al_len(Sv) >= 9))) of
        true -> Pack;
        false ->
            Oc = al_at(Sv, 8),
            OcRet = ((Oc bsr 30) band 1023),
            case (OcRet =:= 0) of
                true -> Pack;
                false ->
                    Tcin1 = case ((not ((OcRet band 512) =:= 0)) andalso al_truthy(xav_a64_tcf_has_sa_p(al_at(St, 24)))) of
                        true -> 512;
                        false -> Tcin
                    end,
                    case ((xav_a64_sa_oc_bad_mask(Sv, St, Sa8, Fsa, Tcin1) band OcRet) =:= 0) of
                        true -> Pack;
                        false ->
                            FpB = case ((Oc band 562949953421312) =:= 0) of
                                true -> 0;
                                false -> al_wrap((4294902015 bsl 8))
                            end,
                            TcB = case ((Oc band 1125899906842624) =:= 0) of
                                true -> 0;
                                false -> 1099511627776
                            end,
                            ((Pack band 1152914907537080319) bor (255 bor (FpB bor TcB)))
                    end
            end
    end.

%% Additional indirect-call `clo-stin` bits for an address-taken function `nv` whose `oc` params can reach a store.
% -spec xav_a64_sa_oc_ataken_stin(list()) -> integer().
xav_a64_sa_oc_ataken_stin(Nv) ->
    case (al_len(Nv) >= 9) of
        true -> ((al_at(Nv, 8) bsr 20) band 1023);
        false -> 0
    end.

%% Preserve unshifted `xstr_*` (`-281474976720000`) or vec-object (`-281474976710669`) base marker across CFG merges
%% whenever every tainted incoming edge holds a matching unshifted base marker (clean edges `sa == 0` hold non-static values).
% local
% -spec xav_a64_merge_oc_loop(integer(), integer(), integer(), xai_int_int_map(), xai_int_int_map(), xai_int_int_map()) -> xai_int_int_map().
xav_a64_merge_oc_loop(M, Saa, Sab, Ca, Cb, Acc) ->
    case (M =:= 0) of
        true -> Acc;
        false ->
            R = xav_a64_first_bit(M, 0),
            M1 = (M band al_wrap((M - 1))),
            case maps:is_key(R, Acc) of
                true -> xav_a64_merge_oc_loop(M1, Saa, Sab, Ca, Cb, Acc);
                false ->
                    Rb = xav_bit(R),
                    Ac = ((Saa band Rb) =:= 0),
                    Bc = ((Sab band Rb) =:= 0),
                    Va = al_map_get_or(Ca, R, 0),
                    Vb = al_map_get_or(Cb, R, 0),
                    Nv = case ((al_truthy(Ac) orelse al_truthy(xav_a64_sa_str_base_mark_p(Va))) andalso
                        (al_truthy(Bc) orelse al_truthy(xav_a64_sa_str_base_mark_p(Vb)))) of
                        true -> -281474976720000;
                        false -> case ((al_truthy(Ac) orelse al_truthy(xav_a64_sa_vec_base_mark_p(Va))) andalso
                            (al_truthy(Bc) orelse al_truthy(xav_a64_sa_vec_base_mark_p(Vb)))) of
                            true -> -281474976710669;
                            false -> 0
                        end
                    end,
                    xav_a64_merge_oc_loop(
                        M1,
                        Saa,
                        Sab,
                        Ca,
                        Cb,
                        case (Nv =:= 0) of
                            true -> Acc;
                            false -> al_put(Acc, R, Nv)
                        end
                    )
            end
    end.

%% Merge unshifted static-object base markers into `consts` for tainted registers whose paths are all clean or valid base markers.
% -spec xav_a64_merge_oc_consts(xai_int_int_map(), xai_int_int_map(), xai_int_int_map(), integer(), integer()) -> xai_int_int_map().
xav_a64_merge_oc_consts(C, Ca, Cb, SaA, SaB) ->
    Saa = ((SaA band 1073741823) bor (SaA bsr 30)),
    Sab = ((SaB band 1073741823) bor (SaB bsr 30)),
    M = (Saa bor Sab),
    case (M =:= 0) of
        true -> C;
        false -> xav_a64_merge_oc_loop(M, Saa, Sab, Ca, Cb, C)
    end.

%% Additional indirect-call `clo-gen` bits for an address-taken function `nv` whose `oc` params can reach a return.
% -spec xav_a64_sa_oc_ataken_gen(list()) -> integer().
xav_a64_sa_oc_ataken_gen(Nv) ->
    Oc = case (al_len(Nv) >= 9) of
        true -> al_at(Nv, 8);
        false -> 0
    end,
    OcRet = ((Oc bsr 30) band 1023),
    case (OcRet =:= 0) of
        true -> 0;
        false ->
            (255 bor (case ((Oc band 562949953421312) =:= 0) of
    true -> 0;
    false -> al_wrap((4294902015 bsl 8))
end bor case ((Oc band 1125899906842624) =:= 0) of
    true -> 0;
    false -> 1099511627776
end))
    end.

%% Find the single `(lbl Lbody)` immediately above `idx` (within 6 insts, no call/branch/write to `didx`), returning `(values pos lbl)` or `(values -1 nil)`.
% local
% -spec xav_a64_bcs_bce_find_lbl(list(), integer(), integer(), integer()) -> any().
xav_a64_bcs_bce_find_lbl(Imap, J, Lim, Didx) ->
    case (J < Lim) of
        true -> {values, -1, nil};
        false ->
            Ins = al_at(Imap, J),
            Op = al_car(Ins),
            case (Op =:= lbl) of
                true -> {values, J, xav_i1(Ins)};
                false -> case al_truthy(case Op of
                    AlCase_1 when AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cbz; AlCase_1 =:= 'cbz-far'; AlCase_1 =:= cbnz; AlCase_1 =:= 'cbnz-far'; AlCase_1 =:= tbz; AlCase_1 =:= 'tbz-far'; AlCase_1 =:= tbnz; AlCase_1 =:= 'tbnz-far'; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
                    _ -> nil
                end) of
                    true -> {values, -1, nil};
                    false -> case (not ((xav_a64_gpr_write_mask(Ins) band xav_bit(Didx)) =:= 0)) of
                        true -> {values, -1, nil};
                        false -> xav_a64_bcs_bce_find_lbl(Imap, al_wrap((J - 1)), Lim, Didx)
                    end
                end
            end
    end.

%% True when any instruction in `imap[i..n)` reads `x29` or `sp` (`x31`) as a value operand outside prologue/epilogue
%% (`stp-pre 29 30 31 _`, `mov-rr 29 31`, `mov-rr 31 29`, `add-i/sub-i 31 31 _`), flag-only compares, or dead trap args.
% local
% -spec xav_a64_bcs_frame_esc_p(list(), integer(), integer()) -> boolean().
xav_a64_bcs_frame_esc_p(Imap, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            Vrm = xav_a64_gpr_val_read_mask(Ins),
            case ((Vrm band 2684354560) =:= 0) of
                true -> xav_a64_bcs_frame_esc_p(Imap, al_wrap((I + 1)), N);
                false ->
                    Safe = case ((Op =:= 'stp-pre') andalso
                        (xav_i1(Ins) =:= 29) andalso
                        (xav_i2(Ins) =:= 30) andalso
                        (xav_i3(Ins) =:= 31) andalso
                        (al_wrap((I + 1)) < N) andalso
                        (al_at(Imap, al_wrap((I + 1))) =:= ['mov-rr', 29, 31])) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (Ins =:= ['mov-rr', 29, 31]) of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case (Ins =:= ['mov-rr', 31, 29]) of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            case case al_truthy(case Op of
                                                AlCase_1 when AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'add-i12'; AlCase_1 =:= 'sub-i12' -> true;
                                                _ -> nil
                                            end) of
                                                true ->
                                                    ((xav_i1(Ins) =:= 31) andalso (xav_i2(Ins) =:= 31));
                                                false -> nil
                                            end of
                                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                _ ->
                                                    case case Op of
                                                        AlCase_2 when AlCase_2 =:= 'cmp-r'; AlCase_2 =:= 'cmp-sp'; AlCase_2 =:= 'cmp-i'; AlCase_2 =:= 'cmp-i12'; AlCase_2 =:= 'cmn-i'; AlCase_2 =:= 'cmn-i12'; AlCase_2 =:= 'ccmp-i'; AlCase_2 =:= 'tst-r'; AlCase_2 =:= 'tst-r-lsl'; AlCase_2 =:= 'tst-r-lsr'; AlCase_2 =:= 'tst-r-asr'; AlCase_2 =:= 'tst-bm'; AlCase_2 =:= 'tst-bm0' -> true;
                                                        _ -> nil
                                                    end of
                                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                        _ ->
                                                            case (Op =:= 'mov-rr') of
                                                                true ->
                                                                    case (xav_i2(Ins) =:= 31) of
                                                                        true ->
                                                                            case (al_wrap((I + 1)) < N) of
                                                                                true ->
                                                                                    case (al_car(al_at(Imap, al_wrap((I + 1)))) =:= bl) of
                                                                                        true ->
                                                                                            xav_a64_trap_lbl_p(xav_i1(al_at(Imap, al_wrap((I + 1)))));
                                                                                        false -> nil
                                                                                    end;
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
                    end,
                    case al_truthy(Safe) of
                        true -> xav_a64_bcs_frame_esc_p(Imap, al_wrap((I + 1)), N);
                        false -> true
                    end
            end
    end.

%% True when `ins` may overwrite frame slot `[x29 + off .. x29 + off + 8)` (via `x29` write/overlap or any `sp`-based store).
% local
% -spec xav_a64_bcs_slot_clob_p(list(), integer()) -> boolean().
xav_a64_bcs_slot_clob_p(Ins, Off) ->
    case (not ((xav_a64_gpr_write_mask(Ins) band 536870912) =:= 0)) of
        true -> true;
        false ->
            Db = xav_a64_dyn_store_base(Ins),
            case (Db >= 0) of
                true -> ((Db =:= 29) orelse (Db =:= 31));
                false ->
                    {values, IsSt, Base, Lo, Hi} = xav_a64_store_span(Ins),
                    case al_truthy(IsSt) of
                        true ->
                            ((Base =:= 31) orelse ((Base =:= 29) andalso (Lo < al_wrap((Off + 8))) andalso (Hi > Off)));
                        false -> nil
                    end
            end
    end.

%% True when `ins` neither performs an indirect branch/call nor overwrites `rstr` (or `[x29 + ssl]` when `ssl < 0`).
% local
% -spec xav_a64_bcs_bce_rstr_ok_p(list(), integer(), integer()) -> boolean().
xav_a64_bcs_bce_rstr_ok_p(Ins, Rstr, Ssl) ->
    Op = al_car(Ins),
    case (not (Op =:= br)) of
        true ->
            case (not (Op =:= blr)) of
                true ->
                    case (Ssl < 0) of
                        true -> (not al_truthy(xav_a64_bcs_slot_clob_p(Ins, Ssl)));
                        false -> ((xav_a64_gpr_write_mask(Ins) band xav_bit(Rstr)) =:= 0)
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when every branch in `imap[i..n)` targeting `lbl` originates within one `(lo . hi)` interval in `ranges`.
% local
% -spec xav_a64_bcs_bce_in_ranges_p(integer(), list()) -> boolean().
xav_a64_bcs_bce_in_ranges_p(P, Ranges) ->
    case (Ranges =:= nil orelse Ranges =:= []) of
        true -> nil;
        false -> case ((P >= al_car(al_car(Ranges))) andalso (P < al_cdr(al_car(Ranges)))) of
            true -> true;
            false -> xav_a64_bcs_bce_in_ranges_p(P, al_cdr(Ranges))
        end
    end.

%% Scan `imap[i..n)` ensuring every branch targeting `lbl` comes from an interval in `ranges` (zero direct/indirect side-entry).
% local
% -spec xav_a64_bcs_bce_lbl_closed_p(list(), integer(), integer(), any(), list(), xai_str_int_map(), {any(), any()}) -> boolean().
xav_a64_bcs_bce_lbl_closed_p(Imap, I, N, Lbl, Ranges, L2b, IndBlks) ->
    case ((I =:= 0) andalso
        al_truthy(xav_a64_bcs_ind_hit_p(Imap, al_str(xav_lbl_key(Lbl)), L2b, IndBlks))) of
        true -> nil;
        false -> case (I >= N) of
            true -> true;
            false -> Ins = al_at(Imap, I),
            Op = al_car(Ins),
            Tg = case Op of
                AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= 'b-far' -> xav_i1(Ins);
                AlCase_2 when AlCase_2 =:= bcond; AlCase_2 =:= 'bcond-far'; AlCase_2 =:= cbz; AlCase_2 =:= 'cbz-far'; AlCase_2 =:= cbnz; AlCase_2 =:= 'cbnz-far' -> xav_i2(Ins);
                AlCase_3 when AlCase_3 =:= tbz; AlCase_3 =:= 'tbz-far'; AlCase_3 =:= tbnz; AlCase_3 =:= 'tbnz-far' -> xav_i3(Ins);
                _ -> nil
            end,
            case ((not (Tg =:= nil orelse Tg =:= [])) andalso
                (Tg =:= Lbl) andalso
                (not al_truthy(xav_a64_bcs_bce_in_ranges_p(I, Ranges)))) of
                true -> nil;
                false -> xav_a64_bcs_bce_lbl_closed_p(Imap, al_wrap((I + 1)), N, Lbl, Ranges, L2b, IndBlks)
            end
        end
    end.

%% Scan straight-line backward `imap[j..lim)` from `(ldur-x rl oreg 6)` for exact `(mov-rr rstr oreg)` with no label,
%% call, branch, or intervening write to `rstr` or `oreg`.
% local
% -spec xav_a64_bcs_bce_mov_oreg_p(list(), integer(), integer(), integer(), integer()) -> boolean().
xav_a64_bcs_bce_mov_oreg_p(Imap, J, Lim, Rstr, Oreg) ->
    case (J < Lim) of
        true -> nil;
        false ->
            Ins = al_at(Imap, J),
            Op = al_car(Ins),
            case (Ins =:= ['mov-rr', Rstr, Oreg]) of
                true -> true;
                false -> case al_truthy(case Op of
                    AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cbz; AlCase_1 =:= 'cbz-far'; AlCase_1 =:= cbnz; AlCase_1 =:= 'cbnz-far'; AlCase_1 =:= tbz; AlCase_1 =:= 'tbz-far'; AlCase_1 =:= tbnz; AlCase_1 =:= 'tbnz-far'; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
                    _ -> nil
                end) of
                    true -> nil;
                    false -> case (not ((xav_a64_gpr_write_mask(Ins) band (xav_bit(Rstr) bor xav_bit(Oreg))) =:= 0)) of
                        true -> nil;
                        false -> xav_a64_bcs_bce_mov_oreg_p(Imap, al_wrap((J - 1)), Lim, Rstr, Oreg)
                    end
                end
            end
    end.

%% Scan straight-line backward `imap[j..lim)` from `(ldur-x/ldp-off iv-t 29 off)` for an unchanged save of `iv-t` to
%% `[x29 + off]`, returning the save index or `-1`.
% local
% -spec xav_a64_bcs_bce_find_save(list(), integer(), integer(), integer(), integer(), integer(), integer()) -> integer().
xav_a64_bcs_bce_find_save(Imap, J, Lim, IvT, Off, Rstr, Ssl) ->
    case (J < Lim) of
        true -> -1;
        false ->
            Ins = al_at(Imap, J),
            Op = al_car(Ins),
            case (not al_truthy(xav_a64_bcs_bce_rstr_ok_p(Ins, Rstr, Ssl))) of
                true -> -1;
                false -> case (((Op =:= 'stur-x') orelse (Op =:= 'str-x')) andalso
                    (xav_i2(Ins) =:= 29) andalso
                    (xav_i3(Ins) =:= Off)) of
                    true -> case (xav_i1(Ins) =:= IvT) of
                        true -> J;
                        false -> -1
                    end;
                    false -> case ((Op =:= 'stp-off') andalso (xav_i3(Ins) =:= 29) andalso al_truthy(fixnump(xav_i4(Ins)))) of
                        true -> O0 = al_wrap((8 * xav_i4(Ins))),
                        case (O0 =:= Off) of
                            true -> case (xav_i1(Ins) =:= IvT) of
                                true -> J;
                                false -> -1
                            end;
                            false -> case (al_wrap((O0 + 8)) =:= Off) of
                                true -> case (xav_i2(Ins) =:= IvT) of
                                    true -> J;
                                    false -> -1
                                end;
                                false -> xav_a64_bcs_bce_find_save(Imap, al_wrap((J - 1)), Lim, IvT, Off, Rstr, Ssl)
                            end
                        end;
                        false -> case al_truthy(xav_a64_bcs_slot_clob_p(Ins, Off)) of
                            true -> -1;
                            false -> case al_truthy(case Op of
                                AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cbz; AlCase_1 =:= 'cbz-far'; AlCase_1 =:= cbnz; AlCase_1 =:= 'cbnz-far'; AlCase_1 =:= tbz; AlCase_1 =:= 'tbz-far'; AlCase_1 =:= tbnz; AlCase_1 =:= 'tbnz-far'; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
                                _ -> nil
                            end) of
                                true -> -1;
                                false -> xav_a64_bcs_bce_find_save(Imap, al_wrap((J - 1)), Lim, IvT, Off, Rstr, Ssl)
                            end
                        end
                    end
                end
            end
    end.

%% Scan backward `imap[j..lim)` from a cold backedge's `(add-i iv-t iv-t 8)` to its starting `(lbl Lc)`, ensuring no
%% fallthrough into `Lc`, no `rstr`/`ssl` write, no `br`/`blr`, and no `iv-t` write except verified spill-across-call.
% local
% -spec xav_a64_bcs_bce_cold_prefix(list(), integer(), integer(), integer(), integer(), integer(), boolean()) -> integer().
xav_a64_bcs_bce_cold_prefix(Imap, J, Lim, IvT, Rstr, Ssl, Fesc) ->
    case (J < Lim) of
        true -> -1;
        false ->
            Ins = al_at(Imap, J),
            Op = al_car(Ins),
            case (Op =:= lbl) of
                true -> case ((J >= 1) andalso
                    al_truthy(case al_car(al_at(Imap, al_wrap((J - 1)))) of
                        AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
                        _ -> nil
                    end)) of
                    true -> J;
                    false -> -1
                end;
                false -> case al_truthy(case Op of
                    AlCase_2 when AlCase_2 =:= b; AlCase_2 =:= 'b-far'; AlCase_2 =:= ret; AlCase_2 =:= br; AlCase_2 =:= brk; AlCase_2 =:= blr -> true;
                    _ -> nil
                end) of
                    true -> -1;
                    false -> case (not al_truthy(xav_a64_bcs_bce_rstr_ok_p(Ins, Rstr, Ssl))) of
                        true -> -1;
                        false -> case ((xav_a64_gpr_write_mask(Ins) band xav_bit(IvT)) =:= 0) of
                            true -> xav_a64_bcs_bce_cold_prefix(Imap, al_wrap((J - 1)), Lim, IvT, Rstr, Ssl, Fesc);
                            false -> case ((not al_truthy(Fesc)) andalso
                                (Op =:= 'ldur-x') andalso
                                (xav_i1(Ins) =:= IvT) andalso
                                (xav_i2(Ins) =:= 29) andalso
                                al_truthy(fixnump(xav_i3(Ins))) andalso
                                (xav_i3(Ins) < 0)) of
                                true -> Sv = xav_a64_bcs_bce_find_save(Imap, al_wrap((J - 1)), Lim, IvT, xav_i3(Ins), Rstr, Ssl),
                                case (Sv < 0) of
                                    true -> -1;
                                    false -> xav_a64_bcs_bce_cold_prefix(Imap, al_wrap((Sv - 1)), Lim, IvT, Rstr, Ssl, Fesc)
                                end;
                                false -> case ((not al_truthy(Fesc)) andalso
                                    (Op =:= 'ldp-off') andalso
                                    (xav_i3(Ins) =:= 29) andalso
                                    al_truthy(fixnump(xav_i4(Ins))) andalso
                                    (xav_i4(Ins) < 0) andalso
                                    ((xav_i1(Ins) =:= IvT) orelse (xav_i2(Ins) =:= IvT)) andalso
                                    (not (xav_i1(Ins) =:= xav_i2(Ins)))) of
                                    true -> O0 = al_wrap((8 * xav_i4(Ins))),
                                    Off = case (xav_i1(Ins) =:= IvT) of
                                        true -> O0;
                                        false -> al_wrap((O0 + 8))
                                    end,
                                    Sv_1 = xav_a64_bcs_bce_find_save(Imap, al_wrap((J - 1)), Lim, IvT, Off, Rstr, Ssl),
                                    case (Sv_1 < 0) of
                                        true -> -1;
                                        false -> xav_a64_bcs_bce_cold_prefix(Imap, al_wrap((Sv_1 - 1)), Lim, IvT, Rstr, Ssl, Fesc)
                                    end;
                                    false -> -1
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Scan straight-line backward `imap[j..lim)` from `(ldur-x iv-t 29 off)` for `(add-i iv-t iv-t 8) (stur-x iv-t 29 off)`
%% with no `rstr`/`ssl` write or conflicting store to `[x29 + off]`, returning the `add-i` index or `-1`.
% local
% -spec xav_a64_bcs_bce_slot_step(list(), integer(), integer(), integer(), integer(), integer(), integer()) -> integer().
xav_a64_bcs_bce_slot_step(Imap, J, Lim, IvT, Off, Rstr, Ssl) ->
    case (J < Lim) of
        true -> -1;
        false ->
            Ins = al_at(Imap, J),
            Op = al_car(Ins),
            case (not al_truthy(xav_a64_bcs_bce_rstr_ok_p(Ins, Rstr, Ssl))) of
                true -> -1;
                false -> case (((Op =:= 'stur-x') orelse (Op =:= 'str-x')) andalso
                    (xav_i2(Ins) =:= 29) andalso
                    (xav_i3(Ins) =:= Off)) of
                    true -> case ((xav_i1(Ins) =:= IvT) andalso
                        (J >= 1) andalso
                        (al_at(Imap, al_wrap((J - 1))) =:= ['add-i', IvT, IvT, 8])) of
                        true -> al_wrap((J - 1));
                        false -> -1
                    end;
                    false -> case al_truthy(xav_a64_bcs_slot_clob_p(Ins, Off)) of
                        true -> -1;
                        false -> case al_truthy(case Op of
                            AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cbz; AlCase_1 =:= 'cbz-far'; AlCase_1 =:= cbnz; AlCase_1 =:= 'cbnz-far'; AlCase_1 =:= tbz; AlCase_1 =:= 'tbz-far'; AlCase_1 =:= tbnz; AlCase_1 =:= 'tbnz-far'; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
                            _ -> nil
                        end) of
                            true -> -1;
                            false -> xav_a64_bcs_bce_slot_step(Imap, al_wrap((J - 1)), Lim, IvT, Off, Rstr, Ssl)
                        end
                    end
                end
            end
    end.

%% Scan backward `imap[j..lim)` from a BCE preheader `(b lhdr)` for an exact straight-line `(ldur-x rl r 6) (cmp-i rl k2)
%% (bcond "le" _)` (`k <= k2 < 4096`) length guard on `rstr`, straight-line copied `oreg`, or `[x29+ssl]` with `rstr` unwritten.
% local
% -spec xav_a64_bcs_bce_guard_scan(list(), integer(), integer(), integer(), integer(), integer(), integer()) -> boolean().
xav_a64_bcs_bce_guard_scan(Imap, J, Lim, K, Rstr, Oreg, Ssl) ->
    case (J < Lim) of
        true -> nil;
        false ->
            Ins = al_at(Imap, J),
            Op = al_car(Ins),
            case (not al_truthy(xav_a64_bcs_bce_rstr_ok_p(Ins, Rstr, Ssl))) of
                true -> nil;
                false -> case ((Op =:= bcond) andalso (xav_i1(Ins) =:= "le") andalso (J >= 2)) of
                    true -> C1 = al_at(Imap, al_wrap((J - 1))),
                    C2 = al_at(Imap, al_wrap((J - 2))),
                    case (al_car(C1) =:= 'cmp-i') of
                        true ->
                            case al_truthy(fixnump(xav_i2(C1))) of
                                true ->
                                    case (xav_i2(C1) >= K) of
                                        true ->
                                            case (xav_i2(C1) < 4096) of
                                                true ->
                                                    case (al_car(C2) =:= 'ldur-x') of
                                                        true ->
                                                            case (xav_i1(C2) =:= xav_i1(C1)) of
                                                                true ->
                                                                    case (xav_i3(C2) =:= 6) of
                                                                        true ->
                                                                            case ((Ssl < 0) orelse (not (xav_i1(C2) =:= Rstr))) of
                                                                                true ->
                                                                                    case (Ssl < 0) of
                                                                                        true -> ((J >= 3) andalso (al_at(Imap, al_wrap((J - 3))) =:= ['ldur-x', xav_i2(C2), 29, Ssl]));
                                                                                        false ->
                                                                                            case (xav_i2(C2) =:= Rstr) of
                                                                                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                                                                _ ->
                                                                                                    case (Oreg >= 0) of
                                                                                                        true ->
                                                                                                            case (xav_i2(C2) =:= Oreg) of
                                                                                                                true ->
                                                                                                                    xav_a64_bcs_bce_mov_oreg_p(
                                                                                                                        Imap,
                                                                                                                        al_wrap((J - 3)),
                                                                                                                        case (al_wrap((J - 12)) > 0) of
                                                                                                                            true -> al_wrap((J - 12));
                                                                                                                            false -> 0
                                                                                                                        end,
                                                                                                                        Rstr,
                                                                                                                        Oreg
                                                                                                                    );
                                                                                                                false -> nil
                                                                                                            end;
                                                                                                        false -> nil
                                                                                                    end
                                                                                            end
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
                    false -> case al_truthy(case Op of
                        AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cbz; AlCase_1 =:= 'cbz-far'; AlCase_1 =:= cbnz; AlCase_1 =:= 'cbnz-far'; AlCase_1 =:= tbz; AlCase_1 =:= 'tbz-far'; AlCase_1 =:= tbnz; AlCase_1 =:= 'tbnz-far'; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
                        _ -> nil
                    end) of
                        true -> nil;
                        false -> xav_a64_bcs_bce_guard_scan(Imap, al_wrap((J - 1)), Lim, K, Rstr, Oreg, Ssl)
                    end
                end
            end
    end.

%% True when `imap[0..jb)` has a preheader `(movz didx 0 0) ... (b lhdr)` guarded by `(ldur-x rl r 6) (cmp-i rl k2) (bcond "le" _)`.
% local
% -spec xav_a64_bcs_bce_pre_p(list(), integer(), integer(), integer(), integer(), integer(), integer()) -> boolean().
xav_a64_bcs_bce_pre_p(Imap, Jb, Didx, K, Rstr, Oreg, Ssl) ->
    N = al_len(Imap),
    HasZ0 = case (Jb >= 1) of
        true ->
            case (al_at(Imap, al_wrap((Jb - 1))) =:= [movz, Didx, 0, 0]) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (Jb >= 2) of
                        true ->
                            case (al_at(Imap, al_wrap((Jb - 2))) =:= [movz, Didx, 0, 0]) of
                                true ->
                                    begin
                                        M1 = al_at(Imap, al_wrap((Jb - 1))),
                                        case ((xav_a64_gpr_write_mask(M1) band xav_bit(Didx)) =:= 0) of
                                            true ->
                                                case al_truthy(xav_a64_bcs_bce_rstr_ok_p(M1, Rstr, Ssl)) of
                                                    true ->
                                                        (not al_truthy(case al_car(M1) of
    AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cbz; AlCase_1 =:= 'cbz-far'; AlCase_1 =:= cbnz; AlCase_1 =:= 'cbnz-far'; AlCase_1 =:= tbz; AlCase_1 =:= 'tbz-far'; AlCase_1 =:= tbnz; AlCase_1 =:= 'tbnz-far'; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
    _ -> nil
end));
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
            end;
        false -> nil
    end,
    case ((not al_truthy(HasZ0)) orelse (Jb >= N)) of
        true -> nil;
        false ->
            xav_a64_bcs_bce_guard_scan(
                Imap,
                al_wrap((Jb - 1)),
                case (al_wrap((Jb - 8)) > 0) of
                    true -> al_wrap((Jb - 8));
                    false -> 0
                end,
                K,
                Rstr,
                Oreg,
                Ssl
            )
    end.

%% Scan straight-line backward `imap[j..lim)` from a `bl` (stopping on any label, branch, or write to `iv-t`/`rstr`/`ssl`)
%% for `(add-i iv-t iv-t 8)`, returning its index or `-1`.
% local
% -spec xav_a64_bcs_bce_cs_step(list(), integer(), integer(), integer(), integer(), integer()) -> integer().
xav_a64_bcs_bce_cs_step(Imap, J, Lim, IvT, Rstr, Ssl) ->
    case (J < Lim) of
        true -> -1;
        false ->
            Ins = al_at(Imap, J),
            Op = al_car(Ins),
            case (Ins =:= ['add-i', IvT, IvT, 8]) of
                true -> J;
                false -> case (not al_truthy(xav_a64_bcs_bce_rstr_ok_p(Ins, Rstr, Ssl))) of
                    true -> -1;
                    false -> case al_truthy(case Op of
                        AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cbz; AlCase_1 =:= 'cbz-far'; AlCase_1 =:= cbnz; AlCase_1 =:= 'cbnz-far'; AlCase_1 =:= tbz; AlCase_1 =:= 'tbz-far'; AlCase_1 =:= tbnz; AlCase_1 =:= 'tbnz-far'; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
                        _ -> nil
                    end) of
                        true -> -1;
                        false -> case (not ((xav_a64_gpr_write_mask(Ins) band xav_bit(IvT)) =:= 0)) of
                            true -> -1;
                            false -> xav_a64_bcs_bce_cs_step(Imap, al_wrap((J - 1)), Lim, IvT, Rstr, Ssl)
                        end
                    end
                end
            end
    end.

%% Verify a cold backedge `(b lhdr)` at `imap[k]` computes `didx = (iv_t + 8) >> 3` from an untouched `iv_t` and `rstr`,
%% returning `(values c-start step-pos)` for its cold block or `(values -1 -1)`.
% local
% -spec xav_a64_bcs_bce_back_span(list(), integer(), integer(), integer(), integer(), integer(), boolean()) -> {integer(), integer()}.
xav_a64_bcs_bce_back_span(Imap, K, Didx, IvT, Rstr, Ssl, Fesc) ->
    Sp = case ((K >= 2) andalso (al_at(Imap, al_wrap((K - 1))) =:= [sbfm, Didx, IvT, 3, 63])) of
        true -> al_wrap((K - 2));
        false -> case ((K >= 3) andalso
            (al_at(Imap, al_wrap((K - 1))) =:= ['mov-rr', Didx, IvT]) andalso
            (al_at(Imap, al_wrap((K - 2))) =:= [sbfm, IvT, IvT, 3, 63])) of
            true -> al_wrap((K - 3));
            false -> case ((K >= 4) andalso
                (al_at(Imap, al_wrap((K - 1))) =:= ['mov-rr', Didx, IvT]) andalso
                (al_at(Imap, al_wrap((K - 3))) =:= [sbfm, IvT, IvT, 3, 63]) andalso
                al_truthy(begin
                    M2 = al_at(Imap, al_wrap((K - 2))),
                    case ((xav_a64_gpr_write_mask(M2) band xav_bit(IvT)) =:= 0) of
                        true ->
                            case al_truthy(xav_a64_bcs_bce_rstr_ok_p(M2, Rstr, Ssl)) of
                                true ->
                                    (not al_truthy(case al_car(M2) of
                    AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cbz; AlCase_1 =:= 'cbz-far'; AlCase_1 =:= cbnz; AlCase_1 =:= 'cbnz-far'; AlCase_1 =:= tbz; AlCase_1 =:= 'tbz-far'; AlCase_1 =:= tbnz; AlCase_1 =:= 'tbnz-far'; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
                    _ -> nil
                end));
                                false -> nil
                            end;
                        false -> nil
                    end
                end)) of
                true -> al_wrap((K - 4));
                false -> -1
            end
        end
    end,
    case (Sp < 0) of
        true -> {values, -1, -1};
        false ->
            P = al_at(Imap, Sp),
            StPos = case (P =:= ['add-i', IvT, IvT, 8]) of
                true -> Sp;
                false -> case ((IvT >= 19) andalso
                    (IvT =< 25) andalso
                    (al_car(P) =:= bl) andalso
                    al_truthy(xav_a64_bcs_bce_rstr_ok_p(P, Rstr, Ssl))) of
                    true -> xav_a64_bcs_bce_cs_step(
                        Imap,
                        al_wrap((Sp - 1)),
                        case (al_wrap((Sp - 24)) > 0) of
                            true -> al_wrap((Sp - 24));
                            false -> 0
                        end,
                        IvT,
                        Rstr,
                        Ssl
                    );
                    false -> case ((not al_truthy(Fesc)) andalso
                        (al_car(P) =:= 'ldur-x') andalso
                        (xav_i1(P) =:= IvT) andalso
                        (xav_i2(P) =:= 29) andalso
                        al_truthy(fixnump(xav_i3(P))) andalso
                        (xav_i3(P) < 0)) of
                        true -> xav_a64_bcs_bce_slot_step(
                            Imap,
                            al_wrap((Sp - 1)),
                            case (al_wrap((Sp - 24)) > 0) of
                                true -> al_wrap((Sp - 24));
                                false -> 0
                            end,
                            IvT,
                            xav_i3(P),
                            Rstr,
                            Ssl
                        );
                        false -> -1
                    end
                end
            end,
            case (StPos < 0) of
                true -> {values, -1, -1};
                false ->
                    Cs = xav_a64_bcs_bce_cold_prefix(
                        Imap,
                        al_wrap((StPos - 1)),
                        case (al_wrap((StPos - 120)) > 0) of
                            true -> al_wrap((StPos - 120));
                            false -> 0
                        end,
                        IvT,
                        Rstr,
                        Ssl,
                        Fesc
                    ),
                    case (Cs < 0) of
                        true -> {values, -1, -1};
                        false -> {values, Cs, StPos}
                    end
            end
    end.

%% Scan the inline loop body `imap[p..end)` (`lb-pos + 2 .. bj - 4`): reject any write to `iv-t` (unless exact inline
%% `(add-i iv-t iv-t 8) (sbfm didx iv-t 3 63) (b lhdr)`), any write to `rstr`/`ssl` (except `jb - 1` reload when `ssl < 0`),
%% any `br`/`blr`, and any internal label targeted from outside `[lb-pos .. bj]` or any jump table.
% local
% -spec xav_a64_bcs_bce_body_ok_p(list(), integer(), integer(), integer(), integer(), integer(), any(), integer(), integer(), integer(), integer(), xai_str_int_map(), {any(), any()}) -> boolean().
xav_a64_bcs_bce_body_ok_p(Imap, P, End, LbPos, Bj, Jb, Lhdr, Didx, IvT, Rstr, Ssl, L2b, IndBlks) ->
    case (P >= End) of
        true -> true;
        false ->
            Ins = al_at(Imap, P),
            Op = al_car(Ins),
            case ((Op =:= br) orelse (Op =:= blr)) of
                true -> nil;
                false -> case ((Op =:= lbl) andalso
                    (not al_truthy(xav_a64_bcs_bce_lbl_closed_p(Imap, 0, al_len(Imap), xav_i1(Ins), [al_cons(LbPos, Bj)], L2b, IndBlks)))) of
                    true -> nil;
                    false -> case ((not ((Ssl < 0) andalso (P =:= al_wrap((Jb - 1))))) andalso
                        (not al_truthy(xav_a64_bcs_bce_rstr_ok_p(Ins, Rstr, Ssl)))) of
                        true -> nil;
                        false -> case (not ((xav_a64_gpr_write_mask(Ins) band xav_bit(IvT)) =:= 0)) of
                            true -> case ((al_wrap((P + 2)) < End) andalso
                                (Ins =:= ['add-i', IvT, IvT, 8]) andalso
                                (al_at(Imap, al_wrap((P + 1))) =:= [sbfm, Didx, IvT, 3, 63]) andalso
                                (al_at(Imap, al_wrap((P + 2))) =:= [b, Lhdr])) of
                                true ->
                                    xav_a64_bcs_bce_body_ok_p(
                                        Imap,
                                        al_wrap((P + 3)),
                                        End,
                                        LbPos,
                                        Bj,
                                        Jb,
                                        Lhdr,
                                        Didx,
                                        IvT,
                                        Rstr,
                                        Ssl,
                                        L2b,
                                        IndBlks
                                    );
                                false -> nil
                            end;
                            false -> xav_a64_bcs_bce_body_ok_p(
                                Imap,
                                al_wrap((P + 1)),
                                End,
                                LbPos,
                                Bj,
                                Jb,
                                Lhdr,
                                Didx,
                                IvT,
                                Rstr,
                                Ssl,
                                L2b,
                                IndBlks
                            )
                        end
                    end
                end
            end
    end.

%% Verify every jump into `lhdr` at `lh-pos` initializes `didx = 0` via a BCE preheader or comes from a verified cold
%% backedge block, and ensure every cold block is entered solely from inside the loop body or another cold block pre-step.
% local
% -spec xav_a64_bcs_bce_edges_ok_p(list(), integer(), integer(), any(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), boolean(), list(), xai_str_int_map(), {any(), any()}, boolean()) -> boolean().
xav_a64_bcs_bce_edges_ok_p(Imap, K, N, Lhdr, LhPos, LbPos, Bj, Didx, LimK, Rstr, Oreg, Ssl, IvT, HasPre, Cspans, L2b, IndBlks, Fesc) ->
    case (K >= N) of
        true ->
            case al_truthy(HasPre) of
                true ->
                    begin
                        Allowed = al_cons(al_cons(al_wrap((LbPos + 2)), al_wrap((Bj - 4))), Cspans),
                        xav_list_fold(
                            fun(Ok, Sp) -> case al_truthy(Ok) of
                                    true ->
                                        xav_a64_bcs_bce_lbl_closed_p(Imap, 0, N, xav_i1(al_at(Imap, al_car(Sp))), Allowed, L2b, IndBlks);
                                    false -> nil
                                end end,
                            true,
                            Cspans
                        )
                    end;
                false -> nil
            end;
        false ->
            Ins = al_at(Imap, K),
            Op = al_car(Ins),
            Tg = case Op of
                AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= 'b-far' -> xav_i1(Ins);
                AlCase_2 when AlCase_2 =:= bcond; AlCase_2 =:= 'bcond-far'; AlCase_2 =:= cbz; AlCase_2 =:= 'cbz-far'; AlCase_2 =:= cbnz; AlCase_2 =:= 'cbnz-far' -> xav_i2(Ins);
                AlCase_3 when AlCase_3 =:= tbz; AlCase_3 =:= 'tbz-far'; AlCase_3 =:= tbnz; AlCase_3 =:= 'tbnz-far' -> xav_i3(Ins);
                _ -> nil
            end,
            case ((Tg =:= nil orelse Tg =:= []) orelse (not (Tg =:= Lhdr))) of
                true -> xav_a64_bcs_bce_edges_ok_p(
                    Imap,
                    al_wrap((K + 1)),
                    N,
                    Lhdr,
                    LhPos,
                    LbPos,
                    Bj,
                    Didx,
                    LimK,
                    Rstr,
                    Oreg,
                    Ssl,
                    IvT,
                    HasPre,
                    Cspans,
                    L2b,
                    IndBlks,
                    Fesc
                );
                false -> case ((Op =:= b) andalso
                    (K < LhPos) andalso
                    al_truthy(xav_a64_bcs_bce_pre_p(Imap, K, Didx, LimK, Rstr, Oreg, Ssl))) of
                    true -> xav_a64_bcs_bce_edges_ok_p(
                        Imap,
                        al_wrap((K + 1)),
                        N,
                        Lhdr,
                        LhPos,
                        LbPos,
                        Bj,
                        Didx,
                        LimK,
                        Rstr,
                        Oreg,
                        Ssl,
                        IvT,
                        true,
                        Cspans,
                        L2b,
                        IndBlks,
                        Fesc
                    );
                    false -> case ((Op =:= b) andalso
                        (K >= al_wrap((LbPos + 2))) andalso
                        (K < al_wrap((Bj - 4))) andalso
                        (K >= 2) andalso
                        (al_at(Imap, al_wrap((K - 1))) =:= [sbfm, Didx, IvT, 3, 63]) andalso
                        (al_at(Imap, al_wrap((K - 2))) =:= ['add-i', IvT, IvT, 8])) of
                        true -> xav_a64_bcs_bce_edges_ok_p(
                            Imap,
                            al_wrap((K + 1)),
                            N,
                            Lhdr,
                            LhPos,
                            LbPos,
                            Bj,
                            Didx,
                            LimK,
                            Rstr,
                            Oreg,
                            Ssl,
                            IvT,
                            HasPre,
                            Cspans,
                            L2b,
                            IndBlks,
                            Fesc
                        );
                        false -> case (Op =:= b) of
                            true -> {values, Cs, Stp} = xav_a64_bcs_bce_back_span(Imap, K, Didx, IvT, Rstr, Ssl, Fesc),
                            case (Cs < 0) of
                                true -> nil;
                                false ->
                                    xav_a64_bcs_bce_edges_ok_p(
                                        Imap,
                                        al_wrap((K + 1)),
                                        N,
                                        Lhdr,
                                        LhPos,
                                        LbPos,
                                        Bj,
                                        Didx,
                                        LimK,
                                        Rstr,
                                        Oreg,
                                        Ssl,
                                        IvT,
                                        HasPre,
                                        al_cons(al_cons(Cs, Stp), Cspans),
                                        L2b,
                                        IndBlks,
                                        Fesc
                                    )
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% True when `ldr-rb` at `imap[idx]` lies in a `-O2` loop-versioned BCE fast loop (`0 <= didx <= K < len(rstr)`)
%% entered solely via `(lbl lhdr) (cmp-i didx K) (bcond "le" lbody)` with `+1` tagged IV `iv_t = didx << 3`,
%% `(add-i base rstr 14)` inside the loop body, untouched `rstr`/`iv_t`, and zero direct or jump-table side-entry.
% local
% -spec xav_a64_bcs_bce_loop_p(list(), integer(), integer(), integer(), integer(), integer(), integer(), xai_str_int_map(), {any(), any()}) -> boolean().
xav_a64_bcs_bce_loop_p(Imap, Idx, Jb, Didx, Rstr, Oreg, Ssl, L2b, IndBlks) ->
    {values, LbPos, Lbody} = xav_a64_bcs_bce_find_lbl(
        Imap,
        al_wrap((Idx - 1)),
        case (al_wrap((Idx - 6)) > 0) of
            true -> al_wrap((Idx - 6));
            false -> 0
        end,
        Didx
    ),
    Fesc = xav_a64_bcs_frame_esc_p(Imap, 0, al_len(Imap)),
    case (((Ssl < 0) andalso al_truthy(Fesc)) orelse
        (LbPos < 2) orelse
        (Jb =< LbPos) orelse
        (Jb >= Idx) orelse
        (al_wrap((LbPos + 1)) >= al_len(Imap)) orelse
        (Rstr =:= 18) orelse
        (Rstr =:= Didx) orelse
        (not al_truthy(case al_car(al_at(Imap, al_wrap((LbPos - 1)))) of
            AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
            _ -> nil
        end))) of
        true -> nil;
        false ->
            U = al_at(Imap, al_wrap((LbPos + 1))),
            IvT = case ((al_car(U) =:= ubfm) andalso
                (xav_i2(U) =:= Didx) andalso
                (xav_i3(U) =:= 61) andalso
                (xav_i4(U) =:= 60) andalso
                al_truthy(fixnump(xav_i1(U))) andalso
                (xav_i1(U) >= 0) andalso
                (xav_i1(U) < 28) andalso
                (not (xav_i1(U) =:= 18)) andalso
                (not (xav_i1(U) =:= Didx)) andalso
                (not (xav_i1(U) =:= Rstr))) of
                true -> xav_i1(U);
                false -> -1
            end,
            Bj = case (IvT >= 0) of
                true -> xav_a64_bcs_sole_br(Imap, 0, al_len(Imap), al_str(xav_lbl_key(Lbody)), -1, L2b, IndBlks);
                false -> -1
            end,
            case ((Bj < 4) orelse (Bj =< Idx) orelse (al_wrap((Bj - 4)) < al_wrap((LbPos + 2)))) of
                true -> nil;
                false ->
                    Bi = al_at(Imap, Bj),
                    Ci = al_at(Imap, al_wrap((Bj - 1))),
                    Li = al_at(Imap, al_wrap((Bj - 2))),
                    Fi = al_at(Imap, al_wrap((Bj - 3))),
                    case (al_car(Bi) =:= bcond) of
                        true ->
                            case (xav_i1(Bi) =:= "le") of
                                true ->
                                    case (al_car(Ci) =:= 'cmp-i') of
                                        true ->
                                            case (xav_i1(Ci) =:= Didx) of
                                                true ->
                                                    case al_truthy(fixnump(xav_i2(Ci))) of
                                                        true ->
                                                            case (xav_i2(Ci) >= 0) of
                                                                true ->
                                                                    case (xav_i2(Ci) < 4096) of
                                                                        true ->
                                                                            case (al_car(Li) =:= lbl) of
                                                                                true ->
                                                                                    case (not al_truthy(xav_a64_bcs_ind_hit_p(Imap, al_str(xav_lbl_key(xav_i1(Li))), L2b, IndBlks))) of
                                                                                        true ->
                                                                                            case (Fi =:= [sbfm, Didx, IvT, 3, 63]) of
                                                                                                true ->
                                                                                                    case (al_at(Imap, al_wrap((Bj - 4))) =:= ['add-i', IvT, IvT, 8]) of
                                                                                                        true ->
                                                                                                            case al_truthy(xav_a64_bcs_bce_body_ok_p(
                                                                                                                Imap,
                                                                                                                al_wrap((LbPos + 2)),
                                                                                                                al_wrap((Bj - 4)),
                                                                                                                LbPos,
                                                                                                                Bj,
                                                                                                                Jb,
                                                                                                                xav_i1(Li),
                                                                                                                Didx,
                                                                                                                IvT,
                                                                                                                Rstr,
                                                                                                                Ssl,
                                                                                                                L2b,
                                                                                                                IndBlks
                                                                                                            )) of
                                                                                                                true ->
                                                                                                                    xav_a64_bcs_bce_edges_ok_p(
                                                                                                                        Imap,
                                                                                                                        0,
                                                                                                                        al_len(Imap),
                                                                                                                        xav_i1(Li),
                                                                                                                        al_wrap((Bj - 2)),
                                                                                                                        LbPos,
                                                                                                                        Bj,
                                                                                                                        Didx,
                                                                                                                        xav_i2(Ci),
                                                                                                                        Rstr,
                                                                                                                        Oreg,
                                                                                                                        Ssl,
                                                                                                                        IvT,
                                                                                                                        nil,
                                                                                                                        nil,
                                                                                                                        L2b,
                                                                                                                        IndBlks,
                                                                                                                        Fesc
                                                                                                                    );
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
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% True when no branch or address-taking op in `imap[k..n)` targets any label inside `(ecut..m]` (`lmap` stores `lbl + 1`).
% local
% -spec xav_a64_bcs_no_back_p(list(), integer(), integer(), integer(), integer(), xai_str_int_map()) -> boolean().
xav_a64_bcs_no_back_p(Imap, K, N, Ecut, M, Lmap) ->
    case (K >= N) of
        true -> true;
        false ->
            Ins = al_at(Imap, K),
            Op = al_car(Ins),
            Tg = xav_a64_bcs_br_tgt(Ins),
            Ak = case al_truthy(case Op of
                AlCase_1 when AlCase_1 =:= 'adr-lbl'; AlCase_1 =:= 'adr-lbl-add' -> true;
                _ -> nil
            end) of
                true -> xav_lbl_key(xav_i2(Ins));
                false -> nil
            end,
            Ti = case is_list(Tg) of
                true -> al_map_get_or(Lmap, Tg, -1);
                false -> -1
            end,
            Ai = case is_list(Ak) of
                true -> al_map_get_or(Lmap, Ak, -1);
                false -> -1
            end,
            case (((Ti > Ecut) andalso (Ti =< al_wrap((M + 1)))) orelse
                ((Ai > Ecut) andalso (Ai =< al_wrap((M + 1))))) of
                true -> nil;
                false -> xav_a64_bcs_no_back_p(Imap, al_wrap((K + 1)), N, Ecut, M, Lmap)
            end
    end.

%% True when `imap[k..m)` is an acyclic forward-only prefix whose every path able to reach `idx` lands at `(lbl m)`
%% with zero indirect entries, so `(lbl m)` strictly dominates `idx`.
% local
% -spec xav_a64_bcs_fwd_dag_p(list(), integer(), integer(), xai_str_int_map(), xai_int_int_map() | nil, xai_str_int_map(), {any(), any()}) -> boolean().
xav_a64_bcs_fwd_dag_p(Imap, K, M, Lmap, Reach, L2b, IndBlks) ->
    case (K >= M) of
        true -> true;
        false ->
            Ins = al_at(Imap, K),
            Op = al_car(Ins),
            case (Op =:= br) of
                true -> nil;
                false -> case (Op =:= lbl) of
                    true -> Lk = xav_lbl_key(xav_i1(Ins)),
                    case (is_list(Lk) andalso (not al_truthy(xav_a64_bcs_ind_hit_p(Imap, Lk, L2b, IndBlks)))) of
                        true -> xav_a64_bcs_fwd_dag_p(Imap, al_wrap((K + 1)), M, Lmap, Reach, L2b, IndBlks);
                        false -> nil
                    end;
                    false -> case al_truthy(case Op of
                        AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bcond; AlCase_1 =:= 'bcond-far'; AlCase_1 =:= cbz; AlCase_1 =:= 'cbz-far'; AlCase_1 =:= cbnz; AlCase_1 =:= 'cbnz-far'; AlCase_1 =:= tbz; AlCase_1 =:= 'tbz-far'; AlCase_1 =:= tbnz; AlCase_1 =:= 'tbnz-far' -> true;
                        _ -> nil
                    end) of
                        true -> Tg = xav_a64_bcs_br_tgt(Ins),
                        case (is_list(Tg) andalso al_truthy(xav_a64_trap_lbl_p(Tg))) of
                            true -> xav_a64_bcs_fwd_dag_p(Imap, al_wrap((K + 1)), M, Lmap, Reach, L2b, IndBlks);
                            false -> case ((Reach =:= nil orelse Reach =:= []) orelse (Tg =:= nil orelse Tg =:= [])) of
                                true -> nil;
                                false -> Ts = al_map_get_or(Lmap, Tg, -1),
                                case ((Ts >= 0) andalso
                                    ((not maps:is_key(Ts, Reach)) orelse ((Ts > al_wrap((K + 1))) andalso (Ts =< al_wrap((M + 1)))))) of
                                    true -> xav_a64_bcs_fwd_dag_p(Imap, al_wrap((K + 1)), M, Lmap, Reach, L2b, IndBlks);
                                    false -> nil
                                end
                            end
                        end;
                        false -> xav_a64_bcs_fwd_dag_p(Imap, al_wrap((K + 1)), M, Lmap, Reach, L2b, IndBlks)
                    end
                end
            end
    end.

%% Scan straight-line backward `[lim..j]` (stopping on any label, unconditional transfer, call, or write to `rstr`)
%% for `(ldur-x rstr 29 off)` (`off < 0`), returning `(values reload-pos off)` or `(values jb 0)`.
% local
% -spec xav_a64_bcs_find_ssl(list(), integer(), integer(), integer(), integer()) -> {integer(), integer()}.
xav_a64_bcs_find_ssl(Imap, J, Lim, Jb, Rstr) ->
    case (J < Lim) of
        true -> {values, Jb, 0};
        false ->
            Ins = al_at(Imap, J),
            Op = al_car(Ins),
            case ((Op =:= 'ldur-x') andalso
                (xav_i1(Ins) =:= Rstr) andalso
                (xav_i2(Ins) =:= 29) andalso
                al_truthy(fixnump(xav_i3(Ins))) andalso
                (xav_i3(Ins) < 0)) of
                true -> {values, J, xav_i3(Ins)};
                false -> case al_truthy(case Op of
                    AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= 'b-far'; AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
                    _ -> nil
                end) of
                    true -> {values, Jb, 0};
                    false -> case (not ((xav_a64_gpr_write_mask(Ins) band xav_bit(Rstr)) =:= 0)) of
                        true -> {values, Jb, 0};
                        false -> xav_a64_bcs_find_ssl(Imap, al_wrap((J - 1)), Lim, Jb, Rstr)
                    end
                end
            end
    end.

%% Find the first acyclic forward-only post-entry dominating merge `(lbl m)` in `(ecut..lim]` whose straight-line block
%% `[m+1..ecut2)` lies strictly before `jb` and `bstart`, returning `(values m ecut2)` or `(values -1 -1)`.
% local
% -spec xav_a64_bcs_post_dom(list(), integer(), integer(), integer(), integer(), integer(), integer(), xai_str_int_map(), xai_int_int_map() | nil, xai_str_int_map(), {any(), any()}) -> {integer(), integer()}.
xav_a64_bcs_post_dom(Imap, K, Lim, Ecut, N, Jb, Bstart, Lmap, Reach, L2b, IndBlks) ->
    case ((Reach =:= nil orelse Reach =:= []) orelse (K > Lim)) of
        true -> {values, -1, -1};
        false ->
            Ins = al_at(Imap, K),
            case ((al_car(Ins) =:= lbl) andalso
                al_truthy(begin
                    Lk = xav_lbl_key(xav_i1(Ins)),
                    (is_list(Lk) andalso (not al_truthy(xav_a64_bcs_ind_hit_p(Imap, Lk, L2b, IndBlks))))
                end) andalso
                al_truthy(xav_a64_bcs_fwd_dag_p(Imap, Ecut, K, Lmap, Reach, L2b, IndBlks)) andalso
                al_truthy(xav_a64_bcs_no_back_p(Imap, K, N, Ecut, K, Lmap))) of
                true ->
                    E2 = xav_a64_bcs_entry_cut(Imap, al_wrap((K + 1)), N, Lmap, Reach),
                    case ((E2 > al_wrap((K + 1))) andalso (E2 =< Jb) andalso (E2 =< Bstart)) of
                        true -> {values, K, E2};
                        false -> {values, -1, -1}
                    end;
                false -> xav_a64_bcs_post_dom(Imap, al_wrap((K + 1)), Lim, Ecut, N, Jb, Bstart, Lmap, Reach, L2b, IndBlks)
            end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

