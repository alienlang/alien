% [Alien pure view (erlang) | 78 fns, 0 structs | 0 effectful]
% effects: pmap=1
-module(alien_mod).
-export([xa_dwl_param_name/1, xa_dwl_f64_type_p/1, xa_dwl_f64_fn_p/2, xa_dwl_any_f64_p/1, xa_dwl_params/1, xa_dwl_params_loop/2, xa_dwl_call_mask/0, xa_dwl_call_mask_a64/0, xa_dwl_bit/1, xa_dwl_a64_bit/1, xa_dwl_a64_w1/1, xa_dwl_reg/2, xa_dwl_rm/2, xa_dwl_opreg/2, xa_dwl_rm_write/2, xa_dwl_effect/3, xa_dwl_eff_pfx/3, xa_dwl_eff_alu/3, xa_dwl_eff_grp/4, xa_dwl_eff_1b/3, xa_dwl_eff_op/4, xa_dwl_eff_0f/4, xa_dwl_eff_a64_br/1, xa_dwl_eff_a64_imm/1, xa_dwl_eff_a64_reg/1, xa_dwl_eff_a64_ldst/1, xa_dwl_eff_a64_fp/1, xa_dwl_effect_a64/1, xa_dwl_init/4, xa_dwl_low/2, xa_dwl_step/5, xa_dwl_not/2, xa_dwl_step_all/6, xa_dwl_close/3, xa_dwl_call_stub_p/7, xa_dwl_a64_far_trap_p/7, xa_dwl_walk/8, xa_dwl_target_counts/2, xa_dwl_fn_locs/5, xa_dwl_dwreg/2, xa_dwl_ptr_type_p/1, xa_dwl_expr/2, xa_dwl_expr_ptr/2, xa_dwl_loclist/5, xa_dwl_fn_params/7, xa_dwl_cu_params/9, xa_dwl_local_expr/3, xa_dwl_s8/1, xa_dwl_s32/2, xa_dwl_x64_pfx/4, xa_dwl_x64_fp_store_p/5, xa_dwl_x64_rbp_hit_p/8, xa_dwl_a64_fp_store_p/5, xa_dwl_a64_track_x1617/4, xa_dwl_fp_write_mask_x64/3, xa_dwl_fp_write_mask_a64/1, xa_dwl_prev_map/6, xa_dwl_inst_writes_loc_p/5, xa_dwl_jt_addrs/5, xa_dwl_add_jt_targets/4, xa_dwl_nofall_set/5, xa_dwl_frame_teardown_p/2, xa_dwl_local_end_off/10, xa_dwl_a64_prev_x1617/6, xa_dwl_mem_written_p/11, xa_dwl_find_fn_entry/2, xa_dwl_one_loclist/5, xa_dwl_try_one_var/10, xa_dwl_collect_raw_vars/11, xa_dwl_clip_outer/5, xa_dwl_resolve_shadows/3, xa_dwl_emit_var_locs/6, xa_dwl_fn_vars/13, xa_dwl_param_loc_rels/5, xa_dwl_param_type_key/1, xa_dwl_fn_ptypes/2, xa_dwl_fn_params_rel/10, xa_dwl_cu_all/15]).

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

%% True when a type-table parameter type is an FP/SIMD type (passed in xmm/v0..v7 rather than GPRs; aliases are
%% already resolved there; a refinement keeps the base type at its head).
xa_dwl_f64_type_p(Ty) ->
    case is_list(Ty) of
        true -> ((Ty =:= "f64") orelse
            (Ty =:= "f32") orelse
            (Ty =:= "f64x2") orelse
            (Ty =:= "f32x4") orelse
            (Ty =:= "i64x2") orelse
            (Ty =:= "i32x4") orelse
            (Ty =:= "i16x8") orelse
            (Ty =:= "i8x16"));
        false -> case is_atom(Ty) of
            true -> xa_dwl_f64_type_p(al_str(Ty));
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

%% Mask of the x86-64 registers a call may change: rax, rcx, rdx, rsi, rdi and r8-r11 (rbx, r14 and r15 are
%% preserved, r12, r13, rbp and rsp pinned).
xa_dwl_call_mask() ->
    4039.

%% Mask of the AArch64 registers a call may change: x0..x18, x26, x27 and x30 (x19..x25, x28 and x29 survive calls).
xa_dwl_call_mask_a64() ->
    1275592703.

%% Bit of hardware register `r`.
xa_dwl_bit(R) ->
    al_wrap((1 bsl (R band 63))).

%% Bit of AArch64 GPR `r` (0 for xzr/sp = 31).
xa_dwl_a64_bit(R) ->
    case ((R < 0) orelse (R >= 31)) of
        true -> 0;
        false -> al_wrap((1 bsl (R band 63)))
    end.

%% Write-mask effect for a single AArch64 destination GPR `r` (xzr/sp writes no tracked register).
xa_dwl_a64_w1(R) ->
    [1, xa_dwl_a64_bit(R)].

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

%% AArch64 branch, exception and system register effects.
xa_dwl_eff_a64_br(W) ->
    case ((W band 4227858432) =:= 335544320) of
        true -> [0];
        false -> case ((W band 4227858432) =:= 2483027968) of
            true -> [3];
            false -> case (((W band 4278190096) =:= 1409286144) orelse
                ((W band 2113929216) =:= 872415232) orelse
                ((W band 2113929216) =:= 905969664)) of
                true -> [1, 0];
                false -> case ((W band 4294966303) =:= 3592355840) of
                    true -> [0];
                    false -> case ((W band 4294966303) =:= 3594452992) of
                        true -> [3];
                        false -> case ((W band 4294966303) =:= 3596550144) of
                            true -> [0];
                            false -> case (((W band 4292870175) =:= 3558866944) orelse ((W bsr 16) =:= 0)) of
                                true -> [0];
                                false -> case ((((W band 4294967071) =:= 3573751839) andalso (W =< 3573751999)) orelse
                                    ((W band 4294967103) =:= 3573752863) orelse
                                    (W =:= 3573752479) orelse
                                    ((W band 4294963231) =:= 3573755935)) of
                                    true -> [1, 0];
                                    false -> case ((W band 4293918720) =:= 3576692736) of
                                        true -> xa_dwl_a64_w1((W band 31));
                                        false -> [4]
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% AArch64 data-processing immediate register effects.
xa_dwl_eff_a64_imm(W) ->
    Rd = (W band 31),
    Rn = ((W bsr 5) band 31),
    case (((W band 4294966272) =:= 2432696320) andalso (Rd < 31) andalso (Rn < 31)) of
        true -> [2, Rd, Rn];
        false -> case (((W band 520093696) =:= 268435456) orelse
            ((W band 520093696) =:= 285212672) orelse
            ((W band 528482304) =:= 301989888) orelse
            ((W band 528482304) =:= 310378496) orelse
            ((W band 528482304) =:= 318767104) orelse
            ((W band 528482304) =:= 327155712)) of
            true -> xa_dwl_a64_w1(Rd);
            false -> [4]
        end
    end.

%% AArch64 data-processing register effects (GPR instructions).
xa_dwl_eff_a64_reg(W) ->
    Rd = (W band 31),
    Rm = ((W bsr 16) band 31),
    case ((W band 4292935648) =:= 2852127712) of
        true -> case ((Rd < 31) andalso (Rm < 31)) of
            true -> [2, Rd, Rm];
            false -> xa_dwl_a64_w1(Rd)
        end;
        false -> case ((W band 534773760) =:= 440401920) of
            true -> [1, 0];
            false -> xa_dwl_a64_w1(Rd)
        end
    end.

%% AArch64 load/store register effects (pairs, single-reg unscaled/scaled/reg-offset, literals).
xa_dwl_eff_a64_ldst(W) ->
    Rt = (W band 31),
    Rn = ((W bsr 5) band 31),
    Rt2 = ((W bsr 10) band 31),
    V = (not ((W band 67108864) =:= 0)),
    case ((W band 973078528) =:= 671088640) of
        true -> Load = (not ((W band 4194304) =:= 0)),
        Idx = ((W bsr 23) band 3),
        Wb = ((Idx =:= 1) orelse (Idx =:= 3)),
        M0 = case (al_truthy(Load) andalso (not al_truthy(V))) of
            true -> (xa_dwl_a64_bit(Rt) bor xa_dwl_a64_bit(Rt2));
            false -> 0
        end,
        [
            1,
            case al_truthy(Wb) of
                true -> (M0 bor xa_dwl_a64_bit(Rn));
                false -> M0
            end
        ];
        false -> case (((W band 991952896) =:= 941621248) andalso (not ((W band 3072) =:= 2048))) of
            true -> [4];
            false -> case (((W band 989855744) =:= 939524096) orelse ((W band 989855744) =:= 956301312)) of
                true -> Opc = ((W bsr 22) band 3),
                Wb_1 = ((W band 18875392) =:= 1024),
                M0_1 = case ((not al_truthy(V)) andalso (not (Opc =:= 0))) of
                    true -> xa_dwl_a64_bit(Rt);
                    false -> 0
                end,
                [
                    1,
                    case al_truthy(Wb_1) of
                        true -> (M0_1 bor xa_dwl_a64_bit(Rn));
                        false -> M0_1
                    end
                ];
                false -> case ((W band 989855744) =:= 402653184) of
                    true -> case al_truthy(V) of
                        true -> [1, 0];
                        false -> xa_dwl_a64_w1(Rt)
                    end;
                    false -> [4]
                end
            end
        end
    end.

