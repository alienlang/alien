% [Alien pure view (erlang) | 220 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_leaf_rb_mk/5, xa_be_leaf_rb_name/1, xa_be_leaf_rb_params/1, xa_be_leaf_rb_insts/1, xa_be_leaf_rb_term/1, xa_be_leaf_rb_attrs/1, xa_be_leaf_rw_insts_list/4, xa_be_leaf_rw_blks_of/5, xa_be_leaf_rw_fn_ro_filter/5, xa_be_leaf_rw_of_fn_ex/4, xa_be_leaf_rw_idx_init/2, xa_be_leaf_rw_idx_uop/4, xa_be_leaf_rw_idx_ops/4, xa_be_leaf_rw_idx_insts_u/4, xa_be_leaf_rw_idx_defs_ps/4, xa_be_leaf_rw_idx_defs_ds/5, xa_be_leaf_rw_idx_defs_is/4, xa_be_leaf_rw_idx_edges/4, xa_be_leaf_rw_idx_blk_delta/3, xa_be_leaf_rw_init_tags/3, xa_be_leaf_rw_to_fn/1, xa_be_leaf_rw_mk_blks/4, xa_be_leaf_rw_blk/2, xa_be_leaf_rw_put_blk/2, xa_be_leaf_rw_del_blk/2, xa_be_leaf_rw_dirty/1, xa_be_leaf_rw_log/2, xa_be_leaf_rw_an/1, xa_be_leaf_rw_seeds/3, xa_be_leaf_rw_var_p/2, xa_be_leaf_rw_vname/1, xa_be_leaf_rw_count_ops/3, xa_be_leaf_rw_nuses/2, xa_be_leaf_rw_sites/2, xa_be_leaf_rw_sites_blks/4, xa_be_leaf_rw_sites_insts/4, xa_be_leaf_rw_def/2, xa_be_leaf_rw_dinst/2, xa_be_leaf_rw_op/1, xa_be_leaf_rw_d0/1, xa_be_leaf_rw_dty/1, xa_be_leaf_rw_subst_ops/3, xa_be_leaf_rw_subst_ops_acc/4, xa_be_leaf_rw_subst_flat/4, xa_be_leaf_rw_subst_inst/3, xa_be_leaf_rw_subst_inst1/3, xa_be_leaf_rw_subst_term/3, xa_be_leaf_rw_subst_term1/3, xa_be_leaf_rw_subst/3, xa_be_leaf_rw_subst_blks/4, xa_be_leaf_rw_subst_is/4, xa_be_leaf_rw_del_def/3, xa_be_leaf_rw_rm_inst/3, xa_be_leaf_rw_repl_inst/4, xa_be_leaf_rw_repl_is/4, xa_be_leaf_rw_repl_inst_many/4, xa_be_leaf_rw_repl_is_many/4, xa_be_leaf_rw_set_term/3, xa_be_leaf_rw_refs_to/2, xa_be_leaf_rw_refs_to_blks/4, xa_be_leaf_rw_refs_to_in/5, xa_be_leaf_rw_refs_match/4, xa_be_leaf_rw_cold_p/1, xa_be_leaf_rw_top/1, xa_be_leaf_rw_an_knows_p/2, xa_be_leaf_rw_fresh/2, xa_be_leaf_rw_retarget/4, xa_be_leaf_rw_rename_bref/2, xa_be_leaf_rw_retarget_sw/4, xa_be_leaf_rw_retarget_sw_acc/5, xa_be_leaf_rw_prune/1, xa_be_leaf_rw_reach/3, xa_be_leaf_rw_ref_names/2, xa_be_leaf_rw_unseen/3, xa_be_leaf_rw_rm_blks/2, xa_be_leaf_rw_del_blks/2, xa_be_leaf_rw_rm_blks_log/2, xa_be_leaf_rw_list_rm/2, xa_be_leaf_rw_list_rm_acc/3, xa_be_leaf_rw_pre_op_p/1, xa_be_leaf_rw_pre_inst_p/1, xa_be_leaf_rw_pre_big_p/2, xa_be_leaf_rw_pre_ro_p/2, xa_be_leaf_rw_pre_mem_p/4, xa_be_leaf_rw_ro_load_p/4, xa_be_leaf_rw_nonpre_blk_ref_p/2, xa_be_leaf_rw_any_nonpre_ref_p/2, xa_be_leaf_rw_nonpre_blk_at_p/4, xa_be_leaf_rw_any_nonpre_at_p/4, xa_be_leaf_rw_any_nonpre_wm_p/6, xa_be_leaf_rw_has_div_p/1, xa_be_leaf_rw_has_div_ns/2, xa_be_leaf_rw_has_div_is/1, xa_be_leaf_rw_use_counts/1, xa_be_leaf_rw_pred_counts/1, xa_be_leaf_rw_touched_core/2, xa_be_leaf_rw_touched_res/1, xa_be_leaf_rw_touched/1, xa_be_leaf_rw_touched_seed/7, xa_be_leaf_rw_touched_bfs/3, xa_be_leaf_rw_push_succs/3, xa_be_leaf_rw_bail_term_p/1, xa_be_leaf_rw_bail_term/0, xa_be_leaf_rw_rename_blk/2, xa_be_leaf_rw_blk_dsts/2, xa_be_leaf_rw_rename_ps/2, xa_be_leaf_rw_rename_ps_acc/3, xa_be_leaf_rw_rename_is/2, xa_be_leaf_rw_rename_is_acc/3, xa_be_leaf_rw_rename_uses/3, xa_be_leaf_rw_local_name_p/3, xa_be_leaf_rw_local_names_p/3, xa_be_leaf_rw_local_names_ub/3, xa_be_leaf_rw_local_defs_p/2, xa_be_leaf_rw_local_ps_p/3, xa_be_leaf_rw_local_ds_p/3, xa_be_leaf_rw_local_is_p/3, xa_be_leaf_rw_r0/2, xa_be_leaf_rw_r0_copies/5, xa_be_leaf_rw_splice/3, xa_be_leaf_rw_splice_acc/4, xa_be_leaf_rw_r1/2, xa_be_leaf_rw_r1b/2, xa_be_leaf_rw_all_pure_p/1, xa_be_leaf_rw_big_cmp_eval/3, xa_be_leaf_rw_r1b_match/3, xa_be_leaf_rw_r1b_big_sym/3, xa_be_leaf_rw_r1b_tag_chain/3, xa_be_leaf_rw_r1bt/2, xa_be_leaf_rw_r1bt_match/3, xa_be_leaf_rw_r1bt_word/3, xa_be_leaf_rw_r2/2, xa_be_leaf_rw_r2z/2, xa_be_leaf_rw_sb_operand/2, xa_be_leaf_rw_sb_load_p/1, xa_be_leaf_rw_pure_op_p/1, xa_be_leaf_rw_effect_op_p/1, xa_be_leaf_rw_pure_p/1, xa_be_leaf_rw_r10/2, xa_be_leaf_rw_all_dead_p/2, xa_be_leaf_rw_r10s/2, xa_be_leaf_rw_r10s_subst/3, xa_be_leaf_rw_r10s_drop/4, xa_be_leaf_rw_r10p/3, xa_be_leaf_rw_drop_nth/2, xa_be_leaf_rw_drop_nth_acc/3, xa_be_leaf_rw_drop_arg_refs/4, xa_be_leaf_rw_drop_arg_ops/3, xa_be_leaf_rw_drop_arg_acc/4, xa_be_leaf_rw_r10m/2, xa_be_leaf_rw_all_vars_p/1, xa_be_leaf_rw_r10m_subst/3, xa_be_leaf_rw_r8_body_ok_p/2, xa_be_leaf_rw_r8_scan/5, xa_be_leaf_rw_names_any_p/2, xa_be_leaf_rw_r8_private_p/3, xa_be_leaf_rw_r8_sites_in_p/2, xa_be_leaf_rw_r8/2, xa_be_leaf_rw_has_ret_p/1, xa_be_leaf_rw_has_ret_ns/2, xa_be_leaf_rw_has_irred_p/2, xa_be_leaf_rw_any_irred_is/4, xa_be_leaf_rw_r8nc/2, xa_be_leaf_rw_r8edge/3, xa_be_leaf_rw_trap_kind/1, xa_be_leaf_rw_r8e_trap_p/1, xa_be_leaf_rw_r8e_blk_ok_p/2, xa_be_leaf_rw_r8e/2, xa_be_leaf_rw_scalar_ffi_fb_p/1, xa_be_leaf_rw_excl_rt_p/1, xa_be_leaf_rw_has_excl_call_p/1, xa_be_leaf_rw_excl_term_p/1, xa_be_leaf_rw_r8ncro_excl_blk_p/1, xa_be_leaf_rw_excl_blks/3, xa_be_leaf_rw_excl_split/3, xa_be_leaf_rw_excl_missing_p/2, xa_be_leaf_rw_excl_missing_ks/3, xa_be_leaf_rw_r8nc_ro/2, xa_be_leaf_crc32c_loop/4, xa_be_leaf_rw_r17_is_effs/2, xa_be_leaf_rw_r17_av/4, xa_be_leaf_rw_r17_avs/5, xa_be_leaf_rw_r17_fix_in_p/3, xa_be_leaf_rw_r17_span_ok_p/3, xa_be_leaf_rw_r17_eas/4, xa_be_leaf_rw_r17_op/1, xa_be_leaf_rw_r17_eis/4, xa_be_leaf_rw_r17_etm/3, xa_be_leaf_rw_r17_eps/3, xa_be_leaf_rw_r17_ebs/4, xa_be_leaf_rw_r17_commit/12, xa_be_leaf_rw_r17_put_bs/4, xa_be_leaf_rw_r17_p/2, xa_be_leaf_rw_r17_spec/7, xa_be_leaf_rw_r17_xxh_s/3, xa_be_leaf_rw_r17_xxh64/1, xa_be_leaf_rw_r17_read_leb/2, xa_be_leaf_rw_r17_write_leb/3, xa_be_leaf_rw_r17_spec_b/7, xa_be_leaf_rw_r17_le_dom_p/5, xa_be_leaf_rw_r17_le_walk/7, xa_be_leaf_rw_r17_sym_p/1, xa_be_leaf_rw_r17/2, xa_be_leaf_rw_r17_env/3]).

%% Block record of the replay state: `(name params insts term attrs)` with insts a list.
xa_be_leaf_rb_mk(Name, Params, Insts, Term, Attrs) ->
    [Name, Params, Insts, Term, Attrs].

xa_be_leaf_rb_name(B) ->
    al_nth(0, B).

xa_be_leaf_rb_params(B) ->
    al_nth(1, B).

xa_be_leaf_rb_insts(B) ->
    al_nth(2, B).

xa_be_leaf_rb_term(B) ->
    al_nth(3, B).

xa_be_leaf_rb_attrs(B) ->
    al_nth(3, al_cdr(B)).

