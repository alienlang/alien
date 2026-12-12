% [Alien pure view (erlang) | 174 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_parse_type/1, xa_air_parse_fact/1, xa_air_parse_facts_loop/2, xa_air_parse_param/1, xa_air_parse_params_loop/2, xa_air_check_dup_params_loop/2, xa_air_parse_rets_loop/2, xa_air_parse_effs_loop/2, xa_air_parse_caps_loop/2, xa_air_special_float_str/1, xa_air_parse_operand_f/1, xa_air_parse_simple_operand/1, xa_air_parse_blk_ref_args/2, xa_air_parse_blk_ref/1, xa_air_parse_operand/1, xa_air_clause_head_p/1, xa_air_reserved_clause_p/1, xa_air_reserved_fn_attr_p/1, xa_air_reserved_attr_key_p/1, xa_air_attr_has_key_p/2, xa_air_split_tail_clauses_loop/2, xa_air_parse_clauses_loop/4, xa_air_parse_op_list_loop/2, xa_air_op_takes_type0_p/1, xa_air_op_takes_sym0_p/1, xa_air_op_takes_kind0_p/1, xa_air_type_form_p/1, xa_air_parse_type_arg0/1, xa_air_parse_sym_arg0/1, xa_air_guard_kind_p/1, xa_air_parse_kind_arg0/1, xa_air_parse_fact_arg/1, xa_air_parse_sw_key/1, xa_air_parse_sw_arm/1, xa_air_parse_sw_arms_loop/2, xa_air_grouped_sw_arm_elem_p/1, xa_air_all_sw_arms_p/1, xa_air_grouped_sw_arms_p/1, xa_air_default_clause_p/1, xa_air_operand_tag_hd_p/1, xa_air_parse_hcase_flat_loop/2, xa_air_parse_hcase_tail/1, xa_air_parse_typed0_and_rest/2, xa_air_parse_sym0_and_rest/2, xa_air_parse_tc_args/4, xa_air_parse_opt_width_op_p/1, xa_air_parse_op_args/2, xa_air_parse_dst_spec/1, xa_air_parse_dsts_loop/2, xa_air_single_typed_dst_p/1, xa_air_parse_dsts/1, xa_air_parse_inst/1, xa_air_parse_jump_term/1, xa_air_parse_br_term/1, xa_air_split_switch_flat/2, xa_air_parse_switch_term/1, xa_air_finish_term/3, xa_air_parse_term/1, xa_air_term_op_p/1, xa_air_parse_str_attrs_loop/2, xa_air_parse_blk_insts_loop/2, xa_air_parse_block/2, xa_air_reg_params_valtbl/5, xa_air_reg_dsts_valtbl/8, xa_air_reg_insts_valtbl/7, xa_air_parse_blocks_loop/7, xa_air_entry_attr_valid_p/1, xa_air_entry_aliases_ok_p/1, xa_air_parse_fn_attrs_loop/4, xa_air_parse_func/1, xa_air_v_byte_int_p/1, xa_air_v_byte_list_ok_p/1, xa_air_v_byte_vec_ok_loop/3, xa_air_v_byte_vec_ok_p/1, xa_air_v_data_payload_ok_p/2, xa_air_data_kind_valid_p/1, xa_air_parse_data/1, xa_air_parse_mod_items/4, xa_air_parse_mod/1, xa_air_parse_str/1, xa_air_fmt_type/1, xa_air_fmt_fact/1, xa_air_fmt_facts_loop/2, xa_air_fmt_param/1, xa_air_fmt_params_loop/2, xa_air_fmt_rets_loop/2, xa_air_fmt_imm_f/1, xa_air_fmt_simple_operand/1, xa_air_fmt_simple_op_list_loop/2, xa_air_fmt_blk_ref_list/1, xa_air_fmt_blk_ref_br/1, xa_air_fmt_sw_key/1, xa_air_fmt_sw_arm/1, xa_air_fmt_operand/1, xa_air_fmt_op_list_loop/2, xa_air_fmt_attr/1, xa_air_fmt_attrs_clauses/2, xa_air_fmt_src_pos/1, xa_air_fmt_tail_clauses/3, xa_air_fmt_dst/1, xa_air_fmt_dsts_loop/2, xa_air_fmt_dsts/1, xa_air_split_hcase_args/4, xa_air_fmt_hcase_parts/1, xa_air_fmt_call_str/2, xa_air_fmt_inst/1, xa_air_fmt_switch_arms/2, xa_air_fmt_term/1, xa_air_fmt_sym_list/2, xa_air_fmt_blk_insts/4, xa_air_fmt_block/2, xa_air_fmt_fn_blocks/4, xa_air_fmt_fn_extra_attrs/2, xa_air_fmt_fn_attrs/1, xa_air_fmt_fn_into/2, xa_air_print_fn/1, xa_air_fmt_mod_data/2, xa_air_fmt_mod_funcs/2, xa_air_print_mod/1, xa_air_wproof_fact_errs/3, xa_air_wproof_h_ops_p/2, xa_air_wproof_h_insts_p/2, xa_air_wproof_blk_errs/5, xa_air_wproof_ps_errs/6, xa_air_wproof_fs_errs/6, xa_air_wproof_peers_in_p/2, xa_air_wproof_param_named_p/2, xa_air_wproof_inst_errs/4, xa_air_wproof_nt_p/2, xa_air_wproof_nt_loop/2, xa_air_wproof_peer_drop/1, xa_air_wproof_pd_fact_p/2, xa_air_wproof_pd_ps_p/2, xa_air_wproof_pd_fs_p/2, xa_air_wproof_pd_blks_p/3, xa_air_wproof_pd_ps/3, xa_air_wproof_pd_fs/3, xa_air_wproof_pd_blks/4, xa_air_wproof_parse_fact/2, xa_air_wproof_parse_terms/2, xa_air_wproof_fmt_fact/1, xa_air_wproof_fmt_claim/1, xa_air_wproof_fmt_named/2, xa_air_wproof_fmt_canon/1, xa_air_wproof_fmt_idx/2, xa_air_wproof_fmt_clause/1, xa_air_wproof_fmt_ops/2, xa_air_wproof_fmt_wits/2, xa_air_wproof_fmt_body/1, xa_air_wproof_fmt_entry/2, xa_air_wproof_st_src/4, xa_air_wproof_st_fn/1, xa_air_wproof_st_attach/2, xa_air_wproof_st_sites/4, xa_air_wproof_st_isites/5, xa_air_wproof_st_call_p/2, xa_air_wproof_st_strip/1, xa_air_wproof_st_strip_blks/3, xa_air_wproof_st_twin/2, xa_air_wproof_st_callee/2, xa_air_wproof_st_first_call/1, xa_air_wproof_st_case_p/5, xa_air_wproof_st_callee_twin/0, xa_air_wproof_st_site_attrs/1, xa_air_wproof_st_bounds_p/0, xa_air_wproof_st_changed/1, xa_air_wproof_st_relied/2, xa_air_wproof_st_l/4, xa_air_wproof_st_peer_drop_p/0, xa_air_wproof_ipa_st_p/0, xa_air_v_fcmp_pred_ok_p/1, xa_air_v_check_idx_tail/8, xa_air_v_check_mut_base/7, xa_air_v_check_fcmp/8]).

%% Parses an S-expression scalar or (v/vec elem lanes) vector type into canonical AIR representation.
xa_air_parse_type(Form) ->
    case is_atom(Form) of
        true -> S = al_str(Form),
        case al_truthy(xa_air_type_valid_p(S)) of
            true -> xa_air_ok(S);
            false -> xa_air_err(("air-parse: invalid type " ++ S))
        end;
        false -> case is_list(Form) of
            true -> case al_truthy(xa_air_type_valid_p(Form)) of
                true -> xa_air_ok(Form);
                false -> xa_air_err(("air-parse: invalid type " ++ Form))
            end;
            false -> case ((is_list(Form) andalso Form =/= []) andalso
                al_truthy(xa_air_proper_list_p(Form)) andalso
                (xa_list_len(Form) =:= 3)) of
                true -> Hd = xa_air_ident_str(al_car(Form)),
                El = xa_air_ident_str(al_nth(1, Form)),
                Lanes = al_nth(2, Form),
                case (((Hd =:= "v") orelse (Hd =:= "vec")) andalso is_list(El)) of
                    true ->
                        Vty = [vec, El, Lanes],
                        case al_truthy(xa_air_type_valid_p(Vty)) of
                            true -> xa_air_ok(Vty);
                            false -> xa_air_err("air-parse: invalid vector type")
                        end;
                    false -> xa_air_err("air-parse: invalid type form")
                end;
                false -> xa_air_err("air-parse: invalid type form")
            end
        end
    end.

%% Parses an S-expression refinement fact (fix, kind, tag, range, len-of, len-is, len-class, the W13-C claims
%% `len-lin` / `shape`, etc.) with domain validation; the internal `cert` wrapper is rejected.
xa_air_parse_fact(Form) ->
    case is_atom(Form) of
        true -> S = al_str(Form),
        case al_truthy(xa_air_fact_valid_p(S)) of
            true -> xa_air_ok(S);
            false -> xa_air_err(("air-parse: invalid fact " ++ S))
        end;
        false -> case is_list(Form) of
            true -> case al_truthy(xa_air_fact_valid_p(Form)) of
                true -> xa_air_ok(Form);
                false -> xa_air_err(("air-parse: invalid fact " ++ Form))
            end;
            false -> case ((is_list(Form) andalso Form =/= []) andalso al_truthy(xa_air_proper_list_p(Form))) of
                true -> Hd = xa_air_ident_str(al_car(Form)),
                N = xa_list_len(Form),
                case ((Hd =:= "kind") andalso (N =:= 2)) of
                    true -> K = xa_air_ident_str(al_nth(1, Form)),
                    case (is_list(K) andalso ((K =:= "list") orelse (not al_null(xa_air_kind_info(K))))) of
                        true -> xa_air_ok(["kind", K]);
                        false -> xa_air_err("air-parse: invalid kind in fact")
                    end;
                    false -> case ((Hd =:= "tag") andalso (N =:= 2)) of
                        true -> Tg = al_nth(1, Form),
                        case (is_number(Tg) andalso (Tg >= 0) andalso (Tg =< 7)) of
                            true -> xa_air_ok(["tag", Tg]);
                            false -> xa_air_err("air-parse: invalid tag in fact")
                        end;
                        false -> case ((Hd =:= "range") andalso (N =:= 3)) of
                            true -> Lo = al_nth(1, Form),
                            Hi = al_nth(2, Form),
                            case (is_number(Lo) andalso is_number(Hi) andalso (Lo =< Hi)) of
                                true -> xa_air_ok(["range", Lo, Hi]);
                                false -> xa_air_err("air-parse: invalid range in fact")
                            end;
                            false -> case ((Hd =:= "len-of") andalso (N =:= 2)) of
                                true -> Vn = xa_air_val_ident_str(al_nth(1, Form)),
                                case is_list(Vn) of
                                    true -> xa_air_ok(["len-of", Vn]);
                                    false -> xa_air_err("air-parse: invalid len-of in fact")
                                end;
                                false -> case (((Hd =:= "len-is") orelse (Hd =:= "len-class")) andalso (N =:= 2)) of
                                    true -> F = [
                                        Hd,
                                        case (Hd =:= "len-is") of
                                            true -> al_nth(1, Form);
                                            false -> xa_air_ident_str(al_nth(1, Form))
                                        end
                                    ],
                                    case al_truthy(xa_air_fact_valid_p(F)) of
                                        true -> xa_air_ok(F);
                                        false -> xa_air_err(("air-parse: invalid " ++ (Hd ++ " in fact")))
                                    end;
                                    false -> case ((Hd =:= "len-lin") orelse (Hd =:= "shape") orelse (Hd =:= "cert")) of
                                        true -> xa_air_wproof_parse_fact(Hd, Form);
                                        false -> xa_air_err("air-parse: invalid fact form")
                                    end
                                end
                            end
                        end
                    end
                end;
                false -> xa_air_err("air-parse: invalid fact form")
            end
        end
    end.

%% Tail-recursively parses a list of refinement facts, short-circuiting on the first error.
xa_air_parse_facts_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            Fr = xa_air_parse_fact(al_car(Xs)),
            case al_truthy(xa_air_err_p(Fr)) of
                true -> Fr;
                false -> xa_air_parse_facts_loop(al_cdr(Xs), al_cons(al_cdr(Fr), Acc))
            end
    end.

%% Parses a function or block parameter (bare name defaulting to val, or typed with optional facts).
xa_air_parse_param(Form) ->
    case is_atom(Form) of
        true -> Nm = xa_air_val_ident_str(Form),
        case (Nm =:= nil orelse Nm =:= []) of
            true -> xa_air_err("air-parse: invalid param name");
            false -> xa_air_ok([Nm, "val", nil])
        end;
        false -> case ((is_list(Form) andalso Form =/= []) andalso
            al_truthy(xa_air_proper_list_p(Form)) andalso
            (xa_list_len(Form) >= 2)) of
            true -> Nm_1 = xa_air_val_ident_str(al_car(Form)),
            case (Nm_1 =:= nil orelse Nm_1 =:= []) of
                true -> xa_air_err("air-parse: param name must be non-empty symbol or string (not t)");
                false ->
                    Tr = xa_air_parse_type(al_nth(1, Form)),
                    case al_truthy(xa_air_err_p(Tr)) of
                        true -> Tr;
                        false ->
                            Rest = al_cdr(al_cdr(Form)),
                            case (Rest =:= nil orelse Rest =:= []) of
                                true -> xa_air_ok([Nm_1, al_cdr(Tr), nil]);
                                false -> case al_null(al_cdr(Rest)) of
                                    true -> F1 = al_car(Rest),
                                    case (F1 =:= nil orelse F1 =:= []) of
                                        true -> xa_air_ok([Nm_1, al_cdr(Tr), nil]);
                                        false ->
                                            Sfr = xa_air_parse_fact(F1),
                                            case (not al_truthy(xa_air_err_p(Sfr))) of
                                                true -> xa_air_ok([Nm_1, al_cdr(Tr), [al_cdr(Sfr)]]);
                                                false -> case ((is_list(F1) andalso F1 =/= []) andalso al_truthy(xa_air_proper_list_p(F1))) of
                                                    true -> Lfr = xa_air_parse_facts_loop(F1, nil),
                                                    case al_truthy(xa_air_err_p(Lfr)) of
                                                        true -> Lfr;
                                                        false -> xa_air_ok([Nm_1, al_cdr(Tr), al_cdr(Lfr)])
                                                    end;
                                                    false -> Sfr
                                                end
                                            end
                                    end;
                                    false -> Fr = xa_air_parse_facts_loop(Rest, nil),
                                    case al_truthy(xa_air_err_p(Fr)) of
                                        true -> Fr;
                                        false -> xa_air_ok([Nm_1, al_cdr(Tr), al_cdr(Fr)])
                                    end
                                end
                            end
                    end
            end;
            false -> xa_air_err("air-parse: malformed parameter")
        end
    end.

%% Tail-recursively parses a parameter list into canonical (name type facts) entries.
xa_air_parse_params_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            Pr = xa_air_parse_param(al_car(Xs)),
            case al_truthy(xa_air_err_p(Pr)) of
                true -> Pr;
                false -> xa_air_parse_params_loop(al_cdr(Xs), al_cons(al_cdr(Pr), Acc))
            end
    end.

%% Rejects duplicate SSA value names within a parameter list using a balanced string map.
xa_air_check_dup_params_loop(Ps, Seen) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> xa_air_ok(true);
        false ->
            Nm = al_nth(0, al_car(Ps)),
            case al_truthy(xa_sb_has_p(Nm, Seen)) of
                true -> xa_air_err(("air-parse: duplicate SSA value " ++ Nm));
                false -> xa_air_check_dup_params_loop(al_cdr(Ps), xa_sb_put(Nm, true, Seen))
            end
    end.

%% Tail-recursively parses a function's return type signature list.
xa_air_parse_rets_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            Tr = xa_air_parse_type(al_car(Xs)),
            case al_truthy(xa_air_err_p(Tr)) of
                true -> Tr;
                false -> xa_air_parse_rets_loop(al_cdr(Xs), al_cons(al_cdr(Tr), Acc))
            end
    end.

%% Folds a list of effect names or integer masks into a validated 9-bit effect bitmask.
xa_air_parse_effs_loop(Xs, Mask) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(Mask);
        false ->
            X = al_car(Xs),
            case is_number(X) of
                true ->
                    case ((X >= 0) andalso (X =< 511)) of
                        true -> xa_air_parse_effs_loop(al_cdr(Xs), (Mask bor X));
                        false -> xa_air_err("air-parse: effect mask out of range 0..511")
                    end;
                false ->
                    S = xa_air_ident_str(X),
                    case (S =:= nil orelse S =:= []) of
                        true -> xa_air_err("air-parse: invalid effect entry");
                        false ->
                            B = xa_air_eff_bit(S),
                            case (B =:= 0) of
                                true -> xa_air_err(("air-parse: unknown effect " ++ S));
                                false -> xa_air_parse_effs_loop(al_cdr(Xs), (Mask bor B))
                            end
                    end
            end
    end.

%% Folds a list of capability names or integer masks into a validated 10-bit capability bitmask (0..1023).
xa_air_parse_caps_loop(Xs, Mask) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(Mask);
        false ->
            X = al_car(Xs),
            case is_number(X) of
                true ->
                    case ((X >= 0) andalso (X =< 1023)) of
                        true -> xa_air_parse_caps_loop(al_cdr(Xs), (Mask bor X));
                        false -> xa_air_err("air-parse: cap mask out of range 0..1023")
                    end;
                false ->
                    S = xa_air_ident_str(X),
                    case (S =:= nil orelse S =:= []) of
                        true -> xa_air_err("air-parse: invalid cap entry");
                        false ->
                            B = xa_air_cap_bit(S),
                            case (B =:= 0) of
                                true -> xa_air_err(("air-parse: unknown cap " ++ S));
                                false -> xa_air_parse_caps_loop(al_cdr(Xs), (Mask bor B))
                            end
                    end
            end
    end.

%% Canonicalizes textual special floating-point literals (inf, +inf, -inf, nan).
xa_air_special_float_str(S) ->
    Low = string:lowercase(S),
    case ((Low =:= "inf") orelse (Low =:= "+inf")) of
        true -> "inf";
        false -> case (Low =:= "-inf") of
            true -> "-inf";
            false -> case (Low =:= "nan") of
                true -> "nan";
                false -> nil
            end
        end
    end.

%% Parses an (f ...) float immediate payload, accepting numbers, hex bit patterns, and special floats.
xa_air_parse_operand_f(V) ->
    case is_float(V) of
        true -> xa_air_ok(['imm-f', al_str(V)]);
        false -> case is_number(V) of
            true -> xa_air_ok(['imm-f', al_str(al_f64(V))]);
            false -> case is_atom(V) of
                true -> S = al_str(V),
                case al_truthy(xa_air_hex_imm_p(S)) of
                    true -> xa_air_ok(['imm-f', S]);
                    false ->
                        Sp = xa_air_special_float_str(S),
                        case is_list(Sp) of
                            true -> xa_air_ok(['imm-f', Sp]);
                            false -> xa_air_err(("air-parse: invalid (f ...) float literal " ++ S))
                        end
                end;
                false -> case is_list(V) of
                    true -> case al_truthy(xa_air_hex_imm_p(V)) of
                        true -> xa_air_ok(['imm-f', V]);
                        false -> case al_truthy(xa_std_fl_lit_p(V)) of
                            true -> xa_air_ok(['imm-f', al_str(al_f64(V))]);
                            false -> Sp_1 = xa_air_special_float_str(V),
                            case is_list(Sp_1) of
                                true -> xa_air_ok(['imm-f', Sp_1]);
                                false -> xa_air_err(("air-parse: invalid (f ...) float literal " ++ V))
                            end
                        end
                    end;
                    false -> xa_air_err("air-parse: invalid (f ...) operand")
                end
            end
        end
    end.

%% Parses a non-block-ref AIR operand (literals, SSA vars, and tagged immediate forms).
xa_air_parse_simple_operand(Form) ->
    case (Form =:= nil orelse Form =:= []) of
        true -> xa_air_ok(['imm-nil']);
        false -> case (Form =:= true) of
            true -> xa_air_ok(['imm-t']);
            false -> case is_atom(Form) of
                true -> S = al_str(Form),
                case (al_len(S) > 0) of
                    true -> xa_air_ok([var, S]);
                    false -> xa_air_err("air-parse: empty var name")
                end;
                false -> case is_number(Form) of
                    true -> xa_air_ok(['imm-i', Form]);
                    false -> case is_float(Form) of
                        true -> xa_air_ok(['imm-f', al_str(Form)]);
                        false -> case is_list(Form) of
                            true -> xa_air_ok(['imm-str', Form]);
                            false -> case ((is_list(Form) andalso Form =/= []) andalso al_truthy(xa_air_proper_list_p(Form))) of
                                true -> Hd = xa_air_ident_str(al_car(Form)),
                                N = xa_list_len(Form),
                                case ((Hd =:= "i") andalso (N =:= 2) andalso is_number(al_nth(1, Form))) of
                                    true -> xa_air_ok(['imm-i', al_nth(1, Form)]);
                                    false -> case ((Hd =:= "f") andalso (N =:= 2)) of
                                        true -> xa_air_parse_operand_f(al_nth(1, Form));
                                        false -> case ((Hd =:= "sym") andalso (N =:= 2)) of
                                            true -> V = al_nth(1, Form),
                                            case is_atom(V) of
                                                true -> xa_air_ok(['imm-sym', al_str(V)]);
                                                false -> case is_list(V) of
                                                    true -> xa_air_ok(['imm-sym', string:lowercase(V)]);
                                                    false -> xa_air_err("air-parse: invalid (sym ...) operand")
                                                end
                                            end;
                                            false -> case ((Hd =:= "str") andalso (N =:= 2) andalso is_list(al_nth(1, Form))) of
                                                true -> xa_air_ok(['imm-str', al_nth(1, Form)]);
                                                false -> case ((Hd =:= "data") andalso (N =:= 2)) of
                                                    true -> Lbl = xa_air_ident_str(al_nth(1, Form)),
                                                    case (Lbl =:= nil orelse Lbl =:= []) of
                                                        true -> xa_air_err("air-parse: invalid (data ...) operand");
                                                        false -> xa_air_ok(['imm-data', Lbl])
                                                    end;
                                                    false -> case ((Hd =:= "type") andalso (N =:= 2)) of
                                                        true -> Tr = xa_air_parse_type(al_nth(1, Form)),
                                                        case al_truthy(xa_air_err_p(Tr)) of
                                                            true -> Tr;
                                                            false -> xa_air_ok(['imm-type', al_cdr(Tr)])
                                                        end;
                                                        false -> case ((Hd =:= "kind") andalso (N =:= 2)) of
                                                            true -> K = xa_air_ident_str(al_nth(1, Form)),
                                                            case al_truthy(xa_air_guard_kind_p(K)) of
                                                                true -> xa_air_ok(['imm-kind', K]);
                                                                false -> xa_air_err("air-parse: unknown kind in (kind ...)")
                                                            end;
                                                            false -> case ((Hd =:= "fact") andalso (N =:= 2)) of
                                                                true -> Fr = xa_air_parse_fact(al_nth(1, Form)),
                                                                case al_truthy(xa_air_err_p(Fr)) of
                                                                    true -> Fr;
                                                                    false -> xa_air_ok(['imm-fact', al_cdr(Fr)])
                                                                end;
                                                                false -> case (Hd =:= "blk") of
                                                                    true -> xa_air_err("air-parse: nested (blk ...) not allowed inside block-ref args");
                                                                    false -> case ((Hd =:= "v") orelse (Hd =:= "vec")) of
                                                                        true -> Tr_1 = xa_air_parse_type(Form),
                                                                        case al_truthy(xa_air_err_p(Tr_1)) of
                                                                            true -> Tr_1;
                                                                            false -> xa_air_ok(['imm-type', al_cdr(Tr_1)])
                                                                        end;
                                                                        false -> xa_air_err("air-parse: malformed operand form")
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end;
                                false -> xa_air_err("air-parse: malformed operand")
                            end
                        end
                    end
                end
            end
        end
    end.