%% AArch64 scalar FP and Advanced SIMD register effects (vector-only ops write no GPR; FP/SIMD-to-GPR writes Rd).
xa_dwl_eff_a64_fp(W) ->
    case (((W band 1595935744) =:= 505415680) orelse
        ((W band 1595964416) =:= 505430016) orelse
        ((W band 1593835520) =:= 520093696) orelse
        ((W band 1595935744) =:= 505416704) orelse
        ((W band 1595939840) =:= 505417728) orelse
        ((W band 1595948032) =:= 505421824)) of
        true -> [1, 0];
        false -> case ((W band 520093696) =:= 234881024) of
            true -> case (((W band 3219192832) =:= 234892288) orelse ((W band 3219192832) =:= 234896384)) of
                true -> xa_dwl_a64_w1((W band 31));
                false -> [1, 0]
            end;
            false -> xa_dwl_a64_w1((W band 31))
        end
    end.

%% General-register effect of one 32-bit AArch64 instruction word `w`.
xa_dwl_effect_a64(W) ->
    Op0 = ((W bsr 25) band 15),
    case ((Op0 band 14) =:= 10) of
        true -> xa_dwl_eff_a64_br(W);
        false -> case ((Op0 band 14) =:= 8) of
            true -> xa_dwl_eff_a64_imm(W);
            false -> case ((Op0 band 5) =:= 4) of
                true -> xa_dwl_eff_a64_ldst(W);
                false -> case ((Op0 band 7) =:= 5) of
                    true -> xa_dwl_eff_a64_reg(W);
                    false -> case ((Op0 band 7) =:= 7) of
                        true -> xa_dwl_eff_a64_fp(W);
                        false -> case ((W bsr 16) =:= 0) of
                            true -> [0];
                            false -> [4]
                        end
                    end
                end
            end
        end
    end.

%% Initial states of `n` parameters: parameter k in the k-th ABI argument register (k < 6 on x86-64, k < 8 on AArch64).
xa_dwl_init(K, N, Acc, A64) ->
    case (K >= N) of
        true -> lists:reverse(Acc);
        false ->
            R = case al_truthy(A64) of
                true -> case (K < 8) of
                    true -> K;
                    false -> -1
                end;
                false -> case (K < 6) of
                    true -> al_nth(K, [7, 6, 2, 1, 8, 9]);
                    false -> -1
                end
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
                ]), Acc),
                A64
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
xa_dwl_step(P, Eff, I, Nxt, A64) ->
    Mask = al_at(P, 0),
    K = al_car(Eff),
    M2 = case (K =:= 1) of
        true -> (Mask band xa_dwl_not(al_car(al_cdr(Eff)), A64));
        false -> case (K =:= 2) of
            true -> case ((Mask band xa_dwl_bit(al_nth(2, Eff))) =:= 0) of
                true -> (Mask band xa_dwl_not(xa_dwl_bit(al_car(al_cdr(Eff))), A64));
                false -> ((Mask band xa_dwl_not(xa_dwl_bit(al_car(al_cdr(Eff))), A64)) bor xa_dwl_bit(al_car(al_cdr(Eff))))
            end;
            false -> case (K =:= 3) of
                true -> (Mask band xa_dwl_not(
    case al_truthy(A64) of
        true -> xa_dwl_call_mask_a64();
        false -> xa_dwl_call_mask()
    end,
    A64
));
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

%% Complement of `x` within the target's general-purpose register bits (16 on x86-64, 31 on AArch64).
xa_dwl_not(X, A64) ->
    All = case al_truthy(A64) of
        true -> 2147483647;
        false -> 65535
    end,
    ((X bxor All) band All).

%% States of all parameters after effect `eff` of the instruction `[i, nxt)`.
xa_dwl_step_all(Ps, Eff, I, Nxt, Acc, A64) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_dwl_step_all(
                al_cdr(Ps),
                Eff,
                I,
                Nxt,
                al_cons(xa_dwl_step(al_car(Ps), Eff, I, Nxt, A64), Acc),
                A64
            )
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
xa_dwl_call_stub_p(S, Off, Fnlen, Nxt, Pk, Tcnt, A64) ->
    case ((xa_dwc_pk_kind(Pk) =:= 10) andalso (maps:get(Nxt, Tcnt, nil) =:= 1)) of
        true ->
            Ctgt = al_wrap((Nxt + xa_dwc_pk_arg(Pk))),
            case ((Ctgt >= 0) andalso (Ctgt < Fnlen) andalso (maps:get(Ctgt, Tcnt, nil) =:= 1)) of
                true ->
                    Pk1 = case al_truthy(A64) of
                        true -> xa_dwa_decode(S, al_wrap((Off + Ctgt)), al_wrap((Off + Fnlen)));
                        false -> xa_dwc_decode(S, al_wrap((Off + Ctgt)), al_wrap((Off + Fnlen)))
                    end,
                    case ((not (Pk1 =:= 0)) andalso (xa_dwc_pk_kind(Pk1) =:= 18)) of
                        true ->
                            C2 = al_wrap((Ctgt + xa_dwc_pk_len(Pk1))),
                            Pk2 = case al_truthy(A64) of
                                true -> xa_dwa_decode(S, al_wrap((Off + C2)), al_wrap((Off + Fnlen)));
                                false -> xa_dwc_decode(S, al_wrap((Off + C2)), al_wrap((Off + Fnlen)))
                            end,
                            ((not (Pk2 =:= 0)) andalso
                                (xa_dwc_pk_kind(Pk2) =:= 9) andalso
                                (al_wrap((al_wrap((C2 + xa_dwc_pk_len(Pk2))) + xa_dwc_pk_arg(Pk2))) =:= Nxt));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when an AArch64 conditional branch `pk` at `[i, nxt)` is a widened external branch `(b.cond i+8; b external)`
%% whose resume offset `i+8` has no other internal predecessor (`tcnt[i+8] == 1`), as emitted by the stack guard.
xa_dwl_a64_far_trap_p(S, Off, Fnlen, Nxt, Pk, Tcnt, A64) ->
    case (al_truthy(A64) andalso
        (xa_dwc_pk_kind(Pk) =:= 10) andalso
        (xa_dwc_pk_arg(Pk) =:= 4) andalso
        (al_wrap((Nxt + 4)) < Fnlen) andalso
        (maps:get(al_wrap((Nxt + 4)), Tcnt, nil) =:= 1)) of
        true ->
            Pk1 = xa_dwa_decode(S, al_wrap((Off + Nxt)), al_wrap((Off + Fnlen))),
            case (not (Pk1 =:= 0)) of
                true ->
                    case (xa_dwc_pk_kind(Pk1) =:= 12) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (xa_dwc_pk_kind(Pk1) =:= 9) of
                                true ->
                                    begin
                                        Tg = al_wrap((al_wrap((Nxt + 4)) + xa_dwc_pk_arg(Pk1))),
                                        ((Tg < 0) orelse (Tg >= Fnlen))
                                    end;
                                false -> nil
                            end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Walk the entry region of the function `[off, off+fnlen)` of `s` from offset `i` (`tcnt` = internal target counts).
%% `skip-p` permits stepping into the single-predecessor resume offset of a verified out-of-line call stub or AArch64
%% widened external trap branch.
xa_dwl_walk(S, Off, Fnlen, I, Tcnt, SkipP, Ps, A64) ->
    case ((I >= Fnlen) orelse ((not al_truthy(SkipP)) andalso (I > 0) andalso maps:is_key(I, Tcnt))) of
        true -> xa_dwl_close(Ps, I, nil);
        false ->
            Pk = case al_truthy(A64) of
                true -> xa_dwa_decode(S, al_wrap((Off + I)), al_wrap((Off + Fnlen)));
                false -> xa_dwc_decode(S, al_wrap((Off + I)), al_wrap((Off + Fnlen)))
            end,
            case (Pk =:= 0) of
                true -> xa_dwl_close(Ps, I, nil);
                false ->
                    Nxt = al_wrap((I + xa_dwc_pk_len(Pk))),
                    FarP = xa_dwl_a64_far_trap_p(S, Off, Fnlen, Nxt, Pk, Tcnt, A64),
                    case al_truthy(FarP) of
                        true -> xa_dwl_walk(S, Off, Fnlen, al_wrap((Nxt + 4)), Tcnt, true, Ps, A64);
                        false ->
                            StubP = xa_dwl_call_stub_p(S, Off, Fnlen, Nxt, Pk, Tcnt, A64),
                            Eff = case al_truthy(StubP) of
                                true -> [3];
                                false -> case al_truthy(A64) of
                                    true -> xa_dwl_effect_a64(xa_dwa_word(S, al_wrap((Off + I))));
                                    false -> xa_dwl_effect(S, al_wrap((Off + I)), al_wrap((Off + Nxt)))
                                end
                            end,
                            Ps2 = xa_dwl_step_all(Ps, Eff, I, Nxt, nil, A64),
                            case (al_car(Eff) =:= 0) of
                                true -> xa_dwl_close(Ps2, Nxt, nil);
                                false -> xa_dwl_walk(S, Off, Fnlen, Nxt, Tcnt, StubP, Ps2, A64)
                            end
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
xa_dwl_fn_locs(S, Off, Fnlen, N, A64) ->
    Dec = xa_dwc_fn_decode(S, Off, al_wrap((Off + Fnlen)), Off, nil, A64),
    case (not al_truthy(al_car(Dec))) of
        true -> nil;
        false ->
            xa_dwl_walk(
                S,
                Off,
                Fnlen,
                0,
                xa_dwl_target_counts(xa_dwc_fn_targets(lists:reverse(al_cdr(Dec)), Fnlen, nil, A64), #{}),
                nil,
                xa_dwl_init(0, N, nil, A64),
                A64
            )
    end.

%% DWARF register number of hardware register `r`: on AArch64 x0..x30 map directly to 0..30; on x86-64
%% rax 0, rdx 1, rcx 2, rbx 3, rsi 4, rdi 5, rbp 6, rsp 7, r8-r15.
xa_dwl_dwreg(R, A64) ->
    case al_truthy(A64) of
        true -> R;
        false -> case (R >= 8) of
            true -> R;
            false -> al_nth(R, [0, 2, 1, 3, 7, 6, 4, 5])
        end
    end.

%% True when DWARF type key `ty` names a tagged heap struct/ADT pointer (`struct:*` or `data:*`).
xa_dwl_ptr_type_p(Ty) ->
    case is_list(Ty) of
        true ->
            case xa_dw_prefix_p(Ty, "struct:") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_dw_prefix_p(Ty, "data:")
            end;
        false -> nil
    end.

%% Location expression of a value in register `r`: the tagged word, shown untagged (`word >> 3`) when it is a fixnum
%% (low three bits clear), as a computed value.
xa_dwl_expr(R, A64) ->
    xa_dwc_bytes(lists:reverse([al_wrap((112 + xa_dwl_dwreg(R, A64))), 0, 18, 55, 26, 40, 2, 0, 51, 38, 159])).

%% Location expression of a tagged heap pointer in register `r`: clears the 3-bit low heap tag (`word & ~7`)
%% before `DW_OP_stack_value` so `DW_TAG_pointer_type` dereferences (`p *p`) read the real heap object.
xa_dwl_expr_ptr(R, A64) ->
    xa_dwc_bytes(lists:reverse([al_wrap((112 + xa_dwl_dwreg(R, A64))), 0, 55, 32, 26, 159])).

%% Location-list bytes of ranges `rs` in a function at address `base`, terminated by the end-of-list entry.
xa_dwl_loclist(Rs, Base, Acc, A64, PtrP) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> xa_dw_join(lists:reverse(al_cons(xa_dw_join([xa_dw_u64(0), xa_dw_u64(0)]), Acc)));
        false ->
            R = al_car(Rs),
            E = case al_truthy(PtrP) of
                true -> xa_dwl_expr_ptr(al_nth(2, R), A64);
                false -> xa_dwl_expr(al_nth(2, R), A64)
            end,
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
                ), Acc),
                A64,
                PtrP
            )
    end.