%% Convert an instruction vector or list to a list.
xa_be_leaf_rw_insts_list(Insts, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false -> xa_be_leaf_rw_insts_list(Insts, al_wrap((I + 1)), N, al_cons(xa_air_v_inst_at(Insts, I), Acc))
    end.

%% Collect the blocks of AIR function blocks into `(order . blkmap)`.
xa_be_leaf_rw_blks_of(Blks, B, Nb, Order, M) ->
    case (B >= Nb) of
        true -> al_cons(lists:reverse(Order), M);
        false ->
            Blk = xa_air_v_blk_at(Blks, B),
            Nm = xa_air_blk_name(Blk),
            Is = xa_air_blk_insts(Blk),
            xa_be_leaf_rw_blks_of(
                Blks,
                al_wrap((B + 1)),
                Nb,
                al_cons(Nm, Order),
                al_put(M, Nm, xa_be_leaf_rb_mk(
                    Nm,
                    xa_air_blk_params(Blk),
                    xa_be_leaf_rw_insts_list(Is, 0, xa_air_v_ninsts(Is), nil),
                    xa_air_blk_term(Blk),
                    xa_air_blk_attrs(Blk)
                ))
            )
    end.

%% Filter module read-only LUT map `ro` to only labels referenced by `h.const (imm-data ...)` in `blks`.
xa_be_leaf_rw_fn_ro_filter(Blks, I, K, Ro, Acc) ->
    case (I >= xa_air_v_nblks(Blks)) of
        true -> Acc;
        false ->
            Is = xa_air_blk_insts(xa_air_v_blk_at(Blks, I)),
            case (K >= xa_air_v_ninsts(Is)) of
                true -> xa_be_leaf_rw_fn_ro_filter(Blks, al_wrap((I + 1)), 0, Ro, Acc);
                false ->
                    Ins = xa_air_v_inst_at(Is, K),
                    A0 = case (xa_be_leaf_rw_op(Ins) =:= "h.const") of
                        true -> xa_be_leaf_rw_arg(Ins, 0);
                        false -> nil
                    end,
                    Nm = case ((is_list(A0) andalso A0 =/= []) andalso (al_car(A0) =:= 'imm-data')) of
                        true -> al_str(al_nth(1, A0));
                        false -> nil
                    end,
                    xa_be_leaf_rw_fn_ro_filter(
                        Blks,
                        I,
                        al_wrap((K + 1)),
                        Ro,
                        case (al_truthy(Nm) andalso maps:is_key(Nm, Ro)) of
                            true -> al_put(Acc, Nm, maps:get(Nm, Ro, nil));
                            false -> Acc
                        end
                    )
            end
    end.

%% Initial replay state `ref := fn-pre` for C parameters cps (FFI descriptors), C return type cret, and optional
%% immutable module BigInt map `bigs` (`sym -> exact-int` outside 61-bit fixnum range). Maintains exact incremental
%% indexes (`defm`, `uc`, `useb`, `pc`, `preds`) across all block mutations so def/use/pred lookups stay O(1).
xa_be_leaf_rw_of_fn_ex(Fn, Cps, Cret, Bigs0) ->
    Brp = ((is_list(Bigs0) andalso Bigs0 =/= []) andalso (al_car(Bigs0) =:= 'bigs-ro')),
    Bigs = case al_truthy(Brp) of
        true -> al_nth(1, Bigs0);
        false -> Bigs0
    end,
    Ro0 = case al_truthy(Brp) of
        true -> al_nth(2, Bigs0);
        false -> nil
    end,
    CrcOk = case (al_truthy(Brp) andalso al_pairp(al_cdr(al_cdr(al_cdr(Bigs0))))) of
        true -> al_nth(3, Bigs0);
        false -> nil
    end,
    F64s0 = case (al_truthy(Brp) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(Bigs0)))) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(Bigs0)))))) of
        true -> al_nth(4, Bigs0);
        false -> nil
    end,
    Blks = xa_air_fn_blocks(Fn),
    Ro = case (is_map(Ro0) andalso (al_len(Ro0) > 0)) of
        true -> xa_be_leaf_rw_fn_ro_filter(Blks, 0, 0, Ro0, #{});
        false -> nil
    end,
    Ro1 = case (is_map(Ro) andalso (al_len(Ro) > 0)) of
        true -> Ro;
        false -> nil
    end,
    F64s = case (is_map(F64s0) andalso (al_len(F64s0) > 0)) of
        true -> xa_be_leaf_rw_fn_ro_filter(Blks, 0, 0, F64s0, #{});
        false -> nil
    end,
    F64s1 = case (is_map(F64s) andalso (al_len(F64s) > 0)) of
        true -> F64s;
        false -> nil
    end,
    Ob = xa_be_leaf_rw_blks_of(Blks, 0, xa_air_v_nblks(Blks), nil, #{}),
    R0 = xa_be_leaf_iv_puts(
        #{},
        [
            "name",
            xa_air_fn_name(Fn),
            "params",
            xa_air_fn_params(Fn),
            "rets",
            xa_air_fn_rets(Fn),
            "eff",
            xa_air_fn_effects(Fn),
            "caps",
            xa_air_fn_caps(Fn),
            "attrs",
            xa_air_fn_attrs(Fn),
            "order",
            al_car(Ob),
            "blk",
            al_cdr(Ob),
            "tags",
            xa_be_leaf_rw_init_tags(xa_air_fn_params(Fn), Cps, #{}),
            "rp",
            #{},
            "nz",
            #{},
            "bigs",
            case is_map(Bigs) of
                true -> Bigs;
                false -> #{}
            end,
            "ro",
            Ro1,
            "f64s",
            F64s1,
            "crc-ok",
            CrcOk,
            "has-alloca",
            nil,
            "ro-err-blks",
            #{},
            "defm",
            #{},
            "uc",
            #{},
            "useb",
            #{},
            "pc",
            #{},
            "preds",
            #{},
            "tch",
            nil,
            "tch-stale",
            nil,
            "log",
            nil,
            "an",
            nil,
            "r6-an",
            nil,
            "r6-tch",
            nil,
            "dirty",
            true,
            "cps",
            Cps,
            "cret",
            Cret,
            "round",
            0,
            "fresh",
            0
        ]
    ),
    xa_be_leaf_rw_idx_init(R0, al_car(Ob)).

%% Populate incremental def/use/pred indexes across initial block list ns in O(N).
xa_be_leaf_rw_idx_init(Ref, Ns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> Ref;
        false ->
            xa_be_leaf_rw_idx_init(
                xa_be_leaf_rw_idx_blk_delta(Ref, xa_be_leaf_rw_blk(Ref, al_car(Ns)), 1),
                al_cdr(Ns)
            )
    end.

%% Incremental index helpers: update `uc`/`useb` for one var use, operand lists, instructions, `defm`, and `pc`/`preds`.
xa_be_leaf_rw_idx_uop(St, Bn, Nm, D) ->
    Uc = al_car(St),
    Ub = al_cdr(St),
    C = al_wrap((case maps:is_key(Nm, Uc) of
    true -> maps:get(Nm, Uc, nil);
    false -> 0
end + D)),
    Uc1 = case (C > 0) of
        true -> al_put(Uc, Nm, C);
        false -> maps:remove(Nm, Uc)
    end,
    Bm = case maps:is_key(Nm, Ub) of
        true -> maps:get(Nm, Ub, nil);
        false -> #{}
    end,
    Bc = al_wrap((case maps:is_key(Bn, Bm) of
    true -> maps:get(Bn, Bm, nil);
    false -> 0
end + D)),
    Bm1 = case (Bc > 0) of
        true -> al_put(Bm, Bn, Bc);
        false -> maps:remove(Bn, Bm)
    end,
    Ub1 = case (al_len(Bm1) > 0) of
        true -> al_put(Ub, Nm, Bm1);
        false -> maps:remove(Nm, Ub)
    end,
    al_cons(Uc1, Ub1).

xa_be_leaf_rw_idx_ops(St, Bn, Os, D) ->
    case (Os =:= nil orelse Os =:= []) of
        true -> St;
        false -> case (not al_pairp(al_car(Os))) of
            true -> xa_be_leaf_rw_idx_ops(St, Bn, al_cdr(Os), D);
            false -> case ((al_car(al_car(Os)) =:= var) andalso is_list(al_nth(1, al_car(Os)))) of
                true -> xa_be_leaf_rw_idx_ops(xa_be_leaf_rw_idx_uop(St, Bn, al_nth(1, al_car(Os)), D), Bn, al_cdr(Os), D);
                false -> case (al_car(al_car(Os)) =:= 'blk-ref') of
                    true -> xa_be_leaf_rw_idx_ops(St, Bn, xa_append_fast(al_nth(2, al_car(Os)), al_cdr(Os)), D);
                    false -> case (al_car(al_car(Os)) =:= 'sw-arm') of
                        true -> xa_be_leaf_rw_idx_ops(St, Bn, xa_append_fast(al_cdr(al_cdr(al_car(Os))), al_cdr(Os)), D);
                        false -> xa_be_leaf_rw_idx_ops(St, Bn, al_cdr(Os), D)
                    end
                end
            end
        end
    end.

xa_be_leaf_rw_idx_insts_u(St, Bn, Is, D) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> St;
        false ->
            xa_be_leaf_rw_idx_insts_u(
                xa_be_leaf_rw_idx_ops(St, Bn, xa_air_inst_args(al_car(Is)), D),
                Bn,
                al_cdr(Is),
                D
            )
    end.

xa_be_leaf_rw_idx_defs_ps(Dm, Bn, Ps, AddP) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Dm;
        false ->
            Nm = al_car(al_car(Ps)),
            xa_be_leaf_rw_idx_defs_ps(
                case al_truthy(AddP) of
                    true -> al_put(Dm, Nm, al_cons(Bn, param));
                    false -> maps:remove(Nm, Dm)
                end,
                Bn,
                al_cdr(Ps),
                AddP
            )
    end.

xa_be_leaf_rw_idx_defs_ds(Dm, Bn, Ins, Ds, AddP) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> Dm;
        false ->
            Nm = xa_air_v_dst_name(al_car(Ds)),
            xa_be_leaf_rw_idx_defs_ds(
                case al_truthy(AddP) of
                    true -> al_put(Dm, Nm, al_cons(Bn, Ins));
                    false -> maps:remove(Nm, Dm)
                end,
                Bn,
                Ins,
                al_cdr(Ds),
                AddP
            )
    end.

xa_be_leaf_rw_idx_defs_is(Dm, Bn, Is, AddP) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> Dm;
        false ->
            xa_be_leaf_rw_idx_defs_is(
                xa_be_leaf_rw_idx_defs_ds(Dm, Bn, al_car(Is), xa_air_inst_dsts(al_car(Is)), AddP),
                Bn,
                al_cdr(Is),
                AddP
            )
    end.

xa_be_leaf_rw_idx_edges(St, Bn, Rs, D) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> St;
        false ->
            Pc = al_car(St),
            Pr = al_cdr(St),
            Tgt = al_nth(1, al_car(Rs)),
            C = al_wrap((case maps:is_key(Tgt, Pc) of
    true -> maps:get(Tgt, Pc, nil);
    false -> 0
end + D)),
            Pc1 = case (C > 0) of
                true -> al_put(Pc, Tgt, C);
                false -> maps:remove(Tgt, Pc)
            end,
            Pm = case maps:is_key(Tgt, Pr) of
                true -> maps:get(Tgt, Pr, nil);
                false -> #{}
            end,
            Ec = al_wrap((case maps:is_key(Bn, Pm) of
    true -> maps:get(Bn, Pm, nil);
    false -> 0
end + D)),
            Pm1 = case (Ec > 0) of
                true -> al_put(Pm, Bn, Ec);
                false -> maps:remove(Bn, Pm)
            end,
            Pr1 = case (al_len(Pm1) > 0) of
                true -> al_put(Pr, Tgt, Pm1);
                false -> maps:remove(Tgt, Pr)
            end,
            xa_be_leaf_rw_idx_edges(al_cons(Pc1, Pr1), Bn, al_cdr(Rs), D)
    end.

xa_be_leaf_rw_idx_blk_delta(Ref, B, D) ->
    Bn = xa_be_leaf_rb_name(B),
    AddP = (D > 0),
    Dm1 = xa_be_leaf_rw_idx_defs_is(
        xa_be_leaf_rw_idx_defs_ps(maps:get("defm", Ref, nil), Bn, xa_be_leaf_rb_params(B), AddP),
        Bn,
        xa_be_leaf_rb_insts(B),
        AddP
    ),
    U0 = al_cons(maps:get("uc", Ref, nil), maps:get("useb", Ref, nil)),
    U1 = xa_be_leaf_rw_idx_ops(
        xa_be_leaf_rw_idx_insts_u(U0, Bn, xa_be_leaf_rb_insts(B), D),
        Bn,
        xa_air_term_args(xa_be_leaf_rb_term(B)),
        D
    ),
    E1 = xa_be_leaf_rw_idx_edges(
        al_cons(maps:get("pc", Ref, nil), maps:get("preds", Ref, nil)),
        Bn,
        xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(B)),
        D
    ),
    xa_be_leaf_iv_puts(
        Ref,
        ["defm", Dm1, "uc", al_car(U1), "useb", al_cdr(U1), "pc", al_car(E1), "preds", al_cdr(E1)]
    ).

%% Initial representation tag of every parameter from its C type (Section 3.4); `raw-u64-mod`, `raw-bool`, and
%% `raw-f64` are only reached through an R11 transaction, so `u64`/`i64`/`int` start tagged and bool/f64 untagged.
xa_be_leaf_rw_init_tags(Fps, Cps, M) ->
    case ((Fps =:= nil orelse Fps =:= []) orelse (Cps =:= nil orelse Cps =:= [])) of
        true -> M;
        false ->
            Fty = xa_be_x64_param_fty(al_car(Cps)),
            xa_be_leaf_rw_init_tags(
                al_cdr(Fps),
                al_cdr(Cps),
                al_put(M, xa_air_v_param_name(al_car(Fps)), case ((Fty =:= "i64") orelse (Fty =:= "int")) of
                    true -> "tagged-61-signed";
                    false -> case (Fty =:= "u64") of
                        true -> "tagged-60-unsigned";
                        false -> case (Fty =:= "c-ptr") of
                            true -> "tagged-56-ptr";
                            false -> case (Fty =:= "i32") of
                                true -> "raw-i32";
                                false -> case (Fty =:= "u32") of
                                    true -> "raw-u32";
                                    false -> case (Fty =:= "bool") of
                                        true -> "val-bool-pending";
                                        false -> case (Fty =:= "f64") of
                                            true -> "f64-pending";
                                            false -> "unsupported"
                                        end
                                    end
                                end
                            end
                        end
                    end
                end)
            )
    end.

%% Rebuild an AIR-L function from replay state ref (blocks numbered by position).
xa_be_leaf_rw_to_fn(Ref) ->
    Bl = xa_be_leaf_rw_mk_blks(Ref, maps:get("order", Ref, nil), 0, nil),
    Bv = xa_air_list_to_vec(Bl),
    F0 = xa_air_mk_fn(
        maps:get("name", Ref, nil),
        maps:get("params", Ref, nil),
        maps:get("rets", Ref, nil),
        maps:get("eff", Ref, nil),
        maps:get("caps", Ref, nil),
        Bv,
        nil,
        nil,
        nil,
        maps:get("attrs", Ref, nil)
    ),
    xa_air_opt_rebuild_fn(F0, Bv).

xa_be_leaf_rw_mk_blks(Ref, Names, I, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            B = xa_be_leaf_rw_blk(Ref, al_car(Names)),
            xa_be_leaf_rw_mk_blks(
                Ref,
                al_cdr(Names),
                al_wrap((I + 1)),
                al_cons(xa_air_mk_blk(
                    I,
                    xa_be_leaf_rb_name(B),
                    xa_be_leaf_rb_params(B),
                    xa_air_list_to_vec(xa_be_leaf_rb_insts(B)),
                    xa_be_leaf_rb_term(B),
                    xa_be_leaf_rb_attrs(B)
                ), Acc)
            )
    end.

%% Block record of name nm, or nil.
xa_be_leaf_rw_blk(Ref, Nm) ->
    M = maps:get("blk", Ref, nil),
    case maps:is_key(Nm, M) of
        true -> maps:get(Nm, M, nil);
        false -> nil
    end.

%% Replace (or add) block record b, incrementally updating `defm`/`uc`/`useb`/`pc`/`preds` on changed parts only.
xa_be_leaf_rw_put_blk(Ref, B) ->
    Bn = xa_be_leaf_rb_name(B),
    Old = xa_be_leaf_rw_blk(Ref, Bn),
    case (Old =:= nil orelse Old =:= []) of
        true -> al_put(xa_be_leaf_rw_idx_blk_delta(Ref, B, 1), "blk", al_put(maps:get("blk", Ref, nil), Bn, B));
        false ->
            PChg = (not (xa_be_leaf_rb_params(Old) =:= xa_be_leaf_rb_params(B))),
            IChg = (not (xa_be_leaf_rb_insts(Old) =:= xa_be_leaf_rb_insts(B))),
            TChg = (not (xa_be_leaf_rb_term(Old) =:= xa_be_leaf_rb_term(B))),
            Dm0 = maps:get("defm", Ref, nil),
            Dm1 = case al_truthy(PChg) of
                true -> xa_be_leaf_rw_idx_defs_ps(Dm0, Bn, xa_be_leaf_rb_params(Old), nil);
                false -> Dm0
            end,
            Dm2 = case al_truthy(IChg) of
                true -> xa_be_leaf_rw_idx_defs_is(Dm1, Bn, xa_be_leaf_rb_insts(Old), nil);
                false -> Dm1
            end,
            Dm3 = case al_truthy(PChg) of
                true -> xa_be_leaf_rw_idx_defs_ps(Dm2, Bn, xa_be_leaf_rb_params(B), true);
                false -> Dm2
            end,
            Dm4 = case al_truthy(IChg) of
                true -> xa_be_leaf_rw_idx_defs_is(Dm3, Bn, xa_be_leaf_rb_insts(B), true);
                false -> Dm3
            end,
            U0 = al_cons(maps:get("uc", Ref, nil), maps:get("useb", Ref, nil)),
            U1 = case al_truthy(IChg) of
                true ->
                    xa_be_leaf_rw_idx_insts_u(
                        xa_be_leaf_rw_idx_insts_u(U0, Bn, xa_be_leaf_rb_insts(Old), -1),
                        Bn,
                        xa_be_leaf_rb_insts(B),
                        1
                    );
                false -> U0
            end,
            U2 = case al_truthy(TChg) of
                true ->
                    xa_be_leaf_rw_idx_ops(
                        xa_be_leaf_rw_idx_ops(U1, Bn, xa_air_term_args(xa_be_leaf_rb_term(Old)), -1),
                        Bn,
                        xa_air_term_args(xa_be_leaf_rb_term(B)),
                        1
                    );
                false -> U1
            end,
            E0 = al_cons(maps:get("pc", Ref, nil), maps:get("preds", Ref, nil)),
            E1 = case al_truthy(TChg) of
                true ->
                    xa_be_leaf_rw_idx_edges(
                        xa_be_leaf_rw_idx_edges(E0, Bn, xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(Old)), -1),
                        Bn,
                        xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(B)),
                        1
                    );
                false -> E0
            end,
            xa_be_leaf_iv_puts(
                Ref,
                [
                    "blk",
                    al_put(maps:get("blk", Ref, nil), Bn, B),
                    "defm",
                    Dm4,
                    "uc",
                    al_car(U2),
                    "useb",
                    al_cdr(U2),
                    "pc",
                    al_car(E1),
                    "preds",
                    al_cdr(E1)
                ]
            )
    end.

%% Remove block record named bn and subtract its defs/uses/edges from incremental indexes (also pruning `ro-err-blks`).
xa_be_leaf_rw_del_blk(Ref, Bn) ->
    Old = xa_be_leaf_rw_blk(Ref, Bn),
    case (Old =:= nil orelse Old =:= []) of
        true -> Ref;
        false ->
            R1 = al_put(xa_be_leaf_rw_idx_blk_delta(Ref, Old, -1), "blk", maps:remove(Bn, maps:get("blk", Ref, nil))),
            Rb = maps:get("ro-err-blks", R1, nil),
            case (is_map(Rb) andalso maps:is_key(Bn, Rb)) of
                true -> al_put(R1, "ro-err-blks", maps:remove(Bn, Rb));
                false -> R1
            end
    end.

%% Mark ref dirty (its cached analysis and `touched` map must be recomputed before the next interval/PRE proof).
xa_be_leaf_rw_dirty(Ref) ->
    xa_be_leaf_iv_puts(
        Ref,
        ["dirty", true, "an", nil, "r6-an", nil, "r6-tch", nil, "tch", nil, "tch-stale", nil]
    ).

%% Append a deletion/rewrite record to the accounting log.
xa_be_leaf_rw_log(Ref, E) ->
    al_put(Ref, "log", al_cons(E, maps:get("log", Ref, nil))).

%% The analysis of the current ref (recomputed when dirty), or 'fail. Seeds come from the current tags.
xa_be_leaf_rw_an(Ref) ->
    case ((not al_truthy(maps:get("dirty", Ref, nil))) andalso (not al_null(maps:get("an", Ref, nil)))) of
        true -> al_cons(Ref, maps:get("an", Ref, nil));
        false ->
            S0 = xa_be_leaf_rw_seeds(Ref, maps:get("params", Ref, nil), #{}),
            Ro = maps:get("ro", Ref, nil),
            S1 = case (is_map(Ro) andalso (al_len(Ro) > 0)) of
                true -> al_put(S0, 'xa-leaf-ro', Ro);
                false -> S0
            end,
            An = xa_be_leaf_iv_analyze(xa_be_leaf_rw_to_fn(Ref), S1),
            al_cons(al_put(al_put(Ref, "an", An), "dirty", nil), An)
    end.

%% Analysis seeds of the function parameters from their current representation tags.
xa_be_leaf_rw_seeds(Ref, Ps, M) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> M;
        false ->
            Pn = xa_air_v_param_name(al_car(Ps)),
            Tg = maps:get(Pn, maps:get("tags", Ref, nil), nil),
            xa_be_leaf_rw_seeds(Ref, al_cdr(Ps), al_put(M, Pn, xa_be_leaf_iv_seed(Tg)))
    end.

%% True when operand o is `(var nm)`.
xa_be_leaf_rw_var_p(O, Nm) ->
    ((is_list(O) andalso O =/= []) andalso (al_car(O) =:= var) andalso (al_nth(1, O) =:= Nm)).

%% SSA name of `(var x)` operand o, else nil.
xa_be_leaf_rw_vname(O) ->
    case ((is_list(O) andalso O =/= []) andalso (al_car(O) =:= var) andalso is_list(al_nth(1, O))) of
        true -> al_nth(1, O);
        false -> nil
    end.

%% Count reads of nm inside operand list os (block-ref and switch-arm arguments included).
xa_be_leaf_rw_count_ops(Os, Nm, N) ->
    case (Os =:= nil orelse Os =:= []) of
        true -> N;
        false -> case (not al_pairp(al_car(Os))) of
            true -> xa_be_leaf_rw_count_ops(al_cdr(Os), Nm, N);
            false -> case al_truthy(xa_be_leaf_rw_var_p(al_car(Os), Nm)) of
                true -> xa_be_leaf_rw_count_ops(al_cdr(Os), Nm, al_wrap((N + 1)));
                false -> case (al_car(al_car(Os)) =:= 'blk-ref') of
                    true -> xa_be_leaf_rw_count_ops(xa_append_fast(al_nth(2, al_car(Os)), al_cdr(Os)), Nm, N);
                    false -> case (al_car(al_car(Os)) =:= 'sw-arm') of
                        true -> xa_be_leaf_rw_count_ops(xa_append_fast(al_cdr(al_cdr(al_car(Os))), al_cdr(Os)), Nm, N);
                        false -> xa_be_leaf_rw_count_ops(al_cdr(Os), Nm, N)
                    end
                end
            end
        end
    end.

%% Number of reads of SSA name nm anywhere in ref (O(1) via incremental `uc` index).
xa_be_leaf_rw_nuses(Ref, Nm) ->
    Uc = maps:get("uc", Ref, nil),
    case maps:is_key(Nm, Uc) of
        true -> maps:get(Nm, Uc, nil);
        false -> 0
    end.

%% Use sites of nm: list of `(blkname kind inst)` with kind 'inst or 'term, scanning only blocks in `useb[nm]`.
xa_be_leaf_rw_sites(Ref, Nm) ->
    Ub = maps:get("useb", Ref, nil),
    Bm = case maps:is_key(Nm, Ub) of
        true -> maps:get(Nm, Ub, nil);
        false -> nil
    end,
    case (Bm =:= nil orelse Bm =:= []) of
        true -> nil;
        false -> xa_be_leaf_rw_sites_blks(Ref, maps:keys(Bm), Nm, nil)
    end.

xa_be_leaf_rw_sites_blks(Ref, Names, Nm, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            B = xa_be_leaf_rw_blk(Ref, al_car(Names)),
            A1 = xa_be_leaf_rw_sites_insts(al_car(Names), xa_be_leaf_rb_insts(B), Nm, Acc),
            A2 = case (xa_be_leaf_rw_count_ops(xa_air_term_args(xa_be_leaf_rb_term(B)), Nm, 0) > 0) of
                true -> al_cons([al_car(Names), term, xa_be_leaf_rb_term(B)], A1);
                false -> A1
            end,
            xa_be_leaf_rw_sites_blks(Ref, al_cdr(Names), Nm, A2)
    end.

xa_be_leaf_rw_sites_insts(Bn, Is, Nm, Acc) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> Acc;
        false -> case (xa_be_leaf_rw_count_ops(xa_air_inst_args(al_car(Is)), Nm, 0) > 0) of
            true -> xa_be_leaf_rw_sites_insts(Bn, al_cdr(Is), Nm, al_cons([Bn, inst, al_car(Is)], Acc));
            false -> xa_be_leaf_rw_sites_insts(Bn, al_cdr(Is), Nm, Acc)
        end
    end.

%% Defining `(blkname . inst)` of SSA name nm, `(blkname . 'param)` for a block parameter, or nil (O(1) via `defm`).
xa_be_leaf_rw_def(Ref, Nm) ->
    Dm = maps:get("defm", Ref, nil),
    case (al_truthy(Nm) andalso maps:is_key(Nm, Dm)) of
        true -> maps:get(Nm, Dm, nil);
        false -> nil
    end.

%% Defining instruction of nm or nil.
xa_be_leaf_rw_dinst(Ref, Nm) ->
    D = xa_be_leaf_rw_def(Ref, Nm),
    case ((is_list(D) andalso D =/= []) andalso (not (al_cdr(D) =:= param))) of
        true -> al_cdr(D);
        false -> nil
    end.

%% Opcode string of instruction ins.
xa_be_leaf_rw_op(Ins) ->
    al_str(xa_air_inst_op(Ins)).

%% First destination name of ins, or nil.
xa_be_leaf_rw_d0(Ins) ->
    Ds = xa_air_inst_dsts(Ins),
    case (is_list(Ds) andalso Ds =/= []) of
        true -> xa_air_v_dst_name(al_car(Ds));
        false -> nil
    end.

%% First destination type string of ins, or "".
xa_be_leaf_rw_dty(Ins) ->
    Ds = xa_air_inst_dsts(Ins),
    case (is_list(Ds) andalso Ds =/= []) of
        true -> al_str(xa_air_v_param_type(al_car(Ds)));
        false -> ""
    end.

%% Substitute operand o for every read of nm inside operand list os.
xa_be_leaf_rw_subst_ops(Os, Nm, O) ->
    xa_be_leaf_rw_subst_ops_acc(Os, Nm, O, nil).

xa_be_leaf_rw_subst_ops_acc(Os, Nm, O, Acc) ->
    case (Os =:= nil orelse Os =:= []) of
        true -> lists:reverse(Acc);
        false -> case (not al_pairp(al_car(Os))) of
            true -> xa_be_leaf_rw_subst_ops_acc(al_cdr(Os), Nm, O, al_cons(al_car(Os), Acc));
            false -> case al_truthy(xa_be_leaf_rw_var_p(al_car(Os), Nm)) of
                true -> xa_be_leaf_rw_subst_ops_acc(al_cdr(Os), Nm, O, al_cons(O, Acc));
                false -> case (al_car(al_car(Os)) =:= 'blk-ref') of
                    true -> xa_be_leaf_rw_subst_ops_acc(
                        al_cdr(Os),
                        Nm,
                        O,
                        al_cons(['blk-ref', al_nth(1, al_car(Os)), xa_be_leaf_rw_subst_flat(al_nth(2, al_car(Os)), Nm, O, nil)], Acc)
                    );
                    false -> case (al_car(al_car(Os)) =:= 'sw-arm') of
                        true -> xa_be_leaf_rw_subst_ops_acc(
                            al_cdr(Os),
                            Nm,
                            O,
                            al_cons(['sw-arm' | al_cons(al_nth(1, al_car(Os)), xa_be_leaf_rw_subst_ops(al_cdr(al_cdr(al_car(Os))), Nm, O))], Acc)
                        );
                        false -> xa_be_leaf_rw_subst_ops_acc(al_cdr(Os), Nm, O, al_cons(al_car(Os), Acc))
                    end
                end
            end
        end
    end.

%% Substitute o for `(var nm)` in a flat operand list (block-reference arguments).
xa_be_leaf_rw_subst_flat(Os, Nm, O, Acc) ->
    case (Os =:= nil orelse Os =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xa_be_leaf_rw_var_p(al_car(Os), Nm)) of
            true -> xa_be_leaf_rw_subst_flat(al_cdr(Os), Nm, O, al_cons(O, Acc));
            false -> xa_be_leaf_rw_subst_flat(al_cdr(Os), Nm, O, al_cons(al_car(Os), Acc))
        end
    end.

%% Instruction ins with its operands rewritten by `(xa-be-leaf-rw-subst-ops args nm o)` (the identical record when
%% it does not read nm, so instruction identity survives unrelated substitutions).
xa_be_leaf_rw_subst_inst(Ins, Nm, O) ->
    case (xa_be_leaf_rw_count_ops(xa_air_inst_args(Ins), Nm, 0) =:= 0) of
        true -> Ins;
        false -> xa_be_leaf_rw_subst_inst1(Ins, Nm, O)
    end.

xa_be_leaf_rw_subst_inst1(Ins, Nm, O) ->
    xa_air_mk_inst(
        xa_air_inst_dsts(Ins),
        xa_air_inst_op(Ins),
        xa_be_leaf_rw_subst_ops(xa_air_inst_args(Ins), Nm, O),
        xa_air_inst_facts(Ins),
        xa_air_inst_src(Ins),
        xa_air_inst_attrs(Ins)
    ).

%% Terminator tm with operands rewritten (identical when it does not read nm).
xa_be_leaf_rw_subst_term(Tm, Nm, O) ->
    case (xa_be_leaf_rw_count_ops(xa_air_term_args(Tm), Nm, 0) =:= 0) of
        true -> Tm;
        false -> xa_be_leaf_rw_subst_term1(Tm, Nm, O)
    end.

xa_be_leaf_rw_subst_term1(Tm, Nm, O) ->
    xa_air_mk_term(
        xa_air_term_op(Tm),
        xa_be_leaf_rw_subst_ops(xa_air_term_args(Tm), Nm, O),
        xa_air_term_src(Tm),
        xa_air_term_attrs(Tm)
    ).

%% Replace every read of nm in ref by operand o, visiting only blocks in `useb[nm]`.
xa_be_leaf_rw_subst(Ref, Nm, O) ->
    Ub = maps:get("useb", Ref, nil),
    Bm = case maps:is_key(Nm, Ub) of
        true -> maps:get(Nm, Ub, nil);
        false -> nil
    end,
    case (Bm =:= nil orelse Bm =:= []) of
        true -> Ref;
        false -> xa_be_leaf_rw_subst_blks(Ref, maps:keys(Bm), Nm, O)
    end.

xa_be_leaf_rw_subst_blks(Ref, Names, Nm, O) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Ref;
        false ->
            B = xa_be_leaf_rw_blk(Ref, al_car(Names)),
            xa_be_leaf_rw_subst_blks(
                xa_be_leaf_rw_put_blk(
                    Ref,
                    xa_be_leaf_rb_mk(
                        xa_be_leaf_rb_name(B),
                        xa_be_leaf_rb_params(B),
                        xa_be_leaf_rw_subst_is(xa_be_leaf_rb_insts(B), Nm, O, nil),
                        xa_be_leaf_rw_subst_term(xa_be_leaf_rb_term(B), Nm, O),
                        xa_be_leaf_rb_attrs(B)
                    )
                ),
                al_cdr(Names),
                Nm,
                O
            )
    end.

xa_be_leaf_rw_subst_is(Is, Nm, O, Acc) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_be_leaf_rw_subst_is(al_cdr(Is), Nm, O, al_cons(xa_be_leaf_rw_subst_inst(al_car(Is), Nm, O), Acc))
    end.

%% Delete the instruction defining nm (logged as `(rule blk dst op)`): O(1) index lookup/delta on `defm`/`uc`/`useb`,
%% plus O(I) instruction-list prefix scan and rebuild via `xa-be-leaf-rw-rm-inst` (up to O(I^2) for I dead defs in one block).
xa_be_leaf_rw_del_def(Ref, Nm, Rule) ->
    D = xa_be_leaf_rw_def(Ref, Nm),
    case ((D =:= nil orelse D =:= []) orelse (al_cdr(D) =:= param)) of
        true -> Ref;
        false ->
            Bn = al_car(D),
            Ins = al_cdr(D),
            B = xa_be_leaf_rw_blk(Ref, Bn),
            Nb = xa_be_leaf_rb_mk(
                Bn,
                xa_be_leaf_rb_params(B),
                xa_be_leaf_rw_rm_inst(xa_be_leaf_rb_insts(B), Ins, nil),
                xa_be_leaf_rb_term(B),
                xa_be_leaf_rb_attrs(B)
            ),
            Dm1 = xa_be_leaf_rw_idx_defs_ds(maps:get("defm", Ref, nil), Bn, Ins, xa_air_inst_dsts(Ins), nil),
            U1 = xa_be_leaf_rw_idx_ops(
                al_cons(maps:get("uc", Ref, nil), maps:get("useb", Ref, nil)),
                Bn,
                xa_air_inst_args(Ins),
                -1
            ),
            xa_be_leaf_rw_log(
                xa_be_leaf_iv_puts(
                    Ref,
                    [
                        "blk",
                        al_put(maps:get("blk", Ref, nil), Bn, Nb),
                        "defm",
                        Dm1,
                        "uc",
                        al_car(U1),
                        "useb",
                        al_cdr(U1)
                    ]
                ),
                [Rule, Bn, Nm, xa_be_leaf_rw_op(Ins)]
            )
    end.

xa_be_leaf_rw_rm_inst(Is, Ins, Acc) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Is) =:= Ins) of
            true -> xa_append_fast(lists:reverse(Acc), al_cdr(Is));
            false -> xa_be_leaf_rw_rm_inst(al_cdr(Is), Ins, al_cons(al_car(Is), Acc))
        end
    end.

%% Replace instruction old (by identity) with new in ref, applying the index delta only when old was found in block bn.
xa_be_leaf_rw_repl_inst(Ref, Bn, Old, New) ->
    B = xa_be_leaf_rw_blk(Ref, Bn),
    Nis = case al_truthy(B) of
        true -> xa_be_leaf_rw_repl_is(xa_be_leaf_rb_insts(B), Old, New, nil);
        false -> nil
    end,
    case (Nis =:= nil orelse Nis =:= []) of
        true -> Ref;
        false ->
            Nb = xa_be_leaf_rb_mk(Bn, xa_be_leaf_rb_params(B), Nis, xa_be_leaf_rb_term(B), xa_be_leaf_rb_attrs(B)),
            Dm1 = xa_be_leaf_rw_idx_defs_ds(
                xa_be_leaf_rw_idx_defs_ds(maps:get("defm", Ref, nil), Bn, Old, xa_air_inst_dsts(Old), nil),
                Bn,
                New,
                xa_air_inst_dsts(New),
                true
            ),
            U1 = xa_be_leaf_rw_idx_ops(
                xa_be_leaf_rw_idx_ops(
                    al_cons(maps:get("uc", Ref, nil), maps:get("useb", Ref, nil)),
                    Bn,
                    xa_air_inst_args(Old),
                    -1
                ),
                Bn,
                xa_air_inst_args(New),
                1
            ),
            xa_be_leaf_iv_puts(
                Ref,
                [
                    "blk",
                    al_put(maps:get("blk", Ref, nil), Bn, Nb),
                    "defm",
                    Dm1,
                    "uc",
                    al_car(U1),
                    "useb",
                    al_cdr(U1)
                ]
            )
    end.

xa_be_leaf_rw_repl_is(Is, Old, New, Acc) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> nil;
        false -> case (al_car(Is) =:= Old) of
            true -> xa_append_fast(lists:reverse(al_cons(New, Acc)), al_cdr(Is));
            false -> xa_be_leaf_rw_repl_is(al_cdr(Is), Old, New, al_cons(al_car(Is), Acc))
        end
    end.

%% Replace instruction old (by identity) with a list of instructions news in block bn of ref.
xa_be_leaf_rw_repl_inst_many(Ref, Bn, Old, News) ->
    B = xa_be_leaf_rw_blk(Ref, Bn),
    Nb = xa_be_leaf_rb_mk(
        Bn,
        xa_be_leaf_rb_params(B),
        xa_be_leaf_rw_repl_is_many(xa_be_leaf_rb_insts(B), Old, News, nil),
        xa_be_leaf_rb_term(B),
        xa_be_leaf_rb_attrs(B)
    ),
    Dm1 = xa_be_leaf_rw_idx_defs_is(
        xa_be_leaf_rw_idx_defs_ds(maps:get("defm", Ref, nil), Bn, Old, xa_air_inst_dsts(Old), nil),
        Bn,
        News,
        true
    ),
    U1 = xa_be_leaf_rw_idx_insts_u(
        xa_be_leaf_rw_idx_ops(
            al_cons(maps:get("uc", Ref, nil), maps:get("useb", Ref, nil)),
            Bn,
            xa_air_inst_args(Old),
            -1
        ),
        Bn,
        News,
        1
    ),
    xa_be_leaf_iv_puts(
        Ref,
        [
            "blk",
            al_put(maps:get("blk", Ref, nil), Bn, Nb),
            "defm",
            Dm1,
            "uc",
            al_car(U1),
            "useb",
            al_cdr(U1)
        ]
    ).

xa_be_leaf_rw_repl_is_many(Is, Old, News, Acc) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Is) =:= Old) of
            true -> xa_rev_prepend(Acc, xa_append_fast(News, al_cdr(Is)));
            false -> xa_be_leaf_rw_repl_is_many(al_cdr(Is), Old, News, al_cons(al_car(Is), Acc))
        end
    end.

%% Replace the terminator of block bn.
xa_be_leaf_rw_set_term(Ref, Bn, Tm) ->
    B = xa_be_leaf_rw_blk(Ref, Bn),
    xa_be_leaf_rw_put_blk(
        Ref,
        xa_be_leaf_rb_mk(Bn, xa_be_leaf_rb_params(B), xa_be_leaf_rb_insts(B), Tm, xa_be_leaf_rb_attrs(B))
    ).

%% Every reference `(pblk slot args)` to block nm from terminators of ref, in block order: avoids an `order` scan when
%% nm has 0 or 1 distinct predecessor via `preds[nm]` (scanned predecessor terminators and returned edges still cost
%% work), and scans `order` (O(V)) when nm has >= 2 distinct predecessor blocks to preserve block order.
xa_be_leaf_rw_refs_to(Ref, Nm) ->
    Pr = maps:get("preds", Ref, nil),
    Pm = case maps:is_key(Nm, Pr) of
        true -> maps:get(Nm, Pr, nil);
        false -> nil
    end,
    case (Pm =:= nil orelse Pm =:= []) of
        true -> nil;
        false -> case (al_len(Pm) =:= 1) of
            true -> xa_be_leaf_rw_refs_to_blks(Ref, maps:keys(Pm), Nm, nil);
            false -> xa_be_leaf_rw_refs_to_in(Ref, maps:get("order", Ref, nil), Pm, Nm, nil)
        end
    end.

xa_be_leaf_rw_refs_to_blks(Ref, Names, Nm, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_be_leaf_rw_refs_to_blks(
                Ref,
                al_cdr(Names),
                Nm,
                xa_be_leaf_rw_refs_match(
                    al_car(Names),
                    xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(Ref, al_car(Names)))),
                    Nm,
                    Acc
                )
            )
    end.

xa_be_leaf_rw_refs_to_in(Ref, Names, Pm, Nm, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false -> case maps:is_key(al_car(Names), Pm) of
            true -> xa_be_leaf_rw_refs_to_in(
                Ref,
                al_cdr(Names),
                Pm,
                Nm,
                xa_be_leaf_rw_refs_match(
                    al_car(Names),
                    xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(Ref, al_car(Names)))),
                    Nm,
                    Acc
                )
            );
            false -> xa_be_leaf_rw_refs_to_in(Ref, al_cdr(Names), Pm, Nm, Acc)
        end
    end.

xa_be_leaf_rw_refs_match(Pb, Rs, Nm, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> Acc;
        false -> case (al_nth(1, al_car(Rs)) =:= Nm) of
            true -> xa_be_leaf_rw_refs_match(
                Pb,
                al_cdr(Rs),
                Nm,
                al_cons([Pb, al_nth(0, al_car(Rs)), al_nth(2, al_car(Rs))], Acc)
            );
            false -> xa_be_leaf_rw_refs_match(Pb, al_cdr(Rs), Nm, Acc)
        end
    end.

%% True when block attrs carry `cold`.
xa_be_leaf_rw_cold_p(B) ->
    xa_air_v_has_attr_p(xa_be_leaf_rb_attrs(B), "cold").

%% Terminator opcode string of block b.
xa_be_leaf_rw_top(B) ->
    al_str(xa_air_term_op(xa_be_leaf_rb_term(B))).

%% True when the cached interval analysis of ref (possibly older than ref) holds a type for name nm: such a name may
%% carry a stale interval there, so `xa-be-leaf-rw-fresh` never reuses it.
xa_be_leaf_rw_an_knows_p(Ref, Nm) ->
    An = maps:get("an", Ref, nil),
    (is_map(An) andalso
        is_map(maps:get("cfg", An, nil)) andalso
        is_map(maps:get("ty", maps:get("cfg", An, nil), nil)) andalso
        maps:is_key(Nm, maps:get("ty", maps:get("cfg", An, nil), nil))).

%% Fresh SSA/block name derived from base that is unused in ref; returns `(name . ref)`.
xa_be_leaf_rw_fresh(Ref, Base) ->
    K = maps:get("fresh", Ref, nil),
    Nm = (Base ++ "__lf" ++ al_str(K)),
    case (al_truthy(xa_be_leaf_rw_blk(Ref, Nm)) orelse
        al_truthy(xa_be_leaf_rw_def(Ref, Nm)) orelse
        (xa_be_leaf_rw_nuses(Ref, Nm) > 0) orelse
        al_truthy(xa_be_leaf_rw_an_knows_p(Ref, Nm))) of
        true -> xa_be_leaf_rw_fresh(al_put(Ref, "fresh", al_wrap((K + 1))), Base);
        false -> al_cons(Nm, al_put(Ref, "fresh", al_wrap((K + 1))))
    end.

%% Retarget slot `slot` of the terminator of block pb to block name tgt (keeping its arguments).
xa_be_leaf_rw_retarget(Ref, Pb, Slot, Tgt) ->
    Tm = xa_be_leaf_rb_term(xa_be_leaf_rw_blk(Ref, Pb)),
    Op = al_str(xa_air_term_op(Tm)),
    Ta = xa_air_term_args(Tm),
    xa_be_leaf_rw_set_term(
        Ref,
        Pb,
        xa_air_mk_term(
            xa_air_term_op(Tm),
            case (Op =:= "jump") of
                true -> [xa_be_leaf_rw_rename_bref(al_car(Ta), Tgt)];
                false -> case (Op =:= "br") of
                    true -> [
                        al_car(Ta),
                        case (Slot =:= 1) of
                            true -> xa_be_leaf_rw_rename_bref(al_nth(1, Ta), Tgt);
                            false -> al_nth(1, Ta)
                        end,
                        case (Slot =:= 2) of
                            true -> xa_be_leaf_rw_rename_bref(al_nth(2, Ta), Tgt);
                            false -> al_nth(2, Ta)
                        end
                    ];
                    false -> al_cons(al_car(Ta), xa_be_leaf_rw_retarget_sw(al_cdr(Ta), 3, Slot, Tgt))
                end
            end,
            xa_air_term_src(Tm),
            xa_air_term_attrs(Tm)
        )
    ).

xa_be_leaf_rw_rename_bref(R, Tgt) ->
    ['blk-ref', Tgt, al_nth(2, R)].

xa_be_leaf_rw_retarget_sw(Os, K, Slot, Tgt) ->
    xa_be_leaf_rw_retarget_sw_acc(Os, K, Slot, Tgt, nil).

xa_be_leaf_rw_retarget_sw_acc(Os, K, Slot, Tgt, Acc) ->
    case (Os =:= nil orelse Os =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_car(Os)) andalso (al_car(al_car(Os)) =:= 'blk-ref')) of
            true -> xa_be_leaf_rw_retarget_sw_acc(
                al_cdr(Os),
                al_wrap((K + 1)),
                Slot,
                Tgt,
                al_cons(case (K =:= Slot) of
                    true -> xa_be_leaf_rw_rename_bref(al_car(Os), Tgt);
                    false -> al_car(Os)
                end, Acc)
            );
            false -> case (al_pairp(al_car(Os)) andalso (al_car(al_car(Os)) =:= 'sw-arm')) of
                true -> xa_be_leaf_rw_retarget_sw_acc(
                    al_cdr(Os),
                    al_wrap((K + 1)),
                    Slot,
                    Tgt,
                    al_cons(case (K =:= Slot) of
                        true -> ['sw-arm', al_nth(1, al_car(Os)), xa_be_leaf_rw_rename_bref(al_nth(2, al_car(Os)), Tgt)];
                        false -> al_car(Os)
                    end, Acc)
                );
                false -> xa_be_leaf_rw_retarget_sw_acc(al_cdr(Os), K, Slot, Tgt, al_cons(al_car(Os), Acc))
            end
        end
    end.

%% Remove every block not reachable from entry in the current ref structurally (logged as `('prune blk)`).
xa_be_leaf_rw_prune(Ref) ->
    Seen = xa_be_leaf_rw_reach(Ref, [al_car(maps:get("order", Ref, nil))], #{}),
    Dead = xa_be_leaf_rw_unseen(maps:get("order", Ref, nil), Seen, nil),
    xa_be_leaf_rw_rm_blks(Ref, Dead).

xa_be_leaf_rw_reach(Ref, Wl, Seen) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Seen;
        false -> case maps:is_key(al_car(Wl), Seen) of
            true -> xa_be_leaf_rw_reach(Ref, al_cdr(Wl), Seen);
            false -> xa_be_leaf_rw_reach(
                Ref,
                xa_be_leaf_rw_ref_names(
                    xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(Ref, al_car(Wl)))),
                    al_cdr(Wl)
                ),
                al_put(Seen, al_car(Wl), true)
            )
        end
    end.

xa_be_leaf_rw_ref_names(Rs, Acc) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> Acc;
        false -> xa_be_leaf_rw_ref_names(al_cdr(Rs), al_cons(al_nth(1, al_car(Rs)), Acc))
    end.

