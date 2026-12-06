% [Alien pure view (erlang) | 53 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_opt_lv_idx_ok_p/5, xa_air_opt_lv_loadx_base/8, xa_air_opt_lv_loadx_op/8, xa_air_opt_lv_byte_op/6, xa_air_opt_lv_other_inv_p/6, xa_air_opt_lv_mem_i64_p/2, xa_air_opt_lv_set_nth/5, xa_air_opt_lv_cmp_op_p/1, xa_air_opt_lv_pure_blk_p/1, xa_air_opt_lv_pure_insts_p/3, xa_air_opt_lv_noncold_pure_p/2, xa_air_opt_lv_mem_counts/5, xa_air_opt_lv_mk_vhdr/8, xa_air_opt_lv_pre_range/5, xa_air_opt_lv_chk_len/5, xa_air_opt_lv_step_iv/5, xa_air_opt_lv_beq_inc_p/5, xa_air_opt_lv_match_beq/3, xa_air_opt_lv_emit_beq/5, xa_air_opt_lv_beq_body/10, xa_air_opt_lv_red_vop/1, xa_air_opt_lv_match_red_direct/3, xa_air_opt_lv_find_red_param/6, xa_air_opt_lv_fix_tag_cond_p/3, xa_air_opt_lv_chk61_branch/4, xa_air_opt_lv_match_red_chk61/3, xa_air_opt_lv_trap_blk_p/2, xa_air_opt_lv_find_val_bits/4, xa_air_opt_lv_emit_i64_red/5, xa_air_opt_lv_i64_red_body/11, xa_air_opt_lv_i64_red_exit/9, xa_air_opt_lv_map_vop/2, xa_air_opt_lv_map_leaf/8, xa_air_opt_lv_map_expr/7, xa_air_opt_lv_match_axpy/6, xa_air_opt_lv_find_storex/3, xa_air_opt_lv_find_storex_insts/5, xa_air_opt_lv_match_map/3, xa_air_opt_lv_find_pwf_idx/3, xa_air_opt_lv_pwf_store_ok_p/4, xa_air_opt_lv_body_safe_map_p/2, xa_air_opt_lv_safe_map_insts_p/3, xa_air_opt_lv_expr_vecs/1, xa_air_opt_lv_mat_srcs/9, xa_air_opt_lv_map_wr_chks/5, xa_air_opt_lv_emit_map/5, xa_air_opt_lv_emit_map_build/11, xa_air_opt_lv_map_body/12, xa_air_opt_lv_closed_or_trap_p/5, xa_air_opt_lv_refs_in_or_trap_p/4, xa_air_opt_lv_try_loop/4, xa_air_opt_lv_try_hdrs/4, xa_air_opt_loop_vec_phase/4]).

%% True when indexed memory op scale `isc` and index `idx` access unit-strided lane `u` of stride `sc`:
%% either untagged IV `u` with scale `sc`, or (for 8-byte lanes on a tagged IV) raw tagged bits `X` with scale 1.
% -spec xa_air_opt_lv_idx_ok_p(any(), any(), integer(), any(), any()) -> any().
xa_air_opt_lv_idx_ok_p(Idx, Isc, Sc, Iv, Fx) ->
    case case (Isc =:= Sc) of
        true ->
            xa_air_opt_loop_u_p(Idx, al_at(Iv, 1), al_at(Iv, 2), Fx);
        false -> nil
    end of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Sc =:= 8) of
                true ->
                    case al_truthy(al_at(Iv, 2)) of
                        true ->
                            case (Isc =:= 1) of true -> xa_air_opt_loop_x_p(Idx, al_at(Iv, 1), true, Fx); false -> nil end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% True when `op` is a `l.loadx` reading a contiguous unit-indexed element of type `ety`, scale `sc`, offset `off`