%% Parameter entries `(name . loclist-offset-or-nil)` of one function, appending its lists to `loc` (reversed byte
%% strings, `pos` bytes so far); returns `(entries pos . loc)`.
xa_dwl_fn_params(Names, Ranges, Base, Pos, Loc, Acc, A64) ->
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
                        al_cons([al_car(Names)], Acc),
                        A64
                    );
                false ->
                    Ll = xa_dwl_loclist(Rs, Base, nil, A64, nil),
                    xa_dwl_fn_params(
                        al_cdr(Names),
                        al_cdr(Ranges),
                        Base,
                        al_wrap((Pos + al_len(Ll))),
                        al_cons(Ll, Loc),
                        al_cons(al_cons(al_car(Names), Pos), Acc),
                        A64
                    )
            end
    end.

%% Parameter information of the user records `fs` over the image `img` (mapped at `vb`), the function table `funs`
%% and the type table `ftypes`: `(start->entries . debug-loc-bytes)`.
xa_dwl_cu_params(Fs, Funs, Ftypes, Img, Vb, M, Pos, Loc, A64) ->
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
                true -> xa_dwl_cu_params(al_cdr(Fs), Funs, Ftypes, Img, Vb, M, Pos, Loc, A64);
                false ->
                    Rngs = xa_dwl_fn_locs(
                        Img,
                        al_wrap((al_at(F, 0) - Vb)),
                        al_wrap((al_at(F, 1) - al_at(F, 0))),
                        al_len(Names),
                        A64
                    ),
                    R = xa_dwl_fn_params(Names, Rngs, al_at(F, 0), Pos, Loc, nil, A64),
                    xa_dwl_cu_params(
                        al_cdr(Fs),
                        Funs,
                        Ftypes,
                        Img,
                        Vb,
                        al_put(M, al_at(F, 0), al_car(R)),
                        al_car(al_cdr(R)),
                        al_cdr(al_cdr(R)),
                        A64
                    )
            end
    end.

%% DWARF 4 location expression bytes for local variable type `vty` (`"val"`, `"i64"`, `"f64"`, `"b1"`, or
%% `"struct:*"`/`"data:*"`) at resolved location `xloc` (`(gpr . r)`, `(xmm . r)`, `(fpr . r)`, or `(mem . fp-off)`).
xa_dwl_local_expr(Vty, Xloc, A64) ->
    Tag = al_car(Xloc),
    Val = al_cdr(Xloc),
    PtrP = xa_dwl_ptr_type_p(Vty),
    case (Tag =:= gpr) of
        true -> case al_truthy(PtrP) of
            true -> xa_dwl_expr_ptr(Val, A64);
            false -> case (Vty =:= "val") of
                true -> xa_dwl_expr(Val, A64);
                false -> xa_dw_u8(al_wrap((80 + xa_dwl_dwreg(Val, A64))))
            end
        end;
        false -> case ((Tag =:= xmm) orelse (Tag =:= fpr)) of
            true -> Dwr = case al_truthy(A64) of
                true -> al_wrap((64 + Val));
                false -> al_wrap((17 + Val))
            end,
            case (Dwr < 32) of
                true -> xa_dw_u8(al_wrap((80 + Dwr)));
                false -> (xa_dw_u8(144) ++ xa_dw_uleb(Dwr))
            end;
            false -> case (Tag =:= mem) of
                true -> Fb = (xa_dw_u8(145) ++ xa_dw_sleb(al_wrap((Val - 16)))),
                case al_truthy(PtrP) of
                    true -> (Fb ++ xa_dwc_bytes(lists:reverse([6, 55, 32, 26, 159])));
                    false -> case (Vty =:= "val") of
                        true -> (Fb ++ xa_dwc_bytes(lists:reverse([6, 18, 55, 26, 40, 2, 0, 51, 38, 159])));
                        false -> Fb
                    end
                end;
                false -> ""
            end
        end
    end.

%% Sign-extend an 8-bit unsigned byte `b`.
xa_dwl_s8(B) ->
    case (B >= 128) of
        true -> al_wrap((B - 256));
        false -> B
    end.

%% Read a signed 32-bit little-endian integer at byte offset `i` of `s`.
xa_dwl_s32(S, I) ->
    U = (al_at(S, I) bor (al_wrap((al_at(S, al_wrap((I + 1))) bsl 8)) bor (al_wrap((al_at(S, al_wrap((I + 2))) bsl 16)) bor al_wrap((al_at(S, al_wrap((I + 3))) bsl 24))))),
    case (U >= 2147483648) of
        true -> al_wrap((U - 4294967296));
        false -> U
    end.

%% Skip x86-64 legacy prefixes and optional REX byte: returns `#(op-idx rex has-f2f3)`.
xa_dwl_x64_pfx(S, I, End, F2f3) ->
    case (I >= End) of
        true -> al_vec([I, 0, F2f3]);
        false ->
            B = al_at(S, I),
            case al_truthy(xa_dwc_legacy_pfx_p(B)) of
                true -> xa_dwl_x64_pfx(
                    S,
                    al_wrap((I + 1)),
                    End,
                    case F2f3 of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            ((B =:= 242) orelse (B =:= 243))
                    end
                );
                false -> case ((B >= 64) andalso (B =< 79)) of
                    true -> al_vec([al_wrap((I + 1)), B, F2f3]);
                    false -> al_vec([I, 0, F2f3])
                end
            end
    end.

%% True when x86-64 instruction `[i, end)` of `s` may store to frame slot `[rbp + val, rbp + val + 8)`.
%% When `def-p` is nil (clobber check), unknown/VEX/indexed stores fail closed as t; when `def-p` is t
%% (defining-store check), only proven overlapping stores to `[rbp + disp]` return t.
xa_dwl_x64_fp_store_p(S, I, End, Val, DefP) ->
    Pf = xa_dwl_x64_pfx(S, I, End, nil),
    Oi = al_at(Pf, 0),
    Rex = al_at(Pf, 1),
    F2f3 = al_at(Pf, 2),
    case (Oi >= End) of
        true -> nil;
        false ->
            Op = al_at(S, Oi),
            case ((Op =:= 196) orelse (Op =:= 197)) of
                true -> (not al_truthy(DefP));
                false -> case (Op =:= 15) of
                    true -> case (al_wrap((Oi + 2)) >= End) of
                        true -> nil;
                        false ->
                            Op2 = al_at(S, al_wrap((Oi + 1))),
                            Mi = al_wrap((Oi + 2)),
                            M = al_at(S, Mi),
                            case ((Op2 =:= 56) orelse (Op2 =:= 58)) of
                                true -> (not al_truthy(DefP));
                                false ->
                                    IsW = ((Op2 =:= 17) orelse
                                        (Op2 =:= 19) orelse
                                        (Op2 =:= 23) orelse
                                        (Op2 =:= 41) orelse
                                        (Op2 =:= 43) orelse
                                        (Op2 =:= 126) orelse
                                        (Op2 =:= 127) orelse
                                        (Op2 =:= 214) orelse
                                        (Op2 =:= 231) orelse
                                        (Op2 =:= 171) orelse
                                        (Op2 =:= 179) orelse
                                        (Op2 =:= 187) orelse
                                        (Op2 =:= 186) orelse
                                        (Op2 =:= 164) orelse
                                        (Op2 =:= 165) orelse
                                        (Op2 =:= 172) orelse
                                        (Op2 =:= 173) orelse
                                        (Op2 =:= 176) orelse
                                        (Op2 =:= 177) orelse
                                        (Op2 =:= 192) orelse
                                        (Op2 =:= 193) orelse
                                        (Op2 =:= 199) orelse
                                        ((Op2 >= 144) andalso (Op2 =< 159))),
                                    Sz = case ((Op2 =:= 41) orelse
                                        (Op2 =:= 43) orelse
                                        (Op2 =:= 127) orelse
                                        (Op2 =:= 231) orelse
                                        ((Op2 =:= 17) andalso (not al_truthy(F2f3)))) of
                                        true -> 16;
                                        false -> 8
                                    end,
                                    case al_truthy(IsW) of
                                        true -> xa_dwl_x64_rbp_hit_p(S, Mi, End, M, Rex, Val, Sz, DefP);
                                        false -> nil
                                    end
                            end
                    end;
                    false -> case (al_wrap((Oi + 1)) >= End) of
                        true -> nil;
                        false ->
                            Mi_1 = al_wrap((Oi + 1)),
                            M_1 = al_at(S, Mi_1),
                            G = ((M_1 bsr 3) band 7),
                            IsW_1 = (((Op < 56) andalso ((Op band 7) < 2)) orelse
                                ((Op >= 128) andalso (Op =< 131) andalso (not (G =:= 7))) orelse
                                (Op =:= 134) orelse
                                (Op =:= 135) orelse
                                (Op =:= 136) orelse
                                (Op =:= 137) orelse
                                ((Op =:= 143) andalso (G =:= 0)) orelse
                                (Op =:= 192) orelse
                                (Op =:= 193) orelse
                                (Op =:= 198) orelse
                                (Op =:= 199) orelse
                                ((Op >= 208) andalso (Op =< 211)) orelse
                                (((Op =:= 246) orelse (Op =:= 247)) andalso ((G =:= 2) orelse (G =:= 3))) orelse
                                (((Op =:= 254) orelse (Op =:= 255)) andalso (G < 2))),
                            case al_truthy(IsW_1) of
                                true -> xa_dwl_x64_rbp_hit_p(S, Mi_1, End, M_1, Rex, Val, 8, DefP);
                                false -> nil
                            end
                    end
                end
            end
    end.