%% Tail-recursively parses the argument operands passed to a block target reference.
xa_air_parse_blk_ref_args(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            Or1 = xa_air_parse_simple_operand(al_car(Xs)),
            case al_truthy(xa_air_err_p(Or1)) of
                true -> Or1;
                false -> xa_air_parse_blk_ref_args(al_cdr(Xs), al_cons(al_cdr(Or1), Acc))
            end
    end.

%% Parses a block jump target as either a bare label or (label arg...) carrying block arguments.
xa_air_parse_blk_ref(Form) ->
    case (is_atom(Form) orelse is_list(Form)) of
        true -> Bn = xa_air_ident_str(Form),
        case (Bn =:= nil orelse Bn =:= []) of
            true -> xa_air_err("air-parse: block ref name must be non-empty symbol or string");
            false -> xa_air_ok(['blk-ref', Bn, nil])
        end;
        false -> case ((is_list(Form) andalso Form =/= []) andalso al_truthy(xa_air_proper_list_p(Form))) of
            true -> Bn_1 = xa_air_ident_str(al_car(Form)),
            case (Bn_1 =:= nil orelse Bn_1 =:= []) of
                true -> xa_air_err("air-parse: block ref name must be non-empty symbol or string");
                false ->
                    Ar = xa_air_parse_blk_ref_args(al_cdr(Form), nil),
                    case al_truthy(xa_air_err_p(Ar)) of
                        true -> Ar;
                        false -> xa_air_ok(['blk-ref', Bn_1, al_cdr(Ar)])
                    end
            end;
            false -> xa_air_err("air-parse: malformed block ref")
        end
    end.

%% Parses any instruction operand, routing (blk ...) forms to block-ref parsing and others to simple operands.
xa_air_parse_operand(Form) ->
    case ((is_list(Form) andalso Form =/= []) andalso
        al_truthy(xa_air_proper_list_p(Form)) andalso
        (xa_list_len(Form) >= 2) andalso
        (xa_air_ident_str(al_car(Form)) =:= "blk")) of
        true -> xa_air_parse_blk_ref(al_cdr(Form));
        false -> xa_air_parse_simple_operand(Form)
    end.

%% Tests whether an S-expression is a trailing metadata clause (facts, src, ord, reuse, cap, eff, attr).
xa_air_clause_head_p(X) ->
    case ((is_list(X) andalso X =/= []) andalso al_truthy(xa_air_proper_list_p(X))) of
        true ->
            Hd = xa_air_ident_str(al_car(X)),
            case (Hd =:= "facts") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (Hd =:= "src") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (Hd =:= "ord") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case (Hd =:= "reuse") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            case (Hd =:= "cap") of
                                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                _ ->
                                                    case (Hd =:= "eff") of
                                                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                        _ ->
                                                            case (Hd =:= "attr") of
                                                                AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                                _ ->
                                                                    xa_air_reserved_clause_p(Hd)
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end;
        false -> nil
    end.

%% Wave-13 internal trailing clauses: only the compiler creates them in memory, so parsed input must not carry them.
% -spec xa_air_reserved_clause_p(any()) -> boolean().
xa_air_reserved_clause_p(Hd) ->
    ((Hd =:= "wproof") orelse
        (Hd =:= "wproof-body") orelse
        (Hd =:= "wproof-calls") orelse
        (Hd =:= "abi") orelse
        (Hd =:= "fma3") orelse
        (Hd =:= "f16c") orelse
        (Hd =:= "fpre") orelse
        (Hd =:= "nz") orelse
        (Hd =:= "u32")).

%% Wave-13 internal function attributes (`wproof-body`, `wproof-calls`, `fpre`, `h-final`, `mod-local`, `raw-mv`,
%% `raw-f64-v2`, `closed-world`), rejected in parsed input as atoms and as list heads since `xa-air-v-has-tag-p` matches both shapes.
% -spec xa_air_reserved_fn_attr_p(any()) -> boolean().
xa_air_reserved_fn_attr_p(X) ->
    K = case ((is_list(X) andalso X =/= []) andalso al_truthy(xa_air_proper_list_p(X))) of
        true -> xa_air_ident_str(al_car(X));
        false -> case (is_atom(X) orelse is_list(X)) of
            true -> xa_air_ident_str(X);
            false -> nil
        end
    end,
    ((K =:= "h-final") orelse
        (K =:= "wproof-body") orelse
        (K =:= "wproof-calls") orelse
        (K =:= "fpre") orelse
        (K =:= "mod-local") orelse
        (K =:= "raw-mv") orelse
        (K =:= "raw-f64-v2") orelse
        (K =:= "closed-world")).

%% Rejects (attr k v) keys that have dedicated first-class clause syntax.
xa_air_reserved_attr_key_p(K) ->
    case (K =:= "ord") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (K =:= "reuse") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (K =:= "cap") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (K =:= "eff") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case (K =:= "facts") of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case (K =:= "src") of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    xa_air_reserved_clause_p(K)
                                            end
                                    end
                            end
                    end
            end
    end.

%% Checks whether an attribute alist already contains a key to detect duplicate clauses.
xa_air_attr_has_key_p(Attrs, K) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> nil;
        false -> case (al_nth(0, al_car(Attrs)) =:= K) of
            true -> true;
            false -> xa_air_attr_has_key_p(al_cdr(Attrs), K)
        end
    end.

%% Strips trailing metadata clauses off a reversed raw argument list, separating operands from clauses.
xa_air_split_tail_clauses_loop(RevXs, Clauses) ->
    case ((is_list(RevXs) andalso RevXs =/= []) andalso al_truthy(xa_air_clause_head_p(al_car(RevXs)))) of
        true -> xa_air_split_tail_clauses_loop(al_cdr(RevXs), al_cons(al_car(RevXs), Clauses));
        false -> al_cons(lists:reverse(RevXs), Clauses)
    end.

%% Parses trailing instruction/terminator clauses into (facts src attrs), enforcing uniqueness and domains.
xa_air_parse_clauses_loop(Xs, Facts, Src, Attrs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok([Facts, Src, lists:reverse(Attrs)]);
        false ->
            Cl = al_car(Xs),
            case (not ((is_list(Cl) andalso Cl =/= []) andalso al_truthy(xa_air_proper_list_p(Cl)))) of
                true -> xa_air_err("air-parse: malformed trailing clause");
                false ->
                    Hd = xa_air_ident_str(al_car(Cl)),
                    N = xa_list_len(Cl),
                    case al_truthy(xa_air_reserved_clause_p(Hd)) of
                        true -> xa_air_err(xa_cat3("air-parse: reserved (", Hd, " ...) clause"));
                        false -> case (Hd =:= "facts") of
                            true -> Fr = xa_air_parse_facts_loop(al_cdr(Cl), nil),
                            case al_truthy(xa_air_err_p(Fr)) of
                                true -> Fr;
                                false -> xa_air_parse_clauses_loop(al_cdr(Xs), xa_append_fast(Facts, al_cdr(Fr)), Src, Attrs)
                            end;
                            false -> case ((Hd =:= "src") andalso (N =:= 2)) of
                                true -> V = al_nth(1, Cl),
                                case ((V =:= nil orelse V =:= []) orelse
                                    (is_number(V) andalso (V >= 0) andalso (V =< 2305843009213693951))) of
                                    true -> xa_air_parse_clauses_loop(al_cdr(Xs), Facts, V, Attrs);
                                    false -> xa_air_err("air-parse: (src ...) expects non-negative fixnum or nil")
                                end;
                                false -> case ((Hd =:= "ord") andalso (N =:= 2)) of
                                    true -> O = xa_air_ident_str(al_nth(1, Cl)),
                                    case ((not is_list(O)) orelse (not al_truthy(xa_air_ord_valid_p(O)))) of
                                        true -> xa_air_err("air-parse: invalid (ord ...) clause");
                                        false -> case al_truthy(xa_air_attr_has_key_p(Attrs, "ord")) of
                                            true -> xa_air_err("air-parse: duplicate (ord ...) clause");
                                            false -> xa_air_parse_clauses_loop(al_cdr(Xs), Facts, Src, al_cons(["ord", O], Attrs))
                                        end
                                    end;
                                    false -> case ((Hd =:= "reuse") andalso (N =< 2)) of
                                        true -> Rv = case (N =:= 2) of
                                            true -> al_nth(1, Cl);
                                            false -> true
                                        end,
                                        case ((not (Rv =:= nil orelse Rv =:= [])) andalso (not (Rv =:= true))) of
                                            true -> xa_air_err("air-parse: (reuse ...) expects boolean or no args");
                                            false -> case al_truthy(xa_air_attr_has_key_p(Attrs, "reuse")) of
                                                true -> xa_air_err("air-parse: duplicate (reuse ...) clause");
                                                false -> xa_air_parse_clauses_loop(
                                                    al_cdr(Xs),
                                                    Facts,
                                                    Src,
                                                    al_cons([
                                                        "reuse",
                                                        case (Rv =:= nil orelse Rv =:= []) of
                                                            true -> nil;
                                                            false -> true
                                                        end
                                                    ], Attrs)
                                                )
                                            end
                                        end;
                                        false -> case ((Hd =:= "cap") andalso (N =:= 2)) of
                                            true -> Cp = xa_air_ident_str(al_nth(1, Cl)),
                                            case ((not is_list(Cp)) orelse (xa_air_cap_bit(Cp) =:= 0)) of
                                                true -> xa_air_err(
                                                    ("air-parse: invalid (cap ...) clause " ++ case is_list(Cp) of
                                                        true -> Cp;
                                                        false -> ""
                                                    end)
                                                );
                                                false -> case al_truthy(xa_air_attr_has_key_p(Attrs, "cap")) of
                                                    true -> xa_air_err("air-parse: duplicate (cap ...) clause");
                                                    false -> xa_air_parse_clauses_loop(al_cdr(Xs), Facts, Src, al_cons(["cap", Cp], Attrs))
                                                end
                                            end;
                                            false -> case ((Hd =:= "eff") andalso (N >= 2)) of
                                                true -> case al_truthy(xa_air_attr_has_key_p(Attrs, "eff")) of
                                                    true -> xa_air_err("air-parse: duplicate (eff ...) clause");
                                                    false ->
                                                        Er = xa_air_parse_effs_loop(al_cdr(Cl), 0),
                                                        case al_truthy(xa_air_err_p(Er)) of
                                                            true -> Er;
                                                            false -> xa_air_parse_clauses_loop(al_cdr(Xs), Facts, Src, al_cons(["eff", al_cdr(Er)], Attrs))
                                                        end
                                                end;
                                                false -> case ((Hd =:= "attr") andalso (N =:= 3)) of
                                                    true -> Ak = xa_air_ident_str(al_nth(1, Cl)),
                                                    case (not is_list(Ak)) of
                                                        true -> xa_air_err("air-parse: invalid (attr ...) key");
                                                        false -> case al_truthy(xa_air_reserved_attr_key_p(Ak)) of
                                                            true -> xa_air_err(("air-parse: reserved attr key " ++ Ak));
                                                            false -> xa_air_parse_clauses_loop(al_cdr(Xs), Facts, Src, al_cons([Ak, al_nth(2, Cl)], Attrs))
                                                        end
                                                    end;
                                                    false -> xa_air_err(
                                                        ("air-parse: invalid or unknown clause " ++ case is_list(Hd) of
                                                            true -> Hd;
                                                            false -> ""
                                                        end)
                                                    )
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

%% Tail-recursively parses a homogeneous list of general AIR operands.
xa_air_parse_op_list_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            Or1 = xa_air_parse_operand(al_car(Xs)),
            case al_truthy(xa_air_err_p(Or1)) of
                true -> Or1;
                false -> xa_air_parse_op_list_loop(al_cdr(Xs), al_cons(al_cdr(Or1), Acc))
            end
    end.

%% Identifies memory and atomic ops whose first argument is a type token rather than a regular operand.
xa_air_op_takes_type0_p(Op) ->
    ((Op =:= "l.load") orelse
        (Op =:= "l.load.imm") orelse
        (Op =:= "l.load.vol") orelse
        (Op =:= "l.store") orelse
        (Op =:= "l.store.vol") orelse
        (Op =:= "l.loadx") orelse
        (Op =:= "l.storex") orelse
        (Op =:= "l.load.acq") orelse
        (Op =:= "l.load.sc") orelse
        (Op =:= "l.store.rel") orelse
        (Op =:= "l.store.sc") orelse
        (Op =:= "l.cas") orelse
        (Op =:= "l.xchg") orelse
        (Op =:= "l.xadd") orelse
        (Op =:= "v.load") orelse
        (Op =:= "v.store")).

%% Identifies call, trap, syscall, and symbol ops whose first argument is a bare symbol name.
xa_air_op_takes_sym0_p(Op) ->
    ((Op =:= "call") orelse
        (Op =:= "call.u") orelse
        (Op =:= "call.rt") orelse
        (Op =:= "call.ext") orelse
        (Op =:= "call.ext.raw") orelse
        (Op =:= "tailcall") orelse
        (Op =:= "tailcall.u") orelse
        (Op =:= "tailcall.rt") orelse
        (Op =:= "h.clo.new") orelse
        (Op =:= "l.cpu.has") orelse
        (Op =:= "l.sys") orelse
        (Op =:= "l.sym.addr") orelse
        (Op =:= "trap")).

%% Identifies guard ops (h.is, h.check) whose first argument is a runtime kind tag.
xa_air_op_takes_kind0_p(Op) ->
    ((Op =:= "h.is") orelse (Op =:= "h.check")).

%% Tests whether a raw argument parses as an explicit (type ...) form or a bare AIR type name.
xa_air_type_form_p(X) ->
    case case (is_list(X) andalso X =/= []) of
        true ->
            case al_truthy(xa_air_proper_list_p(X)) of
                true ->
                    (xa_air_ident_str(al_car(X)) =:= "type");
                false -> nil
            end;
        false -> nil
    end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (not al_truthy(xa_air_err_p(xa_air_parse_type(X))))
    end.

%% Parses a leading type argument, accepting either bare type syntax or explicit (type ...).
xa_air_parse_type_arg0(A0) ->
    case ((is_list(A0) andalso A0 =/= []) andalso
        al_truthy(xa_air_proper_list_p(A0)) andalso
        (xa_air_ident_str(al_car(A0)) =:= "type")) of
        true -> xa_air_parse_simple_operand(A0);
        false ->
            Tr = xa_air_parse_type(A0),
            case al_truthy(xa_air_err_p(Tr)) of
                true -> Tr;
                false -> xa_air_ok(['imm-type', al_cdr(Tr)])
            end
    end.

%% Parses a leading symbol argument, promoting bare symbols or strings to (imm-sym ...) immediates.
xa_air_parse_sym_arg0(A0) ->
    case (is_atom(A0) andalso (not (A0 =:= true))) of
        true -> S = al_str(A0),
        case (al_len(S) > 0) of
            true -> xa_air_ok(['imm-sym', S]);
            false -> xa_air_err("air-parse: empty symbol arg")
        end;
        false -> case is_list(A0) of
            true -> case (al_len(A0) > 0) of
                true -> xa_air_ok(['imm-sym', A0]);
                false -> xa_air_err("air-parse: empty string arg")
            end;
            false -> xa_air_parse_operand(A0)
        end
    end.

%% Checks whether a string is a valid runtime guard kind (header kinds plus fix, nil, number, and list).
xa_air_guard_kind_p(K) ->
    (is_list(K) andalso
        (not (K =:= "t")) andalso
        ((K =:= "fix") orelse
            (K =:= "nil") orelse
            (K =:= "number") orelse
            (K =:= "list") orelse
            (not al_null(xa_air_kind_info(K))))).

%% Parses a leading kind argument for h.is/h.check, accepting bare names or (kind ...).
xa_air_parse_kind_arg0(A0) ->
    case ((is_list(A0) andalso A0 =/= []) andalso
        al_truthy(xa_air_proper_list_p(A0)) andalso
        (xa_air_ident_str(al_car(A0)) =:= "kind")) of
        true -> xa_air_parse_simple_operand(A0);
        false ->
            K = xa_air_ident_str(A0),
            case al_truthy(xa_air_guard_kind_p(K)) of
                true -> xa_air_ok(['imm-kind', K]);
                false ->
                    xa_air_err(
                        ("air-parse: unknown kind " ++ case is_list(K) of
                            true -> K;
                            false -> ""
                        end)
                    )
            end
    end.

%% Parses the refinement fact argument of h.refine, accepting bare fact syntax or (fact ...).
xa_air_parse_fact_arg(A1) ->
    case ((is_list(A1) andalso A1 =/= []) andalso
        al_truthy(xa_air_proper_list_p(A1)) andalso
        (xa_air_ident_str(al_car(A1)) =:= "fact")) of
        true -> xa_air_parse_simple_operand(A1);
        false ->
            Fr = xa_air_parse_fact(A1),
            case al_truthy(xa_air_err_p(Fr)) of
                true -> Fr;
                false -> xa_air_ok(['imm-fact', al_cdr(Fr)])
            end
    end.

%% Parses a switch or h.case arm key (integer, symbol, string, (i ...), or (sym ...)).
xa_air_parse_sw_key(K) ->
    case is_number(K) of
        true -> xa_air_ok(K);
        false -> case is_atom(K) of
            true -> S = al_str(K),
            case (al_len(S) > 0) of
                true -> xa_air_ok(S);
                false -> xa_air_err("air-parse: empty switch key")
            end;
            false -> case is_list(K) of
                true -> case (al_len(K) > 0) of
                    true -> xa_air_ok(K);
                    false -> xa_air_err("air-parse: empty switch key")
                end;
                false -> case ((is_list(K) andalso K =/= []) andalso
                    al_truthy(xa_air_proper_list_p(K)) andalso
                    (xa_air_ident_str(al_car(K)) =:= "sym") andalso
                    (xa_list_len(K) =:= 2)) of
                    true -> S_1 = xa_air_ident_str(al_nth(1, K)),
                    case is_list(S_1) of
                        true -> xa_air_ok(S_1);
                        false -> xa_air_err("air-parse: invalid switch key")
                    end;
                    false -> case ((is_list(K) andalso K =/= []) andalso
                        al_truthy(xa_air_proper_list_p(K)) andalso
                        (xa_air_ident_str(al_car(K)) =:= "i") andalso
                        (xa_list_len(K) =:= 2) andalso
                        is_number(al_nth(1, K))) of
                        true -> xa_air_ok(al_nth(1, K));
                        false -> xa_air_err("air-parse: invalid switch key")
                    end
                end
            end
        end
    end.

%% Parses a single (key target) branch arm into a (sw-arm key blk-ref) record.
xa_air_parse_sw_arm(Arm) ->
    case (not ((is_list(Arm) andalso Arm =/= []) andalso
        al_truthy(xa_air_proper_list_p(Arm)) andalso
        (xa_list_len(Arm) =:= 2))) of
        true -> xa_air_err("air-parse: malformed switch arm");
        false ->
            Kr = xa_air_parse_sw_key(al_car(Arm)),
            case al_truthy(xa_air_err_p(Kr)) of
                true -> Kr;
                false ->
                    Br1 = xa_air_parse_blk_ref(al_nth(1, Arm)),
                    case al_truthy(xa_air_err_p(Br1)) of
                        true -> Br1;
                        false -> xa_air_ok(['sw-arm', al_cdr(Kr), al_cdr(Br1)])
                    end
            end
    end.

%% Tail-recursively parses a list of switch arms into sw-arm records.
xa_air_parse_sw_arms_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            Ar = xa_air_parse_sw_arm(al_car(Xs)),
            case al_truthy(xa_air_err_p(Ar)) of
                true -> Ar;
                false -> xa_air_parse_sw_arms_loop(al_cdr(Xs), al_cons(al_cdr(Ar), Acc))
            end
    end.

%% Checks whether an element has the 2-item proper-list shape of a grouped switch arm.
xa_air_grouped_sw_arm_elem_p(A) ->
    case (is_list(A) andalso A =/= []) of
        true ->
            case al_truthy(xa_air_proper_list_p(A)) of true -> (xa_list_len(A) =:= 2); false -> nil end;
        false -> nil
    end.

%% Verifies that every entry in a candidate grouped switch-arm list has valid 2-item arm shape.
xa_air_all_sw_arms_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(xa_air_grouped_sw_arm_elem_p(al_car(Xs))) of
            true -> xa_air_all_sw_arms_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% Distinguishes grouped ((k blk) ...) switch syntax from flat arm lists or tagged (i/sym ...) operands.
xa_air_grouped_sw_arms_p(R1) ->
    case (R1 =:= nil orelse R1 =:= []) of
        true -> true;
        false -> case ((is_list(R1) andalso R1 =/= []) andalso
            al_truthy(xa_air_proper_list_p(R1)) andalso
            al_truthy(xa_air_all_sw_arms_p(R1))) of
            true -> A0 = al_car(R1),
            Hd = xa_air_ident_str(al_car(A0)),
            (((not (Hd =:= "i")) andalso (not (Hd =:= "sym"))) orelse al_pairp(al_nth(1, A0)));
            false -> nil
        end
    end.

%% Recognizes a (default target) clause in switch and h.case forms.
xa_air_default_clause_p(X) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            case al_truthy(xa_air_proper_list_p(X)) of
                true ->
                    ((xa_list_len(X) =:= 2) andalso (xa_air_ident_str(al_car(X)) =:= "default"));
                false -> nil
            end;
        false -> nil
    end.

%% Identifies S-expression heads that denote tagged AIR operands rather than h.case dispatch arms.
xa_air_operand_tag_hd_p(Hd) ->
    ((Hd =:= "i") orelse
        (Hd =:= "f") orelse
        (Hd =:= "sym") orelse
        (Hd =:= "str") orelse
        (Hd =:= "data") orelse
        (Hd =:= "type") orelse
        (Hd =:= "kind") orelse
        (Hd =:= "fact") orelse
        (Hd =:= "blk")).

%% Parses flat h.case arguments, disambiguating (default ...), tagged operands, and (key target) arms.
xa_air_parse_hcase_flat_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            X = al_car(Xs),
            case ((is_list(X) andalso X =/= []) andalso
                al_truthy(xa_air_proper_list_p(X)) andalso
                (xa_list_len(X) =:= 2)) of
                true ->
                    Hd = xa_air_ident_str(al_car(X)),
                    X1 = al_nth(1, X),
                    case (Hd =:= "default") of
                        true -> Dr = xa_air_parse_blk_ref(X1),
                        case al_truthy(xa_air_err_p(Dr)) of
                            true -> Dr;
                            false -> xa_air_parse_hcase_flat_loop(al_cdr(Xs), al_cons(al_cdr(Dr), Acc))
                        end;
                        false -> case (al_truthy(xa_air_operand_tag_hd_p(Hd)) andalso (not (is_list(X1) andalso X1 =/= []))) of
                            true -> Or1 = xa_air_parse_operand(X),
                            case al_truthy(xa_air_err_p(Or1)) of
                                true -> Or1;
                                false -> xa_air_parse_hcase_flat_loop(al_cdr(Xs), al_cons(al_cdr(Or1), Acc))
                            end;
                            false -> Ar = xa_air_parse_sw_arm(X),
                            case al_truthy(xa_air_err_p(Ar)) of
                                true -> Ar;
                                false -> xa_air_parse_hcase_flat_loop(al_cdr(Xs), al_cons(al_cdr(Ar), Acc))
                            end
                        end
                    end;
                false ->
                    Or1_1 = xa_air_parse_operand(X),
                    case al_truthy(xa_air_err_p(Or1_1)) of
                        true -> Or1_1;
                        false -> xa_air_parse_hcase_flat_loop(al_cdr(Xs), al_cons(al_cdr(Or1_1), Acc))
                    end
            end
    end.

%% Parses h.case arms and optional default target in either grouped or flat textual syntax.
xa_air_parse_hcase_tail(Rest) ->
    case (Rest =:= nil orelse Rest =:= []) of
        true -> xa_air_ok(nil);
        false ->
            R1 = al_car(Rest),
            Tail = al_cdr(Rest),
            case (al_truthy(xa_air_grouped_sw_arms_p(R1)) andalso
                ((Tail =:= nil orelse Tail =:= []) orelse al_truthy(xa_air_default_clause_p(al_car(Tail))))) of
                true ->
                    Ar = xa_air_parse_sw_arms_loop(R1, nil),
                    case al_truthy(xa_air_err_p(Ar)) of
                        true -> Ar;
                        false -> case (Tail =:= nil orelse Tail =:= []) of
                            true -> xa_air_ok(al_cdr(Ar));
                            false -> Dr = xa_air_parse_blk_ref(al_nth(1, al_car(Tail))),
                            Rr = xa_air_parse_op_list_loop(al_cdr(Tail), nil),
                            case al_truthy(xa_air_err_p(Dr)) of
                                true -> Dr;
                                false -> case al_truthy(xa_air_err_p(Rr)) of
                                    true -> Rr;
                                    false -> xa_air_ok(xa_append_fast(al_cdr(Ar), al_cons(al_cdr(Dr), al_cdr(Rr))))
                                end
                            end
                        end
                    end;
                false -> xa_air_parse_hcase_flat_loop(Rest, nil)
            end
    end.

%% Parses a leading type argument followed by standard operands for typed memory and cast ops.
xa_air_parse_typed0_and_rest(A0, Rest) ->
    R0 = xa_air_parse_type_arg0(A0),
    case al_truthy(xa_air_err_p(R0)) of
        true -> R0;
        false ->
            Rr = xa_air_parse_op_list_loop(Rest, nil),
            case al_truthy(xa_air_err_p(Rr)) of
                true -> Rr;
                false -> xa_air_ok(al_cons(al_cdr(R0), al_cdr(Rr)))
            end
    end.

%% Parses a leading symbol argument followed by standard operands for calls, traps, and intrinsics.
xa_air_parse_sym0_and_rest(A0, Rest) ->
    R0 = xa_air_parse_sym_arg0(A0),
    case al_truthy(xa_air_err_p(R0)) of
        true -> R0;
        false ->
            Rr = xa_air_parse_op_list_loop(Rest, nil),
            case al_truthy(xa_air_err_p(Rr)) of
                true -> Rr;
                false -> xa_air_ok(al_cons(al_cdr(R0), al_cdr(Rr)))
            end
    end.

%% Parses l.tc.load/l.tc.store arguments, handling the optional leading type before the TC slot name.
xa_air_parse_tc_args(Op, A0, Rest, N) ->
    case (((Op =:= "l.tc.load") andalso ((N =:= 2) orelse (N =:= 3))) orelse
        ((Op =:= "l.tc.store") andalso ((N =:= 3) orelse (N =:= 4)))) of
        true ->
            case al_truthy(xa_air_type_form_p(A0)) of
                true ->
                    R0 = xa_air_parse_type_arg0(A0),
                    R1 = xa_air_parse_sym_arg0(al_car(Rest)),
                    Rr = xa_air_parse_op_list_loop(al_cdr(Rest), nil),
                    case al_truthy(xa_air_err_p(R0)) of
                        true -> R0;
                        false -> case al_truthy(xa_air_err_p(R1)) of
                            true -> R1;
                            false -> case al_truthy(xa_air_err_p(Rr)) of
                                true -> Rr;
                                false -> xa_air_ok([al_cdr(R0) | al_cons(al_cdr(R1), al_cdr(Rr))])
                            end
                        end
                    end;
                false -> xa_air_parse_sym0_and_rest(A0, Rest)
            end;
        false -> xa_air_parse_sym0_and_rest(A0, Rest)
    end.

%% Identifies conversion and broadcast ops that accept an optional leading target-type argument.
xa_air_parse_opt_width_op_p(Op) ->
    ((Op =:= "l.zext") orelse
        (Op =:= "l.sext") orelse
        (Op =:= "l.trunc") orelse
        (Op =:= "l.bitcast") orelse
        (Op =:= "v.broadcast") orelse
        (Op =:= "v.movemask") orelse
        (Op =:= "v.widen") orelse
        (Op =:= "v.extract")).

%% Dispatches op-specific argument parsing so bare types, symbols, kinds, facts, and h.case arms normalize cleanly.
xa_air_parse_op_args(Op, RawArgs) ->
    case (RawArgs =:= nil orelse RawArgs =:= []) of
        true -> xa_air_ok(nil);
        false ->
            A0 = al_car(RawArgs),
            Rest = al_cdr(RawArgs),
            N = xa_list_len(RawArgs),
            case al_truthy(xa_air_op_takes_type0_p(Op)) of
                true -> xa_air_parse_typed0_and_rest(A0, Rest);
                false -> case ((Op =:= "l.tc.load") orelse (Op =:= "l.tc.store")) of
                    true -> xa_air_parse_tc_args(Op, A0, Rest, N);
                    false -> case ((Op =:= "l.store.wb") andalso (N =:= 4) andalso al_truthy(xa_air_type_form_p(A0))) of
                        true -> xa_air_parse_typed0_and_rest(A0, Rest);
                        false -> case (al_truthy(xa_air_parse_opt_width_op_p(Op)) andalso
                            (N =:= 2) andalso
                            al_truthy(xa_air_type_form_p(A0))) of
                            true -> xa_air_parse_typed0_and_rest(A0, Rest);
                            false -> case al_truthy(xa_air_op_takes_sym0_p(Op)) of
                                true -> xa_air_parse_sym0_and_rest(A0, Rest);
                                false -> case al_truthy(xa_air_op_takes_kind0_p(Op)) of
                                    true -> R0 = xa_air_parse_kind_arg0(A0),
                                    case al_truthy(xa_air_err_p(R0)) of
                                        true -> R0;
                                        false ->
                                            Rr = xa_air_parse_op_list_loop(Rest, nil),
                                            case al_truthy(xa_air_err_p(Rr)) of
                                                true -> Rr;
                                                false -> xa_air_ok(al_cons(al_cdr(R0), al_cdr(Rr)))
                                            end
                                    end;
                                    false -> case ((Op =:= "h.refine") andalso (N =:= 2)) of
                                        true -> R0_1 = xa_air_parse_operand(A0),
                                        case al_truthy(xa_air_err_p(R0_1)) of
                                            true -> R0_1;
                                            false ->
                                                R1 = xa_air_parse_fact_arg(al_nth(1, RawArgs)),
                                                case al_truthy(xa_air_err_p(R1)) of
                                                    true -> R1;
                                                    false -> xa_air_ok([al_cdr(R0_1), al_cdr(R1)])
                                                end
                                        end;
                                        false -> case ((Op =:= "h.catch.enter") andalso (N =:= 1)) of
                                            true -> Br1 = case ((is_list(A0) andalso A0 =/= []) andalso
                                                al_truthy(xa_air_proper_list_p(A0)) andalso
                                                (xa_air_ident_str(al_car(A0)) =:= "blk")) of
                                                true -> xa_air_parse_blk_ref(al_cdr(A0));
                                                false -> xa_air_parse_blk_ref(A0)
                                            end,
                                            case al_truthy(xa_air_err_p(Br1)) of
                                                true -> Br1;
                                                false -> xa_air_ok([al_cdr(Br1)])
                                            end;
                                            false -> case ((Op =:= "l.fcmp") andalso
                                                (N =:= 3) andalso
                                                (is_atom(A0) orelse
                                                    is_list(A0) orelse
                                                    ((is_list(A0) andalso A0 =/= []) andalso
                                                        al_truthy(xa_air_proper_list_p(A0)) andalso
                                                        (xa_air_ident_str(al_car(A0)) =:= "sym")))) of
                                                true -> xa_air_parse_sym0_and_rest(A0, Rest);
                                                false -> case ((Op =:= "v.reduce") andalso
                                                    ((N =:= 2) orelse (N =:= 3)) andalso
                                                    (is_atom(A0) orelse
                                                        is_list(A0) orelse
                                                        ((is_list(A0) andalso A0 =/= []) andalso
                                                            al_truthy(xa_air_proper_list_p(A0)) andalso
                                                            (xa_air_ident_str(al_car(A0)) =:= "sym")))) of
                                                    true -> xa_air_parse_sym0_and_rest(A0, Rest);
                                                    false -> case ((Op =:= "l.fence") andalso (N =:= 1) andalso is_atom(A0)) of
                                                        true -> S = xa_air_ident_str(A0),
                                                        case (S =:= nil orelse S =:= []) of
                                                            true -> xa_air_err("air-parse: empty fence ordering");
                                                            false -> xa_air_ok([['imm-sym', S]])
                                                        end;
                                                        false -> case (Op =:= "h.struct.new") of
                                                            true -> K0 = xa_air_ident_str(A0),
                                                            case (is_list(K0) andalso (not al_null(xa_air_kind_info(K0)))) of
                                                                true ->
                                                                    Rr_1 = xa_air_parse_op_list_loop(Rest, nil),
                                                                    case al_truthy(xa_air_err_p(Rr_1)) of
                                                                        true -> Rr_1;
                                                                        false -> xa_air_ok(al_cons(['imm-kind', K0], al_cdr(Rr_1)))
                                                                    end;
                                                                false -> xa_air_parse_op_list_loop(RawArgs, nil)
                                                            end;
                                                            false -> case ((Op =:= "h.struct.get") andalso (N =:= 3)) of
                                                                true -> K0_1 = xa_air_ident_str(A0),
                                                                case (is_list(K0_1) andalso (not al_null(xa_air_kind_info(K0_1)))) of
                                                                    true ->
                                                                        Rr_2 = xa_air_parse_op_list_loop(Rest, nil),
                                                                        case al_truthy(xa_air_err_p(Rr_2)) of
                                                                            true -> Rr_2;
                                                                            false -> xa_air_ok(al_cons(['imm-kind', K0_1], al_cdr(Rr_2)))
                                                                        end;
                                                                    false -> xa_air_parse_op_list_loop(RawArgs, nil)
                                                                end;
                                                                false -> case (Op =:= "h.case") of
                                                                    true -> R0_2 = xa_air_parse_operand(A0),
                                                                    case al_truthy(xa_air_err_p(R0_2)) of
                                                                        true -> R0_2;
                                                                        false ->
                                                                            Rr_3 = xa_air_parse_hcase_tail(Rest),
                                                                            case al_truthy(xa_air_err_p(Rr_3)) of
                                                                                true -> Rr_3;
                                                                                false -> xa_air_ok(al_cons(al_cdr(R0_2), al_cdr(Rr_3)))
                                                                            end
                                                                    end;
                                                                    false -> xa_air_parse_op_list_loop(RawArgs, nil)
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

%% Parses a single SSA destination as either a bare name (defaulting to val) or (name type).
xa_air_parse_dst_spec(Spec) ->
    case is_atom(Spec) of
        true -> Nm = xa_air_val_ident_str(Spec),
        case (Nm =:= nil orelse Nm =:= []) of
            true -> xa_air_err("air-parse: invalid dst name");
            false -> xa_air_ok([Nm, "val"])
        end;
        false -> case is_list(Spec) of
            true -> Nm_1 = xa_air_val_ident_str(Spec),
            case (Nm_1 =:= nil orelse Nm_1 =:= []) of
                true -> xa_air_err("air-parse: invalid dst name");
                false -> xa_air_ok([Nm_1, "val"])
            end;
            false -> case ((is_list(Spec) andalso Spec =/= []) andalso
                al_truthy(xa_air_proper_list_p(Spec)) andalso
                (xa_list_len(Spec) =:= 2)) of
                true -> Nm_2 = xa_air_val_ident_str(al_car(Spec)),
                case (Nm_2 =:= nil orelse Nm_2 =:= []) of
                    true -> xa_air_err("air-parse: dst name must be non-empty symbol or string (not t)");
                    false ->
                        Tr = xa_air_parse_type(al_nth(1, Spec)),
                        case al_truthy(xa_air_err_p(Tr)) of
                            true -> Tr;
                            false -> xa_air_ok([Nm_2, al_cdr(Tr)])
                        end
                end;
                false -> xa_air_err("air-parse: malformed dst spec")
            end
        end
    end.

%% Tail-recursively parses a multi-destination list for instructions returning multiple SSA values.
xa_air_parse_dsts_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            Dr = xa_air_parse_dst_spec(al_car(Xs)),
            case al_truthy(xa_air_err_p(Dr)) of
                true -> Dr;
                false -> xa_air_parse_dsts_loop(al_cdr(Xs), al_cons(al_cdr(Dr), Acc))
            end
    end.

%% Disambiguates a single typed destination (v i64) from a 2-element list of untyped destinations.
xa_air_single_typed_dst_p(DstForm) ->
    case ((is_list(DstForm) andalso DstForm =/= []) andalso
        al_truthy(xa_air_proper_list_p(DstForm)) andalso
        (xa_list_len(DstForm) =:= 2)) of
        true ->
            Nm = al_car(DstForm),
            Ty = al_nth(1, DstForm),
            ((not al_null(xa_air_val_ident_str(Nm))) andalso
                (not al_truthy(xa_air_err_p(xa_air_parse_type(Ty)))));
        false -> nil
    end.

%% Parses the destination clause of (= dst ...) for bare, single-typed, or multi-value bindings.
xa_air_parse_dsts(DstForm) ->
    case (DstForm =:= nil orelse DstForm =:= []) of
        true -> xa_air_ok(nil);
        false -> case is_atom(DstForm) of
            true -> Nm = xa_air_val_ident_str(DstForm),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> xa_air_err("air-parse: invalid dst name");
                false -> xa_air_ok([[Nm, "val"]])
            end;
            false -> case al_truthy(xa_air_single_typed_dst_p(DstForm)) of
                true -> Tr = xa_air_parse_type(al_nth(1, DstForm)),
                xa_air_ok([[xa_air_val_ident_str(al_car(DstForm)), al_cdr(Tr)]]);
                false -> case ((is_list(DstForm) andalso DstForm =/= []) andalso al_truthy(xa_air_proper_list_p(DstForm))) of
                    true -> xa_air_parse_dsts_loop(DstForm, nil);
                    false -> xa_air_err("air-parse: malformed dst list")
                end
            end
        end
    end.

%% Parses a single AIR instruction in either (= dst (op ...)) or void (op ...) form with trailing clauses.
xa_air_parse_inst(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso al_truthy(xa_air_proper_list_p(Form)))) of
        true -> xa_air_err("air-parse: malformed instruction");
        false ->
            Hd = xa_air_ident_str(al_car(Form)),
            case (Hd =:= "=") of
                true ->
                    case (xa_list_len(Form) < 3) of
                        true -> xa_air_err("air-parse: (= dst (op ...)) requires dst and op form");
                        false ->
                            Dr = xa_air_parse_dsts(al_nth(1, Form)),
                            Opform = al_nth(2, Form),
                            Clauses = al_cdr(al_cdr(al_cdr(Form))),
                            case al_truthy(xa_air_err_p(Dr)) of
                                true -> Dr;
                                false -> case al_null(al_cdr(Dr)) of
                                    true -> xa_air_err("air-parse: = requires at least one destination");
                                    false -> case (not ((is_list(Opform) andalso Opform =/= []) andalso al_truthy(xa_air_proper_list_p(Opform)))) of
                                        true -> xa_air_err("air-parse: expected (op args...) in =");
                                        false -> Op = xa_air_ident_str(al_car(Opform)),
                                        case (Op =:= nil orelse Op =:= []) of
                                            true -> xa_air_err("air-parse: op must be non-empty symbol or string");
                                            false ->
                                                Ar = xa_air_parse_op_args(Op, al_cdr(Opform)),
                                                Cr = xa_air_parse_clauses_loop(Clauses, nil, nil, nil),
                                                case al_truthy(xa_air_err_p(Ar)) of
                                                    true -> Ar;
                                                    false -> case al_truthy(xa_air_err_p(Cr)) of
                                                        true -> Cr;
                                                        false -> Cinfo = al_cdr(Cr),
                                                        xa_air_ok(xa_air_mk_inst(al_cdr(Dr), Op, al_cdr(Ar), al_nth(0, Cinfo), al_nth(1, Cinfo), al_nth(2, Cinfo)))
                                                    end
                                                end
                                        end
                                    end
                                end
                            end
                    end;
                false ->
                    Split = xa_air_split_tail_clauses_loop(lists:reverse(al_cdr(Form)), nil),
                    RawArgs = al_car(Split),
                    Clauses_1 = al_cdr(Split),
                    case (Hd =:= nil orelse Hd =:= []) of
                        true -> xa_air_err("air-parse: op must be non-empty symbol or string");
                        false ->
                            Ar_1 = xa_air_parse_op_args(Hd, RawArgs),
                            Cr_1 = xa_air_parse_clauses_loop(Clauses_1, nil, nil, nil),
                            case al_truthy(xa_air_err_p(Ar_1)) of
                                true -> Ar_1;
                                false -> case al_truthy(xa_air_err_p(Cr_1)) of
                                    true -> Cr_1;
                                    false -> Cinfo_1 = al_cdr(Cr_1),
                                    xa_air_ok(xa_air_mk_inst(nil, Hd, al_cdr(Ar_1), al_nth(0, Cinfo_1), al_nth(1, Cinfo_1), al_nth(2, Cinfo_1)))
                                end
                            end
                    end
            end
    end.

%% Parses a jump terminator supporting both (jump (blk args...)) and shorthand (jump blk args...).
xa_air_parse_jump_term(RawArgs) ->
    case (RawArgs =:= nil orelse RawArgs =:= []) of
        true -> xa_air_err("air-parse: jump requires target block");
        false -> case ((xa_list_len(RawArgs) =:= 1) andalso al_pairp(al_car(RawArgs))) of
            true -> Br1 = xa_air_parse_blk_ref(al_car(RawArgs)),
            case al_truthy(xa_air_err_p(Br1)) of
                true -> Br1;
                false -> xa_air_ok([al_cdr(Br1)])
            end;
            false -> Bn = xa_air_ident_str(al_car(RawArgs)),
            case (Bn =:= nil orelse Bn =:= []) of
                true -> xa_air_err("air-parse: jump target must be block name");
                false ->
                    Ar = xa_air_parse_blk_ref_args(al_cdr(RawArgs), nil),
                    case al_truthy(xa_air_err_p(Ar)) of
                        true -> Ar;
                        false -> xa_air_ok([['blk-ref', Bn, al_cdr(Ar)]])
                    end
            end
        end
    end.

%% Parses a conditional br terminator's condition operand and true/false block references.
xa_air_parse_br_term(RawArgs) ->
    case (not (xa_list_len(RawArgs) =:= 3)) of
        true -> xa_air_err("air-parse: br requires cond and 2 branch targets");
        false ->
            Cnd = xa_air_parse_operand(al_nth(0, RawArgs)),
            B1 = xa_air_parse_blk_ref(al_nth(1, RawArgs)),
            B2 = xa_air_parse_blk_ref(al_nth(2, RawArgs)),
            case al_truthy(xa_air_err_p(Cnd)) of
                true -> Cnd;
                false -> case al_truthy(xa_air_err_p(B1)) of
                    true -> B1;
                    false -> case al_truthy(xa_air_err_p(B2)) of
                        true -> B2;
                        false -> xa_air_ok([al_cdr(Cnd), al_cdr(B1), al_cdr(B2)])
                    end
                end
            end
    end.

%% Splits flat switch arguments at the (default ...) clause into arms, default, and trailing clauses.
xa_air_split_switch_flat(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_err("air-parse: switch missing (default ...) clause");
        false -> case al_truthy(xa_air_default_clause_p(al_car(Xs))) of
            true -> xa_air_ok([lists:reverse(Acc), al_car(Xs), al_cdr(Xs)]);
            false -> xa_air_split_switch_flat(al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Parses a switch terminator in grouped or flat arm syntax along with its default target and clauses.
xa_air_parse_switch_term(RawArgs) ->
    case (xa_list_len(RawArgs) < 2) of
        true -> xa_air_err("air-parse: switch requires value, arms, and default");
        false ->
            Vr = xa_air_parse_operand(al_car(RawArgs)),
            Rest = al_cdr(RawArgs),
            case al_truthy(xa_air_err_p(Vr)) of
                true -> Vr;
                false ->
                    R1 = al_car(Rest),
                    case (al_truthy(xa_air_grouped_sw_arms_p(R1)) andalso
                        (xa_list_len(Rest) >= 2) andalso
                        al_truthy(xa_air_default_clause_p(al_nth(1, Rest)))) of
                        true ->
                            Ar = xa_air_parse_sw_arms_loop(R1, nil),
                            Dr = xa_air_parse_blk_ref(al_nth(1, al_nth(1, Rest))),
                            Cr = xa_air_parse_clauses_loop(al_cdr(al_cdr(Rest)), nil, nil, nil),
                            case al_truthy(xa_air_err_p(Ar)) of
                                true -> Ar;
                                false -> case al_truthy(xa_air_err_p(Dr)) of
                                    true -> Dr;
                                    false -> case al_truthy(xa_air_err_p(Cr)) of
                                        true -> Cr;
                                        false -> xa_air_ok([al_cons(al_cdr(Vr), xa_append_fast(al_cdr(Ar), [al_cdr(Dr)])), al_cdr(Cr)])
                                    end
                                end
                            end;
                        false ->
                            Sr = xa_air_split_switch_flat(Rest, nil),
                            case al_truthy(xa_air_err_p(Sr)) of
                                true -> Sr;
                                false ->
                                    Sinfo = al_cdr(Sr),
                                    Ar_1 = xa_air_parse_sw_arms_loop(al_nth(0, Sinfo), nil),
                                    Dr_1 = xa_air_parse_blk_ref(al_nth(1, al_nth(1, Sinfo))),
                                    Cr_1 = xa_air_parse_clauses_loop(al_nth(2, Sinfo), nil, nil, nil),
                                    case al_truthy(xa_air_err_p(Ar_1)) of
                                        true -> Ar_1;
                                        false -> case al_truthy(xa_air_err_p(Dr_1)) of
                                            true -> Dr_1;
                                            false -> case al_truthy(xa_air_err_p(Cr_1)) of
                                                true -> Cr_1;
                                                false -> xa_air_ok([al_cons(al_cdr(Vr), xa_append_fast(al_cdr(Ar_1), [al_cdr(Dr_1)])), al_cdr(Cr_1)])
                                            end
                                        end
                                    end
                            end
                    end
            end
    end.

%% Validates that a parsed terminator carries no (facts ...) clause and constructs the air-term record.
xa_air_finish_term(Op, Args, Ci) ->
    case (not al_null(al_nth(0, Ci))) of
        true -> xa_air_err("air-parse: terminators cannot have (facts ...) clause");
        false -> xa_air_ok(xa_air_mk_term(Op, Args, al_nth(1, Ci), al_nth(2, Ci)))
    end.

%% Parses a basic block's final terminator form (br, switch, jump, ret, tailcall, trap, unreachable, h.catch-ret).
xa_air_parse_term(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso al_truthy(xa_air_proper_list_p(Form)))) of
        true -> xa_air_err("air-parse: malformed terminator");
        false ->
            Op = xa_air_ident_str(al_car(Form)),
            case (Op =:= nil orelse Op =:= []) of
                true -> xa_air_err("air-parse: terminator op must be symbol or string");
                false -> case (Op =:= "=") of
                    true -> xa_air_err("air-parse: block cannot end with = instruction");
                    false -> case (Op =:= "br") of
                        true -> Raw = al_cdr(Form),
                        case (xa_list_len(Raw) < 3) of
                            true -> xa_air_err("air-parse: br requires cond and 2 targets");
                            false ->
                                Fixed = [al_nth(0, Raw), al_nth(1, Raw), al_nth(2, Raw)],
                                Clauses = al_cdr(al_cdr(al_cdr(Raw))),
                                Brr = xa_air_parse_br_term(Fixed),
                                Cr = xa_air_parse_clauses_loop(Clauses, nil, nil, nil),
                                case al_truthy(xa_air_err_p(Brr)) of
                                    true -> Brr;
                                    false -> case al_truthy(xa_air_err_p(Cr)) of
                                        true -> Cr;
                                        false -> xa_air_finish_term(Op, al_cdr(Brr), al_cdr(Cr))
                                    end
                                end
                        end;
                        false -> case (Op =:= "switch") of
                            true -> Swr = xa_air_parse_switch_term(al_cdr(Form)),
                            case al_truthy(xa_air_err_p(Swr)) of
                                true -> Swr;
                                false ->
                                    Swi = al_cdr(Swr),
                                    xa_air_finish_term(Op, al_nth(0, Swi), al_nth(1, Swi))
                            end;
                            false -> case (Op =:= "jump") of
                                true -> Raw_1 = al_cdr(Form),
                                case (Raw_1 =:= nil orelse Raw_1 =:= []) of
                                    true -> xa_air_err("air-parse: jump requires target block");
                                    false ->
                                        Split = xa_air_split_tail_clauses_loop(lists:reverse(al_cdr(Raw_1)), nil),
                                        RawArgs = al_cons(al_car(Raw_1), al_car(Split)),
                                        Clauses_1 = al_cdr(Split),
                                        Ar = xa_air_parse_jump_term(RawArgs),
                                        Cr_1 = xa_air_parse_clauses_loop(Clauses_1, nil, nil, nil),
                                        case al_truthy(xa_air_err_p(Ar)) of
                                            true -> Ar;
                                            false -> case al_truthy(xa_air_err_p(Cr_1)) of
                                                true -> Cr_1;
                                                false -> xa_air_finish_term(Op, al_cdr(Ar), al_cdr(Cr_1))
                                            end
                                        end
                                end;
                                false -> Split_1 = xa_air_split_tail_clauses_loop(lists:reverse(al_cdr(Form)), nil),
                                RawArgs_1 = al_car(Split_1),
                                Clauses_2 = al_cdr(Split_1),
                                Ar_1 = xa_air_parse_op_args(Op, RawArgs_1),
                                Cr_2 = xa_air_parse_clauses_loop(Clauses_2, nil, nil, nil),
                                case al_truthy(xa_air_err_p(Ar_1)) of
                                    true -> Ar_1;
                                    false -> case al_truthy(xa_air_err_p(Cr_2)) of
                                        true -> Cr_2;
                                        false -> xa_air_finish_term(Op, al_cdr(Ar_1), al_cdr(Cr_2))
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Tests whether an opcode mnemonic names a block terminator rather than an ordinary instruction.
xa_air_term_op_p(Op) ->
    Info = xa_air_op_info_term(Op),
    (not (Info =:= nil orelse Info =:= [])).

%% Tail-recursively parses a list of non-empty symbol or string attribute tags.
xa_air_parse_str_attrs_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok(lists:reverse(Acc));
        false ->
            S = xa_air_ident_str(al_car(Xs)),
            case is_list(S) of
                true -> xa_air_parse_str_attrs_loop(al_cdr(Xs), al_cons(S, Acc));
                false -> xa_air_err("air-parse: attr must be non-empty symbol or string")
            end
    end.

%% Parses a block's body forms into sequential instructions and requires the final form to be a terminator.
xa_air_parse_blk_insts_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_err("air-parse: block missing terminator");
        false -> case al_null(al_cdr(Xs)) of
            true -> Lastf = al_car(Xs),
            case (not ((is_list(Lastf) andalso Lastf =/= []) andalso al_truthy(xa_air_proper_list_p(Lastf)))) of
                true -> xa_air_err("air-parse: malformed block terminator");
                false ->
                    Hd = xa_air_ident_str(al_car(Lastf)),
                    case (Hd =:= "=") of
                        true -> xa_air_err("air-parse: block cannot end with = instruction");
                        false -> case (is_list(Hd) andalso
                            (not al_truthy(xa_air_term_op_p(Hd))) andalso
                            (not al_null(xa_air_op_info(Hd)))) of
                            true -> xa_air_err(("air-parse: block missing terminator after " ++ Hd));
                            false -> Tr = xa_air_parse_term(Lastf),
                            case al_truthy(xa_air_err_p(Tr)) of
                                true -> Tr;
                                false -> xa_air_ok(al_cons(lists:reverse(Acc), al_cdr(Tr)))
                            end
                        end
                    end
            end;
            false -> Ir = xa_air_parse_inst(al_car(Xs)),
            case al_truthy(xa_air_err_p(Ir)) of
                true -> Ir;
                false -> xa_air_parse_blk_insts_loop(al_cdr(Xs), al_cons(al_cdr(Ir), Acc))
            end
        end
    end.

%% Parses a (block name (params...) [(attrs ...)] insts... term) form into an air-blk record.
xa_air_parse_block(Form, BlkId) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso
        al_truthy(xa_air_proper_list_p(Form)) andalso
        (xa_list_len(Form) >= 4))) of
        true -> xa_air_err("air-parse: malformed block form");
        false ->
            Hd = xa_air_ident_str(al_car(Form)),
            Bname = xa_air_ident_str(al_nth(1, Form)),
            Pforms = al_nth(2, Form),
            Rest = al_cdr(al_cdr(al_cdr(Form))),
            case (not (Hd =:= "block")) of
                true -> xa_air_err("air-parse: expected (block ...)");
                false -> case (Bname =:= nil orelse Bname =:= []) of
                    true -> xa_air_err("air-parse: block name must be non-empty symbol or string");
                    false -> case (not al_truthy(xa_air_proper_list_p(Pforms))) of
                        true -> xa_air_err("air-parse: block params must be a proper list");
                        false -> Pr = xa_air_parse_params_loop(Pforms, nil),
                        case al_truthy(xa_air_err_p(Pr)) of
                            true -> Pr;
                            false ->
                                HasAttrs = case (is_list(Rest) andalso Rest =/= []) of
                                    true ->
                                        case al_pairp(al_car(Rest)) of
                                            true ->
                                                case al_truthy(xa_air_proper_list_p(al_car(Rest))) of
                                                    true ->
                                                        (xa_air_ident_str(al_car(al_car(Rest))) =:= "attrs");
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end,
                                Ar = case al_truthy(HasAttrs) of
                                    true -> xa_air_parse_str_attrs_loop(al_cdr(al_car(Rest)), nil);
                                    false -> xa_air_ok(nil)
                                end,
                                Body = case al_truthy(HasAttrs) of
                                    true -> al_cdr(Rest);
                                    false -> Rest
                                end,
                                case al_truthy(xa_air_err_p(Ar)) of
                                    true -> Ar;
                                    false ->
                                        Br1 = xa_air_parse_blk_insts_loop(Body, nil),
                                        case al_truthy(xa_air_err_p(Br1)) of
                                            true -> Br1;
                                            false ->
                                                Ilist = al_car(al_cdr(Br1)),
                                                Term = al_cdr(al_cdr(Br1)),
                                                xa_air_ok(xa_air_mk_blk(BlkId, Bname, al_cdr(Pr), xa_air_list_to_vec(Ilist), Term, al_cdr(Ar)))
                                        end
                                end
                        end
                    end
                end
            end
    end.

