% [Alien pure view (erlang) | 48 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_t2_fn_in_bytes/2, xav_t2_in_bytes_map/3, xav_a64_link_load_p/3, xav_a64_link_taint_mask/4, xav_a64_d4a_priv_op_p/1, xav_a64_chk_d4a_op/4, xav_a64_check_unpriv_d4a_fns/1, xav_a64_inst_policy_err/8, xav_a64_exit_ptr_err/2, xav_a64_hdl_unk_m/2, xav_a64_hdl_sa_m/2, xav_a64_hdl_hdlv/1, xav_a64_dead_spill_p/2, xav_a64_hdl_elig_m/2, xav_a64_k48_p/1, xav_a64_put_k48/4, xav_a64_movw_lo/3, xav_a64_movw_hi/3, xav_a64_unwind_deliver_err/2, xav_a64_trap_unwind_edges/4, xav_a64_catch_tail_err/1, xav_a64_step_post/3, xav_a64_hdlv_post/3, xav_a64_hdlv_merge/2, xav_a64_refine_branch_mv/4]).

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
                    case xav_a64_tc_reg_p(R, St) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case maps:is_key(R, al_at(St, 15)) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    xav_a64_unk_ptr_reg_p(R, St)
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
                    (al_truthy(al_at(St, 2)) andalso (Lo < al_wrap((al_at(St, 3) + 8))) andalso (Hi > al_at(St, 3))) orelse
                    al_truthy(xav_a64_word_bit_overlap_p(al_at(St, 23), Lo, Hi, 4))) of
                    true -> 1;
                    false -> 0
                end;
                false -> case al_truthy(IsTc) of
                    true -> case al_truthy(xav_a64_tc_plain_load_p(Ins, Toff)) of
                        true -> 0;
                        false -> 2
                    end;
                    false -> case ((B_1 =:= 29) orelse al_truthy(xav_a64_unk_ptr_reg_p(B_1, St))) of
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

%% Per-instruction policy of the AArch64 step: reject D4a privileged ops under `--strict-unpriv`, reject TC/frame-derived
%% pointers passed to `msr-sysreg`/`tlbi-*`, refuse any FP/SIMD load that may read a saved frame link or a private TC word,
%% then run `xav-a64-check-inst-policy`. "" or why.
% -spec xav_a64_inst_policy_err(list(), list(), xai_str_set(), xai_str_set(), boolean(), string(), integer(), integer()) -> string().
xav_a64_inst_policy_err(Ins, St, FnEntries, LocalLbls, StrictP, FnName, Idx, T2InB) ->
    K = case al_truthy(xav_a64_fp_load_op_p(al_car(Ins))) of
        true -> xav_a64_link_load_kind(Ins, St, T2InB);
        false -> 0
    end,
    case (al_truthy(StrictP) andalso al_truthy(xav_a64_d4a_priv_op_p(al_car(Ins)))) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden privileged/system instruction under --strict-unpriv: " ++ al_str(al_car(Ins)));
        false -> case (((al_car(Ins) =:= 'msr-sysreg') orelse
                (al_car(Ins) =:= 'tlbi-aside1is') orelse
                (al_car(Ins) =:= 'tlbi-vae1is')) andalso
            (al_truthy(xav_a64_tc_reg_p(xav_i1(Ins), St)) orelse
                al_truthy(xav_a64_unk_ptr_reg_p(xav_i1(Ins), St)))) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden " ++ al_str(al_car(Ins)) ++ " from TC/unknown pointer x" ++ al_str(xav_i1(Ins)));
            false -> case (K =:= 1) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": saved frame link escapes into an FP/SIMD register");
                false -> case (K =:= 2) of
                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": private thread-context word escapes into an FP/SIMD register");
                    false -> case ((al_car(Ins) =:= bl) andalso (not (xav_a64_unwind_deliver_err(xav_i1(Ins), St) =:= ""))) of
                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": " ++ xav_a64_unwind_deliver_err(xav_i1(Ins), St));
                        false -> xav_a64_check_inst_policy(Ins, St, FnEntries, LocalLbls, StrictP, FnName, Idx)
                    end
                end
            end
        end
    end.

%% Result check at a function exit `what`: at `ret` the result x0 may not hold a frame, stack, TC or catch-record pointer,
%% which its caller would take as a plain value and could write through (its own frame record and saved x30 included).
%% Tail branches pass x0..x7 as arguments, which no call checks (no arity is known here), and compiled code leaves dead
%% catch-chain and stack addresses in x1..x17 at its exits. "" or why.
% -spec xav_a64_exit_ptr_err(list(), string()) -> string().
xav_a64_exit_ptr_err(St, What) ->
    case ((What =:= "ret") andalso (not ((1 band xav_a64_all_ptr_mask(St)) =:= 0))) of
        true -> (What ++ " returns a frame/stack/TC pointer in x0");
        false -> ""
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
    (65536 bor (al_at(St, 25) band case al_truthy(TrapP) of
    true -> 268435201;
    false -> 268435200
end)).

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
            false -> case al_truthy(xav_a64_forged_clo_const_p(0, St)) of
                true -> "catch-return value x0 is a forged closure (an exact tag-4 constant)";
                false -> ""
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
% local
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