%% True when ModRM `m` at `mi` targets `[rbp + disp]` overlapping `[rbp + val, rbp + val + 8)` with store width `sz`.
xa_dwl_x64_rbp_hit_p(S, Mi, End, M, Rex, Val, Sz, DefP) ->
    Md = (M bsr 6),
    Rm = (M band 7),
    case (not ((Rex band 1) =:= 0)) of
        true -> nil;
        false -> case (Rm =:= 5) of
            true -> case ((Md =:= 1) andalso (al_wrap((Mi + 1)) < End)) of
                true -> D = xa_dwl_s8(al_at(S, al_wrap((Mi + 1)))),
                ((D < al_wrap((Val + 8))) andalso (al_wrap((D + Sz)) > Val));
                false -> case ((Md =:= 2) andalso (al_wrap((Mi + 4)) < End)) of
                    true -> D_1 = xa_dwl_s32(S, al_wrap((Mi + 1))),
                    ((D_1 < al_wrap((Val + 8))) andalso (al_wrap((D_1 + Sz)) > Val));
                    false -> nil
                end
            end;
            false -> case ((Rm =:= 4) andalso ((Md =:= 1) orelse (Md =:= 2)) andalso (al_wrap((Mi + 1)) < End)) of
                true -> Sib = al_at(S, al_wrap((Mi + 1))),
                case (not ((Sib band 7) =:= 5)) of
                    true -> nil;
                    false -> case (not (((Rex band 2) =:= 0) andalso (((Sib bsr 3) band 7) =:= 4))) of
                        true -> (not al_truthy(DefP));
                        false -> case ((Md =:= 1) andalso (al_wrap((Mi + 2)) < End)) of
                            true -> D_2 = xa_dwl_s8(al_at(S, al_wrap((Mi + 2)))),
                            ((D_2 < al_wrap((Val + 8))) andalso (al_wrap((D_2 + Sz)) > Val));
                            false -> case ((Md =:= 2) andalso (al_wrap((Mi + 5)) < End)) of
                                true -> D_3 = xa_dwl_s32(S, al_wrap((Mi + 2))),
                                ((D_3 < al_wrap((Val + 8))) andalso (al_wrap((D_3 + Sz)) > Val));
                                false -> nil
                            end
                        end
                    end
                end;
                false -> nil
            end
        end
    end.

%% True when 32-bit AArch64 instruction `w` may store to frame slot `[x29 + val, x29 + val + 8)`.
%% Tracks `x16`/`x17` relative to `x29` via `x16o`/`x17o`; fails closed as `(not def-p)` on untracked base or writeback.
xa_dwl_a64_fp_store_p(W, Val, X16o, X17o, DefP) ->
    Op0 = ((W bsr 25) band 15),
    case (not ((Op0 band 5) =:= 4)) of
        true -> nil;
        false ->
            Rn = ((W bsr 5) band 31),
            V = (not ((W band 67108864) =:= 0)),
            HasB = ((Rn =:= 29) orelse (Rn =:= 16) orelse (Rn =:= 17)),
            Boff = case (Rn =:= 29) of
                true -> 0;
                false -> case (Rn =:= 16) of
                    true -> X16o;
                    false -> case (Rn =:= 17) of
                        true -> X17o;
                        false -> nil
                    end
                end
            end,
            case (not al_truthy(HasB)) of
                true -> nil;
                false -> case ((W band 973078528) =:= 671088640) of
                    true -> case (not ((W band 4194304) =:= 0)) of
                        true -> nil;
                        false -> case (Boff =:= nil orelse Boff =:= []) of
                            true -> (not al_truthy(DefP));
                            false -> Imm7 = ((W bsr 15) band 127),
                            Si7 = case (Imm7 >= 64) of
                                true -> al_wrap((Imm7 - 128));
                                false -> Imm7
                            end,
                            Opc = ((W bsr 30) band 3),
                            Sc = case al_truthy(V) of
                                true -> al_wrap((4 bsl (Opc band 63)));
                                false -> case (Opc =:= 2) of
                                    true -> 8;
                                    false -> 4
                                end
                            end,
                            D = al_wrap((Boff + al_wrap((Si7 * Sc)))),
                            ((D < al_wrap((Val + 8))) andalso (al_wrap((D + al_wrap((2 * Sc)))) > Val))
                        end
                    end;
                    false -> case ((W band 989855744) =:= 939524096) of
                        true -> Opc_1 = ((W bsr 22) band 3),
                        case (not ((Opc_1 =:= 0) orelse (al_truthy(V) andalso (Opc_1 =:= 2)))) of
                            true -> nil;
                            false -> case ((Boff =:= nil orelse Boff =:= []) orelse (not ((W band 3072) =:= 0))) of
                                true -> (not al_truthy(DefP));
                                false -> Imm9 = ((W bsr 12) band 511),
                                D_1 = al_wrap((Boff + case (Imm9 >= 256) of
    true -> al_wrap((Imm9 - 512));
    false -> Imm9
end)),
                                Sz = case (al_truthy(V) andalso (Opc_1 =:= 2)) of
                                    true -> 16;
                                    false -> al_wrap((1 bsl (((W bsr 30) band 3) band 63)))
                                end,
                                ((D_1 < al_wrap((Val + 8))) andalso (al_wrap((D_1 + Sz)) > Val))
                            end
                        end;
                        false -> case ((W band 989855744) =:= 956301312) of
                            true -> Opc_2 = ((W bsr 22) band 3),
                            case (not ((Opc_2 =:= 0) orelse (al_truthy(V) andalso (Opc_2 =:= 2)))) of
                                true -> nil;
                                false -> case (Boff =:= nil orelse Boff =:= []) of
                                    true -> (not al_truthy(DefP));
                                    false -> Imm12 = ((W bsr 10) band 4095),
                                    Sz_1 = case (al_truthy(V) andalso (Opc_2 =:= 2)) of
                                        true -> 16;
                                        false -> al_wrap((1 bsl (((W bsr 30) band 3) band 63)))
                                    end,
                                    D_2 = al_wrap((Boff + al_wrap((Imm12 * Sz_1)))),
                                    ((D_2 < al_wrap((Val + 8))) andalso (al_wrap((D_2 + Sz_1)) > Val))
                                end
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Update tracked `(x16-off . x17-off)` offsets relative to `x29` after 32-bit AArch64 instruction `w` with `eff`.
xa_dwl_a64_track_x1617(W, Eff, X16o, X17o) ->
    K = al_car(Eff),
    Wm = case (K =:= 1) of
        true -> al_car(al_cdr(Eff));
        false -> case (K =:= 2) of
            true -> xa_dwl_a64_bit(al_car(al_cdr(Eff)));
            false -> -1
        end
    end,
    N16 = case ((Wm < 0) orelse (not ((Wm band 65536) =:= 0))) of
        true -> nil;
        false -> X16o
    end,
    N17 = case ((Wm < 0) orelse (not ((Wm band 131072) =:= 0))) of
        true -> nil;
        false -> X17o
    end,
    Hi9 = (W band 4286578688),
    IsAdd = (Hi9 =:= 2432696320),
    IsSub = (Hi9 =:= 3506438144),
    case (not (al_truthy(IsAdd) orelse al_truthy(IsSub))) of
        true -> al_cons(N16, N17);
        false ->
            Rd = (W band 31),
            Rn = ((W bsr 5) band 31),
            case (not ((Rd =:= 16) orelse (Rd =:= 17))) of
                true -> al_cons(N16, N17);
                false ->
                    Base = case (Rn =:= 29) of
                        true -> 0;
                        false -> case (Rn =:= 16) of
                            true -> X16o;
                            false -> case (Rn =:= 17) of
                                true -> X17o;
                                false -> nil
                            end
                        end
                    end,
                    Imm12 = ((W bsr 10) band 4095),
                    Sh = ((W bsr 22) band 1),
                    Mag = case (Sh =:= 1) of
                        true -> al_wrap((Imm12 bsl 12));
                        false -> Imm12
                    end,
                    Nv = case (Base =:= nil orelse Base =:= []) of
                        true -> nil;
                        false -> case al_truthy(IsAdd) of
                            true -> al_wrap((Base + Mag));
                            false -> al_wrap((Base - Mag))
                        end
                    end,
                    case (Rd =:= 16) of
                        true -> al_cons(Nv, N17);
                        false -> al_cons(N16, Nv)
                    end
            end
    end.