%% Registers block parameter SSA bindings into the function value table, rejecting duplicate names.
xa_air_reg_params_valtbl(Params, BlkId, Valtbl, ValordRev, Vid) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> xa_air_ok([Valtbl, ValordRev, Vid]);
        false ->
            P = al_car(Params),
            Pname = al_nth(0, P),
            Pty = al_nth(1, P),
            Pfacts = al_nth(2, P),
            case al_truthy(xa_sb_has_p(Pname, Valtbl)) of
                true -> xa_air_err(("air-parse: duplicate SSA value " ++ Pname));
                false ->
                    xa_air_reg_params_valtbl(
                        al_cdr(Params),
                        BlkId,
                        xa_sb_put(Pname, [Vid, Pty, Pfacts, BlkId, -1, "param"], Valtbl),
                        al_cons(Pname, ValordRev),
                        al_wrap((Vid + 1))
                    )
            end
    end.

%% Registers an instruction's SSA destination bindings into the value table, rejecting duplicate names.
xa_air_reg_dsts_valtbl(Dsts, Op, Facts, BlkId, Idx, Valtbl, ValordRev, Vid) ->
    case (Dsts =:= nil orelse Dsts =:= []) of
        true -> xa_air_ok([Valtbl, ValordRev, Vid]);
        false ->
            D = al_car(Dsts),
            Dname = al_nth(0, D),
            Dty = al_nth(1, D),
            case al_truthy(xa_sb_has_p(Dname, Valtbl)) of
                true -> xa_air_err(("air-parse: duplicate SSA value " ++ Dname));
                false ->
                    xa_air_reg_dsts_valtbl(
                        al_cdr(Dsts),
                        Op,
                        Facts,
                        BlkId,
                        Idx,
                        xa_sb_put(Dname, [Vid, Dty, Facts, BlkId, Idx, Op], Valtbl),
                        al_cons(Dname, ValordRev),
                        al_wrap((Vid + 1))
                    )
            end
    end.

