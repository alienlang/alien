% [Alien pure view (erlang) | 134 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_t2_fn_in_bytes/2, xav_t2_in_bytes_map/3, xav_t2_a64_air_maps/2, xav_a64_link_load_p/3, xav_a64_link_taint_mask/4, xav_a64_d4a_priv_op_p/1, xav_a64_chk_d4a_op/4, xav_a64_check_unpriv_d4a_fns/1, xav_a64_staged_window_err/6, xav_a64_clo_disp_ok_p/2, xav_a64_sink_err/6, xav_a64_cd_own_spill_p/2, xav_a64_check_ptr_escape/6, xav_a64_cd_stp_pre_p/1, xav_a64_check_store/7, xav_a64_step_cd/4, xav_a64_inst_policy_err/9, xav_a64_exit_ptr_err/3, xav_a64_build_mv_pub_set/2, xav_a64_fn_reads_mv_p/3, xav_a64_flags_merge/3, xav_a64_build_mv_sets/2, xav_a64_step_mv_flags/6, xav_a64_mir_fail_msg/5, xav_a64_hdl_unk_m/2, xav_a64_hdl_sa_m/2, xav_a64_hdl_hdlv/1, xav_a64_dead_spill_p/2, xav_a64_hdl_elig_m/2, xav_a64_k48_p/1, xav_a64_put_k48/4, xav_a64_movw_lo/3, xav_a64_movw_hi/3, xav_a64_unwind_deliver_err/2, xav_a64_trap_unwind_edges/4, xav_a64_catch_unwind_len/3, xav_a64_catch_tail_err/4, xav_a64_rmv_tail_err/5, xav_a64_step_post/4, xav_a64_hdlv_post/3, xav_a64_hdlv_merge/2, xav_a64_refine_branch_mv/5, xav_a64_sa_ind_store_err/6, xav_a64_sa_find_movz/4, xav_a64_sa_bl_wr_reg/4, xav_a64_build_sa_ret/6, xav_a64_call_sa_pack/3]).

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

%% True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry D4a allowlist with read (`ro` or `rw`) access.
% local
% -spec xav_a64_sysreg_readable_p(integer()) -> boolean().
xav_a64_sysreg_readable_p(Enc) ->
    case Enc of
        AlCase_1 when AlCase_1 =:= 16389; AlCase_1 =:= 16432; AlCase_1 =:= 16640; AlCase_1 =:= 16944; AlCase_1 =:= 17984; AlCase_1 =:= 17986; AlCase_1 =:= 17987; AlCase_1 =:= 18011; AlCase_1 =:= 18016; AlCase_1 =:= 18018; AlCase_1 =:= 18019; AlCase_1 =:= 18020; AlCase_1 =:= 18021; AlCase_1 =:= 18022; AlCase_1 =:= 18023; AlCase_1 =:= 22816; AlCase_1 =:= 22817; AlCase_1 =:= 24320; AlCase_1 =:= 24322; AlCase_1 =:= 24344; AlCase_1 =:= 24345; AlCase_1 =:= 24346 -> true;
        _ -> nil
    end.

%% True when 15-bit AArch64 sysreg encoding `enc` is in the 28-entry D4a allowlist with write (`wo` or `rw`) access.
% local
% -spec xav_a64_sysreg_writable_p(integer()) -> boolean().
xav_a64_sysreg_writable_p(Enc) ->
    case Enc of
        AlCase_1 when AlCase_1 =:= 16640; AlCase_1 =:= 16944; AlCase_1 =:= 17985; AlCase_1 =:= 17987; AlCase_1 =:= 18009; AlCase_1 =:= 18013; AlCase_1 =:= 18014; AlCase_1 =:= 18015; AlCase_1 =:= 18017; AlCase_1 =:= 18019; AlCase_1 =:= 18020; AlCase_1 =:= 18021; AlCase_1 =:= 18022; AlCase_1 =:= 18023; AlCase_1 =:= 24344; AlCase_1 =:= 24345; AlCase_1 =:= 24346 -> true;
        _ -> nil
    end.

%% Validate operand shape, bounds, sysreg allowlist, read/write direction, and x28 exclusion for a D4a AArch64 op;
%% reject every D4a privileged/system opcode unconditionally under `--strict-unpriv` (reachable or dead blocks alike).
% -spec xav_a64_chk_d4a_op(list(), string(), integer(), boolean()) -> string().
xav_a64_chk_d4a_op(Ins, FnName, Idx, StrictP) ->
    case al_truthy(StrictP) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden privileged/system instruction under --strict-unpriv: " ++ al_str(al_car(Ins)));
        false ->
            Op = al_car(Ins),
            N = xav_list_len(Ins),
            case Op of
                'mrs-sysreg' -> case (not ((N =:= 3) andalso
                    al_truthy(xav_a64_gpr30_p(xav_i1(Ins))) andalso
                    al_truthy(xav_a64_fx_p(xav_i2(Ins))) andalso
                    (xav_i2(Ins) >= 0) andalso
                    (xav_i2(Ins) =< 65535))) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mrs-sysreg operands");
                    false -> case (not al_truthy(xav_a64_sysreg_readable_p(xav_i2(Ins)))) of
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
                        false -> case (not al_truthy(xav_a64_sysreg_writable_p(xav_i2(Ins)))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": disallowed msr-sysreg encoding: " ++ al_str(xav_i2(Ins)));
                            false -> ""
                        end
                    end
                end;
                AlCase_1 when AlCase_1 =:= hvc; AlCase_1 =:= smc -> case ((N =:= 2) andalso
                    al_truthy(xav_a64_fx_p(xav_i1(Ins))) andalso
                    (xav_i1(Ins) >= 0) andalso
                    (xav_i1(Ins) =< 65535)) of
                    true -> "";
                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid " ++ al_str(Op) ++ " immediate")
                end;
                wfi -> case (N =:= 1) of
                    true -> "";
                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": unexpected operand on wfi")
                end;
                AlCase_2 when AlCase_2 =:= 'dc-cvac'; AlCase_2 =:= 'dc-civac'; AlCase_2 =:= 'dc-ivac'; AlCase_2 =:= 'ic-ivau' -> case ((N =:= 2) andalso al_truthy(xav_a64_gpr30_p(xav_i1(Ins)))) of
                    true -> "";
                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid " ++ al_str(Op) ++ " register operand")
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
                            false -> case (Pm8 =:= 0) of
                                true -> "";
                                false -> case (Tgt =:= "rt_err_i64_val") of
                                    true -> case ((Pm8 band 1) =:= 0) of
                                        true -> "";
                                        false -> xav_a64_arg_bad_msg(1, PmPtr, Tgt, FnName, Idx)
                                    end;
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

%% True when `ins` is one of the 4 `h.catch-ret` `rt_arena_unwind_to` stack pushes saving `x0..x7` (`stp-pre r r+1 31 -2`).
% -spec xav_a64_cd_stp_pre_p(list()) -> boolean().
xav_a64_cd_stp_pre_p(Ins) ->
    ((al_car(Ins) =:= 'stp-pre') andalso
        (xav_i3(Ins) =:= 31) andalso
        (xav_i4(Ins) =:= -2) andalso
        (((xav_i1(Ins) =:= 0) andalso (xav_i2(Ins) =:= 1)) orelse
            ((xav_i1(Ins) =:= 2) andalso (xav_i2(Ins) =:= 3)) orelse
            ((xav_i1(Ins) =:= 4) andalso (xav_i2(Ins) =:= 5)) orelse
            ((xav_i1(Ins) =:= 6) andalso (xav_i2(Ins) =:= 7)))).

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
        AlCase_7 when AlCase_7 =:= 'mrs-sysreg'; AlCase_7 =:= 'msr-sysreg'; AlCase_7 =:= hvc; AlCase_7 =:= smc; AlCase_7 =:= wfi; AlCase_7 =:= 'dc-cvac'; AlCase_7 =:= 'dc-civac'; AlCase_7 =:= 'dc-ivac'; AlCase_7 =:= 'ic-ivau'; AlCase_7 =:= 'tlbi-aside1is'; AlCase_7 =:= 'tlbi-vae1is'; AlCase_7 =:= 'msr-daifset'; AlCase_7 =:= 'msr-daifclr' -> case al_truthy(StrictP) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden privileged/system instruction under --strict-unpriv: " ++ al_str(Op));
            false -> case (((Op =:= 'msr-sysreg') orelse (Op =:= 'tlbi-aside1is') orelse (Op =:= 'tlbi-vae1is')) andalso
                (al_truthy(xav_a64_tc_reg_p(xav_i1(Ins), St)) orelse
                    al_truthy(xav_a64_unk_ptr_reg_p(xav_i1(Ins), St)))) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden " ++ al_str(Op) ++ " from TC/unknown pointer x" ++ al_str(xav_i1(Ins)));
                false -> ""
            end
        end;
        _ -> ""
    end.

%% Result and multi-value publication check at a function exit `what` (`ret-m` is the function's verified GPR return lane
%% mask, 1 for single-value or `(1 << K) - 1` for bound AIR-L `raw-mv`): non-`ret` exits reject any active MV publication
%% or forward (`mv-bad-pub`, `mv-pub-chk`, `mv-fwd`); `ret` rejects `mv-bad-pub`, checks every returned lane (`x0`,
%% published MV lanes, forwarded overwritten lanes `fwd-chk`, and `raw-mv` lanes) holds no tracked pointer, and checks
%% `x0`, published MV lanes, and `fwd-chk` lanes hold no call-clobbered dead register (enforcing `cd-m` on `raw-mv`
%% `x1..x7` awaits fixing the AArch64 peephole `seen-clr` DCE bug on `raw-mv` `ret`).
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
            Cm = ((1 bor MvM) band al_at(St, 33)),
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
                                                    (Lbl =:= "rt_b_equal") orelse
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

%% Mark stack words `[nsp, nsp+8)` and `[nsp+8, nsp+16)` with `eslots` bit 8 for whichever registers of an
%% `rt_arena_unwind_to` `stp-pre` save held call-clobbered-dead values (`cd-m`), setting sticky bit 31 in `cd-m`.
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

%% Post-step hook of the AArch64 step (xav-a64-step-inst) on its post-state `nst`: a dead scratch spill
%% (xav-a64-dead-spill-p) marks its stack word (eslots bit 4), a call-clobbered-dead own-stack spill marks
%% its stack word (eslots bit 8), and handler/call MV delivery facts advance (xav-a64-hdlv-post). A call leaves x16/x17
%% as dead scratch and, when `mv-en` holds and `[x28 + 224]` was clean before the call (`flags` bit 4), seeds `hdlv`
%% `DLV` + `FRESH` for any dead `x1..x7` lanes so a verified multi-value receive cascade can revive them.
% -spec xav_a64_step_post(list(), list(), list(), boolean()) -> list().
xav_a64_step_post(Ins, St, Nst, MvEn) ->
    Op = al_car(Ins),
    case ((al_at(St, 31) =:= 0) andalso
        (not al_truthy(case Op of
            AlCase_1 when AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= 'str-x'; AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'stp-off'; AlCase_1 =:= 'stp-pre'; AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'ldur-x' -> true;
            _ -> nil
        end))) of
        true -> Nst;
        false ->
            N0 = case (al_at(St, 33) =:= 0) of
                true -> Nst;
                false -> case al_truthy(xav_a64_cd_stp_pre_p(Ins)) of
                    true -> xav_a64_mark_cd_stp(Ins, St, Nst);
                    false -> case al_truthy(xav_a64_cd_own_spill_p(Ins, St)) of
                        true -> xav_a64_mark_cd_own(Ins, St, Nst);
                        false -> Nst
                    end
                end
            end,
            N1 = case al_truthy(xav_a64_dead_spill_p(Ins, St)) of
                true ->
                    {values, _S, Boff} = xav_a64_stk_base_off(xav_i2(Ins), St),
                    W = al_wrap((Boff + xav_i3(Ins))),
                    al_put(N0, 23, al_put(al_at(N0, 23), W, (al_map_get_or(al_at(N0, 23), W, 0) bor 4)));
                false -> N0
            end,
            N2 = xav_a64_hdlv_post(Ins, St, N1),
            case ((Op =:= bl) orelse (Op =:= blr)) of
                true ->
                    Cd7 = case (al_truthy(MvEn) andalso (not ((al_at(St, 20) band 16) =:= 0))) of
                        true -> (al_at(N2, 33) band 254);
                        false -> 0
                    end,
                    H0 = (al_at(N2, 31) bor xav_a64_dead_bits(196608)),
                    H1 = case (Cd7 =:= 0) of
                        true -> H0;
                        false -> ((Cd7 bor 256) bor (H0 band (2251799813685247 bxor -1)))
                    end,
                    al_put(al_put(N2, 16, (al_at(N2, 16) bor 196608)), 31, H1);
                false -> N2
            end
    end.

%% Handler delivery facts (state slot 31, `hdlv`), set at a catch-handler entry (xav-a64-hdl-hdlv) or after a cleared
%% multi-value call (xav-a64-step-post) and only weakened afterwards: bits 1..7 (DLV) the dead lanes x1..x7 still as
%% left; 256 (FRESH) the multi-value count [x28 + 216] and marker [x28 + 224] unchanged; 512 (MKOK) the entry marker
%% proven equal to x29 on this path; 1024 (EQM) the flags hold `entry marker == x29`; 2048 (GTV) the flags satisfy
%% `gt` only when the entry marker equals x29 and the entry count exceeds J (bits 12..14); bits 15..32 x0..x17 holding
%% the entry marker; bits 33..50 x0..x17 holding the entry count; bits 51..58 the dead scratch registers
%% (xav-a64-dead-m, xav-a64-hdlv-dead).
% -spec xav_a64_hdlv_post(list(), list(), list()) -> list().
xav_a64_hdlv_post(Ins, St, Nst) ->
    H = al_at(St, 31),
    case ((H =:= 0) andalso (not (al_car(Ins) =:= 'ldr-x')) andalso (not (al_car(Ins) =:= 'ldur-x'))) of
        true -> Nst;
        false ->
            Hl = case (al_truthy(al_at(Nst, 1)) andalso
                al_truthy(al_at(Nst, 2)) andalso
                (al_at(St, 3) =:= al_at(Nst, 3))) of
                true -> (H band 2251799813685247);
                false -> 0
            end,
            N2 = al_put(Nst, 31, (case (Hl =:= 0) of
    true -> 0;
    false -> xav_a64_hdlv_next(Ins, St, Hl)
end bor xav_a64_hdlv_dead(Ins, St, H))),
            case ((not (Hl =:= 0)) andalso al_truthy(xav_a64_hdlv_revive_p(Ins, St, Hl))) of
                true ->
                    D = xav_i1(Ins),
                    Clr = (xav_bit(xav_i1(Ins)) bxor 2147483647),
                    al_put(al_put(al_put(N2, 16, (al_at(N2, 16) band Clr)), 33, (al_at(N2, 33) band Clr)), 22, case al_truthy(xav_a64_elig_reg_p(xav_i3(Ins), al_at(St, 22))) of
    true -> (al_at(N2, 22) bor xav_bit(D));
    false -> al_at(N2, 22)
end);
                false -> N2
            end
    end.

%% Dead scratch bits (hdlv 51..58) after `ins` from facts `h`: a write retires its registers, while a copy of a dead
%% register or a whole-word reload of a marked dead stack word (eslots bit 4) at or above sp into x8 or x11..x17 makes
%% the destination dead (a stale word below sp keeps its mark but grants no spill permission).
% local
% -spec xav_a64_hdlv_dead(list(), list(), integer()) -> integer().
xav_a64_hdlv_dead(Ins, St, H) ->
    Op = al_car(Ins),
    Dm = xav_a64_dead_m(H),
    D = (Dm band (xav_a64_gpr_write_mask(Ins) bxor -1)),
    Rd = case (((Op =:= 'ldr-x') orelse (Op =:= 'ldur-x') orelse (Op =:= 'mov-rr')) andalso
        al_truthy(fixnump(xav_i1(Ins)))) of
        true -> xav_i1(Ins);
        false -> -1
    end,
    xav_a64_dead_bits(
        case (not ((Rd >= 0) andalso (Rd < 18) andalso al_truthy(fixnump(xav_i2(Ins))))) of
            true -> D;
            false -> case (Op =:= 'mov-rr') of
                true -> case ((xav_i2(Ins) < 18) andalso (not ((Dm band xav_bit(xav_i2(Ins))) =:= 0))) of
                    true -> (D bor xav_bit(Rd));
                    false -> D
                end;
                false -> case (not al_truthy(fixnump(xav_i3(Ins)))) of
                    true -> D;
                    false -> {values, IsStk, Boff} = xav_a64_stk_base_off(xav_i2(Ins), St),
                    W = al_wrap((Boff + xav_i3(Ins))),
                    case (al_truthy(IsStk) andalso
                        (W >= al_at(St, 0)) andalso
                        ((al_map_get_or(al_at(St, 23), W, 0) band 4) =:= 4)) of
                        true -> (D bor xav_bit(Rd));
                        false -> D
                    end
                end
            end
        end
    ).

%% Handler delivery facts of a CFG join of states `a` and `b` (xav-a64-st-merge): the lane, count and flag facts hold
%% only when they hold on both edges (AND), and a register stays dead scratch when it is an unknown-offset pointer on an
%% edge and, on each edge, either dead scratch or no frame, stack, TC or catch pointer at all.
% -spec xav_a64_hdlv_merge(list(), list()) -> integer().
xav_a64_hdlv_merge(A, B) ->
    Ha = al_at(A, 31),
    Hb = al_at(B, 31),
    (((Ha band Hb) band 2251799813685247) bor xav_a64_dead_bits(((al_at(A, 16) bor al_at(B, 16)) band ((xav_a64_dead_m(Ha) bor (xav_a64_all_ptr_mask(A) bxor -1)) band (xav_a64_dead_m(Hb) bor (xav_a64_all_ptr_mask(B) bxor -1)))))).

%% True when `ins` is the receive's `csel d k s "gt"` reviving dead lane k (1..7, still in DLV of `h`) into d: the flags
%% satisfy `gt` only when the entry marker equals x29 and the entry count exceeds J >= k (GTV), so a selected x_k holds
%% a delivered value, and s (the tagged nil selected otherwise) holds no pointer, static address or dead lane.
% local
% -spec xav_a64_hdlv_revive_p(list(), list(), integer()) -> boolean().
xav_a64_hdlv_revive_p(Ins, St, H) ->
    case (al_car(Ins) =:= csel) of
        true ->
            case (xav_i4(Ins) =:= "gt") of
                true ->
                    case (not ((H band 2048) =:= 0)) of
                        true ->
                            begin
                                D = xav_i1(Ins),
                                K = xav_i2(Ins),
                                S = xav_i3(Ins),
                                case al_truthy(fixnump(D)) of
                                    true ->
                                        case (D >= 0) of
                                            true ->
                                                case (D < 31) of
                                                    true ->
                                                        case al_truthy(fixnump(K)) of
                                                            true ->
                                                                case (K >= 1) of
                                                                    true ->
                                                                        case (K =< ((H bsr 12) band 7)) of
                                                                            true ->
                                                                                case (not ((H band xav_bit(K)) =:= 0)) of
                                                                                    true ->
                                                                                        case al_truthy(fixnump(S)) of
                                                                                            true ->
                                                                                                ((S >= 0) andalso
                                                                                                    (S < 31) andalso
                                                                                                    (((xav_a64_all_ptr_mask(St) bor (al_at(St, 25) bor al_at(St, 33))) band xav_bit(S)) =:= 0));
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
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Handler delivery facts after `ins` from state `st` with facts `h` (xav-a64-hdlv-post): a call ends them; a write
%% retires the lanes and the marker/count registers it overwrites; a store overlapping TC [216, 232) ends FRESH; a load of
%% the marker or count while FRESH records its register (xav-a64-hdlv-loads); the flag facts follow xav-a64-hdlv-flags.
% local
% -spec xav_a64_hdlv_next(list(), list(), integer()) -> integer().
xav_a64_hdlv_next(Ins, St, H) ->
    Wm = xav_a64_gpr_write_mask(Ins),
    Dlv = (H band (254 band (Wm bxor 2147483647))),
    Keep = ((Wm bxor 2147483647) band 262143),
    Fresh = (not ((H band 256) =:= 0)),
    case ((Dlv =:= 0) orelse (al_car(Ins) =:= bl) orelse (al_car(Ins) =:= blr)) of
        true -> 0;
        false ->
            {values, Mr, Cr} = xav_a64_hdlv_loads(Ins, St, Fresh, ((H bsr 15) band Keep), ((H bsr 33) band Keep)),
            (Dlv bor (case (al_truthy(Fresh) andalso (not al_truthy(xav_a64_hdlv_mv_store_p(Ins, St)))) of
    true -> 256;
    false -> 0
end bor ((H band 512) bor (xav_a64_hdlv_flags(Ins, St, H) bor (al_wrap((Mr bsl 15)) bor al_wrap((Cr bsl 33)))))))
    end.

%% True when store `ins` may write the multi-value count or marker (TC bytes [216, 232) through x28 or a TC pointer).
% local
% -spec xav_a64_hdlv_mv_store_p(list(), list()) -> boolean().
xav_a64_hdlv_mv_store_p(Ins, St) ->
    {values, IsSt, Base, Lo, Hi} = xav_a64_store_span(Ins),
    case al_truthy(IsSt) of
        true ->
            begin
                {values, IsTc, Toff} = xav_a64_tc_base_off(Base, al_at(St, 14)),
                case al_truthy(IsTc) of
                    true ->
                        ((al_wrap((Toff + Lo)) < 232) andalso (al_wrap((Toff + Hi)) > 216));
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Entry marker / count registers `(mr cr)` (x0..x17 masks, written registers already retired) after `ins`: while FRESH
%% a qword load of the marker [x28 + 224] or the count [x28 + 216] (ldr-x, ldur-x, or either half of an ldp-off with two
%% distinct destinations, through x28 or an exact TC pointer) records its destination.
% local
% -spec xav_a64_hdlv_loads(list(), list(), any(), integer(), integer()) -> {integer(), integer()}.
xav_a64_hdlv_loads(Ins, St, Fresh, Mr, Cr) ->
    Op = al_car(Ins),
    case (not (al_truthy(Fresh) andalso
        ((Op =:= 'ldr-x') orelse
            (Op =:= 'ldur-x') orelse
            ((Op =:= 'ldp-off') andalso (not (xav_i1(Ins) =:= xav_i2(Ins))))))) of
        true -> {values, Mr, Cr};
        false ->
            {values, IsTc, Toff} = xav_a64_tc_base_off(
                case (Op =:= 'ldp-off') of
                    true -> xav_i3(Ins);
                    false -> xav_i2(Ins)
                end,
                al_at(St, 14)
            ),
            case (not al_truthy(IsTc)) of
                true -> {values, Mr, Cr};
                false ->
                    T0 = al_wrap((Toff + case (Op =:= 'ldp-off') of
    true -> al_wrap((8 * xav_i4(Ins)));
    false -> xav_i3(Ins)
end)),
                    B1 = case (xav_i1(Ins) < 18) of
                        true -> xav_bit(xav_i1(Ins));
                        false -> 0
                    end,
                    B2 = case ((Op =:= 'ldp-off') andalso (xav_i2(Ins) < 18)) of
                        true -> xav_bit(xav_i2(Ins));
                        false -> 0
                    end,
                    {values, (Mr bor (case (T0 =:= 224) of
    true -> B1;
    false -> 0
end bor case (T0 =:= 216) of
    true -> B2;
    false -> 0
end)), (Cr bor (case (T0 =:= 216) of
    true -> B1;
    false -> 0
end bor case (T0 =:= 208) of
    true -> B2;
    false -> 0
end))}
            end
    end.

%% Flag facts (EQM, GTV and J of xav-a64-hdlv-post, at their bit positions) after `ins`: `cmp-r m 29` (either order)
%% with an entry-marker m in the active frame gives EQM; `ccmp-i c j 4 cc` with an entry-count c gives GTV with J =
%% min(j, 7) when `cc` is "eq" under EQM or "gt" under GTV (a failed condition sets NZCV 4, so `gt` fails); `cmp-i c j`
%% does under MKOK; movz, mov-rr and csel set no flags and keep them; every other instruction clears them.
% local
% -spec xav_a64_hdlv_flags(list(), list(), integer()) -> integer().
xav_a64_hdlv_flags(Ins, St, H) ->
    Op = al_car(Ins),
    case Op of
        AlCase_1 when AlCase_1 =:= movz; AlCase_1 =:= 'mov-rr'; AlCase_1 =:= csel -> (H band 31744);
        'cmp-r' -> A = xav_i1(Ins),
        B = xav_i2(Ins),
        Mr = (H bsr 15),
        case (al_truthy(al_at(St, 1)) andalso
            al_truthy(al_at(St, 2)) andalso
            (((B =:= 29) andalso (A < 18) andalso (not ((Mr band xav_bit(A)) =:= 0))) orelse
                ((A =:= 29) andalso (B < 18) andalso (not ((Mr band xav_bit(B)) =:= 0))))) of
            true -> 1024;
            false -> 0
        end;
        AlCase_2 when AlCase_2 =:= 'ccmp-i'; AlCase_2 =:= 'cmp-i' -> C = xav_i1(Ins),
        J = xav_i2(Ins),
        case (al_truthy(fixnump(C)) andalso
            (C < 18) andalso
            (not (((H bsr 33) band xav_bit(C)) =:= 0)) andalso
            al_truthy(fixnump(J)) andalso
            (J >= 0) andalso
            al_truthy(case (Op =:= 'cmp-i') of
                true -> (not ((H band 512) =:= 0));
                false ->
                    ((xav_i3(Ins) =:= 4) andalso
                        (((xav_i4(Ins) =:= "eq") andalso (not ((H band 1024) =:= 0))) orelse
                            ((xav_i4(Ins) =:= "gt") andalso (not ((H band 2048) =:= 0)))))
            end)) of
            true ->
                (2048 bor al_wrap((case (J < 7) of
    true -> J;
    false -> 7
end bsl 12)));
            false -> 0
        end;
        _ -> 0
    end.

