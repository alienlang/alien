% [Alien pure view (erlang) | 34 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_dwl_param_name/1, xa_dwl_f64_type_p/1, xa_dwl_f64_fn_p/2, xa_dwl_any_f64_p/1, xa_dwl_params/1, xa_dwl_params_loop/2, xa_dwl_call_mask/0, xa_dwl_bit/1, xa_dwl_reg/2, xa_dwl_rm/2, xa_dwl_opreg/2, xa_dwl_rm_write/2, xa_dwl_effect/3, xa_dwl_eff_pfx/3, xa_dwl_eff_alu/3, xa_dwl_eff_grp/4, xa_dwl_eff_1b/3, xa_dwl_eff_op/4, xa_dwl_eff_0f/4, xa_dwl_init/3, xa_dwl_low/2, xa_dwl_step/4, xa_dwl_not/1, xa_dwl_step_all/5, xa_dwl_close/3, xa_dwl_call_stub_p/6, xa_dwl_walk/7, xa_dwl_target_counts/2, xa_dwl_fn_locs/4, xa_dwl_dwreg/1, xa_dwl_expr/1, xa_dwl_loclist/3, xa_dwl_fn_params/6, xa_dwl_cu_params/8]).

%% Name of one parameter spec (a symbol, or `(name type ...)`), or nil for `&`-markers and destructuring patterns.
xa_dwl_param_name(P) ->
    case is_atom(P) of
        true -> N = al_str(P),
        case ((al_len(N) =:= 0) orelse (al_at(N, 0) =:= 38)) of
            true -> nil;
            false -> N
        end;
        false -> case ((is_list(P) andalso P =/= []) andalso is_atom(al_car(P))) of
            true -> xa_dwl_param_name(al_car(P));
            false -> nil
        end
    end.

%% True when a type-table parameter type is `f64` (aliases are already resolved there; a refinement keeps the base
%% type at its head).
xa_dwl_f64_type_p(Ty) ->
    case is_list(Ty) of
        true -> (Ty =:= "f64");
        false -> case is_atom(Ty) of
            true -> (al_str(Ty) =:= "f64");
            false -> case (is_list(Ty) andalso Ty =/= []) of
                true -> xa_dwl_f64_type_p(al_car(Ty));
                false -> nil
            end
        end
    end.

%% True when function `name` has an `f64` parameter according to the type table `ftypes` (name -> `(ptypes . rtype)`).
xa_dwl_f64_fn_p(Name, Ftypes) ->
    Hit = case (Ftypes =:= nil orelse Ftypes =:= []) of
        true -> nil;
        false -> xa_sb_get(Name, Ftypes)
    end,
    case (is_list(Hit) andalso Hit =/= []) of
        true ->
            case al_pairp(al_cdr(Hit)) of true -> xa_dwl_any_f64_p(al_car(al_cdr(Hit))); false -> nil end;
        false -> nil
    end.

%% True when a parameter type list holds an `f64`.
xa_dwl_any_f64_p(Tys) ->
    case (not (is_list(Tys) andalso Tys =/= [])) of
        true -> nil;
        false -> case al_truthy(xa_dwl_f64_type_p(al_car(Tys))) of
            true -> true;
            false -> xa_dwl_any_f64_p(al_cdr(Tys))
        end
    end.

%% Parameter names of the function table entry `rec`, or nil (none, or not describable).
xa_dwl_params(Rec) ->
    case ((is_list(Rec) andalso Rec =/= []) andalso
        al_pairp(al_cdr(Rec)) andalso
        al_pairp(al_cdr(al_cdr(Rec)))) of
        true -> xa_dwl_params_loop(al_nth(2, Rec), nil);
        false -> nil
    end.