xa_be_leaf_rw_unseen(Names, Seen, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false -> case maps:is_key(al_car(Names), Seen) of
            true -> xa_be_leaf_rw_unseen(al_cdr(Names), Seen, Acc);
            false -> xa_be_leaf_rw_unseen(al_cdr(Names), Seen, al_cons(al_car(Names), Acc))
        end
    end.

xa_be_leaf_rw_rm_blks(Ref, Dead) ->
    case (Dead =:= nil orelse Dead =:= []) of
        true -> Ref;
        false ->
            Dm = xa_be_leaf_rw_set_add(#{}, Dead),
            xa_be_leaf_rw_rm_blks_log(
                al_put(xa_be_leaf_rw_del_blks(Ref, Dead), "order", xa_be_leaf_rw_unseen(maps:get("order", Ref, nil), Dm, nil)),
                Dead
            )
    end.

xa_be_leaf_rw_del_blks(Ref, Dead) ->
    case (Dead =:= nil orelse Dead =:= []) of
        true -> Ref;
        false -> xa_be_leaf_rw_del_blks(xa_be_leaf_rw_del_blk(Ref, al_car(Dead)), al_cdr(Dead))
    end.

xa_be_leaf_rw_rm_blks_log(Ref, Dead) ->
    case (Dead =:= nil orelse Dead =:= []) of
        true -> Ref;
        false -> xa_be_leaf_rw_rm_blks_log(xa_be_leaf_rw_log(Ref, [prune, al_car(Dead)]), al_cdr(Dead))
    end.

xa_be_leaf_rw_list_rm(Xs, X) ->
    xa_be_leaf_rw_list_rm_acc(Xs, X, nil).

xa_be_leaf_rw_list_rm_acc(Xs, X, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Xs) =:= X) of
            true -> xa_rev_prepend(Acc, al_cdr(Xs));
            false -> xa_be_leaf_rw_list_rm_acc(al_cdr(Xs), X, al_cons(al_car(Xs), Acc))
        end
    end.

%% Positive whitelist PRE_OPS (Section 3.5); every other opcode is NON_PRE.
xa_be_leaf_rw_pre_op_p(Op) ->
    xa_set_has(
        Op,
        " h.refine l.val.bits l.fix.word l.add l.sub l.mul l.and l.or l.xor l.not l.neg l.shl l.shr l.sar l.rotr32 l.bswap l.clz l.ctz l.umulh l.mulh l.add.c l.sub.c l.add.ovf l.sub.ovf l.mul.ovf l.eq l.ne l.lt l.le l.gt l.ge l.ult l.ule l.ugt l.uge l.sext l.zext l.trunc l.select l.i64.to.ptr "
    ).

%% True when instruction ins is in PRE_OPS: `h.const` only for an in-range `imm-i` (signed 61-bit) or `imm-nil`
%% (NEVER `imm-data`, an out-of-range BigInt, or an uncanonicalized `imm-t`).
xa_be_leaf_rw_pre_inst_p(Ins) ->
    Op = xa_be_leaf_rw_op(Ins),
    A = xa_air_inst_args(Ins),
    case (Op =:= "h.const") of
        true ->
            case (is_list(A) andalso A =/= []) of
                true ->
                    case al_pairp(al_car(A)) of
                        true ->
                            case case (al_car(al_car(A)) =:= 'imm-i') of
                                true ->
                                    xa_be_leaf_iv_fix_p(al_nth(1, al_car(A)));
                                false -> nil
                            end of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    (al_car(al_car(A)) =:= 'imm-nil')
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> xa_be_leaf_rw_pre_op_p(Op)
    end.

%% True when ins is a pure immutable module BigInt constant `(h.const (data sym))` with `sym` in `bigs`.
xa_be_leaf_rw_pre_big_p(Ref, Ins) ->
    Bigs = maps:get("bigs", Ref, nil),
    A = xa_air_inst_args(Ins),
    (is_map(Bigs) andalso
        (al_len(Bigs) > 0) andalso
        (xa_be_leaf_rw_op(Ins) =:= "h.const") andalso
        (is_list(A) andalso A =/= []) andalso
        al_pairp(al_car(A)) andalso
        (al_car(al_car(A)) =:= 'imm-data') andalso
        maps:is_key(al_str(al_nth(1, al_car(A))), Bigs)).

%% True when ins is a pure immutable `.rodata` LUT constant `(h.const (data sym))` with `sym` in `ro`.
xa_be_leaf_rw_pre_ro_p(Ref, Ins) ->
    Ro = maps:get("ro", Ref, nil),
    case (not (Ro =:= nil orelse Ro =:= [])) of
        true ->
            case (xa_be_leaf_rw_op(Ins) =:= "h.const") of
                true ->
                    begin
                        A = xa_air_inst_args(Ins),
                        ((is_list(A) andalso A =/= []) andalso
                            al_pairp(al_car(A)) andalso
                            (al_car(al_car(A)) =:= 'imm-data') andalso
                            maps:is_key(al_str(al_nth(1, al_car(A))), Ro))
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when ins is a strict-PRE replayable private-stack (`l.alloca`) integer memory op with statically constant
%% offset (`l.alloca`, base+disp `l.load`/`l.store`, or constant-index `l.loadx`/`l.storex`), matching MIR's
%% independent `xa-be-leaf-pre-prov-mem-p` (zero caller memory, zero FP ops/flags, zero dynamic index).
xa_be_leaf_rw_pre_mem_p(Ref, An, Bn, Ins) ->
    case (An =:= fail) of
        true -> nil;
        false ->
            Op = xa_be_leaf_rw_op(Ins),
            A0 = xa_be_leaf_rw_arg(Ins, 0),
            Ity = case (is_list(A0) andalso A0 =/= []) of
                true ->
                    case (al_car(A0) =:= 'imm-type') of
                        true ->
                            begin
                                Ty = al_str(al_nth(1, A0)),
                                ((Ty =:= "i8") orelse (Ty =:= "i16") orelse (Ty =:= "i32") orelse (Ty =:= "i64"))
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            case (Op =:= "l.alloca") of
                true -> case al_truthy(maps:get("has-alloca", Ref, nil)) of
                    true ->
                        ((xa_be_leaf_rw_dty(Ins) =:= "ptr") andalso
                            (is_list(A0) andalso A0 =/= []) andalso
                            (al_car(A0) =:= 'imm-i') andalso
                            is_number(al_nth(1, A0)) andalso
                            (not is_float(al_nth(1, A0))) andalso
                            (al_nth(1, A0) >= 1) andalso
                            (al_nth(1, A0) =< 2048));
                    false -> nil
                end;
                false -> case ((Op =:= "l.load") orelse (Op =:= "l.store")) of
                    true -> case al_truthy(maps:get("has-alloca", Ref, nil)) of
                        true ->
                            case al_truthy(Ity) of true -> xa_be_leaf_ub_alloca_mem_ok_p(Ref, An, Bn, Ins); false -> nil end;
                        false -> nil
                    end;
                    false -> case ((Op =:= "l.loadx") orelse (Op =:= "l.storex")) of
                        true -> case al_truthy(maps:get("has-alloca", Ref, nil)) of
                            true ->
                                case al_truthy(Ity) of
                                    true ->
                                        case al_truthy(begin
                                            Idx = xa_be_leaf_rw_arg(Ins, 2),
                                            ((is_list(Idx) andalso Idx =/= []) andalso (al_car(Idx) =:= 'imm-i'))
                                        end) of
                                            true ->
                                                xa_be_leaf_ub_alloca_mem_ok_p(Ref, An, Bn, Ins);
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end
    end.

%% True when ins is a read-only integer load (`i8`/`i16`/`i32`/`i64`, never FP, never stores) from `ptr-raw`,
%% bounds-proven `.rodata`, or bounds-proven `l.alloca`: replayable strictly ahead of per-site `R8e` cold-error
%% bailouts (never ahead of strict `R6`/`R8`/`R9g` bailouts).
xa_be_leaf_rw_ro_load_p(Ref, An, Bn, Ins) ->
    Op = xa_be_leaf_rw_op(Ins),
    A0 = xa_be_leaf_rw_arg(Ins, 0),
    case ((Op =:= "l.load") orelse (Op =:= "l.loadx")) of
        true ->
            case (is_list(A0) andalso A0 =/= []) of
                true ->
                    case (al_car(A0) =:= 'imm-type') of
                        true ->
                            case al_truthy(begin
                                Ty = al_str(al_nth(1, A0)),
                                ((Ty =:= "i8") orelse (Ty =:= "i16") orelse (Ty =:= "i32") orelse (Ty =:= "i64"))
                            end) of
                                true ->
                                    case xa_be_leaf_ub_ptr_p(Ref, xa_be_leaf_rw_arg(Ins, 1)) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            case case (not (An =:= fail)) of
                                                true ->
                                                    case (not al_null(maps:get("ro", Ref, nil))) of
                                                        true ->
                                                            xa_be_leaf_ub_ro_val_p(Ref, An, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 1)));
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end of
                                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                _ ->
                                                    case (not (An =:= fail)) of
                                                        true ->
                                                            case al_truthy(maps:get("has-alloca", Ref, nil)) of
                                                                true ->
                                                                    xa_be_leaf_ub_alloca_mem_ok_p(Ref, An, Bn, Ins);
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end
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

%% True when block b contains a NON_PRE instruction under `ref` (divisions are NON_PRE here; read-only module
%% BigInt and `.rodata` LUT constants are side-effect-free in PRE).
xa_be_leaf_rw_nonpre_blk_ref_p(Ref, B) ->
    xa_be_leaf_rw_any_nonpre_ref_p(Ref, xa_be_leaf_rb_insts(B)).

xa_be_leaf_rw_any_nonpre_ref_p(Ref, Is) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> nil;
        false -> case (al_truthy(xa_be_leaf_rw_pre_inst_p(al_car(Is))) orelse
            al_truthy(xa_be_leaf_rw_pre_big_p(Ref, al_car(Is))) orelse
            al_truthy(xa_be_leaf_rw_pre_ro_p(Ref, al_car(Is)))) of
            true -> xa_be_leaf_rw_any_nonpre_ref_p(Ref, al_cdr(Is));
            false -> true
        end
    end.

%% True when block bn contains a NON_PRE instruction under analysis an: a 64-bit integer division (`l.sdiv`/`l.srem`/
%% `l.udiv`/`l.urem`) is replayable in PRE ONLY when it already has a re-derived W1/W2 nonzero divisor witness
%% (every idiv is either guarded or has a proven non-INT64_MIN dividend, and the MIR re-verifies every division `#DE`-free);
%% proven private `l.alloca` and immutable `.rodata` LUT accesses are also replayable in PRE.
xa_be_leaf_rw_nonpre_blk_at_p(Ref, An, Bn, B) ->
    xa_be_leaf_rw_any_nonpre_at_p(Ref, An, Bn, xa_be_leaf_rb_insts(B)).

xa_be_leaf_rw_any_nonpre_at_p(Ref, An, Bn, Is) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> nil;
        false -> case (al_truthy(xa_be_leaf_rw_pre_inst_p(al_car(Is))) orelse
            al_truthy(xa_be_leaf_rw_pre_big_p(Ref, al_car(Is))) orelse
            al_truthy(xa_be_leaf_rw_pre_ro_p(Ref, al_car(Is))) orelse
            al_truthy(xa_be_leaf_rw_pre_mem_p(Ref, An, Bn, al_car(Is)))) of
            true -> xa_be_leaf_rw_any_nonpre_at_p(Ref, An, Bn, al_cdr(Is));
            false -> case ((not (An =:= fail)) andalso (not al_null(xa_be_leaf_rw_div_wit(Ref, An, Bn, al_car(Is))))) of
                true -> xa_be_leaf_rw_any_nonpre_at_p(Ref, An, Bn, al_cdr(Is));
                false -> true
            end
        end
    end.

%% Indexed variant of `nonpre-blk-at-p` (`wr-p = t` also permits read-only integer foreign loads for `R8e`).
xa_be_leaf_rw_any_nonpre_wm_p(Ref, An, Wm, WrP, Bn, Is) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> nil;
        false -> case (al_truthy(xa_be_leaf_rw_pre_inst_p(al_car(Is))) orelse
            al_truthy(xa_be_leaf_rw_pre_big_p(Ref, al_car(Is))) orelse
            al_truthy(xa_be_leaf_rw_pre_ro_p(Ref, al_car(Is))) orelse
            al_truthy(xa_be_leaf_rw_pre_mem_p(Ref, An, Bn, al_car(Is))) orelse
            (al_truthy(WrP) andalso al_truthy(xa_be_leaf_rw_ro_load_p(Ref, An, Bn, al_car(Is))))) of
            true -> xa_be_leaf_rw_any_nonpre_wm_p(Ref, An, Wm, WrP, Bn, al_cdr(Is));
            false -> case ((not (An =:= fail)) andalso
                (not al_null(xa_be_leaf_rw_div_wit_wm(Ref, An, Wm, Bn, al_car(Is))))) of
                true -> xa_be_leaf_rw_any_nonpre_wm_p(Ref, An, Wm, WrP, Bn, al_cdr(Is));
                false -> true
            end
        end
    end.

%% True when any instruction of ref is a 64-bit integer division (`l.sdiv`/`l.srem`/`l.udiv`/`l.urem`).
xa_be_leaf_rw_has_div_p(Ref) ->
    xa_be_leaf_rw_has_div_ns(Ref, maps:get("order", Ref, nil)).

xa_be_leaf_rw_has_div_ns(Ref, Ns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_leaf_rw_has_div_is(xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(Ref, al_car(Ns))))) of
            true -> true;
            false -> xa_be_leaf_rw_has_div_ns(Ref, al_cdr(Ns))
        end
    end.

xa_be_leaf_rw_has_div_is(Is) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            O = xa_be_leaf_rw_op(al_car(Is)),
            ((O =:= "l.sdiv") orelse (O =:= "l.srem") orelse (O =:= "l.udiv") orelse (O =:= "l.urem"))
        end) of
            true -> true;
            false -> xa_be_leaf_rw_has_div_is(al_cdr(Is))
        end
    end.

%% Incremental use-count map `ssa-name -> count` across all instructions and terminators of ref (O(1) lookup).
xa_be_leaf_rw_use_counts(Ref) ->
    maps:get("uc", Ref, nil).

%% Incremental incoming CFG reference count map `blk-name -> count` across all terminators of ref (O(1) lookup).
xa_be_leaf_rw_pred_counts(Ref) ->
    maps:get("pc", Ref, nil).

%% Conservative cached `touched-effect` map `(ref1 . tm)` (`wr-p = nil`: strict Theorem-2 PRE; `wr-p = t`: read-only
%% `wr-touched` for `R8e` terminal cold-error outlining, permitting read-only integer foreign loads).
xa_be_leaf_rw_touched_core(Ref, WrP) ->
    case ((not al_truthy(WrP)) andalso (not al_null(maps:get("tch", Ref, nil)))) of
        true -> al_cons(Ref, maps:get("tch", Ref, nil));
        false ->
            DivP = xa_be_leaf_rw_has_div_p(Ref),
            NeedAn = case DivP of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case maps:get("has-alloca", Ref, nil) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            (not al_null(maps:get("ro", Ref, nil)))
                    end
            end,
            Ra = case al_truthy(NeedAn) of
                true -> xa_be_leaf_rw_an(Ref);
                false -> [Ref]
            end,
            Ref1 = al_car(Ra),
            An = al_cdr(Ra),
            Wm = case (al_truthy(DivP) andalso (not (An =:= fail))) of
                true -> xa_be_leaf_rw_w2_index(Ref1, An);
                false -> nil
            end,
            Seed = xa_be_leaf_rw_touched_seed(Ref1, An, Wm, WrP, maps:get("order", Ref1, nil), #{}, nil),
            Tm = xa_be_leaf_rw_touched_bfs(Ref1, al_cdr(Seed), al_car(Seed)),
            al_cons(case al_truthy(WrP) of
    true -> Ref1;
    false -> al_put(al_put(Ref1, "tch", Tm), "tch-stale", nil)
end, Tm)
    end.

xa_be_leaf_rw_touched_res(Ref) ->
    xa_be_leaf_rw_touched_core(Ref, nil).

xa_be_leaf_rw_touched(Ref) ->
    al_cdr(xa_be_leaf_rw_touched_core(Ref, nil)).

xa_be_leaf_rw_touched_seed(Ref, An, Wm, WrP, Ns, Tm, Wl) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> al_cons(Tm, Wl);
        false ->
            Bn = al_car(Ns),
            B = xa_be_leaf_rw_blk(Ref, Bn),
            Np = case al_truthy(WrP) of
                true -> xa_be_leaf_rw_any_nonpre_wm_p(Ref, An, Wm, true, Bn, xa_be_leaf_rb_insts(B));
                false -> case (An =:= nil orelse An =:= []) of
                    true -> xa_be_leaf_rw_nonpre_blk_ref_p(Ref, B);
                    false -> xa_be_leaf_rw_any_nonpre_wm_p(Ref, An, Wm, nil, Bn, xa_be_leaf_rb_insts(B))
                end
            end,
            case al_truthy(Np) of
                true ->
                    St = xa_be_leaf_rw_push_succs(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(B)), Tm, Wl),
                    xa_be_leaf_rw_touched_seed(Ref, An, Wm, WrP, al_cdr(Ns), al_car(St), al_cdr(St));
                false -> xa_be_leaf_rw_touched_seed(Ref, An, Wm, WrP, al_cdr(Ns), Tm, Wl)
            end
    end.

xa_be_leaf_rw_touched_bfs(Ref, Wl, Tm) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Tm;
        false ->
            B = xa_be_leaf_rw_blk(Ref, al_car(Wl)),
            St = case al_truthy(B) of
                true -> xa_be_leaf_rw_push_succs(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(B)), Tm, al_cdr(Wl));
                false -> al_cons(Tm, al_cdr(Wl))
            end,
            xa_be_leaf_rw_touched_bfs(Ref, al_cdr(St), al_car(St))
    end.

xa_be_leaf_rw_push_succs(Rs, Tm, Wl) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> al_cons(Tm, Wl);
        false ->
            T0 = al_nth(1, al_car(Rs)),
            case maps:is_key(T0, Tm) of
                true -> xa_be_leaf_rw_push_succs(al_cdr(Rs), Tm, Wl);
                false -> xa_be_leaf_rw_push_succs(al_cdr(Rs), al_put(Tm, T0, true), al_cons(T0, Wl))
            end
    end.

%% True when a `(trap "leaf_bail")` terminator tm is in its canonical form (kind operand only, no extra operands).
xa_be_leaf_rw_bail_term_p(Tm) ->
    ((al_str(xa_air_term_op(Tm)) =:= "trap") andalso
        (xa_air_v_trap_kind_norm(al_car(xa_air_term_args(Tm))) =:= "leaf_bail") andalso
        al_null(al_cdr(xa_air_term_args(Tm)))).

%% The canonical bailout terminator.
xa_be_leaf_rw_bail_term() ->
    xa_air_mk_term("trap", [['imm-str', "leaf_bail"]], nil, nil).

%% Rename every destination and block parameter of block b with suffix sfx, returning the renamed block.
xa_be_leaf_rw_rename_blk(B, Sfx) ->
    Names = xa_append_fast(
        xa_be_x64_leaf_names(xa_be_leaf_rb_params(B), nil),
        xa_be_leaf_rw_blk_dsts(xa_be_leaf_rb_insts(B), nil)
    ),
    B1 = xa_be_leaf_rb_mk(
        (xa_be_leaf_rb_name(B) ++ Sfx),
        xa_be_leaf_rw_rename_ps(xa_be_leaf_rb_params(B), Sfx),
        xa_be_leaf_rw_rename_is(xa_be_leaf_rb_insts(B), Sfx),
        xa_be_leaf_rb_term(B),
        xa_be_leaf_rb_attrs(B)
    ),
    xa_be_leaf_rw_rename_uses(B1, Names, Sfx).

xa_be_leaf_rw_blk_dsts(Is, Acc) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_be_leaf_rw_blk_dsts(
                al_cdr(Is),
                xa_rev_prepend(xa_be_x64_leaf_names(xa_air_inst_dsts(al_car(Is)), nil), Acc)
            )
    end.

xa_be_leaf_rw_rename_ps(Ps, Sfx) ->
    xa_be_leaf_rw_rename_ps_acc(Ps, Sfx, nil).

xa_be_leaf_rw_rename_ps_acc(Ps, Sfx, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_be_leaf_rw_rename_ps_acc(
                al_cdr(Ps),
                Sfx,
                al_cons(al_cons((al_car(al_car(Ps)) ++ Sfx), al_cdr(al_car(Ps))), Acc)
            )
    end.

xa_be_leaf_rw_rename_is(Is, Sfx) ->
    xa_be_leaf_rw_rename_is_acc(Is, Sfx, nil).

xa_be_leaf_rw_rename_is_acc(Is, Sfx, Acc) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_be_leaf_rw_rename_is_acc(
                al_cdr(Is),
                Sfx,
                al_cons(xa_air_mk_inst(
                    xa_be_leaf_rw_rename_ps(xa_air_inst_dsts(al_car(Is)), Sfx),
                    xa_air_inst_op(al_car(Is)),
                    xa_air_inst_args(al_car(Is)),
                    xa_air_inst_facts(al_car(Is)),
                    xa_air_inst_src(al_car(Is)),
                    xa_air_inst_attrs(al_car(Is))
                ), Acc)
            )
    end.

xa_be_leaf_rw_rename_uses(B, Names, Sfx) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> B;
        false ->
            O = [var, (al_car(Names) ++ Sfx)],
            xa_be_leaf_rw_rename_uses(
                xa_be_leaf_rb_mk(
                    xa_be_leaf_rb_name(B),
                    xa_be_leaf_rb_params(B),
                    xa_be_leaf_rw_subst_is(xa_be_leaf_rb_insts(B), al_car(Names), O, nil),
                    xa_be_leaf_rw_subst_term(xa_be_leaf_rb_term(B), al_car(Names), O),
                    xa_be_leaf_rb_attrs(B)
                ),
                al_cdr(Names),
                Sfx
            )
    end.

%% True when SSA name nm is never read outside block bn (O(1) via incremental `useb` index: dead when absent from
%% `useb`, or strictly local when `useb[nm]` has exactly one entry, `bn`).
xa_be_leaf_rw_local_name_p(Ub, Bn, Nm) ->
    Bm = case maps:is_key(Nm, Ub) of
        true -> maps:get(Nm, Ub, nil);
        false -> nil
    end,
    ((Bm =:= nil orelse Bm =:= []) orelse ((al_len(Bm) =:= 1) andalso maps:is_key(Bn, Bm))).

xa_be_leaf_rw_local_names_p(Ref, Bn, Names) ->
    xa_be_leaf_rw_local_names_ub(maps:get("useb", Ref, nil), Bn, Names).

xa_be_leaf_rw_local_names_ub(Ub, Bn, Names) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_leaf_rw_local_name_p(Ub, Bn, al_car(Names))) of
            true -> xa_be_leaf_rw_local_names_ub(Ub, Bn, al_cdr(Names));
            false -> nil
        end
    end.

%% True when no value defined in block b (parameter or destination) is read outside b (O(D) via O(1) `useb` lookups,
%% zero intermediate list allocation, and early exit on the first escaping def).
xa_be_leaf_rw_local_defs_p(Ref, B) ->
    Ub = maps:get("useb", Ref, nil),
    Bn = xa_be_leaf_rb_name(B),
    case al_truthy(xa_be_leaf_rw_local_ps_p(Ub, Bn, xa_be_leaf_rb_params(B))) of
        true ->
            xa_be_leaf_rw_local_is_p(Ub, Bn, xa_be_leaf_rb_insts(B));
        false -> nil
    end.

xa_be_leaf_rw_local_ps_p(Ub, Bn, Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_leaf_rw_local_name_p(Ub, Bn, xa_air_v_param_name(al_car(Ps)))) of
            true -> xa_be_leaf_rw_local_ps_p(Ub, Bn, al_cdr(Ps));
            false -> nil
        end
    end.

xa_be_leaf_rw_local_ds_p(Ub, Bn, Ds) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_leaf_rw_local_name_p(Ub, Bn, xa_air_v_dst_name(al_car(Ds)))) of
            true -> xa_be_leaf_rw_local_ds_p(Ub, Bn, al_cdr(Ds));
            false -> nil
        end
    end.

xa_be_leaf_rw_local_is_p(Ub, Bn, Is) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_leaf_rw_local_ds_p(Ub, Bn, xa_air_inst_dsts(al_car(Is)))) of
            true -> xa_be_leaf_rw_local_is_p(Ub, Bn, al_cdr(Is));
            false -> nil
        end
    end.

%% (R0) Split a shared `("cold")` block bn with multiple incoming references into one private copy per reference,
%% each repeating the original body exactly (SSA names suffixed `__e<k>`), placed at bn's position.
xa_be_leaf_rw_r0(Ref, Bn) ->
    B = xa_be_leaf_rw_blk(Ref, Bn),
    Rs = case al_truthy(B) of
        true -> xa_be_leaf_rw_refs_to(Ref, Bn);
        false -> nil
    end,
    case ((B =:= nil orelse B =:= []) orelse
        (not al_truthy(xa_be_leaf_rw_cold_p(B))) orelse
        (xa_list_len(Rs) < 2) orelse
        (Bn =:= al_car(maps:get("order", Ref, nil))) orelse
        (not al_truthy(xa_be_leaf_rw_local_defs_p(Ref, B)))) of
        true -> fail;
        false -> xa_be_leaf_rw_r0_copies(Ref, B, Rs, 0, nil)
    end.

xa_be_leaf_rw_r0_copies(Ref, B, Rs, K, Names) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true ->
            Ord = xa_be_leaf_rw_splice(maps:get("order", Ref, nil), xa_be_leaf_rb_name(B), lists:reverse(Names)),
            xa_be_leaf_rw_dirty(
                xa_be_leaf_rw_log(
                    al_put(xa_be_leaf_rw_del_blk(Ref, xa_be_leaf_rb_name(B)), "order", Ord),
                    [r0, xa_be_leaf_rb_name(B), lists:reverse(Names)]
                )
            );
        false ->
            Sfx = ("__e" ++ al_str(K)),
            C = xa_be_leaf_rw_rename_blk(B, Sfx),
            case al_truthy(xa_be_leaf_rw_blk(Ref, xa_be_leaf_rb_name(C))) of
                true -> fail;
                false ->
                    xa_be_leaf_rw_r0_copies(
                        xa_be_leaf_rw_retarget(
                            xa_be_leaf_rw_put_blk(Ref, C),
                            al_nth(0, al_car(Rs)),
                            al_nth(1, al_car(Rs)),
                            xa_be_leaf_rb_name(C)
                        ),
                        B,
                        al_cdr(Rs),
                        al_wrap((K + 1)),
                        al_cons(xa_be_leaf_rb_name(C), Names)
                    )
            end
    end.

xa_be_leaf_rw_splice(Order, Bn, Names) ->
    xa_be_leaf_rw_splice_acc(Order, Bn, Names, nil).

xa_be_leaf_rw_splice_acc(Order, Bn, Names, Acc) ->
    case (Order =:= nil orelse Order =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Order) =:= Bn) of
            true -> xa_rev_prepend(Acc, xa_append_fast(Names, al_cdr(Order)));
            false -> xa_be_leaf_rw_splice_acc(al_cdr(Order), Bn, Names, al_cons(al_car(Order), Acc))
        end
    end.

%% (R1) Fold the `br` of block bn to a `jump` on a b1 proved constant in the post-fixpoint of the CURRENT ref (or by a
%% dominating loop-versioning non-overflow sum bound for `p + i > 0`), then prune unreachable blocks via a CFG walk.
%% Keeps cached `an` valid within the current round (dead edges pruned) and clears cached `tch` so subsequent R8 sees
%% newly-untouched blocks immediately.
xa_be_leaf_rw_r1(Ref, Bn) ->
    Ra = xa_be_leaf_rw_an(Ref),
    Ref1 = al_car(Ra),
    An = al_cdr(Ra),
    B = xa_be_leaf_rw_blk(Ref1, Bn),
    Bi = case ((An =:= fail) orelse (B =:= nil orelse B =:= [])) of
        true -> nil;
        false -> xa_be_leaf_iv_bidx(An, Bn)
    end,
    D0 = case (al_truthy(Bi) andalso (xa_be_leaf_rw_top(B) =:= "br")) of
        true -> xa_be_leaf_iv_decision(An, Bi);
        false -> nil
    end,
    D = case ((D0 =:= nil orelse D0 =:= []) andalso
        al_truthy(Bi) andalso
        (xa_be_leaf_rw_top(B) =:= "br") andalso
        al_truthy(xa_be_leaf_rw_r1_dom_sum_p(Ref1, An, Bi, Bn, B))) of
        true -> '$alien:sym:true';
        false -> D0
    end,
    case (D =:= nil orelse D =:= []) of
        true -> fail;
        false ->
            Ta = xa_air_term_args(xa_be_leaf_rb_term(B)),
            Keep = case (D =:= '$alien:sym:true') of
                true -> al_nth(1, Ta);
                false -> al_nth(2, Ta)
            end,
            Tm = xa_air_mk_term(
                "jump",
                [Keep],
                xa_air_term_src(xa_be_leaf_rb_term(B)),
                xa_air_term_attrs(xa_be_leaf_rb_term(B))
            ),
            xa_be_leaf_iv_puts(
                xa_be_leaf_rw_prune(xa_be_leaf_rw_log(xa_be_leaf_rw_set_term(Ref1, Bn, Tm), [r1, Bn, D])),
                ["tch", nil, "tch-stale", nil]
            )
    end.

%% (R1b) Constant-BigInt comparison collapse at block hn: checks structural `H -> (F, C)` + `bigs` match FIRST
%% before computing/reading the post-fixpoint `an` to prove `Z(x) == true`.
xa_be_leaf_rw_r1b(Ref, Hn) ->
    Bigs = maps:get("bigs", Ref, nil),
    M = case (is_map(Bigs) andalso (al_len(Bigs) > 0)) of
        true -> xa_be_leaf_rw_r1b_match(Ref, Bigs, Hn);
        false -> nil
    end,
    case (M =:= nil orelse M =:= []) of
        true -> fail;
        false ->
            Ra = xa_be_leaf_rw_an(Ref),
            Ref1 = al_car(Ra),
            An = al_cdr(Ra),
            Xn = al_nth(3, M),
            case ((An =:= fail) orelse (not al_truthy(xa_be_leaf_iv_z(xa_be_leaf_rw_av(An, Hn, [var, Xn]))))) of
                true -> fail;
                false ->
                    Keep = al_nth(0, M),
                    Sw = al_nth(1, M),
                    Sym = al_nth(2, M),
                    R1 = xa_be_leaf_rw_set_term(Ref1, Hn, xa_air_mk_term("jump", [Keep], nil, nil)),
                    R2 = xa_be_leaf_rw_prune(R1),
                    R3 = xa_be_leaf_rw_sweep(R2, Sw),
                    xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(R3, [r1b, Hn, Sym]))
            end
    end.

