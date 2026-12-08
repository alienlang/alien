% [Alien pure view (erlang) | 13 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_t2_fn_in_bytes/2, xav_t2_in_bytes_map/3, xav_a64_link_load_p/3, xav_a64_link_taint_mask/4, xav_a64_inst_policy_err/8, xav_a64_exit_ptr_err/2]).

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
    case ((Lmod =:= nil orelse Lmod =:= []) orelse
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
%% a stale word below sp, where a returned callee's frame record holds this function's x29, any word through x29 of an
%% unframed function, the caller's frame record, or through an unknown-offset frame, TC or catch-record pointer, or a
%% register-offset load with a frame base or index); 2 a private thread-context word (TC bytes outside the plain-data
%% ranges of xav-a64-tc-plain-span-p, such as the multi-value marker [x28 + 224] that holds the caller's frame pointer,
%% or a register-offset load with an x28 or TC pointer base or index); 0 neither.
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
                    (al_truthy(al_at(St, 2)) andalso (Lo < al_wrap((al_at(St, 3) + 8))) andalso (Hi > al_at(St, 3)))) of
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

%% Per-instruction policy of the AArch64 step: an FP/SIMD load that may read a saved frame link or a private TC word
%% is refused (no register map follows an FP/SIMD register), then the call, indirect call, label and FP/SIMD move policy
%% (xav-a64-check-inst-policy). "" or why.
% -spec xav_a64_inst_policy_err(list(), list(), xai_str_set(), xai_str_set(), boolean(), string(), integer(), integer()) -> string().
xav_a64_inst_policy_err(Ins, St, FnEntries, LocalLbls, StrictP, FnName, Idx, T2InB) ->
    K = case al_truthy(xav_a64_fp_load_op_p(al_car(Ins))) of
        true -> xav_a64_link_load_kind(Ins, St, T2InB);
        false -> 0
    end,
    case (K =:= 1) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": saved frame link escapes into an FP/SIMD register");
        false -> case (K =:= 2) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": private thread-context word escapes into an FP/SIMD register");
            false -> xav_a64_check_inst_policy(Ins, St, FnEntries, LocalLbls, StrictP, FnName, Idx)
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

