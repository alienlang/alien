% [Alien pure view (erlang) | 104 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_opt_lv_u8_idx_off/4, xa_air_opt_lv_u8_loadx_off/4, xa_air_opt_lv_u8_zext_off/5, xa_air_opt_lv_s8_term/5, xa_air_opt_lv_match_u8_mul/6, xa_air_opt_lv_u8_chk_off/10, xa_air_opt_lv_u8_chk_term/9, xa_air_opt_lv_emit_u8_sdot/5, xa_air_opt_lv_u8_sdot_body/10, xa_air_opt_lv_u8_sdot_exit/5, xa_air_opt_gvn_store_only_p/2, xa_air_opt_gvn_on_barrier/5, xa_air_opt_l_idx_disp_fn/1, xa_air_opt_l_ovf_cse_fn/1, xa_air_opt_l_fabs_fn/1, xa_air_opt_l_ubnd_fuse_fn/1, xa_air_opt_l_lut_bce_fn/1, xa_air_opt_l_o2_pre/1, xa_air_opt_l_o2_post/1, xa_air_opt_h_mv_attach_literals/2, xa_air_opt_h_mv_stamp_fns/1, xa_air_opt_h_mv_map_of/2, xa_air_opt_h_mv_seed_loop/3, xa_air_opt_h_mv_seed_fm/6]).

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

%% True when `op` with `attrs` is a plain non-safepoint memory store that cannot allocate, move objects, or run GC.
xa_air_opt_gvn_store_only_p(Op, Attrs) ->
    ((not al_truthy(xa_air_opt_gvn_special_attrs_p(Attrs))) andalso
        ((Op =:= "l.store") orelse (Op =:= "l.storex") orelse (Op =:= "v.store"))).

%% True when GVN key `k` remains valid across a plain non-safepoint store: all non-memory expressions (including
%% `l.val.bits` and `#` arithmetic), plus immutable length loads of proven `string` (offset 6) or packed vectors (offset 3).
% local
xa_air_opt_gvn_store_keep_p(K, Valtbl) ->
    case (not al_truthy(xa_air_opt_gvn_key_mem_p(K))) of
        true -> true;
        false -> case ((al_len(K) > 17) andalso al_truthy(string_eq_at(K, 0, "l.load:var:6:i64:"))) of
            true -> xa_air_opt_licm_str_kind_p(xa_air_v_val_facts(al_sub(K, 17, al_len(K)), Valtbl));
            false -> case ((al_len(K) > 17) andalso al_truthy(string_eq_at(K, 0, "l.load:var:3:i64:"))) of
                true -> xa_air_opt_licm_pvec_kind_p(xa_air_v_val_facts(al_sub(K, 17, al_len(K)), Valtbl));
                false -> nil
            end
        end
    end.

%% True when every key of `ks` survives a plain store, letting the caller reuse `av` without allocation.
% local
xa_air_opt_gvn_store_all_p(Ks, Valtbl) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false -> case al_truthy(xa_air_opt_gvn_store_keep_p(al_car(Ks), Valtbl)) of
            true -> xa_air_opt_gvn_store_all_p(al_cdr(Ks), Valtbl);
            false -> nil
        end
    end.

%% Rebuilds a GVN pmap keeping only keys that survive a plain non-safepoint store.
% local
xa_air_opt_gvn_store_rebuild(Ks, Src, Valtbl, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            Keep = xa_air_opt_gvn_store_keep_p(K, Valtbl),
            xa_air_opt_gvn_store_rebuild(
                al_cdr(Ks),
                Src,
                Valtbl,
                case al_truthy(Keep) of
                    true -> xa_air_opt_pmap_put(Acc, K, maps:get(K, Src, nil));
                    false -> Acc
                end
            )
    end.

%% Handles a GVN barrier in `xa-air-opt-gvn-insts`: on `-O2` AIR-L (`vctx` non-nil) plain stores keep pure scalar and
%% immutable length keys; calls, allocations, write-barrier stores, and `-O1`/AIR-H keep the full barrier filter.
xa_air_opt_gvn_on_barrier(Op, Attrs, Av, Vctx, Valtbl) ->
    case ((not (Vctx =:= nil orelse Vctx =:= [])) andalso
        al_truthy(xa_air_opt_gvn_store_only_p(Op, Attrs))) of
        true ->
            M = al_at(Av, 0),
            Ks = maps:keys(M),
            case al_truthy(xa_air_opt_gvn_store_all_p(Ks, Valtbl)) of
                true -> Av;
                false ->
                    Pm = xa_air_opt_gvn_store_rebuild(Ks, M, Valtbl, xa_air_opt_pmap_empty()),
                    al_vec([al_at(Pm, 0), al_at(Pm, 1), al_at(Pm, 2), xa_air_opt_gvn_av_safe(Av)])
            end;
        false -> xa_air_opt_gvn_filter_pure(Av)
    end.

%% Extracts `(root-var . delta)` when `ins` is `(= (d i64) (l.add/l.sub (var x) (imm-i k)))`, flattening `add-m` chains.
% local
xa_air_opt_l_idx_add_entry(Op, Args, AddM) ->
    case (not ((is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_null(al_cdr(al_cdr(Args))))) of
        true -> nil;
        false ->
            A0 = al_nth(0, Args),
            A1 = al_nth(1, Args),
            T0 = xa_air_v_op_tag(A0),
            T1 = xa_air_v_op_tag(A1),
            Pair = case ((Op =:= "l.add") andalso (T0 =:= var) andalso (T1 =:= 'imm-i')) of
                true -> al_cons(xa_air_v_op_arg1(A0), xa_air_v_op_arg1(A1));
                false -> case ((Op =:= "l.add") andalso (T0 =:= 'imm-i') andalso (T1 =:= var)) of
                    true -> al_cons(xa_air_v_op_arg1(A1), xa_air_v_op_arg1(A0));
                    false -> case ((Op =:= "l.sub") andalso (T0 =:= var) andalso (T1 =:= 'imm-i')) of
                        true -> K = xa_air_v_op_arg1(A1),
                        case (is_number(K) andalso (not is_float(K)) andalso al_truthy(xa_air_l_fixnum_fits(K))) of
                            true -> al_cons(xa_air_v_op_arg1(A0), (0 - K));
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end,
            case ((Pair =:= nil orelse Pair =:= []) orelse
                (not is_number(al_cdr(Pair))) orelse
                is_float(al_cdr(Pair)) orelse
                (not al_truthy(xa_air_l_fixnum_fits(al_cdr(Pair))))) of
                true -> nil;
                false ->
                    Prev = maps:get(al_car(Pair), AddM, nil),
                    case (Prev =:= nil orelse Prev =:= []) of
                        true -> Pair;
                        false ->
                            Sum = (al_cdr(Prev) + al_cdr(Pair)),
                            case al_truthy(xa_air_l_fixnum_fits(Sum)) of
                                true -> al_cons(al_car(Prev), Sum);
                                false -> Pair
                            end
                    end
            end
    end.

%% Folds `(l.loadx (type T) base (l.add x k) sc [d])` into `(l.loadx (type T) base x sc (d + k*sc))` when disp is 0..4095.
% local
xa_air_opt_l_idx_fold_loadx(Ins, Args, AddM) ->
    N = xa_list_len(Args),
    case ((N < 4) orelse
        (N > 5) orelse
        (not (xa_air_v_op_tag(al_nth(0, Args)) =:= 'imm-type')) orelse
        (not (xa_air_v_op_tag(al_nth(2, Args)) =:= var)) orelse
        (not (xa_air_v_op_tag(al_nth(3, Args)) =:= 'imm-i'))) of
        true -> nil;
        false ->
            Hit = maps:get(xa_air_v_op_arg1(al_nth(2, Args)), AddM, nil),
            Sc = xa_air_v_op_arg1(al_nth(3, Args)),
            D = case (N =:= 4) of
                true -> 0;
                false -> case (xa_air_v_op_tag(al_nth(4, Args)) =:= 'imm-i') of
                    true -> xa_air_v_op_arg1(al_nth(4, Args));
                    false -> nil
                end
            end,
            case ((Hit =:= nil orelse Hit =:= []) orelse
                (D =:= nil orelse D =:= []) orelse
                (not is_number(Sc)) orelse
                (not is_number(D)) orelse
                is_float(D) orelse
                (not ((Sc =:= 1) orelse (Sc =:= 2) orelse (Sc =:= 4) orelse (Sc =:= 8)))) of
                true -> nil;
                false ->
                    Nd = (D + (al_cdr(Hit) * Sc)),
                    case ((Nd >= 0) andalso (Nd =< 4095)) of
                        true ->
                            xa_air_mk_inst(
                                xa_air_inst_dsts(Ins),
                                "l.loadx",
                                [al_nth(0, Args), al_nth(1, Args), [var, al_car(Hit)], al_nth(3, Args), ['imm-i', Nd]],
                                xa_air_inst_facts(Ins),
                                xa_air_inst_src(Ins),
                                xa_air_inst_attrs(Ins)
                            );
                        false -> nil
                    end
            end
    end.

%% Folds `(l.storex (type T) base (l.add x k) sc [d] val)` into `(l.storex (type T) base x sc (d + k*sc) val)`.
% local
xa_air_opt_l_idx_fold_storex(Ins, Args, AddM) ->
    N = xa_list_len(Args),
    case ((N < 5) orelse
        (N > 6) orelse
        (not (xa_air_v_op_tag(al_nth(0, Args)) =:= 'imm-type')) orelse
        (not (xa_air_v_op_tag(al_nth(2, Args)) =:= var)) orelse
        (not (xa_air_v_op_tag(al_nth(3, Args)) =:= 'imm-i'))) of
        true -> nil;
        false ->
            Hit = maps:get(xa_air_v_op_arg1(al_nth(2, Args)), AddM, nil),
            Sc = xa_air_v_op_arg1(al_nth(3, Args)),
            D = case (N =:= 5) of
                true -> 0;
                false -> case (xa_air_v_op_tag(al_nth(4, Args)) =:= 'imm-i') of
                    true -> xa_air_v_op_arg1(al_nth(4, Args));
                    false -> nil
                end
            end,
            Vop = case (N =:= 6) of
                true -> al_nth(5, Args);
                false -> al_nth(4, Args)
            end,
            case ((Hit =:= nil orelse Hit =:= []) orelse
                (D =:= nil orelse D =:= []) orelse
                (not is_number(Sc)) orelse
                (not is_number(D)) orelse
                is_float(D) orelse
                (not ((Sc =:= 1) orelse (Sc =:= 2) orelse (Sc =:= 4) orelse (Sc =:= 8)))) of
                true -> nil;
                false ->
                    Nd = (D + (al_cdr(Hit) * Sc)),
                    case ((Nd >= 0) andalso (Nd =< 4095)) of
                        true ->
                            xa_air_mk_inst(
                                nil,
                                "l.storex",
                                [al_nth(0, Args), al_nth(1, Args), [var, al_car(Hit)], al_nth(3, Args), ['imm-i', Nd], Vop],
                                xa_air_inst_facts(Ins),
                                xa_air_inst_src(Ins),
                                xa_air_inst_attrs(Ins)
                            );
                        false -> nil
                    end
            end
    end.

%% Rewrites one block's indexed loads and stores without crossing any safepoint barrier.
% local
% -spec xa_air_opt_l_idx_insts(list(), integer(), integer(), any(), any(), any()) -> any().
xa_air_opt_l_idx_insts(Insts, I, N, AddM, Acc, Chg) ->
    case (I >= N) of
        true ->
            al_cons(case al_truthy(Chg) of
    true -> xa_air_list_to_vec(lists:reverse(Acc));
    false -> Insts
end, Chg);
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            Attrs = xa_air_inst_attrs(Ins),
            Dsts = xa_air_inst_dsts(Ins),
            Rw = case (al_len(AddM) =:= 0) of
                true -> nil;
                false -> case (Op =:= "l.loadx") of
                    true -> xa_air_opt_l_idx_fold_loadx(Ins, Args, AddM);
                    false -> case (Op =:= "l.storex") of
                        true -> xa_air_opt_l_idx_fold_storex(Ins, Args, AddM);
                        false -> nil
                    end
                end
            end,
            Ins1 = case (Rw =:= nil orelse Rw =:= []) of
                true -> Ins;
                false -> Rw
            end,
            Chg1 = case Chg of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    (not (Rw =:= nil orelse Rw =:= []))
            end,
            Nacc = case al_truthy(Chg) of
                true -> al_cons(Ins1, Acc);
                false -> case (not (Rw =:= nil orelse Rw =:= [])) of
                    true -> al_cons(Ins1, xa_air_opt_gvn_prefix(Insts, 0, I, nil));
                    false -> nil
                end
            end,
            Nadd = case ((Op =:= "h.arena.exit") orelse
                (al_truthy(xa_air_opt_gvn_barrier_p(Op, Attrs)) andalso
                    (not al_truthy(xa_air_opt_gvn_store_only_p(Op, Attrs))))) of
                true -> #{};
                false -> case (((Op =:= "l.add") orelse (Op =:= "l.sub")) andalso
                    (is_list(Dsts) andalso Dsts =/= []) andalso
                    al_null(al_cdr(Dsts)) andalso
                    (xa_air_v_dst_type(al_car(Dsts)) =:= "i64")) of
                    true -> E = xa_air_opt_l_idx_add_entry(Op, Args, AddM),
                    case (E =:= nil orelse E =:= []) of
                        true -> AddM;
                        false -> al_put(AddM, xa_air_v_dst_name(al_car(Dsts)), E)
                    end;
                    false -> AddM
                end
            end,
            xa_air_opt_l_idx_insts(Insts, al_wrap((I + 1)), N, Nadd, Nacc, Chg1)
    end.

%% Applies `xa-air-opt-l-idx-insts` across blocks `b..nb-1`, returning `(blocks . changed)`.
% local
% -spec xa_air_opt_l_idx_blks(list(), integer(), integer(), any(), any()) -> any().
xa_air_opt_l_idx_blks(Blocks, B, Nb, Acc, Chg) ->
    case (B >= Nb) of
        true ->
            al_cons(case al_truthy(Chg) of
    true -> xa_air_list_to_vec(lists:reverse(Acc));
    false -> Blocks
end, Chg);
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            R = xa_air_opt_l_idx_insts(Insts, 0, al_len(Insts), #{}, nil, nil),
            Nblk = case al_truthy(al_cdr(R)) of
                true ->
                    xa_air_mk_blk(
                        xa_air_blk_id(Blk),
                        xa_air_blk_name(Blk),
                        xa_air_blk_params(Blk),
                        al_car(R),
                        xa_air_blk_term(Blk),
                        xa_air_blk_attrs(Blk)
                    );
                false -> Blk
            end,
            xa_air_opt_l_idx_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                al_cons(Nblk, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_cdr(R) end
            )
    end.

%% Post-loop `-O2` pass folding intra-block `(l.add x k)` offsets directly into `l.loadx`/`l.storex` displacements.
xa_air_opt_l_idx_disp_fn(Fn) ->
    case (not al_truthy(xa_air_opt_loop_enabled_p(Fn))) of
        true -> Fn;
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            R = xa_air_opt_l_idx_blks(Blocks, 0, al_len(Blocks), nil, nil),
            case (not al_truthy(al_cdr(R))) of
                true -> Fn;
                false -> xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(Fn, al_car(R), xa_air_fn_blkidx(Fn)))
            end
    end.

%% True when `insts[i..n)` contains an overflow-checked arithmetic op (`l.add.ovf`, `l.sub.ovf`, `l.mul.ovf`).
% local
% -spec xa_air_opt_l_has_ovf_p(list(), integer(), integer()) -> any().
xa_air_opt_l_has_ovf_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(al_at(Insts, I))),
            case ((Op =:= "l.add.ovf") orelse (Op =:= "l.sub.ovf") orelse (Op =:= "l.mul.ovf")) of
                true -> true;
                false -> xa_air_opt_l_has_ovf_p(Insts, al_wrap((I + 1)), N)
            end
    end.

%% Canonical string representation of one scalar operand (`var` or `imm-i`) for intra-block CSE keys, else nil.
% local
xa_air_opt_l_ovf_op_str(Opnd) ->
    Tg = xa_air_v_op_tag(Opnd),
    case (Tg =:= var) of
        true -> ("v:" ++ xa_air_v_op_arg1(Opnd));
        false -> case (Tg =:= 'imm-i') of
            true -> ("i:" ++ al_str(xa_air_v_op_arg1(Opnd)));
            false -> case (Tg =:= 'imm-type') of
                true -> ("t:" ++ al_str(xa_air_v_op_arg1(Opnd)));
                false -> nil
            end
        end
    end.

%% Lexicographic `a > b` over strings in pure Stage-0 Lisp for canonicalizing commutative CSE keys.
% local
% -spec xa_air_opt_l_ovf_str_gt_loop(string(), string(), integer(), integer(), integer()) -> boolean().
xa_air_opt_l_ovf_str_gt_loop(A, B, I, Na, Nb) ->
    case (I >= Na) of
        true -> nil;
        false -> case (I >= Nb) of
            true -> true;
            false -> Ca = al_at(A, I),
            Cb = al_at(B, I),
            case (Ca > Cb) of
                true -> true;
                false -> case (Ca < Cb) of
                    true -> nil;
                    false -> xa_air_opt_l_ovf_str_gt_loop(A, B, al_wrap((I + 1)), Na, Nb)
                end
            end
        end
    end.

%% Builds a canonical key for a 1- or 2-arg pure op, ordering commutative operands lexicographically.
% local
xa_air_opt_l_ovf_key(Op, Args, CommP) ->
    case (not (is_list(Args) andalso Args =/= [])) of
        true -> nil;
        false -> case al_null(al_cdr(Args)) of
            true -> S0 = xa_air_opt_l_ovf_op_str(al_car(Args)),
            case (S0 =:= nil orelse S0 =:= []) of
                true -> nil;
                false -> (Op ++ "|" ++ S0)
            end;
            false -> case al_null(al_cdr(al_cdr(Args))) of
                true -> S0_1 = xa_air_opt_l_ovf_op_str(al_nth(0, Args)),
                S1 = xa_air_opt_l_ovf_op_str(al_nth(1, Args)),
                case ((S0_1 =:= nil orelse S0_1 =:= []) orelse (S1 =:= nil orelse S1 =:= [])) of
                    true -> nil;
                    false -> case (al_truthy(CommP) andalso
                        al_truthy(xa_air_opt_l_ovf_str_gt_loop(S0_1, S1, 0, al_len(S0_1), al_len(S1)))) of
                        true -> (Op ++ "|" ++ S1 ++ "|" ++ S0_1);
                        false -> (Op ++ "|" ++ S0_1 ++ "|" ++ S1)
                    end
                end;
                false -> nil
            end
        end
    end.

%% Merges two small variable sets (maps `v -> t`) up to cap 48 for `l.and`/`l.or` idempotence tracking.
% local
xa_air_opt_l_ovf_set_merge(Ks, M, Cap) ->
    case ((Ks =:= nil orelse Ks =:= []) orelse (al_len(M) >= Cap)) of
        true -> M;
        false -> xa_air_opt_l_ovf_set_merge(al_cdr(Ks), al_put(M, al_car(Ks), true), Cap)
    end.

%% Returns the combined operand set of `(op va vb)` for associative/idempotent `l.and` or `l.or`.
% local
xa_air_opt_l_ovf_chain_set(Va, Vb, Cm) ->
    Sa = maps:get(Va, Cm, nil),
    Sb = maps:get(Vb, Cm, nil),
    M0 = al_put(al_put(case (Sa =:= nil orelse Sa =:= []) of
    true -> #{};
    false -> Sa
end, Va, true), Vb, true),
    case (Sb =:= nil orelse Sb =:= []) of
        true -> M0;
        false -> xa_air_opt_l_ovf_set_merge(maps:keys(Sb), M0, 48)
    end.

%% Checks whether `(l.and va vb)` or `(l.or va vb)` is redundant with an operand already folded into the chain.
% local
xa_air_opt_l_ovf_idemp(A0, A1, Cm) ->
    case ((xa_air_v_op_tag(A0) =:= var) andalso (xa_air_v_op_tag(A1) =:= var)) of
        true ->
            Va = xa_air_v_op_arg1(A0),
            Vb = xa_air_v_op_arg1(A1),
            Sa = maps:get(Va, Cm, nil),
            Sb = maps:get(Vb, Cm, nil),
            case (Va =:= Vb) of
                true -> A0;
                false -> case ((not (Sa =:= nil orelse Sa =:= [])) andalso maps:is_key(Vb, Sa)) of
                    true -> A0;
                    false -> case ((not (Sb =:= nil orelse Sb =:= [])) andalso maps:is_key(Va, Sb)) of
                        true -> A1;
                        false -> nil
                    end
                end
            end;
        false -> nil
    end.

%% Classifies pure 1-result ops eligible for intra-block CSE alongside `*.ovf` dispatch deduplication.
% local
xa_air_opt_l_ovf_pure_comm(Op) ->
    case ((Op =:= "l.add") orelse
        (Op =:= "l.mul") orelse
        (Op =:= "l.and") orelse
        (Op =:= "l.or") orelse
        (Op =:= "l.eq") orelse
        (Op =:= "l.ne")) of
        true -> comm;
        false -> case ((Op =:= "l.zext") orelse
            (Op =:= "l.sub") orelse
            (Op =:= "l.lt") orelse
            (Op =:= "l.le") orelse
            (Op =:= "l.gt") orelse
            (Op =:= "l.ge") orelse
            (Op =:= "l.ult") orelse
            (Op =:= "l.ule") orelse
            (Op =:= "l.ugt") orelse
            (Op =:= "l.uge") orelse
            (Op =:= "l.sar") orelse
            (Op =:= "l.shl")) of
            true -> ord;
            false -> nil
        end
    end.

%% Deduplicates 2-result `*.ovf`, 1-result pure ops, and redundant `l.and`/`l.or` chain ops inside one block.
% local
% -spec xa_air_opt_l_ovf_insts(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_ovf_insts(Insts, I, N, Subst, OvfM, PureM, AndM, OrM, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Insts
                end,
                Subst,
                Chg
            ];
        false ->
            Orig = al_at(Insts, I),
            Ins = case (al_len(Subst) =:= 0) of
                true -> Orig;
                false -> xa_air_opt_subst_inst(Orig, Subst)
            end,
            SubChg = (not (Ins =:= Orig)),
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            Dsts = xa_air_inst_dsts(Ins),
            Attrs = xa_air_inst_attrs(Ins),
            NaccKeep = case al_truthy(Chg) of
                true -> al_cons(Ins, Acc);
                false -> case al_truthy(SubChg) of
                    true -> al_cons(Ins, xa_air_opt_gvn_prefix(Insts, 0, I, nil));
                    false -> nil
                end
            end,
            ChgKeep = case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> SubChg end,
            case ((Op =:= "h.arena.exit") orelse
                (al_truthy(xa_air_opt_gvn_barrier_p(Op, Attrs)) andalso
                    (not al_truthy(xa_air_opt_gvn_store_only_p(Op, Attrs))))) of
                true -> xa_air_opt_l_ovf_insts(Insts, al_wrap((I + 1)), N, Subst, #{}, #{}, #{}, #{}, NaccKeep, ChgKeep);
                false -> case ((Attrs =:= nil orelse Attrs =:= []) andalso
                    ((Op =:= "l.add.ovf") orelse (Op =:= "l.sub.ovf") orelse (Op =:= "l.mul.ovf")) andalso
                    (is_list(Dsts) andalso Dsts =/= []) andalso
                    al_pairp(al_cdr(Dsts)) andalso
                    al_null(al_cdr(al_cdr(Dsts)))) of
                    true -> K = xa_air_opt_l_ovf_key(Op, Args, (not (Op =:= "l.sub.ovf"))),
                    Hit = case (K =:= nil orelse K =:= []) of
                        true -> nil;
                        false -> maps:get(K, OvfM, nil)
                    end,
                    D0 = xa_air_v_dst_name(al_nth(0, Dsts)),
                    D1 = xa_air_v_dst_name(al_nth(1, Dsts)),
                    case (not (Hit =:= nil orelse Hit =:= [])) of
                        true ->
                            xa_air_opt_l_ovf_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                al_put(al_put(Subst, D0, [var, al_car(Hit)]), D1, [var, al_cdr(Hit)]),
                                OvfM,
                                PureM,
                                AndM,
                                OrM,
                                case al_truthy(Chg) of
                                    true -> Acc;
                                    false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                end,
                                true
                            );
                        false ->
                            xa_air_opt_l_ovf_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                Subst,
                                case (K =:= nil orelse K =:= []) of
                                    true -> OvfM;
                                    false -> al_put(OvfM, K, al_cons(D0, D1))
                                end,
                                PureM,
                                AndM,
                                OrM,
                                NaccKeep,
                                ChgKeep
                            )
                    end;
                    false -> case ((Attrs =:= nil orelse Attrs =:= []) andalso
                        (is_list(Dsts) andalso Dsts =/= []) andalso
                        al_null(al_cdr(Dsts))) of
                        true -> D0_1 = xa_air_v_dst_name(al_car(Dsts)),
                        IsAnd = ((Op =:= "l.and") andalso (is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))),
                        IsOr = ((Op =:= "l.or") andalso (is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))),
                        Idemp = case al_truthy(IsAnd) of
                            true -> xa_air_opt_l_ovf_idemp(al_nth(0, Args), al_nth(1, Args), AndM);
                            false -> case al_truthy(IsOr) of
                                true -> xa_air_opt_l_ovf_idemp(al_nth(0, Args), al_nth(1, Args), OrM);
                                false -> nil
                            end
                        end,
                        Pk = case (not (Idemp =:= nil orelse Idemp =:= [])) of
                            true -> nil;
                            false -> xa_air_opt_l_ovf_pure_comm(Op)
                        end,
                        K_1 = case (Pk =:= nil orelse Pk =:= []) of
                            true -> nil;
                            false -> xa_air_opt_l_ovf_key(Op, Args, (Pk =:= comm))
                        end,
                        Hit_1 = case (K_1 =:= nil orelse K_1 =:= []) of
                            true -> nil;
                            false -> maps:get(K_1, PureM, nil)
                        end,
                        case (not (Idemp =:= nil orelse Idemp =:= [])) of
                            true -> xa_air_opt_l_ovf_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                al_put(Subst, D0_1, Idemp),
                                OvfM,
                                PureM,
                                AndM,
                                OrM,
                                case al_truthy(Chg) of
                                    true -> Acc;
                                    false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                end,
                                true
                            );
                            false -> case (not (Hit_1 =:= nil orelse Hit_1 =:= [])) of
                                true -> xa_air_opt_l_ovf_insts(
                                    Insts,
                                    al_wrap((I + 1)),
                                    N,
                                    al_put(Subst, D0_1, [var, Hit_1]),
                                    OvfM,
                                    PureM,
                                    AndM,
                                    OrM,
                                    case al_truthy(Chg) of
                                        true -> Acc;
                                        false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
                                    end,
                                    true
                                );
                                false -> Npure = case (K_1 =:= nil orelse K_1 =:= []) of
                                    true -> PureM;
                                    false -> al_put(PureM, K_1, D0_1)
                                end,
                                Nand = case (al_truthy(IsAnd) andalso
                                    (xa_air_v_op_tag(al_nth(0, Args)) =:= var) andalso
                                    (xa_air_v_op_tag(al_nth(1, Args)) =:= var)) of
                                    true ->
                                        al_put(AndM, D0_1, xa_air_opt_l_ovf_chain_set(
    xa_air_v_op_arg1(al_nth(0, Args)),
    xa_air_v_op_arg1(al_nth(1, Args)),
    AndM
));
                                    false -> AndM
                                end,
                                Nor = case (al_truthy(IsOr) andalso
                                    (xa_air_v_op_tag(al_nth(0, Args)) =:= var) andalso
                                    (xa_air_v_op_tag(al_nth(1, Args)) =:= var)) of
                                    true ->
                                        al_put(OrM, D0_1, xa_air_opt_l_ovf_chain_set(
    xa_air_v_op_arg1(al_nth(0, Args)),
    xa_air_v_op_arg1(al_nth(1, Args)),
    OrM
));
                                    false -> OrM
                                end,
                                xa_air_opt_l_ovf_insts(Insts, al_wrap((I + 1)), N, Subst, OvfM, Npure, Nand, Nor, NaccKeep, ChgKeep)
                            end
                        end;
                        false -> xa_air_opt_l_ovf_insts(Insts, al_wrap((I + 1)), N, Subst, OvfM, PureM, AndM, OrM, NaccKeep, ChgKeep)
                    end
                end
            end
    end.