%% Walks all instructions in a block to populate the function's SSA value table and definition order.
xa_air_reg_insts_valtbl(Insts, I, N, BlkId, Valtbl, ValordRev, Vid) ->
    case (I >= N) of
        true -> xa_air_ok([Valtbl, ValordRev, Vid]);
        false ->
            Ins = al_at(Insts, I),
            Dsts = xa_air_inst_dsts(Ins),
            Op = xa_air_inst_op(Ins),
            Facts = xa_air_inst_facts(Ins),
            Str = xa_air_reg_dsts_valtbl(Dsts, Op, Facts, BlkId, I, Valtbl, ValordRev, Vid),
            case al_truthy(xa_air_err_p(Str)) of
                true -> Str;
                false ->
                    St = al_cdr(Str),
                    xa_air_reg_insts_valtbl(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        BlkId,
                        al_nth(0, St),
                        al_nth(1, St),
                        al_nth(2, St)
                    )
            end
    end.

%% Parses all blocks in a function while building its value table, definition order, and block-name index.
xa_air_parse_blocks_loop(Bforms, BlkId, BlkAcc, Valtbl, ValordRev, Vid, Blkidx) ->
    case (Bforms =:= nil orelse Bforms =:= []) of
        true -> xa_air_ok([lists:reverse(BlkAcc), Valtbl, lists:reverse(ValordRev), Blkidx]);
        false ->
            Br1 = xa_air_parse_block(al_car(Bforms), BlkId),
            case al_truthy(xa_air_err_p(Br1)) of
                true -> Br1;
                false ->
                    Blk = al_cdr(Br1),
                    Bname = xa_air_blk_name(Blk),
                    Nblkidx = case (not al_truthy(xa_sb_has_p(Bname, Blkidx))) of
                        true -> xa_sb_put(Bname, BlkId, Blkidx);
                        false -> Blkidx
                    end,
                    Stpr = xa_air_reg_params_valtbl(xa_air_blk_params(Blk), BlkId, Valtbl, ValordRev, Vid),
                    case al_truthy(xa_air_err_p(Stpr)) of
                        true -> Stpr;
                        false ->
                            Stp = al_cdr(Stpr),
                            Insts = xa_air_blk_insts(Blk),
                            Stir = xa_air_reg_insts_valtbl(
                                Insts,
                                0,
                                al_len(Insts),
                                BlkId,
                                al_nth(0, Stp),
                                al_nth(1, Stp),
                                al_nth(2, Stp)
                            ),
                            case al_truthy(xa_air_err_p(Stir)) of
                                true -> Stir;
                                false ->
                                    Sti = al_cdr(Stir),
                                    xa_air_parse_blocks_loop(
                                        al_cdr(Bforms),
                                        al_wrap((BlkId + 1)),
                                        al_cons(Blk, BlkAcc),
                                        al_nth(0, Sti),
                                        al_nth(1, Sti),
                                        al_nth(2, Sti),
                                        Nblkidx
                                    )
                            end
                    end
            end
    end.

%% Validates that an (entry ...) function attribute lists at least one valid exported alias.
xa_air_entry_attr_valid_p(Xs) ->
    case (is_list(Xs) andalso Xs =/= []) of true -> xa_air_entry_aliases_ok_p(Xs); false -> nil end.

%% Checks that every entry-point alias in an (entry ...) attribute is a non-empty string or non-t symbol.
xa_air_entry_aliases_ok_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false ->
            A = al_car(Xs),
            case ((is_list(A) andalso (al_len(A) > 0)) orelse
                (is_atom(A) andalso (not (A =:= true)) andalso (al_len(al_str(A)) > 0))) of
                true -> xa_air_entry_aliases_ok_p(al_cdr(Xs));
                false -> nil
            end
    end.

%% Parses a function's (attrs ...) clause, folding effects/caps bitmasks and preserving extra attributes.
xa_air_parse_fn_attrs_loop(Xs, Effs, Caps, Attrs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_air_ok([Effs, Caps, lists:reverse(Attrs)]);
        false ->
            X = al_car(Xs),
            case al_truthy(xa_air_reserved_fn_attr_p(X)) of
                true -> xa_air_err(
                    xa_cat3(
                        "air-parse: reserved (",
                        xa_air_ident_str(
                            case (is_list(X) andalso X =/= []) of
                                true -> al_car(X);
                                false -> X
                            end
                        ),
                        " ...) clause"
                    )
                );
                false -> case ((is_list(X) andalso X =/= []) andalso
                    al_truthy(xa_air_proper_list_p(X)) andalso
                    (xa_air_ident_str(al_car(X)) =:= "effects")) of
                    true -> Er = xa_air_parse_effs_loop(al_cdr(X), Effs),
                    case al_truthy(xa_air_err_p(Er)) of
                        true -> Er;
                        false -> xa_air_parse_fn_attrs_loop(al_cdr(Xs), al_cdr(Er), Caps, Attrs)
                    end;
                    false -> case ((is_list(X) andalso X =/= []) andalso
                        al_truthy(xa_air_proper_list_p(X)) andalso
                        (xa_air_ident_str(al_car(X)) =:= "caps")) of
                        true -> Cr = xa_air_parse_caps_loop(al_cdr(X), Caps),
                        case al_truthy(xa_air_err_p(Cr)) of
                            true -> Cr;
                            false -> xa_air_parse_fn_attrs_loop(al_cdr(Xs), Effs, al_cdr(Cr), Attrs)
                        end;
                        false -> case ((is_list(X) andalso X =/= []) andalso
                            al_truthy(xa_air_proper_list_p(X)) andalso
                            (xa_air_ident_str(al_car(X)) =:= "entry")) of
                            true -> case al_truthy(xa_air_entry_attr_valid_p(al_cdr(X))) of
                                true -> xa_air_parse_fn_attrs_loop(al_cdr(Xs), Effs, Caps, al_cons(al_cons(entry, al_cdr(X)), Attrs));
                                false -> xa_air_err("air-parse: (entry ...) requires non-empty string or symbol aliases")
                            end;
                            false -> case (is_atom(X) orelse is_list(X)) of
                                true -> S = xa_air_ident_str(X),
                                case is_list(S) of
                                    true -> xa_air_parse_fn_attrs_loop(al_cdr(Xs), Effs, Caps, al_cons(S, Attrs));
                                    false -> xa_air_err("air-parse: empty function attr")
                                end;
                                false -> case ((is_list(X) andalso X =/= []) andalso al_truthy(xa_air_proper_list_p(X))) of
                                    true -> xa_air_parse_fn_attrs_loop(al_cdr(Xs), Effs, Caps, al_cons(X, Attrs));
                                    false -> xa_air_err("air-parse: invalid function attr")
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Parses a (func name (params) [-> (rets)] [(attrs ...)] blocks...) form into an air-fn record.
xa_air_parse_func(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso
        al_truthy(xa_air_proper_list_p(Form)) andalso
        (xa_list_len(Form) >= 4))) of
        true -> xa_air_err("air-parse: malformed func form");
        false ->
            Hd = xa_air_ident_str(al_car(Form)),
            Fname = xa_air_ident_str(al_nth(1, Form)),
            Pforms = al_nth(2, Form),
            AfterP = al_cdr(al_cdr(al_cdr(Form))),
            case (not (Hd =:= "func")) of
                true -> xa_air_err("air-parse: expected (func ...)");
                false -> case (Fname =:= nil orelse Fname =:= []) of
                    true -> xa_air_err("air-parse: func name must be non-empty symbol or string");
                    false -> case (not al_truthy(xa_air_proper_list_p(Pforms))) of
                        true -> xa_air_err("air-parse: func params must be a proper list");
                        false -> Pr = xa_air_parse_params_loop(Pforms, nil),
                        case al_truthy(xa_air_err_p(Pr)) of
                            true -> Pr;
                            false ->
                                Dpr = xa_air_check_dup_params_loop(al_cdr(Pr), nil),
                                case al_truthy(xa_air_err_p(Dpr)) of
                                    true -> Dpr;
                                    false ->
                                        HasArrow = ((is_list(AfterP) andalso AfterP =/= []) andalso (xa_air_ident_str(al_car(AfterP)) =:= "->")),
                                        Rr = case al_truthy(HasArrow) of
                                            true ->
                                                case (al_pairp(al_cdr(AfterP)) andalso al_truthy(xa_air_proper_list_p(al_nth(1, AfterP)))) of
                                                    true -> xa_air_parse_rets_loop(al_nth(1, AfterP), nil);
                                                    false -> xa_air_err("air-parse: -> must be followed by proper return type list")
                                                end;
                                            false -> xa_air_ok(nil)
                                        end,
                                        Body0 = case al_truthy(HasArrow) of
                                            true -> al_cdr(al_cdr(AfterP));
                                            false -> AfterP
                                        end,
                                        case al_truthy(xa_air_err_p(Rr)) of
                                            true -> Rr;
                                            false ->
                                                HasAttrs = case (is_list(Body0) andalso Body0 =/= []) of
                                                    true ->
                                                        case al_pairp(al_car(Body0)) of
                                                            true ->
                                                                case al_truthy(xa_air_proper_list_p(al_car(Body0))) of
                                                                    true ->
                                                                        (xa_air_ident_str(al_car(al_car(Body0))) =:= "attrs");
                                                                    false -> nil
                                                                end;
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end,
                                                Ar = case al_truthy(HasAttrs) of
                                                    true -> xa_air_parse_fn_attrs_loop(al_cdr(al_car(Body0)), 0, 0, nil);
                                                    false -> xa_air_ok([0, 0, nil])
                                                end,
                                                Bforms = case al_truthy(HasAttrs) of
                                                    true -> al_cdr(Body0);
                                                    false -> Body0
                                                end,
                                                case al_truthy(xa_air_err_p(Ar)) of
                                                    true -> Ar;
                                                    false -> case (Bforms =:= nil orelse Bforms =:= []) of
                                                        true -> xa_air_err("air-parse: func requires at least one block");
                                                        false -> Br1 = xa_air_parse_blocks_loop(Bforms, 0, nil, nil, nil, 0, nil),
                                                        case al_truthy(xa_air_err_p(Br1)) of
                                                            true -> Br1;
                                                            false ->
                                                                Ai = al_cdr(Ar),
                                                                Bi = al_cdr(Br1),
                                                                xa_air_ok(
                                                                    xa_air_mk_fn(
                                                                        Fname,
                                                                        al_cdr(Pr),
                                                                        al_cdr(Rr),
                                                                        al_nth(0, Ai),
                                                                        al_nth(1, Ai),
                                                                        xa_air_list_to_vec(al_nth(0, Bi)),
                                                                        al_nth(1, Bi),
                                                                        al_nth(2, Bi),
                                                                        al_nth(3, Bi),
                                                                        al_nth(2, Ai)
                                                                    )
                                                                )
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

