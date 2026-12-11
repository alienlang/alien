% [Alien pure view (erlang) | 10 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_opt_lv_u8_idx_off/4, xa_air_opt_lv_u8_loadx_off/4, xa_air_opt_lv_u8_zext_off/5, xa_air_opt_lv_s8_term/5, xa_air_opt_lv_match_u8_mul/6, xa_air_opt_lv_u8_chk_off/10, xa_air_opt_lv_u8_chk_term/9, xa_air_opt_lv_emit_u8_sdot/5, xa_air_opt_lv_u8_sdot_body/10, xa_air_opt_lv_u8_sdot_exit/5]).

%% Matches an `i8` load index as unit-stride `(cons 'zero nil)` or offset `(cons 'tag off)` / `(cons 'raw off)`.
xa_air_opt_lv_u8_idx_off(Idx, Lp, Iv, Fx) ->
    Pn = al_at(Iv, 1),
    Pval = al_at(Iv, 2),
    Op = xa_air_opt_loop_def_op(Idx, Fx),
    Args = xa_air_opt_loop_def_args(Idx, Fx),
    case al_truthy(xa_air_opt_loop_u_p(Idx, Pn, Pval, Fx)) of
        true -> [zero];
        false -> case (al_truthy(Pval) andalso
            (Op =:= "l.sar") andalso
            (xa_list_len(Args) =:= 2) andalso
            (xa_air_opt_loop_imm(al_nth(1, Args)) =:= 3) andalso
            (xa_air_opt_loop_def_op(al_nth(0, Args), Fx) =:= "l.add")) of
            true -> Aa = xa_air_opt_loop_def_args(al_nth(0, Args), Fx),
            case (al_truthy(xa_air_opt_loop_x_p(al_nth(0, Aa), Pn, true, Fx)) andalso
                al_truthy(xa_air_opt_loop_inv_i64_p(al_nth(1, Aa), Lp, Fx))) of
                true -> al_cons(tag, al_nth(1, Aa));
                false -> case (al_truthy(xa_air_opt_loop_x_p(al_nth(1, Aa), Pn, true, Fx)) andalso
                    al_truthy(xa_air_opt_loop_inv_i64_p(al_nth(0, Aa), Lp, Fx))) of
                    true -> al_cons(tag, al_nth(0, Aa));
                    false -> nil
                end
            end;
            false -> case ((Op =:= "l.add") andalso (xa_list_len(Args) =:= 2)) of
                true -> case (al_truthy(xa_air_opt_loop_u_p(al_nth(0, Args), Pn, Pval, Fx)) andalso
                    al_truthy(xa_air_opt_loop_inv_i64_p(al_nth(1, Args), Lp, Fx))) of
                    true -> al_cons(raw, al_nth(1, Args));
                    false -> case (al_truthy(xa_air_opt_loop_u_p(al_nth(1, Args), Pn, Pval, Fx)) andalso
                        al_truthy(xa_air_opt_loop_inv_i64_p(al_nth(0, Args), Lp, Fx))) of
                        true -> al_cons(raw, al_nth(0, Args));
                        false -> nil
                    end
                end;
                false -> nil
            end
        end
    end.

%% Matches `(l.loadx (type i8) base idx 1 11)` from invariant `u8-vec` with unit-stride or offset index.
xa_air_opt_lv_u8_loadx_off(A, Lp, Iv, Fx) ->
    Ins = case al_truthy(xa_air_opt_licm_var_p(A)) of
        true -> xa_air_opt_loop_def(al_nth(1, A), Fx);
        false -> nil
    end,
    Args = case ((not (Ins =:= nil orelse Ins =:= [])) andalso
        (xa_air_opt_licm_opstr(xa_air_inst_op(Ins)) =:= "l.loadx")) of
        true -> xa_air_inst_args(Ins);
        false -> nil
    end,
    Io = case ((xa_list_len(Args) =:= 5) andalso
        al_pairp(al_nth(0, Args)) andalso
        (al_car(al_nth(0, Args)) =:= 'imm-type') andalso
        (al_str(al_nth(1, al_nth(0, Args))) =:= "i8") andalso
        (xa_air_opt_loop_imm(al_nth(3, Args)) =:= 1) andalso
        (xa_air_opt_loop_imm(al_nth(4, Args)) =:= 11) andalso
        al_truthy(xa_air_opt_licm_var_p(al_nth(1, Args))) andalso
        al_truthy(xa_air_opt_loop_kind_p(xa_air_opt_licm_facts_of(al_nth(1, al_nth(1, Args)), al_at(Fx, 2)), "u8-vec")) andalso
        al_truthy(xa_air_opt_loop_inv_p(al_nth(1, Args), Lp, Fx))) of
        true -> xa_air_opt_lv_u8_idx_off(al_nth(2, Args), Lp, Iv, Fx);
        false -> nil
    end,
    case (Io =:= nil orelse Io =:= []) of
        true -> nil;
        false -> al_cons(al_nth(1, Args), Io)
    end.

