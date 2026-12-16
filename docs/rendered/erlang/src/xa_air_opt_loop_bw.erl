% [Alien pure view (erlang) | 228 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_opt_bw_cx/1, xa_air_opt_bw_blk/2, xa_air_opt_bw_rid/2, xa_air_opt_bw_cold_p/2, xa_air_opt_bw_lk/2, xa_air_opt_bw_lin/4, xa_air_opt_bw_tag0_fw_p/2, xa_air_opt_bw_nonptr_p/2, xa_air_opt_bw_vec_p/3, xa_air_opt_bw_unref/3, xa_air_opt_bw_imm_is_p/2, xa_air_opt_bw_subtag_test_p/3, xa_air_opt_bw_kind_dom_p/4, xa_air_opt_bw_lset_p/1, xa_air_opt_bw_lroot/4, xa_air_opt_bw_peel/3, xa_air_opt_bw_plroot/4, xa_air_opt_bw_peel_all/3, xa_air_opt_bw_pidx/3, xa_air_opt_bw_in_args/5, xa_air_opt_bw_edge_args/4, xa_air_opt_bw_any_nil_p/1, xa_air_opt_bw_lroot_all/5, xa_air_opt_bw_str_p/2, xa_air_opt_bw_str_count/2, xa_air_opt_bw_count/3, xa_air_opt_bw_bound/3, xa_air_opt_bw_form/3, xa_air_opt_bw_site/2, xa_air_opt_bw_key/1, xa_air_opt_bw_skey/1, xa_air_opt_bw_kpart/1, xa_air_opt_bw_kroot/1, xa_air_opt_bw_cold_preds_p/3, xa_air_opt_bw_jump_to/2, xa_air_opt_bw_bare_p/2, xa_air_opt_bw_join/5, xa_air_opt_bw_next/3, xa_air_opt_bw_spine/6, xa_air_opt_bw_sites/3, xa_air_opt_bw_avail_p/3, xa_air_opt_bw_root_avail_p/3, xa_air_opt_bw_elig_p/3, xa_air_opt_bw_groups/5, xa_air_opt_bw_group_list/3, xa_air_opt_bw_top/2, xa_air_opt_bw_hconds/3, xa_air_opt_bw_smap/3, xa_air_opt_bw_members/2, xa_air_opt_bw_sconds/5, xa_air_opt_bw_conds/3, xa_air_opt_bw_gain/3, xa_air_opt_bw_pick/4, xa_air_opt_bw_foreign_sign_p/2, xa_air_opt_bw_range_fact/1, xa_air_opt_bw_rok/2, xa_air_opt_bw_rng/3, xa_air_opt_bw_bits_rng/2, xa_air_opt_bw_rng2/5, xa_air_opt_bw_nonneg_p/4, xa_air_opt_bw_succs/2, xa_air_opt_bw_walk/7, xa_air_opt_bw_absorb/5, xa_air_opt_bw_plain_insts_p/2, xa_air_opt_bw_cold_only_p/1, xa_air_opt_bw_region_ok_p/2, xa_air_opt_bw_idoms_clear_p/4, xa_air_opt_bw_after/7, xa_air_opt_bw_defs/3, xa_air_opt_bw_def_insts/3, xa_air_opt_bw_op_uses/3, xa_air_opt_bw_ops_uses/3, xa_air_opt_bw_fact_uses/3, xa_air_opt_bw_insts_uses/4, xa_air_opt_bw_blk_uses/2, xa_air_opt_bw_param_uses/3, xa_air_opt_bw_liveouts/8, xa_air_opt_bw_f64_crowded_p/4, xa_air_opt_bw_doms/3, xa_air_opt_bw_f64_in/4, xa_air_opt_bw_f64_insts/5, xa_air_opt_bw_f64_ops/4, xa_air_opt_bw_f64_op/4, xa_air_opt_bw_nf64/3, xa_air_opt_bw_add_new/4, xa_air_opt_bw_last/3, xa_air_opt_bw_gkey_in_p/2, xa_air_opt_bw_mem_set/3, xa_air_opt_bw_plan/2, xa_air_opt_bw_from/2, xa_air_opt_bw_try_ms/9, xa_air_opt_bw_head_group/2, xa_air_opt_bw_other_groups/3, xa_air_opt_bw_plan_region/7, xa_air_opt_bw_blk_names_of/3, xa_air_opt_bw_zcheck_blks/3, xa_air_opt_bw_zuses_ok/3, xa_air_opt_bw_ninsts/3, xa_air_opt_bw_mems_in_p/3, xa_air_opt_bw_find/4, xa_air_opt_bw_pfx_free_m/2, xa_air_opt_bw_pick_pfx/3, xa_air_opt_bw_ren_op/3, xa_air_opt_bw_ren_ops/4, xa_air_opt_bw_ren_facts/3, xa_air_opt_bw_ren_defs/3, xa_air_opt_bw_ren_insts/5, xa_air_opt_bw_ren_targs/6, xa_air_opt_bw_ren_term/5, xa_air_opt_bw_g_add/4, xa_air_opt_bw_g_bound/5, xa_air_opt_bw_g_insts/4, xa_air_opt_bw_g_blocks/8, xa_air_opt_bw_clone_blk/6, xa_air_opt_bw_cold_blk/3, xa_air_opt_bw_out_blk/2, xa_air_opt_bw_ren_maps/5, xa_air_opt_bw_pfx_vars/3, xa_air_opt_bw_merge_facts/4, xa_air_opt_bw_merge_params/6, xa_air_opt_bw_var_ops/3, xa_air_opt_bw_hot_set/5, xa_air_opt_bw_clones/9, xa_air_opt_bw_assemble/13, xa_air_opt_bw_blk_names/2, xa_air_opt_bw_apply/5, xa_air_opt_bw_rounds/6, xa_air_opt_bw_tidy/1, xa_air_opt_bw_ult_def_p/3, xa_air_opt_bw_has_checks_p/3, xa_air_opt_bw_fn/1, xa_air_opt_su_add_defs/4, xa_air_opt_su_no_abn_insts_p/3, xa_air_opt_l_unroll_scan_fn/1, xa_air_opt_kd_min64/0, xa_air_opt_kd_max64/0, xa_air_opt_kd_mk/2, xa_air_opt_kd_meet/2, xa_air_opt_kd_attr_true_p/2, xa_air_opt_kd_add_ref_aliases/3, xa_air_opt_kd_aff_of/2, xa_air_opt_kd_join_edges/3, xa_air_opt_kd_all_nil_p/1, xa_air_opt_kd_fn_seeded_ex/3, xa_air_opt_kd_fn_seeded/2, xa_air_opt_kd_fn/1, xa_air_opt_l_mul_k_shape/1, xa_air_opt_l_match_mul_k/7, xa_air_opt_l_sr_mul_k/21, xa_air_opt_lv_hoist_bc/5, xa_air_opt_lv_hoist_fit/9, xa_air_opt_lv_i32_meta/3, xa_air_opt_lv_sv_small_div_any/6, xa_air_opt_lv_i32_fold_add/3]).

%% Function context #(blocks blkidx valtbl preds rpo idom nil rpo-num) in the layout of xa-air-opt-loop-fcx, so the
%% loop pass's definition and immediate helpers apply to it.
xa_air_opt_bw_cx(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Blkidx = xa_air_fn_blkidx(Fn),
    Pri = xa_air_opt_blks_pri(Blocks, Blkidx),
    al_vec([
        Blocks,
        Blkidx,
        xa_air_fn_valtbl(Fn),
        al_nth(0, Pri),
        al_nth(1, Pri),
        al_nth(2, Pri),
        nil,
        xa_air_opt_build_rpo_num(al_nth(1, Pri), 0, #{})
    ]).

%% Block record of block id `b`.
% -spec xa_air_opt_bw_blk(integer(), any()) -> any().
xa_air_opt_bw_blk(B, Cx) ->
    al_at(al_at(Cx, 0), B).

%% Block id of the target of operand `r` when it is a `blk-ref`, else nil.
xa_air_opt_bw_rid(R, Cx) ->
    case al_truthy(xa_air_opt_loop_ref_p(R)) of
        true -> maps:get(al_nth(1, R), al_at(Cx, 1), nil);
        false -> nil
    end.

%% True when block id `b` carries the `cold` attribute.
xa_air_opt_bw_cold_p(B, Cx) ->
    case is_number(B) of
        true ->
            xa_air_opt_licm_tag_p(xa_air_blk_attrs(xa_air_opt_bw_blk(B, Cx)), "cold");
        false -> nil
    end.

%% `(root . k)` when |k| < 2^20, else nil.
xa_air_opt_bw_lk(Root, K) ->
    case ((K < 1048576) andalso (K > -1048576)) of
        true -> al_cons(Root, K);
        false -> nil
    end.

%% `(root . k)` of integer operand `a` read as `root + k` (wrapping) through `l.add`/`l.sub` of constants and the
%% `l.val.bits` of a `tag0` `l.fix.word` (see the section notes), |k| < 2^20: root is an SSA name, `(bits x)` for the
%% raw word of a non-pointer value x (one root however many `l.val.bits x` compute it), or nil for a constant.
% -spec xa_air_opt_bw_lin(any(), any(), any(), integer()) -> any().
xa_air_opt_bw_lin(A, Cx, K, D) ->
    C = xa_air_opt_loop_imm(A),
    case (not (C =:= nil orelse C =:= [])) of
        true -> xa_air_opt_bw_lk(nil, (K + C));
        false -> case (not al_truthy(xa_air_opt_licm_var_p(A))) of
            true -> nil;
            false -> case (D > 8) of
                true -> xa_air_opt_bw_lk(al_nth(1, A), K);
                false -> Op = xa_air_opt_loop_def_op(A, Cx),
                As = xa_air_opt_loop_def_args(A, Cx),
                N = xa_list_len(As),
                C1 = case (N =:= 2) of
                    true -> xa_air_opt_loop_imm(al_nth(1, As));
                    false -> nil
                end,
                C0 = case (N =:= 2) of
                    true -> xa_air_opt_loop_imm(al_nth(0, As));
                    false -> nil
                end,
                case ((Op =:= "l.add") andalso is_number(C1) andalso al_truthy(xa_air_opt_licm_var_p(al_nth(0, As)))) of
                    true -> xa_air_opt_bw_lin(al_nth(0, As), Cx, (K + C1), al_wrap((D + 1)));
                    false -> case ((Op =:= "l.add") andalso is_number(C0) andalso al_truthy(xa_air_opt_licm_var_p(al_nth(1, As)))) of
                        true -> xa_air_opt_bw_lin(al_nth(1, As), Cx, (K + C0), al_wrap((D + 1)));
                        false -> case ((Op =:= "l.sub") andalso is_number(C1) andalso al_truthy(xa_air_opt_licm_var_p(al_nth(0, As)))) of
                            true -> xa_air_opt_bw_lin(al_nth(0, As), Cx, (K - C1), al_wrap((D + 1)));
                            false -> case ((Op =:= "l.or") andalso
                                is_number(C1) andalso
                                al_truthy(xa_air_opt_or_disjoint_p(al_nth(0, As), C1, Cx))) of
                                true -> xa_air_opt_bw_lin(al_nth(0, As), Cx, (K + C1), al_wrap((D + 1)));
                                false -> case ((Op =:= "l.or") andalso
                                    is_number(C0) andalso
                                    al_truthy(xa_air_opt_or_disjoint_p(al_nth(1, As), C0, Cx))) of
                                    true -> xa_air_opt_bw_lin(al_nth(1, As), Cx, (K + C0), al_wrap((D + 1)));
                                    false -> case ((Op =:= "l.val.bits") andalso
                                        (N =:= 1) andalso
                                        al_truthy(xa_air_opt_bw_tag0_fw_p(al_nth(0, As), Cx))) of
                                        true -> xa_air_opt_bw_lin(al_car(xa_air_opt_loop_def_args(al_nth(0, As), Cx)), Cx, K, al_wrap((D + 1)));
                                        false -> case ((Op =:= "l.val.bits") andalso
                                            (N =:= 1) andalso
                                            al_truthy(xa_air_opt_licm_var_p(al_nth(0, As))) andalso
                                            al_truthy(xa_air_opt_bw_nonptr_p(al_nth(1, al_nth(0, As)), Cx))) of
                                            true -> xa_air_opt_bw_lk([bits, al_nth(1, al_nth(0, As))], K);
                                            false -> xa_air_opt_bw_lk(al_nth(1, A), K)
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

%% True when operand `a` is defined by an `l.fix.word` with `(attr tag0 t)`, whose input has clear low three bits,
%% so the word equals that input (without the attribute the backend emits `and -8`, which changes the low bits).
xa_air_opt_bw_tag0_fw_p(A, Cx) ->
    Ins = case al_truthy(xa_air_opt_licm_var_p(A)) of
        true -> xa_air_opt_loop_def(al_nth(1, A), Cx);
        false -> nil
    end,
    case (not (Ins =:= nil orelse Ins =:= [])) of
        true ->
            case (xa_air_opt_licm_opstr(xa_air_inst_op(Ins)) =:= "l.fix.word") of
                true ->
                    case (xa_list_len(xa_air_inst_args(Ins)) =:= 1) of
                        true ->
                            xa_air_opt_tags_has_p(xa_air_inst_attrs(Ins), "tag0");
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when `val` value `vn` is a proven non-pointer word (a fixnum or immediate fact, or an `l.fix.word` or integer
%% or nil `h.const` definition): a moving GC changes a pointer's bits, so only such a value has one `(bits x)` root.
xa_air_opt_bw_nonptr_p(Vn, Cx) ->
    Ins = xa_air_opt_loop_def(Vn, Cx),
    case xa_air_opt_licm_nonptr_facts_p(xa_air_opt_licm_facts_of(Vn, al_at(Cx, 2))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not (Ins =:= nil orelse Ins =:= [])) of
                true ->
                    xa_air_opt_licm_nonptr_def_p(xa_air_opt_licm_opstr(xa_air_inst_op(Ins)), xa_air_inst_args(Ins));
                false -> nil
            end
    end.

%% True when the facts of SSA value `vn` prove a packed vector, whose element count at +3 never changes, or a
%% dominator of block `b` proves a packed or plain vector by a subtag test (xa-air-opt-bw-kind-dom-p). A `(kind vec)`
%% fact alone does not do: it also holds for a raw struct (subtags 120 and 152), whose word at +3 is no length.
% -spec xa_air_opt_bw_vec_p(any(), integer(), any()) -> any().
xa_air_opt_bw_vec_p(Vn, B, Cx) ->
    case xa_air_opt_licm_pvec_kind_p(xa_air_opt_licm_facts_of(Vn, al_at(Cx, 2))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_air_opt_bw_kind_dom_p(xa_air_opt_bw_unref(Vn, Cx, 0), B, Cx, 64)
    end.

%% Root of SSA name `vn` through `h.refine` copies.
% -spec xa_air_opt_bw_unref(any(), any(), integer()) -> any().
xa_air_opt_bw_unref(Vn, Cx, D) ->
    R = [var, Vn],
    case ((D < 8) andalso
        (xa_air_opt_loop_def_op(R, Cx) =:= "h.refine") andalso
        al_truthy(xa_air_opt_licm_var_p(al_car(xa_air_opt_loop_def_args(R, Cx))))) of
        true -> xa_air_opt_bw_unref(al_nth(1, al_car(xa_air_opt_loop_def_args(R, Cx))), Cx, al_wrap((D + 1)));
        false -> Vn
    end.

%% True when operand `a` is the constant `k`.
xa_air_opt_bw_imm_is_p(A, K) ->
    (xa_air_opt_loop_imm(A) =:= K).

%% True when `b1` operand `c` tests that the value whose root is `vr` has a vector subtag:
%% `(l.eq (l.and (l.load i64 V -5) 248) K)` (either operand order) with K one of 56 88 104 136 184 248.
xa_air_opt_bw_subtag_test_p(C, Vr, Cx) ->
    As = case (xa_air_opt_loop_def_op(C, Cx) =:= "l.eq") of
        true -> xa_air_opt_loop_def_args(C, Cx);
        false -> nil
    end,
    K = case (not (xa_list_len(As) =:= 2)) of
        true -> nil;
        false -> case is_number(xa_air_opt_loop_imm(al_nth(1, As))) of
            true -> xa_air_opt_loop_imm(al_nth(1, As));
            false -> xa_air_opt_loop_imm(al_nth(0, As))
        end
    end,
    X = case is_number(xa_air_opt_loop_imm(al_nth(1, As))) of
        true -> al_nth(0, As);
        false -> al_nth(1, As)
    end,
    Ms = case (xa_air_opt_loop_def_op(X, Cx) =:= "l.and") of
        true -> xa_air_opt_loop_def_args(X, Cx);
        false -> nil
    end,
    Ld = case (not (xa_list_len(Ms) =:= 2)) of
        true -> nil;
        false -> case al_truthy(xa_air_opt_bw_imm_is_p(al_nth(1, Ms), 248)) of
            true -> al_nth(0, Ms);
            false -> case al_truthy(xa_air_opt_bw_imm_is_p(al_nth(0, Ms), 248)) of
                true -> al_nth(1, Ms);
                false -> nil
            end
        end
    end,
    La = case (xa_air_opt_loop_def_op(Ld, Cx) =:= "l.load") of
        true -> xa_air_opt_loop_def_args(Ld, Cx);
        false -> nil
    end,
    case al_truthy(xa_air_dual_str_mem_p(al_str(K), ["56", "88", "104", "136", "184", "248"])) of
        true ->
            case (xa_list_len(La) =:= 3) of
                true ->
                    case al_pairp(al_nth(0, La)) of
                        true ->
                            case (al_str(al_nth(1, al_nth(0, La))) =:= "i64") of
                                true ->
                                    case al_truthy(xa_air_opt_licm_var_p(al_nth(1, La))) of
                                        true ->
                                            case al_truthy(xa_air_opt_bw_imm_is_p(al_nth(2, La), -5)) of
                                                true ->
                                                    (xa_air_opt_bw_unref(al_nth(1, al_nth(1, La)), Cx, 0) =:= Vr);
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

%% True when a dominator of block `b` (up to `n` steps) ends in a `br` whose true arm is the next block down the
%% dominator chain, entered from nowhere else, on a subtag test (xa-air-opt-bw-subtag-test-p) of the value rooted `vr`:
%% a value's kind never changes, so it is then a vector at `b`.
% -spec xa_air_opt_bw_kind_dom_p(any(), integer(), any(), integer()) -> any().
xa_air_opt_bw_kind_dom_p(Vr, B, Cx, N) ->
    P = maps:get(B, al_at(Cx, 5), nil),
    Tm = case ((P =:= nil orelse P =:= []) orelse (P =:= B)) of
        true -> nil;
        false -> xa_air_blk_term(xa_air_opt_bw_blk(P, Cx))
    end,
    As = case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false -> xa_air_term_args(Tm)
    end,
    case ((Tm =:= nil orelse Tm =:= []) orelse (N =< 0)) of
        true -> nil;
        false -> case ((xa_air_opt_licm_opstr(xa_air_term_op(Tm)) =:= "br") andalso
            (xa_list_len(As) =:= 3) andalso
            (xa_air_opt_bw_rid(al_nth(1, As), Cx) =:= B) andalso
            (not (xa_air_opt_bw_rid(al_nth(2, As), Cx) =:= B)) andalso
            (maps:get(B, al_at(Cx, 3), nil) =:= [P]) andalso
            al_truthy(xa_air_opt_bw_subtag_test_p(al_nth(0, As), Vr, Cx))) of
            true -> true;
            false -> xa_air_opt_bw_kind_dom_p(Vr, P, Cx, al_wrap((N - 1)))
        end
    end.

%% True when operand `o` names the slow path of an inline packed-vector setter, `rt_fbip_<kind>_vec_set`, whose
%% result is as long as its first argument (`<kind>-vec-set` keeps the length) or which does not return.
xa_air_opt_bw_lset_p(O) ->
    case (is_list(O) andalso O =/= []) of
        true ->
            case (al_car(O) =:= 'imm-sym') of
                true ->
                    xa_air_dual_str_mem_p(
                        al_str(al_nth(1, O)),
                        [
                            "rt_fbip_f64_vec_set",
                            "rt_fbip_i64_vec_set",
                            "rt_fbip_i32_vec_set",
                            "rt_fbip_f32_vec_set",
                            "rt_fbip_u8_vec_set",
                            "rt_fbip_u8_vec_set_u16",
                            "rt_fbip_u8_vec_set_u32",
                            "rt_fbip_u8_vec_set_u56"
                        ]
                    );
                false -> nil
            end;
        false -> nil
    end.

%% Length root of SSA name `vn`: the value whose element count it shares, through `h.refine` copies, setter slow
%% paths (xa-air-opt-bw-lset-p) and block parameters whose incoming values all share one root; `vn` itself
%% otherwise. A parameter met again while it is being resolved (`stk`) keeps its own name, so a loop-carried vector
%% is its own root. The root of every value a parameter receives dominates each edge into it, so between the root's
%% definition and any use of the parameter the root is never redefined without the parameter being set again.
% -spec xa_air_opt_bw_lroot(any(), any(), integer(), any()) -> any().
xa_air_opt_bw_lroot(Vn, Cx, D, Stk) ->
    P = xa_air_opt_bw_peel(Vn, Cx, 0),
    case ((D > 6) orelse al_truthy(xa_air_dual_str_mem_p(P, Stk))) of
        true -> P;
        false -> case al_null(xa_air_opt_loop_def_op([var, P], Cx)) of
            true -> xa_air_opt_bw_plroot(P, Cx, D, Stk);
            false -> P
        end
    end.

%% Name `vn` past `h.refine` copies and setter slow paths (the steps of xa-air-opt-bw-lroot through instructions).
% -spec xa_air_opt_bw_peel(any(), any(), integer()) -> any().
xa_air_opt_bw_peel(Vn, Cx, D) ->
    R = [var, Vn],
    Op = case (D > 16) of
        true -> nil;
        false -> xa_air_opt_loop_def_op(R, Cx)
    end,
    As = case (Op =:= nil orelse Op =:= []) of
        true -> nil;
        false -> xa_air_opt_loop_def_args(R, Cx)
    end,
    case ((Op =:= "h.refine") andalso al_truthy(xa_air_opt_licm_var_p(al_car(As)))) of
        true -> xa_air_opt_bw_peel(al_nth(1, al_car(As)), Cx, al_wrap((D + 1)));
        false -> case ((Op =:= "call.rt") andalso
            al_truthy(xa_air_opt_bw_lset_p(al_car(As))) andalso
            al_pairp(al_cdr(As)) andalso
            al_truthy(xa_air_opt_licm_var_p(al_nth(1, As)))) of
            true -> xa_air_opt_bw_peel(al_nth(1, al_nth(1, As)), Cx, al_wrap((D + 1)));
            false -> Vn
        end
    end.

%% Length root of block parameter `vn` (xa-air-opt-bw-lroot): the root all its incoming values share, else `vn`. A
%% parameter of the entry block is its own root: the function's arguments reach it too, along no edge, and a self
%% tail call can make the entry block a loop header whose only edges are back edges (functions with handler blocks,
%% also entered along no edge, never reach this pass).
% -spec xa_air_opt_bw_plroot(any(), any(), integer(), any()) -> any().
xa_air_opt_bw_plroot(Vn, Cx, D, Stk) ->
    B = xa_air_opt_loop_dblk(Vn, Cx),
    Blk = case (is_number(B) andalso (not (B =:= 0))) of
        true -> xa_air_opt_bw_blk(B, Cx);
        false -> nil
    end,
    J = case (Blk =:= nil orelse Blk =:= []) of
        true -> nil;
        false -> xa_air_opt_bw_pidx(xa_air_blk_params(Blk), Vn, 0)
    end,
    Args = case (J =:= nil orelse J =:= []) of
        true -> nil;
        false -> xa_air_opt_bw_in_args(maps:get(B, al_at(Cx, 3), nil), xa_air_blk_name(Blk), J, Cx, nil)
    end,
    Ns = case (Args =:= nil orelse Args =:= []) of
        true -> nil;
        false -> xa_air_opt_bw_peel_all(Args, Cx, nil)
    end,
    R = case (Ns =:= nil orelse Ns =:= []) of
        true -> nil;
        false -> xa_air_opt_bw_lroot_all(Ns, Cx, al_wrap((D + 1)), al_cons(Vn, Stk), nil)
    end,
    case is_list(R) of
        true -> R;
        false -> Vn
    end.

%% Distinct names (xa-air-opt-bw-peel) of the operands `as`, onto `acc`; nil when one is not an SSA name.
xa_air_opt_bw_peel_all(As, Cx, Acc) ->
    case (As =:= nil orelse As =:= []) of
        true -> Acc;
        false -> case (not al_truthy(xa_air_opt_licm_var_p(al_car(As)))) of
            true -> nil;
            false -> P = xa_air_opt_bw_peel(al_nth(1, al_car(As)), Cx, 0),
            xa_air_opt_bw_peel_all(
                al_cdr(As),
                Cx,
                case al_truthy(xa_air_dual_str_mem_p(P, Acc)) of
                    true -> Acc;
                    false -> al_cons(P, Acc)
                end
            )
        end
    end.

%% Index of parameter `vn` in the `(name type ...)` entries `ps`, counting from `j`, or nil.
% -spec xa_air_opt_bw_pidx(any(), any(), integer()) -> any().
xa_air_opt_bw_pidx(Ps, Vn, J) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Ps)) =:= Vn) of
            true -> J;
            false -> xa_air_opt_bw_pidx(al_cdr(Ps), Vn, al_wrap((J + 1)))
        end
    end.