%% True when every instruction in list is is pure.
xa_be_leaf_rw_all_pure_p(Is) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_leaf_rw_pure_p(al_car(Is))) of
            true -> xa_be_leaf_rw_all_pure_p(al_cdr(Is));
            false -> nil
        end
    end.

%% Exact boolean result of comparing any 61-bit fixnum `x in [-2^60, 2^60 - 1]` against exact BigInt B outside that range.
xa_be_leaf_rw_big_cmp_eval(Rtsym, Bval, Swapped) ->
    Bpos = (Bval > 1152921504606846975),
    case (Rtsym =:= "rt_b_num_eq") of
        true -> nil;
        false -> case ((Rtsym =:= "rt_b_lt") orelse (Rtsym =:= "rt_b_le")) of
            true -> case al_truthy(Swapped) of
                true -> (not al_truthy(Bpos));
                false -> Bpos
            end;
            false -> case ((Rtsym =:= "rt_b_gt") orelse (Rtsym =:= "rt_b_ge")) of
                true -> case al_truthy(Swapped) of
                    true -> Bpos;
                    false -> (not al_truthy(Bpos))
                end;
                false -> nil
            end
        end
    end.

%% Structural match of the R1b constant-BigInt comparison diamond headed by hn: `(keep-bref sweep-names sym xname)` or nil.
xa_be_leaf_rw_r1b_match(Ref, Bigs, Hn) ->
    Hb = xa_be_leaf_rw_blk(Ref, Hn),
    Ta = case (al_truthy(Hb) andalso (xa_be_leaf_rw_top(Hb) =:= "br")) of
        true -> xa_air_term_args(xa_be_leaf_rb_term(Hb));
        false -> nil
    end,
    C = case al_truthy(Ta) of
        true -> xa_be_leaf_rw_vname(al_car(Ta));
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
    case (not (al_truthy(C) andalso
        al_truthy(Fb) andalso
        al_truthy(Cb) andalso
        (not (Fn =:= Cn)) andalso
        al_null(al_nth(2, al_nth(1, Ta))) andalso
        al_null(al_nth(2, al_nth(2, Ta))) andalso
        al_truthy(xa_be_leaf_rw_cold_p(Cb)) andalso
        (xa_list_len(xa_be_leaf_rb_insts(Cb)) =:= 3) andalso
        al_truthy(xa_be_leaf_rw_single_entry_p(Ref, Fn, Hn, 1)) andalso
        al_truthy(xa_be_leaf_rw_single_entry_p(Ref, Cn, Hn, 2)) andalso
        al_truthy(xa_be_leaf_rw_all_pure_p(xa_be_leaf_rb_insts(Fb))) andalso
        al_truthy(xa_be_leaf_rw_local_defs_p(Ref, Fb)) andalso
        al_truthy(xa_be_leaf_rw_local_defs_p(Ref, Cb)))) of
        true -> nil;
        false ->
            Cis = xa_be_leaf_rb_insts(Cb),
            Ctm = xa_be_leaf_rb_term(Cb),
            Cta = case (xa_be_leaf_rw_top(Cb) =:= "br") of
                true -> xa_air_term_args(Ctm);
                false -> nil
            end,
            I0 = case al_truthy(Cta) of
                true -> al_nth(0, Cis);
                false -> nil
            end,
            I1 = case al_truthy(I0) of
                true -> al_nth(1, Cis);
                false -> nil
            end,
            I2 = case al_truthy(I0) of
                true -> al_nth(2, Cis);
                false -> nil
            end,
            Rts = case al_truthy(I0) of
                true -> xa_be_leaf_rw_rt_sym(I0);
                false -> ""
            end,
            COk = case al_truthy(I0) of
                true ->
                    case ((Rts =:= "rt_b_lt") orelse
                        (Rts =:= "rt_b_le") orelse
                        (Rts =:= "rt_b_gt") orelse
                        (Rts =:= "rt_b_ge") orelse
                        (Rts =:= "rt_b_num_eq")) of
                        true ->
                            case (xa_list_len(xa_air_inst_args(I0)) =:= 3) of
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
            end,
            A1 = case al_truthy(COk) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(I0, 1));
                false -> nil
            end,
            A2 = case al_truthy(COk) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(I0, 2));
                false -> nil
            end,
            K1 = case al_truthy(A1) of
                true -> xa_be_leaf_rw_r1b_big_sym(Ref, Bigs, A1);
                false -> nil
            end,
            K2 = case al_truthy(A2) of
                true -> xa_be_leaf_rw_r1b_big_sym(Ref, Bigs, A2);
                false -> nil
            end,
            Sw = case al_truthy(K1) of true -> (K2 =:= nil orelse K2 =:= []); false -> nil end,
            Kn = case (al_truthy(K2) andalso (K1 =:= nil orelse K1 =:= [])) of
                true -> A2;
                false -> case al_truthy(Sw) of
                    true -> A1;
                    false -> nil
                end
            end,
            Sym = case (al_truthy(K2) andalso (K1 =:= nil orelse K1 =:= [])) of
                true -> K2;
                false -> case al_truthy(Sw) of
                    true -> K1;
                    false -> nil
                end
            end,
            Xn = case (al_truthy(K2) andalso (K1 =:= nil orelse K1 =:= [])) of
                true -> A1;
                false -> case al_truthy(Sw) of
                    true -> A2;
                    false -> nil
                end
            end,
            Swp = case (al_truthy(Kn) andalso al_truthy(Xn) andalso (xa_be_leaf_rw_ty(Ref, Xn) =:= "val")) of
                true -> xa_be_leaf_rw_r1b_tag_chain(Ref, C, Kn);
                false -> nil
            end,
            case (Swp =:= nil orelse Swp =:= []) of
                true -> nil;
                false ->
                    [
                        case al_truthy(xa_be_leaf_rw_big_cmp_eval(Rts, maps:get(Sym, Bigs, nil), Sw)) of
                            true -> al_nth(1, Cta);
                            false -> al_nth(2, Cta)
                        end,
                        xa_append_fast(Swp, [Kn]),
                        Sym,
                        Xn
                    ]
            end
    end.

%% Immutable module BigInt symbol of `(h.const (data sym))` value vn when `bigs[sym]` is outside 61-bit fixnum range.
xa_be_leaf_rw_r1b_big_sym(Ref, Bigs, Vn) ->
    Hi = xa_be_leaf_rw_dop(Ref, Vn, "h.const"),
    A0 = case (al_truthy(Hi) andalso (xa_be_leaf_rw_dty(Hi) =:= "val")) of
        true -> xa_be_leaf_rw_arg(Hi, 0);
        false -> nil
    end,
    Sym = case ((is_list(A0) andalso A0 =/= []) andalso (al_car(A0) =:= 'imm-data')) of
        true -> al_str(al_nth(1, A0));
        false -> nil
    end,
    Bv = case (al_truthy(Sym) andalso maps:is_key(Sym, Bigs)) of
        true -> maps:get(Sym, Bigs, nil);
        false -> nil
    end,
    case (is_number(Bv) andalso (not is_float(Bv)) andalso (not al_truthy(xa_be_leaf_iv_fix_p(Bv)))) of
        true -> Sym;
        false -> nil
    end.

%% Verify `c = (l.eq (l.and (l.or _ wk | wk) 7) 0)` where `wk = (l.val.bits kn)`: returns dead chain names or nil.
xa_be_leaf_rw_r1b_tag_chain(Ref, C, Kn) ->
    Ci = xa_be_leaf_rw_dop(Ref, C, "l.eq"),
    Tv = case (Ci =:= nil orelse Ci =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ci, 1), 0)) of
            true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ci, 0));
            false -> case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ci, 0), 0)) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ci, 1));
                false -> nil
            end
        end
    end,
    Ti = xa_be_leaf_rw_dop(Ref, Tv, "l.and"),
    Mv = case (Ti =:= nil orelse Ti =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ti, 1), 7)) of
            true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ti, 0));
            false -> case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ti, 0), 7)) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ti, 1));
                false -> nil
            end
        end
    end,
    Oi = xa_be_leaf_rw_dop(Ref, Mv, "l.or"),
    Wk = case (al_truthy(Mv) andalso al_truthy(xa_be_leaf_rw_word_of_p(Ref, Mv, Kn))) of
        true -> Mv;
        false -> case (al_truthy(Oi) andalso
            al_truthy(xa_be_leaf_rw_word_of_p(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Oi, 0)), Kn))) of
            true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Oi, 0));
            false -> case (al_truthy(Oi) andalso
                al_truthy(xa_be_leaf_rw_word_of_p(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Oi, 1)), Kn))) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Oi, 1));
                false -> nil
            end
        end
    end,
    case al_truthy(Wk) of
        true -> [C, Tv, Mv, Wk];
        false -> nil
    end.

%% (R1bt) Constant-BigInt tag-6 non-fixnum branch fold at block hn: any `(br c T F)` where `c` is
%% `(l.eq (l.and (l.or _ wk | wk) 7) 0)` and `wk = (l.val.bits kn)` for an immutable out-of-fixnum module BigInt
%% constant `kn` (`bigs[sym]`) is unconditionally false (tag 6 sets bits 1..2), so `hn` folds to `(jump F)`.
xa_be_leaf_rw_r1bt(Ref, Hn) ->
    Bigs = maps:get("bigs", Ref, nil),
    Hb = case (is_map(Bigs) andalso (al_len(Bigs) > 0)) of
        true -> xa_be_leaf_rw_blk(Ref, Hn);
        false -> nil
    end,
    Ta = case (al_truthy(Hb) andalso (xa_be_leaf_rw_top(Hb) =:= "br")) of
        true -> xa_air_term_args(xa_be_leaf_rb_term(Hb));
        false -> nil
    end,
    C = case al_truthy(Ta) of
        true -> xa_be_leaf_rw_vname(al_car(Ta));
        false -> nil
    end,
    M = case al_truthy(C) of
        true -> xa_be_leaf_rw_r1bt_match(Ref, Bigs, C);
        false -> nil
    end,
    case (M =:= nil orelse M =:= []) of
        true -> fail;
        false ->
            R1 = xa_be_leaf_rw_set_term(Ref, Hn, xa_air_mk_term("jump", [al_nth(2, Ta)], nil, nil)),
            R2 = xa_be_leaf_rw_prune(R1),
            R3 = xa_be_leaf_rw_sweep(R2, al_cdr(M)),
            xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(R3, [r1bt, Hn, al_car(M)]))
    end.

xa_be_leaf_rw_r1bt_match(Ref, Bigs, C) ->
    Ci = xa_be_leaf_rw_dop(Ref, C, "l.eq"),
    Tv = case (Ci =:= nil orelse Ci =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ci, 1), 0)) of
            true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ci, 0));
            false -> case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ci, 0), 0)) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ci, 1));
                false -> nil
            end
        end
    end,
    Ti = xa_be_leaf_rw_dop(Ref, Tv, "l.and"),
    Mv = case (Ti =:= nil orelse Ti =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ti, 1), 7)) of
            true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ti, 0));
            false -> case al_truthy(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(Ti, 0), 7)) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ti, 1));
                false -> nil
            end
        end
    end,
    Oi = xa_be_leaf_rw_dop(Ref, Mv, "l.or"),
    Hit = case (Mv =:= nil orelse Mv =:= []) of
        true -> nil;
        false -> case al_truthy(xa_be_leaf_rw_r1bt_word(Ref, Bigs, Mv)) of
            true -> al_cons(Mv, xa_be_leaf_rw_r1bt_word(Ref, Bigs, Mv));
            false -> case (al_truthy(Oi) andalso
                al_truthy(xa_be_leaf_rw_r1bt_word(Ref, Bigs, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Oi, 0))))) of
                true -> al_cons(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Oi, 0)), xa_be_leaf_rw_r1bt_word(Ref, Bigs, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Oi, 0))));
                false -> case (al_truthy(Oi) andalso
                    al_truthy(xa_be_leaf_rw_r1bt_word(Ref, Bigs, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Oi, 1))))) of
                    true -> al_cons(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Oi, 1)), xa_be_leaf_rw_r1bt_word(Ref, Bigs, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Oi, 1))));
                    false -> nil
                end
            end
        end
    end,
    case al_truthy(Hit) of
        true -> [al_cdr(al_cdr(Hit)) | [C, Tv, Mv, al_car(Hit), al_car(al_cdr(Hit))]];
        false -> nil
    end.

xa_be_leaf_rw_r1bt_word(Ref, Bigs, W) ->
    Wi = xa_be_leaf_rw_dop(Ref, W, "l.val.bits"),
    Kn = case al_truthy(Wi) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Wi, 0));
        false -> nil
    end,
    Sym = case al_truthy(Kn) of
        true -> xa_be_leaf_rw_r1b_big_sym(Ref, Bigs, Kn);
        false -> nil
    end,
    case al_truthy(Sym) of
        true -> al_cons(Kn, Sym);
        false -> nil
    end.

%% (R2) Invariant I1 sandbox fold at the `br` of block bn: ONLY `(l.tc.load i64 sandbox) == 2 -> false` and
%% `!= 2 -> true` (never `== 0`, `== 3`, or a bare value use), deleting the compare and, when its only use was that
%% compare, the then-dead `l.tc.load`.
xa_be_leaf_rw_r2(Ref, Bn) ->
    B = xa_be_leaf_rw_blk(Ref, Bn),
    Ta = case (al_truthy(B) andalso (xa_be_leaf_rw_top(B) =:= "br")) of
        true -> xa_air_term_args(xa_be_leaf_rb_term(B));
        false -> nil
    end,
    Cn = case al_truthy(Ta) of
        true -> xa_be_leaf_rw_vname(al_car(Ta));
        false -> nil
    end,
    Ci = case al_truthy(Cn) of
        true -> xa_be_leaf_rw_dinst(Ref, Cn);
        false -> nil
    end,
    Cop = case al_truthy(Ci) of
        true -> xa_be_leaf_rw_op(Ci);
        false -> ""
    end,
    Tn = case al_truthy(Ci) of
        true -> xa_be_leaf_rw_sb_operand(Ref, Ci);
        false -> nil
    end,
    case ((Tn =:= nil orelse Tn =:= []) orelse
        (not ((Cop =:= "l.eq") orelse (Cop =:= "l.ne"))) orelse
        (not (xa_be_leaf_rw_nuses(Ref, Cn) =:= 1))) of
        true -> fail;
        false ->
            Keep = case (Cop =:= "l.eq") of
                true -> al_nth(2, Ta);
                false -> al_nth(1, Ta)
            end,
            R1 = xa_be_leaf_rw_set_term(
                Ref,
                Bn,
                xa_air_mk_term("jump", [Keep], xa_air_term_src(xa_be_leaf_rb_term(B)), nil)
            ),
            R2 = xa_be_leaf_rw_del_def(R1, Cn, r2),
            R3 = case (xa_be_leaf_rw_nuses(R2, Tn) =:= 0) of
                true -> xa_be_leaf_rw_del_def(R2, Tn, r2);
                false -> R2
            end,
            xa_be_leaf_rw_dirty(xa_be_leaf_rw_prune(xa_be_leaf_rw_log(R3, [r2, Bn])))
    end.

%% (R2z) Invariant I1 sandbox fold on a zext'd compare `z = (l.zext i64 (l.eq|l.ne (l.tc.load i64 sandbox) 2))`
%% (emitted by `-O2` loop versioning): `== 2 -> 0`, `!= 2 -> 1`, deleting z, the compare, and the then-dead `l.tc.load`.
xa_be_leaf_rw_r2z(Ref, Zn) ->
    Zi = xa_be_leaf_rw_dop(Ref, Zn, "l.zext"),
    Zas = case al_truthy(Zi) of
        true -> xa_air_inst_args(Zi);
        false -> nil
    end,
    Cn = case (al_truthy(Zi) andalso
        (xa_be_leaf_rw_dty(Zi) =:= "i64") andalso
        (xa_list_len(Zas) =:= 2) andalso
        al_pairp(al_car(Zas)) andalso
        (al_car(al_car(Zas)) =:= 'imm-type') andalso
        (al_str(al_nth(1, al_car(Zas))) =:= "i64")) of
        true -> xa_be_leaf_rw_vname(al_nth(1, Zas));
        false -> nil
    end,
    Ci = case al_truthy(Cn) of
        true -> xa_be_leaf_rw_dinst(Ref, Cn);
        false -> nil
    end,
    Cop = case al_truthy(Ci) of
        true -> xa_be_leaf_rw_op(Ci);
        false -> ""
    end,
    Tn = case al_truthy(Ci) of
        true -> xa_be_leaf_rw_sb_operand(Ref, Ci);
        false -> nil
    end,
    case ((Tn =:= nil orelse Tn =:= []) orelse
        (not ((Cop =:= "l.eq") orelse (Cop =:= "l.ne"))) orelse
        (not (xa_be_leaf_rw_nuses(Ref, Cn) =:= 1))) of
        true -> fail;
        false ->
            Imm = [
                'imm-i',
                case (Cop =:= "l.eq") of
                    true -> 0;
                    false -> 1
                end
            ],
            R1 = xa_be_leaf_rw_del_def(xa_be_leaf_rw_subst(Ref, Zn, Imm), Zn, r2),
            R2 = xa_be_leaf_rw_del_def(R1, Cn, r2),
            R3 = case (xa_be_leaf_rw_nuses(R2, Tn) =:= 0) of
                true -> xa_be_leaf_rw_del_def(R2, Tn, r2);
                false -> R2
            end,
            xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(R3, [r2z, Zn]))
    end.

%% Name of the `(l.tc.load (type i64) (sym sandbox))` operand of compare ci against the immediate 2, else nil.
xa_be_leaf_rw_sb_operand(Ref, Ci) ->
    As = xa_air_inst_args(Ci),
    A = case (is_list(As) andalso As =/= []) of
        true -> al_car(As);
        false -> nil
    end,
    B = case ((is_list(As) andalso As =/= []) andalso al_pairp(al_cdr(As))) of
        true -> al_nth(1, As);
        false -> nil
    end,
    Vn = case (al_truthy(xa_be_leaf_rw_vname(A)) andalso (B =:= ['imm-i', 2])) of
        true -> xa_be_leaf_rw_vname(A);
        false -> case (al_truthy(xa_be_leaf_rw_vname(B)) andalso (A =:= ['imm-i', 2])) of
            true -> xa_be_leaf_rw_vname(B);
            false -> nil
        end
    end,
    Ti = case al_truthy(Vn) of
        true -> xa_be_leaf_rw_dinst(Ref, Vn);
        false -> nil
    end,
    case (al_truthy(Ti) andalso
        (xa_be_leaf_rw_op(Ti) =:= "l.tc.load") andalso
        al_truthy(xa_be_leaf_rw_sb_load_p(Ti))) of
        true -> Vn;
        false -> nil
    end.

xa_be_leaf_rw_sb_load_p(Ti) ->
    As = xa_air_inst_args(Ti),
    ((xa_be_leaf_rw_dty(Ti) =:= "i64") andalso
        (xa_list_len(As) =:= 2) andalso
        al_pairp(al_car(As)) andalso
        (al_car(al_car(As)) =:= 'imm-type') andalso
        (al_str(al_nth(1, al_car(As))) =:= "i64") andalso
        al_pairp(al_nth(1, As)) andalso
        (al_car(al_nth(1, As)) =:= 'imm-sym') andalso
        (al_str(al_nth(1, al_nth(1, As))) =:= "sandbox")).

%% Positive purity whitelist (Sol R1 A2): the ONLY opcodes R10 and the transaction sweeps may delete once dead, and the
%% only ones the Section 3.4 (b) effect trace omits. An opcode is pure only when it is listed here AND the AIR operation
%% table (`xa-air-op-info`) gives it a zero effect mask, so an opcode whose AIR semantics allocate, read, write, trap,
%% divide or synchronize (`l.xadd`, `l.cas`, `l.alloc.fill`, `l.sys`, `l.fence`, ...) and every unknown or future opcode
%% is effectful. FP ops (status flags), `l.cvt.*` and `l.bitcast` stay effectful by design although their mask is 0.
xa_be_leaf_rw_pure_op_p(Op) ->
    case ((Op =:= "h.const") orelse
        (Op =:= "l.tag") orelse
        (Op =:= "l.popcnt") orelse
        al_truthy(xa_be_leaf_rw_pre_op_p(Op))) of
        true ->
            begin
                Oi = xa_air_op_info(Op),
                ((is_list(Oi) andalso Oi =/= []) andalso (al_nth(4, Oi) =:= 0))
            end;
        false -> nil
    end.

%% Conservative effect classifier of the independent replay effect accounting (Section 3.4 (b)): every opcode outside
%% the purity whitelist is traced (allocation, memory, TC, calls, divisions, FP, atomics, syscalls, unknown ops).
xa_be_leaf_rw_effect_op_p(Op) ->
    (not al_truthy(xa_be_leaf_rw_pure_op_p(Op))).

%% True when ins is a pure instruction R10 may delete once dead (never an effect-traced op or a trap).
xa_be_leaf_rw_pure_p(Ins) ->
    xa_be_leaf_rw_pure_op_p(xa_be_leaf_rw_op(Ins)).

%% (R10) Delete the pure instruction defining nm when none of its destinations has a remaining use (O(1) `defm`/`uc`
%% lookup plus O(I) instruction-list prefix rebuild via `del-def`). Preserves live values, CFG edges, and dominance
%% (`an` stays valid); cached `tch` stays a conservative over-approximation (deleting a dead pure non-PRE `h.const` can
%% leave a stale positive bit that only declines a subsequent R8 until round reset/invalidation, never falsely allows one).
xa_be_leaf_rw_r10(Ref, Nm) ->
    Ins = xa_be_leaf_rw_dinst(Ref, Nm),
    case ((Ins =:= nil orelse Ins =:= []) orelse
        (not al_truthy(xa_be_leaf_rw_pure_p(Ins))) orelse
        (not al_truthy(xa_be_leaf_rw_all_dead_p(Ref, xa_be_x64_leaf_names(xa_air_inst_dsts(Ins), nil))))) of
        true -> fail;
        false -> xa_be_leaf_rw_del_def(Ref, Nm, r10)
    end.

xa_be_leaf_rw_all_dead_p(Ref, Ns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> true;
        false -> case (xa_be_leaf_rw_nuses(Ref, al_car(Ns)) =:= 0) of
            true -> xa_be_leaf_rw_all_dead_p(Ref, al_cdr(Ns));
            false -> nil
        end
    end.

%% (R10p) Prune unused parameter j of non-entry block bn together with the matching argument of EVERY incoming CFG
%% reference, touching only predecessor blocks in `preds[bn]` (work scales with target parameter width plus the total
%% inspected predecessor terminator and operand size, including multi-arm switches, not the whole CFG). Preserves
%% live values, CFG edges, dominance, and conservative `an`/`tch`.
%% (R10s) Substitute and remove all block parameters of non-entry block `bn` when it has exactly one incoming edge
%% `(pbn slot args)` with `pbn != bn` (so `pbn` strictly dominates `bn` and every `args[j]` dominates all uses of `ps[j]`).
xa_be_leaf_rw_r10s(Ref, Bn) ->
    B = xa_be_leaf_rw_blk(Ref, Bn),
    Ps = case al_truthy(B) of
        true -> xa_be_leaf_rb_params(B);
        false -> nil
    end,
    Rs = case (al_truthy(Ps) andalso (not (Bn =:= al_car(maps:get("order", Ref, nil))))) of
        true -> xa_be_leaf_rw_refs_to(Ref, Bn);
        false -> nil
    end,
    case (not ((is_list(Rs) andalso Rs =/= []) andalso
        al_null(al_cdr(Rs)) andalso
        (not (al_nth(0, al_car(Rs)) =:= Bn)) andalso
        (xa_list_len(al_nth(2, al_car(Rs))) =:= xa_list_len(Ps)))) of
        true -> fail;
        false ->
            Pbn = al_nth(0, al_car(Rs)),
            As = al_nth(2, al_car(Rs)),
            R1 = xa_be_leaf_rw_r10s_subst(Ref, Ps, As),
            R2 = case (R1 =:= fail) of
                true -> fail;
                false -> xa_be_leaf_rw_r10s_drop(R1, Pbn, Bn, al_wrap((xa_list_len(Ps) - 1)))
            end,
            case (R2 =:= fail) of
                true -> fail;
                false -> xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(R2, [r10s, Bn]))
            end
    end.

%% Substitute each parameter of ps by its argument in as, checking and threading return provenance (`rp`) step by step
%% as `xa-be-leaf-rw-r10m-subst` does: 'fail when a parameter's `rp` differs from its `var` argument's current one (so
%% a kept unsigned `u64` join of R3 is never merged into its signed word, and one argument feeding two parameters of
%% different `rp` fails at the second) or when a parameter with `rp` receives an immediate; otherwise the parameter's
%% `rp` and `vb` marks carry over to the argument and the parameter's own `rp` entry is dropped.
xa_be_leaf_rw_r10s_subst(Ref, Ps, As) ->
    case ((Ps =:= nil orelse Ps =:= []) orelse (As =:= nil orelse As =:= [])) of
        true -> Ref;
        false ->
            Pn = xa_air_v_param_name(al_car(Ps)),
            An = xa_be_leaf_rw_vname(al_car(As)),
            Rp = case is_map(maps:get("rp", Ref, nil)) of
                true -> maps:get("rp", Ref, nil);
                false -> #{}
            end,
            Vb = case al_null(maps:get("vb", Ref, nil)) of
                true -> #{};
                false -> maps:get("vb", Ref, nil)
            end,
            Prp = case maps:is_key(Pn, Rp) of
                true -> maps:get(Pn, Rp, nil);
                false -> nil
            end,
            Arp = case (al_truthy(An) andalso maps:is_key(An, Rp)) of
                true -> maps:get(An, Rp, nil);
                false -> nil
            end,
            case ((al_truthy(Prp) andalso (An =:= nil orelse An =:= [])) orelse
                (al_truthy(Prp) andalso al_truthy(Arp) andalso (not (Prp =:= Arp)))) of
                true -> fail;
                false ->
                    R1 = xa_be_leaf_rw_subst(Ref, Pn, al_car(As)),
                    M1 = case al_truthy(Prp) of
                        true ->
                            maps:remove(Pn, case (Arp =:= nil orelse Arp =:= []) of
    true -> al_put(Rp, An, Prp);
    false -> Rp
end);
                        false -> Rp
                    end,
                    R2 = al_put(R1, "rp", M1),
                    R3 = case (al_truthy(An) andalso maps:is_key(Pn, Vb)) of
                        true -> al_put(R2, "vb", al_put(Vb, An, true));
                        false -> R2
                    end,
                    xa_be_leaf_rw_r10s_subst(R3, al_cdr(Ps), al_cdr(As))
            end
    end.

xa_be_leaf_rw_r10s_drop(Ref, Pbn, Bn, J) ->
    case (J < 0) of
        true -> Ref;
        false ->
            B = xa_be_leaf_rw_blk(Ref, Bn),
            xa_be_leaf_rw_r10s_drop(
                xa_be_leaf_rw_drop_arg_refs(
                    xa_be_leaf_rw_put_blk(
                        Ref,
                        xa_be_leaf_rb_mk(
                            Bn,
                            xa_be_leaf_rw_drop_nth(xa_be_leaf_rb_params(B), J),
                            xa_be_leaf_rb_insts(B),
                            xa_be_leaf_rb_term(B),
                            xa_be_leaf_rb_attrs(B)
                        )
                    ),
                    [Pbn],
                    Bn,
                    J
                ),
                Pbn,
                Bn,
                al_wrap((J - 1))
            )
    end.

xa_be_leaf_rw_r10p(Ref, Bn, J) ->
    B = xa_be_leaf_rw_blk(Ref, Bn),
    Ps = case al_truthy(B) of
        true -> xa_be_leaf_rb_params(B);
        false -> nil
    end,
    Pn = case (al_truthy(Ps) andalso (J < xa_list_len(Ps))) of
        true -> xa_air_v_param_name(al_nth(J, Ps));
        false -> nil
    end,
    case ((Pn =:= nil orelse Pn =:= []) orelse
        (Bn =:= al_car(maps:get("order", Ref, nil))) orelse
        (not (xa_be_leaf_rw_nuses(Ref, Pn) =:= 0))) of
        true -> fail;
        false ->
            Pr = maps:get("preds", Ref, nil),
            Pns = case maps:is_key(Bn, Pr) of
                true -> maps:keys(maps:get(Bn, Pr, nil));
                false -> nil
            end,
            xa_be_leaf_rw_log(
                xa_be_leaf_rw_drop_arg_refs(
                    xa_be_leaf_rw_put_blk(
                        Ref,
                        xa_be_leaf_rb_mk(
                            Bn,
                            xa_be_leaf_rw_drop_nth(Ps, J),
                            xa_be_leaf_rb_insts(B),
                            xa_be_leaf_rb_term(B),
                            xa_be_leaf_rb_attrs(B)
                        )
                    ),
                    Pns,
                    Bn,
                    J
                ),
                [r10p, Bn, Pn]
            )
    end.

xa_be_leaf_rw_drop_nth(Xs, J) ->
    xa_be_leaf_rw_drop_nth_acc(Xs, J, nil).