%% Bitmask of XMM registers written by x86-64 instruction `[i, end)` of `s`, or -1 when unknown/VEX.
xa_dwl_fp_write_mask_x64(S, I, End) ->
    Pf = xa_dwl_x64_pfx(S, I, End, nil),
    Oi = al_at(Pf, 0),
    Rex = al_at(Pf, 1),
    F2f3 = al_at(Pf, 2),
    case (Oi >= End) of
        true -> 0;
        false ->
            Op = al_at(S, Oi),
            case ((Op =:= 196) orelse (Op =:= 197)) of
                true -> -1;
                false -> case (not (Op =:= 15)) of
                    true -> 0;
                    false -> case (al_wrap((Oi + 2)) >= End) of
                        true -> 0;
                        false -> Op2 = al_at(S, al_wrap((Oi + 1))),
                        M = al_at(S, al_wrap((Oi + 2))),
                        Reg = xa_dwl_reg(M, Rex),
                        Mod3 = ((M bsr 6) =:= 3),
                        case ((Op2 =:= 16) orelse
                            ((Op2 >= 18) andalso (Op2 =< 22)) orelse
                            (Op2 =:= 40) orelse
                            (Op2 =:= 42) orelse
                            ((Op2 >= 81) andalso (Op2 =< 95)) orelse
                            (Op2 =:= 110) orelse
                            (Op2 =:= 111) orelse
                            ((Op2 =:= 126) andalso al_truthy(F2f3)) orelse
                            (Op2 =:= 194) orelse
                            (Op2 =:= 198) orelse
                            ((Op2 >= 208) andalso (Op2 =< 213)) orelse
                            ((Op2 >= 216) andalso (Op2 =< 255))) of
                            true -> xa_dwl_bit(Reg);
                            false -> case ((Op2 =:= 17) orelse (Op2 =:= 41) orelse (Op2 =:= 127) orelse (Op2 =:= 214)) of
                                true -> case al_truthy(Mod3) of
                                    true -> xa_dwl_bit(xa_dwl_rm(M, Rex));
                                    false -> 0
                                end;
                                false -> case (Op2 =:= 126) of
                                    true -> 0;
                                    false -> case ((Op2 =:= 46) orelse
                                        (Op2 =:= 47) orelse
                                        (Op2 =:= 44) orelse
                                        (Op2 =:= 45) orelse
                                        (Op2 =:= 80) orelse
                                        (Op2 =:= 197) orelse
                                        (Op2 =:= 215) orelse
                                        (Op2 =:= 5) orelse
                                        (Op2 =:= 11) orelse
                                        (Op2 =:= 31) orelse
                                        (Op2 =:= 49) orelse
                                        (Op2 =:= 162) orelse
                                        (Op2 =:= 163) orelse
                                        ((Op2 >= 64) andalso (Op2 =< 79)) orelse
                                        ((Op2 >= 128) andalso (Op2 =< 159)) orelse
                                        (Op2 =:= 164) orelse
                                        (Op2 =:= 165) orelse
                                        (Op2 =:= 171) orelse
                                        (Op2 =:= 172) orelse
                                        (Op2 =:= 173) orelse
                                        (Op2 =:= 175) orelse
                                        (Op2 =:= 179) orelse
                                        (Op2 =:= 182) orelse
                                        (Op2 =:= 183) orelse
                                        (Op2 =:= 184) orelse
                                        (Op2 =:= 186) orelse
                                        (Op2 =:= 187) orelse
                                        (Op2 =:= 188) orelse
                                        (Op2 =:= 189) orelse
                                        (Op2 =:= 190) orelse
                                        (Op2 =:= 191) orelse
                                        ((Op2 >= 200) andalso (Op2 =< 207))) of
                                        true -> 0;
                                        false -> -1
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Bitmask of AArch64 FP/SIMD registers `v0..v31` written by 32-bit instruction `w`, or -1 when unknown.
xa_dwl_fp_write_mask_a64(W) ->
    Op0 = ((W bsr 25) band 15),
    case ((Op0 band 7) =:= 7) of
        true -> case (((W band 4280351751) =:= 505421824) orelse ((W band 4280290304) =:= 505414656)) of
            true -> 0;
            false -> al_wrap((1 bsl ((W band 31) band 63)))
        end;
        false -> case ((Op0 band 5) =:= 4) of
            true -> case ((W band 67108864) =:= 0) of
                true -> 0;
                false ->
                    Rt = (W band 31),
                    Rt2 = ((W bsr 10) band 31),
                    case ((W band 973078528) =:= 671088640) of
                        true -> case (not ((W band 4194304) =:= 0)) of
                            true -> (al_wrap((1 bsl (Rt band 63))) bor al_wrap((1 bsl (Rt2 band 63))));
                            false -> 0
                        end;
                        false -> case (((W band 989855744) =:= 939524096) orelse ((W band 989855744) =:= 956301312)) of
                            true -> Opc = ((W bsr 22) band 3),
                            case ((Opc =:= 0) orelse (Opc =:= 2)) of
                                true -> 0;
                                false -> al_wrap((1 bsl (Rt band 63)))
                            end;
                            false -> case ((W band 989855744) =:= 402653184) of
                                true -> al_wrap((1 bsl (Rt band 63)));
                                false -> -1
                            end
                        end
                    end
            end;
            false -> 0
        end
    end.

%% Map each instruction's end offset `nxt` to its start offset `rel` across `[off, off + fnlen)`.
xa_dwl_prev_map(S, Off, Fnlen, Rel, M, A64) ->
    case (Rel >= Fnlen) of
        true -> M;
        false ->
            Pk = case al_truthy(A64) of
                true -> xa_dwa_decode(S, al_wrap((Off + Rel)), al_wrap((Off + Fnlen)));
                false -> xa_dwc_decode(S, al_wrap((Off + Rel)), al_wrap((Off + Fnlen)))
            end,
            case (Pk =:= 0) of
                true -> M;
                false ->
                    Nxt = al_wrap((Rel + xa_dwc_pk_len(Pk))),
                    xa_dwl_prev_map(S, Off, Fnlen, Nxt, al_put(M, Nxt, Rel), A64)
            end
    end.

%% True when the single machine instruction `[i, end)` of `s` writes the register in `xloc` (`gpr`/`xmm`/`fpr`),
%% or unconditionally true for `mem` locations.
xa_dwl_inst_writes_loc_p(S, I, End, Xloc, A64) ->
    Tag = al_car(Xloc),
    case (Tag =:= mem) of
        true -> true;
        false -> case (Tag =:= gpr) of
            true -> R = al_cdr(Xloc),
            Bit = case al_truthy(A64) of
                true -> xa_dwl_a64_bit(R);
                false -> xa_dwl_bit(R)
            end,
            Eff = case al_truthy(A64) of
                true -> xa_dwl_effect_a64(xa_dwa_word(S, I));
                false -> xa_dwl_effect(S, I, End)
            end,
            K = al_car(Eff),
            case (K =:= 1) of
                true -> (not ((al_car(al_cdr(Eff)) band Bit) =:= 0));
                false -> case (K =:= 2) of
                    true -> (al_car(al_cdr(Eff)) =:= R);
                    false -> case (K =:= 3) of
                        true -> case (R =:= 0) of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                case al_truthy(A64) of
                                    true -> (R =:= 1);
                                    false -> (R =:= 2)
                                end
                        end;
                        false -> nil
                    end
                end
            end;
            false -> R_1 = al_cdr(Xloc),
            W = case al_truthy(A64) of
                true -> xa_dwa_word(S, I);
                false -> 0
            end,
            Eff_1 = case al_truthy(A64) of
                true -> xa_dwl_effect_a64(W);
                false -> xa_dwl_effect(S, I, End)
            end,
            Fpm = case al_truthy(A64) of
                true -> xa_dwl_fp_write_mask_a64(W);
                false -> xa_dwl_fp_write_mask_x64(S, I, End)
            end,
            case (al_car(Eff_1) =:= 3) of
                true -> (R_1 =:= 0);
                false -> case (Fpm < 0) of
                    true -> nil;
                    false -> (not ((Fpm band al_wrap((1 bsl (R_1 band 63)))) =:= 0))
                end
            end
        end
    end.

%% Collect sorted addresses of jump-table landing labels (`xjta_`/`xjtd_`/`xjtb_`) in `tbl` within `[lo, hi)`.
xa_dwl_jt_addrs(Lbls, Tbl, Lo, Hi, Acc) ->
    case (Lbls =:= nil orelse Lbls =:= []) of
        true -> xa_dwc_isort(Acc);
        false ->
            L = al_car(Lbls),
            case (is_list(L) andalso
                (al_truthy(xa_dw_prefix_p(L, "xjta_")) orelse
                    al_truthy(xa_dw_prefix_p(L, "xjtd_")) orelse
                    al_truthy(xa_dw_prefix_p(L, "xjtb_")))) of
                true ->
                    A = xa_dw_lbl_addr(maps:get(L, Tbl, nil)),
                    xa_dwl_jt_addrs(
                        al_cdr(Lbls),
                        Tbl,
                        Lo,
                        Hi,
                        case (is_number(A) andalso (A >= Lo) andalso (A < Hi)) of
                            true -> al_cons(A, Acc);
                            false -> Acc
                        end
                    );
                false -> xa_dwl_jt_addrs(al_cdr(Lbls), Tbl, Lo, Hi, Acc)
            end
    end.