%% Operands the edges from the predecessor blocks `ps` into block `bn` pass at parameter `j`, onto `acc`; nil when
%% a predecessor's terminator is not a `jump` or `br` or an edge passes no such operand.
% -spec xa_air_opt_bw_in_args(any(), any(), integer(), any(), any()) -> any().
xa_air_opt_bw_in_args(Ps, Bn, J, Cx, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false ->
            Tm = xa_air_blk_term(xa_air_opt_bw_blk(al_car(Ps), Cx)),
            Op = case (Tm =:= nil orelse Tm =:= []) of
                true -> "";
                false -> xa_air_opt_licm_opstr(xa_air_term_op(Tm))
            end,
            Xs = case ((Op =:= "jump") orelse (Op =:= "br")) of
                true -> xa_air_opt_bw_edge_args(xa_air_term_args(Tm), Bn, J, nil);
                false -> nil
            end,
            case ((Xs =:= nil orelse Xs =:= []) orelse al_truthy(xa_air_opt_bw_any_nil_p(Xs))) of
                true -> nil;
                false -> xa_air_opt_bw_in_args(al_cdr(Ps), Bn, J, Cx, xa_append_fast(Xs, Acc))
            end
    end.

%% Operand `j` of every `blk-ref` operand of `os` targeting block `bn`, onto `acc` (nil for a missing operand).
% -spec xa_air_opt_bw_edge_args(any(), any(), integer(), any()) -> any().
xa_air_opt_bw_edge_args(Os, Bn, J, Acc) ->
    case (not (is_list(Os) andalso Os =/= [])) of
        true -> Acc;
        false -> case (al_truthy(xa_air_opt_loop_ref_p(al_car(Os))) andalso (al_nth(1, al_car(Os)) =:= Bn)) of
            true -> xa_air_opt_bw_edge_args(
                al_cdr(Os),
                Bn,
                J,
                al_cons(case (J < xa_list_len(al_nth(2, al_car(Os)))) of
                    true -> al_nth(J, al_nth(2, al_car(Os)));
                    false -> nil
                end, Acc)
            );
            false -> xa_air_opt_bw_edge_args(al_cdr(Os), Bn, J, Acc)
        end
    end.

%% True when some element of list `xs` is nil.
xa_air_opt_bw_any_nil_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_null(al_car(Xs)) of
            true -> true;
            false -> xa_air_opt_bw_any_nil_p(al_cdr(Xs))
        end
    end.

%% Length root shared by every SSA name of `ns`, else nil.
% -spec xa_air_opt_bw_lroot_all(any(), any(), integer(), any(), any()) -> any().
xa_air_opt_bw_lroot_all(Ns, Cx, D, Stk, R) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> R;
        false ->
            X = xa_air_opt_bw_lroot(al_car(Ns), Cx, D, Stk),
            case ((R =:= nil orelse R =:= []) orelse (X =:= R)) of
                true -> xa_air_opt_bw_lroot_all(al_cdr(Ns), Cx, D, Stk, X);
                false -> nil
            end
    end.

%% True when the facts of SSA value `vn` prove an immutable string, whose byte length at +6 never changes.
xa_air_opt_bw_str_p(Vn, Cx) ->
    xa_air_opt_licm_str_kind_p(xa_air_opt_licm_facts_of(Vn, al_at(Cx, 2))).

%% Length root (xa-air-opt-bw-lroot) of S when operand `n` is `(l.load (type i64) S (i 6))` and that root is a string
%% proven by its facts (xa-air-opt-bw-str-p), so `n` is its byte length; else nil.
xa_air_opt_bw_str_count(N, Cx) ->
    As = xa_air_opt_loop_def_args(N, Cx),
    Vr = case ((xa_air_opt_loop_def_op(N, Cx) =:= "l.load") andalso
        (xa_list_len(As) =:= 3) andalso
        al_pairp(al_nth(0, As)) andalso
        (al_car(al_nth(0, As)) =:= 'imm-type') andalso
        (al_str(al_nth(1, al_nth(0, As))) =:= "i64") andalso
        al_truthy(xa_air_opt_licm_var_p(al_nth(1, As))) andalso
        (xa_air_opt_loop_imm(al_nth(2, As)) =:= 6)) of
        true -> xa_air_opt_bw_lroot(al_nth(1, al_nth(1, As)), Cx, 0, nil);
        false -> nil
    end,
    case (is_list(Vr) andalso al_truthy(xa_air_opt_bw_str_p(Vr, Cx))) of
        true -> Vr;
        false -> nil
    end.

%% Length root (xa-air-opt-bw-lroot) of V when operand `n` is `(l.load (type i64) V (i 3))` and that root is a vector
%% proven at block `b` (xa-air-opt-bw-vec-p), so `n` is its element count; else nil.
% -spec xa_air_opt_bw_count(any(), integer(), any()) -> any().
xa_air_opt_bw_count(N, B, Cx) ->
    As = xa_air_opt_loop_def_args(N, Cx),
    Vr = case ((xa_air_opt_loop_def_op(N, Cx) =:= "l.load") andalso
        (xa_list_len(As) =:= 3) andalso
        al_pairp(al_nth(0, As)) andalso
        (al_car(al_nth(0, As)) =:= 'imm-type') andalso
        (al_str(al_nth(1, al_nth(0, As))) =:= "i64") andalso
        al_truthy(xa_air_opt_licm_var_p(al_nth(1, As))) andalso
        (xa_air_opt_loop_imm(al_nth(2, As)) =:= 3)) of
        true -> xa_air_opt_bw_lroot(al_nth(1, al_nth(1, As)), Cx, 0, nil);
        false -> nil
    end,
    case (is_list(Vr) andalso al_truthy(xa_air_opt_bw_vec_p(Vr, B, Cx))) of
        true -> Vr;
        false -> nil
    end.

%% `(V . lk)` of bound operand `n` of a check in block `b`: lk 'r/'rs for the raw length of a vector/string, 't/'ts for
%% that count shifted left by 3 (the bound of a tagged index). Nil for any other bound.
% -spec xa_air_opt_bw_bound(any(), integer(), any()) -> any().
xa_air_opt_bw_bound(N, B, Cx) ->
    Op = xa_air_opt_loop_def_op(N, Cx),
    As = xa_air_opt_loop_def_args(N, Cx),
    case ((Op =:= "l.shl") andalso
        (xa_list_len(As) =:= 2) andalso
        (xa_air_opt_loop_imm(al_nth(1, As)) =:= 3)) of
        true -> V = xa_air_opt_bw_count(al_nth(0, As), B, Cx),
        case (not (V =:= nil orelse V =:= [])) of
            true -> al_cons(V, true);
            false ->
                Sv = xa_air_opt_bw_str_count(al_nth(0, As), Cx),
                case (Sv =:= nil orelse Sv =:= []) of
                    true -> nil;
                    false -> al_cons(Sv, ts)
                end
        end;
        false -> case ((Op =:= "l.sub") andalso
            (xa_list_len(As) =:= 2) andalso
            al_truthy(xa_air_opt_licm_var_p(al_nth(0, As)))) of
            true -> K = xa_air_opt_loop_imm(al_nth(1, As)),
            V_1 = xa_air_opt_bw_count(al_nth(0, As), B, Cx),
            case (is_number(K) andalso
                (K >= 1) andalso
                (K =< 15) andalso
                (not (V_1 =:= nil orelse V_1 =:= [])) andalso
                al_truthy(xa_air_opt_bw_ule_dom_p(V_1, K, B, Cx, 16))) of
                true -> al_cons(V_1, K);
                false -> nil
            end;
            false -> V_2 = xa_air_opt_bw_count(N, B, Cx),
            case (not (V_2 =:= nil orelse V_2 =:= [])) of
                true -> al_cons(V_2, r);
                false ->
                    Sv_1 = xa_air_opt_bw_str_count(N, Cx),
                    case (Sv_1 =:= nil orelse Sv_1 =:= []) of
                        true -> nil;
                        false -> al_cons(Sv_1, rs)
                    end
            end
        end
    end.

%% `(form root k)` of the index `a` of a check against a bound of shape `lk`: 't a tagged root + k (for 't/'ts bounds),
%% 's an untagged `(l.sar root+k 3)` (including `(l.add (l.sar W 3) d)` -> `root + (k + 8*d)` for |d| <= 131071),
%% 'p a raw root + k, 'c a constant k in [0, 2^31). Nil otherwise.
xa_air_opt_bw_form(A, Lk, Cx) ->
    L = xa_air_opt_bw_lin(A, Cx, 0, 0),
    case (L =:= nil orelse L =:= []) of
        true -> nil;
        false -> case ((Lk =:= true) orelse (Lk =:= ts)) of
            true -> case al_null(al_car(L)) of
                true -> nil;
                false -> [true, al_car(L), al_cdr(L)]
            end;
            false -> case al_null(al_car(L)) of
                true -> case ((al_cdr(L) >= 0) andalso (al_cdr(L) < 2147483648)) of
                    true -> [c, nil, al_cdr(L)];
                    false -> nil
                end;
                false -> R = [var, al_car(L)],
                D = al_cdr(L),
                As = xa_air_opt_loop_def_args(R, Cx),
                W = case (is_number(D) andalso
                    (D >= -131071) andalso
                    (D =< 131071) andalso
                    (xa_air_opt_loop_def_op(R, Cx) =:= "l.sar") andalso
                    (xa_list_len(As) =:= 2) andalso
                    (xa_air_opt_loop_imm(al_nth(1, As)) =:= 3)) of
                    true -> xa_air_opt_bw_lin(al_nth(0, As), Cx, al_wrap((D * 8)), 0);
                    false -> nil
                end,
                case ((not (W =:= nil orelse W =:= [])) andalso
                    (not al_null(al_car(W))) andalso
                    (al_cdr(W) >= -1048576) andalso
                    (al_cdr(W) =< 1048576)) of
                    true -> [s, al_car(W), al_cdr(W)];
                    false -> [p, al_car(L), al_cdr(L)]
                end
            end
        end
    end.

%% Bounds-check site of block `b`: its `br` tests `(l.ult A L)` defined in `b`, with a cold false arm and a non-cold
%% true arm, L a bound of xa-air-opt-bw-bound and A an index of xa-air-opt-bw-form. Returns
%% (b cname t-ref f-ref V lk form root k lname) or nil.
% -spec xa_air_opt_bw_site(integer(), any()) -> any().
xa_air_opt_bw_site(B, Cx) ->
    Tm = xa_air_blk_term(xa_air_opt_bw_blk(B, Cx)),
    As = case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false -> xa_air_term_args(Tm)
    end,
    Ok = case (not (Tm =:= nil orelse Tm =:= [])) of
        true ->
            case (xa_air_opt_licm_opstr(xa_air_term_op(Tm)) =:= "br") of
                true ->
                    case (xa_list_len(As) =:= 3) of
                        true ->
                            case al_truthy(xa_air_opt_licm_var_p(al_nth(0, As))) of
                                true ->
                                    case is_number(xa_air_opt_bw_rid(al_nth(1, As), Cx)) of
                                        true ->
                                            case al_truthy(xa_air_opt_bw_cold_p(xa_air_opt_bw_rid(al_nth(2, As), Cx), Cx)) of
                                                true ->
                                                    ((not al_truthy(xa_air_opt_bw_cold_p(xa_air_opt_bw_rid(al_nth(1, As), Cx), Cx))) andalso
                                                        (xa_air_opt_loop_dblk(al_nth(1, al_nth(0, As)), Cx) =:= B) andalso
                                                        (xa_air_opt_loop_def_op(al_nth(0, As), Cx) =:= "l.ult"));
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
    Ca = case al_truthy(Ok) of
        true -> xa_air_opt_loop_def_args(al_nth(0, As), Cx);
        false -> nil
    end,
    Bd = case ((xa_list_len(Ca) =:= 2) andalso al_truthy(xa_air_opt_licm_var_p(al_nth(1, Ca)))) of
        true -> xa_air_opt_bw_bound(al_nth(1, Ca), B, Cx);
        false -> nil
    end,
    Fm = case (Bd =:= nil orelse Bd =:= []) of
        true -> nil;
        false -> xa_air_opt_bw_form(al_nth(0, Ca), al_cdr(Bd), Cx)
    end,
    case (Fm =:= nil orelse Fm =:= []) of
        true -> nil;
        false ->
            [
                B,
                al_nth(1, al_nth(0, As)),
                al_nth(1, As),
                al_nth(2, As),
                al_car(Bd),
                al_cdr(Bd),
                al_nth(0, Fm),
                al_nth(1, Fm),
                al_nth(2, Fm),
                al_nth(1, al_nth(1, Ca))
            ]
    end.

%% Group key of site `s`: the members of one group share the vector, the bound shape, the index form and the root.
%% Every part is length-prefixed (xa-air-opt-bw-kpart), so distinct parts never spell one key whatever the names hold.
xa_air_opt_bw_key(S) ->
    (xa_air_opt_bw_kpart(al_nth(4, S)) ++ xa_air_opt_bw_kpart(al_str(al_nth(5, S))) ++ xa_air_opt_bw_kpart(al_str(al_nth(6, S))) ++ xa_air_opt_bw_kroot(al_nth(7, S))).

%% Sign key of site `s`: one per root over the byte offsets of a tagged root ('t, 's) or the element offsets of a raw
%% root ('p); nil for a constant index, which needs no lower bound.
xa_air_opt_bw_skey(S) ->
    case ((al_nth(6, S) =:= true) orelse (al_nth(6, S) =:= s)) of
        true -> ("B" ++ xa_air_opt_bw_kroot(al_nth(7, S)));
        false -> case (al_nth(6, S) =:= p) of
            true -> ("E" ++ xa_air_opt_bw_kroot(al_nth(7, S)));
            false -> nil
        end
    end.

%% String `x` as a key part: its length, a colon, then `x`, so a concatenation of parts parses back uniquely.
xa_air_opt_bw_kpart(X) ->
    (al_str(al_len(X)) ++ ":" ++ X).

%% Index root `r` as a key part: `C` for none (a constant index), `V` and the part of an SSA name, `B` and the part of
%% the value of a `(bits x)` root.
xa_air_opt_bw_kroot(R) ->
    case (R =:= nil orelse R =:= []) of
        true -> "C";
        false -> case is_list(R) of
            true -> ("V" ++ xa_air_opt_bw_kpart(R));
            false -> ("B" ++ xa_air_opt_bw_kpart(al_str(al_nth(1, R))))
        end
    end.

%% True when every block of `ps` is one of the block ids `ok` or is cold.
xa_air_opt_bw_cold_preds_p(Ps, Ok, Cx) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case (al_truthy(xa_air_l_dual_has_ix_p(al_car(Ps), Ok)) orelse
            al_truthy(xa_air_opt_bw_cold_p(al_car(Ps), Cx))) of
            true -> xa_air_opt_bw_cold_preds_p(al_cdr(Ps), Ok, Cx);
            false -> nil
        end
    end.

%% Target block id of block `b`'s terminator when it is a plain `jump`, else nil.
% -spec xa_air_opt_bw_jump_to(integer(), any()) -> any().
xa_air_opt_bw_jump_to(B, Cx) ->
    Tm = xa_air_blk_term(xa_air_opt_bw_blk(B, Cx)),
    As = case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false -> xa_air_term_args(Tm)
    end,
    case ((not (Tm =:= nil orelse Tm =:= [])) andalso
        (xa_air_opt_licm_opstr(xa_air_term_op(Tm)) =:= "jump") andalso
        (xa_list_len(As) =:= 1)) of
        true -> xa_air_opt_bw_rid(al_nth(0, As), Cx);
        false -> nil
    end.

%% True when block `b` carries no attribute.
% -spec xa_air_opt_bw_bare_p(integer(), any()) -> any().
xa_air_opt_bw_bare_p(B, Cx) ->
    al_null(xa_air_blk_attrs(xa_air_opt_bw_blk(B, Cx))).

%% Join of the two non-cold arms `x`, `y` of the branch ending block `b`: a diamond whose arms, each entered only from
%% `b`, jump to one block J, or a triangle whose arm entered only from `b` jumps to the other arm J. J is neither `b`
%% nor `h`, has no attribute and no non-cold predecessor but the diamond's. Nil otherwise.
% -spec xa_air_opt_bw_join(integer(), integer(), integer(), integer(), any()) -> any().
xa_air_opt_bw_join(B, X, Y, H, Cx) ->
    Jx = xa_air_opt_bw_jump_to(X, Cx),
    Jy = xa_air_opt_bw_jump_to(Y, Cx),
    Sx = case (maps:get(X, al_at(Cx, 3), nil) =:= [B]) of
        true ->
            xa_air_opt_bw_bare_p(X, Cx);
        false -> nil
    end,
    Sy = case (maps:get(Y, al_at(Cx, 3), nil) =:= [B]) of
        true ->
            xa_air_opt_bw_bare_p(Y, Cx);
        false -> nil
    end,
    Jp = case (al_truthy(Sx) andalso al_truthy(Sy) andalso is_number(Jx) andalso (Jx =:= Jy)) of
        true -> [Jx | [X, Y]];
        false -> case (al_truthy(Sx) andalso (Jx =:= Y)) of
            true -> [Y | [B, X]];
            false -> case (al_truthy(Sy) andalso (Jy =:= X)) of
                true -> [X | [B, Y]];
                false -> nil
            end
        end
    end,
    case ((not (Jp =:= nil orelse Jp =:= [])) andalso
        (not (al_car(Jp) =:= B)) andalso
        (not (al_car(Jp) =:= H)) andalso
        al_truthy(xa_air_opt_bw_bare_p(al_car(Jp), Cx)) andalso
        al_truthy(xa_air_opt_bw_cold_preds_p(maps:get(al_car(Jp), al_at(Cx, 3), nil), al_cdr(Jp), Cx))) of
        true -> al_car(Jp);
        false -> nil
    end.

%% Next hot-spine block after block `b` (never the head `h`): its sole non-cold successor (a jump target, or the
%% non-cold arm of a branch whose other arm is cold) when that block has no attributes and every other predecessor is
%% cold, or the join of a two-armed diamond or triangle (xa-air-opt-bw-join). Nil otherwise.
% -spec xa_air_opt_bw_next(integer(), integer(), any()) -> any().
xa_air_opt_bw_next(B, H, Cx) ->
    Tm = xa_air_blk_term(xa_air_opt_bw_blk(B, Cx)),
    Op = case (Tm =:= nil orelse Tm =:= []) of
        true -> "";
        false -> xa_air_opt_licm_opstr(xa_air_term_op(Tm))
    end,
    As = case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false -> xa_air_term_args(Tm)
    end,
    X = case ((Op =:= "br") andalso (xa_list_len(As) =:= 3)) of
        true -> xa_air_opt_bw_rid(al_nth(1, As), Cx);
        false -> nil
    end,
    Y = case ((Op =:= "br") andalso (xa_list_len(As) =:= 3)) of
        true -> xa_air_opt_bw_rid(al_nth(2, As), Cx);
        false -> nil
    end,
    Cx1 = xa_air_opt_bw_cold_p(X, Cx),
    Cy = xa_air_opt_bw_cold_p(Y, Cx),
    R = case ((Op =:= "jump") andalso (xa_list_len(As) =:= 1)) of
        true -> xa_air_opt_bw_rid(al_nth(0, As), Cx);
        false -> case ((X =:= nil orelse X =:= []) orelse (Y =:= nil orelse Y =:= []) orelse (X =:= Y)) of
            true -> nil;
            false -> case (al_truthy(Cy) andalso (not al_truthy(Cx1))) of
                true -> X;
                false -> case (al_truthy(Cx1) andalso (not al_truthy(Cy))) of
                    true -> Y;
                    false -> nil
                end
            end
        end
    end,
    case (is_number(R) andalso
        (not (R =:= B)) andalso
        (not (R =:= H)) andalso
        al_truthy(xa_air_opt_bw_bare_p(R, Cx)) andalso
        al_truthy(xa_air_opt_bw_cold_preds_p(maps:get(R, al_at(Cx, 3), nil), [B], Cx))) of
        true -> R;
        false -> case ((R =:= nil orelse R =:= []) andalso
            is_number(X) andalso
            is_number(Y) andalso
            (not (X =:= Y)) andalso
            (not al_truthy(Cx1)) andalso
            (not al_truthy(Cy))) of
            true -> xa_air_opt_bw_join(B, X, Y, H, Cx);
            false -> nil
        end
    end.

%% Blocks of the hot spine from block `b` below head `h`, in order, within `nlim` blocks and `ilim` instructions.
% -spec xa_air_opt_bw_spine(integer(), integer(), any(), integer(), integer(), any()) -> any().
xa_air_opt_bw_spine(B, H, Cx, Nlim, Ilim, Acc) ->
    Nx = case ((Nlim =< 1) orelse (Ilim =< 0)) of
        true -> nil;
        false -> xa_air_opt_bw_next(B, H, Cx)
    end,
    case (Nx =:= nil orelse Nx =:= []) of
        true -> lists:reverse(al_cons(B, Acc));
        false ->
            xa_air_opt_bw_spine(
                Nx,
                H,
                Cx,
                al_wrap((Nlim - 1)),
                al_wrap((Ilim - al_len(xa_air_blk_insts(xa_air_opt_bw_blk(Nx, Cx))))),
                al_cons(B, Acc)
            )
    end.

%% Sites of the spine blocks `bs`, in order.
xa_air_opt_bw_sites(Bs, Cx, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            S = xa_air_opt_bw_site(al_car(Bs), Cx),
            xa_air_opt_bw_sites(
                al_cdr(Bs),
                Cx,
                case (S =:= nil orelse S =:= []) of
                    true -> Acc;
                    false -> al_cons(S, Acc)
                end
            )
    end.

%% True when SSA value `vn` is available at the end of block `h`: defined in a block that dominates `h`.
% -spec xa_air_opt_bw_avail_p(any(), integer(), any()) -> any().
xa_air_opt_bw_avail_p(Vn, H, Cx) ->
    D = case is_list(Vn) of
        true -> xa_air_opt_loop_dblk(Vn, Cx);
        false -> nil
    end,
    case is_number(D) of true -> xa_air_v_dom_p(D, H, al_at(Cx, 5)); false -> nil end.

%% True when index root `r` (an SSA name or `(bits x)`) is available at the end of block `h`.
% -spec xa_air_opt_bw_root_avail_p(any(), integer(), any()) -> any().
xa_air_opt_bw_root_avail_p(R, H, Cx) ->
    xa_air_opt_bw_avail_p(
        case (is_list(R) andalso R =/= []) of
            true -> al_nth(1, R);
            false -> R
        end,
        H,
        Cx
    ).

%% True when a guard at the end of head block `h` can evaluate member site `s`: its root is available there (or it
%% has none), and so is its bound, or else its vector/string, proven there too, whose count the guard then reads.
% -spec xa_air_opt_bw_elig_p(any(), integer(), any()) -> any().
xa_air_opt_bw_elig_p(S, H, Cx) ->
    case (al_null(al_nth(7, S)) orelse al_truthy(xa_air_opt_bw_root_avail_p(al_nth(7, S), H, Cx))) of
        true ->
            case ((not is_number(al_nth(5, S))) orelse
                al_truthy(xa_air_opt_bw_ule_dom_p(al_nth(4, S), al_nth(5, S), H, Cx, 16))) of
                true ->
                    case xa_air_opt_bw_avail_p(al_nth(9, S), H, Cx) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case al_truthy(xa_air_opt_bw_avail_p(al_nth(4, S), H, Cx)) of
                                true ->
                                    case ((al_nth(5, S) =:= rs) orelse (al_nth(5, S) =:= ts)) of
                                        true -> xa_air_opt_bw_str_p(al_nth(4, S), Cx);
                                        false -> xa_air_opt_bw_vec_p(al_nth(4, S), H, Cx)
                                    end;
                                false -> nil
                            end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Groups of the eligible sites `ss` as `(key . members)` in first-seen key order, members in spine order.
% -spec xa_air_opt_bw_groups(any(), integer(), any(), any(), any()) -> any().
xa_air_opt_bw_groups(Ss, H, Cx, Gm, Keys) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> xa_air_opt_bw_group_list(lists:reverse(Keys), Gm, nil);
        false -> case (not ((al_car(al_car(Ss)) =:= H) orelse al_truthy(xa_air_opt_bw_elig_p(al_car(Ss), H, Cx)))) of
            true -> xa_air_opt_bw_groups(al_cdr(Ss), H, Cx, Gm, Keys);
            false -> K = xa_air_opt_bw_key(al_car(Ss)),
            Old = maps:get(K, Gm, nil),
            xa_air_opt_bw_groups(
                al_cdr(Ss),
                H,
                Cx,
                al_put(Gm, K, al_cons(al_car(Ss), case (Old =:= nil orelse Old =:= []) of
                    true -> nil;
                    false -> Old
                end)),
                case (Old =:= nil orelse Old =:= []) of
                    true -> al_cons(K, Keys);
                    false -> Keys
                end
            )
        end
    end.

%% `(key . members)` pairs of the grouped sites, members back in spine order.
xa_air_opt_bw_group_list(Keys, Gm, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_bw_group_list(
                al_cdr(Keys),
                Gm,
                al_cons(al_cons(al_car(Keys), lists:reverse(maps:get(al_car(Keys), Gm, nil))), Acc)
            )
    end.

%% Member of `ss` with the greatest offset (the first such), or `best`.
xa_air_opt_bw_top(Ss, Best) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> Best;
        false -> case ((Best =:= nil orelse Best =:= []) orelse (al_nth(8, al_car(Ss)) > al_nth(8, Best))) of
            true -> xa_air_opt_bw_top(al_cdr(Ss), al_car(Ss));
            false -> xa_air_opt_bw_top(al_cdr(Ss), Best)
        end
    end.

%% `(hi top-site)` conditions of the groups `gs`, skipping a group whose top member is the head check itself.
xa_air_opt_bw_hconds(Gs, Hs, Acc) ->
    case (Gs =:= nil orelse Gs =:= []) of
        true -> Acc;
        false ->
            Top = xa_air_opt_bw_top(al_cdr(al_car(Gs)), nil),
            xa_air_opt_bw_hconds(
                al_cdr(Gs),
                Hs,
                case ((Top =:= nil orelse Top =:= []) orelse
                    ((al_car(Top) =:= al_car(Hs)) andalso (al_nth(8, Top) =:= al_nth(8, Hs)))) of
                    true -> Acc;
                    false -> al_cons([hi, Top], Acc)
                end
            )
    end.

%% Map sign key -> `(least-offset site . greatest offset)` over the members of groups `gs`, keys listed in `ord`.
xa_air_opt_bw_smap(Ss, Sm, Ord) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> al_cons(Sm, Ord);
        false ->
            S = al_car(Ss),
            Sk = xa_air_opt_bw_skey(S),
            Old = case (Sk =:= nil orelse Sk =:= []) of
                true -> nil;
                false -> maps:get(Sk, Sm, nil)
            end,
            case (Sk =:= nil orelse Sk =:= []) of
                true -> xa_air_opt_bw_smap(al_cdr(Ss), Sm, Ord);
                false -> case (Old =:= nil orelse Old =:= []) of
                    true -> xa_air_opt_bw_smap(al_cdr(Ss), al_put(Sm, Sk, al_cons(S, al_nth(8, S))), al_cons(Sk, Ord));
                    false -> xa_air_opt_bw_smap(
                        al_cdr(Ss),
                        al_put(Sm, Sk, al_cons(case (al_nth(8, S) < al_nth(8, al_car(Old))) of
                            true -> S;
                            false -> al_car(Old)
                        end, case (al_nth(8, S) > al_cdr(Old)) of
                            true -> al_nth(8, S);
                            false -> al_cdr(Old)
                        end)),
                        Ord
                    )
                end
            end
    end.

%% Members of groups `gs`, concatenated.
xa_air_opt_bw_members(Gs, Acc) ->
    case (Gs =:= nil orelse Gs =:= []) of
        true -> Acc;
        false -> xa_air_opt_bw_members(al_cdr(Gs), xa_append_fast(al_cdr(al_car(Gs)), Acc))
    end.

%% `(sign site)` conditions for the sign keys `ks` of map `sm`, skipping a key the head check covers (same key, offset
%% no greater than the least) or the root's range facts prove non-negative over the key's offsets.
xa_air_opt_bw_sconds(Ks, Sm, Hs, Cx, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            E = maps:get(al_car(Ks), Sm, nil),
            S = al_car(E),
            Hk = xa_air_opt_bw_skey(Hs),
            Cov = case ((Hk =:= al_car(Ks)) andalso (al_nth(8, Hs) =< al_nth(8, S))) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_air_opt_bw_nonneg_p(al_nth(7, S), al_nth(8, S), al_cdr(E), Cx)
            end,
            xa_air_opt_bw_sconds(
                al_cdr(Ks),
                Sm,
                Hs,
                Cx,
                case al_truthy(Cov) of
                    true -> Acc;
                    false -> al_cons([sign, S], Acc)
                end
            )
    end.

%% Guard conditions of the groups `gs` under head site `hs`: one compare each on the hot path.
xa_air_opt_bw_conds(Gs, Hs, Cx) ->
    Sm = xa_air_opt_bw_smap(xa_air_opt_bw_members(Gs, nil), #{}, nil),
    lists:reverse(xa_air_opt_bw_sconds(
    lists:reverse(al_cdr(Sm)),
    al_car(Sm),
    Hs,
    Cx,
    xa_air_opt_bw_hconds(Gs, Hs, nil)
)).

%% Hot-path compares saved by guarding the groups `gs`: their members, less the head check that stays, less the guard.
xa_air_opt_bw_gain(Gs, Hs, Cx) ->
    ((xa_list_len(xa_air_opt_bw_members(Gs, nil)) - 1) - xa_list_len(xa_air_opt_bw_conds(Gs, Hs, Cx))).

%% Groups to guard: the head group, then each later group in spine order that raises the gain without a sign test of
%% another root (xa-air-opt-bw-foreign-sign-p).
xa_air_opt_bw_pick(Gs, Inc, Hs, Cx) ->
    case (Gs =:= nil orelse Gs =:= []) of
        true -> lists:reverse(Inc);
        false ->
            With = xa_append_fast(Inc, [al_car(Gs)]),
            xa_air_opt_bw_pick(
                al_cdr(Gs),
                case ((xa_air_opt_bw_gain(With, Hs, Cx) > xa_air_opt_bw_gain(Inc, Hs, Cx)) andalso
                    (not al_truthy(xa_air_opt_bw_foreign_sign_p(xa_air_opt_bw_conds(With, Hs, Cx), xa_air_opt_bw_skey(Hs))))) of
                    true -> With;
                    false -> Inc
                end,
                Hs,
                Cx
            )
    end.

%% True when the conditions `cs` test the sign of a root other than the head's (sign key `hk`). Negative indices are
%% legitimate (a typed read wraps them, and code reads lane -1 of an unused slot), so such a test can fail on the hot
%% path every time, running the guard and then the whole original region; the head's own root reaches the region
%% only after its check has proven it non-negative, so only offsets below the head's can fail there.
xa_air_opt_bw_foreign_sign_p(Cs, Hk) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> nil;
        false -> case ((al_car(al_car(Cs)) =:= sign) andalso (not (xa_air_opt_bw_skey(al_nth(1, al_car(Cs))) =:= Hk))) of
            true -> true;
            false -> xa_air_opt_bw_foreign_sign_p(al_cdr(Cs), Hk)
        end
    end.

%% `(lo . hi)` of a `(range LO HI)` fact in `fs`, or nil.
xa_air_opt_bw_range_fact(Fs) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Fs)) andalso
            (al_str(al_car(al_car(Fs))) =:= "range") andalso
            (xa_list_len(al_car(Fs)) =:= 3) andalso
            is_number(al_nth(1, al_car(Fs))) andalso
            is_number(al_nth(2, al_car(Fs)))) of
            true -> al_cons(al_nth(1, al_car(Fs)), al_nth(2, al_car(Fs)));
            false -> xa_air_opt_bw_range_fact(al_cdr(Fs))
        end
    end.

%% `(lo . hi)` when both lie within +-2^62, else nil.
xa_air_opt_bw_rok(Lo, Hi) ->
    case (is_number(Lo) andalso
        is_number(Hi) andalso
        (Lo =< Hi) andalso
        (Lo >= -4611686018427387904) andalso
        (Hi =< 4611686018427387904)) of
        true -> al_cons(Lo, Hi);
        false -> nil
    end.

%% Exact interval `(lo . hi)` of integer operand `a`: constants; the `l.val.bits` of a fixnum with a `(range LO HI)`
%% fact (eight times its range) or an `i64` with one; `l.add`, and `l.shl`/`l.mul`/`l.sar` of a non-negative interval
%% by a small constant. Nil when unbounded or beyond +-2^62.
% -spec xa_air_opt_bw_rng(any(), any(), integer()) -> any().
xa_air_opt_bw_rng(A, Cx, D) ->
    C = xa_air_opt_loop_imm(A),
    case (not (C =:= nil orelse C =:= [])) of
        true -> xa_air_opt_bw_rok(C, C);
        false -> case ((not al_truthy(xa_air_opt_licm_var_p(A))) orelse (D > 6)) of
            true -> nil;
            false -> Op = xa_air_opt_loop_def_op(A, Cx),
            As = xa_air_opt_loop_def_args(A, Cx),
            Fs = xa_air_opt_licm_facts_of(al_nth(1, A), al_at(Cx, 2)),
            case ((Op =:= "l.val.bits") andalso
                (xa_list_len(As) =:= 1) andalso
                al_truthy(xa_air_opt_licm_var_p(al_nth(0, As)))) of
                true -> xa_air_opt_bw_bits_rng(al_nth(1, al_nth(0, As)), Cx);
                false -> case (not al_null(xa_air_opt_bw_range_fact(Fs))) of
                    true -> case (xa_air_opt_licm_type_of(al_nth(1, A), al_at(Cx, 2)) =:= "i64") of
                        true ->
                            R = xa_air_opt_bw_range_fact(Fs),
                            xa_air_opt_bw_rok(al_car(R), al_cdr(R));
                        false -> nil
                    end;
                    false -> case (xa_list_len(As) =:= 2) of
                        true -> xa_air_opt_bw_rng2(Op, al_nth(0, As), al_nth(1, As), Cx, D);
                        false -> nil
                    end
                end
            end
        end
    end.

%% Interval of the raw word of fixnum value `x`: eight times its `(range LO HI)` fact, or nil.
xa_air_opt_bw_bits_rng(X, Cx) ->
    Vf = xa_air_opt_licm_facts_of(X, al_at(Cx, 2)),
    R = case al_truthy(xa_air_opt_licm_tag_p(Vf, "fix")) of
        true -> xa_air_opt_bw_range_fact(Vf);
        false -> nil
    end,
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false -> xa_air_opt_bw_rok((8 * al_car(R)), (8 * al_cdr(R)))
    end.

%% Binary step of xa-air-opt-bw-rng.
% -spec xa_air_opt_bw_rng2(any(), any(), any(), any(), integer()) -> any().
xa_air_opt_bw_rng2(Op, X, Y, Cx, D) ->
    Rx = xa_air_opt_bw_rng(X, Cx, al_wrap((D + 1))),
    C = xa_air_opt_loop_imm(Y),
    Ry = case (Rx =:= nil orelse Rx =:= []) of
        true -> nil;
        false -> xa_air_opt_bw_rng(Y, Cx, al_wrap((D + 1)))
    end,
    case ((Rx =:= nil orelse Rx =:= []) orelse (Ry =:= nil orelse Ry =:= [])) of
        true -> nil;
        false -> case (Op =:= "l.add") of
            true -> xa_air_opt_bw_rok((al_car(Rx) + al_car(Ry)), (al_cdr(Rx) + al_cdr(Ry)));
            false -> case ((C =:= nil orelse C =:= []) orelse (al_car(Rx) < 0) orelse (C < 0)) of
                true -> nil;
                false -> case ((Op =:= "l.shl") andalso (C =< 16)) of
                    true -> xa_air_opt_bw_rok((al_car(Rx) * xa_air_opt_kb_pow2(C)), (al_cdr(Rx) * xa_air_opt_kb_pow2(C)));
                    false -> case ((Op =:= "l.mul") andalso (C < 1048576)) of
                        true -> xa_air_opt_bw_rok((al_car(Rx) * C), (al_cdr(Rx) * C));
                        false -> case ((Op =:= "l.sar") andalso (C < 63)) of
                            true -> xa_air_opt_bw_rok(xa_air_opt_kb_sar(al_car(Rx), C), xa_air_opt_kb_sar(al_cdr(Rx), C));
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% True when the range facts prove `root + kmin >= 0` with `root + kmax` below 2^62, so no offset of the key wraps.
xa_air_opt_bw_nonneg_p(Root, Kmin, Kmax, Cx) ->
    R = case is_list(Root) of
        true -> xa_air_opt_bw_rng([var, Root], Cx, 0);
        false -> case (is_list(Root) andalso Root =/= []) of
            true -> xa_air_opt_bw_bits_rng(al_nth(1, Root), Cx);
            false -> nil
        end
    end,
    ((not (R =:= nil orelse R =:= [])) andalso
        ((al_car(R) + Kmin) >= 0) andalso
        ((al_cdr(R) + Kmax) < 4611686018427387904)).

%% Successor block ids of block `b`.
% -spec xa_air_opt_bw_succs(integer(), any()) -> any().
xa_air_opt_bw_succs(B, Cx) ->
    xa_air_opt_blk_succs(xa_air_opt_bw_blk(B, Cx), al_at(Cx, 1)).

%% Blocks reached from work list `wl` without passing merge block `m`: `(rset . xset)`, rset holding the blocks with
%% successors and xset the successor-free ones. Nil when the walk meets head `h` or exceeds 320 blocks.
% -spec xa_air_opt_bw_walk(any(), integer(), integer(), any(), any(), any(), integer()) -> any().
xa_air_opt_bw_walk(Wl, H, M, Cx, Rset, Xset, N) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> al_cons(Rset, Xset);
        false -> case (N > 320) of
            true -> nil;
            false -> case ((al_car(Wl) =:= M) orelse maps:is_key(al_car(Wl), Rset) orelse maps:is_key(al_car(Wl), Xset)) of
                true -> xa_air_opt_bw_walk(al_cdr(Wl), H, M, Cx, Rset, Xset, N);
                false -> case (al_car(Wl) =:= H) of
                    true -> nil;
                    false -> Ss = xa_air_opt_bw_succs(al_car(Wl), Cx),
                    case (Ss =:= nil orelse Ss =:= []) of
                        true -> xa_air_opt_bw_walk(al_cdr(Wl), H, M, Cx, Rset, al_put(Xset, al_car(Wl), true), al_wrap((N + 1)));
                        false ->
                            xa_air_opt_bw_walk(
                                xa_append_fast(Ss, al_cdr(Wl)),
                                H,
                                M,
                                Cx,
                                al_put(Rset, al_car(Wl), true),
                                Xset,
                                al_wrap((N + 1))
                            )
                    end
                end
            end
        end
    end.

%% Splits the successor-free blocks `xs`: one that reads a value the region defines (`dm`) joins the region when only
%% region blocks precede it, one that reads none stays a shared exit. `(rset . shared)`, or nil when a block that
%% reads a region value has another predecessor.
xa_air_opt_bw_absorb(Xs, Cx, Rset, Dm, Shared) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(Rset, Shared);
        false -> case al_null(xa_air_opt_bw_blk_uses(xa_air_opt_bw_blk(al_car(Xs), Cx), Dm)) of
            true -> xa_air_opt_bw_absorb(al_cdr(Xs), Cx, Rset, Dm, al_cons(al_car(Xs), Shared));
            false -> case al_truthy(xa_be_leaf_nnz_roots_in_pm_p(maps:get(al_car(Xs), al_at(Cx, 3), nil), Rset)) of
                true -> xa_air_opt_bw_absorb(al_cdr(Xs), Cx, al_put(Rset, al_car(Xs), true), Dm, Shared);
                false -> nil
            end
        end
    end.

%% True when instruction vector `insts` from `i` holds no catch, case or arena instruction.
% -spec xa_air_opt_bw_plain_insts_p(list(), integer()) -> any().
xa_air_opt_bw_plain_insts_p(Insts, I) ->
    case (I >= al_len(Insts)) of
        true -> true;
        false ->
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(al_at(Insts, I))),
            case ((Op =:= "h.case") orelse
                al_truthy(string_eq_at(Op, 0, "h.catch")) orelse
                al_truthy(string_eq_at(Op, 0, "h.arena"))) of
                true -> nil;
                false -> xa_air_opt_bw_plain_insts_p(Insts, al_wrap((I + 1)))
            end
    end.

%% True when attribute list `as` holds only `cold`.
xa_air_opt_bw_cold_only_p(As) ->
    case (As =:= nil orelse As =:= []) of
        true -> true;
        false -> case (al_str(al_car(As)) =:= "cold") of
            true -> xa_air_opt_bw_cold_only_p(al_cdr(As));
            false -> nil
        end
    end.

%% True when each region block of `bs` has no attribute but `cold`, does not end in a `switch` and holds no catch,
%% case or arena instruction.
xa_air_opt_bw_region_ok_p(Bs, Cx) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> true;
        false ->
            Blk = xa_air_opt_bw_blk(al_car(Bs), Cx),
            Tm = xa_air_blk_term(Blk),
            case al_truthy(xa_air_opt_bw_cold_only_p(xa_air_blk_attrs(Blk))) of
                true ->
                    case (not ((not (Tm =:= nil orelse Tm =:= [])) andalso
                        (xa_air_opt_licm_opstr(xa_air_term_op(Tm)) =:= "switch"))) of
                        true ->
                            case al_truthy(xa_air_opt_bw_plain_insts_p(xa_air_blk_insts(Blk), 0)) of
                                true ->
                                    xa_air_opt_bw_region_ok_p(al_cdr(Bs), Cx);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% True when no block of `rset` dominates block `b` (walking its immediate dominators up to the entry).
% -spec xa_air_opt_bw_idoms_clear_p(integer(), any(), any(), integer()) -> any().
xa_air_opt_bw_idoms_clear_p(B, Rset, Idom, N) ->
    P = maps:get(B, Idom, nil),
    case ((N =< 0) orelse (P =:= nil orelse P =:= []) orelse (P =:= B)) of
        true -> (N > 0);
        false -> case maps:is_key(P, Rset) of
            true -> nil;
            false -> xa_air_opt_bw_idoms_clear_p(P, Rset, Idom, al_wrap((N - 1)))
        end
    end.

%% Blocks reachable from work list `wl` without entering head `h` or a block of `rset`, as `(seen . zset)` (maps to
%% t), zset holding the region blocks the walk reached; nil when more than `n` would have to be visited.
% -spec xa_air_opt_bw_after(any(), integer(), any(), any(), any(), any(), integer()) -> any().
xa_air_opt_bw_after(Wl, H, Cx, Rset, Seen, Zset, N) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> al_cons(Seen, Zset);
        false -> case (N =< 0) of
            true -> nil;
            false -> case ((al_car(Wl) =:= H) orelse maps:is_key(al_car(Wl), Seen) orelse maps:is_key(al_car(Wl), Zset)) of
                true -> xa_air_opt_bw_after(al_cdr(Wl), H, Cx, Rset, Seen, Zset, N);
                false -> case maps:is_key(al_car(Wl), Rset) of
                    true -> xa_air_opt_bw_after(al_cdr(Wl), H, Cx, Rset, Seen, al_put(Zset, al_car(Wl), true), N);
                    false -> xa_air_opt_bw_after(
                        xa_append_fast(xa_air_opt_bw_succs(al_car(Wl), Cx), al_cdr(Wl)),
                        H,
                        Cx,
                        Rset,
                        al_put(Seen, al_car(Wl), true),
                        Zset,
                        al_wrap((N - 1))
                    )
                end
            end
        end
    end.

%% Map of every SSA name the blocks `bs` define (parameters and instruction results) to t, built in-place via `!map`.
% !unique: Acc: !map, -> !map
% -spec xa_air_opt_bw_defs(any(), any(), map()) -> map().
xa_air_opt_bw_defs(Bs, Cx, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> Acc;
        false ->
            Blk = xa_air_opt_bw_blk(al_car(Bs), Cx),
            xa_air_opt_bw_defs(
                al_cdr(Bs),
                Cx,
                xa_air_opt_bw_def_insts(
                    xa_air_blk_insts(Blk),
                    0,
                    xa_air_l_seed_param_used(xa_air_blk_params(Blk), Acc)
                )
            )
    end.

%% `acc` with the destinations of instructions `insts` from `i` mapped to t.
% !unique: Acc: !map, -> !map
% -spec xa_air_opt_bw_def_insts(list(), integer(), map()) -> map().
xa_air_opt_bw_def_insts(Insts, I, Acc) ->
    case (I >= al_len(Insts)) of
        true -> Acc;
        false ->
            xa_air_opt_bw_def_insts(
                Insts,
                al_wrap((I + 1)),
                xa_air_l_seed_param_used(xa_air_inst_dsts(al_at(Insts, I)), Acc)
            )
    end.

%% `acc` (a list) extended with the names of `dm` that operand `o` mentions, through block arguments, switch arms and
%% `len-of` fact operands.
xa_air_opt_bw_op_uses(O, Dm, Acc) ->
    case (not (is_list(O) andalso O =/= [])) of
        true -> Acc;
        false -> case (al_car(O) =:= var) of
            true -> case maps:is_key(al_nth(1, O), Dm) of
                true -> al_cons(al_nth(1, O), Acc);
                false -> Acc
            end;
            false -> case (al_car(O) =:= 'blk-ref') of
                true -> xa_air_opt_bw_ops_uses(al_nth(2, O), Dm, Acc);
                false -> case (al_car(O) =:= 'sw-arm') of
                    true -> xa_air_opt_bw_op_uses(al_nth(2, O), Dm, Acc);
                    false -> case (al_car(O) =:= 'imm-fact') of
                        true -> xa_air_opt_bw_fact_uses(al_cdr(O), Dm, Acc);
                        false -> Acc
                    end
                end
            end
        end
    end.

%% xa-air-opt-bw-op-uses over the operand list `os`.
xa_air_opt_bw_ops_uses(Os, Dm, Acc) ->
    case (not (is_list(Os) andalso Os =/= [])) of
        true -> Acc;
        false -> xa_air_opt_bw_ops_uses(al_cdr(Os), Dm, xa_air_opt_bw_op_uses(al_car(Os), Dm, Acc))
    end.

%% `acc` extended with the names of `dm` that `len-of` facts in `fs` mention.
xa_air_opt_bw_fact_uses(Fs, Dm, Acc) ->
    case (not (is_list(Fs) andalso Fs =/= [])) of
        true -> Acc;
        false -> case (al_pairp(al_car(Fs)) andalso
            (al_str(al_car(al_car(Fs))) =:= "len-of") andalso
            al_pairp(al_cdr(al_car(Fs))) andalso
            maps:is_key(al_nth(1, al_car(Fs)), Dm)) of
            true -> xa_air_opt_bw_fact_uses(al_cdr(Fs), Dm, al_cons(al_nth(1, al_car(Fs)), Acc));
            false -> xa_air_opt_bw_fact_uses(al_cdr(Fs), Dm, Acc)
        end
    end.

%% `acc` extended with the names of `dm` that instructions `insts` from `i` read (operands and `len-of` facts).
% -spec xa_air_opt_bw_insts_uses(list(), integer(), any(), any()) -> any().
xa_air_opt_bw_insts_uses(Insts, I, Dm, Acc) ->
    case (I >= al_len(Insts)) of
        true -> Acc;
        false ->
            Ins = al_at(Insts, I),
            xa_air_opt_bw_insts_uses(
                Insts,
                al_wrap((I + 1)),
                Dm,
                xa_air_opt_bw_fact_uses(
                    xa_air_inst_facts(Ins),
                    Dm,
                    xa_air_opt_bw_ops_uses(xa_air_inst_args(Ins), Dm, Acc)
                )
            )
    end.

%% Names of `dm` that block `blk` reads: instruction operands, `len-of` facts of its parameters and instructions, and
%% its terminator's operands.
xa_air_opt_bw_blk_uses(Blk, Dm) ->
    Tm = xa_air_blk_term(Blk),
    xa_air_opt_bw_insts_uses(
        xa_air_blk_insts(Blk),
        0,
        Dm,
        xa_air_opt_bw_param_uses(
            xa_air_blk_params(Blk),
            Dm,
            case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_air_opt_bw_ops_uses(xa_air_term_args(Tm), Dm, nil)
            end
        )
    ).

%% `acc` extended with the names of `dm` that `len-of` facts of parameters `ps` mention.
xa_air_opt_bw_param_uses(Ps, Dm, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false ->
            xa_air_opt_bw_param_uses(
                al_cdr(Ps),
                Dm,
                xa_air_opt_bw_fact_uses(xa_air_v_param_facts(al_car(Ps)), Dm, Acc)
            )
    end.

%% Live-out values of the region: the names of `dm` read by the blocks `bs` (outside `rset`), in first-seen order.
%% Nil (failure) when a shared exit of `shared`, or a block merge block `m` does not dominate, reads one, or when a
%% live-out is a raw `ptr`. Only blocks reachable from `m` without passing the head, and the shared exits, can read
%% a region value (each read is dominated by its definition), so `bs` lists just those.
% -spec xa_air_opt_bw_liveouts(any(), any(), any(), any(), integer(), any(), any(), any()) -> any().
xa_air_opt_bw_liveouts(Bs, Cx, Rset, Shared, M, Dm, Seen, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> al_cons(true, lists:reverse(Acc));
        false -> case maps:is_key(al_car(Bs), Rset) of
            true -> xa_air_opt_bw_liveouts(al_cdr(Bs), Cx, Rset, Shared, M, Dm, Seen, Acc);
            false -> Us = xa_air_opt_bw_blk_uses(xa_air_opt_bw_blk(al_car(Bs), Cx), Dm),
            case (Us =:= nil orelse Us =:= []) of
                true -> xa_air_opt_bw_liveouts(al_cdr(Bs), Cx, Rset, Shared, M, Dm, Seen, Acc);
                false -> case (al_truthy(xa_air_l_dual_has_ix_p(al_car(Bs), Shared)) orelse
                    (not al_truthy(xa_air_v_dom_p(M, al_car(Bs), al_at(Cx, 5))))) of
                    true -> [nil];
                    false -> R = xa_air_opt_bw_add_new(Us, Seen, Acc, Cx),
                    case (R =:= nil orelse R =:= []) of
                        true -> [nil];
                        false -> xa_air_opt_bw_liveouts(al_cdr(Bs), Cx, Rset, Shared, M, Dm, al_car(R), al_cdr(R))
                    end
                end
            end
        end
    end.

%% True when the live-outs `los` hold more than 6 `f64` values, or when they and the `f64` values live across the
%% region (defined in head block `h` or a dominator of it and read in `af`, the merge block and what it reaches)
%% number more than 10. Every such value stays live through both copies of the region, so where the vector registers
%% are that crowded the register allocator spills on the hot path, costing more than the saved compares.
% -spec xa_air_opt_bw_f64_crowded_p(any(), any(), integer(), any()) -> any().
xa_air_opt_bw_f64_crowded_p(Los, Af, H, Cx) ->
    Nf = xa_air_opt_bw_nf64(Los, Cx, 0),
    ((Nf > 6) orelse
        (al_wrap((Nf + al_len(xa_air_opt_bw_f64_in(maps:keys(Af), xa_air_opt_bw_doms(H, Cx, #{}), Cx, #{})))) > 10)).

%% Map (to t) of block `b` and its dominators.
% -spec xa_air_opt_bw_doms(integer(), any(), any()) -> any().
xa_air_opt_bw_doms(B, Cx, Acc) ->
    P = maps:get(B, al_at(Cx, 5), nil),
    case ((P =:= nil orelse P =:= []) orelse (P =:= B) orelse maps:is_key(P, Acc)) of
        true -> al_put(Acc, B, true);
        false -> xa_air_opt_bw_doms(P, Cx, al_put(Acc, B, true))
    end.

%% Map (to t) of the `f64` SSA names the blocks `bs` read that a block of `in` defines, added to `acc`.
xa_air_opt_bw_f64_in(Bs, In, Cx, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> Acc;
        false ->
            Blk = xa_air_opt_bw_blk(al_car(Bs), Cx),
            Tm = xa_air_blk_term(Blk),
            xa_air_opt_bw_f64_in(
                al_cdr(Bs),
                In,
                Cx,
                xa_air_opt_bw_f64_insts(
                    xa_air_blk_insts(Blk),
                    0,
                    In,
                    Cx,
                    case (Tm =:= nil orelse Tm =:= []) of
                        true -> Acc;
                        false -> xa_air_opt_bw_f64_ops(xa_air_term_args(Tm), In, Cx, Acc)
                    end
                )
            )
    end.

%% xa-air-opt-bw-f64-in over the operands of instructions `insts` from `i`.
% -spec xa_air_opt_bw_f64_insts(list(), integer(), any(), any(), any()) -> any().
xa_air_opt_bw_f64_insts(Insts, I, In, Cx, Acc) ->
    case (I >= al_len(Insts)) of
        true -> Acc;
        false ->
            xa_air_opt_bw_f64_insts(
                Insts,
                al_wrap((I + 1)),
                In,
                Cx,
                xa_air_opt_bw_f64_ops(xa_air_inst_args(al_at(Insts, I)), In, Cx, Acc)
            )
    end.

%% xa-air-opt-bw-f64-in over the operand list `os`, through block arguments and switch arms.
xa_air_opt_bw_f64_ops(Os, In, Cx, Acc) ->
    case (not (is_list(Os) andalso Os =/= [])) of
        true -> Acc;
        false -> xa_air_opt_bw_f64_ops(al_cdr(Os), In, Cx, xa_air_opt_bw_f64_op(al_car(Os), In, Cx, Acc))
    end.

%% xa-air-opt-bw-f64-in of operand `o`.
xa_air_opt_bw_f64_op(O, In, Cx, Acc) ->
    case (not (is_list(O) andalso O =/= [])) of
        true -> Acc;
        false -> case (al_car(O) =:= var) of
            true -> D = xa_air_opt_loop_dblk(al_nth(1, O), Cx),
            case ((not maps:is_key(al_nth(1, O), Acc)) andalso
                is_number(D) andalso
                maps:is_key(D, In) andalso
                (al_str(xa_air_opt_licm_type_of(al_nth(1, O), al_at(Cx, 2))) =:= "f64")) of
                true -> al_put(Acc, al_nth(1, O), true);
                false -> Acc
            end;
            false -> case (al_car(O) =:= 'blk-ref') of
                true -> xa_air_opt_bw_f64_ops(al_nth(2, O), In, Cx, Acc);
                false -> case (al_car(O) =:= 'sw-arm') of
                    true -> xa_air_opt_bw_f64_ops(al_cdr(al_cdr(O)), In, Cx, Acc);
                    false -> Acc
                end
            end
        end
    end.

%% Number of `f64` names in `los`.
% -spec xa_air_opt_bw_nf64(any(), any(), integer()) -> any().
xa_air_opt_bw_nf64(Los, Cx, Acc) ->
    case (Los =:= nil orelse Los =:= []) of
        true -> Acc;
        false -> case (al_str(xa_air_opt_licm_type_of(al_car(Los), al_at(Cx, 2))) =:= "f64") of
            true -> xa_air_opt_bw_nf64(al_cdr(Los), Cx, al_wrap((Acc + 1)));
            false -> xa_air_opt_bw_nf64(al_cdr(Los), Cx, Acc)
        end
    end.

%% `(seen . acc)` with the unseen names of `us` added to both, or nil when one is a raw `ptr`.
xa_air_opt_bw_add_new(Us, Seen, Acc, Cx) ->
    case (Us =:= nil orelse Us =:= []) of
        true -> al_cons(Seen, Acc);
        false -> case maps:is_key(al_car(Us), Seen) of
            true -> xa_air_opt_bw_add_new(al_cdr(Us), Seen, Acc, Cx);
            false -> case (al_str(xa_air_opt_licm_type_of(al_car(Us), al_at(Cx, 2))) =:= "ptr") of
                true -> nil;
                false -> xa_air_opt_bw_add_new(al_cdr(Us), al_put(Seen, al_car(Us), true), al_cons(al_car(Us), Acc), Cx)
            end
        end
    end.

%% Last site of `ss` whose group key is one of the guarded groups `gs`, or `best`.
xa_air_opt_bw_last(Ss, Gs, Best) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> Best;
        false -> case al_truthy(xa_air_opt_bw_gkey_in_p(xa_air_opt_bw_key(al_car(Ss)), Gs)) of
            true -> xa_air_opt_bw_last(al_cdr(Ss), Gs, al_car(Ss));
            false -> xa_air_opt_bw_last(al_cdr(Ss), Gs, Best)
        end
    end.

%% True when `k` keys one of the groups `gs`.
xa_air_opt_bw_gkey_in_p(K, Gs) ->
    case (Gs =:= nil orelse Gs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Gs)) =:= K) of
            true -> true;
            false -> xa_air_opt_bw_gkey_in_p(K, al_cdr(Gs))
        end
    end.

%% Map of the member blocks of groups `gs` other than head `h` to t.
% -spec xa_air_opt_bw_mem_set(any(), integer(), any()) -> any().
xa_air_opt_bw_mem_set(Ss, H, Acc) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> Acc;
        false -> case (al_car(al_car(Ss)) =:= H) of
            true -> xa_air_opt_bw_mem_set(al_cdr(Ss), H, Acc);
            false -> xa_air_opt_bw_mem_set(al_cdr(Ss), H, al_put(Acc, al_car(al_car(Ss)), true))
        end
    end.

%% Versioning plan of head check block `h`: #(h head-site conds merge rset shared live-outs members recheck), or nil
%% when no group selection saves a compare or no merge block among the first 4 spine blocks past the last member
%% closes a valid region. `recheck` is nil, or `(region-block-names . region-defs)` for xa-air-opt-bw-zcheck-blks.
% -spec xa_air_opt_bw_plan(integer(), any()) -> any().
xa_air_opt_bw_plan(H, Cx) ->
    Bs = xa_air_opt_bw_spine(H, H, Cx, 192, 1600, nil),
    Ss = xa_air_opt_bw_sites(Bs, Cx, nil),
    Hs = al_car(Ss),
    Gs = case ((Hs =:= nil orelse Hs =:= []) orelse (not (al_car(Hs) =:= H)) orelse al_null(al_cdr(Ss))) of
        true -> nil;
        false -> xa_air_opt_bw_groups(Ss, H, Cx, #{}, nil)
    end,
    H0 = case (Gs =:= nil orelse Gs =:= []) of
        true -> nil;
        false -> xa_air_opt_bw_head_group(Gs, xa_air_opt_bw_key(Hs))
    end,
    Inc = case (H0 =:= nil orelse H0 =:= []) of
        true -> nil;
        false -> xa_air_opt_bw_pick(xa_air_opt_bw_other_groups(Gs, al_car(H0), nil), [H0], Hs, Cx)
    end,
    Last = case ((Inc =:= nil orelse Inc =:= []) orelse (xa_air_opt_bw_gain(Inc, Hs, Cx) < 1)) of
        true -> nil;
        false -> xa_air_opt_bw_last(Ss, Inc, nil)
    end,
    After = case ((Last =:= nil orelse Last =:= []) orelse (al_car(Last) =:= H)) of
        true -> nil;
        false -> al_cdr(xa_air_opt_bw_from(Bs, al_car(Last)))
    end,
    case ((Last =:= nil orelse Last =:= []) orelse (al_car(Last) =:= H)) of
        true -> nil;
        false ->
            xa_air_opt_bw_try_ms(
                case (After =:= nil orelse After =:= []) of
                    true -> [xa_air_opt_bw_rid(al_nth(2, Last), Cx)];
                    false -> After
                end,
                4,
                H,
                Hs,
                Inc,
                xa_air_opt_bw_members(Inc, nil),
                al_wrap((24 + al_wrap((24 * xa_air_opt_bw_gain(Inc, Hs, Cx))))),
                Cx,
                nil
            )
    end.

%% Suffix of list `bs` starting at element `b`.
% -spec xa_air_opt_bw_from(any(), integer()) -> any().
xa_air_opt_bw_from(Bs, B) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> nil;
        false -> case (al_car(Bs) =:= B) of
            true -> Bs;
            false -> xa_air_opt_bw_from(al_cdr(Bs), B)
        end
    end.

%% First valid region plan over the merge candidates `ms` (at most `n` of them) whose region holds at most `ilim`
%% instructions (a budget the plan's gain scales, bounding the code each saved compare duplicates), preferring one
%% that needs no recheck (xa-air-opt-bw-zcheck-blks) to `alt`, the first one that does.
% -spec xa_air_opt_bw_try_ms(any(), integer(), integer(), any(), any(), any(), integer(), any(), any()) -> any().
xa_air_opt_bw_try_ms(Ms, N, H, Hs, Inc, Mems, Ilim, Cx, Alt) ->
    case ((Ms =:= nil orelse Ms =:= []) orelse (N =< 0) orelse (not is_number(al_car(Ms)))) of
        true -> Alt;
        false ->
            Pl = xa_air_opt_bw_plan_region(H, Hs, Inc, al_car(Ms), Mems, Ilim, Cx),
            case (Pl =:= nil orelse Pl =:= []) of
                true -> xa_air_opt_bw_try_ms(al_cdr(Ms), al_wrap((N - 1)), H, Hs, Inc, Mems, Ilim, Cx, Alt);
                false -> case al_null(al_at(Pl, 8)) of
                    true -> Pl;
                    false -> xa_air_opt_bw_try_ms(
                        al_cdr(Ms),
                        al_wrap((N - 1)),
                        H,
                        Hs,
                        Inc,
                        Mems,
                        Ilim,
                        Cx,
                        case (Alt =:= nil orelse Alt =:= []) of
                            true -> Pl;
                            false -> Alt
                        end
                    )
                end
            end
    end.

%% The group of `gs` keyed `k`, or nil.
xa_air_opt_bw_head_group(Gs, K) ->
    case (Gs =:= nil orelse Gs =:= []) of
        true -> nil;
        false -> case (al_car(al_car(Gs)) =:= K) of
            true -> al_car(Gs);
            false -> xa_air_opt_bw_head_group(al_cdr(Gs), K)
        end
    end.

%% Groups of `gs` other than the one keyed `k`, in order.
xa_air_opt_bw_other_groups(Gs, K, Acc) ->
    case (Gs =:= nil orelse Gs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(al_car(Gs)) =:= K) of
            true -> xa_air_opt_bw_other_groups(al_cdr(Gs), K, Acc);
            false -> xa_air_opt_bw_other_groups(al_cdr(Gs), K, al_cons(al_car(Gs), Acc))
        end
    end.

%% Region half of xa-air-opt-bw-plan for head `h`, head site `hs`, groups `inc` with members `mems` and merge block
%% `m`: the region is everything reached from the head's true arm before `m`, at most `ilim` instructions. Only
%% region blocks may precede `m`, and no region block may dominate `h`, so values the original copy reads from earlier
%% region blocks are never taken from around a loop. The original copy may have other entries (a shared slow path
%% from above the head); when one is reachable from `m` without passing `h`, the plan asks the rounds to recheck the
%% versioned function (xa-air-opt-bw-zcheck-blks) before keeping it. At most 16 live-outs, and few `f64` ones where the
%% vector registers are crowded (xa-air-opt-bw-f64-crowded-p).
% -spec xa_air_opt_bw_plan_region(integer(), any(), any(), integer(), any(), integer(), any()) -> any().
xa_air_opt_bw_plan_region(H, Hs, Inc, M, Mems, Ilim, Cx) ->
    W = xa_air_opt_bw_walk([xa_air_opt_bw_rid(al_nth(2, Hs), Cx)], H, M, Cx, #{}, #{}, 0),
    Wk = case (W =:= nil orelse W =:= []) of
        true -> nil;
        false -> maps:keys(al_car(W))
    end,
    WOk = ((not (W =:= nil orelse W =:= [])) andalso (xa_air_opt_bw_ninsts(Wk, Cx, 0) =< Ilim)),
    Dm = case al_truthy(WOk) of
        true -> xa_air_opt_bw_defs(Wk, Cx, #{});
        false -> nil
    end,
    Ab = case al_truthy(WOk) of
        true -> xa_air_opt_bw_absorb(maps:keys(al_cdr(W)), Cx, al_car(W), Dm, nil);
        false -> nil
    end,
    Rset = case (Ab =:= nil orelse Ab =:= []) of
        true -> nil;
        false -> al_car(Ab)
    end,
    SameRset = ((not (Ab =:= nil orelse Ab =:= [])) andalso (al_len(Rset) =:= al_len(al_car(W)))),
    Rl = case (Ab =:= nil orelse Ab =:= []) of
        true -> nil;
        false -> case al_truthy(SameRset) of
            true -> Wk;
            false -> maps:keys(Rset)
        end
    end,
    Ok = case (not (Ab =:= nil orelse Ab =:= [])) of
        true ->
            case al_truthy(xa_be_leaf_nnz_roots_in_pm_p(maps:get(M, al_at(Cx, 3), nil), Rset)) of
                true ->
                    case (al_truthy(SameRset) orelse (xa_air_opt_bw_ninsts(Rl, Cx, 0) =< Ilim)) of
                        true ->
                            case al_truthy(xa_air_opt_bw_mems_in_p(Mems, Rset, H)) of
                                true ->
                                    case al_truthy(xa_air_opt_bw_region_ok_p(Rl, Cx)) of
                                        true ->
                                            xa_air_opt_bw_idoms_clear_p(H, Rset, al_at(Cx, 5), al_len(al_at(Cx, 0)));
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
    Af = case al_truthy(Ok) of
        true ->
            xa_air_opt_bw_after(
                xa_air_opt_bw_succs(M, Cx),
                H,
                Cx,
                Rset,
                al_put(#{}, M, true),
                #{},
                al_len(al_at(Cx, 0))
            );
        false -> nil
    end,
    Dr = case (Af =:= nil orelse Af =:= []) of
        true -> nil;
        false -> case al_truthy(SameRset) of
            true -> Dm;
            false -> xa_air_opt_bw_defs(Rl, Cx, #{})
        end
    end,
    Lo = case (Af =:= nil orelse Af =:= []) of
        true -> nil;
        false ->
            xa_air_opt_bw_liveouts(
                xa_append_fast(al_cdr(Ab), maps:keys(al_car(Af))),
                Cx,
                Rset,
                al_cdr(Ab),
                M,
                Dr,
                #{},
                nil
            )
    end,
    case ((Lo =:= nil orelse Lo =:= []) orelse
        (not al_truthy(al_car(Lo))) orelse
        (xa_list_len(al_cdr(Lo)) > 16) orelse
        al_truthy(xa_air_opt_bw_f64_crowded_p(al_cdr(Lo), al_car(Af), H, Cx))) of
        true -> nil;
        false ->
            al_vec([
                H,
                Hs,
                xa_air_opt_bw_conds(Inc, Hs, Cx),
                M,
                Rset,
                al_cdr(Ab),
                al_cdr(Lo),
                xa_air_opt_bw_mem_set(Mems, H, #{}),
                case (al_len(al_cdr(Af)) =:= 0) of
                    true -> nil;
                    false -> al_cons(xa_air_opt_bw_blk_names_of(Rl, Cx, nil), Dr)
                end
            ])
    end.

%% Names of the block ids `bs`.
xa_air_opt_bw_blk_names_of(Bs, Cx, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> Acc;
        false ->
            xa_air_opt_bw_blk_names_of(
                al_cdr(Bs),
                Cx,
                al_cons(xa_air_blk_name(xa_air_opt_bw_blk(al_car(Bs), Cx)), Acc)
            )
    end.

%% True when, in the versioned function of context `cx`, every use in the original region blocks named `rns` of a
%% value the region defines (map `dm`) is dominated by its definition. Plans whose merge block can reach region
%% blocks again (a shared slow path entering the region from above the head, run on a later loop trip) need this:
%% since no region block dominates the head, a definition that dominates a use here also ran after the last hot copy
%% before it, so no original block reads a value that only the hot copy computed.
xa_air_opt_bw_zcheck_blks(Rns, Dm, Cx) ->
    case (Rns =:= nil orelse Rns =:= []) of
        true -> true;
        false ->
            B = maps:get(al_car(Rns), al_at(Cx, 1), nil),
            Us = case is_number(B) of
                true -> xa_air_opt_bw_blk_uses(xa_air_opt_bw_blk(B, Cx), Dm);
                false -> nil
            end,
            case is_number(B) of
                true ->
                    case al_truthy(xa_air_opt_bw_zuses_ok(Us, B, Cx)) of
                        true ->
                            xa_air_opt_bw_zcheck_blks(al_cdr(Rns), Dm, Cx);
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% True when the definition of each SSA name of `us` dominates block `b`.
% -spec xa_air_opt_bw_zuses_ok(any(), integer(), any()) -> any().
xa_air_opt_bw_zuses_ok(Us, B, Cx) ->
    case (Us =:= nil orelse Us =:= []) of
        true -> true;
        false ->
            D = xa_air_opt_loop_dblk(al_car(Us), Cx),
            case is_number(D) of
                true ->
                    case al_truthy(xa_air_v_dom_p(D, B, al_at(Cx, 5))) of
                        true ->
                            xa_air_opt_bw_zuses_ok(al_cdr(Us), B, Cx);
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Total instruction count of the blocks `bs`.
% -spec xa_air_opt_bw_ninsts(any(), any(), integer()) -> any().
xa_air_opt_bw_ninsts(Bs, Cx, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> Acc;
        false ->
            xa_air_opt_bw_ninsts(
                al_cdr(Bs),
                Cx,
                al_wrap((Acc + al_len(xa_air_blk_insts(xa_air_opt_bw_blk(al_car(Bs), Cx)))))
            )
    end.

%% True when every member site of `ss` other than the head `h` lies in `rset`.
% -spec xa_air_opt_bw_mems_in_p(any(), any(), integer()) -> any().
xa_air_opt_bw_mems_in_p(Ss, Rset, H) ->
    case (Ss =:= nil orelse Ss =:= []) of
        true -> true;
        false -> case ((al_car(al_car(Ss)) =:= H) orelse maps:is_key(al_car(al_car(Ss)), Rset)) of
            true -> xa_air_opt_bw_mems_in_p(al_cdr(Ss), Rset, H);
            false -> nil
        end
    end.

%% Next head check after the blocks of RPO list `rpo`: the first non-cold site block not listed in `failed` (block
%% names) whose plan exists. Returns `(plan . failed)`, the failed set extended with every head tried in vain.
% -spec xa_air_opt_bw_find(any(), any(), any(), integer()) -> any().
xa_air_opt_bw_find(Rpo, Cx, Failed, Budget) ->
    case ((Rpo =:= nil orelse Rpo =:= []) orelse (Budget =< 0)) of
        true -> al_cons(nil, Failed);
        false ->
            B = al_car(Rpo),
            Nm = xa_air_blk_name(xa_air_opt_bw_blk(B, Cx)),
            Try = ((not maps:is_key(Nm, Failed)) andalso
                (not al_truthy(xa_air_opt_bw_cold_p(B, Cx))) andalso
                (not al_null(xa_air_opt_bw_site(B, Cx)))),
            Pl = case al_truthy(Try) of
                true -> xa_air_opt_bw_plan(B, Cx);
                false -> nil
            end,
            case (not (Pl =:= nil orelse Pl =:= [])) of
                true -> al_cons(Pl, Failed);
                false -> case al_truthy(Try) of
                    true -> xa_air_opt_bw_find(al_cdr(Rpo), Cx, al_put(Failed, Nm, true), al_wrap((Budget - 1)));
                    false -> xa_air_opt_bw_find(al_cdr(Rpo), Cx, Failed, Budget)
                end
            end
    end.

%% True when no key in map `m` starts with `pfx` (O(|m|) unordered `map-fold`, zero `map-keys` sort).
% -spec xa_air_opt_bw_pfx_free_m(any(), string()) -> boolean().
xa_air_opt_bw_pfx_free_m(M, Pfx) ->
    al_map_fold(fun(Ok, K, _V) -> case (al_truthy(Ok) andalso
        al_truthy(string_eq_at(
            case is_list(K) of
                true -> K;
                false -> al_str(K)
            end,
            0,
            Pfx
        ))) of
        true -> nil;
        false -> Ok
    end end, true, M).

%% Prefix `bw<k>#` that starts no block name and no SSA name of the function, from `k` up. When `fresh` (the function
%% held no name starting `bw` before round 0, so only the rounds' own `bw<j>#` names, j < k, can start so), `bw<k>#`
%% itself without a scan.
% -spec xa_air_opt_bw_pick_pfx(integer(), any(), any()) -> any().
xa_air_opt_bw_pick_pfx(K, Cx, Fresh) ->
    Pfx = ("bw" ++ al_str(K) ++ "#"),
    case (al_truthy(Fresh) orelse
        (al_truthy(xa_air_opt_bw_pfx_free_m(al_at(Cx, 1), Pfx)) andalso
            al_truthy(xa_air_opt_bw_pfx_free_m(al_at(Cx, 2), Pfx)))) of
        true -> Pfx;
        false -> xa_air_opt_bw_pick_pfx(al_wrap((K + 1)), Cx, nil)
    end.

%% Operand `o` with SSA names renamed through `vren` (name -> operand) and block names through `bren` (name -> name),
%% through block arguments, switch arms and `len-of` fact operands.
xa_air_opt_bw_ren_op(O, Vren, Bren) ->
    case (not (is_list(O) andalso O =/= [])) of
        true -> O;
        false -> case (al_car(O) =:= var) of
            true -> H = maps:get(al_nth(1, O), Vren, nil),
            case (H =:= nil orelse H =:= []) of
                true -> O;
                false -> H
            end;
            false -> case (al_car(O) =:= 'blk-ref') of
                true -> Nb = maps:get(al_nth(1, O), Bren, nil),
                [
                    'blk-ref',
                    case (Nb =:= nil orelse Nb =:= []) of
                        true -> al_nth(1, O);
                        false -> Nb
                    end,
                    xa_air_opt_bw_ren_ops(al_nth(2, O), Vren, Bren, nil)
                ];
                false -> case (al_car(O) =:= 'sw-arm') of
                    true -> ['sw-arm' | al_cons(al_nth(1, O), xa_air_opt_bw_ren_ops(al_cdr(al_cdr(O)), Vren, Bren, nil))];
                    false -> case (al_car(O) =:= 'imm-fact') of
                        true -> al_cons('imm-fact', xa_air_opt_bw_ren_facts(al_cdr(O), Vren, nil));
                        false -> O
                    end
                end
            end
        end
    end.

%% xa-air-opt-bw-ren-op over the operand list `os`.
xa_air_opt_bw_ren_ops(Os, Vren, Bren, Acc) ->
    case (not (is_list(Os) andalso Os =/= [])) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_bw_ren_ops(
                al_cdr(Os),
                Vren,
                Bren,
                al_cons(xa_air_opt_bw_ren_op(al_car(Os), Vren, Bren), Acc)
            )
    end.

%% Facts `fs` with the value named by each `len-of` fact renamed through `vren`.
xa_air_opt_bw_ren_facts(Fs, Vren, Acc) ->
    case (not (is_list(Fs) andalso Fs =/= [])) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_car(Fs)) andalso
            (al_str(al_car(al_car(Fs))) =:= "len-of") andalso
            al_pairp(al_cdr(al_car(Fs))) andalso
            maps:is_key(al_nth(1, al_car(Fs)), Vren)) of
            true -> xa_air_opt_bw_ren_facts(
                al_cdr(Fs),
                Vren,
                al_cons([al_car(al_car(Fs)), al_nth(1, maps:get(al_nth(1, al_car(Fs)), Vren, nil))], Acc)
            );
            false -> xa_air_opt_bw_ren_facts(al_cdr(Fs), Vren, al_cons(al_car(Fs), Acc))
        end
    end.

%% `(name type ...)` entries `ds` renamed through `vren` (their facts too).
xa_air_opt_bw_ren_defs(Ds, Vren, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> lists:reverse(Acc);
        false ->
            D = al_car(Ds),
            H = maps:get(al_car(D), Vren, nil),
            Nm = case (H =:= nil orelse H =:= []) of
                true -> al_car(D);
                false -> al_nth(1, H)
            end,
            xa_air_opt_bw_ren_defs(
                al_cdr(Ds),
                Vren,
                al_cons(case al_pairp(al_cdr(al_cdr(D))) of
                    true -> [Nm, al_nth(1, D), xa_air_opt_bw_ren_facts(al_nth(2, D), Vren, nil)];
                    false -> [Nm, al_nth(1, D)]
                end, Acc)
            )
    end.

%% Instructions `insts` from `i` with destinations, operands and `len-of` facts renamed through `vren`/`bren`.
% -spec xa_air_opt_bw_ren_insts(list(), integer(), any(), any(), any()) -> any().
xa_air_opt_bw_ren_insts(Insts, I, Vren, Bren, Acc) ->
    case (I >= al_len(Insts)) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Ins = al_at(Insts, I),
            xa_air_opt_bw_ren_insts(
                Insts,
                al_wrap((I + 1)),
                Vren,
                Bren,
                al_cons(xa_air_mk_inst(
                    xa_air_opt_bw_ren_defs(xa_air_inst_dsts(Ins), Vren, nil),
                    xa_air_inst_op(Ins),
                    xa_air_opt_bw_ren_ops(xa_air_inst_args(Ins), Vren, Bren, nil),
                    xa_air_opt_bw_ren_facts(xa_air_inst_facts(Ins), Vren, nil),
                    xa_air_inst_src(Ins),
                    xa_air_inst_attrs(Ins)
                ), Acc)
            )
    end.

%% Terminator operands `as` renamed through `vren`/`bren`, each edge to merge block `mname` given the extra arguments
%% `extra` after its own.
xa_air_opt_bw_ren_targs(As, Vren, Bren, Mname, Extra, Acc) ->
    case (not (is_list(As) andalso As =/= [])) of
        true -> lists:reverse(Acc);
        false -> case (al_truthy(xa_air_opt_loop_ref_p(al_car(As))) andalso (al_nth(1, al_car(As)) =:= Mname)) of
            true -> xa_air_opt_bw_ren_targs(
                al_cdr(As),
                Vren,
                Bren,
                Mname,
                Extra,
                al_cons([
                    'blk-ref',
                    Mname,
                    xa_append_fast(xa_air_opt_bw_ren_ops(al_nth(2, al_car(As)), Vren, Bren, nil), Extra)
                ], Acc)
            );
            false -> xa_air_opt_bw_ren_targs(
                al_cdr(As),
                Vren,
                Bren,
                Mname,
                Extra,
                al_cons(xa_air_opt_bw_ren_op(al_car(As), Vren, Bren), Acc)
            )
        end
    end.

%% Terminator `tm` renamed through xa-air-opt-bw-ren-targs.
xa_air_opt_bw_ren_term(Tm, Vren, Bren, Mname, Extra) ->
    case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false ->
            xa_air_mk_term(
                xa_air_term_op(Tm),
                xa_air_opt_bw_ren_targs(xa_air_term_args(Tm), Vren, Bren, Mname, Extra, nil),
                xa_air_term_src(Tm),
                xa_air_term_attrs(Tm)
            )
    end.

%% `(insts . operand)` of the word `root + k` (the root itself when k is 0) emitted as `gname` (a `(bits x)` root as
%% `gname`b first), insts reversed onto `acc`.
xa_air_opt_bw_g_add(Root, K, Gname, Acc) ->
    Acc1 = case (is_list(Root) andalso Root =/= []) of
        true -> al_cons(xa_air_mk_inst([[(Gname ++ "b"), "i64"]], "l.val.bits", [[var, al_nth(1, Root)]], nil, nil, nil), Acc);
        false -> Acc
    end,
    R = case (is_list(Root) andalso Root =/= []) of
        true -> [var, (Gname ++ "b")];
        false -> [var, Root]
    end,
    case (K =:= 0) of
        true -> al_cons(Acc1, R);
        false -> [al_cons(xa_air_mk_inst([[Gname, "i64"]], "l.add", [R, ['imm-i', K]], nil, nil, nil), Acc1) | [var, Gname]]
    end.

%% `(insts . operand)` of site `s`'s bound at head `h`: its own bound when available there, else the count word of its
%% vector (+3) or string (+6) (shifted left by 3 for a 't/'ts bound) emitted as `gname` and `gname`s.
% -spec xa_air_opt_bw_g_bound(any(), integer(), any(), any(), any()) -> any().
xa_air_opt_bw_g_bound(S, H, Cx, Gname, Acc) ->
    case al_truthy(xa_air_opt_bw_avail_p(al_nth(9, S), H, Cx)) of
        true -> [Acc | [var, al_nth(9, S)]];
        false ->
            Lk = al_nth(5, S),
            Off = case ((Lk =:= rs) orelse (Lk =:= ts)) of
                true -> 6;
                false -> 3
            end,
            Ld = xa_air_mk_inst(
                [[Gname, "i64"]],
                "l.load",
                [['imm-type', "i64"], [var, al_nth(4, S)], ['imm-i', Off]],
                nil,
                nil,
                nil
            ),
            Op2 = case ((Lk =:= true) orelse (Lk =:= ts)) of
                true -> "l.shl";
                false -> case is_number(Lk) of
                    true -> "l.sub";
                    false -> nil
                end
            end,
            case (Op2 =:= nil orelse Op2 =:= []) of
                true -> [al_cons(Ld, Acc) | [var, Gname]];
                false ->
                    [[xa_air_mk_inst(
    [[(Gname ++ "s"), "i64"]],
    Op2,
    [
        [var, Gname],
        [
            'imm-i',
            case is_number(Lk) of
                true -> Lk;
                false -> 3
            end
        ]
    ],
    nil,
    nil,
    nil
) | al_cons(Ld, Acc)] | [var, (Gname ++ "s")]]
            end
    end.

%% Instructions of guard condition `cd` at head `h` with fresh names `gp`<...>, ending in the `b1` named `gp`c:
%% `(hi s)` is `A(kmax) <u L` of site s, `(sign s)` is `root + kmin >= 0`.
% -spec xa_air_opt_bw_g_insts(any(), integer(), any(), any()) -> any().
xa_air_opt_bw_g_insts(Cd, H, Cx, Gp) ->
    S = al_nth(1, Cd),
    Form = al_nth(6, S),
    Cn = (Gp ++ "c"),
    Ix = case (Form =:= c) of
        true -> [nil | ['imm-i', al_nth(8, S)]];
        false -> case (al_car(Cd) =:= sign) of
            true -> xa_air_opt_bw_g_add(al_nth(7, S), al_nth(8, S), (Gp ++ "a"), nil);
            false -> case (Form =:= s) of
                true -> A = xa_air_opt_bw_g_add(al_nth(7, S), al_nth(8, S), (Gp ++ "a"), nil),
                [al_cons(xa_air_mk_inst([[(Gp ++ "x"), "i64"]], "l.sar", [al_cdr(A), ['imm-i', 3]], nil, nil, nil), al_car(A)) | [var, (Gp ++ "x")]];
                false -> xa_air_opt_bw_g_add(al_nth(7, S), al_nth(8, S), (Gp ++ "a"), nil)
            end
        end
    end,
    case (al_car(Cd) =:= sign) of
        true -> lists:reverse(al_cons(xa_air_mk_inst([[Cn, "b1"]], "l.ge", [al_cdr(Ix), ['imm-i', 0]], nil, nil, nil), al_car(Ix)));
        false ->
            Bd = xa_air_opt_bw_g_bound(S, H, Cx, (Gp ++ "n"), al_car(Ix)),
            lists:reverse(al_cons(xa_air_mk_inst([[Cn, "b1"]], "l.ult", [al_cdr(Ix), al_cdr(Bd)], nil, nil, nil), al_car(Bd)))
    end.

%% Guard blocks `gpfx`<i> for conditions `cds` (numbered from `i`): each tests one condition and falls back to the
%% head's original true arm `tref`; the last enters the hot copy through `hot`. Returns the blocks in order.
% -spec xa_air_opt_bw_g_blocks(any(), integer(), integer(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_bw_g_blocks(Cds, I, H, Cx, Gpfx, Tref, Hot, Acc) ->
    case (Cds =:= nil orelse Cds =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Gp = (Gpfx ++ al_str(I)),
            Next = case al_null(al_cdr(Cds)) of
                true -> Hot;
                false -> ['blk-ref', (Gpfx ++ al_str(al_wrap((I + 1)))), nil]
            end,
            Blk = xa_air_mk_blk(
                -1,
                Gp,
                nil,
                xa_air_list_to_vec(xa_air_opt_bw_g_insts(al_car(Cds), H, Cx, Gp)),
                xa_air_mk_term("br", [[var, (Gp ++ "c")], Next, Tref], nil, nil),
                nil
            ),
            xa_air_opt_bw_g_blocks(al_cdr(Cds), al_wrap((I + 1)), H, Cx, Gpfx, Tref, Hot, al_cons(Blk, Acc))
    end.

%% Hot copy of region block `blk`: names renamed through `vren`/`bren`, a member's check (`mem-p`) folded to a jump to
%% its true arm, edges to merge block `mname` extended with `extra` (the copies of the live-out values).
xa_air_opt_bw_clone_blk(Blk, MemP, Vren, Bren, Mname, Extra) ->
    Tm = xa_air_blk_term(Blk),
    Ntm = case al_truthy(MemP) of
        true ->
            xa_air_mk_term(
                "jump",
                xa_air_opt_bw_ren_targs([al_nth(1, xa_air_term_args(Tm))], Vren, Bren, Mname, Extra, nil),
                xa_air_term_src(Tm),
                nil
            );
        false -> xa_air_opt_bw_ren_term(Tm, Vren, Bren, Mname, Extra)
    end,
    xa_air_mk_blk(
        -1,
        maps:get(xa_air_blk_name(Blk), Bren, nil),
        xa_air_opt_bw_ren_defs(xa_air_blk_params(Blk), Vren, nil),
        xa_air_opt_bw_ren_insts(xa_air_blk_insts(Blk), 0, Vren, Bren, nil),
        Ntm,
        xa_air_blk_attrs(Blk)
    ).

%% Original region block `blk`, now the cold fallback: edges to merge block `mname` pass the live-out values `extra`.
xa_air_opt_bw_cold_blk(Blk, Mname, Extra) ->
    As = xa_air_blk_attrs(Blk),
    xa_air_mk_blk(
        -1,
        xa_air_blk_name(Blk),
        xa_air_blk_params(Blk),
        xa_air_blk_insts(Blk),
        xa_air_opt_bw_ren_term(xa_air_blk_term(Blk), #{}, #{}, Mname, Extra),
        case al_truthy(xa_air_opt_licm_tag_p(As, "cold")) of
            true -> As;
            false -> al_cons("cold", As)
        end
    ).

%% Block `blk` outside the region with live-out reads renamed through `mren` (unchanged when `mren` is empty).
xa_air_opt_bw_out_blk(Blk, Mren) ->
    case (al_len(Mren) =:= 0) of
        true -> Blk;
        false ->
            xa_air_mk_blk(
                -1,
                xa_air_blk_name(Blk),
                xa_air_opt_bw_ren_defs(xa_air_blk_params(Blk), Mren, nil),
                xa_air_opt_bw_ren_insts(xa_air_blk_insts(Blk), 0, Mren, #{}, nil),
                xa_air_opt_bw_ren_term(xa_air_blk_term(Blk), Mren, #{}, "", nil),
                xa_air_blk_attrs(Blk)
            )
    end.

%% Rename maps `(vren . bren)` sending each name defined in, and each block of, the region blocks `bs` to its `cp`
%% prefixed copy.
xa_air_opt_bw_ren_maps(Bs, Cx, Cp, Vren, Bren) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> al_cons(Vren, Bren);
        false ->
            Blk = xa_air_opt_bw_blk(al_car(Bs), Cx),
            Dm = xa_air_opt_bw_defs([al_car(Bs)], Cx, #{}),
            xa_air_opt_bw_ren_maps(
                al_cdr(Bs),
                Cx,
                Cp,
                xa_air_opt_bw_pfx_vars(maps:keys(Dm), Cp, Vren),
                al_put(Bren, xa_air_blk_name(Blk), (Cp ++ xa_air_blk_name(Blk)))
            )
    end.

%% `vren` with each name of `ns` sent to `(var cp<name>)`.
xa_air_opt_bw_pfx_vars(Ns, Cp, Vren) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> Vren;
        false -> xa_air_opt_bw_pfx_vars(al_cdr(Ns), Cp, al_put(Vren, al_car(Ns), [var, (Cp ++ al_car(Ns))]))
    end.

%% Facts `fs` of a live-out minus the allocation-site facts (`young`, `unique`, `noescape`) a merged parameter cannot
%% keep and the `len-of` facts naming a value of `dm` (the region's definitions) that `mren` does not rename.
xa_air_opt_bw_merge_facts(Fs, Mren, Dm, Acc) ->
    case (not (is_list(Fs) andalso Fs =/= [])) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(begin
            K = al_str(case al_pairp(al_car(Fs)) of
            true -> al_car(al_car(Fs));
            false -> al_car(Fs)
        end),
            ((K =:= "young") orelse
                (K =:= "unique") orelse
                (K =:= "noescape") orelse
                ((K =:= "len-of") andalso
                    al_pairp(al_car(Fs)) andalso
                    al_pairp(al_cdr(al_car(Fs))) andalso
                    maps:is_key(al_nth(1, al_car(Fs)), Dm) andalso
                    (not maps:is_key(al_nth(1, al_car(Fs)), Mren))))
        end) of
            true -> xa_air_opt_bw_merge_facts(al_cdr(Fs), Mren, Dm, Acc);
            false -> xa_air_opt_bw_merge_facts(al_cdr(Fs), Mren, Dm, al_cons(al_car(Fs), Acc))
        end
    end.

%% Merge parameters `(mp<v> type facts)` for the live-out values `los`. A `len-of` fact naming a value the region
%% defines (`dm`) that is no live-out is dropped: that value does not dominate the merge block, and a live-out it names
%% is renamed to its own merge parameter.
xa_air_opt_bw_merge_params(Los, Mp, Cx, Mren, Dm, Acc) ->
    case (Los =:= nil orelse Los =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Vn = al_car(Los),
            xa_air_opt_bw_merge_params(
                al_cdr(Los),
                Mp,
                Cx,
                Mren,
                Dm,
                al_cons([
                    (Mp ++ Vn),
                    xa_air_opt_licm_type_of(Vn, al_at(Cx, 2)),
                    xa_air_opt_bw_ren_facts(
                        xa_air_opt_bw_merge_facts(xa_air_opt_licm_facts_of(Vn, al_at(Cx, 2)), Mren, Dm, nil),
                        Mren,
                        nil
                    )
                ], Acc)
            )
    end.

%% Operands `(var x)` for each name of `ns` renamed through `ren` (identity when absent).
xa_air_opt_bw_var_ops(Ns, Ren, Acc) ->
    case (Ns =:= nil orelse Ns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_bw_var_ops(
                al_cdr(Ns),
                Ren,
                al_cons(begin
                    H = maps:get(al_car(Ns), Ren, nil),
                    case (H =:= nil orelse H =:= []) of
                        true -> [var, al_car(Ns)];
                        false -> H
                    end
                end, Acc)
            )
    end.

%% Region blocks the hot copy reaches from work list `wl` (a map `acc` of block ids): every successor in `rset`, but only
%% the true arm of a member check (`mems`), whose other arm the copy folds away.
xa_air_opt_bw_hot_set(Wl, Rset, Mems, Cx, Acc) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Acc;
        false -> case (maps:is_key(al_car(Wl), Acc) orelse (not maps:is_key(al_car(Wl), Rset))) of
            true -> xa_air_opt_bw_hot_set(al_cdr(Wl), Rset, Mems, Cx, Acc);
            false -> case maps:is_key(al_car(Wl), Mems) of
                true -> Tm = xa_air_blk_term(xa_air_opt_bw_blk(al_car(Wl), Cx)),
                xa_air_opt_bw_hot_set(
                    al_cons(xa_air_opt_bw_rid(al_nth(1, xa_air_term_args(Tm)), Cx), al_cdr(Wl)),
                    Rset,
                    Mems,
                    Cx,
                    al_put(Acc, al_car(Wl), true)
                );
                false -> xa_air_opt_bw_hot_set(
                    xa_append_fast(xa_air_opt_bw_succs(al_car(Wl), Cx), al_cdr(Wl)),
                    Rset,
                    Mems,
                    Cx,
                    al_put(Acc, al_car(Wl), true)
                )
            end
        end
    end.

%% Hot copies of the region blocks of `blocks` from block `b` on, in order, members (`mems`) folded.
% -spec xa_air_opt_bw_clones(list(), integer(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_bw_clones(Blocks, B, Rset, Mems, Vren, Bren, Mname, Extra, Acc) ->
    case (B >= al_len(Blocks)) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_bw_clones(
                Blocks,
                al_wrap((B + 1)),
                Rset,
                Mems,
                Vren,
                Bren,
                Mname,
                Extra,
                case maps:is_key(B, Rset) of
                    true -> al_cons(xa_air_opt_bw_clone_blk(al_at(Blocks, B), maps:is_key(B, Mems), Vren, Bren, Mname, Extra), Acc);
                    false -> Acc
                end
            )
    end.

%% Blocks of the versioned function from block `b` on: head `h` with terminator `hterm` followed by the guard blocks
%% and the hot copy (`after`), merge block `m` with the new parameters `mps`, every other block with its live-out reads
%% renamed through `mren`, and last the region blocks as cold fallbacks (`colds`, reversed), out of the hot code's way.
% -spec xa_air_opt_bw_assemble(list(), integer(), integer(), any(), any(), any(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_bw_assemble(Blocks, B, H, Hterm, After, Rset, M, Mps, Mname, Extra, Mren, Acc, Colds) ->
    case (B >= al_len(Blocks)) of
        true -> xa_obj_wasm_bs(Acc, lists:reverse(Colds));
        false ->
            Blk = al_at(Blocks, B),
            case maps:is_key(B, Rset) of
                true -> xa_air_opt_bw_assemble(
                    Blocks,
                    al_wrap((B + 1)),
                    H,
                    Hterm,
                    After,
                    Rset,
                    M,
                    Mps,
                    Mname,
                    Extra,
                    Mren,
                    Acc,
                    al_cons(xa_air_opt_bw_cold_blk(Blk, Mname, Extra), Colds)
                );
                false -> xa_air_opt_bw_assemble(
                    Blocks,
                    al_wrap((B + 1)),
                    H,
                    Hterm,
                    After,
                    Rset,
                    M,
                    Mps,
                    Mname,
                    Extra,
                    Mren,
                    case (B =:= H) of
                        true -> xa_obj_wasm_bs(
                            After,
                            al_cons(xa_air_mk_blk(
                                -1,
                                xa_air_blk_name(Blk),
                                xa_air_blk_params(Blk),
                                xa_air_blk_insts(Blk),
                                Hterm,
                                xa_air_blk_attrs(Blk)
                            ), Acc)
                        );
                        false -> case (B =:= M) of
                            true -> Ob = xa_air_opt_bw_out_blk(Blk, Mren),
                            al_cons(xa_air_mk_blk(
                        -1,
                        xa_air_blk_name(Ob),
                        xa_append_fast(xa_air_blk_params(Ob), Mps),
                        xa_air_blk_insts(Ob),
                        xa_air_blk_term(Ob),
                        xa_air_blk_attrs(Ob)
                    ), Acc);
                            false -> al_cons(xa_air_opt_bw_out_blk(Blk, Mren), Acc)
                        end
                    end,
                    Colds
                )
            end
    end.

%% Names of the blocks `bs`.
xa_air_opt_bw_blk_names(Bs, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> Acc;
        false -> xa_air_opt_bw_blk_names(al_cdr(Bs), al_cons(xa_air_blk_name(al_car(Bs)), Acc))
    end.

%% Applies plan `pl` (xa-air-opt-bw-plan) of round `k` to `fn` with context `cx` (`fresh` as in
%% xa-air-opt-bw-pick-pfx). Returns `(new-fn . names)`, names being the head and guard blocks, which later rounds must
%% not take as heads again.
% -spec xa_air_opt_bw_apply(any(), any(), any(), integer(), any()) -> any().
xa_air_opt_bw_apply(Fn, Cx, Pl, K, Fresh) ->
    H = al_at(Pl, 0),
    Hs = al_at(Pl, 1),
    M = al_at(Pl, 3),
    Rset = al_at(Pl, 4),
    Los = al_at(Pl, 6),
    Blocks = al_at(Cx, 0),
    Pfx = xa_air_opt_bw_pick_pfx(K, Cx, Fresh),
    Rm = xa_air_opt_bw_ren_maps(maps:keys(Rset), Cx, (Pfx ++ "c"), #{}, #{}),
    Mren = xa_air_opt_bw_pfx_vars(Los, (Pfx ++ "m"), #{}),
    Mname = xa_air_blk_name(al_at(Blocks, M)),
    HotRef = al_car(xa_air_opt_bw_ren_targs([al_nth(2, Hs)], al_car(Rm), al_cdr(Rm), "", nil, nil)),
    Gbs = xa_air_opt_bw_g_blocks(al_at(Pl, 2), 1, H, Cx, (Pfx ++ "g"), al_nth(2, Hs), HotRef, nil),
    Htm = xa_air_blk_term(al_at(Blocks, H)),
    Hterm = xa_air_mk_term(
        "br",
        [
            [var, al_nth(1, Hs)],
            case (Gbs =:= nil orelse Gbs =:= []) of
                true -> HotRef;
                false -> ['blk-ref', (Pfx ++ "g1"), nil]
            end,
            al_nth(3, Hs)
        ],
        xa_air_term_src(Htm),
        xa_air_term_attrs(Htm)
    ),
    Hot = xa_air_opt_bw_clones(
        Blocks,
        0,
        xa_air_opt_bw_hot_set([xa_air_opt_bw_rid(al_nth(2, Hs), Cx)], Rset, al_at(Pl, 7), Cx, #{}),
        al_at(Pl, 7),
        al_car(Rm),
        al_cdr(Rm),
        Mname,
        xa_air_opt_bw_var_ops(Los, al_car(Rm), nil),
        nil
    ),
    All = xa_air_opt_bw_assemble(
        Blocks,
        0,
        H,
        Hterm,
        xa_append_fast(Gbs, Hot),
        Rset,
        M,
        xa_air_opt_bw_merge_params(Los, (Pfx ++ "m"), Cx, Mren, al_car(Rm), nil),
        Mname,
        xa_air_opt_bw_var_ops(Los, #{}, nil),
        Mren,
        nil,
        nil
    ),
    [xa_air_opt_rebuild_fn(Fn, xa_air_list_to_vec(All)) | al_cons(xa_air_blk_name(al_at(Blocks, H)), xa_air_opt_bw_blk_names(Gbs, nil))].

%% Rounds of xa-air-opt-bw-fn from round `n` while the block count stays within `cap`: each versions the region of the
%% first head in RPO (skipping the blocks named in `failed`) whose plan saves a compare. `fresh` is nil in round 0 and
%% computed there (xa-air-opt-bw-pick-pfx); `cx0` is the context of `fn` when a recheck already computed it, else nil.
% -spec xa_air_opt_bw_rounds(any(), integer(), integer(), any(), any(), any()) -> any().
xa_air_opt_bw_rounds(Fn, N, Cap, Failed, Fresh, Cx0) ->
    case ((N >= 24) orelse (al_len(xa_air_fn_blocks(Fn)) > Cap)) of
        true -> Fn;
        false ->
            Cx = case (Cx0 =:= nil orelse Cx0 =:= []) of
                true -> xa_air_opt_bw_cx(Fn);
                false -> Cx0
            end,
            Fr = xa_air_opt_bw_find(al_at(Cx, 4), Cx, Failed, 256),
            Fr0 = case (al_null(al_car(Fr)) orelse (N > 0)) of
                true -> Fresh;
                false -> case al_truthy(xa_air_opt_bw_pfx_free_m(al_at(Cx, 1), "bw")) of
                    true ->
                        xa_air_opt_bw_pfx_free_m(al_at(Cx, 2), "bw");
                    false -> nil
                end
            end,
            case al_null(al_car(Fr)) of
                true -> Fn;
                false ->
                    Pl = al_car(Fr),
                    Ar = xa_air_opt_bw_apply(Fn, Cx, Pl, N, Fr0),
                    Zc = al_at(Pl, 8),
                    Cx2 = case (Zc =:= nil orelse Zc =:= []) of
                        true -> nil;
                        false -> xa_air_opt_bw_cx(al_car(Ar))
                    end,
                    case ((Zc =:= nil orelse Zc =:= []) orelse
                        al_truthy(xa_air_opt_bw_zcheck_blks(al_car(Zc), al_cdr(Zc), Cx2))) of
                        true ->
                            xa_air_opt_bw_rounds(
                                al_car(Ar),
                                al_wrap((N + 1)),
                                Cap,
                                xa_obj_x64_str_set(al_cdr(Ar), al_cdr(Fr)),
                                Fr0,
                                Cx2
                            );
                        false ->
                            xa_air_opt_bw_rounds(
                                Fn,
                                al_wrap((N + 1)),
                                Cap,
                                al_put(al_cdr(Fr), xa_air_blk_name(xa_air_opt_bw_blk(al_at(Pl, 0), Cx)), true),
                                Fr0,
                                Cx
                            )
                    end
            end
    end.

%% Cleanup of a versioned function: xa-air-opt-l-fn-core without its known-bits, dominator-propagation and guard
%% positioning passes, which already ran on the code the copies came from. Strength reduction, jump threading,
%% block-parameter elimination with jump merging, GVN, diamond fusion, pruning, DCE and allocation coalescing merge
%% each hot copy's straight-line blocks and share the guard's index words with it.
xa_air_opt_bw_tidy(Fn) ->
    Blocks0 = xa_air_fn_blocks(Fn),
    Valtbl0 = xa_air_fn_valtbl(Fn),
    Blkidx0 = xa_air_fn_blkidx(Fn),
    WasmP = xa_air_opt_wasm_div_p(Fn),
    Sr = xa_air_opt_l_sr_with_rpo_opt_tgt(Blocks0, Valtbl0, Blkidx0, nil, WasmP),
    Hc = al_nth(3, Sr),
    Tr = xa_air_opt_l_jump_thread_core_opt(al_nth(0, Sr), Hc),
    Sc = xa_air_opt_l_simp_cfg_core(
        al_car(Tr),
        Blocks0,
        Blkidx0,
        Valtbl0,
        case (al_truthy(al_cdr(Tr)) orelse al_truthy(Hc)) of
            true -> nil;
            false -> al_nth(2, Sr)
        end,
        Hc,
        Hc
    ),
    Gv = xa_air_opt_gvn_jt(al_nth(0, Sc), al_nth(1, Sc), al_nth(3, Sc), nil, Valtbl0, nil, Hc),
    Tr1 = case al_truthy(al_nth(2, Gv)) of
        true -> xa_air_opt_l_jump_thread_core_opt(al_car(Gv), Hc);
        false -> [al_car(Gv)]
    end,
    Fd = xa_air_opt_l_fuse_diamonds_core(al_car(Tr1), al_nth(1, Sc), nil, Hc),
    Pr = xa_air_opt_prune_unreachable_with_rpo(
        al_car(Fd),
        al_nth(1, Sc),
        case (al_truthy(al_cdr(Tr1)) orelse al_truthy(al_cdr(Fd))) of
            true -> nil;
            false -> al_nth(3, Gv)
        end
    ),
    Dr = xa_air_opt_dce_after_prune(Pr, Hc),
    Cr = xa_air_opt_l_coalesce_blks(al_car(Dr), 0, al_len(al_car(Dr)), nil, nil),
    xa_air_opt_rebuild_fn_bi(Fn, al_car(Cr), al_nth(1, Pr)).

%% True when instructions `insts` below index `i` define `cn` by an `l.ult`.
% -spec xa_air_opt_bw_ult_def_p(list(), integer(), any()) -> any().
xa_air_opt_bw_ult_def_p(Insts, I, Cn) ->
    Ds = case (I < 0) of
        true -> nil;
        false -> xa_air_inst_dsts(al_at(Insts, I))
    end,
    case (I < 0) of
        true -> nil;
        false -> case ((is_list(Ds) andalso Ds =/= []) andalso (al_car(al_car(Ds)) =:= Cn)) of
            true -> (xa_air_opt_licm_opstr(xa_air_inst_op(al_at(Insts, I))) =:= "l.ult");
            false -> xa_air_opt_bw_ult_def_p(Insts, al_wrap((I - 1)), Cn)
        end
    end.

%% True when at least `k` blocks of `blocks` from `b` on end in a `br` on an `l.ult` of their own, the shape of every
%% bounds check: a cheap filter before the pass computes any CFG facts.
% -spec xa_air_opt_bw_has_checks_p(list(), integer(), integer()) -> any().
xa_air_opt_bw_has_checks_p(Blocks, B, K) ->
    case (K =< 0) of
        true -> true;
        false -> case (B >= al_len(Blocks)) of
            true -> nil;
            false -> Blk = al_at(Blocks, B),
            Tm = xa_air_blk_term(Blk),
            As = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_air_term_args(Tm)
            end,
            Hit = case (not (Tm =:= nil orelse Tm =:= [])) of
                true ->
                    case (xa_air_opt_licm_opstr(xa_air_term_op(Tm)) =:= "br") of
                        true ->
                            case (is_list(As) andalso As =/= []) of
                                true ->
                                    case al_truthy(xa_air_opt_licm_var_p(al_car(As))) of
                                        true ->
                                            xa_air_opt_bw_ult_def_p(
                                                xa_air_blk_insts(Blk),
                                                al_wrap((al_len(xa_air_blk_insts(Blk)) - 1)),
                                                al_nth(1, al_car(As))
                                            );
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xa_air_opt_bw_has_checks_p(
                Blocks,
                al_wrap((B + 1)),
                case al_truthy(Hit) of
                    true -> al_wrap((K - 1));
                    false -> K
                end
            )
        end
    end.

%% Straight-line bounds-check window coalescing of one `loop-opt` AIR-L function (see the section notes). A function
%% with exception handlers, under 3 or over 3000 blocks, or fewer than two bounds-check shaped branches is returned
%% unchanged, a versioned one after xa-air-opt-bw-tidy.
xa_air_opt_bw_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    case ((Nb < 3) orelse
        (Nb > 3000) orelse
        (not al_truthy(xa_air_opt_loop_enabled_p(Fn))) orelse
        (not al_truthy(xa_air_opt_bw_has_checks_p(Blocks, 0, 2))) orelse
        al_truthy(xa_air_opt_has_handler_p(Blocks, 0, Nb))) of
        true -> Fn;
        false ->
            R = xa_air_opt_bw_rounds(Fn, 0, al_wrap((al_wrap((Nb * 4)) + 256)), #{}, nil, nil),
            case (R =:= Fn) of
                true -> Fn;
                false -> xa_air_opt_bw_tidy(R)
            end
    end.

%% True when `op` is a pure privileged address-computation op safe to duplicate across unroll steps (never `l.alloca` or I/O).
% local
xa_air_opt_su_priv_addr_op_p(Op) ->
    ((Op =:= "l.ptr.add") orelse
        (Op =:= "l.ptr.to.i64") orelse
        (Op =:= "l.i64.to.ptr") orelse
        (Op =:= "l.sym.addr") orelse
        (Op =:= "l.val.from.i64")).

%% True when `ins` is a pure scalar/address op or plain non-volatile/non-atomic `l.load` safe to clone across steps.
% local
xa_air_opt_su_inst_ok_p(Ins) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Attrs = xa_air_inst_attrs(Ins),
    Facts = xa_air_inst_facts(Ins),
    Ds = xa_air_inst_dsts(Ins),
    Info = xa_air_op_info(Op),
    case (is_list(Ds) andalso Ds =/= []) of
        true ->
            case al_null(al_cdr(Ds)) of
                true ->
                    case (Facts =:= nil orelse Facts =:= []) of
                        true ->
                            case (Attrs =:= nil orelse Attrs =:= []) of
                                true ->
                                    case (not (Info =:= nil orelse Info =:= [])) of
                                        true ->
                                            case (al_nth(0, Info) =:= "l") of
                                                true ->
                                                    case ((al_nth(4, Info) band 510) =:= 0) of
                                                        true ->
                                                            case ((al_nth(5, Info) band 1007) =:= 0) of
                                                                true ->
                                                                    case (((al_nth(5, Info) band 1024) =:= 0) orelse al_truthy(xa_air_opt_su_priv_addr_op_p(Op))) of
                                                                        true ->
                                                                            (not (Op =:= "l.tc.load"));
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
    end.

%% Constant non-negative byte offset (`0..1048576`) of `(l.add g c)` or `(l.load ty ptr c)` for disp8 unroll sizing.
% local
xa_air_opt_su_inst_off(Ins, G) ->
    Op = al_str(xa_air_inst_op(Ins)),
    As = xa_air_inst_args(Ins),
    case ((Op =:= "l.add") andalso (is_list(As) andalso As =/= []) andalso al_pairp(al_cdr(As))) of
        true -> A = al_car(As),
        B = al_nth(1, As),
        case ((xa_air_v_op_tag(A) =:= var) andalso
            (xa_air_v_op_arg1(A) =:= G) andalso
            (xa_air_v_op_tag(B) =:= 'imm-i') andalso
            is_number(xa_air_v_op_arg1(B)) andalso
            (not is_float(xa_air_v_op_arg1(B))) andalso
            (xa_air_v_op_arg1(B) >= 0)) of
            true -> case (xa_air_v_op_arg1(B) > 1048576) of
                true -> 1048576;
                false -> xa_air_v_op_arg1(B)
            end;
            false -> case ((xa_air_v_op_tag(B) =:= var) andalso
                (xa_air_v_op_arg1(B) =:= G) andalso
                (xa_air_v_op_tag(A) =:= 'imm-i') andalso
                is_number(xa_air_v_op_arg1(A)) andalso
                (not is_float(xa_air_v_op_arg1(A))) andalso
                (xa_air_v_op_arg1(A) >= 0)) of
                true -> case (xa_air_v_op_arg1(A) > 1048576) of
                    true -> 1048576;
                    false -> xa_air_v_op_arg1(A)
                end;
                false -> 0
            end
        end;
        false -> case ((Op =:= "l.load") andalso
            (is_list(As) andalso As =/= []) andalso
            al_pairp(al_cdr(As)) andalso
            al_pairp(al_cdr(al_cdr(As))) andalso
            (xa_air_v_op_tag(al_nth(2, As)) =:= 'imm-i') andalso
            is_number(xa_air_v_op_arg1(al_nth(2, As))) andalso
            (not is_float(xa_air_v_op_arg1(al_nth(2, As)))) andalso
            (xa_air_v_op_arg1(al_nth(2, As)) >= 0)) of
            true -> K = xa_air_v_op_arg1(al_nth(2, As)),
            case (K > 1048576) of
                true -> 1048576;
                false -> K
            end;
            false -> 0
        end
    end.

%% Checks all instructions of body `B` for scan-unroll eligibility and records max constant byte offset (`>= 0`).
% local
% -spec xa_air_opt_su_body_scan(list(), integer(), integer(), any(), integer()) -> any().
xa_air_opt_su_body_scan(Insts, I, N, G, MaxOff) ->
    case (I >= N) of
        true -> MaxOff;
        false ->
            Ins = al_at(Insts, I),
            case (not al_truthy(xa_air_opt_su_inst_ok_p(Ins))) of
                true -> -1;
                false ->
                    Off = xa_air_opt_su_inst_off(Ins, G),
                    xa_air_opt_su_body_scan(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        G,
                        case (Off > MaxOff) of
                            true -> Off;
                            false -> MaxOff
                        end
                    )
            end
    end.

%% Checks a single simple operand (non-blk-ref) against `def-set` and `g`.
% local
xa_air_opt_su_simple_ok_p(Op, DefSet, G, AllowG) ->
    case ((is_list(Op) andalso Op =/= []) andalso (al_car(Op) =:= var)) of
        true ->
            Vn = al_nth(1, Op),
            case (not maps:is_key(Vn, DefSet)) of
                true ->
                    case AllowG of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> (not (Vn =:= G)) end;
                false -> nil
            end;
        false -> true
    end.

%% Tail-recursively checks a flat list of simple operands against `def-set` and `g`.
% local
xa_air_opt_su_simple_list_ok_p(Xs, DefSet, G, AllowG) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> true;
        false -> case (not al_truthy(xa_air_opt_su_simple_ok_p(al_car(Xs), DefSet, G, AllowG))) of
            true -> nil;
            false -> xa_air_opt_su_simple_list_ok_p(al_cdr(Xs), DefSet, G, AllowG)
        end
    end.

%% Tail-recursively checks an instruction or terminator operand list (including `blk-ref` and `sw-arm` arg lists).
% local
xa_air_opt_su_ops_ok_p(Ops, DefSet, G, AllowG) ->
    case (not (is_list(Ops) andalso Ops =/= [])) of
        true -> true;
        false ->
            O = al_car(Ops),
            Ok = case (not (is_list(O) andalso O =/= [])) of
                true -> true;
                false -> case (al_car(O) =:= 'blk-ref') of
                    true -> xa_air_opt_su_simple_list_ok_p(al_nth(2, O), DefSet, G, AllowG);
                    false -> case (al_car(O) =:= 'sw-arm') of
                        true -> Br = al_nth(2, O),
                        case ((is_list(Br) andalso Br =/= []) andalso (al_car(Br) =:= 'blk-ref')) of
                            true -> xa_air_opt_su_simple_list_ok_p(al_nth(2, Br), DefSet, G, AllowG);
                            false -> true
                        end;
                        false -> xa_air_opt_su_simple_ok_p(O, DefSet, G, AllowG)
                    end
                end
            end,
            case al_truthy(Ok) of
                true -> xa_air_opt_su_ops_ok_p(al_cdr(Ops), DefSet, G, AllowG);
                false -> nil
            end
    end.

%% Checks all instructions of one block for disallowed external uses of loop-local SSA names or `g`.
% local
% -spec xa_air_opt_su_blk_uses_ok_p(list(), integer(), integer(), any(), any(), any()) -> any().
xa_air_opt_su_blk_uses_ok_p(Insts, I, N, DefSet, G, AllowG) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(xa_air_opt_su_ops_ok_p(xa_air_inst_args(al_at(Insts, I)), DefSet, G, AllowG)) of
            true -> xa_air_opt_su_blk_uses_ok_p(Insts, al_wrap((I + 1)), N, DefSet, G, AllowG);
            false -> nil
        end
    end.

%% Verifies no block outside `{h, b, l}` uses any value in `def-set`, and every external use of `g` lies in `dom(e)`.
% local
% -spec xa_air_opt_su_ext_ok_p(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_su_ext_ok_p(Blocks, I, Nb, H, B, L, E, Idom, DefSet, G) ->
    case (I >= Nb) of
        true -> true;
        false -> case ((I =:= H) orelse (I =:= B) orelse (I =:= L)) of
            true -> xa_air_opt_su_ext_ok_p(Blocks, al_wrap((I + 1)), Nb, H, B, L, E, Idom, DefSet, G);
            false -> Blk = al_at(Blocks, I),
            Insts = xa_air_blk_insts(Blk),
            Tm = xa_air_blk_term(Blk),
            AllowG = xa_air_v_dom_p(E, I, Idom),
            case (al_truthy(xa_air_opt_su_blk_uses_ok_p(Insts, 0, al_len(Insts), DefSet, G, AllowG)) andalso
                ((Tm =:= nil orelse Tm =:= []) orelse
                    al_truthy(xa_air_opt_su_ops_ok_p(xa_air_term_args(Tm), DefSet, G, AllowG)))) of
                true -> xa_air_opt_su_ext_ok_p(Blocks, al_wrap((I + 1)), Nb, H, B, L, E, Idom, DefSet, G);
                false -> nil
            end
        end
    end.

%% Collects all single-dst SSA names defined in `insts[i..n)` into set `m`.
% -spec xa_air_opt_su_add_defs(list(), integer(), integer(), any()) -> any().
xa_air_opt_su_add_defs(Insts, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Ds = xa_air_inst_dsts(al_at(Insts, I)),
            xa_air_opt_su_add_defs(
                Insts,
                al_wrap((I + 1)),
                N,
                case (is_list(Ds) andalso Ds =/= []) of
                    true -> al_put(M, xa_air_v_dst_name(al_car(Ds)), true);
                    false -> M
                end
            )
    end.

%% Checks every predecessor of `h` other than `l` is not dominated by `h` (so `l` is the sole backedge).
% local
xa_air_opt_su_sole_be_p(Ps, H, L, Idom) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case (al_car(Ps) =:= L) of
            true -> xa_air_opt_su_sole_be_p(al_cdr(Ps), H, L, Idom);
            false -> case al_truthy(xa_air_v_dom_p(H, al_car(Ps), Idom)) of
                true -> nil;
                false -> xa_air_opt_su_sole_be_p(al_cdr(Ps), H, L, Idom)
            end
        end
    end.

%% Recognizes a 3-block counted early-exit scan loop `(H, B, L)` at header `h`, returning a plan vector or nil.
% local
% -spec xa_air_opt_su_match(integer(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_su_match(H, Blocks, Blkidx, PredCnt, PredsM, Idom) ->
    Hblk = al_at(Blocks, H),
    Hattrs = xa_air_blk_attrs(Hblk),
    Hparams = xa_air_blk_params(Hblk),
    Hinsts = xa_air_blk_insts(Hblk),
    Htm = xa_air_blk_term(Hblk),
    case (not ((H > 0) andalso
        al_truthy(xa_air_opt_tags_has_p(Hattrs, "loop-header")) andalso
        (not al_truthy(xa_air_opt_tags_has_p(Hattrs, "cold"))) andalso
        (not al_truthy(xa_air_opt_tags_has_p(Hattrs, "handler"))) andalso
        (is_list(Hparams) andalso Hparams =/= []) andalso
        al_null(al_cdr(Hparams)) andalso
        (al_str(xa_air_v_param_type(al_car(Hparams))) =:= "i64") andalso
        al_null(xa_air_v_param_facts(al_car(Hparams))) andalso
        (al_len(Hinsts) =:= 1) andalso
        (not (Htm =:= nil orelse Htm =:= [])) andalso
        (al_str(xa_air_term_op(Htm)) =:= "br"))) of
        true -> nil;
        false ->
            G = xa_air_v_param_name(al_car(Hparams)),
            Hi0 = al_at(Hinsts, 0),
            Hop = al_str(xa_air_inst_op(Hi0)),
            Has = xa_air_inst_args(Hi0),
            Hds = xa_air_inst_dsts(Hi0),
            Htargs = xa_air_term_args(Htm),
            InvH = ((Hop =:= "l.gt") orelse (Hop =:= "l.ge")),
            OkH = case ((Hop =:= "l.le") orelse (Hop =:= "l.lt") orelse al_truthy(InvH)) of
                true ->
                    case al_null(xa_air_inst_attrs(Hi0)) of
                        true ->
                            case al_null(xa_air_inst_facts(Hi0)) of
                                true ->
                                    case (is_list(Hds) andalso Hds =/= []) of
                                        true ->
                                            case al_null(al_cdr(Hds)) of
                                                true ->
                                                    case (is_list(Has) andalso Has =/= []) of
                                                        true ->
                                                            case al_pairp(al_cdr(Has)) of
                                                                true ->
                                                                    case (xa_air_v_op_tag(al_car(Has)) =:= var) of
                                                                        true ->
                                                                            case (xa_air_v_op_arg1(al_car(Has)) =:= G) of
                                                                                true ->
                                                                                    case (xa_air_v_op_tag(al_nth(1, Has)) =:= 'imm-i') of
                                                                                        true ->
                                                                                            case al_truthy(begin
                                                                                                Lim = xa_air_v_op_arg1(al_nth(1, Has)),
                                                                                                (is_number(Lim) andalso
                                                                                                    (not is_float(Lim)) andalso
                                                                                                    (Lim >= -4611686018427387904) andalso
                                                                                                    (Lim =< 4611686018427387903))
                                                                                            end) of
                                                                                                true ->
                                                                                                    ((xa_air_v_op_tag(al_car(Htargs)) =:= var) andalso
                                                                                                        (xa_air_v_op_arg1(al_car(Htargs)) =:= xa_air_v_dst_name(al_car(Hds))));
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
                    end;
                false -> nil
            end,
            Bref = case al_truthy(OkH) of
                true ->
                    case al_truthy(InvH) of
                        true -> al_nth(2, Htargs);
                        false -> al_nth(1, Htargs)
                    end;
                false -> nil
            end,
            Bid = case (al_truthy(Bref) andalso
                (xa_air_v_op_tag(Bref) =:= 'blk-ref') andalso
                al_null(xa_air_v_op_arg2(Bref))) of
                true -> maps:get(xa_air_v_op_arg1(Bref), Blkidx, nil);
                false -> nil
            end,
            case ((Bid =:= nil orelse Bid =:= []) orelse
                (Bid =:= H) orelse
                (not (maps:get(Bid, PredCnt, nil) =:= 1))) of
                true -> nil;
                false ->
                    xa_air_opt_su_match_body(
                        H,
                        Bid,
                        G,
                        Hop,
                        xa_air_v_op_arg1(al_nth(1, Has)),
                        InvH,
                        Blocks,
                        Blkidx,
                        PredCnt,
                        PredsM,
                        Idom
                    )
            end
    end.

%% Completes scan-loop pattern matching on body `b`, latch `l`, and early-exit `e`.
% local
% -spec xa_air_opt_su_match_body(integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_su_match_body(H, B, G, Hop, Lim, InvH, Blocks, Blkidx, PredCnt, PredsM, Idom) ->
    Bblk = al_at(Blocks, B),
    Binsts = xa_air_blk_insts(Bblk),
    Bn = al_len(Binsts),
    Btm = xa_air_blk_term(Bblk),
    Battrs = xa_air_blk_attrs(Bblk),
    MaxOff = case (al_null(xa_air_blk_params(Bblk)) andalso
        (Bn >= 1) andalso
        (Bn =< 16) andalso
        (not al_truthy(xa_air_opt_tags_has_p(Battrs, "cold"))) andalso
        (not al_truthy(xa_air_opt_tags_has_p(Battrs, "handler"))) andalso
        (not al_truthy(xa_air_opt_tags_has_p(Battrs, "loop-header"))) andalso
        (not (Btm =:= nil orelse Btm =:= [])) andalso
        (al_str(xa_air_term_op(Btm)) =:= "br")) of
        true -> xa_air_opt_su_body_scan(Binsts, 0, Bn, G, 0);
        false -> -1
    end,
    case (MaxOff < 0) of
        true -> nil;
        false ->
            Btargs = xa_air_term_args(Btm),
            T1 = al_nth(1, Btargs),
            F1 = al_nth(2, Btargs),
            Tid1 = case ((xa_air_v_op_tag(T1) =:= 'blk-ref') andalso al_null(xa_air_v_op_arg2(T1))) of
                true -> maps:get(xa_air_v_op_arg1(T1), Blkidx, nil);
                false -> nil
            end,
            Fid1 = case ((xa_air_v_op_tag(F1) =:= 'blk-ref') andalso al_null(xa_air_v_op_arg2(F1))) of
                true -> maps:get(xa_air_v_op_arg1(F1), Blkidx, nil);
                false -> nil
            end,
            Hname = xa_air_blk_name(al_at(Blocks, H)),
            LT = case (not (Tid1 =:= nil orelse Tid1 =:= [])) of
                true ->
                    case (not (Tid1 =:= H)) of
                        true ->
                            case (not (Tid1 =:= B)) of
                                true ->
                                    case (maps:get(Tid1, PredCnt, nil) =:= 1) of
                                        true ->
                                            xa_air_opt_su_latch_step(al_at(Blocks, Tid1), Hname, G);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            LF = case (not al_truthy(LT)) of
                true ->
                    case (not (Fid1 =:= nil orelse Fid1 =:= [])) of
                        true ->
                            case (not (Fid1 =:= H)) of
                                true ->
                                    case (not (Fid1 =:= B)) of
                                        true ->
                                            case (maps:get(Fid1, PredCnt, nil) =:= 1) of
                                                true ->
                                                    xa_air_opt_su_latch_step(al_at(Blocks, Fid1), Hname, G);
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
            Step = case al_truthy(LT) of
                true -> LT;
                false -> LF
            end,
            LOnT = (not (LT =:= nil orelse LT =:= [])),
            L = case al_truthy(LOnT) of
                true -> Tid1;
                false -> Fid1
            end,
            Eeref = case al_truthy(LOnT) of
                true -> F1;
                false -> T1
            end,
            E = case (al_truthy(Step) andalso (xa_air_v_op_tag(Eeref) =:= 'blk-ref')) of
                true -> maps:get(xa_air_v_op_arg1(Eeref), Blkidx, nil);
                false -> nil
            end,
            case ((Step =:= nil orelse Step =:= []) orelse
                (E =:= nil orelse E =:= []) orelse
                (E =:= H) orelse
                (E =:= B) orelse
                (E =:= L) orelse
                (not (maps:get(E, PredCnt, nil) =:= 1)) orelse
                (not al_truthy(xa_air_opt_su_sole_be_p(maps:get(H, PredsM, nil), H, L, Idom)))) of
                true -> nil;
                false ->
                    Uf = case ((Bn =< 12) andalso (((3 * Step) + MaxOff) =< 127)) of
                        true -> 4;
                        false -> case ((Step + MaxOff) =< 127) of
                            true -> 2;
                            false -> 0
                        end
                    end,
                    Defs0 = xa_air_opt_su_add_defs(xa_air_blk_insts(al_at(Blocks, H)), 0, 1, #{}),
                    Bdefs = xa_air_opt_su_add_defs(Binsts, 0, Bn, #{}),
                    Defs1 = xa_air_opt_su_add_defs(Binsts, 0, Bn, Defs0),
                    Defs2 = xa_air_opt_su_add_defs(xa_air_blk_insts(al_at(Blocks, L)), 0, 1, Defs1),
                    Bc = al_car(Btargs),
                    BcInB = ((xa_air_v_op_tag(Bc) =:= var) andalso maps:is_key(xa_air_v_op_arg1(Bc), Bdefs)),
                    case ((Uf =:= 0) orelse
                        (not al_truthy(BcInB)) orelse
                        (not al_truthy(xa_air_opt_su_blk_uses_ok_p(Binsts, 0, Bn, Defs0, "", true))) orelse
                        (not al_truthy(xa_air_opt_su_ops_ok_p(Btargs, Defs0, "", true))) orelse
                        (not al_truthy(xa_air_opt_su_ops_ok_p(xa_air_v_op_arg2(Eeref), Defs1, "", true))) orelse
                        (not al_truthy(xa_air_opt_su_ext_ok_p(Blocks, 0, al_len(Blocks), H, B, L, E, Idom, Defs2, G)))) of
                        true -> nil;
                        false -> al_vec([H, B, L, E, G, Hop, Lim, InvH, Step, LOnT, Eeref, Uf])
                    end
            end
    end.

%% Returns positive step `S <= 64` if block `lblk` is a clean single-instruction latch `g2 = g + S; jump (hname g2)`.
% local
xa_air_opt_su_latch_step(Lblk, Hname, G) ->
    Li = xa_air_blk_insts(Lblk),
    Ltm = xa_air_blk_term(Lblk),
    Lattrs = xa_air_blk_attrs(Lblk),
    case (not (al_null(xa_air_blk_params(Lblk)) andalso
        (al_len(Li) =:= 1) andalso
        (not al_truthy(xa_air_opt_tags_has_p(Lattrs, "cold"))) andalso
        (not al_truthy(xa_air_opt_tags_has_p(Lattrs, "handler"))) andalso
        (not al_truthy(xa_air_opt_tags_has_p(Lattrs, "loop-header"))) andalso
        (not (Ltm =:= nil orelse Ltm =:= [])) andalso
        (al_str(xa_air_term_op(Ltm)) =:= "jump"))) of
        true -> nil;
        false ->
            Ins = al_at(Li, 0),
            Ds = xa_air_inst_dsts(Ins),
            As = xa_air_inst_args(Ins),
            Op = al_str(xa_air_inst_op(Ins)),
            Tref = al_car(xa_air_term_args(Ltm)),
            Ta = case (xa_air_v_op_tag(Tref) =:= 'blk-ref') of
                true -> xa_air_v_op_arg2(Tref);
                false -> nil
            end,
            case ((Op =:= "l.add") andalso
                al_null(xa_air_inst_attrs(Ins)) andalso
                al_null(xa_air_inst_facts(Ins)) andalso
                (is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                (is_list(As) andalso As =/= []) andalso
                al_pairp(al_cdr(As)) andalso
                (xa_air_v_op_tag(Tref) =:= 'blk-ref') andalso
                (xa_air_v_op_arg1(Tref) =:= Hname) andalso
                (is_list(Ta) andalso Ta =/= []) andalso
                al_null(al_cdr(Ta)) andalso
                (xa_air_v_op_tag(al_car(Ta)) =:= var) andalso
                (xa_air_v_op_arg1(al_car(Ta)) =:= xa_air_v_dst_name(al_car(Ds)))) of
                true ->
                    A = al_car(As),
                    B = al_nth(1, As),
                    case ((xa_air_v_op_tag(A) =:= var) andalso
                        (xa_air_v_op_arg1(A) =:= G) andalso
                        (xa_air_v_op_tag(B) =:= 'imm-i') andalso
                        is_number(xa_air_v_op_arg1(B)) andalso
                        (not is_float(xa_air_v_op_arg1(B))) andalso
                        (xa_air_v_op_arg1(B) > 0) andalso
                        (xa_air_v_op_arg1(B) =< 64)) of
                        true -> xa_air_v_op_arg1(B);
                        false -> case ((xa_air_v_op_tag(B) =:= var) andalso
                            (xa_air_v_op_arg1(B) =:= G) andalso
                            (xa_air_v_op_tag(A) =:= 'imm-i') andalso
                            is_number(xa_air_v_op_arg1(A)) andalso
                            (not is_float(xa_air_v_op_arg1(A))) andalso
                            (xa_air_v_op_arg1(A) > 0) andalso
                            (xa_air_v_op_arg1(A) =< 64)) of
                            true -> xa_air_v_op_arg1(A);
                            false -> nil
                        end
                    end;
                false -> nil
            end
    end.

%% Picks a fresh `su#<k>#` prefix unused by any block name in `blkidx` or SSA name in `valtbl`.
% local
% -spec xa_air_opt_su_fresh_pfx(integer(), any()) -> any().
xa_air_opt_su_fresh_pfx(K, Names) ->
    Pfx = ("su#" ++ al_str(K) ++ "#"),
    case al_truthy(xa_air_opt_su_pfx_free_p(Names, Pfx)) of
        true -> Pfx;
        false -> xa_air_opt_su_fresh_pfx(al_wrap((K + 1)), Names)
    end.

%% True when no string in `names` begins with `pfx`.
% local
xa_air_opt_su_pfx_free_p(Names, Pfx) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> true;
        false -> case ((al_len(al_car(Names)) >= al_len(Pfx)) andalso (al_sub(al_car(Names), 0, al_len(Pfx)) =:= Pfx)) of
            true -> nil;
            false -> xa_air_opt_su_pfx_free_p(al_cdr(Names), Pfx)
        end
    end.

%% Clones body instructions `insts[i..n)` for unroll step `j` with `delta = j * step`, folding `g + c` directly.
%% Cloned defs use `spfx ++ "v#" ++ dn` and pass temporaries use `spfx ++ "t#*"`, so names never collide.
% local
% -spec xa_air_opt_su_clone_insts(list(), integer(), integer(), any(), any(), integer(), any(), any(), any(), any()) -> any().
xa_air_opt_su_clone_insts(Insts, I, N, G, GU, Delta, Spfx, Sm, Acc, OffV) ->
    case (I >= N) of
        true -> al_cons(xa_air_list_to_vec(lists:reverse(Acc)), Sm);
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Ds = xa_air_inst_dsts(Ins),
            Dn = xa_air_v_dst_name(al_car(Ds)),
            Ndn = (Spfx ++ "v#" ++ Dn),
            Nds = [[Ndn, xa_air_v_param_type(al_car(Ds)), nil]],
            As = xa_air_inst_args(Ins),
            Sm1 = al_put(Sm, Dn, [var, Ndn]),
            case ((Delta > 0) andalso
                (Op =:= "l.add") andalso
                (al_str(xa_air_v_param_type(al_car(Ds))) =:= "i64") andalso
                (is_list(As) andalso As =/= []) andalso
                al_pairp(al_cdr(As)) andalso
                (((xa_air_v_op_tag(al_car(As)) =:= var) andalso
                        (xa_air_v_op_arg1(al_car(As)) =:= G) andalso
                        (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') andalso
                        is_number(xa_air_v_op_arg1(al_nth(1, As))) andalso
                        (not is_float(xa_air_v_op_arg1(al_nth(1, As)))) andalso
                        (xa_air_v_op_arg1(al_nth(1, As)) >= -1048576) andalso
                        (xa_air_v_op_arg1(al_nth(1, As)) =< 1048576)) orelse
                    ((xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(1, As)) =:= G) andalso
                        (xa_air_v_op_tag(al_car(As)) =:= 'imm-i') andalso
                        is_number(xa_air_v_op_arg1(al_car(As))) andalso
                        (not is_float(xa_air_v_op_arg1(al_car(As)))) andalso
                        (xa_air_v_op_arg1(al_car(As)) >= -1048576) andalso
                        (xa_air_v_op_arg1(al_car(As)) =< 1048576)))) of
                true -> C = case (xa_air_v_op_tag(al_car(As)) =:= 'imm-i') of
                    true -> xa_air_v_op_arg1(al_car(As));
                    false -> xa_air_v_op_arg1(al_nth(1, As))
                end,
                Nins = xa_air_mk_inst(Nds, "l.add", [[var, GU], ['imm-i', (C + Delta)]], nil, xa_air_inst_src(Ins), nil),
                xa_air_opt_su_clone_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    G,
                    GU,
                    Delta,
                    Spfx,
                    Sm1,
                    al_cons(Nins, Acc),
                    OffV
                );
                false -> UsesG = ((Delta > 0) andalso (not al_truthy(xa_air_opt_su_ops_ok_p(As, #{}, G, nil)))),
                NeedOff = case al_truthy(UsesG) of true -> (OffV =:= nil orelse OffV =:= []); false -> nil end,
                Ov = case al_truthy(NeedOff) of
                    true -> (Spfx ++ "t#g");
                    false -> OffV
                end,
                Acc0 = case al_truthy(NeedOff) of
                    true ->
                        al_cons(xa_air_mk_inst(
    [[Ov, "i64", nil]],
    "l.add",
    [[var, GU], ['imm-i', Delta]],
    nil,
    xa_air_inst_src(Ins),
    nil
), Acc);
                    false -> Acc
                end,
                SmCur = al_put(Sm, G, [
    var,
    case (Delta > 0) of
        true -> Ov;
        false -> GU
    end
]),
                Nas = xa_air_opt_subst_ops(As, SmCur, nil),
                Nins_1 = xa_air_mk_inst(Nds, Op, Nas, nil, xa_air_inst_src(Ins), nil),
                xa_air_opt_su_clone_insts(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    G,
                    GU,
                    Delta,
                    Spfx,
                    Sm1,
                    al_cons(Nins_1, Acc0),
                    Ov
                )
            end
    end.

%% Builds unrolled step blocks `step_0..step_{U-1}` and early-exit stubs `exit_0..exit_{U-1}` in order.
% local
% -spec xa_air_opt_su_build_steps(integer(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_su_build_steps(J, Uf, Plan, Pfx, GU, Bblk, Ename, Acc) ->
    case (J >= Uf) of
        true -> lists:reverse(Acc);
        false ->
            G = al_at(Plan, 4),
            Step = al_at(Plan, 8),
            LOnT = al_at(Plan, 9),
            Eeref = al_at(Plan, 10),
            Delta = al_wrap((J * Step)),
            Spfx = (Pfx ++ al_str(J) ++ "#"),
            Bname = (Spfx ++ "b"),
            Exname = (Spfx ++ "ex"),
            NextName = case (al_wrap((J + 1)) < Uf) of
                true -> (Pfx ++ al_str(al_wrap((J + 1))) ++ "#b");
                false -> (Pfx ++ "lat")
            end,
            Binsts = xa_air_blk_insts(Bblk),
            Cr = xa_air_opt_su_clone_insts(Binsts, 0, al_len(Binsts), G, GU, Delta, Spfx, #{}, nil, nil),
            Bcond = al_car(xa_air_term_args(xa_air_blk_term(Bblk))),
            Nbcond = xa_air_opt_subst_op(Bcond, al_cdr(Cr)),
            Nref = ['blk-ref', NextName, nil],
            Exref = ['blk-ref', Exname, nil],
            Bterm = xa_air_mk_term(
                "br",
                case al_truthy(LOnT) of
                    true -> [Nbcond, Nref, Exref];
                    false -> [Nbcond, Exref, Nref]
                end,
                xa_air_term_src(xa_air_blk_term(Bblk)),
                nil
            ),
            Sblk = xa_air_mk_blk(0, Bname, nil, al_car(Cr), Bterm, nil),
            GeNm = case (Delta =:= 0) of
                true -> GU;
                false -> (Spfx ++ "t#ge")
            end,
            ExInsts = case (Delta =:= 0) of
                true -> al_vec([]);
                false -> al_vec([xa_air_mk_inst([[GeNm, "i64", nil]], "l.add", [[var, GU], ['imm-i', Delta]], nil, nil, nil)])
            end,
            EeArgs0 = xa_air_opt_subst_ops(xa_air_v_op_arg2(Eeref), al_put(#{}, G, [var, GeNm]), nil),
            ExTerm = xa_air_mk_term("jump", [['blk-ref', Ename, xa_append_fast(EeArgs0, [[var, GeNm]])]], nil, nil),
            Exblk = xa_air_mk_blk(0, Exname, nil, ExInsts, ExTerm, nil),
            xa_air_opt_su_build_steps(
                al_wrap((J + 1)),
                Uf,
                Plan,
                Pfx,
                GU,
                Bblk,
                Ename,
                [Exblk | al_cons(Sblk, Acc)]
            )
    end.

%% Retargets `blk-ref`s naming `old-name` to `new-name` inside terminator operand list `ops`.
% local
xa_air_opt_su_retarget_ops(Ops, OldName, NewName, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false ->
            O = al_car(Ops),
            xa_air_opt_su_retarget_ops(
                al_cdr(Ops),
                OldName,
                NewName,
                al_cons(case ((xa_air_v_op_tag(O) =:= 'blk-ref') andalso (xa_air_v_op_arg1(O) =:= OldName)) of
                    true -> ['blk-ref', NewName, xa_air_v_op_arg2(O)];
                    false -> case ((xa_air_v_op_tag(O) =:= 'sw-arm') andalso
                        (xa_air_v_op_tag(al_nth(2, O)) =:= 'blk-ref') andalso
                        (xa_air_v_op_arg1(al_nth(2, O)) =:= OldName)) of
                        true -> ['sw-arm', al_nth(1, O), ['blk-ref', NewName, xa_air_v_op_arg2(al_nth(2, O))]];
                        false -> O
                    end
                end, Acc)
            )
    end.

%% Rewrites original blocks: entries to `h` -> `hu`, `b`'s early exit passes `g`, `e` gains param `g-ee`, `dom(e)` uses `g-ee`.
% local
% -spec xa_air_opt_su_rw_blks(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_su_rw_blks(Blocks, I, Nb, Plan, Idom, Hname, Huname, Ename, GEe, Acc) ->
    case (I >= Nb) of
        true -> lists:reverse(Acc);
        false ->
            Blk = al_at(Blocks, I),
            H = al_at(Plan, 0),
            B = al_at(Plan, 1),
            L = al_at(Plan, 2),
            E = al_at(Plan, 3),
            G = al_at(Plan, 4),
            LOnT = al_at(Plan, 9),
            Insts = xa_air_blk_insts(Blk),
            Tm = xa_air_blk_term(Blk),
            DomE = xa_air_v_dom_p(E, I, Idom),
            SmE = case al_truthy(DomE) of
                true -> al_put(#{}, G, [var, GEe]);
                false -> nil
            end,
            Insts1 = case al_truthy(DomE) of
                true -> xa_air_opt_subst_insts_if_changed(Insts, 0, al_len(Insts), SmE);
                false -> Insts
            end,
            Params1 = case (I =:= E) of
                true -> xa_append_fast(xa_air_blk_params(Blk), [[GEe, "i64", nil]]);
                false -> xa_air_blk_params(Blk)
            end,
            Tm1 = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> case (I =:= B) of
                    true -> Ta = xa_air_term_args(Tm),
                    Eeref = case al_truthy(LOnT) of
                        true -> al_nth(2, Ta);
                        false -> al_nth(1, Ta)
                    end,
                    Neeref = ['blk-ref', Ename, xa_append_fast(xa_air_v_op_arg2(Eeref), [[var, G]])],
                    Nta = case al_truthy(LOnT) of
                        true -> [al_nth(0, Ta), al_nth(1, Ta), Neeref];
                        false -> [al_nth(0, Ta), Neeref, al_nth(2, Ta)]
                    end,
                    xa_air_mk_term("br", Nta, xa_air_term_src(Tm), xa_air_term_attrs(Tm));
                    false -> T0 = case al_truthy(DomE) of
                        true -> xa_air_opt_subst_term(Tm, SmE);
                        false -> Tm
                    end,
                    case (I =:= L) of
                        true -> T0;
                        false ->
                            xa_air_mk_term(
                                xa_air_term_op(T0),
                                xa_air_opt_su_retarget_ops(xa_air_term_args(T0), Hname, Huname, nil),
                                xa_air_term_src(T0),
                                xa_air_term_attrs(T0)
                            )
                    end
                end
            end,
            Nblk = xa_air_mk_blk(0, xa_air_blk_name(Blk), Params1, Insts1, Tm1, xa_air_blk_attrs(Blk)),
            xa_air_opt_su_rw_blks(
                Blocks,
                al_wrap((I + 1)),
                Nb,
                Plan,
                Idom,
                Hname,
                Huname,
                Ename,
                GEe,
                al_cons(Nblk, Acc)
            )
    end.

%% Applies one scan-loop unroll plan `plan` to function `fn` and returns the rebuilt function.
% local
xa_air_opt_su_apply(Fn, Plan, Idom) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    H = al_at(Plan, 0),
    B = al_at(Plan, 1),
    E = al_at(Plan, 3),
    Hop = al_at(Plan, 5),
    Lim = al_at(Plan, 6),
    InvH = al_at(Plan, 7),
    Step = al_at(Plan, 8),
    Uf = al_at(Plan, 11),
    Hblk = al_at(Blocks, H),
    Bblk = al_at(Blocks, B),
    Eblk = al_at(Blocks, E),
    Hname = xa_air_blk_name(Hblk),
    Ename = xa_air_blk_name(Eblk),
    Names = xa_append_fast(maps:keys(xa_air_fn_valtbl(Fn)), maps:keys(xa_air_fn_blkidx(Fn))),
    Pfx = xa_air_opt_su_fresh_pfx(0, Names),
    Huname = (Pfx ++ "hdr"),
    GU = (Pfx ++ "gu"),
    CU = (Pfx ++ "cu"),
    GEe = (Pfx ++ "gee"),
    Ulim = (Lim - ((Uf - 1) * Step)),
    HInsts = al_vec([xa_air_mk_inst([[CU, "b1", nil]], Hop, [[var, GU], ['imm-i', Ulim]], nil, nil, nil)]),
    S0ref = ['blk-ref', (Pfx ++ "0#b"), nil],
    Tref = ['blk-ref', Hname, [[var, GU]]],
    HTerm = xa_air_mk_term(
        "br",
        case al_truthy(InvH) of
            true -> [[var, CU], Tref, S0ref];
            false -> [[var, CU], S0ref, Tref]
        end,
        nil,
        nil
    ),
    Hublk = xa_air_mk_blk(0, Huname, [[GU, "i64", nil]], HInsts, HTerm, ["loop-header"]),
    LatG = (Pfx ++ "gn"),
    Latblk = xa_air_mk_blk(
        0,
        (Pfx ++ "lat"),
        nil,
        al_vec([
            xa_air_mk_inst(
                [[LatG, "i64", nil]],
                "l.add",
                [[var, GU], ['imm-i', al_wrap((Uf * Step))]],
                nil,
                nil,
                nil
            )
        ]),
        xa_air_mk_term("jump", [['blk-ref', Huname, [[var, LatG]]]], nil, nil),
        nil
    ),
    Steps = xa_air_opt_su_build_steps(0, Uf, Plan, Pfx, GU, Bblk, Ename, nil),
    OrigRw = xa_air_opt_su_rw_blks(Blocks, 0, Nb, Plan, Idom, Hname, Huname, Ename, GEe, nil),
    xa_air_opt_rebuild_fn(
        Fn,
        xa_air_list_to_vec(xa_append_fast(OrigRw, al_cons(Hublk, xa_append_fast(Steps, [Latblk]))))
    ).

%% Finds the first eligible counted early-exit scan loop in `blocks[i..nb)`.
% local
% -spec xa_air_opt_su_find(integer(), integer(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_su_find(I, Nb, Blocks, Blkidx, PredCnt, PredsM, Idom) ->
    case (I >= Nb) of
        true -> nil;
        false ->
            P = xa_air_opt_su_match(I, Blocks, Blkidx, PredCnt, PredsM, Idom),
            case (not (P =:= nil orelse P =:= [])) of
                true -> P;
                false -> xa_air_opt_su_find(al_wrap((I + 1)), Nb, Blocks, Blkidx, PredCnt, PredsM, Idom)
            end
    end.

%% True when no instruction in `blocks[b..nb)` is an abnormal control-flow op (`h.case` or `h.catch.enter`).
% local
% -spec xa_air_opt_su_no_abn_blks_p(list(), integer(), integer()) -> any().
xa_air_opt_su_no_abn_blks_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> true;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            case al_truthy(xa_air_opt_su_no_abn_insts_p(Insts, 0, al_len(Insts))) of
                true -> xa_air_opt_su_no_abn_blks_p(Blocks, al_wrap((B + 1)), Nb);
                false -> nil
            end
    end.

%% Scans `insts[i..n)` rejecting `h.case` and `h.catch.enter`.
% -spec xa_air_opt_su_no_abn_insts_p(list(), integer(), integer()) -> any().
xa_air_opt_su_no_abn_insts_p(Insts, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            Op = al_str(xa_air_inst_op(al_at(Insts, I))),
            case ((Op =:= "h.case") orelse (Op =:= "h.catch.enter")) of
                true -> nil;
                false -> xa_air_opt_su_no_abn_insts_p(Insts, al_wrap((I + 1)), N)
            end
    end.

%% O(nb) zero-alloc precheck: true iff some non-entry block matches the minimal `xa-air-opt-su-match` header shape
%% (1 plain `i64` param, 1 instruction, `loop-header` attr, `br` terminator). Avoids `blks-pri` on 99% of functions.
% local
% -spec xa_air_opt_su_has_cand_p(list(), integer(), integer()) -> any().
xa_air_opt_su_has_cand_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, B),
            Ps = xa_air_blk_params(Blk),
            case ((is_list(Ps) andalso Ps =/= []) andalso
                al_null(al_cdr(Ps)) andalso
                (al_len(xa_air_blk_insts(Blk)) =:= 1) andalso
                al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(Blk), "loop-header")) andalso
                al_truthy(begin
                    Ty = xa_air_v_param_type(al_car(Ps)),
                    (case is_list(Ty) of
                    true -> Ty;
                    false -> al_str(Ty)
                end =:= "i64")
                end)) of
                true -> true;
                false -> xa_air_opt_su_has_cand_p(Blocks, al_wrap((B + 1)), Nb)
            end
    end.

%% Unrolls small counted early-exit scan loops (2x or 4x with exact tail) in AIR-L function `fn`.
xa_air_opt_l_unroll_scan_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    case ((Nb < 5) orelse
        (not al_truthy(xa_air_opt_su_has_cand_p(Blocks, 1, Nb))) orelse
        al_truthy(xa_air_opt_has_handler_p(Blocks, 0, Nb)) orelse
        (not al_truthy(xa_air_opt_su_no_abn_blks_p(Blocks, 0, Nb)))) of
        true -> Fn;
        false ->
            Blkidx = xa_air_fn_blkidx(Fn),
            Pri = xa_air_opt_blks_pri(Blocks, Blkidx),
            PredsM = al_nth(0, Pri),
            Idom = al_nth(2, Pri),
            PredCnt = xa_air_opt_l_dp_pred_counts(Blocks, 0, Nb, Blkidx, #{}),
            Plan = xa_air_opt_su_find(1, Nb, Blocks, Blkidx, PredCnt, PredsM, Idom),
            case (Plan =:= nil orelse Plan =:= []) of
                true -> Fn;
                false -> xa_air_opt_su_apply(Fn, Plan, Idom)
            end
    end.

%% Signed 64-bit interval endpoints (`MIN64` and `MAX64`).
xa_air_opt_kd_min64() ->
    -9223372036854775808.

xa_air_opt_kd_max64() ->
    9223372036854775807.

%% Construct a normalized signed 64-bit interval `(lo . hi)`, or `nil` for unknown/top.
xa_air_opt_kd_mk(Lo, Hi) ->
    Mn = xa_air_opt_kd_min64(),
    Mx = xa_air_opt_kd_max64(),
    case (Lo > Hi) of
        true -> nil;
        false -> case ((Lo =< Mn) andalso (Hi >= Mx)) of
            true -> nil;
            false -> al_cons(case (Lo < Mn) of
    true -> Mn;
    false -> Lo
end, case (Hi > Mx) of
    true -> Mx;
    false -> Hi
end)
        end
    end.

%% Least upper bound (union) of two intervals.
% local
xa_air_opt_kd_join(A, B) ->
    case ((A =:= nil orelse A =:= []) orelse (B =:= nil orelse B =:= [])) of
        true -> nil;
        false ->
            xa_air_opt_kd_mk(
                case (al_car(A) < al_car(B)) of
                    true -> al_car(A);
                    false -> al_car(B)
                end,
                case (al_cdr(A) > al_cdr(B)) of
                    true -> al_cdr(A);
                    false -> al_cdr(B)
                end
            )
    end.

%% Greatest lower bound (intersection) of two intervals (for branch refinement).
xa_air_opt_kd_meet(A, B) ->
    case (A =:= nil orelse A =:= []) of
        true -> B;
        false -> case (B =:= nil orelse B =:= []) of
            true -> A;
            false -> Lo = case (al_car(A) > al_car(B)) of
                true -> al_car(A);
                false -> al_car(B)
            end,
            Hi = case (al_cdr(A) < al_cdr(B)) of
                true -> al_cdr(A);
                false -> al_cdr(B)
            end,
            case (Lo > Hi) of
                true -> nil;
                false -> xa_air_opt_kd_mk(Lo, Hi)
            end
        end
    end.

%% True when interval `a` is contained in interval `b` (`a <= b` in the interval lattice).
% local
xa_air_opt_kd_le_p(A, B) ->
    case (B =:= nil orelse B =:= []) of
        true -> true;
        false -> case (A =:= nil orelse A =:= []) of
            true -> nil;
            false -> ((al_car(A) >= al_car(B)) andalso (al_cdr(A) =< al_cdr(B)))
        end
    end.

%% Interval of an AIR operand under `rng-m`: integer/nil immediates are point intervals, SSA vars read `rng-m`.
% local
xa_air_opt_kd_opnd(Op, RngM) ->
    Tag = xa_air_v_op_tag(Op),
    case (Tag =:= var) of
        true -> maps:get(xa_air_v_op_arg1(Op), RngM, nil);
        false -> case (Tag =:= 'imm-i') of
            true -> C = xa_air_v_op_arg1(Op),
            case (is_number(C) andalso (not is_float(C))) of
                true ->
                    W = xa_air_opt_kb_wrap(C),
                    al_cons(W, W);
                false -> nil
            end;
            false -> case (Tag =:= 'imm-nil') of
                true -> al_cons(7, 7);
                false -> nil
            end
        end
    end.

%% Fast scan checking whether any block in `blocks[b..nb)` contains an `l.sdiv`/`l.udiv`/`l.srem`/`l.urem`.
% local
% -spec xa_air_opt_kd_has_div_insts(list(), integer(), integer()) -> any().
xa_air_opt_kd_has_div_insts(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Op0 = xa_air_inst_op(al_at(Insts, I)),
            Op = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            case ((al_len(Op) =:= 6) andalso
                al_truthy(begin
                    C2 = al_at(Op, 2),
                    ((C2 =:= 115) orelse (C2 =:= 117))
                end) andalso
                ((Op =:= "l.sdiv") orelse (Op =:= "l.udiv") orelse (Op =:= "l.srem") orelse (Op =:= "l.urem"))) of
                true -> true;
                false -> xa_air_opt_kd_has_div_insts(Insts, al_wrap((I + 1)), N)
            end
    end.

% local
% -spec xa_air_opt_kd_has_div_blks(list(), integer(), integer()) -> any().
xa_air_opt_kd_has_div_blks(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            case al_truthy(xa_air_opt_kd_has_div_insts(Insts, 0, al_len(Insts))) of
                true -> true;
                false -> xa_air_opt_kd_has_div_blks(Blocks, al_wrap((B + 1)), Nb)
            end
    end.

%% Predecessor count map across all reachable blocks `rpo` (counting every `blk-ref`/`sw-arm` terminator target).
% local
xa_air_opt_kd_pred_args(Args, Blkidx, Pm) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Pm;
        false ->
            A = al_car(Args),
            Tag = xa_air_v_op_tag(A),
            Bref = case (Tag =:= 'blk-ref') of
                true -> A;
                false -> case (Tag =:= 'sw-arm') of
                    true -> al_nth(2, A);
                    false -> nil
                end
            end,
            S = case ((is_list(Bref) andalso Bref =/= []) andalso (al_car(Bref) =:= 'blk-ref')) of
                true -> maps:get(xa_air_v_op_arg1(Bref), Blkidx, nil);
                false -> nil
            end,
            xa_air_opt_kd_pred_args(
                al_cdr(Args),
                Blkidx,
                case (S =:= nil orelse S =:= []) of
                    true -> Pm;
                    false ->
                        al_put(Pm, S, al_wrap((case maps:is_key(S, Pm) of
                    true -> maps:get(S, Pm, nil);
                    false -> 0
                end + 1)))
                end
            )
    end.

% local
xa_air_opt_kd_preds(Rpo, Blocks, Blkidx, Pm) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> Pm;
        false ->
            Term = xa_air_blk_term(al_at(Blocks, al_car(Rpo))),
            xa_air_opt_kd_preds(
                al_cdr(Rpo),
                Blocks,
                Blkidx,
                case (Term =:= nil orelse Term =:= []) of
                    true -> Pm;
                    false -> xa_air_opt_kd_pred_args(xa_air_term_args(Term), Blkidx, Pm)
                end
            )
    end.

%% Apply an alist of single-predecessor branch refinements `((var . rng) ...)` onto `rng-m` (intersection).
% local
xa_air_opt_kd_apply_refs(Refs, RngM) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> RngM;
        false ->
            E = al_car(Refs),
            V = al_car(E),
            Old = maps:get(V, RngM, nil),
            Nr = xa_air_opt_kd_meet(Old, al_cdr(E)),
            xa_air_opt_kd_apply_refs(
                al_cdr(Refs),
                case ((Nr =:= nil orelse Nr =:= []) orelse
                    ((not (Old =:= nil orelse Old =:= [])) andalso
                        (al_car(Nr) == al_car(Old)) andalso
                        (al_cdr(Nr) == al_cdr(Old)))) of
                    true -> RngM;
                    false -> al_put(RngM, V, Nr)
                end
            )
    end.

%% True when every variable in `vs` already has an interval in `loc-rng` contained in `r`.
% local
xa_air_opt_kd_all_le_p(Vs, R, LocRng) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> true;
        false -> case (not al_truthy(xa_air_opt_kd_le_p(maps:get(al_car(Vs), LocRng, nil), R))) of
            true -> nil;
            false -> xa_air_opt_kd_all_le_p(al_cdr(Vs), R, LocRng)
        end
    end.

%% Binary arithmetic/bitwise/shift interval transfer function for `xa-air-opt-kd-xfer`.
% local
xa_air_opt_kd_binop(Opstr, O0, O1, RngM) ->
    Ra = xa_air_opt_kd_opnd(O0, RngM),
    Rb = xa_air_opt_kd_opnd(O1, RngM),
    Ca = case ((is_list(Ra) andalso Ra =/= []) andalso (al_car(Ra) == al_cdr(Ra))) of
        true -> al_car(Ra);
        false -> nil
    end,
    Cb = case ((is_list(Rb) andalso Rb =/= []) andalso (al_car(Rb) == al_cdr(Rb))) of
        true -> al_car(Rb);
        false -> nil
    end,
    Mn = xa_air_opt_kd_min64(),
    Mx = xa_air_opt_kd_max64(),
    case ((Opstr =:= "l.add") orelse (Opstr =:= "l.sub")) of
        true -> case ((Ra =:= nil orelse Ra =:= []) orelse (Rb =:= nil orelse Rb =:= [])) of
            true -> nil;
            false ->
                SubP = (Opstr =:= "l.sub"),
                Lo = case al_truthy(SubP) of
                    true -> (al_car(Ra) - al_cdr(Rb));
                    false -> (al_car(Ra) + al_car(Rb))
                end,
                Hi = case al_truthy(SubP) of
                    true -> (al_cdr(Ra) - al_car(Rb));
                    false -> (al_cdr(Ra) + al_cdr(Rb))
                end,
                case ((Lo >= Mn) andalso (Hi =< Mx)) of
                    true -> xa_air_opt_kd_mk(Lo, Hi);
                    false -> nil
                end
        end;
        false -> case (Opstr =:= "l.mul") of
            true -> case ((Ra =:= nil orelse Ra =:= []) orelse (Rb =:= nil orelse Rb =:= [])) of
                true -> nil;
                false ->
                    P1 = (al_car(Ra) * al_car(Rb)),
                    P2 = (al_car(Ra) * al_cdr(Rb)),
                    P3 = (al_cdr(Ra) * al_car(Rb)),
                    P4 = (al_cdr(Ra) * al_cdr(Rb)),
                    Lo_1 = case (P1 < P2) of
                        true -> case (P1 < P3) of
                            true -> case (P1 < P4) of
                                true -> P1;
                                false -> P4
                            end;
                            false -> case (P3 < P4) of
                                true -> P3;
                                false -> P4
                            end
                        end;
                        false -> case (P2 < P3) of
                            true -> case (P2 < P4) of
                                true -> P2;
                                false -> P4
                            end;
                            false -> case (P3 < P4) of
                                true -> P3;
                                false -> P4
                            end
                        end
                    end,
                    Hi_1 = case (P1 > P2) of
                        true -> case (P1 > P3) of
                            true -> case (P1 > P4) of
                                true -> P1;
                                false -> P4
                            end;
                            false -> case (P3 > P4) of
                                true -> P3;
                                false -> P4
                            end
                        end;
                        false -> case (P2 > P3) of
                            true -> case (P2 > P4) of
                                true -> P2;
                                false -> P4
                            end;
                            false -> case (P3 > P4) of
                                true -> P3;
                                false -> P4
                            end
                        end
                    end,
                    case ((Lo_1 >= Mn) andalso (Hi_1 =< Mx)) of
                        true -> xa_air_opt_kd_mk(Lo_1, Hi_1);
                        false -> nil
                    end
            end;
            false -> case (Opstr =:= "l.and") of
                true -> case ((not (Cb =:= nil orelse Cb =:= [])) andalso (Cb >= 0)) of
                    true -> xa_air_opt_kd_mk(
                        0,
                        case ((is_list(Ra) andalso Ra =/= []) andalso (al_car(Ra) >= 0) andalso (al_cdr(Ra) < Cb)) of
                            true -> al_cdr(Ra);
                            false -> Cb
                        end
                    );
                    false -> case ((not (Ca =:= nil orelse Ca =:= [])) andalso (Ca >= 0)) of
                        true -> xa_air_opt_kd_mk(
                            0,
                            case ((is_list(Rb) andalso Rb =/= []) andalso (al_car(Rb) >= 0) andalso (al_cdr(Rb) < Ca)) of
                                true -> al_cdr(Rb);
                                false -> Ca
                            end
                        );
                        false -> case ((not (Cb =:= nil orelse Cb =:= [])) andalso
                            (Cb < 0) andalso
                            (is_list(Ra) andalso Ra =/= []) andalso
                            (al_car(Ra) >= 0)) of
                            true -> M = (0 - Cb),
                            case ((M > 0) andalso
                                (M < 1152921504606846976) andalso
                                ((M band al_wrap((M - 1))) =:= 0) andalso
                                (al_cdr(Ra) < M)) of
                                true -> al_cons(0, 0);
                                false ->
                                    Lo_2 = (al_car(Ra) - (-1 - Cb)),
                                    xa_air_opt_kd_mk(
                                        case (Lo_2 < 0) of
                                            true -> 0;
                                            false -> Lo_2
                                        end,
                                        al_cdr(Ra)
                                    )
                            end;
                            false -> case ((not (Ca =:= nil orelse Ca =:= [])) andalso
                                (Ca < 0) andalso
                                (is_list(Rb) andalso Rb =/= []) andalso
                                (al_car(Rb) >= 0)) of
                                true -> M_1 = (0 - Ca),
                                case ((M_1 > 0) andalso
                                    (M_1 < 1152921504606846976) andalso
                                    ((M_1 band al_wrap((M_1 - 1))) =:= 0) andalso
                                    (al_cdr(Rb) < M_1)) of
                                    true -> al_cons(0, 0);
                                    false ->
                                        Lo_3 = (al_car(Rb) - (-1 - Ca)),
                                        xa_air_opt_kd_mk(
                                            case (Lo_3 < 0) of
                                                true -> 0;
                                                false -> Lo_3
                                            end,
                                            al_cdr(Rb)
                                        )
                                end;
                                false -> case ((is_list(Ra) andalso Ra =/= []) andalso
                                    (is_list(Rb) andalso Rb =/= []) andalso
                                    (al_car(Ra) >= 0) andalso
                                    (al_car(Rb) >= 0)) of
                                    true -> xa_air_opt_kd_mk(
                                        0,
                                        case (al_cdr(Ra) < al_cdr(Rb)) of
                                            true -> al_cdr(Ra);
                                            false -> al_cdr(Rb)
                                        end
                                    );
                                    false -> nil
                                end
                            end
                        end
                    end
                end;
                false -> case ((Opstr =:= "l.shl") andalso
                    (not (Cb =:= nil orelse Cb =:= [])) andalso
                    (is_list(Ra) andalso Ra =/= [])) of
                    true -> K = xa_air_opt_kb_shcount(Cb),
                    P = xa_air_opt_kb_pow2(K),
                    Lo_4 = (al_car(Ra) * P),
                    Hi_2 = (al_cdr(Ra) * P),
                    case ((Lo_4 >= Mn) andalso (Hi_2 =< Mx)) of
                        true -> xa_air_opt_kd_mk(Lo_4, Hi_2);
                        false -> nil
                    end;
                    false -> case ((Opstr =:= "l.sar") andalso (not (Cb =:= nil orelse Cb =:= []))) of
                        true -> K_1 = xa_air_opt_kb_shcount(Cb),
                        La = case (Ra =:= nil orelse Ra =:= []) of
                            true -> Mn;
                            false -> al_car(Ra)
                        end,
                        Ha = case (Ra =:= nil orelse Ra =:= []) of
                            true -> Mx;
                            false -> al_cdr(Ra)
                        end,
                        xa_air_opt_kd_mk(xa_air_opt_kb_sar(La, K_1), xa_air_opt_kb_sar(Ha, K_1));
                        false -> case ((Opstr =:= "l.shr") andalso (not (Cb =:= nil orelse Cb =:= []))) of
                            true -> K_2 = xa_air_opt_kb_shcount(Cb),
                            case (K_2 =:= 0) of
                                true -> Ra;
                                false -> case ((is_list(Ra) andalso Ra =/= []) andalso (al_car(Ra) >= 0)) of
                                    true -> xa_air_opt_kd_mk(xa_air_opt_kb_shr(al_car(Ra), K_2), xa_air_opt_kb_shr(al_cdr(Ra), K_2));
                                    false -> xa_air_opt_kd_mk(0, xa_air_opt_kb_shr(-1, K_2))
                                end
                            end;
                            false -> case (((Opstr =:= "l.or") orelse (Opstr =:= "l.xor")) andalso
                                (is_list(Ra) andalso Ra =/= []) andalso
                                (is_list(Rb) andalso Rb =/= []) andalso
                                (al_car(Ra) >= 0) andalso
                                (al_car(Rb) >= 0)) of
                                true -> Hm = case (al_cdr(Ra) > al_cdr(Rb)) of
                                    true -> al_cdr(Ra);
                                    false -> al_cdr(Rb)
                                end,
                                Cv = xa_air_opt_kb_cover(Hm),
                                case (Cv =< Mx) of
                                    true ->
                                        xa_air_opt_kd_mk(
                                            case (Opstr =:= "l.or") of
                                                true ->
                                                    case (al_car(Ra) > al_car(Rb)) of
                                                        true -> al_car(Ra);
                                                        false -> al_car(Rb)
                                                    end;
                                                false -> 0
                                            end,
                                            Cv
                                        );
                                    false -> nil
                                end;
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Static truth ('true, 'false, or nil) of signed or unsigned comparison `ra op rb`.
% local
xa_air_opt_kd_cmp_eval(Opstr, Ra, Rb) ->
    case ((Ra =:= nil orelse Ra =:= []) orelse (Rb =:= nil orelse Rb =:= [])) of
        true -> nil;
        false ->
            La = al_car(Ra),
            Ha = al_cdr(Ra),
            Lb = al_car(Rb),
            Hb = al_cdr(Rb),
            case (Opstr =:= "l.lt") of
                true -> case (Ha < Lb) of
                    true -> '$alien:sym:true';
                    false -> case (La >= Hb) of
                        true -> '$alien:sym:false';
                        false -> nil
                    end
                end;
                false -> case (Opstr =:= "l.le") of
                    true -> case (Ha =< Lb) of
                        true -> '$alien:sym:true';
                        false -> case (La > Hb) of
                            true -> '$alien:sym:false';
                            false -> nil
                        end
                    end;
                    false -> case (Opstr =:= "l.gt") of
                        true -> case (La > Hb) of
                            true -> '$alien:sym:true';
                            false -> case (Ha =< Lb) of
                                true -> '$alien:sym:false';
                                false -> nil
                            end
                        end;
                        false -> case (Opstr =:= "l.ge") of
                            true -> case (La >= Hb) of
                                true -> '$alien:sym:true';
                                false -> case (Ha < Lb) of
                                    true -> '$alien:sym:false';
                                    false -> nil
                                end
                            end;
                            false -> case (Opstr =:= "l.eq") of
                                true -> case ((La == Ha) andalso (Lb == Hb) andalso (La == Lb)) of
                                    true -> '$alien:sym:true';
                                    false -> case ((Ha < Lb) orelse (Hb < La)) of
                                        true -> '$alien:sym:false';
                                        false -> nil
                                    end
                                end;
                                false -> case (Opstr =:= "l.ne") of
                                    true -> case ((Ha < Lb) orelse (Hb < La)) of
                                        true -> '$alien:sym:true';
                                        false -> case ((La == Ha) andalso (Lb == Hb) andalso (La == Lb)) of
                                            true -> '$alien:sym:false';
                                            false -> nil
                                        end
                                    end;
                                    false -> case ((La >= 0) andalso (Lb >= 0)) of
                                        true -> case (Opstr =:= "l.ult") of
                                            true -> case (Ha < Lb) of
                                                true -> '$alien:sym:true';
                                                false -> case (La >= Hb) of
                                                    true -> '$alien:sym:false';
                                                    false -> nil
                                                end
                                            end;
                                            false -> case (Opstr =:= "l.ule") of
                                                true -> case (Ha =< Lb) of
                                                    true -> '$alien:sym:true';
                                                    false -> case (La > Hb) of
                                                        true -> '$alien:sym:false';
                                                        false -> nil
                                                    end
                                                end;
                                                false -> case (Opstr =:= "l.ugt") of
                                                    true -> case (La > Hb) of
                                                        true -> '$alien:sym:true';
                                                        false -> case (Ha =< Lb) of
                                                            true -> '$alien:sym:false';
                                                            false -> nil
                                                        end
                                                    end;
                                                    false -> case (Opstr =:= "l.uge") of
                                                        true -> case (La >= Hb) of
                                                            true -> '$alien:sym:true';
                                                            false -> case (Ha < Lb) of
                                                                true -> '$alien:sym:false';
                                                                false -> nil
                                                            end
                                                        end;
                                                        false -> nil
                                                    end
                                                end
                                            end
                                        end;
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Flip a comparison opcode when swapping operands (`k op v` -> `v flip(op) k`).
% local
xa_air_opt_kd_flip_cmp(Opstr) ->
    case (Opstr =:= "l.lt") of
        true -> "l.gt";
        false -> case (Opstr =:= "l.le") of
            true -> "l.ge";
            false -> case (Opstr =:= "l.gt") of
                true -> "l.lt";
                false -> case (Opstr =:= "l.ge") of
                    true -> "l.le";
                    false -> case (Opstr =:= "l.ult") of
                        true -> "l.ugt";
                        false -> case (Opstr =:= "l.ule") of
                            true -> "l.uge";
                            false -> case (Opstr =:= "l.ugt") of
                                true -> "l.ult";
                                false -> case (Opstr =:= "l.uge") of
                                    true -> "l.ule";
                                    false -> Opstr
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Compute `(true-rng . false-rng)` bounds on variable `v` implied by `v op k`.
% local
xa_air_opt_kd_cmp_bounds(Opstr, K) ->
    Mn = xa_air_opt_kd_min64(),
    Mx = xa_air_opt_kd_max64(),
    case (Opstr =:= "l.lt") of
        true -> al_cons(case (K > Mn) of
    true -> xa_air_opt_kd_mk(Mn, (K - 1));
    false -> nil
end, xa_air_opt_kd_mk(K, Mx));
        false -> case (Opstr =:= "l.le") of
            true -> al_cons(xa_air_opt_kd_mk(Mn, K), case (K < Mx) of
    true -> xa_air_opt_kd_mk((K + 1), Mx);
    false -> nil
end);
            false -> case (Opstr =:= "l.gt") of
                true -> al_cons(case (K < Mx) of
    true -> xa_air_opt_kd_mk((K + 1), Mx);
    false -> nil
end, xa_air_opt_kd_mk(Mn, K));
                false -> case (Opstr =:= "l.ge") of
                    true -> al_cons(xa_air_opt_kd_mk(K, Mx), case (K > Mn) of
    true -> xa_air_opt_kd_mk(Mn, (K - 1));
    false -> nil
end);
                    false -> case ((Opstr =:= "l.ult") andalso (K > 0)) of
                        true -> [xa_air_opt_kd_mk(0, (K - 1))];
                        false -> case ((Opstr =:= "l.ule") andalso (K >= 0)) of
                            true -> [xa_air_opt_kd_mk(0, K)];
                            false -> case ((Opstr =:= "l.ugt") andalso (K >= 0)) of
                                true -> al_cons(nil, xa_air_opt_kd_mk(0, K));
                                false -> case ((Opstr =:= "l.uge") andalso (K > 0)) of
                                    true -> al_cons(nil, xa_air_opt_kd_mk(0, (K - 1)));
                                    false -> case (Opstr =:= "l.eq") of
                                        true -> [al_cons(K, K)];
                                        false -> case (Opstr =:= "l.ne") of
                                            true -> [nil | al_cons(K, K)];
                                            false -> [nil]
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

%% Check whether `(l.sub a p)` is the exact non-negative remainder `a - trunc(a / b) * b` with `a >= 0, b >= 1`.
% local
xa_air_opt_kd_rem_rng(A, P, MulM, DivM) ->
    case (not (xa_air_v_op_tag(P) =:= var)) of
        true -> nil;
        false ->
            Mp = maps:get(xa_air_v_op_arg1(P), MulM, nil),
            case (Mp =:= nil orelse Mp =:= []) of
                true -> nil;
                false ->
                    X = al_car(Mp),
                    Y = al_cdr(Mp),
                    Dx = case (xa_air_v_op_tag(X) =:= var) of
                        true -> maps:get(xa_air_v_op_arg1(X), DivM, nil);
                        false -> nil
                    end,
                    Dy = case ((Dx =:= nil orelse Dx =:= []) andalso (xa_air_v_op_tag(Y) =:= var)) of
                        true -> maps:get(xa_air_v_op_arg1(Y), DivM, nil);
                        false -> nil
                    end,
                    De = case (not (Dx =:= nil orelse Dx =:= [])) of
                        true -> Dx;
                        false -> Dy
                    end,
                    Bop = case (not (Dx =:= nil orelse Dx =:= [])) of
                        true -> Y;
                        false -> X
                    end,
                    case ((not (De =:= nil orelse De =:= [])) andalso
                        (A =:= al_nth(0, De)) andalso
                        (Bop =:= al_nth(1, De))) of
                        true -> xa_air_opt_kd_mk(0, (al_nth(2, De) - 1));
                        false -> nil
                    end
            end
    end.

%% True when the FIRST matching `key` entry in `attrs` enables boolean flag `key` (exact first-entry
%% lookup matching backend `xa-be-{x64,a64}-attr-flag-p` so `(attr tag0 nil) (attr tag0 t)` returns nil).
xa_air_opt_kd_attr_true_p(Attrs, Key) ->
    case (not (is_list(Attrs) andalso Attrs =/= [])) of
        true -> nil;
        false ->
            A = al_car(Attrs),
            case ((is_list(A) andalso A =/= []) andalso (al_str(al_car(A)) =:= Key)) of
                true -> (al_pairp(al_cdr(A)) andalso (not al_null(al_car(al_cdr(A)))));
                false -> case ((not (is_list(A) andalso A =/= [])) andalso (al_str(A) =:= Key)) of
                    true -> true;
                    false -> xa_air_opt_kd_attr_true_p(al_cdr(Attrs), Key)
                end
            end
    end.

xa_air_opt_kd_add_ref_aliases(As, R, Acc) ->
    case (As =:= nil orelse As =:= []) of
        true -> Acc;
        false -> xa_air_opt_kd_add_ref_aliases(al_cdr(As), R, al_cons(al_cons(al_car(As), R), Acc))
    end.

%% Resolve affine root `(root . offset)` for `opnd` from `mul-m` (`"@:"` keys), defaulting bare vars to `(vn . 0)`.
xa_air_opt_kd_aff_of(Opnd, MulM) ->
    case (not (xa_air_v_op_tag(Opnd) =:= var)) of
        true -> nil;
        false ->
            Vn = xa_air_v_op_arg1(Opnd),
            Hit = maps:get(("@:" ++ Vn), MulM, nil),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> al_cons(Vn, 0);
                false -> Hit
            end
    end.

%% Track small non-negative affine chains `dn = root + k` (`0 <= k <= 1048576`) inside `mul-m` under `"@:"` keys.
% local
xa_air_opt_kd_aff_track(Dn, Opstr, Args, Attrs, MulM) ->
    case ((Opstr =:= "l.val.bits") orelse
        (Opstr =:= "h.refine") orelse
        ((Opstr =:= "l.fix.word") andalso al_truthy(xa_air_opt_kd_attr_true_p(Attrs, "tag0")))) of
        true -> P = case (is_list(Args) andalso Args =/= []) of
            true -> xa_air_opt_kd_aff_of(al_car(Args), MulM);
            false -> nil
        end,
        case (P =:= nil orelse P =:= []) of
            true -> MulM;
            false -> al_put(MulM, ("@:" ++ Dn), P)
        end;
        false -> case (((Opstr =:= "l.add") orelse (Opstr =:= "l.sub")) andalso
            (is_list(Args) andalso Args =/= []) andalso
            al_pairp(al_cdr(Args))) of
            true -> SubP = (Opstr =:= "l.sub"),
            A0 = al_nth(0, Args),
            A1 = al_nth(1, Args),
            Vk = case ((xa_air_v_op_tag(A0) =:= var) andalso (xa_air_v_op_tag(A1) =:= 'imm-i')) of
                true -> al_cons(A0, xa_air_v_op_arg1(A1));
                false -> case ((not al_truthy(SubP)) andalso
                    (xa_air_v_op_tag(A1) =:= var) andalso
                    (xa_air_v_op_tag(A0) =:= 'imm-i')) of
                    true -> al_cons(A1, xa_air_v_op_arg1(A0));
                    false -> nil
                end
            end,
            case ((Vk =:= nil orelse Vk =:= []) orelse (not al_truthy(xa_air_opt_kb_word_p(al_cdr(Vk))))) of
                true -> MulM;
                false ->
                    D = case al_truthy(SubP) of
                        true -> (0 - al_cdr(Vk));
                        false -> al_cdr(Vk)
                    end,
                    P_1 = case ((D >= 0) andalso (D =< 1048576)) of
                        true -> xa_air_opt_kd_aff_of(al_car(Vk), MulM);
                        false -> nil
                    end,
                    case ((is_list(P_1) andalso P_1 =/= []) andalso
                        (al_cdr(P_1) >= 0) andalso
                        ((al_cdr(P_1) + D) =< 1048576)) of
                        true -> al_put(MulM, ("@:" ++ Dn), al_cons(al_car(P_1), (al_cdr(P_1) + D)));
                        false -> MulM
                    end
            end;
            false -> MulM
        end
    end.

%% True when `root + k` (`0 <= k <= 1048576`) cannot wrap signed i64 at this point (interval bound or both `root, val >= 0`).
% local
xa_air_opt_kd_aff_nowrap_p(Rr, Rv, K, Mn, Mx) ->
    ((K == 0) orelse
        ((is_list(Rr) andalso Rr =/= []) andalso
            ((al_car(Rr) + K) >= Mn) andalso
            ((al_cdr(Rr) + K) =< Mx)) orelse
        ((K > 0) andalso
            (K =< 1048576) andalso
            (is_list(Rr) andalso Rr =/= []) andalso
            (al_car(Rr) >= 0) andalso
            (is_list(Rv) andalso Rv =/= []) andalso
            (al_car(Rv) >= 0))).

%% Fold comparison `a0 opstr a1` when both resolve to the same wrap-free affine root `r + k0` vs `r + k1`; unsigned
%% opcodes fold only for equal offsets or a proven non-negative root (else `r + k0 < 0 <= r + k1` flips the order).
% local
xa_air_opt_kd_aff_cmp(Opstr, A0, A1, LocRng, MulM) ->
    P0 = xa_air_opt_kd_aff_of(A0, MulM),
    P1 = xa_air_opt_kd_aff_of(A1, MulM),
    case ((P0 =:= nil orelse P0 =:= []) orelse
        (P1 =:= nil orelse P1 =:= []) orelse
        (not (al_car(P0) =:= al_car(P1)))) of
        true -> nil;
        false ->
            Rr = maps:get(al_car(P0), LocRng, nil),
            K0 = al_cdr(P0),
            K1 = al_cdr(P1),
            Mn = xa_air_opt_kd_min64(),
            Mx = xa_air_opt_kd_max64(),
            Uns = ((Opstr =:= "l.ult") orelse
                (Opstr =:= "l.ule") orelse
                (Opstr =:= "l.ugt") orelse
                (Opstr =:= "l.uge")),
            case (al_truthy(xa_air_opt_kd_aff_nowrap_p(Rr, xa_air_opt_kd_opnd(A0, LocRng), K0, Mn, Mx)) andalso
                al_truthy(xa_air_opt_kd_aff_nowrap_p(Rr, xa_air_opt_kd_opnd(A1, LocRng), K1, Mn, Mx)) andalso
                ((not al_truthy(Uns)) orelse
                    (K0 == K1) orelse
                    ((is_list(Rr) andalso Rr =/= []) andalso (al_car(Rr) >= 0)))) of
                true -> xa_air_opt_kd_cmp_eval(Opstr, al_cons(K0, K0), al_cons(K1, K1));
                false -> nil
            end
    end.

% local
xa_air_opt_kd_step_inst(Ins, Valtbl, St) ->
    Dsts = xa_air_inst_dsts(Ins),
    case ((Dsts =:= nil orelse Dsts =:= []) orelse (not al_null(al_cdr(Dsts)))) of
        true -> St;
        false ->
            Dn = xa_air_v_dst_name(al_car(Dsts)),
            Dty0 = xa_air_v_param_type(al_car(Dsts)),
            Dty = case is_list(Dty0) of
                true -> Dty0;
                false -> al_str(Dty0)
            end,
            Op0 = xa_air_inst_op(Ins),
            Opstr = case is_list(Op0) of
                true -> Op0;
                false -> al_str(Op0)
            end,
            Args = xa_air_inst_args(Ins),
            RngM = al_at(St, 0),
            LocRng = al_at(St, 1),
            FoldM = al_at(St, 2),
            CmpM = al_at(St, 3),
            VbitsM = al_at(St, 4),
            DivM = al_at(St, 5),
            MulM = al_at(St, 6),
            DivRwM = al_at(St, 7),
            case ((Dty =:= "b1") andalso
                (is_list(Args) andalso Args =/= []) andalso
                al_pairp(al_cdr(Args)) andalso
                ((Opstr =:= "l.lt") orelse
                    (Opstr =:= "l.le") orelse
                    (Opstr =:= "l.gt") orelse
                    (Opstr =:= "l.ge") orelse
                    (Opstr =:= "l.eq") orelse
                    (Opstr =:= "l.ne") orelse
                    (Opstr =:= "l.ult") orelse
                    (Opstr =:= "l.ule") orelse
                    (Opstr =:= "l.ugt") orelse
                    (Opstr =:= "l.uge")) andalso
                al_truthy(begin
                    T0 = al_str(xa_air_v_op_type(al_nth(0, Args), Valtbl)),
                    T1 = al_str(xa_air_v_op_type(al_nth(1, Args), Valtbl)),
                    (((T0 =:= "i64") orelse (T0 =:= "val")) andalso ((T1 =:= "i64") orelse (T1 =:= "val")))
                end)) of
                true -> A0 = al_nth(0, Args),
                A1 = al_nth(1, Args),
                Ra = xa_air_opt_kd_opnd(A0, LocRng),
                Rb = xa_air_opt_kd_opnd(A1, LocRng),
                Tv0 = xa_air_opt_kd_cmp_eval(Opstr, Ra, Rb),
                Tv = case ((Tv0 =:= nil orelse Tv0 =:= []) andalso maps:is_key('__seeded__', MulM)) of
                    true -> xa_air_opt_kd_aff_cmp(Opstr, A0, A1, LocRng, MulM);
                    false -> Tv0
                end,
                Nf = case (Tv =:= nil orelse Tv =:= []) of
                    true -> FoldM;
                    false -> al_put(FoldM, Dn, Tv)
                end,
                Nc = al_put(CmpM, Dn, [Opstr, A0, A1]),
                al_vec([RngM, LocRng, Nf, Nc, VbitsM, DivM, MulM, DivRwM]);
                false -> case ((Dty =:= "i64") andalso
                    ((Opstr =:= "l.sdiv") orelse (Opstr =:= "l.udiv")) andalso
                    (is_list(Args) andalso Args =/= []) andalso
                    al_pairp(al_cdr(Args)) andalso
                    (al_str(xa_air_v_op_type(al_nth(0, Args), Valtbl)) =:= "i64")) of
                    true -> A0_1 = al_nth(0, Args),
                    A1_1 = al_nth(1, Args),
                    Ra_1 = xa_air_opt_kd_opnd(A0_1, LocRng),
                    Rb_1 = xa_air_opt_kd_opnd(A1_1, LocRng),
                    case ((is_list(Ra_1) andalso Ra_1 =/= []) andalso
                        (is_list(Rb_1) andalso Rb_1 =/= []) andalso
                        (al_car(Ra_1) >= 0) andalso
                        (al_car(Rb_1) >= 1)) of
                        true ->
                            Qr = xa_air_opt_kd_mk(al_div(al_car(Ra_1), al_cdr(Rb_1)), al_div(al_cdr(Ra_1), al_car(Rb_1))),
                            U32P = ((al_cdr(Ra_1) =< 4294967295) andalso (al_cdr(Rb_1) =< 4294967295)),
                            Nr0 = case (Qr =:= nil orelse Qr =:= []) of
                                true -> RngM;
                                false -> al_put(RngM, Dn, Qr)
                            end,
                            Nr1 = case (Qr =:= nil orelse Qr =:= []) of
                                true -> LocRng;
                                false -> al_put(LocRng, Dn, Qr)
                            end,
                            al_vec([
                                Nr0,
                                Nr1,
                                FoldM,
                                CmpM,
                                VbitsM,
                                al_put(DivM, Dn, [A0_1, A1_1, al_cdr(Rb_1)]),
                                MulM,
                                al_put(DivRwM, Dn, xa_air_opt_kd_drw(Opstr, U32P, Ra_1, Rb_1, Dn, Valtbl))
                            ]);
                        false -> St
                    end;
                    false -> case ((Dty =:= "i64") andalso
                        ((Opstr =:= "l.srem") orelse (Opstr =:= "l.urem")) andalso
                        (is_list(Args) andalso Args =/= []) andalso
                        al_pairp(al_cdr(Args)) andalso
                        (al_str(xa_air_v_op_type(al_nth(0, Args), Valtbl)) =:= "i64")) of
                        true -> xa_air_opt_kd_rem_st(
                            St,
                            Dn,
                            Opstr,
                            xa_air_opt_kd_opnd(al_nth(0, Args), LocRng),
                            xa_air_opt_kd_opnd(al_nth(1, Args), LocRng),
                            Valtbl
                        );
                        false -> case ((Dty =:= "i64") orelse (Dty =:= "val")) of
                            true -> RemR = case ((Opstr =:= "l.sub") andalso (is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
                                true -> xa_air_opt_kd_rem_rng(al_nth(0, Args), al_nth(1, Args), MulM, DivM);
                                false -> nil
                            end,
                            Rv = case (not (RemR =:= nil orelse RemR =:= [])) of
                                true -> RemR;
                                false -> case ((is_list(Args) andalso Args =/= []) andalso
                                    al_pairp(al_cdr(Args)) andalso
                                    al_truthy(xa_air_opt_l_bin_op_p(Opstr))) of
                                    true -> R0 = xa_air_opt_kd_binop(Opstr, al_nth(0, Args), al_nth(1, Args), LocRng),
                                    case ((R0 =:= nil orelse R0 =:= []) andalso
                                        maps:is_key('__seeded__', MulM) andalso
                                        (Opstr =:= "l.shl") andalso
                                        (xa_air_v_op_tag(al_nth(0, Args)) =:= var) andalso
                                        (al_nth(1, Args) =:= ['imm-i', 3])) of
                                        true -> maps:get(("s3:" ++ xa_air_v_op_arg1(al_nth(0, Args))), LocRng, nil);
                                        false -> R0
                                    end;
                                    false -> case ((Opstr =:= "l.val.bits") orelse (Opstr =:= "h.refine")) of
                                        true -> xa_air_opt_kd_opnd(al_car(Args), LocRng);
                                        false -> case (Opstr =:= "l.fix.word") of
                                            true -> R0_1 = xa_air_opt_kd_opnd(al_car(Args), LocRng),
                                            case (R0_1 =:= nil orelse R0_1 =:= []) of
                                                true -> nil;
                                                false -> case al_truthy(xa_air_opt_kd_attr_true_p(xa_air_inst_attrs(Ins), "tag0")) of
                                                    true -> R0_1;
                                                    false -> case (al_car(R0_1) >= 0) of
                                                        true -> Lo = (al_car(R0_1) - 7),
                                                        xa_air_opt_kd_mk(
                                                            case (Lo < 0) of
                                                                true -> 0;
                                                                false -> Lo
                                                            end,
                                                            al_cdr(R0_1)
                                                        );
                                                        false -> nil
                                                    end
                                                end
                                            end;
                                            false -> case ((Opstr =:= "h.const") andalso
                                                (is_list(Args) andalso Args =/= []) andalso
                                                (xa_air_v_op_tag(al_car(Args)) =:= 'imm-i') andalso
                                                al_truthy(xa_air_l_fixnum_fits(xa_air_v_op_arg1(al_car(Args))))) of
                                                true -> W = (8 * xa_air_v_op_arg1(al_car(Args))),
                                                al_cons(W, W);
                                                false -> case ((Opstr =:= "l.zext") andalso
                                                    (is_list(Args) andalso Args =/= []) andalso
                                                    al_pairp(al_cdr(Args))) of
                                                    true -> W_1 = xa_air_opt_kb_width(xa_air_v_op_type(al_nth(1, Args), Valtbl)),
                                                    case (W_1 > 0) of
                                                        true -> xa_air_opt_kd_mk(0, (xa_air_opt_kb_pow2(W_1) - 1));
                                                        false -> nil
                                                    end;
                                                    false -> case ((Opstr =:= "l.select") andalso
                                                        (is_list(Args) andalso Args =/= []) andalso
                                                        al_pairp(al_cdr(Args)) andalso
                                                        al_pairp(al_cdr(al_cdr(Args)))) of
                                                        true -> Cv = case (xa_air_v_op_tag(al_car(Args)) =:= var) of
                                                            true -> maps:get(xa_air_v_op_arg1(al_car(Args)), FoldM, nil);
                                                            false -> nil
                                                        end,
                                                        case (Cv =:= '$alien:sym:true') of
                                                            true -> xa_air_opt_kd_opnd(al_nth(1, Args), LocRng);
                                                            false -> case (Cv =:= '$alien:sym:false') of
                                                                true -> xa_air_opt_kd_opnd(al_nth(2, Args), LocRng);
                                                                false -> xa_air_opt_kd_join(
                                                                    xa_air_opt_kd_opnd(al_nth(1, Args), LocRng),
                                                                    xa_air_opt_kd_opnd(al_nth(2, Args), LocRng)
                                                                )
                                                            end
                                                        end;
                                                        false -> nil
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end,
                            Nvb = case ((Opstr =:= "l.val.bits") andalso
                                (is_list(Args) andalso Args =/= []) andalso
                                (xa_air_v_op_tag(al_car(Args)) =:= var)) of
                                true -> xa_air_sroa_bx_dep(VbitsM, Dn, xa_air_v_op_arg1(al_car(Args)));
                                false -> case ((Opstr =:= "l.fix.word") andalso
                                    al_truthy(xa_air_opt_kd_attr_true_p(xa_air_inst_attrs(Ins), "tag0")) andalso
                                    (is_list(Args) andalso Args =/= []) andalso
                                    (xa_air_v_op_tag(al_car(Args)) =:= var)) of
                                    true -> xa_air_sroa_bx_dep(VbitsM, xa_air_v_op_arg1(al_car(Args)), Dn);
                                    false -> case (maps:is_key('__seeded__', MulM) andalso
                                        (Opstr =:= "l.shl") andalso
                                        (is_list(Args) andalso Args =/= []) andalso
                                        al_pairp(al_cdr(Args)) andalso
                                        (xa_air_v_op_tag(al_nth(0, Args)) =:= var) andalso
                                        (al_nth(1, Args) =:= ['imm-i', 3])) of
                                        true -> xa_air_sroa_bx_dep(VbitsM, Dn, ("s3:" ++ xa_air_v_op_arg1(al_nth(0, Args))));
                                        false -> VbitsM
                                    end
                                end
                            end,
                            Nmul0 = case ((Opstr =:= "l.mul") andalso
                                (is_list(Args) andalso Args =/= []) andalso
                                al_pairp(al_cdr(Args)) andalso
                                (((xa_air_v_op_tag(al_nth(0, Args)) =:= var) andalso
                                        maps:is_key(xa_air_v_op_arg1(al_nth(0, Args)), DivM)) orelse
                                    ((xa_air_v_op_tag(al_nth(1, Args)) =:= var) andalso
                                        maps:is_key(xa_air_v_op_arg1(al_nth(1, Args)), DivM)))) of
                                true -> al_put(MulM, Dn, al_cons(al_nth(0, Args), al_nth(1, Args)));
                                false -> MulM
                            end,
                            Nmul = case maps:is_key('__seeded__', MulM) of
                                true -> xa_air_opt_kd_aff_track(Dn, Opstr, Args, xa_air_inst_attrs(Ins), Nmul0);
                                false -> Nmul0
                            end,
                            Nr0_1 = case (Rv =:= nil orelse Rv =:= []) of
                                true -> RngM;
                                false -> al_put(RngM, Dn, Rv)
                            end,
                            Nr1_1 = case (Rv =:= nil orelse Rv =:= []) of
                                true -> LocRng;
                                false -> al_put(LocRng, Dn, Rv)
                            end,
                            case ((Rv =:= nil orelse Rv =:= []) andalso (Nvb =:= VbitsM) andalso (Nmul =:= MulM)) of
                                true -> St;
                                false -> al_vec([Nr0_1, Nr1_1, FoldM, CmpM, Nvb, DivM, Nmul, DivRwM])
                            end;
                            false -> St
                        end
                    end
                end
            end
    end.

%% Walk all instructions of one block.
% local
% -spec xa_air_opt_kd_insts(list(), integer(), integer(), any(), any()) -> any().
xa_air_opt_kd_insts(Insts, I, N, Valtbl, St) ->
    case (I >= N) of
        true -> St;
        false ->
            xa_air_opt_kd_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                xa_air_opt_kd_step_inst(al_at(Insts, I), Valtbl, St)
            )
    end.

%% Evaluate edge argument intervals under `loc-rng` (returns list of intervals, or `'top` if all nil).
% local
xa_air_opt_kd_arg_rngs(Args, LocRng, Acc, Any) ->
    case (Args =:= nil orelse Args =:= []) of
        true ->
            case al_truthy(Any) of
                true -> lists:reverse(Acc);
                false -> top
            end;
        false ->
            R = xa_air_opt_kd_opnd(al_car(Args), LocRng),
            xa_air_opt_kd_arg_rngs(
                al_cdr(Args),
                LocRng,
                al_cons(R, Acc),
                case Any of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (not (R =:= nil orelse R =:= []))
                end
            )
    end.

%% Record one outgoing edge `bref` from block at RPO rank `r` into `pend-m` (forward) or `bpend-m` (back),
%% and save refined `loc-rng` directly into `ref-m` for single-predecessor successors. Returns `(pend-m bpend-m ref-m)`.
% local
xa_air_opt_kd_record_edge(Bref, R, Rn, Blkidx, PredM, BackM, SpecM, Blocks, LocRng, PendM, BpendM, RefM) ->
    S = case ((is_list(Bref) andalso Bref =/= []) andalso (al_car(Bref) =:= 'blk-ref')) of
        true -> maps:get(xa_air_v_op_arg1(Bref), Blkidx, nil);
        false -> nil
    end,
    case (S =:= nil orelse S =:= []) of
        true -> [PendM, BpendM, RefM];
        false ->
            Rs = xa_air_opt_rn_get(Rn, S),
            Args = xa_air_v_op_arg2(Bref),
            Evs = case (Args =:= nil orelse Args =:= []) of
                true -> nil;
                false -> xa_air_opt_kd_arg_rngs(Args, LocRng, nil, nil)
            end,
            case ((Rs =:= nil orelse Rs =:= []) orelse (Rs =< R)) of
                true -> [PendM, al_put(BpendM, S, al_cons(Evs, maps:get(S, BpendM, nil))), RefM];
                false ->
                    Sblk = al_at(Blocks, S),
                    CanRef = ((case maps:is_key(S, PredM) of
                            true -> maps:get(S, PredM, nil);
                            false -> 0
                        end =:= 1) andalso
                        (not maps:is_key(S, BackM)) andalso
                        (not maps:is_key(S, SpecM)) andalso
                        (not al_truthy(xa_air_opt_tags_has_p(xa_air_blk_attrs(Sblk), "handler")))),
                    Nref = case al_truthy(CanRef) of
                        true -> al_put(RefM, S, LocRng);
                        false -> RefM
                    end,
                    [al_put(PendM, S, al_cons(Evs, maps:get(S, PendM, nil))), BpendM, Nref]
            end
    end.

%% True when `v` is a proven fixnum `val` or an `i64` alias (`l.val.bits`/`l.fix.word tag0`) of one (multiple of 8).
% local
xa_air_opt_kd_fix_list_p(Vs, Valtbl) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> nil;
        false -> case ((al_str(xa_air_v_val_type(al_car(Vs), Valtbl)) =:= "val") andalso
            al_truthy(xa_air_opt_tags_has_p(xa_air_v_val_facts(al_car(Vs), Valtbl), "fix"))) of
            true -> true;
            false -> xa_air_opt_kd_fix_list_p(al_cdr(Vs), Valtbl)
        end
    end.

%% True when SSA variable `v` has a tight fixnum range in `rng-m`.
% local
xa_air_opt_kd_var_fix_p(V, Valtbl, VbitsM) ->
    case case (al_str(xa_air_v_val_type(V, Valtbl)) =:= "val") of
        true ->
            xa_air_opt_tags_has_p(xa_air_v_val_facts(V, Valtbl), "fix");
        false -> nil
    end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_len(VbitsM) > 0) of
                true ->
                    case (maps:get(("m8:" ++ V), VbitsM, nil) =:= true) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            xa_air_opt_kd_fix_list_p(maps:get(V, VbitsM, nil), Valtbl)
                    end;
                false -> nil
            end
    end.

%% Tightened interval for `v != k` when `k` sits on an endpoint of `loc-rng[v]` (step 8 for tagged fixnums, else 1).
% local
xa_air_opt_kd_ne_rng(V, K, LocRng, Valtbl, VbitsM) ->
    Rv = maps:get(V, LocRng, nil),
    case (not (is_list(Rv) andalso Rv =/= [])) of
        true -> nil;
        false ->
            D = case ((al_mod(K, 8) == 0) andalso al_truthy(xa_air_opt_kd_var_fix_p(V, Valtbl, VbitsM))) of
                true -> 8;
                false -> 1
            end,
            case ((al_cdr(Rv) == K) andalso (al_car(Rv) =< (K - D))) of
                true -> xa_air_opt_kd_mk(al_car(Rv), (K - D));
                false -> case ((al_car(Rv) == K) andalso ((K + D) =< al_cdr(Rv))) of
                    true -> xa_air_opt_kd_mk((K + D), al_cdr(Rv));
                    false -> nil
                end
            end
    end.

%% Compute delta `(t-delta . f-delta)` from branch condition `c` under `cmp-m`, `vbits-m`, and `loc-rng`.
%% Returns only refinements that tighten `loc-rng`; single orientation avoids mixing operands on point ranges.
% local
xa_air_opt_kd_br_refs(C, CmpM, VbitsM, LocRng, Valtbl) ->
    Ce = case (xa_air_v_op_tag(C) =:= var) of
        true -> maps:get(xa_air_v_op_arg1(C), CmpM, nil);
        false -> nil
    end,
    case (Ce =:= nil orelse Ce =:= []) of
        true -> [nil];
        false ->
            Op = al_nth(0, Ce),
            A0 = al_nth(1, Ce),
            A1 = al_nth(2, Ce),
            R0 = xa_air_opt_kd_opnd(A0, LocRng),
            R1 = xa_air_opt_kd_opnd(A1, LocRng),
            C0 = case ((is_list(R0) andalso R0 =/= []) andalso (al_car(R0) == al_cdr(R0))) of
                true -> al_car(R0);
                false -> nil
            end,
            C1 = case ((is_list(R1) andalso R1 =/= []) andalso (al_car(R1) == al_cdr(R1))) of
                true -> al_car(R1);
                false -> nil
            end,
            Orient = case ((xa_air_v_op_tag(A0) =:= var) andalso (not (C1 =:= nil orelse C1 =:= []))) of
                true -> [xa_air_v_op_arg1(A0), C1, Op];
                false -> case ((xa_air_v_op_tag(A1) =:= var) andalso (not (C0 =:= nil orelse C0 =:= []))) of
                    true -> [xa_air_v_op_arg1(A1), C0, xa_air_opt_kd_flip_cmp(Op)];
                    false -> nil
                end
            end,
            case (Orient =:= nil orelse Orient =:= []) of
                true -> [nil];
                false ->
                    V = al_nth(0, Orient),
                    K = al_nth(1, Orient),
                    Nop = al_nth(2, Orient),
                    Bs = xa_air_opt_kd_cmp_bounds(Nop, K),
                    D8 = case ((al_mod(K, 8) == 0) andalso al_truthy(xa_air_opt_kd_var_fix_p(V, Valtbl, VbitsM))) of
                        true -> 8;
                        false -> 1
                    end,
                    NeR = case ((Nop =:= "l.eq") orelse (Nop =:= "l.ne")) of
                        true -> xa_air_opt_kd_ne_rng(V, K, LocRng, Valtbl, VbitsM);
                        false -> nil
                    end,
                    Tr0 = case ((Nop =:= "l.ne") andalso (not (NeR =:= nil orelse NeR =:= []))) of
                        true -> NeR;
                        false -> case ((Nop =:= "l.ult") andalso (K > 0) andalso (D8 =:= 8)) of
                            true -> xa_air_opt_kd_mk(0, (K - 8));
                            false -> al_car(Bs)
                        end
                    end,
                    Fr0 = case ((Nop =:= "l.eq") andalso (not (NeR =:= nil orelse NeR =:= []))) of
                        true -> NeR;
                        false -> case ((Nop =:= "l.uge") andalso (K > 0) andalso (D8 =:= 8)) of
                            true -> xa_air_opt_kd_mk(0, (K - 8));
                            false -> al_cdr(Bs)
                        end
                    end,
                    Vb = case ((Tr0 =:= nil orelse Tr0 =:= []) andalso (Fr0 =:= nil orelse Fr0 =:= [])) of
                        true -> nil;
                        false -> maps:get(V, VbitsM, nil)
                    end,
                    CurV = maps:get(V, LocRng, nil),
                    Tr = case ((Tr0 =:= nil orelse Tr0 =:= []) orelse
                        (al_truthy(xa_air_opt_kd_le_p(CurV, Tr0)) andalso
                            al_truthy(xa_air_opt_kd_all_le_p(Vb, Tr0, LocRng)))) of
                        true -> nil;
                        false -> Tr0
                    end,
                    Fr = case ((Fr0 =:= nil orelse Fr0 =:= []) orelse
                        (al_truthy(xa_air_opt_kd_le_p(CurV, Fr0)) andalso
                            al_truthy(xa_air_opt_kd_all_le_p(Vb, Fr0, LocRng)))) of
                        true -> nil;
                        false -> Fr0
                    end,
                    Trs0 = case (Tr =:= nil orelse Tr =:= []) of
                        true -> nil;
                        false -> [al_cons(V, Tr)]
                    end,
                    Trs = case ((not (Tr =:= nil orelse Tr =:= [])) andalso (not (Vb =:= nil orelse Vb =:= []))) of
                        true -> xa_air_opt_kd_add_ref_aliases(Vb, Tr, Trs0);
                        false -> Trs0
                    end,
                    Frs0 = case (Fr =:= nil orelse Fr =:= []) of
                        true -> nil;
                        false -> [al_cons(V, Fr)]
                    end,
                    Frs = case ((not (Fr =:= nil orelse Fr =:= [])) andalso (not (Vb =:= nil orelse Vb =:= []))) of
                        true -> xa_air_opt_kd_add_ref_aliases(Vb, Fr, Frs0);
                        false -> Frs0
                    end,
                    al_cons(Trs, Frs)
            end
    end.

%% Record a loop-header comparison threshold `(h:param -> K)` when header `b` branches on `param op K`.
% local
xa_air_opt_kd_rec_thr(B, Term, CmpM, VbitsM, LocRng, ThrM) ->
    case ((Term =:= nil orelse Term =:= []) orelse (not (al_str(xa_air_term_op(Term)) =:= "br"))) of
        true -> ThrM;
        false ->
            Targs = xa_air_term_args(Term),
            C = case (is_list(Targs) andalso Targs =/= []) of
                true -> al_car(Targs);
                false -> nil
            end,
            Ce = case ((not (C =:= nil orelse C =:= [])) andalso (xa_air_v_op_tag(C) =:= var)) of
                true -> maps:get(xa_air_v_op_arg1(C), CmpM, nil);
                false -> nil
            end,
            case (Ce =:= nil orelse Ce =:= []) of
                true -> ThrM;
                false ->
                    A0 = al_nth(1, Ce),
                    A1 = al_nth(2, Ce),
                    R0 = xa_air_opt_kd_opnd(A0, LocRng),
                    R1 = xa_air_opt_kd_opnd(A1, LocRng),
                    C0 = case ((is_list(R0) andalso R0 =/= []) andalso (al_car(R0) == al_cdr(R0))) of
                        true -> al_car(R0);
                        false -> nil
                    end,
                    C1 = case ((is_list(R1) andalso R1 =/= []) andalso (al_car(R1) == al_cdr(R1))) of
                        true -> al_car(R1);
                        false -> nil
                    end,
                    Vk = case ((xa_air_v_op_tag(A0) =:= var) andalso (not (C1 =:= nil orelse C1 =:= []))) of
                        true -> al_cons(xa_air_v_op_arg1(A0), C1);
                        false -> case ((xa_air_v_op_tag(A1) =:= var) andalso (not (C0 =:= nil orelse C0 =:= []))) of
                            true -> al_cons(xa_air_v_op_arg1(A1), C0);
                            false -> nil
                        end
                    end,
                    case (Vk =:= nil orelse Vk =:= []) of
                        true -> ThrM;
                        false ->
                            V = al_car(Vk),
                            K = al_cdr(Vk),
                            Pfx = (al_str(B) ++ ":"),
                            T1 = al_put(ThrM, (Pfx ++ V), K),
                            Vb = maps:get(V, VbitsM, nil),
                            case (is_list(Vb) andalso Vb =/= []) of
                                true -> al_put(T1, (Pfx ++ al_car(Vb)), K);
                                false -> T1
                            end
                    end
            end
    end.

%% Record all live outgoing edges of `term`.
% local
xa_air_opt_kd_edges_all(Args, R, Rn, Blkidx, PredM, BackM, SpecM, Blocks, LocRng, PendM, BpendM, RefM) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [PendM, BpendM, RefM];
        false ->
            A = al_car(Args),
            Tag = xa_air_v_op_tag(A),
            Bref = case (Tag =:= 'blk-ref') of
                true -> A;
                false -> case (Tag =:= 'sw-arm') of
                    true -> al_nth(2, A);
                    false -> nil
                end
            end,
            Er = case (Bref =:= nil orelse Bref =:= []) of
                true -> [PendM, BpendM, RefM];
                false ->
                    xa_air_opt_kd_record_edge(
                        Bref,
                        R,
                        Rn,
                        Blkidx,
                        PredM,
                        BackM,
                        SpecM,
                        Blocks,
                        LocRng,
                        PendM,
                        BpendM,
                        RefM
                    )
            end,
            xa_air_opt_kd_edges_all(
                al_cdr(Args),
                R,
                Rn,
                Blkidx,
                PredM,
                BackM,
                SpecM,
                Blocks,
                LocRng,
                al_nth(0, Er),
                al_nth(1, Er),
                al_nth(2, Er)
            )
    end.

% local
xa_air_opt_kd_edges(Term, R, Rn, Blkidx, PredM, BackM, SpecM, Blocks, LocRng, FoldM, CmpM, VbitsM, PendM, BpendM, RefM, Valtbl) ->
    case (Term =:= nil orelse Term =:= []) of
        true -> [PendM, BpendM, RefM];
        false ->
            Op = al_str(xa_air_term_op(Term)),
            Args = xa_air_term_args(Term),
            case ((Op =:= "br") andalso
                (is_list(Args) andalso Args =/= []) andalso
                al_pairp(al_cdr(Args)) andalso
                al_pairp(al_cdr(al_cdr(Args)))) of
                true ->
                    Cv = case (xa_air_v_op_tag(al_car(Args)) =:= var) of
                        true -> maps:get(xa_air_v_op_arg1(al_car(Args)), FoldM, nil);
                        false -> nil
                    end,
                    case (Cv =:= '$alien:sym:true') of
                        true -> xa_air_opt_kd_record_edge(
                            al_nth(1, Args),
                            R,
                            Rn,
                            Blkidx,
                            PredM,
                            BackM,
                            SpecM,
                            Blocks,
                            LocRng,
                            PendM,
                            BpendM,
                            RefM
                        );
                        false -> case (Cv =:= '$alien:sym:false') of
                            true -> xa_air_opt_kd_record_edge(
                                al_nth(2, Args),
                                R,
                                Rn,
                                Blkidx,
                                PredM,
                                BackM,
                                SpecM,
                                Blocks,
                                LocRng,
                                PendM,
                                BpendM,
                                RefM
                            );
                            false -> Brs = xa_air_opt_kd_br_refs(al_car(Args), CmpM, VbitsM, LocRng, Valtbl),
                            Td = al_car(Brs),
                            Fd = al_cdr(Brs),
                            Tloc = case (Td =:= nil orelse Td =:= []) of
                                true -> LocRng;
                                false -> xa_air_opt_kd_apply_refs(Td, LocRng)
                            end,
                            Floc = case (Fd =:= nil orelse Fd =:= []) of
                                true -> LocRng;
                                false -> xa_air_opt_kd_apply_refs(Fd, LocRng)
                            end,
                            E1 = xa_air_opt_kd_record_edge(
                                al_nth(1, Args),
                                R,
                                Rn,
                                Blkidx,
                                PredM,
                                BackM,
                                SpecM,
                                Blocks,
                                Tloc,
                                PendM,
                                BpendM,
                                RefM
                            ),
                            xa_air_opt_kd_record_edge(
                                al_nth(2, Args),
                                R,
                                Rn,
                                Blkidx,
                                PredM,
                                BackM,
                                SpecM,
                                Blocks,
                                Floc,
                                al_nth(0, E1),
                                al_nth(1, E1),
                                al_nth(2, E1)
                            )
                        end
                    end;
                false ->
                    xa_air_opt_kd_edges_all(
                        Args,
                        R,
                        Rn,
                        Blkidx,
                        PredM,
                        BackM,
                        SpecM,
                        Blocks,
                        LocRng,
                        PendM,
                        BpendM,
                        RefM
                    )
            end
    end.

%% Join incoming edge argument tuples `edges` into one list of intervals per block parameter.
% local
xa_air_opt_kd_join_col(Edges, Acc) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> Acc;
        false -> case (Acc =:= nil orelse Acc =:= []) of
            true -> nil;
            false -> xa_air_opt_kd_join_col(al_cdr(Edges), xa_air_opt_kd_join(Acc, al_car(al_car(Edges))))
        end
    end.

xa_air_opt_kd_join_edges(Params, Edges, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false ->
            J = case (Edges =:= nil orelse Edges =:= []) of
                true -> nil;
                false -> xa_air_opt_kd_join_col(al_cdr(Edges), al_car(al_car(Edges)))
            end,
            xa_air_opt_kd_join_edges(
                al_cdr(Params),
                case (Edges =:= nil orelse Edges =:= []) of
                    true -> nil;
                    false -> xa_air_opt_par_strip_idx(Edges, nil)
                end,
                al_cons(J, Acc)
            )
    end.

%% Bind a list of parameter intervals `pvals` into `rng-m`.
% local
xa_air_opt_kd_bind_params(Params, Pvals, RngM) ->
    case ((Params =:= nil orelse Params =:= []) orelse (Pvals =:= nil orelse Pvals =:= [])) of
        true -> RngM;
        false ->
            V = al_car(Pvals),
            xa_air_opt_kd_bind_params(
                al_cdr(Params),
                al_cdr(Pvals),
                case (V =:= nil orelse V =:= []) of
                    true -> RngM;
                    false -> al_put(RngM, xa_air_v_param_name(al_car(Params)), V)
                end
            )
    end.

%% Single RPO walk for `xa-air-opt-kd-fn`; returns `(rng-m fold-m div-rw-m live-m seen-hdr-m bpend-m pend-m thr-m mul-m)`.
%% Exploits SSA dominance by caching each block's refined `loc-rng` in `blk-loc` (and single-pred edge maps in `ref-m`),
%% avoiding repeated `apply-refs` map folds on join diamonds and deep branch trees.
% local
xa_air_opt_kd_walk(Rpo, Blocks, Blkidx, Rn, Valtbl, PredM, BackM, SpecM, Idom, HdrInM, St, PendM, BpendM, RefM, BlkLoc, LiveM, SeenHdrM, ThrM) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> [al_at(St, 0), al_at(St, 2), al_at(St, 7), LiveM, SeenHdrM, BpendM, PendM, ThrM, al_at(St, 6)];
        false ->
            B = al_car(Rpo),
            Blk = al_at(Blocks, B),
            Edges = maps:get(B, PendM, nil),
            Seeded0 = ((B =:= 0) andalso maps:is_key(0, HdrInM)),
            Special = case ((B =:= 0) andalso (not al_truthy(Seeded0))) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case maps:is_key(B, SpecM) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            xa_air_opt_tags_has_p(xa_air_blk_attrs(Blk), "handler")
                    end
            end,
            IsHdr = ((not al_truthy(Special)) andalso maps:is_key(B, BackM)),
            case ((not al_truthy(Special)) andalso
                (not al_truthy(Seeded0)) andalso
                (Edges =:= nil orelse Edges =:= []) andalso
                (not al_truthy(IsHdr))) of
                true ->
                    xa_air_opt_kd_walk(
                        al_cdr(Rpo),
                        Blocks,
                        Blkidx,
                        Rn,
                        Valtbl,
                        PredM,
                        BackM,
                        SpecM,
                        Idom,
                        HdrInM,
                        St,
                        PendM,
                        BpendM,
                        RefM,
                        BlkLoc,
                        LiveM,
                        SeenHdrM,
                        ThrM
                    );
                false ->
                    Params = xa_air_blk_params(Blk),
                    Pvals = case (Params =:= nil orelse Params =:= []) of
                        true -> nil;
                        false -> case al_truthy(Special) of
                            true -> nil;
                            false -> case ((al_truthy(IsHdr) orelse al_truthy(Seeded0)) andalso maps:is_key(B, HdrInM)) of
                                true -> maps:get(B, HdrInM, nil);
                                false -> case ((Edges =:= nil orelse Edges =:= []) orelse al_truthy(xa_air_opt_kb_any_top_p(Edges))) of
                                    true -> nil;
                                    false -> xa_air_opt_kd_join_edges(Params, Edges, nil)
                                end
                            end
                        end
                    end,
                    Nseen = case al_truthy(IsHdr) of
                        true -> al_put(SeenHdrM, B, Pvals);
                        false -> SeenHdrM
                    end,
                    Rng0 = al_at(St, 0),
                    Rng1 = xa_air_opt_kd_bind_params(Params, Pvals, Rng0),
                    Loc0 = case al_truthy(Special) of
                        true -> Rng0;
                        false -> case maps:is_key(B, RefM) of
                            true -> maps:get(B, RefM, nil);
                            false -> case ((B > 0) andalso (not (Idom =:= nil orelse Idom =:= []))) of
                                true -> D = maps:get(B, Idom, nil),
                                case ((not (D =:= nil orelse D =:= [])) andalso (not (D =:= B)) andalso maps:is_key(D, BlkLoc)) of
                                    true -> maps:get(D, BlkLoc, nil);
                                    false -> Rng0
                                end;
                                false -> Rng0
                            end
                        end
                    end,
                    Loc1 = case (Loc0 =:= Rng0) of
                        true -> Rng1;
                        false -> xa_air_opt_kd_bind_params(Params, Pvals, Loc0)
                    end,
                    St0 = al_vec([
                        Rng1,
                        Loc1,
                        al_at(St, 2),
                        al_at(St, 3),
                        al_at(St, 4),
                        al_at(St, 5),
                        al_at(St, 6),
                        al_at(St, 7)
                    ]),
                    Insts = xa_air_blk_insts(Blk),
                    St1 = xa_air_opt_kd_insts(Insts, 0, al_len(Insts), Valtbl, St0),
                    Nbl = case (Idom =:= nil orelse Idom =:= []) of
                        true -> BlkLoc;
                        false -> al_put(BlkLoc, B, al_at(St1, 1))
                    end,
                    Term = xa_air_blk_term(Blk),
                    Nthr = case (al_truthy(IsHdr) andalso maps:is_key('__seeded__', al_at(St1, 6))) of
                        true -> xa_air_opt_kd_rec_thr(B, Term, al_at(St1, 3), al_at(St1, 4), al_at(St1, 1), ThrM);
                        false -> ThrM
                    end,
                    Er = xa_air_opt_kd_edges(
                        Term,
                        xa_air_opt_rn_get(Rn, B),
                        Rn,
                        Blkidx,
                        PredM,
                        BackM,
                        SpecM,
                        Blocks,
                        al_at(St1, 1),
                        al_at(St1, 2),
                        al_at(St1, 3),
                        al_at(St1, 4),
                        PendM,
                        BpendM,
                        RefM,
                        Valtbl
                    ),
                    xa_air_opt_kd_walk(
                        al_cdr(Rpo),
                        Blocks,
                        Blkidx,
                        Rn,
                        Valtbl,
                        PredM,
                        BackM,
                        SpecM,
                        Idom,
                        HdrInM,
                        St1,
                        al_nth(0, Er),
                        al_nth(1, Er),
                        al_nth(2, Er),
                        Nbl,
                        al_put(LiveM, B, true),
                        Nseen,
                        Nthr
                    )
            end
    end.

%% Widen one header parameter from `old` to `joined` at pass `step` (1..3: exact join, 4: header threshold `thr`,
%% 5: widen moving ends keeping >=0, 6+: top).
% local
% -spec xa_air_opt_kd_widen_one(any(), any(), any(), integer()) -> any().
xa_air_opt_kd_widen_one(Old, J, Thr, Step) ->
    case al_truthy(xa_air_opt_kd_le_p(J, Old)) of
        true -> Old;
        false -> case ((J =:= nil orelse J =:= []) orelse (Step >= 6)) of
            true -> nil;
            false -> case ((Old =:= nil orelse Old =:= []) orelse (Step =< 3)) of
                true -> J;
                false -> case ((Step =:= 4) andalso
                    (not (Thr =:= nil orelse Thr =:= [])) andalso
                    (al_car(J) >= al_car(Old)) andalso
                    (al_cdr(J) > al_cdr(Old)) andalso
                    (al_cdr(J) =< Thr)) of
                    true -> xa_air_opt_kd_mk(al_car(Old), Thr);
                    false -> Nlo = case (al_car(J) >= al_car(Old)) of
                        true -> al_car(Old);
                        false -> case (al_car(J) >= 0) of
                            true -> 0;
                            false -> xa_air_opt_kd_min64()
                        end
                    end,
                    Nhi = case (al_cdr(J) =< al_cdr(Old)) of
                        true -> al_cdr(Old);
                        false -> xa_air_opt_kd_max64()
                    end,
                    xa_air_opt_kd_mk(Nlo, Nhi)
                end
            end
        end
    end.

%% Check whether all parameters of one header converged (`joined <= seed`), clamping proven `sec-m` invariants.
% local
% -spec xa_air_opt_kd_check_hdr_ps(integer(), integer(), any(), any(), any(), any(), any(), integer(), any(), any()) -> any().
xa_air_opt_kd_check_hdr_ps(H, Idx, Params, Seed, Bvals, ThrM, SecM, Step, Acc, Ok) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> al_cons(Ok, lists:reverse(Acc));
        false ->
            Pnm = xa_air_v_param_name(al_car(Params)),
            S0 = case (is_list(Seed) andalso Seed =/= []) of
                true -> al_car(Seed);
                false -> nil
            end,
            J0a = case (is_list(Bvals) andalso Bvals =/= []) of
                true -> xa_air_opt_kd_join(S0, al_car(Bvals));
                false -> S0
            end,
            Sec = case (SecM =:= nil orelse SecM =:= []) of
                true -> nil;
                false -> maps:get((al_str(H) ++ ("#" ++ al_str(Idx))), SecM, nil)
            end,
            J0 = case (Sec =:= nil orelse Sec =:= []) of
                true -> J0a;
                false -> xa_air_opt_kd_meet(J0a, Sec)
            end,
            Ok1 = case al_truthy(Ok) of true -> xa_air_opt_kd_le_p(J0, S0); false -> nil end,
            Thr = case (ThrM =:= nil orelse ThrM =:= []) of
                true -> nil;
                false -> maps:get((al_str(H) ++ (":" ++ Pnm)), ThrM, nil)
            end,
            W0 = xa_air_opt_kd_widen_one(S0, J0, Thr, Step),
            W = case (Sec =:= nil orelse Sec =:= []) of
                true -> W0;
                false -> xa_air_opt_kd_meet(W0, Sec)
            end,
            xa_air_opt_kd_check_hdr_ps(
                H,
                al_wrap((Idx + 1)),
                al_cdr(Params),
                case (is_list(Seed) andalso Seed =/= []) of
                    true -> al_cdr(Seed);
                    false -> nil
                end,
                case (is_list(Bvals) andalso Bvals =/= []) of
                    true -> al_cdr(Bvals);
                    false -> nil
                end,
                ThrM,
                SecM,
                Step,
                al_cons(W, Acc),
                Ok1
            )
    end.

%% Verify all loop headers in `hdrs` against ALL incoming edges (forward `pend-m`, back `bpend-m`, and
%% entry seed `entry-seed` when `h == 0`); returns `(all-ok . next-hdr-m)`.
% local
% -spec xa_air_opt_kd_check_hdrs(any(), any(), any(), any(), any(), any(), any(), any(), integer(), any(), any()) -> any().
xa_air_opt_kd_check_hdrs(Hdrs, Blocks, SeenHdrM, BpendM, PendM, EntrySeed, ThrM, SecM, Step, NextM, Ok) ->
    case (Hdrs =:= nil orelse Hdrs =:= []) of
        true -> al_cons(Ok, NextM);
        false ->
            H = al_car(Hdrs),
            Blk = al_at(Blocks, H),
            Params = xa_air_blk_params(Blk),
            Fedges = maps:get(H, PendM, nil),
            Bedges = maps:get(H, BpendM, nil),
            All0 = xa_append_fast(Fedges, Bedges),
            AllEdges = case ((H =:= 0) andalso (not (EntrySeed =:= nil orelse EntrySeed =:= []))) of
                true -> al_cons(EntrySeed, All0);
                false -> All0
            end,
            case ((Params =:= nil orelse Params =:= []) orelse (AllEdges =:= nil orelse AllEdges =:= [])) of
                true -> xa_air_opt_kd_check_hdrs(
                    al_cdr(Hdrs),
                    Blocks,
                    SeenHdrM,
                    BpendM,
                    PendM,
                    EntrySeed,
                    ThrM,
                    SecM,
                    Step,
                    NextM,
                    Ok
                );
                false -> case al_truthy(xa_air_opt_kb_any_top_p(AllEdges)) of
                    true -> Seed = maps:get(H, SeenHdrM, nil),
                    AllTop = xa_air_opt_kd_all_nil_p(Seed),
                    Zeros = xa_air_opt_kd_nils(Params, nil),
                    xa_air_opt_kd_check_hdrs(
                        al_cdr(Hdrs),
                        Blocks,
                        SeenHdrM,
                        BpendM,
                        PendM,
                        EntrySeed,
                        ThrM,
                        SecM,
                        Step,
                        al_put(NextM, H, Zeros),
                        case al_truthy(Ok) of true -> AllTop; false -> nil end
                    );
                    false -> Seed_1 = maps:get(H, SeenHdrM, nil),
                    Aj = xa_air_opt_kd_join_edges(Params, AllEdges, nil),
                    Cr = xa_air_opt_kd_check_hdr_ps(H, 0, Params, Seed_1, Aj, ThrM, SecM, Step, nil, true),
                    xa_air_opt_kd_check_hdrs(
                        al_cdr(Hdrs),
                        Blocks,
                        SeenHdrM,
                        BpendM,
                        PendM,
                        EntrySeed,
                        ThrM,
                        SecM,
                        Step,
                        al_put(NextM, H, al_cdr(Cr)),
                        case al_truthy(Ok) of true -> al_car(Cr); false -> nil end
                    )
                end
            end
    end.

xa_air_opt_kd_all_nil_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not al_null(al_car(Xs))) of
            true -> nil;
            false -> xa_air_opt_kd_all_nil_p(al_cdr(Xs))
        end
    end.

% local
xa_air_opt_kd_nils(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_air_opt_kd_nils(al_cdr(Xs), al_cons(nil, Acc))
    end.

%% Bounded fixed-point driver (up to 9 walks; returns nil conservatively if any header does not reach a
%% verified post-fixed-point across all forward, back, and entry-seed edges).
% local
% -spec xa_air_opt_kd_fp(any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), integer()) -> any().
xa_air_opt_kd_fp(Rpo, Blocks, Blkidx, Rn, Valtbl, PredM, BackM, SpecM, Idom, EntrySeed, HdrInM, SecM, Mod8M, O2SeedP, Step) ->
    Mul0 = case al_truthy(O2SeedP) of
        true -> al_put(#{}, '__seeded__', true);
        false -> #{}
    end,
    St0 = al_vec([#{}, #{}, #{}, #{}, Mod8M, #{}, Mul0, #{}]),
    Wr = xa_air_opt_kd_walk(
        Rpo,
        Blocks,
        Blkidx,
        Rn,
        Valtbl,
        PredM,
        BackM,
        SpecM,
        Idom,
        HdrInM,
        St0,
        #{},
        #{},
        #{},
        #{},
        #{},
        #{},
        #{}
    ),
    case (al_len(BackM) =:= 0) of
        true -> Wr;
        false ->
            InitM = case (EntrySeed =:= nil orelse EntrySeed =:= []) of
                true -> #{};
                false -> al_put(#{}, 0, EntrySeed)
            end,
            Cr = xa_air_opt_kd_check_hdrs(
                maps:keys(BackM),
                Blocks,
                al_nth(4, Wr),
                al_nth(5, Wr),
                al_nth(6, Wr),
                EntrySeed,
                al_nth(7, Wr),
                SecM,
                Step,
                InitM,
                true
            ),
            case al_truthy(al_car(Cr)) of
                true -> Wr;
                false -> case (Step >= 9) of
                    true -> nil;
                    false -> xa_air_opt_kd_fp(
                        Rpo,
                        Blocks,
                        Blkidx,
                        Rn,
                        Valtbl,
                        PredM,
                        BackM,
                        SpecM,
                        Idom,
                        EntrySeed,
                        al_cdr(Cr),
                        SecM,
                        Mod8M,
                        O2SeedP,
                        al_wrap((Step + 1))
                    )
                end
            end
    end.

%% Rewrite instructions of one live block from verified `xa-air-opt-kd-fp` output.
% local
% -spec xa_air_opt_kd_rw_insts(list(), integer(), integer(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_kd_rw_insts(Insts, I, N, RngM, FoldM, DivRwM, Acc, Chg) ->
    case (I >= N) of
        true ->
            case al_truthy(Chg) of
                true -> xa_air_list_to_vec(lists:reverse(Acc));
                false -> nil
            end;
        false ->
            Ins = al_at(Insts, I),
            Dsts = xa_air_inst_dsts(Ins),
            Dn = case ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))) of
                true -> xa_air_v_dst_name(al_car(Dsts));
                false -> nil
            end,
            Opstr = al_str(xa_air_inst_op(Ins)),
            Tv = case (Dn =:= nil orelse Dn =:= []) of
                true -> nil;
                false -> maps:get(Dn, FoldM, nil)
            end,
            Drw = case (Dn =:= nil orelse Dn =:= []) of
                true -> nil;
                false -> maps:get(Dn, DivRwM, nil)
            end,
            Rv = case (Dn =:= nil orelse Dn =:= []) of
                true -> nil;
                false -> maps:get(Dn, RngM, nil)
            end,
            Nins = case (Dn =:= nil orelse Dn =:= []) of
                true -> nil;
                false -> case (not (Tv =:= nil orelse Tv =:= [])) of
                    true -> xa_air_opt_l_b1_fold_inst(
                        Dsts,
                        xa_air_inst_src(Ins),
                        xa_air_inst_attrs(Ins),
                        (Tv =:= '$alien:sym:true')
                    );
                    false -> case (not (Drw =:= nil orelse Drw =:= [])) of
                        true -> xa_air_opt_kd_div_rw(Ins, Opstr, Drw);
                        false -> case ((al_str(xa_air_v_param_type(al_car(Dsts))) =:= "i64") andalso
                            (is_list(Rv) andalso Rv =/= []) andalso
                            (al_car(Rv) == al_cdr(Rv)) andalso
                            al_truthy(xa_air_l_fixnum_fits(al_car(Rv))) andalso
                            (al_truthy(xa_air_opt_kb_int_op_p(Opstr)) orelse (Opstr =:= "l.val.bits")) andalso
                            (not al_truthy(xa_air_opt_kb_const_form_p(Ins, al_car(Rv))))) of
                            true -> xa_air_mk_inst(
                                Dsts,
                                "l.add",
                                [['imm-i', al_car(Rv)], ['imm-i', 0]],
                                xa_air_inst_facts(Ins),
                                xa_air_inst_src(Ins),
                                nil
                            );
                            false -> nil
                        end
                    end
                end
            end,
            xa_air_opt_kd_rw_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                RngM,
                FoldM,
                DivRwM,
                case (is_list(Nins) andalso Nins =/= []) of
                    true -> xa_append_fast(Nins, Acc);
                    false ->
                        al_cons(case (Nins =:= nil orelse Nins =:= []) of
                    true -> Ins;
                    false -> Nins
                end, Acc)
                end,
                case Chg of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (not (Nins =:= nil orelse Nins =:= []))
                end
            )
    end.

% local
xa_air_opt_kd_rw_blks(Rpo, Blocks, LiveM, RngM, FoldM, DivRwM, BlksM, Folded) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> al_cons(BlksM, Folded);
        false ->
            B = al_car(Rpo),
            case (not maps:is_key(B, LiveM)) of
                true -> xa_air_opt_kd_rw_blks(al_cdr(Rpo), Blocks, LiveM, RngM, FoldM, DivRwM, BlksM, Folded);
                false ->
                    Blk0 = al_at(Blocks, B),
                    Blk = case maps:is_key(B, BlksM) of
                        true -> maps:get(B, BlksM, nil);
                        false -> Blk0
                    end,
                    Insts = xa_air_blk_insts(Blk),
                    Ni = xa_air_opt_kd_rw_insts(Insts, 0, al_len(Insts), RngM, FoldM, DivRwM, nil, nil),
                    Term = xa_air_blk_term(Blk),
                    Nterm = xa_air_opt_cfold_term(Term, FoldM),
                    Tchg = (not (Nterm =:= Term)),
                    xa_air_opt_kd_rw_blks(
                        al_cdr(Rpo),
                        Blocks,
                        LiveM,
                        RngM,
                        FoldM,
                        DivRwM,
                        case ((Ni =:= nil orelse Ni =:= []) andalso (not al_truthy(Tchg))) of
                            true -> BlksM;
                            false ->
                                al_put(BlksM, B, xa_air_mk_blk(
                            xa_air_blk_id(Blk),
                            xa_air_blk_name(Blk),
                            xa_air_blk_params(Blk),
                            case (Ni =:= nil orelse Ni =:= []) of
                                true -> Insts;
                                false -> Ni
                            end,
                            Nterm,
                            xa_air_blk_attrs(Blk)
                        ))
                        end,
                        case Folded of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Tchg end
                    )
            end
    end.

%% Public entry: range-aware division narrowing + floor-div sign-adjust folding + branch-refined constant folding.
%% Optional `entry-seed` seeds block 0; when `stamp-hdr-p` is true (post-`uiv2` only), stamps proven header `(range lo hi)`.
xa_air_opt_kd_fn_seeded_ex(Fn, EntrySeed, StampHdrP) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    case ((Nb =:= 0) orelse
        ((not al_truthy(xa_air_opt_kd_has_div_blks(Blocks, 0, Nb))) andalso
            ((EntrySeed =:= nil orelse EntrySeed =:= []) orelse
                (not al_truthy(xa_air_opt_loop_enabled_p(Fn))) orelse
                (Nb > 1024)))) of
        true -> Fn;
        false ->
            Valtbl = xa_air_fn_valtbl(Fn),
            Blkidx = xa_air_fn_blkidx(Fn),
            HasHnd = xa_air_opt_has_handler_p(Blocks, 0, Nb),
            Rr = xa_air_opt_blks_rpo_opt(Blocks, Blkidx, HasHnd),
            Rpo = al_car(Rr),
            Rn = al_cdr(Rr),
            BackM = xa_air_opt_kb_back(Rpo, Blocks, Rn, Blkidx, #{}),
            SpecM = xa_air_opt_kb_spec_scan(Rpo, Blocks, Blkidx, #{}),
            PredM = xa_air_opt_kd_preds(Rpo, Blocks, Blkidx, #{}),
            O2SeedP = case (not (EntrySeed =:= nil orelse EntrySeed =:= [])) of
                true ->
                    case al_truthy(xa_air_opt_loop_enabled_p(Fn)) of
                        true ->
                            (not al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "opt-size")));
                        false -> nil
                    end;
                false -> nil
            end,
            Idom = case (al_truthy(O2SeedP) andalso
                (not al_truthy(HasHnd)) andalso
                (al_len(SpecM) =:= 0) andalso
                (al_len(BackM) > 0) andalso
                (xa_list_len(Rpo) =:= Nb)) of
                true -> al_nth(2, xa_air_opt_blks_pri(Blocks, Blkidx));
                false -> nil
            end,
            Hdr0 = case (EntrySeed =:= nil orelse EntrySeed =:= []) of
                true -> #{};
                false -> al_put(#{}, 0, EntrySeed)
            end,
            Mod8M = case (al_truthy(O2SeedP) andalso (al_len(BackM) > 0)) of
                true -> xa_air_kd_build_mod8_m(Rpo, Blocks, Rn, BackM, Valtbl);
                false -> #{}
            end,
            Wr0 = xa_air_opt_kd_fp(
                Rpo,
                Blocks,
                Blkidx,
                Rn,
                Valtbl,
                PredM,
                BackM,
                SpecM,
                Idom,
                EntrySeed,
                Hdr0,
                nil,
                Mod8M,
                O2SeedP,
                1
            ),
            SecM = case ((not al_truthy(O2SeedP)) orelse (Wr0 =:= nil orelse Wr0 =:= []) orelse (al_len(BackM) =:= 0)) of
                true -> nil;
                false -> xa_air_opt_kd_sec_bounds(Rpo, Blocks, Blkidx, Rn, BackM, SpecM, Idom, EntrySeed, Wr0)
            end,
            Wr = case ((SecM =:= nil orelse SecM =:= []) orelse (al_len(SecM) =:= 0)) of
                true -> Wr0;
                false ->
                    Wr2 = xa_air_opt_kd_fp(
                        Rpo,
                        Blocks,
                        Blkidx,
                        Rn,
                        Valtbl,
                        PredM,
                        BackM,
                        SpecM,
                        Idom,
                        EntrySeed,
                        Hdr0,
                        SecM,
                        Mod8M,
                        O2SeedP,
                        1
                    ),
                    case (Wr2 =:= nil orelse Wr2 =:= []) of
                        true -> Wr0;
                        false -> Wr2
                    end
            end,
            case ((Wr =:= nil orelse Wr =:= []) orelse
                ((EntrySeed =:= nil orelse EntrySeed =:= []) andalso
                    (al_len(al_nth(1, Wr)) =:= 0) andalso
                    (al_len(al_nth(2, Wr)) =:= 0))) of
                true -> Fn;
                false ->
                    Rw = xa_air_opt_kd_rw_blks(
                        Rpo,
                        Blocks,
                        al_nth(3, Wr),
                        al_nth(0, Wr),
                        al_nth(1, Wr),
                        al_nth(2, Wr),
                        case (al_truthy(StampHdrP) andalso (Nb >= 160) andalso (xa_air_r8_cnt_load3(Blocks, 0, Nb, 0) >= 2)) of
                            true -> xa_air_kd_stamp_hdr_rngs(maps:keys(BackM), Blocks, al_nth(4, Wr), #{});
                            false -> #{}
                        end,
                        nil
                    ),
                    case (al_len(al_car(Rw)) =:= 0) of
                        true -> Fn;
                        false -> case al_truthy(al_cdr(Rw)) of
                            true -> xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn_bi(Fn, xa_air_opt_h_merge_blks(Blocks, 0, Nb, al_car(Rw), nil), Blkidx));
                            false -> xa_air_opt_rebuild_fn_bi(Fn, xa_air_opt_h_merge_blks(Blocks, 0, Nb, al_car(Rw), nil), Blkidx)
                        end
                    end
            end
    end.

xa_air_opt_kd_fn_seeded(Fn, EntrySeed) ->
    xa_air_opt_kd_fn_seeded_ex(Fn, EntrySeed, nil).

xa_air_opt_kd_fn(Fn) ->
    xa_air_opt_kd_fn_seeded(Fn, nil).

%% Match constant multipliers `2^k - 1` (`sub`), `2^k + 1` (`add`), or `(2^k - 1) * 8` (`sub8`) for `k in 2..16`.
xa_air_opt_l_mul_k_shape(C) ->
    case ((not is_number(C)) orelse is_float(C) orelse (C =< 2) orelse (C > 524280)) of
        true -> nil;
        false -> case al_truthy(begin
            K = xa_air_opt_pow2_exp((C + 1)),
            ((K >= 2) andalso (K =< 16))
        end) of
            true -> [sub, xa_air_opt_pow2_exp((C + 1))];
            false -> case al_truthy(begin
                K_1 = xa_air_opt_pow2_exp((C - 1)),
                ((K_1 >= 2) andalso (K_1 =< 16))
            end) of
                true -> [add, xa_air_opt_pow2_exp((C - 1))];
                false -> case ((al_mod(C, 8) == 0) andalso
                    al_truthy(begin
                        K_2 = xa_air_opt_pow2_exp((al_div(C, 8) + 1)),
                        ((K_2 >= 2) andalso (K_2 =< 16))
                    end)) of
                    true -> [sub8, xa_air_opt_pow2_exp((al_div(C, 8) + 1))];
                    false -> nil
                end
            end
        end
    end.

%% Match `l.mul` by `2^k +/- 1` or tagged `(l.sar tag0_y 3) * (8 * C)`:
%%   - `C = 2^k - 1`: returns `("l.sub" y k t)` (replaces sar+mul with `(y << k) - y`)
%%   - general `C` fitting signed 32-bit (`|C| > 1`): returns `("l.mul" y C t)` (drops `asr 3` + shrinks imm64 -> imm32!)
%%   - plain `2^k +/- 1`: returns `("l.sub"/"l.add" x k tag0-p)`.
xa_air_opt_l_match_mul_k(Opstr, A0, A1, Ca, Cb, DefM, Tag0M) ->
    case (not (Opstr =:= "l.mul")) of
        true -> nil;
        false ->
            RightP = ((not (Cb =:= nil orelse Cb =:= [])) andalso (Ca =:= nil orelse Ca =:= [])),
            LeftP = ((not (Ca =:= nil orelse Ca =:= [])) andalso (Cb =:= nil orelse Cb =:= [])),
            XOp = case al_truthy(RightP) of
                true -> A0;
                false -> case al_truthy(LeftP) of
                    true -> A1;
                    false -> nil
                end
            end,
            C = case al_truthy(RightP) of
                true -> al_cdr(Cb);
                false -> case al_truthy(LeftP) of
                    true -> al_cdr(Ca);
                    false -> 0
                end
            end,
            Sh = case (XOp =:= nil orelse XOp =:= []) of
                true -> nil;
                false -> xa_air_opt_l_mul_k_shape(C)
            end,
            case ((not (Sh =:= nil orelse Sh =:= [])) andalso (al_car(Sh) =:= sub8)) of
                true -> Dx = case (xa_air_v_op_tag(XOp) =:= var) of
                    true -> maps:get(xa_air_v_op_arg1(XOp), DefM, nil);
                    false -> nil
                end,
                case ((is_list(Dx) andalso Dx =/= []) andalso
                    (al_car(Dx) =:= sar) andalso
                    (al_nth(2, Dx) =:= 3) andalso
                    al_truthy(xa_air_opt_l_op_tag0_p(al_nth(1, Dx), Tag0M))) of
                    true -> ["l.sub", al_nth(1, Dx), al_nth(1, Sh), true];
                    false -> nil
                end;
                false -> case (not (Sh =:= nil orelse Sh =:= [])) of
                    true -> [
                        case (al_car(Sh) =:= sub) of
                            true -> "l.sub";
                            false -> "l.add"
                        end,
                        XOp,
                        al_nth(1, Sh),
                        xa_air_opt_l_op_tag0_p(XOp, Tag0M)
                    ];
                    false -> case ((not (XOp =:= nil orelse XOp =:= [])) andalso
                        is_number(C) andalso
                        (not is_float(C)) andalso
                        (al_mod(C, 8) == 0) andalso
                        al_truthy(begin
                            Q = al_div(C, 8),
                            case (not (Q == 0)) of
                                true ->
                                    case (not (Q == 1)) of
                                        true ->
                                            case (not (Q == -1)) of true -> xa_air_opt_kb_imm32_p(Q); false -> nil end;
                                        false -> nil
                                    end;
                                false -> nil
                            end
                        end)) of
                        true -> Dx_1 = case (xa_air_v_op_tag(XOp) =:= var) of
                            true -> maps:get(xa_air_v_op_arg1(XOp), DefM, nil);
                            false -> nil
                        end,
                        case ((is_list(Dx_1) andalso Dx_1 =/= []) andalso
                            (al_car(Dx_1) =:= sar) andalso
                            (al_nth(2, Dx_1) =:= 3) andalso
                            al_truthy(xa_air_opt_l_op_tag0_p(al_nth(1, Dx_1), Tag0M))) of
                            true -> ["l.mul", al_nth(1, Dx_1), al_div(C, 8), true];
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end
    end.

%% Emit the strength-reduced `l.mul` rewrite matched by `xa-air-opt-l-match-mul-k` and resume `xa-air-opt-l-sr-insts`.
% -spec xa_air_opt_l_sr_mul_k(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_air_opt_l_sr_mul_k(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, Acc, Chg, D0, Dsts, Facts, Isrc, Attrs, Mk) ->
    Nt0 = case al_truthy(al_nth(3, Mk)) of
        true -> al_put(Tag0M, D0, true);
        false -> Tag0M
    end,
    case (al_nth(0, Mk) =:= "l.mul") of
        true ->
            Nins = xa_air_mk_inst(Dsts, "l.mul", [al_nth(1, Mk), ['imm-i', al_nth(2, Mk)]], Facts, Isrc, Attrs),
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Nt0,
                Ci64M,
                Cb1M,
                NotB1M,
                DefM,
                Subst,
                Ext1,
                TmpId,
                xa_air_opt_l_sr_acc(Insts, I, Nins, Acc, Chg, true),
                true
            );
        false ->
            Tr = xa_air_opt_fresh_var("_sr_mk_", TmpId, Valtbl),
            Tv = al_car(Tr),
            I1 = xa_air_mk_inst([[Tv, "i64"]], "l.shl", [al_nth(1, Mk), ['imm-i', al_nth(2, Mk)]], nil, Isrc, nil),
            I2 = xa_air_mk_inst(Dsts, al_nth(0, Mk), [[var, Tv], al_nth(1, Mk)], Facts, Isrc, Attrs),
            Acc0 = case al_truthy(Chg) of
                true -> Acc;
                false -> xa_air_opt_gvn_prefix(Insts, 0, I, nil)
            end,
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Nt0,
                Ci64M,
                Cb1M,
                NotB1M,
                DefM,
                Subst,
                Ext1,
                al_cdr(Tr),
                [I2 | al_cons(I1, Acc0)],
                true
            )
    end.

%% Key string `(type + imm)` when `ins` is a constant `v.broadcast (type vty) (imm-i C)`, else nil.
% local
xa_air_opt_lv_bc_key(Ins) ->
    As = xa_air_inst_args(Ins),
    case ((xa_air_opt_licm_opstr(xa_air_inst_op(Ins)) =:= "v.broadcast") andalso
        (xa_list_len(As) =:= 2) andalso
        al_pairp(al_nth(1, As)) andalso
        (al_car(al_nth(1, As)) =:= 'imm-i') andalso
        al_pairp(xa_air_inst_dsts(Ins))) of
        true -> al_str(As);
        false -> nil
    end.

%% Scan `insts[i..n)` collecting constant `v.broadcast` counts in `cnt`, first instruction in `fst`, and order `ord`.
% local
% -spec xa_air_opt_lv_bc_scan(any(), integer(), integer(), any(), any(), any()) -> any().
xa_air_opt_lv_bc_scan(Insts, I, N, Cnt, Fst, Ord) ->
    case (I >= N) of
        true -> [Cnt, Fst, Ord];
        false ->
            Ins = al_at(Insts, I),
            K = xa_air_opt_lv_bc_key(Ins),
            case (K =:= nil orelse K =:= []) of
                true -> xa_air_opt_lv_bc_scan(Insts, al_wrap((I + 1)), N, Cnt, Fst, Ord);
                false ->
                    xa_air_opt_lv_bc_scan(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        al_put(Cnt, K, al_wrap((case maps:is_key(K, Cnt) of
                            true -> maps:get(K, Cnt, nil);
                            false -> 0
                        end + 1))),
                        case maps:is_key(K, Fst) of
                            true -> Fst;
                            false -> al_put(Fst, K, Ins)
                        end,
                        case maps:is_key(K, Fst) of
                            true -> Ord;
                            false -> al_cons(K, Ord)
                        end
                    )
            end
    end.

%% Pick up to `cap` keys from `ks` not already in `sub` (all if `all-p`, else `count >= 2` or `(imm-i 0)`).
%% Returns `(list hlist sub bm rem-cap)`.
% local
% -spec xa_air_opt_lv_bc_pick(any(), any(), any(), integer(), any(), any(), any(), any()) -> any().
xa_air_opt_lv_bc_pick(Ks, Cnt, Fst, Cap, AllP, Hlist, Sub, Bm) ->
    case ((Ks =:= nil orelse Ks =:= []) orelse (Cap =< 0)) of
        true -> [Hlist, Sub, Bm, Cap];
        false ->
            K = al_car(Ks),
            Ins = maps:get(K, Fst, nil),
            Nm = al_nth(0, al_car(xa_air_inst_dsts(Ins))),
            case ((not maps:is_key(K, Sub)) andalso
                (al_truthy(AllP) orelse
                    (maps:get(K, Cnt, nil) >= 2) orelse
                    (al_nth(1, xa_air_inst_args(Ins)) =:= ['imm-i', 0]))) of
                true ->
                    xa_air_opt_lv_bc_pick(
                        al_cdr(Ks),
                        Cnt,
                        Fst,
                        al_wrap((Cap - 1)),
                        AllP,
                        al_cons(Ins, Hlist),
                        al_put(Sub, K, [var, Nm]),
                        al_put(Bm, ("bc:" ++ Nm), true)
                    );
                false -> xa_air_opt_lv_bc_pick(al_cdr(Ks), Cnt, Fst, Cap, AllP, Hlist, Sub, Bm)
            end
    end.

%% Rewrite block `blk` dropping hoisted constant `v.broadcast`s (`sub`: key -> var) threading rename map `env`: `(blk . env)`.
% local
xa_air_opt_lv_bc_rw(Blk, Sub, Env) ->
    Insts = xa_air_blk_insts(Blk),
    R = xa_air_opt_lv_bc_rw_go(Insts, 0, al_len(Insts), Sub, Env, nil),
    al_cons(xa_air_mk_blk(
    xa_air_blk_id(Blk),
    xa_air_blk_name(Blk),
    xa_air_blk_params(Blk),
    xa_air_list_to_vec(lists:reverse(al_car(R))),
    xa_air_opt_subst_term(xa_air_blk_term(Blk), al_cdr(R)),
    xa_air_blk_attrs(Blk)
), al_cdr(R)).

%% Instruction loop for `xa-air-opt-lv-bc-rw`.
% local
% -spec xa_air_opt_lv_bc_rw_go(any(), integer(), integer(), any(), any(), any()) -> any().
xa_air_opt_lv_bc_rw_go(Insts, I, N, Sub, Env, Acc) ->
    case (I >= N) of
        true -> al_cons(Acc, Env);
        false ->
            Ins = al_at(Insts, I),
            K = xa_air_opt_lv_bc_key(Ins),
            case ((not (K =:= nil orelse K =:= [])) andalso maps:is_key(K, Sub)) of
                true ->
                    xa_air_opt_lv_bc_rw_go(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Sub,
                        al_put(Env, al_nth(0, al_car(xa_air_inst_dsts(Ins))), maps:get(K, Sub, nil)),
                        Acc
                    );
                false ->
                    xa_air_opt_lv_bc_rw_go(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        Sub,
                        Env,
                        al_cons(xa_air_opt_subst_inst(Ins, Env), Acc)
                    )
            end
    end.

%% Hoist up to `cap` constant `v.broadcast` instructions from `vb` (and optional `vbst`) into preheader list `pre-rev`.
%% Repeated and zero constants are hoisted first; remaining capacity fills with single-use constants.
% -spec xa_air_opt_lv_hoist_bc(any(), any(), any(), integer(), any()) -> any().
xa_air_opt_lv_hoist_bc(PreRev, Vb, Vbst, Cap, Bm) ->
    case (Cap =< 0) of
        true -> [PreRev, Vb, Vbst, Bm];
        false ->
            S1 = xa_air_opt_lv_bc_scan(xa_air_blk_insts(Vb), 0, al_len(xa_air_blk_insts(Vb)), #{}, #{}, nil),
            S2 = case (Vbst =:= nil orelse Vbst =:= []) of
                true -> S1;
                false ->
                    xa_air_opt_lv_bc_scan(
                        xa_air_blk_insts(Vbst),
                        0,
                        al_len(xa_air_blk_insts(Vbst)),
                        al_nth(0, S1),
                        al_nth(1, S1),
                        al_nth(2, S1)
                    )
            end,
            Ord = lists:reverse(al_nth(2, S2)),
            case (Ord =:= nil orelse Ord =:= []) of
                true -> [PreRev, Vb, Vbst, Bm];
                false ->
                    P1 = xa_air_opt_lv_bc_pick(Ord, al_nth(0, S2), al_nth(1, S2), Cap, nil, nil, #{}, Bm),
                    Pk = xa_air_opt_lv_bc_pick(
                        Ord,
                        al_nth(0, S2),
                        al_nth(1, S2),
                        al_nth(3, P1),
                        true,
                        al_nth(0, P1),
                        al_nth(1, P1),
                        al_nth(2, P1)
                    ),
                    case al_null(al_nth(0, Pk)) of
                        true -> [PreRev, Vb, Vbst, Bm];
                        false ->
                            R1 = xa_air_opt_lv_bc_rw(Vb, al_nth(1, Pk), #{}),
                            R2 = case (Vbst =:= nil orelse Vbst =:= []) of
                                true -> nil;
                                false -> xa_air_opt_lv_bc_rw(Vbst, al_nth(1, Pk), al_cdr(R1))
                            end,
                            [
                                (al_nth(0, Pk) ++ PreRev),
                                al_car(R1),
                                case (R2 =:= nil orelse R2 =:= []) of
                                    true -> nil;
                                    false -> al_car(R2)
                                end,
                                al_nth(2, Pk)
                            ]
                    end
            end
    end.

%% Try descending broadcast hoist capacities `caps` and return the first `(list pre-rev vb vbst bm)` that passes
%% `xa-air-opt-lv-press-ok-p`, or nil if none fits the register budget.
xa_air_opt_lv_hoist_fit(PreRev, Vb, Vbst, Vh, Bm, Fx, WideP, Multi, Caps) ->
    case (Caps =:= nil orelse Caps =:= []) of
        true -> nil;
        false ->
            Hb = xa_air_opt_lv_hoist_bc(PreRev, Vb, Vbst, al_car(Caps), Bm),
            Vb1 = al_nth(1, Hb),
            Vst1 = al_nth(2, Hb),
            Bm1 = al_nth(3, Hb),
            case al_truthy(xa_air_opt_lv_press_ok_p(
                case (Vst1 =:= nil orelse Vst1 =:= []) of
                    true -> Vb1;
                    false -> Vst1
                end,
                Vh,
                Bm1,
                Fx,
                case WideP of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        maps:is_key("cm", Bm1)
                end,
                Multi,
                case (Vst1 =:= nil orelse Vst1 =:= []) of
                    true -> nil;
                    false -> Vb1
                end
            )) of
                true -> Hb;
                false -> xa_air_opt_lv_hoist_fit(PreRev, Vb, Vbst, Vh, Bm, Fx, WideP, Multi, al_cdr(Caps))
            end
    end.

%% Exact BigInt-safe interval `[lo . hi]` evaluator for an `i32` DAG node under load/invariant bound `B` (`[-B, B-1]`).
% local
xa_air_opt_lv_i32_iv(Nd, B, Ivm) ->
    Tag = al_car(Nd),
    case ((Tag =:= l) orelse (Tag =:= ii32)) of
        true -> al_cons(al_cons((0 - B), (B - 1)), Ivm);
        false -> case (Tag =:= ic) of
            true -> al_cons(al_cons(al_nth(1, Nd), al_nth(1, Nd)), Ivm);
            false -> xa_air_opt_lv_i32_iv_op(Nd, B, Ivm)
        end
    end.

%% Tightened interval for `v.sub` of non-negative `x` minus `fdiv(x, d)` (or `(x - fdiv(x, d1)) - fdiv(x, d2)`).
% local
xa_air_opt_lv_i32_sub_iv(Nx, Ny, A0, A1, B0, B1, Ivm) ->
    Uy = xa_air_opt_lv_i32_unwrap(Ny),
    Ux = xa_air_opt_lv_i32_unwrap(Nx),
    case ((A0 >= 0) andalso
        (al_car(Uy) =:= idv) andalso
        (al_nth(1, Uy) =:= fdiv) andalso
        (al_nth(3, Uy) >= 2) andalso
        al_truthy(xa_air_opt_lv_vt_eq([al_cons(Nx, al_nth(2, Uy))], 0, 4))) of
        true -> al_cons((A0 - al_div(A0, al_nth(3, Uy))), (A1 - al_div(A1, al_nth(3, Uy))));
        false -> case ((A0 >= 0) andalso
            (al_car(Uy) =:= idv) andalso
            (al_nth(1, Uy) =:= fdiv) andalso
            (al_nth(3, Uy) >= 2) andalso
            (al_car(Ux) =:= o) andalso
            (al_nth(1, Ux) =:= "v.sub") andalso
            al_truthy(begin
                Uxy = xa_air_opt_lv_i32_unwrap(al_nth(3, Ux)),
                case (al_car(Uxy) =:= idv) of
                    true ->
                        case (al_nth(1, Uxy) =:= fdiv) of
                            true ->
                                case (al_nth(3, Uxy) >= 2) of
                                    true ->
                                        case (al_car(xa_air_opt_lv_i32_get_iv(al_nth(2, Ux), Ivm)) >= 0) of
                                            true ->
                                                case al_truthy(xa_air_opt_lv_vt_eq([al_cons(al_nth(2, Ux), al_nth(2, Uy))], 0, 4)) of
                                                    true ->
                                                        xa_air_opt_lv_vt_eq([al_cons(al_nth(2, Ux), al_nth(2, Uxy))], 0, 4);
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
            end)) of
            true -> al_cons(0, A1);
            false -> al_cons((A0 - B1), (A1 - B0))
        end
    end.

%% Mutual helper evaluating interval bounds of `'idg`, `'o`, `'ish`, `'idv`, `'isl` nodes.
% local
xa_air_opt_lv_i32_iv_op(Nd, B, Ivm) ->
    Tag = al_car(Nd),
    case (Tag =:= idg) of
        true -> case maps:is_key(al_nth(1, Nd), Ivm) of
            true -> al_cons(maps:get(al_nth(1, Nd), Ivm, nil), Ivm);
            false ->
                R = xa_air_opt_lv_i32_iv(al_nth(2, Nd), B, Ivm),
                case al_truthy(R) of
                    true -> al_cons(al_car(R), al_put(al_cdr(R), al_nth(1, Nd), al_car(R)));
                    false -> nil
                end
        end;
        false -> case (Tag =:= idv) of
            true -> Rx = xa_air_opt_lv_i32_iv(al_nth(2, Nd), B, Ivm),
            D = al_nth(3, Nd),
            K = al_nth(1, Nd),
            case (Rx =:= nil orelse Rx =:= []) of
                true -> nil;
                false ->
                    Lo = al_car(al_car(Rx)),
                    Hi = al_cdr(al_car(Rx)),
                    Iv = case (K =:= fmod) of
                        true -> al_cons(0, (D - 1));
                        false -> case (K =:= fdiv) of
                            true -> al_cons(al_div(Lo, D), al_div(Hi, D));
                            false -> al_cons(case (Lo < 0) of
    true -> (0 - al_div((0 - Lo), D));
    false -> al_div(Lo, D)
end, case (Hi < 0) of
    true -> (0 - al_div((0 - Hi), D));
    false -> al_div(Hi, D)
end)
                        end
                    end,
                    al_cons(Iv, al_put(al_cdr(Rx), ("iv:" ++ al_str(Nd)), Iv))
            end;
            false -> case (Tag =:= ish) of
                true -> Rx_1 = xa_air_opt_lv_i32_iv(al_nth(2, Nd), B, Ivm),
                Sop = al_nth(1, Nd),
                K_1 = al_nth(3, Nd),
                case (Rx_1 =:= nil orelse Rx_1 =:= []) of
                    true -> nil;
                    false ->
                        Lo_1 = al_car(al_car(Rx_1)),
                        Hi_1 = al_cdr(al_car(Rx_1)),
                        P = al_wrap((1 bsl (K_1 band 63))),
                        Iv_1 = case (Sop =:= "v.shl") of
                            true -> al_cons((Lo_1 * P), (Hi_1 * P));
                            false -> case (Sop =:= "v.sar") of
                                true -> al_cons(al_div(Lo_1, P), al_div(Hi_1, P));
                                false -> case (Sop =:= "v.shr63") of
                                    true -> al_cons(0, 1);
                                    false -> case (Lo_1 >= 0) of
                                        true -> al_cons(al_div(Lo_1, P), al_div(Hi_1, P));
                                        false -> nil
                                    end
                                end
                            end
                        end,
                        case ((is_list(Iv_1) andalso Iv_1 =/= []) andalso
                            (al_car(Iv_1) >= -2147483648) andalso
                            (al_cdr(Iv_1) =< 2147483647)) of
                            true -> al_cons(Iv_1, al_put(al_cdr(Rx_1), ("iv:" ++ al_str(Nd)), Iv_1));
                            false -> nil
                        end
                end;
                false -> case (Tag =:= isl) of
                    true -> Ra = xa_air_opt_lv_i32_iv(al_nth(2, Nd), B, Ivm),
                    Rb = case al_truthy(Ra) of
                        true -> xa_air_opt_lv_i32_iv(al_nth(3, Nd), B, al_cdr(Ra));
                        false -> nil
                    end,
                    Rt = case al_truthy(Rb) of
                        true -> xa_air_opt_lv_i32_iv(al_nth(4, Nd), B, al_cdr(Rb));
                        false -> nil
                    end,
                    Rf = case al_truthy(Rt) of
                        true -> xa_air_opt_lv_i32_iv(al_nth(5, Nd), B, al_cdr(Rt));
                        false -> nil
                    end,
                    case (Rf =:= nil orelse Rf =:= []) of
                        true -> nil;
                        false ->
                            al_cons(al_cons(case (al_car(al_car(Rt)) < al_car(al_car(Rf))) of
    true -> al_car(al_car(Rt));
    false -> al_car(al_car(Rf))
end, case (al_cdr(al_car(Rt)) > al_cdr(al_car(Rf))) of
    true -> al_cdr(al_car(Rt));
    false -> al_cdr(al_car(Rf))
end), al_cdr(Rf))
                    end;
                    false -> case (Tag =:= o) of
                        true -> Rx_2 = xa_air_opt_lv_i32_iv(al_nth(2, Nd), B, Ivm),
                        Ry = case al_truthy(Rx_2) of
                            true -> xa_air_opt_lv_i32_iv(al_nth(3, Nd), B, al_cdr(Rx_2));
                            false -> nil
                        end,
                        Vop = al_nth(1, Nd),
                        case (Ry =:= nil orelse Ry =:= []) of
                            true -> nil;
                            false ->
                                A0 = al_car(al_car(Rx_2)),
                                A1 = al_cdr(al_car(Rx_2)),
                                B0 = al_car(al_car(Ry)),
                                B1 = al_cdr(al_car(Ry)),
                                Iv_2 = case (Vop =:= "v.add") of
                                    true -> al_cons((A0 + B0), (A1 + B1));
                                    false -> case (Vop =:= "v.sub") of
                                        true -> xa_air_opt_lv_i32_sub_iv(al_nth(2, Nd), al_nth(3, Nd), A0, A1, B0, B1, al_cdr(Ry));
                                        false -> case (Vop =:= "v.mul") of
                                            true -> P0 = (A0 * B0),
                                            P1 = (A0 * B1),
                                            P2 = (A1 * B0),
                                            P3 = (A1 * B1),
                                            Lo0 = case (P0 < P1) of
                                                true -> P0;
                                                false -> P1
                                            end,
                                            Lo1 = case (P2 < P3) of
                                                true -> P2;
                                                false -> P3
                                            end,
                                            Hi0 = case (P0 > P1) of
                                                true -> P0;
                                                false -> P1
                                            end,
                                            Hi1 = case (P2 > P3) of
                                                true -> P2;
                                                false -> P3
                                            end,
                                            al_cons(case (Lo0 < Lo1) of
    true -> Lo0;
    false -> Lo1
end, case (Hi0 > Hi1) of
    true -> Hi0;
    false -> Hi1
end);
                                            false -> case ((Vop =:= "v.and") andalso
                                                (al_car(al_nth(3, Nd)) =:= ic) andalso
                                                (al_nth(1, al_nth(3, Nd)) >= 0)) of
                                                true -> al_cons(0, al_nth(1, al_nth(3, Nd)));
                                                false -> case ((Vop =:= "v.and") andalso
                                                    (al_car(al_nth(2, Nd)) =:= ic) andalso
                                                    (al_nth(1, al_nth(2, Nd)) >= 0)) of
                                                    true -> al_cons(0, al_nth(1, al_nth(2, Nd)));
                                                    false -> al_cons(-2147483648, 2147483647)
                                                end
                                            end
                                        end
                                    end
                                end,
                                case ((al_car(Iv_2) >= -2147483648) andalso (al_cdr(Iv_2) =< 2147483647)) of
                                    true -> al_cons(Iv_2, al_cdr(Ry));
                                    false -> nil
                                end
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Evaluate intervals of all trees `ts` under bound `b`: returns `ivm` if all fit in `i32`, else nil.
% local
xa_air_opt_lv_i32_iv_all(Ts, B, Ivm) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> Ivm;
        false ->
            R = xa_air_opt_lv_i32_iv(al_car(Ts), B, Ivm),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false -> xa_air_opt_lv_i32_iv_all(al_cdr(Ts), B, al_cdr(R))
            end
    end.

%% Pick the largest safe symmetric input bound `B` from `(2^31, 2^30, 2^22, 2^15, 2^10)` where all trees `ts` never
%% overflow signed `i32`: returns `(list B ivm load-names)` or nil.
xa_air_opt_lv_i32_meta(Ts, Bs, LdsList) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> nil;
        false ->
            Ivm = xa_air_opt_lv_i32_iv_all(Ts, al_car(Bs), #{}),
            case (not (Ivm =:= nil orelse Ivm =:= [])) of
                true -> [al_car(Bs), Ivm, xa_air_opt_lv_i32_lnames(LdsList, nil, #{})];
                false -> xa_air_opt_lv_i32_meta(Ts, al_cdr(Bs), LdsList)
            end
    end.

%% Strip trailing power-of-2 factors from `d`: returns `(tz . d_odd)`.
% local
% -spec xa_air_opt_lv_ctz_div(any(), integer()) -> any().
xa_air_opt_lv_ctz_div(D, Tz) ->
    case ((D < 2) orelse (not (al_mod(D, 2) == 0))) of
        true -> al_cons(Tz, D);
        false -> xa_air_opt_lv_ctz_div(al_div(D, 2), al_wrap((Tz + 1)))
    end.

%% Check whether `(x * M) >>> k` is exact for all `x in [0, hi]` and divisor `d` over shifts `ks`: returns `(k . m)` or nil.
% local
xa_air_opt_lv_find_sdiv(Hi, D, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false ->
            K = al_car(Ks),
            P2 = al_wrap((1 bsl (K band 63))),
            M = al_div((P2 + (D - 1)), D),
            Rem = ((M * D) - P2),
            case (((Hi * M) < 4294967296) andalso ((Hi * Rem) < P2)) of
                true -> al_cons(K, M);
                false -> xa_air_opt_lv_find_sdiv(Hi, D, al_cdr(Ks))
            end
    end.

%% Emit unsigned `floor(x / d)` via `(x * M) >>> k` (or `((x >>> tz) * M) >>> k` for even `d`) when exact on `[0, hi]`.
xa_air_opt_lv_sv_small_div_any(Vx, Hi, D, Vty, Ms, Fx) ->
    Sm = xa_air_opt_lv_sv_small_div(Vx, Hi, D, [12, 16, 20, 24], Vty, Ms, Fx),
    case (not (Sm =:= nil orelse Sm =:= [])) of
        true -> Sm;
        false ->
            Cd = xa_air_opt_lv_ctz_div(D, 0),
            Tz = al_car(Cd),
            Do = al_cdr(Cd),
            Hi2 = case (Tz >= 1) of
                true -> al_div(Hi, al_wrap((1 bsl (Tz band 63))));
                false -> 0
            end,
            Km = case ((Tz >= 1) andalso (Do >= 3)) of
                true -> xa_air_opt_lv_find_sdiv(Hi2, Do, [12, 16, 20, 24]);
                false -> nil
            end,
            case (Km =:= nil orelse Km =:= []) of
                true -> nil;
                false ->
                    Sh = xa_air_opt_loop_emit(Ms, "lv_dt", Vty, "v.shr", [Vx, ['imm-i', Tz]], Fx),
                    Cm = xa_air_opt_lv_sv_ic(al_cdr(Km), Vty, al_cdr(Sh), Fx),
                    Pr = xa_air_opt_loop_emit(al_cdr(Cm), "lv_dm", Vty, "v.mul", [al_car(Sh), al_car(Cm)], Fx),
                    xa_air_opt_loop_emit(al_cdr(Pr), "lv_ds", Vty, "v.shr", [al_car(Pr), ['imm-i', al_car(Km)]], Fx)
            end
    end.

%% Extract `(base . c)` when `nd` unwraps to `(v.add base (ic c))` or `(v.add (ic c) base)`, else nil.
% local
xa_air_opt_lv_i32_split_c(Nd) ->
    U = xa_air_opt_lv_i32_unwrap(Nd),
    case (not ((is_list(U) andalso U =/= []) andalso (al_car(U) =:= o) andalso (al_nth(1, U) =:= "v.add"))) of
        true -> nil;
        false ->
            U2 = xa_air_opt_lv_i32_unwrap(al_nth(2, U)),
            U3 = xa_air_opt_lv_i32_unwrap(al_nth(3, U)),
            case (al_car(U3) =:= ic) of
                true -> al_cons(al_nth(2, U), al_nth(1, U3));
                false -> case (al_car(U2) =:= ic) of
                    true -> al_cons(al_nth(3, U), al_nth(1, U2));
                    false -> nil
                end
            end
    end.

%% Combine `base + c` (dropping `+ 0` and folding nested constant addends within signed `i32`).
% local
xa_air_opt_lv_i32_add_c(Base, C) ->
    Sp = xa_air_opt_lv_i32_split_c(Base),
    case (C == 0) of
        true -> Base;
        false -> case ((is_list(Sp) andalso Sp =/= []) andalso
            ((al_cdr(Sp) + C) >= -2147483648) andalso
            ((al_cdr(Sp) + C) =< 2147483647)) of
            true -> S = (al_cdr(Sp) + C),
            case (S == 0) of
                true -> al_car(Sp);
                false -> [o, "v.add", al_car(Sp), [ic, S]]
            end;
            false -> [o, "v.add", Base, [ic, C]]
        end
    end.

%% Normalize `v.sub x (ic c)` to `v.add x (ic -c)` and float/combine constant addends in `i32` add chains.
xa_air_opt_lv_i32_fold_add(Vop, Nx, Ny) ->
    Ux = xa_air_opt_lv_i32_unwrap(Nx),
    Uy = xa_air_opt_lv_i32_unwrap(Ny),
    case ((Vop =:= "v.sub") andalso (al_car(Uy) =:= ic) andalso (al_nth(1, Uy) > -2147483648)) of
        true -> xa_air_opt_lv_i32_add_c(Nx, (0 - al_nth(1, Uy)));
        false -> case (not (Vop =:= "v.add")) of
            true -> [o, Vop, Nx, Ny];
            false -> case (al_car(Uy) =:= ic) of
                true -> xa_air_opt_lv_i32_add_c(Nx, al_nth(1, Uy));
                false -> case (al_car(Ux) =:= ic) of
                    true -> xa_air_opt_lv_i32_add_c(Ny, al_nth(1, Ux));
                    false -> Sx = xa_air_opt_lv_i32_split_c(Nx),
                    Sy = xa_air_opt_lv_i32_split_c(Ny),
                    case ((is_list(Sx) andalso Sx =/= []) andalso
                        (is_list(Sy) andalso Sy =/= []) andalso
                        ((al_cdr(Sx) + al_cdr(Sy)) >= -2147483648) andalso
                        ((al_cdr(Sx) + al_cdr(Sy)) =< 2147483647)) of
                        true -> xa_air_opt_lv_i32_add_c([o, "v.add", al_car(Sx), al_car(Sy)], (al_cdr(Sx) + al_cdr(Sy)));
                        false -> case (is_list(Sx) andalso Sx =/= []) of
                            true -> xa_air_opt_lv_i32_add_c([o, "v.add", al_car(Sx), Ny], al_cdr(Sx));
                            false -> case (is_list(Sy) andalso Sy =/= []) of
                                true -> xa_air_opt_lv_i32_add_c([o, "v.add", Nx, al_car(Sy)], al_cdr(Sy));
                                false -> [o, Vop, Nx, Ny]
                            end
                        end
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

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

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