xa_be_leaf_rw_drop_nth_acc(Xs, J, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (J =:= 0) of
            true -> xa_rev_prepend(Acc, al_cdr(Xs));
            false -> xa_be_leaf_rw_drop_nth_acc(al_cdr(Xs), al_wrap((J - 1)), al_cons(al_car(Xs), Acc))
        end
    end.

xa_be_leaf_rw_drop_arg_refs(Ref, Names, Bn, J) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Ref;
        false ->
            Tm = xa_be_leaf_rb_term(xa_be_leaf_rw_blk(Ref, al_car(Names))),
            xa_be_leaf_rw_drop_arg_refs(
                xa_be_leaf_rw_set_term(
                    Ref,
                    al_car(Names),
                    xa_air_mk_term(
                        xa_air_term_op(Tm),
                        xa_be_leaf_rw_drop_arg_ops(xa_air_term_args(Tm), Bn, J),
                        xa_air_term_src(Tm),
                        xa_air_term_attrs(Tm)
                    )
                ),
                al_cdr(Names),
                Bn,
                J
            )
    end.

xa_be_leaf_rw_drop_arg_ops(Os, Bn, J) ->
    xa_be_leaf_rw_drop_arg_acc(Os, Bn, J, nil).

xa_be_leaf_rw_drop_arg_acc(Os, Bn, J, Acc) ->
    case (Os =:= nil orelse Os =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_car(Os)) andalso
            (al_car(al_car(Os)) =:= 'blk-ref') andalso
            (al_nth(1, al_car(Os)) =:= Bn)) of
            true -> xa_be_leaf_rw_drop_arg_acc(
                al_cdr(Os),
                Bn,
                J,
                al_cons(['blk-ref', Bn, xa_be_leaf_rw_drop_nth(al_nth(2, al_car(Os)), J)], Acc)
            );
            false -> case (al_pairp(al_car(Os)) andalso
                (al_car(al_car(Os)) =:= 'sw-arm') andalso
                al_pairp(al_nth(2, al_car(Os))) andalso
                (al_nth(1, al_nth(2, al_car(Os))) =:= Bn)) of
                true -> xa_be_leaf_rw_drop_arg_acc(
                    al_cdr(Os),
                    Bn,
                    J,
                    al_cons([
                        'sw-arm',
                        al_nth(1, al_car(Os)),
                        ['blk-ref', Bn, xa_be_leaf_rw_drop_nth(al_nth(2, al_nth(2, al_car(Os))), J)]
                    ], Acc)
                );
                false -> xa_be_leaf_rw_drop_arg_acc(al_cdr(Os), Bn, J, al_cons(al_car(Os), Acc))
            end
        end
    end.

%% (R10m) Merge non-cold single-predecessor jump successor `tgt` into non-cold block `pn` when `pn` ends in
%% `(jump tgt args)` (all block-arg values are `var`s so R6/R9 operand forms stay intact, `tgt != pn`, `tgt != entry`,
%% `tgt` is non-cold and not a `trap` block, and `tgt`'s sole incoming CFG reference is `pn` slot 0). Eliminates
%% trivial straight-line jump chains left behind by folded fixnum/FFI/sandbox guards before the post-unbox block cap.
xa_be_leaf_rw_r10m(Ref, Pn) ->
    Pb = xa_be_leaf_rw_blk(Ref, Pn),
    Ta = case (al_truthy(Pb) andalso
        (not al_truthy(xa_be_leaf_rw_cold_p(Pb))) andalso
        (xa_be_leaf_rw_top(Pb) =:= "jump")) of
        true -> xa_air_term_args(xa_be_leaf_rb_term(Pb));
        false -> nil
    end,
    Bref = case ((is_list(Ta) andalso Ta =/= []) andalso
        al_pairp(al_car(Ta)) andalso
        (al_car(al_car(Ta)) =:= 'blk-ref')) of
        true -> al_car(Ta);
        false -> nil
    end,
    Tgt = case al_truthy(Bref) of
        true -> al_nth(1, Bref);
        false -> nil
    end,
    Jargs = case al_truthy(Bref) of
        true -> al_nth(2, Bref);
        false -> nil
    end,
    Tb = case (al_truthy(Tgt) andalso
        (not (Tgt =:= Pn)) andalso
        (not (Tgt =:= al_car(maps:get("order", Ref, nil))))) of
        true -> xa_be_leaf_rw_blk(Ref, Tgt);
        false -> nil
    end,
    Rs = case al_truthy(Tb) of
        true -> xa_be_leaf_rw_refs_to(Ref, Tgt);
        false -> nil
    end,
    Tps = case al_truthy(Tb) of
        true -> xa_be_leaf_rb_params(Tb);
        false -> nil
    end,
    Cv = maps:get("conv", Ref, nil),
    case (not (al_truthy(Tb) andalso
        (not al_truthy(xa_be_leaf_rw_cold_p(Tb))) andalso
        (not (xa_be_leaf_rw_top(Tb) =:= "trap")) andalso
        (not (is_map(Cv) andalso (maps:is_key(Pn, Cv) orelse maps:is_key(Tgt, Cv)))) andalso
        (is_list(Rs) andalso Rs =/= []) andalso
        al_null(al_cdr(Rs)) andalso
        (al_nth(0, al_car(Rs)) =:= Pn) andalso
        (al_nth(1, al_car(Rs)) =:= 0) andalso
        (xa_list_len(Tps) =:= xa_list_len(Jargs)) andalso
        al_truthy(xa_be_leaf_rw_all_vars_p(Jargs)) andalso
        (not al_truthy(xa_be_leaf_rw_names_any_p(Jargs, xa_be_x64_leaf_names(Tps, nil)))))) of
        true -> fail;
        false ->
            R1 = xa_be_leaf_rw_r10m_subst(Ref, Tps, Jargs),
            case (R1 =:= fail) of
                true -> fail;
                false ->
                    Pb1 = xa_be_leaf_rw_blk(R1, Pn),
                    Tb1 = xa_be_leaf_rw_blk(R1, Tgt),
                    Mb = xa_be_leaf_rb_mk(
                        Pn,
                        xa_be_leaf_rb_params(Pb1),
                        xa_append_fast(xa_be_leaf_rb_insts(Pb1), xa_be_leaf_rb_insts(Tb1)),
                        xa_be_leaf_rb_term(Tb1),
                        xa_be_leaf_rb_attrs(Pb1)
                    ),
                    R2 = al_put(xa_be_leaf_rw_put_blk(xa_be_leaf_rw_del_blk(R1, Tgt), Mb), "order", xa_be_leaf_rw_list_rm(maps:get("order", R1, nil), Tgt)),
                    Ex = maps:get("r8ncro-excl", R1, nil),
                    R3 = case (is_map(Ex) andalso al_truthy(maps:get(Tgt, Ex, nil))) of
                        true -> al_put(R2, "r8ncro-excl", al_put(al_put(Ex, Tgt, nil), Pn, true));
                        false -> R2
                    end,
                    xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(R3, [r10m, Pn, Tgt]))
            end
    end.

%% True when every operand in os is a `(var nm)`.
xa_be_leaf_rw_all_vars_p(Os) ->
    case (Os =:= nil orelse Os =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_leaf_rw_vname(al_car(Os))) of
            true -> xa_be_leaf_rw_all_vars_p(al_cdr(Os));
            false -> nil
        end
    end.

%% Substitute merged block parameters `tps` with their single-edge `var` arguments `jargs`, propagating `vb`/`rp`.
xa_be_leaf_rw_r10m_subst(Ref, Tps, Jargs) ->
    case (Tps =:= nil orelse Tps =:= []) of
        true -> Ref;
        false ->
            Pnm = al_car(al_car(Tps)),
            Anm = xa_be_leaf_rw_vname(al_car(Jargs)),
            Rp = maps:get("rp", Ref, nil),
            Vb = case al_null(maps:get("vb", Ref, nil)) of
                true -> #{};
                false -> maps:get("vb", Ref, nil)
            end,
            Prp = case (al_truthy(Rp) andalso maps:is_key(Pnm, Rp)) of
                true -> maps:get(Pnm, Rp, nil);
                false -> nil
            end,
            Arp = case (al_truthy(Rp) andalso maps:is_key(Anm, Rp)) of
                true -> maps:get(Anm, Rp, nil);
                false -> nil
            end,
            case (al_truthy(Prp) andalso al_truthy(Arp) andalso (not (Prp =:= Arp))) of
                true -> fail;
                false ->
                    R1 = xa_be_leaf_rw_subst(Ref, Pnm, al_car(Jargs)),
                    R2 = case al_truthy(Prp) of
                        true -> al_put(R1, "rp", maps:remove(Pnm, al_put(maps:get("rp", R1, nil), Anm, Prp)));
                        false -> R1
                    end,
                    R3 = case maps:is_key(Pnm, Vb) of
                        true -> al_put(R2, "vb", al_put(Vb, Anm, true));
                        false -> R2
                    end,
                    xa_be_leaf_rw_r10m_subst(R3, al_cdr(Tps), al_cdr(Jargs))
            end
    end.

%% R8 footprint (Theorem 2 dead cold-boxing, Sol R1 A3, Sol R2-M1; Sections 3.4-3.5), checked over the WHOLE block:
%% only PRE_OPS instructions and dead boxing (a fresh `l.alloc`, an `l.store` whose DESTINATION operand is such a box and
%% whose type, offset and value operands name no box, an `l.tag` of a box) precede the single slow `call.rt`, which MUST
%% be the block's LAST instruction, immediately before its `ret` / `jump` / `br` / `trap` terminator: no instruction,
%% not even a pure one, follows the call. A block without a call must end in `trap`. Every box and tagged box stays
%% private: read only by instructions of the block (its stores as their destination, its tag, the terminal call), never
%% by a terminator or another block. Returns t or nil.
xa_be_leaf_rw_r8_body_ok_p(Ref, B) ->
    R = xa_be_leaf_rw_r8_scan(xa_be_leaf_rb_insts(B), nil, nil, nil, nil),
    case (not (R =:= fail)) of
        true ->
            case al_truthy(case al_truthy(al_nth(0, R)) of
                true -> xa_be_x64_leaf_in_p(xa_be_leaf_rw_top(B), ["ret", "jump", "br", "trap"]);
                false -> (xa_be_leaf_rw_top(B) =:= "trap")
            end) of
                true ->
                    case al_truthy(xa_be_leaf_rw_r8_private_p(Ref, xa_be_leaf_rb_name(B), xa_append_fast(al_nth(1, R), al_nth(2, R)))) of
                        true ->
                            xa_be_leaf_rw_local_names_p(Ref, xa_be_leaf_rb_name(B), al_nth(3, R));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Scan state `(call-p boxes tags consts)` after instructions is, or 'fail (a second call, or any instruction after the call).
xa_be_leaf_rw_r8_scan(Is, CallP, Boxes, Tags, Consts) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> [CallP, Boxes, Tags, Consts];
        false ->
            I = al_car(Is),
            Op = xa_be_leaf_rw_op(I),
            As = xa_air_inst_args(I),
            Bt = xa_append_fast(Boxes, Tags),
            case al_truthy(CallP) of
                true -> fail;
                false -> case (Op =:= "call.rt") of
                    true -> xa_be_leaf_rw_r8_scan(al_cdr(Is), true, Boxes, Tags, Consts);
                    false -> case al_truthy(xa_be_leaf_rw_pre_inst_p(I)) of
                        true -> case al_truthy(xa_be_leaf_rw_names_any_p(As, Bt)) of
                            true -> fail;
                            false -> xa_be_leaf_rw_r8_scan(al_cdr(Is), nil, Boxes, Tags, Consts)
                        end;
                        false -> case ((Op =:= "h.const") andalso al_truthy(xa_be_leaf_rw_d0(I))) of
                            true -> xa_be_leaf_rw_r8_scan(al_cdr(Is), nil, Boxes, Tags, al_cons(xa_be_leaf_rw_d0(I), Consts));
                            false -> case ((Op =:= "l.alloc") andalso
                                (not al_truthy(xa_be_leaf_rw_names_any_p(As, Bt))) andalso
                                al_truthy(xa_be_leaf_rw_d0(I))) of
                                true -> xa_be_leaf_rw_r8_scan(al_cdr(Is), nil, al_cons(xa_be_leaf_rw_d0(I), Boxes), Tags, Consts);
                                false -> case ((Op =:= "l.store") andalso
                                    (xa_list_len(As) =:= 4) andalso
                                    al_truthy(xa_be_leaf_rw_vname(al_nth(1, As))) andalso
                                    al_truthy(member(xa_be_leaf_rw_vname(al_nth(1, As)), Boxes)) andalso
                                    (not al_truthy(xa_be_leaf_rw_names_any_p([al_nth(0, As), al_nth(2, As), al_nth(3, As)], Bt)))) of
                                    true -> xa_be_leaf_rw_r8_scan(al_cdr(Is), nil, Boxes, Tags, Consts);
                                    false -> case ((Op =:= "l.tag") andalso
                                        (xa_list_len(As) =:= 2) andalso
                                        al_truthy(xa_be_leaf_rw_vname(al_car(As))) andalso
                                        al_truthy(member(xa_be_leaf_rw_vname(al_car(As)), Boxes)) andalso
                                        (not al_truthy(xa_be_leaf_rw_names_any_p(al_cdr(As), Bt))) andalso
                                        al_truthy(xa_be_leaf_rw_d0(I))) of
                                        true -> xa_be_leaf_rw_r8_scan(al_cdr(Is), nil, Boxes, al_cons(xa_be_leaf_rw_d0(I), Tags), Consts);
                                        false -> fail
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% True when some operand of os reads a name of ns.
xa_be_leaf_rw_names_any_p(Os, Ns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> nil;
        false -> case (xa_be_leaf_rw_count_ops(Os, al_car(Ns), 0) > 0) of
            true -> true;
            false -> xa_be_leaf_rw_names_any_p(Os, al_cdr(Ns))
        end
    end.

%% True when every read of every name of ns is an instruction of block bn (no terminator, no other block).
xa_be_leaf_rw_r8_private_p(Ref, Bn, Ns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> true;
        false -> case al_truthy(xa_be_leaf_rw_r8_sites_in_p(xa_be_leaf_rw_sites(Ref, al_car(Ns)), Bn)) of
            true -> xa_be_leaf_rw_r8_private_p(Ref, Bn, al_cdr(Ns));
            false -> nil
        end
    end.

xa_be_leaf_rw_r8_sites_in_p(Ss, Bn) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> true;
        false -> case ((al_nth(0, al_car(Ss)) =:= Bn) andalso (al_nth(1, al_car(Ss)) =:= inst)) of
            true -> xa_be_leaf_rw_r8_sites_in_p(al_cdr(Ss), Bn);
            false -> nil
        end
    end.

%% (R8) Rewrite the reachable `("cold")` or trap block bn with `touched-effect[bn] == false` (strictly inside PRE)
%% from its entry to the single terminator `(trap "leaf_bail")`, dropping dead boxing (pruning unreachable blocks via
%% a CFG walk on success). Checks body shape FIRST before computing/reading conservative cached `tch`. Within a round,
%% keeps `an` and over-approximating `tch`, marking `"tch-stale"` when `bn` had outgoing edges so any later `R8` in the
%% same round hitting a positive `tch` entry refreshes `tch` once (reusing cached `an`, zero extra `iv-analyze`).
xa_be_leaf_rw_r8(Ref, Bn) ->
    B = xa_be_leaf_rw_blk(Ref, Bn),
    case ((B =:= nil orelse B =:= []) orelse
        al_truthy(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(B))) orelse
        (not (al_truthy(xa_be_leaf_rw_cold_p(B)) orelse (xa_be_leaf_rw_top(B) =:= "trap"))) orelse
        (not al_truthy(xa_be_leaf_rw_r8_body_ok_p(Ref, B)))) of
        true -> fail;
        false ->
            Rt0 = xa_be_leaf_rw_touched_res(Ref),
            Rt = case (maps:is_key(Bn, al_cdr(Rt0)) andalso al_truthy(maps:get("tch-stale", al_car(Rt0), nil))) of
                true -> xa_be_leaf_rw_touched_res(al_put(al_put(al_car(Rt0), "tch", nil), "tch-stale", nil));
                false -> Rt0
            end,
            Ref1 = al_car(Rt),
            Tch = al_cdr(Rt),
            case maps:is_key(Bn, Tch) of
                true -> fail;
                false ->
                    HadOut = al_pairp(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(B))),
                    R2 = xa_be_leaf_rw_prune(
                        xa_be_leaf_rw_log(
                            xa_be_leaf_rw_put_blk(
                                Ref1,
                                xa_be_leaf_rb_mk(
                                    Bn,
                                    xa_be_leaf_rb_params(B),
                                    nil,
                                    xa_be_leaf_rw_bail_term(),
                                    xa_be_leaf_rb_attrs(B)
                                )
                            ),
                            [r8, Bn]
                        )
                    ),
                    case al_truthy(HadOut) of
                        true -> al_put(R2, "tch-stale", true);
                        false -> R2
                    end
            end
    end.

%% True when ref has at least one reachable block ending in `ret`.
xa_be_leaf_rw_has_ret_p(Ref) ->
    xa_be_leaf_rw_has_ret_ns(Ref, maps:get("order", Ref, nil)).

xa_be_leaf_rw_has_ret_ns(Ref, Ns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> nil;
        false -> case (xa_be_leaf_rw_top(xa_be_leaf_rw_blk(Ref, al_car(Ns))) =:= "ret") of
            true -> true;
            false -> xa_be_leaf_rw_has_ret_ns(Ref, al_cdr(Ns))
        end
    end.

%% True when block b contains at least one instruction not admitted by `xa-be-leaf-ub-inst-ok-an-p` or ends in a non-bail trap.
xa_be_leaf_rw_has_irred_p(Ref, B) ->
    case ((xa_be_leaf_rw_top(B) =:= "trap") andalso
        (not al_truthy(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(B))))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_truthy(maps:get("has-alloca", Ref, nil)) orelse (not al_null(maps:get("ro", Ref, nil)))) of
                true ->
                    Ra = xa_be_leaf_rw_an(Ref),
                    xa_be_leaf_rw_any_irred_is(al_car(Ra), al_cdr(Ra), xa_be_leaf_rb_name(B), xa_be_leaf_rb_insts(B));
                false -> xa_be_leaf_rw_any_irred_is(Ref, fail, xa_be_leaf_rb_name(B), xa_be_leaf_rb_insts(B))
            end
    end.

xa_be_leaf_rw_any_irred_is(Ref, An, Bn, Is) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            I = al_car(Is),
            A0 = case (xa_be_leaf_rw_op(I) =:= "h.const") of
                true -> xa_be_leaf_rw_arg(I, 0);
                false -> nil
            end,
            ((not al_truthy(xa_be_leaf_ub_inst_ok_an_p(Ref, An, Bn, I))) andalso
                (not ((is_list(A0) andalso A0 =/= []) andalso
                    ((al_car(A0) =:= 'imm-nil') orelse (al_car(A0) =:= 'imm-t')))))
        end) of
            true -> true;
            false -> xa_be_leaf_rw_any_irred_is(Ref, An, Bn, al_cdr(Is))
        end
    end.

%% (R8nc) Late Theorem-2 bailout of a non-entry (possibly non-cold) block bn strictly inside PRE (`touched-effect[bn] == false`):
%% replaces the whole block from its entry by `(trap "leaf_bail")` (zero instructions of bn execute before bailout), prunes
%% unreachable blocks, and requires at least one `ret` block to remain reachable so no degenerate all-bailout leaf is ever emitted.
xa_be_leaf_rw_r8nc(Ref, Bn) ->
    Ord = maps:get("order", Ref, nil),
    B = case ((is_list(Ord) andalso Ord =/= []) andalso (not (Bn =:= al_car(Ord)))) of
        true -> xa_be_leaf_rw_blk(Ref, Bn);
        false -> nil
    end,
    case ((B =:= nil orelse B =:= []) orelse al_truthy(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(B)))) of
        true -> fail;
        false ->
            Rt0 = xa_be_leaf_rw_touched_res(Ref),
            Rt = case (maps:is_key(Bn, al_cdr(Rt0)) andalso al_truthy(maps:get("tch-stale", al_car(Rt0), nil))) of
                true -> xa_be_leaf_rw_touched_res(al_put(al_put(al_car(Rt0), "tch", nil), "tch-stale", nil));
                false -> Rt0
            end,
            Ref1 = al_car(Rt),
            Tch = al_cdr(Rt),
            case maps:is_key(Bn, Tch) of
                true -> fail;
                false ->
                    HadOut = al_pairp(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(B))),
                    R2 = xa_be_leaf_rw_prune(
                        xa_be_leaf_rw_log(
                            xa_be_leaf_rw_put_blk(
                                Ref1,
                                xa_be_leaf_rb_mk(
                                    Bn,
                                    xa_be_leaf_rb_params(B),
                                    nil,
                                    xa_be_leaf_rw_bail_term(),
                                    xa_be_leaf_rb_attrs(B)
                                )
                            ),
                            [r8, Bn]
                        )
                    ),
                    case (not al_truthy(xa_be_leaf_rw_has_ret_p(R2))) of
                        true -> fail;
                        false -> case al_truthy(HadOut) of
                            true -> al_put(R2, "tch-stale", true);
                            false -> R2
                        end
                    end
            end
    end.

%% (R8edge) PRE-edge bailout on `br` terminator arm `slot` (1 or 2) of block `bn`: requires `touched[bn] == false` AND
%% `nonpre-blk[bn] == false` (zero memory/call/FP/unwitnessed-div effects on any path through the end of `bn`), redirects
%% arm `slot` to a fresh cold `(trap "leaf_bail")` block `<bn>_eb<slot>`, prunes dead blocks, and keeps >= 1 reachable `ret`.
xa_be_leaf_rw_r8edge(Ref, Bn, Slot) ->
    B = xa_be_leaf_rw_blk(Ref, Bn),
    Tm = case al_truthy(B) of
        true -> xa_be_leaf_rb_term(B);
        false -> nil
    end,
    Ta = case (al_truthy(B) andalso (xa_be_leaf_rw_top(B) =:= "br")) of
        true -> xa_air_term_args(Tm);
        false -> nil
    end,
    Ok0 = case al_truthy(B) of
        true ->
            (((Slot =:= 1) orelse (Slot =:= 2)) andalso (xa_list_len(Ta) =:= 3));
        false -> nil
    end,
    Tgt = case al_truthy(Ok0) of
        true -> al_nth(1, al_nth(Slot, Ta));
        false -> nil
    end,
    Tb = case al_truthy(Tgt) of
        true -> xa_be_leaf_rw_blk(Ref, Tgt);
        false -> nil
    end,
    BailBn = case al_truthy(Ok0) of
        true ->
            (Bn ++ case (Slot =:= 1) of
    true -> "_eb1";
    false -> "_eb2"
end);
        false -> nil
    end,
    case ((not al_truthy(Ok0)) orelse
        (Tb =:= nil orelse Tb =:= []) orelse
        al_truthy(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(Tb))) orelse
        (not al_null(xa_be_leaf_rw_blk(Ref, BailBn)))) of
        true -> fail;
        false ->
            Rt0 = xa_be_leaf_rw_touched_res(Ref),
            Rt = case (maps:is_key(Bn, al_cdr(Rt0)) andalso al_truthy(maps:get("tch-stale", al_car(Rt0), nil))) of
                true -> xa_be_leaf_rw_touched_res(al_put(al_put(al_car(Rt0), "tch", nil), "tch-stale", nil));
                false -> Rt0
            end,
            Ref1 = al_car(Rt),
            Tch = al_cdr(Rt),
            Ra = case maps:is_key(Bn, Tch) of
                true -> nil;
                false -> xa_be_leaf_rw_an(Ref1)
            end,
            Ref2 = case al_truthy(Ra) of
                true -> al_car(Ra);
                false -> Ref1
            end,
            An = case al_truthy(Ra) of
                true -> al_cdr(Ra);
                false -> fail
            end,
            case (maps:is_key(Bn, Tch) orelse
                (An =:= fail) orelse
                al_truthy(xa_be_leaf_rw_nonpre_blk_at_p(Ref2, An, Bn, B))) of
                true -> fail;
                false ->
                    Bref = ['blk-ref', BailBn, nil],
                    Nta = case (Slot =:= 1) of
                        true -> [al_nth(0, Ta), Bref, al_nth(2, Ta)];
                        false -> [al_nth(0, Ta), al_nth(1, Ta), Bref]
                    end,
                    Ntm = xa_air_mk_term("br", Nta, xa_air_term_src(Tm), xa_air_term_attrs(Tm)),
                    Bblk = xa_be_leaf_rb_mk(BailBn, nil, nil, xa_be_leaf_rw_bail_term(), ["cold"]),
                    R1 = al_put(xa_be_leaf_rw_put_blk(xa_be_leaf_rw_set_term(Ref2, Bn, Ntm), Bblk), "order", xa_append_fast(maps:get("order", Ref2, nil), [BailBn])),
                    R2 = xa_be_leaf_rw_prune(xa_be_leaf_rw_log(R1, [r8edge, BailBn])),
                    case (not al_truthy(xa_be_leaf_rw_has_ret_p(R2))) of
                        true -> fail;
                        false -> al_put(R2, "tch-stale", true)
                    end
            end
    end.

%% List of predecessor block names of `nm` from `ref`'s incremental `preds` index.
% local
xa_be_leaf_rw_preds(Ref, Nm) ->
    Pr = maps:get("preds", Ref, nil),
    case maps:is_key(Nm, Pr) of
        true -> maps:keys(maps:get(Nm, Pr, nil));
        false -> nil
    end.

%% Follow invariant/single-pred non-entry block-parameter copies on SSA var `v` up to `fuel` hops to canonicalize aliases.
% local
xa_be_leaf_rw_root_val(Ref, V, Fuel) ->
    case ((Fuel =< 0) orelse (not is_list(V))) of
        true -> V;
        false ->
            Dm = maps:get("defm", Ref, nil),
            De = case maps:is_key(V, Dm) of
                true -> maps:get(V, Dm, nil);
                false -> nil
            end,
            E0 = al_car(maps:get("order", Ref, nil)),
            Bn = case ((is_list(De) andalso De =/= []) andalso
                (al_cdr(De) =:= param) andalso
                (not (al_car(De) =:= E0))) of
                true -> al_car(De);
                false -> nil
            end,
            B = case al_truthy(Bn) of
                true -> xa_be_leaf_rw_blk(Ref, Bn);
                false -> nil
            end,
            Ps = case al_truthy(B) of
                true -> xa_be_leaf_rb_params(B);
                false -> nil
            end,
            Idx = case al_truthy(Ps) of
                true -> xa_be_leaf_rw_param_pos(Ps, V, 0);
                false -> -1
            end,
            Prs = case (Idx >= 0) of
                true -> xa_be_leaf_rw_preds(Ref, Bn);
                false -> nil
            end,
            Nv = case (is_list(Prs) andalso Prs =/= []) of
                true -> xa_be_leaf_rw_inv_param_src(Ref, Bn, Idx, V, Prs, nil);
                false -> nil
            end,
            case (al_truthy(Nv) andalso (not (Nv =:= V))) of
                true -> xa_be_leaf_rw_root_val(Ref, Nv, al_wrap((Fuel - 1)));
                false -> V
            end
    end.

%% Sole non-self incoming SSA var at param `idx` of block `bn` across all predecessors `prs`, else nil.
% local
xa_be_leaf_rw_inv_param_src(Ref, Bn, Idx, V, Prs, Cur) ->
    case (Prs =:= nil orelse Prs =:= []) of
        true -> Cur;
        false ->
            Pb = xa_be_leaf_rw_blk(Ref, al_car(Prs)),
            Refs = case al_truthy(Pb) of
                true -> xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(Pb));
                false -> nil
            end,
            Mref = case al_truthy(Refs) of
                true -> xa_be_leaf_rw_sole_bref(Refs, Bn, nil);
                false -> nil
            end,
            Arg = case (al_truthy(Mref) andalso al_pairp(al_nth(2, Mref)) andalso (Idx < xa_list_len(al_nth(2, Mref)))) of
                true -> al_nth(Idx, al_nth(2, Mref));
                false -> nil
            end,
            Av = case al_truthy(Arg) of
                true -> xa_be_leaf_rw_vname(Arg);
                false -> nil
            end,
            case (Av =:= nil orelse Av =:= []) of
                true -> nil;
                false -> case (Av =:= V) of
                    true -> xa_be_leaf_rw_inv_param_src(Ref, Bn, Idx, V, al_cdr(Prs), Cur);
                    false -> case ((Cur =:= nil orelse Cur =:= []) orelse (Cur =:= Av)) of
                        true -> xa_be_leaf_rw_inv_param_src(Ref, Bn, Idx, V, al_cdr(Prs), Av);
                        false -> nil
                    end
                end
            end
    end.

%% Index of parameter `v` in block parameter list `ps`, or -1.
% local
% -spec xa_be_leaf_rw_param_pos(any(), any(), integer()) -> any().
xa_be_leaf_rw_param_pos(Ps, V, I) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> -1;
        false -> case (xa_air_v_param_name(al_car(Ps)) =:= V) of
            true -> I;
            false -> xa_be_leaf_rw_param_pos(al_cdr(Ps), V, al_wrap((I + 1)))
        end
    end.

%% Sole `blk-ref` in `refs` targeting `bn`, or nil when zero or multiple refs target `bn`.
% local
xa_be_leaf_rw_sole_bref(Refs, Bn, Found) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> Found;
        false -> case (al_nth(1, al_car(Refs)) =:= Bn) of
            true -> case al_truthy(Found) of
                true -> nil;
                false -> xa_be_leaf_rw_sole_bref(al_cdr(Refs), Bn, al_car(Refs))
            end;
            false -> xa_be_leaf_rw_sole_bref(al_cdr(Refs), Bn, Found)
        end
    end.