%% "" or why the inline catch unwind tail (xav-a64-catch-unwind-len) of a block in state `st` may not transfer: x9 must
%% be a verified non-null catch top, no own record may still be installed, and the delivered values x0..x7 may hold no
%% frame, stack, TC or catch pointer and no forged closure constant (the handler revives them as plain values it may
%% dispatch once its count check passes).
% -spec xav_a64_catch_tail_err(list()) -> string().
xav_a64_catch_tail_err(St) ->
    Pm = (255 band xav_a64_all_ptr_mask(St)),
    Fm = xav_a64_forged_lanes(St, 0, 0),
    case (not ((not ((al_at(St, 20) band 2) =:= 0)) andalso (not ((al_at(St, 17) band xav_bit(9)) =:= 0)))) of
        true -> "catch unwind tail without verified non-null catch-top in x9";
        false -> case al_truthy(xav_a64_hstk_live_p(al_at(St, 26))) of
            true -> "catch unwind tail with own catch record still installed";
            false -> case (not (Pm =:= 0)) of
                true -> ("catch unwind tail delivers a frame/stack/TC pointer in x" ++ al_str(xav_first_bit_loop(Pm, 0)));
                false -> case (not (Fm =:= 0)) of
                    true -> ("catch unwind tail delivers a forged closure (an exact tag-4 constant) in x" ++ al_str(xav_first_bit_loop(Fm, 0)));
                    false -> ""
                end
            end
        end
    end.

%% Post-step hook of the AArch64 step (xav-a64-step-inst) on its post-state `nst`: a dead scratch spill
%% (xav-a64-dead-spill-p) marks its stack word (eslots bit 4) and the handler delivery facts advance (xav-a64-hdlv-post).
%% A call leaves x16 and x17, the reserved large-offset and veneer temporaries, as dead scratch: a runtime routine that
%% stores beyond [x28 + 32760] returns with a TC pointer such as x28 + 61440 in x17, and compiled code only overwrites
%% them or saves and restores them around a large-offset frame access.
% -spec xav_a64_step_post(list(), list(), list()) -> list().
xav_a64_step_post(Ins, St, Nst) ->
    Op = al_car(Ins),
    N1 = case al_truthy(xav_a64_dead_spill_p(Ins, St)) of
        true ->
            {values, _S, Boff} = xav_a64_stk_base_off(xav_i2(Ins), St),
            W = al_wrap((Boff + xav_i3(Ins))),
            al_put(Nst, 23, al_put(al_at(Nst, 23), W, (al_map_get_or(al_at(Nst, 23), W, 0) bor 4)));
        false -> Nst
    end,
    N2 = xav_a64_hdlv_post(Ins, St, N1),
    case ((Op =:= bl) orelse (Op =:= blr)) of
        true -> al_put(al_put(N2, 16, (al_at(N2, 16) bor 196608)), 31, (al_at(N2, 31) bor xav_a64_dead_bits(196608)));
        false -> N2
    end.

%% Handler delivery facts (state slot 31, `hdlv`), set at a catch-handler entry (xav-a64-hdl-hdlv) and only weakened
%% afterwards: bits 1..7 (DLV) the dead lanes x1..x7 still as the unwinder left them; 256 (FRESH) the multi-value count
%% [x28 + 216] and marker [x28 + 224] unchanged since entry; 512 (MKOK) the entry marker proven equal to x29 on this path;
%% 1024 (EQM) the flags hold `entry marker == x29`; 2048 (GTV) the flags satisfy `gt` only when the entry marker equals
%% x29 and the entry count exceeds J (bits 12..14); bits 15..32 x0..x17 holding the entry marker; bits 33..50 x0..x17
%% holding the entry count; bits 51..58 the dead scratch registers (xav-a64-dead-m, xav-a64-hdlv-dead). A merge ANDs the
%% delivery facts, which keeps each sound (J only shrinks; xav-a64-hdlv-merge). Every path into a user handler writes
%% the marker last: rt_unwind_return clears it and the inline multi-value catch unwind publishes the record's x29 with
%% the count after delivering its values in x0..x7, so `entry marker == x29` (this frame's x29) and `entry count > k`
%% prove lane k was delivered. A frame teardown or any x29 move (the post-state `nst` without its frame record pushed
%% and x29 set, or at another frame-pointer offset) ends the delivery facts, since the marker then no longer names this
%% frame.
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
                    al_put(al_put(N2, 16, (al_at(N2, 16) band (xav_bit(D) bxor 2147483647))), 22, case al_truthy(xav_a64_elig_reg_p(xav_i3(Ins), al_at(St, 22))) of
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
                                                                                                    (((xav_a64_all_ptr_mask(St) bor al_at(St, 25)) band xav_bit(S)) =:= 0));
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

%% xav-a64-refine-branch plus the receive's marker check: a `bcond` on flags holding `entry marker == x29` (EQM) proves
%% the marker on its "eq" edge (taken for `eq`, the fallthrough for `ne`), so MKOK lets the count compare revive lanes.
% -spec xav_a64_refine_branch_mv(list(), integer(), integer(), list()) -> {list(), list()}.
xav_a64_refine_branch_mv(Imap, S, E, St) ->
    {values, StT, StF} = xav_a64_refine_branch(Imap, S, E, St),
    Ins0 = al_at(Imap, al_wrap((E - 1))),
    case ((not (al_car(Ins0) =:= bcond)) orelse ((al_at(St, 31) band 1024) =:= 0)) of
        true -> {values, StT, StF};
        false -> case (xav_i1(Ins0) =:= "ne") of
            true -> {values, StT, xav_a64_st_set_bit(StF, 31, 512)};
            false -> case (xav_i1(Ins0) =:= "eq") of
                true -> {values, xav_a64_st_set_bit(StT, 31, 512), StF};
                false -> {values, StT, StF}
            end
        end
    end.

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

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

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