%% Matches `(l.zext i64 ld)` (untagged) or `(l.shl (l.zext i64 ld) 3)` (tagged) over `u8-vec`: `(base . off)` or nil.
xa_air_opt_lv_u8_zext_off(A, TagP, Lp, Iv, Fx) ->
    Op = xa_air_opt_loop_def_op(A, Fx),
    Args = xa_air_opt_loop_def_args(A, Fx),
    Z = case (not al_truthy(TagP)) of
        true -> A;
        false -> case ((Op =:= "l.shl") andalso
            (xa_list_len(Args) =:= 2) andalso
            (xa_air_opt_loop_imm(al_nth(1, Args)) =:= 3)) of
            true -> al_nth(0, Args);
            false -> nil
        end
    end,
    Za = case ((not (Z =:= nil orelse Z =:= [])) andalso (xa_air_opt_loop_def_op(Z, Fx) =:= "l.zext")) of
        true -> xa_air_opt_loop_def_args(Z, Fx);
        false -> nil
    end,
    case ((is_list(Za) andalso Za =/= []) andalso (xa_list_len(Za) =:= 2)) of
        true -> xa_air_opt_lv_u8_loadx_off(al_nth(1, Za), Lp, Iv, Fx);
        false -> nil
    end.

%% Matches a signed byte `s8` or masked u7 (`b & m`, `0 <= m <= 127`) `u8-vec` operand: `(list kind base off mask)`.
xa_air_opt_lv_s8_term(A, TagP, Lp, Iv, Fx) ->
    Op = xa_air_opt_loop_def_op(A, Fx),
    Args = xa_air_opt_loop_def_args(A, Fx),
    Bias = case al_truthy(TagP) of
        true -> 1024;
        false -> 128
    end,
    A0 = case (is_list(Args) andalso Args =/= []) of
        true -> al_nth(0, Args);
        false -> nil
    end,
    A1 = case (xa_list_len(Args) >= 2) of
        true -> al_nth(1, Args);
        false -> nil
    end,
    K1 = case (A1 =:= nil orelse A1 =:= []) of
        true -> nil;
        false -> xa_air_opt_loop_imm(A1)
    end,
    case ((not al_truthy(TagP)) andalso (Op =:= "l.sar") andalso (K1 =:= 3)) of
        true -> xa_air_opt_lv_s8_term(A0, true, Lp, Iv, Fx);
        false -> case (al_truthy(TagP) andalso (Op =:= "l.shl") andalso (K1 =:= 3)) of
            true -> xa_air_opt_lv_s8_term(A0, nil, Lp, Iv, Fx);
            false -> case ((Op =:= "l.sub") andalso (K1 =:= Bias) andalso (xa_air_opt_loop_def_op(A0, Fx) =:= "l.xor")) of
                true -> Xa = xa_air_opt_loop_def_args(A0, Fx),
                Y = case (xa_air_opt_loop_imm(al_nth(1, Xa)) =:= Bias) of
                    true -> al_nth(0, Xa);
                    false -> case (xa_air_opt_loop_imm(al_nth(0, Xa)) =:= Bias) of
                        true -> al_nth(1, Xa);
                        false -> nil
                    end
                end,
                Ld = case (Y =:= nil orelse Y =:= []) of
                    true -> nil;
                    false -> xa_air_opt_lv_u8_zext_off(Y, TagP, Lp, Iv, Fx)
                end,
                case (Ld =:= nil orelse Ld =:= []) of
                    true -> nil;
                    false -> [s8, al_car(Ld), al_cdr(Ld), nil]
                end;
                false -> case ((not al_truthy(TagP)) andalso (Op =:= "l.sext") andalso (xa_list_len(Args) =:= 2)) of
                    true -> Ld_1 = xa_air_opt_lv_u8_loadx_off(A1, Lp, Iv, Fx),
                    case (Ld_1 =:= nil orelse Ld_1 =:= []) of
                        true -> nil;
                        false -> [s8, al_car(Ld_1), al_cdr(Ld_1), nil]
                    end;
                    false -> case ((not al_truthy(TagP)) andalso
                        (Op =:= "l.sar") andalso
                        (K1 =:= 56) andalso
                        (xa_air_opt_loop_def_op(A0, Fx) =:= "l.shl") andalso
                        (xa_air_opt_loop_imm(al_nth(1, xa_air_opt_loop_def_args(A0, Fx))) =:= 56)) of
                        true -> Ld_2 = xa_air_opt_lv_u8_zext_off(al_nth(0, xa_air_opt_loop_def_args(A0, Fx)), nil, Lp, Iv, Fx),
                        case (Ld_2 =:= nil orelse Ld_2 =:= []) of
                            true -> nil;
                            false -> [s8, al_car(Ld_2), al_cdr(Ld_2), nil]
                        end;
                        false -> case ((Op =:= "l.and") andalso (xa_list_len(Args) =:= 2)) of
                            true -> K = case is_number(K1) of
                                true -> K1;
                                false -> xa_air_opt_loop_imm(A0)
                            end,
                            Y_1 = case is_number(K1) of
                                true -> A0;
                                false -> A1
                            end,
                            M = case (not is_number(K)) of
                                true -> -1;
                                false -> case al_truthy(TagP) of
                                    true -> case ((K band 7) =:= 0) of
                                        true -> (K bsr 3);
                                        false -> -1
                                    end;
                                    false -> K
                                end
                            end,
                            Ld_3 = case ((M >= 0) andalso (M =< 127)) of
                                true -> xa_air_opt_lv_u8_zext_off(Y_1, TagP, Lp, Iv, Fx);
                                false -> nil
                            end,
                            case (Ld_3 =:= nil orelse Ld_3 =:= []) of
                                true -> nil;
                                false -> [mask, al_car(Ld_3), al_cdr(Ld_3), M]
                            end;
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Matches `l.mul` operands `ma` of a Family-4 dot loop as signed-byte / masked-u7 `v.sdot` terms.
xa_air_opt_lv_match_u8_mul(Ma, K, Aval, Lp, Iv, Fx) ->
    S0 = xa_air_opt_lv_s8_term(al_nth(0, Ma), nil, Lp, Iv, Fx),
    S1 = case (S0 =:= nil orelse S0 =:= []) of
        true -> nil;
        false -> xa_air_opt_lv_s8_term(al_nth(1, Ma), Aval, Lp, Iv, Fx)
    end,
    T0 = case (al_truthy(Aval) andalso ((S0 =:= nil orelse S0 =:= []) orelse (S1 =:= nil orelse S1 =:= []))) of
        true -> xa_air_opt_lv_s8_term(al_nth(0, Ma), true, Lp, Iv, Fx);
        false -> nil
    end,
    T1 = case (T0 =:= nil orelse T0 =:= []) of
        true -> nil;
        false -> xa_air_opt_lv_s8_term(al_nth(1, Ma), nil, Lp, Iv, Fx)
    end,
    case ((not (S0 =:= nil orelse S0 =:= [])) andalso (not (S1 =:= nil orelse S1 =:= []))) of
        true -> al_vec([u8sdot, S0, S1, K, Aval]);
        false -> case ((not (T0 =:= nil orelse T0 =:= [])) andalso (not (T1 =:= nil orelse T1 =:= []))) of
            true -> al_vec([u8sdot, T0, T1, K, Aval]);
            false -> nil
        end
    end.