%% from an invariant vector/string with kind `kind`, using the loop's IV. Returns the base operand or nil.
% -spec xa_air_opt_lv_loadx_base(any(), any(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_air_opt_lv_loadx_base(Ins, Ety, Sc, Off, Kind, Lp, Iv, Fx) ->
    Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    case ((Op =:= "l.loadx") andalso
        (xa_list_len(Args) =:= 5) andalso
        al_pairp(al_nth(0, Args)) andalso
        (al_car(al_nth(0, Args)) =:= 'imm-type') andalso
        (al_str(al_nth(1, al_nth(0, Args))) =:= Ety) andalso
        (xa_air_opt_loop_imm(al_nth(4, Args)) =:= Off) andalso
        al_truthy(xa_air_opt_lv_idx_ok_p(al_nth(2, Args), xa_air_opt_loop_imm(al_nth(3, Args)), Sc, Iv, Fx)) andalso
        al_truthy(xa_air_opt_licm_var_p(al_nth(1, Args))) andalso
        al_truthy(xa_air_opt_loop_kind_p(xa_air_opt_licm_facts_of(al_nth(1, al_nth(1, Args)), al_at(Fx, 2)), Kind)) andalso
        al_truthy(xa_air_opt_loop_inv_p(al_nth(1, Args), Lp, Fx))) of
        true -> al_nth(1, Args);
        false -> nil
    end.

%% True when operand `a` is `(l.loadx ...)` matching `xa-air-opt-lv-loadx-base`; returns base operand or nil.
% -spec xa_air_opt_lv_loadx_op(any(), any(), integer(), integer(), any(), any(), any(), any()) -> any().
xa_air_opt_lv_loadx_op(A, Ety, Sc, Off, Kind, Lp, Iv, Fx) ->
    Ins = case al_truthy(xa_air_opt_licm_var_p(A)) of
        true -> xa_air_opt_loop_def(al_nth(1, A), Fx);
        false -> nil
    end,
    case (Ins =:= nil orelse Ins =:= []) of
        true -> nil;
        false -> xa_air_opt_lv_loadx_base(Ins, Ety, Sc, Off, Kind, Lp, Iv, Fx)
    end.

%% True when `a` is an `i64` zero-extension of a contiguous `i8` load from `kind` at offset `off`: returns (base . nil)
%% for untagged `(l.zext i64 b)` or (base . t) for tagged `(l.shl (l.zext i64 b) 3)`, else nil.
% -spec xa_air_opt_lv_byte_op(any(), any(), integer(), any(), any(), any()) -> any().
xa_air_opt_lv_byte_op(A, Kind, Off, Lp, Iv, Fx) ->
    Op = xa_air_opt_loop_def_op(A, Fx),
    Args = xa_air_opt_loop_def_args(A, Fx),
    case ((Op =:= "l.zext") andalso (xa_list_len(Args) =:= 2)) of
        true -> B = xa_air_opt_lv_loadx_op(al_nth(1, Args), "i8", 1, Off, Kind, Lp, Iv, Fx),
        case (B =:= nil orelse B =:= []) of
            true -> nil;
            false -> [B]
        end;
        false -> case ((Op =:= "l.shl") andalso
            (xa_list_len(Args) =:= 2) andalso
            (xa_air_opt_loop_imm(al_nth(1, Args)) =:= 3)) of
            true -> Z = al_nth(0, Args),
            Za = case (xa_air_opt_loop_def_op(Z, Fx) =:= "l.zext") of
                true -> xa_air_opt_loop_def_args(Z, Fx);
                false -> nil
            end,
            B_1 = case ((is_list(Za) andalso Za =/= []) andalso (xa_list_len(Za) =:= 2)) of
                true -> xa_air_opt_lv_loadx_op(al_nth(1, Za), "i8", 1, Off, Kind, Lp, Iv, Fx);
                false -> nil
            end,
            case (B_1 =:= nil orelse B_1 =:= []) of
                true -> nil;
                false -> al_cons(B_1, true)
            end;
            false -> nil
        end
    end.

%% Checks that every header parameter of `lp` other than `pidx` and the allowed varying indices `ok-idxs` is loop
%% invariant (passed back unchanged by the latch).
% -spec xa_air_opt_lv_other_inv_p(any(), integer(), any(), any(), any(), any()) -> any().
xa_air_opt_lv_other_inv_p(Hps, K, Pidx, OkIdxs, Lp, Fx) ->
    case (Hps =:= nil orelse Hps =:= []) of
        true -> true;
        false -> case ((K =:= Pidx) orelse
            al_truthy(xa_air_opt_lv_mem_i64_p(K, OkIdxs)) orelse
            (al_nth(K, al_at(Lp, 6)) =:= [var, al_nth(0, al_car(Hps))])) of
            true -> xa_air_opt_lv_other_inv_p(al_cdr(Hps), al_wrap((K + 1)), Pidx, OkIdxs, Lp, Fx);
            false -> nil
        end
    end.

%% True when integer `x` appears in list `xs`.
% -spec xa_air_opt_lv_mem_i64_p(integer(), any()) -> any().
xa_air_opt_lv_mem_i64_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (X =:= al_car(Xs)) of
            true -> true;
            false -> xa_air_opt_lv_mem_i64_p(X, al_cdr(Xs))
        end
    end.

%% Replaces element at index `idx` of list `xs` with `val`.
% -spec xa_air_opt_lv_set_nth(any(), integer(), any(), integer(), any()) -> any().
xa_air_opt_lv_set_nth(Xs, Idx, Val, K, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_opt_lv_set_nth(
                al_cdr(Xs),
                Idx,
                Val,
                al_wrap((K + 1)),
                al_cons(case (K =:= Idx) of
                    true -> Val;
                    false -> al_car(Xs)
                end, Acc)
            )
    end.

%% True when `op` is a pure integer/unsigned comparison producing `b1`.
xa_air_opt_lv_cmp_op_p(Op) ->
    ((Op =:= "l.eq") orelse
        (Op =:= "l.ne") orelse
        (Op =:= "l.lt") orelse
        (Op =:= "l.le") orelse
        (Op =:= "l.gt") orelse
        (Op =:= "l.ge") orelse
        (Op =:= "l.ult") orelse
        (Op =:= "l.ule") orelse
        (Op =:= "l.ugt") orelse
        (Op =:= "l.uge")).

%% True when a block contains no calls, allocs, stores, or region/sync ops (pure reads/ALU/comparisons only).
xa_air_opt_lv_pure_blk_p(Blk) ->
    xa_air_opt_lv_pure_insts_p(xa_air_blk_insts(Blk), 0, al_len(xa_air_blk_insts(Blk))).

%% Tail-recursive instruction scan for xa-air-opt-lv-pure-blk-p.
% -spec xa_air_opt_lv_pure_insts_p(any(), integer(), integer()) -> any().
xa_air_opt_lv_pure_insts_p(Insts, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(al_at(Insts, I))),
            case ((xa_air_opt_licm_op_class(Op) =:= pure) orelse
                al_truthy(xa_air_opt_lv_cmp_op_p(Op)) orelse
                (Op =:= "l.load") orelse
                (Op =:= "l.loadx") orelse
                (Op =:= "l.mul.ovf")) of
                true -> xa_air_opt_lv_pure_insts_p(Insts, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% True when every non-cold block in `bids` is pure (no calls, allocs, stores, or region/sync ops).
xa_air_opt_lv_noncold_pure_p(Bids, Blocks) ->
    case (Bids =:= nil orelse Bids =:= []) of
        true -> true;
        false ->
            Blk = al_at(Blocks, al_car(Bids)),
            case (al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(Blk), "cold")) orelse
                al_truthy(xa_air_opt_lv_pure_blk_p(Blk))) of
                true -> xa_air_opt_lv_noncold_pure_p(al_cdr(Bids), Blocks);
                false -> nil
            end
    end.

%% Counts `l.loadx` and `l.storex` instructions in `blk`: returns `(nloads . nstores)`.
% -spec xa_air_opt_lv_mem_counts(any(), integer(), integer(), integer(), integer()) -> any().
xa_air_opt_lv_mem_counts(Insts, I, N, Nl, Ns) ->
    case (I >= N) of
        true -> al_cons(Nl, Ns);
        false ->
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(al_at(Insts, I))),
            xa_air_opt_lv_mem_counts(
                Insts,
                al_wrap((I + 1)),
                N,
                case (Op =:= "l.loadx") of
                    true -> al_wrap((Nl + 1));
                    false -> Nl
                end,
                case (Op =:= "l.storex") of
                    true -> al_wrap((Ns + 1));
                    false -> Ns
                end
            )
    end.

%% Builds the common vector loop header block `vhdr`: params copied from `H` (plus `extra-ps`), tests `X <= lim_v`,
%% branches to `vbody` or `exit-ref`. Returns `(vhdr-blk vhdr-name h-vars extra-vars xv taken)`.
xa_air_opt_lv_mk_vhdr(Lp, Iv, Fx, LimV, ExtraPs, VbodyName, ExitRefFn, Taken) ->
    Hps = xa_air_blk_params(al_at(al_at(Fx, 0), al_at(Lp, 0))),
    Vn = xa_air_opt_loop_fresh_blk(al_at(Lp, 5), "_vec", 0, al_at(Fx, 1), Taken),
    R = xa_air_opt_loop_name_vals(Hps, Fx, #{}, al_put(Taken, Vn, true)),
    Vps = xa_air_opt_loop_ren_params(Hps, al_car(R), nil),
    Hvars = xa_air_opt_loop_param_vars(Vps, nil),
    Evars = xa_air_opt_loop_param_vars(ExtraPs, nil),
    Ms0 = xa_air_opt_loop_ms(al_cdr(R)),
    Ivop = al_nth(al_at(Iv, 0), Hvars),
    Xv = case al_truthy(al_at(Iv, 2)) of
        true -> xa_air_opt_loop_emit(Ms0, "lv_vx", "i64", "l.val.bits", [Ivop], Fx);
        false -> al_cons(Ivop, Ms0)
    end,
    Cv = xa_air_opt_loop_emit(al_cdr(Xv), "lv_vc", "b1", "l.le", [al_car(Xv), LimV], Fx),
    Eref = case is_list(ExitRefFn) of
        true -> ['blk-ref', ExitRefFn, (Hvars ++ Evars)];
        false -> ['blk-ref', al_at(Lp, 5), Hvars]
    end,
    Term = xa_air_mk_term("br", [al_car(Cv), ['blk-ref', VbodyName, nil], Eref], nil, nil),
    Blk = xa_air_mk_blk(
        -1,
        Vn,
        (Vps ++ ExtraPs),
        xa_air_list_to_vec(lists:reverse(al_at(al_cdr(Cv), 0))),
        Term,
        ["loop-header"]
    ),
    [Blk, Vn, Hvars, Evars, al_car(Xv), al_at(al_cdr(Cv), 1)].

%% Emits the common vector preheader range checks (`b0 >= 0`, `lim_v = L - W*step`, `lim_v < L`, `b0 <= lim_v`,
%% `L + step > L`, and `u_hi = untag(L - 1)`): returns `#(conds lim_v ml uhi ms)` or nil.
% -spec xa_air_opt_lv_pre_range(any(), any(), any(), any(), integer()) -> any().
xa_air_opt_lv_pre_range(Lp, Iv, Fx, Dk, W) ->
    Am = al_at(Dk, 2),
    Pval = al_at(Iv, 2),
    Step = al_at(Iv, 5),
    Wstep = al_wrap((W * Step)),
    B0 = xa_air_opt_loop_b0(Iv, Dk, xa_air_opt_loop_ms(al_at(Dk, 3)), Fx),
    Ml = xa_air_opt_loop_mat(al_at(Iv, 4), Lp, Fx, Am, al_cdr(B0), 0),
    case (Ml =:= nil orelse Ml =:= []) of
        true -> nil;
        false ->
            C1 = xa_air_opt_loop_emit(al_cdr(Ml), "lv_nn", "b1", "l.ge", [al_car(B0), ['imm-i', 0]], Fx),
            Limv = xa_air_opt_loop_emit(al_cdr(C1), "lv_vl", "i64", "l.sub", [al_car(Ml), ['imm-i', Wstep]], Fx),
            C2 = xa_air_opt_loop_emit(al_cdr(Limv), "lv_vw", "b1", "l.lt", [al_car(Limv), al_car(Ml)], Fx),
            C3 = xa_air_opt_loop_emit(al_cdr(C2), "lv_vt", "b1", "l.le", [al_car(B0), al_car(Limv)], Fx),
            Lc = xa_air_opt_loop_emit(al_cdr(C3), "lv_lc", "i64", "l.add", [al_car(Ml), ['imm-i', Step]], Fx),
            C4 = xa_air_opt_loop_emit(al_cdr(Lc), "lv_nw", "b1", "l.gt", [al_car(Lc), al_car(Ml)], Fx),
            Lm1 = xa_air_opt_loop_emit(al_cdr(C4), "lv_m1", "i64", "l.sub", [al_car(Ml), ['imm-i', 1]], Fx),
            Uhi = case al_truthy(Pval) of
                true -> xa_air_opt_loop_emit(al_cdr(Lm1), "lv_uh", "i64", "l.sar", [al_car(Lm1), ['imm-i', 3]], Fx);
                false -> Lm1
            end,
            al_vec([
                [al_car(C1), al_car(C2), al_car(C3), al_car(C4)],
                al_car(Limv),
                al_car(Ml),
                al_car(Uhi),
                al_cdr(Uhi)
            ])
    end.

%% Emits a bounds check `uhi < len(v)` for vector/string `v` (length offset `loff`: 3 for pvec, 6 for string):
%% returns `(cond . state)`.
% -spec xa_air_opt_lv_chk_len(any(), integer(), any(), any(), any()) -> any().
xa_air_opt_lv_chk_len(V, Loff, Uhi, Ms, Fx) ->
    Ln = xa_air_opt_loop_emit(Ms, "lv_ln", "i64", "l.load", [['imm-type', "i64"], V, ['imm-i', Loff]], Fx),
    xa_air_opt_loop_emit(al_cdr(Ln), "lv_bl", "b1", "l.lt", [Uhi, al_car(Ln)], Fx).

%% Emits the vector IV advance `i_v + w*step` (re-tagged if `pval`): returns `(iv-next . state)`.
% -spec xa_air_opt_lv_step_iv(any(), any(), integer(), any(), any()) -> any().
xa_air_opt_lv_step_iv(Xv, Iv, W, Ms, Fx) ->
    Xn = xa_air_opt_loop_emit(Ms, "lv_vn", "i64", "l.add", [Xv, ['imm-i', al_wrap((W * al_at(Iv, 5)))]], Fx),
    case al_truthy(al_at(Iv, 2)) of
        true -> xa_air_opt_loop_emit(al_cdr(Xn), "lv_vf", "val", "l.fix.word", [al_car(Xn)], Fx);
        false -> Xn
    end.

%% Matches an accumulator increment block `iblk`: computes `acc + step` (8 for tagged `val`, 1 for `i64`) and jumps
%% to `jname` with that single result. Returns `acc-val-p` (t or nil) or 'no.
xa_air_opt_lv_beq_inc_p(Iblk, Jname, AccNm, AccVal, Fx) ->
    Term = xa_air_blk_term(Iblk),
    Args = case (Term =:= nil orelse Term =:= []) of
        true -> nil;
        false -> xa_air_term_args(Term)
    end,
    case (not (al_truthy(xa_air_opt_lv_pure_blk_p(Iblk)) andalso
        (not (Term =:= nil orelse Term =:= [])) andalso
        (xa_air_opt_licm_opstr(xa_air_term_op(Term)) =:= "jump") andalso
        (xa_list_len(Args) =:= 1) andalso
        (al_nth(1, al_car(Args)) =:= Jname) andalso
        (xa_list_len(al_nth(2, al_car(Args))) =:= 1))) of
        true -> nil;
        false ->
            V = al_car(al_nth(2, al_car(Args))),
            St = xa_air_opt_loop_plain_step(V, AccNm, AccVal, Fx),
            (St =:= case al_truthy(AccVal) of
    true -> 8;
    false -> 1
end)
    end.

%% Recognizes a 16-wide byte-equal-count loop: returns `#(src tgt tagged-cmp off loff acc-idx acc-val)` or nil.
xa_air_opt_lv_match_beq(Lp, Iv, Fx) ->
    Blocks = al_at(Fx, 0),
    Blkidx = al_at(Fx, 1),
    Bids = al_at(Lp, 2),
    Tbid = maps:get(al_nth(1, al_at(Iv, 6)), Blkidx, nil),
    Tblk = case is_number(Tbid) of
        true -> al_at(Blocks, Tbid);
        false -> nil
    end,
    Tterm = case (Tblk =:= nil orelse Tblk =:= []) of
        true -> nil;
        false -> xa_air_blk_term(Tblk)
    end,
    Targs = case (Tterm =:= nil orelse Tterm =:= []) of
        true -> nil;
        false -> xa_air_term_args(Tterm)
    end,
    case (not ((xa_list_len(Bids) =:= 4) andalso
        (not (Tblk =:= nil orelse Tblk =:= [])) andalso
        al_truthy(xa_air_opt_lv_pure_blk_p(Tblk)) andalso
        (xa_air_opt_lv_mem_counts(xa_air_blk_insts(Tblk), 0, al_len(xa_air_blk_insts(Tblk)), 0, 0) =:= al_cons(1, 0)) andalso
        (not (Tterm =:= nil orelse Tterm =:= [])) andalso
        (xa_air_opt_licm_opstr(xa_air_term_op(Tterm)) =:= "br") andalso
        (xa_list_len(Targs) =:= 3) andalso
        (xa_air_opt_loop_def_op(al_nth(0, Targs), Fx) =:= "l.eq"))) of
        true -> nil;
        false ->
            Eqa = xa_air_opt_loop_def_args(al_nth(0, Targs), Fx),
            B0 = xa_air_opt_lv_byte_op(al_nth(0, Eqa), "u8-vec", 11, Lp, Iv, Fx),
            B1 = case (B0 =:= nil orelse B0 =:= []) of
                true -> xa_air_opt_lv_byte_op(al_nth(0, Eqa), "string", 14, Lp, Iv, Fx);
                false -> nil
            end,
            B2 = case ((B0 =:= nil orelse B0 =:= []) andalso (B1 =:= nil orelse B1 =:= [])) of
                true -> xa_air_opt_lv_byte_op(al_nth(1, Eqa), "u8-vec", 11, Lp, Iv, Fx);
                false -> nil
            end,
            B3 = case ((B0 =:= nil orelse B0 =:= []) andalso
                (B1 =:= nil orelse B1 =:= []) andalso
                (B2 =:= nil orelse B2 =:= [])) of
                true -> xa_air_opt_lv_byte_op(al_nth(1, Eqa), "string", 14, Lp, Iv, Fx);
                false -> nil
            end,
            Bt = case (not (B0 =:= nil orelse B0 =:= [])) of
                true -> B0;
                false -> case (not (B1 =:= nil orelse B1 =:= [])) of
                    true -> B1;
                    false -> case (not (B2 =:= nil orelse B2 =:= [])) of
                        true -> B2;
                        false -> B3
                    end
                end
            end,
            StrP = ((not (B1 =:= nil orelse B1 =:= [])) orelse (not (B3 =:= nil orelse B3 =:= []))),
            Tgt = case ((not (B0 =:= nil orelse B0 =:= [])) orelse (not (B1 =:= nil orelse B1 =:= []))) of
                true -> al_nth(1, Eqa);
                false -> al_nth(0, Eqa)
            end,
            Inm = al_nth(1, al_nth(1, Targs)),
            Jnm = al_nth(1, al_nth(2, Targs)),
            Jargs = al_nth(2, al_nth(2, Targs)),
            Ibid = maps:get(Inm, Blkidx, nil),
            Jbid = maps:get(Jnm, Blkidx, nil),
            Jblk = case is_number(Jbid) of
                true -> al_at(Blocks, Jbid);
                false -> nil
            end,
            Jps = case (Jblk =:= nil orelse Jblk =:= []) of
                true -> nil;
                false -> xa_air_blk_params(Jblk)
            end,
            Hps = xa_air_blk_params(al_at(Blocks, al_at(Lp, 0))),
            case (not ((not (Bt =:= nil orelse Bt =:= [])) andalso
                al_truthy(xa_air_opt_loop_inv_i64_p(Tgt, Lp, Fx)) andalso
                is_number(Ibid) andalso
                is_number(Jbid) andalso
                (Jbid =:= al_at(Lp, 3)) andalso
                (xa_list_len(Jps) =:= 1) andalso
                (al_len(xa_air_blk_insts(Jblk)) =:= 0) andalso
                (xa_list_len(Jargs) =:= 1) andalso
                al_truthy(xa_air_opt_licm_var_p(al_car(Jargs))))) of
                true -> nil;
                false ->
                    Anm = al_nth(1, al_car(Jargs)),
                    Aidx = xa_air_opt_loop_param_idx(Hps, Anm, 0),
                    Aty = case (Aidx >= 0) of
                        true -> al_nth(1, al_nth(Aidx, Hps));
                        false -> nil
                    end,
                    Aval = (Aty =:= "val"),
                    case ((Aidx >= 0) andalso
                        (not (Aidx =:= al_at(Iv, 0))) andalso
                        ((Aty =:= "i64") orelse
                            (al_truthy(Aval) andalso al_truthy(xa_air_opt_loop_fix_param_p(Anm, Lp, Fx)))) andalso
                        (al_nth(Aidx, al_at(Lp, 6)) =:= [var, al_nth(0, al_car(Jps))]) andalso
                        al_truthy(xa_air_opt_lv_other_inv_p(Hps, 0, al_at(Iv, 0), [Aidx], Lp, Fx)) andalso
                        al_truthy(xa_air_opt_lv_beq_inc_p(al_at(Blocks, Ibid), Jnm, Anm, Aval, Fx))) of
                        true ->
                            al_vec([
                                al_car(Bt),
                                Tgt,
                                al_cdr(Bt),
                                case al_truthy(StrP) of
                                    true -> 14;
                                    false -> 11
                                end,
                                case al_truthy(StrP) of
                                    true -> 6;
                                    false -> 3
                                end,
                                Aidx,
                                Aval
                            ]);
                        false -> nil
                    end
            end
    end.

%% Emits the 16-wide `v16i8` byte-equal-count loop in front of `lp`: returns `(new-fn . vhdr-name)` or nil.
xa_air_opt_lv_emit_beq(Fn, Fx, Lp, Iv, Spec) ->
    Dk = xa_air_opt_loop_disp(Lp, Fx, #{}),
    Am = al_at(Dk, 2),
    Pr = xa_air_opt_lv_pre_range(Lp, Iv, Fx, Dk, 16),
    Msrc = case (Pr =:= nil orelse Pr =:= []) of
        true -> nil;
        false -> xa_air_opt_loop_mat(al_at(Spec, 0), Lp, Fx, Am, al_at(Pr, 4), 0)
    end,
    Mtgt = case (Msrc =:= nil orelse Msrc =:= []) of
        true -> nil;
        false -> xa_air_opt_loop_mat(al_at(Spec, 1), Lp, Fx, Am, al_cdr(Msrc), 0)
    end,
    case (Mtgt =:= nil orelse Mtgt =:= []) of
        true -> nil;
        false ->
            Tlow = case al_truthy(al_at(Spec, 2)) of
                true -> xa_air_opt_loop_emit(al_cdr(Mtgt), "lv_tl", "i64", "l.and", [al_car(Mtgt), ['imm-i', 7]], Fx);
                false -> al_cons(nil, al_cdr(Mtgt))
            end,
            Ctag = case al_truthy(al_at(Spec, 2)) of
                true -> xa_air_opt_loop_emit(al_cdr(Tlow), "lv_tf", "b1", "l.eq", [al_car(Tlow), ['imm-i', 0]], Fx);
                false -> al_cons(nil, al_cdr(Tlow))
            end,
            Tgu = case al_truthy(al_at(Spec, 2)) of
                true -> xa_air_opt_loop_emit(al_cdr(Ctag), "lv_tu", "i64", "l.sar", [al_car(Mtgt), ['imm-i', 3]], Fx);
                false -> Mtgt
            end,
            Ct = xa_air_opt_loop_emit(al_cdr(Tgu), "lv_tb", "b1", "l.ult", [al_car(Tgu), ['imm-i', 256]], Fx),
            Cl = xa_air_opt_lv_chk_len(al_car(Msrc), al_at(Spec, 4), al_at(Pr, 3), al_cdr(Ct), Fx),
            Vt = xa_air_opt_loop_emit(
                al_cdr(Cl),
                "lv_vt",
                [vec, "i8", 16],
                "v.broadcast",
                [['imm-type', [vec, "i8", 16]], al_car(Tgu)],
                Fx
            ),
            Cs0 = [al_car(Ct) | al_cons(al_car(Cl), al_at(Pr, 0))],
            Cs = case al_truthy(al_at(Spec, 2)) of
                true -> al_cons(al_car(Ctag), Cs0);
                false -> Cs0
            end,
            All = xa_air_opt_loop_all(Cs, al_cdr(Vt), Fx),
            VbNm = xa_air_opt_loop_fresh_blk(al_at(Lp, 5), "_vb", 0, al_at(Fx, 1), al_at(al_cdr(All), 1)),
            Vh = xa_air_opt_lv_mk_vhdr(
                Lp,
                Iv,
                Fx,
                al_at(Pr, 1),
                nil,
                VbNm,
                nil,
                al_put(al_at(al_cdr(All), 1), VbNm, true)
            ),
            Vbody = xa_air_opt_lv_beq_body(
                VbNm,
                al_nth(1, Vh),
                al_nth(2, Vh),
                al_nth(4, Vh),
                al_car(Msrc),
                al_car(Vt),
                Iv,
                Spec,
                Fx,
                al_nth(5, Vh)
            ),
            Dps = xa_air_opt_loop_param_vars(al_at(Dk, 1), nil),
            Dterm = xa_air_mk_term(
                "br",
                [al_car(All), ['blk-ref', al_nth(1, Vh), Dps], ['blk-ref', al_at(Lp, 5), Dps]],
                nil,
                nil
            ),
            Dblk = xa_air_opt_loop_disp_blk(Dk, al_cdr(All), Dterm),
            al_cons(xa_air_opt_loop_assemble(Fn, Fx, Lp, #{}, [Dblk, al_nth(0, Vh), Vbody], al_at(Dk, 0)), al_nth(1, Vh))
    end.

%% Builds the 16-wide `v16i8` loop body block for byte-equal-count.
xa_air_opt_lv_beq_body(VbNm, VhNm, Hvars, Xv, Msrc, Vt, Iv, Spec, Fx, Taken) ->
    Ms0 = xa_air_opt_loop_ms(Taken),
    U = case al_truthy(al_at(Iv, 2)) of
        true -> xa_air_opt_loop_emit(Ms0, "lv_vu", "i64", "l.sar", [Xv, ['imm-i', 3]], Fx);
        false -> al_cons(Xv, Ms0)
    end,
    Off = xa_air_opt_loop_emit(al_cdr(U), "lv_vo", "i64", "l.add", [al_car(U), ['imm-i', al_at(Spec, 3)]], Fx),
    Ld = xa_air_opt_loop_emit(
        al_cdr(Off),
        "lv_vl",
        [vec, "i8", 16],
        "v.load",
        [['imm-type', [vec, "i8", 16]], Msrc, al_car(Off)],
        Fx
    ),
    Eq = xa_air_opt_loop_emit(al_cdr(Ld), "lv_ve", [vec, "i8", 16], "v.cmpeq", [al_car(Ld), Vt], Fx),
    Mk = xa_air_opt_loop_emit(
        al_cdr(Eq),
        "lv_vm",
        "i64",
        "v.movemask",
        [['imm-type', [vec, "i8", 16]], al_car(Eq)],
        Fx
    ),
    Pc = xa_air_opt_loop_emit(al_cdr(Mk), "lv_vp", "i64", "l.popcnt", [al_car(Mk)], Fx),
    Aidx = al_at(Spec, 5),
    Av = al_nth(Aidx, Hvars),
    An = case al_truthy(al_at(Spec, 6)) of
        true ->
            P8 = xa_air_opt_loop_emit(al_cdr(Pc), "lv_p8", "i64", "l.shl", [al_car(Pc), ['imm-i', 3]], Fx),
            Ab = xa_air_opt_loop_emit(al_cdr(P8), "lv_ab", "i64", "l.val.bits", [Av], Fx),
            As = xa_air_opt_loop_emit(al_cdr(Ab), "lv_as", "i64", "l.add", [al_car(Ab), al_car(P8)], Fx),
            xa_air_opt_loop_emit(al_cdr(As), "lv_af", "val", "l.fix.word", [al_car(As)], Fx);
        false -> xa_air_opt_loop_emit(al_cdr(Pc), "lv_as", "i64", "l.add", [Av, al_car(Pc)], Fx)
    end,
    In = xa_air_opt_lv_step_iv(Xv, Iv, 16, al_cdr(An), Fx),
    Args1 = xa_air_opt_lv_set_nth(Hvars, al_at(Iv, 0), al_car(In), 0, nil),
    Args2 = xa_air_opt_lv_set_nth(Args1, Aidx, al_car(An), 0, nil),
    xa_air_mk_blk(
        -1,
        VbNm,
        nil,
        xa_air_list_to_vec(lists:reverse(al_at(al_cdr(In), 0))),
        xa_air_opt_loop_jump(['blk-ref', VhNm, Args2]),
        nil
    ).

%% Maps scalar `i64` reduction op to its SIMD vector op, or nil.
xa_air_opt_lv_red_vop(Op) ->
    case (Op =:= "l.add") of
        true -> "v.add";
        false -> case (Op =:= "l.xor") of
            true -> "v.xor";
            false -> case (Op =:= "l.and") of
                true -> "v.and";
                false -> case (Op =:= "l.or") of
                    true -> "v.or";
                    false -> nil
                end
            end
        end
    end.

%% Matches `acc OP elem` (or `elem OP acc`) for a direct reduction where `elem` is either `ld` (`i64`) or
%% `(l.shl ld 3)` (tagged `val`): returns `(rop src acc-idx acc-val)` or nil.
xa_air_opt_lv_match_red_direct(Lp, Iv, Fx) ->
    Blocks = al_at(Fx, 0),
    Bids = al_at(Lp, 2),
    Tbid = maps:get(al_nth(1, al_at(Iv, 6)), al_at(Fx, 1), nil),
    Tblk = case is_number(Tbid) of
        true -> al_at(Blocks, Tbid);
        false -> nil
    end,
    Hps = xa_air_blk_params(al_at(Blocks, al_at(Lp, 0))),
    case (not ((xa_list_len(Bids) =:= 2) andalso
        is_number(Tbid) andalso
        (Tbid =:= al_at(Lp, 3)) andalso
        al_truthy(xa_air_opt_lv_pure_blk_p(Tblk)) andalso
        (xa_air_opt_lv_mem_counts(xa_air_blk_insts(Tblk), 0, al_len(xa_air_blk_insts(Tblk)), 0, 0) =:= al_cons(1, 0)))) of
        true -> nil;
        false -> xa_air_opt_lv_find_red_param(Hps, 0, Lp, Iv, Fx, nil)
    end.

%% Finds the unique non-IV varying header parameter that reduces an `i64-vec` load via `add`/`xor`/`and`/`or`.
% -spec xa_air_opt_lv_find_red_param(any(), integer(), any(), any(), any(), any()) -> any().
xa_air_opt_lv_find_red_param(Hps, K, Lp, Iv, Fx, Chk61Src) ->
    case (Hps =:= nil orelse Hps =:= []) of
        true -> nil;
        false ->
            P = al_car(Hps),
            Pn = al_nth(0, P),
            Pty = al_nth(1, P),
            La = al_nth(K, al_at(Lp, 6)),
            case ((K =:= al_at(Iv, 0)) orelse (La =:= [var, Pn])) of
                true -> xa_air_opt_lv_find_red_param(al_cdr(Hps), al_wrap((K + 1)), Lp, Iv, Fx, Chk61Src);
                false ->
                    Aval = (Pty =:= "val"),
                    W = case (al_truthy(Aval) andalso (xa_air_opt_loop_def_op(La, Fx) =:= "l.fix.word")) of
                        true -> al_car(xa_air_opt_loop_def_args(La, Fx));
                        false -> case (Pty =:= "i64") of
                            true -> La;
                            false -> nil
                        end
                    end,
                    Rop = case (W =:= nil orelse W =:= []) of
                        true -> nil;
                        false -> xa_air_opt_loop_def_op(W, Fx)
                    end,
                    Wa = case (Rop =:= nil orelse Rop =:= []) of
                        true -> nil;
                        false -> xa_air_opt_loop_def_args(W, Fx)
                    end,
                    Hps0 = xa_air_blk_params(al_at(al_at(Fx, 0), al_at(Lp, 0))),
                    case (not ((not al_null(xa_air_opt_lv_red_vop(Rop))) andalso
                        (xa_list_len(Wa) =:= 2) andalso
                        ((not al_truthy(Aval)) orelse al_truthy(xa_air_opt_loop_fix_param_p(Pn, Lp, Fx))) andalso
                        al_truthy(xa_air_opt_lv_other_inv_p(Hps0, 0, al_at(Iv, 0), [K], Lp, Fx)))) of
                        true -> nil;
                        false ->
                            A0 = al_nth(0, Wa),
                            A1 = al_nth(1, Wa),
                            O0 = xa_air_opt_loop_x_p(A0, Pn, Aval, Fx),
                            O1 = xa_air_opt_loop_x_p(A1, Pn, Aval, Fx),
                            Eop = case al_truthy(O0) of
                                true -> A1;
                                false -> case al_truthy(O1) of
                                    true -> A0;
                                    false -> nil
                                end
                            end,
                            case (Eop =:= nil orelse Eop =:= []) of
                                true -> nil;
                                false -> case (not (Chk61Src =:= nil orelse Chk61Src =:= [])) of
                                    true -> case (al_truthy(Aval) andalso (Eop =:= al_nth(1, Chk61Src))) of
                                        true -> al_vec([al_nth(0, Chk61Src), Rop, K, Aval, true]);
                                        false -> nil
                                    end;
                                    false -> El = case al_truthy(Aval) of
                                        true ->
                                            case ((xa_air_opt_loop_def_op(Eop, Fx) =:= "l.shl") andalso
                                                (al_nth(1, xa_air_opt_loop_def_args(Eop, Fx)) =:= ['imm-i', 3])) of
                                                true -> al_nth(0, xa_air_opt_loop_def_args(Eop, Fx));
                                                false -> nil
                                            end;
                                        false -> Eop
                                    end,
                                    Src = case (El =:= nil orelse El =:= []) of
                                        true -> nil;
                                        false -> xa_air_opt_lv_loadx_op(El, "i64", 8, 11, "i64-vec", Lp, Iv, Fx)
                                    end,
                                    case (Src =:= nil orelse Src =:= []) of
                                        true -> nil;
                                        false -> al_vec([Src, Rop, K, Aval, nil])
                                    end
                                end
                            end
                    end
            end
    end.

%% True when `cond-op` is `(l.eq (l.and rvar 7) 0)` (fixnum low-tag check).
xa_air_opt_lv_fix_tag_cond_p(CondOp, Rvar, Fx) ->
    case (not (xa_air_opt_loop_def_op(CondOp, Fx) =:= "l.eq")) of
        true -> nil;
        false ->
            Ea = xa_air_opt_loop_def_args(CondOp, Fx),
            M = case (al_nth(1, Ea) =:= ['imm-i', 0]) of
                true -> al_nth(0, Ea);
                false -> case (al_nth(0, Ea) =:= ['imm-i', 0]) of
                    true -> al_nth(1, Ea);
                    false -> nil
                end
            end,
            Ma = case ((not (M =:= nil orelse M =:= [])) andalso (xa_air_opt_loop_def_op(M, Fx) =:= "l.and")) of
                true -> xa_air_opt_loop_def_args(M, Fx);
                false -> nil
            end,
            ((not (Ma =:= nil orelse Ma =:= [])) andalso
                (((al_nth(0, Ma) =:= Rvar) andalso (al_nth(1, Ma) =:= ['imm-i', 7])) orelse
                    ((al_nth(1, Ma) =:= Rvar) andalso (al_nth(0, Ma) =:= ['imm-i', 7]))))
    end.

%% Parses the 61-bit fixnum range branch `targs` of an `i64-vec-ref` load block: either the `l.mul.ovf ld 8` form
%% (`(br ov cold ok)`) or the `l.eq (l.sar (l.shl ld 3) 3) ld` form (`(br ok ok cold)`). Returns `(src sh-op okb slb)`
%% or nil.
xa_air_opt_lv_chk61_branch(Targs, Lp, Iv, Fx) ->
    Blkidx = al_at(Fx, 1),
    C = al_nth(0, Targs),
    Cop = xa_air_opt_loop_def_op(C, Fx),
    case (Cop =:= "l.mul.ovf") of
        true -> Cins = xa_air_opt_loop_def(al_nth(1, C), Fx),
        Ca = case (Cins =:= nil orelse Cins =:= []) of
            true -> nil;
            false -> xa_air_inst_args(Cins)
        end,
        Ds = case (Cins =:= nil orelse Cins =:= []) of
            true -> nil;
            false -> xa_air_inst_dsts(Cins)
        end,
        LdOp = case ((xa_list_len(Ca) =:= 2) andalso
            (xa_list_len(Ds) =:= 2) andalso
            (al_nth(0, al_nth(1, Ds)) =:= al_nth(1, C)) andalso
            (xa_air_opt_loop_imm(al_nth(1, Ca)) =:= 8)) of
            true -> al_nth(0, Ca);
            false -> nil
        end,
        Src = case (LdOp =:= nil orelse LdOp =:= []) of
            true -> nil;
            false -> xa_air_opt_lv_loadx_op(LdOp, "i64", 8, 11, "i64-vec", Lp, Iv, Fx)
        end,
        case (Src =:= nil orelse Src =:= []) of
            true -> nil;
            false ->
                [
                    Src,
                    [var, al_nth(0, al_nth(0, Ds))],
                    maps:get(al_nth(1, al_nth(2, Targs)), Blkidx, nil),
                    maps:get(al_nth(1, al_nth(1, Targs)), Blkidx, nil)
                ]
        end;
        false -> case (Cop =:= "l.eq") of
            true -> Eqa = xa_air_opt_loop_def_args(C, Fx),
            SarOp = al_nth(0, Eqa),
            LdOp_1 = al_nth(1, Eqa),
            ShOp = case ((xa_air_opt_loop_def_op(SarOp, Fx) =:= "l.sar") andalso
                (al_nth(1, xa_air_opt_loop_def_args(SarOp, Fx)) =:= ['imm-i', 3])) of
                true -> al_nth(0, xa_air_opt_loop_def_args(SarOp, Fx));
                false -> nil
            end,
            Src_1 = case ((not (ShOp =:= nil orelse ShOp =:= [])) andalso
                (xa_air_opt_loop_def_op(ShOp, Fx) =:= "l.shl") andalso
                (al_nth(1, xa_air_opt_loop_def_args(ShOp, Fx)) =:= ['imm-i', 3]) andalso
                (al_nth(0, xa_air_opt_loop_def_args(ShOp, Fx)) =:= LdOp_1)) of
                true -> xa_air_opt_lv_loadx_op(LdOp_1, "i64", 8, 11, "i64-vec", Lp, Iv, Fx);
                false -> nil
            end,
            case (Src_1 =:= nil orelse Src_1 =:= []) of
                true -> nil;
                false ->
                    [
                        Src_1,
                        ShOp,
                        maps:get(al_nth(1, al_nth(1, Targs)), Blkidx, nil),
                        maps:get(al_nth(1, al_nth(2, Targs)), Blkidx, nil)
                    ]
            end;
            false -> nil
        end
    end.

%% Recognizes a user-level `i64-vec-ref` reduction with the 61-bit fixnum check (`lb_3`/`lb_0`/`lb_1`/`lb_4`/`lb_5`):
%% returns `#(src rop acc-idx t t)` or nil.
xa_air_opt_lv_match_red_chk61(Lp, Iv, Fx) ->
    Blocks = al_at(Fx, 0),
    Blkidx = al_at(Fx, 1),
    Tbid = maps:get(al_nth(1, al_at(Iv, 6)), Blkidx, nil),
    Tblk = case is_number(Tbid) of
        true -> al_at(Blocks, Tbid);
        false -> nil
    end,
    Tterm = case (Tblk =:= nil orelse Tblk =:= []) of
        true -> nil;
        false -> xa_air_blk_term(Tblk)
    end,
    Targs = case (Tterm =:= nil orelse Tterm =:= []) of
        true -> nil;
        false -> xa_air_term_args(Tterm)
    end,
    Br61 = case ((xa_list_len(al_at(Lp, 2)) =:= 6) andalso
        (not (Tblk =:= nil orelse Tblk =:= [])) andalso
        al_truthy(xa_air_opt_lv_noncold_pure_p(al_at(Lp, 2), Blocks)) andalso
        (xa_air_opt_lv_mem_counts(xa_air_blk_insts(Tblk), 0, al_len(xa_air_blk_insts(Tblk)), 0, 0) =:= al_cons(1, 0)) andalso
        (not (Tterm =:= nil orelse Tterm =:= [])) andalso
        (xa_air_opt_licm_opstr(xa_air_term_op(Tterm)) =:= "br")) of
        true -> xa_air_opt_lv_chk61_branch(Targs, Lp, Iv, Fx);
        false -> nil
    end,
    case (Br61 =:= nil orelse Br61 =:= []) of
        true -> nil;
        false ->
            Src = al_nth(0, Br61),
            ShOp = al_nth(1, Br61),
            Okb = al_nth(2, Br61),
            Slb = al_nth(3, Br61),
            Lbid = al_at(Lp, 3),
            Lblk = al_at(Blocks, Lbid),
            case (not ((not (Src =:= nil orelse Src =:= [])) andalso
                is_number(Okb) andalso
                is_number(Slb) andalso
                al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_at(Blocks, Slb)), "cold")))) of
                true -> nil;
                false ->
                    Okt = xa_air_blk_term(al_at(Blocks, Okb)),
                    OkRef = case ((not (Okt =:= nil orelse Okt =:= [])) andalso
                        (xa_air_opt_licm_opstr(xa_air_term_op(Okt)) =:= "jump") andalso
                        (xa_list_len(xa_air_term_args(Okt)) =:= 1)) of
                        true -> al_car(xa_air_term_args(Okt));
                        false -> nil
                    end,
                    OkArg = case ((not (OkRef =:= nil orelse OkRef =:= [])) andalso (xa_list_len(al_nth(2, OkRef)) =:= 1)) of
                        true -> al_car(al_nth(2, OkRef));
                        false -> nil
                    end,
                    OkBoxP = ((not (OkArg =:= nil orelse OkArg =:= [])) andalso
                        (xa_air_opt_loop_def_op(OkArg, Fx) =:= "l.fix.word") andalso
                        (xa_air_opt_loop_def_args(OkArg, Fx) =:= [ShOp])),
                    Jbid = case al_truthy(OkBoxP) of
                        true -> maps:get(al_nth(1, OkRef), Blkidx, nil);
                        false -> nil
                    end,
                    Jblk = case is_number(Jbid) of
                        true -> al_at(Blocks, Jbid);
                        false -> nil
                    end,
                    Jps = case (Jblk =:= nil orelse Jblk =:= []) of
                        true -> nil;
                        false -> xa_air_blk_params(Jblk)
                    end,
                    Jterm = case (Jblk =:= nil orelse Jblk =:= []) of
                        true -> nil;
                        false -> xa_air_blk_term(Jblk)
                    end,
                    Jargs = case (Jterm =:= nil orelse Jterm =:= []) of
                        true -> nil;
                        false -> xa_air_term_args(Jterm)
                    end,
                    case (not ((not (Jblk =:= nil orelse Jblk =:= [])) andalso
                        (xa_list_len(Jps) =:= 1) andalso
                        (not (Jterm =:= nil orelse Jterm =:= [])) andalso
                        (xa_air_opt_licm_opstr(xa_air_term_op(Jterm)) =:= "br") andalso
                        (al_nth(1, al_nth(1, Jargs)) =:= xa_air_blk_name(Lblk)) andalso
                        al_truthy(xa_air_opt_lv_trap_blk_p(maps:get(al_nth(1, al_nth(2, Jargs)), Blkidx, nil), Blocks)))) of
                        true -> nil;
                        false ->
                            Rvar = xa_air_opt_lv_find_val_bits(
                                xa_air_blk_insts(Jblk),
                                0,
                                al_len(xa_air_blk_insts(Jblk)),
                                al_nth(0, al_car(Jps))
                            ),
                            case ((Rvar =:= nil orelse Rvar =:= []) orelse
                                (not al_truthy(xa_air_opt_lv_fix_tag_cond_p(al_nth(0, Jargs), Rvar, Fx)))) of
                                true -> nil;
                                false ->
                                    xa_air_opt_lv_find_red_param(
                                        xa_air_blk_params(al_at(Blocks, al_at(Lp, 0))),
                                        0,
                                        Lp,
                                        Iv,
                                        Fx,
                                        [Src, Rvar]
                                    )
                            end
                    end
            end
    end.

%% True when block id `bid` is a cold trap block (single `trap` terminator, no instructions).
xa_air_opt_lv_trap_blk_p(Bid, Blocks) ->
    case (not is_number(Bid)) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, Bid),
            Term = xa_air_blk_term(Blk),
            ((al_len(xa_air_blk_insts(Blk)) =:= 0) andalso
                (not (Term =:= nil orelse Term =:= [])) andalso
                (xa_air_opt_licm_opstr(xa_air_term_op(Term)) =:= "trap"))
    end.

%% Finds `(l.val.bits vn)` in `insts[i..n)` and returns its `(var dst)` operand, or nil.
% -spec xa_air_opt_lv_find_val_bits(any(), integer(), integer(), any()) -> any().
xa_air_opt_lv_find_val_bits(Insts, I, N, Vn) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Insts, I),
            case ((xa_air_opt_licm_opstr(xa_air_inst_op(Ins)) =:= "l.val.bits") andalso
                (al_car(xa_air_inst_args(Ins)) =:= [var, Vn])) of
                true -> [var, al_nth(0, al_car(xa_air_inst_dsts(Ins)))];
                false -> xa_air_opt_lv_find_val_bits(Insts, al_wrap((I + 1)), N, Vn)
            end
    end.

