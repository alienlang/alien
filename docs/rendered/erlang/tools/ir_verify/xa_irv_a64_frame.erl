% [Alien pure view (erlang) | 101 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_t2_fn_in_bytes/2, xav_t2_in_bytes_map/3, xav_t2_a64_air_maps/2, xav_a64_link_load_p/3, xav_a64_link_taint_mask/4, xav_a64_d4a_priv_op_p/1, xav_a64_fs_priv_op_p/1, xav_a64_chk_d4a_op/5, xav_a64_check_unpriv_d4a_fns/1, xav_a64_staged_window_err/6, xav_a64_clo_disp_ok_p/2, xav_a64_sink_err/6, xav_a64_cd_own_spill_p/2, xav_a64_check_ptr_escape/6, xav_a64_cd_stp_pre_p/1, xav_a64_check_store/7, xav_a64_step_cd/4, xav_a64_inst_policy_err/9, xav_a64_exit_ptr_err/3, xav_a64_build_mv_pub_set/2, xav_a64_fn_reads_mv_p/3, xav_a64_flags_merge/3, xav_a64_build_mv_sets/2, xav_a64_step_mv_flags/6, xav_a64_mir_fail_msg/5, xav_a64_hdl_unk_m/2, xav_a64_hdl_sa_m/2, xav_a64_hdl_hdlv/1, xav_a64_dead_spill_p/2, xav_a64_hdl_elig_m/2, xav_a64_k48_p/1, xav_a64_off_ok_p/1, xav_a64_off_add/2, xav_a64_put_k48/4, xav_a64_movw_lo/3, xav_a64_movw_hi/3, xav_a64_movw_k48/3, xav_a64_movk_k48/3, xav_a64_unwind_deliver_err/2, xav_a64_trap_unwind_edges/4, xav_a64_catch_unwind_len/3, xav_a64_catch_tail_err/4, xav_a64_rmv_tail_err/5, xav_a64_gc_lsel_fix_p/3, xav_a64_gc_entry_fix_guards/2, xav_a64_sa_spoff_ub_store/4, xav_a64_sa_step_u8idx/4]).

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