%% Emits overflow-free sum `(mo + hi)` and `(mo + lo)` bounds checks for an offset-indexed `u8-vec` term.
xa_air_opt_lv_u8_chk_off(Mb, Os, Pr, B0, Lm1, Iv, Lp, Fx, Am, Ms) ->
    Mo = xa_air_opt_loop_mat(al_cdr(Os), Lp, Fx, Am, Ms, 0),
    case (Mo =:= nil orelse Mo =:= []) of
        true -> nil;
        false ->
            TagP = (al_car(Os) =:= tag),
            U0 = case ((not al_truthy(TagP)) andalso al_truthy(al_at(Iv, 2))) of
                true -> xa_air_opt_loop_emit(al_cdr(Mo), "lv_u0", "i64", "l.sar", [B0, ['imm-i', 3]], Fx);
                false -> al_cons(B0, al_cdr(Mo))
            end,
            LoR = xa_air_opt_loop_emit2(
                al_cdr(U0),
                "lv_ol",
                "i64",
                "lv_ov0",
                "b1",
                "l.add.ovf",
                [al_car(Mo), al_car(U0)],
                Fx
            ),
            HiR = xa_air_opt_loop_emit2(
                al_nth(2, LoR),
                "lv_oh",
                "i64",
                "lv_ov1",
                "b1",
                "l.add.ovf",
                [
                    al_car(Mo),
                    case al_truthy(TagP) of
                        true -> Lm1;
                        false -> al_at(Pr, 3)
                    end
                ],
                Fx
            ),
            Z0 = xa_air_opt_loop_emit(
                al_nth(2, HiR),
                "lv_z0",
                "i64",
                "l.zext",
                [['imm-type', "i64"], al_nth(1, LoR)],
                Fx
            ),
            Z1 = xa_air_opt_loop_emit(
                al_cdr(Z0),
                "lv_z1",
                "i64",
                "l.zext",
                [['imm-type', "i64"], al_nth(1, HiR)],
                Fx
            ),
            Zo = xa_air_opt_loop_emit(al_cdr(Z1), "lv_zo", "i64", "l.or", [al_car(Z0), al_car(Z1)], Fx),
            COv = xa_air_opt_loop_emit(al_cdr(Zo), "lv_no", "b1", "l.eq", [al_car(Zo), ['imm-i', 0]], Fx),
            Ilo = case al_truthy(TagP) of
                true -> xa_air_opt_loop_emit(al_cdr(COv), "lv_il", "i64", "l.sar", [al_nth(0, LoR), ['imm-i', 3]], Fx);
                false -> al_cons(al_nth(0, LoR), al_cdr(COv))
            end,
            Ihi = case al_truthy(TagP) of
                true -> xa_air_opt_loop_emit(al_cdr(Ilo), "lv_ih", "i64", "l.sar", [al_nth(0, HiR), ['imm-i', 3]], Fx);
                false -> al_cons(al_nth(0, HiR), al_cdr(Ilo))
            end,
            CGe = xa_air_opt_loop_emit(al_cdr(Ihi), "lv_ge", "b1", "l.ge", [al_car(Ilo), ['imm-i', 0]], Fx),
            CLt = xa_air_opt_lv_chk_len(Mb, 3, al_car(Ihi), al_cdr(CGe), Fx),
            Ob = case al_truthy(TagP) of
                true -> xa_air_opt_loop_emit(al_cdr(CLt), "lv_ou", "i64", "l.sar", [al_car(Mo), ['imm-i', 3]], Fx);
                false -> al_cons(al_car(Mo), al_cdr(CLt))
            end,
            Boff = xa_air_opt_loop_emit(al_cdr(Ob), "lv_bo", "i64", "l.add", [al_car(Ob), ['imm-i', 11]], Fx),
            Cs0 = [al_car(COv), al_car(CGe), al_car(CLt)],
            case al_truthy(TagP) of
                true ->
                    Al = xa_air_opt_loop_emit(al_cdr(Boff), "lv_oa", "i64", "l.and", [al_car(Mo), ['imm-i', 7]], Fx),
                    CAl = xa_air_opt_loop_emit(al_cdr(Al), "lv_oc", "b1", "l.eq", [al_car(Al), ['imm-i', 0]], Fx),
                    [al_car(Boff), al_cons(al_car(CAl), Cs0), al_cdr(CAl)];
                false -> [al_car(Boff), Cs0, al_cdr(Boff)]
            end
    end.

