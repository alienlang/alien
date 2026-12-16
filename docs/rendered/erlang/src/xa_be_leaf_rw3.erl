% [Alien pure view (erlang) | 234 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_leaf_rw_av/3, xa_be_leaf_rw_r3_cold_call/2, xa_be_leaf_rw_r3_match/2, xa_be_leaf_rw_r3_match_load/7, xa_be_leaf_rw_ffok_x/3, xa_be_leaf_rw_fits_i64_w/3, xa_be_leaf_rw_load_addr/2, xa_be_leaf_rw_zkey/4, xa_be_leaf_rw_zkey_f/5, xa_be_leaf_rw_r3_off_disp_ok_p/7, xa_be_leaf_rw_addr_safe_p/6, xa_be_leaf_rw_r3_safe_p/3, xa_be_leaf_rw_sum_guard_p/6, xa_be_leaf_rw_sum_guard_ns/7, xa_be_leaf_rw_sum_guard_is/7, xa_be_leaf_rw_int_guards_all/2, xa_be_leaf_rw_iga_ns/4, xa_be_leaf_rw_r3eq_const/2, xa_be_leaf_rw_r3eq_cold/4, xa_be_leaf_rw_r3eq_cold_scan/6, xa_be_leaf_rw_r3eq_fast_cmp/5, xa_be_leaf_rw_r3eq_fc_scan/5, xa_be_leaf_rw_r3eq_ret_sel/2, xa_be_leaf_rw_r3eq_false_eq_p/5, xa_be_leaf_rw_r3eq_at/5, xa_be_leaf_rw_r3eq_all/4, xa_be_leaf_rw_r3eq_all_ns/6, xa_be_leaf_rw_r3eq_cold_p/4, xa_be_leaf_rw_r3eq_at_anyw_p/5, xa_be_leaf_rw_r3eq_apply_all/3, xa_be_leaf_rw_r3_closure_t/9, xa_be_leaf_rw_r3eq_tags/2, xa_be_leaf_rw_r3/2, xa_be_leaf_rw_r3_keep_p/2, xa_be_leaf_rw_collapse_q_keep/4, xa_be_leaf_rw_rp_all/3, xa_be_leaf_rw_fold_guards/2, xa_be_leaf_rw_r3_apply/5, xa_be_leaf_rw_r3_chain/3, xa_be_leaf_rw_r3w_cold_call/2, xa_be_leaf_rw_r3w_args_eq_p/5, xa_be_leaf_rw_r3w_no_param_p/2, xa_be_leaf_rw_r3w_eff_ret/2, xa_be_leaf_rw_r3w_same_exit_p/3, xa_be_leaf_rw_store_addr/2, xa_be_leaf_rw_r3w_only_store/2, xa_be_leaf_rw_r3w_raw/5, xa_be_leaf_rw_r3w_store_repl_val/2, xa_be_leaf_rw_r3w_head/2, xa_be_leaf_rw_r3w_i64/4, xa_be_leaf_rw_r3w_u64be/4, xa_be_leaf_rw_r3w_tag_br/3, xa_be_leaf_rw_r3w/2, xa_be_leaf_rw_r5/2, xa_be_leaf_rw_u64_box_sym_p/1, xa_be_leaf_rw_r5u/2, xa_be_leaf_rw_u64_const/2, xa_be_leaf_rw_r5u64_boxes/3, xa_be_leaf_rw_r5u64_boxes_is/3, xa_be_leaf_rw_r5u64_op/4, xa_be_leaf_rw_r5u64_seed/2, xa_be_leaf_rw_r5u64_grow/3, xa_be_leaf_rw_r5u64_grow_ns/4, xa_be_leaf_rw_r5u64_grow_is/4, xa_be_leaf_rw_r5u64_grow_ps/6, xa_be_leaf_rw_r5u64_args_ok_p/5, xa_be_leaf_rw_u64_lt0_match/3, xa_be_leaf_rw_u64_lt0_cold_p/4, xa_be_leaf_rw_u64_mod_match/4, xa_be_leaf_rw_u64_mod_find_wd/2, xa_be_leaf_rw_u64_mod_find_wd_dom/4, xa_be_leaf_rw_u64_mod_fwd_loop/6, xa_be_leaf_rw_u64_mod_arms/8, xa_be_leaf_rw_u64_mod_hop/10, xa_be_leaf_rw_u64_mod_fchain/11, xa_be_leaf_rw_u64_mod_cold/3, xa_be_leaf_rw_u64_mod_fast_ok_p/2, xa_be_leaf_rw_u64_mod_unbox_p/3, xa_be_leaf_rw_u64_mod_div_op_p/4, xa_be_leaf_rw_u64_mod_imm/1, xa_be_leaf_rw_u64_mod_adj_p/5, xa_be_leaf_rw_u64_mod_mask_p/6, xa_be_leaf_rw_u64_mod_unfloor/4, xa_be_leaf_rw_u64_mod_sr_pow2_p/4, xa_be_leaf_rw_u64_mod_sr_gm_p/4, xa_be_leaf_rw_u64_mod_immk_p/3, xa_be_leaf_rw_u64_mod_shlk_q/3, xa_be_leaf_rw_u64_mod_gm_strip_sgn/4, xa_be_leaf_rw_u64_mod_fast_eq/5, xa_be_leaf_rw_r5u64_prune/4, xa_be_leaf_rw_r5u64_ret_ok_p/3, xa_be_leaf_rw_r5u64_keep/6, xa_be_leaf_rw_r5u64_prod_ok_p/4, xa_be_leaf_rw_r5u64_uses_ok_p/6, xa_be_leaf_rw_r5u64_w_ok_p/5, xa_be_leaf_rw_r5u64_sar_ok_p/4, xa_be_leaf_rw_r5u64_mod_blk_p/6, xa_be_leaf_rw_r5u64_lt_ok_p/3, xa_be_leaf_rw_r5u64_tag_ok_p/5, xa_be_leaf_rw_r5u64_tag_ss_p/6, xa_be_leaf_rw_r5u64_eq0_brs_p/5, xa_be_leaf_rw_r5u64_eq6_brs_p/3, xa_be_leaf_rw_r5u64_or_mod_p/4, xa_be_leaf_rw_r5u64_consumers/3, xa_be_leaf_rw_r5u64_cons_v/3, xa_be_leaf_rw_r5u64_words/2, xa_be_leaf_rw_r5u64_guards/3, xa_be_leaf_rw_r5u64_lt0s/3, xa_be_leaf_rw_r5u64_hdiv/7, xa_be_leaf_rw_r5u64_mods/4, xa_be_leaf_rw_r5u64_mods_sw/1, xa_be_leaf_rw_r5u64_bare_unbox/3, xa_be_leaf_rw_r5u64_wtags/3, xa_be_leaf_rw_r5u64_wt_sites/2, xa_be_leaf_rw_r5u64_edges/4, xa_be_leaf_rw_r5u64_eops/5, xa_be_leaf_rw_r5u64_eargs/6, xa_be_leaf_rw_r5u64_retype/4, xa_be_leaf_rw_r5u64_del_boxes/4, xa_be_leaf_rw_r5u64_rp/4, xa_be_leaf_rw_r5u64/1, xa_be_leaf_rw_bool_const/2, xa_be_leaf_rw_vb_op/2, xa_be_leaf_rw_r7/2, xa_be_leaf_rw_r7b_op/3, xa_be_leaf_rw_r7b_grow/2, xa_be_leaf_rw_r7b_grow_ns/3, xa_be_leaf_rw_r7b_grow_is/3, xa_be_leaf_rw_r7b_grow_ps/5, xa_be_leaf_rw_r7b_args_ok_p/4, xa_be_leaf_rw_r7b_prune/2, xa_be_leaf_rw_r7b_keep/4, xa_be_leaf_rw_r7b_prod_ok_p/3, xa_be_leaf_rw_r7b_uses_ok_p/4, xa_be_leaf_rw_r7b_words/3, xa_be_leaf_rw_r7b_words_v/3, xa_be_leaf_rw_r7b_edges/3, xa_be_leaf_rw_r7b_eops/4, xa_be_leaf_rw_r7b_eargs/5, xa_be_leaf_rw_r7b_retype/3, xa_be_leaf_rw_r7b/1, xa_be_leaf_rw_uniform_ret/1, xa_be_leaf_rw_ty/2, xa_be_leaf_rw_ret_class/4, xa_be_leaf_rw_r6_plan/2, xa_be_leaf_rw_r6_fx/3, xa_be_leaf_rw_s_in_p/3, xa_be_leaf_rw_r6_raw/3, xa_be_leaf_rw_freshes/3, xa_be_leaf_rw_mk/4, xa_be_leaf_rw_chk_insts/5, xa_be_leaf_rw_r6/2, xa_be_leaf_rw_r6_seed/1, xa_be_leaf_rw_r6_apply/5, xa_be_leaf_rw_r6_chk/5, xa_be_leaf_rw_conv_add/2, xa_be_leaf_rw_ret_blks/2, xa_be_leaf_rw_ret_blks_acc/3, xa_be_leaf_rw_ret_ty_ok_p/3, xa_be_leaf_rw_r6_final/1, xa_be_leaf_rw_all_conv_p/4, xa_be_leaf_rw_attrs_rm/2, xa_be_leaf_rw_attrs_rm_acc/3, xa_be_leaf_rw_swap_cmp/1, xa_be_leaf_rw_w2_slot/2, xa_be_leaf_rw_w2_cmp/1, xa_be_leaf_rw_w2/4, xa_be_leaf_rw_w2_ns/5, xa_be_leaf_rw_w2_at/5, xa_be_leaf_rw_w2_index/2, xa_be_leaf_rw_w2i_ns/5, xa_be_leaf_rw_w2_wm/5, xa_be_leaf_rw_w2i_hit/5, xa_be_leaf_rw_w2_sole_wm/5, xa_be_leaf_rw_w2i_collect/6, xa_be_leaf_rw_div_wit_wm/5, xa_be_leaf_rw_div_wit/4, xa_be_leaf_rw_alias_src/3, xa_be_leaf_rw_single_src/3, xa_be_leaf_rw_r9/2, xa_be_leaf_rw_r9g_split/3, xa_be_leaf_rw_r9g_pre_ok_p/4, xa_be_leaf_rw_r9g_sar_loop_p/4, xa_be_leaf_rw_r9g_w2_doms_sar_p/5, xa_be_leaf_rw_r9g_w2ds_ns/6, xa_be_leaf_rw_r9g_emit/8, xa_be_leaf_rw_r9g_no_eff_p/1, xa_be_leaf_rw_r9g/2, xa_be_leaf_rw_r15/2, xa_be_leaf_rw_r15_b1/2, xa_be_leaf_rw_r15_01/2, xa_be_leaf_rw_r15_zext_b1/2, xa_be_leaf_rw_r15_eqz/2, xa_be_leaf_rw_r15_imm_eq/2, xa_be_leaf_rw_r15_swap/5, xa_be_leaf_rw_r15_set/6, xa_be_leaf_rw_r15_range/5, xa_be_leaf_rw_r15_norm/2, xa_be_leaf_rw_r15_wargs/2, xa_be_leaf_rw_r15_bound/2, xa_be_leaf_rw_r16/2, xa_be_leaf_rw_r16_x/2, xa_be_leaf_rw_r16_ret_p/4, xa_be_leaf_rw_r16_src/3, xa_be_leaf_rw_r5a_ta/4, xa_be_leaf_rw_r5a_const/2, xa_be_leaf_rw_r5a_f64_init/2, xa_be_leaf_rw_r5a_make_info/2, xa_be_leaf_rw_r5a_edge_p/4, xa_be_leaf_rw_r5a_u8_set_p/1, xa_be_leaf_rw_r5a_u8_get_p/1, xa_be_leaf_rw_r5a_mem_w/2, xa_be_leaf_rw_r5a_grow/10, xa_be_leaf_rw_r5a_pidx/3, xa_be_leaf_rw_r5a_prune/5, xa_be_leaf_rw_r5a_classify/5, xa_be_leaf_rw_r5a_writ_chain/8, xa_be_leaf_rw_r5a_init_stores/5, xa_be_leaf_rw_r5a_fold_const/4, xa_be_leaf_rw_r5a_fold_brs/4, xa_be_leaf_rw_r5a_bail_colds/3, xa_be_leaf_rw_r5a_rw_mems/3, xa_be_leaf_rw_r5a_dr_is/4, xa_be_leaf_rw_r5a_drop/2, xa_be_leaf_rw_r5a_filter_by/3, xa_be_leaf_rw_r5a_km/3, xa_be_leaf_rw_r5a_build_masks/4, xa_be_leaf_rw_r5a_rw_bref/2, xa_be_leaf_rw_r5a_rw_brefs/3, xa_be_leaf_rw_r5a_rw_ops/3, xa_be_leaf_rw_r5a_dp_blks/3, xa_be_leaf_rw_r5a_emit_alloc/7, xa_be_leaf_rw_r5a_idx_ok_p/5, xa_be_leaf_rw_r5a/2]).

%% Analysis AV of operand o at the block defining-or-using name bn (via the current ref analysis an).
xa_be_leaf_rw_av(An, Bn, O) ->
    Bi = xa_be_leaf_iv_bidx(An, Bn),
    case (Bi =:= nil orelse Bi =:= []) of
        true -> xa_be_leaf_iv_top();
        false -> xa_be_leaf_iv_at(An, Bi, O)
    end.

%% Cold-call instruction of an R3 diamond: `(call.rt ...)` alone, or 1 cold-sunk pure fixnum offset (`h.const (i k)`
%% or `l.fix.word w`), or 2 cold-sunk ops (`l.add/l.sub w (i 8*d)` + `l.fix.word`) used solely as the call's arg 2.
xa_be_leaf_rw_r3_cold_call(Ref, Cb) ->
    Ci = case (al_truthy(Cb) andalso al_truthy(xa_be_leaf_rw_cold_p(Cb))) of
        true -> xa_be_leaf_rb_insts(Cb);
        false -> nil
    end,
    case ((is_list(Ci) andalso Ci =/= []) andalso
        al_null(al_cdr(Ci)) andalso
        ((xa_list_len(xa_air_inst_args(al_car(Ci))) =:= 3) orelse
            ((xa_list_len(xa_air_inst_args(al_car(Ci))) =:= 2) andalso
                (xa_be_leaf_rw_rt_sym(al_car(Ci)) =:= "rt_i64_to_val")))) of
        true -> al_car(Ci);
        false -> case ((is_list(Ci) andalso Ci =/= []) andalso
            al_pairp(al_cdr(Ci)) andalso
            al_null(al_cdr(al_cdr(Ci)))) of
            true -> C0 = al_car(Ci),
            Call = al_nth(1, Ci),
            Ds = xa_air_inst_dsts(C0),
            Cn = case ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> nil
            end,
            Op0 = xa_be_leaf_rw_op(C0),
            A0 = case (xa_list_len(xa_air_inst_args(C0)) =:= 1) of
                true -> xa_be_leaf_rw_arg(C0, 0);
                false -> nil
            end,
            C0Ok = case case (Op0 =:= "h.const") of
                true ->
                    case (is_list(A0) andalso A0 =/= []) of
                        true ->
                            case (al_car(A0) =:= 'imm-i') of
                                true ->
                                    case is_number(al_nth(1, A0)) of true -> xa_be_leaf_iv_fix_p(al_nth(1, A0)); false -> nil end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((Op0 =:= "l.fix.word") andalso (is_list(A0) andalso A0 =/= []) andalso (al_car(A0) =:= var))
            end,
            case (al_truthy(Cn) andalso
                al_truthy(C0Ok) andalso
                (xa_list_len(xa_air_inst_args(Call)) =:= 3) andalso
                al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Call, 2), Cn)) andalso
                (xa_be_leaf_rw_nuses(Ref, Cn) =:= 1)) of
                true -> Call;
                false -> nil
            end;
            false -> case ((is_list(Ci) andalso Ci =/= []) andalso
                al_pairp(al_cdr(Ci)) andalso
                al_pairp(al_cdr(al_cdr(Ci))) andalso
                al_null(al_cdr(al_cdr(al_cdr(Ci))))) of
                true -> C0_1 = al_car(Ci),
                C1 = al_nth(1, Ci),
                Call_1 = al_nth(2, Ci),
                Op0_1 = xa_be_leaf_rw_op(C0_1),
                N0 = xa_be_leaf_rw_d0(C0_1),
                N1 = xa_be_leaf_rw_d0(C1),
                A00 = xa_be_leaf_rw_arg(C0_1, 0),
                A01 = xa_be_leaf_rw_arg(C0_1, 1),
                case (al_truthy(N0) andalso
                    al_truthy(N1) andalso
                    ((Op0_1 =:= "l.add") orelse (Op0_1 =:= "l.sub")) andalso
                    (xa_list_len(xa_air_inst_args(C0_1)) =:= 2) andalso
                    (is_list(A00) andalso A00 =/= []) andalso
                    (al_car(A00) =:= var) andalso
                    (is_list(A01) andalso A01 =/= []) andalso
                    (al_car(A01) =:= 'imm-i') andalso
                    is_number(al_nth(1, A01)) andalso
                    (not is_float(al_nth(1, A01))) andalso
                    (xa_be_leaf_rw_nuses(Ref, N0) =:= 1) andalso
                    (xa_be_leaf_rw_op(C1) =:= "l.fix.word") andalso
                    (xa_list_len(xa_air_inst_args(C1)) =:= 1) andalso
                    al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(C1, 0), N0)) andalso
                    (xa_be_leaf_rw_nuses(Ref, N1) =:= 1) andalso
                    (xa_list_len(xa_air_inst_args(Call_1)) =:= 3) andalso
                    al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Call_1, 2), N1))) of
                    true -> Call_1;
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Match the R3 transaction at join block jn: `(L O C sym w ld lb fits-names pv offv)` or nil.
xa_be_leaf_rw_r3_match(Ref, Jn) ->
    Jb = xa_be_leaf_rw_blk(Ref, Jn),
    Rs = case al_truthy(Jb) of
        true -> xa_be_leaf_rw_refs_to(Ref, Jn);
        false -> nil
    end,
    Two = case al_truthy(Jb) of
        true ->
            ((xa_list_len(xa_be_leaf_rb_params(Jb)) =:= 1) andalso (xa_list_len(Rs) =:= 2));
        false -> nil
    end,
    C1 = case al_truthy(Two) of
        true -> xa_be_leaf_rw_blk(Ref, al_nth(0, al_car(Rs)));
        false -> nil
    end,
    ColdFirst = case al_truthy(C1) of true -> xa_be_leaf_rw_cold_p(C1); false -> nil end,
    Cn = case al_truthy(Two) of
        true ->
            al_nth(0, case al_truthy(ColdFirst) of
    true -> al_car(Rs);
    false -> al_nth(1, Rs)
end);
        false -> nil
    end,
    On = case al_truthy(Two) of
        true ->
            al_nth(0, case al_truthy(ColdFirst) of
    true -> al_nth(1, Rs);
    false -> al_car(Rs)
end);
        false -> nil
    end,
    Cb = case al_truthy(Cn) of
        true -> xa_be_leaf_rw_blk(Ref, Cn);
        false -> nil
    end,
    Call = xa_be_leaf_rw_r3_cold_call(Ref, Cb),
    Sym = case al_truthy(Call) of
        true -> xa_be_leaf_rw_rt_sym(Call);
        false -> ""
    end,
    Crs = case al_truthy(Cn) of
        true -> xa_be_leaf_rw_refs_to(Ref, Cn);
        false -> nil
    end,
    Ln = case ((is_list(Crs) andalso Crs =/= []) andalso
        al_null(al_cdr(Crs)) andalso
        (al_nth(1, al_car(Crs)) =:= 2)) of
        true -> al_nth(0, al_car(Crs));
        false -> nil
    end,
    case (al_truthy(Ln) andalso
        al_truthy(Call) andalso
        ((Sym =:= "rt_ffi_read_i64") orelse
            (Sym =:= "rt_ffi_read_u64_be") orelse
            (Sym =:= "rt_i64_to_val")) andalso
        al_truthy(xa_be_leaf_rw_single_entry_p(Ref, On, Ln, 1)) andalso
        al_truthy(xa_be_leaf_rw_single_entry_p(Ref, Cn, Ln, 2)) andalso
        (xa_be_leaf_rw_jump_tgt(xa_be_leaf_rb_term(Cb), xa_be_leaf_rw_d0(Call)) =:= Jn)) of
        true -> xa_be_leaf_rw_r3_match_load(Ref, Jn, Ln, On, Cn, Sym, Call);
        false -> nil
    end.

%% Match the load block ln, the exact pure `ffok_` arm on, the fits test and the load/address/endian flow.
xa_be_leaf_rw_r3_match_load(Ref, Jn, Ln, On, Cn, Sym, Call) ->
    BoxP = (Sym =:= "rt_i64_to_val"),
    SignedP = case BoxP of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (Sym =:= "rt_ffi_read_i64")
    end,
    Lb = xa_be_leaf_rw_blk(Ref, Ln),
    Lta = xa_air_term_args(xa_be_leaf_rb_term(Lb)),
    Fits = case (xa_be_leaf_rw_top(Lb) =:= "br") of
        true -> xa_be_leaf_rw_vname(al_car(Lta));
        false -> nil
    end,
    Fi = case al_truthy(Fits) of
        true -> xa_be_leaf_rw_dinst(Ref, Fits);
        false -> nil
    end,
    Ob = xa_be_leaf_rw_blk(Ref, On),
    Oi = xa_be_leaf_rb_insts(Ob),
    X = xa_be_leaf_rw_ffok_x(Ref, Oi, SignedP),
    W = case (Fi =:= nil orelse Fi =:= []) of
        true -> nil;
        false -> case al_truthy(SignedP) of
            true -> xa_be_leaf_rw_fits_i64_w(Ref, Fi, al_car(Oi));
            false -> case ((xa_be_leaf_rw_op(Fi) =:= "l.ult") andalso
                al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Fi, 1), 1152921504606846976))) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Fi, 0));
                false -> nil
            end
        end
    end,
    Ld = case (W =:= nil orelse W =:= []) of
        true -> nil;
        false -> case al_truthy(SignedP) of
            true -> W;
            false -> Bs = xa_be_leaf_rw_dop(Ref, W, "l.bswap"),
            case al_truthy(Bs) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Bs, 0));
                false -> nil
            end
        end
    end,
    BoxOk = case (not al_truthy(BoxP)) of
        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
        _ ->
            case al_truthy(W) of
                true ->
                    xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Call, 1), W);
                false -> nil
            end
    end,
    U64ArmOk = case SignedP of
        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
        _ ->
            case al_truthy(X) of
                true ->
                    xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(al_car(Oi), 0), W);
                false -> nil
            end
    end,
    case (al_truthy(X) andalso
        al_truthy(W) andalso
        al_truthy(Ld) andalso
        al_truthy(BoxOk) andalso
        al_truthy(U64ArmOk) andalso
        al_truthy(xa_be_leaf_rw_jump_tgt(xa_be_leaf_rb_term(Ob), X)) andalso
        (xa_be_leaf_rw_jump_tgt(xa_be_leaf_rb_term(Ob), X) =:= Jn) andalso
        al_null(al_nth(2, al_nth(1, Lta))) andalso
        al_null(al_nth(2, al_nth(2, Lta)))) of
        true ->
            [
                Ln,
                On,
                Cn,
                case al_truthy(BoxP) of
                    true -> "rt_ffi_read_i64";
                    false -> Sym
                end,
                W,
                Ld,
                Fits,
                case al_truthy(BoxP) of
                    true -> 'raw-box';
                    false -> xa_be_leaf_rw_arg(Call, 1)
                end,
                case al_truthy(BoxP) of
                    true -> nil;
                    false -> xa_be_leaf_rw_arg(Call, 2)
                end
            ];
        false -> nil
    end.

%% The `ffok_` arm body is EXACTLY `(= x (l.fix.word h))` (i64) or `(= h' (l.shl w 3)) (= x (l.fix.word h'))` (u64-be);
%% returns x or nil (the `tag0` attribute is never trusted).
xa_be_leaf_rw_ffok_x(Ref, Oi, SignedP) ->
    case (al_truthy(SignedP) andalso
        (is_list(Oi) andalso Oi =/= []) andalso
        al_null(al_cdr(Oi)) andalso
        (xa_be_leaf_rw_op(al_car(Oi)) =:= "l.fix.word")) of
        true -> xa_be_leaf_rw_d0(al_car(Oi));
        false -> case ((not al_truthy(SignedP)) andalso
            (is_list(Oi) andalso Oi =/= []) andalso
            al_pairp(al_cdr(Oi)) andalso
            al_null(al_cdr(al_cdr(Oi))) andalso
            (xa_be_leaf_rw_op(al_car(Oi)) =:= "l.shl") andalso
            al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(al_car(Oi), 1), 3)) andalso
            (xa_be_leaf_rw_op(al_nth(1, Oi)) =:= "l.fix.word") andalso
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(al_nth(1, Oi), 0), xa_be_leaf_rw_d0(al_car(Oi))))) of
            true -> xa_be_leaf_rw_d0(al_nth(1, Oi));
            false -> nil
        end
    end.

%% `rt_ffi_read_i64` fits test `(l.eq (l.sar h 3) w)` with `h = (l.shl w 3)` that the `ffok_` fix.word boxes; returns w.
xa_be_leaf_rw_fits_i64_w(Ref, Fi, Fx) ->
    S = case (xa_be_leaf_rw_op(Fi) =:= "l.eq") of
        true -> xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Fi, 0)), "l.sar");
        false -> nil
    end,
    H = case (al_truthy(S) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(S, 1), 3))) of
        true -> xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(S, 0)), "l.shl");
        false -> nil
    end,
    W = case (al_truthy(H) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(H, 1), 3))) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(H, 0));
        false -> nil
    end,
    case (al_truthy(W) andalso
        al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Fi, 1), W)) andalso
        al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Fx, 0), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(S, 0))))) of
        true -> W;
        false -> nil
    end.

%% Address flow of load ld: `(base-word offset-word-or-nil disp-n)` for `(l.load i64 ptr d)` / `(l.loadx i64 ptr off 1 d)`
%% with `ptr = (l.i64.to.ptr (l.shr wp 3))` carrying `("cap" "ffi")`, or nil.
xa_be_leaf_rw_load_addr(Ref, Ld) ->
    Li = xa_be_leaf_rw_dinst(Ref, Ld),
    Op = case al_truthy(Li) of
        true -> xa_be_leaf_rw_op(Li);
        false -> ""
    end,
    Pi = case (al_truthy(Li) andalso
        al_truthy(xa_be_leaf_op_ty_p(xa_be_leaf_rw_arg(Li, 0), "i64")) andalso
        (xa_be_leaf_rw_dty(Li) =:= "i64")) of
        true -> xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Li, 1)), "l.i64.to.ptr");
        false -> nil
    end,
    Cap = case al_truthy(Pi) of
        true -> xa_air_v_get_attr(xa_air_inst_attrs(Pi), "cap");
        false -> nil
    end,
    Bi = case (al_truthy(Pi) andalso al_truthy(Cap) andalso (al_str(al_cdr(Cap)) =:= "ffi")) of
        true -> xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Pi, 0)), "l.shr");
        false -> nil
    end,
    Wp = case (al_truthy(Bi) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Bi, 1), 3))) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Bi, 0));
        false -> nil
    end,
    case (Wp =:= nil orelse Wp =:= []) of
        true -> nil;
        false -> case ((Op =:= "l.load") andalso
            (xa_list_len(xa_air_inst_args(Li)) =:= 3) andalso
            al_pairp(xa_be_leaf_rw_arg(Li, 2)) andalso
            (al_car(xa_be_leaf_rw_arg(Li, 2)) =:= 'imm-i')) of
            true -> [Wp, nil, al_nth(1, xa_be_leaf_rw_arg(Li, 2))];
            false -> case ((Op =:= "l.loadx") andalso
                (xa_list_len(xa_air_inst_args(Li)) =:= 5) andalso
                al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Li, 3), 1)) andalso
                al_pairp(xa_be_leaf_rw_arg(Li, 4)) andalso
                (al_car(xa_be_leaf_rw_arg(Li, 4)) =:= 'imm-i') andalso
                is_number(al_nth(1, xa_be_leaf_rw_arg(Li, 4))) andalso
                (not is_float(al_nth(1, xa_be_leaf_rw_arg(Li, 4))))) of
                true -> Oi = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Li, 2)), "l.sar"),
                Ow = case (al_truthy(Oi) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Oi, 1), 3))) of
                    true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Oi, 0));
                    false -> nil
                end,
                case al_truthy(Ow) of
                    true -> [Wp, Ow, al_nth(1, xa_be_leaf_rw_arg(Li, 4))];
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Proven-Z congruence key for R3/R3w address matching: unwraps `(l.fix.word w)` strictly when `Z(w)` holds at `lbn`.
xa_be_leaf_rw_zkey(Cfg, An, Lbn, Nm) ->
    xa_be_leaf_rw_zkey_f(Cfg, An, Lbn, Nm, 16).

xa_be_leaf_rw_zkey_f(Cfg, An, Lbn, Nm, Fuel) ->
    K = xa_be_leaf_iv_ckey(Cfg, Nm),
    Ins = case (Fuel > 0) of
        true -> xa_be_leaf_iv_def(Cfg, K);
        false -> nil
    end,
    W = case (al_truthy(Ins) andalso (al_str(xa_air_inst_op(Ins)) =:= "l.fix.word")) of
        true -> xa_be_leaf_iv_a0var(Ins);
        false -> nil
    end,
    case (al_truthy(W) andalso al_truthy(xa_be_leaf_iv_z(xa_be_leaf_rw_av(An, Lbn, [var, W])))) of
        true -> xa_be_leaf_rw_zkey_f(Cfg, An, Lbn, W, al_wrap((Fuel - 1)));
        false -> K
    end.

%% Match `ovn` (after unwrapping `l.fix.word` / congruence) against `(wo + 8*disp)` when `l.loadx` carries non-zero `disp`.
%% `l.fix.word` may live in the cold block (`cb`, not dominating `lbn`), so unwrap it directly on `ovn`; `Z(wo)` is
%% then verified at `lbn` by `xa-be-leaf-rw-addr-safe-p` (implying `Z(wo + 8*disp)` since `8*disp` has low 3 bits zero).
xa_be_leaf_rw_r3_off_disp_ok_p(Ref, Cfg, An, Lbn, Wo, Disp, Ovn) ->
    Fi = xa_be_leaf_rw_dop(Ref, Ovn, "l.fix.word"),
    Ok = case al_truthy(Fi) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Fi, 0));
        false -> xa_be_leaf_rw_zkey(Cfg, An, Lbn, Ovn)
    end,
    Ai = case al_truthy(Ok) of
        true -> xa_be_leaf_rw_dinst(Ref, Ok);
        false -> nil
    end,
    Aop = case al_truthy(Ai) of
        true -> xa_be_leaf_rw_op(Ai);
        false -> ""
    end,
    A0 = case (al_truthy(Ai) andalso ((Aop =:= "l.add") orelse (Aop =:= "l.sub"))) of
        true -> xa_be_leaf_rw_arg(Ai, 0);
        false -> nil
    end,
    A1 = case al_truthy(A0) of
        true -> xa_be_leaf_rw_arg(Ai, 1);
        false -> nil
    end,
    Delta = case ((is_list(A1) andalso A1 =/= []) andalso
        (al_car(A1) =:= 'imm-i') andalso
        is_number(al_nth(1, A1)) andalso
        (not is_float(al_nth(1, A1)))) of
        true ->
            case (Aop =:= "l.add") of
                true -> al_nth(1, A1);
                false -> (0 - al_nth(1, A1))
            end;
        false -> nil
    end,
    case al_truthy(Delta) of
        true ->
            ((is_list(A0) andalso A0 =/= []) andalso
                (al_car(A0) =:= var) andalso
                (Delta == (8 * Disp)) andalso
                (xa_be_leaf_rw_zkey(Cfg, An, Lbn, al_nth(1, A0)) =:= xa_be_leaf_rw_zkey(Cfg, An, Lbn, Wo)));
        false -> nil
    end.

%% Nontrapping address proof (N1)-(N3) at block lbn for address tuple `(wp wo disp)` against cold call `(pv ov)`:
%% tag-0 base and offset words, base `lo >= 8`, and exact sum in `[8, 2^63 - 8]` or a dominating positive `l.add`.
xa_be_leaf_rw_addr_safe_p(Ref, An, Lbn, Ad, Pv, Ov) ->
    Cfg = maps:get("cfg", An, nil),
    Pvn = xa_be_leaf_rw_vname(Pv),
    Ovn = xa_be_leaf_rw_vname(Ov),
    Oc = case al_truthy(Ovn) of
        true -> xa_be_leaf_rw_dop(Ref, Ovn, "h.const");
        false -> nil
    end,
    Cn = case (al_truthy(Oc) andalso
        al_pairp(xa_be_leaf_rw_arg(Oc, 0)) andalso
        (al_car(xa_be_leaf_rw_arg(Oc, 0)) =:= 'imm-i')) of
        true -> al_nth(1, xa_be_leaf_rw_arg(Oc, 0));
        false -> nil
    end,
    Disp = case al_truthy(Ad) of
        true -> al_nth(2, Ad);
        false -> nil
    end,
    AddrOk = case al_truthy(Ad) of
        true ->
            case al_truthy(Pvn) of
                true ->
                    case al_truthy(Ovn) of
                        true ->
                            case (xa_be_leaf_rw_zkey(Cfg, An, Lbn, al_nth(0, Ad)) =:= xa_be_leaf_rw_zkey(Cfg, An, Lbn, Pvn)) of
                                true ->
                                    case al_null(al_nth(1, Ad)) of
                                        true -> case al_truthy(Cn) of
                                            true ->
                                                case al_truthy(xa_be_leaf_iv_fix_p(Cn)) of true -> (Cn == Disp); false -> nil end;
                                            false -> nil
                                        end;
                                        false -> case ((Disp =:= nil orelse Disp =:= []) orelse (Disp == 0)) of
                                            true -> (xa_be_leaf_rw_zkey(Cfg, An, Lbn, al_nth(1, Ad)) =:= xa_be_leaf_rw_zkey(Cfg, An, Lbn, Ovn));
                                            false -> xa_be_leaf_rw_r3_off_disp_ok_p(Ref, Cfg, An, Lbn, al_nth(1, Ad), Disp, Ovn)
                                        end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Awp = case al_truthy(AddrOk) of
        true -> xa_be_leaf_rw_av(An, Lbn, [var, al_nth(0, Ad)]);
        false -> nil
    end,
    Awo = case (not al_truthy(AddrOk)) of
        true -> nil;
        false -> case al_null(al_nth(1, Ad)) of
            true -> xa_be_leaf_iv_const((8 * Cn));
            false -> xa_be_leaf_rw_av(An, Lbn, [var, al_nth(1, Ad)])
        end
    end,
    D8 = case (al_truthy(AddrOk) andalso al_truthy(al_nth(1, Ad)) andalso is_number(Disp)) of
        true -> (8 * Disp);
        false -> 0
    end,
    case al_truthy(AddrOk) of
        true ->
            case al_truthy(xa_be_leaf_iv_z(Awp)) of
                true ->
                    case al_truthy(xa_be_leaf_iv_z(Awo)) of
                        true ->
                            case (xa_be_leaf_iv_lo(Awp) >= 8) of
                                true ->
                                    case ((((xa_be_leaf_iv_lo(Awp) + xa_be_leaf_iv_lo(Awo)) + D8) >= 8) andalso
                                        (((xa_be_leaf_iv_hi(Awp) + xa_be_leaf_iv_hi(Awo)) + D8) =< (xa_be_leaf_iv_p63() - 8))) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            case (D8 == 0) of
                                                true ->
                                                    xa_be_leaf_rw_sum_guard_p(
                                                        Ref,
                                                        An,
                                                        Lbn,
                                                        al_nth(0, Ad),
                                                        al_nth(1, Ad),
                                                        case al_null(al_nth(1, Ad)) of
                                                            true -> (8 * Cn);
                                                            false -> nil
                                                        end
                                                    );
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
    end.

%% Nontrapping-read proof (N1)-(N3) at the load block (N0 is Invariant I1). When the cold arm is a pure
%% `rt_i64_to_val(w)` boxing of the already-loaded word (`'raw-box`), no memory re-read occurs and verifying the
%% FFI load provenance is sufficient.
xa_be_leaf_rw_r3_safe_p(Ref, An, M) ->
    Ld = al_nth(5, M),
    Ad = xa_be_leaf_rw_load_addr(Ref, Ld),
    case (al_nth(7, M) =:= 'raw-box') of
        true -> (not (Ad =:= nil orelse Ad =:= []));
        false ->
            Lbn = al_car(xa_be_leaf_rw_def(Ref, Ld)),
            xa_be_leaf_rw_addr_safe_p(Ref, An, Lbn, Ad, al_nth(7, M), al_nth(8, M))
    end.

%% True when some `(= s (l.add a b))` with a congruent to the base word and b congruent to the offset word (or the
%% immediate 8n), defined in a block that DOMINATES the load block, has `S(s) lo > 0` at the load block (a surviving
%% dominating `(l.gt sum 0)` true edge). A sum computed in a sibling block carries that block's path refinement (for
%% example `off > 0`), which never holds at a load the sibling does not dominate (Neon R1 CRITICAL-4).
xa_be_leaf_rw_sum_guard_p(Ref, An, Lbn, Wp, Wo, K) ->
    xa_be_leaf_rw_sum_guard_ns(Ref, An, Lbn, Wp, Wo, K, maps:get("order", Ref, nil)).

xa_be_leaf_rw_sum_guard_ns(Ref, An, Lbn, Wp, Wo, K, Ns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> nil;
        false -> case (al_truthy(begin
                Bidx = xa_be_leaf_iv_bidx(An, al_car(Ns)),
                Lidx = xa_be_leaf_iv_bidx(An, Lbn),
                case al_truthy(Bidx) of
                    true ->
                        case al_truthy(Lidx) of
                            true ->
                                xa_be_leaf_iv_dom_p(maps:get("idom", An, nil), Bidx, Lidx);
                            false -> nil
                        end;
                    false -> nil
                end
            end) andalso
            al_truthy(xa_be_leaf_rw_sum_guard_is(
                Ref,
                An,
                Lbn,
                Wp,
                Wo,
                K,
                xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(Ref, al_car(Ns)))
            ))) of
            true -> true;
            false -> xa_be_leaf_rw_sum_guard_ns(Ref, An, Lbn, Wp, Wo, K, al_cdr(Ns))
        end
    end.

xa_be_leaf_rw_sum_guard_is(Ref, An, Lbn, Wp, Wo, K, Is) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            I = al_car(Is),
            Cfg = maps:get("cfg", An, nil),
            A = xa_be_leaf_rw_arg(I, 0),
            B = xa_be_leaf_rw_arg(I, 1),
            case (xa_be_leaf_rw_op(I) =:= "l.add") of
                true ->
                    case al_truthy(xa_be_leaf_rw_vname(A)) of
                        true ->
                            case (xa_be_leaf_rw_zkey(Cfg, An, Lbn, xa_be_leaf_rw_vname(A)) =:= xa_be_leaf_rw_zkey(Cfg, An, Lbn, Wp)) of
                                true ->
                                    case al_truthy(case (Wo =:= nil orelse Wo =:= []) of
                                        true -> xa_be_leaf_rw_imm_p(B, K);
                                        false ->
                                            case al_truthy(xa_be_leaf_rw_vname(B)) of
                                                true ->
                                                    (xa_be_leaf_rw_zkey(Cfg, An, Lbn, xa_be_leaf_rw_vname(B)) =:= xa_be_leaf_rw_zkey(Cfg, An, Lbn, Wo));
                                                false -> nil
                                            end
                                    end) of
                                        true ->
                                            (xa_be_leaf_iv_lo(xa_be_leaf_rw_av(An, Lbn, [var, xa_be_leaf_rw_d0(I)])) > 0);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end) of
            true -> true;
            false -> xa_be_leaf_rw_sum_guard_is(Ref, An, Lbn, Wp, Wo, K, al_cdr(Is))
        end
    end.

%% Collect EVERY `int` type guard on word w across ref's blocks (unlike `int-guard` which stops at the first).
xa_be_leaf_rw_int_guards_all(Ref, W) ->
    xa_be_leaf_rw_iga_ns(Ref, maps:get("order", Ref, nil), W, nil).

xa_be_leaf_rw_iga_ns(Ref, Ns, W, Acc) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            M = xa_be_leaf_rw_int_guard_at(Ref, al_car(Ns), W),
            xa_be_leaf_rw_iga_ns(
                Ref,
                al_cdr(Ns),
                W,
                case al_truthy(M) of
                    true -> al_cons(M, Acc);
                    false -> Acc
                end
            )
    end.

%% Exact constant operand key for R3-eq false-arm equivalence: `('imm . k)` for `(imm-i k)` or `(h.const (imm-i k))`,
%% `'nil` for `(h.const (imm-nil))`, else nil.
xa_be_leaf_rw_r3eq_const(Ref, O) ->
    case ((is_list(O) andalso O =/= []) andalso (al_car(O) =:= 'imm-i') andalso is_number(al_nth(1, O))) of
        true -> al_cons(imm, al_nth(1, O));
        false -> case al_truthy(xa_be_leaf_rw_vname(O)) of
            true -> Hi = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(O), "h.const"),
            A0 = case al_truthy(Hi) of
                true -> xa_be_leaf_rw_arg(Hi, 0);
                false -> nil
            end,
            case ((is_list(A0) andalso A0 =/= []) andalso
                (al_car(A0) =:= 'imm-i') andalso
                is_number(al_nth(1, A0)) andalso
                al_truthy(xa_be_leaf_iv_fix_p(al_nth(1, A0)))) of
                true -> al_cons(imm, al_nth(1, A0));
                false -> case ((is_list(A0) andalso A0 =/= []) andalso (al_car(A0) =:= 'imm-nil')) of
                    true -> nil;
                    false -> nil
                end
            end;
            false -> nil
        end
    end.

%% Match the `rt_b_num_eq` cold arm `cb` of an R3-eq diamond on carrier `r`: returns `(k ne-nm)` or nil.
xa_be_leaf_rw_r3eq_cold(Ref, Cb, R, SignedP) ->
    Hit = xa_be_leaf_rw_r3eq_cold_scan(Ref, xa_be_leaf_rb_insts(Cb), R, nil, nil, nil),
    case ((Hit =:= nil orelse Hit =:= []) orelse (Hit =:= fail)) of
        true -> nil;
        false ->
            K = al_nth(0, Hit),
            Ne = al_nth(1, Hit),
            case (is_number(K) andalso
                al_truthy(xa_be_leaf_iv_fix_p(K)) andalso
                (al_truthy(SignedP) orelse (K >= 0)) andalso
                al_truthy(Ne)) of
                true -> [K, Ne];
                false -> nil
            end
    end.

xa_be_leaf_rw_r3eq_cold_scan(Ref, Is, R, Call, Rb, Ne) ->
    case (Is =:= nil orelse Is =:= []) of
        true ->
            case (al_truthy(Call) andalso al_truthy(Rb) andalso al_truthy(Ne)) of
                true -> [al_car(Call), Ne];
                false -> nil
            end;
        false ->
            I = al_car(Is),
            Op = xa_be_leaf_rw_op(I),
            Rs = xa_be_leaf_rw_rt_sym(I),
            case ((Call =:= nil orelse Call =:= []) andalso
                (Rs =:= "rt_b_num_eq") andalso
                (xa_list_len(xa_air_inst_args(I)) =:= 3)) of
                true -> A1 = xa_be_leaf_rw_arg(I, 1),
                A2 = xa_be_leaf_rw_arg(I, 2),
                Ko = case al_truthy(xa_be_leaf_rw_var_p(A1, R)) of
                    true -> A2;
                    false -> case al_truthy(xa_be_leaf_rw_var_p(A2, R)) of
                        true -> A1;
                        false -> nil
                    end
                end,
                Kc = case al_truthy(Ko) of
                    true -> xa_be_leaf_rw_r3eq_const(Ref, Ko);
                    false -> nil
                end,
                case ((is_list(Kc) andalso Kc =/= []) andalso (al_car(Kc) =:= imm)) of
                    true -> xa_be_leaf_rw_r3eq_cold_scan(Ref, al_cdr(Is), R, al_cons(al_cdr(Kc), xa_be_leaf_rw_d0(I)), Rb, Ne);
                    false -> fail
                end;
                false -> case (not al_truthy(xa_be_leaf_rw_pure_p(I))) of
                    true -> fail;
                    false -> case (al_truthy(Call) andalso
                        (Rb =:= nil orelse Rb =:= []) andalso
                        (Op =:= "l.val.bits") andalso
                        al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I, 0), al_cdr(Call)))) of
                        true -> xa_be_leaf_rw_r3eq_cold_scan(Ref, al_cdr(Is), R, Call, xa_be_leaf_rw_d0(I), Ne);
                        false -> case (al_truthy(Rb) andalso
                            (Ne =:= nil orelse Ne =:= []) andalso
                            (Op =:= "l.ne") andalso
                            ((al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I, 0), Rb)) andalso
                                    al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(I, 1), 7))) orelse
                                (al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I, 1), Rb)) andalso
                                    al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(I, 0), 7))))) of
                            true -> xa_be_leaf_rw_r3eq_cold_scan(Ref, al_cdr(Is), R, Call, Rb, xa_be_leaf_rw_d0(I));
                            false -> xa_be_leaf_rw_r3eq_cold_scan(Ref, al_cdr(Is), R, Call, Rb, Ne)
                        end
                    end
                end
            end
    end.

%% Match `cmp = (l.eq w (imm-i 8*k))` (either order) in fast arm `fb` with NO other reads of `w` or `r`: returns `cmp-ins` or nil.
xa_be_leaf_rw_r3eq_fast_cmp(Ref, Fb, R, W, K) ->
    Hit = xa_be_leaf_rw_r3eq_fc_scan(xa_be_leaf_rb_insts(Fb), R, W, (8 * K), nil),
    case (al_truthy(Hit) andalso
        (not (Hit =:= fail)) andalso
        (xa_be_leaf_rw_count_ops(xa_air_term_args(xa_be_leaf_rb_term(Fb)), R, 0) =:= 0) andalso
        (xa_be_leaf_rw_count_ops(xa_air_term_args(xa_be_leaf_rb_term(Fb)), W, 0) =:= 0)) of
        true -> Hit;
        false -> nil
    end.

xa_be_leaf_rw_r3eq_fc_scan(Is, R, W, K8, Found) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> Found;
        false ->
            I = al_car(Is),
            Op = xa_be_leaf_rw_op(I),
            As = xa_air_inst_args(I),
            case (not al_truthy(xa_be_leaf_rw_pure_p(I))) of
                true -> fail;
                false -> case ((Found =:= nil orelse Found =:= []) andalso
                    (Op =:= "l.eq") andalso
                    (xa_list_len(As) =:= 2) andalso
                    ((al_truthy(xa_be_leaf_rw_var_p(al_car(As), W)) andalso
                            al_truthy(xa_be_leaf_rw_imm_p(al_nth(1, As), K8))) orelse
                        (al_truthy(xa_be_leaf_rw_var_p(al_nth(1, As), W)) andalso
                            al_truthy(xa_be_leaf_rw_imm_p(al_car(As), K8))))) of
                    true -> xa_be_leaf_rw_r3eq_fc_scan(al_cdr(Is), R, W, K8, I);
                    false -> case ((xa_be_leaf_rw_count_ops(As, R, 0) > 0) orelse (xa_be_leaf_rw_count_ops(As, W, 0) > 0)) of
                        true -> fail;
                        false -> xa_be_leaf_rw_r3eq_fc_scan(al_cdr(Is), R, W, K8, Found)
                    end
                end
            end
    end.

%% Unwrap optional `(l.fix.word (l.shl sel 3))` around a `l.select` return value for R3-eq `"ret"` arm matching.
xa_be_leaf_rw_r3eq_ret_sel(Ref, O) ->
    Vn = xa_be_leaf_rw_vname(O),
    I0 = case al_truthy(Vn) of
        true -> xa_be_leaf_rw_dinst(Ref, Vn);
        false -> nil
    end,
    case (I0 =:= nil orelse I0 =:= []) of
        true -> nil;
        false -> case (xa_be_leaf_rw_op(I0) =:= "l.select") of
            true -> I0;
            false -> case (xa_be_leaf_rw_op(I0) =:= "l.fix.word") of
                true -> S1 = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(I0, 0)), "l.shl"),
                V2 = case (al_truthy(S1) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(S1, 1), 3))) of
                    true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(S1, 0));
                    false -> nil
                end,
                case al_truthy(V2) of
                    true -> xa_be_leaf_rw_dop(Ref, V2, "l.select");
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Verify false-case equivalence between fast arm `fb` (condition `fc`) and cold arm `cb` (condition `cc`).
xa_be_leaf_rw_r3eq_false_eq_p(Ref, Fb, Fc, Cb, Cc) ->
    Ft = xa_be_leaf_rw_top(Fb),
    Ct = xa_be_leaf_rw_top(Cb),
    Fta = xa_air_term_args(xa_be_leaf_rb_term(Fb)),
    Cta = xa_air_term_args(xa_be_leaf_rb_term(Cb)),
    case ((Ft =:= "br") andalso
        (Ct =:= "br") andalso
        al_truthy(xa_be_leaf_rw_var_p(al_car(Fta), Fc)) andalso
        al_truthy(xa_be_leaf_rw_var_p(al_car(Cta), Cc)) andalso
        (al_nth(2, Fta) =:= al_nth(2, Cta))) of
        true -> true;
        false -> case ((Ft =:= "jump") andalso
            (Ct =:= "jump") andalso
            (is_list(Fta) andalso Fta =/= []) andalso
            (is_list(Cta) andalso Cta =/= []) andalso
            (al_nth(1, al_car(Fta)) =:= al_nth(1, al_car(Cta))) andalso
            (xa_list_len(al_nth(2, al_car(Fta))) =:= 1) andalso
            (xa_list_len(al_nth(2, al_car(Cta))) =:= 1)) of
            true -> Sf = xa_be_leaf_rw_r3eq_ret_sel(Ref, al_car(al_nth(2, al_car(Fta)))),
            Sc = xa_be_leaf_rw_r3eq_ret_sel(Ref, al_car(al_nth(2, al_car(Cta)))),
            Fv = case (al_truthy(Sf) andalso al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Sf, 0), Fc))) of
                true -> xa_be_leaf_rw_r3eq_const(Ref, xa_be_leaf_rw_arg(Sf, 2));
                false -> nil
            end,
            Cv = case (al_truthy(Sc) andalso al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Sc, 0), Cc))) of
                true -> xa_be_leaf_rw_r3eq_const(Ref, xa_be_leaf_rw_arg(Sc, 2));
                false -> nil
            end,
            ((not (Fv =:= nil orelse Fv =:= [])) andalso (Fv =:= Cv));
            false -> case ((Ft =:= "ret") andalso
                (Ct =:= "ret") andalso
                (is_list(Fta) andalso Fta =/= []) andalso
                (is_list(Cta) andalso Cta =/= []) andalso
                al_null(al_cdr(Fta)) andalso
                al_null(al_cdr(Cta))) of
                true -> Sf_1 = xa_be_leaf_rw_r3eq_ret_sel(Ref, al_car(Fta)),
                Sc_1 = xa_be_leaf_rw_r3eq_ret_sel(Ref, al_car(Cta)),
                Fv_1 = case (al_truthy(Sf_1) andalso al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Sf_1, 0), Fc))) of
                    true -> xa_be_leaf_rw_r3eq_const(Ref, xa_be_leaf_rw_arg(Sf_1, 2));
                    false -> nil
                end,
                Cv_1 = case (al_truthy(Sc_1) andalso al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Sc_1, 0), Cc))) of
                    true -> xa_be_leaf_rw_r3eq_const(Ref, xa_be_leaf_rw_arg(Sc_1, 2));
                    false -> nil
                end,
                ((not (Fv_1 =:= nil orelse Fv_1 =:= [])) andalso (Fv_1 =:= Cv_1));
                false -> nil
            end
        end
    end.

%% Match a tag-guarded fixnum-constant equality diamond headed by `hn` on wide-read carrier `r` (word `w`):
%% returns `(hn fn cn n1 tr cmp-ins k tn c0 g1)` or nil.
xa_be_leaf_rw_r3eq_at(Ref, Hn, R, W, SignedP) ->
    H = xa_be_leaf_rw_blk(Ref, Hn),
    Ta = case (al_truthy(H) andalso (xa_be_leaf_rw_top(H) =:= "br")) of
        true -> xa_air_term_args(xa_be_leaf_rb_term(H));
        false -> nil
    end,
    C0 = case al_truthy(Ta) of
        true -> xa_be_leaf_rw_vname(al_car(Ta));
        false -> nil
    end,
    Ci = xa_be_leaf_rw_dop(Ref, C0, "l.eq"),
    Tn = case (al_truthy(Ci) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ci, 1), 0))) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ci, 0));
        false -> nil
    end,
    Ti = xa_be_leaf_rw_dop(Ref, Tn, "l.and"),
    Fn = case (al_truthy(Ti) andalso
        al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ti, 1), 7)) andalso
        al_truthy(xa_be_leaf_rw_word_eq_p(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ti, 0)), W))) of
        true -> al_nth(1, al_nth(1, Ta));
        false -> nil
    end,
    N1c = case al_truthy(Fn) of
        true -> al_nth(1, al_nth(2, Ta));
        false -> nil
    end,
    Fb = case al_truthy(Fn) of
        true -> xa_be_leaf_rw_blk(Ref, Fn);
        false -> nil
    end,
    Nb = case al_truthy(N1c) of
        true -> xa_be_leaf_rw_blk(Ref, N1c);
        false -> nil
    end,
    case (not (al_truthy(Fb) andalso
        al_truthy(Nb) andalso
        (not (Fn =:= N1c)) andalso
        al_null(al_nth(2, al_nth(1, Ta))) andalso
        al_null(al_nth(2, al_nth(2, Ta))) andalso
        al_truthy(xa_be_leaf_rw_single_entry_p(Ref, Fn, Hn, 1)) andalso
        al_truthy(xa_be_leaf_rw_single_entry_p(Ref, N1c, Hn, 2)))) of
        true -> nil;
        false ->
            DirectCold = xa_be_leaf_rw_cold_p(Nb),
            Nta = case ((not al_truthy(DirectCold)) andalso (xa_be_leaf_rw_top(Nb) =:= "br")) of
                true -> xa_air_term_args(xa_be_leaf_rb_term(Nb));
                false -> nil
            end,
            G1 = case al_truthy(Nta) of
                true -> xa_be_leaf_rw_vname(al_car(Nta));
                false -> nil
            end,
            G1i = xa_be_leaf_rw_dop(Ref, G1, "l.eq"),
            N1Ok = case (not al_truthy(DirectCold)) of
                true ->
                    case al_truthy(G1i) of
                        true ->
                            case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(G1i, 0), Tn)) of
                                true ->
                                    case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(G1i, 1), 6)) of
                                        true ->
                                            ((xa_be_leaf_rb_insts(Nb) =:= [G1i]) andalso
                                                (xa_be_leaf_rw_nuses(Ref, G1) =:= 1) andalso
                                                al_null(al_nth(2, al_nth(1, Nta))) andalso
                                                al_null(al_nth(2, al_nth(2, Nta))));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            Cn = case al_truthy(DirectCold) of
                true -> N1c;
                false -> case al_truthy(N1Ok) of
                    true -> al_nth(1, al_nth(1, Nta));
                    false -> nil
                end
            end,
            Tr = case al_truthy(N1Ok) of
                true -> al_nth(1, al_nth(2, Nta));
                false -> nil
            end,
            Cb = case al_truthy(Cn) of
                true -> xa_be_leaf_rw_blk(Ref, Cn);
                false -> nil
            end,
            Trb = case al_truthy(Tr) of
                true -> xa_be_leaf_rw_blk(Ref, Tr);
                false -> nil
            end,
            TrOk = case DirectCold of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_truthy(Trb) of
                        true ->
                            case al_truthy(xa_be_leaf_rw_cold_p(Trb)) of
                                true ->
                                    case al_null(xa_be_leaf_rb_insts(Trb)) of
                                        true ->
                                            case al_truthy(xa_be_leaf_rw_type_trap_p(xa_be_leaf_rb_term(Trb))) of
                                                true ->
                                                    case al_truthy(xa_be_leaf_rw_single_entry_p(Ref, Tr, N1c, 2)) of
                                                        true ->
                                                            xa_be_leaf_rw_single_entry_p(Ref, Cn, N1c, 1);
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
            end,
            Cm = case (al_truthy(Cb) andalso
                al_truthy(TrOk) andalso
                al_truthy(xa_be_leaf_rw_cold_p(Cb)) andalso
                al_truthy(xa_be_leaf_rw_local_defs_p(Ref, Cb))) of
                true -> xa_be_leaf_rw_r3eq_cold(Ref, Cb, R, SignedP);
                false -> nil
            end,
            Cmp = case al_truthy(Cm) of
                true -> xa_be_leaf_rw_r3eq_fast_cmp(Ref, Fb, R, W, al_nth(0, Cm));
                false -> nil
            end,
            case (al_truthy(Cmp) andalso
                al_truthy(xa_be_leaf_rw_r3eq_false_eq_p(Ref, Fb, xa_be_leaf_rw_d0(Cmp), Cb, al_nth(1, Cm)))) of
                true ->
                    [
                        Hn,
                        Fn,
                        Cn,
                        case al_truthy(DirectCold) of
                            true -> nil;
                            false -> N1c
                        end,
                        Tr,
                        Cmp,
                        al_nth(0, Cm),
                        Tn,
                        C0,
                        G1
                    ];
                false -> nil
            end
    end.

%% Collect all matched R3-eq diamonds on `(r, w)` across ref's blocks.
xa_be_leaf_rw_r3eq_all(Ref, R, W, SignedP) ->
    xa_be_leaf_rw_r3eq_all_ns(Ref, maps:get("order", Ref, nil), R, W, SignedP, nil).

xa_be_leaf_rw_r3eq_all_ns(Ref, Ns, R, W, SignedP, Acc) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            M = xa_be_leaf_rw_r3eq_at(Ref, al_car(Ns), R, W, SignedP),
            xa_be_leaf_rw_r3eq_all_ns(
                Ref,
                al_cdr(Ns),
                R,
                W,
                SignedP,
                case al_truthy(M) of
                    true -> al_cons(M, Acc);
                    false -> Acc
                end
            )
    end.

%% True when cold block `cbn` is the cold arm of a matched R3-eq diamond on `r`.
xa_be_leaf_rw_r3eq_cold_p(Ref, Cbn, R, SignedP) ->
    Prs = xa_be_leaf_rw_refs_to(Ref, Cbn),
    case (is_list(Prs) andalso Prs =/= []) of
        true ->
            case al_null(al_cdr(Prs)) of
                true ->
                    begin
                        P0 = al_nth(0, al_car(Prs)),
                        Prs2 = xa_be_leaf_rw_refs_to(Ref, P0),
                        case xa_be_leaf_rw_r3eq_at_anyw_p(Ref, P0, R, Cbn, SignedP) of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                case (is_list(Prs2) andalso Prs2 =/= []) of
                                    true ->
                                        case al_null(al_cdr(Prs2)) of
                                            true ->
                                                xa_be_leaf_rw_r3eq_at_anyw_p(Ref, al_nth(0, al_car(Prs2)), R, Cbn, SignedP);
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

xa_be_leaf_rw_r3eq_at_anyw_p(Ref, Hn, R, Cbn, SignedP) ->
    H = xa_be_leaf_rw_blk(Ref, Hn),
    Ta = case (al_truthy(H) andalso (xa_be_leaf_rw_top(H) =:= "br")) of
        true -> xa_air_term_args(xa_be_leaf_rb_term(H));
        false -> nil
    end,
    C0 = case al_truthy(Ta) of
        true -> xa_be_leaf_rw_vname(al_car(Ta));
        false -> nil
    end,
    Ci = xa_be_leaf_rw_dop(Ref, C0, "l.eq"),
    Tn = case (al_truthy(Ci) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ci, 1), 0))) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ci, 0));
        false -> nil
    end,
    Ti = xa_be_leaf_rw_dop(Ref, Tn, "l.and"),
    W = case (al_truthy(Ti) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ti, 1), 7))) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ti, 0));
        false -> nil
    end,
    M = case (al_truthy(W) andalso al_truthy(xa_be_leaf_rw_word_of_p(Ref, W, R))) of
        true -> xa_be_leaf_rw_r3eq_at(Ref, Hn, R, W, SignedP);
        false -> nil
    end,
    case al_truthy(M) of true -> (al_nth(2, M) =:= Cbn); false -> nil end.

%% Apply all matched R3-eq diamonds `(hn fn cn n1 tr cmp k tn c0 g1)` using raw loaded word `raw-w`.
xa_be_leaf_rw_r3eq_apply_all(Ref, Eqs, RawW) ->
    case (Eqs =:= nil orelse Eqs =:= []) of
        true -> Ref;
        false ->
            E = al_car(Eqs),
            Hn = al_nth(0, E),
            Fn = al_nth(1, E),
            Cn = al_nth(2, E),
            N1 = al_nth(3, E),
            Tr = al_nth(4, E),
            Cmp = al_nth(5, E),
            K = al_nth(6, E),
            Dead = xa_append_fast(
                [Cn],
                case al_truthy(N1) of
                    true -> [N1, Tr];
                    false -> nil
                end
            ),
            R1 = case al_truthy(xa_be_leaf_rw_blk(Ref, Hn)) of
                true ->
                    Ni = xa_air_mk_inst(
                        xa_air_inst_dsts(Cmp),
                        "l.eq",
                        [[var, RawW], ['imm-i', K]],
                        xa_air_inst_facts(Cmp),
                        xa_air_inst_src(Cmp),
                        xa_air_inst_attrs(Cmp)
                    ),
                    Ra = xa_be_leaf_rw_repl_inst(Ref, Fn, Cmp, Ni),
                    Rb = xa_be_leaf_rw_set_term(Ra, Hn, xa_air_mk_term("jump", [['blk-ref', Fn, nil]], nil, nil)),
                    xa_be_leaf_rw_prune(xa_be_leaf_rw_rm_blks(Rb, Dead));
                false -> Ref
            end,
            xa_be_leaf_rw_r3eq_apply_all(R1, al_cdr(Eqs), RawW)
    end.

%% Classify the reads of the join parameter r: `ret`, edge arguments into pass-through parameters, the exact
%% `-> int` return-guard exemption, R3-eq fixnum-constant equality diamonds, an R4 diamond head, or the cold
%% `rt_w1d_val_to_low_u64` arm of an R4 diamond. Returns `(guards words tags eqs)` or 'fail.
xa_be_leaf_rw_r3_closure_t(Ref, Pset, R, Ss, Gs, Ws, Ts, Eqs, SignedP) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> [Gs, Ws, Ts, Eqs];
        false ->
            S = al_car(Ss),
            I = al_nth(2, S),
            case al_truthy(xa_be_leaf_rw_edge_site_p(Ref, S, R, Pset)) of
                true -> xa_be_leaf_rw_r3_closure_t(Ref, Pset, R, al_cdr(Ss), Gs, Ws, Ts, Eqs, SignedP);
                false -> case ((al_nth(1, S) =:= term) andalso (al_str(xa_air_term_op(I)) =:= "ret")) of
                    true -> xa_be_leaf_rw_r3_closure_t(Ref, Pset, R, al_cdr(Ss), Gs, Ws, Ts, Eqs, SignedP);
                    false -> case ((al_nth(1, S) =:= inst) andalso
                        (xa_be_leaf_rw_op(I) =:= "call.rt") andalso
                        (xa_be_leaf_rw_rt_sym(I) =:= "rt_w1d_val_to_low_u64")) of
                        true -> xa_be_leaf_rw_r3_closure_t(Ref, Pset, R, al_cdr(Ss), Gs, Ws, Ts, Eqs, SignedP);
                        false -> case ((al_nth(1, S) =:= inst) andalso
                            (xa_be_leaf_rw_op(I) =:= "call.rt") andalso
                            (xa_be_leaf_rw_rt_sym(I) =:= "rt_b_num_eq") andalso
                            al_truthy(xa_be_leaf_rw_r3eq_cold_p(Ref, al_nth(0, S), R, SignedP))) of
                            true -> xa_be_leaf_rw_r3_closure_t(Ref, Pset, R, al_cdr(Ss), Gs, Ws, Ts, Eqs, SignedP);
                            false -> case ((al_nth(1, S) =:= inst) andalso (xa_be_leaf_rw_op(I) =:= "l.val.bits")) of
                                true -> W = xa_be_leaf_rw_d0(I),
                                Gs1 = xa_be_leaf_rw_int_guards_all(Ref, W),
                                Eqs1 = xa_be_leaf_rw_r3eq_all(Ref, R, W, SignedP),
                                Wt = xa_be_leaf_rw_u64_w(Ref, W, xa_be_leaf_rw_sites(Ref, W), nil),
                                case ((Gs1 =:= nil orelse Gs1 =:= []) andalso
                                    (Eqs1 =:= nil orelse Eqs1 =:= []) andalso
                                    (Wt =:= fail)) of
                                    true -> fail;
                                    false ->
                                        xa_be_leaf_rw_r3_closure_t(
                                            Ref,
                                            Pset,
                                            R,
                                            al_cdr(Ss),
                                            xa_append_fast(Gs1, Gs),
                                            al_cons(W, Ws),
                                            xa_append_fast(
                                                case (Wt =:= fail) of
                                                    true -> nil;
                                                    false -> Wt
                                                end,
                                                xa_append_fast(xa_be_leaf_rw_r3eq_tags(Eqs1, nil), Ts)
                                            ),
                                            xa_append_fast(Eqs1, Eqs),
                                            SignedP
                                        )
                                end;
                                false -> fail
                            end
                        end
                    end
                end
            end
    end.

xa_be_leaf_rw_r3eq_tags(Eqs, Acc) ->
    case (Eqs =:= nil orelse Eqs =:= []) of
        true -> Acc;
        false -> xa_be_leaf_rw_r3eq_tags(al_cdr(Eqs), al_cons(al_nth(7, al_car(Eqs)), Acc))
    end.

%% (R3) Wide-read collapse at join jn: replace the join parameter by the raw loaded word (sort `i64-raw`, return
%% provenance signed for `rt_ffi_read_i64`, unsigned for `rt_ffi_read_u64_be`), delete the pure `ffok_` arm and the
%% cold reread (unobservable under the stable-storage precondition and the nontrapping-read proof), and consume every
%% use of the parameter in the same transaction.
xa_be_leaf_rw_r3(Ref, Jn) ->
    M = xa_be_leaf_rw_r3_match(Ref, Jn),
    case (M =:= nil orelse M =:= []) of
        true -> fail;
        false ->
            Ra = xa_be_leaf_rw_an(Ref),
            Ref1 = al_car(Ra),
            An = al_cdr(Ra),
            R = case (An =:= fail) of
                true -> nil;
                false -> al_car(al_car(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(Ref1, Jn))))
            end,
            SignedP = (al_nth(3, M) =:= "rt_ffi_read_i64"),
            Pset = case al_truthy(R) of
                true -> xa_be_leaf_rw_pass_closure(Ref1, [R]);
                false -> nil
            end,
            Cl = case (al_truthy(R) andalso al_truthy(xa_be_leaf_rw_r3_safe_p(Ref1, An, M))) of
                true -> xa_be_leaf_rw_r3_closure_t(Ref1, Pset, R, xa_be_leaf_rw_sites(Ref1, R), nil, nil, nil, nil, SignedP);
                false -> fail
            end,
            case (Cl =:= fail) of
                true -> fail;
                false ->
                    W = al_nth(4, M),
                    R0 = xa_be_leaf_rw_r3eq_apply_all(Ref1, al_nth(3, Cl), W),
                    R1 = xa_be_leaf_rw_fold_guards(R0, al_nth(0, Cl)),
                    Kp = xa_be_leaf_rw_r3_keep_p(al_nth(3, M), maps:get("cret", R1, nil)),
                    R2k = case al_truthy(Kp) of
                        true ->
                            xa_be_leaf_rw_collapse_q_keep(
                                R1,
                                R,
                                xa_be_leaf_rw_diamond_heads(R1, R, maps:get("order", R1, nil), nil, nil),
                                nil
                            );
                        false ->
                            [xa_be_leaf_rw_collapse_q(
    R1,
    R,
    xa_be_leaf_rw_diamond_heads(R1, R, maps:get("order", R1, nil), nil, nil)
)]
                    end,
                    R2 = al_car(R2k),
                    Sw = xa_append_fast(
                        xa_be_leaf_rw_tag_eqs(Ref1, al_nth(2, Cl), nil),
                        xa_append_fast(al_nth(2, Cl), al_nth(1, Cl))
                    ),
                    R3 = case (R2 =:= fail) of
                        true -> fail;
                        false -> xa_be_leaf_rw_sweep(xa_be_leaf_rw_r3_apply(R2, Jn, M, R, W), Sw)
                    end,
                    case ((R3 =:= fail) orelse
                        (not al_truthy(xa_be_leaf_rw_closure_empty_p(R3, al_cons(W, xa_be_leaf_rw_list_rm(Pset, R)))))) of
                        true -> fail;
                        false ->
                            xa_be_leaf_rw_dirty(
                                xa_be_leaf_rw_log(
                                    al_put(xa_be_leaf_rw_retype_all(R3, xa_be_leaf_rw_list_rm(Pset, R), "i64"), "rp", xa_be_leaf_rw_rp_all(
                                        xa_be_leaf_rw_rp_all(
                                            maps:get("rp", R3, nil),
                                            al_cons(W, xa_be_leaf_rw_list_rm(Pset, R)),
                                            case al_truthy(SignedP) of
                                                true -> signed;
                                                false -> unsigned
                                            end
                                        ),
                                        al_cdr(R2k),
                                        unsigned
                                    )),
                                    [r3, Jn, al_nth(3, M)]
                                )
                            )
                    end
            end
    end.

%% True when R3 keeps the R4 joins on its read word: a signed `rt_ffi_read_i64` read under C `-> u64` only.
xa_be_leaf_rw_r3_keep_p(Rsym, Cret) ->
    ((Rsym =:= "rt_ffi_read_i64") andalso (Cret =:= "u64")).

%% R3 under C `-> u64` on a signed `rt_ffi_read_i64` word: collapse each R4 diamond on q as `collapse-q` does, but keep
%% the join parameter J (retyped `i64`, fed by the raw word on the head's new `(jump J q)`) so the `val_to_low_u64`
%% result keeps its own `'unsigned` provenance (the low 64 bits of the signed word, the same bits). `rp` records how a
%% `ret` consumer reads a raw word, and only R5/R5u64 (unsigned boxes) put a kept parameter under a `ret`. Returns
%% `(ref . kept-params)`, or `('fail)` (also when a join would be the entry block).
xa_be_leaf_rw_collapse_q_keep(Ref, Q, Heads, Acc) ->
    case (Heads =:= nil orelse Heads =:= []) of
        true -> al_cons(Ref, Acc);
        false ->
            M = xa_be_leaf_rw_r4_match(Ref, al_car(Heads), Q),
            case ((M =:= nil orelse M =:= []) orelse (al_nth(2, M) =:= al_car(maps:get("order", Ref, nil)))) of
                true -> [fail];
                false ->
                    Hn = al_car(Heads),
                    Jn = al_nth(2, M),
                    Pn = al_car(al_car(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(Ref, Jn)))),
                    R1 = xa_be_leaf_rw_retype_param(Ref, Pn, "i64"),
                    R2 = xa_be_leaf_rw_set_term(R1, Hn, xa_air_mk_term("jump", [['blk-ref', Jn, [[var, Q]]]], nil, nil)),
                    R3 = xa_be_leaf_rw_rm_blks(R2, [al_nth(0, M), al_nth(1, M)]),
                    xa_be_leaf_rw_collapse_q_keep(
                        xa_be_leaf_rw_log(R3, [r4k, Hn, Jn]),
                        Q,
                        al_cdr(Heads),
                        al_cons(Pn, Acc)
                    )
            end
    end.

xa_be_leaf_rw_rp_all(M, Ns, V) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> M;
        false -> xa_be_leaf_rw_rp_all(al_put(M, al_car(Ns), V), al_cdr(Ns), V)
    end.

xa_be_leaf_rw_fold_guards(Ref, Gs) ->
    case (Gs =:= nil orelse Gs =:= []) of
        true -> Ref;
        false ->
            G = al_car(Gs),
            xa_be_leaf_rw_fold_guards(
                case (al_truthy(xa_be_leaf_rw_blk(Ref, al_nth(0, G))) andalso
                    al_truthy(xa_be_leaf_rw_blk(Ref, al_nth(1, G)))) of
                    true -> xa_be_leaf_rw_guard_fold_keep(Ref, G);
                    false -> Ref
                end,
                al_cdr(Gs)
            )
    end.

%% Apply the matched R3 footprint: L jumps to J, O and C are deleted, J's parameter becomes the word w, and the dead
%% fits chain and the parameter's dead words are swept.
xa_be_leaf_rw_r3_apply(Ref, Jn, M, R, W) ->
    Jb = xa_be_leaf_rw_blk(Ref, Jn),
    R1 = xa_be_leaf_rw_put_blk(
        Ref,
        xa_be_leaf_rb_mk(Jn, nil, xa_be_leaf_rb_insts(Jb), xa_be_leaf_rb_term(Jb), xa_be_leaf_rb_attrs(Jb))
    ),
    R2 = xa_be_leaf_rw_set_term(R1, al_nth(0, M), xa_air_mk_term("jump", [['blk-ref', Jn, nil]], nil, nil)),
    R3 = xa_be_leaf_rw_rm_blks(R2, [al_nth(1, M), al_nth(2, M)]),
    R4 = xa_be_leaf_rw_subst(R3, R, [var, W]),
    xa_be_leaf_rw_sweep(R4, xa_be_leaf_rw_r3_chain(R4, al_nth(6, M), nil)).

%% The fits compare and its pure operand chain (sar/shl of w), collected by name.
xa_be_leaf_rw_r3_chain(Ref, Fits, Acc) ->
    I = case al_truthy(Fits) of
        true -> xa_be_leaf_rw_dinst(Ref, Fits);
        false -> nil
    end,
    case ((I =:= nil orelse I =:= []) orelse
        (not al_truthy(xa_be_leaf_rw_pure_p(I))) orelse
        al_truthy(member(Fits, Acc)) orelse
        (xa_list_len(Acc) > 4)) of
        true -> Acc;
        false -> xa_be_leaf_rw_r3_chain(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(I, 0)), al_cons(Fits, Acc))
    end.

%% Cold write call of an R3w cold block `cb`: `(call.rt ...)` (4 args) alone, or 1 cold-sunk pure fixnum offset
%% (`h.const (i k)` or `l.fix.word w`), or 2 cold-sunk ops (`l.add/l.sub w (i 8*d)` + `l.fix.word`) used solely as
%% arg 2 (`offv`), with all defs strictly local to `cb` (checked in O(1) after the 1..3-inst shape matches).
xa_be_leaf_rw_r3w_cold_call(Ref, Cb) ->
    Ci = case (al_truthy(Cb) andalso al_truthy(xa_be_leaf_rw_cold_p(Cb))) of
        true -> xa_be_leaf_rb_insts(Cb);
        false -> nil
    end,
    Call_2 = case ((is_list(Ci) andalso Ci =/= []) andalso
        al_null(al_cdr(Ci)) andalso
        (xa_list_len(xa_air_inst_args(al_car(Ci))) =:= 4)) of
        true -> al_car(Ci);
        false -> case ((is_list(Ci) andalso Ci =/= []) andalso
            al_pairp(al_cdr(Ci)) andalso
            al_null(al_cdr(al_cdr(Ci)))) of
            true -> C0 = al_car(Ci),
            Call = al_nth(1, Ci),
            Ds = xa_air_inst_dsts(C0),
            Cn = case ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> nil
            end,
            Op0 = xa_be_leaf_rw_op(C0),
            A0 = case (xa_list_len(xa_air_inst_args(C0)) =:= 1) of
                true -> xa_be_leaf_rw_arg(C0, 0);
                false -> nil
            end,
            C0Ok = case case (Op0 =:= "h.const") of
                true ->
                    case (is_list(A0) andalso A0 =/= []) of
                        true ->
                            case (al_car(A0) =:= 'imm-i') of
                                true ->
                                    case is_number(al_nth(1, A0)) of
                                        true ->
                                            case (not is_float(al_nth(1, A0))) of
                                                true ->
                                                    xa_be_leaf_iv_fix_p(al_nth(1, A0));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((Op0 =:= "l.fix.word") andalso (is_list(A0) andalso A0 =/= []) andalso (al_car(A0) =:= var))
            end,
            case (al_truthy(Cn) andalso
                al_truthy(C0Ok) andalso
                (xa_list_len(xa_air_inst_args(Call)) =:= 4) andalso
                al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Call, 2), Cn)) andalso
                (xa_be_leaf_rw_nuses(Ref, Cn) =:= 1)) of
                true -> Call;
                false -> nil
            end;
            false -> case ((is_list(Ci) andalso Ci =/= []) andalso
                al_pairp(al_cdr(Ci)) andalso
                al_pairp(al_cdr(al_cdr(Ci))) andalso
                al_null(al_cdr(al_cdr(al_cdr(Ci))))) of
                true -> C0_1 = al_car(Ci),
                C1 = al_nth(1, Ci),
                Call_1 = al_nth(2, Ci),
                Op0_1 = xa_be_leaf_rw_op(C0_1),
                N0 = xa_be_leaf_rw_d0(C0_1),
                N1 = xa_be_leaf_rw_d0(C1),
                A00 = xa_be_leaf_rw_arg(C0_1, 0),
                A01 = xa_be_leaf_rw_arg(C0_1, 1),
                case (al_truthy(N0) andalso
                    al_truthy(N1) andalso
                    ((Op0_1 =:= "l.add") orelse (Op0_1 =:= "l.sub")) andalso
                    (xa_list_len(xa_air_inst_args(C0_1)) =:= 2) andalso
                    (is_list(A00) andalso A00 =/= []) andalso
                    (al_car(A00) =:= var) andalso
                    (is_list(A01) andalso A01 =/= []) andalso
                    (al_car(A01) =:= 'imm-i') andalso
                    is_number(al_nth(1, A01)) andalso
                    (not is_float(al_nth(1, A01))) andalso
                    (xa_be_leaf_rw_nuses(Ref, N0) =:= 1) andalso
                    (xa_be_leaf_rw_op(C1) =:= "l.fix.word") andalso
                    (xa_list_len(xa_air_inst_args(C1)) =:= 1) andalso
                    al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(C1, 0), N0)) andalso
                    (xa_be_leaf_rw_nuses(Ref, N1) =:= 1) andalso
                    (xa_list_len(xa_air_inst_args(Call_1)) =:= 4) andalso
                    al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Call_1, 2), N1))) of
                    true -> Call_1;
                    false -> nil
                end;
                false -> nil
            end
        end
    end,
    case (al_truthy(Call_2) andalso al_truthy(xa_be_leaf_rw_local_defs_p(Ref, Cb))) of
        true -> Call_2;
        false -> nil
    end.

%% True when edge arg lists `sas` and `cas` agree on every parameter `p` of `ps` (allowing unused non-entry params).
xa_be_leaf_rw_r3w_args_eq_p(Ref, Ps, Sas, Cas, AllowDeadP) ->
    case ((Ps =:= nil orelse Ps =:= []) andalso
        (Sas =:= nil orelse Sas =:= []) andalso
        (Cas =:= nil orelse Cas =:= [])) of
        true -> true;
        false -> case ((Ps =:= nil orelse Ps =:= []) orelse
            (Sas =:= nil orelse Sas =:= []) orelse
            (Cas =:= nil orelse Cas =:= [])) of
            true -> nil;
            false -> case ((al_truthy(AllowDeadP) andalso (xa_be_leaf_rw_nuses(Ref, al_car(al_car(Ps))) =:= 0)) orelse
                (al_car(Sas) =:= al_car(Cas))) of
                true -> xa_be_leaf_rw_r3w_args_eq_p(Ref, al_cdr(Ps), al_cdr(Sas), al_cdr(Cas), AllowDeadP);
                false -> nil
            end
        end
    end.

%% True when none of block parameters `ps` is referenced anywhere in operand list `os`.
xa_be_leaf_rw_r3w_no_param_p(Ps, Os) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case (xa_be_leaf_rw_count_ops(Os, al_car(al_car(Ps)), 0) > 0) of
            true -> nil;
            false -> xa_be_leaf_rw_r3w_no_param_p(al_cdr(Ps), Os)
        end
    end.

%% Effective return of terminator `tm`: `(ret . args)` when `tm` is `(ret args)` or a 1-hop `(jump jn jargs)` into
%% an empty block `jn` ending in `(ret rargs)` that reads none of `jn`'s parameters; else nil.
xa_be_leaf_rw_r3w_eff_ret(Ref, Tm) ->
    Op = al_str(xa_air_term_op(Tm)),
    Ta = xa_air_term_args(Tm),
    case (Op =:= "ret") of
        true -> al_cons(ret, Ta);
        false -> case ((Op =:= "jump") andalso
            (is_list(Ta) andalso Ta =/= []) andalso
            al_null(al_cdr(Ta)) andalso
            al_pairp(al_car(Ta)) andalso
            (al_car(al_car(Ta)) =:= 'blk-ref')) of
            true -> Jb = xa_be_leaf_rw_blk(Ref, al_nth(1, al_car(Ta))),
            Jps = case al_truthy(Jb) of
                true -> xa_be_leaf_rb_params(Jb);
                false -> nil
            end,
            Jtm = case (al_truthy(Jb) andalso
                al_null(xa_be_leaf_rb_insts(Jb)) andalso
                (xa_be_leaf_rw_top(Jb) =:= "ret") andalso
                (xa_list_len(Jps) =:= xa_list_len(al_nth(2, al_car(Ta))))) of
                true -> xa_be_leaf_rb_term(Jb);
                false -> nil
            end,
            Rargs = case al_truthy(Jtm) of
                true -> xa_air_term_args(Jtm);
                false -> nil
            end,
            case (al_truthy(Jtm) andalso al_truthy(xa_be_leaf_rw_r3w_no_param_p(Jps, Rargs))) of
                true -> al_cons(ret, Rargs);
                false -> nil
            end;
            false -> nil
        end
    end.

%% True when store-block terminator `stm` and cold-block terminator `ctm` have equivalent exits: either both `jump`
%% to the same (possibly shared) join block passing identical args on every used parameter, or both resolve to an
%% identical `ret` (directly or through a 1-hop empty `ret` block).
xa_be_leaf_rw_r3w_same_exit_p(Ref, Stm, Ctm) ->
    Sop = al_str(xa_air_term_op(Stm)),
    Cop = al_str(xa_air_term_op(Ctm)),
    Sta = xa_air_term_args(Stm),
    Cta = xa_air_term_args(Ctm),
    case ((Sop =:= "jump") andalso
        (Cop =:= "jump") andalso
        (is_list(Sta) andalso Sta =/= []) andalso
        al_null(al_cdr(Sta)) andalso
        (is_list(Cta) andalso Cta =/= []) andalso
        al_null(al_cdr(Cta)) andalso
        al_pairp(al_car(Sta)) andalso
        (al_car(al_car(Sta)) =:= 'blk-ref') andalso
        al_pairp(al_car(Cta)) andalso
        (al_car(al_car(Cta)) =:= 'blk-ref') andalso
        (al_nth(1, al_car(Sta)) =:= al_nth(1, al_car(Cta)))) of
        true -> Jn = al_nth(1, al_car(Sta)),
        Jb = xa_be_leaf_rw_blk(Ref, Jn),
        Ord = maps:get("order", Ref, nil),
        case al_truthy(Jb) of
            true ->
                xa_be_leaf_rw_r3w_args_eq_p(
                    Ref,
                    xa_be_leaf_rb_params(Jb),
                    al_nth(2, al_car(Sta)),
                    al_nth(2, al_car(Cta)),
                    ((is_list(Ord) andalso Ord =/= []) andalso (not (Jn =:= al_car(Ord))))
                );
            false -> nil
        end;
        false -> Rs = xa_be_leaf_rw_r3w_eff_ret(Ref, Stm),
        Rc = xa_be_leaf_rw_r3w_eff_ret(Ref, Ctm),
        case al_truthy(Rs) of
            true ->
                case al_truthy(Rc) of true -> (Rs =:= Rc); false -> nil end;
            false -> nil
        end
    end.

%% Address and value operand of an `i64` `l.store`/`l.storex` instruction: `(wp wo-or-nil disp val-op)` or nil.
xa_be_leaf_rw_store_addr(Ref, St) ->
    Op = xa_be_leaf_rw_op(St),
    As = xa_air_inst_args(St),
    Pi = case (((Op =:= "l.store") orelse (Op =:= "l.storex")) andalso
        al_truthy(xa_be_leaf_op_ty_p(al_nth(0, As), "i64"))) of
        true -> xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(al_nth(1, As)), "l.i64.to.ptr");
        false -> nil
    end,
    Cap = case al_truthy(Pi) of
        true -> xa_air_v_get_attr(xa_air_inst_attrs(Pi), "cap");
        false -> nil
    end,
    Bi = case (al_truthy(Pi) andalso al_truthy(Cap) andalso (al_str(al_cdr(Cap)) =:= "ffi")) of
        true -> xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Pi, 0)), "l.shr");
        false -> nil
    end,
    Wp = case (al_truthy(Bi) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Bi, 1), 3))) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Bi, 0));
        false -> nil
    end,
    case (Wp =:= nil orelse Wp =:= []) of
        true -> nil;
        false -> case ((Op =:= "l.store") andalso
            (xa_list_len(As) =:= 4) andalso
            al_pairp(al_nth(2, As)) andalso
            (al_car(al_nth(2, As)) =:= 'imm-i') andalso
            is_number(al_nth(1, al_nth(2, As))) andalso
            (not is_float(al_nth(1, al_nth(2, As))))) of
            true -> [Wp, nil, al_nth(1, al_nth(2, As)), al_nth(3, As)];
            false -> case ((Op =:= "l.storex") andalso
                (xa_list_len(As) =:= 6) andalso
                al_truthy(xa_be_leaf_rw_imm_p(al_nth(3, As), 1)) andalso
                al_pairp(al_nth(4, As)) andalso
                (al_car(al_nth(4, As)) =:= 'imm-i') andalso
                is_number(al_nth(1, al_nth(4, As))) andalso
                (not is_float(al_nth(1, al_nth(4, As))))) of
                true -> Oi = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(al_nth(2, As)), "l.sar"),
                Ow = case (al_truthy(Oi) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Oi, 1), 3))) of
                    true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Oi, 0));
                    false -> nil
                end,
                case al_truthy(Ow) of
                    true -> [Wp, Ow, al_nth(1, al_nth(4, As)), al_nth(5, As)];
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Single effect instruction of block sb (must be an `l.store`/`l.storex`, all other instructions pure), else nil.
xa_be_leaf_rw_r3w_only_store(Is, Found) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> Found;
        false -> case ((xa_be_leaf_rw_op(al_car(Is)) =:= "l.store") orelse
            (xa_be_leaf_rw_op(al_car(Is)) =:= "l.storex")) of
            true -> case al_truthy(Found) of
                true -> nil;
                false -> xa_be_leaf_rw_r3w_only_store(al_cdr(Is), al_car(Is))
            end;
            false -> case al_truthy(xa_be_leaf_rw_pure_p(al_car(Is))) of
                true -> xa_be_leaf_rw_r3w_only_store(al_cdr(Is), Found);
                false -> nil
            end
        end
    end.

%% Unboxed word `(raw-name . box-name)` of a boxed value `val-v` (`rt_w1d_u64_to_val` / `rt_w1d_i64_to_val`),
%% verified within the value domain of write builtin sym at block ffo; nil when unprovable.
xa_be_leaf_rw_r3w_raw(Ref, An, Ffo, Sym, ValV) ->
    Vn = xa_be_leaf_rw_vname(ValV),
    Vi = case al_truthy(Vn) of
        true -> xa_be_leaf_rw_dinst(Ref, Vn);
        false -> nil
    end,
    Rs = case al_truthy(Vi) of
        true -> xa_be_leaf_rw_rt_sym(Vi);
        false -> ""
    end,
    Rw = case (al_truthy(Vi) andalso (xa_list_len(xa_air_inst_args(Vi)) =:= 2)) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Vi, 1));
        false -> nil
    end,
    Av = case (al_truthy(Rw) andalso (xa_be_leaf_rw_ty(Ref, Rw) =:= "i64")) of
        true -> xa_be_leaf_rw_av(An, Ffo, [var, Rw]);
        false -> nil
    end,
    case (Av =:= nil orelse Av =:= []) of
        true -> nil;
        false -> case ((Sym =:= "rt_ffi_write_i64") andalso (Rs =:= "rt_w1d_i64_to_val")) of
            true -> al_cons(Rw, Vn);
            false -> case ((Sym =:= "rt_ffi_write_i64") andalso
                (Rs =:= "rt_w1d_u64_to_val") andalso
                (xa_be_leaf_iv_uhi(Av) =< xa_be_leaf_iv_smax())) of
                true -> al_cons(Rw, Vn);
                false -> case ((Sym =:= "rt_ffi_write_u64_be") andalso (Rs =:= "rt_w1d_u64_to_val")) of
                    true -> al_cons(Rw, Vn);
                    false -> case ((Sym =:= "rt_ffi_write_u64_be") andalso
                        (Rs =:= "rt_w1d_i64_to_val") andalso
                        (xa_be_leaf_iv_lo(Av) >= 0)) of
                        true -> al_cons(Rw, Vn);
                        false -> nil
                    end
                end
            end
        end
    end.

%% Rebuild store instruction `st` with ONLY its stored value operand replaced by `(var rw)`.
xa_be_leaf_rw_r3w_store_repl_val(St, Rw) ->
    As = xa_air_inst_args(St),
    xa_air_mk_inst(
        xa_air_inst_dsts(St),
        xa_air_inst_op(St),
        case (xa_be_leaf_rw_op(St) =:= "l.store") of
            true -> [al_nth(0, As), al_nth(1, As), al_nth(2, As), [var, Rw]];
            false -> [al_nth(0, As), al_nth(1, As), al_nth(2, As), al_nth(3, As), al_nth(4, As), [var, Rw]]
        end,
        nil,
        xa_air_inst_src(St),
        xa_air_inst_attrs(St)
    ).

%% Store-block-keyed structural match at non-entry store block `sbn`: O(1) CFG/cold-sibling checks reject non-matching
%% blocks (`pc[sbn] == 1`, 0 params, single slot-1 `br` predecessor `pn`, single-entry slot-2 cold sibling `cn` calling
%% `rt_ffi_write_i64` or `rt_ffi_write_u64_be`, and exit equivalence) before the O(I_sb) scan of `sb` (`only-store`,
%% `store-addr`, and `useb`-indexed `local-defs-p`). Returns `(pn cn call sym st ad)` or nil.
xa_be_leaf_rw_r3w_head(Ref, Sbn) ->
    Ord = maps:get("order", Ref, nil),
    Pc = maps:get("pc", Ref, nil),
    Sb = case ((is_list(Ord) andalso Ord =/= []) andalso
        (not (Sbn =:= al_car(Ord))) andalso
        maps:is_key(Sbn, Pc) andalso
        (maps:get(Sbn, Pc, nil) =:= 1)) of
        true -> xa_be_leaf_rw_blk(Ref, Sbn);
        false -> nil
    end,
    Stm = case (al_truthy(Sb) andalso al_null(xa_be_leaf_rb_params(Sb))) of
        true -> xa_be_leaf_rb_term(Sb);
        false -> nil
    end,
    Sbrs = case al_truthy(Stm) of
        true -> xa_be_leaf_rw_refs_to(Ref, Sbn);
        false -> nil
    end,
    Pn = case ((is_list(Sbrs) andalso Sbrs =/= []) andalso
        al_null(al_cdr(Sbrs)) andalso
        (al_nth(1, al_car(Sbrs)) =:= 1)) of
        true -> al_nth(0, al_car(Sbrs));
        false -> nil
    end,
    Pb = case al_truthy(Pn) of
        true -> xa_be_leaf_rw_blk(Ref, Pn);
        false -> nil
    end,
    Pta = case (al_truthy(Pb) andalso (xa_be_leaf_rw_top(Pb) =:= "br")) of
        true -> xa_air_term_args(xa_be_leaf_rb_term(Pb));
        false -> nil
    end,
    Cn = case (al_truthy(Pta) andalso
        (al_nth(1, al_nth(1, Pta)) =:= Sbn) andalso
        al_null(al_nth(2, al_nth(1, Pta))) andalso
        al_null(al_nth(2, al_nth(2, Pta)))) of
        true -> al_nth(1, al_nth(2, Pta));
        false -> nil
    end,
    Cb = case (al_truthy(Cn) andalso
        (not (Cn =:= Sbn)) andalso
        (not (Cn =:= al_car(Ord))) andalso
        al_truthy(xa_be_leaf_rw_single_entry_p(Ref, Cn, Pn, 2))) of
        true -> xa_be_leaf_rw_blk(Ref, Cn);
        false -> nil
    end,
    Call = case al_truthy(Cb) of
        true -> xa_be_leaf_rw_r3w_cold_call(Ref, Cb);
        false -> nil
    end,
    Sym = case al_truthy(Call) of
        true -> xa_be_leaf_rw_rt_sym(Call);
        false -> ""
    end,
    St = case (((Sym =:= "rt_ffi_write_i64") orelse (Sym =:= "rt_ffi_write_u64_be")) andalso
        al_truthy(xa_be_leaf_rw_r3w_same_exit_p(Ref, Stm, xa_be_leaf_rb_term(Cb)))) of
        true -> xa_be_leaf_rw_r3w_only_store(xa_be_leaf_rb_insts(Sb), nil);
        false -> nil
    end,
    Ad = case al_truthy(St) of
        true -> xa_be_leaf_rw_store_addr(Ref, St);
        false -> nil
    end,
    case (al_truthy(Ad) andalso al_truthy(xa_be_leaf_rw_local_defs_p(Ref, Sb))) of
        true -> [Pn, Cn, Call, Sym, St, Ad];
        false -> nil
    end.

%% Match `rt_ffi_write_i64` shape from store-block head `hd`: `ffo -(fvf)-> sbn, cn -> shared exit`.
xa_be_leaf_rw_r3w_i64(Ref, An, Sbn, Hd) ->
    Ffo = al_nth(0, Hd),
    Call = al_nth(2, Hd),
    St = al_nth(4, Hd),
    Ad = al_nth(5, Hd),
    ValV = xa_be_leaf_rw_arg(Call, 3),
    Fvf = xa_be_leaf_rw_r3w_tag_br(Ref, Ffo, xa_be_leaf_rw_vname(ValV)),
    Shi = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(al_nth(3, Ad)), "l.sar"),
    ShOk = case al_truthy(Shi) of
        true ->
            case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Shi, 1), 3)) of
                true ->
                    xa_be_leaf_rw_word_of_p(
                        Ref,
                        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Shi, 0)),
                        xa_be_leaf_rw_vname(ValV)
                    );
                false -> nil
            end;
        false -> nil
    end,
    Raw = case (al_truthy(Fvf) andalso
        al_truthy(ShOk) andalso
        al_truthy(xa_be_leaf_rw_addr_safe_p(Ref, An, Sbn, Ad, xa_be_leaf_rw_arg(Call, 1), xa_be_leaf_rw_arg(Call, 2)))) of
        true -> xa_be_leaf_rw_r3w_raw(Ref, An, Ffo, "rt_ffi_write_i64", ValV);
        false -> nil
    end,
    case al_truthy(Raw) of
        true -> [Ffo, Sbn, St, xa_be_leaf_rw_d0(Shi), nil, al_car(Raw), al_cdr(Raw), Fvf];
        false -> nil
    end.

%% Match `rt_ffi_write_u64_be` shape from store-block head `hd`: `ffo -(fvf)-> ffv, c0; ffv -(ffq: fvw >= 0)-> sbn, c1 -> shared exit`.
xa_be_leaf_rw_r3w_u64be(Ref, An, Sbn, Hd) ->
    Ffv = al_nth(0, Hd),
    C1 = al_nth(1, Hd),
    K1 = al_nth(2, Hd),
    St = al_nth(4, Hd),
    Ad = al_nth(5, Hd),
    Ord = maps:get("order", Ref, nil),
    Pc = maps:get("pc", Ref, nil),
    Vb = case ((is_list(Ord) andalso Ord =/= []) andalso
        (not (Ffv =:= al_car(Ord))) andalso
        maps:is_key(Ffv, Pc) andalso
        (maps:get(Ffv, Pc, nil) =:= 1)) of
        true -> xa_be_leaf_rw_blk(Ref, Ffv);
        false -> nil
    end,
    Vi = case (al_truthy(Vb) andalso al_null(xa_be_leaf_rb_params(Vb))) of
        true -> xa_be_leaf_rb_insts(Vb);
        false -> nil
    end,
    ViOk = case (is_list(Vi) andalso Vi =/= []) of
        true ->
            case al_null(al_cdr(Vi)) of
                true ->
                    case (xa_be_leaf_rw_op(al_car(Vi)) =:= "l.ge") of
                        true ->
                            case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(al_car(Vi), 1), 0)) of
                                true ->
                                    case al_truthy(xa_be_leaf_rw_var_p(al_car(xa_air_term_args(xa_be_leaf_rb_term(Vb))), xa_be_leaf_rw_d0(al_car(Vi)))) of
                                        true ->
                                            xa_be_leaf_rw_local_defs_p(Ref, Vb);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Vrs = case al_truthy(ViOk) of
        true -> xa_be_leaf_rw_refs_to(Ref, Ffv);
        false -> nil
    end,
    Ffo = case ((is_list(Vrs) andalso Vrs =/= []) andalso
        al_null(al_cdr(Vrs)) andalso
        (al_nth(1, al_car(Vrs)) =:= 1)) of
        true -> al_nth(0, al_car(Vrs));
        false -> nil
    end,
    Ob = case (al_truthy(Ffo) andalso (not (Ffo =:= Ffv)) andalso (not (Ffo =:= Sbn))) of
        true -> xa_be_leaf_rw_blk(Ref, Ffo);
        false -> nil
    end,
    Ota = case (al_truthy(Ob) andalso (xa_be_leaf_rw_top(Ob) =:= "br")) of
        true -> xa_air_term_args(xa_be_leaf_rb_term(Ob));
        false -> nil
    end,
    C0 = case (al_truthy(Ota) andalso
        (al_nth(1, al_nth(1, Ota)) =:= Ffv) andalso
        al_null(al_nth(2, al_nth(1, Ota))) andalso
        al_null(al_nth(2, al_nth(2, Ota)))) of
        true -> al_nth(1, al_nth(2, Ota));
        false -> nil
    end,
    B0 = case (al_truthy(C0) andalso
        (not (C0 =:= C1)) andalso
        (not (C0 =:= Sbn)) andalso
        (not (C0 =:= Ffv)) andalso
        (not (C0 =:= al_car(Ord))) andalso
        al_truthy(xa_be_leaf_rw_single_entry_p(Ref, C0, Ffo, 2))) of
        true -> xa_be_leaf_rw_blk(Ref, C0);
        false -> nil
    end,
    K0 = case al_truthy(B0) of
        true -> xa_be_leaf_rw_r3w_cold_call(Ref, B0);
        false -> nil
    end,
    ValV = case (al_truthy(K0) andalso
        (xa_be_leaf_rw_rt_sym(K0) =:= "rt_ffi_write_u64_be") andalso
        (xa_be_leaf_rw_arg(K0, 1) =:= xa_be_leaf_rw_arg(K1, 1)) andalso
        (xa_be_leaf_rw_arg(K0, 3) =:= xa_be_leaf_rw_arg(K1, 3)) andalso
        al_truthy(xa_be_leaf_rw_r3w_same_exit_p(
            Ref,
            xa_be_leaf_rb_term(xa_be_leaf_rw_blk(Ref, Sbn)),
            xa_be_leaf_rb_term(B0)
        ))) of
        true -> xa_be_leaf_rw_arg(K0, 3);
        false -> nil
    end,
    Ffq = case (al_truthy(ValV) andalso
        al_truthy(xa_be_leaf_rw_word_of_p(
            Ref,
            xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(al_car(Vi), 0)),
            xa_be_leaf_rw_vname(ValV)
        ))) of
        true -> xa_be_leaf_rw_d0(al_car(Vi));
        false -> nil
    end,
    Bsn = case al_truthy(Ffq) of
        true -> xa_be_leaf_rw_vname(al_nth(3, Ad));
        false -> nil
    end,
    Bsi = case al_truthy(Bsn) of
        true -> xa_be_leaf_rw_dop(Ref, Bsn, "l.bswap");
        false -> nil
    end,
    Bsd = case al_truthy(Bsi) of
        true -> xa_be_leaf_rw_def(Ref, Bsn);
        false -> nil
    end,
    BsOk = case al_truthy(Bsd) of
        true ->
            ((al_car(Bsd) =:= Sbn) andalso (xa_be_leaf_rw_nuses(Ref, Bsn) =:= 1));
        false -> nil
    end,
    Shi = case al_truthy(BsOk) of
        true -> xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Bsi, 0)), "l.shr");
        false -> nil
    end,
    ShOk = case al_truthy(Shi) of
        true ->
            case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Shi, 1), 3)) of
                true ->
                    xa_be_leaf_rw_word_of_p(
                        Ref,
                        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Shi, 0)),
                        xa_be_leaf_rw_vname(ValV)
                    );
                false -> nil
            end;
        false -> nil
    end,
    Fvf = case al_truthy(ShOk) of
        true -> xa_be_leaf_rw_r3w_tag_br(Ref, Ffo, xa_be_leaf_rw_vname(ValV));
        false -> nil
    end,
    Raw = case (al_truthy(Fvf) andalso
        al_truthy(xa_be_leaf_rw_addr_safe_p(Ref, An, Sbn, Ad, xa_be_leaf_rw_arg(K0, 1), xa_be_leaf_rw_arg(K0, 2))) andalso
        al_truthy(xa_be_leaf_rw_addr_safe_p(Ref, An, Sbn, Ad, xa_be_leaf_rw_arg(K1, 1), xa_be_leaf_rw_arg(K1, 2)))) of
        true -> xa_be_leaf_rw_r3w_raw(Ref, An, Ffo, "rt_ffi_write_u64_be", ValV);
        false -> nil
    end,
    case al_truthy(Raw) of
        true -> [Ffo, Sbn, St, xa_be_leaf_rw_d0(Shi), Bsi, al_car(Raw), al_cdr(Raw), al_cons(Ffq, Fvf)];
        false -> nil
    end.

%% Match `br (l.eq (l.and (l.val.bits vn) 7) 0)` at block ffo; returns `(fvf fvt fvw)` or nil.
xa_be_leaf_rw_r3w_tag_br(Ref, Ffo, Vn) ->
    B = xa_be_leaf_rw_blk(Ref, Ffo),
    Ta = case (al_truthy(B) andalso (xa_be_leaf_rw_top(B) =:= "br")) of
        true -> xa_air_term_args(xa_be_leaf_rb_term(B));
        false -> nil
    end,
    C = case al_truthy(Ta) of
        true -> xa_be_leaf_rw_vname(al_car(Ta));
        false -> nil
    end,
    Ci = xa_be_leaf_rw_dop(Ref, C, "l.eq"),
    T1 = case (al_truthy(Ci) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ci, 1), 0))) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ci, 0));
        false -> nil
    end,
    Ti = xa_be_leaf_rw_dop(Ref, T1, "l.and"),
    W = case (al_truthy(Ti) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ti, 1), 7))) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ti, 0));
        false -> nil
    end,
    case (al_truthy(Vn) andalso al_truthy(W) andalso al_truthy(xa_be_leaf_rw_word_of_p(Ref, W, Vn))) of
        true -> [C, T1, W];
        false -> nil
    end.

%% (R3w) Store-block-keyed wide-write collapse at store block `sbn`: replace the stored word directly by `raw_w`,
%% fold `ffo` to `(jump sbn)`, prune the cold write copy(s) and dead value checks, and delete/log the now-dead
%% `rt_w1d_u64_to_val`/`rt_w1d_i64_to_val` box. Supports private joins, shared multi-predecessor joins, and shared returns.
xa_be_leaf_rw_r3w(Ref, Sbn) ->
    Hd = xa_be_leaf_rw_r3w_head(Ref, Sbn),
    case (Hd =:= nil orelse Hd =:= []) of
        true -> fail;
        false ->
            Ra = xa_be_leaf_rw_an(Ref),
            Ref1 = al_car(Ra),
            An = al_cdr(Ra),
            M = case (An =:= fail) of
                true -> nil;
                false -> case (al_nth(3, Hd) =:= "rt_ffi_write_i64") of
                    true -> xa_be_leaf_rw_r3w_i64(Ref1, An, Sbn, Hd);
                    false -> xa_be_leaf_rw_r3w_u64be(Ref1, An, Sbn, Hd)
                end
            end,
            case (M =:= nil orelse M =:= []) of
                true -> fail;
                false ->
                    Ffo = al_nth(0, M),
                    St = al_nth(2, M),
                    Shn = al_nth(3, M),
                    Bsi = al_nth(4, M),
                    Rw = al_nth(5, M),
                    Boxn = al_nth(6, M),
                    Sw = al_nth(7, M),
                    R1 = case al_truthy(Bsi) of
                        true ->
                            xa_be_leaf_rw_repl_inst(
                                Ref1,
                                Sbn,
                                Bsi,
                                xa_air_mk_inst(
                                    xa_air_inst_dsts(Bsi),
                                    xa_air_inst_op(Bsi),
                                    [[var, Rw]],
                                    nil,
                                    xa_air_inst_src(Bsi),
                                    xa_air_inst_attrs(Bsi)
                                )
                            );
                        false -> xa_be_leaf_rw_repl_inst(Ref1, Sbn, St, xa_be_leaf_rw_r3w_store_repl_val(St, Rw))
                    end,
                    R2 = xa_be_leaf_rw_prune(xa_be_leaf_rw_set_term(R1, Ffo, xa_air_mk_term("jump", [['blk-ref', Sbn, nil]], nil, nil))),
                    R3 = xa_be_leaf_rw_sweep(R2, al_cons(Shn, Sw)),
                    R4 = case (xa_be_leaf_rw_nuses(R3, Boxn) =:= 0) of
                        true -> xa_be_leaf_rw_del_def(R3, Boxn, r3w);
                        false -> R3
                    end,
                    xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(R4, [r3w, Sbn]))
            end
    end.

%% (R5) `(ret (call.rt (sym rt_w1d_u64_to_val) r))` whose box is read only by that `ret` of a C `-> u64` export:
%% return r (sort `i64-raw`, `rp = unsigned`), declining if r already carries conflicting `'signed` provenance.
xa_be_leaf_rw_r5(Ref, Bn) ->
    B = xa_be_leaf_rw_blk(Ref, Bn),
    Ta = case (al_truthy(B) andalso (xa_be_leaf_rw_top(B) =:= "ret")) of
        true -> xa_air_term_args(xa_be_leaf_rb_term(B));
        false -> nil
    end,
    V = case (al_truthy(Ta) andalso al_null(al_cdr(Ta))) of
        true -> xa_be_leaf_rw_vname(al_car(Ta));
        false -> nil
    end,
    Ci = case al_truthy(V) of
        true -> xa_be_leaf_rw_dinst(Ref, V);
        false -> nil
    end,
    X = case (al_truthy(Ci) andalso
        (maps:get("cret", Ref, nil) =:= "u64") andalso
        (xa_be_leaf_rw_rt_sym(Ci) =:= "rt_w1d_u64_to_val") andalso
        (xa_list_len(xa_air_inst_args(Ci)) =:= 2) andalso
        (xa_be_leaf_rw_nuses(Ref, V) =:= 1)) of
        true -> xa_be_leaf_rw_arg(Ci, 1);
        false -> nil
    end,
    Xn = case al_truthy(X) of
        true -> xa_be_leaf_rw_vname(X);
        false -> nil
    end,
    Rp = maps:get("rp", Ref, nil),
    case ((Xn =:= nil orelse Xn =:= []) orelse
        (maps:is_key(Xn, Rp) andalso (not (maps:get(Xn, Rp, nil) =:= unsigned)))) of
        true -> fail;
        false ->
            xa_be_leaf_rw_dirty(
                xa_be_leaf_rw_log(
                    al_put(xa_be_leaf_rw_del_def(xa_be_leaf_rw_set_term(Ref, Bn, xa_air_mk_term("ret", [X], nil, nil)), V, r5), "rp", al_put(Rp, Xn, unsigned)),
                    [r5, Bn]
                )
            )
    end.

%% (R5u) Interval-proved fixnum lowering of `(= (dn val) (call.rt (sym rt_w1d_u64_to_val|rt_u64_to_val) x))`:
%% when `U(x) <= 2^60 - 1`, the fast path ALWAYS returns `(l.fix.word (l.shl x 3))` (or `(h.const (i u))` for an
%% immediate operand) without allocating (`rt_w1d_i64_to_val` stays hot per Section 3.4 / Test #5).
xa_be_leaf_rw_u64_box_sym_p(S) ->
    ((S =:= "rt_w1d_u64_to_val") orelse (S =:= "rt_u64_to_val")).

xa_be_leaf_rw_r5u(Ref, Dn) ->
    D = xa_be_leaf_rw_def(Ref, Dn),
    Ci = case (al_truthy(D) andalso (not (al_cdr(D) =:= param))) of
        true -> al_cdr(D);
        false -> nil
    end,
    Xo = case (al_truthy(Ci) andalso
        al_truthy(xa_be_leaf_rw_u64_box_sym_p(xa_be_leaf_rw_rt_sym(Ci))) andalso
        (xa_list_len(xa_air_inst_args(Ci)) =:= 2)) of
        true -> xa_be_leaf_rw_arg(Ci, 1);
        false -> nil
    end,
    Xn = case al_truthy(Xo) of
        true -> xa_be_leaf_rw_vname(Xo);
        false -> nil
    end,
    ImmU = case (al_truthy(Xo) andalso
        (is_list(Xo) andalso Xo =/= []) andalso
        (al_car(Xo) =:= 'imm-i') andalso
        is_number(al_nth(1, Xo))) of
        true -> al_cdr(xa_be_leaf_iv_word(al_nth(1, Xo)));
        false -> nil
    end,
    case ((not (ImmU =:= nil orelse ImmU =:= [])) andalso (ImmU =< 1152921504606846975)) of
        true -> R1 = xa_be_leaf_rw_repl_inst(
            Ref,
            al_car(D),
            Ci,
            xa_be_leaf_rw_mk(Dn, "val", "h.const", [['imm-i', ImmU]])
        ),
        xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(R1, [r5u, al_car(D), Dn, "call.rt"]));
        false -> case (not (al_truthy(Xn) andalso (xa_be_leaf_rw_ty(Ref, Xn) =:= "i64"))) of
            true -> fail;
            false -> Ra = xa_be_leaf_rw_an(Ref),
            Ref1 = al_car(Ra),
            An = al_cdr(Ra),
            Av = case (An =:= fail) of
                true -> nil;
                false -> xa_be_leaf_rw_av(An, al_car(D), Xo)
            end,
            case ((Av =:= nil orelse Av =:= []) orelse (xa_be_leaf_iv_uhi(Av) > 1152921504606846975)) of
                true -> fail;
                false ->
                    Fr = xa_be_leaf_rw_fresh(Ref1, (Dn ++ "_fx")),
                    Sh = al_car(Fr),
                    I1 = xa_be_leaf_rw_mk(Sh, "i64", "l.shl", [Xo, ['imm-i', 3]]),
                    I2 = xa_be_leaf_rw_mk(Dn, "val", "l.fix.word", [[var, Sh]]),
                    R1_1 = xa_be_leaf_rw_repl_inst_many(al_cdr(Fr), al_car(D), Ci, [I1, I2]),
                    xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(R1_1, [r5u, al_car(D), Dn, "call.rt"]))
            end
        end
    end.

%% Non-negative fixnum or static `u64` BigInt constant operand `(h.const ...)` -> `(imm-i s64)`, else nil.
xa_be_leaf_rw_u64_const(Ref, N) ->
    I = xa_be_leaf_rw_dop(Ref, N, "h.const"),
    A0 = case (al_truthy(I) andalso (xa_be_leaf_rw_dty(I) =:= "val")) of
        true -> xa_be_leaf_rw_arg(I, 0);
        false -> nil
    end,
    Bigs = maps:get("bigs", Ref, nil),
    case ((is_list(A0) andalso A0 =/= []) andalso
        (al_car(A0) =:= 'imm-i') andalso
        is_number(al_nth(1, A0)) andalso
        (al_nth(1, A0) >= 0) andalso
        (al_nth(1, A0) =< 1152921504606846975)) of
        true -> ['imm-i', al_nth(1, A0)];
        false -> case ((is_list(A0) andalso A0 =/= []) andalso
            (al_car(A0) =:= 'imm-data') andalso
            is_map(Bigs) andalso
            maps:is_key(al_str(al_nth(1, A0)), Bigs)) of
            true -> B = maps:get(al_str(al_nth(1, A0)), Bigs, nil),
            case (is_number(B) andalso (not is_float(B)) andalso (B >= 0) andalso (B =< 18446744073709551615)) of
                true -> ['imm-i', al_car(xa_be_leaf_iv_word(B))];
                false -> nil
            end;
            false -> nil
        end
    end.

%% Collect all fresh `u64` box calls `dn = (call.rt rt_w1d_u64_to_val|rt_u64_to_val xo)` (variable `i64` or immediate
%% `(imm-i s64)`) into map `dn -> xo`.
xa_be_leaf_rw_r5u64_boxes(Ref, Ns, M) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> M;
        false ->
            xa_be_leaf_rw_r5u64_boxes(
                Ref,
                al_cdr(Ns),
                xa_be_leaf_rw_r5u64_boxes_is(Ref, xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(Ref, al_car(Ns))), M)
            )
    end.

xa_be_leaf_rw_r5u64_boxes_is(Ref, Is, M) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> M;
        false ->
            I = al_car(Is),
            Xo = case (al_truthy(xa_be_leaf_rw_u64_box_sym_p(xa_be_leaf_rw_rt_sym(I))) andalso
                (xa_be_leaf_rw_dty(I) =:= "val") andalso
                (xa_list_len(xa_air_inst_args(I)) =:= 2)) of
                true -> xa_be_leaf_rw_arg(I, 1);
                false -> nil
            end,
            Nv = case (al_truthy(Xo) andalso
                al_truthy(xa_be_leaf_rw_vname(Xo)) andalso
                (xa_be_leaf_rw_ty(Ref, xa_be_leaf_rw_vname(Xo)) =:= "i64")) of
                true -> Xo;
                false -> case (al_truthy(Xo) andalso
                    (is_list(Xo) andalso Xo =/= []) andalso
                    (al_car(Xo) =:= 'imm-i') andalso
                    is_number(al_nth(1, Xo)) andalso
                    (not is_float(al_nth(1, Xo)))) of
                    true -> ['imm-i', al_car(xa_be_leaf_iv_word(al_nth(1, Xo)))];
                    false -> nil
                end
            end,
            xa_be_leaf_rw_r5u64_boxes_is(
                Ref,
                al_cdr(Is),
                case al_truthy(Nv) of
                    true -> al_put(M, xa_be_leaf_rw_d0(I), Nv);
                    false -> M
                end
            )
    end.

%% Canonical raw `i64` operand of an admitted `u64` value relative to network `cm` and box map `bm`, or nil.
xa_be_leaf_rw_r5u64_op(Ref, Cm, Bm, O) ->
    N = xa_be_leaf_rw_vname(O),
    case (N =:= nil orelse N =:= []) of
        true -> nil;
        false -> case (maps:is_key(N, Cm) andalso maps:is_key(N, Bm)) of
            true -> case al_truthy(xa_be_leaf_rw_vname(maps:get(N, Bm, nil))) of
                true -> maps:get(N, Bm, nil);
                false -> O
            end;
            false -> case maps:is_key(N, Cm) of
                true -> O;
                false -> xa_be_leaf_rw_u64_const(Ref, N)
            end
        end
    end.

%% Grow candidate `u64` network `cm` from boxes `bm`: adds `val` `l.select`s and non-entry `val` block params whose
%% every incoming value is in `cm` or a non-negative fixnum constant.
xa_be_leaf_rw_r5u64_seed(Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false -> xa_be_leaf_rw_r5u64_seed(al_cdr(Ks), al_put(M, al_car(Ks), box))
    end.

xa_be_leaf_rw_r5u64_grow(Ref, Bm, Cm) ->
    Cm1 = xa_be_leaf_rw_r5u64_grow_ns(Ref, Bm, maps:get("order", Ref, nil), Cm),
    case (al_len(Cm1) =:= al_len(Cm)) of
        true -> Cm;
        false -> xa_be_leaf_rw_r5u64_grow(Ref, Bm, Cm1)
    end.

xa_be_leaf_rw_r5u64_grow_ns(Ref, Bm, Ns, Cm) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> Cm;
        false ->
            Bn = al_car(Ns),
            B = xa_be_leaf_rw_blk(Ref, Bn),
            C1 = xa_be_leaf_rw_r5u64_grow_is(Ref, Bm, xa_be_leaf_rb_insts(B), Cm),
            C2 = case (Bn =:= al_car(maps:get("order", Ref, nil))) of
                true -> C1;
                false -> xa_be_leaf_rw_r5u64_grow_ps(Ref, Bm, xa_be_leaf_rb_params(B), 0, xa_be_leaf_rw_refs_to(Ref, Bn), C1)
            end,
            xa_be_leaf_rw_r5u64_grow_ns(Ref, Bm, al_cdr(Ns), C2)
    end.

xa_be_leaf_rw_r5u64_grow_is(Ref, Bm, Is, Cm) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> Cm;
        false -> case al_truthy(begin
            I = al_car(Is),
            case (xa_be_leaf_rw_op(I) =:= "l.select") of
                true ->
                    case (xa_be_leaf_rw_dty(I) =:= "val") of
                        true ->
                            case (not maps:is_key(xa_be_leaf_rw_d0(I), Cm)) of
                                true ->
                                    case al_truthy(xa_be_leaf_rw_r5u64_op(Ref, Cm, Bm, xa_be_leaf_rw_arg(I, 1))) of
                                        true ->
                                            xa_be_leaf_rw_r5u64_op(Ref, Cm, Bm, xa_be_leaf_rw_arg(I, 2));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end) of
            true -> xa_be_leaf_rw_r5u64_grow_is(Ref, Bm, al_cdr(Is), al_put(Cm, xa_be_leaf_rw_d0(al_car(Is)), sel));
            false -> xa_be_leaf_rw_r5u64_grow_is(Ref, Bm, al_cdr(Is), Cm)
        end
    end.

xa_be_leaf_rw_r5u64_grow_ps(Ref, Bm, Ps, J, Rs, Cm) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Cm;
        false -> case al_truthy(begin
            Pn = al_car(al_car(Ps)),
            case (is_list(Rs) andalso Rs =/= []) of
                true ->
                    case (al_str(xa_air_v_param_type(al_car(Ps))) =:= "val") of
                        true ->
                            case (not maps:is_key(Pn, Cm)) of
                                true ->
                                    case (xa_be_leaf_rw_nuses(Ref, Pn) > 0) of
                                        true ->
                                            xa_be_leaf_rw_r5u64_args_ok_p(Ref, Cm, Bm, Rs, J);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end) of
            true -> xa_be_leaf_rw_r5u64_grow_ps(
                Ref,
                Bm,
                al_cdr(Ps),
                al_wrap((J + 1)),
                Rs,
                al_put(Cm, al_car(al_car(Ps)), param)
            );
            false -> xa_be_leaf_rw_r5u64_grow_ps(Ref, Bm, al_cdr(Ps), al_wrap((J + 1)), Rs, Cm)
        end
    end.

xa_be_leaf_rw_r5u64_args_ok_p(Ref, Cm, Bm, Rs, J) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_leaf_rw_r5u64_op(Ref, Cm, Bm, al_nth(J, al_nth(2, al_car(Rs))))) of
            true -> xa_be_leaf_rw_r5u64_args_ok_p(Ref, Cm, Bm, al_cdr(Rs), J);
            false -> nil
        end
    end.

%% Match unsigned `< 0` comparison diamond headed by `hn` on `u64` carrier `v`: returns `(F C F_ref c tt w)` or nil.
xa_be_leaf_rw_u64_lt0_match(Ref, Hn, V) ->
    H = xa_be_leaf_rw_blk(Ref, Hn),
    Ta = case (al_truthy(H) andalso (xa_be_leaf_rw_top(H) =:= "br")) of
        true -> xa_air_term_args(xa_be_leaf_rb_term(H));
        false -> nil
    end,
    C = case al_truthy(Ta) of
        true -> xa_be_leaf_rw_vname(al_car(Ta));
        false -> nil
    end,
    Ci = xa_be_leaf_rw_dop(Ref, C, "l.eq"),
    Tt = case (al_truthy(Ci) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ci, 1), 0))) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ci, 0));
        false -> nil
    end,
    Ti = xa_be_leaf_rw_dop(Ref, Tt, "l.and"),
    W = case (al_truthy(Ti) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ti, 1), 7))) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ti, 0));
        false -> nil
    end,
    Fn = case al_truthy(Ta) of
        true -> al_nth(1, al_nth(1, Ta));
        false -> nil
    end,
    Cn = case al_truthy(Ta) of
        true -> al_nth(1, al_nth(2, Ta));
        false -> nil
    end,
    Fb = case al_truthy(Fn) of
        true -> xa_be_leaf_rw_blk(Ref, Fn);
        false -> nil
    end,
    Cb = case al_truthy(Cn) of
        true -> xa_be_leaf_rw_blk(Ref, Cn);
        false -> nil
    end,
    case (not (al_truthy(W) andalso
        al_truthy(xa_be_leaf_rw_word_of_p(Ref, W, V)) andalso
        al_truthy(Fb) andalso
        al_truthy(Cb) andalso
        (not (Fn =:= Cn)) andalso
        al_null(al_nth(2, al_nth(1, Ta))) andalso
        al_null(al_nth(2, al_nth(2, Ta))) andalso
        al_truthy(xa_be_leaf_rw_single_entry_p(Ref, Fn, Hn, 1)) andalso
        al_truthy(xa_be_leaf_rw_single_entry_p(Ref, Cn, Hn, 2)) andalso
        al_truthy(xa_be_leaf_rw_cold_p(Cb)) andalso
        al_truthy(xa_be_leaf_rw_local_defs_p(Ref, Fb)) andalso
        al_truthy(xa_be_leaf_rw_local_defs_p(Ref, Cb)) andalso
        (xa_be_leaf_rw_top(Fb) =:= "br") andalso
        (xa_be_leaf_rw_top(Cb) =:= "br"))) of
        true -> nil;
        false ->
            Fis = xa_be_leaf_rb_insts(Fb),
            Fta = xa_air_term_args(xa_be_leaf_rb_term(Fb)),
            Cis = xa_be_leaf_rb_insts(Cb),
            Cta = xa_air_term_args(xa_be_leaf_rb_term(Cb)),
            FOk = case (is_list(Fis) andalso Fis =/= []) of
                true ->
                    case al_null(al_cdr(Fis)) of
                        true ->
                            case (xa_be_leaf_rw_op(al_car(Fis)) =:= "l.lt") of
                                true ->
                                    case al_truthy(xa_be_leaf_rw_word_of_p(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(al_car(Fis), 0)), V)) of
                                        true ->
                                            case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(al_car(Fis), 1), 0)) of
                                                true ->
                                                    xa_be_leaf_rw_var_p(al_car(Fta), xa_be_leaf_rw_d0(al_car(Fis)));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            COk = case al_truthy(FOk) of
                true ->
                    case (al_nth(1, Fta) =:= al_nth(1, Cta)) of
                        true ->
                            case (al_nth(2, Fta) =:= al_nth(2, Cta)) of
                                true ->
                                    xa_be_leaf_rw_u64_lt0_cold_p(Ref, Cis, Cta, V);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            case al_truthy(COk) of
                true -> [Fn, Cn, al_nth(2, Fta), C, Tt, W];
                false -> nil
            end
    end.

xa_be_leaf_rw_u64_lt0_cold_p(Ref, Cis, Cta, V) ->
    N = xa_list_len(Cis),
    I0 = case (N =:= 3) of
        true -> al_nth(0, Cis);
        false -> case (N =:= 4) of
            true -> al_nth(1, Cis);
            false -> nil
        end
    end,
    I1 = case (N =:= 3) of
        true -> al_nth(1, Cis);
        false -> case (N =:= 4) of
            true -> al_nth(2, Cis);
            false -> nil
        end
    end,
    I2 = case (N =:= 3) of
        true -> al_nth(2, Cis);
        false -> case (N =:= 4) of
            true -> al_nth(3, Cis);
            false -> nil
        end
    end,
    Z = case (al_truthy(I0) andalso
        (xa_be_leaf_rw_rt_sym(I0) =:= "rt_b_lt") andalso
        (xa_list_len(xa_air_inst_args(I0)) =:= 3) andalso
        al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I0, 1), V))) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(I0, 2));
        false -> nil
    end,
    Zc = case al_truthy(Z) of
        true -> xa_be_leaf_rw_u64_const(Ref, Z);
        false -> nil
    end,
    C0Ok = ((N =:= 3) orelse ((N =:= 4) andalso (xa_be_leaf_rw_d0(al_nth(0, Cis)) =:= Z))),
    case al_truthy(Zc) of
        true ->
            case (al_nth(1, Zc) == 0) of
                true ->
                    case al_truthy(C0Ok) of
                        true ->
                            case (xa_be_leaf_rw_op(I1) =:= "l.val.bits") of
                                true ->
                                    case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I1, 0), xa_be_leaf_rw_d0(I0))) of
                                        true ->
                                            case (xa_be_leaf_rw_op(I2) =:= "l.ne") of
                                                true ->
                                                    case ((al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I2, 0), xa_be_leaf_rw_d0(I1))) andalso
                                                            al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(I2, 1), 7))) orelse
                                                        (al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I2, 1), xa_be_leaf_rw_d0(I1))) andalso
                                                            al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(I2, 0), 7)))) of
                                                        true ->
                                                            xa_be_leaf_rw_var_p(al_car(Cta), xa_be_leaf_rw_d0(I2));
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

%% Match positive-fixnum `rt_mod2` diamond headed by `hn` on `u64` carrier `v` under analysis `an`:
%% `hn` tests `((w_v | w_d) & 7) == 0` -> `(fn, cn)` where `fn` is either the fast `l.srem` block jumping to `jn`
%% (2-arm) OR a zero-test block `(br (l.ne wd 0) fn2 cn2)` preserved by `keep-w2` (3-arm, both `fn2` and cold `cn2`
%% jumping to `jn`), `d` proven positive fixnum (`Z(d) && lo(d) >= 8`) with W1 constant or W2 witness.
%% Returns `(dead-blks jn d k-or-nil c tt mv wv)` or nil.
xa_be_leaf_rw_u64_mod_match(Ref, An, Hn, V) ->
    H = xa_be_leaf_rw_blk(Ref, Hn),
    Ta = case (al_truthy(H) andalso (xa_be_leaf_rw_top(H) =:= "br")) of
        true -> xa_air_term_args(xa_be_leaf_rb_term(H));
        false -> nil
    end,
    C = case al_truthy(Ta) of
        true -> xa_be_leaf_rw_vname(al_car(Ta));
        false -> nil
    end,
    Ci = xa_be_leaf_rw_dop(Ref, C, "l.eq"),
    Tt = case (al_truthy(Ci) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ci, 1), 0))) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ci, 0));
        false -> nil
    end,
    Ti = xa_be_leaf_rw_dop(Ref, Tt, "l.and"),
    Mv = case (al_truthy(Ti) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ti, 1), 7))) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ti, 0));
        false -> nil
    end,
    Oi = xa_be_leaf_rw_dop(Ref, Mv, "l.or"),
    DirectP = case (Oi =:= nil orelse Oi =:= []) of
        true ->
            case al_truthy(Mv) of true -> xa_be_leaf_rw_word_of_p(Ref, Mv, V); false -> nil end;
        false -> nil
    end,
    Fn = case al_truthy(Ta) of
        true -> al_nth(1, al_nth(1, Ta));
        false -> nil
    end,
    Cn = case al_truthy(Ta) of
        true -> al_nth(1, al_nth(2, Ta));
        false -> nil
    end,
    Fb = case al_truthy(Fn) of
        true -> xa_be_leaf_rw_blk(Ref, Fn);
        false -> nil
    end,
    Cb = case al_truthy(Cn) of
        true -> xa_be_leaf_rw_blk(Ref, Cn);
        false -> nil
    end,
    case (not ((al_truthy(Oi) orelse al_truthy(DirectP)) andalso
        al_truthy(Fb) andalso
        al_truthy(Cb) andalso
        (not (Fn =:= Cn)) andalso
        al_null(al_nth(2, al_nth(1, Ta))) andalso
        al_null(al_nth(2, al_nth(2, Ta))) andalso
        al_truthy(xa_be_leaf_rw_single_entry_p(Ref, Fn, Hn, 1)) andalso
        al_truthy(xa_be_leaf_rw_single_entry_p(Ref, Cn, Hn, 2)) andalso
        al_truthy(xa_be_leaf_rw_cold_p(Cb)) andalso
        al_truthy(xa_be_leaf_rw_local_defs_p(Ref, Fb)) andalso
        al_truthy(xa_be_leaf_rw_local_defs_p(Ref, Cb)))) of
        true -> nil;
        false ->
            Call = xa_be_leaf_rw_u64_mod_cold(Ref, Cb, V),
            Dn = case al_truthy(Call) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Call, 2));
                false -> nil
            end,
            Jn = case al_truthy(Call) of
                true -> xa_be_leaf_rw_jump_tgt(xa_be_leaf_rb_term(Cb), xa_be_leaf_rw_d0(Call));
                false -> nil
            end,
            Jb = case al_truthy(Jn) of
                true -> xa_be_leaf_rw_blk(Ref, Jn);
                false -> nil
            end,
            O0 = case al_truthy(Oi) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Oi, 0));
                false -> nil
            end,
            O1 = case al_truthy(Oi) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Oi, 1));
                false -> nil
            end,
            Wv = case al_truthy(DirectP) of
                true -> Mv;
                false -> case (al_truthy(xa_be_leaf_rw_word_of_p(Ref, O0, V)) andalso
                    al_truthy(xa_be_leaf_rw_word_of_p(Ref, O1, Dn))) of
                    true -> O0;
                    false -> case (al_truthy(xa_be_leaf_rw_word_of_p(Ref, O1, V)) andalso
                        al_truthy(xa_be_leaf_rw_word_of_p(Ref, O0, Dn))) of
                        true -> O1;
                        false -> nil
                    end
                end
            end,
            Wd = case (not al_truthy(Wv)) of
                true -> nil;
                false -> case al_truthy(DirectP) of
                    true -> case xa_be_leaf_rw_u64_mod_find_wd(xa_be_leaf_rb_insts(H), Dn) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_be_leaf_rw_u64_mod_find_wd_dom(Ref, An, Hn, Dn)
                    end;
                    false -> case (Wv =:= O0) of
                        true -> O1;
                        false -> O0
                    end
                end
            end,
            Avd = case (al_truthy(Dn) andalso (not (An =:= fail))) of
                true -> xa_be_leaf_rw_av(An, Hn, [var, Dn]);
                false -> nil
            end,
            Dc = case al_truthy(Dn) of
                true -> xa_be_leaf_rw_u64_const(Ref, Dn);
                false -> nil
            end,
            Dk = case (al_truthy(Dc) andalso (al_nth(1, Dc) >= 1)) of
                true -> al_nth(1, Dc);
                false -> nil
            end,
            WitOk = case al_truthy(Avd) of
                true ->
                    case al_truthy(xa_be_leaf_iv_z(Avd)) of
                        true ->
                            ((xa_be_leaf_iv_lo(Avd) >= 8) andalso
                                ((not (Dk =:= nil orelse Dk =:= [])) orelse (not (Wd =:= nil orelse Wd =:= []))));
                        false -> nil
                    end;
                false -> nil
            end,
            Arms = case (al_truthy(Wv) andalso
                al_truthy(WitOk) andalso
                al_truthy(Jb) andalso
                (xa_list_len(xa_be_leaf_rb_params(Jb)) =:= 1)) of
                true -> xa_be_leaf_rw_u64_mod_arms(Ref, Fn, Fb, Cn, Jn, V, Dn, Dk);
                false -> nil
            end,
            case al_truthy(Arms) of
                true ->
                    [
                        Arms,
                        Jn,
                        Dn,
                        Dk,
                        C,
                        Tt,
                        case al_truthy(DirectP) of
                            true -> nil;
                            false -> Mv
                        end,
                        Wv
                    ];
                false -> nil
            end
    end.

xa_be_leaf_rw_u64_mod_find_wd(Is, Dn) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> nil;
        false -> case ((xa_be_leaf_rw_op(al_car(Is)) =:= "l.val.bits") andalso
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(al_car(Is), 0), Dn))) of
            true -> xa_be_leaf_rw_d0(al_car(Is));
            false -> xa_be_leaf_rw_u64_mod_find_wd(al_cdr(Is), Dn)
        end
    end.

%% Find an LICM-hoisted dominating `(l.val.bits dn)` with a W2 nonzero witness at `hn`, or nil.
xa_be_leaf_rw_u64_mod_find_wd_dom(Ref, An, Hn, Dn) ->
    Hbi = case ((An =:= fail) orelse (Dn =:= nil orelse Dn =:= [])) of
        true -> nil;
        false -> xa_be_leaf_iv_bidx(An, Hn)
    end,
    case (Hbi =:= nil orelse Hbi =:= []) of
        true -> nil;
        false ->
            xa_be_leaf_rw_u64_mod_fwd_loop(
                Ref,
                An,
                Hn,
                Hbi,
                maps:get("idom", An, nil),
                xa_be_leaf_rw_sites(Ref, Dn)
            )
    end.

xa_be_leaf_rw_u64_mod_fwd_loop(Ref, An, Hn, Hbi, Idom, Ss) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> nil;
        false ->
            S = al_car(Ss),
            I = al_nth(2, S),
            Dbi = xa_be_leaf_iv_bidx(An, al_nth(0, S)),
            W = case ((al_nth(1, S) =:= inst) andalso
                (xa_be_leaf_rw_op(I) =:= "l.val.bits") andalso
                al_truthy(Dbi) andalso
                al_truthy(xa_be_leaf_iv_dom_p(Idom, Dbi, Hbi))) of
                true -> xa_be_leaf_rw_d0(I);
                false -> nil
            end,
            case al_truthy(W) of
                true -> W;
                false -> xa_be_leaf_rw_u64_mod_fwd_loop(Ref, An, Hn, Hbi, Idom, al_cdr(Ss))
            end
    end.

%% Follow up to `fuel` single-entry pure 0-arg `jump` hops from `(cur . acc)` before matching the fast `l.srem` arm.
xa_be_leaf_rw_u64_mod_arms(Ref, Fn, Fb, Cn, Jn, V, Dn, Dk) ->
    xa_be_leaf_rw_u64_mod_hop(Ref, Fn, Fb, Cn, Jn, V, Dn, Dk, nil, 4).

xa_be_leaf_rw_u64_mod_hop(Ref, Fn, Fb, Cn, Jn, V, Dn, Dk, Trail, Fuel) ->
    Top = xa_be_leaf_rw_top(Fb),
    Jrefs = xa_list_len(xa_be_leaf_rw_refs_to(Ref, Jn)),
    case ((Top =:= "jump") andalso (Jrefs =:= 2)) of
        true -> Fta = xa_air_term_args(xa_be_leaf_rb_term(Fb)),
        Tgt = case ((is_list(Fta) andalso Fta =/= []) andalso
            al_pairp(al_car(Fta)) andalso
            (al_car(al_car(Fta)) =:= 'blk-ref')) of
            true -> al_nth(1, al_car(Fta));
            false -> nil
        end,
        Targs = case al_truthy(Tgt) of
            true -> al_nth(2, al_car(Fta));
            false -> nil
        end,
        case ((Tgt =:= Jn) andalso (xa_list_len(Targs) =:= 1)) of
            true -> Fm = xa_be_leaf_rw_u64_mod_fast_eq(Ref, al_car(Targs), V, Dn, Dk),
            case (al_truthy(Fm) andalso
                al_truthy(xa_be_leaf_rw_u64_mod_fast_ok_p(xa_be_leaf_rb_insts(Fb), al_cdr(Fm)))) of
                true -> xa_append_fast(lists:reverse(al_cons(Fn, Trail)), [Cn]);
                false -> nil
            end;
            false -> case (al_truthy(Tgt) andalso
                (Targs =:= nil orelse Targs =:= []) andalso
                (Fuel > 0) andalso
                (not (Tgt =:= Cn)) andalso
                (not al_truthy(member(Tgt, Trail))) andalso
                al_truthy(xa_be_leaf_rw_single_entry_p(Ref, Tgt, Fn, 0)) andalso
                al_truthy(xa_be_leaf_rw_all_pure_p(xa_be_leaf_rb_insts(Fb))) andalso
                al_truthy(xa_be_leaf_rw_local_defs_p(Ref, Fb))) of
                true -> Tb = xa_be_leaf_rw_blk(Ref, Tgt),
                case (al_truthy(Tb) andalso
                    (not al_truthy(xa_be_leaf_rw_cold_p(Tb))) andalso
                    al_truthy(xa_be_leaf_rw_local_defs_p(Ref, Tb))) of
                    true -> xa_be_leaf_rw_u64_mod_hop(Ref, Tgt, Tb, Cn, Jn, V, Dn, Dk, al_cons(Fn, Trail), al_wrap((Fuel - 1)));
                    false -> nil
                end;
                false -> nil
            end
        end;
        false -> case ((Top =:= "br") andalso
            (Jrefs =:= 3) andalso
            al_truthy(xa_be_leaf_rw_all_pure_p(xa_be_leaf_rb_insts(Fb)))) of
            true -> Fta_1 = xa_air_term_args(xa_be_leaf_rb_term(Fb)),
            C2v = case (is_list(Fta_1) andalso Fta_1 =/= []) of
                true -> xa_be_leaf_rw_vname(al_car(Fta_1));
                false -> nil
            end,
            C2i = xa_be_leaf_rw_dop(Ref, C2v, "l.ne"),
            NzOk = case al_truthy(C2i) of
                true ->
                    case case al_truthy(xa_be_leaf_rw_word_of_p(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(C2i, 0)), Dn)) of
                        true ->
                            xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(C2i, 1), 0);
                        false -> nil
                    end of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case al_truthy(xa_be_leaf_rw_word_of_p(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(C2i, 1)), Dn)) of
                                true ->
                                    xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(C2i, 0), 0);
                                false -> nil
                            end
                    end;
                false -> nil
            end,
            F2 = al_nth(1, al_nth(1, Fta_1)),
            C2 = al_nth(1, al_nth(2, Fta_1)),
            Fb2 = xa_be_leaf_rw_blk(Ref, F2),
            Cb2 = xa_be_leaf_rw_blk(Ref, C2),
            K2 = case (al_truthy(NzOk) andalso al_truthy(Cb2) andalso al_truthy(xa_be_leaf_rw_cold_p(Cb2))) of
                true -> xa_be_leaf_rw_u64_mod_cold(Ref, Cb2, V);
                false -> nil
            end,
            Fchain = case (al_truthy(K2) andalso
                al_truthy(Fb2) andalso
                (not al_truthy(xa_be_leaf_rw_cold_p(Fb2))) andalso
                (not (F2 =:= C2)) andalso
                (not (C2 =:= Cn)) andalso
                al_null(al_nth(2, al_nth(1, Fta_1))) andalso
                al_null(al_nth(2, al_nth(2, Fta_1))) andalso
                al_truthy(xa_be_leaf_rw_single_entry_p(Ref, F2, Fn, 1)) andalso
                al_truthy(xa_be_leaf_rw_single_entry_p(Ref, C2, Fn, 2)) andalso
                al_truthy(xa_be_leaf_rw_local_defs_p(Ref, Fb2)) andalso
                al_truthy(xa_be_leaf_rw_local_defs_p(Ref, Cb2)) andalso
                (xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(K2, 2)) =:= Dn) andalso
                (xa_be_leaf_rw_jump_tgt(xa_be_leaf_rb_term(Cb2), xa_be_leaf_rw_d0(K2)) =:= Jn)) of
                true -> xa_be_leaf_rw_u64_mod_fchain(Ref, F2, Fb2, Cn, C2, Jn, V, Dn, Dk, nil, 4);
                false -> nil
            end,
            case al_truthy(Fchain) of
                true -> xa_append_fast(lists:reverse(al_cons(Fn, Trail)), xa_append_fast(Fchain, [Cn, C2]));
                false -> nil
            end;
            false -> nil
        end
    end.

%% Follow up to `fuel` single-entry pure 0-arg jump hops on the 3-arm inner fast branch and verify exact mod equivalence.
xa_be_leaf_rw_u64_mod_fchain(Ref, Fn, Fb, Cn, C2, Jn, V, Dn, Dk, Trail, Fuel) ->
    case (not (xa_be_leaf_rw_top(Fb) =:= "jump")) of
        true -> nil;
        false ->
            Fta = xa_air_term_args(xa_be_leaf_rb_term(Fb)),
            Tgt = case ((is_list(Fta) andalso Fta =/= []) andalso
                al_pairp(al_car(Fta)) andalso
                (al_car(al_car(Fta)) =:= 'blk-ref')) of
                true -> al_nth(1, al_car(Fta));
                false -> nil
            end,
            Targs = case al_truthy(Tgt) of
                true -> al_nth(2, al_car(Fta));
                false -> nil
            end,
            case ((Tgt =:= Jn) andalso (xa_list_len(Targs) =:= 1)) of
                true -> Fm = xa_be_leaf_rw_u64_mod_fast_eq(Ref, al_car(Targs), V, Dn, Dk),
                case (al_truthy(Fm) andalso
                    al_truthy(xa_be_leaf_rw_u64_mod_fast_ok_p(xa_be_leaf_rb_insts(Fb), al_cdr(Fm)))) of
                    true -> lists:reverse(al_cons(Fn, Trail));
                    false -> nil
                end;
                false -> case (al_truthy(Tgt) andalso
                    (Targs =:= nil orelse Targs =:= []) andalso
                    (Fuel > 0) andalso
                    (not (Tgt =:= Cn)) andalso
                    (not (Tgt =:= C2)) andalso
                    (not al_truthy(member(Tgt, Trail))) andalso
                    al_truthy(xa_be_leaf_rw_single_entry_p(Ref, Tgt, Fn, 0)) andalso
                    al_truthy(xa_be_leaf_rw_all_pure_p(xa_be_leaf_rb_insts(Fb))) andalso
                    al_truthy(xa_be_leaf_rw_local_defs_p(Ref, Fb))) of
                    true -> Tb = xa_be_leaf_rw_blk(Ref, Tgt),
                    case (al_truthy(Tb) andalso
                        (not al_truthy(xa_be_leaf_rw_cold_p(Tb))) andalso
                        al_truthy(xa_be_leaf_rw_local_defs_p(Ref, Tb))) of
                        true ->
                            xa_be_leaf_rw_u64_mod_fchain(
                                Ref,
                                Tgt,
                                Tb,
                                Cn,
                                C2,
                                Jn,
                                V,
                                Dn,
                                Dk,
                                al_cons(Fn, Trail),
                                al_wrap((Fuel - 1))
                            );
                        false -> nil
                    end;
                    false -> nil
                end
            end
    end.

xa_be_leaf_rw_u64_mod_cold(Ref, Cb, V) ->
    Cis = xa_be_leaf_rb_insts(Cb),
    case ((is_list(Cis) andalso Cis =/= []) andalso
        al_null(al_cdr(Cis)) andalso
        (xa_be_leaf_rw_rt_sym(al_car(Cis)) =:= "rt_mod2") andalso
        (xa_list_len(xa_air_inst_args(al_car(Cis))) =:= 3) andalso
        al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(al_car(Cis), 1), V))) of
        true -> al_car(Cis);
        false -> case ((is_list(Cis) andalso Cis =/= []) andalso
            al_pairp(al_cdr(Cis)) andalso
            al_null(al_cdr(al_cdr(Cis))) andalso
            (xa_be_leaf_rw_rt_sym(al_nth(1, Cis)) =:= "rt_mod2") andalso
            (xa_list_len(xa_air_inst_args(al_nth(1, Cis))) =:= 3) andalso
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(al_nth(1, Cis), 1), V)) andalso
            al_truthy(xa_be_leaf_rw_u64_const(Ref, xa_be_leaf_rw_d0(al_car(Cis)))) andalso
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(al_nth(1, Cis), 2), xa_be_leaf_rw_d0(al_car(Cis))))) of
            true -> al_nth(1, Cis);
            false -> nil
        end
    end.

%% Verify every instruction in the fast mod arm is pure or the single matched `l.srem` destination `srem-nm`.
xa_be_leaf_rw_u64_mod_fast_ok_p(Is, SremNm) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_leaf_rw_pure_p(al_car(Is))) of
            true -> xa_be_leaf_rw_u64_mod_fast_ok_p(al_cdr(Is), SremNm);
            false -> case (al_truthy(SremNm) andalso
                (xa_be_leaf_rw_op(al_car(Is)) =:= "l.srem") andalso
                (xa_be_leaf_rw_d0(al_car(Is)) =:= SremNm)) of
                true -> xa_be_leaf_rw_u64_mod_fast_ok_p(al_cdr(Is), SremNm);
                false -> nil
            end
        end
    end.

%% True when operand o unboxes fixnum carrier nm via `(l.sar w 3)` on a word of nm.
xa_be_leaf_rw_u64_mod_unbox_p(Ref, O, Nm) ->
    Si = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(O), "l.sar"),
    case al_truthy(Si) of
        true ->
            case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Si, 1), 3)) of
                true ->
                    xa_be_leaf_rw_word_of_p(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Si, 0)), Nm);
                false -> nil
            end;
        false -> nil
    end.

%% True when operand o is the exact unboxed divisor for `(dn, dk)`: `(l.sar wd 3)` or constant `dk`.
xa_be_leaf_rw_u64_mod_div_op_p(Ref, O, Dn, Dk) ->
    case xa_be_leaf_rw_u64_mod_unbox_p(Ref, O, Dn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not (Dk =:= nil orelse Dk =:= [])) of
                true ->
                    xa_be_leaf_rw_u64_mod_immk_p(Ref, O, Dk);
                false -> nil
            end
    end.

%% Return the signed 64-bit immediate value of operand o, or nil.
xa_be_leaf_rw_u64_mod_imm(O) ->
    W = xa_be_leaf_iv_immw(O),
    case al_truthy(W) of
        true -> al_car(W);
        false -> nil
    end.

%% True when `flr` matches `rem + adj` for constant or variable positive-divisor floored-mod sign adjustment.
xa_be_leaf_rw_u64_mod_adj_p(Ref, Rem, Adj, Dn, Dk) ->
    Ai = xa_be_leaf_rw_dop(Ref, Adj, "l.and"),
    A0 = case al_truthy(Ai) of
        true -> xa_be_leaf_rw_arg(Ai, 0);
        false -> nil
    end,
    A1 = case al_truthy(Ai) of
        true -> xa_be_leaf_rw_arg(Ai, 1);
        false -> nil
    end,
    case (Ai =:= nil orelse Ai =:= []) of
        true -> nil;
        false ->
            case case al_truthy(xa_be_leaf_rw_u64_mod_div_op_p(Ref, A1, Dn, Dk)) of
                true ->
                    xa_be_leaf_rw_u64_mod_mask_p(Ref, xa_be_leaf_rw_vname(A0), Rem, A1, Dn, Dk);
                false -> nil
            end of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_truthy(xa_be_leaf_rw_u64_mod_div_op_p(Ref, A0, Dn, Dk)) of
                        true ->
                            xa_be_leaf_rw_u64_mod_mask_p(Ref, xa_be_leaf_rw_vname(A1), Rem, A0, Dn, Dk);
                        false -> nil
                    end
            end
    end.

%% True when `mn` is the constant-divisor mask `(l.sar rem 63)` or variable-divisor mask `(((rem ^ sign) - sign) >> 63)`
%% (accepting both `(l.sar bu 63)` and `-O2`-folded `(l.sar wd 63)` since `sign(wd >> 3) == sign(wd)`).
xa_be_leaf_rw_u64_mod_mask_p(Ref, Mn, Rem, Bu, Dn, Dk) ->
    Mi = xa_be_leaf_rw_dop(Ref, Mn, "l.sar"),
    case (not (al_truthy(Mi) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Mi, 1), 63)))) of
        true -> nil;
        false ->
            Src = xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Mi, 0)),
            Di = xa_be_leaf_rw_dop(Ref, Src, "l.sub"),
            Flp = case al_truthy(Di) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Di, 0));
                false -> nil
            end,
            Sgn = case al_truthy(Di) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Di, 1));
                false -> nil
            end,
            Fi = xa_be_leaf_rw_dop(Ref, Flp, "l.xor"),
            Si = xa_be_leaf_rw_dop(Ref, Sgn, "l.sar"),
            case (Src =:= Rem) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_truthy(Fi) of
                        true ->
                            case al_truthy(Si) of
                                true ->
                                    case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Si, 1), 63)) of
                                        true ->
                                            case ((xa_be_leaf_rw_arg(Si, 0) =:= Bu) orelse
                                                al_truthy(xa_be_leaf_rw_word_of_p(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Si, 0)), Dn))) of
                                                true ->
                                                    case case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Fi, 0), Rem)) of
                                                        true ->
                                                            xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Fi, 1), Sgn);
                                                        false -> nil
                                                    end of
                                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                        _ ->
                                                            case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Fi, 1), Rem)) of
                                                                true ->
                                                                    xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Fi, 0), Sgn);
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
                    end
            end
    end.

%% Strip optional floored-mod sign adjustment from `flrn`, returning the underlying truncated-remainder SSA name.
xa_be_leaf_rw_u64_mod_unfloor(Ref, Flrn, Dn, Dk) ->
    Ai = xa_be_leaf_rw_dop(Ref, Flrn, "l.add"),
    case (Ai =:= nil orelse Ai =:= []) of
        true -> Flrn;
        false ->
            N0 = xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ai, 0)),
            N1 = xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ai, 1)),
            case (al_truthy(N0) andalso
                al_truthy(N1) andalso
                al_truthy(xa_be_leaf_rw_u64_mod_adj_p(Ref, N0, N1, Dn, Dk))) of
                true -> N0;
                false -> case (al_truthy(N0) andalso
                    al_truthy(N1) andalso
                    al_truthy(xa_be_leaf_rw_u64_mod_adj_p(Ref, N1, N0, Dn, Dk))) of
                    true -> N1;
                    false -> Flrn
                end
            end
    end.

%% True when `qd` matches the `-O2` power-of-2 strength-reduced quotient `q << p` for `au srem dk` (`dk = 2^p >= 2`).
xa_be_leaf_rw_u64_mod_sr_pow2_p(Ref, Qd, Au, Dk) ->
    Sh = xa_be_leaf_rw_dop(Ref, Qd, "l.shl"),
    P = case al_truthy(Sh) of
        true -> xa_be_leaf_iv_shcnt(xa_be_leaf_rw_arg(Sh, 1));
        false -> nil
    end,
    Qi = case (al_truthy(P) andalso (P >= 1) andalso (P =< 59) andalso (Dk == xa_be_leaf_iv_pow2(P))) of
        true -> xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Sh, 0)), "l.sar");
        false -> nil
    end,
    Ai = case (al_truthy(Qi) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Qi, 1), P))) of
        true -> xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Qi, 0)), "l.add");
        false -> nil
    end,
    Bias = case (Ai =:= nil orelse Ai =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Ai, 0), Au)) of
            true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ai, 1));
            false -> case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Ai, 1), Au)) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ai, 0));
                false -> nil
            end
        end
    end,
    Bi = xa_be_leaf_rw_dop(Ref, Bias, "l.shr"),
    case (Bi =:= nil orelse Bi =:= []) of
        true -> nil;
        false -> case (P =:= 1) of
            true -> case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Bi, 0), Au)) of
                true ->
                    xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Bi, 1), 63);
                false -> nil
            end;
            false -> Si = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Bi, 0)), "l.sar"),
            case al_truthy(Si) of
                true ->
                    case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Bi, 1), al_wrap((64 - P)))) of
                        true ->
                            case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Si, 0), Au)) of
                                true ->
                                    xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Si, 1), 63);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% True when `qd` matches the `-O2` signed Granlund-Montgomery strength-reduced `q * dk` for `0 <= au <= 2^60 - 1`.
xa_be_leaf_rw_u64_mod_sr_gm_p(Ref, Qd, Au, Dk) ->
    Mi = xa_be_leaf_rw_dop(Ref, Qd, "l.mul"),
    Q = case (Mi =:= nil orelse Mi =:= []) of
        true -> xa_be_leaf_rw_u64_mod_shlk_q(Ref, Qd, Dk);
        false -> case al_truthy(xa_be_leaf_rw_u64_mod_immk_p(Ref, xa_be_leaf_rw_arg(Mi, 1), Dk)) of
            true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Mi, 0));
            false -> case al_truthy(xa_be_leaf_rw_u64_mod_immk_p(Ref, xa_be_leaf_rw_arg(Mi, 0), Dk)) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Mi, 1));
                false -> nil
            end
        end
    end,
    Qi = xa_be_leaf_rw_dop(Ref, Q, "l.add"),
    V2 = case al_truthy(Qi) of
        true -> xa_be_leaf_rw_u64_mod_gm_strip_sgn(Ref, xa_be_leaf_rw_arg(Qi, 0), xa_be_leaf_rw_arg(Qi, 1), Au);
        false -> nil
    end,
    Si = xa_be_leaf_rw_dop(Ref, V2, "l.sar"),
    S = case al_truthy(Si) of
        true -> xa_be_leaf_iv_shcnt(xa_be_leaf_rw_arg(Si, 1));
        false -> 0
    end,
    V1 = case (al_truthy(Si) andalso (not (S =:= nil orelse S =:= [])) andalso (S >= 1)) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Si, 0));
        false -> V2
    end,
    Shn = case (al_truthy(Si) andalso (not (S =:= nil orelse S =:= [])) andalso (S >= 1)) of
        true -> S;
        false -> 0
    end,
    Ai = xa_be_leaf_rw_dop(Ref, V1, "l.add"),
    T0 = case (Ai =:= nil orelse Ai =:= []) of
        true -> V1;
        false -> case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Ai, 1), Au)) of
            true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ai, 0));
            false -> case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Ai, 0), Au)) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ai, 1));
                false -> nil
            end
        end
    end,
    AddP = ((not (Ai =:= nil orelse Ai =:= [])) andalso (not (T0 =:= nil orelse T0 =:= []))),
    Hi = xa_be_leaf_rw_dop(Ref, T0, "l.mulh"),
    Ms = case (Hi =:= nil orelse Hi =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Hi, 0), Au)) of
            true -> xa_be_leaf_rw_u64_mod_imm(xa_be_leaf_rw_arg(Hi, 1));
            false -> case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Hi, 1), Au)) of
                true -> xa_be_leaf_rw_u64_mod_imm(xa_be_leaf_rw_arg(Hi, 0));
                false -> nil
            end
        end
    end,
    case ((not (Ms =:= nil orelse Ms =:= [])) andalso (AddP =:= (Ms < 0))) of
        true ->
            M = case al_truthy(AddP) of
                true -> (Ms + xa_be_leaf_iv_p64());
                false -> Ms
            end,
            P = xa_be_leaf_iv_pow2(al_wrap((64 + Shn))),
            Md = (M * Dk),
            ((M > 0) andalso
                (Md >= P) andalso
                (((xa_be_leaf_iv_fdiv(1152921504606846975, Dk) * (Md - P)) + ((Dk - 1) * M)) < P));
        false -> nil
    end.

%% True when operand o is the constant dk: `(imm-i dk)` or an `-O2` wide-constant materialization `(l.add (i dk) (i 0))`.
xa_be_leaf_rw_u64_mod_immk_p(Ref, O, Dk) ->
    case xa_be_leaf_rw_imm_p(O, Dk) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                Ci = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(O), "l.add"),
                case al_truthy(Ci) of
                    true ->
                        case case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ci, 0), Dk)) of
                            true ->
                                xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ci, 1), 0);
                            false -> nil
                        end of
                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                            _ ->
                                case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ci, 1), Dk)) of
                                    true ->
                                        xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ci, 0), 0);
                                    false -> nil
                                end
                        end;
                    false -> nil
                end
            end
    end.

%% Quotient q of `-O2` strength-reduced `q * dk`: `(l.sub (l.shl q k) q)` for `dk = 2^k - 1` or `(l.add (l.shl q k) q)` for `dk = 2^k + 1`.
xa_be_leaf_rw_u64_mod_shlk_q(Ref, Qd, Dk) ->
    Si = xa_be_leaf_rw_dop(Ref, Qd, "l.sub"),
    Ai = case al_truthy(Si) of
        true -> nil;
        false -> xa_be_leaf_rw_dop(Ref, Qd, "l.add")
    end,
    case al_truthy(Si) of
        true -> Sh = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Si, 0)), "l.shl"),
        K = case al_truthy(Sh) of
            true -> xa_be_leaf_iv_shcnt(xa_be_leaf_rw_arg(Sh, 1));
            false -> nil
        end,
        Q = case al_truthy(Sh) of
            true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Sh, 0));
            false -> nil
        end,
        case (al_truthy(K) andalso
            al_truthy(Q) andalso
            (K >= 2) andalso
            (K =< 60) andalso
            (Dk == (xa_be_leaf_iv_pow2(K) - 1)) andalso
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(Si, 1), Q))) of
            true -> Q;
            false -> nil
        end;
        false -> case al_truthy(Ai) of
            true -> S0 = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ai, 0)), "l.shl"),
            S1 = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ai, 1)), "l.shl"),
            Sh_1 = case al_truthy(S0) of
                true -> S0;
                false -> S1
            end,
            Oth = case al_truthy(S0) of
                true -> xa_be_leaf_rw_arg(Ai, 1);
                false -> xa_be_leaf_rw_arg(Ai, 0)
            end,
            K_1 = case al_truthy(Sh_1) of
                true -> xa_be_leaf_iv_shcnt(xa_be_leaf_rw_arg(Sh_1, 1));
                false -> nil
            end,
            Q_1 = case al_truthy(Sh_1) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Sh_1, 0));
                false -> nil
            end,
            case (al_truthy(K_1) andalso
                al_truthy(Q_1) andalso
                (K_1 >= 1) andalso
                (K_1 =< 59) andalso
                (Dk == (xa_be_leaf_iv_pow2(K_1) + 1)) andalso
                al_truthy(xa_be_leaf_rw_var_p(Oth, Q_1))) of
                true -> Q_1;
                false -> nil
            end;
            false -> nil
        end
    end.

%% Strip `+ (l.shr au 63)` from `(l.add o0 o1)` (either order), returning the sibling var name or nil.
xa_be_leaf_rw_u64_mod_gm_strip_sgn(Ref, O0, O1, Au) ->
    I0 = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(O0), "l.shr"),
    I1 = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(O1), "l.shr"),
    case (al_truthy(I1) andalso
        al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I1, 0), Au)) andalso
        al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(I1, 1), 63))) of
        true -> xa_be_leaf_rw_vname(O0);
        false -> case (al_truthy(I0) andalso
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I0, 0), Au)) andalso
            al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(I0, 1), 63))) of
            true -> xa_be_leaf_rw_vname(O1);
            false -> nil
        end
    end.

%% Strictly verify fast-arm join operand `arg0` computes exact reboxed `(v mod d)` for non-negative fixnum `v` and
%% positive fixnum `(dn, dk)`: returns `(t . srem-name-or-nil)` or nil.
xa_be_leaf_rw_u64_mod_fast_eq(Ref, Arg0, V, Dn, Dk) ->
    Rv = xa_be_leaf_rw_vname(Arg0),
    Fwi = xa_be_leaf_rw_dop(Ref, Rv, "l.fix.word"),
    Hc = case al_truthy(Fwi) of
        true -> nil;
        false -> xa_be_leaf_rw_u64_const(Ref, Rv)
    end,
    case (Rv =:= nil orelse Rv =:= []) of
        true -> nil;
        false -> case ((not (Dk =:= nil orelse Dk =:= [])) andalso
            (Dk == 1) andalso
            ((al_truthy(Fwi) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Fwi, 0), 0))) orelse
                (al_truthy(Hc) andalso (al_nth(1, Hc) == 0)))) of
            true -> [true];
            false -> case (Fwi =:= nil orelse Fwi =:= []) of
                true -> nil;
                false -> Fwn = xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Fwi, 0)),
                P2Ok = case (not (Dk =:= nil orelse Dk =:= [])) of
                    true ->
                        case (Dk >= 2) of
                            true ->
                                case (xa_be_leaf_iv_bcm((Dk - 1), 0) == (Dk - 1)) of
                                    true ->
                                        begin
                                            Andi = xa_be_leaf_rw_dop(Ref, Fwn, "l.and"),
                                            Msk = (8 * (Dk - 1)),
                                            case al_truthy(Andi) of
                                                true ->
                                                    case case al_truthy(xa_be_leaf_rw_word_of_p(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Andi, 0)), V)) of
                                                        true ->
                                                            xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Andi, 1), Msk);
                                                        false -> nil
                                                    end of
                                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                        _ ->
                                                            case al_truthy(xa_be_leaf_rw_word_of_p(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Andi, 1)), V)) of
                                                                true ->
                                                                    xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Andi, 0), Msk);
                                                                false -> nil
                                                            end
                                                    end;
                                                false -> nil
                                            end
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end,
                Shi = case al_truthy(P2Ok) of
                    true -> nil;
                    false -> xa_be_leaf_rw_dop(Ref, Fwn, "l.shl")
                end,
                Flrn = case (al_truthy(Shi) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Shi, 1), 3))) of
                    true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Shi, 0));
                    false -> nil
                end,
                Remn = case al_truthy(Flrn) of
                    true -> xa_be_leaf_rw_u64_mod_unfloor(Ref, Flrn, Dn, Dk);
                    false -> nil
                end,
                Sri = xa_be_leaf_rw_dop(Ref, Remn, "l.srem"),
                Subi = case al_truthy(Sri) of
                    true -> nil;
                    false -> xa_be_leaf_rw_dop(Ref, Remn, "l.sub")
                end,
                case al_truthy(P2Ok) of
                    true -> [true];
                    false -> case (al_truthy(Sri) andalso
                        al_truthy(xa_be_leaf_rw_u64_mod_unbox_p(Ref, xa_be_leaf_rw_arg(Sri, 0), V)) andalso
                        al_truthy(xa_be_leaf_rw_u64_mod_div_op_p(Ref, xa_be_leaf_rw_arg(Sri, 1), Dn, Dk))) of
                        true -> al_cons(true, Remn);
                        false -> case (al_truthy(Subi) andalso
                            (not (Dk =:= nil orelse Dk =:= [])) andalso
                            (Dk >= 2) andalso
                            al_truthy(xa_be_leaf_rw_u64_mod_unbox_p(Ref, xa_be_leaf_rw_arg(Subi, 0), V)) andalso
                            al_truthy(begin
                                Au = xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Subi, 0)),
                                Qd = xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Subi, 1)),
                                case al_truthy(Au) of
                                    true ->
                                        case al_truthy(Qd) of
                                            true ->
                                                case xa_be_leaf_rw_u64_mod_sr_pow2_p(Ref, Qd, Au, Dk) of
                                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                    _ ->
                                                        xa_be_leaf_rw_u64_mod_sr_gm_p(Ref, Qd, Au, Dk)
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                            end)) of
                            true -> [true];
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Prune candidate `u64` network `cm` to the greatest closed subset whose every member has only admitted producers and
%% consumers (R4, bare `rt_w1d_val_to_low_u64`, exempt `int` guard, unsigned `< 0`, positive `rt_mod2`, `ret -> u64`,
%% admitted params/selects).
xa_be_leaf_rw_r5u64_prune(Ref, An, Bm, Cm) ->
    Cm1 = xa_be_leaf_rw_r5u64_keep(Ref, An, Bm, Cm, maps:keys(Cm), #{}),
    case (al_len(Cm1) =:= al_len(Cm)) of
        true -> Cm;
        false -> xa_be_leaf_rw_r5u64_prune(Ref, An, Bm, Cm1)
    end.

%% True when returning `u64` carrier `v` under C `-> u64` does not conflict with an existing `'signed` `rp` on its raw word.
xa_be_leaf_rw_r5u64_ret_ok_p(Ref, Bm, V) ->
    Rp = maps:get("rp", Ref, nil),
    Rn = case (maps:is_key(V, Bm) andalso al_truthy(xa_be_leaf_rw_vname(maps:get(V, Bm, nil)))) of
        true -> xa_be_leaf_rw_vname(maps:get(V, Bm, nil));
        false -> V
    end,
    ((maps:get("cret", Ref, nil) =:= "u64") andalso
        ((Rn =:= nil orelse Rn =:= []) orelse
            (not maps:is_key(Rn, Rp)) orelse
            (maps:get(Rn, Rp, nil) =:= unsigned))).

xa_be_leaf_rw_r5u64_keep(Ref, An, Bm, Cm, Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            V = al_car(Ks),
            xa_be_leaf_rw_r5u64_keep(
                Ref,
                An,
                Bm,
                Cm,
                al_cdr(Ks),
                case (al_truthy(xa_be_leaf_rw_r5u64_prod_ok_p(Ref, Bm, Cm, V)) andalso
                    al_truthy(xa_be_leaf_rw_r5u64_uses_ok_p(Ref, An, Bm, Cm, V, xa_be_leaf_rw_sites(Ref, V)))) of
                    true -> al_put(Acc, V, maps:get(V, Cm, nil));
                    false -> Acc
                end
            )
    end.

xa_be_leaf_rw_r5u64_prod_ok_p(Ref, Bm, Cm, V) ->
    K = maps:get(V, Cm, nil),
    D = xa_be_leaf_rw_def(Ref, V),
    case (K =:= box) of
        true -> case al_truthy(D) of true -> maps:is_key(V, Bm); false -> nil end;
        false -> case (D =:= nil orelse D =:= []) of
            true -> nil;
            false -> case (K =:= param) of
                true -> B = xa_be_leaf_rw_blk(Ref, al_car(D)),
                J = xa_be_leaf_rw_pidx(xa_be_leaf_rb_params(B), V, 0),
                case al_truthy(J) of
                    true ->
                        xa_be_leaf_rw_r5u64_args_ok_p(Ref, Cm, Bm, xa_be_leaf_rw_refs_to(Ref, al_car(D)), J);
                    false -> nil
                end;
                false -> case al_truthy(xa_be_leaf_rw_r5u64_op(Ref, Cm, Bm, xa_be_leaf_rw_arg(al_cdr(D), 1))) of
                    true ->
                        xa_be_leaf_rw_r5u64_op(Ref, Cm, Bm, xa_be_leaf_rw_arg(al_cdr(D), 2));
                    false -> nil
                end
            end
        end
    end.

xa_be_leaf_rw_r5u64_uses_ok_p(Ref, An, Bm, Cm, V, Ss) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> true;
        false ->
            S = al_car(Ss),
            Bn = al_nth(0, S),
            I = al_nth(2, S),
            Op = case (al_nth(1, S) =:= inst) of
                true -> xa_be_leaf_rw_op(I);
                false -> ""
            end,
            Rsym = case (al_nth(1, S) =:= inst) of
                true -> xa_be_leaf_rw_rt_sym(I);
                false -> ""
            end,
            Ks = maps:keys(Cm),
            case al_truthy(case al_truthy(xa_be_leaf_rw_edge_site_p(Ref, S, V, Ks)) of
                true -> true;
                false -> case ((Op =:= "l.select") andalso
                    maps:is_key(xa_be_leaf_rw_d0(I), Cm) andalso
                    (not al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I, 0), V)))) of
                    true -> true;
                    false -> case ((al_nth(1, S) =:= term) andalso
                        (al_str(xa_air_term_op(I)) =:= "ret") andalso
                        al_truthy(xa_be_leaf_rw_r5u64_ret_ok_p(Ref, Bm, V))) of
                        true -> true;
                        false -> case (Rsym =:= "rt_w1d_val_to_low_u64") of
                            true -> true;
                            false -> case (Rsym =:= "rt_b_lt") of
                                true -> Prs = xa_be_leaf_rw_refs_to(Ref, Bn),
                                ((is_list(Prs) andalso Prs =/= []) andalso
                                    al_null(al_cdr(Prs)) andalso
                                    (not al_null(xa_be_leaf_rw_u64_lt0_match(Ref, al_nth(0, al_car(Prs)), V))));
                                false -> case (Rsym =:= "rt_mod2") of
                                    true -> Prs_1 = xa_be_leaf_rw_refs_to(Ref, Bn),
                                    case (is_list(Prs_1) andalso Prs_1 =/= []) of
                                        true ->
                                            case al_null(al_cdr(Prs_1)) of
                                                true ->
                                                    begin
                                                        P0 = al_nth(0, al_car(Prs_1)),
                                                        Prs2 = xa_be_leaf_rw_refs_to(Ref, P0),
                                                        ((not al_null(xa_be_leaf_rw_u64_mod_match(Ref, An, P0, V))) orelse
                                                            ((is_list(Prs2) andalso Prs2 =/= []) andalso
                                                                al_null(al_cdr(Prs2)) andalso
                                                                (not al_null(xa_be_leaf_rw_u64_mod_match(Ref, An, al_nth(0, al_car(Prs2)), V)))))
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                    false -> case (Op =:= "l.val.bits") of
                                        true -> xa_be_leaf_rw_r5u64_w_ok_p(
                                            Ref,
                                            An,
                                            V,
                                            xa_be_leaf_rw_d0(I),
                                            xa_be_leaf_rw_sites(Ref, xa_be_leaf_rw_d0(I))
                                        );
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end
            end) of
                true ->
                    xa_be_leaf_rw_r5u64_uses_ok_p(Ref, An, Bm, Cm, V, al_cdr(Ss));
                false -> nil
            end
    end.

%% Verify every use of `w = (l.val.bits v)` is strictly consumed by a matched R4, lt0, mod, or `int`-guard rewrite.
xa_be_leaf_rw_r5u64_w_ok_p(Ref, An, V, W, Ss) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> true;
        false -> case al_truthy(begin
            S = al_car(Ss),
            Bn = al_nth(0, S),
            I = al_nth(2, S),
            Op = case (al_nth(1, S) =:= inst) of
                true -> xa_be_leaf_rw_op(I);
                false -> ""
            end,
            case case (Op =:= "l.sar") of
                true ->
                    case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I, 0), W)) of
                        true ->
                            case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(I, 1), 3)) of
                                true ->
                                    xa_be_leaf_rw_r5u64_sar_ok_p(Ref, An, V, Bn);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case case (Op =:= "l.lt") of
                        true ->
                            case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I, 0), W)) of
                                true ->
                                    case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(I, 1), 0)) of
                                        true ->
                                            xa_be_leaf_rw_r5u64_lt_ok_p(Ref, V, Bn);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case case (Op =:= "l.and") of
                                true ->
                                    case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I, 0), W)) of
                                        true ->
                                            case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(I, 1), 7)) of
                                                true ->
                                                    xa_be_leaf_rw_r5u64_tag_ok_p(Ref, An, V, W, xa_be_leaf_rw_d0(I));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case case (Op =:= "l.and") of
                                        true ->
                                            case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I, 0), W)) of
                                                true ->
                                                    xa_be_leaf_rw_r5u64_mod_blk_p(Ref, An, V, Bn, Bn, 5);
                                                false -> nil
                                            end;
                                        false -> nil
                                    end of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case (Op =:= "l.or") of
                                                true ->
                                                    xa_be_leaf_rw_r5u64_or_mod_p(Ref, An, V, xa_be_leaf_rw_d0(I));
                                                false -> nil
                                            end
                                    end
                            end
                    end
            end
        end) of
            true -> xa_be_leaf_rw_r5u64_w_ok_p(Ref, An, V, W, al_cdr(Ss));
            false -> nil
        end
    end.

%% True when `bn` sits inside the fast arm of a matched R4 diamond or positive-divisor `u64-mod-match` on `v`.
xa_be_leaf_rw_r5u64_sar_ok_p(Ref, An, V, Bn) ->
    Prs = xa_be_leaf_rw_refs_to(Ref, Bn),
    case (is_list(Prs) andalso Prs =/= []) of
        true ->
            case al_null(al_cdr(Prs)) of
                true ->
                    begin
                        M4 = xa_be_leaf_rw_r4_match(Ref, al_nth(0, al_car(Prs)), V),
                        case case al_truthy(M4) of true -> (al_nth(0, M4) =:= Bn); false -> nil end of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                xa_be_leaf_rw_r5u64_mod_blk_p(Ref, An, V, Bn, Bn, 5)
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Walk up to `fuel` single-predecessor hops from `cur` to confirm `bn` is in `dead-blks` of a matched `u64-mod-match`.
xa_be_leaf_rw_r5u64_mod_blk_p(Ref, An, V, Bn, Cur, Fuel) ->
    case (Fuel =< 0) of
        true -> nil;
        false ->
            Prs = xa_be_leaf_rw_refs_to(Ref, Cur),
            case (not ((is_list(Prs) andalso Prs =/= []) andalso al_null(al_cdr(Prs)))) of
                true -> nil;
                false ->
                    P0 = al_nth(0, al_car(Prs)),
                    Mm = xa_be_leaf_rw_u64_mod_match(Ref, An, P0, V),
                    case (al_truthy(Mm) andalso al_truthy(member(Bn, al_nth(0, Mm)))) of
                        true -> true;
                        false -> xa_be_leaf_rw_r5u64_mod_blk_p(Ref, An, V, Bn, P0, al_wrap((Fuel - 1)))
                    end
            end
    end.

%% True when `bn` is the fast arm of a matched `u64-lt0-match` on `v`.
xa_be_leaf_rw_r5u64_lt_ok_p(Ref, V, Bn) ->
    Prs = xa_be_leaf_rw_refs_to(Ref, Bn),
    case (is_list(Prs) andalso Prs =/= []) of
        true ->
            case al_null(al_cdr(Prs)) of
                true ->
                    begin
                        M = xa_be_leaf_rw_u64_lt0_match(Ref, al_nth(0, al_car(Prs)), V),
                        case al_truthy(M) of true -> (al_nth(0, M) =:= Bn); false -> nil end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when every use of tag `tn = (l.and w 7)` is `(l.eq tn 0|6)` feeding ONLY matched guard / lt0 / mod / R4 `br`s.
xa_be_leaf_rw_r5u64_tag_ok_p(Ref, An, V, W, Tn) ->
    xa_be_leaf_rw_r5u64_tag_ss_p(Ref, An, V, W, Tn, xa_be_leaf_rw_sites(Ref, Tn)).

xa_be_leaf_rw_r5u64_tag_ss_p(Ref, An, V, W, Tn, Ss) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> true;
        false ->
            S = al_car(Ss),
            I = al_nth(2, S),
            Ok = case (al_nth(1, S) =:= inst) of
                true ->
                    case (xa_be_leaf_rw_op(I) =:= "l.eq") of
                        true ->
                            case al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I, 0), Tn)) of
                                true ->
                                    case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(I, 1), 0)) of
                                        true -> xa_be_leaf_rw_r5u64_eq0_brs_p(Ref, An, V, W, xa_be_leaf_rw_sites(Ref, xa_be_leaf_rw_d0(I)));
                                        false -> case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(I, 1), 6)) of
                                            true -> xa_be_leaf_rw_r5u64_eq6_brs_p(Ref, W, xa_be_leaf_rw_sites(Ref, xa_be_leaf_rw_d0(I)));
                                            false -> nil
                                        end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            case al_truthy(Ok) of
                true ->
                    xa_be_leaf_rw_r5u64_tag_ss_p(Ref, An, V, W, Tn, al_cdr(Ss));
                false -> nil
            end
    end.

xa_be_leaf_rw_r5u64_eq0_brs_p(Ref, An, V, W, Ss) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> true;
        false ->
            S = al_car(Ss),
            Hn = al_nth(0, S),
            Tm = al_nth(2, S),
            case (al_nth(1, S) =:= term) of
                true ->
                    case (al_str(xa_air_term_op(Tm)) =:= "br") of
                        true ->
                            case ((not al_null(xa_be_leaf_rw_int_guard_at(Ref, Hn, W))) orelse
                                (not al_null(xa_be_leaf_rw_u64_lt0_match(Ref, Hn, V))) orelse
                                (not al_null(xa_be_leaf_rw_u64_mod_match(Ref, An, Hn, V))) orelse
                                (not al_null(xa_be_leaf_rw_r4_match(Ref, Hn, V)))) of
                                true ->
                                    xa_be_leaf_rw_r5u64_eq0_brs_p(Ref, An, V, W, al_cdr(Ss));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

xa_be_leaf_rw_r5u64_eq6_brs_p(Ref, W, Ss) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> true;
        false ->
            S = al_car(Ss),
            N1 = al_nth(0, S),
            Tm = al_nth(2, S),
            Prs = xa_be_leaf_rw_refs_to(Ref, N1),
            G = case ((is_list(Prs) andalso Prs =/= []) andalso al_null(al_cdr(Prs))) of
                true -> xa_be_leaf_rw_int_guard_at(Ref, al_nth(0, al_car(Prs)), W);
                false -> nil
            end,
            case (al_nth(1, S) =:= term) of
                true ->
                    case (al_str(xa_air_term_op(Tm)) =:= "br") of
                        true ->
                            case al_truthy(G) of
                                true ->
                                    case (al_nth(1, G) =:= N1) of
                                        true ->
                                            xa_be_leaf_rw_r5u64_eq6_brs_p(Ref, W, al_cdr(Ss));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

xa_be_leaf_rw_r5u64_or_mod_p(Ref, An, V, Ov) ->
    Ss = xa_be_leaf_rw_sites(Ref, Ov),
    Ti = case ((is_list(Ss) andalso Ss =/= []) andalso
        al_null(al_cdr(Ss)) andalso
        (al_nth(1, al_car(Ss)) =:= inst) andalso
        (xa_be_leaf_rw_op(al_nth(2, al_car(Ss))) =:= "l.and") andalso
        al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(al_nth(2, al_car(Ss)), 1), 7))) of
        true -> xa_be_leaf_rw_d0(al_nth(2, al_car(Ss)));
        false -> nil
    end,
    Cs = case al_truthy(Ti) of
        true -> xa_be_leaf_rw_sites(Ref, Ti);
        false -> nil
    end,
    Ci = case ((is_list(Cs) andalso Cs =/= []) andalso
        al_null(al_cdr(Cs)) andalso
        (al_nth(1, al_car(Cs)) =:= inst) andalso
        (xa_be_leaf_rw_op(al_nth(2, al_car(Cs))) =:= "l.eq") andalso
        al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(al_nth(2, al_car(Cs)), 1), 0))) of
        true -> xa_be_leaf_rw_d0(al_nth(2, al_car(Cs)));
        false -> nil
    end,
    Bs = case al_truthy(Ci) of
        true -> xa_be_leaf_rw_sites(Ref, Ci);
        false -> nil
    end,
    ((is_list(Bs) andalso Bs =/= []) andalso
        al_null(al_cdr(Bs)) andalso
        (al_nth(1, al_car(Bs)) =:= term) andalso
        (not al_null(xa_be_leaf_rw_u64_mod_match(Ref, An, al_nth(0, al_car(Bs)), V)))).

%% Apply all consumer rewrites for `v` in `cm`: exempt `int` guards, unsigned `< 0` diamonds, positive `rt_mod2`
%% diamonds, R4 `rt_w1d_val_to_low_u64` diamonds, and bare `rt_w1d_val_to_low_u64` calls.
xa_be_leaf_rw_r5u64_consumers(Ref, An, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Ref;
        false ->
            R1 = xa_be_leaf_rw_r5u64_cons_v(Ref, An, al_car(Ks)),
            case (R1 =:= fail) of
                true -> fail;
                false -> xa_be_leaf_rw_r5u64_consumers(R1, An, al_cdr(Ks))
            end
    end.

xa_be_leaf_rw_r5u64_cons_v(Ref, An, V) ->
    Ws = xa_be_leaf_rw_r5u64_words(xa_be_leaf_rw_sites(Ref, V), nil),
    Gs = xa_be_leaf_rw_r5u64_guards(Ref, Ws, nil),
    R1 = xa_be_leaf_rw_fold_guards(Ref, Gs),
    R2 = xa_be_leaf_rw_r5u64_lt0s(R1, V, maps:get("order", R1, nil)),
    R3 = xa_be_leaf_rw_r5u64_mods(R2, An, V, maps:get("order", R2, nil)),
    R4 = case (R3 =:= fail) of
        true -> fail;
        false ->
            xa_be_leaf_rw_collapse_q(
                R3,
                V,
                xa_be_leaf_rw_diamond_heads(R3, V, maps:get("order", R3, nil), nil, nil)
            )
    end,
    R5 = case (R4 =:= fail) of
        true -> fail;
        false -> xa_be_leaf_rw_r5u64_bare_unbox(R4, V, xa_be_leaf_rw_sites(R4, V))
    end,
    case (R5 =:= fail) of
        true -> fail;
        false ->
            Ts = xa_be_leaf_rw_r5u64_wtags(R5, Ws, nil),
            Sw = xa_append_fast(xa_be_leaf_rw_tag_eqs(R5, Ts, nil), xa_append_fast(Ts, Ws)),
            xa_be_leaf_rw_sweep(R5, Sw)
    end.

xa_be_leaf_rw_r5u64_words(Ss, Acc) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> Acc;
        false -> case ((al_nth(1, al_car(Ss)) =:= inst) andalso
            (xa_be_leaf_rw_op(al_nth(2, al_car(Ss))) =:= "l.val.bits")) of
            true -> xa_be_leaf_rw_r5u64_words(al_cdr(Ss), al_cons(xa_be_leaf_rw_d0(al_nth(2, al_car(Ss))), Acc));
            false -> xa_be_leaf_rw_r5u64_words(al_cdr(Ss), Acc)
        end
    end.

xa_be_leaf_rw_r5u64_guards(Ref, Ws, Acc) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> Acc;
        false ->
            G = xa_be_leaf_rw_int_guard(Ref, al_car(Ws)),
            xa_be_leaf_rw_r5u64_guards(
                Ref,
                al_cdr(Ws),
                case (al_truthy(G) andalso (not al_truthy(xa_air_attr_has_key_p(Acc, al_nth(0, G))))) of
                    true -> al_cons(G, Acc);
                    false -> Acc
                end
            )
    end.

xa_be_leaf_rw_r5u64_lt0s(Ref, V, Ns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> Ref;
        false ->
            M = xa_be_leaf_rw_u64_lt0_match(Ref, al_car(Ns), V),
            case (M =:= nil orelse M =:= []) of
                true -> xa_be_leaf_rw_r5u64_lt0s(Ref, V, al_cdr(Ns));
                false ->
                    R1 = xa_be_leaf_rw_set_term(Ref, al_car(Ns), xa_air_mk_term("jump", [al_nth(2, M)], nil, nil)),
                    R2 = xa_be_leaf_rw_sweep(xa_be_leaf_rw_prune(R1), [al_nth(3, M), al_nth(4, M), al_nth(5, M)]),
                    xa_be_leaf_rw_r5u64_lt0s(xa_be_leaf_rw_log(R2, [r5u64lt0, al_car(Ns)]), V, al_cdr(Ns))
            end
    end.

%% Dominating hoisted unboxed divisor `(l.sar (l.val.bits dn) 3)` live at `hn`, or nil.
xa_be_leaf_rw_r5u64_hdiv(Ref, An, Hbi, Idom, Ws, Sars, Dblks) ->
    case (is_list(Sars) andalso Sars =/= []) of
        true -> S = al_car(Sars),
        Bn = al_nth(0, S),
        I = al_nth(2, S),
        Bi = xa_be_leaf_iv_bidx(An, Bn),
        case ((al_nth(1, S) =:= inst) andalso
            (xa_be_leaf_rw_op(I) =:= "l.sar") andalso
            al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(I, 1), 3)) andalso
            (not al_truthy(member(Bn, Dblks))) andalso
            al_truthy(Bi) andalso
            al_truthy(xa_be_leaf_iv_dom_p(Idom, Bi, Hbi))) of
            true -> xa_be_leaf_rw_d0(I);
            false -> xa_be_leaf_rw_r5u64_hdiv(Ref, An, Hbi, Idom, Ws, al_cdr(Sars), Dblks)
        end;
        false -> case (Ws =:= nil orelse Ws =:= []) of
            true -> nil;
            false -> S_1 = al_car(Ws),
            I_1 = al_nth(2, S_1),
            xa_be_leaf_rw_r5u64_hdiv(
                Ref,
                An,
                Hbi,
                Idom,
                al_cdr(Ws),
                case ((al_nth(1, S_1) =:= inst) andalso (xa_be_leaf_rw_op(I_1) =:= "l.val.bits")) of
                    true -> xa_be_leaf_rw_sites(Ref, xa_be_leaf_rw_d0(I_1));
                    false -> nil
                end,
                Dblks
            )
        end
    end.

xa_be_leaf_rw_r5u64_mods(Ref, An, V, Ns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> Ref;
        false ->
            M = xa_be_leaf_rw_u64_mod_match(Ref, An, al_car(Ns), V),
            case (M =:= nil orelse M =:= []) of
                true -> xa_be_leaf_rw_r5u64_mods(Ref, An, V, al_cdr(Ns));
                false ->
                    Hn = al_car(Ns),
                    Hb = xa_be_leaf_rw_blk(Ref, Hn),
                    Dblks = al_nth(0, M),
                    Jn = al_nth(1, M),
                    Dn = al_nth(2, M),
                    Dk = al_nth(3, M),
                    Hbi = case (Dk =:= nil orelse Dk =:= []) of
                        true -> xa_be_leaf_iv_bidx(An, Hn);
                        false -> nil
                    end,
                    Hdiv = case al_truthy(Hbi) of
                        true ->
                            xa_be_leaf_rw_r5u64_hdiv(
                                Ref,
                                An,
                                Hbi,
                                maps:get("idom", An, nil),
                                xa_be_leaf_rw_sites(Ref, Dn),
                                nil,
                                Dblks
                            );
                        false -> nil
                    end,
                    Fr = xa_be_leaf_rw_freshes(
                        Ref,
                        [(Hn ++ "_umw"), (Hn ++ "_umd"), (Hn ++ "_umr"), (Hn ++ "_ums"), (Hn ++ "_umf")],
                        nil
                    ),
                    Dw = al_nth(0, al_car(Fr)),
                    Di = al_nth(1, al_car(Fr)),
                    Rm = al_nth(2, al_car(Fr)),
                    Sh = al_nth(3, al_car(Fr)),
                    Fx = al_nth(4, al_car(Fr)),
                    AddIs = case (not (Dk =:= nil orelse Dk =:= [])) of
                        true -> [
                            xa_be_leaf_rw_mk(Rm, "i64", "l.urem", [[var, V], ['imm-i', Dk]]),
                            xa_be_leaf_rw_mk(Sh, "i64", "l.shl", [[var, Rm], ['imm-i', 3]]),
                            xa_be_leaf_rw_mk(Fx, "val", "l.fix.word", [[var, Sh]])
                        ];
                        false -> case al_truthy(Hdiv) of
                            true -> [
                                xa_be_leaf_rw_mk(Rm, "i64", "l.urem", [[var, V], [var, Hdiv]]),
                                xa_be_leaf_rw_mk(Sh, "i64", "l.shl", [[var, Rm], ['imm-i', 3]]),
                                xa_be_leaf_rw_mk(Fx, "val", "l.fix.word", [[var, Sh]])
                            ];
                            false -> [
                                xa_be_leaf_rw_mk(Dw, "i64", "l.val.bits", [[var, Dn]]),
                                xa_be_leaf_rw_mk(Di, "i64", "l.sar", [[var, Dw], ['imm-i', 3]]),
                                xa_be_leaf_rw_mk(Rm, "i64", "l.urem", [[var, V], [var, Di]]),
                                xa_be_leaf_rw_mk(Sh, "i64", "l.shl", [[var, Rm], ['imm-i', 3]]),
                                xa_be_leaf_rw_mk(Fx, "val", "l.fix.word", [[var, Sh]])
                            ]
                        end
                    end,
                    R1 = xa_be_leaf_rw_put_blk(
                        al_cdr(Fr),
                        xa_be_leaf_rb_mk(
                            Hn,
                            xa_be_leaf_rb_params(Hb),
                            xa_append_fast(xa_be_leaf_rb_insts(Hb), AddIs),
                            xa_air_mk_term("jump", [['blk-ref', Jn, [[var, Fx]]]], nil, nil),
                            xa_be_leaf_rb_attrs(Hb)
                        )
                    ),
                    R2 = xa_be_leaf_rw_sweep(xa_be_leaf_rw_rm_blks(R1, Dblks), xa_be_leaf_rw_r5u64_mods_sw(M)),
                    xa_be_leaf_rw_r5u64_mods(
                        xa_be_leaf_rw_log(R2, [r5u64add, Hn, Rm, "l.urem", add]),
                        An,
                        V,
                        al_cdr(Ns)
                    )
            end
    end.

xa_be_leaf_rw_r5u64_mods_sw(M) ->
    Base = [al_nth(4, M), al_nth(5, M), al_nth(7, M)],
    case al_truthy(al_nth(6, M)) of
        true -> al_cons(al_nth(6, M), Base);
        false -> Base
    end.

xa_be_leaf_rw_r5u64_bare_unbox(Ref, V, Ss) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> Ref;
        false ->
            S = al_car(Ss),
            I = al_nth(2, S),
            case ((al_nth(1, S) =:= inst) andalso
                (xa_be_leaf_rw_rt_sym(I) =:= "rt_w1d_val_to_low_u64") andalso
                (xa_list_len(xa_air_inst_args(I)) =:= 2) andalso
                al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I, 1), V))) of
                true ->
                    Dn = xa_be_leaf_rw_d0(I),
                    xa_be_leaf_rw_r5u64_bare_unbox(
                        xa_be_leaf_rw_del_def(xa_be_leaf_rw_subst(Ref, Dn, [var, V]), Dn, r5u64),
                        V,
                        al_cdr(Ss)
                    );
                false -> xa_be_leaf_rw_r5u64_bare_unbox(Ref, V, al_cdr(Ss))
            end
    end.

xa_be_leaf_rw_r5u64_wtags(Ref, Ws, Acc) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> Acc;
        false ->
            xa_be_leaf_rw_r5u64_wtags(
                Ref,
                al_cdr(Ws),
                xa_be_leaf_rw_r5u64_wt_sites(xa_be_leaf_rw_sites(Ref, al_car(Ws)), Acc)
            )
    end.

xa_be_leaf_rw_r5u64_wt_sites(Ss, Acc) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> Acc;
        false -> case ((al_nth(1, al_car(Ss)) =:= inst) andalso
            ((xa_be_leaf_rw_op(al_nth(2, al_car(Ss))) =:= "l.and") orelse
                (xa_be_leaf_rw_op(al_nth(2, al_car(Ss))) =:= "l.or"))) of
            true -> xa_be_leaf_rw_r5u64_wt_sites(al_cdr(Ss), al_cons(xa_be_leaf_rw_d0(al_nth(2, al_car(Ss))), Acc));
            false -> xa_be_leaf_rw_r5u64_wt_sites(al_cdr(Ss), Acc)
        end
    end.

%% Rewrite non-negative `h.const` edge args into `cm` params, retype `cm` params/selects to `i64`, and substitute/delete boxes.
xa_be_leaf_rw_r5u64_edges(Ref, Cm, Bm, Ns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> Ref;
        false ->
            Bn = al_car(Ns),
            Tm = xa_be_leaf_rb_term(xa_be_leaf_rw_blk(Ref, Bn)),
            Ntm = xa_air_mk_term(
                xa_air_term_op(Tm),
                xa_be_leaf_rw_r5u64_eops(Ref, Cm, Bm, xa_air_term_args(Tm), nil),
                xa_air_term_src(Tm),
                xa_air_term_attrs(Tm)
            ),
            xa_be_leaf_rw_r5u64_edges(xa_be_leaf_rw_set_term(Ref, Bn, Ntm), Cm, Bm, al_cdr(Ns))
    end.

xa_be_leaf_rw_r5u64_eops(Ref, Cm, Bm, Os, Acc) ->
    case (Os =:= nil orelse Os =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_car(Os)) andalso (al_car(al_car(Os)) =:= 'blk-ref')) of
            true -> B = xa_be_leaf_rw_blk(Ref, al_nth(1, al_car(Os))),
            xa_be_leaf_rw_r5u64_eops(
                Ref,
                Cm,
                Bm,
                al_cdr(Os),
                al_cons([
                    'blk-ref',
                    al_nth(1, al_car(Os)),
                    xa_be_leaf_rw_r5u64_eargs(Ref, Cm, Bm, al_nth(2, al_car(Os)), xa_be_leaf_rb_params(B), nil)
                ], Acc)
            );
            false -> case (al_pairp(al_car(Os)) andalso
                (al_car(al_car(Os)) =:= 'sw-arm') andalso
                al_pairp(al_nth(2, al_car(Os))) andalso
                (al_car(al_nth(2, al_car(Os))) =:= 'blk-ref')) of
                true -> Br = al_nth(2, al_car(Os)),
                B_1 = xa_be_leaf_rw_blk(Ref, al_nth(1, Br)),
                xa_be_leaf_rw_r5u64_eops(
                    Ref,
                    Cm,
                    Bm,
                    al_cdr(Os),
                    al_cons([
                        'sw-arm',
                        al_nth(1, al_car(Os)),
                        [
                            'blk-ref',
                            al_nth(1, Br),
                            xa_be_leaf_rw_r5u64_eargs(Ref, Cm, Bm, al_nth(2, Br), xa_be_leaf_rb_params(B_1), nil)
                        ]
                    ], Acc)
                );
                false -> xa_be_leaf_rw_r5u64_eops(Ref, Cm, Bm, al_cdr(Os), al_cons(al_car(Os), Acc))
            end
        end
    end.

xa_be_leaf_rw_r5u64_eargs(Ref, Cm, Bm, As, Ps, Acc) ->
    case ((As =:= nil orelse As =:= []) orelse (Ps =:= nil orelse Ps =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(As),
            Pn = al_car(al_car(Ps)),
            Na = case maps:is_key(Pn, Cm) of
                true ->
                    C = xa_be_leaf_rw_r5u64_op(Ref, Cm, Bm, A),
                    case al_truthy(C) of
                        true -> C;
                        false -> A
                    end;
                false -> A
            end,
            xa_be_leaf_rw_r5u64_eargs(Ref, Cm, Bm, al_cdr(As), al_cdr(Ps), al_cons(Na, Acc))
    end.

xa_be_leaf_rw_r5u64_retype(Ref, Cm, Bm, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Ref;
        false ->
            V = al_car(Ks),
            K = maps:get(al_car(Ks), Cm, nil),
            xa_be_leaf_rw_r5u64_retype(
                case (K =:= param) of
                    true -> xa_be_leaf_rw_retype_param(Ref, V, "i64");
                    false -> case (K =:= sel) of
                        true -> Si = xa_be_leaf_rw_dinst(Ref, V),
                        xa_be_leaf_rw_retype_dst(
                            Ref,
                            V,
                            "i64",
                            [
                                xa_be_leaf_rw_arg(Si, 0),
                                xa_be_leaf_rw_r5u64_op(Ref, Cm, Bm, xa_be_leaf_rw_arg(Si, 1)),
                                xa_be_leaf_rw_r5u64_op(Ref, Cm, Bm, xa_be_leaf_rw_arg(Si, 2))
                            ]
                        );
                        false -> Ref
                    end
                end,
                Cm,
                Bm,
                al_cdr(Ks)
            )
    end.

xa_be_leaf_rw_r5u64_del_boxes(Ref, Cm, Bm, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Ref;
        false ->
            V = al_car(Ks),
            D = xa_be_leaf_rw_def(Ref, V),
            case ((maps:get(V, Cm, nil) =:= box) andalso al_truthy(D) andalso (not (al_cdr(D) =:= param))) of
                true ->
                    Xo = maps:get(V, Bm, nil),
                    case al_truthy(xa_be_leaf_rw_vname(Xo)) of
                        true ->
                            xa_be_leaf_rw_r5u64_del_boxes(
                                xa_be_leaf_rw_del_def(xa_be_leaf_rw_subst(Ref, V, Xo), V, r5u64),
                                Cm,
                                Bm,
                                al_cdr(Ks)
                            );
                        false ->
                            Ni = xa_be_leaf_rw_mk(V, "i64", "l.add", [Xo, ['imm-i', 0]]),
                            R1 = xa_be_leaf_rw_log(
                                xa_be_leaf_rw_repl_inst(Ref, al_car(D), al_cdr(D), Ni),
                                [r5u64, al_car(D), V, "call.rt"]
                            ),
                            xa_be_leaf_rw_r5u64_del_boxes(R1, Cm, Bm, al_cdr(Ks))
                    end;
                false -> xa_be_leaf_rw_r5u64_del_boxes(Ref, Cm, Bm, al_cdr(Ks))
            end
    end.

xa_be_leaf_rw_r5u64_rp(Rp, Cm, Bm, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Rp;
        false ->
            V = al_car(Ks),
            K = maps:get(V, Cm, nil),
            Rn = case ((K =:= box) andalso al_truthy(xa_be_leaf_rw_vname(maps:get(V, Bm, nil)))) of
                true -> xa_be_leaf_rw_vname(maps:get(V, Bm, nil));
                false -> V
            end,
            xa_be_leaf_rw_r5u64_rp(
                case (al_truthy(Rn) andalso (not maps:is_key(Rn, Rp))) of
                    true -> al_put(Rp, Rn, unsigned);
                    false -> Rp
                end,
                Cm,
                Bm,
                al_cdr(Ks)
            )
    end.

%% (R5u64) Promote the maximal closed network of `rt_w1d_u64_to_val`/`rt_u64_to_val` boxes, `val` block parameters,
%% and `val` selects whose every use is an R4 `rt_w1d_val_to_low_u64` diamond, bare `rt_w1d_val_to_low_u64`, exempt
%% `int` guard, unsigned `< 0` diamond, positive-fixnum `rt_mod2` diamond (with W1/W2 witness), or C `-> u64` `ret`.
xa_be_leaf_rw_r5u64(Ref) ->
    Bm = xa_be_leaf_rw_r5u64_boxes(Ref, maps:get("order", Ref, nil), #{}),
    case (al_len(Bm) =:= 0) of
        true -> fail;
        false ->
            Ra = xa_be_leaf_rw_an(Ref),
            Ref1 = al_car(Ra),
            An = al_cdr(Ra),
            Cm0 = xa_be_leaf_rw_r5u64_grow(Ref1, Bm, xa_be_leaf_rw_r5u64_seed(maps:keys(Bm), #{})),
            Cm = case (An =:= fail) of
                true -> #{};
                false -> xa_be_leaf_rw_r5u64_prune(Ref1, An, Bm, Cm0)
            end,
            case (al_len(Cm) =:= 0) of
                true -> fail;
                false ->
                    Ks = maps:keys(Cm),
                    R1 = xa_be_leaf_rw_r5u64_consumers(Ref1, An, Ks),
                    R2 = case (R1 =:= fail) of
                        true -> fail;
                        false -> xa_be_leaf_rw_r5u64_edges(R1, Cm, Bm, maps:get("order", R1, nil))
                    end,
                    R3 = case (R2 =:= fail) of
                        true -> fail;
                        false -> xa_be_leaf_rw_r5u64_retype(R2, Cm, Bm, Ks)
                    end,
                    C3 = case (not (R3 =:= fail)) of true -> xa_be_leaf_rw_closure_empty_p(R3, Ks); false -> nil end,
                    R4 = case al_truthy(C3) of
                        true -> xa_be_leaf_rw_r5u64_del_boxes(R3, Cm, Bm, Ks);
                        false -> fail
                    end,
                    case ((R4 =:= fail) orelse
                        (not al_truthy(xa_be_leaf_rw_closure_empty_p(R4, xa_be_leaf_rw_f64_live(R4, Ks))))) of
                        true -> fail;
                        false ->
                            xa_be_leaf_rw_dirty(
                                xa_be_leaf_rw_log(
                                    al_put(R4, "rp", xa_be_leaf_rw_r5u64_rp(maps:get("rp", R4, nil), Cm, Bm, Ks)),
                                    [r5u64, Ks]
                                )
                            )
                    end
            end
    end.

%% Canonical `val-bool` immediate of a `h.const t` / `h.const nil` value name, or nil.
xa_be_leaf_rw_bool_const(Ref, N) ->
    I = xa_be_leaf_rw_dop(Ref, N, "h.const"),
    case (I =:= nil orelse I =:= []) of
        true -> nil;
        false -> case (xa_be_leaf_rw_arg(I, 0) =:= ['imm-t']) of
            true -> ['imm-i', 1];
            false -> case (xa_be_leaf_rw_arg(I, 0) =:= ['imm-nil']) of
                true -> ['imm-i', 0];
                false -> nil
            end
        end
    end.

%% Canonical operand of a `val-bool` producer operand o (constant or member of the `val-bool` set), or nil.
xa_be_leaf_rw_vb_op(Ref, O) ->
    N = xa_be_leaf_rw_vname(O),
    case (N =:= nil orelse N =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_leaf_rw_bool_const(Ref, N)) of
            true -> xa_be_leaf_rw_bool_const(Ref, N);
            false -> case maps:is_key(N, case al_null(maps:get("vb", Ref, nil)) of
                true -> #{};
                false -> maps:get("vb", Ref, nil)
            end) of
                true -> O;
                false -> nil
            end
        end
    end.

%% (R7) Canonicalize the `val` select sn of two `val-bool` operands to an `i64` select of `{0, 1}` words, rewriting its
%% whole consumer closure (`ret`, truthiness tests) in the same transaction.
xa_be_leaf_rw_r7(Ref, Sn) ->
    Si = xa_be_leaf_rw_dop(Ref, Sn, "l.select"),
    O1 = case al_truthy(Si) of
        true -> xa_be_leaf_rw_vb_op(Ref, xa_be_leaf_rw_arg(Si, 1));
        false -> nil
    end,
    O2 = case al_truthy(Si) of
        true -> xa_be_leaf_rw_vb_op(Ref, xa_be_leaf_rw_arg(Si, 2));
        false -> nil
    end,
    Ws = case (al_truthy(O1) andalso al_truthy(O2) andalso (xa_be_leaf_rw_dty(Si) =:= "val")) of
        true -> xa_be_leaf_rw_bool_closure(Ref, [Sn], [Sn], nil);
        false -> fail
    end,
    case (Ws =:= fail) of
        true -> fail;
        false ->
            R1 = xa_be_leaf_rw_retype_dst(Ref, Sn, "i64", [xa_be_leaf_rw_arg(Si, 0), O1, O2]),
            R2 = xa_be_leaf_rw_truthy_rewrite(R1, Ws),
            case (not al_truthy(xa_be_leaf_rw_closure_empty_p(R2, [Sn]))) of
                true -> fail;
                false -> xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(al_put(R2, "vb", xa_be_leaf_rw_set_add(maps:get("vb", R2, nil), [Sn])), [r7, Sn]))
            end
    end.

%% Canonical `val-bool` operand relative to candidate set C (`h.const t`/`nil`, `vb`, or in C), or nil.
xa_be_leaf_rw_r7b_op(Ref, Cm, O) ->
    N = xa_be_leaf_rw_vname(O),
    case (N =:= nil orelse N =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_leaf_rw_bool_const(Ref, N)) of
            true -> xa_be_leaf_rw_bool_const(Ref, N);
            false -> case maps:is_key(N, Cm) of
                true -> O;
                false -> case maps:is_key(N, case al_null(maps:get("vb", Ref, nil)) of
                    true -> #{};
                    false -> maps:get("vb", Ref, nil)
                end) of
                    true -> O;
                    false -> nil
                end
            end
        end
    end.

%% Grow candidate `val-bool` set C: `val` `l.select` of two `val-bool` operands, and non-entry `val` block parameters
%% with `>= 1` use whose EVERY incoming reference passes a `val-bool` operand.
xa_be_leaf_rw_r7b_grow(Ref, Cm) ->
    Cm1 = xa_be_leaf_rw_r7b_grow_ns(Ref, maps:get("order", Ref, nil), Cm),
    case (al_len(Cm1) =:= al_len(Cm)) of
        true -> Cm;
        false -> xa_be_leaf_rw_r7b_grow(Ref, Cm1)
    end.

xa_be_leaf_rw_r7b_grow_ns(Ref, Ns, Cm) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> Cm;
        false ->
            Bn = al_car(Ns),
            B = xa_be_leaf_rw_blk(Ref, Bn),
            C1 = xa_be_leaf_rw_r7b_grow_is(Ref, xa_be_leaf_rb_insts(B), Cm),
            C2 = case (Bn =:= al_car(maps:get("order", Ref, nil))) of
                true -> C1;
                false -> xa_be_leaf_rw_r7b_grow_ps(Ref, xa_be_leaf_rb_params(B), 0, xa_be_leaf_rw_refs_to(Ref, Bn), C1)
            end,
            xa_be_leaf_rw_r7b_grow_ns(Ref, al_cdr(Ns), C2)
    end.

xa_be_leaf_rw_r7b_grow_is(Ref, Is, Cm) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> Cm;
        false -> case al_truthy(begin
            I = al_car(Is),
            case (xa_be_leaf_rw_op(I) =:= "l.select") of
                true ->
                    case (xa_be_leaf_rw_dty(I) =:= "val") of
                        true ->
                            case (not maps:is_key(xa_be_leaf_rw_d0(I), Cm)) of
                                true ->
                                    case al_truthy(xa_be_leaf_rw_r7b_op(Ref, Cm, xa_be_leaf_rw_arg(I, 1))) of
                                        true ->
                                            xa_be_leaf_rw_r7b_op(Ref, Cm, xa_be_leaf_rw_arg(I, 2));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end) of
            true -> xa_be_leaf_rw_r7b_grow_is(Ref, al_cdr(Is), al_put(Cm, xa_be_leaf_rw_d0(al_car(Is)), sel));
            false -> xa_be_leaf_rw_r7b_grow_is(Ref, al_cdr(Is), Cm)
        end
    end.

xa_be_leaf_rw_r7b_grow_ps(Ref, Ps, J, Rs, Cm) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Cm;
        false -> case al_truthy(begin
            Pn = al_car(al_car(Ps)),
            case (is_list(Rs) andalso Rs =/= []) of
                true ->
                    case (al_str(xa_air_v_param_type(al_car(Ps))) =:= "val") of
                        true ->
                            case (not maps:is_key(Pn, Cm)) of
                                true ->
                                    case (xa_be_leaf_rw_nuses(Ref, Pn) > 0) of
                                        true ->
                                            xa_be_leaf_rw_r7b_args_ok_p(Ref, Cm, Rs, J);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end) of
            true -> xa_be_leaf_rw_r7b_grow_ps(
                Ref,
                al_cdr(Ps),
                al_wrap((J + 1)),
                Rs,
                al_put(Cm, al_car(al_car(Ps)), param)
            );
            false -> xa_be_leaf_rw_r7b_grow_ps(Ref, al_cdr(Ps), al_wrap((J + 1)), Rs, Cm)
        end
    end.

xa_be_leaf_rw_r7b_args_ok_p(Ref, Cm, Rs, J) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_leaf_rw_r7b_op(Ref, Cm, al_nth(J, al_nth(2, al_car(Rs))))) of
            true -> xa_be_leaf_rw_r7b_args_ok_p(Ref, Cm, al_cdr(Rs), J);
            false -> nil
        end
    end.

%% Prune C to the greatest closed subset whose every member has ONLY admitted `val-bool` producers and consumers.
xa_be_leaf_rw_r7b_prune(Ref, Cm) ->
    Cm1 = xa_be_leaf_rw_r7b_keep(Ref, Cm, maps:keys(Cm), #{}),
    case (al_len(Cm1) =:= al_len(Cm)) of
        true -> Cm;
        false -> xa_be_leaf_rw_r7b_prune(Ref, Cm1)
    end.

xa_be_leaf_rw_r7b_keep(Ref, Cm, Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            V = al_car(Ks),
            xa_be_leaf_rw_r7b_keep(
                Ref,
                Cm,
                al_cdr(Ks),
                case (al_truthy(xa_be_leaf_rw_r7b_prod_ok_p(Ref, Cm, V)) andalso
                    al_truthy(xa_be_leaf_rw_r7b_uses_ok_p(Ref, Cm, V, xa_be_leaf_rw_sites(Ref, V)))) of
                    true -> al_put(Acc, V, maps:get(V, Cm, nil));
                    false -> Acc
                end
            )
    end.

xa_be_leaf_rw_r7b_prod_ok_p(Ref, Cm, V) ->
    D = xa_be_leaf_rw_def(Ref, V),
    case (D =:= nil orelse D =:= []) of
        true -> nil;
        false -> case (al_cdr(D) =:= param) of
            true -> B = xa_be_leaf_rw_blk(Ref, al_car(D)),
            J = xa_be_leaf_rw_pidx(xa_be_leaf_rb_params(B), V, 0),
            case al_truthy(J) of
                true ->
                    xa_be_leaf_rw_r7b_args_ok_p(Ref, Cm, xa_be_leaf_rw_refs_to(Ref, al_car(D)), J);
                false -> nil
            end;
            false -> case al_truthy(xa_be_leaf_rw_r7b_op(Ref, Cm, xa_be_leaf_rw_arg(al_cdr(D), 1))) of
                true ->
                    xa_be_leaf_rw_r7b_op(Ref, Cm, xa_be_leaf_rw_arg(al_cdr(D), 2));
                false -> nil
            end
        end
    end.

xa_be_leaf_rw_r7b_uses_ok_p(Ref, Cm, V, Ss) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> true;
        false ->
            S = al_car(Ss),
            I = al_nth(2, S),
            Op = case (al_nth(1, S) =:= inst) of
                true -> xa_be_leaf_rw_op(I);
                false -> ""
            end,
            Ks = maps:keys(Cm),
            case al_truthy(case al_truthy(xa_be_leaf_rw_edge_site_p(Ref, S, V, Ks)) of
                true -> true;
                false -> case ((Op =:= "l.select") andalso
                    maps:is_key(xa_be_leaf_rw_d0(I), Cm) andalso
                    (not al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I, 0), V)))) of
                    true -> true;
                    false -> case ((al_nth(1, S) =:= term) andalso
                        (al_str(xa_air_term_op(I)) =:= "ret") andalso
                        ((maps:get("cret", Ref, nil) =:= "bool") orelse (maps:get("cret", Ref, nil) =:= "void"))) of
                        true -> true;
                        false -> case ((Op =:= "l.val.bits") andalso
                            al_truthy(xa_be_leaf_rw_bool_word_ok_p(
                                Ref,
                                Ks,
                                xa_be_leaf_rw_sites(Ref, xa_be_leaf_rw_d0(I)),
                                xa_be_leaf_rw_d0(I)
                            ))) of
                            true -> true;
                            false -> nil
                        end
                    end
                end
            end) of
                true ->
                    xa_be_leaf_rw_r7b_uses_ok_p(Ref, Cm, V, al_cdr(Ss));
                false -> nil
            end
    end.

%% Collect `(v . w)` for every `l.val.bits` word reading any v in ks.
xa_be_leaf_rw_r7b_words(Ref, Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            xa_be_leaf_rw_r7b_words(
                Ref,
                al_cdr(Ks),
                xa_be_leaf_rw_r7b_words_v(al_car(Ks), xa_be_leaf_rw_sites(Ref, al_car(Ks)), Acc)
            )
    end.

xa_be_leaf_rw_r7b_words_v(V, Ss, Acc) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> Acc;
        false -> case ((al_nth(1, al_car(Ss)) =:= inst) andalso
            (xa_be_leaf_rw_op(al_nth(2, al_car(Ss))) =:= "l.val.bits")) of
            true -> xa_be_leaf_rw_r7b_words_v(
                V,
                al_cdr(Ss),
                al_cons(al_cons(V, xa_be_leaf_rw_d0(al_nth(2, al_car(Ss)))), Acc)
            );
            false -> xa_be_leaf_rw_r7b_words_v(V, al_cdr(Ss), Acc)
        end
    end.

%% Rewrite `h.const t` / `h.const nil` edge arguments targeting block parameters in cm across all terminators.
xa_be_leaf_rw_r7b_edges(Ref, Cm, Ns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> Ref;
        false ->
            Bn = al_car(Ns),
            Tm = xa_be_leaf_rb_term(xa_be_leaf_rw_blk(Ref, Bn)),
            Ntm = xa_air_mk_term(
                xa_air_term_op(Tm),
                xa_be_leaf_rw_r7b_eops(Ref, Cm, xa_air_term_args(Tm), nil),
                xa_air_term_src(Tm),
                xa_air_term_attrs(Tm)
            ),
            xa_be_leaf_rw_r7b_edges(xa_be_leaf_rw_set_term(Ref, Bn, Ntm), Cm, al_cdr(Ns))
    end.

xa_be_leaf_rw_r7b_eops(Ref, Cm, Os, Acc) ->
    case (Os =:= nil orelse Os =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_car(Os)) andalso (al_car(al_car(Os)) =:= 'blk-ref')) of
            true -> B = xa_be_leaf_rw_blk(Ref, al_nth(1, al_car(Os))),
            xa_be_leaf_rw_r7b_eops(
                Ref,
                Cm,
                al_cdr(Os),
                al_cons([
                    'blk-ref',
                    al_nth(1, al_car(Os)),
                    xa_be_leaf_rw_r7b_eargs(Ref, Cm, al_nth(2, al_car(Os)), xa_be_leaf_rb_params(B), nil)
                ], Acc)
            );
            false -> case (al_pairp(al_car(Os)) andalso
                (al_car(al_car(Os)) =:= 'sw-arm') andalso
                al_pairp(al_nth(2, al_car(Os))) andalso
                (al_car(al_nth(2, al_car(Os))) =:= 'blk-ref')) of
                true -> Br = al_nth(2, al_car(Os)),
                B_1 = xa_be_leaf_rw_blk(Ref, al_nth(1, Br)),
                xa_be_leaf_rw_r7b_eops(
                    Ref,
                    Cm,
                    al_cdr(Os),
                    al_cons([
                        'sw-arm',
                        al_nth(1, al_car(Os)),
                        [
                            'blk-ref',
                            al_nth(1, Br),
                            xa_be_leaf_rw_r7b_eargs(Ref, Cm, al_nth(2, Br), xa_be_leaf_rb_params(B_1), nil)
                        ]
                    ], Acc)
                );
                false -> xa_be_leaf_rw_r7b_eops(Ref, Cm, al_cdr(Os), al_cons(al_car(Os), Acc))
            end
        end
    end.

xa_be_leaf_rw_r7b_eargs(Ref, Cm, As, Ps, Acc) ->
    case ((As =:= nil orelse As =:= []) orelse (Ps =:= nil orelse Ps =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(As),
            Pn = al_car(al_car(Ps)),
            Na = case maps:is_key(Pn, Cm) of
                true ->
                    C = xa_be_leaf_rw_r7b_op(Ref, Cm, A),
                    case al_truthy(C) of
                        true -> C;
                        false -> A
                    end;
                false -> A
            end,
            xa_be_leaf_rw_r7b_eargs(Ref, Cm, al_cdr(As), al_cdr(Ps), al_cons(Na, Acc))
    end.

%% Retype every `l.select` and block parameter in cm to `i64` (rewriting select const operands to 0/1).
xa_be_leaf_rw_r7b_retype(Ref, Cm, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Ref;
        false ->
            V = al_car(Ks),
            K = maps:get(al_car(Ks), Cm, nil),
            xa_be_leaf_rw_r7b_retype(
                case (K =:= param) of
                    true -> xa_be_leaf_rw_retype_param(Ref, V, "i64");
                    false ->
                        Si = xa_be_leaf_rw_dinst(Ref, V),
                        xa_be_leaf_rw_retype_dst(
                            Ref,
                            V,
                            "i64",
                            [
                                xa_be_leaf_rw_arg(Si, 0),
                                xa_be_leaf_rw_r7b_op(Ref, Cm, xa_be_leaf_rw_arg(Si, 1)),
                                xa_be_leaf_rw_r7b_op(Ref, Cm, xa_be_leaf_rw_arg(Si, 2))
                            ]
                        )
                end,
                Cm,
                al_cdr(Ks)
            )
    end.

%% (R7b) Promote the maximal closed `val-bool` network of `val` `l.select`s and non-entry `val` block parameters to
%% canonical `{0, 1}` `i64` words (unlocking `-> bool` joins, boolean helpers, and `eq` of booleans without `rt_val_t`).
xa_be_leaf_rw_r7b(Ref) ->
    Cm = xa_be_leaf_rw_r7b_prune(Ref, xa_be_leaf_rw_r7b_grow(Ref, #{})),
    case (al_len(Cm) =:= 0) of
        true -> fail;
        false ->
            Ks = maps:keys(Cm),
            Ws = xa_be_leaf_rw_r7b_words(Ref, Ks, nil),
            R1 = xa_be_leaf_rw_r7b_edges(Ref, Cm, maps:get("order", Ref, nil)),
            R2 = xa_be_leaf_rw_r7b_retype(R1, Cm, Ks),
            R3 = xa_be_leaf_rw_bool_words_rw(R2, Ks, Ws),
            case (not al_truthy(xa_be_leaf_rw_closure_empty_p(R3, Ks))) of
                true -> fail;
                false -> xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(al_put(R3, "vb", xa_be_leaf_rw_set_add(maps:get("vb", R3, nil), Ks)), [r7b, Ks]))
            end
    end.

%% Uniform AIR return type of C return type cret: `"f64"` for `f64`, `"i64"` for every other admitted type.
xa_be_leaf_rw_uniform_ret(Cret) ->
    case (Cret =:= "f64") of
        true -> "f64";
        false -> "i64"
    end.

%% AIR type of SSA name n in ref ("" when unknown).
xa_be_leaf_rw_ty(Ref, N) ->
    D = xa_be_leaf_rw_def(Ref, N),
    case (D =:= nil orelse D =:= []) of
        true -> "";
        false -> case (al_cdr(D) =:= param) of
            true -> al_str(xa_air_v_param_type(xa_be_leaf_rw_find_param(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(Ref, al_car(D))), N)));
            false -> xa_be_leaf_rw_dty(al_cdr(D))
        end
    end.

%% Sort class of the `ret` operand name v at block bn: `('fx n-or-nil av)` (`val-fx`, with the constant n of an
%% in-range `h.const`), `('vb)`, `('bool k)` (a `t`/`nil` constant), `('raw rp av)` (`i64-raw` with provenance),
%% `('f64)`, or nil (no sort: declines).
xa_be_leaf_rw_ret_class(Ref, An, Bn, V) ->
    Ty = xa_be_leaf_rw_ty(Ref, V),
    Hc = xa_be_leaf_rw_dop(Ref, V, "h.const"),
    Av = xa_be_leaf_rw_av(An, Bn, [var, V]),
    case (Ty =:= "f64") of
        true -> [f64];
        false -> case ((Ty =:= "i64") andalso
            maps:is_key(V, case al_null(maps:get("vb", Ref, nil)) of
                true -> #{};
                false -> maps:get("vb", Ref, nil)
            end)) of
            true -> [vb];
            false -> case (Ty =:= "i64") of
                true -> case maps:is_key(V, maps:get("rp", Ref, nil)) of
                    true -> [raw, maps:get(V, maps:get("rp", Ref, nil), nil), Av];
                    false -> nil
                end;
                false -> case ((Ty =:= "val") andalso al_truthy(Hc) andalso al_truthy(xa_be_leaf_rw_bool_const(Ref, V))) of
                    true -> [bool, al_nth(1, xa_be_leaf_rw_bool_const(Ref, V))];
                    false -> case ((Ty =:= "val") andalso
                        al_truthy(Hc) andalso
                        al_pairp(xa_be_leaf_rw_arg(Hc, 0)) andalso
                        (al_car(xa_be_leaf_rw_arg(Hc, 0)) =:= 'imm-i') andalso
                        al_truthy(xa_be_leaf_iv_fix_p(al_nth(1, xa_be_leaf_rw_arg(Hc, 0))))) of
                        true -> [fx, al_nth(1, xa_be_leaf_rw_arg(Hc, 0)), Av];
                        false -> case ((Ty =:= "val") andalso al_truthy(xa_be_leaf_iv_z(Av))) of
                            true -> [fx, nil, Av];
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Conversion plan of class cl for C return type cret: `('imm n)`, `('var)`, `('sar)`, `('chk-sar lo hi)` (tagged
%% word range then `sar 3`), `('chk-s lo hi)` / `('chk-u hi)` (raw word range), or nil (declines).
xa_be_leaf_rw_r6_plan(Cl, Cret) ->
    K = case (is_list(Cl) andalso Cl =/= []) of
        true -> al_car(Cl);
        false -> nil
    end,
    case (K =:= nil orelse K =:= []) of
        true -> case (Cret =:= "void") of
            true -> [imm, 0];
            false -> nil
        end;
        false -> case (Cret =:= "void") of
            true -> [imm, 0];
            false -> case (Cret =:= "f64") of
                true -> case (K =:= f64) of
                    true -> [var];
                    false -> nil
                end;
                false -> case (Cret =:= "bool") of
                    true -> case (K =:= vb) of
                        true -> [var];
                        false -> case (K =:= fx) of
                            true -> [imm, 1];
                            false -> case (K =:= bool) of
                                true -> [imm, al_nth(1, Cl)];
                                false -> nil
                            end
                        end
                    end;
                    false -> case (K =:= fx) of
                        true -> xa_be_leaf_rw_r6_fx(al_nth(1, Cl), al_nth(2, Cl), Cret);
                        false -> case (K =:= raw) of
                            true -> xa_be_leaf_rw_r6_raw(al_nth(1, Cl), al_nth(2, Cl), Cret);
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

xa_be_leaf_rw_r6_fx(N, Av, Cret) ->
    Rng = case ((Cret =:= "i64") orelse (Cret =:= "int")) of
        true -> [xa_be_leaf_iv_smin(), xa_be_leaf_iv_smax()];
        false -> case (Cret =:= "u64") of
            true -> [0, xa_be_leaf_iv_smax()];
            false -> case (Cret =:= "i32") of
                true -> [(0 - xa_be_leaf_iv_pow2(34)), (xa_be_leaf_iv_pow2(34) - 8)];
                false -> case (Cret =:= "u32") of
                    true -> [0, (xa_be_leaf_iv_pow2(35) - 8)];
                    false -> nil
                end
            end
        end
    end,
    Lo = case al_truthy(Rng) of
        true -> al_nth(0, Rng);
        false -> 0
    end,
    Hi = case al_truthy(Rng) of
        true -> al_nth(1, Rng);
        false -> 0
    end,
    case (Rng =:= nil orelse Rng =:= []) of
        true -> nil;
        false -> case (al_truthy(N) andalso ((8 * N) >= Lo) andalso ((8 * N) =< Hi)) of
            true -> [imm, N];
            false -> case ((xa_be_leaf_iv_lo(Av) >= Lo) andalso (xa_be_leaf_iv_hi(Av) =< Hi)) of
                true -> [sar];
                false -> ['chk-sar', Lo, Hi]
            end
        end
    end.

xa_be_leaf_rw_s_in_p(Av, Lo, Hi) ->
    ((xa_be_leaf_iv_lo(Av) >= Lo) andalso (xa_be_leaf_iv_hi(Av) =< Hi)).

xa_be_leaf_rw_r6_raw(Rp, Av, Cret) ->
    M63 = xa_be_leaf_iv_smax(),
    M31 = (xa_be_leaf_iv_pow2(31) - 1),
    M32 = (xa_be_leaf_iv_pow2(32) - 1),
    N31 = (0 - xa_be_leaf_iv_pow2(31)),
    case ((Cret =:= "i64") orelse (Cret =:= "int")) of
        true -> case (Rp =:= signed) of
            true -> [var];
            false -> case (xa_be_leaf_iv_uhi(Av) =< M63) of
                true -> [var];
                false -> ['chk-u', M63]
            end
        end;
        false -> case (Cret =:= "u64") of
            true -> case (Rp =:= unsigned) of
                true -> [var];
                false -> case (xa_be_leaf_iv_lo(Av) >= 0) of
                    true -> [var];
                    false -> ['chk-u', M63]
                end
            end;
            false -> case (Cret =:= "i32") of
                true -> case (Rp =:= signed) of
                    true -> case al_truthy(xa_be_leaf_rw_s_in_p(Av, N31, M31)) of
                        true -> [var];
                        false -> ['chk-s', N31, M31]
                    end;
                    false -> case (xa_be_leaf_iv_uhi(Av) =< M31) of
                        true -> [var];
                        false -> ['chk-u', M31]
                    end
                end;
                false -> case (Cret =:= "u32") of
                    true -> case al_truthy(case (Rp =:= signed) of
                        true -> xa_be_leaf_rw_s_in_p(Av, 0, M32);
                        false -> (xa_be_leaf_iv_uhi(Av) =< M32)
                    end) of
                        true -> [var];
                        false -> ['chk-u', M32]
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Fresh names `(n1 n2 ...)` from bases, threading ref: returns `(names . ref)`.
xa_be_leaf_rw_freshes(Ref, Bases, Acc) ->
    case (Bases =:= nil orelse Bases =:= []) of
        true -> al_cons(lists:reverse(Acc), Ref);
        false ->
            R = xa_be_leaf_rw_fresh(Ref, al_car(Bases)),
            xa_be_leaf_rw_freshes(al_cdr(R), al_cdr(Bases), al_cons(al_car(R), Acc))
    end.

%% Instruction `(= (d ty) (op args...))`.
xa_be_leaf_rw_mk(D, Ty, Op, Args) ->
    xa_air_mk_inst([[D, Ty]], Op, Args, nil, nil, nil).

%% Range-check instructions on word operand x for `x in [lo, hi]` (signed view; `lo = 0` folds to one unsigned
%% compare) or unsigned `x <= hi` (lo nil): `(insts . ck-name)`, threading fresh names from base.
xa_be_leaf_rw_chk_insts(Ref, Base, X, Lo, Hi) ->
    Fr = xa_be_leaf_rw_freshes(Ref, [(Base ++ "_rca"), (Base ++ "_rck")], nil),
    A = al_nth(0, al_car(Fr)),
    Ck = al_nth(1, al_car(Fr)),
    case ((Lo =:= nil orelse Lo =:= []) orelse (Lo == 0)) of
        true -> [al_cdr(Fr), [xa_be_leaf_rw_mk(Ck, "b1", "l.ule", [X, ['imm-i', Hi]])], Ck];
        false ->
            [
                al_cdr(Fr),
                [
                    xa_be_leaf_rw_mk(A, "i64", "l.sub", [X, ['imm-i', Lo]]),
                    xa_be_leaf_rw_mk(Ck, "b1", "l.ule", [[var, A], ['imm-i', (Hi - Lo)]])
                ],
                Ck
            ]
    end.

%% (R6) Lower the C-ABI return conversion of the reachable `ret` of block bn in that block (Section 3.4 return matrix);
%% an unproven range inserts a `PRE` range check whose failure edge enters a fresh cold `(trap "leaf_bail")` block
%% (the R0 bail block), legal only at `touched-effect == false`.
xa_be_leaf_rw_r6(Ref, Bn) ->
    Cached = maps:get("r6-an", Ref, nil),
    Ctch = case (not (Cached =:= nil orelse Cached =:= [])) of
        true -> maps:get("r6-tch", Ref, nil);
        false -> nil
    end,
    Ra = case (not (Cached =:= nil orelse Cached =:= [])) of
        true -> al_cons(Ref, Cached);
        false -> xa_be_leaf_rw_an(Ref)
    end,
    Ref1 = al_car(Ra),
    An = al_cdr(Ra),
    B = xa_be_leaf_rw_blk(Ref1, Bn),
    Ta = case (al_truthy(B) andalso (xa_be_leaf_rw_top(B) =:= "ret")) of
        true -> xa_air_term_args(xa_be_leaf_rb_term(B));
        false -> nil
    end,
    V = case (al_truthy(Ta) andalso al_null(al_cdr(Ta))) of
        true -> xa_be_leaf_rw_vname(al_car(Ta));
        false -> nil
    end,
    Done = maps:is_key(Bn, case al_null(maps:get("conv", Ref1, nil)) of
    true -> #{};
    false -> maps:get("conv", Ref1, nil)
end),
    Cret = maps:get("cret", Ref1, nil),
    Plan = case (al_truthy(V) andalso (not al_truthy(Done)) andalso (not (An =:= fail))) of
        true -> xa_be_leaf_rw_r6_plan(xa_be_leaf_rw_ret_class(Ref1, An, Bn, V), Cret);
        false -> case (al_truthy(Ta) andalso (not al_truthy(Done)) andalso (Cret =:= "void")) of
            true -> [imm, 0];
            false -> nil
        end
    end,
    ChkP = case al_truthy(Plan) of
        true ->
            ((al_len(al_str(al_car(Plan))) >= 3) andalso (al_sub(al_str(al_car(Plan)), 0, 3) =:= "chk"));
        false -> nil
    end,
    Tm = case (not al_truthy(ChkP)) of
        true -> nil;
        false -> case (not (Ctch =:= nil orelse Ctch =:= [])) of
            true -> Ctch;
            false -> xa_be_leaf_rw_touched(Ref1)
        end
    end,
    case (Plan =:= nil orelse Plan =:= []) of
        true -> fail;
        false -> case (al_truthy(ChkP) andalso
            (maps:is_key(Bn, Tm) orelse al_truthy(xa_be_leaf_rw_nonpre_blk_at_p(Ref1, An, Bn, B)))) of
            true -> fail;
            false -> R2 = xa_be_leaf_rw_dirty(
                xa_be_leaf_rw_log(
                    xa_be_leaf_rw_conv_add(xa_be_leaf_rw_r6_apply(Ref1, Bn, B, V, Plan), Bn),
                    [r6, Bn, al_car(Plan)]
                )
            ),
            case (An =:= fail) of
                true -> R2;
                false ->
                    al_put(al_put(R2, "r6-an", An), "r6-tch", case (Tm =:= nil orelse Tm =:= []) of
    true -> Ctch;
    false -> Tm
end)
            end
        end
    end.

%% Seed the R6 caches of ref once before a run of R6 attempts: the interval analysis and the touched-effect map of the
%% current CFG, so attempts the gate rejects (which keep the previous state) do not recompute them.
xa_be_leaf_rw_r6_seed(Ref) ->
    Ra = xa_be_leaf_rw_an(Ref),
    R1 = al_car(Ra),
    An = al_cdr(Ra),
    case (An =:= fail) of
        true -> R1;
        false ->
            Tr = xa_be_leaf_rw_touched_res(R1),
            al_put(al_put(al_car(Tr), "r6-an", An), "r6-tch", al_cdr(Tr))
    end.

%% Apply conversion plan to ret block bn returning v.
xa_be_leaf_rw_r6_apply(Ref, Bn, B, V, Plan) ->
    K = al_car(Plan),
    Is = xa_be_leaf_rb_insts(B),
    case (K =:= imm) of
        true -> xa_be_leaf_rw_set_term(Ref, Bn, xa_air_mk_term("ret", [['imm-i', al_nth(1, Plan)]], nil, nil));
        false -> case (K =:= var) of
            true -> Ref;
            false -> case (K =:= sar) of
                true -> Fr = xa_be_leaf_rw_freshes(Ref, [(Bn ++ "_rcw"), (Bn ++ "_rcd")], nil),
                W = al_nth(0, al_car(Fr)),
                D = al_nth(1, al_car(Fr)),
                xa_be_leaf_rw_put_blk(
                    al_cdr(Fr),
                    xa_be_leaf_rb_mk(
                        Bn,
                        xa_be_leaf_rb_params(B),
                        xa_append_fast(
                            Is,
                            [
                                xa_be_leaf_rw_mk(W, "i64", "l.val.bits", [[var, V]]),
                                xa_be_leaf_rw_mk(D, "i64", "l.sar", [[var, W], ['imm-i', 3]])
                            ]
                        ),
                        xa_air_mk_term("ret", [[var, D]], nil, nil),
                        xa_be_leaf_rb_attrs(B)
                    )
                );
                false -> xa_be_leaf_rw_r6_chk(Ref, Bn, B, V, Plan)
            end
        end
    end.

%% Range-checked conversion: block bn ends `br ck ok bail`, `ok` returns the converted word, `bail` is cold
%% `(trap "leaf_bail")`.
xa_be_leaf_rw_r6_chk(Ref, Bn, B, V, Plan) ->
    SarP = (al_car(Plan) =:= 'chk-sar'),
    Fr = xa_be_leaf_rw_freshes(Ref, [(Bn ++ "_rcw"), (Bn ++ "_rcd"), (Bn ++ "_rok"), (Bn ++ "_rbail")], nil),
    W = al_nth(0, al_car(Fr)),
    D = al_nth(1, al_car(Fr)),
    Okn = al_nth(2, al_car(Fr)),
    Bln = al_nth(3, al_car(Fr)),
    X = case al_truthy(SarP) of
        true -> [var, W];
        false -> [var, V]
    end,
    Ci = xa_be_leaf_rw_chk_insts(
        al_cdr(Fr),
        Bn,
        X,
        case (al_car(Plan) =:= 'chk-u') of
            true -> nil;
            false -> al_nth(1, Plan)
        end,
        case (al_car(Plan) =:= 'chk-u') of
            true -> al_nth(1, Plan);
            false -> al_nth(2, Plan)
        end
    ),
    Pre = case al_truthy(SarP) of
        true -> [xa_be_leaf_rw_mk(W, "i64", "l.val.bits", [[var, V]])];
        false -> nil
    end,
    R1 = xa_be_leaf_rw_put_blk(
        al_nth(0, Ci),
        xa_be_leaf_rb_mk(
            Bn,
            xa_be_leaf_rb_params(B),
            xa_append_fast(xa_be_leaf_rb_insts(B), xa_append_fast(Pre, al_nth(1, Ci))),
            xa_air_mk_term("br", [[var, al_nth(2, Ci)], ['blk-ref', Okn, nil], ['blk-ref', Bln, nil]], nil, nil),
            xa_be_leaf_rb_attrs(B)
        )
    ),
    R2 = xa_be_leaf_rw_put_blk(
        R1,
        xa_be_leaf_rb_mk(
            Okn,
            nil,
            case al_truthy(SarP) of
                true -> [xa_be_leaf_rw_mk(D, "i64", "l.sar", [[var, W], ['imm-i', 3]])];
                false -> nil
            end,
            xa_air_mk_term(
                "ret",
                [
                    case al_truthy(SarP) of
                        true -> [var, D];
                        false -> [var, V]
                    end
                ],
                nil,
                nil
            ),
            nil
        )
    ),
    R3 = xa_be_leaf_rw_put_blk(R2, xa_be_leaf_rb_mk(Bln, nil, nil, xa_be_leaf_rw_bail_term(), ["cold"])),
    xa_be_leaf_rw_conv_add(
        xa_be_leaf_rw_log(
            xa_be_leaf_rw_log(
                al_put(R3, "order", xa_be_leaf_rw_splice(maps:get("order", R3, nil), Bn, [Bn, Okn, Bln])),
                [r0, Bln, bail]
            ),
            [r6ok, Okn]
        ),
        Okn
    ).

%% Mark ret block bn converted.
xa_be_leaf_rw_conv_add(Ref, Bn) ->
    al_put(Ref, "conv", al_put(case al_null(maps:get("conv", Ref, nil)) of
    true -> #{};
    false -> maps:get("conv", Ref, nil)
end, Bn, true)).

%% Ret blocks of ref, in order.
xa_be_leaf_rw_ret_blks(Ref, Ns) ->
    xa_be_leaf_rw_ret_blks_acc(Ref, Ns, nil).

xa_be_leaf_rw_ret_blks_acc(Ref, Ns, Acc) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> lists:reverse(Acc);
        false -> case (xa_be_leaf_rw_top(xa_be_leaf_rw_blk(Ref, al_car(Ns))) =:= "ret") of
            true -> xa_be_leaf_rw_ret_blks_acc(Ref, al_cdr(Ns), al_cons(al_car(Ns), Acc));
            false -> xa_be_leaf_rw_ret_blks_acc(Ref, al_cdr(Ns), Acc)
        end
    end.

%% True when the ret operand of block bn has the uniform type ty.
xa_be_leaf_rw_ret_ty_ok_p(Ref, Bn, Ty) ->
    Ta = xa_air_term_args(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(Ref, Bn))),
    O = case (is_list(Ta) andalso Ta =/= []) of
        true -> al_car(Ta);
        false -> nil
    end,
    case (is_list(Ta) andalso Ta =/= []) of
        true ->
            case al_null(al_cdr(Ta)) of
                true ->
                    case ((is_list(O) andalso O =/= []) andalso (al_car(O) =:= 'imm-i')) of
                        true -> (Ty =:= "i64");
                        false -> case al_truthy(xa_be_leaf_rw_vname(O)) of
                            true -> (xa_be_leaf_rw_ty(Ref, xa_be_leaf_rw_vname(O)) =:= Ty);
                            false -> nil
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% (R6, final) Once every reachable `ret` is converted, the function return type becomes the uniform type.
xa_be_leaf_rw_r6_final(Ref) ->
    Ty = xa_be_leaf_rw_uniform_ret(maps:get("cret", Ref, nil)),
    Rb = xa_be_leaf_rw_ret_blks(Ref, maps:get("order", Ref, nil)),
    Conv = case al_null(maps:get("conv", Ref, nil)) of
        true -> #{};
        false -> maps:get("conv", Ref, nil)
    end,
    case ((is_list(Rb) andalso Rb =/= []) andalso al_truthy(xa_be_leaf_rw_all_conv_p(Ref, Rb, Conv, Ty))) of
        true -> xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(al_put(Ref, "rets", [Ty]), [r6, final, Ty]));
        false -> fail
    end.

xa_be_leaf_rw_all_conv_p(Ref, Rb, Conv, Ty) ->
    case (Rb =:= nil orelse Rb =:= []) of
        true -> true;
        false -> case (maps:is_key(al_car(Rb), Conv) andalso
            al_truthy(xa_be_leaf_rw_ret_ty_ok_p(Ref, al_car(Rb), Ty))) of
            true -> xa_be_leaf_rw_all_conv_p(Ref, al_cdr(Rb), Conv, Ty);
            false -> nil
        end
    end.

%% Instruction attrs without keys ks.
xa_be_leaf_rw_attrs_rm(As, Ks) ->
    xa_be_leaf_rw_attrs_rm_acc(As, Ks, nil).

xa_be_leaf_rw_attrs_rm_acc(As, Ks, Acc) ->
    case (As =:= nil orelse As =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_car(As)) andalso al_truthy(member(al_str(al_car(al_car(As))), Ks))) of
            true -> xa_be_leaf_rw_attrs_rm_acc(al_cdr(As), Ks, Acc);
            false -> case al_truthy(member(al_str(al_car(As)), Ks)) of
                true -> xa_be_leaf_rw_attrs_rm_acc(al_cdr(As), Ks, Acc);
                false -> xa_be_leaf_rw_attrs_rm_acc(al_cdr(As), Ks, al_cons(al_car(As), Acc))
            end
        end
    end.

%% Flip an integer compare opcode when swapping operands `(imm op x) -> (x op' imm)`.
xa_be_leaf_rw_swap_cmp(Op) ->
    case (Op =:= "l.eq") of
        true -> "l.eq";
        false -> case (Op =:= "l.ne") of
            true -> "l.ne";
            false -> case (Op =:= "l.lt") of
                true -> "l.gt";
                false -> case (Op =:= "l.le") of
                    true -> "l.ge";
                    false -> case (Op =:= "l.gt") of
                        true -> "l.lt";
                        false -> case (Op =:= "l.ge") of
                            true -> "l.le";
                            false -> case (Op =:= "l.ult") of
                                true -> "l.ugt";
                                false -> case (Op =:= "l.ule") of
                                    true -> "l.uge";
                                    false -> case (Op =:= "l.ugt") of
                                        true -> "l.ult";
                                        false -> case (Op =:= "l.uge") of
                                            true -> "l.ule";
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

%% Branch slot (`1` true edge, `2` false edge, or nil) of `(op x (imm-i k))` that proves 64-bit `x != 0`, restricted
%% to immediate bounds lowered directly by x86-64 `cmp r, i32` / `test r, r` and AArch64 `cmp-i`/`cmn-i`/`cbz`/`tbz`.
%% For `l.ne`/`l.eq` against 0, matches full-width zero tests; for ordered compares against small signed 32-bit
%% immediates, matches exact sign/range proofs (`x > c >= 0`, `x >= c >= 1`, `x < c <= 0`, `x <= c <= -1`, `u(x) > u`,
%% `u(x) >= u >= 1`) that both MIR verifiers independently re-verify on the final post-peephole machine stream.
xa_be_leaf_rw_w2_slot(Op, K) ->
    W = xa_be_leaf_iv_word(K),
    S = al_car(W),
    U = al_cdr(W),
    I32P = ((S >= -2147483648) andalso (S =< 2147483647)),
    case ((Op =:= "l.ne") andalso (U == 0)) of
        true -> 1;
        false -> case ((Op =:= "l.eq") andalso (U == 0)) of
            true -> 2;
            false -> case (not al_truthy(I32P)) of
                true -> nil;
                false -> case ((Op =:= "l.gt") andalso (S >= 0)) of
                    true -> 1;
                    false -> case ((Op =:= "l.gt") andalso (S =< -1)) of
                        true -> 2;
                        false -> case ((Op =:= "l.le") andalso (S >= 0)) of
                            true -> 2;
                            false -> case ((Op =:= "l.le") andalso (S =< -1)) of
                                true -> 1;
                                false -> case ((Op =:= "l.ge") andalso (S >= 1)) of
                                    true -> 1;
                                    false -> case ((Op =:= "l.ge") andalso (S =< 0)) of
                                        true -> 2;
                                        false -> case ((Op =:= "l.lt") andalso (S =< 0)) of
                                            true -> 1;
                                            false -> case ((Op =:= "l.lt") andalso (S >= 1)) of
                                                true -> 2;
                                                false -> case (Op =:= "l.ugt") of
                                                    true -> 1;
                                                    false -> case (Op =:= "l.ule") of
                                                        true -> 2;
                                                        false -> case ((Op =:= "l.uge") andalso (U >= 1)) of
                                                            true -> 1;
                                                            false -> case ((Op =:= "l.ult") andalso (U >= 1)) of
                                                                true -> 2;
                                                                false -> nil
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

%% Extract `(x-name . nz-slot)` from a 64-bit compare instruction ci against an immediate proving `x != 0`, or nil.
xa_be_leaf_rw_w2_cmp(Ci) ->
    Op = case al_truthy(Ci) of
        true -> xa_be_leaf_rw_op(Ci);
        false -> ""
    end,
    As = case al_truthy(Ci) of
        true -> xa_air_inst_args(Ci);
        false -> nil
    end,
    A0 = case (is_list(As) andalso As =/= []) of
        true -> al_car(As);
        false -> nil
    end,
    A1 = case ((is_list(As) andalso As =/= []) andalso al_pairp(al_cdr(As))) of
        true -> al_nth(1, As);
        false -> nil
    end,
    case (al_truthy(xa_be_leaf_rw_vname(A0)) andalso
        (is_list(A1) andalso A1 =/= []) andalso
        (al_car(A1) =:= 'imm-i') andalso
        is_number(al_nth(1, A1))) of
        true -> Sl = xa_be_leaf_rw_w2_slot(Op, al_nth(1, A1)),
        case al_truthy(Sl) of
            true -> al_cons(xa_be_leaf_rw_vname(A0), Sl);
            false -> nil
        end;
        false -> case (al_truthy(xa_be_leaf_rw_vname(A1)) andalso
            (is_list(A0) andalso A0 =/= []) andalso
            (al_car(A0) =:= 'imm-i') andalso
            is_number(al_nth(1, A0))) of
            true -> Sl_1 = xa_be_leaf_rw_w2_slot(xa_be_leaf_rw_swap_cmp(Op), al_nth(1, A0)),
            case al_truthy(Sl_1) of
                true -> al_cons(xa_be_leaf_rw_vname(A1), Sl_1);
                false -> nil
            end;
            false -> nil
        end
    end.

%% W2 witness of divisor dv at block dbn: a surviving nonzero compare (`l.ne`/`l.eq` 0, or ordered nonzero compare
%% `l.gt`/`l.le`/`l.ge`/`l.lt`/`l.ugt`/`l.ule`/`l.uge`/`l.ult` against a signed 32-bit immediate) on a word congruent
%% to dv itself, or on a word w with `Z(w)` and `dv = (l.sar w' 3)` (w, w' congruent), whose nonzero-edge target has
%% that single incoming reference and dominates dbn. Returns `('w2 . sar-p)` or nil.
xa_be_leaf_rw_w2(Ref, An, Dbn, Dv) ->
    xa_be_leaf_rw_w2_ns(Ref, An, Dbn, Dv, maps:get("order", Ref, nil)).

xa_be_leaf_rw_w2_ns(Ref, An, Dbn, Dv, Ns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> nil;
        false ->
            R = xa_be_leaf_rw_w2_at(Ref, An, Dbn, Dv, al_car(Ns)),
            case al_truthy(R) of
                true -> R;
                false -> xa_be_leaf_rw_w2_ns(Ref, An, Dbn, Dv, al_cdr(Ns))
            end
    end.

xa_be_leaf_rw_w2_at(Ref, An, Dbn, Dv, Tn) ->
    B = xa_be_leaf_rw_blk(Ref, Tn),
    Ta = case (xa_be_leaf_rw_top(B) =:= "br") of
        true -> xa_air_term_args(xa_be_leaf_rb_term(B));
        false -> nil
    end,
    Ci = case al_truthy(Ta) of
        true -> xa_be_leaf_rw_dinst(Ref, xa_be_leaf_rw_vname(al_car(Ta)));
        false -> nil
    end,
    Cm = xa_be_leaf_rw_w2_cmp(Ci),
    X = case al_truthy(Cm) of
        true -> al_car(Cm);
        false -> nil
    end,
    Sl = case al_truthy(Cm) of
        true -> al_cdr(Cm);
        false -> nil
    end,
    Nz = case al_truthy(Sl) of
        true -> al_nth(1, al_nth(Sl, Ta));
        false -> nil
    end,
    Cfg = case (An =:= fail) of
        true -> nil;
        false -> maps:get("cfg", An, nil)
    end,
    DirP = case al_truthy(X) of
        true ->
            case al_truthy(Cfg) of
                true ->
                    ((X =:= Dv) orelse (xa_be_leaf_iv_ckey(Cfg, X) =:= xa_be_leaf_iv_ckey(Cfg, Dv)));
                false -> nil
            end;
        false -> nil
    end,
    Si = case al_truthy(DirP) of
        true -> nil;
        false -> xa_be_leaf_rw_dop(Ref, Dv, "l.sar")
    end,
    SarP = case al_truthy(X) of
        true ->
            case al_truthy(Cfg) of
                true ->
                    case al_truthy(Si) of
                        true ->
                            case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Si, 1), 3)) of
                                true ->
                                    case al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Si, 0))) of
                                        true ->
                                            case (xa_be_leaf_iv_ckey(Cfg, X) =:= xa_be_leaf_iv_ckey(Cfg, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Si, 0)))) of
                                                true ->
                                                    xa_be_leaf_iv_z(xa_be_leaf_rw_av(An, Tn, [var, X]));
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
    end,
    case (al_truthy(Nz) andalso
        al_truthy(Cfg) andalso
        (al_truthy(DirP) orelse al_truthy(SarP)) andalso
        al_truthy(xa_be_leaf_rw_single_entry_p(Ref, Nz, Tn, Sl)) andalso
        al_truthy(xa_be_leaf_iv_bidx(An, Nz)) andalso
        al_truthy(xa_be_leaf_iv_bidx(An, Dbn)) andalso
        al_truthy(xa_be_leaf_iv_dom_p(
            maps:get("idom", An, nil),
            xa_be_leaf_iv_bidx(An, Nz),
            xa_be_leaf_iv_bidx(An, Dbn)
        ))) of
        true -> al_cons(w2, SarP);
        false -> nil
    end.

%% Index of candidate W2 nonzero-branch witnesses `ckey(x) -> list of (tn nz-bidx x sl)` under analysis an:
%% walks `order` in O(V) checking `single-entry-p` (O(1) fast-reject on multi-pred blocks via `pc[nz] == 1`).
xa_be_leaf_rw_w2_index(Ref, An) ->
    case (An =:= fail) of
        true -> #{};
        false -> xa_be_leaf_rw_w2i_ns(Ref, An, maps:get("cfg", An, nil), maps:get("order", Ref, nil), #{})
    end.

xa_be_leaf_rw_w2i_ns(Ref, An, Cfg, Ns, Wm) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> Wm;
        false ->
            Tn = al_car(Ns),
            B = xa_be_leaf_rw_blk(Ref, Tn),
            Ta = case (al_truthy(B) andalso (xa_be_leaf_rw_top(B) =:= "br")) of
                true -> xa_air_term_args(xa_be_leaf_rb_term(B));
                false -> nil
            end,
            Ci = case al_truthy(Ta) of
                true -> xa_be_leaf_rw_dinst(Ref, xa_be_leaf_rw_vname(al_car(Ta)));
                false -> nil
            end,
            Cm = xa_be_leaf_rw_w2_cmp(Ci),
            X = case al_truthy(Cm) of
                true -> al_car(Cm);
                false -> nil
            end,
            Sl = case al_truthy(Cm) of
                true -> al_cdr(Cm);
                false -> nil
            end,
            Nz = case al_truthy(Sl) of
                true -> al_nth(1, al_nth(Sl, Ta));
                false -> nil
            end,
            Nzbi = case (al_truthy(Nz) andalso al_truthy(xa_be_leaf_rw_single_entry_p(Ref, Nz, Tn, Sl))) of
                true -> xa_be_leaf_iv_bidx(An, Nz);
                false -> nil
            end,
            case al_truthy(Nzbi) of
                true ->
                    K = xa_be_leaf_iv_ckey(Cfg, X),
                    E = [Tn, Nzbi, X, Sl],
                    Wm1 = al_put(Wm, K, al_cons(E, case maps:is_key(K, Wm) of
    true -> maps:get(K, Wm, nil);
    false -> nil
end)),
                    xa_be_leaf_rw_w2i_ns(Ref, An, Cfg, al_cdr(Ns), Wm1);
                false -> xa_be_leaf_rw_w2i_ns(Ref, An, Cfg, al_cdr(Ns), Wm)
            end
    end.

%% Indexed W2 lookup for divisor dv at block dbn via `wm` (walks `idom` in `xa-be-leaf-iv-dom-p` per candidate): returns `('w2 . sar-p)` or nil.
xa_be_leaf_rw_w2_wm(Ref, An, Wm, Dbn, Dv) ->
    Dbi = case (An =:= fail) of
        true -> nil;
        false -> xa_be_leaf_iv_bidx(An, Dbn)
    end,
    case (Dbi =:= nil orelse Dbi =:= []) of
        true -> nil;
        false ->
            Cfg = maps:get("cfg", An, nil),
            Idom = maps:get("idom", An, nil),
            Dk = xa_be_leaf_iv_ckey(Cfg, Dv),
            DHit = case maps:is_key(Dk, Wm) of
                true -> xa_be_leaf_rw_w2i_hit(An, Idom, Dbi, maps:get(Dk, Wm, nil), nil);
                false -> nil
            end,
            case al_truthy(DHit) of
                true -> [w2];
                false ->
                    Si = xa_be_leaf_rw_dop(Ref, Dv, "l.sar"),
                    V0 = case (al_truthy(Si) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Si, 1), 3))) of
                        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Si, 0));
                        false -> nil
                    end,
                    Sk = case al_truthy(V0) of
                        true -> xa_be_leaf_iv_ckey(Cfg, V0);
                        false -> nil
                    end,
                    case (al_truthy(Sk) andalso
                        maps:is_key(Sk, Wm) andalso
                        al_truthy(xa_be_leaf_rw_w2i_hit(An, Idom, Dbi, maps:get(Sk, Wm, nil), true))) of
                        true -> al_cons(w2, true);
                        false -> nil
                    end
            end
    end.

xa_be_leaf_rw_w2i_hit(An, Idom, Dbi, Es, NeedZ) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            E = al_car(Es),
            case al_truthy(xa_be_leaf_iv_dom_p(Idom, al_nth(1, E), Dbi)) of
                true ->
                    case (not al_truthy(NeedZ)) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_be_leaf_iv_z(xa_be_leaf_rw_av(An, al_nth(0, E), [var, al_nth(2, E)]))
                    end;
                false -> nil
            end
        end) of
            true -> al_nth(0, al_car(Es));
            false -> xa_be_leaf_rw_w2i_hit(An, Idom, Dbi, al_cdr(Es), NeedZ)
        end
    end.

%% Return the SOLE W2 witness block name `tn` for divisor dv at block dbn via `wm` (walks `idom` per candidate), or nil when 0 or >= 2.
xa_be_leaf_rw_w2_sole_wm(Ref, An, Wm, Dbn, Dv) ->
    Dbi = case (An =:= fail) of
        true -> nil;
        false -> xa_be_leaf_iv_bidx(An, Dbn)
    end,
    case (Dbi =:= nil orelse Dbi =:= []) of
        true -> nil;
        false ->
            Cfg = maps:get("cfg", An, nil),
            Idom = maps:get("idom", An, nil),
            Dk = xa_be_leaf_iv_ckey(Cfg, Dv),
            Acc1 = case maps:is_key(Dk, Wm) of
                true -> xa_be_leaf_rw_w2i_collect(An, Idom, Dbi, maps:get(Dk, Wm, nil), nil, nil);
                false -> nil
            end,
            case ((is_list(Acc1) andalso Acc1 =/= []) andalso al_pairp(al_cdr(Acc1))) of
                true -> nil;
                false ->
                    Si = xa_be_leaf_rw_dop(Ref, Dv, "l.sar"),
                    V0 = case (al_truthy(Si) andalso al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Si, 1), 3))) of
                        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Si, 0));
                        false -> nil
                    end,
                    Sk = case al_truthy(V0) of
                        true -> xa_be_leaf_iv_ckey(Cfg, V0);
                        false -> nil
                    end,
                    Acc2 = case (al_truthy(Sk) andalso maps:is_key(Sk, Wm)) of
                        true -> xa_be_leaf_rw_w2i_collect(An, Idom, Dbi, maps:get(Sk, Wm, nil), true, Acc1);
                        false -> Acc1
                    end,
                    case ((is_list(Acc2) andalso Acc2 =/= []) andalso al_null(al_cdr(Acc2))) of
                        true -> al_car(Acc2);
                        false -> nil
                    end
            end
    end.

xa_be_leaf_rw_w2i_collect(An, Idom, Dbi, Es, NeedZ, Acc) ->
    case ((Es =:= nil orelse Es =:= []) orelse
        ((is_list(Acc) andalso Acc =/= []) andalso al_pairp(al_cdr(Acc)))) of
        true -> Acc;
        false -> case al_truthy(begin
            E = al_car(Es),
            case (not al_truthy(member(al_nth(0, E), Acc))) of
                true ->
                    case al_truthy(xa_be_leaf_iv_dom_p(Idom, al_nth(1, E), Dbi)) of
                        true ->
                            case (not al_truthy(NeedZ)) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    xa_be_leaf_iv_z(xa_be_leaf_rw_av(An, al_nth(0, E), [var, al_nth(2, E)]))
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end) of
            true -> xa_be_leaf_rw_w2i_collect(An, Idom, Dbi, al_cdr(Es), NeedZ, al_cons(al_nth(0, al_car(Es)), Acc));
            false -> xa_be_leaf_rw_w2i_collect(An, Idom, Dbi, al_cdr(Es), NeedZ, Acc)
        end
    end.

%% Indexed W1/W2 divisor witness derivation using precomputed `wm`.
xa_be_leaf_rw_div_wit_wm(Ref, An, Wm, Dbn, I) ->
    Op = case al_truthy(I) of
        true -> xa_be_leaf_rw_op(I);
        false -> ""
    end,
    case (not (al_truthy(I) andalso
        al_truthy(xa_be_x64_leaf_in_p(Op, ["l.sdiv", "l.srem", "l.udiv", "l.urem"])) andalso
        (xa_be_leaf_rw_dty(I) =:= "i64"))) of
        true -> nil;
        false ->
            Dvo = xa_be_leaf_rw_arg(I, 1),
            W1 = ((is_list(Dvo) andalso Dvo =/= []) andalso
                (al_car(Dvo) =:= 'imm-i') andalso
                is_number(al_nth(1, Dvo)) andalso
                (not (al_cdr(xa_be_leaf_iv_word(al_nth(1, Dvo))) == 0))),
            case al_truthy(W1) of
                true -> al_cons(w1, al_cdr(xa_be_leaf_iv_word(al_nth(1, Dvo))));
                false -> case ((not (An =:= fail)) andalso al_truthy(xa_be_leaf_rw_vname(Dvo))) of
                    true -> xa_be_leaf_rw_w2_wm(Ref, An, Wm, Dbn, xa_be_leaf_rw_alias_src(Ref, xa_be_leaf_rw_vname(Dvo), 8));
                    false -> nil
                end
            end
    end.

%% Shared W1/W2 divisor witness derivation for a 64-bit integer division instruction `i` in block `dbn` of `ref`:
%% returns `('w1 . u)` (u nonzero normalized word), `('w2 . sar-p)`, or nil.
xa_be_leaf_rw_div_wit(Ref, An, Dbn, I) ->
    Op = case al_truthy(I) of
        true -> xa_be_leaf_rw_op(I);
        false -> ""
    end,
    case (not (al_truthy(I) andalso
        al_truthy(xa_be_x64_leaf_in_p(Op, ["l.sdiv", "l.srem", "l.udiv", "l.urem"])) andalso
        (xa_be_leaf_rw_dty(I) =:= "i64"))) of
        true -> nil;
        false ->
            Dvo = xa_be_leaf_rw_arg(I, 1),
            W1 = ((is_list(Dvo) andalso Dvo =/= []) andalso
                (al_car(Dvo) =:= 'imm-i') andalso
                is_number(al_nth(1, Dvo)) andalso
                (not (al_cdr(xa_be_leaf_iv_word(al_nth(1, Dvo))) == 0))),
            case al_truthy(W1) of
                true -> al_cons(w1, al_cdr(xa_be_leaf_iv_word(al_nth(1, Dvo))));
                false -> case ((not (An =:= fail)) andalso al_truthy(xa_be_leaf_rw_vname(Dvo))) of
                    true -> xa_be_leaf_rw_w2(Ref, An, Dbn, xa_be_leaf_rw_alias_src(Ref, xa_be_leaf_rw_vname(Dvo), 8));
                    false -> nil
                end
            end
    end.

%% The divisor value itself through single-source block parameters (a non-entry parameter every incoming reference
%% of which passes the same SSA value is that value).
xa_be_leaf_rw_alias_src(Ref, Nm, Fuel) ->
    D = xa_be_leaf_rw_def(Ref, Nm),
    Src = case (al_truthy(D) andalso
        (al_cdr(D) =:= param) andalso
        (not (al_car(D) =:= al_car(maps:get("order", Ref, nil)))) andalso
        (Fuel > 0)) of
        true ->
            xa_be_leaf_rw_single_src(
                xa_be_leaf_rw_refs_to(Ref, al_car(D)),
                xa_be_leaf_rw_pidx(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(Ref, al_car(D))), Nm, 0),
                nil
            );
        false -> nil
    end,
    case al_truthy(Src) of
        true -> xa_be_leaf_rw_alias_src(Ref, Src, al_wrap((Fuel - 1)));
        false -> Nm
    end.

xa_be_leaf_rw_single_src(Rs, J, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> Acc;
        false -> case al_truthy(begin
            A = xa_be_leaf_rw_vname(al_nth(J, al_nth(2, al_car(Rs)))),
            case al_truthy(A) of
                true ->
                    ((Acc =:= nil orelse Acc =:= []) orelse (A =:= Acc));
                false -> nil
            end
        end) of
            true -> xa_be_leaf_rw_single_src(al_cdr(Rs), J, xa_be_leaf_rw_vname(al_nth(J, al_nth(2, al_car(Rs)))));
            false -> nil
        end
    end.

%% (R9) Strip every `"u32"` attribute from division dn and attach `(attr nz t)` only with a re-derived full-width
%% witness (inherited `"nz"` is never trusted). Records the witness for the MIR verifier: `('w1 . u)` with u the
%% normalized nonzero divisor word, or `('w2 . sar-p)`.
xa_be_leaf_rw_r9(Ref, Dn) ->
    Ra = xa_be_leaf_rw_an(Ref),
    Ref1 = al_car(Ra),
    An = al_cdr(Ra),
    D = xa_be_leaf_rw_def(Ref1, Dn),
    I = case (al_truthy(D) andalso (not (al_cdr(D) =:= param))) of
        true -> al_cdr(D);
        false -> nil
    end,
    Op = case al_truthy(I) of
        true -> xa_be_leaf_rw_op(I);
        false -> ""
    end,
    case ((I =:= nil orelse I =:= []) orelse
        (not al_truthy(xa_be_x64_leaf_in_p(Op, ["l.sdiv", "l.srem", "l.udiv", "l.urem"]))) orelse
        (not (xa_be_leaf_rw_dty(I) =:= "i64"))) of
        true -> fail;
        false ->
            Wit = xa_be_leaf_rw_div_wit(Ref1, An, al_car(D), I),
            As = xa_be_leaf_rw_attrs_rm(xa_air_inst_attrs(I), ["u32", "nz"]),
            Ni = xa_air_mk_inst(
                xa_air_inst_dsts(I),
                xa_air_inst_op(I),
                xa_air_inst_args(I),
                xa_air_inst_facts(I),
                xa_air_inst_src(I),
                case al_truthy(Wit) of
                    true -> xa_append_fast(As, [["nz", true]]);
                    false -> As
                end
            ),
            xa_be_leaf_rw_log(
                al_put(xa_be_leaf_rw_repl_inst(Ref1, al_car(D), I, Ni), "nz", al_put(case al_null(maps:get("nz", Ref1, nil)) of
                    true -> #{};
                    false -> maps:get("nz", Ref1, nil)
                end, Dn, case al_truthy(Wit) of
                    true -> Wit;
                    false -> none
                end)),
                [
                    r9,
                    Dn,
                    case al_truthy(Wit) of
                        true -> al_car(Wit);
                        false -> none
                    end
                ]
            )
    end.

%% Split instruction list `is` at target instruction `ins`: returns `(pre . post)` with `(car post) == ins`, or nil.
xa_be_leaf_rw_r9g_split(Is, Ins, Pre) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> nil;
        false -> case (al_car(Is) =:= Ins) of
            true -> al_cons(lists:reverse(Pre), Is);
            false -> xa_be_leaf_rw_r9g_split(al_cdr(Is), Ins, al_cons(al_car(Is), Pre))
        end
    end.

%% True when every instruction in `pre` is replayable in PRE under `ref` and `an` (PRE_OPS, `bigs`, or witnessed division).
xa_be_leaf_rw_r9g_pre_ok_p(Ref, An, Dbn, Pre) ->
    case (Pre =:= nil orelse Pre =:= []) of
        true -> true;
        false -> case (al_truthy(xa_be_leaf_rw_pre_inst_p(al_car(Pre))) orelse
            al_truthy(xa_be_leaf_rw_pre_big_p(Ref, al_car(Pre))) orelse
            al_truthy(xa_be_leaf_rw_pre_ro_p(Ref, al_car(Pre))) orelse
            al_truthy(xa_be_leaf_rw_pre_mem_p(Ref, An, Dbn, al_car(Pre))) orelse
            ((not (An =:= fail)) andalso (not al_null(xa_be_leaf_rw_div_wit(Ref, An, Dbn, al_car(Pre)))))) of
            true -> xa_be_leaf_rw_r9g_pre_ok_p(Ref, An, Dbn, al_cdr(Pre));
            false -> nil
        end
    end.

%% True when a `('w2 . t)` witness on `dv = (l.sar w 3)` either comes from a loop-header parameter (where MIR `zwalk`
%% fails closed on revisited loop labels) OR its `l.sar` is defined in a block NOT dominated by the W2 branch (so the
%% `sar` is hoisted above the zero-test and MIR `wwalk` walks past the test on the shifted register).
xa_be_leaf_rw_r9g_sar_loop_p(Ref, An, Dbn, Dv) ->
    Dv0 = xa_be_leaf_rw_alias_src(Ref, Dv, 8),
    Sd = xa_be_leaf_rw_def(Ref, Dv0),
    Si = case (al_truthy(Sd) andalso (not (al_cdr(Sd) =:= param))) of
        true -> al_cdr(Sd);
        false -> nil
    end,
    W = case (al_truthy(Si) andalso
        (xa_be_leaf_rw_op(Si) =:= "l.sar") andalso
        al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Si, 1), 3))) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Si, 0));
        false -> nil
    end,
    Cfg = case (al_truthy(W) andalso (not (An =:= fail))) of
        true -> maps:get("cfg", An, nil);
        false -> nil
    end,
    K = case al_truthy(Cfg) of
        true -> xa_be_leaf_iv_ckey(Cfg, W);
        false -> nil
    end,
    D = case al_truthy(K) of
        true -> xa_be_leaf_rw_def(Ref, K);
        false -> nil
    end,
    Bi = case (al_truthy(D) andalso (al_cdr(D) =:= param)) of
        true -> xa_be_leaf_iv_bidx(An, al_car(D));
        false -> nil
    end,
    Sbi = case (al_truthy(Cfg) andalso al_truthy(Sd)) of
        true -> xa_be_leaf_iv_bidx(An, al_car(Sd));
        false -> nil
    end,
    W2Ok = case al_truthy(Sbi) of
        true ->
            xa_be_leaf_rw_r9g_w2_doms_sar_p(Ref, An, Sbi, Dbn, Dv0);
        false -> nil
    end,
    case case al_truthy(Bi) of true -> maps:is_key(Bi, maps:get("loops", An, nil)); false -> nil end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (not al_truthy(W2Ok))
    end.

xa_be_leaf_rw_r9g_w2_doms_sar_p(Ref, An, Sbi, Dbn, Dv0) ->
    xa_be_leaf_rw_r9g_w2ds_ns(Ref, An, Sbi, Dbn, Dv0, maps:get("order", Ref, nil)).

xa_be_leaf_rw_r9g_w2ds_ns(Ref, An, Sbi, Dbn, Dv0, Ns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> nil;
        false ->
            Tn = al_car(Ns),
            M = xa_be_leaf_rw_w2_at(Ref, An, Dbn, Dv0, Tn),
            Tbi = case al_truthy(M) of
                true -> xa_be_leaf_iv_bidx(An, Tn);
                false -> nil
            end,
            case (al_truthy(M) andalso
                al_truthy(Tbi) andalso
                al_truthy(xa_be_leaf_iv_dom_p(maps:get("idom", An, nil), Tbi, Sbi))) of
                true -> true;
                false -> xa_be_leaf_rw_r9g_w2ds_ns(Ref, An, Sbi, Dbn, Dv0, al_cdr(Ns))
            end
    end.

%% Split block `sbn` at `(pre . post)` into `(br (l.ne dv 0) ok bail)` and log `'R9g` with effect marker `ek`.
xa_be_leaf_rw_r9g_emit(Ref, Sbn, B, Pre, Post, Dv, Dn, Ek) ->
    Fr = xa_be_leaf_rw_freshes(Ref, [(Dn ++ "_r9gc"), (Dn ++ "_r9go"), (Dn ++ "_r9gb")], nil),
    Cn = al_nth(0, al_car(Fr)),
    Okn = al_nth(1, al_car(Fr)),
    Bln = al_nth(2, al_car(Fr)),
    Ci = xa_be_leaf_rw_mk(Cn, "b1", "l.ne", [[var, Dv], ['imm-i', 0]]),
    R1 = xa_be_leaf_rw_put_blk(
        al_cdr(Fr),
        xa_be_leaf_rb_mk(
            Sbn,
            xa_be_leaf_rb_params(B),
            xa_append_fast(Pre, [Ci]),
            xa_air_mk_term("br", [[var, Cn], ['blk-ref', Okn, nil], ['blk-ref', Bln, nil]], nil, nil),
            xa_be_leaf_rb_attrs(B)
        )
    ),
    R2 = xa_be_leaf_rw_put_blk(R1, xa_be_leaf_rb_mk(Okn, nil, Post, xa_be_leaf_rb_term(B), nil)),
    R3 = xa_be_leaf_rw_put_blk(R2, xa_be_leaf_rb_mk(Bln, nil, nil, xa_be_leaf_rw_bail_term(), ["cold"])),
    R4 = xa_be_leaf_rw_excl_split(
        al_put(R3, "order", xa_be_leaf_rw_splice(maps:get("order", R3, nil), Sbn, [Sbn, Okn, Bln])),
        Sbn,
        Okn
    ),
    xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(R4, [r9g, Sbn, Okn, Bln, Ek])).

%% True when every instruction in `is` is pure (zero effect entries in `em`).
xa_be_leaf_rw_r9g_no_eff_p(Is) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_leaf_rw_effect_op_p(xa_be_leaf_rw_op(al_car(Is)))) of
            true -> nil;
            false -> xa_be_leaf_rw_r9g_no_eff_p(al_cdr(Is))
        end
    end.

%% (R9g) Guarded division W2 injection at `touched-effect == false` for 64-bit `l.sdiv`/`l.srem`/`l.udiv`/`l.urem` `dn`
%% whose variable divisor `dv` has no W1/W2 witness (or a loop-header / hoisted-sar `('w2 . t)` witness whose MIR
%% `wwalk`/`zwalk` fails closed): splits `dbn` right before `dn` when `dbn` is untouched, OR splits `dv`'s strictly
%% dominating untouched definition block right after `dv` (hoisting the 1-cycle zero-test out of loops into PRE).
xa_be_leaf_rw_r9g(Ref, Dn) ->
    Ra = xa_be_leaf_rw_an(Ref),
    Ref1 = al_car(Ra),
    An = al_cdr(Ra),
    D = xa_be_leaf_rw_def(Ref1, Dn),
    Dbn = case (al_truthy(D) andalso (not (al_cdr(D) =:= param))) of
        true -> al_car(D);
        false -> nil
    end,
    Ins = case al_truthy(Dbn) of
        true -> al_cdr(D);
        false -> nil
    end,
    Op = case al_truthy(Ins) of
        true -> xa_be_leaf_rw_op(Ins);
        false -> ""
    end,
    Dv = case (al_truthy(Ins) andalso
        al_truthy(xa_be_x64_leaf_in_p(Op, ["l.sdiv", "l.srem", "l.udiv", "l.urem"])) andalso
        (xa_be_leaf_rw_dty(Ins) =:= "i64")) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 1));
        false -> nil
    end,
    Wit = case al_truthy(Dv) of
        true -> xa_be_leaf_rw_div_wit(Ref1, An, Dbn, Ins);
        false -> nil
    end,
    Need = case al_truthy(Dv) of
        true ->
            case (Wit =:= nil orelse Wit =:= []) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (al_car(Wit) =:= w2) of
                        true ->
                            case al_truthy(al_cdr(Wit)) of
                                true ->
                                    xa_be_leaf_rw_r9g_sar_loop_p(Ref1, An, Dbn, Dv);
                                false -> nil
                            end;
                        false -> nil
                    end
            end;
        false -> nil
    end,
    B = case al_truthy(Need) of
        true -> xa_be_leaf_rw_blk(Ref1, Dbn);
        false -> nil
    end,
    Sp = case al_truthy(B) of
        true -> xa_be_leaf_rw_r9g_split(xa_be_leaf_rb_insts(B), Ins, nil);
        false -> nil
    end,
    Tch = case al_truthy(Sp) of
        true -> xa_be_leaf_rw_touched(Ref1);
        false -> nil
    end,
    case (Sp =:= nil orelse Sp =:= []) of
        true -> fail;
        false -> case ((not maps:is_key(Dbn, Tch)) andalso
            al_truthy(xa_be_leaf_rw_r9g_pre_ok_p(Ref1, An, Dbn, al_car(Sp)))) of
            true -> xa_be_leaf_rw_r9g_emit(Ref1, Dbn, B, al_car(Sp), al_cdr(Sp), Dv, Dn, Dn);
            false -> Vd = xa_be_leaf_rw_def(Ref1, Dv),
            Vbn = case (is_list(Vd) andalso Vd =/= []) of
                true -> al_car(Vd);
                false -> nil
            end,
            Dbi = xa_be_leaf_iv_bidx(An, Dbn),
            Vbi = case al_truthy(Vbn) of
                true -> xa_be_leaf_iv_bidx(An, Vbn);
                false -> nil
            end,
            Vb = case (al_truthy(Vbn) andalso
                (not (Vbn =:= Dbn)) andalso
                (not maps:is_key(Vbn, Tch)) andalso
                al_truthy(Dbi) andalso
                al_truthy(Vbi) andalso
                al_truthy(xa_be_leaf_iv_dom_p(maps:get("idom", An, nil), Vbi, Dbi))) of
                true -> xa_be_leaf_rw_blk(Ref1, Vbn);
                false -> nil
            end,
            Vsp = case (Vb =:= nil orelse Vb =:= []) of
                true -> nil;
                false -> case (al_cdr(Vd) =:= param) of
                    true -> al_cons(nil, xa_be_leaf_rb_insts(Vb));
                    false -> S0 = xa_be_leaf_rw_r9g_split(xa_be_leaf_rb_insts(Vb), al_cdr(Vd), nil),
                    case al_truthy(S0) of
                        true -> al_cons(xa_append_fast(al_car(S0), [al_car(al_cdr(S0))]), al_cdr(al_cdr(S0)));
                        false -> nil
                    end
                end
            end,
            case (al_truthy(Vsp) andalso
                al_truthy(xa_be_leaf_rw_r9g_pre_ok_p(Ref1, An, Vbn, al_car(Vsp))) andalso
                al_truthy(xa_be_leaf_rw_r9g_no_eff_p(al_car(Vsp)))) of
                true -> xa_be_leaf_rw_r9g_emit(Ref1, Vbn, Vb, al_car(Vsp), al_cdr(Vsp), Dv, Dn, 'after-pure');
                false -> fail
            end
        end
    end.

%% (R15) Fuse the raw 0/1 selects R7b leaves for a let-bound compound bool phi. Every form is exact on `i64` / `b1`
%% values (no analysis needed): `nm = (l.select c (i 1) (i 0))` becomes `(l.zext (type i64) c)`; a range pair
%% `nm = (l.select c1 y (i 0))` with y the single-use 0/1 of c2 and `{c1, c2} = {x >= lo, x <= hi}` (signed, lo <= hi)
%% becomes `(l.zext (type i64) (l.ule (l.sub x lo) (hi - lo)))` (the signed interval maps onto [0, hi - lo] under the
%% wrapping subtraction); and `nm = (l.select (l.eq t (i 0)) a b)` with t the single-use 0/1 of c (and the test read
%% once) becomes `(l.select c b a)` (ne keeps the arm order). Returns the new ref (analysis dirtied, names from `xa-be-leaf-rw-fresh`) or 'fail.
xa_be_leaf_rw_r15(Ref, Nm) ->
    D = xa_be_leaf_rw_def(Ref, Nm),
    Ins = case ((is_list(D) andalso D =/= []) andalso (not (al_cdr(D) =:= param))) of
        true -> al_cdr(D);
        false -> nil
    end,
    Sel = case al_truthy(Ins) of
        true ->
            ((xa_be_leaf_rw_op(Ins) =:= "l.select") andalso (xa_list_len(xa_air_inst_args(Ins)) =:= 3));
        false -> nil
    end,
    C = case al_truthy(Sel) of
        true -> xa_be_leaf_rw_r15_b1(Ref, xa_be_leaf_rw_arg(Ins, 0));
        false -> nil
    end,
    case (C =:= nil orelse C =:= []) of
        true -> fail;
        false -> case al_truthy(xa_be_leaf_rw_r15_eqz(Ref, C)) of
            true -> xa_be_leaf_rw_r15_swap(Ref, al_car(D), Ins, Nm, xa_be_leaf_rw_r15_eqz(Ref, C));
            false -> case (not (xa_be_leaf_rw_dty(Ins) =:= "i64")) of
                true -> fail;
                false -> case (al_truthy(xa_be_leaf_rw_r15_imm_eq(xa_be_leaf_rw_arg(Ins, 1), 1)) andalso
                    al_truthy(xa_be_leaf_rw_r15_imm_eq(xa_be_leaf_rw_arg(Ins, 2), 0))) of
                    true -> xa_be_leaf_rw_r15_set(Ref, al_car(D), Ins, Nm, nil, C);
                    false -> case al_truthy(xa_be_leaf_rw_r15_imm_eq(xa_be_leaf_rw_arg(Ins, 2), 0)) of
                        true -> xa_be_leaf_rw_r15_range(Ref, al_car(D), Ins, Nm, C);
                        false -> fail
                    end
                end
            end
        end
    end.

%% The `b1` variable name of operand o, else nil.
xa_be_leaf_rw_r15_b1(Ref, O) ->
    V = xa_be_leaf_rw_vname(O),
    case (al_truthy(V) andalso (xa_be_leaf_rw_ty(Ref, V) =:= "b1")) of
        true -> V;
        false -> nil
    end.

%% The `b1` c when `i64` t is `(l.zext (type i64) c)` or `(l.select c (i 1) (i 0))`, else nil.
xa_be_leaf_rw_r15_01(Ref, T) ->
    I = case al_truthy(T) of
        true -> xa_be_leaf_rw_dinst(Ref, T);
        false -> nil
    end,
    case ((I =:= nil orelse I =:= []) orelse (not (xa_be_leaf_rw_dty(I) =:= "i64"))) of
        true -> nil;
        false -> case ((xa_be_leaf_rw_op(I) =:= "l.zext") andalso al_truthy(xa_be_leaf_rw_r15_zext_b1(Ref, I))) of
            true -> xa_be_leaf_rw_r15_zext_b1(Ref, I);
            false -> case ((xa_be_leaf_rw_op(I) =:= "l.select") andalso
                (xa_list_len(xa_air_inst_args(I)) =:= 3) andalso
                al_truthy(xa_be_leaf_rw_r15_imm_eq(xa_be_leaf_rw_arg(I, 1), 1)) andalso
                al_truthy(xa_be_leaf_rw_r15_imm_eq(xa_be_leaf_rw_arg(I, 2), 0))) of
                true -> xa_be_leaf_rw_r15_b1(Ref, xa_be_leaf_rw_arg(I, 0));
                false -> case al_truthy(T) of
                    true -> nil;
                    false -> nil
                end
            end
        end
    end.

%% The `b1` source of `(l.zext (type i64) c)` instruction i, else nil.
xa_be_leaf_rw_r15_zext_b1(Ref, I) ->
    As = xa_air_inst_args(I),
    case ((xa_list_len(As) =:= 2) andalso
        al_pairp(al_car(As)) andalso
        (al_car(al_car(As)) =:= 'imm-type') andalso
        (al_str(al_nth(1, al_car(As))) =:= "i64")) of
        true -> xa_be_leaf_rw_r15_b1(Ref, al_nth(1, As));
        false -> nil
    end.

%% `(c . eq-p)` when `b1` e is `(l.eq t (i 0))` / `(l.ne t (i 0))` (either order) with t the 0/1 of c, e and t each
%% read once (so the test and the 0/1 both die once the select reads c), else nil.
xa_be_leaf_rw_r15_eqz(Ref, E) ->
    I = xa_be_leaf_rw_dinst(Ref, E),
    Op = case al_truthy(I) of
        true -> xa_be_leaf_rw_op(I);
        false -> ""
    end,
    Ok = case al_truthy(I) of
        true ->
            (((Op =:= "l.eq") orelse (Op =:= "l.ne")) andalso (xa_list_len(xa_air_inst_args(I)) =:= 2));
        false -> nil
    end,
    A0 = case al_truthy(Ok) of
        true -> xa_be_leaf_rw_arg(I, 0);
        false -> nil
    end,
    A1 = case al_truthy(Ok) of
        true -> xa_be_leaf_rw_arg(I, 1);
        false -> nil
    end,
    T0 = case (not al_truthy(Ok)) of
        true -> nil;
        false -> case al_truthy(xa_be_leaf_rw_r15_imm_eq(A1, 0)) of
            true -> xa_be_leaf_rw_vname(A0);
            false -> case al_truthy(xa_be_leaf_rw_r15_imm_eq(A0, 0)) of
                true -> xa_be_leaf_rw_vname(A1);
                false -> nil
            end
        end
    end,
    C = case (al_truthy(T0) andalso
        (xa_be_leaf_rw_nuses(Ref, E) =:= 1) andalso
        (xa_be_leaf_rw_nuses(Ref, T0) =:= 1)) of
        true -> xa_be_leaf_rw_r15_01(Ref, T0);
        false -> nil
    end,
    case al_truthy(C) of
        true -> al_cons(C, (Op =:= "l.eq"));
        false -> nil
    end.

%% True when operand o is an immediate whose signed 64-bit word is k.
xa_be_leaf_rw_r15_imm_eq(O, K) ->
    W = xa_be_leaf_rw_imm_s(O),
    case al_truthy(W) of true -> (W == K); false -> nil end.

%% Replace the select ins (nm, block bn) by `(l.select c b a)` for an eq test, `(l.select c a b)` for ne.
xa_be_leaf_rw_r15_swap(Ref, Bn, Ins, Nm, Ce) ->
    A = xa_be_leaf_rw_arg(Ins, 1),
    B = xa_be_leaf_rw_arg(Ins, 2),
    xa_be_leaf_rw_dirty(
        xa_be_leaf_rw_log(
            xa_be_leaf_rw_repl_inst(
                Ref,
                Bn,
                Ins,
                xa_air_mk_inst(
                    xa_air_inst_dsts(Ins),
                    "l.select",
                    [
                        [var, al_car(Ce)],
                        case al_truthy(al_cdr(Ce)) of
                            true -> B;
                            false -> A
                        end,
                        case al_truthy(al_cdr(Ce)) of
                            true -> A;
                            false -> B
                        end
                    ],
                    xa_air_inst_facts(Ins),
                    xa_air_inst_src(Ins),
                    xa_air_inst_attrs(Ins)
                )
            ),
            [r15, Bn, Nm]
        )
    ).

%% Replace ins (nm, block bn) by `[pre...] nm = (l.zext (type i64) c)`.
xa_be_leaf_rw_r15_set(Ref, Bn, Ins, Nm, Pre, C) ->
    xa_be_leaf_rw_dirty(
        xa_be_leaf_rw_log(
            xa_be_leaf_rw_repl_inst_many(
                Ref,
                Bn,
                Ins,
                xa_append_fast(
                    Pre,
                    [
                        xa_air_mk_inst(
                            xa_air_inst_dsts(Ins),
                            "l.zext",
                            [['imm-type', "i64"], [var, C]],
                            nil,
                            xa_air_inst_src(Ins),
                            nil
                        )
                    ]
                )
            ),
            [r15, Bn, Nm]
        )
    ).

%% Range pair: nm = (l.select c1 y (i 0)) with y single-use and the 0/1 of c2, c1 and c2 a lower and an upper signed
%% bound on the same `i64` x with lo <= hi; unless lo is 0, c1 or c2 must be single-use, so the fold never grows the
%% clone (the two-instruction `l.sub` / `l.ule` replaces y and a dying compare).
xa_be_leaf_rw_r15_range(Ref, Bn, Ins, Nm, C1) ->
    Y = xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 1)),
    C2 = case (al_truthy(Y) andalso (xa_be_leaf_rw_nuses(Ref, Y) =:= 1)) of
        true -> xa_be_leaf_rw_r15_01(Ref, Y);
        false -> nil
    end,
    B1 = case al_truthy(C2) of
        true -> xa_be_leaf_rw_r15_bound(Ref, C1);
        false -> nil
    end,
    B2 = case al_truthy(C2) of
        true -> xa_be_leaf_rw_r15_bound(Ref, C2);
        false -> nil
    end,
    Lo = case ((B1 =:= nil orelse B1 =:= []) orelse (B2 =:= nil orelse B2 =:= [])) of
        true -> nil;
        false -> case ((al_nth(1, B1) =:= lo) andalso (al_nth(1, B2) =:= hi)) of
            true -> al_nth(2, B1);
            false -> case ((al_nth(1, B1) =:= hi) andalso (al_nth(1, B2) =:= lo)) of
                true -> al_nth(2, B2);
                false -> nil
            end
        end
    end,
    Hi = case (Lo =:= nil orelse Lo =:= []) of
        true -> nil;
        false -> case (al_nth(1, B1) =:= hi) of
            true -> al_nth(2, B1);
            false -> al_nth(2, B2)
        end
    end,
    case ((Lo =:= nil orelse Lo =:= []) orelse
        (not (al_car(B1) =:= al_car(B2))) orelse
        (Lo > Hi) orelse
        (not ((Lo == 0) orelse
            (xa_be_leaf_rw_nuses(Ref, C1) =:= 1) orelse
            (xa_be_leaf_rw_nuses(Ref, C2) =:= 1)))) of
        true -> fail;
        false ->
            R = xa_be_leaf_rw_chk_insts(Ref, Nm, [var, al_car(B1)], Lo, Hi),
            Is = xa_be_leaf_rw_r15_norm(al_nth(1, R), nil),
            xa_be_leaf_rw_r15_set(al_nth(0, R), Bn, Ins, Nm, Is, al_nth(2, R))
    end.

%% Word-normalize the immediates of the range-check instructions is (`xa-be-leaf-iv-word`).
xa_be_leaf_rw_r15_norm(Is, Acc) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> lists:reverse(Acc);
        false ->
            I = al_car(Is),
            xa_be_leaf_rw_r15_norm(
                al_cdr(Is),
                al_cons(xa_air_mk_inst(
                    xa_air_inst_dsts(I),
                    xa_air_inst_op(I),
                    xa_be_leaf_rw_r15_wargs(xa_air_inst_args(I), nil),
                    nil,
                    nil,
                    nil
                ), Acc)
            )
    end.

xa_be_leaf_rw_r15_wargs(As, Acc) ->
    case (As =:= nil orelse As =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_car(As)) andalso (al_car(al_car(As)) =:= 'imm-i')) of
            true -> xa_be_leaf_rw_r15_wargs(
                al_cdr(As),
                al_cons(['imm-i', al_car(xa_be_leaf_iv_word(al_nth(1, al_car(As))))], Acc)
            );
            false -> xa_be_leaf_rw_r15_wargs(al_cdr(As), al_cons(al_car(As), Acc))
        end
    end.

%% `(x side k)` for a `b1` signed bound c on `i64` variable x: side 'lo for `x >= k` (`x > k - 1`, `k <= x`, ...), 'hi
%% for `x <= k`, with k the bound's signed word (an exclusive bound at the end of the signed range fails), else nil.
xa_be_leaf_rw_r15_bound(Ref, C) ->
    I = xa_be_leaf_rw_dinst(Ref, C),
    Op = case al_truthy(I) of
        true -> xa_be_leaf_rw_op(I);
        false -> ""
    end,
    Ok = case al_truthy(I) of
        true ->
            ((xa_list_len(xa_air_inst_args(I)) =:= 2) andalso (xa_be_leaf_rw_dty(I) =:= "b1"));
        false -> nil
    end,
    A0 = case al_truthy(Ok) of
        true -> xa_be_leaf_rw_arg(I, 0);
        false -> nil
    end,
    A1 = case al_truthy(Ok) of
        true -> xa_be_leaf_rw_arg(I, 1);
        false -> nil
    end,
    Xv = case (not al_truthy(Ok)) of
        true -> nil;
        false -> case (al_truthy(xa_be_leaf_rw_imm_s(A1)) andalso al_truthy(xa_be_leaf_rw_vname(A0))) of
            true -> xa_be_leaf_rw_vname(A0);
            false -> case (al_truthy(xa_be_leaf_rw_imm_s(A0)) andalso al_truthy(xa_be_leaf_rw_vname(A1))) of
                true -> xa_be_leaf_rw_vname(A1);
                false -> nil
            end
        end
    end,
    Left = case al_truthy(Xv) of
        true ->
            case al_truthy(xa_be_leaf_rw_vname(A0)) of
                true ->
                    (xa_be_leaf_rw_vname(A0) =:= Xv);
                false -> nil
            end;
        false -> nil
    end,
    K = case al_truthy(Xv) of
        true ->
            case al_truthy(Left) of
                true -> xa_be_leaf_rw_imm_s(A1);
                false -> xa_be_leaf_rw_imm_s(A0)
            end;
        false -> nil
    end,
    Sop = case (Xv =:= nil orelse Xv =:= []) of
        true -> "";
        false -> case al_truthy(Left) of
            true -> Op;
            false -> case (Op =:= "l.ge") of
                true -> "l.le";
                false -> case (Op =:= "l.le") of
                    true -> "l.ge";
                    false -> case (Op =:= "l.gt") of
                        true -> "l.lt";
                        false -> case (Op =:= "l.lt") of
                            true -> "l.gt";
                            false -> ""
                        end
                    end
                end
            end
        end
    end,
    case ((Xv =:= nil orelse Xv =:= []) orelse (not (xa_be_leaf_rw_ty(Ref, Xv) =:= "i64"))) of
        true -> nil;
        false -> case (Sop =:= "l.ge") of
            true -> [Xv, lo, K];
            false -> case (Sop =:= "l.le") of
                true -> [Xv, hi, K];
                false -> case ((Sop =:= "l.gt") andalso (K < xa_be_leaf_iv_smax())) of
                    true -> [Xv, lo, (K + 1)];
                    false -> case ((Sop =:= "l.lt") andalso (K > ((0 - xa_be_leaf_iv_smax()) - 1))) of
                        true -> [Xv, hi, (K - 1)];
                        false -> nil
                    end
                end
            end
        end
    end.

%% (R16) A tagged word `(= (w i64) (l.val.bits y))` of a fix.word `(l.fix.word x)` becomes x itself when x's low 3
%% bits are structurally zero (`xa-be-leaf-rw-r14-zs-p`): the fix.word's bits are then x on every reading. y may also be
%% the parameter of a block with exactly one incoming edge that passes such a fix.word (that edge's source dominates
%% the block, so x dominates w). Exact; removes the word reads R6 leaves on read-result returns so R12 can cancel them.
xa_be_leaf_rw_r16(Ref, W) ->
    X = xa_be_leaf_rw_r16_x(Ref, W),
    case al_truthy(X) of
        true -> xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(xa_be_leaf_rw_del_def(xa_be_leaf_rw_subst(Ref, W, [var, X]), W, r16), [r16, W]));
        false -> fail
    end.

%% The structurally `Z` fix.word operand x that R16 substitutes for word w, else nil (also the R16 candidate filter).
xa_be_leaf_rw_r16_x(Ref, W) ->
    I = xa_be_leaf_rw_dop(Ref, W, "l.val.bits"),
    Wd = xa_be_leaf_rw_def(Ref, W),
    Wbn = case (is_list(Wd) andalso Wd =/= []) of
        true -> al_car(Wd);
        false -> nil
    end,
    X = case (al_truthy(I) andalso
        al_truthy(Wbn) andalso
        (xa_list_len(xa_air_inst_args(I)) =:= 1) andalso
        (xa_be_leaf_rw_dty(I) =:= "i64")) of
        true -> xa_be_leaf_rw_r16_src(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(I, 0)), Wbn);
        false -> nil
    end,
    case (al_truthy(X) andalso
        al_truthy(xa_be_leaf_rw_r14_zs_p(Ref, X)) andalso
        al_truthy(xa_be_leaf_rw_r16_ret_p(Ref, W, Wbn, xa_be_leaf_rw_sites(Ref, W)))) of
        true -> X;
        false -> nil
    end.

%% True when w's only read is one `(l.sar|l.shr w (i 3))` in w's block wbn whose only read is wbn's `ret` (an R6
%% return conversion).
xa_be_leaf_rw_r16_ret_p(Ref, W, Wbn, Ss) ->
    S = case ((is_list(Ss) andalso Ss =/= []) andalso
        al_null(al_cdr(Ss)) andalso
        (al_nth(1, al_car(Ss)) =:= inst) andalso
        (al_nth(0, al_car(Ss)) =:= Wbn)) of
        true -> al_car(Ss);
        false -> nil
    end,
    T1 = case al_truthy(S) of
        true -> xa_be_leaf_rw_d0(al_nth(2, S));
        false -> nil
    end,
    S2 = case (al_truthy(T1) andalso al_truthy(xa_be_leaf_rw_sar_a_uses_p(Ss, W, 3, nil))) of
        true -> xa_be_leaf_rw_sites(Ref, T1);
        false -> nil
    end,
    ((is_list(S2) andalso S2 =/= []) andalso
        al_null(al_cdr(S2)) andalso
        (al_nth(1, al_car(S2)) =:= term) andalso
        (al_nth(0, al_car(S2)) =:= Wbn) andalso
        (al_str(xa_air_term_op(al_nth(2, al_car(S2)))) =:= "ret")).

%% The fix.word operand x of y, else nil. y is w's only use and either the fix.word itself, defined in w's block wbn or
%% in wbn's single predecessor, or wbn's parameter fed by the single incoming edge with a fix.word defined in that
%% edge's source; the fix.word has no other use. So the word dies with the rewrite and no raw value is stretched past
%% wbn and its predecessor.
xa_be_leaf_rw_r16_src(Ref, Y, Wbn) ->
    D = case al_truthy(Y) of
        true -> xa_be_leaf_rw_def(Ref, Y);
        false -> nil
    end,
    Rs = case (Wbn =:= al_car(maps:get("order", Ref, nil))) of
        true -> nil;
        false -> xa_be_leaf_rw_refs_to(Ref, Wbn)
    end,
    Pb = case ((is_list(Rs) andalso Rs =/= []) andalso
        al_null(al_cdr(Rs)) andalso
        (not (al_nth(0, al_car(Rs)) =:= Wbn))) of
        true -> al_nth(0, al_car(Rs));
        false -> nil
    end,
    J = case (al_truthy(Pb) andalso
        (is_list(D) andalso D =/= []) andalso
        (al_cdr(D) =:= param) andalso
        (al_car(D) =:= Wbn)) of
        true -> xa_be_leaf_rw_pidx(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(Ref, Wbn)), Y, 0);
        false -> nil
    end,
    Z = case al_truthy(J) of
        true -> xa_be_leaf_rw_vname(al_nth(J, al_nth(2, al_car(Rs))));
        false -> case ((is_list(D) andalso D =/= []) andalso (not (al_cdr(D) =:= param))) of
            true -> Y;
            false -> nil
        end
    end,
    Zd = case al_truthy(Z) of
        true -> xa_be_leaf_rw_def(Ref, Z);
        false -> nil
    end,
    case ((is_list(Zd) andalso Zd =/= []) andalso
        (xa_be_leaf_rw_nuses(Ref, Y) =:= 1) andalso
        (xa_be_leaf_rw_nuses(Ref, Z) =:= 1) andalso
        al_truthy(case al_truthy(J) of
            true -> (al_car(Zd) =:= Pb);
            false ->
                case (al_car(Zd) =:= Wbn) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case al_truthy(Pb) of true -> (al_car(Zd) =:= Pb); false -> nil end
                end
        end)) of
        true -> xa_be_leaf_rw_r14_fixw(Ref, Z);
        false -> nil
    end.

%% Match `(call.rt (sym rt_b_{u8,i32,i64,f64}_vec_make) k-op init-op)` for destination `dn`, `1 <= k*eb <= 2048` cumulative.
xa_be_leaf_rw_r5a_ta(Ref, Ns, Is, Acc) ->
    case (is_list(Is) andalso Is =/= []) of
        true -> I = al_car(Is),
        xa_be_leaf_rw_r5a_ta(
            Ref,
            Ns,
            al_cdr(Is),
            case ((xa_be_leaf_rw_op(I) =:= "l.alloca") andalso
                al_pairp(xa_air_inst_args(I)) andalso
                (al_car(xa_be_leaf_rw_arg(I, 0)) =:= 'imm-i')) of
                true -> al_wrap((Acc + xa_be_leaf_align16(al_nth(1, xa_be_leaf_rw_arg(I, 0)))));
                false -> Acc
            end
        );
        false -> case (Ns =:= nil orelse Ns =:= []) of
            true -> Acc;
            false -> xa_be_leaf_rw_r5a_ta(Ref, al_cdr(Ns), xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(Ref, al_car(Ns))), Acc)
        end
    end.

xa_be_leaf_rw_r5a_const(Ref, O) ->
    Hi = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(O), "h.const"),
    A0 = case (al_truthy(Hi) andalso (xa_be_leaf_rw_dty(Hi) =:= "val")) of
        true -> xa_be_leaf_rw_arg(Hi, 0);
        false -> nil
    end,
    case ((is_list(A0) andalso A0 =/= []) andalso
        (al_car(A0) =:= 'imm-i') andalso
        is_number(al_nth(1, A0)) andalso
        (not is_float(al_nth(1, A0))) andalso
        al_truthy(xa_be_leaf_iv_fix_p(al_nth(1, A0)))) of
        true -> al_nth(1, A0);
        false -> nil
    end.

%% Constant initial fill bits for `rt_b_f64_vec_make`: accepts an exact IEEE-754 integer `h.const (i n)` (`|n| <= 2^53`,
%% identical under all 4 rounding modes with zero `FE_INEXACT`; generic `>=`/`<=` safely declines BigInts) or a static `f64`.
xa_be_leaf_rw_r5a_f64_init(Ref, O) ->
    Hi = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(O), "h.const"),
    A0 = case (al_truthy(Hi) andalso (xa_be_leaf_rw_dty(Hi) =:= "val")) of
        true -> xa_be_leaf_rw_arg(Hi, 0);
        false -> nil
    end,
    F64s = maps:get("f64s", Ref, nil),
    case ((is_list(A0) andalso A0 =/= []) andalso
        (al_car(A0) =:= 'imm-i') andalso
        is_number(al_nth(1, A0)) andalso
        (not is_float(al_nth(1, A0))) andalso
        (al_nth(1, A0) >= -9007199254740992) andalso
        (al_nth(1, A0) =< 9007199254740992)) of
        true -> xa_be_a64_f64_to_bits(al_f64(al_nth(1, A0)));
        false -> case (is_map(F64s) andalso
            (is_list(A0) andalso A0 =/= []) andalso
            (al_car(A0) =:= 'imm-data') andalso
            maps:is_key(al_str(al_nth(1, A0)), F64s)) of
            true -> xa_be_a64_f64_to_bits(maps:get(al_str(al_nth(1, A0)), F64s, nil));
            false -> nil
        end
    end.

xa_be_leaf_rw_r5a_make_info(Ref, Dn) ->
    D = xa_be_leaf_rw_def(Ref, Dn),
    Abn = case (al_truthy(D) andalso (not (al_cdr(D) =:= param))) of
        true -> al_car(D);
        false -> nil
    end,
    Ci = case al_truthy(Abn) of
        true -> al_cdr(D);
        false -> nil
    end,
    Rs = case al_truthy(Ci) of
        true -> xa_be_leaf_rw_rt_sym(Ci);
        false -> ""
    end,
    Spec = case (Rs =:= "rt_b_u8_vec_make") of
        true -> ["i8", 1, "rt_fbip_u8_vec_set", "rt_b_u8_vec_set", "rt_b_u8_vec_ref", "rt_b_u8_vec_len", 248];
        false -> case (Rs =:= "rt_b_i32_vec_make") of
            true -> ["i32", 4, "rt_fbip_i32_vec_set", "rt_b_i32_vec_set", "rt_b_i32_vec_ref", "rt_b_i32_vec_len", 184];
            false -> case (Rs =:= "rt_b_i64_vec_make") of
                true -> ["i64", 8, "rt_fbip_i64_vec_set", "rt_b_i64_vec_set", "rt_b_i64_vec_ref", "rt_b_i64_vec_len", 136];
                false -> case (Rs =:= "rt_b_f64_vec_make") of
                    true -> ["f64", 8, "rt_fbip_f64_vec_set", "rt_b_f64_vec_set", "rt_b_f64_vec_ref", "rt_b_f64_vec_len", 56];
                    false -> nil
                end
            end
        end
    end,
    F64P = case al_truthy(Spec) of true -> (al_nth(0, Spec) =:= "f64"); false -> nil end,
    K = case (al_truthy(Spec) andalso (xa_list_len(xa_air_inst_args(Ci)) =:= 3)) of
        true -> xa_be_leaf_rw_r5a_const(Ref, xa_be_leaf_rw_arg(Ci, 1));
        false -> nil
    end,
    Init = case al_truthy(K) of
        true ->
            case al_truthy(F64P) of
                true -> xa_be_leaf_rw_r5a_f64_init(Ref, xa_be_leaf_rw_arg(Ci, 2));
                false -> xa_be_leaf_rw_r5a_const(Ref, xa_be_leaf_rw_arg(Ci, 2))
            end;
        false -> nil
    end,
    Eb = case al_truthy(Spec) of
        true -> al_nth(1, Spec);
        false -> 0
    end,
    KOk = case al_truthy(Spec) of
        true ->
            (is_number(K) andalso
                (not is_float(K)) andalso
                (K >= 1) andalso
                (K =< al_wrap(al_div(2048, Eb))));
        false -> nil
    end,
    RawB = case al_truthy(KOk) of
        true -> al_wrap((K * Eb));
        false -> 0
    end,
    AlB = case (RawB > 0) of
        true -> xa_be_leaf_align16(RawB);
        false -> 0
    end,
    InitOk = case (not (Init =:= nil orelse Init =:= [])) of
        true ->
            case al_truthy(F64P) of
                true -> true;
                false -> case (Eb =:= 1) of
                    true -> ((Init >= 0) andalso (Init =< 255));
                    false -> case (Eb =:= 4) of
                        true -> ((Init >= -2147483648) andalso (Init =< 2147483647));
                        false -> true
                    end
                end
            end;
        false -> nil
    end,
    case (al_truthy(KOk) andalso
        al_truthy(InitOk) andalso
        (RawB =< 2048) andalso
        (al_wrap((xa_be_leaf_rw_r5a_ta(Ref, maps:get("order", Ref, nil), nil, 0) + AlB)) =< 2048)) of
        true -> [Abn, Ci, al_nth(0, Spec), Eb, K, Init, AlB, Spec];
        false -> nil
    end.

%% Greatest-fixpoint closed SSA value network `vset` from `dn`.
xa_be_leaf_rw_r5a_edge_p(Rs, J, Vset, AllP) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> AllP;
        false ->
            Vn = xa_be_leaf_rw_vname(al_nth(J, al_nth(2, al_car(Rs)))),
            In = case al_truthy(Vn) of true -> maps:is_key(Vn, Vset); false -> nil end,
            case (al_truthy(AllP) andalso (not al_truthy(In))) of
                true -> nil;
                false -> case ((not al_truthy(AllP)) andalso al_truthy(In)) of
                    true -> true;
                    false -> xa_be_leaf_rw_r5a_edge_p(al_cdr(Rs), J, Vset, AllP)
                end
            end
    end.

%% Extra `u8-vec` multi-byte word setter/getter symbols admitted on stack-scratch `u8-vec` allocations.
xa_be_leaf_rw_r5a_u8_set_p(Rs) ->
    ((Rs =:= "rt_fbip_u8_vec_set_u16") orelse
        (Rs =:= "rt_b_u8_vec_set_u16") orelse
        (Rs =:= "rt_fbip_u8_vec_set_u32") orelse
        (Rs =:= "rt_b_u8_vec_set_u32") orelse
        (Rs =:= "rt_fbip_u8_vec_set_u56") orelse
        (Rs =:= "rt_b_u8_vec_set_u56")).

xa_be_leaf_rw_r5a_u8_get_p(Rs) ->
    ((Rs =:= "rt_b_u8_vec_u16_at") orelse
        (Rs =:= "rt_b_u8_vec_u32_at") orelse
        (Rs =:= "rt_b_u8_vec_u56_at")).

%% Byte width of an element or multi-byte `u8-vec` load/store type `ty` against `spec`, or `0` when disallowed.
xa_be_leaf_rw_r5a_mem_w(Spec, Ty) ->
    case (Ty =:= al_nth(0, Spec)) of
        true -> al_nth(1, Spec);
        false -> case ((al_nth(1, Spec) =:= 1) andalso (al_nth(0, Spec) =:= "i8")) of
            true -> case (Ty =:= "i16") of
                true -> 2;
                false -> case (Ty =:= "i32") of
                    true -> 4;
                    false -> case (Ty =:= "i64") of
                        true -> 8;
                        false -> 0
                    end
                end
            end;
            false -> 0
        end
    end.

xa_be_leaf_rw_r5a_grow(Ref, Spec, Ns, Ps, J, Rs, B, Is, Vset, Chg) ->
    case (is_list(Ps) andalso Ps =/= []) of
        true -> Pn = al_car(al_car(Ps)),
        Hit = case (not maps:is_key(Pn, Vset)) of
            true ->
                case (is_list(Rs) andalso Rs =/= []) of
                    true ->
                        case (al_str(xa_air_v_param_type(al_car(Ps))) =:= "val") of
                            true ->
                                xa_be_leaf_rw_r5a_edge_p(Rs, J, Vset, nil);
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end,
        xa_be_leaf_rw_r5a_grow(
            Ref,
            Spec,
            Ns,
            al_cdr(Ps),
            al_wrap((J + 1)),
            Rs,
            B,
            Is,
            case al_truthy(Hit) of
                true -> al_put(Vset, Pn, true);
                false -> Vset
            end,
            case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Hit end
        );
        false -> case (is_list(Is) andalso Is =/= []) of
            true -> I = al_car(Is),
            D0 = xa_be_leaf_rw_d0(I),
            Op = xa_be_leaf_rw_op(I),
            Sym = xa_be_leaf_rw_rt_sym(I),
            Hit_1 = case al_truthy(D0) of
                true ->
                    case (not maps:is_key(D0, Vset)) of
                        true ->
                            case ((Op =:= "h.refine") andalso maps:is_key(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(I, 0)), Vset)) of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case al_truthy(xa_be_leaf_rw_cold_p(B)) of
                                        true ->
                                            case ((Sym =:= al_nth(2, Spec)) orelse
                                                (Sym =:= al_nth(3, Spec)) orelse
                                                ((al_nth(1, Spec) =:= 1) andalso al_truthy(xa_be_leaf_rw_r5a_u8_set_p(Sym)))) of
                                                true ->
                                                    ((xa_list_len(xa_air_inst_args(I)) =:= 4) andalso
                                                        maps:is_key(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(I, 1)), Vset));
                                                false -> nil
                                            end;
                                        false -> nil
                                    end
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xa_be_leaf_rw_r5a_grow(
                Ref,
                Spec,
                Ns,
                nil,
                0,
                nil,
                B,
                al_cdr(Is),
                case al_truthy(Hit_1) of
                    true -> al_put(Vset, D0, true);
                    false -> Vset
                end,
                case Chg of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> Hit_1 end
            );
            false -> case (is_list(Ns) andalso Ns =/= []) of
                true -> Bn = al_car(Ns),
                Nb = xa_be_leaf_rw_blk(Ref, Bn),
                Ent = (Bn =:= al_car(maps:get("order", Ref, nil))),
                xa_be_leaf_rw_r5a_grow(
                    Ref,
                    Spec,
                    al_cdr(Ns),
                    case al_truthy(Ent) of
                        true -> nil;
                        false -> xa_be_leaf_rb_params(Nb)
                    end,
                    0,
                    case al_truthy(Ent) of
                        true -> nil;
                        false -> xa_be_leaf_rw_refs_to(Ref, Bn)
                    end,
                    Nb,
                    xa_be_leaf_rb_insts(Nb),
                    Vset,
                    Chg
                );
                false -> case al_truthy(Chg) of
                    true -> xa_be_leaf_rw_r5a_grow(Ref, Spec, maps:get("order", Ref, nil), nil, 0, nil, nil, nil, Vset, nil);
                    false -> xa_be_leaf_rw_r5a_prune(Ref, Spec, maps:keys(Vset), Vset, #{})
                end
            end
        end
    end.

xa_be_leaf_rw_r5a_pidx(Ps, V, I) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> -1;
        false -> case (al_car(al_car(Ps)) =:= V) of
            true -> I;
            false -> xa_be_leaf_rw_r5a_pidx(al_cdr(Ps), V, al_wrap((I + 1)))
        end
    end.

xa_be_leaf_rw_r5a_prune(Ref, Spec, Ks, Vset, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true ->
            case (al_len(Acc) =:= al_len(Vset)) of
                true -> Vset;
                false -> xa_be_leaf_rw_r5a_prune(Ref, Spec, maps:keys(Acc), Acc, #{})
            end;
        false ->
            V = al_car(Ks),
            D = xa_be_leaf_rw_def(Ref, V),
            Ok = case (D =:= nil orelse D =:= []) of
                true -> nil;
                false -> case (al_cdr(D) =:= param) of
                    true -> Bn = al_car(D),
                    J = xa_be_leaf_rw_r5a_pidx(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(Ref, Bn)), V, 0),
                    Rs = xa_be_leaf_rw_refs_to(Ref, Bn),
                    case (not (Bn =:= al_car(maps:get("order", Ref, nil)))) of
                        true ->
                            case (J >= 0) of
                                true ->
                                    case (is_list(Rs) andalso Rs =/= []) of
                                        true ->
                                            xa_be_leaf_rw_r5a_edge_p(Rs, J, Vset, true);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                    false -> I = al_cdr(D),
                    Op = xa_be_leaf_rw_op(al_cdr(D)),
                    Rs_1 = xa_be_leaf_rw_rt_sym(al_cdr(D)),
                    case (Rs_1 =:= "rt_b_u8_vec_make") of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (Rs_1 =:= "rt_b_i32_vec_make") of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case (Rs_1 =:= "rt_b_i64_vec_make") of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            case (Rs_1 =:= "rt_b_f64_vec_make") of
                                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                _ ->
                                                    case ((Op =:= "h.refine") andalso maps:is_key(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(I, 0)), Vset)) of
                                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                        _ ->
                                                            case ((Rs_1 =:= al_nth(2, Spec)) orelse
                                                                (Rs_1 =:= al_nth(3, Spec)) orelse
                                                                ((al_nth(1, Spec) =:= 1) andalso al_truthy(xa_be_leaf_rw_r5a_u8_set_p(Rs_1)))) of
                                                                true ->
                                                                    maps:is_key(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(I, 1)), Vset);
                                                                false -> nil
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
                end
            end,
            xa_be_leaf_rw_r5a_prune(
                Ref,
                Spec,
                al_cdr(Ks),
                Vset,
                case al_truthy(Ok) of
                    true -> al_put(Acc, V, true);
                    false -> Acc
                end
            )
    end.

%% Classify every use of every value in `vset` (`ctx = #(ref spec ety eb k vset vks)`, `acc` map keys 0..6, or `'fail`).
xa_be_leaf_rw_r5a_classify(Ctx, Ks, Ss, V, Acc) ->
    case (is_list(Ss) andalso Ss =/= []) of
        true -> Ref = al_at(Ctx, 0),
        Spec = al_at(Ctx, 1),
        Ety = al_at(Ctx, 2),
        Eb = al_at(Ctx, 3),
        K = al_at(Ctx, 4),
        Vset = al_at(Ctx, 5),
        Vks = al_at(Ctx, 6),
        S = al_car(Ss),
        Bn = al_nth(0, S),
        I = al_nth(2, S),
        InstP = (al_nth(1, S) =:= inst),
        Op = case al_truthy(InstP) of
            true -> xa_be_leaf_rw_op(I);
            false -> ""
        end,
        Rs = case al_truthy(InstP) of
            true -> xa_be_leaf_rw_rt_sym(I);
            false -> ""
        end,
        As = case al_truthy(InstP) of
            true -> xa_air_inst_args(I);
            false -> nil
        end,
        Na = xa_list_len(As),
        Mty = case ((is_list(As) andalso As =/= []) andalso
            al_pairp(al_car(As)) andalso
            (al_car(al_car(As)) =:= 'imm-type')) of
            true -> al_str(al_nth(1, al_car(As)));
            false -> ""
        end,
        Mw = xa_be_leaf_rw_r5a_mem_w(Spec, Mty),
        Nx = case (al_truthy(xa_be_leaf_rw_edge_site_p(Ref, S, V, Vks)) orelse
            ((Op =:= "h.refine") andalso maps:is_key(xa_be_leaf_rw_d0(I), Vset))) of
            true -> Acc;
            false -> case ((Op =:= "l.load") andalso
                (Na =:= 3) andalso
                al_truthy(xa_be_leaf_op_ty_p(al_nth(0, As), "i64")) andalso
                al_truthy(xa_be_leaf_rw_var_p(al_nth(1, As), V)) andalso
                (al_truthy(xa_be_leaf_rw_imm_p(al_nth(2, As), 3)) orelse
                    al_truthy(xa_be_leaf_rw_imm_p(al_nth(2, As), -5)))) of
                true -> Sl = case al_truthy(xa_be_leaf_rw_imm_p(al_nth(2, As), 3)) of
                    true -> 0;
                    false -> 5
                end,
                al_put(Acc, Sl, al_cons(al_cons(Bn, I), maps:get(Sl, Acc, nil)));
                false -> case ((((Op =:= "l.load") andalso (Na =:= 3)) orelse
                        ((Op =:= "l.store") andalso
                            (Na =:= 4) andalso
                            (not al_truthy(xa_be_leaf_rw_var_p(al_nth(3, As), V))))) andalso
                    (Mw > 0) andalso
                    al_truthy(xa_be_leaf_rw_var_p(al_nth(1, As), V)) andalso
                    al_pairp(al_nth(2, As)) andalso
                    (al_car(al_nth(2, As)) =:= 'imm-i') andalso
                    is_number(al_nth(1, al_nth(2, As))) andalso
                    (not is_float(al_nth(1, al_nth(2, As)))) andalso
                    al_truthy(begin
                        Off = (al_nth(1, al_nth(2, As)) - 11),
                        ((Off >= 0) andalso
                            ((Off + Mw) =< (K * Eb)) andalso
                            ((Eb =:= 1) orelse ((Off band al_wrap((Eb - 1))) =:= 0)))
                    end)) of
                    true -> al_put(Acc, 2, al_cons(al_cons(Bn, I), maps:get(2, Acc, nil)));
                    false -> case ((((Op =:= "l.loadx") andalso (Na =:= 5)) orelse
                            ((Op =:= "l.storex") andalso
                                (Na =:= 6) andalso
                                (not al_truthy(xa_be_leaf_rw_var_p(al_nth(5, As), V))))) andalso
                        (Mw > 0) andalso
                        al_truthy(xa_be_leaf_rw_var_p(al_nth(1, As), V)) andalso
                        al_pairp(al_nth(3, As)) andalso
                        (al_car(al_nth(3, As)) =:= 'imm-i') andalso
                        is_number(al_nth(1, al_nth(3, As))) andalso
                        (not is_float(al_nth(1, al_nth(3, As)))) andalso
                        ((al_nth(1, al_nth(3, As)) == Eb) orelse ((Eb =:= 8) andalso (al_nth(1, al_nth(3, As)) == 1))) andalso
                        al_pairp(al_nth(4, As)) andalso
                        (al_car(al_nth(4, As)) =:= 'imm-i') andalso
                        is_number(al_nth(1, al_nth(4, As))) andalso
                        (not is_float(al_nth(1, al_nth(4, As)))) andalso
                        (al_nth(1, al_nth(4, As)) >= 11) andalso
                        ((al_nth(1, al_nth(4, As)) - 11) =< 2147483647)) of
                        true -> al_put(Acc, 2, al_cons(al_cons(Bn, I), maps:get(2, Acc, nil)));
                        false -> case ((Op =:= "l.val.bits") andalso al_truthy(xa_be_leaf_rw_var_p(al_nth(0, As), V))) of
                            true -> Wc = xa_be_leaf_rw_r5a_writ_chain(
                                Ref,
                                xa_be_leaf_rw_d0(I),
                                xa_be_leaf_rw_sites(Ref, xa_be_leaf_rw_d0(I)),
                                nil,
                                nil,
                                nil,
                                nil,
                                nil
                            ),
                            case (Wc =:= fail) of
                                true -> fail;
                                false -> al_put(al_put(al_put(Acc, 1, xa_append_fast(al_nth(0, Wc), maps:get(1, Acc, nil))), 4, al_cons(xa_be_leaf_rw_d0(I), xa_append_fast(al_nth(1, Wc), maps:get(4, Acc, nil)))), 6, xa_append_fast(al_nth(2, Wc), maps:get(6, Acc, nil)))
                            end;
                            false -> case (al_truthy(xa_be_leaf_rw_cold_p(xa_be_leaf_rw_blk(Ref, Bn))) andalso
                                (al_truthy(xa_be_x64_leaf_in_p(Rs, [al_nth(2, Spec), al_nth(3, Spec), al_nth(4, Spec), al_nth(5, Spec)])) orelse
                                    ((Eb =:= 1) andalso
                                        (al_truthy(xa_be_leaf_rw_r5a_u8_set_p(Rs)) orelse al_truthy(xa_be_leaf_rw_r5a_u8_get_p(Rs))))) andalso
                                al_truthy(xa_be_leaf_rw_var_p(al_nth(1, As), V))) of
                                true -> case al_truthy(member(Bn, maps:get(3, Acc, nil))) of
                                    true -> Acc;
                                    false -> al_put(Acc, 3, al_cons(Bn, maps:get(3, Acc, nil)))
                                end;
                                false -> fail
                            end
                        end
                    end
                end
            end
        end,
        case (Nx =:= fail) of
            true -> fail;
            false -> xa_be_leaf_rw_r5a_classify(Ctx, Ks, al_cdr(Ss), V, Nx)
        end;
        false -> case (Ks =:= nil orelse Ks =:= []) of
            true -> Acc;
            false -> xa_be_leaf_rw_r5a_classify(
                Ctx,
                al_cdr(Ks),
                xa_be_leaf_rw_sites(al_at(Ctx, 0), al_car(Ks)),
                al_car(Ks),
                Acc
            )
        end
    end.

xa_be_leaf_rw_r5a_writ_chain(Ref, W, Ss, SubSs, Sn, Writs, Subs, Tags) ->
    case (is_list(SubSs) andalso SubSs =/= []) of
        true -> S = al_car(SubSs),
        I = al_nth(2, S),
        case ((al_nth(1, S) =:= inst) andalso
            (xa_be_leaf_rw_rt_sym(I) =:= "rt_w1d_vec_writable") andalso
            (xa_list_len(xa_air_inst_args(I)) =:= 2) andalso
            al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I, 1), Sn))) of
            true ->
                xa_be_leaf_rw_r5a_writ_chain(
                    Ref,
                    W,
                    Ss,
                    al_cdr(SubSs),
                    Sn,
                    al_cons(al_cons(al_nth(0, S), I), Writs),
                    Subs,
                    Tags
                );
            false -> fail
        end;
        false -> case (Ss =:= nil orelse Ss =:= []) of
            true -> [Writs, Subs, Tags];
            false -> S_1 = al_car(Ss),
            I_1 = al_nth(2, S_1),
            case ((al_nth(1, S_1) =:= inst) andalso
                (xa_be_leaf_rw_op(I_1) =:= "l.sub") andalso
                al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I_1, 0), W)) andalso
                al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(I_1, 1), 5))) of
                true -> Nsn = xa_be_leaf_rw_d0(I_1),
                xa_be_leaf_rw_r5a_writ_chain(
                    Ref,
                    W,
                    al_cdr(Ss),
                    xa_be_leaf_rw_sites(Ref, Nsn),
                    Nsn,
                    Writs,
                    al_cons(Nsn, Subs),
                    Tags
                );
                false -> case ((al_nth(1, S_1) =:= inst) andalso
                    (xa_be_leaf_rw_op(I_1) =:= "l.and") andalso
                    al_truthy(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(I_1, 0), W)) andalso
                    al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(I_1, 1), 7))) of
                    true -> xa_be_leaf_rw_r5a_writ_chain(
                        Ref,
                        W,
                        al_cdr(Ss),
                        nil,
                        nil,
                        Writs,
                        Subs,
                        al_cons(al_cons(al_nth(0, S_1), I_1), Tags)
                    );
                    false -> fail
                end
            end
        end
    end.

%% Build `M` 8-byte `(l.store i64 sptr off w)` init stores.
xa_be_leaf_rw_r5a_init_stores(Sptr, Off, Lim, W, Acc) ->
    case (Off >= Lim) of
        true -> lists:reverse(Acc);
        false ->
            xa_be_leaf_rw_r5a_init_stores(
                Sptr,
                al_wrap((Off + 8)),
                Lim,
                W,
                al_cons(xa_air_mk_inst(
                    nil,
                    "l.store",
                    [['imm-type', "i64"], [var, Sptr], ['imm-i', Off], ['imm-i', W]],
                    nil,
                    nil,
                    nil
                ), Acc)
            )
    end.

%% Replace length/header/writable/tag-check instructions with `(l.add (i val-k) (i 0))` (log when `op-str` non-nil).
xa_be_leaf_rw_r5a_fold_const(Ref, Pairs, ValK, OpStr) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Ref;
        false ->
            Bn = al_car(al_car(Pairs)),
            Ins = al_cdr(al_car(Pairs)),
            D0 = xa_be_leaf_rw_d0(Ins),
            Ni = xa_be_leaf_rw_mk(D0, "i64", "l.add", [['imm-i', ValK], ['imm-i', 0]]),
            R1 = case al_truthy(xa_be_leaf_rw_blk(Ref, Bn)) of
                true ->
                    R0 = xa_be_leaf_rw_repl_inst(Ref, Bn, Ins, Ni),
                    case al_truthy(OpStr) of
                        true -> xa_be_leaf_rw_log(R0, [r5a, Bn, D0, OpStr]);
                        false -> R0
                    end;
                false -> Ref
            end,
            xa_be_leaf_rw_r5a_fold_const(R1, al_cdr(Pairs), ValK, OpStr)
    end.

%% Fold newly-constant branches to a fixpoint via `R1` so dead cold fallback blocks prune away.
xa_be_leaf_rw_r5a_fold_brs(Ref, Ns, Chg, Fuel) ->
    case (is_list(Ns) andalso Ns =/= []) of
        true -> R = case al_truthy(xa_be_leaf_rw_blk(Ref, al_car(Ns))) of
            true -> xa_be_leaf_rw_r1(Ref, al_car(Ns));
            false -> fail
        end,
        xa_be_leaf_rw_r5a_fold_brs(
            case (R =:= fail) of
                true -> Ref;
                false -> R
            end,
            al_cdr(Ns),
            case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not (R =:= fail)) end,
            Fuel
        );
        false -> case ((not al_truthy(Chg)) orelse (Fuel =< 0)) of
            true -> Ref;
            false -> Ra = xa_be_leaf_rw_an(xa_be_leaf_rw_dirty(Ref)),
            case (al_cdr(Ra) =:= fail) of
                true -> al_car(Ra);
                false -> xa_be_leaf_rw_r5a_fold_brs(al_car(Ra), maps:get("order", al_car(Ra), nil), nil, al_wrap((Fuel - 1)))
            end
        end
    end.

%% Rewrite surviving cold fallback blocks on `vset` to `(trap "leaf_bail")` strictly when `touched == false`, else `'fail`.
xa_be_leaf_rw_r5a_bail_colds(Ref, Colds, Tch) ->
    case (Colds =:= nil orelse Colds =:= []) of
        true -> Ref;
        false -> case al_null(xa_be_leaf_rw_blk(Ref, al_car(Colds))) of
            true -> xa_be_leaf_rw_r5a_bail_colds(Ref, al_cdr(Colds), Tch);
            false -> case maps:is_key(al_car(Colds), Tch) of
                true -> fail;
                false -> Cbn = al_car(Colds),
                Cb = xa_be_leaf_rw_blk(Ref, Cbn),
                R1 = xa_be_leaf_rw_put_blk(
                    Ref,
                    xa_be_leaf_rb_mk(
                        Cbn,
                        xa_be_leaf_rb_params(Cb),
                        nil,
                        xa_be_leaf_rw_bail_term(),
                        xa_be_leaf_rb_attrs(Cb)
                    )
                ),
                xa_be_leaf_rw_r5a_bail_colds(xa_be_leaf_rw_log(R1, [r8, Cbn]), al_cdr(Colds), Tch)
            end
        end
    end.

%% Rewrite every element `l.load`/`l.store`/`l.loadx`/`l.storex` on `vset` to base `sptr` with offset shifted by `-11`.
%% Lower indexed `f64` stores to `l.bitcast i64` + `l.storex i64` so x86-64 emits a direct SIB store (`45`/`188`)
%% instead of an untrackable dynamic `lea`+`movsd` pair.
xa_be_leaf_rw_r5a_rw_mems(Ref, Mems, Sptr) ->
    case (Mems =:= nil orelse Mems =:= []) of
        true -> Ref;
        false ->
            Bn = al_car(al_car(Mems)),
            Ins = al_cdr(al_car(Mems)),
            case al_null(xa_be_leaf_rw_blk(Ref, Bn)) of
                true -> xa_be_leaf_rw_r5a_rw_mems(Ref, al_cdr(Mems), Sptr);
                false ->
                    Op = xa_be_leaf_rw_op(Ins),
                    As = xa_air_inst_args(Ins),
                    IdxP = ((Op =:= "l.loadx") orelse (Op =:= "l.storex")),
                    F64Sx = case (Op =:= "l.storex") of true -> xa_be_leaf_op_ty_p(al_nth(0, As), "f64"); false -> nil end,
                    case al_truthy(F64Sx) of
                        true ->
                            Fr = xa_be_leaf_rw_fresh(Ref, "r5f"),
                            B = al_car(Fr),
                            R0 = al_cdr(Fr),
                            Epos = xa_be_leaf_rw_eff_pos(xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(R0, Bn)), Ins, 0),
                            I0 = xa_be_leaf_rw_mk(B, "i64", "l.bitcast", [['imm-type', "i64"], al_nth(5, As)]),
                            I1 = xa_air_mk_inst(
                                nil,
                                "l.storex",
                                [
                                    ['imm-type', "i64"],
                                    [var, Sptr],
                                    al_nth(2, As),
                                    al_nth(3, As),
                                    ['imm-i', (al_nth(1, al_nth(4, As)) - 11)],
                                    [var, B]
                                ],
                                nil,
                                xa_air_inst_src(Ins),
                                xa_air_inst_attrs(Ins)
                            ),
                            xa_be_leaf_rw_r5a_rw_mems(
                                xa_be_leaf_rw_log(
                                    xa_be_leaf_rw_repl_inst_many(R0, Bn, Ins, [I0, I1]),
                                    [r5fadd, Bn, B, "l.bitcast", Epos]
                                ),
                                al_cdr(Mems),
                                Sptr
                            );
                        false ->
                            Nas = case al_truthy(IdxP) of
                                true ->
                                    [al_nth(0, As) | [[var, Sptr] | [al_nth(2, As) | [al_nth(3, As) | al_cons(['imm-i', (al_nth(1, al_nth(4, As)) - 11)], case (Op =:= "l.storex") of
    true -> [al_nth(5, As)];
    false -> nil
end)]]]];
                                false ->
                                    [al_nth(0, As) | [[var, Sptr] | al_cons(['imm-i', (al_nth(1, al_nth(2, As)) - 11)], case (Op =:= "l.store") of
    true -> [al_nth(3, As)];
    false -> nil
end)]]
                            end,
                            Ni = xa_air_mk_inst(
                                xa_air_inst_dsts(Ins),
                                xa_air_inst_op(Ins),
                                Nas,
                                nil,
                                xa_air_inst_src(Ins),
                                xa_air_inst_attrs(Ins)
                            ),
                            xa_be_leaf_rw_r5a_rw_mems(xa_be_leaf_rw_repl_inst(Ref, Bn, Ins, Ni), al_cdr(Mems), Sptr)
                    end
            end
    end.

%% Drop `h.refine` in `vset` and simultaneously drop every non-entry block param in `vset` + its incoming `blk-ref` args.
xa_be_leaf_rw_r5a_dr_is(Ref, Vset, Ns, Is) ->
    case (is_list(Is) andalso Is =/= []) of
        true -> I = al_car(Is),
        xa_be_leaf_rw_r5a_dr_is(
            case ((xa_be_leaf_rw_op(I) =:= "h.refine") andalso maps:is_key(xa_be_leaf_rw_d0(I), Vset)) of
                true -> xa_be_leaf_rw_del_def(Ref, xa_be_leaf_rw_d0(I), r5a);
                false -> Ref
            end,
            Vset,
            Ns,
            al_cdr(Is)
        );
        false -> case (Ns =:= nil orelse Ns =:= []) of
            true -> Ref;
            false -> xa_be_leaf_rw_r5a_dr_is(
                Ref,
                Vset,
                al_cdr(Ns),
                xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(Ref, al_car(Ns)))
            )
        end
    end.

xa_be_leaf_rw_r5a_drop(Ref, Vset) ->
    R1 = xa_be_leaf_rw_r5a_dr_is(Ref, Vset, maps:get("order", Ref, nil), nil),
    Ord = maps:get("order", R1, nil),
    Mm = xa_be_leaf_rw_r5a_build_masks(R1, Vset, al_cdr(Ord), #{}),
    case (al_len(Mm) =:= 0) of
        true -> R1;
        false -> xa_be_leaf_rw_r5a_dp_blks(R1, Mm, Ord)
    end.

xa_be_leaf_rw_r5a_filter_by(Xs, Mask, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Mask =:= nil orelse Mask =:= [])) of
        true -> lists:reverse(Acc);
        false ->
            xa_be_leaf_rw_r5a_filter_by(
                al_cdr(Xs),
                al_cdr(Mask),
                case al_truthy(al_car(Mask)) of
                    true -> al_cons(al_car(Xs), Acc);
                    false -> Acc
                end
            )
    end.

xa_be_leaf_rw_r5a_km(Ps, Vset, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_leaf_rw_r5a_km(al_cdr(Ps), Vset, al_cons((not maps:is_key(al_car(al_car(Ps)), Vset)), Acc))
    end.

xa_be_leaf_rw_r5a_build_masks(Ref, Vset, Ns, M) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> M;
        false ->
            Bn = al_car(Ns),
            Mk = xa_be_leaf_rw_r5a_km(xa_be_leaf_rb_params(xa_be_leaf_rw_blk(Ref, Bn)), Vset, nil),
            xa_be_leaf_rw_r5a_build_masks(
                Ref,
                Vset,
                al_cdr(Ns),
                case al_truthy(member(nil, Mk)) of
                    true -> al_put(M, Bn, Mk);
                    false -> M
                end
            )
    end.

xa_be_leaf_rw_r5a_rw_bref(Op, Mm) ->
    case ((is_list(Op) andalso Op =/= []) andalso
        (al_car(Op) =:= 'blk-ref') andalso
        maps:is_key(al_nth(1, Op), Mm)) of
        true ->
            [
                'blk-ref',
                al_nth(1, Op),
                xa_be_leaf_rw_r5a_filter_by(al_nth(2, Op), maps:get(al_nth(1, Op), Mm, nil), nil)
            ];
        false -> Op
    end.

xa_be_leaf_rw_r5a_rw_brefs(Xs, Mm, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_leaf_rw_r5a_rw_brefs(al_cdr(Xs), Mm, al_cons(xa_be_leaf_rw_r5a_rw_bref(al_car(Xs), Mm), Acc))
    end.

xa_be_leaf_rw_r5a_rw_ops(Os, Mm, Acc) ->
    case (Os =:= nil orelse Os =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_car(Os)) andalso (al_car(al_car(Os)) =:= 'sw-arm')) of
            true -> xa_be_leaf_rw_r5a_rw_ops(
                al_cdr(Os),
                Mm,
                al_cons(['sw-arm' | al_cons(al_nth(1, al_car(Os)), xa_be_leaf_rw_r5a_rw_brefs(al_cdr(al_cdr(al_car(Os))), Mm, nil))], Acc)
            );
            false -> xa_be_leaf_rw_r5a_rw_ops(al_cdr(Os), Mm, al_cons(xa_be_leaf_rw_r5a_rw_bref(al_car(Os), Mm), Acc))
        end
    end.

xa_be_leaf_rw_r5a_dp_blks(Ref, Mm, Ns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> Ref;
        false ->
            Bn = al_car(Ns),
            B = xa_be_leaf_rw_blk(Ref, Bn),
            Tm = xa_be_leaf_rb_term(B),
            Nps = case maps:is_key(Bn, Mm) of
                true -> xa_be_leaf_rw_r5a_filter_by(xa_be_leaf_rb_params(B), maps:get(Bn, Mm, nil), nil);
                false -> xa_be_leaf_rb_params(B)
            end,
            Ntm = xa_air_mk_term(
                xa_air_term_op(Tm),
                xa_be_leaf_rw_r5a_rw_ops(xa_air_term_args(Tm), Mm, nil),
                xa_air_term_src(Tm),
                xa_air_term_attrs(Tm)
            ),
            xa_be_leaf_rw_r5a_dp_blks(
                xa_be_leaf_rw_put_blk(
                    Ref,
                    xa_be_leaf_rb_mk(Bn, Nps, xa_be_leaf_rb_insts(B), Ntm, xa_be_leaf_rb_attrs(B))
                ),
                Mm,
                al_cdr(Ns)
            )
    end.

%% Replace `ci` in `abn` with `(l.alloca (i al-b))` plus either unrolled 8-byte stores (`al-b <= 256`) or a
%% compact 3-block bounds-proven init loop (`al-b > 256`, avoiding code bloat up to 2048 B); returns `(ref . log-entry)`.
xa_be_leaf_rw_r5a_emit_alloc(Ref, Abn, Ci, Dn, Sptr, AlB, Iw) ->
    AlI = xa_be_leaf_rw_mk(Sptr, "ptr", "l.alloca", [['imm-i', AlB]]),
    case (AlB =< 256) of
        true ->
            StIs = xa_be_leaf_rw_r5a_init_stores(Sptr, 0, AlB, Iw, nil),
            [xa_be_leaf_rw_repl_inst_many(Ref, Abn, Ci, al_cons(AlI, StIs)) | [r5aswap, Abn, Dn, Sptr, xa_list_len(StIs)]];
        false ->
            B = xa_be_leaf_rw_blk(Ref, Abn),
            Sp = xa_be_leaf_rw_r9g_split(xa_be_leaf_rb_insts(B), Ci, nil),
            Fr = xa_be_leaf_rw_fresh(Ref, (Dn ++ "_il")),
            P = al_car(Fr),
            R0 = al_cdr(Fr),
            Ih = (P ++ "_h"),
            Ib = (P ++ "_b"),
            Id = (P ++ "_d"),
            Ii = (P ++ "_i"),
            Ic = (P ++ "_c"),
            In = (P ++ "_n"),
            Nw = (AlB bsr 3),
            B0 = xa_be_leaf_rb_mk(
                Abn,
                xa_be_leaf_rb_params(B),
                xa_append_fast(al_car(Sp), [AlI]),
                xa_air_mk_term("jump", [['blk-ref', Ih, [['imm-i', 0]]]], nil, nil),
                xa_be_leaf_rb_attrs(B)
            ),
            Bh = xa_be_leaf_rb_mk(
                Ih,
                [[Ii, "i64", nil]],
                [xa_be_leaf_rw_mk(Ic, "b1", "l.lt", [[var, Ii], ['imm-i', Nw]])],
                xa_air_mk_term("br", [[var, Ic], ['blk-ref', Ib, nil], ['blk-ref', Id, nil]], nil, nil),
                nil
            ),
            Bb = xa_be_leaf_rb_mk(
                Ib,
                nil,
                [
                    xa_air_mk_inst(
                        nil,
                        "l.storex",
                        [['imm-type', "i64"], [var, Sptr], [var, Ii], ['imm-i', 8], ['imm-i', 0], ['imm-i', Iw]],
                        nil,
                        nil,
                        nil
                    ),
                    xa_be_leaf_rw_mk(In, "i64", "l.add", [[var, Ii], ['imm-i', 1]])
                ],
                xa_air_mk_term("jump", [['blk-ref', Ih, [[var, In]]]], nil, nil),
                nil
            ),
            Bd = xa_be_leaf_rb_mk(Id, nil, al_cdr(al_cdr(Sp)), xa_be_leaf_rb_term(B), nil),
            R1 = xa_be_leaf_rw_put_blk(
                xa_be_leaf_rw_put_blk(xa_be_leaf_rw_put_blk(xa_be_leaf_rw_put_blk(R0, B0), Bh), Bb),
                Bd
            ),
            R2 = xa_be_leaf_rw_excl_split(
                al_put(R1, "order", xa_be_leaf_rw_splice(maps:get("order", R1, nil), Abn, [Abn, Ih, Ib, Id])),
                Abn,
                Id
            ),
            [R2 | [r5aloop, Abn, Id, Dn, Sptr, Ih, Ib]]
    end.

%% Prove every surviving indexed `l.loadx`/`l.storex` in `ms` stays within the exact logical byte payload `[0, lim)`
%% (`lim = k * eb`, NOT the 16-byte-rounded `al-b` frame slot) before `R5a` commits the rewrite.
xa_be_leaf_rw_r5a_idx_ok_p(Ref, An, Ms, Spec, Lim) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> true;
        false ->
            Bn = al_car(al_car(Ms)),
            I = al_cdr(al_car(Ms)),
            Op = xa_be_leaf_rw_op(I),
            LiveP = ((not al_null(xa_be_leaf_rw_blk(Ref, Bn))) andalso
                ((Op =:= "l.loadx") orelse (Op =:= "l.storex"))),
            case (not al_truthy(LiveP)) of
                true -> xa_be_leaf_rw_r5a_idx_ok_p(Ref, An, al_cdr(Ms), Spec, Lim);
                false ->
                    As = xa_air_inst_args(I),
                    Mty = case ((is_list(As) andalso As =/= []) andalso
                        al_pairp(al_car(As)) andalso
                        (al_car(al_car(As)) =:= 'imm-type')) of
                        true -> al_str(al_nth(1, al_car(As)));
                        false -> ""
                    end,
                    Mw = xa_be_leaf_rw_r5a_mem_w(Spec, Mty),
                    Sc = al_nth(1, al_nth(3, As)),
                    Disp = (al_nth(1, al_nth(4, As)) - 11),
                    Av = case (An =:= fail) of
                        true -> nil;
                        false -> xa_be_leaf_rw_av(An, Bn, al_nth(2, As))
                    end,
                    case (Mw > 0) of
                        true ->
                            case (is_tuple(Av) andalso element(1, Av) =:= al_vec) of
                                true ->
                                    case (((Sc * xa_be_leaf_iv_lo(Av)) + Disp) >= 0) of
                                        true ->
                                            case ((((Sc * xa_be_leaf_iv_hi(Av)) + Disp) + Mw) =< Lim) of
                                                true ->
                                                    xa_be_leaf_rw_r5a_idx_ok_p(Ref, An, al_cdr(Ms), Spec, Lim);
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

xa_be_leaf_rw_r5a(Ref, Dn) ->
    Info = xa_be_leaf_rw_r5a_make_info(Ref, Dn),
    case (Info =:= nil orelse Info =:= []) of
        true -> fail;
        false ->
            Abn = al_nth(0, Info),
            Ci = al_nth(1, Info),
            Ety = al_nth(2, Info),
            Eb = al_nth(3, Info),
            K = al_nth(4, Info),
            Init = al_nth(5, Info),
            AlB = al_nth(6, Info),
            Spec = al_nth(7, Info),
            Hdr = (al_nth(6, Spec) + (xa_be_x64_align_up((16 + (K * Eb)), 8) * 256)),
            Vset = xa_be_leaf_rw_r5a_grow(
                Ref,
                Spec,
                maps:get("order", Ref, nil),
                nil,
                0,
                nil,
                nil,
                nil,
                al_put(#{}, Dn, true),
                nil
            ),
            Vks = maps:keys(Vset),
            Cl = xa_be_leaf_rw_r5a_classify(al_vec([Ref, Spec, Ety, Eb, K, Vset, Vks]), Vks, nil, nil, #{}),
            case (Cl =:= fail) of
                true -> fail;
                false ->
                    R0a = xa_be_leaf_rw_r5a_fold_const(Ref, maps:get(0, Cl, nil), K, "l.load"),
                    R0b = xa_be_leaf_rw_r5a_fold_const(R0a, maps:get(5, Cl, nil), Hdr, "l.load"),
                    R1 = xa_be_leaf_rw_r5a_fold_const(R0b, maps:get(6, Cl, nil), 5, nil),
                    R2 = xa_be_leaf_rw_r5a_fold_const(R1, maps:get(1, Cl, nil), 1, "call.rt"),
                    R3 = xa_be_leaf_rw_r5a_fold_brs(R2, nil, true, 8),
                    R4 = xa_be_leaf_rw_r5a_bail_colds(R3, maps:get(3, Cl, nil), xa_be_leaf_rw_touched(R3)),
                    case ((R4 =:= fail) orelse al_null(xa_be_leaf_rw_blk(R4, Abn))) of
                        true -> fail;
                        false ->
                            Ra = xa_be_leaf_rw_an(R4),
                            R4a = al_car(Ra),
                            An4 = al_cdr(Ra),
                            case (not al_truthy(xa_be_leaf_rw_r5a_idx_ok_p(R4a, An4, maps:get(2, Cl, nil), Spec, (K * Eb)))) of
                                true -> fail;
                                false ->
                                    Fr = xa_be_leaf_rw_fresh(R4a, (Dn ++ "_stk")),
                                    Sptr = al_car(Fr),
                                    Iw = case (Ety =:= "f64") of
                                        true -> Init;
                                        false -> case (Init =:= 0) of
                                            true -> 0;
                                            false -> case (Eb =:= 1) of
                                                true -> al_car(xa_be_leaf_iv_word((Init * 72340172838076673)));
                                                false -> case (Eb =:= 4) of
                                                    true -> U = case (Init < 0) of
                                                        true -> (Init + 4294967296);
                                                        false -> Init
                                                    end,
                                                    al_car(xa_be_leaf_iv_word((U + (U * 4294967296))));
                                                    false -> Init
                                                end
                                            end
                                        end
                                    end,
                                    R5 = xa_be_leaf_rw_r5a_rw_mems(al_cdr(Fr), maps:get(2, Cl, nil), Sptr),
                                    Ea = xa_be_leaf_rw_r5a_emit_alloc(R5, Abn, Ci, Dn, Sptr, AlB, Iw),
                                    R8 = xa_be_leaf_rw_r5a_drop(xa_be_leaf_rw_sweep(al_car(Ea), maps:get(4, Cl, nil)), Vset),
                                    case (not al_truthy(xa_be_leaf_rw_closure_empty_p(R8, maps:keys(Vset)))) of
                                        true -> fail;
                                        false -> xa_be_leaf_rw_dirty(al_put(xa_be_leaf_rw_log(R8, al_cdr(Ea)), "has-alloca", true))
                                    end
                            end
                    end
            end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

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

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_f64(X) when is_float(X) -> X;
al_f64(X) when is_integer(X) ->
    try float(X)
    catch
        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;
        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end
    end;
al_f64(S) when is_list(S) ->
    case string:to_float(S) of
        {F, _} when is_float(F) -> F;
        _ -> al_f64(al_int(S))
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