%% Emits the 2-wide `v2i64` integer reduction loop in front of `lp`: returns `(new-fn . vhdr-name)` or nil.
xa_air_opt_lv_emit_i64_red(Fn, Fx, Lp, Iv, Spec) ->
    Dk = xa_air_opt_loop_disp(Lp, Fx, #{}),
    Am = al_at(Dk, 2),
    Pr = xa_air_opt_lv_pre_range(Lp, Iv, Fx, Dk, 2),
    Msrc = case (Pr =:= nil orelse Pr =:= []) of
        true -> nil;
        false -> xa_air_opt_loop_mat(al_at(Spec, 0), Lp, Fx, Am, al_at(Pr, 4), 0)
    end,
    case (Msrc =:= nil orelse Msrc =:= []) of
        true -> nil;
        false ->
            Cl = xa_air_opt_lv_chk_len(al_car(Msrc), 3, al_at(Pr, 3), al_cdr(Msrc), Fx),
            Rop = al_at(Spec, 1),
            Chk61 = al_at(Spec, 4),
            Idv = case (Rop =:= "l.and") of
                true -> -1;
                false -> 0
            end,
            Vid = xa_air_opt_loop_emit(
                al_cdr(Cl),
                "lv_vi",
                [vec, "i64", 2],
                "v.broadcast",
                [['imm-type', [vec, "i64", 2]], ['imm-i', Idv]],
                Fx
            ),
            Vb = case al_truthy(Chk61) of
                true ->
                    xa_air_opt_loop_emit(
                        al_cdr(Vid),
                        "lv_vb",
                        [vec, "i64", 2],
                        "v.broadcast",
                        [['imm-type', [vec, "i64", 2]], ['imm-i', 1152921504606846976]],
                        Fx
                    );
                false -> al_cons(nil, al_cdr(Vid))
            end,
            Vz = case al_truthy(Chk61) of
                true ->
                    xa_air_opt_loop_emit(
                        al_cdr(Vb),
                        "lv_vz",
                        [vec, "i64", 2],
                        "v.broadcast",
                        [['imm-type', [vec, "i64", 2]], ['imm-i', 0]],
                        Fx
                    );
                false -> al_cons(nil, al_cdr(Vb))
            end,
            All = xa_air_opt_loop_all(al_cons(al_car(Cl), al_at(Pr, 0)), al_cdr(Vz), Fx),
            Tk0 = al_at(al_cdr(All), 1),
            VbNm = xa_air_opt_loop_fresh_blk(al_at(Lp, 5), "_vb", 0, al_at(Fx, 1), Tk0),
            VeNm = xa_air_opt_loop_fresh_blk(al_at(Lp, 5), "_ve", 0, al_at(Fx, 1), al_put(Tk0, VbNm, true)),
            VaNm = xa_air_opt_licm_fresh("lv_va", "_", 0, al_at(Fx, 2), al_put(al_put(Tk0, VbNm, true), VeNm, true)),
            VoNm = case al_truthy(Chk61) of
                true ->
                    xa_air_opt_licm_fresh(
                        "lv_vo",
                        "_",
                        0,
                        al_at(Fx, 2),
                        al_put(al_put(al_put(Tk0, VbNm, true), VeNm, true), VaNm, true)
                    );
                false -> nil
            end,
            Eps = case al_truthy(Chk61) of
                true -> [[VaNm, [vec, "i64", 2]], [VoNm, [vec, "i64", 2]]];
                false -> [[VaNm, [vec, "i64", 2]]]
            end,
            Tk1 = case al_truthy(Chk61) of
                true -> al_put(al_put(al_put(al_put(Tk0, VbNm, true), VeNm, true), VaNm, true), VoNm, true);
                false -> al_put(al_put(al_put(Tk0, VbNm, true), VeNm, true), VaNm, true)
            end,
            Vh = xa_air_opt_lv_mk_vhdr(Lp, Iv, Fx, al_at(Pr, 1), Eps, VbNm, VeNm, Tk1),
            Vbody = xa_air_opt_lv_i64_red_body(
                VbNm,
                al_nth(1, Vh),
                al_nth(2, Vh),
                al_nth(3, Vh),
                al_nth(4, Vh),
                al_car(Msrc),
                al_car(Vb),
                Iv,
                Spec,
                Fx,
                al_nth(5, Vh)
            ),
            Dps = xa_air_opt_loop_param_vars(al_at(Dk, 1), nil),
            Vexit = xa_air_opt_lv_i64_red_exit(VeNm, Lp, al_nth(2, Vh), al_nth(3, Vh), Dps, Iv, Spec, Fx, al_cdr(Vbody)),
            InitE = case al_truthy(Chk61) of
                true -> [al_car(Vid), al_car(Vz)];
                false -> [al_car(Vid)]
            end,
            Dterm = xa_air_mk_term(
                "br",
                [al_car(All), ['blk-ref', al_nth(1, Vh), (Dps ++ InitE)], ['blk-ref', al_at(Lp, 5), Dps]],
                nil,
                nil
            ),
            Dblk = xa_air_opt_loop_disp_blk(Dk, al_cdr(All), Dterm),
            al_cons(xa_air_opt_loop_assemble(Fn, Fx, Lp, #{}, [Dblk, al_nth(0, Vh), al_car(Vbody), Vexit], al_at(Dk, 0)), al_nth(1, Vh))
    end.

%% Builds the 2-wide `v2i64` loop body block for `i64-vec` reduction: returns `(blk . taken)`.
xa_air_opt_lv_i64_red_body(VbNm, VhNm, Hvars, Evars, Xv, Msrc, Vbias, Iv, Spec, Fx, Taken) ->
    Ms0 = xa_air_opt_loop_ms(Taken),
    Boff = case al_truthy(al_at(Iv, 2)) of
        true -> xa_air_opt_loop_emit(Ms0, "lv_of", "i64", "l.add", [Xv, ['imm-i', 11]], Fx);
        false ->
            Sh = xa_air_opt_loop_emit(Ms0, "lv_sh", "i64", "l.shl", [Xv, ['imm-i', 3]], Fx),
            xa_air_opt_loop_emit(al_cdr(Sh), "lv_of", "i64", "l.add", [al_car(Sh), ['imm-i', 11]], Fx)
    end,
    Ld = xa_air_opt_loop_emit(
        al_cdr(Boff),
        "lv_ld",
        [vec, "i64", 2],
        "v.load",
        [['imm-type', [vec, "i64", 2]], Msrc, al_car(Boff)],
        Fx
    ),
    Vop = xa_air_opt_lv_red_vop(al_at(Spec, 1)),
    Va2 = xa_air_opt_loop_emit(al_cdr(Ld), "lv_va", [vec, "i64", 2], Vop, [al_nth(0, Evars), al_car(Ld)], Fx),
    Vo2 = case al_truthy(al_at(Spec, 4)) of
        true ->
            Bt = xa_air_opt_loop_emit(al_cdr(Va2), "lv_bt", [vec, "i64", 2], "v.add", [al_car(Ld), Vbias], Fx),
            xa_air_opt_loop_emit(
                al_cdr(Bt),
                "lv_vo",
                [vec, "i64", 2],
                "v.or",
                [al_nth(1, Evars), al_car(Bt)],
                Fx
            );
        false -> al_cons(nil, al_cdr(Va2))
    end,
    In = xa_air_opt_lv_step_iv(Xv, Iv, 2, al_cdr(Vo2), Fx),
    Args1 = xa_air_opt_lv_set_nth(Hvars, al_at(Iv, 0), al_car(In), 0, nil),
    Eargs = case al_truthy(al_at(Spec, 4)) of
        true -> [al_car(Va2), al_car(Vo2)];
        false -> [al_car(Va2)]
    end,
    Blk = xa_air_mk_blk(
        -1,
        VbNm,
        nil,
        xa_air_list_to_vec(lists:reverse(al_at(al_cdr(In), 0))),
        xa_air_opt_loop_jump(['blk-ref', VhNm, (Args1 ++ Eargs)]),
        nil
    ),
    al_cons(Blk, al_at(al_cdr(In), 1)).

%% Builds the `v2i64` horizontal reduction + optional 61-bit trap-check exit block jumping to scalar `H`.
xa_air_opt_lv_i64_red_exit(VeNm, Lp, Hvars, Evars, Dps, Iv, Spec, Fx, Taken) ->
    Hps = xa_air_blk_params(al_at(al_at(Fx, 0), al_at(Lp, 0))),
    R = xa_air_opt_loop_name_vals(Hps, Fx, #{}, Taken),
    Eps0 = xa_air_opt_loop_ren_params(Hps, al_car(R), nil),
    Hvs = xa_air_opt_loop_param_vars(Eps0, nil),
    VaN = xa_air_opt_licm_fresh("lv_ea", "_", 0, al_at(Fx, 2), al_cdr(R)),
    Tk1 = al_put(al_cdr(R), VaN, true),
    VoN = case al_truthy(al_at(Spec, 4)) of
        true -> xa_air_opt_licm_fresh("lv_eo", "_", 0, al_at(Fx, 2), Tk1);
        false -> nil
    end,
    Tk2 = case al_truthy(al_at(Spec, 4)) of
        true -> al_put(Tk1, VoN, true);
        false -> Tk1
    end,
    Epx = case al_truthy(al_at(Spec, 4)) of
        true -> [[VaN, [vec, "i64", 2]], [VoN, [vec, "i64", 2]]];
        false -> [[VaN, [vec, "i64", 2]]]
    end,
    Ms0 = xa_air_opt_loop_ms(Tk2),
    Rop = al_at(Spec, 1),
    E0 = xa_air_opt_loop_emit(
        Ms0,
        "lv_e0",
        "i64",
        "v.extract",
        [['imm-type', "i64"], [var, VaN], ['imm-i', 0]],
        Fx
    ),
    E1 = xa_air_opt_loop_emit(
        al_cdr(E0),
        "lv_e1",
        "i64",
        "v.extract",
        [['imm-type', "i64"], [var, VaN], ['imm-i', 1]],
        Fx
    ),
    Rd = xa_air_opt_loop_emit(al_cdr(E1), "lv_rd", "i64", Rop, [al_car(E0), al_car(E1)], Fx),
    Aidx = al_at(Spec, 2),
    Av = al_nth(Aidx, Hvs),
    Comb = case al_truthy(al_at(Spec, 3)) of
        true ->
            R8 = xa_air_opt_loop_emit(al_cdr(Rd), "lv_r8", "i64", "l.shl", [al_car(Rd), ['imm-i', 3]], Fx),
            Ab = xa_air_opt_loop_emit(al_cdr(R8), "lv_ab", "i64", "l.val.bits", [Av], Fx),
            Ac = xa_air_opt_loop_emit(al_cdr(Ab), "lv_ac", "i64", Rop, [al_car(Ab), al_car(R8)], Fx),
            xa_air_opt_loop_emit(al_cdr(Ac), "lv_af", "val", "l.fix.word", [al_car(Ac)], Fx);
        false -> xa_air_opt_loop_emit(al_cdr(Rd), "lv_ac", "i64", Rop, [Av, al_car(Rd)], Fx)
    end,
    RemArgs = xa_air_opt_lv_set_nth(Hvs, Aidx, al_car(Comb), 0, nil),
    case (not al_truthy(al_at(Spec, 4))) of
        true ->
            xa_air_mk_blk(
                -1,
                VeNm,
                (Eps0 ++ Epx),
                xa_air_list_to_vec(lists:reverse(al_at(al_cdr(Comb), 0))),
                xa_air_opt_loop_jump(['blk-ref', al_at(Lp, 5), RemArgs]),
                nil
            );
        false ->
            O0 = xa_air_opt_loop_emit(
                al_cdr(Comb),
                "lv_o0",
                "i64",
                "v.extract",
                [['imm-type', "i64"], [var, VoN], ['imm-i', 0]],
                Fx
            ),
            O1 = xa_air_opt_loop_emit(
                al_cdr(O0),
                "lv_o1",
                "i64",
                "v.extract",
                [['imm-type', "i64"], [var, VoN], ['imm-i', 1]],
                Fx
            ),
            Oo = xa_air_opt_loop_emit(al_cdr(O1), "lv_oo", "i64", "l.or", [al_car(O0), al_car(O1)], Fx),
            Om = xa_air_opt_loop_emit(
                al_cdr(Oo),
                "lv_om",
                "i64",
                "l.and",
                [al_car(Oo), ['imm-i', -2305843009213693952]],
                Fx
            ),
            Ok = xa_air_opt_loop_emit(al_cdr(Om), "lv_ok", "b1", "l.eq", [al_car(Om), ['imm-i', 0]], Fx),
            xa_air_mk_blk(
                -1,
                VeNm,
                (Eps0 ++ Epx),
                xa_air_list_to_vec(lists:reverse(al_at(al_cdr(Ok), 0))),
                xa_air_mk_term(
                    "br",
                    [al_car(Ok), ['blk-ref', al_at(Lp, 5), RemArgs], ['blk-ref', al_at(Lp, 5), Dps]],
                    nil,
                    nil
                ),
                nil
            )
    end.

%% Maps scalar elementwise op to SIMD op for element type `ety`, or nil.
xa_air_opt_lv_map_vop(Op, Ety) ->
    case (Ety =:= "f64") of
        true -> case (Op =:= "l.fadd") of
            true -> "v.add";
            false -> case (Op =:= "l.fsub") of
                true -> "v.sub";
                false -> case (Op =:= "l.fmul") of
                    true -> "v.mul";
                    false -> nil
                end
            end
        end;
        false -> case (Ety =:= "i64") of
            true -> case (Op =:= "l.add") of
                true -> "v.add";
                false -> case (Op =:= "l.sub") of
                    true -> "v.sub";
                    false -> case (Op =:= "l.xor") of
                        true -> "v.xor";
                        false -> case (Op =:= "l.and") of
                            true -> "v.and";
                            false -> case (Op =:= "l.or") of
                                true -> "v.or";
                                false -> nil
                            end
                        end
                    end
                end
            end;
            false -> case (Ety =:= "i8") of
                true -> case (Op =:= "l.xor") of
                    true -> "v.xor";
                    false -> case (Op =:= "l.and") of
                        true -> "v.and";
                        false -> case (Op =:= "l.or") of
                            true -> "v.or";
                            false -> nil
                        end
                    end
                end;
                false -> nil
            end
        end
    end.

%% Matches one leaf of an elementwise map expression: `('vec base-op)` for a contiguous load or `('sc inv-op)` for a
%% loop-invariant scalar of type `ety`, else nil. For `i8`, requires leaf tagging to match `tag-p`.
% -spec xa_air_opt_lv_map_leaf(any(), any(), any(), integer(), any(), any(), any(), any()) -> any().
xa_air_opt_lv_map_leaf(A, Ety, Kind, Sc, TagP, Lp, Iv, Fx) ->
    case (Ety =:= "i8") of
        true -> Bo = xa_air_opt_lv_byte_op(A, Kind, 11, Lp, Iv, Fx),
        case ((not (Bo =:= nil orelse Bo =:= [])) andalso (al_cdr(Bo) =:= TagP)) of
            true -> [vec, al_car(Bo)];
            false -> nil
        end;
        false -> B = xa_air_opt_lv_loadx_op(A, Ety, Sc, 11, Kind, Lp, Iv, Fx),
        case (not (B =:= nil orelse B =:= [])) of
            true -> [vec, B];
            false -> case (((not al_truthy(xa_air_opt_licm_var_p(A))) orelse
                    (xa_air_opt_licm_type_of(al_nth(1, A), al_at(Fx, 2)) =:= Ety)) andalso
                al_truthy(xa_air_opt_loop_inv_p(A, Lp, Fx))) of
                true -> [sc, A];
                false -> nil
            end
        end
    end.

%% Matches an elementwise map expression tree (depth <= 2, e.g. `a[i] op b[i]` or `alpha * a[i] + b[i]`): returns
%% `('bin vop lhs rhs)` or `('axpy a-vec b-vec alpha-sc mul-swap add-swap)`, or nil.
% -spec xa_air_opt_lv_map_expr(any(), any(), any(), integer(), any(), any(), any()) -> any().
xa_air_opt_lv_map_expr(Val, Ety, Kind, Sc, Lp, Iv, Fx) ->
    TrP = ((Ety =:= "i8") andalso (xa_air_opt_loop_def_op(Val, Fx) =:= "l.trunc")),
    Ta = case al_truthy(TrP) of
        true -> al_nth(1, xa_air_opt_loop_def_args(Val, Fx));
        false -> Val
    end,
    TagP = case al_truthy(TrP) of
        true ->
            ((xa_air_opt_loop_def_op(Ta, Fx) =:= "l.sar") andalso
                (al_nth(1, xa_air_opt_loop_def_args(Ta, Fx)) =:= ['imm-i', 3]));
        false -> nil
    end,
    V0 = case al_truthy(TagP) of
        true -> al_nth(0, xa_air_opt_loop_def_args(Ta, Fx));
        false -> Ta
    end,
    Op = xa_air_opt_loop_def_op(V0, Fx),
    Vop = xa_air_opt_lv_map_vop(Op, Ety),
    Args = xa_air_opt_loop_def_args(V0, Fx),
    case ((Vop =:= nil orelse Vop =:= []) orelse (not (xa_list_len(Args) =:= 2))) of
        true -> nil;
        false ->
            L0 = xa_air_opt_lv_map_leaf(al_nth(0, Args), Ety, Kind, Sc, TagP, Lp, Iv, Fx),
            L1 = xa_air_opt_lv_map_leaf(al_nth(1, Args), Ety, Kind, Sc, TagP, Lp, Iv, Fx),
            case ((not (L0 =:= nil orelse L0 =:= [])) andalso
                (not (L1 =:= nil orelse L1 =:= [])) andalso
                ((al_car(L0) =:= vec) orelse (al_car(L1) =:= vec))) of
                true -> [bin, Vop, L0, L1];
                false -> case ((Ety =:= "f64") andalso
                    (Op =:= "l.fadd") andalso
                    (not (L1 =:= nil orelse L1 =:= [])) andalso
                    (al_car(L1) =:= vec)) of
                    true -> xa_air_opt_lv_match_axpy(al_nth(0, Args), al_nth(1, L1), nil, Lp, Iv, Fx);
                    false -> case ((Ety =:= "f64") andalso
                        (Op =:= "l.fadd") andalso
                        (not (L0 =:= nil orelse L0 =:= [])) andalso
                        (al_car(L0) =:= vec)) of
                        true -> xa_air_opt_lv_match_axpy(al_nth(1, Args), al_nth(1, L0), true, Lp, Iv, Fx);
                        false -> nil
                    end
                end
            end
    end.

%% Matches `fmul(alpha, a[i])` or `fmul(a[i], alpha)` inside `fadd(..., b[i])`, preserving scalar operand order for
%% IEEE-754 NaN payload parity: returns `('axpy a b alpha mul-swap add-swap)` or nil.
xa_air_opt_lv_match_axpy(MulOp, BVec, AddSwap, Lp, Iv, Fx) ->
    case (not (xa_air_opt_loop_def_op(MulOp, Fx) =:= "l.fmul")) of
        true -> nil;
        false ->
            Ma = xa_air_opt_loop_def_args(MulOp, Fx),
            M0 = xa_air_opt_lv_map_leaf(al_nth(0, Ma), "f64", "f64-vec", 8, nil, Lp, Iv, Fx),
            M1 = xa_air_opt_lv_map_leaf(al_nth(1, Ma), "f64", "f64-vec", 8, nil, Lp, Iv, Fx),
            case ((not (M0 =:= nil orelse M0 =:= [])) andalso
                (not (M1 =:= nil orelse M1 =:= [])) andalso
                (al_car(M0) =:= vec) andalso
                (al_car(M1) =:= sc)) of
                true -> [axpy, al_nth(1, M0), BVec, al_nth(1, M1), nil, AddSwap];
                false -> case ((not (M0 =:= nil orelse M0 =:= [])) andalso
                    (not (M1 =:= nil orelse M1 =:= [])) andalso
                    (al_car(M1) =:= vec) andalso
                    (al_car(M0) =:= sc)) of
                    true -> [axpy, al_nth(1, M1), BVec, al_nth(1, M0), true, AddSwap];
                    false -> nil
                end
            end
    end.

%% Finds the unique `l.storex` instruction inside blocks `bids`: returns `(blk-id . inst)` or nil if != 1 storex.
xa_air_opt_lv_find_storex(Bids, Blocks, Found) ->
    case (Bids =:= nil orelse Bids =:= []) of
        true -> Found;
        false ->
            Blk = al_at(Blocks, al_car(Bids)),
            R = xa_air_opt_lv_find_storex_insts(
                xa_air_blk_insts(Blk),
                0,
                al_len(xa_air_blk_insts(Blk)),
                al_car(Bids),
                Found
            ),
            case (R =:= many) of
                true -> nil;
                false -> xa_air_opt_lv_find_storex(al_cdr(Bids), Blocks, R)
            end
    end.

%% Scans insts[i..n) for `l.storex`, returning 'many if more than one is found.
% -spec xa_air_opt_lv_find_storex_insts(any(), integer(), integer(), any(), any()) -> any().
xa_air_opt_lv_find_storex_insts(Insts, I, N, Bid, Found) ->
    case (I >= N) of
        true -> Found;
        false ->
            Ins = al_at(Insts, I),
            case (xa_air_opt_licm_opstr(xa_air_inst_op(Ins)) =:= "l.storex") of
                true ->
                    case (Found =:= nil orelse Found =:= []) of
                        true -> xa_air_opt_lv_find_storex_insts(Insts, al_wrap((I + 1)), N, Bid, al_cons(Bid, Ins));
                        false -> many
                    end;
                false -> xa_air_opt_lv_find_storex_insts(Insts, al_wrap((I + 1)), N, Bid, Found)
            end
    end.

%% Recognizes an elementwise map loop (`f64-vec`, `u8-vec`, or direct `i64-vec`, either 1-block pure store or
%% `pwf`-guarded FBIP loop): returns `#(ety kind sc lanes dst-op dst-idx pwf-idx expr)` or nil.
xa_air_opt_lv_match_map(Lp, Iv, Fx) ->
    Blocks = al_at(Fx, 0),
    Bids = al_at(Lp, 2),
    St = xa_air_opt_lv_find_storex(Bids, Blocks, nil),
    case (St =:= nil orelse St =:= []) of
        true -> nil;
        false ->
            Sins = al_cdr(St),
            Sargs = xa_air_inst_args(Sins),
            Ety = case ((xa_list_len(Sargs) =:= 6) andalso
                al_pairp(al_nth(0, Sargs)) andalso
                (al_car(al_nth(0, Sargs)) =:= 'imm-type')) of
                true -> al_str(al_nth(1, al_nth(0, Sargs)));
                false -> nil
            end,
            Sc = case (Ety =:= "f64") of
                true -> 8;
                false -> case (Ety =:= "i64") of
                    true -> 8;
                    false -> case (Ety =:= "i8") of
                        true -> 1;
                        false -> 0
                    end
                end
            end,
            Kind = case (Ety =:= "f64") of
                true -> "f64-vec";
                false -> case (Ety =:= "i64") of
                    true -> "i64-vec";
                    false -> case (Ety =:= "i8") of
                        true -> "u8-vec";
                        false -> nil
                    end
                end
            end,
            Lanes = case (Ety =:= "i8") of
                true -> 16;
                false -> 2
            end,
            Dstop = case (Sc > 0) of
                true -> al_nth(1, Sargs);
                false -> nil
            end,
            Hps = xa_air_blk_params(al_at(Blocks, al_at(Lp, 0))),
            case (not ((Sc > 0) andalso
                (xa_air_opt_loop_imm(al_nth(4, Sargs)) =:= 11) andalso
                al_truthy(xa_air_opt_lv_idx_ok_p(al_nth(2, Sargs), xa_air_opt_loop_imm(al_nth(3, Sargs)), Sc, Iv, Fx)) andalso
                al_truthy(xa_air_opt_licm_var_p(Dstop)) andalso
                al_truthy(xa_air_opt_loop_kind_p(xa_air_opt_licm_facts_of(al_nth(1, Dstop), al_at(Fx, 2)), Kind)))) of
                true -> nil;
                false ->
                    Didx = xa_air_opt_loop_param_idx(Hps, al_nth(1, Dstop), 0),
                    PwfIdx = xa_air_opt_lv_find_pwf_idx(Hps, 0, xa_air_blk_attrs(al_at(Blocks, al_at(Lp, 0)))),
                    OkIdxs = case ((Didx >= 0) andalso (PwfIdx >= 0)) of
                        true -> [Didx, PwfIdx];
                        false -> case (Didx >= 0) of
                            true -> [Didx];
                            false -> nil
                        end
                    end,
                    DstOk = case case al_truthy(xa_air_opt_loop_inv_p(Dstop, Lp, Fx)) of
                        true ->
                            case (xa_list_len(Bids) =:= 2) of
                                true ->
                                    xa_air_opt_lv_body_safe_map_p(Bids, Blocks);
                                false -> nil
                            end;
                        false -> nil
                    end of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (Didx >= 0) of
                                true ->
                                    xa_air_opt_lv_pwf_store_ok_p(al_car(St), al_nth(1, Dstop), Lp, Fx);
                                false -> nil
                            end
                    end,
                    Expr = case (al_truthy(DstOk) andalso
                        al_truthy(xa_air_opt_lv_other_inv_p(Hps, 0, al_at(Iv, 0), OkIdxs, Lp, Fx))) of
                        true -> xa_air_opt_lv_map_expr(al_nth(5, Sargs), Ety, Kind, Sc, Lp, Iv, Fx);
                        false -> nil
                    end,
                    case (Expr =:= nil orelse Expr =:= []) of
                        true -> nil;
                        false -> al_vec([Ety, Kind, Sc, Lanes, Dstop, Didx, PwfIdx, Expr])
                    end
            end
    end.

%% Index of the `pwf` header parameter named by `(pwfc-<name>)` attribute, or -1.
% -spec xa_air_opt_lv_find_pwf_idx(any(), integer(), any()) -> any().
xa_air_opt_lv_find_pwf_idx(Hps, K, Attrs) ->
    case (Hps =:= nil orelse Hps =:= []) of
        true -> -1;
        false -> case al_truthy(xa_air_opt_licm_tag_p(Attrs, ("pwfc-" ++ al_nth(0, al_car(Hps))))) of
            true -> K;
            false -> xa_air_opt_lv_find_pwf_idx(al_cdr(Hps), al_wrap((K + 1)), Attrs)
        end
    end.

%% Verifies that a `pwf`-guarded store block `sbid` jumps to the latch passing `(dst, 1)`, and that the non-cold
%% body has no calls other than `rt_w1d_vec_writable`.
xa_air_opt_lv_pwf_store_ok_p(Sbid, Dnm, Lp, Fx) ->
    Blocks = al_at(Fx, 0),
    Sblk = al_at(Blocks, Sbid),
    Sterm = xa_air_blk_term(Sblk),
    Sargs = case (Sterm =:= nil orelse Sterm =:= []) of
        true -> nil;
        false -> xa_air_term_args(Sterm)
    end,
    Lbid = al_at(Lp, 3),
    Lblk = al_at(Blocks, Lbid),
    case (not (Sterm =:= nil orelse Sterm =:= [])) of
        true ->
            case (xa_air_opt_licm_opstr(xa_air_term_op(Sterm)) =:= "jump") of
                true ->
                    case (xa_list_len(Sargs) =:= 1) of
                        true ->
                            case (al_nth(1, al_car(Sargs)) =:= xa_air_blk_name(Lblk)) of
                                true ->
                                    case ((al_nth(2, al_car(Sargs)) =:= [[var, Dnm]]) orelse
                                        (al_nth(2, al_car(Sargs)) =:= [[var, Dnm], ['imm-i', 1]])) of
                                        true ->
                                            xa_air_opt_lv_body_safe_map_p(al_at(Lp, 2), Blocks);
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

%% True when every non-cold block in `bids` has no calls other than `rt_w1d_vec_writable` and no allocations.
xa_air_opt_lv_body_safe_map_p(Bids, Blocks) ->
    case (Bids =:= nil orelse Bids =:= []) of
        true -> true;
        false ->
            Blk = al_at(Blocks, al_car(Bids)),
            case (al_truthy(xa_air_opt_licm_tag_p(xa_air_blk_attrs(Blk), "cold")) orelse
                al_truthy(xa_air_opt_lv_safe_map_insts_p(xa_air_blk_insts(Blk), 0, al_len(xa_air_blk_insts(Blk))))) of
                true -> xa_air_opt_lv_body_safe_map_p(al_cdr(Bids), Blocks);
                false -> nil
            end
    end.

%% Tail-recursive instruction check for xa-air-opt-lv-body-safe-map-p.
% -spec xa_air_opt_lv_safe_map_insts_p(any(), integer(), integer()) -> any().
xa_air_opt_lv_safe_map_insts_p(Insts, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            Ins = al_at(Insts, I),
            Op = xa_air_opt_licm_opstr(xa_air_inst_op(Ins)),
            case ((xa_air_opt_licm_op_class(Op) =:= pure) orelse
                al_truthy(xa_air_opt_lv_cmp_op_p(Op)) orelse
                (Op =:= "l.load") orelse
                (Op =:= "l.loadx") orelse
                (Op =:= "l.storex") orelse
                (Op =:= "l.tc.load") orelse
                ((Op =:= "call.rt") andalso
                    (xa_air_v_callee_name(xa_air_inst_args(Ins)) =:= "rt_w1d_vec_writable"))) of
                true -> xa_air_opt_lv_safe_map_insts_p(Insts, al_wrap((I + 1)), N);
                false -> nil
            end
    end.

%% Collects all source vector operands referenced by a map expression `expr`.
xa_air_opt_lv_expr_vecs(Expr) ->
    case (al_car(Expr) =:= axpy) of
        true -> [al_nth(1, Expr), al_nth(2, Expr)];
        false ->
            L0 = al_nth(2, Expr),
            L1 = al_nth(3, Expr),
            (case (al_car(L0) =:= vec) of
    true -> [al_nth(1, L0)];
    false -> nil
end ++ case (al_car(L1) =:= vec) of
    true -> [al_nth(1, L1)];
    false -> nil
end)
    end.

%% Materializes all source vectors and emits bounds + pointer-disjointness (`dst != src`) checks: returns
%% `(list mat-vecs conds state)` or nil.
xa_air_opt_lv_mat_srcs(Srcs, DstBits, Uhi, Lp, Fx, Am, Ms, Mvs, Conds) ->
    case (Srcs =:= nil orelse Srcs =:= []) of
        true -> [lists:reverse(Mvs), Conds, Ms];
        false ->
            R = xa_air_opt_loop_mat(al_car(Srcs), Lp, Fx, Am, Ms, 0),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false ->
                    Cl = xa_air_opt_lv_chk_len(al_car(R), 3, Uhi, al_cdr(R), Fx),
                    Sb = xa_air_opt_loop_emit(al_cdr(Cl), "lv_sb", "i64", "l.val.bits", [al_car(R)], Fx),
                    Cd = xa_air_opt_loop_emit(al_cdr(Sb), "lv_dj", "b1", "l.ne", [DstBits, al_car(Sb)], Fx),
                    xa_air_opt_lv_mat_srcs(
                        al_cdr(Srcs),
                        DstBits,
                        Uhi,
                        Lp,
                        Fx,
                        Am,
                        al_cdr(Cd),
                        al_cons(al_car(R), Mvs),
                        [al_car(Cl) | al_cons(al_car(Cd), Conds)]
                    )
            end
    end.

%% Emits FBIP writability checks (`sandbox != 2` and `rt_w1d_vec_writable`) when `didx >= 0`: returns `(conds . state)`.
% -spec xa_air_opt_lv_map_wr_chks(integer(), any(), any(), any(), any()) -> any().
xa_air_opt_lv_map_wr_chks(Didx, Mdst, Ms, Fx, Conds) ->
    case (Didx < 0) of
        true -> al_cons(Conds, Ms);
        false ->
            Sb = xa_air_opt_loop_emit(
                Ms,
                "lv_sb",
                "i64",
                "l.tc.load",
                [['imm-type', "i64"], ['imm-sym', "sandbox"]],
                Fx
            ),
            Csb = xa_air_opt_loop_emit(al_cdr(Sb), "lv_ns", "b1", "l.ne", [al_car(Sb), ['imm-i', 2]], Fx),
            Db0 = xa_air_opt_loop_emit(al_cdr(Csb), "lv_d0", "i64", "l.val.bits", [Mdst], Fx),
            Dp = xa_air_opt_loop_emit(al_cdr(Db0), "lv_dp", "i64", "l.sub", [al_car(Db0), ['imm-i', 5]], Fx),
            Wr = xa_air_opt_loop_emit(
                al_cdr(Dp),
                "lv_wr",
                "i64",
                "call.rt",
                [['imm-sym', "rt_w1d_vec_writable"], al_car(Dp)],
                Fx
            ),
            Cwr = xa_air_opt_loop_emit(al_cdr(Wr), "lv_cw", "b1", "l.ne", [al_car(Wr), ['imm-i', 0]], Fx),
            al_cons([al_car(Csb) | al_cons(al_car(Cwr), Conds)], al_cdr(Cwr))
    end.

%% Emits the 128-bit SIMD elementwise map loop in front of `lp`: returns `(new-fn . vhdr-name)` or nil.
xa_air_opt_lv_emit_map(Fn, Fx, Lp, Iv, Spec) ->
    Dk = xa_air_opt_loop_disp(Lp, Fx, #{}),
    Am = al_at(Dk, 2),
    Lanes = al_at(Spec, 3),
    Pr = xa_air_opt_lv_pre_range(Lp, Iv, Fx, Dk, Lanes),
    Didx = al_at(Spec, 5),
    Mdst = case (Pr =:= nil orelse Pr =:= []) of
        true -> nil;
        false -> case (Didx >= 0) of
            true -> al_cons(maps:get(al_nth(1, al_at(Spec, 4)), Am, nil), al_at(Pr, 4));
            false -> xa_air_opt_loop_mat(al_at(Spec, 4), Lp, Fx, Am, al_at(Pr, 4), 0)
        end
    end,
    case (Mdst =:= nil orelse Mdst =:= []) of
        true -> nil;
        false ->
            Wc = xa_air_opt_lv_map_wr_chks(Didx, al_car(Mdst), al_cdr(Mdst), Fx, al_at(Pr, 0)),
            Cdl = xa_air_opt_lv_chk_len(al_car(Mdst), 3, al_at(Pr, 3), al_cdr(Wc), Fx),
            Db = xa_air_opt_loop_emit(al_cdr(Cdl), "lv_db", "i64", "l.val.bits", [al_car(Mdst)], Fx),
            Sr = xa_air_opt_lv_mat_srcs(
                xa_air_opt_lv_expr_vecs(al_at(Spec, 7)),
                al_car(Db),
                al_at(Pr, 3),
                Lp,
                Fx,
                Am,
                al_cdr(Db),
                nil,
                al_cons(al_car(Cdl), al_car(Wc))
            ),
            case (Sr =:= nil orelse Sr =:= []) of
                true -> nil;
                false ->
                    xa_air_opt_lv_emit_map_build(
                        Fn,
                        Fx,
                        Lp,
                        Iv,
                        Spec,
                        Dk,
                        Pr,
                        al_car(Mdst),
                        al_nth(0, Sr),
                        al_nth(1, Sr),
                        al_nth(2, Sr)
                    )
            end
    end.

%% Second half of xa-air-opt-lv-emit-map: broadcasts any scalar operand, builds `vhdr`, `vbody`, and dispatch `dblk`.
xa_air_opt_lv_emit_map_build(Fn, Fx, Lp, Iv, Spec, Dk, Pr, Mdst, Msrcs, Conds, Ms) ->
    Ety = al_at(Spec, 0),
    Lanes = al_at(Spec, 3),
    Vty = [vec, Ety, Lanes],
    Expr = al_at(Spec, 7),
    ScOp = case (al_car(Expr) =:= axpy) of
        true -> al_nth(3, Expr);
        false -> case (al_car(al_nth(2, Expr)) =:= sc) of
            true -> al_nth(1, al_nth(2, Expr));
            false -> case (al_car(al_nth(3, Expr)) =:= sc) of
                true -> al_nth(1, al_nth(3, Expr));
                false -> nil
            end
        end
    end,
    Msc = case (ScOp =:= nil orelse ScOp =:= []) of
        true -> al_cons(nil, Ms);
        false -> xa_air_opt_loop_mat(ScOp, Lp, Fx, al_at(Dk, 2), Ms, 0)
    end,
    case (Msc =:= nil orelse Msc =:= []) of
        true -> nil;
        false ->
            Vsc = case (ScOp =:= nil orelse ScOp =:= []) of
                true -> al_cons(nil, al_cdr(Msc));
                false -> xa_air_opt_loop_emit(al_cdr(Msc), "lv_vs", Vty, "v.broadcast", [['imm-type', Vty], al_car(Msc)], Fx)
            end,
            All = xa_air_opt_loop_all(Conds, al_cdr(Vsc), Fx),
            Tk0 = al_at(al_cdr(All), 1),
            VbNm = xa_air_opt_loop_fresh_blk(al_at(Lp, 5), "_vb", 0, al_at(Fx, 1), Tk0),
            Vh = xa_air_opt_lv_mk_vhdr(Lp, Iv, Fx, al_at(Pr, 1), nil, VbNm, nil, al_put(Tk0, VbNm, true)),
            Vbody = xa_air_opt_lv_map_body(
                VbNm,
                al_nth(1, Vh),
                al_nth(2, Vh),
                al_nth(4, Vh),
                Mdst,
                Msrcs,
                al_car(Vsc),
                Iv,
                Spec,
                Vty,
                Fx,
                al_nth(5, Vh)
            ),
            Dps = xa_air_opt_loop_param_vars(al_at(Dk, 1), nil),
            PwfIdx = al_at(Spec, 6),
            VhArgs = case (PwfIdx >= 0) of
                true -> xa_air_opt_lv_set_nth(Dps, PwfIdx, ['imm-i', 1], 0, nil);
                false -> Dps
            end,
            Dterm = xa_air_mk_term(
                "br",
                [al_car(All), ['blk-ref', al_nth(1, Vh), VhArgs], ['blk-ref', al_at(Lp, 5), Dps]],
                nil,
                nil
            ),
            Dblk = xa_air_opt_loop_disp_blk(Dk, al_cdr(All), Dterm),
            al_cons(xa_air_opt_loop_assemble(Fn, Fx, Lp, #{}, [Dblk, al_nth(0, Vh), Vbody], al_at(Dk, 0)), al_nth(1, Vh))
    end.

%% Builds the 128-bit SIMD elementwise map body block.
xa_air_opt_lv_map_body(VbNm, VhNm, Hvars, Xv, Mdst, Msrcs, Vsc, Iv, Spec, Vty, Fx, Taken) ->
    Ms0 = xa_air_opt_loop_ms(Taken),
    Sc = al_at(Spec, 2),
    Lanes = al_at(Spec, 3),
    Off = case (Sc =:= 8) of
        true -> case al_truthy(al_at(Iv, 2)) of
            true -> xa_air_opt_loop_emit(Ms0, "lv_of", "i64", "l.add", [Xv, ['imm-i', 11]], Fx);
            false ->
                Sh = xa_air_opt_loop_emit(Ms0, "lv_sh", "i64", "l.shl", [Xv, ['imm-i', 3]], Fx),
                xa_air_opt_loop_emit(al_cdr(Sh), "lv_of", "i64", "l.add", [al_car(Sh), ['imm-i', 11]], Fx)
        end;
        false -> U = case al_truthy(al_at(Iv, 2)) of
            true -> xa_air_opt_loop_emit(Ms0, "lv_vu", "i64", "l.sar", [Xv, ['imm-i', 3]], Fx);
            false -> al_cons(Xv, Ms0)
        end,
        xa_air_opt_loop_emit(al_cdr(U), "lv_of", "i64", "l.add", [al_car(U), ['imm-i', 11]], Fx)
    end,
    Expr = al_at(Spec, 7),
    Res = case (al_car(Expr) =:= axpy) of
        true ->
            La = xa_air_opt_loop_emit(
                al_cdr(Off),
                "lv_la",
                Vty,
                "v.load",
                [['imm-type', Vty], al_nth(0, Msrcs), al_car(Off)],
                Fx
            ),
            Lb = xa_air_opt_loop_emit(
                al_cdr(La),
                "lv_lb",
                Vty,
                "v.load",
                [['imm-type', Vty], al_nth(1, Msrcs), al_car(Off)],
                Fx
            ),
            Margs = case al_truthy(al_nth(4, Expr)) of
                true -> [Vsc, al_car(La)];
                false -> [al_car(La), Vsc]
            end,
            Mp = xa_air_opt_loop_emit(al_cdr(Lb), "lv_mp", Vty, "v.mul", Margs, Fx),
            Aargs = case al_truthy(al_nth(5, Expr)) of
                true -> [al_car(Lb), al_car(Mp)];
                false -> [al_car(Mp), al_car(Lb)]
            end,
            xa_air_opt_loop_emit(al_cdr(Mp), "lv_ad", Vty, "v.add", Aargs, Fx);
        false ->
            L0 = al_nth(2, Expr),
            L1 = al_nth(3, Expr),
            O0 = case (al_car(L0) =:= vec) of
                true ->
                    xa_air_opt_loop_emit(
                        al_cdr(Off),
                        "lv_la",
                        Vty,
                        "v.load",
                        [['imm-type', Vty], al_nth(0, Msrcs), al_car(Off)],
                        Fx
                    );
                false -> al_cons(Vsc, al_cdr(Off))
            end,
            S1 = case (al_car(L0) =:= vec) of
                true -> al_nth(1, Msrcs);
                false -> al_nth(0, Msrcs)
            end,
            O1 = case (al_car(L1) =:= vec) of
                true -> xa_air_opt_loop_emit(al_cdr(O0), "lv_lb", Vty, "v.load", [['imm-type', Vty], S1, al_car(Off)], Fx);
                false -> al_cons(Vsc, al_cdr(O0))
            end,
            xa_air_opt_loop_emit(al_cdr(O1), "lv_vr", Vty, al_nth(1, Expr), [al_car(O0), al_car(O1)], Fx)
    end,
    StIns = xa_air_mk_inst(nil, "v.store", [['imm-type', Vty], Mdst, al_car(Off), al_car(Res)], nil, nil, nil),
    Ms1 = al_vec([al_cons(StIns, al_at(al_cdr(Res), 0)), al_at(al_cdr(Res), 1), al_at(al_cdr(Res), 2)]),
    In = xa_air_opt_lv_step_iv(Xv, Iv, Lanes, Ms1, Fx),
    Args1 = xa_air_opt_lv_set_nth(Hvars, al_at(Iv, 0), al_car(In), 0, nil),
    xa_air_mk_blk(
        -1,
        VbNm,
        nil,
        xa_air_list_to_vec(lists:reverse(al_at(al_cdr(In), 0))),
        xa_air_opt_loop_jump(['blk-ref', VhNm, Args1]),
        nil
    ).

%% True when every non-header successor of body blocks `bids` is either in `body` or a terminal `trap` block.
xa_air_opt_lv_closed_or_trap_p(Bids, H, Body, Blocks, Blkidx) ->
    case (Bids =:= nil orelse Bids =:= []) of
        true -> true;
        false -> case (al_car(Bids) =:= H) of
            true -> xa_air_opt_lv_closed_or_trap_p(al_cdr(Bids), H, Body, Blocks, Blkidx);
            false -> case al_truthy(xa_air_opt_lv_refs_in_or_trap_p(
                xa_air_opt_loop_blk_refs(al_at(Blocks, al_car(Bids))),
                Body,
                Blocks,
                Blkidx
            )) of
                true -> xa_air_opt_lv_closed_or_trap_p(al_cdr(Bids), H, Body, Blocks, Blkidx);
                false -> nil
            end
        end
    end.

%% True when every block reference targets either a body block or a terminal `trap` block.
xa_air_opt_lv_refs_in_or_trap_p(Refs, Body, Blocks, Blkidx) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> true;
        false ->
            Tid = maps:get(al_nth(1, al_car(Refs)), Blkidx, nil),
            case (is_number(Tid) andalso
                (maps:is_key(Tid, Body) orelse al_truthy(xa_air_opt_lv_trap_blk_p(Tid, Blocks)))) of
                true -> xa_air_opt_lv_refs_in_or_trap_p(al_cdr(Refs), Body, Blocks, Blkidx);
                false -> nil
            end
    end.

%% Attempts 128-bit SIMD auto-vectorization on one canonical unit-stride loop `lp`: returns `(new-fn . vhdr-name)` or nil.
xa_air_opt_lv_try_loop(Fn, Fx, Lp, Iv) ->
    Step = case al_truthy(al_at(Iv, 2)) of
        true -> 8;
        false -> 1
    end,
    Hblk = al_at(al_at(Fx, 0), al_at(Lp, 0)),
    Closed = xa_air_opt_loop_closed_p(al_at(Lp, 2), al_at(Lp, 0), al_at(Lp, 1), al_at(Fx, 0), al_at(Fx, 1)),
    NoMap = xa_air_opt_licm_tag_p(xa_air_fn_attrs(Fn), "acr-preempt"),
    case (not ((al_at(Iv, 8) =:= add) andalso
        (al_at(Iv, 5) =:= Step) andalso
        al_truthy(xa_air_opt_lv_pure_blk_p(Hblk)))) of
        true -> nil;
        false ->
            S1 = case al_truthy(Closed) of
                true -> xa_air_opt_lv_match_beq(Lp, Iv, Fx);
                false -> nil
            end,
            case (not (S1 =:= nil orelse S1 =:= [])) of
                true -> xa_air_opt_lv_emit_beq(Fn, Fx, Lp, Iv, S1);
                false ->
                    S2 = case al_truthy(Closed) of
                        true -> xa_air_opt_lv_match_red_direct(Lp, Iv, Fx);
                        false -> nil
                    end,
                    case (not (S2 =:= nil orelse S2 =:= [])) of
                        true -> xa_air_opt_lv_emit_i64_red(Fn, Fx, Lp, Iv, S2);
                        false ->
                            S3 = case (al_truthy(Closed) orelse
                                al_truthy(xa_air_opt_lv_closed_or_trap_p(al_at(Lp, 2), al_at(Lp, 0), al_at(Lp, 1), al_at(Fx, 0), al_at(Fx, 1)))) of
                                true -> xa_air_opt_lv_match_red_chk61(Lp, Iv, Fx);
                                false -> nil
                            end,
                            case (not (S3 =:= nil orelse S3 =:= [])) of
                                true -> xa_air_opt_lv_emit_i64_red(Fn, Fx, Lp, Iv, S3);
                                false ->
                                    S4 = case (al_truthy(Closed) andalso (not al_truthy(NoMap))) of
                                        true -> xa_air_opt_lv_match_map(Lp, Iv, Fx);
                                        false -> nil
                                    end,
                                    case (not (S4 =:= nil orelse S4 =:= [])) of
                                        true -> xa_air_opt_lv_emit_map(Fn, Fx, Lp, Iv, S4);
                                        false -> nil
                                    end
                            end
                    end
            end
    end.

%% Tries vectorization on the headers `hdrs` (inner loops first): returns `(fn done real-p)` or nil.
xa_air_opt_lv_try_hdrs(Hdrs, Fn, Fx, Done) ->
    case (Hdrs =:= nil orelse Hdrs =:= []) of
        true -> nil;
        false ->
            H = al_car(Hdrs),
            Hn = xa_air_blk_name(al_at(al_at(Fx, 0), H)),
            Key = ("vec:" ++ Hn),
            Lp = case maps:is_key(Key, Done) of
                true -> nil;
                false -> xa_air_opt_loop_rec(H, Fx)
            end,
            Iv = case (Lp =:= nil orelse Lp =:= []) of
                true -> nil;
                false -> xa_air_opt_loop_iv(Lp, Fx)
            end,
            case maps:is_key(Key, Done) of
                true -> xa_air_opt_lv_try_hdrs(al_cdr(Hdrs), Fn, Fx, Done);
                false -> case (Iv =:= nil orelse Iv =:= []) of
                    true -> xa_air_opt_lv_try_hdrs(al_cdr(Hdrs), Fn, Fx, al_put(Done, Key, true));
                    false -> case (al_at(Lp, 4) =:= entry) of
                        true -> [xa_air_opt_loop_canon_entry(Fn, Fx), Done, nil];
                        false -> R = xa_air_opt_lv_try_loop(Fn, Fx, Lp, Iv),
                        case ((R =:= nil orelse R =:= []) orelse (not al_truthy(xa_air_opt_loop_fn_ok_p(al_car(R))))) of
                            true -> xa_air_opt_lv_try_hdrs(al_cdr(Hdrs), Fn, Fx, al_put(Done, Key, true));
                            false ->
                                Vh = al_cdr(R),
                                D1 = al_put(al_put(al_put(al_put(Done, Key, true), ("vec:" ++ Vh), true), ("lsr:" ++ Vh), true), ("unroll:" ++ Vh), true),
                                [al_car(R), D1, true]
                        end
                    end
                end
            end
    end.

%% Runs the 128-bit SIMD auto-vectorization phase until no candidate loop remains or budget `left` is spent:
%% returns `(fn done count)`.
% -spec xa_air_opt_loop_vec_phase(any(), any(), integer(), integer()) -> any().
xa_air_opt_loop_vec_phase(Fn, Done, Cnt, Left) ->
    Fx = case ((Left =< 0) orelse (al_len(xa_air_fn_blocks(Fn)) > 600)) of
        true -> nil;
        false -> xa_air_opt_loop_fcx(Fn)
    end,
    case (Fx =:= nil orelse Fx =:= []) of
        true -> [Fn, Done, Cnt];
        false ->
            R = xa_air_opt_lv_try_hdrs(xa_air_opt_licm_headers(al_at(Fx, 4), al_at(Fx, 6), nil), Fn, Fx, Done),
            case (R =:= nil orelse R =:= []) of
                true -> [Fn, Done, Cnt];
                false ->
                    xa_air_opt_loop_vec_phase(
                        al_nth(0, R),
                        al_nth(1, R),
                        case al_truthy(al_nth(2, R)) of
                            true -> al_wrap((Cnt + 1));
                            false -> Cnt
                        end,
                        al_wrap((Left - 1))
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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