%% Tests whether a value is a non-float integer in the unsigned byte range 0..255.
xa_air_v_byte_int_p(X) ->
    (is_number(X) andalso (not is_float(X)) andalso (X >= 0) andalso (X =< 255)).

%% Validates that a proper list contains only unsigned byte integers (0..255) for static data payloads.
xa_air_v_byte_list_ok_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> case al_truthy(xa_air_v_byte_int_p(al_car(Xs))) of
                true -> xa_air_v_byte_list_ok_p(al_cdr(Xs));
                false -> nil
            end;
            false -> nil
        end
    end.

%% Tail-recursively verifies that every element of a vector is an unsigned byte (0..255).
xa_air_v_byte_vec_ok_loop(V, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(xa_air_v_byte_int_p(al_at(V, I))) of
            true -> xa_air_v_byte_vec_ok_loop(V, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% Tests whether a value is a vector of valid unsigned bytes (0..255).
xa_air_v_byte_vec_ok_p(V) ->
    case (is_tuple(V) andalso element(1, V) =:= al_vec) of
        true ->
            xa_air_v_byte_vec_ok_loop(V, 0, al_len(V));
        false -> nil
    end.

%% Validates static (data ...) payload shapes for bytes (string/byte-list/byte-vec) and raw (plus integers).
xa_air_v_data_payload_ok_p(Kind, Payload) ->
    case (Kind =:= "bytes") of
        true -> case is_list(Payload) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                case xa_air_v_byte_list_ok_p(Payload) of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        xa_air_v_byte_vec_ok_p(Payload)
                end
        end;
        false -> case (Kind =:= "raw") of
            true -> case (is_number(Payload) andalso (not is_float(Payload))) of
                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                _ ->
                    case is_list(Payload) of
                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                        _ ->
                            case xa_air_v_byte_list_ok_p(Payload) of
                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                _ ->
                                    xa_air_v_byte_vec_ok_p(Payload)
                            end
                    end
            end;
            false -> true
        end
    end.

%% Checks whether a static data kind is a known heap header kind, bytes, or raw.
xa_air_data_kind_valid_p(K) ->
    ((not al_null(xa_air_kind_info(K))) orelse (K =:= "bytes") orelse (K =:= "raw")).

%% Parses a module-level (data label kind payload) declaration after validating its kind and payload.
xa_air_parse_data(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso
        al_truthy(xa_air_proper_list_p(Form)) andalso
        (xa_list_len(Form) =:= 4))) of
        true -> xa_air_err("air-parse: (data LABEL KIND PAYLOAD) expects 3 arguments");
        false ->
            Lbl = xa_air_ident_str(al_nth(1, Form)),
            Kind = xa_air_ident_str(al_nth(2, Form)),
            Payload = al_nth(3, Form),
            case ((not is_list(Lbl)) orelse (not is_list(Kind))) of
                true -> xa_air_err("air-parse: data label and kind must be non-empty symbols or strings");
                false -> case (not al_truthy(xa_air_data_kind_valid_p(Kind))) of
                    true -> xa_air_err(("air-parse: invalid data kind " ++ Kind));
                    false -> case (not al_truthy(xa_air_v_data_payload_ok_p(Kind, Payload))) of
                        true -> xa_air_err(xa_cat4("air-parse: invalid ", Kind, " data payload on ", Lbl));
                        false -> xa_air_ok([Lbl, Kind, Payload])
                    end
                end
            end
    end.

%% Partitions top-level module body forms into (attrs ...), (data ...), and (func ...) lists.
xa_air_parse_mod_items(Items, DataAcc, FnAcc, AttrAcc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> xa_air_ok([lists:reverse(DataAcc), lists:reverse(FnAcc), lists:reverse(AttrAcc)]);
        false ->
            It = al_car(Items),
            case (not ((is_list(It) andalso It =/= []) andalso al_truthy(xa_air_proper_list_p(It)))) of
                true -> xa_air_err("air-parse: malformed module item");
                false ->
                    Hd = xa_air_ident_str(al_car(It)),
                    case (Hd =:= "attrs") of
                        true -> Ar = xa_air_parse_str_attrs_loop(al_cdr(It), nil),
                        case al_truthy(xa_air_err_p(Ar)) of
                            true -> Ar;
                            false -> xa_air_parse_mod_items(al_cdr(Items), DataAcc, FnAcc, xa_rev_prepend(al_cdr(Ar), AttrAcc))
                        end;
                        false -> case (Hd =:= "data") of
                            true -> Dr = xa_air_parse_data(It),
                            case al_truthy(xa_air_err_p(Dr)) of
                                true -> Dr;
                                false -> xa_air_parse_mod_items(al_cdr(Items), al_cons(al_cdr(Dr), DataAcc), FnAcc, AttrAcc)
                            end;
                            false -> case (Hd =:= "func") of
                                true -> Fr = xa_air_parse_func(It),
                                case al_truthy(xa_air_err_p(Fr)) of
                                    true -> Fr;
                                    false -> xa_air_parse_mod_items(al_cdr(Items), DataAcc, al_cons(al_cdr(Fr), FnAcc), AttrAcc)
                                end;
                                false -> xa_air_err(
                                    ("air-parse: unknown module item " ++ case is_list(Hd) of
                                        true -> Hd;
                                        false -> ""
                                    end)
                                )
                            end
                        end
                    end
            end
    end.

%% Parses an (air-module name ...) S-expression into a complete air-mod record.
xa_air_parse_mod(Form) ->
    case (not ((is_list(Form) andalso Form =/= []) andalso
        al_truthy(xa_air_proper_list_p(Form)) andalso
        (xa_list_len(Form) >= 2))) of
        true -> xa_air_err("air-parse: expected (air-module NAME ...)");
        false ->
            Hd = xa_air_ident_str(al_car(Form)),
            Mname = xa_air_ident_str(al_nth(1, Form)),
            case (not (Hd =:= "air-module")) of
                true -> xa_air_err("air-parse: expected air-module");
                false -> case (Mname =:= nil orelse Mname =:= []) of
                    true -> xa_air_err("air-parse: module name must be non-empty symbol or string");
                    false -> Ir = xa_air_parse_mod_items(al_cdr(al_cdr(Form)), nil, nil, nil),
                    case al_truthy(xa_air_err_p(Ir)) of
                        true -> Ir;
                        false ->
                            Info = al_cdr(Ir),
                            xa_air_ok(xa_air_mk_mod(Mname, al_nth(0, Info), al_nth(1, Info), al_nth(2, Info)))
                    end
                end
            end
    end.

%% Reads textual AIR source via xa-std-parse-lisp and parses its single top-level air-module.
xa_air_parse_str(Src) ->
    case (not is_list(Src)) of
        true -> xa_air_err("air-parse: expected string source");
        false ->
            Forms = xa_std_parse_lisp(Src),
            case (Forms =:= nil orelse Forms =:= []) of
                true -> xa_air_err("air-parse: empty input");
                false -> case (not al_truthy(xa_air_proper_list_p(Forms))) of
                    true -> xa_air_err("air-parse: malformed top-level forms");
                    false -> case al_pairp(al_cdr(Forms)) of
                        true -> xa_air_err("air-parse: expected single air-module form");
                        false -> xa_air_parse_mod(al_car(Forms))
                    end
                end
            end
    end.

%% Renders a normalized scalar or SIMD vector AIR type to its canonical S-expression string.
% -spec xa_air_fmt_type(any()) -> string().
xa_air_fmt_type(Ty) ->
    case is_list(Ty) of
        true -> xa_air_sym_repr(Ty);
        false -> case ((is_list(Ty) andalso Ty =/= []) andalso (al_car(Ty) =:= vec)) of
            true -> xa_cat5("(v ", xa_air_sym_repr(al_nth(1, Ty)), " ", al_str(al_nth(2, Ty)), ")");
            false -> "val"
        end
    end.

%% Renders an atomic or structured AIR refinement fact (kind, tag, range, len-of, len-is, len-class) to canonical text.
% -spec xa_air_fmt_fact(any()) -> string().
xa_air_fmt_fact(F) ->
    case is_list(F) of
        true -> xa_air_sym_repr(F);
        false -> case (is_list(F) andalso F =/= []) of
            true -> Hd = al_car(F),
            case (Hd =:= "kind") of
                true -> ("(kind " ++ (xa_air_sym_repr(al_nth(1, F)) ++ ")"));
                false -> case (Hd =:= "tag") of
                    true -> ("(tag " ++ (al_str(al_nth(1, F)) ++ ")"));
                    false -> case (Hd =:= "range") of
                        true -> xa_cat5("(range ", al_str(al_nth(1, F)), " ", al_str(al_nth(2, F)), ")");
                        false -> case (Hd =:= "len-of") of
                            true -> ("(len-of " ++ (xa_air_sym_repr(al_nth(1, F)) ++ ")"));
                            false -> case (Hd =:= "len-is") of
                                true -> ("(len-is " ++ (al_str(al_nth(1, F)) ++ ")"));
                                false -> case (Hd =:= "len-class") of
                                    true -> ("(len-class " ++ (xa_air_sym_repr(al_nth(1, F)) ++ ")"));
                                    false -> case ((Hd =:= "len-lin") orelse (Hd =:= "shape") orelse (Hd =:= "cert")) of
                                        true -> xa_air_wproof_fmt_fact(F);
                                        false -> xa_std_format_sexp(F)
                                    end
                                end
                            end
                        end
                    end
                end
            end;
            false -> xa_std_format_sexp(F)
        end
    end.

%% Tail-recursively formats a list of refinement facts into printable strings.
% -spec xa_air_fmt_facts_loop(list(), xa_air_str_list()) -> xa_air_str_list().
xa_air_fmt_facts_loop(Fs, Acc) ->
    xa_air_map_list_loop(fun xa_air_fmt_fact/1, Fs, Acc).

%% Formats a function or block parameter as (name type) or (name type (facts...)).
% -spec xa_air_fmt_param(list()) -> string().
xa_air_fmt_param(P) ->
    Nm = xa_air_sym_repr(al_nth(0, P)),
    Ty = xa_air_fmt_type(al_nth(1, P)),
    Fs = al_nth(2, P),
    case (Fs =:= nil orelse Fs =:= []) of
        true -> xa_cat5("(", Nm, " ", Ty, ")");
        false -> xa_cat5("(", Nm, " ", Ty, xa_cat3(" (", xa_air_join_sp(xa_air_fmt_facts_loop(Fs, nil)), "))"))
    end.

%% Formats a parameter list as a parenthesized, space-separated sequence.
% -spec xa_air_fmt_params_loop(list(), xa_air_str_list()) -> string().
xa_air_fmt_params_loop(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> xa_cat3("(", xa_air_join_sp(lists:reverse(Acc)), ")");
        false -> xa_air_fmt_params_loop(al_cdr(Ps), al_cons(xa_air_fmt_param(al_car(Ps)), Acc))
    end.

%% Formats a function's return type list as a parenthesized, space-separated sequence.
% -spec xa_air_fmt_rets_loop(list(), xa_air_str_list()) -> string().
xa_air_fmt_rets_loop(Rs, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> xa_cat3("(", xa_air_join_sp(lists:reverse(Acc)), ")");
        false -> xa_air_fmt_rets_loop(al_cdr(Rs), al_cons(xa_air_fmt_type(al_car(Rs)), Acc))
    end.

%% Renders a float immediate as (f literal) for hex/numeric literals or (f "str") for special values.
% -spec xa_air_fmt_imm_f(string()) -> string().
xa_air_fmt_imm_f(S) ->
    case (al_truthy(xa_air_hex_imm_p(S)) orelse al_truthy(xa_std_fl_lit_p(S))) of
        true -> xa_cat3("(f ", S, ")");
        false -> xa_cat3("(f ", xa_std_escape_str(S), ")")
    end.

%% Renders a non-block-ref AIR operand (SSA var or tagged immediate) into canonical syntax.
% -spec xa_air_fmt_simple_operand(any()) -> string().
xa_air_fmt_simple_operand(Opnd) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> xa_std_format_sexp(Opnd);
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= var) of
                true -> xa_air_sym_repr(al_nth(1, Opnd));
                false -> case (Tag =:= 'imm-i') of
                    true -> xa_cat3("(i ", al_str(al_nth(1, Opnd)), ")");
                    false -> case (Tag =:= 'imm-f') of
                        true -> xa_air_fmt_imm_f(al_nth(1, Opnd));
                        false -> case (Tag =:= 'imm-nil') of
                            true -> "nil";
                            false -> case (Tag =:= 'imm-t') of
                                true -> "t";
                                false -> case (Tag =:= 'imm-sym') of
                                    true -> xa_cat3("(sym ", xa_air_sym_repr(al_nth(1, Opnd)), ")");
                                    false -> case (Tag =:= 'imm-str') of
                                        true -> xa_cat3("(str ", xa_std_escape_str(al_nth(1, Opnd)), ")");
                                        false -> case (Tag =:= 'imm-data') of
                                            true -> xa_cat3("(data ", xa_air_sym_repr(al_nth(1, Opnd)), ")");
                                            false -> case (Tag =:= 'imm-type') of
                                                true -> xa_cat3("(type ", xa_air_fmt_type(al_nth(1, Opnd)), ")");
                                                false -> case (Tag =:= 'imm-kind') of
                                                    true -> xa_cat3("(kind ", xa_air_sym_repr(al_nth(1, Opnd)), ")");
                                                    false -> case (Tag =:= 'imm-fact') of
                                                        true -> xa_cat3("(fact ", xa_air_fmt_fact(al_nth(1, Opnd)), ")");
                                                        false -> case (Tag =:= 'blk-ref') of
                                                            true -> error("air-print: nested blk-ref not allowed in block-ref args");
                                                            false -> xa_std_format_sexp(Opnd)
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

%% Tail-recursively formats a list of simple operands into canonical text fragments.
% -spec xa_air_fmt_simple_op_list_loop(list(), xa_air_str_list()) -> xa_air_str_list().
xa_air_fmt_simple_op_list_loop(Xs, Acc) ->
    xa_air_map_list_loop(fun xa_air_fmt_simple_operand/1, Xs, Acc).

%% Renders a block reference as a parenthesized (label args...) form (used in switch and h.case arms).
% -spec xa_air_fmt_blk_ref_list(list()) -> string().
xa_air_fmt_blk_ref_list(Br1) ->
    Bn = xa_air_sym_repr(al_nth(1, Br1)),
    Args = al_nth(2, Br1),
    case (Args =:= nil orelse Args =:= []) of
        true -> xa_cat3("(", Bn, ")");
        false -> xa_cat4("(", Bn, " ", (xa_air_join_sp(xa_air_fmt_simple_op_list_loop(Args, nil)) ++ ")"))
    end.

%% Renders a br target as bare label when nullary or (label args...) when passing block arguments.
% -spec xa_air_fmt_blk_ref_br(list()) -> string().
xa_air_fmt_blk_ref_br(Br1) ->
    Bn = xa_air_sym_repr(al_nth(1, Br1)),
    Args = al_nth(2, Br1),
    case (Args =:= nil orelse Args =:= []) of
        true -> Bn;
        false -> xa_cat4("(", Bn, " ", (xa_air_join_sp(xa_air_fmt_simple_op_list_loop(Args, nil)) ++ ")"))
    end.

%% Renders a switch arm key as a decimal integer or canonical AIR symbol.
% -spec xa_air_fmt_sw_key(any()) -> string().
xa_air_fmt_sw_key(K) ->
    case is_number(K) of
        true -> al_str(K);
        false -> xa_air_sym_repr(K)
    end.

%% Renders a (sw-arm key blk-ref) entry as (key (label args...)).
% -spec xa_air_fmt_sw_arm(list()) -> string().
xa_air_fmt_sw_arm(Arm) ->
    K = xa_air_fmt_sw_key(al_nth(1, Arm)),
    Br1 = xa_air_fmt_blk_ref_list(al_nth(2, Arm)),
    xa_cat5("(", K, " ", Br1, ")").

%% Renders any instruction operand, including (blk label args...) references and sw-arm entries.
% -spec xa_air_fmt_operand(any()) -> string().
xa_air_fmt_operand(Opnd) ->
    case (not (is_list(Opnd) andalso Opnd =/= [])) of
        true -> xa_std_format_sexp(Opnd);
        false ->
            Tag = al_car(Opnd),
            case (Tag =:= 'blk-ref') of
                true -> Bn = xa_air_sym_repr(al_nth(1, Opnd)),
                Args = al_nth(2, Opnd),
                case (Args =:= nil orelse Args =:= []) of
                    true -> xa_cat3("(blk ", Bn, ")");
                    false -> xa_cat3("(blk ", Bn, (" " ++ (xa_air_join_sp(xa_air_fmt_simple_op_list_loop(Args, nil)) ++ ")")))
                end;
                false -> case (Tag =:= 'sw-arm') of
                    true -> xa_air_fmt_sw_arm(Opnd);
                    false -> xa_air_fmt_simple_operand(Opnd)
                end
            end
    end.

%% Tail-recursively formats a list of general AIR operands into canonical strings.
% -spec xa_air_fmt_op_list_loop(list(), xa_air_str_list()) -> xa_air_str_list().
xa_air_fmt_op_list_loop(Xs, Acc) ->
    xa_air_map_list_loop(fun xa_air_fmt_operand/1, Xs, Acc).

%% Renders an attribute entry as its dedicated clause (ord/reuse/cap/eff) or generic (attr k v).
xa_air_fmt_attr(Kv) ->
    case (not ((is_list(Kv) andalso Kv =/= []) andalso al_pairp(al_cdr(Kv)))) of
        true -> xa_cat3("(attr unknown ", xa_std_format_sexp(Kv), ")");
        false ->
            K = al_nth(0, Kv),
            V = al_nth(1, Kv),
            case (K =:= "ord") of
                true -> xa_cat3(
                    "(ord ",
                    case is_list(V) of
                        true -> xa_air_sym_repr(V);
                        false -> xa_std_format_sexp(V)
                    end,
                    ")"
                );
                false -> case (K =:= "reuse") of
                    true -> case (V =:= nil orelse V =:= []) of
                        true -> "(reuse nil)";
                        false -> "(reuse t)"
                    end;
                    false -> case (K =:= "wproof") of
                        true -> xa_air_wproof_fmt_clause(V);
                        false -> case (K =:= "cap") of
                            true -> xa_cat3(
                                "(cap ",
                                case is_list(V) of
                                    true -> xa_air_sym_repr(V);
                                    false -> xa_std_format_sexp(V)
                                end,
                                ")"
                            );
                            false -> case (K =:= "eff") of
                                true -> case is_number(V) of
                                    true ->
                                        Names = xa_air_eff_names(V),
                                        case (Names =:= nil orelse Names =:= []) of
                                            true -> "(eff 0)";
                                            false -> xa_cat3("(eff ", xa_air_join_sp(Names), ")")
                                        end;
                                    false ->
                                        xa_cat3(
                                            "(eff ",
                                            case is_list(V) of
                                                true -> xa_air_sym_repr(V);
                                                false -> xa_std_format_sexp(V)
                                            end,
                                            ")"
                                        )
                                end;
                                false -> xa_cat5(
                                    "(attr ",
                                    case is_list(K) of
                                        true -> xa_air_sym_repr(K);
                                        false -> xa_std_format_sexp(K)
                                    end,
                                    " ",
                                    xa_std_format_sexp(V),
                                    ")"
                                )
                            end
                        end
                    end
                end
            end
    end.

%% Tail-recursively formats an instruction or terminator attribute list into trailing clause strings.
xa_air_fmt_attrs_clauses(Attrs, Acc) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_fmt_attrs_clauses(al_cdr(Attrs), al_cons(xa_air_fmt_attr(al_car(Attrs)), Acc))
    end.

%% Extracts the integer source position from a plain fixnum or an inlined `#(inl pos chain)` tag.
xa_air_fmt_src_pos(Src) ->
    case is_number(Src) of
        true -> Src;
        false -> case ((is_tuple(Src) andalso element(1, Src) =:= al_vec) andalso
            (al_len(Src) >= 2) andalso
            (al_at(Src, 0) =:= inl)) of
            true -> al_at(Src, 1);
            false -> nil
        end
    end.

%% Assembles trailing (facts ...), (src ...), and attribute clauses for canonical printing.
xa_air_fmt_tail_clauses(Facts, Src, Attrs) ->
    C1 = case (Facts =:= nil orelse Facts =:= []) of
        true -> nil;
        false -> [xa_cat3("(facts ", xa_air_join_sp(xa_air_fmt_facts_loop(Facts, nil)), ")")]
    end,
    Spos = xa_air_fmt_src_pos(Src),
    C2 = case (Spos =:= nil orelse Spos =:= []) of
        true -> C1;
        false -> xa_append_fast(C1, [xa_cat3("(src ", al_str(Spos), ")")])
    end,
    C3 = case (Attrs =:= nil orelse Attrs =:= []) of
        true -> C2;
        false -> xa_append_fast(C2, xa_air_fmt_attrs_clauses(Attrs, nil))
    end,
    C3.

%% Formats a single SSA destination binding as (name type).
xa_air_fmt_dst(D) ->
    xa_cat5("(", xa_air_sym_repr(al_nth(0, D)), " ", xa_air_fmt_type(al_nth(1, D)), ")").

%% Formats a multi-value SSA destination list as ((v1 t1) (v2 t2) ...).
xa_air_fmt_dsts_loop(Ds, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> xa_cat3("(", xa_air_join_sp(lists:reverse(Acc)), ")");
        false -> xa_air_fmt_dsts_loop(al_cdr(Ds), al_cons(xa_air_fmt_dst(al_car(Ds)), Acc))
    end.

%% Formats an instruction's destination list, omitting outer parens for single-result bindings.
xa_air_fmt_dsts(Ds) ->
    case al_null(al_cdr(Ds)) of
        true -> xa_air_fmt_dst(al_car(Ds));
        false -> xa_air_fmt_dsts_loop(Ds, nil)
    end.

%% Separates h.case arguments into formatted arms, the optional default block ref, and trailing operands.
xa_air_split_hcase_args(Xs, ArmsAcc, DefBlk, ExtraAcc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [lists:reverse(ArmsAcc), DefBlk, lists:reverse(ExtraAcc)];
        false ->
            X = al_car(Xs),
            case ((is_list(X) andalso X =/= []) andalso
                (al_car(X) =:= 'sw-arm') andalso
                (DefBlk =:= nil orelse DefBlk =:= []) andalso
                (ExtraAcc =:= nil orelse ExtraAcc =:= [])) of
                true -> xa_air_split_hcase_args(al_cdr(Xs), al_cons(xa_air_fmt_sw_arm(X), ArmsAcc), DefBlk, ExtraAcc);
                false -> case ((is_list(X) andalso X =/= []) andalso
                    (al_car(X) =:= 'blk-ref') andalso
                    (DefBlk =:= nil orelse DefBlk =:= []) andalso
                    (ExtraAcc =:= nil orelse ExtraAcc =:= [])) of
                    true -> xa_air_split_hcase_args(al_cdr(Xs), ArmsAcc, X, ExtraAcc);
                    false -> xa_air_split_hcase_args(al_cdr(Xs), ArmsAcc, DefBlk, al_cons(xa_air_fmt_operand(X), ExtraAcc))
                end
            end
    end.

%% Formats h.case into its canonical grouped-arms and (default ...) token sequence.
xa_air_fmt_hcase_parts(Args) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> ["h.case"];
        false ->
            Vstr = xa_air_fmt_operand(al_car(Args)),
            Hc = xa_air_split_hcase_args(al_cdr(Args), nil, nil, nil),
            Arms = al_nth(0, Hc),
            DefBlk = al_nth(1, Hc),
            Extras = al_nth(2, Hc),
            ArmsStr = xa_cat3("(", xa_air_join_sp(Arms), ")"),
            P1 = ["h.case", Vstr, ArmsStr],
            P2 = case (DefBlk =:= nil orelse DefBlk =:= []) of
                true -> P1;
                false -> xa_append_fast(P1, [xa_cat3("(default ", xa_air_fmt_blk_ref_list(DefBlk), ")")])
            end,
            xa_append_fast(P2, Extras)
    end.

%% Renders the (op args...) RHS expression of an assignment instruction, special-casing h.case.
xa_air_fmt_call_str(Op, Args) ->
    case (Op =:= "h.case") of
        true -> xa_cat3("(", xa_air_join_sp(xa_air_fmt_hcase_parts(Args)), ")");
        false ->
            Sop = xa_air_sym_repr(Op),
            case (Args =:= nil orelse Args =:= []) of
                true -> xa_cat3("(", Sop, ")");
                false -> xa_cat5("(", Sop, " ", xa_air_join_sp(xa_air_fmt_op_list_loop(Args, nil)), ")")
            end
    end.

%% Renders a single AIR instruction line (assignment or void form) with 6-space indentation and clauses.
xa_air_fmt_inst(Ins) ->
    Dsts = xa_air_inst_dsts(Ins),
    Op = xa_air_inst_op(Ins),
    Args = xa_air_inst_args(Ins),
    Facts = xa_air_inst_facts(Ins),
    Src = xa_air_inst_src(Ins),
    Attrs = xa_air_inst_attrs(Ins),
    Clauses = xa_air_fmt_tail_clauses(Facts, Src, Attrs),
    case (Dsts =:= nil orelse Dsts =:= []) of
        true ->
            BaseParts = case (Op =:= "h.case") of
                true -> xa_air_fmt_hcase_parts(Args);
                false -> al_cons(xa_air_sym_repr(Op), xa_air_fmt_op_list_loop(Args, nil))
            end,
            Parts = xa_append_fast(BaseParts, Clauses),
            xa_cat3("      (", xa_air_join_sp(Parts), ")");
        false ->
            Dstr = xa_air_fmt_dsts(Dsts),
            Cstr = xa_air_fmt_call_str(Op, Args),
            case (Clauses =:= nil orelse Clauses =:= []) of
                true -> xa_cat5("      (= ", Dstr, " ", Cstr, ")");
                false -> xa_cat5("      (= ", Dstr, (" " ++ Cstr), (" " ++ xa_air_join_sp(Clauses)), ")")
            end
    end.

%% Splits a switch terminator's argument tail into formatted arms and the final default block ref.
xa_air_fmt_switch_arms(Xs, ArmsAcc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [lists:reverse(ArmsAcc)];
        false -> case al_null(al_cdr(Xs)) of
            true -> al_cons(lists:reverse(ArmsAcc), al_car(Xs));
            false -> xa_air_fmt_switch_arms(al_cdr(Xs), al_cons(xa_air_fmt_sw_arm(al_car(Xs)), ArmsAcc))
        end
    end.

%% Renders a block's terminator line with canonical syntax for jump, br, switch, and general terminators.
xa_air_fmt_term(Tm) ->
    Op = xa_air_term_op(Tm),
    Args = xa_air_term_args(Tm),
    Src = xa_air_term_src(Tm),
    Attrs = xa_air_term_attrs(Tm),
    Clauses = xa_air_fmt_tail_clauses(nil, Src, Attrs),
    Core = case ((Op =:= "jump") andalso
        (is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_car(Args)) andalso
        (al_car(al_car(Args)) =:= 'blk-ref')) of
        true -> Br1 = al_car(Args),
        Bn = xa_air_sym_repr(al_nth(1, Br1)),
        Bargs = al_nth(2, Br1),
        ["jump" | al_cons(Bn, xa_air_fmt_simple_op_list_loop(Bargs, nil))];
        false -> case ((Op =:= "br") andalso (xa_list_len(Args) =:= 3)) of
            true -> [
                "br",
                xa_air_fmt_operand(al_nth(0, Args)),
                xa_air_fmt_blk_ref_br(al_nth(1, Args)),
                xa_air_fmt_blk_ref_br(al_nth(2, Args))
            ];
            false -> case ((Op =:= "switch") andalso (xa_list_len(Args) >= 2)) of
                true -> Vstr = xa_air_fmt_operand(al_car(Args)),
                Sa = xa_air_fmt_switch_arms(al_cdr(Args), nil),
                ArmsStr = xa_cat3("(", xa_air_join_sp(al_car(Sa)), ")"),
                DefStr = xa_cat3("(default ", xa_air_fmt_blk_ref_list(al_cdr(Sa)), ")"),
                ["switch", Vstr, ArmsStr, DefStr];
                false -> al_cons(xa_air_sym_repr(Op), xa_air_fmt_op_list_loop(Args, nil))
            end
        end
    end,
    xa_cat3("      (", xa_air_join_sp(xa_append_fast(Core, Clauses)), ")").

%% Tail-recursively formats a list of attribute symbol names using canonical escaping.
xa_air_fmt_sym_list(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_fmt_sym_list(al_cdr(Xs), al_cons(xa_air_sym_repr(al_car(Xs)), Acc))
    end.

%% Appends all formatted instructions of a basic block onto a reversed string accumulator.
xa_air_fmt_blk_insts(Insts, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_air_fmt_blk_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                ["\n" | al_cons(xa_air_fmt_inst(al_at(Insts, I)), Acc)]
            )
    end.

%% Appends a formatted (block ...) form (header, attrs, instructions, terminator) onto a reversed accumulator.
xa_air_fmt_block(Blk, Acc) ->
    Bname = xa_air_sym_repr(xa_air_blk_name(Blk)),
    Pstr = xa_air_fmt_params_loop(xa_air_blk_params(Blk), nil),
    Attrs = xa_air_blk_attrs(Blk),
    Insts = xa_air_blk_insts(Blk),
    Term = xa_air_blk_term(Blk),
    Acc1 = ["\n" | al_cons(xa_cat4("    (block ", Bname, " ", Pstr), Acc)],
    Acc2 = case (Attrs =:= nil orelse Attrs =:= []) of
        true -> Acc1;
        false -> ["\n" | al_cons(xa_cat3("      (attrs ", xa_air_join_sp(xa_air_fmt_sym_list(Attrs, nil)), ")"), Acc1)]
    end,
    Acc3 = xa_air_fmt_blk_insts(Insts, 0, al_len(Insts), Acc2),
    Acc4 = [")" | al_cons(xa_air_fmt_term(Term), Acc3)],
    Acc4.

%% Appends all formatted basic blocks of a function onto a reversed string accumulator.
xa_air_fmt_fn_blocks(Blocks, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_air_fmt_fn_blocks(
                Blocks,
                al_wrap((I + 1)),
                N,
                xa_air_fmt_block(al_at(Blocks, I), al_cons("\n", Acc))
            )
    end.

%% Formats non-effects/non-caps function attributes for inclusion in a function's (attrs ...) clause.
xa_air_fmt_fn_extra_attrs(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Xs),
            case (X =:= "mod-local") of
                true -> xa_air_fmt_fn_extra_attrs(al_cdr(Xs), Acc);
                false ->
                    xa_air_fmt_fn_extra_attrs(
                        al_cdr(Xs),
                        al_cons(case is_list(X) of
                            true -> xa_air_sym_repr(X);
                            false -> case ((is_list(X) andalso X =/= []) andalso (al_car(X) =:= "wproof-body")) of
                                true -> xa_air_wproof_fmt_body(X);
                                false -> xa_std_format_sexp(X)
                            end
                        end, Acc)
                    )
            end
    end.

%% Collects formatted (effects ...), (caps ...), and extra attribute entries for a function header.
xa_air_fmt_fn_attrs(Fn) ->
    Effs = xa_air_fn_effects(Fn),
    Caps = xa_air_fn_caps(Fn),
    Extra = xa_air_fn_attrs(Fn),
    P1 = case (Effs =:= 0) of
        true -> nil;
        false -> [xa_cat3("(effects ", xa_air_join_sp(xa_air_eff_names(Effs)), ")")]
    end,
    P2 = case (Caps =:= 0) of
        true -> P1;
        false -> xa_append_fast(P1, [xa_cat3("(caps ", xa_air_join_sp(xa_air_cap_names(Caps)), ")")])
    end,
    P3 = case (Extra =:= nil orelse Extra =:= []) of
        true -> P2;
        false -> xa_append_fast(P2, xa_air_fmt_fn_extra_attrs(Extra, nil))
    end,
    P3.

%% Appends a complete formatted (func ...) definition onto a reversed string accumulator.
xa_air_fmt_fn_into(Fn, Acc) ->
    Fname = xa_air_sym_repr(xa_air_fn_name(Fn)),
    Pstr = xa_air_fmt_params_loop(xa_air_fn_params(Fn), nil),
    Rstr = xa_air_fmt_rets_loop(xa_air_fn_rets(Fn), nil),
    Fattrs = xa_air_fmt_fn_attrs(Fn),
    Blocks = xa_air_fn_blocks(Fn),
    Hdr = xa_cat5("  (func ", Fname, " ", Pstr, (" -> " ++ Rstr)),
    Acc1 = al_cons(Hdr, Acc),
    _Th1 = case (Fattrs =:= nil orelse Fattrs =:= []) of
        true -> Acc1;
        false -> [xa_cat3("    (attrs ", xa_air_join_sp(Fattrs), ")") | al_cons("\n", Acc1)]
    end,
    _Th2 = xa_air_fmt_fn_blocks(Blocks, 0, al_len(Blocks), _Th1),
    al_cons(")", _Th2).

%% Renders a single air-fn record to a canonical S-expression string.
xa_air_print_fn(Fn) ->
    xa_join_rev(xa_air_fmt_fn_into(Fn, nil)).

%% Appends all formatted (data ...) declarations of a module onto a reversed string accumulator.
xa_air_fmt_mod_data(Ds, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> Acc;
        false ->
            D = al_car(Ds),
            Line = xa_cat5(
                "  (data ",
                xa_air_sym_repr(al_nth(0, D)),
                " ",
                xa_air_sym_repr(al_nth(1, D)),
                (" " ++ (xa_std_format_sexp(al_nth(2, D)) ++ ")"))
            ),
            xa_air_fmt_mod_data(al_cdr(Ds), [Line | al_cons("\n", Acc)])
    end.

%% Appends all formatted (func ...) definitions of a module onto a reversed string accumulator.
xa_air_fmt_mod_funcs(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> Acc;
        false -> xa_air_fmt_mod_funcs(al_cdr(Fns), xa_air_fmt_fn_into(al_car(Fns), al_cons("\n", Acc)))
    end.

%% Renders a complete air-mod record to a canonical round-trippable S-expression string.
xa_air_print_mod(Mod) ->
    Mname = xa_air_sym_repr(xa_air_mod_name(Mod)),
    Attrs = xa_air_mod_attrs(Mod),
    Data = xa_air_mod_data(Mod),
    Funcs = xa_air_mod_funcs(Mod),
    Acc0 = [("(air-module " ++ Mname)],
    _Th1 = case (Attrs =:= nil orelse Attrs =:= []) of
        true -> Acc0;
        false -> [xa_cat3("  (attrs ", xa_air_join_sp(xa_air_fmt_sym_list(Attrs, nil)), ")") | al_cons("\n", Acc0)]
    end,
    _Th2 = xa_air_fmt_mod_data(Data, _Th1),
    _Th3 = xa_air_fmt_mod_funcs(Funcs, _Th2),
    _Th4 = al_cons(")", _Th3),
    xa_join_rev(_Th4).

%% Claim-fact errors of function `fn` (consed onto `acc`): C-F1 `len-lin` / `shape` only on entry and `body_0` loop
%% parameters with peers among the same parameters and never on an instruction; C-F2 no `cert` wrapper anywhere and
%% no claim in AIR-L (a function with no AIR-H operation beyond `h.const` / `h.refine`); C-F3 a `shape` names a
%% `__struct_` symbol; C-N1 no `nt:` string in an attribute, a fact or an `h.const` type.
xa_air_wproof_fact_errs(Fn, Fname, Acc) ->
    Blocks = xa_air_fn_blocks(Fn),
    LP = (not al_truthy(xa_air_wproof_h_ops_p(Blocks, 0))),
    E0 = xa_air_wproof_ps_errs(xa_air_fn_params(Fn), xa_air_fn_params(Fn), true, LP, Fname, Acc),
    E1 = case al_truthy(xa_air_wproof_nt_p(xa_air_fn_attrs(Fn), 4096)) of
        true -> al_cons(("[AIR verify] " ++ (Fname ++ ": nt: string survives (C-N1)")), E0);
        false -> E0
    end,
    xa_air_wproof_blk_errs(Blocks, 0, LP, Fname, E1).

%% True when a block of `blocks` from `b` holds an AIR-H operation other than `h.const` / `h.refine`.
xa_air_wproof_h_ops_p(Blocks, B) ->
    case (B >= al_len(Blocks)) of
        true -> nil;
        false -> case al_truthy(xa_air_wproof_h_insts_p(xa_air_blk_insts(al_at(Blocks, B)), 0)) of
            true -> true;
            false -> xa_air_wproof_h_ops_p(Blocks, al_wrap((B + 1)))
        end
    end.

%% Scan of instructions `i..` for xa-air-wproof-h-ops-p.
xa_air_wproof_h_insts_p(Insts, I) ->
    case (I >= al_len(Insts)) of
        true -> nil;
        false -> case al_truthy(begin
            O = al_str(xa_air_inst_op(al_at(Insts, I))),
            case al_truthy(string_eq_at(O, 0, "h.")) of
                true ->
                    ((not (O =:= "h.const")) andalso (not (O =:= "h.refine")));
                false -> nil
            end
        end) of
            true -> true;
            false -> xa_air_wproof_h_insts_p(Insts, al_wrap((I + 1)))
        end
    end.

%% Errors of blocks `b..`: their parameters (claims allowed only on block 0 and `body_0` of AIR-H) and instructions.
xa_air_wproof_blk_errs(Blocks, B, LP, Fname, Acc) ->
    case (B >= al_len(Blocks)) of
        true -> Acc;
        false ->
            Blk = al_at(Blocks, B),
            Ps = xa_air_blk_params(Blk),
            E1 = xa_air_wproof_ps_errs(
                Ps,
                Ps,
                ((B =:= 0) orelse (xa_air_blk_name(Blk) =:= "body_0")),
                LP,
                Fname,
                Acc
            ),
            xa_air_wproof_blk_errs(
                Blocks,
                al_wrap((B + 1)),
                LP,
                Fname,
                xa_air_wproof_inst_errs(xa_air_blk_insts(Blk), 0, Fname, E1)
            )
    end.

%% Errors of parameters `ps` (peer scope `all`, claims placed legally when `ok-place` and not AIR-L `l-p`).
xa_air_wproof_ps_errs(Ps, All, OkPlace, LP, Fname, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false ->
            xa_air_wproof_ps_errs(
                al_cdr(Ps),
                All,
                OkPlace,
                LP,
                Fname,
                xa_air_wproof_fs_errs(xa_air_v_param_facts(al_car(Ps)), All, OkPlace, LP, Fname, Acc)
            )
    end.

%% Errors of the fact list `fs` of one parameter.
xa_air_wproof_fs_errs(Fs, All, OkPlace, LP, Fname, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> Acc;
        false ->
            F = al_car(Fs),
            H = case (is_list(F) andalso F =/= []) of
                true -> al_str(al_car(F));
                false -> ""
            end,
            E = case al_truthy(xa_air_wproof_nt_p(F, 256)) of
                true -> "nt: string survives (C-N1)";
                false -> case (H =:= "cert") of
                    true -> "internal (cert ...) fact (C-F2)";
                    false -> case (not ((H =:= "len-lin") orelse (H =:= "shape"))) of
                        true -> nil;
                        false -> case al_truthy(LP) of
                            true -> "len-lin / shape claim survives into AIR-L (C-F2)";
                            false -> case (not al_truthy(OkPlace)) of
                                true -> "len-lin / shape claim off an entry or body_0 parameter (C-F1)";
                                false -> case ((H =:= "shape") andalso (not al_truthy(string_eq_at(al_str(al_nth(1, F)), 0, "__struct_")))) of
                                    true -> "shape names no struct symbol (C-F3)";
                                    false -> case ((H =:= "len-lin") andalso (not al_truthy(xa_air_wproof_peers_in_p(al_cdr(al_cdr(F)), All)))) of
                                        true -> "len-lin peer is no parameter of the same list (C-F1)";
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end
            end,
            xa_air_wproof_fs_errs(
                al_cdr(Fs),
                All,
                OkPlace,
                LP,
                Fname,
                case (E =:= nil orelse E =:= []) of
                    true -> Acc;
                    false -> al_cons(("[AIR verify] " ++ (Fname ++ (": " ++ E))), Acc)
                end
            )
    end.

%% True when every `(C P)` term of `ts` names a parameter of `ps`.
xa_air_wproof_peers_in_p(Ts, Ps) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> true;
        false -> case (al_pairp(al_car(Ts)) andalso
            al_truthy(xa_air_wproof_param_named_p(Ps, al_str(al_nth(1, al_car(Ts)))))) of
            true -> xa_air_wproof_peers_in_p(al_cdr(Ts), Ps);
            false -> nil
        end
    end.

%% True when a parameter of `ps` is named `n`.
xa_air_wproof_param_named_p(Ps, N) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false -> case (xa_air_v_param_name(al_car(Ps)) =:= N) of
            true -> true;
            false -> xa_air_wproof_param_named_p(al_cdr(Ps), N)
        end
    end.

%% Errors of instructions `i..`: a claim or `cert` in instruction facts (C-F1 / C-F2) and `nt:` strings (C-N1).
xa_air_wproof_inst_errs(Insts, I, Fname, Acc) ->
    case (I >= al_len(Insts)) of
        true -> Acc;
        false ->
            X = al_at(Insts, I),
            E = case al_truthy(xa_air_wproof_facts_claim_p(xa_air_inst_facts(X))) of
                true -> "claim or (cert ...) fact on an instruction (C-F1/C-F2)";
                false -> case (al_truthy(xa_air_wproof_nt_p(xa_air_inst_facts(X), 256)) orelse
                    al_truthy(xa_air_wproof_nt_p(xa_air_inst_attrs(X), 256)) orelse
                    ((al_str(xa_air_inst_op(X)) =:= "h.const") andalso
                        (xa_air_v_op_tag(al_car(xa_air_inst_args(X))) =:= 'imm-type') andalso
                        al_truthy(xa_air_wproof_nt_p(xa_air_inst_args(X), 64)))) of
                    true -> "nt: string survives (C-N1)";
                    false -> nil
                end
            end,
            xa_air_wproof_inst_errs(
                Insts,
                al_wrap((I + 1)),
                Fname,
                case (E =:= nil orelse E =:= []) of
                    true -> Acc;
                    false -> al_cons(("[AIR verify] " ++ (Fname ++ (": " ++ E))), Acc)
                end
            )
    end.

%% True when the tree `x` (at most `k` nodes visited) holds a string or symbol starting with `nt:`.
xa_air_wproof_nt_p(X, K) ->
    xa_air_wproof_nt_loop([X], K).

%% Worklist loop of xa-air-wproof-nt-p.
xa_air_wproof_nt_loop(Stk, K) ->
    case ((Stk =:= nil orelse Stk =:= []) orelse (K =< 0)) of
        true -> nil;
        false -> case al_pairp(al_car(Stk)) of
            true -> xa_air_wproof_nt_loop(
                [al_car(al_car(Stk)) | al_cons(al_cdr(al_car(Stk)), al_cdr(Stk))],
                al_wrap((K - 1))
            );
            false -> case ((is_list(al_car(Stk)) orelse (is_atom(al_car(Stk)) andalso (not al_null(al_car(Stk))))) andalso
                al_truthy(string_eq_at(al_str(al_car(Stk)), 0, "nt:"))) of
                true -> true;
                false -> xa_air_wproof_nt_loop(al_cdr(Stk), al_wrap((K - 1)))
            end
        end
    end.

%% Defensive peer drop (Section 7.1) at the start of the AIR-L pipeline: every `len-of` fact on a parameter that names
%% no value of `fn`, and every `len-lin` / `shape` / `cert` claim, is removed; `fn` itself when none is present.
xa_air_wproof_peer_drop(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    case (not ((is_tuple(Blocks) andalso element(1, Blocks) =:= al_vec) andalso
        (al_truthy(xa_air_wproof_pd_ps_p(xa_air_fn_params(Fn), xa_air_fn_valtbl(Fn))) orelse
            al_truthy(xa_air_wproof_pd_blks_p(Blocks, 0, xa_air_fn_valtbl(Fn)))))) of
        true -> Fn;
        false ->
            xa_air_mk_fn(
                xa_air_fn_name(Fn),
                xa_air_wproof_pd_ps(xa_air_fn_params(Fn), xa_air_fn_valtbl(Fn), nil),
                xa_air_fn_rets(Fn),
                xa_air_fn_effects(Fn),
                xa_air_fn_caps(Fn),
                xa_air_list_to_vec(xa_air_wproof_pd_blks(Blocks, 0, xa_air_fn_valtbl(Fn), nil)),
                xa_air_fn_valtbl(Fn),
                xa_air_fn_valord(Fn),
                xa_air_fn_blkidx(Fn),
                xa_air_fn_attrs(Fn)
            )
    end.

%% True for a parameter fact the peer drop removes.
xa_air_wproof_pd_fact_p(F, Vt) ->
    case xa_air_wproof_claim_p(F) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((is_list(F) andalso F =/= []) andalso
                (al_str(al_car(F)) =:= "len-of") andalso
                al_pairp(al_cdr(F)) andalso
                al_null(xa_air_v_val_entry(al_str(al_nth(1, F)), Vt)))
    end.

%% True when a parameter of `ps` carries a fact the peer drop removes.
xa_air_wproof_pd_ps_p(Ps, Vt) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_wproof_pd_fs_p(xa_air_v_param_facts(al_car(Ps)), Vt)) of
            true -> true;
            false -> xa_air_wproof_pd_ps_p(al_cdr(Ps), Vt)
        end
    end.

%% True when the fact list `fs` holds a fact the peer drop removes.
xa_air_wproof_pd_fs_p(Fs, Vt) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_wproof_pd_fact_p(al_car(Fs), Vt)) of
            true -> true;
            false -> xa_air_wproof_pd_fs_p(al_cdr(Fs), Vt)
        end
    end.

%% True when the function or a block of `blocks` (from `b`) carries a fact the peer drop removes.
xa_air_wproof_pd_blks_p(Blocks, B, Vt) ->
    case (B >= al_len(Blocks)) of
        true -> nil;
        false -> case al_truthy(xa_air_wproof_pd_ps_p(xa_air_blk_params(al_at(Blocks, B)), Vt)) of
            true -> true;
            false -> xa_air_wproof_pd_blks_p(Blocks, al_wrap((B + 1)), Vt)
        end
    end.

%% Parameters `ps` with the dropped facts removed.
xa_air_wproof_pd_ps(Ps, Vt, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            Fs = xa_air_wproof_pd_fs(xa_air_v_param_facts(P), Vt, nil),
            xa_air_wproof_pd_ps(
                al_cdr(Ps),
                Vt,
                al_cons(case (Fs =:= nil orelse Fs =:= []) of
                    true -> [al_nth(0, P), al_nth(1, P)];
                    false -> [al_nth(0, P), al_nth(1, P), Fs]
                end, Acc)
            )
    end.

%% Fact list `fs` without the dropped facts.
xa_air_wproof_pd_fs(Fs, Vt, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xa_air_wproof_pd_fact_p(al_car(Fs), Vt)) of
            true -> xa_air_wproof_pd_fs(al_cdr(Fs), Vt, Acc);
            false -> xa_air_wproof_pd_fs(al_cdr(Fs), Vt, al_cons(al_car(Fs), Acc))
        end
    end.

%% Blocks `b..` with the dropped parameter facts removed.
xa_air_wproof_pd_blks(Blocks, B, Vt, Acc) ->
    case (B >= al_len(Blocks)) of
        true -> lists:reverse(Acc);
        false ->
            Blk = al_at(Blocks, B),
            xa_air_wproof_pd_blks(
                Blocks,
                al_wrap((B + 1)),
                Vt,
                al_cons(case al_truthy(xa_air_wproof_pd_ps_p(xa_air_blk_params(Blk), Vt)) of
                    true ->
                        xa_air_mk_blk(
                            xa_air_blk_id(Blk),
                            xa_air_blk_name(Blk),
                            xa_air_wproof_pd_ps(xa_air_blk_params(Blk), Vt, nil),
                            xa_air_blk_insts(Blk),
                            xa_air_blk_term(Blk),
                            xa_air_blk_attrs(Blk)
                        );
                    false -> Blk
                end, Acc)
            )
    end.

%% Parse a W13-C claim fact form `(len-lin K (C P) ...)` or `(shape NAME)` (head `hd`) into its validated fact; the
%% internal `(cert ...)` wrapper is never accepted from input.
xa_air_wproof_parse_fact(Hd, Form) ->
    case (Hd =:= "cert") of
        true -> xa_air_err("air-parse: reserved (cert ...) fact");
        false -> case (Hd =:= "shape") of
            true -> F = ["shape", xa_air_ident_str(al_nth(1, Form))],
            case ((xa_list_len(Form) =:= 2) andalso al_truthy(xa_air_fact_valid_p(F))) of
                true -> xa_air_ok(F);
                false -> xa_air_err("air-parse: invalid shape in fact")
            end;
            false -> Ts = xa_air_wproof_parse_terms(al_cdr(al_cdr(Form)), nil),
            F_1 = case (Ts =:= bad) of
                true -> nil;
                false -> ["len-lin" | al_cons(al_nth(1, Form), Ts)]
            end,
            case ((is_list(F_1) andalso F_1 =/= []) andalso al_truthy(xa_air_fact_valid_p(F_1))) of
                true -> xa_air_ok(F_1);
                false -> xa_air_err("air-parse: invalid len-lin in fact")
            end
        end
    end.

%% `(C "P")` terms of a parsed `len-lin` form, or 'bad.
xa_air_wproof_parse_terms(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_car(Xs)) andalso
            al_truthy(xa_air_proper_list_p(al_car(Xs))) andalso
            (xa_list_len(al_car(Xs)) =:= 2) andalso
            is_number(al_nth(0, al_car(Xs)))) of
            true -> P = xa_air_val_ident_str(al_nth(1, al_car(Xs))),
            case is_list(P) of
                true -> xa_air_wproof_parse_terms(al_cdr(Xs), al_cons([al_nth(0, al_car(Xs)), P], Acc));
                false -> bad
            end;
            false -> bad
        end
    end.

%% Canonical text of a claim fact (`len-lin`, `shape`) or of the internal `cert` wrapper (dumps only).
xa_air_wproof_fmt_fact(F) ->
    case (al_car(F) =:= "cert") of
        true -> ("(cert " ++ (xa_air_wproof_fmt_claim(al_nth(1, F)) ++ ")"));
        false -> xa_air_wproof_fmt_claim(F)
    end.

%% Canonical text of a `len-lin` or `shape` claim.
xa_air_wproof_fmt_claim(F) ->
    case (not (is_list(F) andalso F =/= [])) of
        true -> xa_std_format_sexp(F);
        false -> case (al_car(F) =:= "shape") of
            true -> ("(shape " ++ (xa_air_sym_repr(al_str(al_nth(1, F))) ++ ")"));
            false -> ("(len-lin " ++ (al_str(al_nth(1, F)) ++ (xa_air_wproof_fmt_named(al_cdr(al_cdr(F)), nil) ++ ")")))
        end
    end.

%% ` (C P)` texts of named `len-lin` terms.
xa_air_wproof_fmt_named(Ts, Acc) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> xa_join_rev(Acc);
        false ->
            xa_air_wproof_fmt_named(
                al_cdr(Ts),
                al_cons((" (" ++ (al_str(al_nth(0, al_car(Ts))) ++ (" " ++ (xa_air_sym_repr(al_str(al_nth(1, al_car(Ts)))) ++ ")")))), Acc)
            )
    end.

%% Text `(len-lin K (C J) ...)` of a canonical fact `(K . ((J . C) ...))`, peers named by parameter index, or
%% `(shape S)` of a `shape` fact.
xa_air_wproof_fmt_canon(Cn) ->
    case al_truthy(xa_air_wproof_shape_p(Cn)) of
        true -> ("(shape " ++ (xa_air_sym_repr(al_str(al_nth(1, Cn))) ++ ")"));
        false -> ("(len-lin " ++ (al_str(al_car(Cn)) ++ (xa_air_wproof_fmt_idx(al_cdr(Cn), nil) ++ ")")))
    end.

%% ` (C J)` texts of canonical terms.
xa_air_wproof_fmt_idx(Ts, Acc) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> xa_join_rev(Acc);
        false ->
            xa_air_wproof_fmt_idx(
                al_cdr(Ts),
                al_cons((" (" ++ (al_str(al_cdr(al_car(Ts))) ++ (" " ++ (al_str(al_car(al_car(Ts))) ++ ")")))), Acc)
            )
    end.

%% Text of a `wproof` clause `(ID ("ops" V ...) ("wit" (I KIND canon) ...))`: `(attr wproof (ID (ops V ...) (wit (I KIND
%% FACT) ...)))`, printed for dumps only. The compiler parser rejects the reserved `wproof` attribute key, and the
%% generic `(attr ...)` shape keeps the dump readable by `alien-ir-verify`, which treats it as an untrusted claim.
xa_air_wproof_fmt_clause(V) ->
    case (not ((is_list(V) andalso V =/= []) andalso al_pairp(al_cdr(V)) andalso al_pairp(al_cdr(al_cdr(V))))) of
        true -> "(attr wproof ?)";
        false -> ("(attr wproof (" ++ (xa_air_sym_repr(al_str(al_car(V))) ++ (" (ops" ++ (xa_air_wproof_fmt_ops(al_cdr(al_nth(1, V)), nil) ++ (") (wit" ++ (xa_air_wproof_fmt_wits(al_cdr(al_nth(2, V)), nil) ++ ")))"))))))
    end.

%% ` V` texts of clause operands (`_` for a non-variable operand).
xa_air_wproof_fmt_ops(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_join_rev(Acc);
        false ->
            xa_air_wproof_fmt_ops(
                al_cdr(Xs),
                al_cons((" " ++ case is_list(al_car(Xs)) of
                    true -> xa_air_sym_repr(al_car(Xs));
                    false -> "_"
                end), Acc)
            )
    end.

%% ` (I KIND FACT)` texts of clause witnesses.
xa_air_wproof_fmt_wits(Ws, Acc) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> xa_join_rev(Acc);
        false ->
            W = al_car(Ws),
            xa_air_wproof_fmt_wits(
                al_cdr(Ws),
                al_cons(case ((is_list(W) andalso W =/= []) andalso
                    al_pairp(al_cdr(W)) andalso
                    al_pairp(al_cdr(al_cdr(W))) andalso
                    al_pairp(al_nth(2, W))) of
                    true -> (" (" ++ (al_str(al_nth(0, W)) ++ (" " ++ (al_str(al_nth(1, W)) ++ (" " ++ (xa_air_wproof_fmt_canon(al_nth(2, W)) ++ ")"))))));
                    false -> " ?"
                end, Acc)
            )
    end.

%% Text of the internal function attribute `("wproof-body" ("twin" ("entry" (I . canon) ...)))` (or `checked`).
xa_air_wproof_fmt_body(X) ->
    B = case al_pairp(al_cdr(X)) of
        true -> al_nth(1, X);
        false -> nil
    end,
    K = case (is_list(B) andalso B =/= []) of
        true -> al_str(al_car(B));
        false -> "checked"
    end,
    Es = case ((is_list(B) andalso B =/= []) andalso al_pairp(al_cdr(B))) of
        true -> al_cdr(al_nth(1, B));
        false -> nil
    end,
    case (K =:= "twin") of
        true -> ("(wproof-body twin (entry" ++ (xa_air_wproof_fmt_entry(Es, nil) ++ "))"));
        false -> ("(wproof-body " ++ (K ++ ")"))
    end.

%% ` (I FACT)` texts of a twin's entry facts.
xa_air_wproof_fmt_entry(Es, Acc) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> xa_join_rev(Acc);
        false ->
            xa_air_wproof_fmt_entry(
                al_cdr(Es),
                al_cons((" (" ++ (al_str(al_car(al_car(Es))) ++ (" " ++ (xa_air_wproof_fmt_canon(al_cdr(al_car(Es))) ++ ")")))), Acc)
            )
    end.

%% AIR-L caller text of the self-test: `len(a) = len(b) + 1` guarded by the value-word `l.eq` H2L emits (compare word
%% `cmp`, success branch order `ord`), then `pre` instructions and the site `site` in block `ok`.
xa_air_wproof_st_src(Cmp, Ord, Pre, Site) ->
    ("(air-module st (attrs target-independent)\n  (func c ((a val) (b val) (d val)) -> (val)\n    (block entry ((a val) (b val) (d val))\n" ++ ("      (= (r0 val) (call.rt (sym rt_b_len) a))\n      (= (r1 val) (call.rt (sym rt_b_len) b))\n" ++ ("      (= (v2 val) (h.const (i 1)))\n      (= (s val) (call.rt (sym rt_add2) r1 v2))\n" ++ ("      (= (x0 i64) (l.val.bits r0))\n      (= (x1 i64) (l.val.bits " ++ (Cmp ++ ("))\n      (= (c0 b1) (l.eq x0 x1))\n      (br c0 " ++ (Ord ++ ("))\n    (block ok ()\n" ++ (Pre ++ (Site ++ "\n    (block bad ()\n      (trap (sym type)))))\n")))))))))).

%% First function of parsed AIR text `src`, or nil.
xa_air_wproof_st_fn(Src) ->
    Pr = xa_air_parse_str(Src),
    case al_null(al_car(Pr)) of
        true -> nil;
        false -> al_car(xa_air_mod_funcs(al_cdr(Pr)))
    end.

%% `fn` with the `wproof` clause `wits` attached to every worker call (instructions and terminators).
xa_air_wproof_st_attach(Fn, Wits) ->
    Blocks = xa_air_fn_blocks(Fn),
    Sm = xa_air_wproof_st_sites(Blocks, 0, Wits, #{}),
    xa_air_wproof_retarget_fn(Fn, Sm).

%% Retarget map naming each worker call of blocks `b..` with itself as the target and the claimed `wits`.
xa_air_wproof_st_sites(Blocks, B, Wits, Acc) ->
    case (B >= al_len(Blocks)) of
        true -> Acc;
        false ->
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            A1 = case ((not (Term =:= nil orelse Term =:= [])) andalso
                al_truthy(xa_air_wproof_st_call_p(al_str(xa_air_term_op(Term)), xa_air_term_args(Term)))) of
                true -> al_put(Acc, xa_air_wproof_site_key(B, -1), [xa_air_v_callee_name(xa_air_term_args(Term)), Wits]);
                false -> Acc
            end,
            xa_air_wproof_st_sites(
                Blocks,
                al_wrap((B + 1)),
                Wits,
                xa_air_wproof_st_isites(xa_air_blk_insts(Blk), 0, B, Wits, A1)
            )
    end.

%% Instruction part of xa-air-wproof-st-sites.
xa_air_wproof_st_isites(Insts, I, B, Wits, Acc) ->
    case (I >= al_len(Insts)) of
        true -> Acc;
        false ->
            X = al_at(Insts, I),
            xa_air_wproof_st_isites(
                Insts,
                al_wrap((I + 1)),
                B,
                Wits,
                case al_truthy(xa_air_wproof_st_call_p(al_str(xa_air_inst_op(X)), xa_air_inst_args(X))) of
                    true -> al_put(Acc, xa_air_wproof_site_key(B, I), [xa_air_v_callee_name(xa_air_inst_args(X)), Wits]);
                    false -> Acc
                end
            )
    end.

%% True for a self-test call whose callee has a worker prefix (fixtures only; production uses worker sets).
xa_air_wproof_st_call_p(Op, Args) ->
    case ((Op =:= "call") orelse (Op =:= "tailcall")) of
        true ->
            case (is_list(Args) andalso Args =/= []) of
                true ->
                    xa_air_wproof_worker_sym_p(xa_air_v_callee_name(Args));
                false -> nil
            end;
        false -> nil
    end.

%% `fn` with every `wproof` clause dropped (its `wproof-calls` attribute kept): a pass that lost the clauses.
xa_air_wproof_st_strip(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    xa_air_mk_fn(
        xa_air_fn_name(Fn),
        xa_air_fn_params(Fn),
        xa_air_fn_rets(Fn),
        xa_air_fn_effects(Fn),
        xa_air_fn_caps(Fn),
        xa_air_list_to_vec(xa_air_wproof_st_strip_blks(Blocks, 0, nil)),
        xa_air_fn_valtbl(Fn),
        xa_air_fn_valord(Fn),
        xa_air_fn_blkidx(Fn),
        xa_air_fn_attrs(Fn)
    ).

%% Blocks `b..` with clause-free terminators.
xa_air_wproof_st_strip_blks(Blocks, B, Acc) ->
    case (B >= al_len(Blocks)) of
        true -> lists:reverse(Acc);
        false ->
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            xa_air_wproof_st_strip_blks(
                Blocks,
                al_wrap((B + 1)),
                al_cons(xa_air_mk_blk(
                    xa_air_blk_id(Blk),
                    xa_air_blk_name(Blk),
                    xa_air_blk_params(Blk),
                    xa_air_blk_insts(Blk),
                    case (Term =:= nil orelse Term =:= []) of
                        true -> Term;
                        false ->
                            xa_air_mk_term(
                                xa_air_term_op(Term),
                                xa_air_term_args(Term),
                                xa_air_term_src(Term),
                                xa_air_wproof_drop_clause(xa_air_term_attrs(Term), nil)
                            )
                    end,
                    xa_air_blk_attrs(Blk)
                ), Acc)
            )
    end.

%% `fn` carrying the twin attribute with entry facts `efs` (in memory; no parser accepts it).
xa_air_wproof_st_twin(Fn, Efs) ->
    xa_air_mk_fn(
        xa_air_fn_name(Fn),
        xa_air_fn_params(Fn),
        xa_air_fn_rets(Fn),
        xa_air_fn_effects(Fn),
        xa_air_fn_caps(Fn),
        xa_air_fn_blocks(Fn),
        xa_air_fn_valtbl(Fn),
        xa_air_fn_valord(Fn),
        xa_air_fn_blkidx(Fn),
        al_cons(["wproof-body", ["twin", al_cons("entry", Efs)]], xa_air_fn_attrs(Fn))
    ).

%% Callee of the terminator call of `fn`'s block named `bname`, else of its first call instruction, else nil.
xa_air_wproof_st_callee(Fn, Bname) ->
    B = maps:get(Bname, xa_air_fn_blkidx(Fn), nil),
    Blk = case (B =:= nil orelse B =:= []) of
        true -> nil;
        false -> al_at(xa_air_fn_blocks(Fn), B)
    end,
    case (Blk =:= nil orelse Blk =:= []) of
        true -> nil;
        false -> xa_air_wproof_st_first_call(al_cons([xa_air_term_op(xa_air_blk_term(Blk)), xa_air_term_args(xa_air_blk_term(Blk)), nil], lists:reverse(xa_air_wproof_triples_insts(xa_air_blk_insts(Blk), 0, nil))))
    end.

%% Callee of the first call triple of `ts`.
xa_air_wproof_st_first_call(Ts) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            O = al_str(al_car(al_car(Ts))),
            ((O =:= "call") orelse (O =:= "tailcall"))
        end) of
            true -> xa_air_v_callee_name(al_nth(1, al_car(Ts)));
            false -> xa_air_wproof_st_first_call(al_cdr(Ts))
        end
    end.

%% True when AIR-L function `fn` (with `wits` attached unless `bare`) keeps its site in block `ok` on the worker when
%% `keep`, or demotes it to `partner` otherwise, and the strict backstop agrees (no error exactly when kept).
xa_air_wproof_st_case_p(Fn, Wits, Bare, Keep, Partner) ->
    case (Fn =:= nil orelse Fn =:= []) of
        true -> nil;
        false ->
            F1 = case al_truthy(Bare) of
                true -> Fn;
                false -> xa_air_wproof_st_attach(Fn, Wits)
            end,
            L = xa_air_wproof_l_check(F1),
            Errs = xa_air_wproof_verify_mod([F1, xa_air_wproof_st_callee_twin()], nil),
            Cn = xa_air_wproof_st_callee(L, "ok"),
            case al_truthy(Keep) of
                true ->
                    case al_truthy(xa_air_wproof_worker_sym_p(Cn)) of
                        true ->
                            (Errs =:= nil orelse Errs =:= []);
                        false -> nil
                    end;
                false ->
                    ((Cn =:= Partner) andalso
                        (is_list(Errs) andalso Errs =/= []) andalso
                        al_null(xa_air_wproof_clause_of(xa_air_wproof_st_site_attrs(L))))
            end
    end.

%% The self-test callee twin `__air_u_f` (entry fact `len(a) = 1 + len(b)`), so the backstop knows it is a worker.
xa_air_wproof_st_callee_twin() ->
    xa_air_wproof_st_twin(
        xa_air_wproof_st_fn("(air-module st (attrs target-independent)\n  (func __air_u_f ((a val) (b val) (d val)) -> (val)\n    (block entry ((a val) (b val) (d val))\n      (ret a))))\n"),
        [[0 | [1 | [al_cons(1, 1)]]]]
    ).

%% Attributes of the site in block `ok` of `fn` (terminator first, else the first call instruction).
xa_air_wproof_st_site_attrs(Fn) ->
    B = maps:get("ok", xa_air_fn_blkidx(Fn), nil),
    Term = case (B =:= nil orelse B =:= []) of
        true -> nil;
        false -> xa_air_blk_term(al_at(xa_air_fn_blocks(Fn), B))
    end,
    case (Term =:= nil orelse Term =:= []) of
        true -> nil;
        false -> xa_air_term_attrs(Term)
    end.

%% Pillar C arithmetic bound pins: `x + (2^28 - 2)` and `(-200000000) + 3 * 100000000 + x` normalize, while a literal
%% `2^28` and an accumulator `c0 + sc*k = 2^28 - 1` do not.
xa_air_wproof_st_bounds_p() ->
    Fn = xa_air_wproof_st_fn(("(air-module st (attrs target-independent)\n  (func h ((x val)) -> (val)\n    (block entry ((x val))\n" ++ ("      (= (n val) (call.rt (sym rt_b_len) x))\n      (= (k1 val) (h.const (i 268435454)))\n" ++ ("      (= (e1 val) (h.add n k1))\n      (= (m val) (h.const (i -200000000)))\n      (= (k3 val) (h.const (i 3)))\n" ++ ("      (= (h8 val) (h.const (i 100000000)))\n      (= (p val) (h.mul k3 h8))\n      (= (q val) (h.add m p))\n" ++ ("      (= (e2 val) (h.add q n))\n      (= (big val) (h.const (i 268435456)))\n      (= (e3 val) (h.add n big))\n" ++ ("      (= (one val) (h.const (i 1)))\n      (= (w val) (h.add e1 one))\n" ++ "      (ret n))))\n"))))))),
    case (Fn =:= nil orelse Fn =:= []) of
        true -> nil;
        false ->
            Fi = xa_air_wproof_h_info(Fn),
            (al_pairp(xa_air_wproof_h_eval(Fi, [var, "e1"])) andalso
                al_pairp(xa_air_wproof_h_eval(Fi, [var, "e2"])) andalso
                al_null(xa_air_wproof_h_eval(Fi, [var, "e3"])) andalso
                al_null(xa_air_wproof_h_eval(Fi, [var, "w"])) andalso
                (xa_air_wproof_lin_canon(
                    [1 | [al_cons("q", 2), al_cons("p", 1)]],
                    xa_sb_put("q", 1, xa_sb_put("p", 0, #{}))
                ) =:= [1 | [al_cons(0, 1), al_cons(1, 2)]]))
    end.

%% Self-test entry: certify the parsed AIR-H module `src`, then lower its first relied-upon base body after an extra
%% function attribute changed its text; the gate must stop with `wproof: <fn> changed after certification`.
xa_air_wproof_st_changed(Src) ->
    Pr = xa_air_parse_str(Src),
    Fns = case al_null(al_car(Pr)) of
        true -> nil;
        false -> xa_air_mod_funcs(al_cdr(Pr))
    end,
    Dk = case (Fns =:= nil orelse Fns =:= []) of
        true -> #{};
        false -> xa_air_h2l_build_data_kinds(xa_air_mod_data(al_cdr(Pr)), #{})
    end,
    Wcr = xa_air_wproof_certify_fns(Fns, Dk),
    Tbl = xa_air_wproof_tbl(al_cdr(Wcr)),
    Fn = xa_air_wproof_st_relied(al_car(Wcr), Tbl),
    case (Fn =:= nil orelse Fn =:= []) of
        true -> "no certified body";
        false ->
            M = xa_air_mk_fn(
                xa_air_fn_name(Fn),
                xa_air_fn_params(Fn),
                xa_air_fn_rets(Fn),
                xa_air_fn_effects(Fn),
                xa_air_fn_caps(Fn),
                xa_air_fn_blocks(Fn),
                xa_air_fn_valtbl(Fn),
                xa_air_fn_valord(Fn),
                xa_air_fn_blkidx(Fn),
                al_cons("no-loop-vec", xa_air_fn_attrs(Fn))
            ),
            xa_air_print_fn(xa_air_h2l_fn_with_data(M, al_cdr(Wcr)))
    end.

%% First function of `fns` whose table entry pins its text (a base or twin something relies on), else nil.
xa_air_wproof_st_relied(Fns, Tbl) ->
    case ((Fns =:= nil orelse Fns =:= []) orelse (Tbl =:= nil orelse Tbl =:= [])) of
        true -> nil;
        false -> case al_truthy(begin
            E = xa_sb_get_val(xa_air_fn_name(al_car(Fns)), Tbl),
            ((not (E =:= nil orelse E =:= [])) andalso is_list(al_at(E, 1)))
        end) of
            true -> al_car(Fns);
            false -> xa_air_wproof_st_relied(al_cdr(Fns), Tbl)
        end
    end.

%% Self-test entry over AIR-L text `src` (driven by tests/compiler/w13c_wproof_airl_test.aln): the first function,
%% marked a twin with entry facts `efs` when given, gets the `wproof` clause `wits` on every worker call; then
%% xa-air-wproof-l-check runs, and the backstop verifies the clause beside the second function marked a twin with
%% entry facts `cefs`. Returns `(callee-of-block-ok backstop-error-count)`, or `("parse-error" -1)`.
xa_air_wproof_st_l(Src, Wits, Efs, Cefs) ->
    Pr = xa_air_parse_str(Src),
    Fs = case al_null(al_car(Pr)) of
        true -> nil;
        false -> xa_air_mod_funcs(al_cdr(Pr))
    end,
    case (Fs =:= nil orelse Fs =:= []) of
        true -> ["parse-error", -1];
        false ->
            F0 = case (Efs =:= nil orelse Efs =:= []) of
                true -> al_car(Fs);
                false -> xa_air_wproof_st_twin(al_car(Fs), Efs)
            end,
            F1 = xa_air_wproof_st_attach(F0, Wits),
            L = xa_air_wproof_l_check(F1),
            Tw = case al_pairp(al_cdr(Fs)) of
                true -> [xa_air_wproof_st_twin(al_nth(1, Fs), Cefs)];
                false -> nil
            end,
            [xa_air_wproof_st_callee(L, "ok"), xa_list_len(xa_air_wproof_verify_mod(al_cons(F1, Tw), nil))]
    end.

%% Peer-drop pin (Section 7.1): a block parameter `len-of` fact naming a value the function lacks is removed by
%% xa-air-wproof-peer-drop while one naming a live value stays, and a function without such facts comes back `eq`.
xa_air_wproof_st_peer_drop_p() ->
    Fn = xa_air_wproof_st_fn(("(air-module st (attrs target-independent)\n  (func h ((a val)) -> (val)\n    (block entry ((a val))\n" ++ "      (jump k a a))\n    (block k ((x val ((len-of zz))) (y val ((len-of a))))\n      (ret x))))\n")),
    D = case (Fn =:= nil orelse Fn =:= []) of
        true -> nil;
        false -> xa_air_wproof_peer_drop(Fn)
    end,
    Ps = case (D =:= nil orelse D =:= []) of
        true -> nil;
        false -> xa_air_blk_params(al_at(xa_air_fn_blocks(D), 1))
    end,
    ((is_list(Ps) andalso Ps =/= []) andalso
        al_null(xa_air_v_param_facts(al_nth(0, Ps))) andalso
        (xa_air_v_param_facts(al_nth(1, Ps)) =:= [["len-of", "a"]]) andalso
        (xa_air_wproof_peer_drop(D) =:= D)).

%% Self-test helper: verify AIR-L len/range IPA (call + tailcall), AIR-H plist IPA, x86-64 sv-nomv promotion,
%% and KD constant seeding all propagate W13-C worker (`__air_u_*`) call sites into their checked fallback partners.
xa_air_wproof_ipa_st_p() ->
    LrSrc = ("(air-module st_wp_lr\n" ++ "  (func f ((w val (fix))) -> (val) (attrs (ipa-owner main))\n" ++ "    (block entry ((w val (fix))) (ret w)))\n" ++ "  (func __air_u_f ((w val (fix))) -> (val) (attrs (ipa-owner main))\n" ++ "    (block entry ((w val (fix))) (ret w)))\n" ++ "  (func main ((k val)) -> (val) (attrs entry)\n" ++ "    (block entry ((k val)) (= (z val) (h.const (i 0)) (facts fix))\n" ++ "      (= (o val) (h.const (i 1)) (facts fix)) (= (r0 val) (call (sym __air_u_f) z))\n" ++ "      (= (r1 val) (call (sym f) o)) (ret r1))))"),
    TcSrc = ("(air-module st_wp_tc\n" ++ "  (func f ((w val (fix))) -> (val) (attrs (ipa-owner main))\n" ++ "    (block entry ((w val (fix))) (ret w)))\n" ++ "  (func __air_u_f ((w val (fix))) -> (val) (attrs (ipa-owner main))\n" ++ "    (block entry ((w val (fix))) (ret w)))\n" ++ "  (func main ((k val)) -> (val) (attrs entry)\n" ++ "    (block entry ((k val)) (= (z val) (h.const (i 0)) (facts fix))\n" ++ "      (= (o val) (h.const (i 2)) (facts fix)) (= (r1 val) (call (sym f) o))\n" ++ "      (tailcall (sym __air_u_f) z))))"),
    PlSrc = ("(air-module st_wp_pl\n" ++ "  (func f ((x val)) -> (val) (attrs (ipa-owner main))\n" ++ "    (block entry ((x val)) (ret x)))\n" ++ "  (func __air_u_f ((x val)) -> (val) (attrs (ipa-owner main))\n" ++ "    (block entry ((x val)) (ret x)))\n" ++ "  (func main ((k val)) -> (val) (attrs entry)\n" ++ "    (block entry ((k val)) (= (n val) (h.const (i 42)) (facts fix))\n" ++ "      (= (e val) (h.const nil) (facts (tag 7))) (= (r0 val) (call (sym __air_u_f) n))\n" ++ "      (= (r1 val) (call (sym f) e)) (ret r1))))"),
    SvSrc = ("(air-module st_wp_sv\n" ++ "  (func f ((x val)) -> (val) (attrs (effects read write alloc))\n" ++ "    (block entry ((x val)) (= (r val) (call.rt (sym rt_b_apply) x x)) (ret r)))\n" ++ "  (func __air_u_f ((x val)) -> (val)\n" ++ "    (block entry ((x val)) (ret x)))\n" ++ "  (func caller ((x val)) -> (val) (attrs (ipa-owner main))\n" ++ "    (block entry ((x val)) (= (r val) (call (sym __air_u_f) x)) (ret r))))"),
    KdSrc = ("(air-module st_wp_kd\n" ++ "  (func f ((w val (fix))) -> (val) (block entry ((w val (fix))) (ret w)))\n" ++ "  (func __air_u_f ((w val (fix))) -> (val) (block entry ((w val (fix))) (ret w)))\n" ++ "  (func main ((k val)) -> (val) (attrs entry)\n" ++ "    (block entry ((k val)) (= (a val) (h.const (i -5)) (facts fix))\n" ++ "      (= (b val) (h.const (i 10)) (facts fix)) (= (r0 val) (call (sym __air_u_f) a))\n" ++ "      (= (r1 val) (call (sym f) b)) (ret r1))))"),
    LrP = xa_air_parse_str(LrSrc),
    TcP = xa_air_parse_str(TcSrc),
    PlP = xa_air_parse_str(PlSrc),
    SvP = xa_air_parse_str(SvSrc),
    KdP = xa_air_parse_str(KdSrc),
    LrFns = case al_truthy(xa_air_err_p(LrP)) of
        true -> nil;
        false -> xa_air_ipa_len_range_l_mod(xa_air_mod_funcs(al_cdr(LrP)), nil)
    end,
    TcFns = case al_truthy(xa_air_err_p(TcP)) of
        true -> nil;
        false -> xa_air_ipa_len_range_l_mod(xa_air_mod_funcs(al_cdr(TcP)), nil)
    end,
    PlFns = case al_truthy(xa_air_err_p(PlP)) of
        true -> nil;
        false -> xa_air_ipa_plist_mod(xa_air_mod_funcs(al_cdr(PlP)), #{})
    end,
    SvFns0 = case al_truthy(xa_air_err_p(SvP)) of
        true -> nil;
        false -> xa_air_mod_funcs(al_cdr(SvP))
    end,
    SvC0 = case ((is_list(SvFns0) andalso SvFns0 =/= []) andalso
        al_pairp(al_cdr(SvFns0)) andalso
        al_pairp(al_cdr(al_cdr(SvFns0)))) of
        true -> al_nth(2, SvFns0);
        false -> nil
    end,
    SvC1 = case (SvC0 =:= nil orelse SvC0 =:= []) of
        true -> nil;
        false ->
            xa_air_mk_fn(
                xa_air_fn_name(SvC0),
                xa_air_fn_params(SvC0),
                xa_air_fn_rets(SvC0),
                xa_air_fn_effects(SvC0),
                xa_air_fn_caps(SvC0),
                xa_air_fn_blocks(SvC0),
                xa_air_fn_valtbl(SvC0),
                xa_air_fn_valord(SvC0),
                xa_air_fn_blkidx(SvC0),
                al_cons("sv-nomv-a64", xa_air_fn_attrs(SvC0))
            )
    end,
    SvFns = case (SvC1 =:= nil orelse SvC1 =:= []) of
        true -> nil;
        false -> xa_air_ipa_svnm_promote_x64([al_nth(0, SvFns0), al_nth(1, SvFns0), SvC1])
    end,
    KdSr = case al_truthy(xa_air_err_p(KdP)) of
        true -> nil;
        false -> xa_air_opt_kd_collect_seeds(xa_air_mod_funcs(al_cdr(KdP)), nil)
    end,
    LrR = case (is_list(LrFns) andalso LrFns =/= []) of
        true -> xa_air_opt_kb_param_rng(xa_air_v_param_facts(al_car(xa_air_fn_params(al_car(LrFns)))));
        false -> nil
    end,
    TcR = case (is_list(TcFns) andalso TcFns =/= []) of
        true -> xa_air_opt_kb_param_rng(xa_air_v_param_facts(al_car(xa_air_fn_params(al_car(TcFns)))));
        false -> nil
    end,
    PlFs = case (is_list(PlFns) andalso PlFns =/= []) of
        true -> xa_air_v_param_facts(al_car(xa_air_fn_params(al_car(PlFns))));
        false -> nil
    end,
    SvOk = ((is_list(SvFns) andalso SvFns =/= []) andalso
        al_pairp(al_cdr(al_cdr(SvFns))) andalso
        (not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(al_nth(2, SvFns)), "sv-nomv")))),
    KdTup = case (is_list(KdSr) andalso KdSr =/= []) of
        true -> maps:get("f", al_cdr(KdSr), nil);
        false -> nil
    end,
    KdOk = ((is_list(KdTup) andalso KdTup =/= []) andalso
        al_pairp(al_car(KdTup)) andalso
        (al_car(al_car(KdTup)) =< -40)),
    case (is_list(LrR) andalso LrR =/= []) of
        true ->
            case (al_car(LrR) =< 0) of
                true ->
                    case (al_cdr(LrR) >= 1) of
                        true ->
                            case (is_list(TcR) andalso TcR =/= []) of
                                true ->
                                    case (al_car(TcR) =< 0) of
                                        true ->
                                            case (al_cdr(TcR) >= 2) of
                                                true ->
                                                    case (PlFs =:= nil orelse PlFs =:= []) of
                                                        true ->
                                                            case al_truthy(SvOk) of true -> KdOk; false -> nil end;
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

%% True when `pred` is a valid IEEE-754 floating-point comparison predicate for `l.fcmp`.
% -spec xa_air_v_fcmp_pred_ok_p(any()) -> boolean().
xa_air_v_fcmp_pred_ok_p(Pred) ->
    P = string:lowercase(al_str(Pred)),
    ((P =:= "eq") orelse
        (P =:= "ne") orelse
        (P =:= "lt") orelse
        (P =:= "le") orelse
        (P =:= "gt") orelse
        (P =:= "ge") orelse
        (P =:= "oeq") orelse
        (P =:= "one") orelse
        (P =:= "olt") orelse
        (P =:= "ole") orelse
        (P =:= "ogt") orelse
        (P =:= "oge") orelse
        (P =:= "ueq") orelse
        (P =:= "une") orelse
        (P =:= "ult") orelse
        (P =:= "ule") orelse
        (P =:= "ugt") orelse
        (P =:= "uge") orelse
        (P =:= "ord") orelse
        (P =:= "uno") orelse
        (P =:= "==") orelse
        (P =:= "!=") orelse
        (P =:= "<") orelse
        (P =:= "<=") orelse
        (P =:= ">") orelse
        (P =:= ">=")).

%% Validate optional `scale` and `off` operands of `l.loadx` (`has-val-p` nil) / `l.storex` (`has-val-p` t) are i64.
xa_air_v_check_idx_tail(Rem, HasValP, Valtbl, FnName, BlkName, Src, Opstr, Errs) ->
    Nrem = xa_list_len(Rem),
    HasSc = (Nrem >= case al_truthy(HasValP) of
    true -> 4;
    false -> 3
end),
    HasOff = (Nrem >= case al_truthy(HasValP) of
    true -> 5;
    false -> 4
end),
    Sty = case al_truthy(HasSc) of
        true -> xa_air_v_op_type(al_nth(2, Rem), Valtbl);
        false -> nil
    end,
    Oty = case al_truthy(HasOff) of
        true -> xa_air_v_op_type(al_nth(3, Rem), Valtbl);
        false -> nil
    end,
    E1 = case ((not al_truthy(HasSc)) orelse
        ((not (Sty =:= nil orelse Sty =:= [])) andalso al_truthy(xa_air_v_type_is_p(Sty, "i64")))) of
        true -> Errs;
        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " scale must be i64"))
    end,
    case ((not al_truthy(HasOff)) orelse
        ((not (Oty =:= nil orelse Oty =:= [])) andalso al_truthy(xa_air_v_type_is_p(Oty, "i64")))) of
        true -> E1;
        false -> xa_air_v_push_err(E1, FnName, BlkName, Src, (Opstr ++ " offset must be i64"))
    end.

%% Reject writes or atomic RMWs targeting static read-only `(data ...)` in unprivileged AIR modules.
xa_air_v_check_mut_base(BaseOp, PrivP, FnName, BlkName, Src, Opstr, Errs) ->
    case ((PrivP =:= nil orelse PrivP =:= []) andalso (xa_air_v_op_tag(BaseOp) =:= 'imm-data')) of
        true -> xa_air_v_push_err(Errs, FnName, BlkName, Src, (Opstr ++ " illegal on immutable static data base"));
        false -> Errs
    end.

%% Check typing of `l.fcmp` (valid IEEE-754 predicate, 1 b1 dst, matching float operands).
xa_air_v_check_fcmp(Args, Ndsts, D0ty, Valtbl, FnName, BlkName, Src, Errs) ->
    HasP = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')),
    Rem = case al_truthy(HasP) of
        true -> al_cdr(Args);
        false -> Args
    end,
    A0ty = case (is_list(Rem) andalso Rem =/= []) of
        true -> xa_air_v_op_type(al_nth(0, Rem), Valtbl);
        false -> nil
    end,
    A1ty = case ((is_list(Rem) andalso Rem =/= []) andalso al_pairp(al_cdr(Rem))) of
        true -> xa_air_v_op_type(al_nth(1, Rem), Valtbl);
        false -> nil
    end,
    E0 = case ((not al_truthy(HasP)) orelse
        al_truthy(xa_air_v_fcmp_pred_ok_p(xa_air_v_op_arg1(al_car(Args))))) of
        true -> Errs;
        false -> xa_air_v_push_err(Errs, FnName, BlkName, Src, "l.fcmp unknown predicate")
    end,
    E1 = case ((Ndsts =:= 1) andalso al_truthy(xa_air_v_type_is_p(D0ty, "b1"))) of
        true -> E0;
        false -> xa_air_v_push_err(E0, FnName, BlkName, Src, "l.fcmp must produce 1 b1 dst")
    end,
    case (al_truthy(xa_air_v_float_type_p(A0ty)) andalso
        al_truthy(xa_air_v_float_type_p(A1ty)) andalso
        al_truthy(xa_air_type_eq_p(A0ty, A1ty))) of
        true -> E1;
        false -> xa_air_v_push_err(E1, FnName, BlkName, Src, "l.fcmp expects matching float operands")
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