%% Walks blocks `b..nb-1`, running `xa-air-opt-l-ovf-insts` on any block that contains a `*.ovf` instruction.
% local
% -spec xa_air_opt_l_ovf_blks(list(), integer(), integer(), any(), any(), any()) -> any().
xa_air_opt_l_ovf_blks(Blocks, B, Nb, Gsubst, Acc, Chg) ->
    case (B >= Nb) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Blocks
                end,
                Gsubst,
                Chg
            ];
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Ni = al_len(Insts),
            case (not al_truthy(xa_air_opt_l_has_ovf_p(Insts, 0, Ni))) of
                true -> xa_air_opt_l_ovf_blks(Blocks, al_wrap((B + 1)), Nb, Gsubst, al_cons(Blk, Acc), Chg);
                false ->
                    R = xa_air_opt_l_ovf_insts(Insts, 0, Ni, Gsubst, #{}, #{}, #{}, #{}, nil, nil),
                    Nsubst = al_nth(1, R),
                    Term0 = xa_air_blk_term(Blk),
                    Nterm = case (al_len(Nsubst) =:= 0) of
                        true -> Term0;
                        false -> xa_air_opt_subst_term(Term0, Nsubst)
                    end,
                    Bchg = case al_nth(2, R) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            (not (Nterm =:= Term0))
                    end,
                    Nblk = case al_truthy(Bchg) of
                        true ->
                            xa_air_mk_blk(
                                xa_air_blk_id(Blk),
                                xa_air_blk_name(Blk),
                                xa_air_blk_params(Blk),
                                al_nth(0, R),
                                Nterm,
                                xa_air_blk_attrs(Blk)
                            );
                        false -> Blk
                    end,
                    xa_air_opt_l_ovf_blks(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        Nsubst,
                        al_cons(Nblk, Acc),
                        case Chg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Bchg end
                    )
            end
    end.

%% Post-loop `-O2` pass deduplicating 2-result `*.ovf` arithmetic and redundant `l.and`/`l.or` chains in dispatch blocks.
xa_air_opt_l_ovf_cse_fn(Fn) ->
    case (not al_truthy(xa_air_opt_loop_enabled_p(Fn))) of
        true -> Fn;
        false ->
            Blocks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blocks),
            R = xa_air_opt_l_ovf_blks(Blocks, 0, Nb, #{}, nil, nil),
            case (not al_truthy(al_nth(2, R))) of
                true -> Fn;
                false ->
                    B1 = al_nth(0, R),
                    Gs = al_nth(1, R),
                    B2 = case (al_len(Gs) > 0) of
                        true -> xa_air_opt_apply_subst_blks(B1, 0, Nb, Gs, nil);
                        false -> B1
                    end,
                    xa_air_opt_dce_fn(xa_air_opt_rebuild_fn_bi(Fn, B2, xa_air_fn_blkidx(Fn)))
            end
    end.

%% True when any block of `blocks[b..nb)` contains an `l.fcmp` instruction (fast gate for `xa-air-opt-l-fabs-fn`).
% local
% -spec xa_air_opt_l_fabs_has_fcmp_p(list(), integer(), integer()) -> any().
xa_air_opt_l_fabs_has_fcmp_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            case al_truthy(xa_air_opt_l_fabs_insts_fcmp_p(Insts, 0, al_len(Insts))) of
                true -> true;
                false -> xa_air_opt_l_fabs_has_fcmp_p(Blocks, al_wrap((B + 1)), Nb)
            end
    end.

%% True when `insts[i..n)` contains an `l.fcmp` instruction.
% local
% -spec xa_air_opt_l_fabs_insts_fcmp_p(list(), integer(), integer()) -> any().
xa_air_opt_l_fabs_insts_fcmp_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false -> case (xa_air_opt_licm_opstr(xa_air_inst_op(al_at(Insts, I))) =:= "l.fcmp") of
            true -> true;
            false -> xa_air_opt_l_fabs_insts_fcmp_p(Insts, al_wrap((I + 1)), N)
        end
    end.

%% True when `op` is a `var` defined by `(l.bitcast (type f64) (i 0))` (exact IEEE-754 +0.0).
% local
xa_air_opt_l_fabs_zero_p(Op, Valtbl, Blocks) ->
    case (not (xa_air_v_op_tag(Op) =:= var)) of
        true -> nil;
        false ->
            Ins = xa_air_opt_l_kgf_def(xa_air_v_op_arg1(Op), Valtbl, Blocks),
            case (not (Ins =:= nil orelse Ins =:= [])) of
                true ->
                    case (xa_air_opt_licm_opstr(xa_air_inst_op(Ins)) =:= "l.bitcast") of
                        true ->
                            begin
                                As = xa_air_inst_args(Ins),
                                ((is_list(As) andalso As =/= []) andalso
                                    al_pairp(al_cdr(As)) andalso
                                    al_null(al_cdr(al_cdr(As))) andalso
                                    (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                                    (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= "f64") andalso
                                    (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') andalso
                                    (xa_air_v_op_arg1(al_nth(1, As)) =:= 0))
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Returns `(x-var z-var)` when `ins` is `(= (c b1) (l.fcmp (sym pred) (var x) (var z)))` with `z == +0.0`.
% local
xa_air_opt_l_fabs_match_cmp(Ins, Pred, Valtbl, Blocks) ->
    case ((Ins =:= nil orelse Ins =:= []) orelse
        (not (xa_air_opt_licm_opstr(xa_air_inst_op(Ins)) =:= "l.fcmp"))) of
        true -> nil;
        false ->
            As = xa_air_inst_args(Ins),
            case ((is_list(As) andalso As =/= []) andalso
                al_pairp(al_cdr(As)) andalso
                al_pairp(al_cdr(al_cdr(As))) andalso
                (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-sym') andalso
                (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= Pred) andalso
                (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                al_truthy(xa_air_opt_l_fabs_zero_p(al_nth(2, As), Valtbl, Blocks))) of
                true -> al_cons(xa_air_v_op_arg1(al_nth(1, As)), xa_air_v_op_arg1(al_nth(2, As)));
                false -> nil
            end
    end.

%% True when `ins` is `(= (nx f64) (l.fsub (var z) (var x)))`, returning `nx` or nil.
% local
xa_air_opt_l_fabs_fsub_dst(Ins, X, Z) ->
    case ((Ins =:= nil orelse Ins =:= []) orelse
        (not (xa_air_opt_licm_opstr(xa_air_inst_op(Ins)) =:= "l.fsub"))) of
        true -> nil;
        false ->
            As = xa_air_inst_args(Ins),
            Ds = xa_air_inst_dsts(Ins),
            case ((is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                (is_list(As) andalso As =/= []) andalso
                al_pairp(al_cdr(As)) andalso
                (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(0, As)) =:= Z) andalso
                (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                (xa_air_v_op_arg1(al_nth(1, As)) =:= X)) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> nil
            end
    end.

%% True when `ins` is `(= (nv val) (h.const nil))`, returning `nv` or nil.
% local
xa_air_opt_l_fabs_nil_dst(Ins) ->
    case ((Ins =:= nil orelse Ins =:= []) orelse
        (not (xa_air_opt_licm_opstr(xa_air_inst_op(Ins)) =:= "h.const"))) of
        true -> nil;
        false ->
            As = xa_air_inst_args(Ins),
            Ds = xa_air_inst_dsts(Ins),
            case ((is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                (is_list(As) andalso As =/= []) andalso
                (xa_air_v_op_tag(al_car(As)) =:= 'imm-nil')) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> nil
            end
    end.

%% Returns index where `xs` equals `(var vx)` and `ys` equals `(var vy)` with all other elements equal, else -1.
% local
% -spec xa_air_opt_l_fabs_diff_pos(any(), any(), any(), any(), integer(), integer()) -> integer().
xa_air_opt_l_fabs_diff_pos(Xs, Ys, Vx, Vy, I, Pos) ->
    case ((Xs =:= nil orelse Xs =:= []) andalso (Ys =:= nil orelse Ys =:= [])) of
        true -> Pos;
        false -> case ((Xs =:= nil orelse Xs =:= []) orelse (Ys =:= nil orelse Ys =:= [])) of
            true -> -1;
            false -> case (al_car(Xs) =:= al_car(Ys)) of
                true -> xa_air_opt_l_fabs_diff_pos(al_cdr(Xs), al_cdr(Ys), Vx, Vy, al_wrap((I + 1)), Pos);
                false -> case ((Pos < 0) andalso (al_car(Xs) =:= [var, Vx]) andalso (al_car(Ys) =:= [var, Vy])) of
                    true -> xa_air_opt_l_fabs_diff_pos(al_cdr(Xs), al_cdr(Ys), Vx, Vy, al_wrap((I + 1)), I);
                    false -> -1
                end
            end
        end
    end.

%% Replaces element `pos` of list `xs` with `nv`.
% local
% -spec xa_air_opt_l_fabs_set_nth(any(), integer(), any(), integer(), any()) -> any().
xa_air_opt_l_fabs_set_nth(Xs, Pos, Nv, I, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_l_fabs_set_nth(
                al_cdr(Xs),
                Pos,
                Nv,
                al_wrap((I + 1)),
                al_cons(case (I =:= Pos) of
                    true -> Nv;
                    false -> al_car(Xs)
                end, Acc)
            )
    end.

%% True when operand list `ops` references variable `vn` (directly, not inside blk-refs).
% local
xa_air_opt_l_fabs_ops_has_p(Ops, Vn) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> nil;
        false -> case ((xa_air_v_op_tag(al_car(Ops)) =:= var) andalso (xa_air_v_op_arg1(al_car(Ops)) =:= Vn)) of
            true -> true;
            false -> xa_air_opt_l_fabs_ops_has_p(al_cdr(Ops), Vn)
        end
    end.

%% Collects target block parameter names that receive `vn` across `blk-ref` args in `ops`, or `'bad` on non-f64/other use.
% local
xa_air_opt_l_fabs_bref_targets(Bargs, Params, Vn, Acc) ->
    case ((Bargs =:= nil orelse Bargs =:= []) orelse (Params =:= nil orelse Params =:= [])) of
        true -> Acc;
        false -> case ((xa_air_v_op_tag(al_car(Bargs)) =:= var) andalso (xa_air_v_op_arg1(al_car(Bargs)) =:= Vn)) of
            true -> case (xa_air_v_param_type(al_car(Params)) =:= "f64") of
                true ->
                    xa_air_opt_l_fabs_bref_targets(
                        al_cdr(Bargs),
                        al_cdr(Params),
                        Vn,
                        al_cons(xa_air_v_param_name(al_car(Params)), Acc)
                    );
                false -> bad
            end;
            false -> xa_air_opt_l_fabs_bref_targets(al_cdr(Bargs), al_cdr(Params), Vn, Acc)
        end
    end.

%% Walks `insts[i..n)` checking that every use of `vn` is an `l.fcmp` instruction.
% local
% -spec xa_air_opt_l_fabs_insts_fcmp_only_p(list(), integer(), integer(), any()) -> any().
xa_air_opt_l_fabs_insts_fcmp_only_p(Insts, I, N, Vn) ->
    case (I >= N) of
        true -> true;
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
            case (al_truthy(xa_air_opt_l_fabs_ops_has_p(xa_air_inst_args(Ins), Vn)) andalso
                (not (Op =:= "l.fcmp"))) of
                true -> nil;
                false -> xa_air_opt_l_fabs_insts_fcmp_only_p(Insts, al_wrap((I + 1)), N, Vn)
            end
    end.

%% Checks terminator uses of `vn` in block `blk`, pushing receiving `f64` block params onto `wl`, or returning `'bad`.
% local
xa_air_opt_l_fabs_term_flow(Term, Vn, Blocks, Blkidx, Wl) ->
    case (Term =:= nil orelse Term =:= []) of
        true -> Wl;
        false ->
            Op = xa_air_opt_licm_opstr(xa_air_term_op(Term)),
            Args = xa_air_term_args(Term),
            case ((Op =:= "jump") orelse (Op =:= "br")) of
                true -> xa_air_opt_l_fabs_term_brefs(Args, Vn, Blocks, Blkidx, Wl);
                false -> case al_truthy(xa_air_opt_licm_str_in_p(Vn, xa_air_opt_licm_term_vars(Args, nil))) of
                    true -> bad;
                    false -> Wl
                end
            end
    end.

%% Walks `blk-ref` operands of a `jump`/`br` terminator collecting `f64` params receiving `vn`.
% local
xa_air_opt_l_fabs_term_brefs(Args, Vn, Blocks, Blkidx, Wl) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Wl;
        false -> case (xa_air_v_op_tag(al_car(Args)) =:= 'blk-ref') of
            true -> Tid = maps:get(xa_air_v_op_arg1(al_car(Args)), Blkidx, nil),
            Tblk = case (Tid =:= nil orelse Tid =:= []) of
                true -> nil;
                false -> al_at(Blocks, Tid)
            end,
            R = case (Tblk =:= nil orelse Tblk =:= []) of
                true -> bad;
                false -> xa_air_opt_l_fabs_bref_targets(xa_air_v_op_arg2(al_car(Args)), xa_air_blk_params(Tblk), Vn, Wl)
            end,
            case (R =:= bad) of
                true -> bad;
                false -> xa_air_opt_l_fabs_term_brefs(al_cdr(Args), Vn, Blocks, Blkidx, R)
            end;
            false -> case ((xa_air_v_op_tag(al_car(Args)) =:= var) andalso (xa_air_v_op_arg1(al_car(Args)) =:= Vn)) of
                true -> bad;
                false -> xa_air_opt_l_fabs_term_brefs(al_cdr(Args), Vn, Blocks, Blkidx, Wl)
            end
        end
    end.

%% Scans all blocks `b..nb-1` checking that `vn` only feeds `l.fcmp` and `f64` block params (returning new `wl` or `'bad`).
% local
% -spec xa_air_opt_l_fabs_scan_one(list(), integer(), integer(), any(), any(), any()) -> any().
xa_air_opt_l_fabs_scan_one(Blocks, B, Nb, Blkidx, Vn, Wl) ->
    case (B >= Nb) of
        true -> Wl;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            case (not al_truthy(xa_air_opt_l_fabs_insts_fcmp_only_p(Insts, 0, al_len(Insts), Vn))) of
                true -> bad;
                false ->
                    Wl1 = xa_air_opt_l_fabs_term_flow(xa_air_blk_term(Blk), Vn, Blocks, Blkidx, Wl),
                    case (Wl1 =:= bad) of
                        true -> bad;
                        false -> xa_air_opt_l_fabs_scan_one(Blocks, al_wrap((B + 1)), Nb, Blkidx, Vn, Wl1)
                    end
            end
    end.

%% True when `vn` (and every `f64` block parameter it flows into) is ONLY ever used by `l.fcmp` (bit-exact for -0.0 & -NaN).
% local
% -spec xa_air_opt_l_fabs_fcmp_only_p(any(), any(), any(), any(), integer()) -> any().
xa_air_opt_l_fabs_fcmp_only_p(Wl, Seen, Blocks, Blkidx, Fuel) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false -> case (Fuel =< 0) of
            true -> nil;
            false -> case maps:is_key(al_car(Wl), Seen) of
                true -> xa_air_opt_l_fabs_fcmp_only_p(al_cdr(Wl), Seen, Blocks, Blkidx, Fuel);
                false -> R = xa_air_opt_l_fabs_scan_one(Blocks, 0, al_len(Blocks), Blkidx, al_car(Wl), al_cdr(Wl)),
                case (R =:= bad) of
                    true -> nil;
                    false ->
                        xa_air_opt_l_fabs_fcmp_only_p(
                            R,
                            al_put(Seen, al_car(Wl), true),
                            Blocks,
                            Blkidx,
                            al_wrap((Fuel - 1))
                        )
                end
            end
        end
    end.

%% True when `cvar` in `blk` is an ordered `l.fcmp` (`olt`/`ole`/`ogt`/`oge`/`oeq`) involving `vn` (so NaN is always false).
% local
xa_air_opt_l_fabs_ord_cmp_p(Blk, Cvar, Vn) ->
    Insts = xa_air_blk_insts(Blk),
    Ci = xa_air_opt_l_fmm_def(Insts, al_wrap((al_len(Insts) - 1)), Cvar),
    case ((Ci =:= nil orelse Ci =:= []) orelse
        (not (xa_air_opt_licm_opstr(xa_air_inst_op(Ci)) =:= "l.fcmp"))) of
        true -> nil;
        false ->
            As = xa_air_inst_args(Ci),
            Pr = case ((is_list(As) andalso As =/= []) andalso (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-sym')) of
                true -> al_str(xa_air_v_op_arg1(al_nth(0, As)));
                false -> ""
            end,
            (((Pr =:= "ogt") orelse
                    (Pr =:= "oge") orelse
                    (Pr =:= "olt") orelse
                    (Pr =:= "ole") orelse
                    (Pr =:= "oeq")) andalso
                ((al_nth(1, As) =:= [var, Vn]) orelse (al_nth(2, As) =:= [var, Vn])))
    end.

%% True when every use of `vn` in blocks `b..nb-1` is `l.fcmp` or on the TRUE arm of an ordered `l.fcmp` of `vn`
%% (so a `-NaN` value can never escape `vn`, making Pattern B exact 3-arm `f64-abs` bit-identical to sign-bit clear).
% local
% -spec xa_air_opt_l_fabs_no_nan_blks_p(list(), integer(), integer(), any()) -> any().
xa_air_opt_l_fabs_no_nan_blks_p(Blocks, B, Nb, Vn) ->
    case (B >= Nb) of
        true -> true;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Term = xa_air_blk_term(Blk),
            case (not al_truthy(xa_air_opt_l_fabs_insts_fcmp_only_p(Insts, 0, al_len(Insts), Vn))) of
                true -> nil;
                false ->
                    Op = case (Term =:= nil orelse Term =:= []) of
                        true -> "";
                        false -> xa_air_opt_licm_opstr(xa_air_term_op(Term))
                    end,
                    As = case (Term =:= nil orelse Term =:= []) of
                        true -> nil;
                        false -> xa_air_term_args(Term)
                    end,
                    Ok = case (Term =:= nil orelse Term =:= []) of
                        true -> true;
                        false -> case ((Op =:= "br") andalso
                            (xa_list_len(As) =:= 3) andalso
                            (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
                            (xa_air_v_op_tag(al_nth(1, As)) =:= 'blk-ref') andalso
                            (xa_air_v_op_tag(al_nth(2, As)) =:= 'blk-ref')) of
                            true -> InT = xa_air_opt_l_fabs_ops_has_p(xa_air_v_op_arg2(al_nth(1, As)), Vn),
                            InF = xa_air_opt_l_fabs_ops_has_p(xa_air_v_op_arg2(al_nth(2, As)), Vn),
                            case (not al_truthy(InF)) of
                                true ->
                                    case (not al_truthy(InT)) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            xa_air_opt_l_fabs_ord_cmp_p(Blk, xa_air_v_op_arg1(al_nth(0, As)), Vn)
                                    end;
                                false -> nil
                            end;
                            false -> (not al_truthy(xa_air_opt_licm_str_in_p(Vn, xa_air_opt_licm_term_vars(As, nil))))
                        end
                    end,
                    case al_truthy(Ok) of
                        true -> xa_air_opt_l_fabs_no_nan_blks_p(Blocks, al_wrap((B + 1)), Nb, Vn);
                        false -> nil
                    end
            end
    end.

%% True when `b1` is the exact 3-inst f64-boxing return block: `(l.alloc 16 4312)`, `(l.store f64 p 8 f)`, `(l.tag p 5)`, `(ret r)`.
% local
xa_air_opt_l_fabs_box_ret_p(B1) ->
    Ins = xa_air_blk_insts(B1),
    Tm = xa_air_blk_term(B1),
    case (not ((al_len(Ins) =:= 3) andalso
        (not (Tm =:= nil orelse Tm =:= [])) andalso
        (xa_air_opt_licm_opstr(xa_air_term_op(Tm)) =:= "ret"))) of
        true -> nil;
        false ->
            I0 = al_at(Ins, 0),
            I1 = al_at(Ins, 1),
            I2 = al_at(Ins, 2),
            P0 = xa_air_sroa_dst1(I0),
            R2 = xa_air_sroa_dst1(I2),
            case (not (P0 =:= nil orelse P0 =:= [])) of
                true ->
                    case (not (R2 =:= nil orelse R2 =:= [])) of
                        true ->
                            case (xa_air_opt_licm_opstr(xa_air_inst_op(I0)) =:= "l.alloc") of
                                true ->
                                    case (xa_air_inst_args(I0) =:= [['imm-i', 16], ['imm-i', 4312]]) of
                                        true ->
                                            case (xa_air_opt_licm_opstr(xa_air_inst_op(I1)) =:= "l.store") of
                                                true ->
                                                    case al_truthy(begin
                                                        A1 = xa_air_inst_args(I1),
                                                        ((xa_list_len(A1) =:= 4) andalso
                                                            (xa_air_v_op_tag(al_nth(0, A1)) =:= 'imm-type') andalso
                                                            (al_str(xa_air_v_op_arg1(al_nth(0, A1))) =:= "f64") andalso
                                                            (al_nth(1, A1) =:= [var, P0]) andalso
                                                            (al_nth(2, A1) =:= ['imm-i', 8]))
                                                    end) of
                                                        true ->
                                                            ((xa_air_opt_licm_opstr(xa_air_inst_op(I2)) =:= "l.tag") andalso
                                                                (xa_air_inst_args(I2) =:= [[var, P0], ['imm-i', 5]]) andalso
                                                                (xa_air_term_args(Tm) =:= [[var, R2]]));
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
    end.

%% True when `blk` is a shadow-box nil-check block: `(= (w i64) (l.val.bits sb))`, `(= (k b1) (l.eq w (i 7)))`,
%% `(br k box_b ret_b)` where `box_b` boxes the companion f64 and returns it and `ret_b` returns `sb`.
% local
xa_air_opt_l_fabs_nil_check_blk_p(Blk, Sb, Blocks, Blkidx) ->
    Insts = xa_air_blk_insts(Blk),
    Ni = al_len(Insts),
    Term = xa_air_blk_term(Blk),
    case (not ((Ni =:= 2) andalso
        (not (Term =:= nil orelse Term =:= [])) andalso
        (xa_air_opt_licm_opstr(xa_air_term_op(Term)) =:= "br"))) of
        true -> nil;
        false ->
            I0 = al_at(Insts, 0),
            I1 = al_at(Insts, 1),
            D0 = xa_air_sroa_dst1(I0),
            D1 = xa_air_sroa_dst1(I1),
            Ta = xa_air_term_args(Term),
            T1 = case ((xa_list_len(Ta) =:= 3) andalso (xa_air_v_op_tag(al_nth(1, Ta)) =:= 'blk-ref')) of
                true -> maps:get(xa_air_v_op_arg1(al_nth(1, Ta)), Blkidx, nil);
                false -> nil
            end,
            T2 = case ((xa_list_len(Ta) =:= 3) andalso (xa_air_v_op_tag(al_nth(2, Ta)) =:= 'blk-ref')) of
                true -> maps:get(xa_air_v_op_arg1(al_nth(2, Ta)), Blkidx, nil);
                false -> nil
            end,
            case (xa_air_opt_licm_opstr(xa_air_inst_op(I0)) =:= "l.val.bits") of
                true ->
                    case (xa_air_inst_args(I0) =:= [[var, Sb]]) of
                        true ->
                            case (xa_air_opt_licm_opstr(xa_air_inst_op(I1)) =:= "l.eq") of
                                true ->
                                    case (xa_air_inst_args(I1) =:= [[var, D0], ['imm-i', 7]]) of
                                        true ->
                                            case (al_nth(0, Ta) =:= [var, D1]) of
                                                true ->
                                                    case (not (T1 =:= nil orelse T1 =:= [])) of
                                                        true ->
                                                            case (not (T2 =:= nil orelse T2 =:= [])) of
                                                                true ->
                                                                    begin
                                                                        B1 = al_at(Blocks, T1),
                                                                        B2 = al_at(Blocks, T2),
                                                                        Tm2 = xa_air_blk_term(B2),
                                                                        case (al_len(xa_air_blk_insts(B2)) =:= 0) of
                                                                            true ->
                                                                                case (not (Tm2 =:= nil orelse Tm2 =:= [])) of
                                                                                    true ->
                                                                                        case (xa_air_opt_licm_opstr(xa_air_term_op(Tm2)) =:= "ret") of
                                                                                            true ->
                                                                                                case (xa_air_term_args(Tm2) =:= [[var, Sb]]) of
                                                                                                    true ->
                                                                                                        xa_air_opt_l_fabs_box_ret_p(B1);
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
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% True when `blk` is a bare `(ret sb)` block entered solely as the non-nil return arm of a verified nil-check block.
% local
xa_air_opt_l_fabs_sb_ret_blk_p(Blk, Sb, Blocks, Blkidx) ->
    Tm = xa_air_blk_term(Blk),
    case (al_len(xa_air_blk_insts(Blk)) =:= 0) of
        true ->
            case (not (Tm =:= nil orelse Tm =:= [])) of
                true ->
                    case (xa_air_opt_licm_opstr(xa_air_term_op(Tm)) =:= "ret") of
                        true ->
                            case (xa_air_term_args(Tm) =:= [[var, Sb]]) of
                                true ->
                                    xa_air_opt_l_fabs_any_nil_check_for_p(Blocks, 0, al_len(Blocks), xa_air_blk_name(Blk), Sb, Blkidx);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when some block in `blocks[b..nb)` is a verified shadow-box nil-check for `sb` targeting `rname` on false.
% local
% -spec xa_air_opt_l_fabs_any_nil_check_for_p(list(), integer(), integer(), any(), any(), any()) -> any().
xa_air_opt_l_fabs_any_nil_check_for_p(Blocks, B, Nb, Rname, Sb, Blkidx) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, B),
            Tm = xa_air_blk_term(Blk),
            Ta = case ((not (Tm =:= nil orelse Tm =:= [])) andalso
                (xa_air_opt_licm_opstr(xa_air_term_op(Tm)) =:= "br")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            case ((xa_list_len(Ta) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(2, Ta)) =:= 'blk-ref') andalso
                (xa_air_v_op_arg1(al_nth(2, Ta)) =:= Rname) andalso
                al_truthy(xa_air_opt_l_fabs_nil_check_blk_p(Blk, Sb, Blocks, Blkidx))) of
                true -> true;
                false -> xa_air_opt_l_fabs_any_nil_check_for_p(Blocks, al_wrap((B + 1)), Nb, Rname, Sb, Blkidx)
            end
    end.

%% Collects `val` block params receiving `sb` across `blk-ref`s, returning `'bad` on any other use.
% local
% -spec xa_air_opt_l_fabs_sb_scan(list(), integer(), integer(), any(), any(), any()) -> any().
xa_air_opt_l_fabs_sb_scan(Blocks, B, Nb, Blkidx, Sb, Wl) ->
    case (B >= Nb) of
        true -> Wl;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Ni = al_len(Insts),
            UsedI = xa_air_opt_l_fabs_insts_has_p(Insts, 0, Ni, Sb),
            case (al_truthy(UsedI) andalso
                (not al_truthy(xa_air_opt_l_fabs_nil_check_blk_p(Blk, Sb, Blocks, Blkidx)))) of
                true -> bad;
                false -> case al_truthy(UsedI) of
                    true -> xa_air_opt_l_fabs_sb_scan(Blocks, al_wrap((B + 1)), Nb, Blkidx, Sb, Wl);
                    false -> case al_truthy(xa_air_opt_l_fabs_sb_ret_blk_p(Blk, Sb, Blocks, Blkidx)) of
                        true -> xa_air_opt_l_fabs_sb_scan(Blocks, al_wrap((B + 1)), Nb, Blkidx, Sb, Wl);
                        false -> Term = xa_air_blk_term(Blk),
                        Op = case (Term =:= nil orelse Term =:= []) of
                            true -> "";
                            false -> xa_air_opt_licm_opstr(xa_air_term_op(Term))
                        end,
                        As = case (Term =:= nil orelse Term =:= []) of
                            true -> nil;
                            false -> xa_air_term_args(Term)
                        end,
                        case ((Term =:= nil orelse Term =:= []) orelse (Op =:= "jump") orelse (Op =:= "br")) of
                            true -> Wl1 = xa_air_opt_l_fabs_sb_brefs(As, Sb, Blocks, Blkidx, Wl),
                            case (Wl1 =:= bad) of
                                true -> bad;
                                false -> xa_air_opt_l_fabs_sb_scan(Blocks, al_wrap((B + 1)), Nb, Blkidx, Sb, Wl1)
                            end;
                            false -> case al_truthy(xa_air_opt_licm_str_in_p(Sb, xa_air_opt_licm_term_vars(As, nil))) of
                                true -> bad;
                                false -> xa_air_opt_l_fabs_sb_scan(Blocks, al_wrap((B + 1)), Nb, Blkidx, Sb, Wl)
                            end
                        end
                    end
                end
            end
    end.

%% True when any instruction in `insts[i..n)` reads `vn`.
% local
% -spec xa_air_opt_l_fabs_insts_has_p(list(), integer(), integer(), any()) -> any().
xa_air_opt_l_fabs_insts_has_p(Insts, I, N, Vn) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_air_opt_l_fabs_ops_has_p(xa_air_inst_args(al_at(Insts, I)), Vn)) of
            true -> true;
            false -> xa_air_opt_l_fabs_insts_has_p(Insts, al_wrap((I + 1)), N, Vn)
        end
    end.

%% Collects `val` block params receiving `sb` across `blk-ref` operands.
% local
xa_air_opt_l_fabs_sb_brefs(Args, Sb, Blocks, Blkidx, Wl) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Wl;
        false -> case (xa_air_v_op_tag(al_car(Args)) =:= 'blk-ref') of
            true -> Tid = maps:get(xa_air_v_op_arg1(al_car(Args)), Blkidx, nil),
            Tblk = case (Tid =:= nil orelse Tid =:= []) of
                true -> nil;
                false -> al_at(Blocks, Tid)
            end,
            R = case (Tblk =:= nil orelse Tblk =:= []) of
                true -> bad;
                false -> xa_air_opt_l_fabs_sb_params(xa_air_v_op_arg2(al_car(Args)), xa_air_blk_params(Tblk), Sb, Wl)
            end,
            case (R =:= bad) of
                true -> bad;
                false -> xa_air_opt_l_fabs_sb_brefs(al_cdr(Args), Sb, Blocks, Blkidx, R)
            end;
            false -> case ((xa_air_v_op_tag(al_car(Args)) =:= var) andalso (xa_air_v_op_arg1(al_car(Args)) =:= Sb)) of
                true -> bad;
                false -> xa_air_opt_l_fabs_sb_brefs(al_cdr(Args), Sb, Blocks, Blkidx, Wl)
            end
        end
    end.

%% Collects `val` params receiving `sb` in one edge argument list.
% local
xa_air_opt_l_fabs_sb_params(Bargs, Params, Sb, Wl) ->
    case ((Bargs =:= nil orelse Bargs =:= []) orelse (Params =:= nil orelse Params =:= [])) of
        true -> Wl;
        false -> case ((xa_air_v_op_tag(al_car(Bargs)) =:= var) andalso (xa_air_v_op_arg1(al_car(Bargs)) =:= Sb)) of
            true -> case (xa_air_v_param_type(al_car(Params)) =:= "val") of
                true ->
                    xa_air_opt_l_fabs_sb_params(
                        al_cdr(Bargs),
                        al_cdr(Params),
                        Sb,
                        al_cons(xa_air_v_param_name(al_car(Params)), Wl)
                    );
                false -> bad
            end;
            false -> xa_air_opt_l_fabs_sb_params(al_cdr(Bargs), al_cdr(Params), Sb, Wl)
        end
    end.

%% True when `sb` is strictly a shadow-box `val` phi only checked against `nil` before boxing on exit.
% local
% -spec xa_air_opt_l_fabs_shadow_nil_p(any(), any(), any(), any(), integer()) -> any().
xa_air_opt_l_fabs_shadow_nil_p(Wl, Seen, Blocks, Blkidx, Fuel) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> true;
        false -> case (Fuel =< 0) of
            true -> nil;
            false -> case maps:is_key(al_car(Wl), Seen) of
                true -> xa_air_opt_l_fabs_shadow_nil_p(al_cdr(Wl), Seen, Blocks, Blkidx, Fuel);
                false -> R = xa_air_opt_l_fabs_sb_scan(Blocks, 0, al_len(Blocks), Blkidx, al_car(Wl), al_cdr(Wl)),
                case (R =:= bad) of
                    true -> nil;
                    false ->
                        xa_air_opt_l_fabs_shadow_nil_p(
                            R,
                            al_put(Seen, al_car(Wl), true),
                            Blocks,
                            Blkidx,
                            al_wrap((Fuel - 1))
                        )
                end
            end
        end
    end.

%% Matches Pattern A (2-arm `x < 0 ? 0 - x : x` with `fcmp`-only uses) or Pattern B (3-arm exact `f64-abs` with
%% no-NaN-escape uses and optional shadow-box nil param) on block `blk`; returns `(kind x jname args pos)` or nil.
% local
xa_air_opt_l_fabs_match(Blk, Blocks, Blkidx, Valtbl, PredCnt) ->
    Term = xa_air_blk_term(Blk),
    Ta = case ((not (Term =:= nil orelse Term =:= [])) andalso
        (xa_air_opt_licm_opstr(xa_air_term_op(Term)) =:= "br")) of
        true -> xa_air_term_args(Term);
        false -> nil
    end,
    Cvar = case ((xa_list_len(Ta) =:= 3) andalso
        (xa_air_v_op_tag(al_nth(0, Ta)) =:= var) andalso
        (xa_air_v_op_tag(al_nth(1, Ta)) =:= 'blk-ref') andalso
        (xa_air_v_op_tag(al_nth(2, Ta)) =:= 'blk-ref')) of
        true -> xa_air_v_op_arg1(al_nth(0, Ta));
        false -> nil
    end,
    Insts = xa_air_blk_insts(Blk),
    Ci = case (Cvar =:= nil orelse Cvar =:= []) of
        true -> nil;
        false -> xa_air_opt_l_fmm_def(Insts, al_wrap((al_len(Insts) - 1)), Cvar)
    end,
    Xz = xa_air_opt_l_fabs_match_cmp(Ci, "olt", Valtbl, Blocks),
    Tref = case (Xz =:= nil orelse Xz =:= []) of
        true -> nil;
        false -> al_nth(1, Ta)
    end,
    Fref = case (Xz =:= nil orelse Xz =:= []) of
        true -> nil;
        false -> al_nth(2, Ta)
    end,
    Tid = case ((not (Tref =:= nil orelse Tref =:= [])) andalso al_null(xa_air_v_op_arg2(Tref))) of
        true -> maps:get(xa_air_v_op_arg1(Tref), Blkidx, nil);
        false -> nil
    end,
    Tblk = case ((not (Tid =:= nil orelse Tid =:= [])) andalso
        (not (Tid =:= xa_air_blk_id(Blk))) andalso
        (maps:get(Tid, PredCnt, nil) =:= 1) andalso
        al_null(xa_air_blk_params(al_at(Blocks, Tid)))) of
        true -> al_at(Blocks, Tid);
        false -> nil
    end,
    case (Tblk =:= nil orelse Tblk =:= []) of
        true -> nil;
        false ->
            X = al_car(Xz),
            Z = al_cdr(Xz),
            Tins = xa_air_blk_insts(Tblk),
            Tni = al_len(Tins),
            Ttm = xa_air_blk_term(Tblk),
            Tjump = ((not (Ttm =:= nil orelse Ttm =:= [])) andalso
                (xa_air_opt_licm_opstr(xa_air_term_op(Ttm)) =:= "jump") andalso
                al_pairp(xa_air_term_args(Ttm)) andalso
                (xa_air_v_op_tag(al_car(xa_air_term_args(Ttm))) =:= 'blk-ref')),
            Tjref = case al_truthy(Tjump) of
                true -> al_car(xa_air_term_args(Ttm));
                false -> nil
            end,
            Nx = case (al_truthy(Tjump) andalso (Tni >= 1) andalso (Tni =< 2)) of
                true -> xa_air_opt_l_fabs_fsub_dst(al_at(Tins, 0), X, Z);
                false -> nil
            end,
            case (Nx =:= nil orelse Nx =:= []) of
                true -> nil;
                false -> case ((Tni =:= 1) andalso (xa_air_v_op_arg1(Tjref) =:= xa_air_v_op_arg1(Fref))) of
                    true -> Pos = xa_air_opt_l_fabs_diff_pos(xa_air_v_op_arg2(Tjref), xa_air_v_op_arg2(Fref), Nx, X, 0, -1),
                    Jid = case (Pos >= 0) of
                        true -> maps:get(xa_air_v_op_arg1(Tjref), Blkidx, nil);
                        false -> nil
                    end,
                    Jp = case (Jid =:= nil orelse Jid =:= []) of
                        true -> nil;
                        false -> al_nth(Pos, xa_air_blk_params(al_at(Blocks, Jid)))
                    end,
                    case ((not (Jp =:= nil orelse Jp =:= [])) andalso
                        (xa_air_v_param_type(Jp) =:= "f64") andalso
                        al_truthy(xa_air_opt_l_fabs_fcmp_only_p([xa_air_v_param_name(Jp)], #{}, Blocks, Blkidx, 64))) of
                        true -> [a, X, xa_air_v_op_arg1(Tjref), xa_air_v_op_arg2(Fref), Pos];
                        false -> nil
                    end;
                    false -> case al_null(xa_air_v_op_arg2(Fref)) of
                        true -> xa_air_opt_l_fabs_match_b(
                            xa_air_blk_id(Blk),
                            Tid,
                            X,
                            Z,
                            Nx,
                            Tins,
                            Tni,
                            Tjref,
                            Fref,
                            Blocks,
                            Blkidx,
                            Valtbl,
                            PredCnt
                        );
                        false -> nil
                    end
                end
            end
    end.

%% True when `zblk`'s 1-inst shadow-box value `zb` is either `(h.const nil)` or `(h.const (data f64_...))`.
% local
xa_air_opt_l_fabs_zbox_ok_p(Zblk, Zargs) ->
    case (not ((is_list(Zargs) andalso Zargs =/= []) andalso
        al_pairp(al_cdr(Zargs)) andalso
        al_null(al_cdr(al_cdr(Zargs))) andalso
        (xa_air_v_op_tag(al_nth(1, Zargs)) =:= var))) of
        true -> nil;
        false ->
            Zins = xa_air_blk_insts(Zblk),
            Zni = al_len(Zins),
            Zbv = xa_air_v_op_arg1(al_nth(1, Zargs)),
            case (not (Zni =:= 1)) of
                true -> nil;
                false ->
                    I0 = al_at(Zins, 0),
                    As = xa_air_inst_args(I0),
                    case (xa_air_sroa_dst1(I0) =:= Zbv) of
                        true ->
                            case (xa_air_opt_licm_opstr(xa_air_inst_op(I0)) =:= "h.const") of
                                true ->
                                    case (is_list(As) andalso As =/= []) of
                                        true ->
                                            case (xa_air_v_op_tag(al_car(As)) =:= 'imm-nil') of
                                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                _ ->
                                                    case (xa_air_v_op_tag(al_car(As)) =:= 'imm-data') of
                                                        true ->
                                                            string_eq_at(al_str(xa_air_v_op_arg1(al_car(As))), 0, "f64_");
                                                        false -> nil
                                                    end
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% Matches Pattern B (`els_blk` testing `x == 0.0` -> `zero_blk` -> `J`) and checks NaN non-escape + shadow box.
% local
% -spec xa_air_opt_l_fabs_match_b(integer(), integer(), any(), any(), any(), list(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_fabs_match_b(Bid, Tid, X, Z, Nx, Tins, Tni, Tjref, Fref, Blocks, Blkidx, Valtbl, PredCnt) ->
    Fid = maps:get(xa_air_v_op_arg1(Fref), Blkidx, nil),
    Fblk = case ((not (Fid =:= nil orelse Fid =:= [])) andalso
        (not (Fid =:= Bid)) andalso
        (not (Fid =:= Tid)) andalso
        (maps:get(Fid, PredCnt, nil) =:= 1) andalso
        al_null(xa_air_blk_params(al_at(Blocks, Fid)))) of
        true -> al_at(Blocks, Fid);
        false -> nil
    end,
    Fins = case (Fblk =:= nil orelse Fblk =:= []) of
        true -> nil;
        false -> xa_air_blk_insts(Fblk)
    end,
    Fni = case (Fins =:= nil orelse Fins =:= []) of
        true -> 0;
        false -> al_len(Fins)
    end,
    Ftm = case (Fblk =:= nil orelse Fblk =:= []) of
        true -> nil;
        false -> xa_air_blk_term(Fblk)
    end,
    Fta = case ((not (Ftm =:= nil orelse Ftm =:= [])) andalso
        (xa_air_opt_licm_opstr(xa_air_term_op(Ftm)) =:= "br")) of
        true -> xa_air_term_args(Ftm);
        false -> nil
    end,
    EqXz = case ((Fni >= 1) andalso
        (Fni =< 2) andalso
        (xa_list_len(Fta) =:= 3) andalso
        (xa_air_v_op_tag(al_nth(0, Fta)) =:= var)) of
        true -> xa_air_opt_l_fabs_match_cmp(al_at(Fins, 0), "oeq", Valtbl, Blocks);
        false -> nil
    end,
    C2v = case (EqXz =:= nil orelse EqXz =:= []) of
        true -> nil;
        false -> xa_air_sroa_dst1(al_at(Fins, 0))
    end,
    Zref = case ((not (C2v =:= nil orelse C2v =:= [])) andalso
        (xa_air_v_op_arg1(al_nth(0, Fta)) =:= C2v) andalso
        (al_car(EqXz) =:= X) andalso
        (al_cdr(EqXz) =:= Z) andalso
        (xa_air_v_op_tag(al_nth(1, Fta)) =:= 'blk-ref') andalso
        al_null(xa_air_v_op_arg2(al_nth(1, Fta))) andalso
        (xa_air_v_op_tag(al_nth(2, Fta)) =:= 'blk-ref')) of
        true -> al_nth(1, Fta);
        false -> nil
    end,
    Jnm = xa_air_v_op_arg1(Tjref),
    Zid = case ((not (Zref =:= nil orelse Zref =:= [])) andalso (xa_air_v_op_arg1(al_nth(2, Fta)) =:= Jnm)) of
        true -> maps:get(xa_air_v_op_arg1(Zref), Blkidx, nil);
        false -> nil
    end,
    Zblk = case ((not (Zid =:= nil orelse Zid =:= [])) andalso
        (not (Zid =:= Bid)) andalso
        (not (Zid =:= Tid)) andalso
        (not (Zid =:= Fid)) andalso
        (maps:get(Zid, PredCnt, nil) =:= 1) andalso
        al_null(xa_air_blk_params(al_at(Blocks, Zid)))) of
        true -> al_at(Blocks, Zid);
        false -> nil
    end,
    Ztm = case (Zblk =:= nil orelse Zblk =:= []) of
        true -> nil;
        false -> xa_air_blk_term(Zblk)
    end,
    Zjref = case ((not (Ztm =:= nil orelse Ztm =:= [])) andalso
        (xa_air_opt_licm_opstr(xa_air_term_op(Ztm)) =:= "jump") andalso
        al_pairp(xa_air_term_args(Ztm)) andalso
        (xa_air_v_op_tag(al_car(xa_air_term_args(Ztm))) =:= 'blk-ref')) of
        true -> al_car(xa_air_term_args(Ztm));
        false -> nil
    end,
    Jid = case ((not (Zjref =:= nil orelse Zjref =:= [])) andalso (xa_air_v_op_arg1(Zjref) =:= Jnm)) of
        true -> maps:get(Jnm, Blkidx, nil);
        false -> nil
    end,
    Jps = case (Jid =:= nil orelse Jid =:= []) of
        true -> nil;
        false -> xa_air_blk_params(al_at(Blocks, Jid))
    end,
    case (Jps =:= nil orelse Jps =:= []) of
        true -> nil;
        false -> case ((Tni =:= 1) andalso
            (Fni =:= 1) andalso
            (al_len(xa_air_blk_insts(Zblk)) =:= 0) andalso
            (xa_list_len(Jps) =:= 1) andalso
            (xa_air_v_param_type(al_car(Jps)) =:= "f64") andalso
            (xa_air_v_op_arg2(Tjref) =:= [[var, Nx]]) andalso
            (xa_air_v_op_arg2(al_nth(2, Fta)) =:= [[var, X]]) andalso
            (xa_air_v_op_arg2(Zjref) =:= [[var, Z]]) andalso
            al_truthy(xa_air_opt_l_fabs_no_nan_blks_p(Blocks, 0, al_len(Blocks), xa_air_v_param_name(al_car(Jps))))) of
            true -> [b1, X, Jnm, nil, 0];
            false -> case ((Tni =:= 2) andalso
                (Fni =:= 2) andalso
                (al_len(xa_air_blk_insts(Zblk)) =:= 1) andalso
                (xa_list_len(Jps) =:= 2) andalso
                (xa_air_v_param_type(al_nth(0, Jps)) =:= "f64") andalso
                (xa_air_v_param_type(al_nth(1, Jps)) =:= "val") andalso
                al_truthy(begin
                    Tn = xa_air_opt_l_fabs_nil_dst(al_at(Tins, 1)),
                    Fn = xa_air_opt_l_fabs_nil_dst(al_at(Fins, 1)),
                    case (not (Tn =:= nil orelse Tn =:= [])) of
                        true ->
                            case (not (Fn =:= nil orelse Fn =:= [])) of
                                true ->
                                    case (xa_air_v_op_arg2(Tjref) =:= [[var, Nx], [var, Tn]]) of
                                        true ->
                                            case (xa_air_v_op_arg2(al_nth(2, Fta)) =:= [[var, X], [var, Fn]]) of
                                                true ->
                                                    case al_pairp(xa_air_v_op_arg2(Zjref)) of
                                                        true ->
                                                            case (al_car(xa_air_v_op_arg2(Zjref)) =:= [var, Z]) of
                                                                true ->
                                                                    xa_air_opt_l_fabs_zbox_ok_p(Zblk, xa_air_v_op_arg2(Zjref));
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
                end) andalso
                al_truthy(xa_air_opt_l_fabs_no_nan_blks_p(Blocks, 0, al_len(Blocks), xa_air_v_param_name(al_nth(0, Jps)))) andalso
                al_truthy(xa_air_opt_l_fabs_shadow_nil_p([xa_air_v_param_name(al_nth(1, Jps))], #{}, Blocks, Blkidx, 64))) of
                true -> [b2, X, Jnm, nil, 0];
                false -> nil
            end
        end
    end.

%% Emits branchless sign-bit clear (`l.bitcast i64`, `l.and 0x7fffffffffffffff`, `l.bitcast f64`) on block `blk`.
% local
xa_air_opt_l_fabs_rewrite(Blk, M, Valtbl, Taken) ->
    Kind = al_nth(0, M),
    X = al_nth(1, M),
    Jnm = al_nth(2, M),
    Vi = xa_air_opt_licm_fresh("fa_i", "_", 0, Valtbl, Taken),
    T1 = al_put(Taken, Vi, true),
    Va = xa_air_opt_licm_fresh("fa_a", "_", 0, Valtbl, T1),
    T2 = al_put(T1, Va, true),
    Vr = xa_air_opt_licm_fresh("fa_r", "_", 0, Valtbl, T2),
    T3 = al_put(T2, Vr, true),
    Vn = case (Kind =:= b2) of
        true -> xa_air_opt_licm_fresh("fa_n", "_", 0, Valtbl, T3);
        false -> nil
    end,
    T4 = case (Vn =:= nil orelse Vn =:= []) of
        true -> T3;
        false -> al_put(T3, Vn, true)
    end,
    I1 = xa_air_mk_inst([[Vi, "i64"]], "l.bitcast", [['imm-type', "i64"], [var, X]], nil, nil, nil),
    I2 = xa_air_mk_inst([[Va, "i64"]], "l.and", [[var, Vi], ['imm-i', 9223372036854775807]], nil, nil, nil),
    I3 = xa_air_mk_inst([[Vr, "f64"]], "l.bitcast", [['imm-type', "f64"], [var, Va]], nil, nil, nil),
    Added = case (Vn =:= nil orelse Vn =:= []) of
        true -> [I1, I2, I3];
        false -> [I1, I2, I3, xa_air_mk_inst([[Vn, "val"]], "h.const", [['imm-nil']], nil, nil, nil)]
    end,
    Jargs = case (Kind =:= a) of
        true -> xa_air_opt_l_fabs_set_nth(al_nth(3, M), al_nth(4, M), [var, Vr], 0, nil);
        false -> case (Kind =:= b1) of
            true -> [[var, Vr]];
            false -> [[var, Vr], [var, Vn]]
        end
    end,
    Insts = xa_air_blk_insts(Blk),
    Nblk = xa_air_mk_blk(
        xa_air_blk_id(Blk),
        xa_air_blk_name(Blk),
        xa_air_blk_params(Blk),
        xa_air_opt_licm_vec_append(Insts, 0, al_len(Insts), Added, nil),
        xa_air_mk_term("jump", [['blk-ref', Jnm, Jargs]], nil, nil),
        xa_air_blk_attrs(Blk)
    ),
    al_cons(Nblk, T4).

%% Scans blocks `b..nb-1` rewriting every verified branchless `f64-abs` diamond.
% local
% -spec xa_air_opt_l_fabs_scan(list(), integer(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_fabs_scan(Blocks, B, Nb, Blkidx, Valtbl, PredCnt, Taken, Acc, Chg) ->
    case (B >= Nb) of
        true ->
            al_cons(case al_truthy(Chg) of
    true -> xa_air_list_to_vec(lists:reverse(Acc));
    false -> Blocks
end, Chg);
        false ->
            Blk = al_at(Blocks, B),
            M = xa_air_opt_l_fabs_match(Blk, Blocks, Blkidx, Valtbl, PredCnt),
            case (M =:= nil orelse M =:= []) of
                true ->
                    xa_air_opt_l_fabs_scan(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        Blkidx,
                        Valtbl,
                        PredCnt,
                        Taken,
                        al_cons(Blk, Acc),
                        Chg
                    );
                false ->
                    Rw = xa_air_opt_l_fabs_rewrite(Blk, M, Valtbl, Taken),
                    xa_air_opt_l_fabs_scan(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        Blkidx,
                        Valtbl,
                        PredCnt,
                        al_cdr(Rw),
                        al_cons(al_car(Rw), Acc),
                        true
                    )
            end
    end.

%% Counts incoming CFG edges per block id across `blocks[b..nb)`.
% local
% !unique: Pm: !map, -> !map
% -spec xa_air_opt_l_fabs_count_preds(list(), integer(), integer(), any(), map()) -> map().
xa_air_opt_l_fabs_count_preds(Blocks, B, Nb, Blkidx, Pm) ->
    case (B >= Nb) of
        true -> Pm;
        false ->
            Tm = xa_air_blk_term(al_at(Blocks, B)),
            xa_air_opt_l_fabs_count_preds(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Blkidx,
                case (Tm =:= nil orelse Tm =:= []) of
                    true -> Pm;
                    false -> xa_air_opt_l_dp_count_ops(xa_air_term_args(Tm), Blkidx, Pm)
                end
            )
    end.

%% `-O2` branchless `f64-abs` lowering: turns verified 2-arm (`fcmp`-only) and 3-arm (no-NaN-escape) abs diamonds into
%% bit-exact sign-bit masking (`l.bitcast` + `l.and 0x7fffffffffffffff` + `l.bitcast`), eliminating mispredicted branches.
xa_air_opt_l_fabs_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    case ((Nb < 3) orelse
        (not al_truthy(xa_air_opt_loop_enabled_p(Fn))) orelse
        al_truthy(xa_air_opt_has_handler_p(Blocks, 0, Nb)) orelse
        al_truthy(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, Nb, nil), Blocks)) orelse
        (not al_truthy(xa_air_opt_l_fabs_has_fcmp_p(Blocks, 0, Nb)))) of
        true -> Fn;
        false ->
            Blkidx = xa_air_fn_blkidx(Fn),
            Valtbl = xa_air_fn_valtbl(Fn),
            Pc = xa_air_opt_l_fabs_count_preds(Blocks, 0, Nb, Blkidx, #{}),
            R = xa_air_opt_l_fabs_scan(Blocks, 0, Nb, Blkidx, Valtbl, Pc, #{}, nil, nil),
            case (not al_truthy(al_cdr(R))) of
                true -> Fn;
                false -> xa_air_opt_dce_fn(xa_air_opt_prune_unreachable(xa_air_opt_rebuild_fn(Fn, al_car(R))))
            end
    end.

%% Matches a 2-instruction upper-bound check block: `(= (ik i64) (l.add idx K))`, `(= (c2 b1) (l.ult ik slen))`,
%% `(br c2 B_load Trap)` with `1 <= K <= 64`, returning `(idx K slen ik c2 b_load trap)` or nil.
% local
xa_air_opt_l_ubnd_match_b2(Blk) ->
    Insts = xa_air_blk_insts(Blk),
    Tm = xa_air_blk_term(Blk),
    case (not (al_null(xa_air_blk_params(Blk)) andalso
        (al_len(Insts) =:= 2) andalso
        (not (Tm =:= nil orelse Tm =:= [])) andalso
        (xa_air_opt_licm_opstr(xa_air_term_op(Tm)) =:= "br"))) of
        true -> nil;
        false ->
            I0 = al_at(Insts, 0),
            I1 = al_at(Insts, 1),
            Ik = xa_air_sroa_dst1(I0),
            C2 = xa_air_sroa_dst1(I1),
            A0 = xa_air_inst_args(I0),
            A1 = xa_air_inst_args(I1),
            Ta = xa_air_term_args(Tm),
            case (not ((not (Ik =:= nil orelse Ik =:= [])) andalso
                (not (C2 =:= nil orelse C2 =:= [])) andalso
                al_null(xa_air_inst_attrs(I0)) andalso
                al_null(xa_air_inst_attrs(I1)) andalso
                (xa_air_opt_licm_opstr(xa_air_inst_op(I0)) =:= "l.add") andalso
                (xa_air_opt_licm_opstr(xa_air_inst_op(I1)) =:= "l.ult") andalso
                (xa_list_len(A0) =:= 2) andalso
                (xa_list_len(A1) =:= 2) andalso
                (xa_list_len(Ta) =:= 3) andalso
                (al_nth(0, Ta) =:= [var, C2]) andalso
                (xa_air_v_op_tag(al_nth(1, Ta)) =:= 'blk-ref') andalso
                (xa_air_v_op_tag(al_nth(2, Ta)) =:= 'blk-ref') andalso
                (al_nth(0, A1) =:= [var, Ik]) andalso
                (xa_air_v_op_tag(al_nth(1, A1)) =:= var))) of
                true -> nil;
                false ->
                    P0 = al_nth(0, A0),
                    P1 = al_nth(1, A0),
                    Ivk = case ((xa_air_v_op_tag(P0) =:= var) andalso (xa_air_v_op_tag(P1) =:= 'imm-i')) of
                        true -> al_cons(xa_air_v_op_arg1(P0), xa_air_v_op_arg1(P1));
                        false -> case ((xa_air_v_op_tag(P0) =:= 'imm-i') andalso (xa_air_v_op_tag(P1) =:= var)) of
                            true -> al_cons(xa_air_v_op_arg1(P1), xa_air_v_op_arg1(P0));
                            false -> nil
                        end
                    end,
                    case ((not (Ivk =:= nil orelse Ivk =:= [])) andalso
                        is_number(al_cdr(Ivk)) andalso
                        (not is_float(al_cdr(Ivk))) andalso
                        (al_cdr(Ivk) >= 1) andalso
                        (al_cdr(Ivk) =< 64)) of
                        true -> [al_car(Ivk), al_cdr(Ivk), xa_air_v_op_arg1(al_nth(1, A1)), Ik, C2, al_nth(1, Ta), al_nth(2, Ta)];
                        false -> nil
                    end
            end
    end.

%% Fast scan: true when any block of `blocks[b..nb)` has the exact 2-inst upper-bound check shape.
% local
% -spec xa_air_opt_l_ubnd_has_cand_p(list(), integer(), integer()) -> any().
xa_air_opt_l_ubnd_has_cand_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false -> case (not al_null(xa_air_opt_l_ubnd_match_b2(al_at(Blocks, B)))) of
            true -> true;
            false -> xa_air_opt_l_ubnd_has_cand_p(Blocks, al_wrap((B + 1)), Nb)
        end
    end.

%% Runs the KB abstract walk on `fn` and returns its `av-m` map (`var -> (src s m lo hi)`).
% local
xa_air_opt_l_run_kb_av(Blocks, Blkidx, Valtbl) ->
    Rr = xa_air_opt_blks_rpo_opt(Blocks, Blkidx, nil),
    Rpo = al_car(Rr),
    Rn = al_cdr(Rr),
    BackM = xa_air_opt_kb_back(Rpo, Blocks, Rn, Blkidx, #{}),
    Wr = xa_air_opt_kb_walk(Rpo, Blocks, Blkidx, Rn, Valtbl, #{}, #{}, #{}, #{}, #{}, BackM, #{}, nil),
    al_car(Wr).

%% Returns a proven non-negative upper bound `<= max-hi` from KB abstract value `(src s m lo hi)`, using the
%% possible-set-bits mask `m` (`m >= 0` implies bit 63 is 0, so `0 <= V <= m`) even when `hi` is nil after `l.or`.
% local
xa_air_opt_l_kb_nonneg_hi(Av, MaxHi) ->
    case (Av =:= nil orelse Av =:= []) of
        true -> nil;
        false ->
            M = al_nth(2, Av),
            Lo0 = al_nth(3, Av),
            Hi0 = al_nth(4, Av),
            MOk = (is_number(M) andalso (not is_float(M)) andalso (M >= 0)),
            LoOk = (is_number(Lo0) andalso (not is_float(Lo0))),
            HiOk = (is_number(Hi0) andalso (not is_float(Hi0))),
            Lo = case (al_truthy(LoOk) andalso (Lo0 >= 0)) of
                true -> Lo0;
                false -> case al_truthy(MOk) of
                    true -> 0;
                    false -> nil
                end
            end,
            Hi = case (al_truthy(HiOk) andalso al_truthy(MOk)) of
                true -> case (Hi0 < M) of
                    true -> Hi0;
                    false -> M
                end;
                false -> case al_truthy(HiOk) of
                    true -> Hi0;
                    false -> case al_truthy(MOk) of
                        true -> M;
                        false -> nil
                    end
                end
            end,
            case ((not (Lo =:= nil orelse Lo =:= [])) andalso
                (not (Hi =:= nil orelse Hi =:= [])) andalso
                (Lo >= 0) andalso
                (Hi =< MaxHi)) of
                true -> Hi;
                false -> nil
            end
    end.

%% Scans blocks `b..nb-1` fusing redundant `br (l.ult idx slen) B2 Trap` + `B2: br (l.ult (idx+K) slen) B_load Trap`
%% whenever KB proves `0 <= idx <= 2^62 - 1` (so `idx + K` cannot wrap unsigned 64-bit).
% local
% -spec xa_air_opt_l_ubnd_scan(list(), integer(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_ubnd_scan(Blocks, B, Nb, Blkidx, Valtbl, PredCnt, AvM, Acc, Chg) ->
    case (B >= Nb) of
        true ->
            al_cons(case al_truthy(Chg) of
    true -> xa_air_list_to_vec(lists:reverse(Acc));
    false -> Blocks
end, Chg);
        false ->
            Blk = al_at(Blocks, B),
            Tm = xa_air_blk_term(Blk),
            Ta = case ((not (Tm =:= nil orelse Tm =:= [])) andalso
                (xa_air_opt_licm_opstr(xa_air_term_op(Tm)) =:= "br")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            B2id = case ((xa_list_len(Ta) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(0, Ta)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(1, Ta)) =:= 'blk-ref') andalso
                al_null(xa_air_v_op_arg2(al_nth(1, Ta))) andalso
                (xa_air_v_op_tag(al_nth(2, Ta)) =:= 'blk-ref')) of
                true -> maps:get(xa_air_v_op_arg1(al_nth(1, Ta)), Blkidx, nil);
                false -> nil
            end,
            B2 = case ((not (B2id =:= nil orelse B2id =:= [])) andalso
                (not (B2id =:= B)) andalso
                (maps:get(B2id, PredCnt, nil) =:= 1)) of
                true -> al_at(Blocks, B2id);
                false -> nil
            end,
            M2 = case (B2 =:= nil orelse B2 =:= []) of
                true -> nil;
                false -> xa_air_opt_l_ubnd_match_b2(B2)
            end,
            Insts = xa_air_blk_insts(Blk),
            C1i = case (M2 =:= nil orelse M2 =:= []) of
                true -> nil;
                false -> xa_air_opt_l_fmm_def_inst(xa_air_v_op_arg1(al_nth(0, Ta)), Blocks, Valtbl)
            end,
            Ok = ((not (M2 =:= nil orelse M2 =:= [])) andalso
                (not (C1i =:= nil orelse C1i =:= [])) andalso
                al_null(xa_air_inst_attrs(C1i)) andalso
                (xa_air_opt_licm_opstr(xa_air_inst_op(C1i)) =:= "l.ult") andalso
                (xa_air_inst_args(C1i) =:= [[var, al_nth(0, M2)], [var, al_nth(2, M2)]]) andalso
                (al_nth(6, M2) =:= al_nth(2, Ta)) andalso
                (not al_null(xa_air_opt_l_kb_nonneg_hi(maps:get(al_nth(0, M2), AvM, nil), 4611686018427387903))) andalso
                (not al_truthy(xa_air_opt_l_ubnd_used_outside_p(Blocks, 0, Nb, B2id, al_nth(3, M2), al_nth(4, M2))))),
            case (not al_truthy(Ok)) of
                true ->
                    xa_air_opt_l_ubnd_scan(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        Blkidx,
                        Valtbl,
                        PredCnt,
                        AvM,
                        al_cons(Blk, Acc),
                        Chg
                    );
                false ->
                    B2i = xa_air_blk_insts(B2),
                    Nblk = xa_air_mk_blk(
                        xa_air_blk_id(Blk),
                        xa_air_blk_name(Blk),
                        xa_air_blk_params(Blk),
                        xa_air_opt_licm_vec_append(Insts, 0, al_len(Insts), [al_at(B2i, 0), al_at(B2i, 1)], nil),
                        xa_air_blk_term(B2),
                        xa_air_blk_attrs(Blk)
                    ),
                    xa_air_opt_l_ubnd_scan(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        Blkidx,
                        Valtbl,
                        PredCnt,
                        AvM,
                        al_cons(Nblk, Acc),
                        true
                    )
            end
    end.

%% True when either `v1` or `v2` (defined in block `skip-b`) is referenced in any other block.
% local
% -spec xa_air_opt_l_ubnd_used_outside_p(list(), integer(), integer(), integer(), any(), any()) -> any().
xa_air_opt_l_ubnd_used_outside_p(Blocks, B, Nb, SkipB, V1, V2) ->
    case (B >= Nb) of
        true -> nil;
        false -> case (B =:= SkipB) of
            true -> xa_air_opt_l_ubnd_used_outside_p(Blocks, al_wrap((B + 1)), Nb, SkipB, V1, V2);
            false -> Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Ni = al_len(Insts),
            Tm = xa_air_blk_term(Blk),
            Tvs = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_air_opt_licm_term_vars(xa_air_term_args(Tm), nil)
            end,
            case (al_truthy(xa_air_opt_l_fabs_insts_has_p(Insts, 0, Ni, V1)) orelse
                al_truthy(xa_air_opt_l_fabs_insts_has_p(Insts, 0, Ni, V2)) orelse
                al_truthy(xa_air_opt_licm_str_in_p(V1, Tvs)) orelse
                al_truthy(xa_air_opt_licm_str_in_p(V2, Tvs))) of
                true -> true;
                false -> xa_air_opt_l_ubnd_used_outside_p(Blocks, al_wrap((B + 1)), Nb, SkipB, V1, V2)
            end
        end
    end.

%% `-O2` KnownBits double-bounds-check fusion: collapses `(idx <u len) && (idx+K <u len)` to `(idx+K <u len)`
%% when KB proves `0 <= idx <= 2^62 - 1`.
xa_air_opt_l_ubnd_fuse_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    case ((Nb < 3) orelse
        (Nb > 1500) orelse
        (not al_truthy(xa_air_opt_loop_enabled_p(Fn))) orelse
        al_truthy(xa_air_opt_has_handler_p(Blocks, 0, Nb)) orelse
        al_truthy(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, Nb, nil), Blocks)) orelse
        (not al_truthy(xa_air_opt_l_ubnd_has_cand_p(Blocks, 0, Nb)))) of
        true -> Fn;
        false ->
            Blkidx = xa_air_fn_blkidx(Fn),
            Valtbl = xa_air_fn_valtbl(Fn),
            AvM = xa_air_opt_l_run_kb_av(Blocks, Blkidx, Valtbl),
            Pc = xa_air_opt_l_fabs_count_preds(Blocks, 0, Nb, Blkidx, #{}),
            R = xa_air_opt_l_ubnd_scan(Blocks, 0, Nb, Blkidx, Valtbl, Pc, AvM, nil, nil),
            case (not al_truthy(al_cdr(R))) of
                true -> Fn;
                false -> xa_air_opt_dce_fn(xa_air_opt_prune_unreachable(xa_air_opt_rebuild_fn(Fn, al_car(R))))
            end
    end.

%% True when variable `v` is loop-invariant for header `h`: defined outside `body`, or a header param of `h` passed
%% unchanged on every latch edge `largs`.
% local
% -spec xa_air_opt_l_lut_inv_var_p(any(), integer(), any(), any(), any()) -> any().
xa_air_opt_l_lut_inv_var_p(V, H, Body, Largs, Fx) ->
    Db = xa_air_opt_loop_dblk(V, Fx),
    case (Db =:= nil orelse Db =:= []) of
        true -> nil;
        false -> case (not maps:is_key(Db, Body)) of
            true -> true;
            false -> case (Db =:= H) of
                true -> Pi = xa_air_opt_bw_pidx(xa_air_blk_params(al_at(al_at(Fx, 0), H)), V, 0),
                case (not (Pi =:= nil orelse Pi =:= [])) of
                    true ->
                        case (is_list(Largs) andalso Largs =/= []) of
                            true ->
                                xa_air_opt_licm_all_pass_p(Largs, Pi, V);
                            false -> nil
                        end;
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Matches `len-op` as a direct `l.load` of an immutable string (`'str6`) or packed-vector (`'pvec3`) length word.
% local
% -spec xa_air_opt_l_lut_load_spec(any(), integer(), any(), any(), any()) -> any().
xa_air_opt_l_lut_load_spec(LenOp, H, Body, Largs, Fx) ->
    case (not (xa_air_v_op_tag(LenOp) =:= var)) of
        true -> nil;
        false ->
            Valtbl = al_at(Fx, 2),
            Ins = xa_air_opt_loop_def(xa_air_v_op_arg1(LenOp), Fx),
            Op = case (Ins =:= nil orelse Ins =:= []) of
                true -> "";
                false -> xa_air_opt_licm_opstr(xa_air_inst_op(Ins))
            end,
            As = case (Ins =:= nil orelse Ins =:= []) of
                true -> nil;
                false -> xa_air_inst_args(Ins)
            end,
            case ((Op =:= "l.load") andalso
                (xa_list_len(As) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(0, As)) =:= 'imm-type') andalso
                (al_str(xa_air_v_op_arg1(al_nth(0, As))) =:= "i64") andalso
                (xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(2, As)) =:= 'imm-i')) of
                true ->
                    V = xa_air_v_op_arg1(al_nth(1, As)),
                    Off = xa_air_v_op_arg1(al_nth(2, As)),
                    Fs = xa_air_v_val_facts(V, Valtbl),
                    case (not al_truthy(xa_air_opt_l_lut_inv_var_p(V, H, Body, Largs, Fx))) of
                        true -> nil;
                        false -> case ((Off =:= 6) andalso al_truthy(xa_air_opt_licm_str_kind_p(Fs))) of
                            true -> al_cons(V, str6);
                            false -> case ((Off =:= 3) andalso al_truthy(xa_air_opt_licm_pvec_kind_p(Fs))) of
                                true -> al_cons(V, pvec3);
                                false -> nil
                            end
                        end
                    end;
                false -> nil
            end
    end.

%% Matches `len-op` as an immutable length word of a loop-invariant string (`'str6`), packed vec (`'pvec3`), or
%% 8-scaled packed vec (`'pvec3s`), returning `(container-var . form)` or nil.
% local
% -spec xa_air_opt_l_lut_len_spec(any(), integer(), any(), any(), any()) -> any().
xa_air_opt_l_lut_len_spec(LenOp, H, Body, Largs, Fx) ->
    Direct = xa_air_opt_l_lut_load_spec(LenOp, H, Body, Largs, Fx),
    case (not (Direct =:= nil orelse Direct =:= [])) of
        true -> Direct;
        false -> case (not (xa_air_v_op_tag(LenOp) =:= var)) of
            true -> nil;
            false -> Ins = xa_air_opt_loop_def(xa_air_v_op_arg1(LenOp), Fx),
            Op = case (Ins =:= nil orelse Ins =:= []) of
                true -> "";
                false -> xa_air_opt_licm_opstr(xa_air_inst_op(Ins))
            end,
            As = case (Ins =:= nil orelse Ins =:= []) of
                true -> nil;
                false -> xa_air_inst_args(Ins)
            end,
            case ((Op =:= "l.shl") andalso (xa_list_len(As) =:= 2) andalso (al_nth(1, As) =:= ['imm-i', 3])) of
                true ->
                    Sub = xa_air_opt_l_lut_load_spec(al_nth(0, As), H, Body, Largs, Fx),
                    case ((not (Sub =:= nil orelse Sub =:= [])) andalso (al_cdr(Sub) =:= pvec3)) of
                        true -> al_cons(al_car(Sub), pvec3s);
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% Computes KnownBits upper bound `hi >= 0` for index operand `idx-op` (including `(l.add X K)` over KB-bounded `X`).
% local
% -spec xa_air_opt_l_lut_idx_hi(any(), any(), any(), integer()) -> any().
xa_air_opt_l_lut_idx_hi(IdxOp, AvM, Fx, MaxHi) ->
    case (not (xa_air_v_op_tag(IdxOp) =:= var)) of
        true -> nil;
        false ->
            Vn = xa_air_v_op_arg1(IdxOp),
            H0 = xa_air_opt_l_kb_nonneg_hi(maps:get(Vn, AvM, nil), MaxHi),
            case (not (H0 =:= nil orelse H0 =:= [])) of
                true -> H0;
                false ->
                    Ins = xa_air_opt_loop_def(Vn, Fx),
                    Op = case (Ins =:= nil orelse Ins =:= []) of
                        true -> "";
                        false -> xa_air_opt_licm_opstr(xa_air_inst_op(Ins))
                    end,
                    As = case (Ins =:= nil orelse Ins =:= []) of
                        true -> nil;
                        false -> xa_air_inst_args(Ins)
                    end,
                    case ((Op =:= "l.add") andalso (xa_list_len(As) =:= 2)) of
                        true ->
                            P0 = al_nth(0, As),
                            P1 = al_nth(1, As),
                            Vk = case ((xa_air_v_op_tag(P0) =:= var) andalso (xa_air_v_op_tag(P1) =:= 'imm-i')) of
                                true -> al_cons(xa_air_v_op_arg1(P0), xa_air_v_op_arg1(P1));
                                false -> case ((xa_air_v_op_tag(P0) =:= 'imm-i') andalso (xa_air_v_op_tag(P1) =:= var)) of
                                    true -> al_cons(xa_air_v_op_arg1(P1), xa_air_v_op_arg1(P0));
                                    false -> nil
                                end
                            end,
                            Hx = case ((not (Vk =:= nil orelse Vk =:= [])) andalso
                                is_number(al_cdr(Vk)) andalso
                                (not is_float(al_cdr(Vk))) andalso
                                (al_cdr(Vk) >= 0) andalso
                                (al_cdr(Vk) =< 64)) of
                                true -> xa_air_opt_l_kb_nonneg_hi(maps:get(al_car(Vk), AvM, nil), MaxHi);
                                false -> nil
                            end,
                            case ((not (Hx =:= nil orelse Hx =:= [])) andalso ((Hx + al_cdr(Vk)) =< MaxHi)) of
                                true -> (Hx + al_cdr(Vk));
                                false -> nil
                            end;
                        false -> nil
                    end
            end
    end.

%% Collects KnownBits-bounded LUT bounds-check blocks in `bids` grouped by `container|form -> (v form umax bids)`.
% local
% -spec xa_air_opt_l_lut_collect(any(), integer(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_lut_collect(Bids, H, Body, Largs, Fx, AvM, Grp) ->
    case (Bids =:= nil orelse Bids =:= []) of
        true -> Grp;
        false ->
            B = al_car(Bids),
            Blk = al_at(al_at(Fx, 0), B),
            Tm = xa_air_blk_term(Blk),
            Ta = case ((not (Tm =:= nil orelse Tm =:= [])) andalso
                (xa_air_opt_licm_opstr(xa_air_term_op(Tm)) =:= "br")) of
                true -> xa_air_term_args(Tm);
                false -> nil
            end,
            Ci = case ((xa_list_len(Ta) =:= 3) andalso
                (xa_air_v_op_tag(al_nth(0, Ta)) =:= var) andalso
                (xa_air_v_op_tag(al_nth(1, Ta)) =:= 'blk-ref') andalso
                (xa_air_v_op_tag(al_nth(2, Ta)) =:= 'blk-ref') andalso
                (not (xa_air_v_op_arg1(al_nth(1, Ta)) =:= xa_air_v_op_arg1(al_nth(2, Ta))))) of
                true -> xa_air_opt_loop_def(xa_air_v_op_arg1(al_nth(0, Ta)), Fx);
                false -> nil
            end,
            Cas = case ((not (Ci =:= nil orelse Ci =:= [])) andalso
                al_null(xa_air_inst_attrs(Ci)) andalso
                (xa_air_opt_licm_opstr(xa_air_inst_op(Ci)) =:= "l.ult")) of
                true -> xa_air_inst_args(Ci);
                false -> nil
            end,
            Ls = case (xa_list_len(Cas) =:= 2) of
                true -> xa_air_opt_l_lut_len_spec(al_nth(1, Cas), H, Body, Largs, Fx);
                false -> nil
            end,
            Hi = case (Ls =:= nil orelse Ls =:= []) of
                true -> nil;
                false ->
                    xa_air_opt_l_lut_idx_hi(
                        al_nth(0, Cas),
                        AvM,
                        Fx,
                        case (al_cdr(Ls) =:= pvec3s) of
                            true -> 8388608;
                            false -> 1048576
                        end
                    )
            end,
            case (Hi =:= nil orelse Hi =:= []) of
                true -> xa_air_opt_l_lut_collect(al_cdr(Bids), H, Body, Largs, Fx, AvM, Grp);
                false ->
                    Gk = (al_car(Ls) ++ "|" ++ al_str(al_cdr(Ls))),
                    Old = maps:get(Gk, Grp, nil),
                    Ne = case (Old =:= nil orelse Old =:= []) of
                        true -> [al_car(Ls), al_cdr(Ls), Hi, [B]];
                        false ->
                            [
                                al_car(Ls),
                                al_cdr(Ls),
                                case (Hi > al_nth(2, Old)) of
                                    true -> Hi;
                                    false -> al_nth(2, Old)
                                end,
                                al_cons(B, al_nth(3, Old))
                            ]
                    end,
                    xa_air_opt_l_lut_collect(al_cdr(Bids), H, Body, Largs, Fx, AvM, al_put(Grp, Gk, Ne))
            end
    end.

%% Picks the LUT group with the most check blocks (requiring at least 3 checks).
% local
xa_air_opt_l_lut_best_grp(Ks, Grp, Best) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Best;
        false ->
            E = maps:get(al_car(Ks), Grp, nil),
            N = xa_list_len(al_nth(3, E)),
            Bn = case (Best =:= nil orelse Best =:= []) of
                true -> 2;
                false -> xa_list_len(al_nth(3, Best))
            end,
            xa_air_opt_l_lut_best_grp(
                al_cdr(Ks),
                Grp,
                case (N > Bn) of
                    true -> E;
                    false -> Best
                end
            )
    end.

%% Versions one natural loop header `h` for KnownBits-bounded LUT bounds checks, returning `new-fn` or nil.
% local
xa_air_opt_l_lut_try_hdr(H, Fn, Fx, AvM) ->
    Blocks = al_at(Fx, 0),
    PredsM = al_at(Fx, 3),
    Latches = maps:get(H, al_at(Fx, 6), nil),
    Body = xa_air_opt_licm_body_wl(Latches, al_put(#{}, H, true), PredsM, al_at(Fx, 7)),
    Bids = xa_air_opt_licm_body_order(al_at(Fx, 4), Body, nil),
    Outs = xa_air_opt_licm_outside_preds(maps:get(H, PredsM, nil), Body, nil),
    Hname = xa_air_blk_name(al_at(Blocks, H)),
    Pre = case ((is_list(Outs) andalso Outs =/= []) andalso al_null(al_cdr(Outs))) of
        true -> al_car(Outs);
        false -> nil
    end,
    case ((Pre =:= nil orelse Pre =:= []) orelse
        (xa_list_len(Bids) > 200) orelse
        (string_find(Hname, "_lut", 0) >= 0)) of
        true -> nil;
        false ->
            Lp = al_vec([H, Body, Bids, al_car(Latches), Pre, Hname, nil, nil]),
            Rg = xa_air_opt_loop_region(Lp, Fx),
            Defs = xa_air_opt_loop_defs(al_cdr(Rg), Blocks, #{}),
            OutUs = maps:keys(xa_air_opt_loop_out_uses(Blocks, 0, al_len(Blocks), al_car(Rg), Defs, #{})),
            case (not (OutUs =:= nil orelse OutUs =:= [])) of
                true -> nil;
                false ->
                    Largs = xa_air_opt_licm_edge_args(Latches, Blocks, Hname, nil),
                    Grp = xa_air_opt_l_lut_collect(Bids, H, Body, Largs, Fx, AvM, #{}),
                    Best = xa_air_opt_l_lut_best_grp(maps:keys(Grp), Grp, nil),
                    case (Best =:= nil orelse Best =:= []) of
                        true -> nil;
                        false ->
                            V = al_nth(0, Best),
                            Form = al_nth(1, Best),
                            Umax = al_nth(2, Best),
                            CkBids = al_nth(3, Best),
                            Dk = xa_air_opt_loop_disp(Lp, Fx, #{}),
                            Am = al_at(Dk, 2),
                            Vop = case maps:is_key(V, Am) of
                                true -> maps:get(V, Am, nil);
                                false -> [var, V]
                            end,
                            Tk0 = al_at(Dk, 3),
                            Ms0 = xa_air_opt_loop_ms(Tk0),
                            L0 = xa_air_opt_loop_emit(
                                Ms0,
                                "lut_l",
                                "i64",
                                "l.load",
                                [
                                    ['imm-type', "i64"],
                                    Vop,
                                    [
                                        'imm-i',
                                        case (Form =:= str6) of
                                            true -> 6;
                                            false -> 3
                                        end
                                    ]
                                ],
                                Fx
                            ),
                            L1 = case (Form =:= pvec3s) of
                                true -> xa_air_opt_loop_emit(al_cdr(L0), "lut_s", "i64", "l.shl", [al_car(L0), ['imm-i', 3]], Fx);
                                false -> L0
                            end,
                            Ok = xa_air_opt_loop_emit(al_cdr(L1), "lut_ok", "b1", "l.ult", [['imm-i', Umax], al_car(L1)], Fx),
                            Cl = xa_air_opt_loop_clone(
                                xa_air_opt_loop_cur_blks(al_cdr(Rg), #{}, Blocks, nil),
                                Fx,
                                "_lut",
                                al_at(al_cdr(Ok), 1)
                            ),
                            Bmap = al_at(Cl, 1),
                            Cblks = xa_air_opt_loop_force(al_at(Cl, 0), CkBids, Blocks, Bmap, 1),
                            Fh = maps:get(Hname, Bmap, nil),
                            Dps = xa_air_opt_loop_param_vars(al_at(Dk, 1), nil),
                            Dterm = xa_air_mk_term("br", [al_car(Ok), ['blk-ref', Fh, Dps], ['blk-ref', Hname, Dps]], nil, nil),
                            Dblk = xa_air_opt_loop_disp_blk(Dk, al_cdr(Ok), Dterm),
                            Nfn = xa_air_opt_loop_assemble(Fn, Fx, Lp, #{}, al_cons(Dblk, Cblks), al_at(Dk, 0)),
                            case al_truthy(xa_air_opt_loop_fn_ok_p(Nfn)) of
                                true -> Nfn;
                                false -> nil
                            end
                    end
            end
    end.

%% Walks loop headers trying LUT versioning; canonicalizes an entry header (block 0) on demand.
% local
xa_air_opt_l_lut_loop_hdrs(Hdrs, Fn, Fx, AvM) ->
    case (Hdrs =:= nil orelse Hdrs =:= []) of
        true -> nil;
        false ->
            H = al_car(Hdrs),
            case (H =:= 0) of
                true ->
                    Fn1 = xa_air_opt_loop_canon_entry(Fn, Fx),
                    Fx1 = xa_air_opt_loop_fcx(Fn1),
                    case (Fx1 =:= nil orelse Fx1 =:= []) of
                        true -> nil;
                        false ->
                            Av1 = xa_air_opt_l_run_kb_av(al_at(Fx1, 0), al_at(Fx1, 1), al_at(Fx1, 2)),
                            R = xa_air_opt_l_lut_try_hdr(1, Fn1, Fx1, Av1),
                            case (not (R =:= nil orelse R =:= [])) of
                                true -> R;
                                false -> xa_air_opt_l_lut_loop_hdrs(al_cdr(Hdrs), Fn, Fx, AvM)
                            end
                    end;
                false ->
                    R_1 = xa_air_opt_l_lut_try_hdr(H, Fn, Fx, AvM),
                    case (not (R_1 =:= nil orelse R_1 =:= [])) of
                        true -> R_1;
                        false -> xa_air_opt_l_lut_loop_hdrs(al_cdr(Hdrs), Fn, Fx, AvM)
                    end
            end
    end.

%% `-O2` KnownBits-bounded LUT loop versioning: hoists `>= 3` bounded lookup-table checks on an invariant string/pvec
%% into a single preheader check `Umax <u len(V)` (zero trip-count threshold) with an untouched fallback loop.
xa_air_opt_l_lut_bce_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    Blkidx = xa_air_fn_blkidx(Fn),
    case ((Nb < 3) orelse
        (Nb > 250) orelse
        (Blkidx =:= nil orelse Blkidx =:= []) orelse
        (not al_truthy(xa_air_opt_loop_enabled_p(Fn))) orelse
        (not al_truthy(xa_air_opt_licm_has_retreat_p(Blocks, 0, Nb, Blkidx))) orelse
        al_truthy(xa_air_opt_has_handler_p(Blocks, 0, Nb)) orelse
        al_truthy(xa_air_opt_rpo_has_hcase_p(xa_air_opt_licm_iota(0, Nb, nil), Blocks)) orelse
        (not al_truthy(xa_air_opt_bw_has_checks_p(Blocks, 0, 3)))) of
        true -> Fn;
        false ->
            Fx = xa_air_opt_loop_fcx(Fn),
            case (Fx =:= nil orelse Fx =:= []) of
                true -> Fn;
                false ->
                    AvM = xa_air_opt_l_run_kb_av(al_at(Fx, 0), al_at(Fx, 1), al_at(Fx, 2)),
                    Hdrs = xa_air_opt_licm_headers(al_at(Fx, 4), al_at(Fx, 6), nil),
                    R = xa_air_opt_l_lut_loop_hdrs(Hdrs, Fn, Fx, AvM),
                    case (R =:= nil orelse R =:= []) of
                        true -> Fn;
                        false -> xa_air_opt_l_fn_core(R)
                    end
            end
    end.

%% Pre-loop `-O2` AIR-L passes (branchless `f64-abs`, KB double-bounds-check fusion, KB LUT loop versioning).
xa_air_opt_l_o2_pre(Fn) ->
    case (not al_truthy(xa_air_opt_loop_enabled_p(Fn))) of
        true -> Fn;
        false -> xa_air_opt_l_lut_bce_fn(xa_air_opt_l_ubnd_fuse_fn(xa_air_opt_l_fabs_fn(Fn)))
    end.

%% Post-loop `-O2` AIR-L passes (2-result `*.ovf` dispatch CSE and `l.loadx`/`l.storex` constant-add disp folding).
xa_air_opt_l_o2_post(Fn) ->
    case (not al_truthy(xa_air_opt_loop_enabled_p(Fn))) of
        true -> Fn;
        false -> xa_air_opt_l_idx_disp_fn(xa_air_opt_l_ovf_cse_fn(Fn))
    end.

%% Extracts a single verified scalar/container fact ("fix" or (kind K)) from a `ret` operand, else nil.
% local
xa_air_opt_h_mv_op_fact(Opnd, Valtbl) ->
    Tag = xa_air_v_op_tag(Opnd),
    case (Tag =:= 'imm-i') of
        true -> V = xa_air_v_op_arg1(Opnd),
        case (is_number(V) andalso (not is_float(V)) andalso al_truthy(xa_air_l_fixnum_fits(V))) of
            true -> "fix";
            false -> nil
        end;
        false -> case ((Tag =:= 'imm-sym') orelse (Tag =:= 'imm-t')) of
            true -> ["kind", "symbol"];
            false -> case (Tag =:= var) of
                true -> xa_air_opt_h_mv_pick_fact(xa_air_v_val_facts(xa_air_v_op_arg1(Opnd), Valtbl));
                false -> nil
            end
        end
    end.

%% Picks "fix" or a concrete container `(kind K)` from a verified AIR fact list, else nil.
% local
xa_air_opt_h_mv_pick_fact(Fl) ->
    case (Fl =:= nil orelse Fl =:= []) of
        true -> nil;
        false -> case (al_car(Fl) =:= "fix") of
            true -> "fix";
            false -> case (al_pairp(al_car(Fl)) andalso
                (al_car(al_car(Fl)) =:= "kind") andalso
                al_pairp(al_cdr(al_car(Fl))) andalso
                al_truthy(xa_air_opt_licm_str_in_p(
                    al_nth(1, al_car(Fl)),
                    [
                        "string",
                        "map",
                        "vec",
                        "f64-vec",
                        "i64-vec",
                        "i32-vec",
                        "f32-vec",
                        "u8-vec",
                        "strbuf",
                        "pair",
                        "symbol"
                    ]
                ))) of
                true -> al_car(Fl);
                false -> xa_air_opt_h_mv_pick_fact(al_cdr(Fl))
            end
        end
    end.

%% Lattice meet of two slot facts ('top = seed, nil = unknown, else exact fact match).
% local
xa_air_opt_h_mv_meet1(A, B) ->
    case (A =:= top) of
        true -> B;
        false -> case (B =:= top) of
            true -> A;
            false -> case ((A =:= nil orelse A =:= []) orelse (B =:= nil orelse B =:= [])) of
                true -> nil;
                false -> case (A =:= B) of
                    true -> A;
                    false -> nil
                end
            end
        end
    end.

%% Elementwise meet of two equal-length slot fact lists.
% local
xa_air_opt_h_mv_meet(Xs, Ys, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Ys =:= nil orelse Ys =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_h_mv_meet(
                al_cdr(Xs),
                al_cdr(Ys),
                al_cons(xa_air_opt_h_mv_meet1(al_car(Xs), al_car(Ys)), Acc)
            )
    end.

%% Extracts per-slot facts for a `ret` operand list of length `nrets`.
% local
% -spec xa_air_opt_h_mv_ret_args(any(), any(), integer(), integer(), any()) -> any().
xa_air_opt_h_mv_ret_args(Args, Valtbl, I, Nrets, Acc) ->
    case (I >= Nrets) of
        true -> lists:reverse(Acc);
        false ->
            A = case (I < xa_list_len(Args)) of
                true -> al_nth(I, Args);
                false -> nil
            end,
            xa_air_opt_h_mv_ret_args(
                Args,
                Valtbl,
                al_wrap((I + 1)),
                Nrets,
                al_cons(case (A =:= nil orelse A =:= []) of
                    true -> nil;
                    false -> xa_air_opt_h_mv_op_fact(A, Valtbl)
                end, Acc)
            )
    end.

%% Per-slot facts for one returning terminator (`ret` or direct `tailcall`/`tailcall.u`), else nil.
% local
% -spec xa_air_opt_h_mv_term_facts(any(), any(), any(), integer()) -> any().
xa_air_opt_h_mv_term_facts(Term, Valtbl, Fm, Nrets) ->
    Op = al_str(xa_air_term_op(Term)),
    Args = xa_air_term_args(Term),
    case (Op =:= "ret") of
        true -> xa_air_opt_h_mv_ret_args(Args, Valtbl, 0, Nrets, nil);
        false -> case ((Op =:= "tailcall") orelse (Op =:= "tailcall.u")) of
            true -> Cn = case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')) of
                true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                false -> nil
            end,
            Entry = case (Cn =:= nil orelse Cn =:= []) of
                true -> nil;
                false -> maps:get(Cn, Fm, nil)
            end,
            case ((not (Entry =:= nil orelse Entry =:= [])) andalso (xa_list_len(Entry) =:= Nrets)) of
                true -> Entry;
                false -> nil
            end;
            false -> nil
        end
    end.

%% Visits blocks `b..nb-1` of one function meeting per-slot facts across returning exits (`trap` never returns).
% local
% -spec xa_air_opt_h_mv_visit_blks(list(), integer(), integer(), any(), any(), integer(), any()) -> any().
xa_air_opt_h_mv_visit_blks(Blocks, B, Nb, Valtbl, Fm, Nrets, Acc) ->
    case (B >= Nb) of
        true ->
            case (Acc =:= nil orelse Acc =:= []) of
                true -> xa_air_opt_h_mkbs(Nrets, nil, nil);
                false -> Acc
            end;
        false ->
            Term = xa_air_blk_term(al_at(Blocks, B)),
            Op = case (Term =:= nil orelse Term =:= []) of
                true -> nil;
                false -> al_str(xa_air_term_op(Term))
            end,
            case ((Op =:= nil orelse Op =:= []) orelse
                (Op =:= "jump") orelse
                (Op =:= "br") orelse
                (Op =:= "switch") orelse
                (Op =:= "trap")) of
                true -> xa_air_opt_h_mv_visit_blks(Blocks, al_wrap((B + 1)), Nb, Valtbl, Fm, Nrets, Acc);
                false -> case ((Op =:= "ret") orelse (Op =:= "tailcall") orelse (Op =:= "tailcall.u")) of
                    true -> This = xa_air_opt_h_mv_term_facts(Term, Valtbl, Fm, Nrets),
                    This2 = case (This =:= nil orelse This =:= []) of
                        true -> xa_air_opt_h_mkbs(Nrets, nil, nil);
                        false -> This
                    end,
                    Nacc = case (Acc =:= nil orelse Acc =:= []) of
                        true -> This2;
                        false -> xa_air_opt_h_mv_meet(Acc, This2, nil)
                    end,
                    xa_air_opt_h_mv_visit_blks(Blocks, al_wrap((B + 1)), Nb, Valtbl, Fm, Nrets, Nacc);
                    false -> xa_air_opt_h_mkbs(Nrets, nil, nil)
                end
            end
    end.

%% Seeds GFP map with `'top` per slot for every local multi-value function lacking `dynamic-ret`.
% local
% !unique: Acc: !map, -> !map
% -spec xa_air_opt_h_mv_init(any(), map()) -> map().
xa_air_opt_h_mv_init(Funcs, Acc) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> Acc;
        false ->
            Fn = al_car(Funcs),
            Nrets = xa_list_len(xa_air_fn_rets(Fn)),
            xa_air_opt_h_mv_init(
                al_cdr(Funcs),
                case ((Nrets >= 2) andalso (not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "dynamic-ret")))) of
                    true -> al_put(Acc, xa_air_fn_name(Fn), xa_air_opt_h_mkbs(Nrets, top, nil));
                    false -> Acc
                end
            )
    end.

%% One GFP iteration over multi-value functions `funcs`.
% local
% !unique: Acc: !map
% -spec xa_air_opt_h_mv_iter(any(), map(), any(), any()) -> any().
xa_air_opt_h_mv_iter(Funcs, Acc, Chg, Prev) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true -> al_cons(Acc, Chg);
        false ->
            Fn = al_car(Funcs),
            Name = xa_air_fn_name(Fn),
            Nrets = xa_list_len(xa_air_fn_rets(Fn)),
            case (not maps:is_key(Name, Prev)) of
                true -> xa_air_opt_h_mv_iter(al_cdr(Funcs), Acc, Chg, Prev);
                false ->
                    Blks = xa_air_fn_blocks(Fn),
                    Bs = xa_air_opt_h_mv_visit_blks(Blks, 0, al_len(Blks), xa_air_fn_valtbl(Fn), Prev, Nrets, nil),
                    xa_air_opt_h_mv_iter(
                        al_cdr(Funcs),
                        al_put(Acc, Name, Bs),
                        case Chg of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                (not (maps:get(Name, Prev, nil) =:= Bs))
                        end,
                        Prev
                    )
            end
    end.

%% Replaces any unconverged `'top` slot with nil and reports whether any slot holds a concrete fact.
% local
xa_air_opt_h_mv_clean_slots(Xs, Acc, Any) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true ->
            case al_truthy(Any) of
                true -> lists:reverse(Acc);
                false -> nil
            end;
        false ->
            V = case (al_car(Xs) =:= top) of
                true -> nil;
                false -> al_car(Xs)
            end,
            xa_air_opt_h_mv_clean_slots(
                al_cdr(Xs),
                al_cons(V, Acc),
                case Any of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (not (V =:= nil orelse V =:= []))
                end
            )
    end.

%% Filters converged GFP map `m` to entries with at least one proven slot fact.
% local
% !unique: Acc: !map, -> !map
% -spec xa_air_opt_h_mv_prune(any(), any(), map()) -> map().
xa_air_opt_h_mv_prune(Ks, M, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Cs = xa_air_opt_h_mv_clean_slots(maps:get(al_car(Ks), M, nil), nil, nil),
            xa_air_opt_h_mv_prune(
                al_cdr(Ks),
                M,
                case (Cs =:= nil orelse Cs =:= []) of
                    true -> Acc;
                    false -> al_put(Acc, al_car(Ks), Cs)
                end
            )
    end.

%% Bounded GFP (<=8 sweeps) computing verified per-slot return facts for local multi-value functions.
% local
% -spec xa_air_opt_h_mv_fp(any(), any(), integer()) -> any().
xa_air_opt_h_mv_fp(Funcs, Prev, Iter) ->
    case (Iter >= 8) of
        true -> nil;
        false ->
            R = xa_air_opt_h_mv_iter(Funcs, #{}, nil, Prev),
            case (not al_truthy(al_cdr(R))) of
                true ->
                    P = xa_air_opt_h_mv_prune(maps:keys(al_car(R)), al_car(R), #{}),
                    case (al_len(P) > 0) of
                        true -> P;
                        false -> nil
                    end;
                false -> xa_air_opt_h_mv_fp(Funcs, al_car(R), al_wrap((Iter + 1)))
            end
    end.

%% Attaches `-O2` multi-value return-slot facts onto `literals` under key `'mv-fix-m` when `loop-opt` fns exist.
xa_air_opt_h_mv_attach_literals(Literals, Funcs) ->
    case (not al_truthy(xa_air_opt_par_any_loop_opt_p(Funcs))) of
        true -> Literals;
        false ->
            Init = xa_air_opt_h_mv_init(Funcs, #{}),
            case (al_len(Init) =:= 0) of
                true -> Literals;
                false ->
                    MvM = xa_air_opt_h_mv_fp(Funcs, Init, 0),
                    case (MvM =:= nil orelse MvM =:= []) of
                        true -> Literals;
                        false ->
                            al_put(case (Literals =:= nil orelse Literals =:= []) of
    true -> #{};
    false -> Literals
end, 'mv-fix-m', MvM)
                    end
            end
    end.

%% True when `insts[i..n)` contains a direct multi-value `call` targeting a callee in `mv-m`.
% local
% -spec xa_air_opt_h_mv_insts_has_call_p(list(), integer(), integer(), any()) -> any().
xa_air_opt_h_mv_insts_has_call_p(Insts, I, N, MvM) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_inst_op(Ins),
            Opstr = case is_list(Op) of
                true -> Op;
                false -> al_str(Op)
            end,
            Dsts = xa_air_inst_dsts(Ins),
            Args = xa_air_inst_args(Ins),
            case ((Opstr =:= "call") andalso
                (is_list(Dsts) andalso Dsts =/= []) andalso
                al_pairp(al_cdr(Dsts)) andalso
                (is_list(Args) andalso Args =/= []) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym') andalso
                (not al_truthy(xa_air_v_has_attr_p(xa_air_inst_attrs(Ins), "ret-guard"))) andalso
                maps:is_key(al_str(xa_air_v_op_arg1(al_car(Args))), MvM)) of
                true -> true;
                false -> xa_air_opt_h_mv_insts_has_call_p(Insts, al_wrap((I + 1)), N, MvM)
            end
    end.

%% True when any block in `blocks[b..nb)` calls a multi-value callee in `mv-m`.
% local
% -spec xa_air_opt_h_mv_blks_has_call_p(list(), integer(), integer(), any()) -> any().
xa_air_opt_h_mv_blks_has_call_p(Blocks, B, Nb, MvM) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            case al_truthy(xa_air_opt_h_mv_insts_has_call_p(Insts, 0, al_len(Insts), MvM)) of
                true -> true;
                false -> xa_air_opt_h_mv_blks_has_call_p(Blocks, al_wrap((B + 1)), Nb, MvM)
            end
    end.

%% Applies multi-value return-slot fact narrowing to every `loop-opt` caller in `funcs` with a call into `mv-m`.
% local
xa_air_opt_h_mv_stamp_loop(Funcs, Orig, MvM, Acc, Chg) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true ->
            case al_truthy(Chg) of
                true -> lists:reverse(Acc);
                false -> Orig
            end;
        false ->
            Fn = al_car(Funcs),
            Blks = xa_air_fn_blocks(Fn),
            Hit = case al_truthy(xa_air_opt_licm_tag_p(xa_air_fn_attrs(Fn), "loop-opt")) of
                true ->
                    case (not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "h-final"))) of
                        true ->
                            xa_air_opt_h_mv_blks_has_call_p(Blks, 0, al_len(Blks), MvM);
                        false -> nil
                    end;
                false -> nil
            end,
            case (not al_truthy(Hit)) of
                true -> xa_air_opt_h_mv_stamp_loop(al_cdr(Funcs), Orig, MvM, al_cons(Fn, Acc), Chg);
                false ->
                    Pt = xa_air_opt_h_passthru_core(Blks),
                    Fr = xa_air_opt_h_facts_with_rpo_mv(al_car(Pt), xa_air_fn_blkidx(Fn), MvM),
                    Fchg = case al_cdr(Pt) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            al_nth(1, Fr)
                    end,
                    Nfn = case al_truthy(Fchg) of
                        true -> xa_air_opt_rebuild_fn(Fn, al_nth(0, Fr));
                        false -> Fn
                    end,
                    xa_air_opt_h_mv_stamp_loop(
                        al_cdr(Funcs),
                        Orig,
                        MvM,
                        al_cons(Nfn, Acc),
                        case Chg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Fchg end
                    )
            end
    end.

%% Runs intra-function AIR-H fact narrowing on multi-value candidate callees in `init` so `h.fx.*` results and
%% loop-carried accumulator block parameters carry their verified facts before `xa-air-opt-h-mv-fp` runs.
% local
xa_air_opt_h_mv_prefact_loop(Funcs, Orig, Init, Acc, Chg) ->
    case (Funcs =:= nil orelse Funcs =:= []) of
        true ->
            case al_truthy(Chg) of
                true -> lists:reverse(Acc);
                false -> Orig
            end;
        false ->
            Fn = al_car(Funcs),
            Hit = case maps:is_key(xa_air_fn_name(Fn), Init) of
                true ->
                    case al_truthy(xa_air_opt_licm_tag_p(xa_air_fn_attrs(Fn), "loop-opt")) of
                        true ->
                            (not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "h-final")));
                        false -> nil
                    end;
                false -> nil
            end,
            case (not al_truthy(Hit)) of
                true -> xa_air_opt_h_mv_prefact_loop(al_cdr(Funcs), Orig, Init, al_cons(Fn, Acc), Chg);
                false ->
                    Pt = xa_air_opt_h_passthru_core(xa_air_fn_blocks(Fn)),
                    Fr = xa_air_opt_h_facts_with_rpo_mv(al_car(Pt), xa_air_fn_blkidx(Fn), nil),
                    Fchg = case al_cdr(Pt) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            al_nth(1, Fr)
                    end,
                    Nfn = case al_truthy(Fchg) of
                        true -> xa_air_opt_rebuild_fn(Fn, al_nth(0, Fr));
                        false -> Fn
                    end,
                    xa_air_opt_h_mv_prefact_loop(
                        al_cdr(Funcs),
                        Orig,
                        Init,
                        al_cons(Nfn, Acc),
                        case Chg of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Fchg end
                    )
            end
    end.

%% Module-level `-O2` multi-value return-slot fact propagation for native pipelines (`xa-air-opt-h-inline-m4b-fns`
%% and `xa-air-opt-h-inline-mod`), preserving list identity with zero allocations on `-O1` modules.
xa_air_opt_h_mv_stamp_fns(Funcs) ->
    case (not al_truthy(xa_air_opt_par_any_loop_opt_p(Funcs))) of
        true -> Funcs;
        false ->
            Init = xa_air_opt_h_mv_init(Funcs, #{}),
            case (al_len(Init) =:= 0) of
                true -> Funcs;
                false ->
                    Funcs1 = xa_air_opt_h_mv_prefact_loop(Funcs, Funcs, Init, nil, nil),
                    MvM = xa_air_opt_h_mv_fp(Funcs1, Init, 0),
                    case (MvM =:= nil orelse MvM =:= []) of
                        true -> Funcs1;
                        false -> xa_air_opt_h_mv_stamp_loop(Funcs1, Funcs1, MvM, nil, nil)
                    end
            end
    end.

%% Extracts the module multi-value return-slot fact map for `fn` when `fn` carries `loop-opt`, else nil.
xa_air_opt_h_mv_map_of(Fn, Literals) ->
    case ((not (Literals =:= nil orelse Literals =:= [])) andalso
        al_truthy(xa_air_opt_licm_tag_p(xa_air_fn_attrs(Fn), "loop-opt"))) of
        true -> maps:get('mv-fix-m', Literals, nil);
        false -> nil
    end.

%% Seeds `fm` with verified per-slot facts for `val` destinations of a direct multi-value `call`.
xa_air_opt_h_mv_seed_loop(Dsts, Fs, Fm) ->
    case ((Dsts =:= nil orelse Dsts =:= []) orelse (Fs =:= nil orelse Fs =:= [])) of
        true -> Fm;
        false ->
            D = al_car(Dsts),
            F = al_car(Fs),
            Nfm = case ((not (F =:= nil orelse F =:= [])) andalso (xa_air_v_dst_type(D) =:= "val")) of
                true -> xa_air_opt_fmap_add(Fm, xa_air_v_dst_name(D), F);
                false -> Fm
            end,
            xa_air_opt_h_mv_seed_loop(al_cdr(Dsts), al_cdr(Fs), Nfm)
    end.

%% Enriches `fm` with verified return-slot facts when `opstr` is a direct multi-value `call` in `mv-m`.
xa_air_opt_h_mv_seed_fm(Opstr, Dsts, Args, Attrs, MvM, Fm) ->
    case ((not (MvM =:= nil orelse MvM =:= [])) andalso
        (Opstr =:= "call") andalso
        (is_list(Dsts) andalso Dsts =/= []) andalso
        al_pairp(al_cdr(Dsts)) andalso
        (is_list(Args) andalso Args =/= []) andalso
        (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym') andalso
        (not al_truthy(xa_air_v_has_attr_p(Attrs, "ret-guard")))) of
        true ->
            Fs = maps:get(al_str(xa_air_v_op_arg1(al_car(Args))), MvM, nil),
            case ((is_list(Fs) andalso Fs =/= []) andalso (xa_list_len(Fs) =:= xa_list_len(Dsts))) of
                true -> xa_air_opt_h_mv_seed_loop(Dsts, Fs, Fm);
                false -> Fm
            end;
        false -> Fm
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

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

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

