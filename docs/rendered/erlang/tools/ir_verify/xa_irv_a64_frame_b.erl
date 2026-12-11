% [Alien pure view (erlang) | 54 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_a64_step_post/4, xav_a64_hdlv_post/3, xav_a64_hdlv_merge/2, xav_a64_refine_branch_mv/5, xav_a64_sa_ind_store_err/6, xav_a64_sa_find_movz/4, xav_a64_sa_bl_wr_reg/4, xav_a64_build_sa_ret/6, xav_a64_call_sa_pack/3]).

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