%% Mark any jump-table landing addresses in `jts` falling within `[flo, fhi)` as internal branch targets in `tcnt`.
xa_dwl_add_jt_targets(Jts, Flo, Fhi, Tcnt) ->
    case ((Jts =:= nil orelse Jts =:= []) orelse (al_car(Jts) >= Fhi)) of
        true -> Tcnt;
        false -> case (al_car(Jts) < Flo) of
            true -> xa_dwl_add_jt_targets(al_cdr(Jts), Flo, Fhi, Tcnt);
            false -> Rel = al_wrap((al_car(Jts) - Flo)),
            xa_dwl_add_jt_targets(
                al_cdr(Jts),
                Flo,
                Fhi,
                al_put(Tcnt, Rel, al_wrap((case maps:is_key(Rel, Tcnt) of
                    true -> maps:get(Rel, Tcnt, nil);
                    false -> 0
                end + 1)))
            )
        end
    end.

%% Collect offsets immediately following no-fall-through instructions in decoded list `decs` of `[off, off+fnlen)`.
xa_dwl_nofall_set(S, Off, Decs, M, A64) ->
    case (Decs =:= nil orelse Decs =:= []) of
        true -> M;
        false ->
            D = al_car(Decs),
            Rel = al_car(D),
            Pk = al_cdr(D),
            Nxt = al_wrap((Rel + xa_dwc_pk_len(Pk))),
            Eff = case al_truthy(A64) of
                true -> xa_dwl_effect_a64(xa_dwa_word(S, al_wrap((Off + Rel))));
                false -> xa_dwl_effect(S, al_wrap((Off + Rel)), al_wrap((Off + Nxt)))
            end,
            xa_dwl_nofall_set(
                S,
                Off,
                al_cdr(Decs),
                case (al_car(Eff) =:= 0) of
                    true -> al_put(M, Nxt, true);
                    false -> M
                end,
                A64
            )
    end.

%% True when decoded instruction `pk` tears down or modifies the frame pointer (`rbp`/`x29`).
xa_dwl_frame_teardown_p(Pk, A64) ->
    Kind = xa_dwc_pk_kind(Pk),
    case al_truthy(A64) of
        true ->
            ((Kind =:= 5) orelse
                (Kind =:= 6) orelse
                (Kind =:= 14) orelse
                (Kind =:= 15) orelse
                (Kind =:= 20));
        false ->
            ((Kind =:= 5) orelse
                (Kind =:= 6) orelse
                (Kind =:= 7) orelse
                (Kind =:= 14) orelse
                (Kind =:= 15) orelse
                (Kind =:= 17) orelse
                ((Kind =:= 2) andalso (xa_dwc_pk_arg(Pk) =:= 5)))
    end.

%% Walk final machine code `[off + i, off + fnlen)` to find the sound end offset of a local variable at `xloc`,
%% stopping at overwrites (GPR/FPR/frame-slot), calls, frame teardown, unknown ops, terminators, and branch targets.
xa_dwl_local_end_off(S, Off, Fnlen, I, StartOff, Tcnt, Xloc, X16o, X17o, A64) ->
    case ((I >= Fnlen) orelse ((I > StartOff) andalso is_map(Tcnt) andalso maps:is_key(I, Tcnt))) of
        true -> I;
        false ->
            Pk = case al_truthy(A64) of
                true -> xa_dwa_decode(S, al_wrap((Off + I)), al_wrap((Off + Fnlen)));
                false -> xa_dwc_decode(S, al_wrap((Off + I)), al_wrap((Off + Fnlen)))
            end,
            case (Pk =:= 0) of
                true -> I;
                false ->
                    Nxt = al_wrap((I + xa_dwc_pk_len(Pk))),
                    Tag = al_car(Xloc),
                    W = case al_truthy(A64) of
                        true -> xa_dwa_word(S, al_wrap((Off + I)));
                        false -> 0
                    end,
                    Eff = case al_truthy(A64) of
                        true -> xa_dwl_effect_a64(W);
                        false -> xa_dwl_effect(S, al_wrap((Off + I)), al_wrap((Off + Nxt)))
                    end,
                    K = al_car(Eff),
                    case (Tag =:= mem) of
                        true -> Td = xa_dwl_frame_teardown_p(Pk, A64),
                        case (al_truthy(Td) orelse (K =:= 4)) of
                            true -> I;
                            false -> case (K =:= 0) of
                                true -> Nxt;
                                false -> case al_truthy(case al_truthy(A64) of
                                    true -> xa_dwl_a64_fp_store_p(W, al_cdr(Xloc), X16o, X17o, nil);
                                    false -> xa_dwl_x64_fp_store_p(S, al_wrap((Off + I)), al_wrap((Off + Nxt)), al_cdr(Xloc), nil)
                                end) of
                                    true -> I;
                                    false -> Nx = case al_truthy(A64) of
                                        true -> xa_dwl_a64_track_x1617(W, Eff, X16o, X17o);
                                        false -> nil
                                    end,
                                    xa_dwl_local_end_off(
                                        S,
                                        Off,
                                        Fnlen,
                                        Nxt,
                                        StartOff,
                                        Tcnt,
                                        Xloc,
                                        case al_truthy(A64) of
                                            true -> al_car(Nx);
                                            false -> nil
                                        end,
                                        case al_truthy(A64) of
                                            true -> al_cdr(Nx);
                                            false -> nil
                                        end,
                                        A64
                                    )
                                end
                            end
                        end;
                        false -> case (K =:= 4) of
                            true -> I;
                            false -> case (K =:= 0) of
                                true -> Nxt;
                                false -> case (Tag =:= gpr) of
                                    true -> R = al_cdr(Xloc),
                                    Bit = case al_truthy(A64) of
                                        true -> xa_dwl_a64_bit(R);
                                        false -> xa_dwl_bit(R)
                                    end,
                                    Cs = xa_dws_cs_gpr_p(R, A64),
                                    case ((K =:= 3) andalso (not al_truthy(Cs))) of
                                        true -> I;
                                        false -> case ((K =:= 1) andalso (not ((al_car(al_cdr(Eff)) band Bit) =:= 0))) of
                                            true -> I;
                                            false -> case ((K =:= 2) andalso (al_car(al_cdr(Eff)) =:= R)) of
                                                true -> I;
                                                false -> xa_dwl_local_end_off(S, Off, Fnlen, Nxt, StartOff, Tcnt, Xloc, X16o, X17o, A64)
                                            end
                                        end
                                    end;
                                    false -> R_1 = al_cdr(Xloc),
                                    CsFp = case al_truthy(A64) of true -> ((R_1 >= 8) andalso (R_1 =< 15)); false -> nil end,
                                    Fpm = case al_truthy(A64) of
                                        true -> xa_dwl_fp_write_mask_a64(W);
                                        false -> xa_dwl_fp_write_mask_x64(S, al_wrap((Off + I)), al_wrap((Off + Nxt)))
                                    end,
                                    case ((K =:= 3) andalso (not al_truthy(CsFp))) of
                                        true -> I;
                                        false -> case ((Fpm < 0) orelse (not ((Fpm band al_wrap((1 bsl (R_1 band 63)))) =:= 0))) of
                                            true -> I;
                                            false -> xa_dwl_local_end_off(S, Off, Fnlen, Nxt, StartOff, Tcnt, Xloc, X16o, X17o, A64)
                                        end
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Recover `(x16o . x17o)` offsets relative to `x29` from up to two straight-line AArch64 instructions before `rel`.
xa_dwl_a64_prev_x1617(S, Off, Rel, Tcnt, Nofall, Pmap) ->
    P1 = case (is_map(Pmap) andalso
        (not (is_map(Tcnt) andalso maps:is_key(Rel, Tcnt))) andalso
        (not (is_map(Nofall) andalso maps:is_key(Rel, Nofall)))) of
        true -> maps:get(Rel, Pmap, nil);
        false -> nil
    end,
    case (not is_number(P1)) of
        true -> [nil];
        false ->
            P2 = case ((not (is_map(Tcnt) andalso maps:is_key(P1, Tcnt))) andalso
                (not (is_map(Nofall) andalso maps:is_key(P1, Nofall)))) of
                true -> maps:get(P1, Pmap, nil);
                false -> nil
            end,
            St0 = case is_number(P2) of
                true ->
                    W2 = xa_dwa_word(S, al_wrap((Off + P2))),
                    xa_dwl_a64_track_x1617(W2, xa_dwl_effect_a64(W2), nil, nil);
                false -> [nil]
            end,
            W1 = xa_dwa_word(S, al_wrap((Off + P1))),
            xa_dwl_a64_track_x1617(W1, xa_dwl_effect_a64(W1), al_car(St0), al_cdr(St0))
    end.