%% Canonical identity of a tagged fixnum word: `(l.val.bits v)` or `(l.shl v 3)` canonicalizes through root copies.
% local
xa_be_leaf_rw_word_id(Ref, Wn) ->
    Rw = xa_be_leaf_rw_root_val(Ref, Wn, 8),
    Iv = xa_be_leaf_rw_dop(Ref, Rw, "l.val.bits"),
    Is = case al_truthy(Iv) of
        true -> nil;
        false -> xa_be_leaf_rw_dop(Ref, Rw, "l.shl")
    end,
    case (al_truthy(Iv) andalso al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Iv, 0)))) of
        true -> al_cons(vb, xa_be_leaf_rw_root_val(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Iv, 0)), 8));
        false -> case (al_truthy(Is) andalso
            (xa_be_leaf_rw_arg(Is, 1) =:= ['imm-i', 3]) andalso
            al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Is, 0)))) of
            true -> al_cons(shl3, xa_be_leaf_rw_root_val(Ref, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Is, 0)), 8));
            false -> al_cons(raw, Rw)
        end
    end.

%% True when `tgt` is a non-entry block whose every non-backedge predecessor is `dn` via `br` arm `slot` only.
% local
xa_be_leaf_rw_dom_arm_p(Ref, An, Idom, Tgt, Dn, Slot) ->
    Ti = xa_be_leaf_iv_bidx(An, Tgt),
    Db = xa_be_leaf_rw_blk(Ref, Dn),
    Ta = case (al_truthy(Db) andalso (xa_be_leaf_rw_top(Db) =:= "br")) of
        true -> xa_air_term_args(xa_be_leaf_rb_term(Db));
        false -> nil
    end,
    OSlot = case (Slot =:= 1) of
        true -> 2;
        false -> 1
    end,
    case al_truthy(Ti) of
        true ->
            case (Ti > 0) of
                true ->
                    case (not (Tgt =:= al_car(maps:get("order", Ref, nil)))) of
                        true ->
                            case al_truthy(Ta) of
                                true ->
                                    case (al_nth(1, al_nth(Slot, Ta)) =:= Tgt) of
                                        true ->
                                            case (not (al_nth(1, al_nth(OSlot, Ta)) =:= Tgt)) of
                                                true ->
                                                    xa_be_leaf_rw_dom_arm_preds_p(An, Idom, Ti, Dn, xa_be_leaf_rw_preds(Ref, Tgt));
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

%% Verify every predecessor in `prs` is either `dn` or dominated by `ti` (a loop backedge).
% local
xa_be_leaf_rw_dom_arm_preds_p(An, Idom, Ti, Dn, Prs) ->
    case (Prs =:= nil orelse Prs =:= []) of
        true -> true;
        false -> case (al_car(Prs) =:= Dn) of
            true -> xa_be_leaf_rw_dom_arm_preds_p(An, Idom, Ti, Dn, al_cdr(Prs));
            false -> Pi = xa_be_leaf_iv_bidx(An, al_car(Prs)),
            case al_truthy(Pi) of
                true ->
                    case al_truthy(xa_be_leaf_iv_dom_p(Idom, Ti, Pi)) of
                        true ->
                            xa_be_leaf_rw_dom_arm_preds_p(An, Idom, Ti, Dn, al_cdr(Prs));
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% Return untagged var `u` when `wn = (l.shl u 3)` and `0 <= u <= 2^60 - 1` at `bn` (no shift wraparound), else nil.
% local
xa_be_leaf_rw_untag_of(Ref, An, Bn, Wn) ->
    I = xa_be_leaf_rw_dop(Ref, Wn, "l.shl"),
    U = case (al_truthy(I) andalso (xa_be_leaf_rw_arg(I, 1) =:= ['imm-i', 3])) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(I, 0));
        false -> nil
    end,
    Uav = case al_truthy(U) of
        true -> xa_be_leaf_rw_av(An, Bn, [var, U]);
        false -> nil
    end,
    case (al_truthy(U) andalso
        (is_tuple(Uav) andalso element(1, Uav) =:= al_vec) andalso
        (xa_be_leaf_iv_lo(Uav) >= 0) andalso
        (xa_be_leaf_iv_hi(Uav) =< 1152921504606846975)) of
        true -> U;
        false -> nil
    end.

%% Collect `(req-true . req-false)` `b1` sets implied by `b1` var `cn` being true (walking `l.ne ... 0`, `l.and`, `l.zext`, `l.eq ... 0`, `l.or`).
% local
xa_be_leaf_rw_req_b1(Ref, Wl, Rt, Rf, Fuel) ->
    case ((Wl =:= nil orelse Wl =:= []) orelse (Fuel =< 0)) of
        true -> al_cons(Rt, Rf);
        false ->
            It = al_car(Wl),
            Mode = al_car(It),
            Nm = al_cdr(It),
            Ins = xa_be_leaf_rw_dinst(Ref, Nm),
            Op = case al_truthy(Ins) of
                true -> xa_be_leaf_rw_op(Ins);
                false -> ""
            end,
            case ((Mode =:= t1) andalso maps:is_key(Nm, Rt)) of
                true -> xa_be_leaf_rw_req_b1(Ref, al_cdr(Wl), Rt, Rf, Fuel);
                false -> case ((Mode =:= f1) andalso maps:is_key(Nm, Rf)) of
                    true -> xa_be_leaf_rw_req_b1(Ref, al_cdr(Wl), Rt, Rf, Fuel);
                    false -> case (Mode =:= t1) of
                        true -> Rt1 = al_put(Rt, Nm, true),
                        case ((Op =:= "l.ne") andalso
                            (xa_be_leaf_rw_arg(Ins, 1) =:= ['imm-i', 0]) andalso
                            al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 0)))) of
                            true -> xa_be_leaf_rw_req_b1(
                                Ref,
                                al_cons(al_cons(nz, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 0))), al_cdr(Wl)),
                                Rt1,
                                Rf,
                                al_wrap((Fuel - 1))
                            );
                            false -> case ((Op =:= "l.eq") andalso
                                (xa_be_leaf_rw_arg(Ins, 1) =:= ['imm-i', 0]) andalso
                                al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 0)))) of
                                true -> xa_be_leaf_rw_req_b1(
                                    Ref,
                                    al_cons(al_cons(zr, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 0))), al_cdr(Wl)),
                                    Rt1,
                                    Rf,
                                    al_wrap((Fuel - 1))
                                );
                                false -> xa_be_leaf_rw_req_b1(Ref, al_cdr(Wl), Rt1, Rf, al_wrap((Fuel - 1)))
                            end
                        end;
                        false -> case (Mode =:= f1) of
                            true -> xa_be_leaf_rw_req_b1(Ref, al_cdr(Wl), Rt, al_put(Rf, Nm, true), al_wrap((Fuel - 1)));
                            false -> case (Mode =:= nz) of
                                true -> case ((Op =:= "l.and") andalso
                                    al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 0))) andalso
                                    al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 1)))) of
                                    true -> xa_be_leaf_rw_req_b1(
                                        Ref,
                                        [al_cons(nz, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 0))) | al_cons(al_cons(nz, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 1))), al_cdr(Wl))],
                                        Rt,
                                        Rf,
                                        al_wrap((Fuel - 1))
                                    );
                                    false -> case ((Op =:= "l.and") andalso
                                        (xa_be_leaf_rw_arg(Ins, 0) =:= ['imm-i', 1]) andalso
                                        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 1)))) of
                                        true -> xa_be_leaf_rw_req_b1(
                                            Ref,
                                            al_cons(al_cons(nz, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 1))), al_cdr(Wl)),
                                            Rt,
                                            Rf,
                                            al_wrap((Fuel - 1))
                                        );
                                        false -> case ((Op =:= "l.and") andalso
                                            (xa_be_leaf_rw_arg(Ins, 1) =:= ['imm-i', 1]) andalso
                                            al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 0)))) of
                                            true -> xa_be_leaf_rw_req_b1(
                                                Ref,
                                                al_cons(al_cons(nz, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 0))), al_cdr(Wl)),
                                                Rt,
                                                Rf,
                                                al_wrap((Fuel - 1))
                                            );
                                            false -> case ((Op =:= "l.zext") andalso al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 1)))) of
                                                true -> xa_be_leaf_rw_req_b1(
                                                    Ref,
                                                    al_cons(al_cons(t1, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 1))), al_cdr(Wl)),
                                                    Rt,
                                                    Rf,
                                                    al_wrap((Fuel - 1))
                                                );
                                                false -> xa_be_leaf_rw_req_b1(Ref, al_cdr(Wl), Rt, Rf, al_wrap((Fuel - 1)))
                                            end
                                        end
                                    end
                                end;
                                false -> case (Mode =:= zr) of
                                    true -> case ((Op =:= "l.or") andalso
                                        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 0))) andalso
                                        al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 1)))) of
                                        true -> xa_be_leaf_rw_req_b1(
                                            Ref,
                                            [al_cons(zr, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 0))) | al_cons(al_cons(zr, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 1))), al_cdr(Wl))],
                                            Rt,
                                            Rf,
                                            al_wrap((Fuel - 1))
                                        );
                                        false -> case ((Op =:= "l.or") andalso
                                            (xa_be_leaf_rw_arg(Ins, 0) =:= ['imm-i', 0]) andalso
                                            al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 1)))) of
                                            true -> xa_be_leaf_rw_req_b1(
                                                Ref,
                                                al_cons(al_cons(zr, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 1))), al_cdr(Wl)),
                                                Rt,
                                                Rf,
                                                al_wrap((Fuel - 1))
                                            );
                                            false -> case ((Op =:= "l.or") andalso
                                                (xa_be_leaf_rw_arg(Ins, 1) =:= ['imm-i', 0]) andalso
                                                al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 0)))) of
                                                true -> xa_be_leaf_rw_req_b1(
                                                    Ref,
                                                    al_cons(al_cons(zr, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 0))), al_cdr(Wl)),
                                                    Rt,
                                                    Rf,
                                                    al_wrap((Fuel - 1))
                                                );
                                                false -> case ((Op =:= "l.zext") andalso al_truthy(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 1)))) of
                                                    true -> xa_be_leaf_rw_req_b1(
                                                        Ref,
                                                        al_cons(al_cons(f1, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ins, 1))), al_cdr(Wl)),
                                                        Rt,
                                                        Rf,
                                                        al_wrap((Fuel - 1))
                                                    );
                                                    false -> xa_be_leaf_rw_req_b1(Ref, al_cdr(Wl), Rt, Rf, al_wrap((Fuel - 1)))
                                                end
                                            end
                                        end
                                    end;
                                    false -> xa_be_leaf_rw_req_b1(Ref, al_cdr(Wl), Rt, Rf, al_wrap((Fuel - 1)))
                                end
                            end
                        end
                    end
                end
            end
    end.

%% True when `rt`/`rf` (proven true/false `b1` vars) prove `ovf(pw' + (nw' - 8)) == 0 && (pw' + (nw' - 8)) > 0`.
% local
xa_be_leaf_rw_req_has_sum_p(Ref, RtKs, Rf, Pid, Nid) ->
    case (RtKs =:= nil orelse RtKs =:= []) of
        true -> nil;
        false ->
            Ci = xa_be_leaf_rw_dop(Ref, al_car(RtKs), "l.gt"),
            Rv = case (al_truthy(Ci) andalso (xa_be_leaf_rw_arg(Ci, 1) =:= ['imm-i', 0])) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ci, 0));
                false -> nil
            end,
            Ai = case al_truthy(Rv) of
                true -> xa_be_leaf_rw_dop(Ref, Rv, "l.add.ovf");
                false -> nil
            end,
            Ds = case al_truthy(Ai) of
                true -> xa_air_inst_dsts(Ai);
                false -> nil
            end,
            O1 = case (al_truthy(Ds) andalso al_pairp(al_cdr(Ds)) andalso (xa_air_v_dst_name(al_car(Ds)) =:= Rv)) of
                true -> xa_air_v_dst_name(al_nth(1, Ds));
                false -> nil
            end,
            A0 = case al_truthy(O1) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ai, 0));
                false -> nil
            end,
            A1 = case al_truthy(O1) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ai, 1));
                false -> nil
            end,
            Ok = case al_truthy(O1) of
                true ->
                    case maps:is_key(O1, Rf) of
                        true ->
                            case al_truthy(A0) of
                                true ->
                                    case al_truthy(A1) of
                                        true ->
                                            case case (xa_be_leaf_rw_word_id(Ref, A0) =:= Pid) of
                                                true ->
                                                    xa_be_leaf_rw_sub8_of_p(Ref, A1, Nid);
                                                false -> nil
                                            end of
                                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                _ ->
                                                    case (xa_be_leaf_rw_word_id(Ref, A1) =:= Pid) of
                                                        true ->
                                                            xa_be_leaf_rw_sub8_of_p(Ref, A0, Nid);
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
            end,
            case al_truthy(Ok) of
                true -> true;
                false -> xa_be_leaf_rw_req_has_sum_p(Ref, al_cdr(RtKs), Rf, Pid, Nid)
            end
    end.

%% True when `xn` is `(l.sub nw' (imm-i 8))` whose `nw'` matches word-id `nid`.
% local
xa_be_leaf_rw_sub8_of_p(Ref, Xn, Nid) ->
    Si = xa_be_leaf_rw_dop(Ref, Xn, "l.sub"),
    case al_truthy(Si) of
        true ->
            case (xa_be_leaf_rw_arg(Si, 1) =:= ['imm-i', 8]) of
                true ->
                    begin
                        N0 = xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Si, 0)),
                        case al_truthy(N0) of true -> (xa_be_leaf_rw_word_id(Ref, N0) =:= Nid); false -> nil end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Walk dominator chain from `cur` to find a strictly dominating `single-entry` true-arm `br` proving `ovf(pid + nid - 8) == 0 && > 0`.
% local
xa_be_leaf_rw_dom_ovf_ok_p(Ref, An, Idom, Blks, Bi, Cur, Pid, Nid, Fuel) ->
    case ((Fuel =< 0) orelse (not maps:is_key(Cur, Idom))) of
        true -> nil;
        false ->
            D = maps:get(Cur, Idom, nil),
            Dn = xa_air_blk_name(xa_air_v_blk_at(Blks, D)),
            Db = case al_truthy(Dn) of
                true -> xa_be_leaf_rw_blk(Ref, Dn);
                false -> nil
            end,
            Ta = case (al_truthy(Db) andalso (xa_be_leaf_rw_top(Db) =:= "br")) of
                true -> xa_air_term_args(xa_be_leaf_rb_term(Db));
                false -> nil
            end,
            Cn = case al_truthy(Ta) of
                true -> xa_be_leaf_rw_vname(al_car(Ta));
                false -> nil
            end,
            T1 = case al_truthy(Ta) of
                true -> al_nth(1, al_nth(1, Ta));
                false -> nil
            end,
            Hit = case al_truthy(Cn) of
                true ->
                    case al_truthy(T1) of
                        true ->
                            case al_truthy(xa_be_leaf_rw_dom_arm_p(Ref, An, Idom, T1, Dn, 1)) of
                                true ->
                                    case al_truthy(begin
                                        T1i = xa_be_leaf_iv_bidx(An, T1),
                                        case al_truthy(T1i) of true -> xa_be_leaf_iv_dom_p(Idom, T1i, Bi); false -> nil end
                                    end) of
                                        true ->
                                            begin
                                                Rq = xa_be_leaf_rw_req_b1(Ref, [al_cons(t1, Cn)], #{}, #{}, 64),
                                                xa_be_leaf_rw_req_has_sum_p(Ref, maps:keys(al_car(Rq)), al_cdr(Rq), Pid, Nid)
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            case al_truthy(Hit) of
                true -> true;
                false -> case (D =:= Cur) of
                    true -> nil;
                    false -> xa_be_leaf_rw_dom_ovf_ok_p(Ref, An, Idom, Blks, Bi, D, Pid, Nid, al_wrap((Fuel - 1)))
                end
            end
    end.

%% Return `word-id` of upper bound `nw` if `nw` has `Z(nw) = true` (multiple of 8) at `dn`, else nil.
% local
xa_be_leaf_rw_tag0_nid(Ref, An, Dn, Nw) ->
    Nav = case al_truthy(Nw) of
        true -> xa_be_leaf_rw_av(An, Dn, [var, Nw]);
        false -> nil
    end,
    case ((is_tuple(Nav) andalso element(1, Nav) =:= al_vec) andalso al_truthy(xa_be_leaf_iv_z(Nav))) of
        true -> xa_be_leaf_rw_word_id(Ref, Nw);
        false -> nil
    end.

%% Walk `idom` from `cur` to find a dominating strict upper bound `iw < nw` (or `iu < nw >> 3`) with `Z(nw) = true`.
% local
xa_be_leaf_rw_dom_lt_nid(Ref, An, Idom, Blks, Bi, Cur, Iw, Iu, Fuel) ->
    case ((Fuel =< 0) orelse (not maps:is_key(Cur, Idom))) of
        true -> nil;
        false ->
            D = maps:get(Cur, Idom, nil),
            Dn = xa_air_blk_name(xa_air_v_blk_at(Blks, D)),
            Db = case al_truthy(Dn) of
                true -> xa_be_leaf_rw_blk(Ref, Dn);
                false -> nil
            end,
            Ta = case (al_truthy(Db) andalso (xa_be_leaf_rw_top(Db) =:= "br")) of
                true -> xa_air_term_args(xa_be_leaf_rb_term(Db));
                false -> nil
            end,
            Cn = case al_truthy(Ta) of
                true -> xa_be_leaf_rw_vname(al_car(Ta));
                false -> nil
            end,
            Ci = case al_truthy(Cn) of
                true -> xa_be_leaf_rw_dinst(Ref, Cn);
                false -> nil
            end,
            Cop = case al_truthy(Ci) of
                true -> xa_be_leaf_rw_op(Ci);
                false -> ""
            end,
            T1 = case al_truthy(Ta) of
                true -> al_nth(1, al_nth(1, Ta));
                false -> nil
            end,
            T2 = case al_truthy(Ta) of
                true -> al_nth(1, al_nth(2, Ta));
                false -> nil
            end,
            T1i = case al_truthy(T1) of
                true -> xa_be_leaf_iv_bidx(An, T1);
                false -> nil
            end,
            T2i = case al_truthy(T2) of
                true -> xa_be_leaf_iv_bidx(An, T2);
                false -> nil
            end,
            InT = case al_truthy(T1i) of
                true ->
                    case al_truthy(xa_be_leaf_rw_dom_arm_p(Ref, An, Idom, T1, Dn, 1)) of
                        true ->
                            xa_be_leaf_iv_dom_p(Idom, T1i, Bi);
                        false -> nil
                    end;
                false -> nil
            end,
            InF = case al_truthy(T2i) of
                true ->
                    case al_truthy(xa_be_leaf_rw_dom_arm_p(Ref, An, Idom, T2, Dn, 2)) of
                        true ->
                            xa_be_leaf_iv_dom_p(Idom, T2i, Bi);
                        false -> nil
                    end;
                false -> nil
            end,
            A0 = case al_truthy(Ci) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ci, 0));
                false -> nil
            end,
            A1 = case al_truthy(Ci) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ci, 1));
                false -> nil
            end,
            Ub = case (al_truthy(A0) andalso
                al_truthy(A1) andalso
                ((al_truthy(InT) andalso (Cop =:= "l.lt")) orelse (al_truthy(InF) andalso (Cop =:= "l.ge")))) of
                true -> case (A0 =:= Iw) of
                    true -> xa_be_leaf_rw_tag0_nid(Ref, An, Dn, A1);
                    false -> case (al_truthy(Iu) andalso (A0 =:= Iu)) of
                        true -> Si = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_root_val(Ref, A1, 8), "l.sar"),
                        case (al_truthy(Si) andalso (xa_be_leaf_rw_arg(Si, 1) =:= ['imm-i', 3])) of
                            true -> xa_be_leaf_rw_tag0_nid(Ref, An, Dn, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Si, 0)));
                            false -> nil
                        end;
                        false -> nil
                    end
                end;
                false -> case (al_truthy(A0) andalso
                    al_truthy(A1) andalso
                    ((al_truthy(InT) andalso (Cop =:= "l.gt")) orelse (al_truthy(InF) andalso (Cop =:= "l.le")))) of
                    true -> case (A1 =:= Iw) of
                        true -> xa_be_leaf_rw_tag0_nid(Ref, An, Dn, A0);
                        false -> case (al_truthy(Iu) andalso (A1 =:= Iu)) of
                            true -> Si_1 = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_root_val(Ref, A0, 8), "l.sar"),
                            case (al_truthy(Si_1) andalso (xa_be_leaf_rw_arg(Si_1, 1) =:= ['imm-i', 3])) of
                                true -> xa_be_leaf_rw_tag0_nid(Ref, An, Dn, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Si_1, 0)));
                                false -> nil
                            end;
                            false -> nil
                        end
                    end;
                    false -> nil
                end
            end,
            case (not (Ub =:= nil orelse Ub =:= [])) of
                true -> Ub;
                false -> case (D =:= Cur) of
                    true -> nil;
                    false -> xa_be_leaf_rw_dom_lt_nid(Ref, An, Idom, Blks, Bi, D, Iw, Iu, al_wrap((Fuel - 1)))
                end
            end
    end.

%% Prove `br (l.gt (l.add pw iw) 0)` statically true when `0 < pw`, `0 <= iw < nw` (all tag0), and a dominating dispatch proved `pw + nw - 8` non-overflowing > 0.
% local
xa_be_leaf_rw_r1_dom_sum_p(Ref, An, Bi, Bn, B) ->
    Ta = xa_air_term_args(xa_be_leaf_rb_term(B)),
    Cn = xa_be_leaf_rw_vname(al_car(Ta)),
    Ci = case al_truthy(Cn) of
        true -> xa_be_leaf_rw_dop(Ref, Cn, "l.gt");
        false -> nil
    end,
    Sv = case (al_truthy(Ci) andalso (xa_be_leaf_rw_arg(Ci, 1) =:= ['imm-i', 0])) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ci, 0));
        false -> nil
    end,
    Si = case al_truthy(Sv) of
        true -> xa_be_leaf_rw_dop(Ref, Sv, "l.add");
        false -> nil
    end,
    X0 = case al_truthy(Si) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Si, 0));
        false -> nil
    end,
    X1 = case al_truthy(Si) of
        true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Si, 1));
        false -> nil
    end,
    case (not (al_truthy(X0) andalso al_truthy(X1))) of
        true -> nil;
        false ->
            Av0 = xa_be_leaf_rw_av(An, Bn, [var, X0]),
            Av1 = xa_be_leaf_rw_av(An, Bn, [var, X1]),
            Ok0 = case (is_tuple(Av0) andalso element(1, Av0) =:= al_vec) of
                true ->
                    case al_truthy(xa_be_leaf_iv_z(Av0)) of
                        true ->
                            case (is_tuple(Av1) andalso element(1, Av1) =:= al_vec) of
                                true ->
                                    xa_be_leaf_iv_z(Av1);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            Idom = maps:get("idom", An, nil),
            Blks = maps:get("blks", maps:get("cfg", An, nil), nil),
            case al_truthy(Ok0) of
                true ->
                    case case (xa_be_leaf_iv_lo(Av0) > 0) of
                        true ->
                            case (xa_be_leaf_iv_lo(Av1) >= 0) of
                                true ->
                                    begin
                                        Nid = xa_be_leaf_rw_dom_lt_nid(
                                            Ref,
                                            An,
                                            Idom,
                                            Blks,
                                            Bi,
                                            Bi,
                                            X1,
                                            xa_be_leaf_rw_untag_of(Ref, An, Bn, X1),
                                            64
                                        ),
                                        case al_truthy(Nid) of
                                            true ->
                                                xa_be_leaf_rw_dom_ovf_ok_p(Ref, An, Idom, Blks, Bi, Bi, xa_be_leaf_rw_word_id(Ref, X0), Nid, 64);
                                            false -> nil
                                        end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (xa_be_leaf_iv_lo(Av1) > 0) of
                                true ->
                                    case (xa_be_leaf_iv_lo(Av0) >= 0) of
                                        true ->
                                            begin
                                                Nid_1 = xa_be_leaf_rw_dom_lt_nid(
                                                    Ref,
                                                    An,
                                                    Idom,
                                                    Blks,
                                                    Bi,
                                                    Bi,
                                                    X0,
                                                    xa_be_leaf_rw_untag_of(Ref, An, Bn, X0),
                                                    64
                                                ),
                                                case al_truthy(Nid_1) of
                                                    true ->
                                                        xa_be_leaf_rw_dom_ovf_ok_p(Ref, An, Idom, Blks, Bi, Bi, xa_be_leaf_rw_word_id(Ref, X1), Nid_1, 64);
                                                    false -> nil
                                                end
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end
                    end;
                false -> nil
            end
    end.

%% Normalized trap kind of terminator `tm` (string), or `nil` when `tm` is not a trap or has no valid kind.
xa_be_leaf_rw_trap_kind(Tm) ->
    case (al_str(xa_air_term_op(Tm)) =:= "trap") of
        true ->
            As = xa_air_term_args(Tm),
            case (is_list(As) andalso As =/= []) of
                true -> xa_air_v_trap_kind_norm(al_car(As));
                false -> nil
            end;
        false -> nil
    end.

%% True when `tm` is a non-bail, non-`div0` AIR `trap` terminator eligible for `R8e` read-only cold-error outlining
%% (`"div0"` stays strictly under `R8` so division-after-read witnesses remain fail-closed).
xa_be_leaf_rw_r8e_trap_p(Tm) ->
    K = xa_be_leaf_rw_trap_kind(Tm),
    (is_list(K) andalso (not (K =:= "leaf_bail")) andalso (not (K =:= "div0"))).

%% True when block b is a terminal cold error/panic/trap block (zero outgoing CFG edges back to normal execution):
%% rejects `"leaf_bail"` and `"div0"` up front; when `b`'s final instruction is `call.rt`, unconditionally requires
%% the callee to be in the cold non-div0 error allowlist (regardless of whether `b` ends in `trap` or `ret`);
%% otherwise requires a non-bail, non-`div0` `(trap ...)` terminator (e.g. `(error "msg")` or bare `(trap bounds)`).
xa_be_leaf_rw_r8e_blk_ok_p(Ref, B) ->
    Tm = xa_be_leaf_rb_term(B),
    Top = xa_be_leaf_rw_top(B),
    Tk = xa_be_leaf_rw_trap_kind(Tm),
    Is = xa_be_leaf_rb_insts(B),
    LastI = case (is_list(Is) andalso Is =/= []) of
        true -> xa_be_leaf_last(Is);
        false -> nil
    end,
    CallP = case al_truthy(LastI) of true -> (xa_be_leaf_rw_op(LastI) =:= "call.rt"); false -> nil end,
    Rs = case al_truthy(CallP) of
        true -> xa_be_leaf_rw_rt_sym(LastI);
        false -> ""
    end,
    case (not al_truthy(xa_be_leaf_rw_bail_term_p(Tm))) of
        true ->
            case (not (Tk =:= "div0")) of
                true ->
                    case al_truthy(xa_be_leaf_rw_local_defs_p(Ref, B)) of
                        true ->
                            case al_truthy(xa_be_leaf_rw_r8_body_ok_p(Ref, B)) of
                                true ->
                                    case al_truthy(CallP) of
                                        true ->
                                            case ((Top =:= "trap") orelse (Top =:= "ret")) of
                                                true ->
                                                    xa_set_has(
                                                        Rs,
                                                        " rt_error rt_err_user rt_err_type rt_err_not_num rt_err_not_str rt_err_i64_msg rt_prim_oob rt_prim_oob_val rt_ffi_trap_msg rt_ffi_err_int_ovf rt_ffi_sb_cap_val rt_ffi_sb_cap_i64 rt_w1d_err_not_num_val rt_w1d_err_vsz_val rt_w1d_err_not_i32v_val rt_w1d_err_not_i64v_val rt_w1d_err_not_u8v_val rt_w1d_err_not_f64v_val rt_w1d_err_i32_rng_val "
                                                    );
                                                false -> nil
                                            end;
                                        false -> xa_be_leaf_rw_r8e_trap_p(Tm)
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% (R8e) Read-only terminal cold-error outlining: rewrites a non-entry terminal error/trap block `bn` with
%% `wr-touched[bn] == false` (zero foreign stores, zero `l.memcpy`, zero FP ops, zero `l.popcnt`, zero unwitnessed
%% divisions, and zero calls on any path from entry; only pure ALU, constant-offset private stack scratch, and
%% read-only integer loads may precede it) to `(trap "leaf_bail")`, recording `bn` in `"ro-err-blks"` for per-exit
%% AIR and dual-label MIR verification. Never touches `R6` return checks or value-returning fallbacks.
xa_be_leaf_rw_r8e(Ref, Bn) ->
    Ord = maps:get("order", Ref, nil),
    B = case ((is_list(Ord) andalso Ord =/= []) andalso (not (Bn =:= al_car(Ord)))) of
        true -> xa_be_leaf_rw_blk(Ref, Bn);
        false -> nil
    end,
    case ((B =:= nil orelse B =:= []) orelse (not al_truthy(xa_be_leaf_rw_r8e_blk_ok_p(Ref, B)))) of
        true -> fail;
        false ->
            Rt = xa_be_leaf_rw_touched_core(Ref, true),
            Ref1 = al_car(Rt),
            Wt = al_cdr(Rt),
            case maps:is_key(Bn, Wt) of
                true -> fail;
                false ->
                    R2 = xa_be_leaf_rw_prune(
                        xa_be_leaf_rw_log(
                            xa_be_leaf_rw_put_blk(
                                Ref1,
                                xa_be_leaf_rb_mk(
                                    Bn,
                                    xa_be_leaf_rb_params(B),
                                    nil,
                                    xa_be_leaf_rw_bail_term(),
                                    xa_be_leaf_rb_attrs(B)
                                )
                            ),
                            [r8, Bn]
                        )
                    ),
                    case (not al_truthy(xa_be_leaf_rw_has_ret_p(R2))) of
                        true -> fail;
                        false -> xa_be_leaf_rw_dirty(al_put(R2, "ro-err-blks", al_put(maps:get("ro-err-blks", R2, nil), Bn, true)))
                    end
            end
    end.