%% Return the unique `eslots` key `w < 0` with `sa` bit 2 set in `ea` and clear in `eb`, or `0` if none / multiple.
% local
% -spec xav_a64_disc_uniq_slot(xai_int_int_map(), xai_int_int_map()) -> integer().
xav_a64_disc_uniq_slot(Ea, Eb) ->
    al_map_fold(fun(Acc, K, V) -> case ((Acc =:= 1) orelse
        (K >= 0) orelse
        ((V band 2) =:= 0) orelse
        (not ((al_map_get_or(Eb, K, 0) band 2) =:= 0))) of
        true -> Acc;
        false -> case (Acc =:= 0) of
            true -> K;
            false -> 1
        end
    end end, 0, Ea).

%% xav-a64-refine-branch plus the receive's marker check (EQM/MKOK), sound multi-value `x0`-discriminant clearing, and
%% tag-5 high-half (`clo-gen`) clearing when every address-taken closure's static `x0` return is proven `(x0 & 7) != 5`.
% -spec xav_a64_refine_branch_mv(list(), integer(), integer(), list(), list()) -> {list(), list()}.
xav_a64_refine_branch_mv(Imap, S, E, St, SaInfo) ->
    {values, StT0, StF0} = xav_a64_refine_branch(Imap, S, E, St),
    I0 = al_wrap((E - 1)),
    Ins0 = al_at(Imap, I0),
    IsBc = (al_car(Ins0) =:= bcond),
    Cc = case al_truthy(IsBc) of
        true -> xav_i1(Ins0);
        false -> ""
    end,
    {values, Dm, Sw} = case (al_truthy(IsBc) andalso ((Cc =:= "eq") orelse (Cc =:= "ne"))) of
        true -> xav_a64_sa_disc_clear(Imap, S, I0, St, al_at(SaInfo, 0));
        false -> {values, 0, 0}
    end,
    StT1 = case (((not (Dm =:= 0)) orelse (Sw < 0)) andalso (Cc =:= "eq")) of
        true -> xav_a64_st_drop_sa_mask(StT0, Dm, Sw);
        false -> StT0
    end,
    StF1 = case (((not (Dm =:= 0)) orelse (Sw < 0)) andalso (Cc =:= "ne")) of
        true -> xav_a64_st_drop_sa_mask(StF0, Dm, Sw);
        false -> StF0
    end,
    {values, Tr, Tk} = case (al_truthy(IsBc) andalso
        ((Cc =:= "eq") orelse (Cc =:= "ne")) andalso
        ((not ((al_at(St, 25) bsr 30) =:= 0)) orelse (al_len(al_at(St, 23)) > 0))) of
        true -> xav_a64_tag_test_info(Imap, S, I0);
        false -> {values, -1, -1}
    end,
    Pr = case (al_truthy(IsBc) andalso
        ((Cc =:= "eq") orelse (Cc =:= "ne")) andalso
        (Tk < 0) andalso
        (I0 >= al_wrap((S + 2))) andalso
        (not ((al_at(St, 25) bsr 30) =:= 0)) andalso
        al_truthy(begin
            P1 = al_at(Imap, al_wrap((I0 - 1))),
            P2 = al_at(Imap, al_wrap((I0 - 2))),
            ((al_car(P1) =:= 'cmp-i') andalso
                (xav_i1(P1) =:= 0) andalso
                (xav_i2(P1) =:= 7) andalso
                (al_car(P2) =:= bl) andalso
                is_list(xav_i1(P2)) andalso
                maps:is_key(xav_i1(P2), al_at(SaInfo, 6)))
        end)) of
        true ->
            xav_a64_t5_pred_arg_reg(
                Imap,
                al_wrap((I0 - 3)),
                case (al_wrap((I0 - 10)) > S) of
                    true -> al_wrap((I0 - 10));
                    false -> S
                end,
                0
            );
        false -> -1
    end,
    StT = case (((Tk =:= 5) orelse (Tk =:= 1)) andalso (Cc =:= "eq")) of
        true -> xav_a64_st_drop_slot_from_ld(xav_a64_st_drop_hi(StT1, Tr), Imap, al_wrap((I0 - 3)), Tr, nil);
        false -> case ((Pr >= 0) andalso (Cc =:= "ne")) of
            true -> xav_a64_st_drop_hi(StT1, Pr);
            false -> StT1
        end
    end,
    StF = case (((Tk =:= 5) orelse (Tk =:= 1)) andalso (Cc =:= "ne")) of
        true -> xav_a64_st_drop_slot_from_ld(xav_a64_st_drop_hi(StF1, Tr), Imap, al_wrap((I0 - 3)), Tr, nil);
        false -> case ((Pr >= 0) andalso (Cc =:= "eq")) of
            true -> xav_a64_st_drop_hi(StF1, Pr);
            false -> StF1
        end
    end,
    case ((not al_truthy(IsBc)) orelse ((al_at(St, 31) band 1024) =:= 0)) of
        true -> {values, StT, StF};
        false -> case (Cc =:= "ne") of
            true -> {values, case ((al_at(St, 31) band 256) =:= 0) of
    true -> StT;
    false -> xav_a64_st_set_bit(StT, 20, 16)
end, xav_a64_st_set_bit(StF, 31, 512)};
            false -> case (Cc =:= "eq") of
                true -> {values, xav_a64_st_set_bit(StT, 31, 512), case ((al_at(St, 31) band 256) =:= 0) of
    true -> StF;
    false -> xav_a64_st_set_bit(StF, 20, 16)
end};
                false -> {values, StT, StF}
            end
        end
    end.

%% Return the GPR return-lane mask (`x0..x7`) of function `nm` (`255` for MV publishers, `rmv-m[nm]` for raw-mv, else 1).
% local
% -spec xav_a64_sa_fn_ret_m(string(), list(), xai_str_int_map()) -> integer().
xav_a64_sa_fn_ret_m(Nm, MvSets, RmvM) ->
    case maps:is_key(Nm, al_at(MvSets, 0)) of
        true -> 255;
        false -> al_map_get_or(RmvM, Nm, 1)
    end.

%% Return the input GPR bitmask (`x0..x7`) whose static-label taint passes to `x0` for runtime field/element readers.
% local
% -spec xav_a64_rt_sa_pass_mask(any()) -> integer().
xav_a64_rt_sa_pass_mask(Lbl) ->
    case (not (is_list(Lbl) andalso
        (al_len(Lbl) >= 6) andalso
        (al_at(Lbl, 0) =:= 114) andalso
        (al_at(Lbl, 1) =:= 116) andalso
        (al_at(Lbl, 2) =:= 95))) of
        true -> 0;
        false ->
            case al_at(Lbl, 3) of
                98 -> case ((Lbl =:= "rt_b_car") orelse
                    (Lbl =:= "rt_b_cdr") orelse
                    (Lbl =:= "rt_b_caar") orelse
                    (Lbl =:= "rt_b_cadr") orelse
                    (Lbl =:= "rt_b_cdar") orelse
                    (Lbl =:= "rt_b_cddr") orelse
                    (Lbl =:= "rt_b_vec_ref") orelse
                    (Lbl =:= "rt_b_at") orelse
                    (Lbl =:= "rt_b_elt") orelse
                    (Lbl =:= "rt_b_reverse") orelse
                    (Lbl =:= "rt_b_vecx_tail") orelse
                    (Lbl =:= "rt_b_vecx_take") orelse
                    (Lbl =:= "rt_b_vecx_drop") orelse
                    (Lbl =:= "rt_b_vecx_sub") orelse
                    (Lbl =:= "rt_b_map_get") orelse
                    (Lbl =:= "rt_b_map_get_raw") orelse
                    (Lbl =:= "rt_b_map_get_sym_raw") orelse
                    (Lbl =:= "rt_b_map_get_id_sub") orelse
                    (Lbl =:= "rt_b_map_get_str_sub") orelse
                    (Lbl =:= "rt_b_get") orelse
                    (Lbl =:= "rt_b_str") orelse
                    (Lbl =:= "rt_b_force")) of
                    true -> 1;
                    false -> case ((Lbl =:= "rt_b_nth") orelse (Lbl =:= "rt_b_assoc") orelse (Lbl =:= "rt_b_member")) of
                        true -> 2;
                        false -> case ((Lbl =:= "rt_b_append") orelse (Lbl =:= "rt_b_vecx_append") orelse (Lbl =:= "rt_b_vecx_push")) of
                            true -> 3;
                            false -> 0
                        end
                    end
                end;
                102 -> case (Lbl =:= "rt_fbip_reverse") of
                    true -> 1;
                    false -> 0
                end;
                109 -> case (Lbl =:= "rt_map_get_str_range") of
                    true -> 1;
                    false -> 0
                end;
                _ -> 0
            end
    end.

%% Record address-taken closure targets (`xfn_*` with exact `rt_alloc_clo` arity or `-1`, or `xclo_*` with `-1`) from
%% `lbl` into `(ataken, ext-clo)`.
% local
% -spec xav_a64_sa_add_ataken(any(), integer(), map(), map(), boolean()) -> {map(), boolean()}.
xav_a64_sa_add_ataken(Lbl, Ar, Cfgm, Ataken, ExtClo) ->
    case (not is_list(Lbl)) of
        true -> {values, Ataken, ExtClo};
        false -> case maps:is_key(Lbl, Cfgm) of
            true -> {values, xav_a64_sa_ataken_put(Ataken, Lbl, Ar), ExtClo};
            false -> case al_truthy(xav_sclo_lbl_p(Lbl)) of
                true -> Ls = xav_sclo_code_lbls(Lbl),
                Res = xav_list_fold(
                    fun(Acc, Fn) -> case maps:is_key(Fn, Cfgm) of
                            true -> al_cons(xav_a64_sa_ataken_put(al_car(Acc), Fn, -1), true);
                            false -> Acc
                        end end,
                    [Ataken],
                    Ls
                ),
                {values, al_car(Res), case ExtClo of
    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
    _ ->
        ((not al_truthy(al_cdr(Res))) andalso (not al_truthy(xav_sclo_same_unit_p(Lbl))))
end};
                false -> {values, Ataken, ExtClo}
            end
        end
    end.

%% Single linear scan of `imap[i..n)` returning `(values flags ataken ext-clo)`: bit 0 (`1`) = has `adr-lbl`/`adr-lbl-add`,
%% bit 1 (`2`) = has indirect call, bit 2 (`4`) = touches FP/SIMD, bit 3 (`8`) = RO-literal load op, bit 4 (`16`) =
%% direct self-recursion to `nm`, bit 5 (`32`) = calls `rt_w1d_vec_writable`.
% local
% -spec xav_a64_sa_scan_fn(list(), integer(), integer(), integer(), string(), map(), map(), boolean()) -> {integer(), map(), boolean()}.
xav_a64_sa_scan_fn(Imap, I, N, M, Nm, Cfgm, Ataken, ExtClo) ->
    case (I >= N) of
        true -> {values, M, Ataken, ExtClo};
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            case ((Op =:= 'adr-lbl') orelse (Op =:= 'adr-lbl-add')) of
                true ->
                    Lbl = xav_i2(Ins),
                    Ar = case ((Op =:= 'adr-lbl') andalso (xav_i1(Ins) =:= 0)) of
                        true ->
                            xav_a64_sa_alloc_clo_arity(
                                Imap,
                                al_wrap((I + 1)),
                                case (al_wrap((I + 7)) < N) of
                                    true -> al_wrap((I + 7));
                                    false -> N
                                end,
                                -1
                            );
                        false -> -1
                    end,
                    RoAdr = case (is_list(Lbl) andalso
                        (((Op =:= 'adr-lbl') andalso al_truthy(xav_amir_user_ns_p(Lbl, "xba_dfk_"))) orelse
                            ((Op =:= 'adr-lbl-add') andalso
                                (xav_i3(Ins) =:= 2) andalso
                                al_truthy(xav_amir_user_ns_p(Lbl, "xstr_"))))) of
                        true -> 64;
                        false -> 0
                    end,
                    {values, At1, Ex1} = xav_a64_sa_add_ataken(Lbl, Ar, Cfgm, Ataken, ExtClo),
                    xav_a64_sa_scan_fn(Imap, al_wrap((I + 1)), N, (M bor (1 bor RoAdr)), Nm, Cfgm, At1, Ex1);
                false ->
                    M1 = case Op of
                        AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= 'mov-rr'; AlCase_1 =:= movz; AlCase_1 =:= movn; AlCase_1 =:= movk; AlCase_1 =:= 'add-i'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'add-i12'; AlCase_1 =:= 'sub-i12'; AlCase_1 =:= 'adds-i'; AlCase_1 =:= 'subs-i'; AlCase_1 =:= 'cmp-i'; AlCase_1 =:= 'cmp-r'; AlCase_1 =:= bcond; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= tbz; AlCase_1 =:= tbnz; AlCase_1 =:= 'ldur-x'; AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'str-x'; AlCase_1 =:= 'stp-off'; AlCase_1 =:= 'ldp-off'; AlCase_1 =:= 'stp-pre'; AlCase_1 =:= 'ldp-post'; AlCase_1 =:= ret; AlCase_1 =:= 'and-bm'; AlCase_1 =:= 'orr-bm'; AlCase_1 =:= 'eor-bm'; AlCase_1 =:= ubfm; AlCase_1 =:= sbfm; AlCase_1 =:= 'add-r'; AlCase_1 =:= 'sub-r'; AlCase_1 =:= 'orr-r'; AlCase_1 =:= 'eor-r'; AlCase_1 =:= 'and-r'; AlCase_1 =:= 'bic-r'; AlCase_1 =:= mul; AlCase_1 =:= sdiv; AlCase_1 =:= udiv; AlCase_1 =:= cset; AlCase_1 =:= csel; AlCase_1 =:= 'tst-bm'; AlCase_1 =:= brk; AlCase_1 =:= nop -> M;
                        AlCase_2 when AlCase_2 =:= blr; AlCase_2 =:= br -> (M bor 2);
                        AlCase_3 when AlCase_3 =:= 'ldr-rb'; AlCase_3 =:= 'ldr-rx'; AlCase_3 =:= 'ldr-rw'; AlCase_3 =:= 'ldr-rh' -> (M bor 8);
                        AlCase_4 when AlCase_4 =:= 'ldr-rd'; AlCase_4 =:= 'ldur-d'; AlCase_4 =:= 'ldr-d' -> (M bor 12);
                        AlCase_5 when AlCase_5 =:= bl; AlCase_5 =:= b -> Tgt = xav_i1(Ins),
                        M0 = case ((Tgt =:= "rt_call_clo") orelse
                            (Tgt =:= "rt_b_funcall") orelse
                            (Tgt =:= "rt_b_apply") orelse
                            (Tgt =:= "rt_tail_guard")) of
                            true -> (M bor 2);
                            false -> M
                        end,
                        M2 = case (Tgt =:= Nm) of
                            true -> (M0 bor 16);
                            false -> M0
                        end,
                        case ((Op =:= bl) andalso (Tgt =:= "rt_w1d_vec_writable")) of
                            true -> (M2 bor 32);
                            false -> M2
                        end;
                        _ -> case (((M band 4) =:= 0) andalso
                            (al_truthy(xav_a64_fp_to_gpr_op_p(Op)) orelse
                                al_truthy(xav_a64_fp_store_op_p(Op)) orelse
                                (not (xav_a64_fp_dest_mask(Ins) =:= 0)))) of
                            true -> (M bor 4);
                            false -> M
                        end
                    end,
                    xav_a64_sa_scan_fn(Imap, al_wrap((I + 1)), N, M1, Nm, Cfgm, Ataken, ExtClo)
            end
    end.

%% Reject a direct call or tail transfer to user callee `tgt` when a static-label-tainted argument (GPR `x0..x7` in
%% either `sa-m` half, FP, or TC word read by `tgt`) enters a parameter lane that `tgt` (or a transitive callee) stores through.
% local
% -spec xav_a64_sa_param_store_err(string(), list(), list(), string(), integer()) -> string().
xav_a64_sa_param_store_err(Tgt, St, Ctx, FnName, Idx) ->
    SaRaw = al_at(St, 25),
    Sa8 = (((SaRaw band 1073741823) bor (SaRaw bsr 30)) band 255),
    Fsa = (al_at(St, 28) band 4294902015),
    Tcf = al_at(St, 24),
    case ((Sa8 =:= 0) andalso (Fsa =:= 0) andalso (al_len(Tcf) =:= 0)) of
        true -> "";
        false ->
            Sv = al_map_get_or(al_at(al_at(Ctx, 9), 0), Tgt, nil),
            Stin = case (Sv =:= nil orelse Sv =:= []) of
                true -> 0;
                false -> (al_at(Sv, 5) band 1023)
            end,
            case (Stin =:= 0) of
                true -> "";
                false ->
                    Tr = case (al_len(Sv) >= 8) of
                        true -> al_at(Sv, 7);
                        false -> 8589934591
                    end,
                    Tsink = xav_a64_sa_tsink_mask(Tr),
                    Tcin = case ((not ((Stin band 512) =:= 0)) andalso al_truthy(xav_a64_tcf_hits_rd_p(Tcf, Tsink))) of
                        true -> 512;
                        false -> 0
                    end,
                    Hit = ((Sa8 bor (case (Fsa =:= 0) of
    true -> 0;
    false -> 256
end bor Tcin)) band Stin),
                    case (Hit =:= 0) of
                        true -> "";
                        false -> xav_a64_sa_sink_msg(Hit, Tgt, FnName, Idx)
                    end
            end
    end.

%% Reject an indirect closure call (`blr`, closure tail `br`, or closure `rt_tail_guard`) when any active static-tainted
%% argument (`arg-mask` of `x0..x7`, FP, or TC) hits the closure store-through-parameter mask (exact target mask when `x9`
%% carries a local static closure `consts` marker `<= -281474976711000`, else arity-scoped `clo-astin` / `clo-stin`).
% -spec xav_a64_sa_ind_store_err(list(), list(), integer(), string(), integer(), string()) -> string().
xav_a64_sa_ind_store_err(St, Ctx, ArgMask, FnName, Idx, Who) ->
    SaInfo = al_at(Ctx, 9),
    Cstin0 = al_at(SaInfo, 4),
    case (Cstin0 =:= 0) of
        true -> "";
        false ->
            Imap = al_at(Ctx, 3),
            C9 = al_map_get_or(al_at(St, 13), 9, 0),
            ScOk = xav_a64_sclo_mark_p(C9),
            Ar = case ((not al_truthy(ScOk)) andalso (is_tuple(Imap) andalso element(1, Imap) =:= al_vec)) of
                true ->
                    xav_a64_sa_ind_call_arity(
                        Imap,
                        al_wrap((Idx - 1)),
                        case (al_wrap((Idx - 16)) > 0) of
                            true -> al_wrap((Idx - 16));
                            false -> 0
                        end
                    );
                false -> -1
            end,
            Cstin = case al_truthy(ScOk) of
                true -> al_wrap((-281474976711000 - C9));
                false -> xav_a64_sa_cstin_for(Cstin0, al_at(SaInfo, 5), Ar)
            end,
            case (Cstin =:= 0) of
                true -> "";
                false ->
                    SaRaw = al_at(St, 25),
                    Sa8 = ((((SaRaw band 1073741823) bor (SaRaw bsr 30)) band 255) band ArgMask),
                    Fsa = case ((al_at(St, 28) band 4294902015) =:= 0) of
                        true -> 0;
                        false -> 256
                    end,
                    Tcin = case al_truthy(xav_a64_tcf_has_sa_p(al_at(St, 24))) of
                        true -> 512;
                        false -> 0
                    end,
                    Hit = ((Sa8 bor (Fsa bor Tcin)) band Cstin),
                    case (Hit =:= 0) of
                        true -> "";
                        false -> xav_a64_sa_sink_msg(Hit, Who, FnName, Idx)
                    end
            end
    end.

%% Check whether any staged argument `j` in `0..narg-1` at `[boff + (skip + j)*8]` carries static-label taint (`eslots`
%% bit 2) into `cstin` (arg `j < 8` checked against bit `j`, extra arg `j >= 8` against TC bit 9).
% local
% -spec xav_a64_sa_staged_hit_p(xai_int_int_map(), integer(), integer(), integer(), integer(), integer()) -> boolean().
xav_a64_sa_staged_hit_p(Es, Boff, Skip, J, Narg, Cstin) ->
    case (J >= Narg) of
        true -> nil;
        false -> case (al_truthy(case (J < 8) of
                true -> (not ((Cstin band xav_bit(J)) =:= 0));
                false -> (not ((Cstin band 512) =:= 0))
            end) andalso
            al_truthy(xav_a64_word_bit_overlap_p(
                Es,
                al_wrap((Boff + al_wrap((al_wrap((Skip + J)) * 8)))),
                al_wrap((Boff + al_wrap((al_wrap((al_wrap((Skip + J)) + 1)) * 8)))),
                18
            ))) of
            true -> true;
            false -> xav_a64_sa_staged_hit_p(Es, Boff, Skip, al_wrap((J + 1)), Narg, Cstin)
        end
    end.

%% Reject a closure dispatcher call (`rt_call_clo`, `rt_b_funcall`, `rt_b_apply`) when arity-scoped `clo-stin != 0` and
%% any staged argument word matching `clo-stin` (or FP/TC) carries static-label taint.
% local
% -spec xav_a64_sa_ind_disp_err(string(), list(), list(), integer(), integer(), integer(), string(), integer()) -> string().
xav_a64_sa_ind_disp_err(Tgt, St, Ctx, Creg, Areg, Skip, FnName, Idx) ->
    SaInfo = al_at(Ctx, 9),
    Cstin0 = al_at(SaInfo, 4),
    case (Cstin0 =:= 0) of
        true -> "";
        false ->
            HasK = (maps:is_key(Creg, al_at(St, 13)) andalso (maps:get(Creg, al_at(St, 13), nil) >= 0)),
            K = case al_truthy(HasK) of
                true -> maps:get(Creg, al_at(St, 13), nil);
                false -> 8
            end,
            Narg = al_wrap((K - Skip)),
            C0 = case (Tgt =:= "rt_call_clo") of
                true -> al_map_get_or(al_at(St, 13), 0, 0);
                false -> case (maps:is_key(Areg, al_at(St, 15)) andalso al_truthy(al_at(St, 1))) of
                    true -> Xo = al_wrap((maps:get(Areg, al_at(St, 15), nil) - al_at(St, 3))),
                    case ((Xo < 0) andalso (Xo >= -1000)) of
                        true -> al_map_get_or(al_at(St, 13), al_wrap((4000 + Xo)), 0);
                        false -> 0
                    end;
                    false -> 0
                end
            end,
            ScOk = xav_a64_sclo_mark_p(C0),
            Ar = case ((not al_truthy(ScOk)) andalso
                (not (Tgt =:= "rt_b_apply")) andalso
                al_truthy(HasK) andalso
                (Narg >= 0)) of
                true -> Narg;
                false -> -1
            end,
            Cstin = case al_truthy(ScOk) of
                true -> al_wrap((-281474976711000 - C0));
                false -> xav_a64_sa_cstin_for(Cstin0, al_at(SaInfo, 5), Ar)
            end,
            case (Cstin =:= 0) of
                true -> "";
                false ->
                    Fsa = case ((al_at(St, 28) band 4294902015) =:= 0) of
                        true -> 0;
                        false -> 256
                    end,
                    Tcin = case al_truthy(xav_a64_tcf_has_sa_p(al_at(St, 24))) of
                        true -> 512;
                        false -> 0
                    end,
                    Hit0 = ((Fsa bor Tcin) band Cstin),
                    case (not (Hit0 =:= 0)) of
                        true -> xav_a64_sa_sink_msg(Hit0, Tgt, FnName, Idx);
                        false -> case (((Cstin band 767) =:= 0) orelse (not maps:is_key(Areg, al_at(St, 15)))) of
                            true -> "";
                            false -> Boff = maps:get(Areg, al_at(St, 15), nil),
                            Hit = case ((not (Tgt =:= "rt_b_apply")) andalso al_truthy(HasK) andalso (Narg >= 0) andalso (Narg =< 32)) of
                                true -> xav_a64_sa_staged_hit_p(al_at(St, 23), Boff, Skip, 0, Narg, Cstin);
                                false ->
                                    case (Narg > 0) of
                                        true ->
                                            case (not ((Cstin band 255) =:= 0)) of
                                                true ->
                                                    xav_a64_word_bit_overlap_p(
                                                        al_at(St, 23),
                                                        al_wrap((Boff + al_wrap((Skip * 8)))),
                                                        al_wrap((Boff + al_wrap((case (K < 8) of
                                                            true -> K;
                                                            false -> 8
                                                        end * 8)))),
                                                        18
                                                    );
                                                false -> nil
                                            end;
                                        false -> nil
                                    end
                            end,
                            case (not al_truthy(Hit)) of
                                true -> "";
                                false -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden static code/data label address in staged arguments to " ++ Tgt ++ " (stores through parameter)")
                            end
                        end
                    end
            end
    end.