%% True when a proven straight-line store to frame slot `[fp + val, fp + val + 8)` precedes `cur` within `steps`
%% instructions without crossing a branch target, call, frame teardown, or unknown instruction.
xa_dwl_mem_written_p(S, Off, Fnlen, Cur, Soff, Val, Tcnt, Nofall, Pmap, A64, Steps) ->
    case ((Steps =< 0) orelse
        ((Cur < Soff) andalso
            ((is_map(Tcnt) andalso maps:is_key(Cur, Tcnt)) orelse
                (is_map(Nofall) andalso maps:is_key(Cur, Nofall))))) of
        true -> nil;
        false ->
            Prel = case is_map(Pmap) of
                true -> maps:get(Cur, Pmap, nil);
                false -> nil
            end,
            case (not is_number(Prel)) of
                true -> nil;
                false ->
                    Pk = case al_truthy(A64) of
                        true -> xa_dwa_decode(S, al_wrap((Off + Prel)), al_wrap((Off + Fnlen)));
                        false -> xa_dwc_decode(S, al_wrap((Off + Prel)), al_wrap((Off + Fnlen)))
                    end,
                    case ((Pk =:= 0) orelse al_truthy(xa_dwl_frame_teardown_p(Pk, A64))) of
                        true -> nil;
                        false ->
                            W = case al_truthy(A64) of
                                true -> xa_dwa_word(S, al_wrap((Off + Prel)));
                                false -> 0
                            end,
                            Eff = case al_truthy(A64) of
                                true -> xa_dwl_effect_a64(W);
                                false -> xa_dwl_effect(S, al_wrap((Off + Prel)), al_wrap((Off + Cur)))
                            end,
                            K = al_car(Eff),
                            case ((K =:= 0) orelse (K =:= 3) orelse (K =:= 4)) of
                                true -> nil;
                                false -> case al_truthy(case al_truthy(A64) of
                                    true ->
                                        Xo = xa_dwl_a64_prev_x1617(S, Off, Prel, Tcnt, Nofall, Pmap),
                                        xa_dwl_a64_fp_store_p(W, Val, al_car(Xo), al_cdr(Xo), true);
                                    false -> xa_dwl_x64_fp_store_p(S, al_wrap((Off + Prel)), al_wrap((Off + Cur)), Val, true)
                                end) of
                                    true -> true;
                                    false -> xa_dwl_mem_written_p(S, Off, Fnlen, Prel, Soff, Val, Tcnt, Nofall, Pmap, A64, al_wrap((Steps - 1)))
                                end
                            end
                    end
            end
    end.

%% Find the first label in `lbls` that has an entry in `m`, returning `(lbl . val)` or nil.
xa_dwl_find_fn_entry(Lbls, M) ->
    case ((Lbls =:= nil orelse Lbls =:= []) orelse (not is_map(M))) of
        true -> nil;
        false -> case maps:is_key(al_car(Lbls), M) of
            true -> al_cons(al_car(Lbls), maps:get(al_car(Lbls), M, nil));
            false -> xa_dwl_find_fn_entry(al_cdr(Lbls), M)
        end
    end.

%% Append one `.debug_loc` single-range list `(saddr, eaddr, expr)` at offset `pos`, returning `(bytes . relocs)`.
xa_dwl_one_loclist(Saddr, Eaddr, Expr, Pos, Rel1) ->
    Bytes = xa_dw_join([xa_dw_u64(Saddr), xa_dw_u64(Eaddr), xa_dw_u16(al_len(Expr)), Expr, xa_dw_u64(0), xa_dw_u64(0)]),
    Rels = case (Rel1 =:= nil orelse Rel1 =:= []) of
        true -> nil;
        false -> [al_cons(al_wrap((Pos + 8)), Rel1), al_cons(Pos, Rel1)]
    end,
    al_cons(Bytes, Rels).

%% Validate one local record `rec` at its `xdbg_vs_*` start address, verifying branch-target, no-fall-through, and
%% preceding-instruction register/frame-slot write checks; returns `#(nm file line vty saddr eaddr expr nil)` or nil.
xa_dwl_try_one_var(Rec, Fstarts, Flo, Fhi, Img, Vb, Tcnt, Nofall, Pmap, A64) ->
    Idx = al_at(Rec, 0),
    Saddr = case is_map(Fstarts) of
        true -> maps:get(Idx, Fstarts, nil);
        false -> nil
    end,
    case ((not is_number(Saddr)) orelse (Saddr < Flo) orelse (Saddr >= Fhi)) of
        true -> nil;
        false ->
            Soff = al_wrap((Saddr - Flo)),
            case ((is_map(Tcnt) andalso maps:is_key(Soff, Tcnt)) orelse
                (is_map(Nofall) andalso maps:is_key(Soff, Nofall))) of
                true -> nil;
                false ->
                    Xloc = al_at(Rec, 5),
                    Off = al_wrap((Flo - Vb)),
                    Fnlen = al_wrap((Fhi - Flo)),
                    Prel = case is_map(Pmap) of
                        true -> maps:get(Soff, Pmap, nil);
                        false -> nil
                    end,
                    WOk = case (al_car(Xloc) =:= mem) of
                        true -> xa_dwl_mem_written_p(Img, Off, Fnlen, Soff, Soff, al_cdr(Xloc), Tcnt, Nofall, Pmap, A64, 4);
                        false ->
                            case is_number(Prel) of
                                true ->
                                    xa_dwl_inst_writes_loc_p(Img, al_wrap((Off + Prel)), al_wrap((Off + Soff)), Xloc, A64);
                                false -> nil
                            end
                    end,
                    case (not al_truthy(WOk)) of
                        true -> nil;
                        false ->
                            Eoff = xa_dwl_local_end_off(Img, Off, Fnlen, Soff, Soff, Tcnt, Xloc, nil, nil, A64),
                            Eaddr = al_wrap((Flo + Eoff)),
                            Expr = xa_dwl_local_expr(al_at(Rec, 4), Xloc, A64),
                            case ((Eaddr =< Saddr) orelse (Eaddr > Fhi) orelse (al_len(Expr) =:= 0)) of
                                true -> nil;
                                false -> al_vec([al_at(Rec, 1), al_at(Rec, 2), al_at(Rec, 3), al_at(Rec, 4), Saddr, Eaddr, Expr, nil])
                            end
                    end
            end
    end.

%% Collect raw local variable records for one function, falling back to the boxed `val` record (slot 7) if an
%% unboxed candidate fails machine-byte verification.
xa_dwl_collect_raw_vars(Recs, Fstarts, Flo, Fhi, Img, Vb, Tcnt, Nofall, Pmap, A64, Acc) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Rec = al_car(Recs),
            Hit0 = xa_dwl_try_one_var(Rec, Fstarts, Flo, Fhi, Img, Vb, Tcnt, Nofall, Pmap, A64),
            Fb = case ((Hit0 =:= nil orelse Hit0 =:= []) andalso (al_len(Rec) > 7)) of
                true -> al_at(Rec, 7);
                false -> nil
            end,
            Hit = case (not (Hit0 =:= nil orelse Hit0 =:= [])) of
                true -> Hit0;
                false -> case (is_tuple(Fb) andalso element(1, Fb) =:= al_vec) of
                    true -> xa_dwl_try_one_var(Fb, Fstarts, Flo, Fhi, Img, Vb, Tcnt, Nofall, Pmap, A64);
                    false -> nil
                end
            end,
            xa_dwl_collect_raw_vars(
                al_cdr(Recs),
                Fstarts,
                Flo,
                Fhi,
                Img,
                Vb,
                Tcnt,
                Nofall,
                Pmap,
                A64,
                case (Hit =:= nil orelse Hit =:= []) of
                    true -> Acc;
                    false -> al_cons(Hit, Acc)
                end
            )
    end.

%% Clip any earlier local record in `done` with the same name as `nm` that overlaps `[inner-s, inner-e)`.
xa_dwl_clip_outer(Done, Nm, InnerS, InnerE, Acc) ->
    case (Done =:= nil orelse Done =:= []) of
        true -> lists:reverse(Acc);
        false ->
            It = al_car(Done),
            case ((al_at(It, 0) =:= Nm) andalso (al_at(It, 4) < InnerE) andalso (al_at(It, 5) > InnerS)) of
                true ->
                    xa_dwl_clip_outer(
                        al_cdr(Done),
                        Nm,
                        InnerS,
                        InnerE,
                        case (al_at(It, 4) < InnerS) of
                            true -> al_cons(al_vec([
                            al_at(It, 0),
                            al_at(It, 1),
                            al_at(It, 2),
                            al_at(It, 3),
                            al_at(It, 4),
                            InnerS,
                            al_at(It, 6),
                            al_at(It, 7)
                        ]), Acc);
                            false -> case (al_at(It, 5) > InnerE) of
                                true -> al_cons(al_vec([
                            al_at(It, 0),
                            al_at(It, 1),
                            al_at(It, 2),
                            al_at(It, 3),
                            InnerE,
                            al_at(It, 5),
                            al_at(It, 6),
                            al_at(It, 7)
                        ]), Acc);
                                false -> Acc
                            end
                        end
                    );
                false -> xa_dwl_clip_outer(al_cdr(Done), Nm, InnerS, InnerE, al_cons(It, Acc))
            end
    end.

%% Resolve shadowed `let` bindings in `raws`: mark each shadowed inner binding for `DW_TAG_lexical_block` and clip
%% any overlapping earlier binding of the same name while preserving disjoint sibling-branch bindings.
xa_dwl_resolve_shadows(Raws, Seen, Done) ->
    case (Raws =:= nil orelse Raws =:= []) of
        true -> Done;
        false ->
            It = al_car(Raws),
            Nm = al_at(It, 0),
            case maps:is_key(Nm, Seen) of
                true ->
                    Done1 = xa_dwl_clip_outer(Done, Nm, al_at(It, 4), al_at(It, 5), nil),
                    Nit = al_vec([
                        al_at(It, 0),
                        al_at(It, 1),
                        al_at(It, 2),
                        al_at(It, 3),
                        al_at(It, 4),
                        al_at(It, 5),
                        al_at(It, 6),
                        true
                    ]),
                    xa_dwl_resolve_shadows(al_cdr(Raws), Seen, (Done1 ++ [Nit]));
                false -> xa_dwl_resolve_shadows(al_cdr(Raws), al_put(Seen, Nm, true), (Done ++ [It]))
            end
    end.