%% True when runtime symbol `rs` is a scalar FFI read/write/ptr-add fallback (must be proved by R1/R3/R3w or
%% remain strict `R8` under Theorem 2 Test #5, never outlined by `R8ncro`).
xa_be_leaf_rw_scalar_ffi_fb_p(Rs) ->
    case (al_len(Rs) > 11) of
        true ->
            case al_truthy(string_eq_at(Rs, 0, "rt_ffi_")) of
                true ->
                    xa_set_has(
                        Rs,
                        " rt_ffi_read_u8 rt_ffi_read_u16 rt_ffi_read_i32 rt_ffi_read_u32 rt_ffi_read_u32_be rt_ffi_read_i64 rt_ffi_read_i64_fx rt_ffi_read_u64 rt_ffi_read_u64_be rt_ffi_read_f32 rt_ffi_read_f64 rt_ffi_read_f32_u rt_ffi_read_f64_u rt_ffi_write_u8 rt_ffi_write_u16 rt_ffi_write_i32 rt_ffi_write_u32_be rt_ffi_write_i64 rt_ffi_write_u64_be rt_ffi_write_f32 rt_ffi_write_f64 rt_ffi_write_f32_u rt_ffi_write_f64_u rt_ffi_ptr_add "
                    );
                false -> nil
            end;
        false -> nil
    end.

%% True when decoded runtime callee name `rs` is `rt_div_zero` or a scalar FFI fallback.
xa_be_leaf_rw_excl_rt_p(Rs) ->
    case is_list(Rs) of
        true ->
            case (Rs =:= "rt_div_zero") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_be_leaf_rw_scalar_ffi_fb_p(Rs)
            end;
        false -> nil
    end.

%% True when instruction list `is` contains a scalar FFI fallback call or `rt_div_zero` (any `xa-air-v-callee-name` encoding).
xa_be_leaf_rw_has_excl_call_p(Is) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> nil;
        false -> case ((xa_be_leaf_rw_op(al_car(Is)) =:= "call.rt") andalso
            al_truthy(xa_be_leaf_rw_excl_rt_p(xa_air_v_callee_name(xa_air_inst_args(al_car(Is)))))) of
            true -> true;
            false -> xa_be_leaf_rw_has_excl_call_p(al_cdr(Is))
        end
    end.

%% True when terminator `tm` is an `R8ncro`-excluded `"div0"` trap or `tailcall.rt` targeting `rt_div_zero`/scalar FFI.
xa_be_leaf_rw_excl_term_p(Tm) ->
    case (xa_be_leaf_rw_trap_kind(Tm) =:= "div0") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_str(xa_air_term_op(Tm)) =:= "tailcall.rt") of
                true ->
                    xa_be_leaf_rw_excl_rt_p(xa_air_v_callee_name(xa_air_term_args(Tm)));
                false -> nil
            end
    end.

%% True when block `b` carries an `R8ncro`-excluded `div0` trap, `rt_div_zero`, or scalar FFI fallback call/tailcall.
xa_be_leaf_rw_r8ncro_excl_blk_p(B) ->
    case al_truthy(B) of
        true ->
            case xa_be_leaf_rw_excl_term_p(xa_be_leaf_rb_term(B)) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_be_leaf_rw_has_excl_call_p(xa_be_leaf_rb_insts(B))
            end;
        false -> nil
    end.

%% Collect into `acc` (`bn -> t`) every block in `order` carrying an `R8ncro`-excluded `div0`/scalar-FFI site.
xa_be_leaf_rw_excl_blks(Ref, Order, Acc) ->
    case (Order =:= nil orelse Order =:= []) of
        true -> Acc;
        false ->
            Bn = al_car(Order),
            B = xa_be_leaf_rw_blk(Ref, Bn),
            xa_be_leaf_rw_excl_blks(
                Ref,
                al_cdr(Order),
                case al_truthy(xa_be_leaf_rw_r8ncro_excl_blk_p(B)) of
                    true -> al_put(Acc, Bn, true);
                    false -> Acc
                end
            )
    end.

%% Propagate `"r8ncro-excl"` across a block split (`bn` -> prefix `bn` + continuation `cn` in `R9g`/`R5aloop`/`R17`).
xa_be_leaf_rw_excl_split(Ref, Bn, Cn) ->
    Ex = maps:get("r8ncro-excl", Ref, nil),
    case (not (is_map(Ex) andalso al_truthy(maps:get(Bn, Ex, nil)))) of
        true -> Ref;
        false ->
            Bk = xa_be_leaf_rw_r8ncro_excl_blk_p(xa_be_leaf_rw_blk(Ref, Bn)),
            Ck = xa_be_leaf_rw_r8ncro_excl_blk_p(xa_be_leaf_rw_blk(Ref, Cn)),
            al_put(Ref, "r8ncro-excl", al_put(al_put(Ex, Bn, case al_truthy(Bk) of
    true -> true;
    false -> nil
end), Cn, case (al_truthy(Ck) orelse (not al_truthy(Bk))) of
    true -> true;
    false -> nil
end))
    end.

%% True when any active block name in `ex` (`bn -> t`) has been deleted from `ref`.
xa_be_leaf_rw_excl_missing_p(Ref, Ex) ->
    case (not is_map(Ex)) of
        true -> nil;
        false -> xa_be_leaf_rw_excl_missing_ks(Ref, Ex, maps:keys(Ex))
    end.

xa_be_leaf_rw_excl_missing_ks(Ref, Ex, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case (al_truthy(maps:get(al_car(Ks), Ex, nil)) andalso al_null(xa_be_leaf_rw_blk(Ref, al_car(Ks)))) of
            true -> true;
            false -> xa_be_leaf_rw_excl_missing_ks(Ref, Ex, al_cdr(Ks))
        end
    end.

%% (R8ncro) Read-only general cold-arm bailout: rewrites a non-entry block `bn` with `wr-touched[bn] == false`
%% (only pure ALU, constant-offset private stack scratch, and read-only GPR integer loads may precede `bn`; zero
%% foreign stores, `l.memcpy`, FP ops, `l.popcnt`, unwitnessed divisions, or calls) to `(trap "leaf_bail")` and
%% records `bn` in `"ro-err-blks"` for per-exit AIR and dual-label MIR 3-state lattice verification. Unconditionally
%% refuses any block (or pruned dominated subgraph) containing `"div0"`, `rt_div_zero`, or a scalar FFI fallback,
%% and unions all live excluded block names into `"r8ncro-excl"` so downstream replay/shared-prefix steps reject
%% any transitive pruning of excluded blocks across resumed rounds.
xa_be_leaf_rw_r8nc_ro(Ref, Bn) ->
    Ord = maps:get("order", Ref, nil),
    B = case ((is_list(Ord) andalso Ord =/= []) andalso (not (Bn =:= al_car(Ord)))) of
        true -> xa_be_leaf_rw_blk(Ref, Bn);
        false -> nil
    end,
    Tm = case al_truthy(B) of
        true -> xa_be_leaf_rb_term(B);
        false -> nil
    end,
    case ((B =:= nil orelse B =:= []) orelse
        al_truthy(xa_be_leaf_rw_bail_term_p(Tm)) orelse
        al_truthy(xa_be_leaf_rw_r8ncro_excl_blk_p(B))) of
        true -> fail;
        false ->
            Rt = xa_be_leaf_rw_touched_core(Ref, true),
            Ref1 = al_car(Rt),
            Wt = al_cdr(Rt),
            case maps:is_key(Bn, Wt) of
                true -> fail;
                false ->
                    Ex0 = maps:get("r8ncro-excl", Ref1, nil),
                    Ex1 = xa_be_leaf_rw_excl_blks(
                        Ref1,
                        maps:get("order", Ref1, nil),
                        case is_map(Ex0) of
                            true -> Ex0;
                            false -> #{}
                        end
                    ),
                    R2 = xa_be_leaf_rw_prune(
                        xa_be_leaf_rw_log(
                            xa_be_leaf_rw_put_blk(
                                Ref1,
                                xa_be_leaf_rb_mk(
                                    Bn,
                                    xa_be_leaf_rb_params(B),
                                    nil,
                                    xa_be_leaf_rw_bail_term(),
                                    xa_be_leaf_rb_attrs(B)
                                )
                            ),
                            [r8, Bn]
                        )
                    ),
                    case ((not al_truthy(xa_be_leaf_rw_has_ret_p(R2))) orelse
                        al_truthy(xa_be_leaf_rw_excl_missing_p(R2, Ex1))) of
                        true -> fail;
                        false -> xa_be_leaf_rw_dirty(al_put(al_put(R2, "ro-err-blks", al_put(maps:get("ro-err-blks", R2, nil), Bn, true)), "r8ncro-excl", Ex1))
                    end
            end
    end.

%% Exact Castagnoli (0x82F63B78 = 2197175160) 256-entry CRC32C table as an immutable `.rodata` `'i32v` entry.
xa_be_leaf_crc32c_loop(I, C, K, Acc) ->
    case (K > 0) of
        true -> xa_be_leaf_crc32c_loop(
            I,
            ((C bsr 1) bxor case ((C band 1) =:= 1) of
                true -> 2197175160;
                false -> 0
            end),
            al_wrap((K - 1)),
            Acc
        );
        false -> case (I >= 256) of
            true -> [i32v, 256, lists:reverse(Acc)];
            false -> xa_be_leaf_crc32c_loop(al_wrap((I + 1)), al_wrap((I + 1)), 8, al_cons(C, Acc))
        end
    end.

%% Instruction-list effect trace for R17 replay logging.
xa_be_leaf_rw_r17_is_effs(Is, Acc) ->
    case (Is =:= nil orelse Is =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xa_be_leaf_rw_effect_op_p(xa_be_leaf_rw_op(al_car(Is)))) of
            true -> xa_be_leaf_rw_r17_is_effs(
                al_cdr(Is),
                al_cons(al_cons(xa_be_leaf_rw_op(al_car(Is)), xa_be_leaf_rw_d0(al_car(Is))), Acc)
            );
            false -> xa_be_leaf_rw_r17_is_effs(al_cdr(Is), Acc)
        end
    end.

%% AV of `o` at `bn`, meeting with the refined AV of `w` when `o = (l.fix.word w)` with `Z(w)` (same 64-bit word).
xa_be_leaf_rw_r17_av(Ref, An, Bn, O) ->
    A0 = xa_be_leaf_rw_av(An, Bn, O),
    Fi = xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(O), "l.fix.word"),
    Wo = case al_truthy(Fi) of
        true -> xa_be_leaf_rw_arg(Fi, 0);
        false -> nil
    end,
    A1 = case al_truthy(Wo) of
        true -> xa_be_leaf_rw_av(An, Bn, Wo);
        false -> nil
    end,
    case ((is_tuple(A0) andalso element(1, A0) =:= al_vec) andalso
        (is_tuple(A1) andalso element(1, A1) =:= al_vec) andalso
        al_truthy(xa_be_leaf_iv_z(A1))) of
        true -> xa_be_leaf_iv_meet(A0, A1);
        false -> A0
    end.

%% Shared bounds & AIR-builder helpers for R17 expansions (each expansion uses one fresh prefix `p` from `fresh`).
xa_be_leaf_rw_r17_avs(Ref, An, Bn, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_be_leaf_rw_r17_avs(
                Ref,
                An,
                Bn,
                al_cdr(Xs),
                al_cons(xa_be_leaf_rw_r17_av(Ref, An, Bn, al_car(Xs)), Acc)
            )
    end.

xa_be_leaf_rw_r17_fix_in_p(Av, Lo, Hi) ->
    case (is_tuple(Av) andalso element(1, Av) =:= al_vec) of
        true ->
            case al_truthy(xa_be_leaf_iv_z(Av)) of
                true ->
                    ((xa_be_leaf_iv_lo(Av) >= Lo) andalso (xa_be_leaf_iv_hi(Av) =< Hi));
                false -> nil
            end;
        false -> nil
    end.

xa_be_leaf_rw_r17_span_ok_p(Ap, Ao, Anv) ->
    case al_truthy(xa_be_leaf_rw_r17_fix_in_p(Ap, 8, (xa_be_leaf_iv_smax() - 2147483656))) of
        true ->
            case al_truthy(xa_be_leaf_rw_r17_fix_in_p(Ao, 0, 2147483648)) of
                true ->
                    case al_truthy(xa_be_leaf_rw_r17_fix_in_p(Anv, 0, 2147483648)) of
                        true ->
                            (((xa_be_leaf_iv_hi(Ap) + xa_be_leaf_iv_hi(Ao)) + xa_be_leaf_iv_hi(Anv)) =< (xa_be_leaf_iv_smax() - 8));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Compact R17 template interpreter: `(d op . args)` defaults dst type to `"i64"` (use `b1`/`val`/`ptr`/`i8`/`i32`
%% shorthand opcodes `vb`/`fw`/`i2p`/`ld8`/`ld32`/`ld64`/`st8`/`st64`/`st64m`/`z64`/`t8`/`hc`/`crt`/`+`/`-`/`*`/`&`/`|`/`^`/`~`/`<<`/`>>`/`>>s`/`==`/`!=`/`<`/`<=`/`>`/`>=`/`u<`/`u<=`/`u>`/`u>=`/`ctz`/`neg`)
%% so all 14 R17 templates fit in ~3.5 KiB total in `.data` with 0 B static cons `.bss`.
xa_be_leaf_rw_r17_eas(P, Env, As, Acc) ->
    case (As =:= nil orelse As =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(As),
            xa_be_leaf_rw_r17_eas(
                P,
                Env,
                al_cdr(As),
                al_cons(case is_number(A) of
                    true -> ['imm-i', A];
                    false -> case is_list(A) of
                        true -> [var, (P ++ A)];
                        false -> case (A =:= true) of
                            true -> ['imm-t'];
                            false -> case (A =:= nil) of
                                true -> ['imm-nil'];
                                false -> case is_atom(A) of
                                    true -> case A of
                                        kp1 -> ['imm-i', -7046029288634856825];
                                        kp2 -> ['imm-i', -4417276706812531889];
                                        kp3 -> ['imm-i', 1609587929392839161];
                                        kp4 -> ['imm-i', -8796714831421723037];
                                        kp5 -> ['imm-i', 2870177450012600261];
                                        km01 -> ['imm-i', 72340172838076673];
                                        km80 -> ['imm-i', -9187201950435737472];
                                        _ -> case maps:is_key(A, Env) of
                                            true -> maps:get(A, Env, nil);
                                            false -> [var, (P ++ al_str(A))]
                                        end
                                    end;
                                    false -> case (al_car(A) =:= ty) of
                                        true -> ['imm-type', al_str(al_nth(1, A))];
                                        false -> case (al_car(A) =:= sym) of
                                            true -> ['imm-sym', al_str(al_nth(1, A))];
                                            false -> ['imm-data', al_str(al_nth(1, A))]
                                        end
                                    end
                                end
                            end
                        end
                    end
                end, Acc)
            )
    end.

%% Decode compact R17 op alias `s` to AIR-L opcode string (zero static cons pairs in `.data`).
xa_be_leaf_rw_r17_op(S) ->
    case S of
        vb -> "l.val.bits";
        fw -> "l.fix.word";
        i2p -> "l.i64.to.ptr";
        hc -> "h.const";
        AlCase_1 when AlCase_1 =:= crt; AlCase_1 =:= crti -> "call.rt";
        '+' -> "l.add";
        '-' -> "l.sub";
        '*' -> "l.mul";
        '&' -> "l.and";
        'bor' -> "l.or";
        '^' -> "l.xor";
        '~' -> "l.not";
        neg -> "l.neg";
        '<<' -> "l.shl";
        '>>' -> "l.shr";
        '>>s' -> "l.sar";
        ctz -> "l.ctz";
        z64 -> "l.zext";
        t8 -> "l.trunc";
        '==' -> "l.eq";
        '!=' -> "l.ne";
        '<' -> "l.lt";
        '<=' -> "l.le";
        '>' -> "l.gt";
        '>=' -> "l.ge";
        'u<' -> "l.ult";
        'u<=' -> "l.ule";
        'u>' -> "l.ugt";
        'u>=' -> "l.uge";
        AlCase_2 when AlCase_2 =:= ld8; AlCase_2 =:= ld32; AlCase_2 =:= ld64 -> "l.loadx";
        AlCase_3 when AlCase_3 =:= st8; AlCase_3 =:= st64 -> "l.storex";
        st64m -> "l.store";
        _ -> nil
    end.

xa_be_leaf_rw_r17_eis(P, Env, Ss, Acc) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> lists:reverse(Acc);
        false ->
            S = al_car(Ss),
            D = al_nth(0, S),
            So = al_nth(1, S),
            case (So =:= rol) of
                true ->
                    Dn = (P ++ al_str(D)),
                    Xv = al_car(xa_be_leaf_rw_r17_eas(P, Env, [al_nth(2, S)], nil)),
                    K = al_nth(3, S),
                    I0 = xa_be_leaf_rw_mk((Dn ++ "a"), "i64", "l.shl", [Xv, ['imm-i', K]]),
                    I1 = xa_be_leaf_rw_mk((Dn ++ "b"), "i64", "l.shr", [Xv, ['imm-i', al_wrap((64 - K))]]),
                    I2 = xa_be_leaf_rw_mk(Dn, "i64", "l.or", [[var, (Dn ++ "a")], [var, (Dn ++ "b")]]),
                    xa_be_leaf_rw_r17_eis(P, Env, al_cdr(Ss), [I2 | [I1 | al_cons(I0, Acc)]]);
                false ->
                    Mop = xa_be_leaf_rw_r17_op(So),
                    Op = case al_truthy(Mop) of
                        true -> Mop;
                        false -> al_str(al_nth(2, S))
                    end,
                    Ty = case (Mop =:= nil orelse Mop =:= []) of
                        true -> al_str(So);
                        false ->
                            case So of
                                AlCase_1 when AlCase_1 =:= fw; AlCase_1 =:= hc; AlCase_1 =:= crt -> "val";
                                i2p -> "ptr";
                                AlCase_2 when AlCase_2 =:= t8; AlCase_2 =:= ld8 -> "i8";
                                ld32 -> "i32";
                                AlCase_3 when AlCase_3 =:= '=='; AlCase_3 =:= '!='; AlCase_3 =:= '<'; AlCase_3 =:= '<='; AlCase_3 =:= '>'; AlCase_3 =:= '>='; AlCase_3 =:= 'u<'; AlCase_3 =:= 'u<='; AlCase_3 =:= 'u>'; AlCase_3 =:= 'u>=' -> "b1";
                                _ -> "i64"
                            end
                    end,
                    Eas0 = xa_be_leaf_rw_r17_eas(
                        P,
                        Env,
                        case al_truthy(Mop) of
                            true -> al_cdr(al_cdr(S));
                            false -> al_cdr(al_cdr(al_cdr(S)))
                        end,
                        nil
                    ),
                    Eas = case (al_truthy(case So of
                            AlCase_4 when AlCase_4 =:= ld8; AlCase_4 =:= ld32; AlCase_4 =:= ld64 -> true;
                            _ -> nil
                        end) andalso
                        (xa_list_len(Eas0) =:= 2)) of
                        true -> xa_append_fast(Eas0, [['imm-i', 1], ['imm-i', 0]]);
                        false -> case (al_truthy(case So of
                                AlCase_5 when AlCase_5 =:= st8; AlCase_5 =:= st64 -> true;
                                _ -> nil
                            end) andalso
                            (xa_list_len(Eas0) =:= 3)) of
                            true -> [al_nth(0, Eas0), al_nth(1, Eas0), ['imm-i', 1], ['imm-i', 0], al_nth(2, Eas0)];
                            false -> Eas0
                        end
                    end,
                    As = case So of
                        AlCase_6 when AlCase_6 =:= z64; AlCase_6 =:= ld64; AlCase_6 =:= st64; AlCase_6 =:= st64m -> al_cons(['imm-type', "i64"], Eas);
                        ld32 -> al_cons(['imm-type', "i32"], Eas);
                        AlCase_7 when AlCase_7 =:= t8; AlCase_7 =:= ld8; AlCase_7 =:= st8 -> al_cons(['imm-type', "i8"], Eas);
                        _ -> Eas
                    end,
                    xa_be_leaf_rw_r17_eis(
                        P,
                        Env,
                        al_cdr(Ss),
                        al_cons(case (D =:= nil orelse D =:= []) of
                            true -> xa_air_mk_inst(nil, Op, As, nil, nil, nil);
                            false -> case (Op =:= "l.i64.to.ptr") of
                                true -> xa_air_mk_inst([[(P ++ al_str(D)), "ptr"]], Op, As, nil, nil, [["cap", "ffi"]]);
                                false -> xa_be_leaf_rw_mk((P ++ al_str(D)), Ty, Op, As)
                            end
                        end, Acc)
                    )
            end
    end.

xa_be_leaf_rw_r17_etm(P, Env, Tm) ->
    case (al_car(Tm) =:= j) of
        true ->
            xa_air_mk_term(
                "jump",
                [['blk-ref', (P ++ al_str(al_nth(1, Tm))), xa_be_leaf_rw_r17_eas(P, Env, al_nth(2, Tm), nil)]],
                nil,
                nil
            );
        false ->
            xa_air_mk_term(
                "br",
                [
                    [var, (P ++ al_str(al_nth(1, Tm)))],
                    ['blk-ref', (P ++ al_str(al_nth(2, Tm))), xa_be_leaf_rw_r17_eas(P, Env, al_nth(3, Tm), nil)],
                    ['blk-ref', (P ++ al_str(al_nth(4, Tm))), xa_be_leaf_rw_r17_eas(P, Env, al_nth(5, Tm), nil)]
                ],
                nil,
                nil
            )
    end.

%% Instantiate R17 template block parameter list `ps` under fresh prefix `p` (defaulting untyped params to `i64`).
xa_be_leaf_rw_r17_eps(P, Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            E = al_car(Ps),
            xa_be_leaf_rw_r17_eps(
                P,
                al_cdr(Ps),
                al_cons(case (is_list(E) andalso E =/= []) of
                    true -> [(P ++ al_str(al_car(E))), al_str(al_nth(1, E)), nil];
                    false -> [(P ++ al_str(E)), "i64", nil]
                end, Acc)
            )
    end.

xa_be_leaf_rw_r17_ebs(P, Env, Bs, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            B = al_car(Bs),
            At = case al_pairp(al_cdr(al_cdr(al_cdr(al_cdr(B))))) of
                true -> al_nth(4, B);
                false -> nil
            end,
            xa_be_leaf_rw_r17_ebs(
                P,
                Env,
                al_cdr(Bs),
                al_cons(xa_be_leaf_rb_mk(
                    (P ++ al_str(al_nth(0, B))),
                    xa_be_leaf_rw_r17_eps(P, al_nth(1, B), nil),
                    xa_be_leaf_rw_r17_eis(P, Env, al_nth(2, B), nil),
                    xa_be_leaf_rw_r17_etm(P, Env, al_nth(3, B)),
                    At
                ), Acc)
            )
    end.

%% Splice expanded blocks `(pre-extra pre-term new-blks jn jty bail-or-nil)` into block `bn` at `(pre . post)` for `dn`.
xa_be_leaf_rw_r17_commit(Ref, Bn, B, Pre, Post, Dn, PreIs, PreTm, NewBlks, Jn, Jty, Bail) ->
    R1 = xa_be_leaf_rw_put_blk(
        Ref,
        xa_be_leaf_rb_mk(
            Bn,
            xa_be_leaf_rb_params(B),
            xa_append_fast(Pre, PreIs),
            PreTm,
            xa_be_leaf_rb_attrs(B)
        )
    ),
    Pb = xa_be_leaf_rw_r17_put_bs(R1, NewBlks, nil, nil),
    R3 = xa_be_leaf_rw_put_blk(
        al_nth(0, Pb),
        xa_be_leaf_rb_mk(Jn, [[Dn, Jty, nil]], Post, xa_be_leaf_rb_term(B), nil)
    ),
    R4 = xa_be_leaf_rw_excl_split(
        al_put(R3, "order", xa_be_leaf_rw_splice(
            maps:get("order", R3, nil),
            Bn,
            xa_append_fast(al_cons(Bn, al_nth(1, Pb)), [Jn])
        )),
        Bn,
        Jn
    ),
    xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(R4, [r17, Bn, Jn, Dn, xa_be_leaf_rw_r17_is_effs(PreIs, nil), al_nth(2, Pb), Bail])).

xa_be_leaf_rw_r17_put_bs(Ref, Bs, Nms, Effs) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> [Ref, lists:reverse(Nms), lists:reverse(Effs)];
        false ->
            B = al_car(Bs),
            xa_be_leaf_rw_r17_put_bs(
                xa_be_leaf_rw_put_blk(Ref, B),
                al_cdr(Bs),
                al_cons(xa_be_leaf_rb_name(B), Nms),
                al_cons(al_cons(xa_be_leaf_rb_name(B), xa_be_leaf_rw_r17_is_effs(xa_be_leaf_rb_insts(B), nil)), Effs)
            )
    end.

%% Parse a flat-string R17 template `(pre-tpl tm-tpl blks-tpl)` on demand (zero static cons/GC-root bloat in `.data`/`.bss`).
xa_be_leaf_rw_r17_p(S, Bp) ->
    Xs = xa_std_parse_lisp(S),
    [al_nth(0, Xs), al_nth(1, Xs), al_nth(2, Xs), Bp].

%% Single-engine R17 template expansion: `(pre-tpl tm-tpl blks-tpl bail-p)` -> 1 shared `fresh`/`eis`/`ebs`/`commit`.
xa_be_leaf_rw_r17_spec(Ref, An, Bn, Rs, Args, Avs, Pre) ->
    Z0 = xa_be_leaf_iv_const(0),
    Na = xa_list_len(Args),
    Pse = "((pw vb a1)(pb >> pw 3)(pp i2p pb)(sw vb a2)(sv >>s sw 3)(ew vb a3)(ev >>s ew 3)",
    case ((Rs =:= "rt_ffi_crc32c") andalso
        (Na =:= 3) andalso
        al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(0, Avs), Z0, al_nth(1, Avs)))) of
        true -> Bp = case (xa_be_leaf_iv_hi(al_nth(1, Avs)) > 2048) of
            true ->
                case (not maps:is_key(Bn, xa_be_leaf_rw_touched(Ref))) of
                    true ->
                        xa_be_leaf_rw_r9g_pre_ok_p(Ref, An, Bn, Pre);
                    false -> nil
                end;
            false -> nil
        end,
        xa_be_leaf_rw_r17_p(
            ("((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3)(tb hc (dt __leaf_crc32c_t0))" ++ case al_truthy(Bp) of
                true -> "(g u<= nv 32))(b g h (0 4294967295) _bl nil)";
                false -> ")(j h (0 4294967295))"
            end ++ "((h (i c)((lc < i nv))(b lc b nil d nil))(b nil((b8 ld8 pp i)(bz z64 b8)(xr ^ c bz)(ix & xr 255)(t3 ld32 tb ix 4 11)(tz z64 t3)(cs >> c 8)(c1 ^ cs tz)(i1 + i 1))(j h (i1 c1)))(d nil((fx ^ c 4294967295)(fa & fx 4294967295)(fs << fa 3)(f fw fs))(j _j (f))))"),
            Bp
        );
        false -> case ((Rs =:= "rt_ffi_find_byte") andalso
            (Na =:= 5) andalso
            al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(0, Avs), Z0, al_nth(2, Avs))) andalso
            al_truthy(xa_be_leaf_rw_r17_fix_in_p(al_nth(1, Avs), 0, xa_be_leaf_iv_smax())) andalso
            al_truthy(xa_be_leaf_rw_r17_fix_in_p(al_nth(3, Avs), 0, 2040)) andalso
            al_truthy(xa_be_leaf_rw_r17_le_dom_p(Ref, An, Bn, al_nth(2, Args), al_nth(3, Args)))) of
            true -> xa_be_leaf_rw_r17_p(
                (Pse ++ "(bw vb a4)(bv >>s bw 3)(rp * bv km01)(l8 - ev 8))(j sh (sv))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 pp i)(x ^ w rp)(x1 - x km01)(nx ~ x)(m0 & x1 nx)(m & m0 km80)(cm != m 0))(b cm ht nil sn nil))(ht nil((tz ctz m)(by >> tz 3)(fi + i by)(fs << fi 3)(f fw fs))(j _j (f)))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti ev))(b c2 tb nil ms nil))(tb nil((b8 ld8 pp ti)(bz z64 b8)(ce == bz bv))(b ce h2 nil tn nil))(h2 nil((ts << ti 3)(tw fw ts))(j _j (tw)))(tn nil((t1 + ti 1))(j th (t1)))(ms nil((m1 hc -1))(j _j (m1))))"),
                nil
            );
            false -> case ((Rs =:= "rt_ffi_memeq") andalso
                (Na =:= 6) andalso
                al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(0, Avs), al_nth(1, Avs), al_nth(4, Avs))) andalso
                al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(2, Avs), al_nth(3, Avs), al_nth(4, Avs)))) of
                true -> xa_be_leaf_rw_r17_p(
                    "((w1 vb a1)(b1 >> w1 3)(o1 vb a2)(v1 >>s o1 3)(q1 + b1 v1)(p1 i2p q1)(w2 vb a3)(b2 >> w2 3)(o2 vb a4)(v2 >>s o2 3)(q2 + b2 v2)(p2 i2p q2)(nw vb a5)(nv >>s nw 3)(l8 - nv 8))(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((u1 ld64 p1 i)(u2 ld64 p2 i)(ce == u1 u2))(b ce sn nil nq nil))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil eq nil))(tb nil((x1 ld8 p1 ti)(z1 z64 x1)(x2 ld8 p2 ti)(z2 z64 x2)(cb == z1 z2))(b cb tn nil nq nil))(tn nil((t1 + ti 1))(j th (t1)))(eq nil((vt hc t))(j _j (vt)))(nq nil((vn hc nil))(j _j (vn))))",
                    nil
                );
                false -> case ((Rs =:= "rt_ffi_memset") andalso
                    (Na =:= 4) andalso
                    al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(0, Avs), Z0, al_nth(2, Avs))) andalso
                    al_truthy(xa_be_leaf_rw_r17_fix_in_p(al_nth(1, Avs), 0, 2040))) of
                    true -> xa_be_leaf_rw_r17_p(
                        "((dw vb a1)(db >> dw 3)(dp i2p db)(bw vb a2)(bv >>s bw 3)(b8 t8 bv)(rp * bv km01)(nw vb a3)(nv >>s nw 3)(l8 - nv 8))(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((nil st64 dp i rp)(i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil _j (a3)))(tb nil((nil st8 dp ti b8)(t1 + ti 1))(j th (t1))))",
                        nil
                    );
                    false -> case (((Rs =:= "rt_ffi_memcpy") andalso
                            (Na =:= 4) andalso
                            al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(0, Avs), Z0, al_nth(2, Avs))) andalso
                            al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(1, Avs), Z0, al_nth(2, Avs)))) orelse
                        ((Rs =:= "rt_ffi_copy_at") andalso
                            (Na =:= 6) andalso
                            al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(0, Avs), al_nth(1, Avs), al_nth(4, Avs))) andalso
                            al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(2, Avs), al_nth(3, Avs), al_nth(4, Avs))))) of
                        true -> CatP = (Na =:= 6),
                        xa_be_leaf_rw_r17_p(
                            (case al_truthy(CatP) of
                                true -> "((dw vb a1)(db >> dw 3)(do vb a2)(dv >>s do 3)(da + db dv)(dp i2p da)(sw vb a3)(sb >> sw 3)(so vb a4)(sv >>s so 3)(sa + sb sv)(sp i2p sa)(nw vb a5)(nv >>s nw 3)(l8 - nv 8))";
                                false -> "((dw vb a1)(db >> dw 3)(dp i2p db)(sw vb a2)(sb >> sw 3)(sp i2p sb)(nw vb a3)(nv >>s nw 3)(l8 - nv 8))"
                            end ++ "(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 sp i)(nil st64 dp i w)(i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil _j (" ++ case al_truthy(CatP) of
                                true -> "a5";
                                false -> "a3"
                            end ++ ")))(tb nil((b8 ld8 sp ti)(nil st8 dp ti b8)(t1 + ti 1))(j th (t1))))"),
                            nil
                        );
                        false -> xa_be_leaf_rw_r17_spec_b(Ref, An, Bn, Rs, Args, Avs, Pse)
                    end
                end
            end
        end
    end.