%% Materializes base, preheader bounds/overflow guards, byte offset and optional mask broadcast for one `v.sdot` term.
xa_air_opt_lv_u8_chk_term(Term, Pr, B0, Lm1, Iv, Lp, Fx, Am, Ms) ->
    Mb = xa_air_opt_loop_mat(al_nth(1, Term), Lp, Fx, Am, Ms, 0),
    Os = al_nth(2, Term),
    Vbty = [vec, "i8", 16],
    Prep = case (Mb =:= nil orelse Mb =:= []) of
        true -> nil;
        false -> case (al_car(Os) =:= zero) of
            true -> Cl = xa_air_opt_lv_chk_len(al_car(Mb), 3, al_at(Pr, 3), al_cdr(Mb), Fx),
            [nil, [al_car(Cl)], al_cdr(Cl)];
            false -> xa_air_opt_lv_u8_chk_off(al_car(Mb), Os, Pr, B0, Lm1, Iv, Lp, Fx, Am, al_cdr(Mb))
        end
    end,
    case (Prep =:= nil orelse Prep =:= []) of
        true -> nil;
        false -> case (al_car(Term) =:= mask) of
            true -> Vm = xa_air_opt_loop_emit(
                al_nth(2, Prep),
                "lv_vm",
                Vbty,
                "v.broadcast",
                [['imm-type', Vbty], ['imm-i', al_nth(3, Term)]],
                Fx
            ),
            [al_car(Mb), al_nth(0, Prep), al_car(Vm), al_nth(1, Prep), al_cdr(Vm)];
            false -> [al_car(Mb), al_nth(0, Prep), nil, al_nth(1, Prep), al_nth(2, Prep)]
        end
    end.