%% Emit `.debug_loc` entries for shadow-resolved local records, producing
%% `#(nm file line vty loc-off expr-or-nil block-p saddr eaddr)`: `(entries pos loc rels)`.
xa_dwl_emit_var_locs(Items, Pos, Loc, Rels, Rel1, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> [lists:reverse(Acc), Pos, Loc, Rels];
        false ->
            It = al_car(Items),
            Saddr = al_at(It, 4),
            Eaddr = al_at(It, 5),
            Ll = xa_dwl_one_loclist(Saddr, Eaddr, al_at(It, 6), Pos, Rel1),
            xa_dwl_emit_var_locs(
                al_cdr(Items),
                al_wrap((Pos + al_len(al_car(Ll)))),
                al_cons(al_car(Ll), Loc),
                (al_cdr(Ll) ++ Rels),
                Rel1,
                al_cons(al_vec([
                    al_at(It, 0),
                    al_at(It, 1),
                    al_at(It, 2),
                    al_at(It, 3),
                    Pos,
                    nil,
                    al_at(It, 7),
                    Saddr,
                    Eaddr
                ]), Acc)
            )
    end.

%% Build `DW_TAG_variable` entries for one function's resolved locals using branch-target, no-fall-through, and
%% preceding-instruction write guards. Fails closed (drops locals) when instruction decoding fails.
xa_dwl_fn_vars(Recs, Fstarts, Flo, Fhi, Img, Vb, Pos, Loc, Rels, A64, Rel1, Jts, Acc) ->
    Off = al_wrap((Flo - Vb)),
    Fnlen = al_wrap((Fhi - Flo)),
    Dec = xa_dwc_fn_decode(Img, Off, al_wrap((Off + Fnlen)), Off, nil, A64),
    case (not al_truthy(al_car(Dec))) of
        true -> [nil, Pos, Loc, Rels];
        false ->
            Decs = lists:reverse(al_cdr(Dec)),
            Tcnt0 = xa_dwl_target_counts(xa_dwc_fn_targets(Decs, Fnlen, nil, A64), #{}),
            Tcnt = xa_dwl_add_jt_targets(Jts, Flo, Fhi, Tcnt0),
            Nofall = xa_dwl_nofall_set(Img, Off, Decs, #{}, A64),
            Pmap = xa_dwl_prev_map(Img, Off, Fnlen, 0, #{}, A64),
            Raws = xa_dwl_collect_raw_vars(Recs, Fstarts, Flo, Fhi, Img, Vb, Tcnt, Nofall, Pmap, A64, nil),
            Resolved = xa_dwl_resolve_shadows(Raws, #{}, nil),
            xa_dwl_emit_var_locs(Resolved, Pos, Loc, Rels, Rel1, Acc)
    end.

%% Parameter location-list relocations for Mach-O 64 (`rel1` non-nil) across ranges `rs` starting at `pos`.
xa_dwl_param_loc_rels(Rs, Pos, Rel1, PtrP, Acc) ->
    case ((Rs =:= nil orelse Rs =:= []) orelse (Rel1 =:= nil orelse Rel1 =:= [])) of
        true -> Acc;
        false ->
            R = al_car(Rs),
            E = case al_truthy(PtrP) of
                true -> xa_dwl_expr_ptr(al_nth(2, R), true);
                false -> xa_dwl_expr(al_nth(2, R), true)
            end,
            Esz = al_wrap((18 + al_len(E))),
            xa_dwl_param_loc_rels(
                al_cdr(Rs),
                al_wrap((Pos + Esz)),
                Rel1,
                PtrP,
                [al_cons(al_wrap((Pos + 8)), Rel1) | al_cons(al_cons(Pos, Rel1), Acc)]
            )
    end.

%% Normalize a type-table parameter type into a DWARF type-map key (`"struct:<name>"`, `"data:<name>"`, or `"val"`).
xa_dwl_param_type_key(Ty) ->
    case is_list(Ty) of
        true -> S = string:lowercase(Ty),
        case (al_truthy(xa_dw_prefix_p(S, "struct:")) orelse al_truthy(xa_dw_prefix_p(S, "data:"))) of
            true -> S;
            false -> "val"
        end;
        false -> case is_atom(Ty) of
            true -> xa_dwl_param_type_key(al_str(Ty));
            false -> case (is_list(Ty) andalso Ty =/= []) of
                true -> xa_dwl_param_type_key(al_car(Ty));
                false -> "val"
            end
        end
    end.

%% Parameter type-key list for function `name` from `ftypes` (nil when unavailable).
xa_dwl_fn_ptypes(Name, Ftypes) ->
    Hit = case (Ftypes =:= nil orelse Ftypes =:= []) of
        true -> nil;
        false -> xa_sb_get(Name, Ftypes)
    end,
    case ((is_list(Hit) andalso Hit =/= []) andalso
        al_pairp(al_cdr(Hit)) andalso
        al_pairp(al_car(al_cdr(Hit)))) of
        true -> al_car(al_cdr(Hit));
        false -> nil
    end.

%% Like `xa-dwl-fn-params`, also collecting Mach-O 64 `rel1` relocations on `.debug_loc` range entries and
%% carrying per-parameter type keys `(list name loc-off-or-nil ty-key)`.
xa_dwl_fn_params_rel(Names, Ptys, Ranges, Base, Pos, Loc, Rels, Acc, A64, Rel1) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> [lists:reverse(Acc), Pos, Loc, Rels];
        false ->
            Rs = case (is_list(Ranges) andalso Ranges =/= []) of
                true -> al_car(Ranges);
                false -> nil
            end,
            Tk = case (is_list(Ptys) andalso Ptys =/= []) of
                true -> xa_dwl_param_type_key(al_car(Ptys));
                false -> "val"
            end,
            Pt1 = case (is_list(Ptys) andalso Ptys =/= []) of
                true -> al_cdr(Ptys);
                false -> nil
            end,
            case (Rs =:= nil orelse Rs =:= []) of
                true ->
                    xa_dwl_fn_params_rel(
                        al_cdr(Names),
                        Pt1,
                        case (is_list(Ranges) andalso Ranges =/= []) of
                            true -> al_cdr(Ranges);
                            false -> nil
                        end,
                        Base,
                        Pos,
                        Loc,
                        Rels,
                        al_cons([al_car(Names), nil, Tk], Acc),
                        A64,
                        Rel1
                    );
                false ->
                    PtrP = xa_dwl_ptr_type_p(Tk),
                    Ll = xa_dwl_loclist(Rs, Base, nil, A64, PtrP),
                    Pr = xa_dwl_param_loc_rels(Rs, Pos, Rel1, PtrP, Rels),
                    xa_dwl_fn_params_rel(
                        al_cdr(Names),
                        Pt1,
                        al_cdr(Ranges),
                        Base,
                        al_wrap((Pos + al_len(Ll))),
                        al_cons(Ll, Loc),
                        Pr,
                        al_cons([al_car(Names), Pos, Tk], Acc),
                        A64,
                        Rel1
                    )
            end
    end.

%% Compute both formal parameters and local variables for all user records `fs`:
%% returns `#(param-map var-map debug-loc-bytes loc-rels)`.
xa_dwl_cu_all(Fs, Funs, Ftypes, Img, Vb, FnLocalsMap, VarStarts, Jts, A64, Rel1, Pm, Vm, Pos, Loc, Rels) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> al_vec([Pm, Vm, xa_dw_join(lists:reverse(Loc)), Rels]);
        false ->
            F = al_car(Fs),
            Flo = al_at(F, 0),
            Fhi = al_at(F, 1),
            Jts1 = xa_dws_skip_below(Jts, Flo),
            Pnames = case ((not (Funs =:= nil orelse Funs =:= [])) andalso
                al_truthy(al_at(F, 3)) andalso
                (al_at(F, 6) =:= 0) andalso
                (not al_truthy(xa_dwl_f64_fn_p(al_at(F, 2), Ftypes)))) of
                true -> xa_dwl_params(xa_sb_get_val(al_at(F, 2), Funs));
                false -> nil
            end,
            Ptys = case (Pnames =:= nil orelse Pnames =:= []) of
                true -> nil;
                false -> xa_dwl_fn_ptypes(al_at(F, 2), Ftypes)
            end,
            Pr = case (Pnames =:= nil orelse Pnames =:= []) of
                true -> [nil, Pos, Loc, Rels];
                false ->
                    xa_dwl_fn_params_rel(
                        Pnames,
                        Ptys,
                        xa_dwl_fn_locs(Img, al_wrap((Flo - Vb)), al_wrap((Fhi - Flo)), al_len(Pnames), A64),
                        Flo,
                        Pos,
                        Loc,
                        Rels,
                        nil,
                        A64,
                        Rel1
                    )
            end,
            Pm1 = case al_null(al_nth(0, Pr)) of
                true -> Pm;
                false -> al_put(Pm, Flo, al_nth(0, Pr))
            end,
            Lhit = case (al_truthy(al_at(F, 3)) andalso is_map(FnLocalsMap)) of
                true -> xa_dwl_find_fn_entry(al_at(F, 7), FnLocalsMap);
                false -> nil
            end,
            Vr = case (Lhit =:= nil orelse Lhit =:= []) of
                true -> [nil, al_nth(1, Pr), al_nth(2, Pr), al_nth(3, Pr)];
                false ->
                    xa_dwl_fn_vars(
                        al_cdr(Lhit),
                        case is_map(VarStarts) of
                            true -> maps:get(al_car(Lhit), VarStarts, nil);
                            false -> nil
                        end,
                        Flo,
                        Fhi,
                        Img,
                        Vb,
                        al_nth(1, Pr),
                        al_nth(2, Pr),
                        al_nth(3, Pr),
                        A64,
                        Rel1,
                        Jts1,
                        nil
                    )
            end,
            Vm1 = case al_null(al_nth(0, Vr)) of
                true -> Vm;
                false -> al_put(Vm, Flo, al_nth(0, Vr))
            end,
            xa_dwl_cu_all(
                al_cdr(Fs),
                Funs,
                Ftypes,
                Img,
                Vb,
                FnLocalsMap,
                VarStarts,
                Jts1,
                A64,
                Rel1,
                Pm1,
                Vm1,
                al_nth(1, Vr),
                al_nth(2, Vr),
                al_nth(3, Vr)
            )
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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