%% Generate one XXH64 stripe round (`m-p = nil`) or lane-merge round (`m-p = t`) template string for lane `j`.
xa_be_leaf_rw_r17_xxh_s(MP, J, A) ->
    K = al_str(J),
    case al_truthy(MP) of
        true -> ("(t" ++ K ++ " * v" ++ K ++ " kp2)(u" ++ K ++ "c rol t" ++ K ++ " 31)(u" ++ K ++ " * u" ++ K ++ "c kp1)(x" ++ K ++ " ^ " ++ A ++ " u" ++ K ++ ")(y" ++ K ++ " * x" ++ K ++ " kp1)(z" ++ K ++ " + y" ++ K ++ " kp4)");
        false -> ("(w" ++ K ++ " ld64 pp si 1 " ++ al_str(A) ++ ")(m" ++ K ++ " * w" ++ K ++ " kp2)(q" ++ K ++ " + v" ++ K ++ " m" ++ K ++ ")(r" ++ K ++ " rol q" ++ K ++ " 31)(n" ++ K ++ " * r" ++ K ++ " kp1)")
    end.

%% Exact upstream XXH64 R17 template (`rt_ffi_xxh64`, 4-lane stripe + 8/4/1 tail + avalanche).
xa_be_leaf_rw_r17_xxh64(RawSeedP) ->
    xa_be_leaf_rw_r17_p(
        (case al_truthy(RawSeedP) of
            true -> "((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3))(j kj (a3))(";
            false -> "((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3)(kw vb a3)(kt & kw 7)(kf == kt 0))(b kf kfx nil kcl nil)((kfx nil((k0 >>s kw 3))(j kj (k0)))(kcl nil((k1 crti (sym rt_w1d_val_to_low_u64) a3))(j kj (k1))(\"cold\"))"
        end ++ "(kj (kv)((g32 >= nv 32))(b g32 s0 nil sm nil))(s0 nil((v1a + kv kp1)(v10 + v1a kp2)(v20 + kv kp2)(v40 - kv kp1)(l32 - nv 32))(j sl (0 v10 v20 kv v40)))(sl (si v1 v2 v3 v4)((sc <= si l32))(b sc sb nil sd nil))(sb nil(" ++ xa_be_leaf_rw_r17_xxh_s(nil, 1, 0) ++ xa_be_leaf_rw_r17_xxh_s(nil, 2, 8) ++ xa_be_leaf_rw_r17_xxh_s(nil, 3, 16) ++ xa_be_leaf_rw_r17_xxh_s(nil, 4, 24) ++ "(si2 + si 32))(j sl (si2 n1 n2 n3 n4)))(sd nil((c1 rol v1 1)(c2 rol v2 7)(c3 rol v3 12)(c4 rol v4 18)(h0a + c1 c2)(h0b + c3 c4)(h00 + h0a h0b)" ++ xa_be_leaf_rw_r17_xxh_s(true, 1, "h00") ++ xa_be_leaf_rw_r17_xxh_s(true, 2, "z1") ++ xa_be_leaf_rw_r17_xxh_s(true, 3, "z2") ++ xa_be_leaf_rw_r17_xxh_s(true, 4, "z3") ++ ")(j ta (si z4)))(sm nil((hs + kv kp5))(j ta (0 hs)))(ta (ti h0)((h1 + h0 nv)(l8 - nv 8))(j t8h (ti h1)))(t8h (i8 h8)((c8 <= i8 l8))(b c8 t8b nil t4 nil))(t8b nil((w8 ld64 pp i8)(p8 * w8 kp2)(q8 rol p8 31)(k8 * q8 kp1)(x8 ^ h8 k8)(d8 rol x8 27)(e8 * d8 kp1)(h8n + e8 kp4)(i8n + i8 8))(j t8h (i8n h8n)))(t4 nil((l4 - nv 4)(c40 <= i8 l4))(b c40 t4b nil t1h (i8 h8)))(t4b nil((w40 ld32 pp i8)(w4z z64 w40)(k4 * w4z kp1)(x40 ^ h8 k4)(d4 rol x40 23)(e4 * d4 kp2)(h4n + e4 kp3)(i4n + i8 4))(j t1h (i4n h4n)))(t1h (i1 h1a)((c10 < i1 nv))(b c10 t1b nil av nil))(t1b nil((b10 ld8 pp i1)(b1z z64 b10)(k10 * b1z kp5)(x10 ^ h1a k10)(d1 rol x10 11)(h1n * d1 kp1)(i1n + i1 1))(j t1h (i1n h1n)))(av nil((av1 >> h1a 33)(av2 ^ h1a av1)(av3 * av2 kp2)(av4 >> av3 29)(av5 ^ av3 av4)(av6 * av5 kp3)(av7 >> av6 32)(hf ^ av6 av7)(rv crt (sym rt_w1d_u64_to_val) hf))(j _j (rv))))"),
        nil
    ).

%% R17 template builder for LEB128/ZigZag read (`zz-p = nil/t`) and write (`zz-p = nil/t`).
xa_be_leaf_rw_r17_read_leb(ZzP, Pse) ->
    xa_be_leaf_rw_r17_p(
        (Pse ++ "(ow vb a4)(ob >> ow 3)(fw vb a5)(fv >>s fw 3)(oa + ob fv)(op i2p oa)(ce >= sv ev))(b ce er nil f0 nil)((er nil((m1 hc -1))(j _j (m1)))(f0 nil((b0 ld8 pp sv)(z0 z64 b0)(c0 < z0 128)(p1 + sv 1))(b c0 st (z0 p1) lp0 nil))(lp0 nil((q0 & z0 127))(j lh (p1 q0 7)))(lh (p ac sh)((cs < sh 63))(b cs lb nil b9c nil))(lb nil((cp >= p ev))(b cp er nil lb2 nil))(lb2 nil((bi ld8 pp p)(bz z64 bi)(p2 + p 1)(bm & bz 127)(bs << bm sh)(q2 bor ac bs)(hi & bz 128)(cd == hi 0)(sh2 + sh 7))(b cd st (q2 p2) lh (p2 q2 sh2)))(b9c nil((cp9 >= p ev))(b cp9 er nil b9 nil))(b9 nil((b98 ld8 pp p)(b9z z64 b98)(ov9 u> b9z 1)(b9s << b9z 63)(q9 bor ac b9s)(p9 + p 1))(b ov9 er nil st (q9 p9)))" ++ case al_truthy(ZzP) of
            true -> "(st (rv0 rp)((zs >> rv0 1)(za & rv0 1)(zn neg za)(zv ^ zs zn)(nil st64m op 0 zv)(rs << rp 3)(rw fw rs))(j _j (rw))))";
            false -> "(st (rv0 rp)((nil st64m op 0 rv0)(rs << rp 3)(rw fw rs))(j _j (rw))))"
        end),
        nil
    ).

%% Build R17 LEB128/ZigZag write template string (`zz-p` = zigzag, `raw-u-p` = untagged `raw-u64-mod` input).
xa_be_leaf_rw_r17_write_leb(ZzP, RawUP, Pse) ->
    xa_be_leaf_rw_r17_p(
        (Pse ++ case al_truthy(ZzP) of
            true -> "(vw vb a4)(vs >>s vw 3)(vl << vs 1)(vr >>s vs 63)(u0 ^ vl vr)(ce >= sv ev))";
            false -> case al_truthy(RawUP) of
                true -> "(u0 + a4 0)(ce >= sv ev))";
                false -> "(vw vb a4)(u0 >> vw 3)(ce >= sv ev))"
            end
        end ++ "(b ce er nil f0 nil)((er nil((m1 hc -1))(j _j (m1)))(f0 nil((c1 u< u0 128))(b c1 f1 nil ch (u0 1)))(f1 nil((b0 t8 u0)(nil st8 pp sv b0)(p1 + sv 1)(s1 << p1 3)(w1 fw s1))(j _j (w1)))(ch (tt nd)((ct u>= tt 128))(b ct cb nil ck nil))(cb nil((t2 >> tt 7)(n2 + nd 1))(j ch (t2 n2)))(ck nil((pe + sv nd)(ov > pe ev))(b ov er nil wh (sv u0)))(wh (wp wv)((cw2 u>= wv 128))(b cw2 wb nil wd nil))(wb nil((wm & wv 127)(wo bor wm 128)(w8 t8 wo)(nil st8 pp wp w8)(wp2 + wp 1)(wv2 >> wv 7))(j wh (wp2 wv2)))(wd nil((wf8 t8 wv)(nil st8 pp wp wf8)(wpf + wp 1)(ws << wpf 3)(ww fw ws))(j _j (ww))))"),
        nil
    ).

%% Second half of R17 specs (XXH64, JSON WS/special SWAR, `.rodata` span_eq, LEB128/ZigZag read/write).
xa_be_leaf_rw_r17_spec_b(Ref, An, Bn, Rs, Args, Avs, Pse) ->
    Z0 = xa_be_leaf_iv_const(0),
    Na = xa_list_len(Args),
    case ((Rs =:= "rt_ffi_xxh64") andalso
        (Na =:= 4) andalso
        al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(0, Avs), Z0, al_nth(1, Avs)))) of
        true -> Sn = xa_be_leaf_rw_vname(al_nth(3, Args)),
        Stg = case al_truthy(Sn) of
            true -> maps:get(Sn, maps:get("tags", Ref, nil), nil);
            false -> nil
        end,
        RawP = case al_truthy(Sn) of
            true ->
                ((xa_be_leaf_rw_ty(Ref, Sn) =:= "i64") andalso (Stg =:= "raw-u64-mod"));
            false -> nil
        end,
        Ok = case RawP of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                case case al_vecp(al_nth(2, Avs)) of true -> xa_be_leaf_iv_z(al_nth(2, Avs)); false -> nil end of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        ((Stg =:= "tagged-60-unsigned") orelse (Stg =:= "tagged-61-signed"))
                end
        end,
        case al_truthy(Ok) of
            true -> xa_be_leaf_rw_r17_xxh64(RawP);
            false -> nil
        end;
        false -> case ((Rs =:= "rt_ffi_skip_json_ws") andalso
            (Na =:= 4) andalso
            al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(0, Avs), Z0, al_nth(2, Avs))) andalso
            al_truthy(xa_be_leaf_rw_r17_fix_in_p(al_nth(1, Avs), 0, xa_be_leaf_iv_smax())) andalso
            al_truthy(xa_be_leaf_rw_r17_le_dom_p(Ref, An, Bn, al_nth(2, Args), al_nth(3, Args)))) of
            true -> xa_be_leaf_rw_r17_p(
                (Pse ++ ")(j h (sv))((h (i)((c < i ev))(b c b nil d nil))(b nil((b8 ld8 pp i)(bz z64 b8)(cg > bz 32))(b cg d nil b2 nil))(b2 nil((sh >> 4294977024 bz)(m & sh 1)(cw != m 0)(i1 + i 1))(b cw h (i1) d nil))(d nil((fs << i 3)(f fw fs))(j _j (f))))"),
                nil
            );
            false -> case ((Rs =:= "rt_ffi_find_json_special") andalso
                (Na =:= 4) andalso
                al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(0, Avs), Z0, al_nth(2, Avs))) andalso
                al_truthy(xa_be_leaf_rw_r17_fix_in_p(al_nth(1, Avs), 0, xa_be_leaf_iv_smax())) andalso
                al_truthy(xa_be_leaf_rw_r17_le_dom_p(Ref, An, Bn, al_nth(2, Args), al_nth(3, Args)))) of
                true -> xa_be_leaf_rw_r17_p(
                    (Pse ++ "(l8 - ev 8))(j sh (sv))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 pp i)(q ^ w 2459565876494606882)(b ^ w 6655295901103053916)(w0 - w 2314885530818453536)(lo bor w w0)(q1 - q km01)(nq ~ q)(mq & q1 nq)(b1 - b km01)(nb ~ b)(mb & b1 nb)(m0 bor mq mb)(m1 bor lo m0)(m & m1 km80)(cm != m 0))(b cm ht nil sn nil))(ht nil((tz ctz m)(by >> tz 3)(fi + i by)(fs << fi 3)(f fw fs))(j _j (f)))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti ev))(b c2 tb nil ms nil))(tb nil((b8 ld8 pp ti)(bz z64 b8)(bd - bz 32)(s1 u> bd 95))(b s1 h2 nil tb2 nil))(tb2 nil((s3 == bz 34))(b s3 h2 nil tb3 nil))(tb3 nil((s4 == bz 92))(b s4 h2 nil tn nil))(h2 nil((ts << ti 3)(tw fw ts))(j _j (tw)))(tn nil((t1 + ti 1))(j th (t1)))(ms nil((es << ev 3)(ew2 fw es))(j _j (ew2))))"),
                    nil
                );
                false -> case ((Rs =:= "rt_ffi_span_eq") andalso (Na =:= 4)) of
                    true -> Ro = maps:get("ro", Ref, nil),
                    Hi = case is_map(Ro) of
                        true -> xa_be_leaf_rw_dop(Ref, xa_be_leaf_rw_vname(al_nth(3, Args)), "h.const");
                        false -> nil
                    end,
                    A0 = case (al_truthy(Hi) andalso (xa_be_leaf_rw_dty(Hi) =:= "val")) of
                        true -> xa_be_leaf_rw_arg(Hi, 0);
                        false -> nil
                    end,
                    Re = case ((is_list(A0) andalso A0 =/= []) andalso
                        (al_car(A0) =:= 'imm-data') andalso
                        maps:is_key(al_str(al_nth(1, A0)), Ro)) of
                        true -> maps:get(al_str(al_nth(1, A0)), Ro, nil);
                        false -> nil
                    end,
                    Sl = case (al_truthy(Re) andalso (al_car(Re) =:= str)) of
                        true -> al_nth(1, Re);
                        false -> nil
                    end,
                    case (al_truthy(Sl) andalso
                        al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(0, Avs), al_nth(1, Avs), xa_be_leaf_iv_const((Sl * 8))))) of
                        true ->
                            xa_be_leaf_rw_r17_p(
                                ("((pw vb a1)(pb >> pw 3)(ow vb a2)(ov >>s ow 3)(pa + pb ov)(pp i2p pa))(j h (0))((h (i)((c < i " ++ al_str(Sl) ++ "))(b c b nil eq nil))(b nil((x1 ld8 pp i)(z1 z64 x1)(x2 ld8 a3 i 1 14)(z2 z64 x2)(ce == z1 z2))(b ce n nil nq nil))(n nil((i1 + i 1))(j h (i1)))(eq nil((vt hc t))(j _j (vt)))(nq nil((vn hc nil))(j _j (vn))))"),
                                nil
                            );
                        false -> nil
                    end;
                    false -> case (((Rs =:= "rt_ffi_read_leb128_to") orelse (Rs =:= "rt_ffi_read_zigzag_to")) andalso
                        (Na =:= 6) andalso
                        al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(0, Avs), Z0, al_nth(2, Avs))) andalso
                        al_truthy(xa_be_leaf_rw_r17_fix_in_p(al_nth(1, Avs), 0, xa_be_leaf_iv_smax())) andalso
                        al_truthy(xa_be_leaf_rw_r17_le_dom_p(Ref, An, Bn, al_nth(2, Args), al_nth(3, Args))) andalso
                        al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(3, Avs), al_nth(4, Avs), xa_be_leaf_iv_const(64)))) of
                        true -> xa_be_leaf_rw_r17_read_leb((Rs =:= "rt_ffi_read_zigzag_to"), Pse);
                        false -> case (((Rs =:= "rt_ffi_write_leb128") orelse (Rs =:= "rt_ffi_write_zigzag")) andalso
                            (Na =:= 5) andalso
                            al_truthy(xa_be_leaf_rw_r17_span_ok_p(al_nth(0, Avs), Z0, al_nth(2, Avs))) andalso
                            al_truthy(xa_be_leaf_rw_r17_fix_in_p(al_nth(1, Avs), 0, xa_be_leaf_iv_smax())) andalso
                            al_truthy(xa_be_leaf_rw_r17_le_dom_p(Ref, An, Bn, al_nth(2, Args), al_nth(3, Args)))) of
                            true -> ZzP = (Rs =:= "rt_ffi_write_zigzag"),
                            Vn = xa_be_leaf_rw_vname(al_nth(4, Args)),
                            RawP_1 = case (not al_truthy(ZzP)) of
                                true ->
                                    case al_truthy(Vn) of
                                        true ->
                                            ((xa_be_leaf_rw_ty(Ref, Vn) =:= "i64") andalso
                                                (maps:get(Vn, maps:get("tags", Ref, nil), nil) =:= "raw-u64-mod"));
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            Vok = case al_truthy(ZzP) of
                                true -> case al_vecp(al_nth(3, Avs)) of true -> xa_be_leaf_iv_z(al_nth(3, Avs)); false -> nil end;
                                false -> case al_truthy(RawP_1) of
                                    true -> true;
                                    false -> xa_be_leaf_rw_r17_fix_in_p(al_nth(3, Avs), 0, xa_be_leaf_iv_smax())
                                end
                            end,
                            case al_truthy(Vok) of
                                true -> xa_be_leaf_rw_r17_write_leb(ZzP, RawP_1, Pse);
                                false -> nil
                            end;
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% True when `so <= eo` is proven at block `bn` by intervals or a strictly dominating single-entry compare edge.
xa_be_leaf_rw_r17_le_dom_p(Ref, An, Bn, So, Eo) ->
    case (xa_be_leaf_iv_hi(xa_be_leaf_rw_av(An, Bn, So)) =< xa_be_leaf_iv_lo(xa_be_leaf_rw_av(An, Bn, Eo))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                Bi = xa_be_leaf_iv_bidx(An, Bn),
                Cfg = maps:get("cfg", An, nil),
                Sk = case ((is_list(So) andalso So =/= []) andalso (al_car(So) =:= var)) of
                    true -> xa_be_leaf_iv_ckey(maps:get("cfg", An, nil), al_nth(1, So));
                    false -> nil
                end,
                Ek = case ((is_list(Eo) andalso Eo =/= []) andalso (al_car(Eo) =:= var)) of
                    true -> xa_be_leaf_iv_ckey(maps:get("cfg", An, nil), al_nth(1, Eo));
                    false -> nil
                end,
                case al_truthy(Bi) of
                    true ->
                        case al_truthy(Sk) of
                            true ->
                                case al_truthy(Ek) of
                                    true ->
                                        xa_be_leaf_rw_r17_le_walk(
                                            Ref,
                                            Cfg,
                                            maps:get("idom", An, nil),
                                            Bi,
                                            Sk,
                                            Ek,
                                            maps:get("order", Ref, nil)
                                        );
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end
            end
    end.

xa_be_leaf_rw_r17_le_walk(Ref, Cfg, Idom, Bi, Sk, Ek, Ns) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> nil;
        false ->
            Pn = al_car(Ns),
            B = xa_be_leaf_rw_blk(Ref, Pn),
            Ta = case (al_truthy(B) andalso (xa_be_leaf_rw_top(B) =:= "br")) of
                true -> xa_air_term_args(xa_be_leaf_rb_term(B));
                false -> nil
            end,
            Ci = case al_truthy(Ta) of
                true -> xa_be_leaf_rw_dinst(Ref, xa_be_leaf_rw_vname(al_car(Ta)));
                false -> nil
            end,
            Op = case al_truthy(Ci) of
                true -> xa_be_leaf_rw_op(Ci);
                false -> ""
            end,
            A0 = case al_truthy(Ci) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ci, 0));
                false -> nil
            end,
            A1 = case al_truthy(Ci) of
                true -> xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(Ci, 1));
                false -> nil
            end,
            K0 = case al_truthy(A0) of
                true -> xa_be_leaf_iv_ckey(Cfg, A0);
                false -> nil
            end,
            K1 = case al_truthy(A1) of
                true -> xa_be_leaf_iv_ckey(Cfg, A1);
                false -> nil
            end,
            LtP = ((Op =:= "l.lt") orelse (Op =:= "l.le")),
            GtP = ((Op =:= "l.gt") orelse (Op =:= "l.ge")),
            Slot = case ((K0 =:= Sk) andalso (K1 =:= Ek)) of
                true -> case al_truthy(LtP) of
                    true -> 1;
                    false -> case al_truthy(GtP) of
                        true -> 2;
                        false -> 0
                    end
                end;
                false -> case ((K0 =:= Ek) andalso (K1 =:= Sk)) of
                    true -> case al_truthy(GtP) of
                        true -> 1;
                        false -> case al_truthy(LtP) of
                            true -> 2;
                            false -> 0
                        end
                    end;
                    false -> 0
                end
            end,
            Tn = case (Slot > 0) of
                true -> al_nth(1, al_nth(Slot, Ta));
                false -> nil
            end,
            Tbi = case al_truthy(Tn) of
                true -> maps:get(Tn, maps:get("bidx", Cfg, nil), nil);
                false -> nil
            end,
            case (al_truthy(Tbi) andalso
                al_truthy(xa_be_leaf_rw_single_entry_p(Ref, Tn, Pn, Slot)) andalso
                al_truthy(xa_be_leaf_iv_dom_p(Idom, Tbi, Bi))) of
                true -> true;
                false -> xa_be_leaf_rw_r17_le_walk(Ref, Cfg, Idom, Bi, Sk, Ek, al_cdr(Ns))
            end
    end.

%% True when runtime symbol `rs` is one of the 14 pure borrowed-slice FFI routines expanded by R17.
xa_be_leaf_rw_r17_sym_p(Rs) ->
    case is_list(Rs) of
        true ->
            case (al_len(Rs) >= 12) of
                true ->
                    case al_truthy(string_eq_at(Rs, 0, "rt_ffi_")) of
                        true ->
                            xa_set_has(
                                Rs,
                                " rt_ffi_crc32c rt_ffi_find_byte rt_ffi_memeq rt_ffi_memset rt_ffi_memcpy rt_ffi_copy_at rt_ffi_xxh64 rt_ffi_skip_json_ws rt_ffi_find_json_special rt_ffi_span_eq rt_ffi_read_leb128_to rt_ffi_read_zigzag_to rt_ffi_write_leb128 rt_ffi_write_zigzag "
                            );
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% (R17) Checked borrowed-slice FFI call expansion for `dn = (call.rt (sym rt_ffi_*) ...)`.
xa_be_leaf_rw_r17(Ref, Dn) ->
    D = xa_be_leaf_rw_def(Ref, Dn),
    Bn = case (al_truthy(D) andalso (not (al_cdr(D) =:= param))) of
        true -> al_car(D);
        false -> nil
    end,
    Ci = case al_truthy(Bn) of
        true -> al_cdr(D);
        false -> nil
    end,
    Rs = case al_truthy(Ci) of
        true -> xa_be_leaf_rw_rt_sym(Ci);
        false -> ""
    end,
    Args = case al_truthy(Ci) of
        true -> xa_air_inst_args(Ci);
        false -> nil
    end,
    CapOk = xa_air_cap_allowed_p(
        xa_air_cap_bit("ffi"),
        begin
            C = maps:get("caps", Ref, nil),
            case (C =:= nil orelse C =:= []) of
                true -> 0;
                false -> C
            end
        end
    ),
    case (not (al_truthy(CapOk) andalso
        al_truthy(xa_be_leaf_rw_r17_sym_p(Rs)) andalso
        ((not (Rs =:= "rt_ffi_crc32c")) orelse al_truthy(maps:get("crc-ok", Ref, nil))))) of
        true -> fail;
        false ->
            Ra = xa_be_leaf_rw_an(Ref),
            Ref1 = al_car(Ra),
            An = al_cdr(Ra),
            B = xa_be_leaf_rw_blk(Ref1, Bn),
            Sp = case (al_truthy(B) andalso (not (An =:= fail))) of
                true -> xa_be_leaf_rw_r9g_split(xa_be_leaf_rb_insts(B), Ci, nil);
                false -> nil
            end,
            Spec = case al_truthy(Sp) of
                true ->
                    xa_be_leaf_rw_r17_spec(
                        Ref1,
                        An,
                        Bn,
                        Rs,
                        Args,
                        xa_be_leaf_rw_r17_avs(Ref1, An, Bn, al_cdr(Args), nil),
                        al_car(Sp)
                    );
                false -> nil
            end,
            case (Spec =:= nil orelse Spec =:= []) of
                true -> fail;
                false ->
                    Fr = xa_be_leaf_rw_fresh(Ref1, (Dn ++ "_r")),
                    P = al_car(Fr),
                    R0 = case (Rs =:= "rt_ffi_crc32c") of
                        true ->
                            Ro0 = maps:get("ro", al_cdr(Fr), nil),
                            al_put(al_cdr(Fr), "ro", al_put(case is_map(Ro0) of
    true -> Ro0;
    false -> #{}
end, "__leaf_crc32c_t0", [i32v, 256, nil]));
                        false -> al_cdr(Fr)
                    end,
                    Env = xa_be_leaf_rw_r17_env([a1, a2, a3, a4, a5], al_cdr(Args), #{}),
                    PreIs = xa_be_leaf_rw_r17_eis(P, Env, al_nth(0, Spec), nil),
                    PreTm = xa_be_leaf_rw_r17_etm(P, Env, al_nth(1, Spec)),
                    Bs0 = xa_be_leaf_rw_r17_ebs(P, Env, al_nth(2, Spec), nil),
                    Bp = al_nth(3, Spec),
                    Blks = case al_truthy(Bp) of
                        true -> al_cons(xa_be_leaf_rb_mk((P ++ "_bl"), nil, nil, xa_be_leaf_rw_bail_term(), ["cold"]), Bs0);
                        false -> Bs0
                    end,
                    xa_be_leaf_rw_r17_commit(
                        R0,
                        Bn,
                        B,
                        al_car(Sp),
                        al_cdr(al_cdr(Sp)),
                        Dn,
                        PreIs,
                        PreTm,
                        Blks,
                        (P ++ "_j"),
                        "val",
                        case al_truthy(Bp) of
                            true -> (P ++ "_bl");
                            false -> nil
                        end
                    )
            end
    end.

xa_be_leaf_rw_r17_env(Ks, Xs, M) ->
    case ((Ks =:= nil orelse Ks =:= []) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> M;
        false -> xa_be_leaf_rw_r17_env(al_cdr(Ks), al_cdr(Xs), al_put(M, al_car(Ks), al_car(Xs)))
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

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

al_vecp({al_vec, _}) -> true;
al_vecp(_) -> false.