%% Collect the names of the parameter specs `ps`; nil as soon as one cannot be described.
xa_dwl_params_loop(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> case (not (is_list(Ps) andalso Ps =/= [])) of
            true -> nil;
            false -> N = xa_dwl_param_name(al_car(Ps)),
            case (N =:= nil orelse N =:= []) of
                true -> nil;
                false -> xa_dwl_params_loop(al_cdr(Ps), al_cons(N, Acc))
            end
        end
    end.

%% Mask of the registers a call may change: rax, rcx, rdx, rsi, rdi and r8-r11 (rbx, r14 and r15 are preserved,
%% r12, r13, rbp and rsp pinned).
xa_dwl_call_mask() ->
    4039.

%% Bit of hardware register `r`.
xa_dwl_bit(R) ->
    al_wrap((1 bsl (R band 63))).

%% ModRM reg field extended by REX.R.
xa_dwl_reg(M, Rex) ->
    (((M bsr 3) band 7) bor case ((Rex band 4) =:= 0) of
    true -> 0;
    false -> 8
end).

%% ModRM rm field extended by REX.B.
xa_dwl_rm(M, Rex) ->
    ((M band 7) bor case ((Rex band 1) =:= 0) of
    true -> 0;
    false -> 8
end).

%% Register in the low three opcode bits, extended by REX.B.
xa_dwl_opreg(Op, Rex) ->
    ((Op band 7) bor case ((Rex band 1) =:= 0) of
    true -> 0;
    false -> 8
end).

%% Write effect on the rm operand: its register when the operand is a register (mod 3), nothing for memory.
xa_dwl_rm_write(M, Rex) ->
    [
        1,
        case ((M bsr 6) =:= 3) of
            true -> xa_dwl_bit(xa_dwl_rm(M, Rex));
            false -> 0
        end
    ].

%% Effect of the instruction `[i, end)` of `s` (decoded length known).
xa_dwl_effect(S, I, End) ->
    xa_dwl_eff_pfx(S, I, End).

%% Skip legacy prefixes, then a REX byte, and classify the opcode.
xa_dwl_eff_pfx(S, I, End) ->
    case (I >= End) of
        true -> [4];
        false ->
            B = al_at(S, I),
            case al_truthy(xa_dwc_legacy_pfx_p(B)) of
                true -> xa_dwl_eff_pfx(S, al_wrap((I + 1)), End);
                false -> case ((B >= 64) andalso (B =< 79)) of
                    true -> xa_dwl_eff_op(S, al_wrap((I + 1)), End, B);
                    false -> xa_dwl_eff_op(S, I, End, 0)
                end
            end
    end.

%% ALU block `00`-`3F`: rows 0-6 write their destination, `cmp` (row 7) writes nothing.
xa_dwl_eff_alu(Op, M, Rex) ->
    Lo = (Op band 7),
    case (Lo >= 6) of
        true -> [4];
        false -> case ((Op band 56) =:= 56) of
            true -> [1, 0];
            false -> case (Lo < 2) of
                true -> xa_dwl_rm_write(M, Rex);
                false -> case (Lo < 4) of
                    true -> [1, xa_dwl_bit(xa_dwl_reg(M, Rex))];
                    false -> [1, 1]
                end
            end
        end
    end.

%% Groups `F6`/`F7` (test, not, neg, mul/imul/div/idiv) and `FE`/`FF` (inc, dec, call, jmp, push) by ModRM reg `g`.
xa_dwl_eff_grp(Op, G, M, Rex) ->
    case (Op < 254) of
        true -> case (G < 2) of
            true -> [1, 0];
            false -> case (G < 4) of
                true -> xa_dwl_rm_write(M, Rex);
                false -> [1, 5]
            end
        end;
        false -> case (G < 2) of
            true -> xa_dwl_rm_write(M, Rex);
            false -> case (G < 4) of
                true -> [3];
                false -> case (G < 6) of
                    true -> [0];
                    false -> case (G =:= 6) of
                        true -> [1, 0];
                        false -> [4]
                    end
                end
            end
        end
    end.

%% One-byte opcodes `40`-`FF`.
xa_dwl_eff_1b(Op, M, Rex) ->
    W = (not ((Rex band 8) =:= 0)),
    Mod3 = ((M bsr 6) =:= 3),
    Reg = xa_dwl_reg(M, Rex),
    case ((Op >= 80) andalso (Op =< 87)) of
        true -> [1, 0];
        false -> case ((Op >= 88) andalso (Op =< 95)) of
            true -> [1, xa_dwl_bit(xa_dwl_opreg(Op, Rex))];
            false -> case ((Op =:= 104) orelse
                (Op =:= 106) orelse
                (Op =:= 132) orelse
                (Op =:= 133) orelse
                (Op =:= 168) orelse
                (Op =:= 169)) of
                true -> [1, 0];
                false -> case ((Op =:= 105) orelse (Op =:= 107) orelse (Op =:= 138) orelse (Op =:= 141)) of
                    true -> [1, xa_dwl_bit(Reg)];
                    false -> case ((Op >= 112) andalso (Op =< 127)) of
                        true -> [1, 0];
                        false -> case ((Op >= 128) andalso (Op =< 131)) of
                            true -> case (((M bsr 3) band 7) =:= 7) of
                                true -> [1, 0];
                                false -> xa_dwl_rm_write(M, Rex)
                            end;
                            false -> case ((Op =:= 134) orelse (Op =:= 135)) of
                                true -> [
                                    1,
                                    (xa_dwl_bit(Reg) bor case al_truthy(Mod3) of
                                        true -> xa_dwl_bit(xa_dwl_rm(M, Rex));
                                        false -> 0
                                    end)
                                ];
                                false -> case (Op =:= 136) of
                                    true -> xa_dwl_rm_write(M, Rex);
                                    false -> case (Op =:= 137) of
                                        true -> case (al_truthy(Mod3) andalso al_truthy(W)) of
                                            true -> [2, xa_dwl_rm(M, Rex), Reg];
                                            false -> xa_dwl_rm_write(M, Rex)
                                        end;
                                        false -> case (Op =:= 139) of
                                            true -> case (al_truthy(Mod3) andalso al_truthy(W)) of
                                                true -> [2, Reg, xa_dwl_rm(M, Rex)];
                                                false -> [1, xa_dwl_bit(Reg)]
                                            end;
                                            false -> case ((Op >= 144) andalso (Op =< 151)) of
                                                true -> R = xa_dwl_opreg(Op, Rex),
                                                case (R =:= 0) of
                                                    true -> [1, 0];
                                                    false -> [1, (1 bor xa_dwl_bit(R))]
                                                end;
                                                false -> case (Op =:= 152) of
                                                    true -> [1, 1];
                                                    false -> case (Op =:= 153) of
                                                        true -> [1, 4];
                                                        false -> case ((Op >= 176) andalso (Op =< 191)) of
                                                            true -> [1, xa_dwl_bit(xa_dwl_opreg(Op, Rex))];
                                                            false -> case ((Op =:= 192) orelse
                                                                (Op =:= 193) orelse
                                                                ((Op >= 208) andalso (Op =< 211)) orelse
                                                                (Op =:= 198) orelse
                                                                (Op =:= 199)) of
                                                                true -> xa_dwl_rm_write(M, Rex);
                                                                false -> case ((Op =:= 194) orelse
                                                                    (Op =:= 195) orelse
                                                                    (Op =:= 204) orelse
                                                                    (Op =:= 205) orelse
                                                                    (Op =:= 233) orelse
                                                                    (Op =:= 235)) of
                                                                    true -> [0];
                                                                    false -> case (Op =:= 201) of
                                                                        true -> [1, 48];
                                                                        false -> case (Op =:= 232) of
                                                                            true -> [3];
                                                                            false -> case ((Op =:= 246) orelse (Op =:= 247) orelse (Op =:= 254) orelse (Op =:= 255)) of
                                                                                true -> xa_dwl_eff_grp(Op, ((M bsr 3) band 7), M, Rex);
                                                                                false -> [4]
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

%% Opcode at `i` (after prefixes and REX `rex`).
xa_dwl_eff_op(S, I, End, Rex) ->
    case (I >= End) of
        true -> [4];
        false ->
            Op = al_at(S, I),
            M = case (al_wrap((I + 1)) < End) of
                true -> al_at(S, al_wrap((I + 1)));
                false -> 0
            end,
            case (Op =:= 15) of
                true -> xa_dwl_eff_0f(S, al_wrap((I + 1)), End, Rex);
                false -> case (Op < 64) of
                    true -> xa_dwl_eff_alu(Op, M, Rex);
                    false -> xa_dwl_eff_1b(Op, M, Rex)
                end
            end
    end.

%% Two-byte opcodes `0F xx`: the general-register forms used by the code generator and the SSE forms whose only
%% destination is a vector register (or memory or flags).
xa_dwl_eff_0f(S, I, End, Rex) ->
    case (I >= End) of
        true -> [4];
        false ->
            Op = al_at(S, I),
            M = case (al_wrap((I + 1)) < End) of
                true -> al_at(S, al_wrap((I + 1)));
                false -> 0
            end,
            Reg = xa_dwl_reg(M, Rex),
            case (Op =:= 5) of
                true -> [1, 2051];
                false -> case (Op =:= 11) of
                    true -> [0];
                    false -> case ((Op =:= 31) orelse (Op =:= 163) orelse ((Op >= 128) andalso (Op =< 143))) of
                        true -> [1, 0];
                        false -> case (Op =:= 49) of
                            true -> [1, 5];
                            false -> case (Op =:= 162) of
                                true -> [1, 15];
                                false -> case (((Op >= 64) andalso (Op =< 79)) orelse
                                    (Op =:= 175) orelse
                                    (Op =:= 182) orelse
                                    (Op =:= 183) orelse
                                    (Op =:= 190) orelse
                                    (Op =:= 191) orelse
                                    (Op =:= 188) orelse
                                    (Op =:= 189) orelse
                                    (Op =:= 184) orelse
                                    (Op =:= 44) orelse
                                    (Op =:= 45) orelse
                                    (Op =:= 80) orelse
                                    (Op =:= 197) orelse
                                    (Op =:= 215)) of
                                    true -> [1, xa_dwl_bit(Reg)];
                                    false -> case (((Op >= 144) andalso (Op =< 159)) orelse
                                        (Op =:= 171) orelse
                                        (Op =:= 179) orelse
                                        (Op =:= 187) orelse
                                        (Op =:= 164) orelse
                                        (Op =:= 165) orelse
                                        (Op =:= 172) orelse
                                        (Op =:= 173) orelse
                                        (Op =:= 126)) of
                                        true -> xa_dwl_rm_write(M, Rex);
                                        false -> case (Op =:= 186) of
                                            true -> case (((M bsr 3) band 7) =:= 4) of
                                                true -> [1, 0];
                                                false -> xa_dwl_rm_write(M, Rex)
                                            end;
                                            false -> case ((Op >= 200) andalso (Op =< 207)) of
                                                true -> [1, xa_dwl_bit(xa_dwl_opreg(Op, Rex))];
                                                false -> case ((Op =:= 16) orelse
                                                    (Op =:= 17) orelse
                                                    (Op =:= 40) orelse
                                                    (Op =:= 41) orelse
                                                    (Op =:= 46) orelse
                                                    (Op =:= 47) orelse
                                                    ((Op >= 81) andalso (Op =< 95)) orelse
                                                    (Op =:= 110) orelse
                                                    (Op =:= 194) orelse
                                                    (Op =:= 198) orelse
                                                    (Op =:= 214) orelse
                                                    (Op =:= 127) orelse
                                                    (Op =:= 111)) of
                                                    true -> [1, 0];
                                                    false -> [4]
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

%% Initial states of `n` parameters: parameter k in the k-th argument register when k < 6.
xa_dwl_init(K, N, Acc) ->
    case (K >= N) of
        true -> lists:reverse(Acc);
        false ->
            R = case (K < 6) of
                true -> al_nth(K, [7, 6, 2, 1, 8, 9]);
                false -> -1
            end,
            xa_dwl_init(
                al_wrap((K + 1)),
                N,
                al_cons(al_vec([
                    case (R < 0) of
                        true -> 0;
                        false -> xa_dwl_bit(R)
                    end,
                    R,
                    0,
                    nil
                ]), Acc)
            )
    end.

%% Lowest register of a non-zero mask.
xa_dwl_low(Mask, R) ->
    case ((Mask band xa_dwl_bit(R)) =:= 0) of
        true -> xa_dwl_low(Mask, al_wrap((R + 1)));
        false -> R
    end.

%% One parameter state after effect `eff` of the instruction `[i, nxt)`. A register that loses the value ends its
%% range at `nxt`, except across a call, where it ends at `i`: a debugger looks a caller frame up at its return
%% address - 1, inside the call, where the caller-saved registers already hold the callee's values. A surviving copy
%% (after a call, a callee-saved one) takes over from the same point.
xa_dwl_step(P, Eff, I, Nxt) ->
    Mask = al_at(P, 0),
    K = al_car(Eff),
    M2 = case (K =:= 1) of
        true -> (Mask band xa_dwl_not(al_car(al_cdr(Eff))));
        false -> case (K =:= 2) of
            true -> case ((Mask band xa_dwl_bit(al_nth(2, Eff))) =:= 0) of
                true -> (Mask band xa_dwl_not(xa_dwl_bit(al_car(al_cdr(Eff)))));
                false -> ((Mask band xa_dwl_not(xa_dwl_bit(al_car(al_cdr(Eff))))) bor xa_dwl_bit(al_car(al_cdr(Eff))))
            end;
            false -> case (K =:= 3) of
                true -> (Mask band xa_dwl_not(xa_dwl_call_mask()));
                false -> case (K =:= 4) of
                    true -> 0;
                    false -> Mask
                end
            end
        end
    end,
    Prim = al_at(P, 1),
    Cut = case (K =:= 3) of
        true -> I;
        false -> Nxt
    end,
    case ((Prim >= 0) andalso (not ((M2 band xa_dwl_bit(Prim)) =:= 0))) of
        true -> al_vec([M2, Prim, al_at(P, 2), al_at(P, 3)]);
        false ->
            al_vec([
                M2,
                case (M2 =:= 0) of
                    true -> -1;
                    false -> xa_dwl_low(M2, 0)
                end,
                Cut,
                case ((Prim >= 0) andalso (al_at(P, 2) < Cut)) of
                    true -> al_cons([al_at(P, 2), Cut, Prim], al_at(P, 3));
                    false -> al_at(P, 3)
                end
            ])
    end.

%% Complement of `x` within the 16 register bits.
xa_dwl_not(X) ->
    ((X bxor 65535) band 65535).

%% States of all parameters after effect `eff` of the instruction `[i, nxt)`.
xa_dwl_step_all(Ps, Eff, I, Nxt, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_dwl_step_all(al_cdr(Ps), Eff, I, Nxt, al_cons(xa_dwl_step(al_car(Ps), Eff, I, Nxt), Acc))
    end.

%% Ranges of all parameters, closing every open range at `e`; each list ascending.
xa_dwl_close(Ps, E, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            Rs = case ((al_at(P, 1) >= 0) andalso (al_at(P, 2) < E)) of
                true -> al_cons([al_at(P, 2), E, al_at(P, 1)], al_at(P, 3));
                false -> al_at(P, 3)
            end,
            xa_dwl_close(al_cdr(Ps), E, al_cons(lists:reverse(Rs), Acc))
    end.

%% True when conditional branch `pk` at `[i, nxt)` targets an out-of-line single-call stub `(call; jmp nxt)`
%% that is the sole internal branch to `nxt` (tcnt[nxt] == 1, tcnt[ctgt] == 1), as emitted by ACR inline polls.
xa_dwl_call_stub_p(S, Off, Fnlen, Nxt, Pk, Tcnt) ->
    case ((xa_dwc_pk_kind(Pk) =:= 10) andalso (maps:get(Nxt, Tcnt, nil) =:= 1)) of
        true ->
            Ctgt = al_wrap((Nxt + xa_dwc_pk_arg(Pk))),
            case ((Ctgt >= 0) andalso (Ctgt < Fnlen) andalso (maps:get(Ctgt, Tcnt, nil) =:= 1)) of
                true ->
                    Pk1 = xa_dwc_decode(S, al_wrap((Off + Ctgt)), al_wrap((Off + Fnlen))),
                    case ((not (Pk1 =:= 0)) andalso (xa_dwc_pk_kind(Pk1) =:= 18)) of
                        true ->
                            C2 = al_wrap((Ctgt + xa_dwc_pk_len(Pk1))),
                            Pk2 = xa_dwc_decode(S, al_wrap((Off + C2)), al_wrap((Off + Fnlen))),
                            ((not (Pk2 =:= 0)) andalso
                                (xa_dwc_pk_kind(Pk2) =:= 9) andalso
                                (al_wrap((al_wrap((C2 + xa_dwc_pk_len(Pk2))) + xa_dwc_pk_arg(Pk2))) =:= Nxt));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Walk the entry region of the function `[off, off+fnlen)` of `s` from offset `i` (`tcnt` = internal target counts).
%% `skip-p` permits stepping into the single-predecessor resume offset of a verified out-of-line call stub.
xa_dwl_walk(S, Off, Fnlen, I, Tcnt, SkipP, Ps) ->
    case ((I >= Fnlen) orelse ((not al_truthy(SkipP)) andalso (I > 0) andalso maps:is_key(I, Tcnt))) of
        true -> xa_dwl_close(Ps, I, nil);
        false ->
            Pk = xa_dwc_decode(S, al_wrap((Off + I)), al_wrap((Off + Fnlen))),
            case (Pk =:= 0) of
                true -> xa_dwl_close(Ps, I, nil);
                false ->
                    Nxt = al_wrap((I + xa_dwc_pk_len(Pk))),
                    StubP = xa_dwl_call_stub_p(S, Off, Fnlen, Nxt, Pk, Tcnt),
                    Eff = case al_truthy(StubP) of
                        true -> [3];
                        false -> xa_dwl_effect(S, al_wrap((Off + I)), al_wrap((Off + Nxt)))
                    end,
                    Ps2 = xa_dwl_step_all(Ps, Eff, I, Nxt, nil),
                    case (al_car(Eff) =:= 0) of
                        true -> xa_dwl_close(Ps2, Nxt, nil);
                        false -> xa_dwl_walk(S, Off, Fnlen, Nxt, Tcnt, StubP, Ps2)
                    end
            end
    end.

%% Count occurrences of each internal branch target offset in `xs`.
xa_dwl_target_counts(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false ->
            K = al_car(Xs),
            C = maps:get(K, M, nil),
            xa_dwl_target_counts(
                al_cdr(Xs),
                al_put(M, K, case (C =:= nil orelse C =:= []) of
                    true -> 1;
                    false -> al_wrap((C + 1))
                end)
            )
    end.

%% Per-parameter ascending `(begin end hardware-register)` ranges (offsets in the function) of `n` parameters of the
%% function `[off, off+fnlen)` of `s`, or nil when its code does not decode.
xa_dwl_fn_locs(S, Off, Fnlen, N) ->
    Dec = xa_dwc_fn_decode(S, Off, al_wrap((Off + Fnlen)), Off, nil, nil),
    case (not al_truthy(al_car(Dec))) of
        true -> nil;
        false ->
            xa_dwl_walk(
                S,
                Off,
                Fnlen,
                0,
                xa_dwl_target_counts(xa_dwc_fn_targets(lists:reverse(al_cdr(Dec)), Fnlen, nil), #{}),
                nil,
                xa_dwl_init(0, N, nil)
            )
    end.

%% DWARF number of x86-64 hardware register `r` (rax 0, rdx 1, rcx 2, rbx 3, rsi 4, rdi 5, rbp 6, rsp 7, r8-r15).
xa_dwl_dwreg(R) ->
    case (R >= 8) of
        true -> R;
        false -> al_nth(R, [0, 2, 1, 3, 7, 6, 4, 5])
    end.

%% Location expression of a value in register `r`: the tagged word, shown untagged (`word >> 3`) when it is a fixnum
%% (low three bits clear), as a computed value.
xa_dwl_expr(R) ->
    xa_dwc_bytes(lists:reverse([al_wrap((112 + xa_dwl_dwreg(R))), 0, 18, 55, 26, 40, 2, 0, 51, 38, 159])).

%% Location-list bytes of ranges `rs` in a function at address `base`, terminated by the end-of-list entry.
xa_dwl_loclist(Rs, Base, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> xa_dw_join(lists:reverse(al_cons(xa_dw_join([xa_dw_u64(0), xa_dw_u64(0)]), Acc)));
        false ->
            R = al_car(Rs),
            E = xa_dwl_expr(al_nth(2, R)),
            xa_dwl_loclist(
                al_cdr(Rs),
                Base,
                al_cons(xa_dw_join(
                    [
                        xa_dw_u64(al_wrap((Base + al_nth(0, R)))),
                        xa_dw_u64(al_wrap((Base + al_nth(1, R)))),
                        xa_dw_u16(al_len(E)),
                        E
                    ]
                ), Acc)
            )
    end.

%% Parameter entries `(name . loclist-offset-or-nil)` of one function, appending its lists to `loc` (reversed byte
%% strings, `pos` bytes so far); returns `(entries pos . loc)`.
xa_dwl_fn_params(Names, Ranges, Base, Pos, Loc, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> [lists:reverse(Acc) | al_cons(Pos, Loc)];
        false ->
            Rs = case (is_list(Ranges) andalso Ranges =/= []) of
                true -> al_car(Ranges);
                false -> nil
            end,
            case (Rs =:= nil orelse Rs =:= []) of
                true ->
                    xa_dwl_fn_params(
                        al_cdr(Names),
                        case (is_list(Ranges) andalso Ranges =/= []) of
                            true -> al_cdr(Ranges);
                            false -> nil
                        end,
                        Base,
                        Pos,
                        Loc,
                        al_cons([al_car(Names)], Acc)
                    );
                false ->
                    Ll = xa_dwl_loclist(Rs, Base, nil),
                    xa_dwl_fn_params(
                        al_cdr(Names),
                        al_cdr(Ranges),
                        Base,
                        al_wrap((Pos + al_len(Ll))),
                        al_cons(Ll, Loc),
                        al_cons(al_cons(al_car(Names), Pos), Acc)
                    )
            end
    end.

%% Parameter information of the user records `fs` over the image `img` (mapped at `vb`), the function table `funs`
%% and the type table `ftypes`: `(start->entries . debug-loc-bytes)`.
xa_dwl_cu_params(Fs, Funs, Ftypes, Img, Vb, M, Pos, Loc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> al_cons(M, xa_dw_join(lists:reverse(Loc)));
        false ->
            F = al_car(Fs),
            Names = case (al_truthy(al_at(F, 3)) andalso
                (al_at(F, 6) =:= 0) andalso
                (not al_truthy(xa_dwl_f64_fn_p(al_at(F, 2), Ftypes)))) of
                true -> xa_dwl_params(xa_sb_get_val(al_at(F, 2), Funs));
                false -> nil
            end,
            case (Names =:= nil orelse Names =:= []) of
                true -> xa_dwl_cu_params(al_cdr(Fs), Funs, Ftypes, Img, Vb, M, Pos, Loc);
                false ->
                    Rngs = xa_dwl_fn_locs(
                        Img,
                        al_wrap((al_at(F, 0) - Vb)),
                        al_wrap((al_at(F, 1) - al_at(F, 0))),
                        al_len(Names)
                    ),
                    R = xa_dwl_fn_params(Names, Rngs, al_at(F, 0), Pos, Loc, nil),
                    xa_dwl_cu_params(
                        al_cdr(Fs),
                        Funs,
                        Ftypes,
                        Img,
                        Vb,
                        al_put(M, al_at(F, 0), al_car(R)),
                        al_car(al_cdr(R)),
                        al_cdr(al_cdr(R))
                    )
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