%% Checks `b0 >= 0`, `(b0 & 7) == 0`, and `tc <= max_tc`, then builds the 16-wide `v.sdot` loop: `(fn . vhdr)` or nil.
xa_air_opt_lv_emit_u8_sdot(Fn, Fx, Lp, Iv, Spec) ->
    Dk = xa_air_opt_loop_disp(Lp, Fx, #{}),
    Am = al_at(Dk, 2),
    Pr = xa_air_opt_lv_pre_range(Lp, Iv, Fx, Dk, 16),
    B0 = case (Pr =:= nil orelse Pr =:= []) of
        true -> nil;
        false -> xa_air_opt_loop_b0(Iv, Dk, al_at(Pr, 4), Fx)
    end,
    Lm1 = case (B0 =:= nil orelse B0 =:= []) of
        true -> nil;
        false -> xa_air_opt_loop_emit(al_cdr(B0), "lv_lm", "i64", "l.sub", [al_at(Pr, 2), ['imm-i', 1]], Fx)
    end,
    Tc = case (Lm1 =:= nil orelse Lm1 =:= []) of
        true -> nil;
        false -> xa_air_opt_loop_emit(al_cdr(Lm1), "lv_tc", "i64", "l.sub", [al_at(Pr, 2), al_car(B0)], Fx)
    end,
    CTc = case (Tc =:= nil orelse Tc =:= []) of
        true -> nil;
        false ->
            xa_air_opt_loop_emit(
                al_cdr(Tc),
                "lv_cm",
                "b1",
                "l.le",
                [
                    al_car(Tc),
                    [
                        'imm-i',
                        case al_truthy(al_at(Iv, 2)) of
                            true -> 4194176;
                            false -> 524272
                        end
                    ]
                ],
                Fx
            )
    end,
    CAl = case (CTc =:= nil orelse CTc =:= []) of
        true -> nil;
        false -> case al_truthy(al_at(Iv, 2)) of
            true -> Ba = xa_air_opt_loop_emit(al_cdr(CTc), "lv_ba", "i64", "l.and", [al_car(B0), ['imm-i', 7]], Fx),
            xa_air_opt_loop_emit(al_cdr(Ba), "lv_bc", "b1", "l.eq", [al_car(Ba), ['imm-i', 0]], Fx);
            false -> al_cons(nil, al_cdr(CTc))
        end
    end,
    Ta = case (CAl =:= nil orelse CAl =:= []) of
        true -> nil;
        false -> xa_air_opt_lv_u8_chk_term(al_at(Spec, 1), Pr, al_car(B0), al_car(Lm1), Iv, Lp, Fx, Am, al_cdr(CAl))
    end,
    Tb = case (Ta =:= nil orelse Ta =:= []) of
        true -> nil;
        false ->
            xa_air_opt_lv_u8_chk_term(
                al_at(Spec, 2),
                Pr,
                al_car(B0),
                al_car(Lm1),
                Iv,
                Lp,
                Fx,
                Am,
                al_nth(4, Ta)
            )
    end,
    case (Tb =:= nil orelse Tb =:= []) of
        true -> nil;
        false ->
            Vty = [vec, "i32", 4],
            Vz = xa_air_opt_loop_emit(
                al_nth(4, Tb),
                "lv_vz",
                Vty,
                "v.broadcast",
                [['imm-type', Vty], ['imm-i', 0]],
                Fx
            ),
            Cs0 = (al_nth(3, Ta) ++ (al_nth(3, Tb) ++ al_cons(al_car(CTc), al_at(Pr, 0)))),
            All = xa_air_opt_loop_all(
                case al_null(al_car(CAl)) of
                    true -> Cs0;
                    false -> al_cons(al_car(CAl), Cs0)
                end,
                al_cdr(Vz),
                Fx
            ),
            Tk0 = al_at(al_cdr(All), 1),
            VbNm = xa_air_opt_loop_fresh_blk(al_at(Lp, 5), "_vb", 0, al_at(Fx, 1), Tk0),
            VeNm = xa_air_opt_loop_fresh_blk(al_at(Lp, 5), "_ve", 0, al_at(Fx, 1), al_put(Tk0, VbNm, true)),
            Tk1 = al_put(al_put(Tk0, VbNm, true), VeNm, true),
            VaN = xa_air_opt_licm_fresh("lv_va", "_", 0, al_at(Fx, 2), Tk1),
            Vh = xa_air_opt_lv_mk_vhdr(Lp, Iv, Fx, al_at(Pr, 1), [[VaN, Vty]], VbNm, VeNm, al_put(Tk1, VaN, true)),
            Vbody = xa_air_opt_lv_u8_sdot_body(
                VbNm,
                al_nth(1, Vh),
                al_nth(2, Vh),
                al_nth(3, Vh),
                al_nth(4, Vh),
                Ta,
                Tb,
                Iv,
                Fx,
                al_nth(5, Vh)
            ),
            Dps = xa_air_opt_loop_param_vars(al_at(Dk, 1), nil),
            Dterm = xa_air_mk_term(
                "br",
                [al_car(All), ['blk-ref', al_nth(1, Vh), (Dps ++ [al_car(Vz)])], ['blk-ref', al_at(Lp, 5), Dps]],
                nil,
                nil
            ),
            al_cons(xa_air_opt_loop_assemble(
    Fn,
    Fx,
    Lp,
    #{},
    [
        xa_air_opt_loop_disp_blk(Dk, al_cdr(All), Dterm),
        al_nth(0, Vh),
        al_car(Vbody),
        xa_air_opt_lv_u8_sdot_exit(VeNm, Lp, Spec, Fx, al_cdr(Vbody))
    ],
    al_at(Dk, 0)
), al_nth(1, Vh))
    end.

%% Builds the 16-wide `v.sdot` loop body block: returns `(blk . taken)`.
xa_air_opt_lv_u8_sdot_body(VbNm, VhNm, Hvars, Evars, Xv, Ta, Tb, Iv, Fx, Taken) ->
    Vbty = [vec, "i8", 16],
    Vty = [vec, "i32", 4],
    Ms0 = xa_air_opt_loop_ms(Taken),
    U = case al_truthy(al_at(Iv, 2)) of
        true -> xa_air_opt_loop_emit(Ms0, "lv_vu", "i64", "l.sar", [Xv, ['imm-i', 3]], Fx);
        false -> al_cons(Xv, Ms0)
    end,
    Oa = xa_air_opt_loop_emit(
        al_cdr(U),
        "lv_oa",
        "i64",
        "l.add",
        [
            al_car(U),
            case al_null(al_nth(1, Ta)) of
                true -> ['imm-i', 11];
                false -> al_nth(1, Ta)
            end
        ],
        Fx
    ),
    Ob = case (al_null(al_nth(1, Ta)) andalso al_null(al_nth(1, Tb))) of
        true -> Oa;
        false ->
            xa_air_opt_loop_emit(
                al_cdr(Oa),
                "lv_ob",
                "i64",
                "l.add",
                [
                    al_car(U),
                    case al_null(al_nth(1, Tb)) of
                        true -> ['imm-i', 11];
                        false -> al_nth(1, Tb)
                    end
                ],
                Fx
            )
    end,
    La0 = xa_air_opt_loop_emit(
        al_cdr(Ob),
        "lv_la",
        Vbty,
        "v.load",
        [['imm-type', Vbty], al_nth(0, Ta), al_car(Oa)],
        Fx
    ),
    La = case al_null(al_nth(2, Ta)) of
        true -> La0;
        false -> xa_air_opt_loop_emit(al_cdr(La0), "lv_ma", Vbty, "v.and", [al_car(La0), al_nth(2, Ta)], Fx)
    end,
    Lb0 = xa_air_opt_loop_emit(
        al_cdr(La),
        "lv_lb",
        Vbty,
        "v.load",
        [['imm-type', Vbty], al_nth(0, Tb), al_car(Ob)],
        Fx
    ),
    Lb = case al_null(al_nth(2, Tb)) of
        true -> Lb0;
        false -> xa_air_opt_loop_emit(al_cdr(Lb0), "lv_mb", Vbty, "v.and", [al_car(Lb0), al_nth(2, Tb)], Fx)
    end,
    Va2 = xa_air_opt_loop_emit(
        al_cdr(Lb),
        "lv_vd",
        Vty,
        "v.sdot",
        [al_nth(0, Evars), al_car(La), al_car(Lb)],
        Fx
    ),
    In = xa_air_opt_lv_step_iv(Xv, Iv, 16, al_cdr(Va2), Fx),
    Blk = xa_air_mk_blk(
        -1,
        VbNm,
        nil,
        xa_air_list_to_vec(lists:reverse(al_at(al_cdr(In), 0))),
        xa_air_opt_loop_jump(['blk-ref', VhNm, (xa_air_opt_lv_set_nth(Hvars, al_at(Iv, 0), al_car(In), 0, nil) ++ [al_car(Va2)])]),
        nil
    ),
    al_cons(Blk, al_at(al_cdr(In), 1)).

%% Builds the `v.sdot` horizontal reduction exit block jumping to the scalar remainder loop.
xa_air_opt_lv_u8_sdot_exit(VeNm, Lp, Spec, Fx, Taken) ->
    Vty = [vec, "i32", 4],
    Hps = xa_air_blk_params(al_at(al_at(Fx, 0), al_at(Lp, 0))),
    R = xa_air_opt_loop_name_vals(Hps, Fx, #{}, Taken),
    Eps0 = xa_air_opt_loop_ren_params(Hps, al_car(R), nil),
    Hvs = xa_air_opt_loop_param_vars(Eps0, nil),
    VaN = xa_air_opt_licm_fresh("lv_ea", "_", 0, al_at(Fx, 2), al_cdr(R)),
    Sm = xa_air_opt_lv_red4_i32([var, VaN], "l.add", xa_air_opt_loop_ms(al_put(al_cdr(R), VaN, true)), Fx),
    Aidx = al_at(Spec, 3),
    Comb = xa_air_opt_lv_add_acc(al_car(Sm), al_nth(Aidx, Hvs), al_at(Spec, 4), al_cdr(Sm), Fx),
    xa_air_mk_blk(
        -1,
        VeNm,
        (Eps0 ++ [[VaN, Vty]]),
        xa_air_list_to_vec(lists:reverse(al_at(al_cdr(Comb), 0))),
        xa_air_opt_loop_jump(['blk-ref', al_at(Lp, 5), xa_air_opt_lv_set_nth(Hvs, Aidx, al_car(Comb), 0, nil)]),
        nil
    ).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