%% Scan `imap[s..i)` backward up to 8 instructions for a constant `(movz r imm 0)` setting register `r`, or -1.
% -spec xav_a64_sa_find_movz(list(), integer(), integer(), integer()) -> integer().
xav_a64_sa_find_movz(Imap, J, Lim, R) ->
    case (J < Lim) of
        true -> -1;
        false ->
            Ins = al_at(Imap, J),
            case ((al_car(Ins) =:= movz) andalso (xav_i1(Ins) =:= R) andalso (xav_i3(Ins) =:= 0)) of
                true -> xav_i2(Ins);
                false -> case (not ((xav_a64_gpr_write_mask(Ins) band xav_bit(R)) =:= 0)) of
                    true -> -1;
                    false -> xav_a64_sa_find_movz(Imap, al_wrap((J - 1)), Lim, R)
                end
            end
    end.

%% Union provenances of staged arguments `[boff + (skip + j)*8]` for `j < narg` matching sink mask `m10`.
% local
% -spec xav_a64_sa_staged_loop(any(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> integer().
xav_a64_sa_staged_loop(SpSa, SpUnk, Boff, Skip, J, Narg, M10, Acc) ->
    case (J >= Narg) of
        true -> Acc;
        false ->
            Hit = case (J < 8) of
                true -> (not ((M10 band xav_bit(J)) =:= 0));
                false -> (not ((M10 band 512) =:= 0))
            end,
            xav_a64_sa_staged_loop(
                SpSa,
                SpUnk,
                Boff,
                Skip,
                al_wrap((J + 1)),
                Narg,
                M10,
                case al_truthy(Hit) of
                    true -> (Acc bor xav_a64_sa_stk_read(SpSa, SpUnk, al_wrap((Boff + al_wrap((al_wrap((Skip + J)) * 8)))), 8));
                    false -> Acc
                end
            )
    end.

%% Compute exact staged-argument provenance hitting `m10` at a `rt_call_clo` / `rt_b_funcall` / `rt_b_apply` call,
%% falling back to `sp-all` when the staged count or base offset is unknown (or for `rt_b_apply`).
% local
% -spec xav_a64_sa_staged_prov(any(), list(), integer(), integer(), integer(), any(), integer(), any()) -> integer().
xav_a64_sa_staged_prov(Tgt, Imap, S, I, M10, SpSa, SpUnk, SpOff) ->
    case ((M10 band 767) =:= 0) of
        true -> 0;
        false ->
            IsCc = (Tgt =:= "rt_call_clo"),
            IsFc = (Tgt =:= "rt_b_funcall"),
            Creg = case al_truthy(IsCc) of
                true -> 1;
                false -> 0
            end,
            Areg = case al_truthy(IsCc) of
                true -> 2;
                false -> 1
            end,
            Skip = case al_truthy(IsCc) of
                true -> 0;
                false -> 1
            end,
            Lim = case (al_wrap((I - 8)) > S) of
                true -> al_wrap((I - 8));
                false -> S
            end,
            K = case (al_truthy(IsCc) orelse al_truthy(IsFc)) of
                true -> xav_a64_sa_find_movz(Imap, al_wrap((I - 1)), Lim, Creg);
                false -> -1
            end,
            case ((al_truthy(IsCc) orelse al_truthy(IsFc)) andalso
                (K >= Skip) andalso
                (K =< 32) andalso
                (not (SpOff =:= nil orelse SpOff =:= [])) andalso
                maps:is_key(Areg, SpOff)) of
                true -> xav_a64_sa_staged_loop(
                    SpSa,
                    SpUnk,
                    maps:get(Areg, SpOff, nil),
                    Skip,
                    0,
                    al_wrap((K - Skip)),
                    M10,
                    0
                );
                false -> case ((M10 band 255) =:= 0) of
                    true -> 0;
                    false -> xav_a64_sa_stk_all(SpSa, SpUnk)
                end
            end
    end.

%% Update `(sp-sa sp-unk tc stin)` across one store instruction `ins` with per-word pair precision (LOW-3) and downward
%% parameter-store sink tracking (`stin`). `sp-rel` is unboxed `sp - x29` (`<= 0` when known, `1` when unknown).
% local
% -spec xav_a64_sa_step_store(list(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), any(), any(), integer(), integer(), any()) -> {any(), integer(), any(), integer()}.
xav_a64_sa_step_store(Ins, P0, P1, P2, P3, P4, P5, Fp0, Fp1, Fph, Spm, Tcm, Tc, SpSa, SpUnk, SpRel, SpOff) ->
    Op = al_car(Ins),
    Dbase = xav_a64_dyn_store_base(Ins),
    case (Dbase >= 0) of
        true ->
            Didx = xav_a64_dyn_index(Ins),
            StB = case ((Dbase =:= 31) orelse
                (Dbase =:= 29) orelse
                (Dbase =:= 28) orelse
                (not (((Spm bor Tcm) band xav_a64_reg_bit(Dbase, nil)) =:= 0))) of
                true -> 0;
                false -> xav_a64_p_get(Dbase, P0, P1, P2, P3, P4, P5)
            end,
            StI = case ((Didx >= 0) andalso (Didx < 30)) of
                true -> xav_a64_p_get(Didx, P0, P1, P2, P3, P4, P5);
                false -> 0
            end,
            StM = (StB bor StI),
            Dp = case al_truthy(xav_a64_fp_store_op_p(Op)) of
                true -> xav_a64_fp_get(xav_i1(Ins), Fp0, Fp1, Fph);
                false -> xav_a64_p_get(xav_i1(Ins), P0, P1, P2, P3, P4, P5)
            end,
            IsSp = ((Dbase =:= 31) orelse
                (Dbase =:= 29) orelse
                (not ((Spm band xav_a64_reg_bit(Dbase, nil)) =:= 0))),
            IsTc = ((Dbase =:= 28) orelse (not ((Tcm band xav_a64_reg_bit(Dbase, nil)) =:= 0))),
            {values, SpSa, case al_truthy(IsSp) of
    true -> (SpUnk bor Dp);
    false -> SpUnk
end, case al_truthy(IsTc) of
    true -> xav_a64_sa_tc_or_unk(Tc, Dp);
    false -> Tc
end, (StM band 3071)};
        false ->
            {values, IsSt, Base, Lo, _Hi} = xav_a64_store_span(Ins),
            case (not al_truthy(IsSt)) of
                true -> {values, SpSa, SpUnk, Tc, 0};
                false ->
                    IsFp = xav_a64_fp_store_op_p(Op),
                    V1 = case al_truthy(IsFp) of
                        true -> xav_a64_fp_get(xav_i1(Ins), Fp0, Fp1, Fph);
                        false -> xav_a64_p_get(xav_i1(Ins), P0, P1, P2, P3, P4, P5)
                    end,
                    IsPr = ((Op =:= 'stp-off') orelse
                        (Op =:= 'stp-pre') orelse
                        (Op =:= 'stp-d-off') orelse
                        (Op =:= 'stp-q-off')),
                    V2 = case al_truthy(IsPr) of
                        true ->
                            case al_truthy(IsFp) of
                                true -> xav_a64_fp_get(xav_i2(Ins), Fp0, Fp1, Fph);
                                false -> xav_a64_p_get(xav_i2(Ins), P0, P1, P2, P3, P4, P5)
                            end;
                        false -> 0
                    end,
                    Vall = (V1 bor V2),
                    IsSpExact = ((Base =:= 31) andalso (SpRel =< 0)),
                    IsX29 = case (Base =:= 29) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case IsSpExact of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    ((not (SpOff =:= nil orelse SpOff =:= [])) andalso maps:is_key(Base, SpOff))
                            end
                    end,
                    Xlo = case (Base =:= 29) of
                        true -> Lo;
                        false -> case al_truthy(IsSpExact) of
                            true -> al_wrap((SpRel + Lo));
                            false -> case al_truthy(IsX29) of
                                true -> al_wrap((maps:get(Base, SpOff, nil) + Lo));
                                false -> Lo
                            end
                        end
                    end,
                    case (al_truthy(IsX29) andalso
                        ((Op =:= 'str-x') orelse (Op =:= 'stur-x') orelse (Op =:= 'str-d') orelse (Op =:= 'stur-d'))) of
                        true -> {values, xav_a64_sa_stk_put(SpSa, Xlo, V1), SpUnk, Tc, 0};
                        false -> case (al_truthy(IsX29) andalso
                            ((Op =:= 'stp-off') orelse (Op =:= 'stp-pre') orelse (Op =:= 'stp-d-off'))) of
                            true -> {values, xav_a64_sa_stk_put(xav_a64_sa_stk_put(SpSa, Xlo, V1), al_wrap((Xlo + 8)), V2), SpUnk, Tc, 0};
                            false -> case (al_truthy(IsX29) andalso ((Op =:= 'str-q') orelse (Op =:= 'stur-q'))) of
                                true -> {values, xav_a64_sa_stk_put(xav_a64_sa_stk_put(SpSa, Xlo, V1), al_wrap((Xlo + 8)), V1), SpUnk, Tc, 0};
                                false -> case (al_truthy(IsX29) andalso (Op =:= 'stp-q-off')) of
                                    true -> S1 = xav_a64_sa_stk_put(xav_a64_sa_stk_put(SpSa, Xlo, V1), al_wrap((Xlo + 8)), V1),
                                    S2 = xav_a64_sa_stk_put(xav_a64_sa_stk_put(S1, al_wrap((Xlo + 16)), V2), al_wrap((Xlo + 24)), V2),
                                    {values, S2, SpUnk, Tc, 0};
                                    false -> case ((Base =:= 31) orelse
                                        al_truthy(IsX29) orelse
                                        ((Base >= 0) andalso (Base < 31) andalso (not ((Spm band xav_bit(Base)) =:= 0)))) of
                                        true -> {values, SpSa, (SpUnk bor Vall), Tc, 0};
                                        false -> case ((Base =:= 28) andalso
                                            (Lo >= 512) andalso
                                            (Lo < 8704) andalso
                                            ((Op =:= 'str-x') orelse (Op =:= 'stur-x') orelse (Op =:= 'str-d') orelse (Op =:= 'stur-d'))) of
                                            true -> {values, SpSa, SpUnk, xav_a64_sa_tc_put(Tc, Lo, V1), 0};
                                            false -> case ((Base =:= 28) andalso
                                                (Lo >= 512) andalso
                                                (Lo < 8696) andalso
                                                ((Op =:= 'stp-off') orelse (Op =:= 'stp-d-off'))) of
                                                true -> {values, SpSa, SpUnk, xav_a64_sa_tc_put(xav_a64_sa_tc_put(Tc, Lo, V1), al_wrap((Lo + 8)), V2), 0};
                                                false -> case ((Base =:= 28) orelse
                                                    ((Base >= 0) andalso (Base < 31) andalso (not ((Tcm band xav_bit(Base)) =:= 0)))) of
                                                    true -> {values, SpSa, SpUnk, xav_a64_sa_tc_or_unk(Tc, Vall), 0};
                                                    false -> {values, SpSa, SpUnk, Tc, (xav_a64_p_get(Base, P0, P1, P2, P3, P4, P5) band 3071)}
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

%% Advance state `(p0..p5, fp0, fp1, fph, spm, tcm, tc, sp-sa, sp-unk, sp-rel, sp-off)` across one generic non-control
%% instruction `ins`, returning `(values next-st-vec stin tcrd)`.
% local
% -spec xav_a64_sa_step_generic(list(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), any(), any(), integer(), integer(), any(), integer(), boolean()) -> {list(), integer(), integer()}.
xav_a64_sa_step_generic(Ins, P0, P1, P2, P3, P4, P5, Fp0, Fp1, Fph, Spm, Tcm, Tc, SpSa, SpUnk, SpRel, SpOff, TcProbe, XstrB) ->
    Op = al_car(Ins),
    W30 = (xav_a64_gpr_write_mask(Ins) band 1073741823),
    Dm = xav_a64_fp_dest_mask(Ins),
    Vrm = xav_a64_gpr_val_read_mask(Ins),
    Spm1 = case (W30 =:= 0) of
        true -> Spm;
        false ->
            S0 = ((Spm band (W30 bxor 2147483647)) bor 536870912),
            S1 = case (not ((Vrm band (Spm band 2147483647)) =:= 0)) of
                true -> (S0 bor W30);
                false -> S0
            end,
            Z0 = case (((W30 band 1) =:= 0) andalso (not ((Spm band 2147483648) =:= 0))) of
                true -> 1;
                false -> 0
            end,
            Wr0 = ((Spm bsr 32) band 31),
            Wr = case ((Wr0 >= 31) orelse (not ((W30 band (1 bor xav_bit(Wr0))) =:= 0))) of
                true -> 31;
                false -> Wr0
            end,
            Z11 = case (((W30 band 2048) =:= 0) andalso (not ((Spm band 137438953472) =:= 0))) of
                true -> 1;
                false -> 0
            end,
            Okw0 = ((Spm bsr 38) band 31),
            Okw = case ((Okw0 >= 31) orelse (not ((W30 band xav_bit(Okw0)) =:= 0))) of
                true -> 31;
                false -> Okw0
            end,
            (xav_a64_spm_pack(S1, Z0, Wr, Z11, Okw) bor (case ((W30 band 1) =:= 0) of
    true -> (Spm band 8796093022208);
    false -> 0
end bor case ((W30 band 2) =:= 0) of
    true -> (Spm band 17592186044416);
    false -> 0
end))
    end,
    Tcm1 = case (W30 =:= 0) of
        true -> Tcm;
        false ->
            Tlo0 = (((Tcm band 1073741823) band (W30 bxor 1073741823)) bor 268435456),
            Tlo = case (not (((Vrm band 1073741823) band (Tcm band 1073741823)) =:= 0)) of
                true -> (Tlo0 bor W30);
                false -> Tlo0
            end,
            Nhi = ((Tcm bsr 30) band ((W30 band 536870911) bxor 536870911)),
            (Tlo bor al_wrap((Nhi bsl 30)))
    end,
    Sr1 = case ((Op =:= 'stp-pre') andalso (xav_i3(Ins) =:= 31)) of
        true ->
            case (SpRel =< 0) of
                true -> al_wrap((SpRel + al_wrap((8 * xav_i4(Ins)))));
                false -> 1
            end;
        false -> SpRel
    end,
    So1 = case (SpOff =:= nil orelse SpOff =:= []) of
        true -> nil;
        false -> xav_a64_spoff_del_mask(SpOff, W30)
    end,
    W = xav_a64_load_width(Op),
    {values, Gv, Tr1} = case (W30 =:= 0) of
        true -> {values, 0, 0};
        false -> case al_truthy(xav_a64_fp_to_gpr_op_p(Op)) of
            true -> {values, xav_a64_fp_read_mask(xav_a64_fp_src_mask(Ins), Fp0, Fp1, Fph, 0), 0};
            false -> case (W > 0) of
                true -> Di = xav_a64_dyn_index(Ins),
                B = case ((Op =:= 'ldp-off') orelse (Op =:= 'ldp-post')) of
                    true -> xav_i3(Ins);
                    false -> xav_i2(Ins)
                end,
                case (Di >= 0) of
                    true -> TcP = ((B =:= 28) orelse
                        (not ((Tcm band xav_a64_reg_bit(B, nil)) =:= 0)) orelse
                        (not ((Tcm band xav_a64_reg_bit(Di, nil)) =:= 0))),
                    {values, (case ((B =:= 31) orelse
    (not ((Spm band xav_a64_reg_bit(B, nil)) =:= 0)) orelse
    (not ((Spm band xav_a64_reg_bit(Di, nil)) =:= 0))) of
    true -> xav_a64_sa_stk_all(SpSa, SpUnk);
    false -> 0
end bor (case al_truthy(TcP) of
    true -> (512 bor xav_a64_sa_tc_out(Tc));
    false -> 0
end bor (case al_truthy(XstrB) of
    true -> 0;
    false -> xav_a64_p_get(B, P0, P1, P2, P3, P4, P5)
end bor xav_a64_p_get(Di, P0, P1, P2, P3, P4, P5)))), case al_truthy(TcP) of
    true -> 4294967296;
    false -> 0
end};
                    false -> xav_a64_sa_loadw(
                        B,
                        xav_a64_load_off(Ins),
                        W,
                        P0,
                        P1,
                        P2,
                        P3,
                        P4,
                        P5,
                        Spm,
                        Tcm,
                        Tc,
                        SpSa,
                        SpUnk,
                        SpRel,
                        SpOff,
                        TcProbe
                    )
                end;
                false -> {values, xav_a64_p_read_mask((Vrm band 1073741823), P0, P1, P2, P3, P4, P5, 0), 0}
            end
        end
    end,
    {values, Sp1, Su1, Tc1, St1} = case Op of
        AlCase_1 when AlCase_1 =:= 'add-r'; AlCase_1 =:= 'sub-r'; AlCase_1 =:= 'orr-r'; AlCase_1 =:= 'eor-r'; AlCase_1 =:= 'and-r'; AlCase_1 =:= csel; AlCase_1 =:= movk; AlCase_1 =:= mul; AlCase_1 =:= sdiv; AlCase_1 =:= udiv; AlCase_1 =:= madd; AlCase_1 =:= msub; AlCase_1 =:= 'add-r-lsl'; AlCase_1 =:= 'add-r-lsr'; AlCase_1 =:= 'add-r-asr'; AlCase_1 =:= 'orr-r-lsl'; AlCase_1 =:= 'add-ext'; AlCase_1 =:= 'sub-ext'; AlCase_1 =:= 'ldr-w'; AlCase_1 =:= 'ldur-w'; AlCase_1 =:= 'ldr-b'; AlCase_1 =:= 'ldur-b'; AlCase_1 =:= 'ldr-h'; AlCase_1 =:= 'ldur-h'; AlCase_1 =:= 'ldr-rx'; AlCase_1 =:= 'ldr-rb'; AlCase_1 =:= 'ldr-rd'; AlCase_1 =:= 'ldur-d'; AlCase_1 =:= 'ldr-d'; AlCase_1 =:= 'fcmp-d'; AlCase_1 =:= 'fadd-d'; AlCase_1 =:= 'fsub-d'; AlCase_1 =:= 'fmul-d'; AlCase_1 =:= 'fdiv-d'; AlCase_1 =:= 'fmov-dd'; AlCase_1 =:= 'fmov-di'; AlCase_1 =:= 'v-movi0'; AlCase_1 =:= 'fmov-dx'; AlCase_1 =:= 'fmov-xd'; AlCase_1 =:= 'scvtf-dx'; AlCase_1 =:= 'fcvtzs-xd'; AlCase_1 =:= 'v-dup-gpr' -> {values, SpSa, SpUnk, Tc, 0};
        _ -> xav_a64_sa_step_store(
            Ins,
            P0,
            P1,
            P2,
            P3,
            P4,
            P5,
            Fp0,
            Fp1,
            Fph,
            Spm,
            Tcm,
            Tc,
            SpSa,
            SpUnk,
            SpRel,
            SpOff
        )
    end,
    {values, Q0, Q1, Q2, Q3, Q4, Q5} = xav_a64_p_set_mask(W30, Gv, P0, P1, P2, P3, P4, P5),
    case (Dm =:= 0) of
        true -> {values, al_vec([Q0, Q1, Q2, Q3, Q4, Q5, Fp0, Fp1, Fph, Spm1, Tcm1, Tc1, Sp1, Su1, Sr1, So1]), St1, Tr1};
        false -> case ((Op =:= 'ldp-d-off') andalso
            ((xav_i3(Ins) =:= 29) orelse
                ((xav_i3(Ins) =:= 31) andalso (SpRel =< 0)) orelse
                ((not (SpOff =:= nil orelse SpOff =:= [])) andalso maps:is_key(xav_i3(Ins), SpOff)))) of
            true -> B_1 = xav_i3(Ins),
            Bo = case (B_1 =:= 29) of
                true -> 0;
                false -> case (B_1 =:= 31) of
                    true -> SpRel;
                    false -> maps:get(B_1, SpOff, nil)
                end
            end,
            Lo = al_wrap((Bo + al_wrap((8 * xav_i4(Ins))))),
            V1 = xav_a64_sa_stk_read(SpSa, SpUnk, Lo, 8),
            V2 = xav_a64_sa_stk_read(SpSa, SpUnk, al_wrap((Lo + 8)), 8),
            {values, A0, A1, Ah} = xav_a64_fp_set(xav_i1(Ins), V1, Fp0, Fp1, Fph),
            {values, N0, N1, Nh} = xav_a64_fp_set(xav_i2(Ins), V2, A0, A1, Ah),
            {values, al_vec([Q0, Q1, Q2, Q3, Q4, Q5, N0, N1, Nh, Spm1, Tcm1, Tc1, Sp1, Su1, Sr1, So1]), St1, Tr1};
            false -> {values, Fv, Tr2} = case Op of
                AlCase_2 when AlCase_2 =:= 'fmov-dx'; AlCase_2 =:= 'fmov-sx'; AlCase_2 =:= 'scvtf-dx' -> {values, xav_a64_p_get(xav_i2(Ins), P0, P1, P2, P3, P4, P5), 0};
                'v-dup-gpr' -> {values, xav_a64_p_get(xav_i3(Ins), P0, P1, P2, P3, P4, P5), 0};
                AlCase_3 when AlCase_3 =:= 'ldr-d'; AlCase_3 =:= 'ldur-d'; AlCase_3 =:= 'ldr-s'; AlCase_3 =:= 'ldur-s'; AlCase_3 =:= 'ldr-q'; AlCase_3 =:= 'ldur-q'; AlCase_3 =:= 'ldr-rd'; AlCase_3 =:= 'ldr-rs'; AlCase_3 =:= 'ldr-rq'; AlCase_3 =:= 'ldp-d-off'; AlCase_3 =:= 'ldp-q-off' -> B_2 = al_nth(case ((Op =:= 'ldp-d-off') orelse (Op =:= 'ldp-q-off')) of
    true -> 3;
    false -> 2
end, Ins),
                Di_1 = xav_a64_dyn_index(Ins),
                RoF64 = xav_a64_ro_sa_load_ok_p(Ins, SpOff),
                case (al_truthy(RoF64) andalso (Di_1 < 0)) of
                    true -> {values, 0, 0};
                    false -> case (Di_1 >= 0) of
                        true -> TcP_1 = ((B_2 =:= 28) orelse
                            (not ((Tcm band xav_a64_reg_bit(B_2, nil)) =:= 0)) orelse
                            (not ((Tcm band xav_a64_reg_bit(Di_1, nil)) =:= 0))),
                        {values, (case ((B_2 =:= 31) orelse
    (not ((Spm band xav_a64_reg_bit(B_2, nil)) =:= 0)) orelse
    (not ((Spm band xav_a64_reg_bit(Di_1, nil)) =:= 0))) of
    true -> xav_a64_sa_stk_all(SpSa, SpUnk);
    false -> 0
end bor (case al_truthy(TcP_1) of
    true -> (512 bor xav_a64_sa_tc_out(Tc));
    false -> 0
end bor (case al_truthy(RoF64) of
    true -> 0;
    false -> xav_a64_p_get(B_2, P0, P1, P2, P3, P4, P5)
end bor xav_a64_p_get(Di_1, P0, P1, P2, P3, P4, P5)))), case al_truthy(TcP_1) of
    true -> 4294967296;
    false -> 0
end};
                        false -> xav_a64_sa_loadw(
                            B_2,
                            xav_a64_load_off(Ins),
                            W,
                            P0,
                            P1,
                            P2,
                            P3,
                            P4,
                            P5,
                            Spm,
                            Tcm,
                            Tc,
                            SpSa,
                            SpUnk,
                            SpRel,
                            SpOff,
                            TcProbe
                        )
                    end
                end;
                _ -> {values, xav_a64_fp_read_mask(xav_a64_fp_src_mask(Ins), Fp0, Fp1, Fph, 0), 0}
            end,
            {values, N0_1, N1_1, Nh_1} = xav_a64_fp_set_mask(Dm, Fv, Fp0, Fp1, Fph),
            {values, al_vec([Q0, Q1, Q2, Q3, Q4, Q5, N0_1, N1_1, Nh_1, Spm1, Tcm1, Tc1, Sp1, Su1, Sr1, So1]), St1, (Tr1 bor Tr2)}
        end
    end.

%% Read `(values prov tcrd)` of a `w`-byte load from `[b + off]`: preserves full 12-bit provenance and records any
%% unwritten TC slot read bit into `tcrd`.
% local
% -spec xav_a64_sa_loadw(integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), any(), any(), integer(), integer(), any(), integer()) -> {integer(), integer()}.
xav_a64_sa_loadw(B, Off, W, P0, P1, P2, P3, P4, P5, Spm, Tcm, Tc, SpSa, SpUnk, SpRel, SpOff, TcProbe) ->
    case (B =:= 29) of
        true -> {values, xav_a64_sa_stk_read(SpSa, SpUnk, Off, W), 0};
        false -> case ((B =:= 31) andalso (SpRel =< 0)) of
            true -> {values, xav_a64_sa_stk_read(SpSa, SpUnk, al_wrap((SpRel + Off)), W), 0};
            false -> case ((not (SpOff =:= nil orelse SpOff =:= [])) andalso maps:is_key(B, SpOff)) of
                true -> {values, xav_a64_sa_stk_read(SpSa, SpUnk, al_wrap((maps:get(B, SpOff, nil) + Off)), W), 0};
                false -> case ((B =:= 31) orelse ((B >= 0) andalso (B < 31) andalso (not ((Spm band xav_bit(B)) =:= 0)))) of
                    true -> {values, xav_a64_sa_stk_all(SpSa, SpUnk), 0};
                    false -> case (B =:= 28) of
                        true -> xav_a64_sa_tc_read_info(Tc, Off, W, TcProbe);
                        false -> case ((B >= 0) andalso (B < 31) andalso (not ((Tcm band xav_bit(B)) =:= 0))) of
                            true -> {values, (512 bor xav_a64_sa_tc_out(Tc)), 4294967296};
                            false -> {values, xav_a64_p_get(B, P0, P1, P2, P3, P4, P5), 0}
                        end
                    end
                end
            end
        end
    end.

%% Update unboxed `sp-rel` (`sp - x29`, `<= 0` known or `1` unknown) and `sp-off` across a 1-source GPR/SP arithmetic op.
% local
% -spec xav_a64_sa_step_sp_alu(atom(), list(), integer(), integer(), integer(), any(), integer()) -> {integer(), any()}.
xav_a64_sa_step_sp_alu(Op, Ins, D, Sr, SpRel, SpOff, FnFl) ->
    case ((D =:= 29) andalso (Op =:= 'mov-rr') andalso (Sr =:= 31)) of
        true -> {values, 0, SpOff};
        false -> case ((D =:= 31) andalso (Op =:= 'mov-rr') andalso (Sr =:= 29)) of
            true -> {values, 0, SpOff};
            false -> case ((D =:= 31) andalso
                ((Op =:= 'add-i') orelse (Op =:= 'sub-i') orelse (Op =:= 'add-i12') orelse (Op =:= 'sub-i12')) andalso
                (Sr =:= 31) andalso
                (SpRel =< 0)) of
                true -> {values, al_wrap((SpRel + case (Op =:= 'add-i') of
    true -> xav_i3(Ins);
    false -> case (Op =:= 'sub-i') of
        true -> al_wrap((0 - xav_i3(Ins)));
        false -> case (Op =:= 'add-i12') of
            true -> al_wrap((4096 * xav_i3(Ins)));
            false -> al_wrap((-4096 * xav_i3(Ins)))
        end
    end
end)), SpOff};
                false -> case (D =:= 31) of
                    true -> {values, 1, SpOff};
                    false -> case (((Op =:= 'mov-rr') orelse
                            (Op =:= 'add-i') orelse
                            (Op =:= 'sub-i') orelse
                            (Op =:= 'add-i12') orelse
                            (Op =:= 'sub-i12')) andalso
                        ((Sr =:= 29) orelse
                            ((Sr =:= 31) andalso (SpRel =< 0)) orelse
                            ((not (SpOff =:= nil orelse SpOff =:= [])) andalso maps:is_key(Sr, SpOff)))) of
                        true -> Bo = case (Sr =:= 29) of
                            true -> 0;
                            false -> case (Sr =:= 31) of
                                true -> SpRel;
                                false -> maps:get(Sr, SpOff, nil)
                            end
                        end,
                        Dl = case (Op =:= 'mov-rr') of
                            true -> 0;
                            false -> case (Op =:= 'add-i') of
                                true -> xav_i3(Ins);
                                false -> case (Op =:= 'sub-i') of
                                    true -> al_wrap((0 - xav_i3(Ins)));
                                    false -> case (Op =:= 'add-i12') of
                                        true -> al_wrap((4096 * xav_i3(Ins)));
                                        false -> al_wrap((-4096 * xav_i3(Ins)))
                                    end
                                end
                            end
                        end,
                        S0 = case (SpOff =:= nil orelse SpOff =:= []) of
                            true -> nil;
                            false -> xav_a64_spoff_del(SpOff, D)
                        end,
                        {values, SpRel, al_put(case (S0 =:= nil orelse S0 =:= []) of
    true -> #{};
    false -> S0
end, D, al_wrap((Bo + Dl)))};
                        false -> case ((Op =:= 'sub-i') andalso
                            (D =:= 0) andalso
                            (xav_i3(Ins) =:= 5) andalso
                            al_truthy(fixnump(Sr)) andalso
                            (Sr >= 0) andalso
                            (Sr < 19) andalso
                            (not (SpOff =:= nil orelse SpOff =:= [])) andalso
                            maps:is_key(al_wrap((100 + Sr)), SpOff)) of
                            true -> V = maps:get(al_wrap((100 + Sr)), SpOff, nil),
                            S0_1 = xav_a64_spoff_del(SpOff, 0),
                            {values, SpRel, al_put(case (S0_1 =:= nil orelse S0_1 =:= []) of
    true -> #{};
    false -> S0_1
end, 201, V)};
                            false -> case (((Op =:= 'add-i') orelse (Op =:= 'add-i12')) andalso
                                al_truthy(fixnump(D)) andalso
                                (D >= 0) andalso
                                (D < 30) andalso
                                al_truthy(fixnump(Sr)) andalso
                                (not (SpOff =:= nil orelse SpOff =:= [])) andalso
                                (not (xav_a64_xstr_step_add(Op, Ins, al_map_get_or(SpOff, al_wrap((300 + Sr)), 0)) =:= 0))) of
                                true -> Nm = xav_a64_xstr_step_add(Op, Ins, al_map_get_or(SpOff, al_wrap((300 + Sr)), 0)),
                                S0_2 = xav_a64_spoff_del(SpOff, D),
                                {values, SpRel, al_put(case (S0_2 =:= nil orelse S0_2 =:= []) of
    true -> #{};
    false -> S0_2
end, al_wrap((300 + D)), Nm)};
                                false -> case ((Op =:= 'mov-rr') andalso
                                    al_truthy(fixnump(D)) andalso
                                    (D >= 0) andalso
                                    (D < 30) andalso
                                    al_truthy(fixnump(Sr)) andalso
                                    (not (SpOff =:= nil orelse SpOff =:= [])) andalso
                                    maps:is_key(al_wrap((300 + Sr)), SpOff)) of
                                    true -> S0_3 = xav_a64_spoff_del(SpOff, D),
                                    {values, SpRel, al_put(case (S0_3 =:= nil orelse S0_3 =:= []) of
    true -> #{};
    false -> S0_3
end, al_wrap((300 + D)), maps:get(al_wrap((300 + Sr)), SpOff, nil))};
                                    false -> case ((not ((FnFl band 2) =:= 0)) andalso
                                        (Op =:= 'mov-rr') andalso
                                        (D >= 19) andalso
                                        (D =< 25) andalso
                                        al_truthy(fixnump(Sr)) andalso
                                        (Sr >= 0) andalso
                                        (Sr < 19)) of
                                        true -> S0_4 = xav_a64_spoff_del(SpOff, D),
                                        {values, SpRel, al_put(case (S0_4 =:= nil orelse S0_4 =:= []) of
    true -> #{};
    false -> S0_4
end, al_wrap((100 + Sr)), D)};
                                        false -> case (SpOff =:= nil orelse SpOff =:= []) of
                                            true -> {values, SpRel, nil};
                                            false -> {values, SpRel, xav_a64_spoff_del(SpOff, D)}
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

%% Pack `(z0, wr-reg, z11, ok-wr)` into high bits of `spm` (bit 31 = `x0 == 0`; bits 32..36 = callee-saved reg `19..25`
%% proven writable when `x0 != 0`; bit 37 = `x11 == 0`; bits 38..42 = callee-saved reg already proven writable on all
%% paths reaching here), keeping low 31 bits `spm[0..30]` unchanged.
% local
% -spec xav_a64_spm_pack(integer(), integer(), integer(), integer(), integer()) -> integer().
xav_a64_spm_pack(Spm31, Z0, Wr, Z11, Okw) ->
    ((Spm31 band 2147483647) bor (case (Z0 =:= 0) of
    true -> 0;
    false -> 2147483648
end bor (al_wrap(((Wr band 31) bsl 32)) bor (case (Z11 =:= 0) of
    true -> 0;
    false -> 137438953472
end bor al_wrap(((Okw band 31) bsl 38)))))).

%% Update `spm`'s high `(z0, wr, z11, okw)` metadata across a GPR write to register `d`: `(movz 0 0 0)` or `(mov-rr 0 11)`
%% with `z11=1` sets `z0=1`; `(movz 0 1 0)` sets `wr=okw`; `(movz 11 0 0)` sets `z11=1`; `(cset 0 "ne")` after
%% `(cmp-i 0 0)` and `(and-r 0 0 _)` preserve `wr`.
% local
% -spec xav_a64_spm_meta_step(atom(), list(), list(), integer(), integer(), integer(), integer()) -> integer().
xav_a64_spm_meta_step(Op, Ins, Imap, S, I, Spm, D) ->
    Z0 = case ((Spm band 2147483648) =:= 0) of
        true -> 0;
        false -> 1
    end,
    Wr = ((Spm bsr 32) band 31),
    Z11 = case ((Spm band 137438953472) =:= 0) of
        true -> 0;
        false -> 1
    end,
    Okw = ((Spm bsr 38) band 31),
    Okw1 = case (D =:= Okw) of
        true -> 31;
        false -> Okw
    end,
    Nt5 = (Spm band 8796093022208),
    Nt51 = (Spm band 17592186044416),
    case (D =:= 0) of
        true -> Nt5b = case ((Op =:= movz) andalso
            (xav_i3(Ins) =:= 0) andalso
            al_truthy(fixnump(xav_i2(Ins))) andalso
            (not ((xav_i2(Ins) band 7) =:= 5)) andalso
            (not ((xav_i2(Ins) band 7) =:= 1))) of
            true -> 8796093022208;
            false -> 0
        end,
        ((Nt5b bor Nt51) bor case ((Op =:= movz) andalso (xav_i2(Ins) =:= 0) andalso (xav_i3(Ins) =:= 0)) of
    true -> xav_a64_spm_pack(Spm, 1, 31, Z11, Okw1);
    false -> case ((Op =:= movz) andalso (xav_i2(Ins) =:= 1) andalso (xav_i3(Ins) =:= 0)) of
        true -> xav_a64_spm_pack(Spm, 0, Okw1, Z11, Okw1);
        false -> case ((Op =:= 'mov-rr') andalso (xav_i2(Ins) =:= 11) andalso (Z11 =:= 1)) of
            true -> xav_a64_spm_pack(Spm, 1, 31, Z11, Okw1);
            false -> case ((Op =:= 'mov-rr') andalso
                al_truthy(fixnump(xav_i2(Ins))) andalso
                (xav_i2(Ins) >= 0) andalso
                (xav_i2(Ins) < 30) andalso
                (xav_a64_sa_find_k48(
                    Imap,
                    al_wrap((I - 1)),
                    case (al_wrap((I - 20)) > 0) of
                        true -> al_wrap((I - 20));
                        false -> 0
                    end,
                    xav_i2(Ins)
                ) =:= 0)) of
                true -> xav_a64_spm_pack(Spm, 1, 31, Z11, Okw1);
                false -> case ((Op =:= cset) andalso
                    (xav_i2(Ins) =:= "ne") andalso
                    (Wr < 31) andalso
                    (I > S) andalso
                    al_truthy(begin
                        Pv = al_at(Imap, al_wrap((I - 1))),
                        ((al_car(Pv) =:= 'cmp-i') andalso (xav_i1(Pv) =:= 0) andalso (xav_i2(Pv) =:= 0))
                    end)) of
                    true -> xav_a64_spm_pack(Spm, 0, Wr, Z11, Okw1);
                    false -> case ((Op =:= 'and-r') andalso (Wr < 31) andalso ((xav_i2(Ins) =:= 0) orelse (xav_i3(Ins) =:= 0))) of
                        true -> xav_a64_spm_pack(Spm, 0, Wr, Z11, Okw1);
                        false -> xav_a64_spm_pack(Spm, 0, 31, Z11, Okw1)
                    end
                end
            end
        end
    end
end);
        false -> case (D =:= 1) of
            true -> (Spm band 17592186044415);
            false -> case (D =:= 11) of
                true -> ((Nt5 bor Nt51) bor xav_a64_spm_pack(
    Spm,
    Z0,
    case (D =:= Wr) of
        true -> 31;
        false -> Wr
    end,
    case ((Op =:= movz) andalso (xav_i2(Ins) =:= 0) andalso (xav_i3(Ins) =:= 0)) of
        true -> 1;
        false -> 0
    end,
    Okw1
));
                false -> case ((D =:= Wr) orelse (D =:= Okw)) of
                    true -> ((Nt5 bor Nt51) bor xav_a64_spm_pack(
    Spm,
    Z0,
    case (D =:= Wr) of
        true -> 31;
        false -> Wr
    end,
    Z11,
    Okw1
));
                    false -> Spm
                end
            end
        end
    end.

%% Resolve `(values wr-reg wr-slot)` for `(bl "rt_w1d_vec_writable")` at `imap[i]` following `(sub-i 0 r 5)`:
%% returns `wr-reg` in `19..25` directly or via `sp-off[100+r]` alias, and `wr-slot < 0` when `sp-off[100+r]` names a
%% spilled `x29` frame slot.
% local
% -spec xav_a64_sa_bl_wr_info(any(), list(), integer(), integer(), any()) -> {integer(), integer()}.
xav_a64_sa_bl_wr_info(Tgt, Imap, S, I, SpOff) ->
    case ((Tgt =:= "rt_w1d_vec_writable") andalso (I > S)) of
        true ->
            Pv = al_at(Imap, al_wrap((I - 1))),
            case ((al_car(Pv) =:= 'sub-i') andalso
                (xav_i1(Pv) =:= 0) andalso
                (xav_i3(Pv) =:= 5) andalso
                al_truthy(fixnump(xav_i2(Pv)))) of
                true ->
                    R = xav_i2(Pv),
                    case ((R >= 19) andalso (R =< 25)) of
                        true -> {values, R, 0};
                        false -> case ((not (SpOff =:= nil orelse SpOff =:= [])) andalso maps:is_key(201, SpOff)) of
                            true -> V = maps:get(201, SpOff, nil),
                            case (V < 0) of
                                true -> {values, 31, V};
                                false -> {values, V, 0}
                            end;
                            false -> case ((R >= 0) andalso
                                (R < 19) andalso
                                (not (SpOff =:= nil orelse SpOff =:= [])) andalso
                                maps:is_key(al_wrap((100 + R)), SpOff)) of
                                true -> V_1 = maps:get(al_wrap((100 + R)), SpOff, nil),
                                case (V_1 < 0) of
                                    true -> {values, 31, V_1};
                                    false -> {values, V_1, 0}
                                end;
                                false -> {values, 31, 0}
                            end
                        end
                    end;
                false -> {values, 31, 0}
            end;
        false -> {values, 31, 0}
    end.

%% Return callee-saved register `v` (19..25) when `bl "rt_w1d_vec_writable"` at `imap[i]` directly follows `(sub-i 0 v 5)`;
%% else `31` (none).
% -spec xav_a64_sa_bl_wr_reg(any(), list(), integer(), integer()) -> integer().
xav_a64_sa_bl_wr_reg(Tgt, Imap, S, I) ->
    {values, Wr, _Sl} = xav_a64_sa_bl_wr_info(Tgt, Imap, S, I, nil),
    Wr.

%% Step a non-tail `bl` or `blr` call in `xav-a64-sa-blk-step`, returning `(values call-vec acc1)`.
% local
% -spec xav_a64_sa_step_call(list(), atom(), list(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), any(), any(), integer(), any(), list()) -> {list(), list()}.
xav_a64_sa_step_call(Fctx, Op, Ins, S, I, P0, P1, Fp0, Fp1, Fph, Spm, Tcm, Tc, SpSa, SpUnk, SpOff, Acc) ->
    Imap = al_at(Fctx, 0),
    IsBl = (Op =:= bl),
    Tgt = case al_truthy(IsBl) of
        true -> xav_i1(Ins);
        false -> nil
    end,
    {values, _U, Sv, RtPm} = case al_truthy(IsBl) of
        true -> xav_a64_sa_resolve_tgt(Tgt, al_at(Fctx, 2), al_at(Fctx, 3), al_at(Fctx, 5), al_at(Fctx, 7), Imap, I);
        false ->
            Ar = xav_a64_sa_ind_call_arity(
                Imap,
                al_wrap((I - 1)),
                case (al_wrap((I - 16)) > S) of
                    true -> al_wrap((I - 16));
                    false -> S
                end
            ),
            Cs = xav_a64_sa_cstin_for(al_at(Fctx, 5), al_at(Fctx, 7), Ar),
            {values, nil, al_vec([
    al_at(Fctx, 3),
    0,
    0,
    0,
    0,
    Cs,
    -281474976710657,
    case ((Cs band 512) =:= 0) of
        true -> 0;
        false -> 8589934591
    end
]), 0}
    end,
    StP = case al_truthy(IsBl) of
        true ->
            ((Tgt =:= "rt_call_clo") orelse (Tgt =:= "rt_b_funcall") orelse (Tgt =:= "rt_b_apply"));
        false -> nil
    end,
    {values, Np0a, Np1, Nfp0, Nfp1, Nfph, Ntc, Nstin, Ptcr} = xav_a64_sa_call_effect(
        Sv,
        RtPm,
        P0,
        P1,
        Fp0,
        Fp1,
        Fph,
        Tc,
        StP,
        case al_truthy(StP) of
            true ->
                xav_a64_sa_staged_prov(
                    Tgt,
                    Imap,
                    S,
                    I,
                    case (Sv =:= nil orelse Sv =:= []) of
                        true -> 0;
                        false -> (al_at(Sv, 5) band 1023)
                    end,
                    SpSa,
                    SpUnk,
                    SpOff
                );
            false -> 0
        end,
        al_at(Fctx, 6)
    ),
    Np0 = case (al_truthy(IsBl) andalso
        ((Tgt =:= "rt_b_at") orelse (Tgt =:= "rt_b_vec_ref")) andalso
        ((P0 band 1023) =:= 0) andalso
        ((not ((Spm band 8796093022208) =:= 0)) orelse al_truthy(xav_a64_tcm_nt5_p(Tcm, 0)))) of
        true -> 0;
        false -> Np0a
    end,
    {values, Wr, Wsl} = case al_truthy(IsBl) of
        true -> xav_a64_sa_bl_wr_info(Tgt, Imap, S, I, SpOff);
        false -> {values, 31, 0}
    end,
    Acc0 = case (Nstin =:= 0) of
        true -> Acc;
        false -> al_put(Acc, 5, (al_at(Acc, 5) bor Nstin))
    end,
    Acc1 = case (Ptcr =:= 0) of
        true -> Acc0;
        false -> al_put(Acc0, 7, (al_at(Acc0, 7) bor Ptcr))
    end,
    Nt5 = case ((is_tuple(Sv) andalso element(1, Sv) =:= al_vec) andalso
        ((al_at(Sv, 0) band 2199023255552) =:= 0) andalso
        al_truthy(xav_a64_sa_in_nt5_p((al_at(Sv, 1) band 1023), P0, P1, Fp0, Fp1, Fph, Tc, Tcm))) of
        true -> 8796093022208;
        false -> 0
    end,
    Nt51 = case ((is_tuple(Sv) andalso element(1, Sv) =:= al_vec) andalso
        ((al_at(Sv, 0) band 4398046511104) =:= 0) andalso
        al_truthy(xav_a64_sa_in_nt5_p(((al_at(Sv, 1) bsr 10) band 1023), P0, P1, Fp0, Fp1, Fph, Tc, Tcm))) of
        true -> 17592186044416;
        false -> 0
    end,
    Spm1 = (xav_a64_spm_pack(((Spm band 1073217536) bor 536870912), 0, Wr, 0, ((Spm bsr 38) band 31)) bor (Nt5 bor Nt51)),
    Nhi = (((Tcm bsr 30) band 536346624) bor (case ((not (Nt5 =:= 0)) orelse ((Np0 band 2047) =:= 0)) of
    true -> 1;
    false -> 0
end bor case ((not (Nt51 =:= 0)) orelse (((Np0 bsr 12) band 2047) =:= 0)) of
    true -> 2;
    false -> 0
end)),
    Tcm1 = ((((Tcm band 1073741823) band 1073217536) bor 268435456) bor al_wrap((Nhi bsl 30))),
    So0 = case (SpOff =:= nil orelse SpOff =:= []) of
        true -> nil;
        false -> xav_a64_spoff_del_mask(SpOff, 524287)
    end,
    So1 = case (Wsl < 0) of
        true ->
            al_put(case (So0 =:= nil orelse So0 =:= []) of
    true -> #{};
    false -> So0
end, 200, Wsl);
        false -> So0
    end,
    {values, al_vec([Np0, Np1, Nfp0, Nfp1, Nfph, Spm1, Tcm1, Ntc, So1]), Acc1}.

%% Step a terminator branch (`b`, `bcond`, `cbz`, `cbnz`, `tbz`, `tbnz`, `br`) in `xav-a64-sa-blk-step`, folding
%% direct or indirect tail transfers into `acc` and returning `(values st-out acc1 dead-p)`.
% local
% -spec xav_a64_sa_step_branch(list(), atom(), list(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), any(), any(), integer(), integer(), any(), integer(), list()) -> {list(), list(), boolean()}.
xav_a64_sa_step_branch(Fctx, Op, Ins, S, I, P0, P1, P2, P3, P4, P5, Fp0, Fp1, Fph, Spm, Tcm, Tc, SpSa, SpUnk, SpRel, SpOff, X0k, Acc) ->
    Imap = al_at(Fctx, 0),
    StOut = al_vec([P0, P1, P2, P3, P4, P5, Fp0, Fp1, Fph, Spm, Tcm, Tc, SpSa, SpUnk, SpRel, SpOff, X0k]),
    case (Op =:= br) of
        true ->
            case (al_truthy(xav_a64_match_jtbl_br_p(Imap, I, xav_i1(Ins))) orelse
                (xav_a64_catch_unwind_len(Imap, S, al_wrap((I + 1))) > 0)) of
                true -> {values, StOut, Acc, true};
                false ->
                    Ar = xav_a64_sa_ind_call_arity(
                        Imap,
                        al_wrap((I - 1)),
                        case (al_wrap((I - 16)) > S) of
                            true -> al_wrap((I - 16));
                            false -> S
                        end
                    ),
                    Cs = xav_a64_sa_cstin_for(al_at(Fctx, 5), al_at(Fctx, 7), Ar),
                    {values, Np0, Np1, Nfp0, Nfp1, Nfph, Ntc, Nstin, Ptcr} = xav_a64_sa_call_effect(
                        al_vec([
                            al_at(Fctx, 3),
                            0,
                            0,
                            0,
                            0,
                            Cs,
                            -281474976710657,
                            case ((Cs band 512) =:= 0) of
                                true -> 0;
                                false -> 8589934591
                            end
                        ]),
                        0,
                        P0,
                        P1,
                        Fp0,
                        Fp1,
                        Fph,
                        Tc,
                        nil,
                        0,
                        al_at(Fctx, 6)
                    ),
                    Acc0 = case (Nstin =:= 0) of
                        true -> Acc;
                        false -> al_put(Acc, 5, (al_at(Acc, 5) bor Nstin))
                    end,
                    Acc0b = case (Ptcr =:= 0) of
                        true -> Acc0;
                        false -> al_put(Acc0, 7, (al_at(Acc0, 7) bor Ptcr))
                    end,
                    Nt5 = (((al_at(Fctx, 3) band 2199023255552) =:= 0) andalso ((Np0 band 1023) =:= 0)),
                    Nt51 = (((al_at(Fctx, 3) band 4398046511104) =:= 0) andalso (((Np0 bsr 12) band 1023) =:= 0)),
                    Acc1 = xav_a64_sa_acc_ret(
                        Np0,
                        Np1,
                        Nfp0,
                        Nfp1,
                        Nfph,
                        Ntc,
                        -281474976710657,
                        Nt5,
                        Nt51,
                        al_at(Fctx, 4),
                        Acc0b
                    ),
                    {values, StOut, Acc1, true}
            end;
        false ->
            Tgt = case Op of
                b -> xav_i1(Ins);
                AlCase_1 when AlCase_1 =:= tbz; AlCase_1 =:= tbnz -> xav_i3(Ins);
                _ -> xav_i2(Ins)
            end,
            case (is_list(Tgt) andalso
                (not maps:is_key(xav_lbl_key(Tgt), al_at(Fctx, 1))) andalso
                (not al_truthy(xav_a64_trap_lbl_p(Tgt)))) of
                true ->
                    {values, _U, Sv, RtPm} = xav_a64_sa_resolve_tgt(Tgt, al_at(Fctx, 2), al_at(Fctx, 3), al_at(Fctx, 5), al_at(Fctx, 7), Imap, I),
                    StP = ((Tgt =:= "rt_call_clo") orelse (Tgt =:= "rt_b_funcall") orelse (Tgt =:= "rt_b_apply")),
                    {values, Np0_1, Np1_1, Nfp0_1, Nfp1_1, Nfph_1, Ntc_1, Nstin_1, Ptcr_1} = xav_a64_sa_call_effect(
                        Sv,
                        RtPm,
                        P0,
                        P1,
                        Fp0,
                        Fp1,
                        Fph,
                        Tc,
                        StP,
                        case al_truthy(StP) of
                            true ->
                                xav_a64_sa_staged_prov(
                                    Tgt,
                                    Imap,
                                    S,
                                    I,
                                    case (Sv =:= nil orelse Sv =:= []) of
                                        true -> 0;
                                        false -> (al_at(Sv, 5) band 1023)
                                    end,
                                    SpSa,
                                    SpUnk,
                                    SpOff
                                );
                            false -> 0
                        end,
                        al_at(Fctx, 6)
                    ),
                    Acc0_1 = case (Nstin_1 =:= 0) of
                        true -> Acc;
                        false -> al_put(Acc, 5, (al_at(Acc, 5) bor Nstin_1))
                    end,
                    Acc0b_1 = case (Ptcr_1 =:= 0) of
                        true -> Acc0_1;
                        false -> al_put(Acc0_1, 7, (al_at(Acc0_1, 7) bor Ptcr_1))
                    end,
                    Tk = case ((is_tuple(Sv) andalso element(1, Sv) =:= al_vec) andalso (al_len(Sv) >= 7)) of
                        true -> al_at(Sv, 6);
                        false -> -281474976710657
                    end,
                    Nt5_1 = case (is_tuple(Sv) andalso element(1, Sv) =:= al_vec) of
                        true ->
                            case ((al_at(Sv, 0) band 2199023255552) =:= 0) of
                                true ->
                                    xav_a64_sa_in_nt5_p((al_at(Sv, 1) band 1023), P0, P1, Fp0, Fp1, Fph, Tc, Tcm);
                                false -> nil
                            end;
                        false -> nil
                    end,
                    Nt51_1 = case (is_tuple(Sv) andalso element(1, Sv) =:= al_vec) of
                        true ->
                            case ((al_at(Sv, 0) band 4398046511104) =:= 0) of
                                true ->
                                    xav_a64_sa_in_nt5_p(((al_at(Sv, 1) bsr 10) band 1023), P0, P1, Fp0, Fp1, Fph, Tc, Tcm);
                                false -> nil
                            end;
                        false -> nil
                    end,
                    Acc1_1 = xav_a64_sa_acc_ret(
                        Np0_1,
                        Np1_1,
                        Nfp0_1,
                        Nfp1_1,
                        Nfph_1,
                        Ntc_1,
                        Tk,
                        Nt5_1,
                        Nt51_1,
                        al_at(Fctx, 4),
                        Acc0b_1
                    ),
                    {values, StOut, Acc1_1, (Op =:= b)};
                false ->
                    {values, StOut, Acc, case (Op =:= b) of
    true ->
        case is_list(Tgt) of true -> xav_a64_trap_lbl_p(Tgt); false -> nil end;
    false -> nil
end}
            end
    end.

%% Step `(spm, sp-off, tcm)` across `(adr-lbl d lbl)` or `(adr-lbl-add d lbl add)` in `xav-a64-sa-blk-step`.
% local
% -spec xav_a64_sa_step_adr(atom(), list(), list(), integer(), integer(), integer(), any(), integer(), xai_str_int_map(), integer()) -> {integer(), any(), integer()}.
xav_a64_sa_step_adr(Op, Ins, Imap, S, I, Spm, SpOff, Tcm, Xlens, FnFl) ->
    D = xav_i1(Ins),
    Spm0 = case ((not ((FnFl band 2) =:= 0)) orelse (D =:= 0) orelse (D =:= 1) orelse (D =:= 11)) of
        true -> xav_a64_spm_meta_step(Op, Ins, Imap, S, I, Spm, D);
        false -> Spm
    end,
    NtOk = ((Op =:= 'adr-lbl') orelse
        ((not ((xav_i3(Ins) band 7) =:= 5)) andalso (not ((xav_i3(Ins) band 7) =:= 1)))),
    Spm1 = case (D =:= 0) of
        true -> case al_truthy(NtOk) of
            true -> (Spm0 bor 8796093022208);
            false -> (Spm0 band 26388279066623)
        end;
        false -> case (D =:= 1) of
            true -> case al_truthy(NtOk) of
                true -> (Spm0 bor 17592186044416);
                false -> (Spm0 band 17592186044415)
            end;
            false -> Spm0
        end
    end,
    So0 = case (SpOff =:= nil orelse SpOff =:= []) of
        true -> nil;
        false -> xav_a64_spoff_del(SpOff, D)
    end,
    So1 = case ((Op =:= 'adr-lbl-add') andalso
        al_truthy(fixnump(D)) andalso
        (D >= 0) andalso
        (D < 30) andalso
        (xav_i3(Ins) =:= 2) andalso
        is_list(xav_i2(Ins)) andalso
        al_truthy(xav_amir_user_ns_p(xav_i2(Ins), "xstr_"))) of
        true -> Bl = al_map_get_or(Xlens, xav_i2(Ins), -1),
        case ((Bl > 0) andalso (Bl =< 16777215)) of
            true ->
                al_put(case (So0 =:= nil orelse So0 =:= []) of
    true -> #{};
    false -> So0
end, al_wrap((300 + D)), al_wrap((-281474976720000 - Bl)));
            false -> So0
        end;
        false -> case ((Op =:= 'adr-lbl') andalso
            al_truthy(fixnump(D)) andalso
            (D >= 0) andalso
            (D < 30) andalso
            is_list(xav_i2(Ins)) andalso
            al_truthy(xav_amir_user_ns_p(xav_i2(Ins), "xba_dfk_"))) of
            true -> al_put(case (So0 =:= nil orelse So0 =:= []) of
    true -> #{};
    false -> So0
end, al_wrap((300 + D)), -281474976710667);
            false -> So0
        end
    end,
    Tcm1 = case al_truthy(fixnump(D)) of
        true -> xav_a64_tcm_set_nt5(Tcm, D, NtOk);
        false -> Tcm
    end,
    {values, Spm1, So1, Tcm1}.

%% Step one 2-source GPR ALU / `csel` instruction in `xav-a64-sa-blk-step`, returning `(values v spm1 tcm1 so1 xk1)`.
% local
% -spec xav_a64_sa_step_alu2(any(), list(), list(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), any(), integer(), boolean()) -> {integer(), integer(), integer(), any(), integer()}.
xav_a64_sa_step_alu2(Op, Ins, Imap, S, I, D, P0, P1, P2, P3, P4, P5, Spm, Tcm, SpOff, X0k, HasWr) ->
    S1 = xav_i2(Ins),
    S2 = xav_i3(Ins),
    Db = xav_bit(D),
    K = (Db bxor 2147483647),
    Bm = (case (al_truthy(fixnump(S1)) andalso (S1 >= 0) andalso (S1 < 31)) of
    true -> xav_bit(S1);
    false -> 0
end bor case (al_truthy(fixnump(S2)) andalso (S2 >= 0) andalso (S2 < 31)) of
    true -> xav_bit(S2);
    false -> 0
end),
    V = (xav_a64_p_get(S1, P0, P1, P2, P3, P4, P5) bor xav_a64_p_get(S2, P0, P1, P2, P3, P4, P5)),
    Ns0 = ((Spm band (K bor 35182224605184)) bor 536870912),
    Ns1 = case ((not ((Spm band Bm) =:= 0)) orelse (S1 =:= 31) orelse (S2 =:= 31)) of
        true -> (Ns0 bor Db);
        false -> Ns0
    end,
    Ns = case (al_truthy(HasWr) orelse (D =:= 0) orelse (D =:= 1) orelse (D =:= 11)) of
        true -> xav_a64_spm_meta_step(Op, Ins, Imap, S, I, Ns1, D);
        false -> Ns1
    end,
    Nt0 = (((Tcm band 1073741823) band K) bor (268435456 bor (Tcm band 576460751229681664))),
    Tcm1 = xav_a64_sa_csel_tcm(
        Op,
        D,
        S1,
        S2,
        P0,
        P1,
        P2,
        P3,
        P4,
        P5,
        case (not (((Tcm band 1073741823) band Bm) =:= 0)) of
            true -> (Nt0 bor Db);
            false -> Nt0
        end
    ),
    {values, V, Ns, Tcm1, case (SpOff =:= nil orelse SpOff =:= []) of
    true -> nil;
    false -> xav_a64_spoff_del(SpOff, D)
end, case (D =:= 0) of
    true -> -281474976710657;
    false -> X0k
end}.

%% Compute `x0k` after a 1-source ALU op writing `d` from `sr` (propagating `sp-off[390]` on `mov-rr 0 1` across blocks).
% local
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
% local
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

%% Step provenance state across block `imap[i..e)` (where `fctx` is `(vec imap l2b sums clo-gen ret-m clo-stin tc-probe clo-astin)`),
%% accumulating return, downward-store, TC-read, and `x0`-discriminant summary into 8-vec `acc`.
% local
% -spec xav_a64_sa_blk_step(list(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), any(), any(), integer(), integer(), any(), integer(), list()) -> {list(), list(), boolean()}.
xav_a64_sa_blk_step(Fctx, S, I, E, P0, P1, P2, P3, P4, P5, Fp0, Fp1, Fph, Spm, Tcm, Tc, SpSa, SpUnk, SpRel, SpOff, X0k, Acc) ->
    case (I >= E) of
        true -> {values, al_vec([P0, P1, P2, P3, P4, P5, Fp0, Fp1, Fph, Spm, Tcm, Tc, SpSa, SpUnk, SpRel, SpOff, X0k]), Acc, nil};
        false ->
            Imap = al_at(Fctx, 0),
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            FnFl = al_at(Fctx, 9),
            IsRo = (not ((FnFl band 1) =:= 0)),
            HasWr = (not ((FnFl band 2) =:= 0)),
            case Op of
                AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= 'cmp-i'; AlCase_1 =:= 'cmp-r'; AlCase_1 =:= 'tst-bm'; AlCase_1 =:= 'cmp-sp'; AlCase_1 =:= 'ccmp-i'; AlCase_1 =:= nop; AlCase_1 =:= align32; AlCase_1 =:= 'fcmp-d'; AlCase_1 =:= 'fcmp-s'; AlCase_1 =:= 'cmn-i'; AlCase_1 =:= 'cmn-r'; AlCase_1 =:= 'tst-r'; AlCase_1 =:= 'cmp-r-lsl' -> xav_a64_sa_blk_step(
                    Fctx,
                    S,
                    al_wrap((I + 1)),
                    E,
                    P0,
                    P1,
                    P2,
                    P3,
                    P4,
                    P5,
                    Fp0,
                    Fp1,
                    Fph,
                    Spm,
                    Tcm,
                    Tc,
                    SpSa,
                    SpUnk,
                    SpRel,
                    SpOff,
                    X0k,
                    Acc
                );
                AlCase_2 when AlCase_2 =:= 'mov-rr'; AlCase_2 =:= 'add-i'; AlCase_2 =:= 'sub-i'; AlCase_2 =:= 'and-bm'; AlCase_2 =:= ubfm; AlCase_2 =:= sbfm; AlCase_2 =:= 'add-i12'; AlCase_2 =:= 'sub-i12'; AlCase_2 =:= 'adds-i'; AlCase_2 =:= 'subs-i'; AlCase_2 =:= 'orr-bm'; AlCase_2 =:= 'eor-bm'; AlCase_2 =:= 'neg-r'; AlCase_2 =:= 'mvn-r' -> D = xav_i1(Ins),
                Sr = xav_i2(Ins),
                {values, Sr1, So1a} = xav_a64_sa_step_sp_alu(Op, Ins, D, Sr, SpRel, SpOff, FnFl),
                So1b = case ((Op =:= 'mov-rr') andalso (D =:= 1)) of
                    true -> xav_a64_sa_alu1_spoff(Op, Imap, I, D, Sr, So1a);
                    false -> So1a
                end,
                So1 = case al_truthy(IsRo) of
                    true -> xav_a64_sa_step_ro_ubnd(Op, Ins, Imap, I, SpOff, So1b);
                    false -> So1b
                end,
                case (al_truthy(fixnump(D)) andalso (D >= 0) andalso (D < 30)) of
                    true ->
                        Db = xav_bit(D),
                        K = (Db bxor 2147483647),
                        Sb = case (al_truthy(fixnump(Sr)) andalso (Sr >= 0) andalso (Sr < 31)) of
                            true -> xav_bit(Sr);
                            false -> 0
                        end,
                        V = case ((Op =:= 'and-bm') andalso
                            (xav_i4(Ins) =< 7) andalso
                            (al_wrap((xav_i4(Ins) + (al_wrap((64 - xav_i3(Ins))) band 63))) < 12)) of
                            true -> 0;
                            false -> xav_a64_p_get(Sr, P0, P1, P2, P3, P4, P5)
                        end,
                        IsBm = ((Op =:= 'and-bm') orelse (Op =:= ubfm) orelse (Op =:= sbfm)),
                        Ns0 = ((Spm band (K bor 35182224605184)) bor 536870912),
                        Ns1 = case ((not ((Spm band Sb) =:= 0)) orelse ((Sr =:= 31) andalso (not al_truthy(IsBm)))) of
                            true -> (Ns0 bor Db);
                            false -> Ns0
                        end,
                        Ns = case (al_truthy(HasWr) orelse (D =:= 0) orelse (D =:= 1) orelse (D =:= 11)) of
                            true -> xav_a64_spm_meta_step(Op, Ins, Imap, S, I, Ns1, D);
                            false -> Ns1
                        end,
                        Nt = case ((V =:= 0) andalso
                            (((Tcm band 1073741823) band (Db bor Sb)) =:= 0) andalso
                            ((D >= 29) orelse (not (((Tcm bsr 30) band Db) =:= 0)))) of
                            true -> Tcm;
                            false -> xav_a64_sa_alu1_tcm(Op, Ins, D, Sr, V, IsBm, Tcm)
                        end,
                        Xk1 = xav_a64_sa_alu1_x0k(Op, D, Sr, Imap, I, SpOff, X0k),
                        case (V =:= xav_a64_p_get(D, P0, P1, P2, P3, P4, P5)) of
                            true ->
                                xav_a64_sa_blk_step(
                                    Fctx,
                                    S,
                                    al_wrap((I + 1)),
                                    E,
                                    P0,
                                    P1,
                                    P2,
                                    P3,
                                    P4,
                                    P5,
                                    Fp0,
                                    Fp1,
                                    Fph,
                                    Ns,
                                    Nt,
                                    Tc,
                                    SpSa,
                                    SpUnk,
                                    Sr1,
                                    So1,
                                    Xk1,
                                    Acc
                                );
                            false ->
                                {values, Q0, Q1, Q2, Q3, Q4, Q5} = xav_a64_p_set(D, V, P0, P1, P2, P3, P4, P5),
                                xav_a64_sa_blk_step(
                                    Fctx,
                                    S,
                                    al_wrap((I + 1)),
                                    E,
                                    Q0,
                                    Q1,
                                    Q2,
                                    Q3,
                                    Q4,
                                    Q5,
                                    Fp0,
                                    Fp1,
                                    Fph,
                                    Ns,
                                    Nt,
                                    Tc,
                                    SpSa,
                                    SpUnk,
                                    Sr1,
                                    So1,
                                    Xk1,
                                    Acc
                                )
                        end;
                    false ->
                        xav_a64_sa_blk_step(
                            Fctx,
                            S,
                            al_wrap((I + 1)),
                            E,
                            P0,
                            P1,
                            P2,
                            P3,
                            P4,
                            P5,
                            Fp0,
                            Fp1,
                            Fph,
                            Spm,
                            Tcm,
                            Tc,
                            SpSa,
                            SpUnk,
                            Sr1,
                            So1,
                            X0k,
                            Acc
                        )
                end;
                AlCase_3 when AlCase_3 =:= 'ldur-x'; AlCase_3 =:= 'ldr-x'; AlCase_3 =:= 'ldr-w'; AlCase_3 =:= 'ldur-w'; AlCase_3 =:= 'ldr-b'; AlCase_3 =:= 'ldur-b'; AlCase_3 =:= 'ldr-h'; AlCase_3 =:= 'ldur-h'; AlCase_3 =:= 'ldrsw-x'; AlCase_3 =:= 'ldursw-x' -> D_1 = xav_i1(Ins),
                case (al_truthy(fixnump(D_1)) andalso (D_1 >= 0) andalso (D_1 < 30)) of
                    true ->
                        K_1 = (xav_bit(D_1) bxor 2147483647),
                        W = case ((Op =:= 'ldur-x') orelse (Op =:= 'ldr-x')) of
                            true -> 8;
                            false -> xav_a64_load_width(Op)
                        end,
                        Off = case ((Op =:= 'ldur-x') orelse (Op =:= 'ldr-x')) of
                            true -> xav_i3(Ins);
                            false -> xav_a64_load_off(Ins)
                        end,
                        Ns0_1 = ((Spm band (K_1 bor 35182224605184)) bor 536870912),
                        Spm1a = case (al_truthy(HasWr) orelse (D_1 =:= 0) orelse (D_1 =:= 1) orelse (D_1 =:= 11)) of
                            true -> xav_a64_spm_meta_step(Op, Ins, Imap, S, I, Ns0_1, D_1);
                            false -> Ns0_1
                        end,
                        Tcm1a = (((Tcm band 1073741823) band K_1) bor (268435456 bor (Tcm band 576460751229681664))),
                        Xk1_1 = case (D_1 =:= 0) of
                            true -> -281474976710657;
                            false -> X0k
                        end,
                        {values, So1a_1, Spm1, Tcm1} = xav_a64_sa_ld_spoff(Op, Ins, D_1, Off, SpOff, Spm1a, Tcm1a, HasWr),
                        So1_1 = case al_truthy(IsRo) of
                            true -> xav_a64_sa_step_ro_ubnd(Op, Ins, Imap, I, SpOff, So1a_1);
                            false -> So1a_1
                        end,
                        {values, V_1, Tr} = xav_a64_sa_loadw(
                            xav_i2(Ins),
                            Off,
                            W,
                            P0,
                            P1,
                            P2,
                            P3,
                            P4,
                            P5,
                            Spm,
                            Tcm,
                            Tc,
                            SpSa,
                            SpUnk,
                            SpRel,
                            SpOff,
                            al_at(Fctx, 6)
                        ),
                        Acc1 = case (Tr =:= 0) of
                            true -> Acc;
                            false -> al_put(Acc, 7, (al_at(Acc, 7) bor Tr))
                        end,
                        case (V_1 =:= xav_a64_p_get(D_1, P0, P1, P2, P3, P4, P5)) of
                            true ->
                                xav_a64_sa_blk_step(
                                    Fctx,
                                    S,
                                    al_wrap((I + 1)),
                                    E,
                                    P0,
                                    P1,
                                    P2,
                                    P3,
                                    P4,
                                    P5,
                                    Fp0,
                                    Fp1,
                                    Fph,
                                    Spm1,
                                    Tcm1,
                                    Tc,
                                    SpSa,
                                    SpUnk,
                                    SpRel,
                                    So1_1,
                                    Xk1_1,
                                    Acc1
                                );
                            false ->
                                {values, Q0_1, Q1_1, Q2_1, Q3_1, Q4_1, Q5_1} = xav_a64_p_set(D_1, V_1, P0, P1, P2, P3, P4, P5),
                                xav_a64_sa_blk_step(
                                    Fctx,
                                    S,
                                    al_wrap((I + 1)),
                                    E,
                                    Q0_1,
                                    Q1_1,
                                    Q2_1,
                                    Q3_1,
                                    Q4_1,
                                    Q5_1,
                                    Fp0,
                                    Fp1,
                                    Fph,
                                    Spm1,
                                    Tcm1,
                                    Tc,
                                    SpSa,
                                    SpUnk,
                                    SpRel,
                                    So1_1,
                                    Xk1_1,
                                    Acc1
                                )
                        end;
                    false ->
                        xav_a64_sa_blk_step(
                            Fctx,
                            S,
                            al_wrap((I + 1)),
                            E,
                            P0,
                            P1,
                            P2,
                            P3,
                            P4,
                            P5,
                            Fp0,
                            Fp1,
                            Fph,
                            Spm,
                            Tcm,
                            Tc,
                            SpSa,
                            SpUnk,
                            SpRel,
                            SpOff,
                            X0k,
                            Acc
                        )
                end;
                AlCase_4 when AlCase_4 =:= 'stur-x'; AlCase_4 =:= 'str-x'; AlCase_4 =:= 'stp-off'; AlCase_4 =:= 'str-d'; AlCase_4 =:= 'stur-d'; AlCase_4 =:= 'stp-d-off'; AlCase_4 =:= 'str-w'; AlCase_4 =:= 'stur-w'; AlCase_4 =:= 'str-b'; AlCase_4 =:= 'stur-b'; AlCase_4 =:= 'str-h'; AlCase_4 =:= 'stur-h'; AlCase_4 =:= 'str-s'; AlCase_4 =:= 'stur-s'; AlCase_4 =:= 'str-q'; AlCase_4 =:= 'stur-q'; AlCase_4 =:= 'stp-q-off'; AlCase_4 =:= 'str-rx'; AlCase_4 =:= 'str-rb'; AlCase_4 =:= 'str-rw'; AlCase_4 =:= 'str-rd'; AlCase_4 =:= 'str-rh' -> {values, Sp1, Su1, Tc1, St1} = xav_a64_sa_step_store(
                    Ins,
                    P0,
                    P1,
                    P2,
                    P3,
                    P4,
                    P5,
                    Fp0,
                    Fp1,
                    Fph,
                    Spm,
                    Tcm,
                    Tc,
                    SpSa,
                    SpUnk,
                    SpRel,
                    SpOff
                ),
                StM = ((St1 band 1023) bor case ((St1 band 2048) =:= 0) of
    true -> 0;
    false -> 512
end),
                Acc0 = case (StM =:= 0) of
                    true -> Acc;
                    false -> al_put(Acc, 5, (al_at(Acc, 5) bor StM))
                end,
                Acc1_1 = case ((St1 band 2048) =:= 0) of
                    true -> Acc0;
                    false -> al_put(Acc0, 7, (al_at(Acc0, 7) bor 4294967296))
                end,
                So1_2 = xav_a64_sa_spoff_store(Op, Ins, SpRel, SpOff, Spm, Tcm, P0, P1, P2, P3, P4, P5),
                xav_a64_sa_blk_step(
                    Fctx,
                    S,
                    al_wrap((I + 1)),
                    E,
                    P0,
                    P1,
                    P2,
                    P3,
                    P4,
                    P5,
                    Fp0,
                    Fp1,
                    Fph,
                    Spm,
                    Tcm,
                    Tc1,
                    Sp1,
                    Su1,
                    SpRel,
                    So1_2,
                    X0k,
                    Acc1_1
                );
                AlCase_5 when AlCase_5 =:= bcond; AlCase_5 =:= b; AlCase_5 =:= cbz; AlCase_5 =:= cbnz; AlCase_5 =:= tbz; AlCase_5 =:= tbnz; AlCase_5 =:= br -> xav_a64_sa_step_branch(
                    Fctx,
                    Op,
                    Ins,
                    S,
                    I,
                    P0,
                    P1,
                    P2,
                    P3,
                    P4,
                    P5,
                    Fp0,
                    Fp1,
                    Fph,
                    Spm,
                    Tcm,
                    Tc,
                    SpSa,
                    SpUnk,
                    SpRel,
                    SpOff,
                    X0k,
                    Acc
                );
                AlCase_6 when AlCase_6 =:= movz; AlCase_6 =:= movn; AlCase_6 =:= cset -> D_2 = xav_i1(Ins),
                case (al_truthy(fixnump(D_2)) andalso (D_2 >= 0) andalso (D_2 < 30)) of
                    true ->
                        K_2 = (xav_bit(D_2) bxor 2147483647),
                        So0 = case (SpOff =:= nil orelse SpOff =:= []) of
                            true -> nil;
                            false -> xav_a64_spoff_del(SpOff, D_2)
                        end,
                        So1a_2 = case ((D_2 =:= 1) andalso (Op =:= movz) andalso (xav_i3(Ins) =< 2) andalso (xav_i2(Ins) >= 256)) of
                            true ->
                                al_put(case (So0 =:= nil orelse So0 =:= []) of
    true -> #{};
    false -> So0
end, 390, al_wrap((xav_i2(Ins) bsl (al_wrap((xav_i3(Ins) * 16)) band 63))));
                            false -> So0
                        end,
                        So1_3 = case al_truthy(IsRo) of
                            true -> xav_a64_sa_step_ro_ubnd(Op, Ins, Imap, I, SpOff, So1a_2);
                            false -> So1a_2
                        end,
                        Ns0_2 = ((Spm band (K_2 bor 35182224605184)) bor 536870912),
                        Spm1_1 = case (al_truthy(HasWr) orelse (D_2 =:= 0) orelse (D_2 =:= 1) orelse (D_2 =:= 11)) of
                            true -> xav_a64_spm_meta_step(Op, Ins, Imap, S, I, Ns0_2, D_2);
                            false -> Ns0_2
                        end,
                        Tcm1_1 = case ((((Tcm band 1073741823) band xav_bit(D_2)) =:= 0) andalso
                            ((D_2 >= 29) orelse (not (((Tcm bsr 30) band xav_bit(D_2)) =:= 0)))) of
                            true -> Tcm;
                            false ->
                                xav_a64_tcm_set_nt5(
                                    (((Tcm band 1073741823) band K_2) bor (268435456 bor (Tcm band 576460751229681664))),
                                    D_2,
                                    true
                                )
                        end,
                        Xk1_2 = case (D_2 =:= 0) of
                            true -> xav_a64_sa_step_x0k(Op, Ins, X0k);
                            false -> X0k
                        end,
                        case (xav_a64_p_get(D_2, P0, P1, P2, P3, P4, P5) =:= 0) of
                            true ->
                                xav_a64_sa_blk_step(
                                    Fctx,
                                    S,
                                    al_wrap((I + 1)),
                                    E,
                                    P0,
                                    P1,
                                    P2,
                                    P3,
                                    P4,
                                    P5,
                                    Fp0,
                                    Fp1,
                                    Fph,
                                    Spm1_1,
                                    Tcm1_1,
                                    Tc,
                                    SpSa,
                                    SpUnk,
                                    SpRel,
                                    So1_3,
                                    Xk1_2,
                                    Acc
                                );
                            false ->
                                {values, Q0_2, Q1_2, Q2_2, Q3_2, Q4_2, Q5_2} = xav_a64_p_set(D_2, 0, P0, P1, P2, P3, P4, P5),
                                xav_a64_sa_blk_step(
                                    Fctx,
                                    S,
                                    al_wrap((I + 1)),
                                    E,
                                    Q0_2,
                                    Q1_2,
                                    Q2_2,
                                    Q3_2,
                                    Q4_2,
                                    Q5_2,
                                    Fp0,
                                    Fp1,
                                    Fph,
                                    Spm1_1,
                                    Tcm1_1,
                                    Tc,
                                    SpSa,
                                    SpUnk,
                                    SpRel,
                                    So1_3,
                                    Xk1_2,
                                    Acc
                                )
                        end;
                    false ->
                        xav_a64_sa_blk_step(
                            Fctx,
                            S,
                            al_wrap((I + 1)),
                            E,
                            P0,
                            P1,
                            P2,
                            P3,
                            P4,
                            P5,
                            Fp0,
                            Fp1,
                            Fph,
                            Spm,
                            Tcm,
                            Tc,
                            SpSa,
                            SpUnk,
                            SpRel,
                            SpOff,
                            X0k,
                            Acc
                        )
                end;
                AlCase_7 when AlCase_7 =:= bl; AlCase_7 =:= blr -> case ((Op =:= bl) andalso is_list(xav_i1(Ins)) andalso al_truthy(xav_a64_trap_lbl_p(xav_i1(Ins)))) of
                    true -> {values, al_vec([P0, P1, P2, P3, P4, P5, Fp0, Fp1, Fph, Spm, Tcm, Tc, SpSa, SpUnk, SpRel, SpOff, X0k]), Acc, true};
                    false ->
                        {values, Cv, Acc1_2} = xav_a64_sa_step_call(
                            Fctx,
                            Op,
                            Ins,
                            S,
                            I,
                            P0,
                            P1,
                            Fp0,
                            Fp1,
                            Fph,
                            Spm,
                            Tcm,
                            Tc,
                            SpSa,
                            SpUnk,
                            SpOff,
                            Acc
                        ),
                        xav_a64_sa_blk_step(
                            Fctx,
                            S,
                            al_wrap((I + 1)),
                            E,
                            al_at(Cv, 0),
                            al_at(Cv, 1),
                            0,
                            (P3 band 1152640029630136320),
                            P4,
                            P5,
                            al_at(Cv, 2),
                            al_at(Cv, 3),
                            al_at(Cv, 4),
                            al_at(Cv, 5),
                            al_at(Cv, 6),
                            al_at(Cv, 7),
                            SpSa,
                            SpUnk,
                            SpRel,
                            al_at(Cv, 8),
                            -281474976710657,
                            Acc1_2
                        )
                end;
                AlCase_8 when AlCase_8 =:= 'ldp-off'; AlCase_8 =:= 'ldp-post' -> R1 = xav_i1(Ins),
                R2 = xav_i2(Ins),
                B = xav_i3(Ins),
                Off_1 = case (Op =:= 'ldp-off') of
                    true -> al_wrap((8 * xav_i4(Ins)));
                    false -> 0
                end,
                K_3 = ((xav_a64_reg_bit(R1, nil) bor xav_a64_reg_bit(R2, nil)) bxor 2147483647),
                Sr1_1 = case ((Op =:= 'ldp-post') andalso (B =:= 31) andalso (SpRel =< 0)) of
                    true -> al_wrap((SpRel + al_wrap((8 * xav_i4(Ins)))));
                    false -> SpRel
                end,
                So1_4 = xav_a64_sa_ldp_spoff(
                    Op,
                    Ins,
                    case (SpOff =:= nil orelse SpOff =:= []) of
                        true -> nil;
                        false -> xav_a64_spoff_del(xav_a64_spoff_del(SpOff, R1), R2)
                    end,
                    SpOff
                ),
                Tcm1_2 = xav_a64_sa_ldp_tcm(
                    Op,
                    R1,
                    R2,
                    B,
                    Off_1,
                    SpOff,
                    (((Tcm band 1073741823) band K_3) bor (268435456 bor (Tcm band 576460751229681664)))
                ),
                Ns0_3 = ((Spm band (K_3 bor 35182224605184)) bor 536870912),
                Spm1_2 = case (al_truthy(HasWr) orelse
                    (R1 =:= 0) orelse
                    (R2 =:= 0) orelse
                    (R1 =:= 1) orelse
                    (R2 =:= 1) orelse
                    (R1 =:= 11) orelse
                    (R2 =:= 11)) of
                    true ->
                        xav_a64_spm_meta_step(
                            Op,
                            Ins,
                            Imap,
                            S,
                            I,
                            xav_a64_spm_meta_step(Op, Ins, Imap, S, I, Ns0_3, R1),
                            R2
                        );
                    false -> Ns0_3
                end,
                Xk1_3 = case ((R1 =:= 0) orelse (R2 =:= 0)) of
                    true -> -281474976710657;
                    false -> X0k
                end,
                {values, V1, Tr1} = xav_a64_sa_loadw(
                    B,
                    Off_1,
                    8,
                    P0,
                    P1,
                    P2,
                    P3,
                    P4,
                    P5,
                    Spm,
                    Tcm,
                    Tc,
                    SpSa,
                    SpUnk,
                    SpRel,
                    SpOff,
                    al_at(Fctx, 6)
                ),
                {values, V2, Tr2} = xav_a64_sa_loadw(
                    B,
                    al_wrap((Off_1 + 8)),
                    8,
                    P0,
                    P1,
                    P2,
                    P3,
                    P4,
                    P5,
                    Spm,
                    Tcm,
                    Tc,
                    SpSa,
                    SpUnk,
                    SpRel,
                    SpOff,
                    al_at(Fctx, 6)
                ),
                Acc1_3 = case ((Tr1 bor Tr2) =:= 0) of
                    true -> Acc;
                    false -> al_put(Acc, 7, (al_at(Acc, 7) bor (Tr1 bor Tr2)))
                end,
                {values, A0, A1, A2, A3, A4, A5} = xav_a64_p_set(R1, V1, P0, P1, P2, P3, P4, P5),
                {values, Q0_3, Q1_3, Q2_3, Q3_3, Q4_3, Q5_3} = xav_a64_p_set(R2, V2, A0, A1, A2, A3, A4, A5),
                xav_a64_sa_blk_step(
                    Fctx,
                    S,
                    al_wrap((I + 1)),
                    E,
                    Q0_3,
                    Q1_3,
                    Q2_3,
                    Q3_3,
                    Q4_3,
                    Q5_3,
                    Fp0,
                    Fp1,
                    Fph,
                    Spm1_2,
                    Tcm1_2,
                    Tc,
                    SpSa,
                    SpUnk,
                    Sr1_1,
                    So1_4,
                    Xk1_3,
                    Acc1_3
                );
                AlCase_9 when AlCase_9 =:= 'add-r'; AlCase_9 =:= 'sub-r'; AlCase_9 =:= 'adds-r'; AlCase_9 =:= 'subs-r'; AlCase_9 =:= 'orr-r'; AlCase_9 =:= 'eor-r'; AlCase_9 =:= 'and-r'; AlCase_9 =:= 'bic-r'; AlCase_9 =:= mul; AlCase_9 =:= sdiv; AlCase_9 =:= udiv; AlCase_9 =:= 'lsl-r'; AlCase_9 =:= 'lsr-r'; AlCase_9 =:= 'asr-r'; AlCase_9 =:= 'add-r-lsl'; AlCase_9 =:= 'add-r-lsr'; AlCase_9 =:= 'add-r-asr'; AlCase_9 =:= 'sub-r-lsl'; AlCase_9 =:= 'orr-r-lsl'; AlCase_9 =:= 'add-ext'; AlCase_9 =:= 'sub-ext'; AlCase_9 =:= csel -> D_3 = xav_i1(Ins),
                case (al_truthy(fixnump(D_3)) andalso (D_3 >= 0) andalso (D_3 < 30)) of
                    true ->
                        {values, V_2, Ns_1, Tcm1_3, So1_5, Xk1_4} = xav_a64_sa_step_alu2(Op, Ins, Imap, S, I, D_3, P0, P1, P2, P3, P4, P5, Spm, Tcm, SpOff, X0k, HasWr),
                        case (V_2 =:= xav_a64_p_get(D_3, P0, P1, P2, P3, P4, P5)) of
                            true ->
                                xav_a64_sa_blk_step(
                                    Fctx,
                                    S,
                                    al_wrap((I + 1)),
                                    E,
                                    P0,
                                    P1,
                                    P2,
                                    P3,
                                    P4,
                                    P5,
                                    Fp0,
                                    Fp1,
                                    Fph,
                                    Ns_1,
                                    Tcm1_3,
                                    Tc,
                                    SpSa,
                                    SpUnk,
                                    SpRel,
                                    So1_5,
                                    Xk1_4,
                                    Acc
                                );
                            false ->
                                {values, Q0_4, Q1_4, Q2_4, Q3_4, Q4_4, Q5_4} = xav_a64_p_set(D_3, V_2, P0, P1, P2, P3, P4, P5),
                                xav_a64_sa_blk_step(
                                    Fctx,
                                    S,
                                    al_wrap((I + 1)),
                                    E,
                                    Q0_4,
                                    Q1_4,
                                    Q2_4,
                                    Q3_4,
                                    Q4_4,
                                    Q5_4,
                                    Fp0,
                                    Fp1,
                                    Fph,
                                    Ns_1,
                                    Tcm1_3,
                                    Tc,
                                    SpSa,
                                    SpUnk,
                                    SpRel,
                                    So1_5,
                                    Xk1_4,
                                    Acc
                                )
                        end;
                    false ->
                        xav_a64_sa_blk_step(
                            Fctx,
                            S,
                            al_wrap((I + 1)),
                            E,
                            P0,
                            P1,
                            P2,
                            P3,
                            P4,
                            P5,
                            Fp0,
                            Fp1,
                            Fph,
                            Spm,
                            Tcm,
                            Tc,
                            SpSa,
                            SpUnk,
                            SpRel,
                            SpOff,
                            X0k,
                            Acc
                        )
                end;
                ret -> {values, al_vec([P0, P1, P2, P3, P4, P5, Fp0, Fp1, Fph, Spm, Tcm, Tc, SpSa, SpUnk, SpRel, SpOff, X0k]), xav_a64_sa_acc_ret(
    P0,
    P1,
    Fp0,
    Fp1,
    Fph,
    Tc,
    xav_a64_sa_ret_errk(X0k, SpOff),
    case (not ((Spm band 8796093022208) =:= 0)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xav_a64_tcm_nt5_p(Tcm, 0)
    end,
    case (not ((Spm band 17592186044416) =:= 0)) of
        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
        _ ->
            xav_a64_tcm_nt5_p(Tcm, 1)
    end,
    al_at(Fctx, 4),
    Acc
), true};
                brk -> {values, al_vec([P0, P1, P2, P3, P4, P5, Fp0, Fp1, Fph, Spm, Tcm, Tc, SpSa, SpUnk, SpRel, SpOff, X0k]), Acc, true};
                AlCase_10 when AlCase_10 =:= 'adr-lbl'; AlCase_10 =:= 'adr-lbl-add' -> D_4 = xav_i1(Ins),
                {values, Spm1_3, So1_6, Tcm1_4} = xav_a64_sa_step_adr(Op, Ins, Imap, S, I, Spm, SpOff, Tcm, al_at(Fctx, 8), FnFl),
                {values, Q0_5, Q1_5, Q2_5, Q3_5, Q4_5, Q5_5} = xav_a64_p_set(D_4, 1024, P0, P1, P2, P3, P4, P5),
                xav_a64_sa_blk_step(
                    Fctx,
                    S,
                    al_wrap((I + 1)),
                    E,
                    Q0_5,
                    Q1_5,
                    Q2_5,
                    Q3_5,
                    Q4_5,
                    Q5_5,
                    Fp0,
                    Fp1,
                    Fph,
                    Spm1_3,
                    Tcm1_4,
                    Tc,
                    SpSa,
                    SpUnk,
                    SpRel,
                    So1_6,
                    case (D_4 =:= 0) of
                        true -> -281474976710657;
                        false -> X0k
                    end,
                    Acc
                );
                movk -> D_5 = xav_i1(Ins),
                xav_a64_sa_blk_step(
                    Fctx,
                    S,
                    al_wrap((I + 1)),
                    E,
                    P0,
                    P1,
                    P2,
                    P3,
                    P4,
                    P5,
                    Fp0,
                    Fp1,
                    Fph,
                    case (al_truthy(fixnump(D_5)) andalso
                        (al_truthy(HasWr) orelse (D_5 =:= 0) orelse (D_5 =:= 1) orelse (D_5 =:= 11))) of
                        true -> xav_a64_spm_meta_step(Op, Ins, Imap, S, I, Spm, D_5);
                        false -> Spm
                    end,
                    case (al_truthy(fixnump(D_5)) andalso (xav_i3(Ins) =:= 0)) of
                        true -> xav_a64_tcm_set_nt5(Tcm, D_5, nil);
                        false -> Tcm
                    end,
                    Tc,
                    SpSa,
                    SpUnk,
                    SpRel,
                    xav_a64_sa_movk_spoff(Ins, D_5, SpOff),
                    xav_a64_sa_step_x0k(Op, Ins, X0k),
                    Acc
                );
                _ -> {values, Nv, St1_1, Tr1_1} = xav_a64_sa_step_generic(
                    Ins,
                    P0,
                    P1,
                    P2,
                    P3,
                    P4,
                    P5,
                    Fp0,
                    Fp1,
                    Fph,
                    Spm,
                    Tcm,
                    Tc,
                    SpSa,
                    SpUnk,
                    SpRel,
                    SpOff,
                    al_at(Fctx, 6),
                    case ((Op =:= 'ldr-rb') orelse (Op =:= 'ldr-rx') orelse (Op =:= 'ldr-rw') orelse (Op =:= 'ldr-rh')) of
                        true ->
                            xav_a64_ro_sa_load_ok_p(Ins, SpOff);
                        false -> nil
                    end
                ),
                StM_1 = ((St1_1 band 1023) bor case ((St1_1 band 2048) =:= 0) of
    true -> 0;
    false -> 512
end),
                TrM = case ((St1_1 band 2048) =:= 0) of
                    true -> Tr1_1;
                    false -> (Tr1_1 bor 4294967296)
                end,
                Acc0_1 = case (StM_1 =:= 0) of
                    true -> Acc;
                    false -> al_put(Acc, 5, (al_at(Acc, 5) bor StM_1))
                end,
                Acc1_4 = case (TrM =:= 0) of
                    true -> Acc0_1;
                    false -> al_put(Acc0_1, 7, (al_at(Acc0_1, 7) bor TrM))
                end,
                So1_7 = case al_truthy(IsRo) of
                    true -> xav_a64_sa_step_ro_ubnd(Op, Ins, Imap, I, SpOff, al_at(Nv, 15));
                    false -> al_at(Nv, 15)
                end,
                Xk1_5 = case ((xav_a64_gpr_write_mask(Ins) band 1) =:= 0) of
                    true -> X0k;
                    false -> -281474976710657
                end,
                xav_a64_sa_blk_step(
                    Fctx,
                    S,
                    al_wrap((I + 1)),
                    E,
                    al_at(Nv, 0),
                    al_at(Nv, 1),
                    al_at(Nv, 2),
                    al_at(Nv, 3),
                    al_at(Nv, 4),
                    al_at(Nv, 5),
                    al_at(Nv, 6),
                    al_at(Nv, 7),
                    al_at(Nv, 8),
                    al_at(Nv, 9),
                    al_at(Nv, 10),
                    al_at(Nv, 11),
                    al_at(Nv, 12),
                    al_at(Nv, 13),
                    al_at(Nv, 14),
                    So1_7,
                    Xk1_5,
                    Acc1_4
                )
            end
    end.

%% Join successor states `sv` into `in-m`, inserting changed blocks into ascending ready list `inq`.
% local
% -spec xav_a64_sa_push_q(list(), list(), map(), list()) -> {map(), list()}.
xav_a64_sa_push_q(Succs, Sv, InM, Inq) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> {values, InM, Inq};
        false ->
            Sb = al_car(Succs),
            case (not maps:is_key(Sb, InM)) of
                true -> xav_a64_sa_push_q(al_cdr(Succs), Sv, al_put(InM, Sb, Sv), xav_a64_sa_ins_blk(Sb, Inq));
                false ->
                    Ov = maps:get(Sb, InM, nil),
                    case (Ov =:= Sv) of
                        true -> xav_a64_sa_push_q(al_cdr(Succs), Sv, InM, Inq);
                        false ->
                            N0 = (al_at(Ov, 0) bor al_at(Sv, 0)),
                            N1 = (al_at(Ov, 1) bor al_at(Sv, 1)),
                            N2 = (al_at(Ov, 2) bor al_at(Sv, 2)),
                            N3 = (al_at(Ov, 3) bor al_at(Sv, 3)),
                            N4 = (al_at(Ov, 4) bor al_at(Sv, 4)),
                            N5 = (al_at(Ov, 5) bor al_at(Sv, 5)),
                            Nf0 = (al_at(Ov, 6) bor al_at(Sv, 6)),
                            Nf1 = (al_at(Ov, 7) bor al_at(Sv, 7)),
                            Nfh = (al_at(Ov, 8) bor al_at(Sv, 8)),
                            Nsp0 = ((al_at(Ov, 9) band 2147483647) bor (al_at(Sv, 9) band 2147483647)),
                            Z0A = (not ((al_at(Ov, 9) band 2147483648) =:= 0)),
                            Z0B = (not ((al_at(Sv, 9) band 2147483648) =:= 0)),
                            Nz0 = case (al_truthy(Z0A) andalso al_truthy(Z0B)) of
                                true -> 1;
                                false -> 0
                            end,
                            Wr1 = ((al_at(Ov, 9) bsr 32) band 31),
                            Wr2 = ((al_at(Sv, 9) bsr 32) band 31),
                            Nwr = case (Wr1 =:= Wr2) of
                                true -> Wr1;
                                false -> case al_truthy(Z0A) of
                                    true -> Wr2;
                                    false -> case al_truthy(Z0B) of
                                        true -> Wr1;
                                        false -> 31
                                    end
                                end
                            end,
                            Nz11 = case ((not ((al_at(Ov, 9) band 137438953472) =:= 0)) andalso
                                (not ((al_at(Sv, 9) band 137438953472) =:= 0))) of
                                true -> 1;
                                false -> 0
                            end,
                            Okw1 = ((al_at(Ov, 9) bsr 38) band 31),
                            Okw2 = ((al_at(Sv, 9) bsr 38) band 31),
                            Nsp = (xav_a64_spm_pack(
    Nsp0,
    Nz0,
    Nwr,
    Nz11,
    case (Okw1 =:= Okw2) of
        true -> Okw1;
        false -> 31
    end
) bor ((al_at(Ov, 9) band al_at(Sv, 9)) band 26388279066624)),
                            Ntc0 = xav_a64_tcm_join(Ov, Sv),
                            Ntc = xav_a64_sa_tc_join(al_at(Ov, 11), al_at(Sv, 11)),
                            Nsps = xav_a64_sa_stk_join(al_at(Ov, 12), al_at(Sv, 12)),
                            Nsu = (al_at(Ov, 13) bor al_at(Sv, 13)),
                            Nsr = case (al_at(Ov, 14) =:= al_at(Sv, 14)) of
                                true -> al_at(Ov, 14);
                                false -> 1
                            end,
                            Nso = case (al_null(al_at(Ov, 15)) andalso
                                al_null(al_at(Sv, 15)) andalso
                                (al_at(Ov, 16) =:= -281474976710657) andalso
                                (al_at(Sv, 16) =:= -281474976710657)) of
                                true -> nil;
                                false ->
                                    xav_a64_sa_merge_x1d(
                                        xav_a64_spoff_join(al_at(Ov, 15), al_at(Sv, 15)),
                                        al_at(Ov, 15),
                                        al_at(Sv, 15),
                                        Ov,
                                        Sv
                                    )
                            end,
                            Nxk = case (al_at(Ov, 16) =:= al_at(Sv, 16)) of
                                true -> al_at(Ov, 16);
                                false -> -281474976710657
                            end,
                            case ((N0 =:= al_at(Ov, 0)) andalso
                                (N1 =:= al_at(Ov, 1)) andalso
                                (N2 =:= al_at(Ov, 2)) andalso
                                (N3 =:= al_at(Ov, 3)) andalso
                                (N4 =:= al_at(Ov, 4)) andalso
                                (N5 =:= al_at(Ov, 5)) andalso
                                (Nf0 =:= al_at(Ov, 6)) andalso
                                (Nf1 =:= al_at(Ov, 7)) andalso
                                (Nfh =:= al_at(Ov, 8)) andalso
                                (Nsp =:= al_at(Ov, 9)) andalso
                                (Ntc0 =:= al_at(Ov, 10)) andalso
                                (Nsu =:= al_at(Ov, 13)) andalso
                                (Nsr =:= al_at(Ov, 14)) andalso
                                (Nxk =:= al_at(Ov, 16)) andalso
                                al_truthy(xav_a64_sa_tc_eq_p(Ntc, al_at(Ov, 11))) andalso
                                al_truthy(xav_a64_sa_stk_eq_p(Nsps, al_at(Ov, 12))) andalso
                                al_truthy(xav_a64_sa_stk_eq_p(Nso, al_at(Ov, 15)))) of
                                true -> xav_a64_sa_push_q(al_cdr(Succs), Sv, InM, Inq);
                                false ->
                                    xav_a64_sa_push_q(
                                        al_cdr(Succs),
                                        Sv,
                                        al_put(InM, Sb, al_vec([N0, N1, N2, N3, N4, N5, Nf0, Nf1, Nfh, Nsp, Ntc0, Ntc, Nsps, Nsu, Nsr, Nso, Nxk])),
                                        xav_a64_sa_ins_blk(Sb, Inq)
                                    )
                            end
                    end
            end
    end.

%% Clear provenance of register `r` (and optional frame slot `off` when `< 0`; record `okw = r` in `sv[9]` when `rec-ok`).
% local
% -spec xav_a64_sa_st_clear_reg(list(), integer(), integer(), boolean()) -> list().
xav_a64_sa_st_clear_reg(Sv, R, Off, RecOk) ->
    {values, Q0, Q1, Q2, Q3, Q4, Q5} = xav_a64_p_set(
        R,
        0,
        al_at(Sv, 0),
        al_at(Sv, 1),
        al_at(Sv, 2),
        al_at(Sv, 3),
        al_at(Sv, 4),
        al_at(Sv, 5)
    ),
    S9 = al_at(Sv, 9),
    S9b = case al_truthy(RecOk) of
        true ->
            (xav_a64_spm_pack(
    S9,
    case ((S9 band 2147483648) =:= 0) of
        true -> 0;
        false -> 1
    end,
    ((S9 bsr 32) band 31),
    case ((S9 band 137438953472) =:= 0) of
        true -> 0;
        false -> 1
    end,
    R
) bor (S9 band 8796093022208));
        false -> S9
    end,
    al_vec([
        Q0,
        Q1,
        Q2,
        Q3,
        Q4,
        Q5,
        al_at(Sv, 6),
        al_at(Sv, 7),
        al_at(Sv, 8),
        S9b,
        al_at(Sv, 10),
        al_at(Sv, 11),
        case (Off < 0) of
            true -> xav_a64_sa_stk_put(al_at(Sv, 12), Off, 0);
            false -> al_at(Sv, 12)
        end,
        al_at(Sv, 13),
        al_at(Sv, 14),
        al_at(Sv, 15),
        al_at(Sv, 16)
    ]).

%% On the fallthrough edge of a block `[s, e)` ending in `cbz 0 _` when `wr-reg` in `sv[9]` or `sp-off[200]` proves
%% a register or spilled `x29` slot passed `rt_w1d_vec_writable`, clear its provenance.
% local
% -spec xav_a64_sa_ft_refine(list(), integer(), integer(), list()) -> list().
xav_a64_sa_ft_refine(Imap, S, E, StOut) ->
    Ins = al_at(Imap, al_wrap((E - 1))),
    Wr = ((al_at(StOut, 9) bsr 32) band 31),
    So = al_at(StOut, 15),
    Wsl = case ((not (So =:= nil orelse So =:= [])) andalso maps:is_key(200, So)) of
        true -> maps:get(200, So, nil);
        false -> 0
    end,
    case ((al_car(Ins) =:= cbz) andalso (xav_i1(Ins) =:= 0) andalso (Wr < 29)) of
        true -> xav_a64_sa_st_clear_reg(StOut, Wr, 0, true);
        false -> case ((al_car(Ins) =:= cbz) andalso (xav_i1(Ins) =:= 0) andalso (Wsl < 0)) of
            true -> xav_a64_sa_st_clear_reg(StOut, 31, Wsl, nil);
            false -> StOut
        end
    end.

%% Clear generated static-label bit 10 (`1024`) on every register in `rm` (preserving parameter/FP/TC dependency bits
%% 0..9) on summary state vector `sv`.
% local
% -spec xav_a64_p_clr_gen_mask(integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> {integer(), integer(), integer(), integer(), integer(), integer()}.
xav_a64_p_clr_gen_mask(Rm, P0, P1, P2, P3, P4, P5) ->
    case (Rm =:= 0) of
        true -> {values, P0, P1, P2, P3, P4, P5};
        false ->
            R = xav_a64_first_bit(Rm, 0),
            V = (xav_a64_p_get(R, P0, P1, P2, P3, P4, P5) band 1023),
            {values, Q0, Q1, Q2, Q3, Q4, Q5} = xav_a64_p_set(R, V, P0, P1, P2, P3, P4, P5),
            xav_a64_p_clr_gen_mask((Rm band al_wrap((Rm - 1))), Q0, Q1, Q2, Q3, Q4, Q5)
    end.

%% Clear bit 10 (`gen`) for every register in 30-bit mask `rm` and optional spilled `x29` slot `soff < 0` on `sv`.
% local
% -spec xav_a64_sa_st_clear_mask(list(), integer(), integer()) -> list().
xav_a64_sa_st_clear_mask(Sv, Rm, Soff) ->
    M = (Rm band 1073741823),
    Sp0 = al_at(Sv, 12),
    Sp1 = case ((Soff < 0) andalso (not (Sp0 =:= nil orelse Sp0 =:= [])) andalso maps:is_key(Soff, Sp0)) of
        true -> al_put(Sp0, Soff, (maps:get(Soff, Sp0, nil) band 1023));
        false -> Sp0
    end,
    case ((M =:= 0) andalso (Sp1 =:= Sp0)) of
        true -> Sv;
        false ->
            {values, Q0, Q1, Q2, Q3, Q4, Q5} = xav_a64_p_clr_gen_mask(
                M,
                al_at(Sv, 0),
                al_at(Sv, 1),
                al_at(Sv, 2),
                al_at(Sv, 3),
                al_at(Sv, 4),
                al_at(Sv, 5)
            ),
            al_vec([
                Q0,
                Q1,
                Q2,
                Q3,
                Q4,
                Q5,
                al_at(Sv, 6),
                al_at(Sv, 7),
                al_at(Sv, 8),
                al_at(Sv, 9),
                al_at(Sv, 10),
                al_at(Sv, 11),
                Sp1,
                al_at(Sv, 13),
                al_at(Sv, 14),
                al_at(Sv, 15),
                al_at(Sv, 16)
            ])
    end.

%% Summary-pass analog of `xav-a64-sa-disc-clear`: returns the register mask to clear on the `x0 == k-test` edge of
%% `(cmp-r 0 rc) (bcond "eq"/"ne" _)` when the preceding `(bl tgt)` returns tainted `x1` only at `x0 == k-err != k-test`.
% local
% -spec xav_a64_sa_disc_clear_sum(list(), integer(), integer(), map()) -> integer().
xav_a64_sa_disc_clear_sum(Imap, S, I0, Sums) ->
    case (I0 < al_wrap((S + 2))) of
        true -> 0;
        false ->
            Ins1 = al_at(Imap, al_wrap((I0 - 1))),
            case (not (al_car(Ins1) =:= 'cmp-r')) of
                true -> 0;
                false ->
                    A = xav_i1(Ins1),
                    B = xav_i2(Ins1),
                    Rc = case (A =:= 0) of
                        true -> B;
                        false -> case (B =:= 0) of
                            true -> A;
                            false -> -1
                        end
                    end,
                    KTest = case (Rc >= 0) of
                        true -> xav_a64_sa_imm_before(Imap, S, al_wrap((I0 - 1)), Rc);
                        false -> -281474976710657
                    end,
                    case (not al_truthy(xav_a64_k48_p(KTest))) of
                        true -> 0;
                        false ->
                            Lim = case (al_wrap((I0 - 18)) > S) of
                                true -> al_wrap((I0 - 18));
                                false -> S
                            end,
                            Bi = xav_a64_sa_disc_find_bl(Imap, al_wrap((I0 - 2)), Lim),
                            case (Bi < 0) of
                                true -> 0;
                                false ->
                                    Tgt = xav_i1(al_at(Imap, Bi)),
                                    Sv = case is_list(Tgt) of
                                        true -> al_map_get_or(Sums, Tgt, nil);
                                        false -> nil
                                    end,
                                    case ((is_tuple(Sv) andalso element(1, Sv) =:= al_vec) andalso
                                        (al_len(Sv) >= 7) andalso
                                        al_truthy(xav_a64_k48_p(al_at(Sv, 6))) andalso
                                        (not (al_at(Sv, 6) =:= KTest))) of
                                        true ->
                                            {values, Rm, _So} = xav_a64_sa_disc_fwd(Imap, al_wrap((Bi + 1)), al_wrap((I0 - 1)), 2, 0, 0),
                                            Rm;
                                        false -> 0
                                    end
                            end
                    end
            end
    end.

%% Record `(tr & 7) != 1 && != 5` in `tcm[30..58]` on `sv` when `(and-bm t tr 0 2) (cmp-i t tk) (bcond "eq"/"ne" _)` proves
%% `(tr & 7) == tk != 1 && != 5` on this edge.
% local
% -spec xav_a64_sa_mark_nt5(list(), list(), integer(), integer(), boolean()) -> list().
xav_a64_sa_mark_nt5(Sv, Imap, S, I0, EqEdge) ->
    case (not al_truthy(EqEdge)) of
        true -> Sv;
        false ->
            {values, Tr, Tk} = xav_a64_tag_test_info(Imap, S, I0),
            case ((Tr >= 0) andalso
                (Tr < 29) andalso
                (Tk >= 0) andalso
                (not ((Tk band 7) =:= 5)) andalso
                (not ((Tk band 7) =:= 1))) of
                true ->
                    Nt = xav_a64_tcm_set_nt5(al_at(Sv, 10), Tr, true),
                    case (Nt =:= al_at(Sv, 10)) of
                        true -> Sv;
                        false -> al_put(Sv, 10, Nt)
                    end;
                false -> Sv
            end
    end.

%% Return 1 if the edge `eq-edge` of `(bcond "eq"/"ne" _)` at `imap[i0]` proves `(x0 & 7) != 1` and `!= 5` via `(cmp-i 0 k)`
%% or `(and-bm t 0 0 2) (cmp-i t k)`, else 0.
% local
% -spec xav_a64_sa_edge_nt5_p(list(), integer(), integer(), boolean()) -> boolean().
xav_a64_sa_edge_nt5_p(Imap, S, I0, EqEdge) ->
    case al_truthy(EqEdge) of
        true ->
            case (I0 >= al_wrap((S + 1))) of
                true ->
                    begin
                        P1 = al_at(Imap, al_wrap((I0 - 1))),
                        case case (al_car(P1) =:= 'cmp-i') of
                            true ->
                                case (xav_i1(P1) =:= 0) of
                                    true ->
                                        case al_truthy(fixnump(xav_i2(P1))) of
                                            true ->
                                                ((not ((xav_i2(P1) band 7) =:= 5)) andalso (not ((xav_i2(P1) band 7) =:= 1)));
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                begin
                                    {values, Tr, Tk} = xav_a64_tag_test_info(Imap, S, I0),
                                    ((Tr =:= 0) andalso
                                        (Tk >= 0) andalso
                                        (not ((Tk band 7) =:= 5)) andalso
                                        (not ((Tk band 7) =:= 1)))
                                end
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Full fail-closed 8-element top summary for GPR return mask `rm` (taints every return lane, FP, TC, may-t5, sinks & TC reads).
% local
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
        8589934591
    ]).

%% Min-block-id worklist solver for `xav-a64-sa-eval-fn`: visits sequential diamond CFGs in 1 pass (never O(D^2) waves)
%% and cold-path loops without sweep exhaustion, failing closed to full return + store-sink summary on fuel exhaustion.
% local
% -spec xav_a64_sa_solve(list(), map(), list(), list(), list(), integer()) -> list().
xav_a64_sa_solve(Inq, InM, Cfg, Fctx, Acc, Fuel) ->
    case (Inq =:= nil orelse Inq =:= []) of
        true -> Acc;
        false -> case (Fuel =< 0) of
            true -> xav_a64_sa_top_sum(al_at(Fctx, 4));
            false -> B = al_car(Inq),
            Inq1 = al_cdr(Inq),
            Imap = al_nth(0, Cfg),
            Bmap = al_nth(1, Cfg),
            Br = al_at(Bmap, B),
            Sv = maps:get(B, InM, nil),
            {values, StOut, Acc1, Dead} = xav_a64_sa_blk_step(
                Fctx,
                al_car(Br),
                al_car(Br),
                al_cdr(Br),
                al_at(Sv, 0),
                al_at(Sv, 1),
                al_at(Sv, 2),
                al_at(Sv, 3),
                al_at(Sv, 4),
                al_at(Sv, 5),
                al_at(Sv, 6),
                al_at(Sv, 7),
                al_at(Sv, 8),
                al_at(Sv, 9),
                al_at(Sv, 10),
                al_at(Sv, 11),
                al_at(Sv, 12),
                al_at(Sv, 13),
                al_at(Sv, 14),
                al_at(Sv, 15),
                al_at(Sv, 16),
                Acc
            ),
            case al_truthy(Dead) of
                true -> xav_a64_sa_solve(Inq1, InM, Cfg, Fctx, Acc1, al_wrap((Fuel - 1)));
                false ->
                    LastIns = al_at(Imap, al_wrap((al_cdr(Br) - 1))),
                    Lop = al_car(LastIns),
                    IsBc = (Lop =:= bcond),
                    Ft = al_wrap((B + 1)),
                    case (not (al_truthy(IsBc) orelse (Lop =:= cbz) orelse (Lop =:= cbnz))) of
                        true ->
                            {values, M1, Inq2} = xav_a64_sa_push_q(
                                xav_a64_x9_succs(Imap, Bmap, B, al_nth(2, Cfg), al_nth(3, Cfg), al_nth(4, Cfg), al_nth(5, Cfg)),
                                StOut,
                                InM,
                                Inq1
                            ),
                            xav_a64_sa_solve(Inq2, M1, Cfg, Fctx, Acc1, al_wrap((Fuel - 1)));
                        false ->
                            Z0Dead = ((Lop =:= cbnz) andalso
                                (xav_i1(LastIns) =:= 0) andalso
                                (not ((al_at(StOut, 9) band 2147483648) =:= 0))),
                            Succs = case (al_truthy(Z0Dead) andalso (Ft < al_nth(2, Cfg))) of
                                true -> [Ft];
                                false -> xav_a64_x9_succs(Imap, Bmap, B, al_nth(2, Cfg), al_nth(3, Cfg), al_nth(4, Cfg), al_nth(5, Cfg))
                            end,
                            Bcc = case al_truthy(IsBc) of
                                true -> xav_i1(LastIns);
                                false -> ""
                            end,
                            IsEqNe = case al_truthy(IsBc) of true -> ((Bcc =:= "eq") orelse (Bcc =:= "ne")); false -> nil end,
                            HasGen = (not (((al_at(StOut, 0) bor (al_at(StOut, 1) bor (al_at(StOut, 2) bor (al_at(StOut, 3) bor (al_at(StOut, 4) bor al_at(StOut, 5)))))) band 1126174883218432) =:= 0)),
                            Dm0a = case (al_truthy(IsEqNe) andalso (not ((al_at(StOut, 0) band 4194304) =:= 0))) of
                                true -> xav_a64_sa_disc_clear_sum(Imap, al_car(Br), al_wrap((al_cdr(Br) - 1)), al_at(Fctx, 2));
                                false -> 0
                            end,
                            SoOut = al_at(StOut, 15),
                            Dm0 = case (al_truthy(IsEqNe) andalso
                                al_truthy(HasGen) andalso
                                (not (SoOut =:= nil orelse SoOut =:= [])) andalso
                                maps:is_key(391, SoOut) andalso
                                maps:is_key(392, SoOut) andalso
                                (al_wrap((al_cdr(Br) - 1)) >= al_wrap((al_car(Br) + 2)))) of
                                true ->
                                    P1 = al_at(Imap, al_wrap((al_cdr(Br) - 2))),
                                    Dr = al_map_get_or(SoOut, 393, 1),
                                    case ((al_car(P1) =:= 'cmp-r') andalso ((xav_i1(P1) =:= Dr) orelse (xav_i2(P1) =:= Dr))) of
                                        true ->
                                            Rc = case (xav_i1(P1) =:= Dr) of
                                                true -> xav_i2(P1);
                                                false -> xav_i1(P1)
                                            end,
                                            Kt = case al_truthy(fixnump(Rc)) of
                                                true -> xav_a64_sa_imm_before(Imap, al_car(Br), al_wrap((al_cdr(Br) - 2)), Rc);
                                                false -> -281474976710657
                                            end,
                                            case (al_truthy(xav_a64_k48_p(Kt)) andalso (not (Kt =:= maps:get(391, SoOut, nil)))) of
                                                true -> (Dm0a bor maps:get(392, SoOut, nil));
                                                false -> Dm0a
                                            end;
                                        false -> Dm0a
                                    end;
                                false -> Dm0a
                            end,
                            DOff = case (al_truthy(IsEqNe) andalso (not ((Dm0a band 2) =:= 0))) of
                                true -> xav_a64_sa_find_x1_spill(Imap, al_car(Br), al_wrap((al_cdr(Br) - 2)));
                                false -> case (al_truthy(IsEqNe) andalso
                                    al_truthy(HasGen) andalso
                                    (not (SoOut =:= nil orelse SoOut =:= [])) andalso
                                    maps:is_key(380, SoOut)) of
                                    true -> {values, Tr, Tk} = xav_a64_tag_test_info(Imap, al_car(Br), al_wrap((al_cdr(Br) - 1))),
                                    case (((Tk =:= 5) orelse (Tk =:= 1)) andalso
                                        (al_wrap((al_cdr(Br) - 4)) >= al_car(Br)) andalso
                                        al_truthy(begin
                                            P3 = al_at(Imap, al_wrap((al_cdr(Br) - 4))),
                                            (((al_car(P3) =:= 'stur-x') orelse (al_car(P3) =:= 'str-x')) andalso
                                                (xav_i1(P3) =:= Tr) andalso
                                                (xav_i2(P3) =:= 29) andalso
                                                (xav_i3(P3) =:= maps:get(380, SoOut, nil)))
                                        end)) of
                                        true -> maps:get(380, SoOut, nil);
                                        false -> 0
                                    end;
                                    false -> 0
                                end
                            end,
                            TcmOut = al_at(StOut, 10),
                            Dm = case (al_truthy(IsEqNe) andalso al_truthy(HasGen) andalso (not ((TcmOut bsr 30) =:= 0))) of
                                true ->
                                    {values, Tr_1, Tk_1} = xav_a64_tag_test_info(Imap, al_car(Br), al_wrap((al_cdr(Br) - 1))),
                                    case (((Tk_1 =:= 5) orelse (Tk_1 =:= 1)) andalso (Tr_1 >= 0) andalso (Tr_1 < 29)) of
                                        true ->
                                            M1_1 = case al_truthy(xav_a64_tcm_nt5_p(TcmOut, Tr_1)) of
                                                true -> (Dm0 bor xav_bit(Tr_1));
                                                false -> Dm0
                                            end,
                                            M2 = case (al_wrap((al_cdr(Br) - 4)) >= al_car(Br)) of
                                                true ->
                                                    P3_1 = al_at(Imap, al_wrap((al_cdr(Br) - 4))),
                                                    case ((al_car(P3_1) =:= 'mov-rr') andalso
                                                        (xav_i2(P3_1) =:= Tr_1) andalso
                                                        al_truthy(fixnump(xav_i1(P3_1))) andalso
                                                        al_truthy(xav_a64_tcm_nt5_p(TcmOut, xav_i1(P3_1)))) of
                                                        true -> (M1_1 bor xav_bit(xav_i1(P3_1)));
                                                        false -> M1_1
                                                    end;
                                                false -> M1_1
                                            end,
                                            M2;
                                        false -> Dm0
                                    end;
                                false -> Dm0
                            end,
                            IsRo = (not ((al_at(Fctx, 9) band 1) =:= 0)),
                            StFt0 = begin
                                F0 = case (Lop =:= cbz) of
                                    true -> xav_a64_sa_ft_refine(Imap, al_car(Br), al_cdr(Br), StOut);
                                    false -> StOut
                                end,
                                F1 = case (((not (Dm =:= 0)) orelse (DOff < 0)) andalso (Bcc =:= "ne")) of
                                    true -> xav_a64_sa_st_clear_mask(F0, Dm, DOff);
                                    false -> F0
                                end,
                                F2a = case (al_truthy(IsBc) andalso
                                    (Bcc =:= "ne") andalso
                                    (not ((al_at(F1, 0) band 1024) =:= 0)) andalso
                                    al_truthy(xav_a64_sa_edge_nt5_p(Imap, al_car(Br), al_wrap((al_cdr(Br) - 1)), true))) of
                                    true -> al_put(F1, 9, (al_at(F1, 9) bor 8796093022208));
                                    false -> F1
                                end,
                                F2b = case (al_truthy(IsBc) andalso al_truthy(HasGen) andalso (Bcc =:= "ne")) of
                                    true -> xav_a64_sa_eq_small_clear(F2a, Imap, al_car(Br), al_wrap((al_cdr(Br) - 1)), true);
                                    false -> F2a
                                end,
                                F2 = case (al_truthy(IsBc) andalso al_truthy(HasGen) andalso (Bcc =:= "ne")) of
                                    true -> xav_a64_sa_mark_nt5(F2b, Imap, al_car(Br), al_wrap((al_cdr(Br) - 1)), true);
                                    false -> F2b
                                end,
                                case ((Lop =:= cbnz) andalso (xav_i1(LastIns) =:= 0) andalso ((al_at(F2, 9) band 2147483648) =:= 0)) of
                                    true -> al_put(F2, 9, (al_at(F2, 9) bor 2147483648));
                                    false -> F2
                                end
                            end,
                            StFt = case al_truthy(IsRo) of
                                true -> xav_a64_sa_refine_ro_ubnd(StFt0, Imap, al_car(Br), al_wrap((al_cdr(Br) - 1)), nil);
                                false -> StFt0
                            end,
                            StTk0 = case (((not (Dm =:= 0)) orelse (DOff < 0)) andalso (Bcc =:= "eq")) of
                                true -> xav_a64_sa_st_clear_mask(StOut, Dm, DOff);
                                false -> case ((Lop =:= cbz) andalso
                                    (xav_i1(LastIns) =:= 0) andalso
                                    ((al_at(StOut, 9) band 2147483648) =:= 0)) of
                                    true -> al_put(StOut, 9, (al_at(StOut, 9) bor 2147483648));
                                    false -> case ((Lop =:= cbnz) andalso
                                        (xav_i1(LastIns) =:= 0) andalso
                                        (((al_at(StOut, 9) bsr 32) band 31) < 29)) of
                                        true -> xav_a64_sa_st_clear_reg(StOut, ((al_at(StOut, 9) bsr 32) band 31), 0, true);
                                        false -> case ((Lop =:= cbnz) andalso
                                            (xav_i1(LastIns) =:= 0) andalso
                                            (not (SoOut =:= nil orelse SoOut =:= [])) andalso
                                            maps:is_key(200, SoOut) andalso
                                            (maps:get(200, SoOut, nil) < 0)) of
                                            true -> xav_a64_sa_st_clear_reg(StOut, 31, maps:get(200, SoOut, nil), nil);
                                            false -> StOut
                                        end
                                    end
                                end
                            end,
                            StTk1 = case (al_truthy(IsBc) andalso
                                (Bcc =:= "eq") andalso
                                (not ((al_at(StTk0, 0) band 1024) =:= 0)) andalso
                                al_truthy(xav_a64_sa_edge_nt5_p(Imap, al_car(Br), al_wrap((al_cdr(Br) - 1)), true))) of
                                true -> al_put(StTk0, 9, (al_at(StTk0, 9) bor 8796093022208));
                                false -> StTk0
                            end,
                            StTk2 = case (al_truthy(IsBc) andalso al_truthy(HasGen) andalso (Bcc =:= "eq")) of
                                true -> xav_a64_sa_eq_small_clear(StTk1, Imap, al_car(Br), al_wrap((al_cdr(Br) - 1)), true);
                                false -> StTk1
                            end,
                            StTk3 = case (al_truthy(IsBc) andalso al_truthy(HasGen) andalso (Bcc =:= "eq")) of
                                true -> xav_a64_sa_mark_nt5(StTk2, Imap, al_car(Br), al_wrap((al_cdr(Br) - 1)), true);
                                false -> StTk2
                            end,
                            StTk = case al_truthy(IsRo) of
                                true -> xav_a64_sa_refine_ro_ubnd(StTk3, Imap, al_car(Br), al_wrap((al_cdr(Br) - 1)), true);
                                false -> StTk3
                            end,
                            case (((not (StFt =:= StOut)) orelse (not (StTk =:= StOut))) andalso (Ft < al_nth(2, Cfg))) of
                                true ->
                                    {values, M0, Inq0} = xav_a64_sa_push_q([Ft], StFt, InM, Inq1),
                                    Other = case ((is_list(Succs) andalso Succs =/= []) andalso (al_car(Succs) =:= Ft)) of
                                        true -> al_cdr(Succs);
                                        false -> case ((is_list(Succs) andalso Succs =/= []) andalso
                                            al_pairp(al_cdr(Succs)) andalso
                                            (al_car(al_cdr(Succs)) =:= Ft)) of
                                            true -> [al_car(Succs)];
                                            false -> Succs
                                        end
                                    end,
                                    {values, M1_2, Inq2_1} = xav_a64_sa_push_q(Other, StTk, M0, Inq0),
                                    xav_a64_sa_solve(Inq2_1, M1_2, Cfg, Fctx, Acc1, al_wrap((Fuel - 1)));
                                false ->
                                    {values, M1_3, Inq2_2} = xav_a64_sa_push_q(Succs, StTk, InM, Inq1),
                                    xav_a64_sa_solve(Inq2_2, M1_3, Cfg, Fctx, Acc1, al_wrap((Fuel - 1)))
                            end
                    end
            end
        end
    end.

%% Evaluate 8-element summary `(vec gen gout0 gout1 fout0 fout1 meta err-k tc-rd)` of `cfg` in linear time; when multiple
%% exact TC slots `512..568` are read without wildcard bit 32, prune slots proven never to reach any return/store/TC-out.
% local
% -spec xav_a64_sa_eval_fn(list(), map(), integer(), integer(), xai_int_int_map(), integer(), boolean(), xai_str_int_map(), integer()) -> list().
xav_a64_sa_eval_fn(Cfg, Sums, CloGen, CloStin, CloAstin, RetM, HasFp, Xlens, FnFl) ->
    case ((not (is_list(Cfg) andalso Cfg =/= [])) orelse (al_nth(2, Cfg) =< 0)) of
        true -> al_vec([0, 0, 0, 0, 0, 0, -281474976710658, 0]);
        false ->
            P0 = 4504149450301441,
            P1 = 2147745824,
            Fp0 = case al_truthy(HasFp) of
                true -> 72075190519988480;
                false -> 0
            end,
            Fp1 = case al_truthy(HasFp) of
                true -> 17596482060544;
                false -> 0
            end,
            Fph = case al_truthy(HasFp) of
                true -> 4294901760;
                false -> 0
            end,
            Spm0 = xav_a64_spm_pack(536870912, 0, 31, 0, 31),
            Fctx = al_vec([al_nth(0, Cfg), al_nth(3, Cfg), Sums, CloGen, RetM, CloStin, 0, CloAstin, Xlens, FnFl]),
            Acc0 = al_vec([0, 0, 0, 0, 0, 0, -281474976710658, 0]),
            Tcm0 = 576460751498117120,
            Res = case (al_nth(2, Cfg) =:= 1) of
                true ->
                    Br = al_at(al_nth(1, Cfg), 0),
                    {values, _St, Acc1, _D} = xav_a64_sa_blk_step(
                        Fctx,
                        al_car(Br),
                        al_car(Br),
                        al_cdr(Br),
                        P0,
                        P1,
                        0,
                        0,
                        0,
                        0,
                        Fp0,
                        Fp1,
                        Fph,
                        Spm0,
                        Tcm0,
                        nil,
                        nil,
                        0,
                        1,
                        nil,
                        -281474976710657,
                        Acc0
                    ),
                    Acc1;
                false ->
                    St0 = al_vec([P0, P1, 0, 0, 0, 0, Fp0, Fp1, Fph, Spm0, Tcm0, nil, nil, 0, 1, nil, -281474976710657]),
                    xav_a64_sa_solve(
                        [0],
                        al_put(#{}, 0, St0),
                        Cfg,
                        Fctx,
                        Acc0,
                        al_wrap((256 + al_wrap((al_nth(2, Cfg) * 48))))
                    )
            end,
            Tr0 = al_at(Res, 7),
            Tr8 = (Tr0 band 255),
            Tr1 = case (((Tr0 band 4294967296) =:= 0) andalso
                (not (Tr8 =:= 0)) andalso
                (not ((Tr8 band al_wrap((Tr8 - 1))) =:= 0))) of
                true ->
                    case (((al_at(Res, 5) band 537395712) =:= 0) andalso
                        (((al_at(Res, 1) bor (al_at(Res, 2) bor (al_at(Res, 3) bor al_at(Res, 4)))) band 550293209600) =:= 0)) of
                        true -> ((Tr0 band 8589934336) bor 2199023255552);
                        false ->
                            Fctx2 = al_vec([al_nth(0, Cfg), al_nth(3, Cfg), Sums, CloGen, RetM, CloStin, 1, CloAstin, Xlens, FnFl]),
                            Acc2 = al_vec([0, 0, 0, 0, 0, 0, -281474976710658, 0]),
                            Pr = case (al_nth(2, Cfg) =:= 1) of
                                true ->
                                    Br_1 = al_at(al_nth(1, Cfg), 0),
                                    {values, _St_1, A1, _D_1} = xav_a64_sa_blk_step(
                                        Fctx2,
                                        al_car(Br_1),
                                        al_car(Br_1),
                                        al_cdr(Br_1),
                                        0,
                                        0,
                                        0,
                                        0,
                                        0,
                                        0,
                                        0,
                                        0,
                                        0,
                                        Spm0,
                                        268435456,
                                        nil,
                                        nil,
                                        0,
                                        1,
                                        nil,
                                        -281474976710657,
                                        Acc2
                                    ),
                                    A1;
                                false ->
                                    St2 = al_vec([0, 0, 0, 0, 0, 0, 0, 0, 0, Spm0, 268435456, nil, nil, 0, 1, nil, -281474976710657]),
                                    xav_a64_sa_solve(
                                        [0],
                                        al_put(#{}, 0, St2),
                                        Cfg,
                                        Fctx2,
                                        Acc2,
                                        al_wrap((256 + al_wrap((al_nth(2, Cfg) * 48))))
                                    )
                            end,
                            U8 = xav_a64_sa_sum_used8(Pr),
                            S8 = (al_at(Pr, 5) band 255),
                            (((Tr0 band 8589934336) bor (Tr8 band U8)) bor (2199023255552 bor al_wrap(((Tr8 band S8) bsl 33))))
                    end;
                false -> Tr0
            end,
            Trh = ((Tr0 bsr 8) band 255),
            Tr2 = case (((Tr0 band 4294967296) =:= 0) andalso (not (Trh =:= 0))) of
                true ->
                    case ((al_at(Res, 5) band 512) =:= 0) of
                        true -> (Tr1 bor 1125899906842624);
                        false ->
                            Fctx3 = al_vec([al_nth(0, Cfg), al_nth(3, Cfg), Sums, CloGen, RetM, CloStin, 2, CloAstin, Xlens, FnFl]),
                            Acc3 = al_vec([0, 0, 0, 0, 0, 0, -281474976710658, 0]),
                            Prh = case (al_nth(2, Cfg) =:= 1) of
                                true ->
                                    Br_2 = al_at(al_nth(1, Cfg), 0),
                                    {values, _St_2, A1_1, _D_2} = xav_a64_sa_blk_step(
                                        Fctx3,
                                        al_car(Br_2),
                                        al_car(Br_2),
                                        al_cdr(Br_2),
                                        0,
                                        0,
                                        0,
                                        0,
                                        0,
                                        0,
                                        0,
                                        0,
                                        0,
                                        Spm0,
                                        268435456,
                                        nil,
                                        nil,
                                        0,
                                        1,
                                        nil,
                                        -281474976710657,
                                        Acc3
                                    ),
                                    A1_1;
                                false ->
                                    St3 = al_vec([0, 0, 0, 0, 0, 0, 0, 0, 0, Spm0, 268435456, nil, nil, 0, 1, nil, -281474976710657]),
                                    xav_a64_sa_solve(
                                        [0],
                                        al_put(#{}, 0, St3),
                                        Cfg,
                                        Fctx3,
                                        Acc3,
                                        al_wrap((256 + al_wrap((al_nth(2, Cfg) * 48))))
                                    )
                            end,
                            Sh = (al_at(Prh, 5) band 255),
                            (Tr1 bor (1125899906842624 bor al_wrap(((Trh band Sh) bsl 42))))
                    end;
                false -> Tr1
            end,
            case (Tr2 =:= Tr0) of
                true -> Res;
                false -> al_put(Res, 7, Tr2)
            end
    end.

%% Pointwise union of two 8-element function summaries (preserves exact TC-sink bits 33..50 only when both sides agree).
% local
% -spec xav_a64_sa_sum_or(list(), list()) -> list().
xav_a64_sa_sum_or(A, B) ->
    Ta = al_at(A, 7),
    Tb = al_at(B, 7),
    Tlo = ((Ta band 8589934591) bor (Tb band 8589934591)),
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
        T7
    ]).

%% Fail-closed top-summary fill for every function in `order` when the module fixpoint exhausts its step fuel.
% local
% -spec xav_a64_sa_fail_closed(list(), map()) -> {map(), integer(), integer(), xai_int_int_map()}.
xav_a64_sa_fail_closed(Order, Sums) ->
    Top = xav_a64_sa_top_sum(255),
    {values, xav_list_fold(fun(Acc, Nm) -> al_put(Acc, Nm, Top) end, Sums, Order), al_at(Top, 0), 1023, al_put(#{}, -1, 1023)}.

%% Amortized-O(1) callee-first FIFO worklist for module static-label summaries: runs in linear time on arbitrary DAG call
%% chains (e.g. 2,000+ deep), converges cyclic and self-recursive call graphs, and fails closed on fuel exhaustion.
% local
% -spec xav_a64_sa_wl(list(), list(), xai_str_set(), map(), map(), map(), integer(), integer(), xai_int_int_map(), list(), xai_str_int_map(), list(), xai_str_set(), map(), list(), list(), integer()) -> {map(), integer(), integer(), xai_int_int_map()}.
xav_a64_sa_wl(Qf, Qb, Inq, Cfgm, Callers, Sums, CloGen, CloStin, CloAstin, MvSets, RmvM, IcallLs, Fpfns, Ataken, Order, Wmeta, Fuel) ->
    case ((Qf =:= nil orelse Qf =:= []) andalso (Qb =:= nil orelse Qb =:= [])) of
        true -> {values, Sums, CloGen, CloStin, CloAstin};
        false -> case (Fuel =< 0) of
            true -> xav_a64_sa_fail_closed(Order, Sums);
            false -> case (Qf =:= nil orelse Qf =:= []) of
                true -> xav_a64_sa_wl(
                    lists:reverse(Qb),
                    nil,
                    Inq,
                    Cfgm,
                    Callers,
                    Sums,
                    CloGen,
                    CloStin,
                    CloAstin,
                    MvSets,
                    RmvM,
                    IcallLs,
                    Fpfns,
                    Ataken,
                    Order,
                    Wmeta,
                    Fuel
                );
                false -> Nm = al_car(Qf),
                Qf1 = al_cdr(Qf),
                Inq1 = maps:remove(Nm, Inq),
                Cfg = al_map_get_or(Cfgm, Nm, nil),
                case ((not (is_list(Cfg) andalso Cfg =/= [])) orelse (al_nth(2, Cfg) =< 0)) of
                    true ->
                        xav_a64_sa_wl(
                            Qf1,
                            Qb,
                            Inq1,
                            Cfgm,
                            Callers,
                            Sums,
                            CloGen,
                            CloStin,
                            CloAstin,
                            MvSets,
                            RmvM,
                            IcallLs,
                            Fpfns,
                            Ataken,
                            Order,
                            Wmeta,
                            al_wrap((Fuel - 1))
                        );
                    false ->
                        Old = al_map_get_or(Sums, Nm, nil),
                        FnFl = (case maps:is_key(Nm, al_at(Wmeta, 1)) of
    true -> 1;
    false -> 0
end bor case maps:is_key(Nm, al_at(Wmeta, 2)) of
    true -> 2;
    false -> 0
end),
                        Raw = xav_a64_sa_eval_fn(
                            Cfg,
                            Sums,
                            CloGen,
                            CloStin,
                            CloAstin,
                            xav_a64_sa_fn_ret_m(Nm, MvSets, RmvM),
                            maps:is_key(Nm, Fpfns),
                            al_at(Wmeta, 0),
                            FnFl
                        ),
                        Nv = case (Old =:= nil orelse Old =:= []) of
                            true -> Raw;
                            false -> xav_a64_sa_sum_or(Old, Raw)
                        end,
                        case (((Old =:= nil orelse Old =:= []) andalso al_truthy(xav_a64_sa_sum_zero_p(Nv))) orelse
                            ((not (Old =:= nil orelse Old =:= [])) andalso al_truthy(xav_a64_sa_sum_eq_p(Nv, Old)))) of
                            true ->
                                xav_a64_sa_wl(
                                    Qf1,
                                    Qb,
                                    Inq1,
                                    Cfgm,
                                    Callers,
                                    Sums,
                                    CloGen,
                                    CloStin,
                                    CloAstin,
                                    MvSets,
                                    RmvM,
                                    IcallLs,
                                    Fpfns,
                                    Ataken,
                                    Order,
                                    Wmeta,
                                    al_wrap((Fuel - 1))
                                );
                            false ->
                                HasAt = (al_len(Ataken) > 0),
                                Cg1 = case ((not al_truthy(HasAt)) orelse maps:is_key(Nm, Ataken)) of
                                    true -> (CloGen bor al_at(Nv, 0));
                                    false -> CloGen
                                end,
                                StM = (al_at(Nv, 5) band 1023),
                                Cs1 = case maps:is_key(Nm, Ataken) of
                                    true -> (CloStin bor StM);
                                    false -> CloStin
                                end,
                                Ca1 = case (maps:is_key(Nm, Ataken) andalso (not (StM =:= 0))) of
                                    true ->
                                        Ar = maps:get(Nm, Ataken, nil),
                                        Ov = al_map_get_or(CloAstin, Ar, 0),
                                        Nv2 = (Ov bor StM),
                                        case (Nv2 =:= Ov) of
                                            true -> CloAstin;
                                            false -> al_put(CloAstin, Ar, Nv2)
                                        end;
                                    false -> CloAstin
                                end,
                                CsWl = case maps:is_key(Nm, al_at(Wmeta, 3)) of
                                    true -> al_cons(Nm, al_map_get_or(Callers, Nm, nil));
                                    false -> al_map_get_or(Callers, Nm, nil)
                                end,
                                {values, Qb1, Inq2} = xav_a64_sa_wl_enq(CsWl, al_at(Wmeta, 4), Qb, Inq1),
                                {values, Qb2, Inq3} = case (((not (Cg1 =:= CloGen)) orelse (not (Cs1 =:= CloStin)) orelse (not (Ca1 =:= CloAstin))) andalso
                                    (is_list(IcallLs) andalso IcallLs =/= [])) of
                                    true -> xav_a64_sa_wl_enq(IcallLs, al_at(Wmeta, 4), Qb1, Inq2);
                                    false -> {values, Qb1, Inq2}
                                end,
                                xav_a64_sa_wl(
                                    Qf1,
                                    Qb2,
                                    Inq3,
                                    Cfgm,
                                    Callers,
                                    al_put(Sums, Nm, Nv),
                                    Cg1,
                                    Cs1,
                                    Ca1,
                                    MvSets,
                                    RmvM,
                                    IcallLs,
                                    Fpfns,
                                    Ataken,
                                    Order,
                                    Wmeta,
                                    al_wrap((Fuel - 1))
                                )
                        end
                end
            end
        end
    end.

%% Collect `(values adr-fns icall-set fp-set ataken ext-clo t5-preds (vec ro-set selfrec wr-set))` across `cfgs`.
% local
% -spec xav_a64_sa_collect(list(), map(), list(), xai_str_set(), xai_str_set(), map(), boolean(), xai_str_int_map(), xai_str_set(), xai_str_set(), xai_str_set()) -> {list(), xai_str_set(), xai_str_set(), map(), boolean(), xai_str_int_map(), list()}.
xav_a64_sa_collect(Cfgs, Cfgm, AdrFns, Icalls, Fpfns, Ataken, ExtClo, T5p, RoSet, Selfrec, WrSet) ->
    case (Cfgs =:= nil orelse Cfgs =:= []) of
        true -> {values, AdrFns, Icalls, Fpfns, Ataken, ExtClo, T5p, al_vec([RoSet, Selfrec, WrSet])};
        false ->
            C = al_car(Cfgs),
            Cfg = al_cdr(C),
            case (not (is_list(Cfg) andalso Cfg =/= [])) of
                true ->
                    xav_a64_sa_collect(
                        al_cdr(Cfgs),
                        Cfgm,
                        AdrFns,
                        Icalls,
                        Fpfns,
                        Ataken,
                        ExtClo,
                        T5p,
                        RoSet,
                        Selfrec,
                        WrSet
                    );
                false ->
                    Nm = al_car(C),
                    Tk = xav_a64_sa_t5_pred_kind(Cfg),
                    {values, Fl, At1, Ex1} = xav_a64_sa_scan_fn(al_nth(0, Cfg), 0, al_len(al_nth(0, Cfg)), 0, Nm, Cfgm, Ataken, ExtClo),
                    xav_a64_sa_collect(
                        al_cdr(Cfgs),
                        Cfgm,
                        case ((Fl band 1) =:= 0) of
                            true -> AdrFns;
                            false -> al_cons(Nm, AdrFns)
                        end,
                        case ((Fl band 2) =:= 0) of
                            true -> Icalls;
                            false -> al_put(Icalls, Nm, true)
                        end,
                        case ((Fl band 4) =:= 0) of
                            true -> Fpfns;
                            false -> al_put(Fpfns, Nm, true)
                        end,
                        At1,
                        Ex1,
                        case (Tk =:= 0) of
                            true -> T5p;
                            false -> al_put(T5p, Nm, Tk)
                        end,
                        case ((Fl band 72) =:= 72) of
                            true -> al_put(RoSet, Nm, true);
                            false -> RoSet
                        end,
                        case ((Fl band 16) =:= 0) of
                            true -> Selfrec;
                            false -> al_put(Selfrec, Nm, true)
                        end,
                        case ((Fl band 32) =:= 0) of
                            true -> WrSet;
                            false -> al_put(WrSet, Nm, true)
                        end
                    )
            end
    end.

%% Precompute once per module `(vec sums clo-gen icalls fpfns clo-stin clo-astin t5-preds ro-set has-tcout xstr-lens)`:
%% per-function static-label generation, pass-through transfer, arity-scoped closure sinks, bounded literal lengths, and flags.
% -spec xav_a64_build_sa_ret(list(), map(), list(), xai_str_int_map(), list(), any()) -> list().
xav_a64_build_sa_ret(Cfgs, Cfgm, MvSets, RmvM, MirFns, Lmod) ->
    {values, AdrFns, Icalls, Fpfns0, Ataken, ExtClo, T5p, Sets3} = xav_a64_sa_collect(Cfgs, Cfgm, nil, #{}, #{}, #{}, nil, #{}, #{}, #{}, #{}),
    RoSet = al_at(Sets3, 0),
    Selfrec = al_at(Sets3, 1),
    WrSet = al_at(Sets3, 2),
    case ((AdrFns =:= nil orelse AdrFns =:= []) andalso (not al_truthy(ExtClo))) of
        true -> al_vec([#{}, 0, Icalls, Fpfns0, 0, #{}, T5p, RoSet, nil, #{}]);
        false ->
            {values, Order0, Callers} = xav_a64_cg_order_callers(Cfgs, Cfgm),
            Xlens = xav_a64_build_xstr_lens(MirFns, Lmod, RoSet),
            IcallLs = maps:keys(Icalls),
            {values, Order, Need} = xav_a64_sa_prune_order(Order0, AdrFns, Callers, Cfgm, Icalls, IcallLs, Ataken, ExtClo),
            Wmeta = al_vec([Xlens, RoSet, WrSet, Selfrec, Need]),
            FpSeeds = case (al_len(Fpfns0) =:= 0) of
                true -> nil;
                false -> (maps:keys(Fpfns0) ++ IcallLs)
            end,
            Fpfns1 = xav_list_fold(fun(Acc, Nm) -> al_put(Acc, Nm, true) end, Fpfns0, FpSeeds),
            Fpfns = case (FpSeeds =:= nil orelse FpSeeds =:= []) of
                true -> Fpfns1;
                false -> xav_a64_sa_fp_bfs(FpSeeds, nil, Callers, Fpfns1)
            end,
            Inq0 = xav_list_fold(fun(Acc_1, Nm_1) -> al_put(Acc_1, Nm_1, true) end, #{}, Order),
            Cg0 = case al_truthy(ExtClo) of
                true -> al_at(xav_a64_sa_top_sum(255), 0);
                false -> 0
            end,
            Cs0 = case al_truthy(ExtClo) of
                true -> 1023;
                false -> 0
            end,
            Ca0 = case al_truthy(ExtClo) of
                true -> al_put(#{}, -1, 1023);
                false -> #{}
            end,
            {values, Sums, CloGen, CloStin, CloAstin} = xav_a64_sa_wl(
                Order,
                nil,
                Inq0,
                Cfgm,
                Callers,
                #{},
                Cg0,
                Cs0,
                Ca0,
                MvSets,
                RmvM,
                IcallLs,
                Fpfns,
                Ataken,
                Order,
                Wmeta,
                al_wrap((256 + al_wrap((32 * xav_list_len(Order)))))
            ),
            HasTco = case (not ((CloGen band 1099511627776) =:= 0)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    al_map_fold(fun(B, _K, V) -> case B of
        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
        _ ->
            (not ((al_at(V, 0) band 1099511627776) =:= 0))
    end end, nil, Sums)
            end,
            al_vec([Sums, CloGen, Icalls, Fpfns, CloStin, CloAstin, T5p, RoSet, HasTco, Xlens])
    end.

%% Packed 41-bit static-label taint returned by call `ins` (`bl` or `blr`) from state `st` and `ctx` in O(1): applies
%% the precomputed module summary (`sums`/`clo-gen`) and runtime field-reader pass-through (`xav-a64-rt-sa-pass-mask`)
%% to caller's tainted GPR, FP, and TC extra-argument inputs with zero per-call callee re-walks.
% -spec xav_a64_call_sa_pack(list(), list(), list()) -> integer().
xav_a64_call_sa_pack(Ins, St, Ctx) ->
    Op = al_car(Ins),
    SaInfo = al_at(Ctx, 9),
    Sums = al_at(SaInfo, 0),
    CloGen = al_at(SaInfo, 1),
    case (Op =:= blr) of
        true -> CloGen;
        false ->
            Tgt = xav_i1(Ins),
            case (not is_list(Tgt)) of
                true -> CloGen;
                false -> case ((Tgt =:= "rt_call_clo") orelse (Tgt =:= "rt_b_funcall") orelse (Tgt =:= "rt_b_apply")) of
                    true -> CloGen;
                    false -> case al_truthy(xav_str_starts_with_p(Tgt, "rt_")) of
                        true -> Pm = xav_a64_rt_sa_pass_mask(Tgt),
                        SaAll = ((al_at(St, 25) band 1073741823) bor (al_at(St, 25) bsr 30)),
                        case ((not (Pm =:= 0)) andalso (not ((SaAll band Pm) =:= 0))) of
                            true -> 1;
                            false -> 0
                        end;
                        false -> Sv = al_map_get_or(Sums, Tgt, nil),
                        FsaCs = (al_at(St, 28) band 4294902015),
                        FpKeep = case ((not (FsaCs =:= 0)) andalso (not maps:is_key(Tgt, al_at(SaInfo, 3)))) of
                            true -> al_wrap((FsaCs bsl 8));
                            false -> 0
                        end,
                        case (Sv =:= nil orelse Sv =:= []) of
                            true -> FpKeep;
                            false ->
                                SaRaw = al_at(St, 25),
                                T5Trap = (al_map_get_or(al_at(SaInfo, 6), Tgt, 0) =:= 2),
                                SaHi = case al_truthy(T5Trap) of
                                    true -> ((SaRaw bsr 30) band 1073741822);
                                    false -> (SaRaw bsr 30)
                                end,
                                Sa8 = (((SaRaw band 1073741823) bor SaHi) band 255),
                                Fin = case (FsaCs =:= 0) of
                                    true -> 0;
                                    false -> 256
                                end,
                                Tcin = case al_truthy(xav_a64_tcf_hits_rd_p(
                                    al_at(St, 24),
                                    case (al_len(Sv) >= 8) of
                                        true -> (al_at(Sv, 7) band 8589934591);
                                        false -> 8589934591
                                    end
                                )) of
                                    true -> 512;
                                    false -> 0
                                end,
                                In10 = (Sa8 bor (Fin bor Tcin)),
                                X1GenOnly = case ((not ((al_at(Sv, 0) band 2) =:= 0)) andalso
                                    ((((al_at(Sv, 1) bsr 10) band 1023) band In10) =:= 0)) of
                                    true -> 2199023255552;
                                    false -> 0
                                end,
                                X0Hi = case ((not ((al_at(Sv, 0) band 1) =:= 0)) andalso
                                    (((al_at(Sv, 1) band 1023) band In10) =:= 0) andalso
                                    ((al_at(Sv, 0) band 2199023255552) =:= 0)) of
                                    true -> 8796093022208;
                                    false -> 0
                                end,
                                X1Hi = case ((not (X1GenOnly =:= 0)) andalso ((al_at(Sv, 0) band 4398046511104) =:= 0)) of
                                    true -> 4398046511104;
                                    false -> 0
                                end,
                                (X0Hi bor (X1Hi bor (X1GenOnly bor (FpKeep bor (xav_a64_sa_eval_sum(Sv, In10) band 1152914907537080319)))))
                        end
                    end
                end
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

al_map_fold(Fn, Init, M) when is_function(Fn, 3), is_map(M) ->
    maps:fold(fun(K, V, Acc) -> Fn(Acc, K, V) end, Init, M);
al_map_fold(_, _, _) -> erlang:error(badarg).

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

