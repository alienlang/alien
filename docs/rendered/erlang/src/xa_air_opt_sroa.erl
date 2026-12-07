% [Alien pure view (erlang) | 101 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_sroa_key/2, xa_air_sroa_vname/1, xa_air_sroa_imm_int/1, xa_air_sroa_imm_type/1, xa_air_sroa_dst1/1, xa_air_sroa_op_ok_p/2, xa_air_sroa_mk_root/8, xa_air_sroa_r_kind/1, xa_air_sroa_r_tag/1, xa_air_sroa_r_hdr/1, xa_air_sroa_r_slots/1, xa_air_sroa_r_elems/1, xa_air_sroa_hdr_kind/1, xa_air_sroa_kind_test/2, xa_air_sroa_fact_test/2, xa_air_sroa_count_refs/3, xa_air_sroa_scan_allocs/5, xa_air_sroa_scan_ptr_uses/6, xa_air_sroa_store_slots/8, xa_air_sroa_alloc_root/5, xa_air_sroa_vec_slots/3, xa_air_sroa_value_root/3, xa_air_sroa_scan_values/5, xa_air_sroa_add_alloc_roots/4, xa_air_sroa_values_loop/4, xa_air_sroa_ptr_loop/5, xa_air_sroa_allocs_loop/4, xa_air_sroa_discover/2, xa_air_sroa_edges/2, xa_air_sroa_inst_targets/4, xa_air_sroa_mark_edge_targets/2, xa_air_sroa_cfg_loop/5, xa_air_sroa_alias_fwds/3, xa_air_sroa_common_root/4, xa_air_sroa_alias_bparams/8, xa_air_sroa_arg_lens_p/2, xa_air_sroa_alias_blocks/8, xa_air_sroa_alias_fix/7, xa_air_sroa_seed_alias/2, xa_air_sroa_op_root/3, xa_air_sroa_ci_of/2, xa_air_sroa_cv_of/2, xa_air_sroa_pow2/2, xa_air_sroa_fold_i64/3, xa_air_sroa_fold_cmp/3, xa_air_sroa_fold_vcmp/3, xa_air_sroa_field_op/5, xa_air_sroa_hdr_load_p/2, xa_air_sroa_vec_len/1, xa_air_sroa_const_inst/4, xa_air_sroa_const_insts/6, xa_air_sroa_consts/8, xa_air_sroa_succ_names/2, xa_air_sroa_inst_succs/4, xa_air_sroa_edge_names/2, xa_air_sroa_reach/5, xa_air_sroa_alias_args/5, xa_air_sroa_alias_nested/4, xa_air_sroa_mark_bad/2, xa_air_sroa_use_action/6, xa_air_sroa_classify_insts/9, xa_air_sroa_classify_edge/6, xa_air_sroa_param_name_at/3, xa_air_sroa_classify_term/4, xa_air_sroa_classify/9, xa_air_sroa_drop_bad/4, xa_air_sroa_solve/3, xa_air_sroa_plan/5, xa_air_sroa_plan_dels/2, xa_air_sroa_plan_acts/3, xa_air_sroa_plan_aliases/5, xa_air_sroa_resolve/3, xa_air_sroa_int_in_p/2, xa_air_sroa_subst_ops/4, xa_air_sroa_subst_blk_ref/3, xa_air_sroa_drop_args/5, xa_air_sroa_facts/4, xa_air_sroa_remat/4, xa_air_sroa_rw_insts/6, xa_air_sroa_rw_params/5, xa_air_sroa_rw_blocks/7, xa_air_sroa_blkidx/4, xa_air_sroa_all_good/2, xa_air_sroa_round/1, xa_air_sroa_fn_loop/2, xa_air_opt_sroa_fn/1, xa_air_opt_sroa_inl_kinds/2, xa_air_sroa_n_insts/4, xa_air_sroa_traps_cold_p/3, xa_air_sroa_returns_fresh_p/3, xa_air_sroa_defined_fresh_p/4, xa_air_opt_sroa_inl_rt_p/2, xa_air_sroa_st_src_a/0, xa_air_sroa_st_src_b/0, xa_air_sroa_st_src_c/0, xa_air_sroa_st_count/5, xa_air_sroa_st_count_insts/5, xa_air_sroa_st_n/3, xa_air_sroa_st_blk_p/3, xa_air_sroa_st_map/2, xa_air_sroa_selftest/0]).

%% Integer key of instruction `i` of block `b` in the per-function action maps.
xa_air_sroa_key(B, I) ->
    al_wrap((al_wrap((B * 1048576)) + I)).

%% Variable name of a `(var name)` operand, or nil for any other operand.
xa_air_sroa_vname(Op) ->
    case ((is_list(Op) andalso Op =/= []) andalso (al_car(Op) =:= var)) of
        true -> al_nth(1, Op);
        false -> nil
    end.

%% Fixnum payload of an `(imm-i k)` operand, or nil (also for a 64-bit literal outside the fixnum range, so constant
%% folding never feeds a BigInt to the `fx*` ops).
xa_air_sroa_imm_int(Op) ->
    case ((is_list(Op) andalso Op =/= []) andalso
        (al_car(Op) =:= 'imm-i') andalso
        is_number(al_nth(1, Op)) andalso
        (not is_float(al_nth(1, Op))) andalso
        al_truthy(xa_air_l_fixnum_fits(al_nth(1, Op)))) of
        true -> al_nth(1, Op);
        false -> nil
    end.

%% Type string of an `(imm-type T)` operand, or nil.
xa_air_sroa_imm_type(Op) ->
    case ((is_list(Op) andalso Op =/= []) andalso (al_car(Op) =:= 'imm-type')) of
        true -> al_str(al_nth(1, Op));
        false -> nil
    end.

%% Single destination name of an instruction, or nil when it has none or several.
xa_air_sroa_dst1(Ins) ->
    Dsts = xa_air_inst_dsts(Ins),
    case ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts))) of
        true -> xa_air_v_dst_name(al_car(Dsts));
        false -> nil
    end.

%% True when a field operand of AIR type `ty` can stand in for a read: a variable, or an immediate one instruction
%% rematerializes (`h.const` for `val`, `l.add k 0` for `i64`).
xa_air_sroa_op_ok_p(Op, Ty) ->
    Tag = case (is_list(Op) andalso Op =/= []) of
        true -> al_car(Op);
        false -> nil
    end,
    case (Tag =:= var) of
        true -> true;
        false -> case (Ty =:= "i64") of
            true -> (Tag =:= 'imm-i');
            false -> case (Ty =:= "val") of
                true -> ((Tag =:= 'imm-i') orelse
                    (Tag =:= 'imm-nil') orelse
                    (Tag =:= 'imm-t') orelse
                    (Tag =:= 'imm-sym'));
                false -> nil
            end
        end
    end.

%% Root record of one candidate: (kind tag hdr slots elems ptr def-key del-keys). `slots` maps a tagged byte offset to
%% `(type . operand)`, `elems` holds the pair fields `(car cdr)`, `ptr` names the raw allocation (or nil), `def-key`
%% keys the defining instruction and `del-keys` the allocation and its initializing stores.
xa_air_sroa_mk_root(Kind, Tag, Hdr, Slots, Elems, Ptr, DefKey, DelKeys) ->
    [Kind, Tag, Hdr, Slots, Elems, Ptr, DefKey, DelKeys].

%% Kind name of a root record.
xa_air_sroa_r_kind(R) ->
    al_nth(0, R).

%% Pointer tag of a root record.
xa_air_sroa_r_tag(R) ->
    al_nth(1, R).

%% Header word of a root record (nil for a pair).
xa_air_sroa_r_hdr(R) ->
    al_nth(2, R).

%% Tagged-offset slot map of a root record.
xa_air_sroa_r_slots(R) ->
    al_nth(3, R).

%% Pair fields `(car cdr)` of a root record.
xa_air_sroa_r_elems(R) ->
    al_nth(4, R).

%% Header kind name of a scalar-replaceable raw allocation (raw i64/f64 struct or boxed vector), or nil.
xa_air_sroa_hdr_kind(Hdr) ->
    K = (Hdr band 255),
    case (K =:= 152) of
        true -> "raw-i64-struct";
        false -> case (K =:= 120) of
            true -> "raw-f64-struct";
            false -> case (K =:= 104) of
                true -> "vec";
                false -> nil
            end
        end
    end.

%% Static result of an `h.is` / `h.check` kind test on a root ('yes, 'no, or nil when undecided), evaluated exactly as
%% H-to-L lowers the test (`xa-air-h2l-kind-spec`): a pair has pointer tag 1, every other root pointer tag 5 and the
%% header subtag of its kind (so `vec` also holds for a raw struct), and a fresh record is never nil or a number.
xa_air_sroa_kind_test(R, K) ->
    Spec = xa_air_h2l_kind_spec(K),
    Tag = xa_air_sroa_r_tag(R),
    Hdr = xa_air_sroa_r_hdr(R),
    Sub = case (Hdr =:= nil orelse Hdr =:= []) of
        true -> nil;
        false -> (Hdr band 248)
    end,
    case (Spec =:= nil orelse Spec =:= []) of
        true -> nil;
        false -> case (al_car(Spec) =:= word) of
            true -> no;
            false -> case (al_car(Spec) =:= tag) of
                true -> case (al_cdr(Spec) =:= Tag) of
                    true -> yes;
                    false -> no
                end;
                false -> case (al_car(Spec) =:= subtags) of
                    true -> case ((Tag =:= 5) andalso
                        (not (Sub =:= nil orelse Sub =:= [])) andalso
                        al_truthy(xa_air_sroa_int_in_p(Sub, al_cdr(Spec)))) of
                        true -> yes;
                        false -> no
                    end;
                    false -> case (al_car(Spec) =:= number) of
                        true -> no;
                        false -> case (al_car(Spec) =:= list) of
                            true -> case (Tag =:= 1) of
                                true -> yes;
                                false -> no
                            end;
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Static truth of an `h.refine` / `h.check` fact on a root: kind and pointer-tag facts are decided, any other fact is not.
xa_air_sroa_fact_test(R, F) ->
    case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "kind")) of
        true -> xa_air_sroa_kind_test(R, al_nth(1, F));
        false -> case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "tag")) of
            true -> case (al_nth(1, F) =:= xa_air_sroa_r_tag(R)) of
                true -> yes;
                false -> no
            end;
            false -> nil
        end
    end.

%% Adds one to `cnt[name]` for each `(var name)` of `ops` (block-reference arguments included) that `keys` holds.
xa_air_sroa_count_refs(Ops, Keys, Cnt) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Cnt;
        false ->
            Op = al_car(Ops),
            Tag = case (is_list(Op) andalso Op =/= []) of
                true -> al_car(Op);
                false -> nil
            end,
            case (Tag =:= var) of
                true -> Nm = al_nth(1, Op),
                C = maps:get(Nm, Cnt, nil),
                xa_air_sroa_count_refs(
                    al_cdr(Ops),
                    Keys,
                    case maps:is_key(Nm, Keys) of
                        true ->
                            al_put(Cnt, Nm, al_wrap((case (C =:= nil orelse C =:= []) of
                        true -> 0;
                        false -> C
                    end + 1)));
                        false -> Cnt
                    end
                );
                false -> case (Tag =:= 'blk-ref') of
                    true -> xa_air_sroa_count_refs(xa_append_fast(al_nth(2, Op), al_cdr(Ops)), Keys, Cnt);
                    false -> case (Tag =:= 'sw-arm') of
                        true -> xa_air_sroa_count_refs(al_cons(al_nth(2, Op), al_cdr(Ops)), Keys, Cnt);
                        false -> xa_air_sroa_count_refs(al_cdr(Ops), Keys, Cnt)
                    end
                end
            end
    end.

%% Pass A over one block: indexes `l.alloc` results as `name -> (blk idx size hdr)`.
xa_air_sroa_scan_allocs(Insts, I, N, B, Allocs) ->
    case (I >= N) of
        true -> Allocs;
        false ->
            Ins = al_at(Insts, I),
            Args = xa_air_inst_args(Ins),
            D0 = xa_air_sroa_dst1(Ins),
            Ok = ((not (D0 =:= nil orelse D0 =:= [])) andalso
                (al_str(xa_air_inst_op(Ins)) =:= "l.alloc") andalso
                (xa_list_len(Args) =:= 2) andalso
                (not al_null(xa_air_sroa_imm_int(al_nth(0, Args)))) andalso
                (not al_null(xa_air_sroa_imm_int(al_nth(1, Args))))),
            xa_air_sroa_scan_allocs(
                Insts,
                al_wrap((I + 1)),
                N,
                B,
                case al_truthy(Ok) of
                    true -> al_put(Allocs, D0, [B, I, xa_air_sroa_imm_int(al_nth(0, Args)), xa_air_sroa_imm_int(al_nth(1, Args))]);
                    false -> Allocs
                end
            )
    end.

%% Pass B over one block: for every `l.alloc` pointer, records its `l.store`s `(b i type off val)` and `l.tag`s
%% `(b i dst tag)` and counts every reference. Returns `(stores tags refs)`.
xa_air_sroa_scan_ptr_uses(Insts, I, N, B, Allocs, St) ->
    case (I >= N) of
        true -> St;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            P = case (is_list(Args) andalso Args =/= []) of
                true ->
                    xa_air_sroa_vname(
                        case (Op =:= "l.tag") of
                            true -> al_car(Args);
                            false -> al_nth(1, Args)
                        end
                    );
                false -> nil
            end,
            Hit = ((not (P =:= nil orelse P =:= [])) andalso maps:is_key(P, Allocs)),
            Refs = xa_air_sroa_count_refs(Args, Allocs, al_nth(2, St)),
            Stores = case (al_truthy(Hit) andalso
                (Op =:= "l.store") andalso
                (xa_list_len(Args) =:= 4) andalso
                (not al_null(xa_air_sroa_imm_type(al_nth(0, Args)))) andalso
                (not al_null(xa_air_sroa_imm_int(al_nth(2, Args))))) of
                true -> al_put(al_nth(0, St), P, al_cons([B, I, xa_air_sroa_imm_type(al_nth(0, Args)), xa_air_sroa_imm_int(al_nth(2, Args)), al_nth(3, Args)], maps:get(P, al_nth(0, St), nil)));
                false -> al_nth(0, St)
            end,
            Tags = case (al_truthy(Hit) andalso
                (Op =:= "l.tag") andalso
                (xa_list_len(Args) =:= 2) andalso
                (not al_null(xa_air_sroa_dst1(Ins))) andalso
                (not al_null(xa_air_sroa_imm_int(al_nth(1, Args))))) of
                true -> al_put(al_nth(1, St), P, al_cons([B, I, xa_air_sroa_dst1(Ins), xa_air_sroa_imm_int(al_nth(1, Args))], maps:get(P, al_nth(1, St), nil)));
                false -> al_nth(1, St)
            end,
            xa_air_sroa_scan_ptr_uses(Insts, al_wrap((I + 1)), N, B, Allocs, [Stores, Tags, Refs])
    end.

%% Folds a raw allocation's stores into a tagged-offset slot map plus the keys to delete, or nil when a store is not an
%% 8-byte aligned in-bounds i64/val/f64 field write between the allocation `ai` and the tag `ti` of block `ab`, writes a
%% slot twice, or stores a value no read can rematerialize.
xa_air_sroa_store_slots(Sts, Ab, Ai, Ti, Size, Tag, Slots, Dels) ->
    case (Sts =:= nil orelse Sts =:= []) of
        true -> al_cons(Slots, Dels);
        false ->
            S = al_car(Sts),
            Ty = al_nth(2, S),
            Off = al_nth(3, S),
            Key = al_wrap((Off - Tag)),
            case ((al_nth(0, S) =:= Ab) andalso
                (al_nth(1, S) > Ai) andalso
                (al_nth(1, S) < Ti) andalso
                ((Ty =:= "i64") orelse (Ty =:= "val") orelse (Ty =:= "f64")) andalso
                (Off >= 8) andalso
                (al_wrap((Off + 8)) =< Size) andalso
                (al_mod(Off, 8) =:= 0) andalso
                (not maps:is_key(Key, Slots)) andalso
                al_truthy(xa_air_sroa_op_ok_p(al_nth(4, S), Ty))) of
                true ->
                    xa_air_sroa_store_slots(
                        al_cdr(Sts),
                        Ab,
                        Ai,
                        Ti,
                        Size,
                        Tag,
                        al_put(Slots, Key, al_cons(Ty, al_nth(4, S))),
                        al_cons(xa_air_sroa_key(al_nth(0, S), al_nth(1, S)), Dels)
                    );
                false -> nil
            end
    end.

%% Root record `(name . record)` of one tagged raw allocation, or nil when its tag, header, stores or reference count
%% (every reference must be one of its own initializing stores or its single `l.tag`) disqualify it.
xa_air_sroa_alloc_root(P, Ainfo, Stores, Tags, Refs) ->
    Tg = maps:get(P, Tags, nil),
    Sts = maps:get(P, Stores, nil),
    Nref = maps:get(P, Refs, nil),
    Ab = al_nth(0, Ainfo),
    Ai = al_nth(1, Ainfo),
    Size = al_nth(2, Ainfo),
    Hdr = al_nth(3, Ainfo),
    Kind = xa_air_sroa_hdr_kind(Hdr),
    case ((is_list(Tg) andalso Tg =/= []) andalso
        al_null(al_cdr(Tg)) andalso
        (not (Kind =:= nil orelse Kind =:= [])) andalso
        (al_nth(3, al_car(Tg)) =:= 5) andalso
        (al_nth(0, al_car(Tg)) =:= Ab) andalso
        (al_wrap(al_div(Hdr, 256)) =:= Size) andalso
        (not (Nref =:= nil orelse Nref =:= [])) andalso
        (Nref =:= al_wrap((xa_list_len(Sts) + 1)))) of
        true ->
            Sr = xa_air_sroa_store_slots(Sts, Ab, Ai, al_nth(1, al_car(Tg)), Size, 5, #{}, nil),
            case (Sr =:= nil orelse Sr =:= []) of
                true -> nil;
                false ->
                    al_cons(al_nth(2, al_car(Tg)), xa_air_sroa_mk_root(
    Kind,
    5,
    Hdr,
    al_car(Sr),
    nil,
    P,
    xa_air_sroa_key(Ab, al_nth(1, al_car(Tg))),
    al_cons(xa_air_sroa_key(Ab, Ai), al_cdr(Sr))
))
            end;
        false -> nil
    end.

%% Element slots of an `h.vec.new` root (element k at tagged offset 11+8k), or nil when an element cannot be read back.
xa_air_sroa_vec_slots(Args, K, Slots) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Slots;
        false -> case (not al_truthy(xa_air_sroa_op_ok_p(al_car(Args), "val"))) of
            true -> nil;
            false -> xa_air_sroa_vec_slots(
                al_cdr(Args),
                al_wrap((K + 1)),
                al_put(Slots, al_wrap((11 + al_wrap((K * 8)))), al_cons("val", al_car(Args)))
            )
        end
    end.

%% Root record of a fresh composite value instruction (`h.vec.new` boxed vector or `h.cons` pair), or nil.
xa_air_sroa_value_root(Op, Args, Key) ->
    case ((Op =:= "h.cons") andalso
        (xa_list_len(Args) =:= 2) andalso
        al_truthy(xa_air_sroa_op_ok_p(al_nth(0, Args), "val")) andalso
        al_truthy(xa_air_sroa_op_ok_p(al_nth(1, Args), "val"))) of
        true -> xa_air_sroa_mk_root("pair", 1, nil, #{}, Args, nil, Key, nil);
        false -> case ((Op =:= "h.vec.new") andalso (is_list(Args) andalso Args =/= [])) of
            true -> N = xa_list_len(Args),
            Slots = xa_air_sroa_vec_slots(Args, 0, al_put(#{}, 3, ["i64" | ['imm-i', N]])),
            case (Slots =:= nil orelse Slots =:= []) of
                true -> nil;
                false ->
                    xa_air_sroa_mk_root(
                        "vec",
                        5,
                        al_wrap((al_wrap((al_wrap((16 + al_wrap((N * 8)))) * 256)) + 104)),
                        Slots,
                        nil,
                        nil,
                        Key,
                        nil
                    )
            end;
            false -> nil
        end
    end.

%% Pass C over one block: collects composite value roots, the `h.refine` / `h.check` forwarding pairs `(dst . src)` and
%% `h.const` integer and symbol constants. Returns `(roots names fwds)`.
xa_air_sroa_scan_values(Insts, I, N, B, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            D0 = xa_air_sroa_dst1(Ins),
            R = case (D0 =:= nil orelse D0 =:= []) of
                true -> nil;
                false -> xa_air_sroa_value_root(Op, Args, xa_air_sroa_key(B, I))
            end,
            Src = case (D0 =:= nil orelse D0 =:= []) of
                true -> nil;
                false -> case (Op =:= "h.refine") of
                    true -> xa_air_sroa_vname(al_car(Args));
                    false -> case (Op =:= "h.check") of
                        true -> xa_air_sroa_vname(al_nth(1, Args));
                        false -> nil
                    end
                end
            end,
            xa_air_sroa_scan_values(
                Insts,
                al_wrap((I + 1)),
                N,
                B,
                [
                    case (R =:= nil orelse R =:= []) of
                        true -> al_nth(0, Acc);
                        false -> al_put(al_nth(0, Acc), D0, R)
                    end,
                    case (R =:= nil orelse R =:= []) of
                        true -> al_nth(1, Acc);
                        false -> al_cons(D0, al_nth(1, Acc))
                    end,
                    case (Src =:= nil orelse Src =:= []) of
                        true -> al_nth(2, Acc);
                        false -> al_cons(al_cons(D0, Src), al_nth(2, Acc))
                    end
                ]
            )
    end.

%% Adds the raw allocation roots of `ps` (allocation pointer names) to `(roots names fwds)`.
xa_air_sroa_add_alloc_roots(Ps, Allocs, St, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false ->
            Pr = xa_air_sroa_alloc_root(
                al_car(Ps),
                maps:get(al_car(Ps), Allocs, nil),
                al_nth(0, St),
                al_nth(1, St),
                al_nth(2, St)
            ),
            xa_air_sroa_add_alloc_roots(
                al_cdr(Ps),
                Allocs,
                St,
                case (Pr =:= nil orelse Pr =:= []) of
                    true -> Acc;
                    false ->
                        [
                            al_put(al_nth(0, Acc), al_car(Pr), al_cdr(Pr)),
                            al_cons(al_car(Pr), al_nth(1, Acc)),
                            al_nth(2, Acc)
                        ]
                end
            )
    end.

%% Discovery pass C over all blocks: composite value roots and forwarding pairs. Returns `(roots names fwds)`.
xa_air_sroa_values_loop(Blocks, B, Nb, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            xa_air_sroa_values_loop(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                xa_air_sroa_scan_values(Insts, 0, al_len(Insts), B, Acc)
            )
    end.

%% Discovery pass B over all blocks (terminators included in the reference counts). Returns `(stores tags refs)`.
xa_air_sroa_ptr_loop(Blocks, B, Nb, Allocs, St) ->
    case (B >= Nb) of
        true -> St;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            St1 = xa_air_sroa_scan_ptr_uses(Insts, 0, al_len(Insts), B, Allocs, St),
            Refs = xa_air_sroa_count_refs(xa_air_term_args(xa_air_blk_term(Blk)), Allocs, al_nth(2, St1)),
            xa_air_sroa_ptr_loop(Blocks, al_wrap((B + 1)), Nb, Allocs, [al_nth(0, St1), al_nth(1, St1), Refs])
    end.

%% Collects the `l.alloc` pointers of all blocks as `name -> (blk idx size hdr)`.
xa_air_sroa_allocs_loop(Blocks, B, Nb, Allocs) ->
    case (B >= Nb) of
        true -> Allocs;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            xa_air_sroa_allocs_loop(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                xa_air_sroa_scan_allocs(Insts, 0, al_len(Insts), B, Allocs)
            )
    end.

%% Runs candidate discovery over a function's blocks. Returns `(roots names fwds)`.
xa_air_sroa_discover(Blocks, Nb) ->
    Acc = xa_air_sroa_values_loop(Blocks, 0, Nb, [#{}, nil, nil]),
    Allocs = xa_air_sroa_allocs_loop(Blocks, 0, Nb, #{}),
    case (al_len(Allocs) =:= 0) of
        true -> Acc;
        false ->
            St = xa_air_sroa_ptr_loop(Blocks, 0, Nb, Allocs, [#{}, #{}, #{}]),
            xa_air_sroa_add_alloc_roots(maps:keys(al_nth(1, St)), Allocs, St, Acc)
    end.

%% Records every block-reference target of `ops` (and its argument list) into `inc` (name -> list of arg lists).
xa_air_sroa_edges(Ops, Inc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Inc;
        false ->
            Op = al_car(Ops),
            Tag = case (is_list(Op) andalso Op =/= []) of
                true -> al_car(Op);
                false -> nil
            end,
            case (Tag =:= 'blk-ref') of
                true -> xa_air_sroa_edges(
                    al_cdr(Ops),
                    al_put(Inc, al_nth(1, Op), al_cons(al_nth(2, Op), maps:get(al_nth(1, Op), Inc, nil)))
                );
                false -> case (Tag =:= 'sw-arm') of
                    true -> xa_air_sroa_edges(al_cons(al_nth(2, Op), al_cdr(Ops)), Inc);
                    false -> xa_air_sroa_edges(al_cdr(Ops), Inc)
                end
            end
    end.

%% Marks block-reference targets of instruction operands (handlers) as ineligible for parameter aliasing.
xa_air_sroa_inst_targets(Insts, I, N, Badt) ->
    case (I >= N) of
        true -> Badt;
        false ->
            xa_air_sroa_inst_targets(
                Insts,
                al_wrap((I + 1)),
                N,
                xa_air_sroa_mark_edge_targets(xa_air_inst_args(al_at(Insts, I)), Badt)
            )
    end.

%% Adds every block-reference target name of `ops` to the set `badt`.
xa_air_sroa_mark_edge_targets(Ops, Badt) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Badt;
        false ->
            Op = al_car(Ops),
            Tag = case (is_list(Op) andalso Op =/= []) of
                true -> al_car(Op);
                false -> nil
            end,
            case (Tag =:= 'blk-ref') of
                true -> xa_air_sroa_mark_edge_targets(al_cdr(Ops), al_put(Badt, al_nth(1, Op), true));
                false -> case (Tag =:= 'sw-arm') of
                    true -> xa_air_sroa_mark_edge_targets(al_cons(al_nth(2, Op), al_cdr(Ops)), Badt);
                    false -> xa_air_sroa_mark_edge_targets(al_cdr(Ops), Badt)
                end
            end
    end.

%% Builds `(inc . badt)`: the terminator edges into each block and the blocks whose parameters may not alias (entry,
%% handler blocks and instruction-level targets).
xa_air_sroa_cfg_loop(Blocks, B, Nb, Inc, Badt) ->
    case (B >= Nb) of
        true -> al_cons(Inc, Badt);
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Badt1 = case ((B =:= 0) orelse al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler"))) of
                true -> al_put(Badt, xa_air_blk_name(Blk), true);
                false -> Badt
            end,
            xa_air_sroa_cfg_loop(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                xa_air_sroa_edges(xa_air_term_args(xa_air_blk_term(Blk)), Inc),
                xa_air_sroa_inst_targets(Insts, 0, al_len(Insts), Badt1)
            )
    end.

%% Forwards aliases through `h.refine` / `h.check` pairs. Returns `(alias . changed)`.
xa_air_sroa_alias_fwds(Fwds, Alias, Chg) ->
    case (Fwds =:= nil orelse Fwds =:= []) of
        true -> al_cons(Alias, Chg);
        false ->
            F = al_car(Fwds),
            R = maps:get(al_cdr(F), Alias, nil),
            case ((R =:= nil orelse R =:= []) orelse maps:is_key(al_car(F), Alias)) of
                true -> xa_air_sroa_alias_fwds(al_cdr(Fwds), Alias, Chg);
                false -> xa_air_sroa_alias_fwds(al_cdr(Fwds), al_put(Alias, al_car(F), R), true)
            end
    end.

%% Common root of argument `j` over every incoming argument list, or nil when one is missing or not an alias of it.
xa_air_sroa_common_root(Arglists, J, Alias, Root) ->
    case (Arglists =:= nil orelse Arglists =:= []) of
        true -> Root;
        false ->
            Nm = xa_air_sroa_vname(al_nth(J, al_car(Arglists))),
            R = case (Nm =:= nil orelse Nm =:= []) of
                true -> nil;
                false -> maps:get(Nm, Alias, nil)
            end,
            case ((R =:= nil orelse R =:= []) orelse
                ((not (Root =:= nil orelse Root =:= [])) andalso (not (R =:= Root)))) of
                true -> nil;
                false -> xa_air_sroa_common_root(al_cdr(Arglists), J, Alias, R)
            end
    end.

%% Aliases each parameter of one block whose incoming arguments all alias one root; records it in `pmap`
%% (name -> (block . index)). Returns `(alias pmap changed)`.
xa_air_sroa_alias_bparams(Ps, J, Bname, Arglists, Nps, Alias, Pmap, Chg) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> [Alias, Pmap, Chg];
        false ->
            Nm = xa_air_v_param_name(al_car(Ps)),
            R = case (maps:is_key(Nm, Alias) orelse (Arglists =:= nil orelse Arglists =:= [])) of
                true -> nil;
                false -> xa_air_sroa_common_root(Arglists, J, Alias, nil)
            end,
            LensOk = xa_air_sroa_arg_lens_p(Arglists, Nps),
            case ((not (R =:= nil orelse R =:= [])) andalso al_truthy(LensOk)) of
                true ->
                    xa_air_sroa_alias_bparams(
                        al_cdr(Ps),
                        al_wrap((J + 1)),
                        Bname,
                        Arglists,
                        Nps,
                        al_put(Alias, Nm, R),
                        al_put(Pmap, Nm, al_cons(Bname, J)),
                        true
                    );
                false -> xa_air_sroa_alias_bparams(al_cdr(Ps), al_wrap((J + 1)), Bname, Arglists, Nps, Alias, Pmap, Chg)
            end
    end.

%% True when every incoming argument list has exactly `n` entries.
xa_air_sroa_arg_lens_p(Arglists, N) ->
    case (Arglists =:= nil orelse Arglists =:= []) of
        true -> true;
        false -> case (not (xa_list_len(al_car(Arglists)) =:= N)) of
            true -> nil;
            false -> xa_air_sroa_arg_lens_p(al_cdr(Arglists), N)
        end
    end.

%% One parameter-aliasing sweep over all eligible blocks. Returns `(alias pmap changed)`.
xa_air_sroa_alias_blocks(Blocks, B, Nb, Inc, Badt, Alias, Pmap, Chg) ->
    case (B >= Nb) of
        true -> [Alias, Pmap, Chg];
        false ->
            Blk = al_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            Ps = xa_air_blk_params(Blk),
            case ((Ps =:= nil orelse Ps =:= []) orelse maps:is_key(Bname, Badt)) of
                true -> xa_air_sroa_alias_blocks(Blocks, al_wrap((B + 1)), Nb, Inc, Badt, Alias, Pmap, Chg);
                false ->
                    R = xa_air_sroa_alias_bparams(
                        Ps,
                        0,
                        Bname,
                        maps:get(Bname, Inc, nil),
                        xa_list_len(Ps),
                        Alias,
                        Pmap,
                        Chg
                    ),
                    xa_air_sroa_alias_blocks(
                        Blocks,
                        al_wrap((B + 1)),
                        Nb,
                        Inc,
                        Badt,
                        al_nth(0, R),
                        al_nth(1, R),
                        al_nth(2, R)
                    )
            end
    end.

%% Alias fixpoint over forwarding instructions and block parameters (bounded by `fuel` sweeps).
%% Returns `(alias . pmap)`, `alias` mapping every alias name (roots included) to its root name.
% -spec xa_air_sroa_alias_fix(any(), any(), any(), any(), any(), any(), integer()) -> any().
xa_air_sroa_alias_fix(Blocks, Inc, Badt, Fwds, Alias, Pmap, Fuel) ->
    Fr = xa_air_sroa_alias_fwds(Fwds, Alias, nil),
    Br = xa_air_sroa_alias_blocks(Blocks, 0, al_len(Blocks), Inc, Badt, al_car(Fr), Pmap, nil),
    case ((Fuel > 0) andalso (al_truthy(al_cdr(Fr)) orelse al_truthy(al_nth(2, Br)))) of
        true -> xa_air_sroa_alias_fix(Blocks, Inc, Badt, Fwds, al_nth(0, Br), al_nth(1, Br), al_wrap((Fuel - 1)));
        false -> al_cons(al_nth(0, Br), al_nth(1, Br))
    end.

%% Seeds the alias map with each root naming itself.
xa_air_sroa_seed_alias(Names, Alias) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Alias;
        false -> xa_air_sroa_seed_alias(al_cdr(Names), al_put(Alias, al_car(Names), al_car(Names)))
    end.

%% Active root record of an operand (an alias of a root in `good`), or nil.
xa_air_sroa_op_root(Op, Ctx, Good) ->
    Nm = xa_air_sroa_vname(Op),
    Rn = case (Nm =:= nil orelse Nm =:= []) of
        true -> nil;
        false -> maps:get(Nm, al_nth(1, Ctx), nil)
    end,
    case ((not (Rn =:= nil orelse Rn =:= [])) andalso maps:is_key(Rn, Good)) of
        true -> maps:get(Rn, al_nth(0, Ctx), nil);
        false -> nil
    end.

%% Known i64 integer of an operand (`imm-i` or a propagated i64 constant), or nil.
xa_air_sroa_ci_of(Op, Ci) ->
    K = xa_air_sroa_imm_int(Op),
    case (not (K =:= nil orelse K =:= [])) of
        true -> K;
        false ->
            Nm = xa_air_sroa_vname(Op),
            case (Nm =:= nil orelse Nm =:= []) of
                true -> nil;
                false -> maps:get(Nm, Ci, nil)
            end
    end.

%% Known val constant of an operand as `(i . k)` or `(s . name)`, or nil.
xa_air_sroa_cv_of(Op, Cv) ->
    Tag = case (is_list(Op) andalso Op =/= []) of
        true -> al_car(Op);
        false -> nil
    end,
    case (Tag =:= 'imm-i') of
        true -> case al_null(xa_air_sroa_imm_int(Op)) of
            true -> nil;
            false -> al_cons(i, al_nth(1, Op))
        end;
        false -> case (Tag =:= 'imm-sym') of
            true -> al_cons(s, al_str(al_nth(1, Op)));
            false -> case (Tag =:= var) of
                true -> maps:get(al_nth(1, Op), Cv, nil);
                false -> nil
            end
        end
    end.

%% 2^k for 0 <= k < 62.
% -spec xa_air_sroa_pow2(integer(), integer()) -> any().
xa_air_sroa_pow2(K, Acc) ->
    case (K =< 0) of
        true -> Acc;
        false -> xa_air_sroa_pow2(al_wrap((K - 1)), al_wrap((Acc * 2)))
    end.

%% Folds an `l.shr` / `l.and` of a non-negative known i64 by a small immediate, or nil.
xa_air_sroa_fold_i64(Op, Args, Ci) ->
    A = xa_air_sroa_ci_of(al_nth(0, Args), Ci),
    K = xa_air_sroa_imm_int(al_nth(1, Args)),
    case ((A =:= nil orelse A =:= []) orelse (K =:= nil orelse K =:= []) orelse (A < 0) orelse (K < 0)) of
        true -> nil;
        false -> case ((Op =:= "l.shr") andalso (K < 62)) of
            true -> al_wrap(al_div(A, xa_air_sroa_pow2(K, 1)));
            false -> case (Op =:= "l.and") of
                true -> (A band K);
                false -> nil
            end
        end
    end.

%% Folds an integer comparison of two non-negative known i64 operands to 'true / 'false, or nil.
xa_air_sroa_fold_cmp(Op, Args, Ci) ->
    A = xa_air_sroa_ci_of(al_nth(0, Args), Ci),
    B = xa_air_sroa_ci_of(al_nth(1, Args), Ci),
    case ((A =:= nil orelse A =:= []) orelse (B =:= nil orelse B =:= []) orelse (A < 0) orelse (B < 0)) of
        true -> nil;
        false ->
            R = case (Op =:= "l.eq") of
                true -> (A =:= B);
                false -> case (Op =:= "l.ne") of
                    true -> (not (A =:= B));
                    false -> case ((Op =:= "l.uge") orelse (Op =:= "l.ge")) of
                        true -> (A >= B);
                        false -> case ((Op =:= "l.ugt") orelse (Op =:= "l.gt")) of
                            true -> (A > B);
                            false -> case ((Op =:= "l.ule") orelse (Op =:= "l.le")) of
                                true -> (A =< B);
                                false -> case ((Op =:= "l.ult") orelse (Op =:= "l.lt")) of
                                    true -> (A < B);
                                    false -> none
                                end
                            end
                        end
                    end
                end
            end,
            case (R =:= none) of
                true -> nil;
                false -> case al_truthy(R) of
                    true -> '$alien:sym:true';
                    false -> '$alien:sym:false'
                end
            end
    end.

%% Folds a fixnum comparison or identity test of two known val constants to 'true / 'false, or nil.
xa_air_sroa_fold_vcmp(Op, Args, Cv) ->
    A = xa_air_sroa_cv_of(al_nth(0, Args), Cv),
    B = xa_air_sroa_cv_of(al_nth(1, Args), Cv),
    case ((A =:= nil orelse A =:= []) orelse (B =:= nil orelse B =:= [])) of
        true -> nil;
        false -> case (Op =:= "h.eq") of
            true -> case ((al_car(A) =:= al_car(B)) andalso (al_cdr(A) =:= al_cdr(B))) of
                true -> '$alien:sym:true';
                false -> '$alien:sym:false'
            end;
            false -> case (not ((al_car(A) =:= i) andalso (al_car(B) =:= i))) of
                true -> nil;
                false -> case (Op =:= "h.fx.eq") of
                    true -> case (al_cdr(A) =:= al_cdr(B)) of
                        true -> '$alien:sym:true';
                        false -> '$alien:sym:false'
                    end;
                    false -> case (Op =:= "h.fx.lt") of
                        true -> case (al_cdr(A) < al_cdr(B)) of
                            true -> '$alien:sym:true';
                            false -> '$alien:sym:false'
                        end;
                        false -> case (Op =:= "h.fx.le") of
                            true -> case (al_cdr(A) =< al_cdr(B)) of
                                true -> '$alien:sym:true';
                                false -> '$alien:sym:false'
                            end;
                            false -> case (Op =:= "h.fx.gt") of
                                true -> case (al_cdr(A) > al_cdr(B)) of
                                    true -> '$alien:sym:true';
                                    false -> '$alien:sym:false'
                                end;
                                false -> case (Op =:= "h.fx.ge") of
                                    true -> case (al_cdr(A) >= al_cdr(B)) of
                                        true -> '$alien:sym:true';
                                        false -> '$alien:sym:false'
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

%% Field operand a read of root `r` yields, or nil: `l.load` (type `ty`, tagged offset), `h.car` / `h.cdr`, or
%% `h.vec.ref` with a known non-negative index. A header read is resolved separately.
xa_air_sroa_field_op(R, Op, Args, Ci, Cv) ->
    case (Op =:= "l.load") of
        true -> Ty = xa_air_sroa_imm_type(al_nth(0, Args)),
        Off = xa_air_sroa_imm_int(al_nth(2, Args)),
        S = case ((Ty =:= nil orelse Ty =:= []) orelse
            (Off =:= nil orelse Off =:= []) orelse
            (not (xa_list_len(Args) =:= 3))) of
            true -> nil;
            false -> maps:get(Off, xa_air_sroa_r_slots(R), nil)
        end,
        case ((is_list(S) andalso S =/= []) andalso (al_car(S) =:= Ty)) of
            true -> al_cdr(S);
            false -> nil
        end;
        false -> case ((Op =:= "h.car") andalso (xa_air_sroa_r_kind(R) =:= "pair")) of
            true -> al_nth(0, xa_air_sroa_r_elems(R));
            false -> case ((Op =:= "h.cdr") andalso (xa_air_sroa_r_kind(R) =:= "pair")) of
                true -> al_nth(1, xa_air_sroa_r_elems(R));
                false -> case ((Op =:= "h.vec.ref") andalso
                    (xa_air_sroa_r_kind(R) =:= "vec") andalso
                    (xa_list_len(Args) =:= 2)) of
                    true -> Kc = xa_air_sroa_cv_of(al_nth(1, Args), Cv),
                    K = case ((is_list(Kc) andalso Kc =/= []) andalso (al_car(Kc) =:= i)) of
                        true -> al_cdr(Kc);
                        false -> nil
                    end,
                    S_1 = case ((K =:= nil orelse K =:= []) orelse (K < 0)) of
                        true -> nil;
                        false -> maps:get(al_wrap((11 + al_wrap((K * 8)))), xa_air_sroa_r_slots(R), nil)
                    end,
                    case ((is_list(S_1) andalso S_1 =/= []) andalso (al_car(S_1) =:= "val")) of
                        true -> al_cdr(S_1);
                        false -> nil
                    end;
                    false -> nil
                end
            end
        end
    end.

%% True when an `l.load` of root `r` reads its header word.
xa_air_sroa_hdr_load_p(R, Args) ->
    ((not al_null(xa_air_sroa_r_hdr(R))) andalso
        (xa_list_len(Args) =:= 3) andalso
        (xa_air_sroa_imm_type(al_nth(0, Args)) =:= "i64") andalso
        (xa_air_sroa_imm_int(al_nth(2, Args)) =:= al_wrap((0 - xa_air_sroa_r_tag(R))))).

%% Vector length of an active vector root, from its length slot, or nil.
xa_air_sroa_vec_len(R) ->
    S = maps:get(3, xa_air_sroa_r_slots(R), nil),
    case ((xa_air_sroa_r_kind(R) =:= "vec") andalso
        (is_list(S) andalso S =/= []) andalso
        (al_car(S) =:= "i64")) of
        true -> xa_air_sroa_imm_int(al_cdr(S));
        false -> nil
    end.

%% Records the constant facts one instruction defines given the active roots: header and field reads, kind tests,
%% vector lengths and the comparisons over them. Returns `(ci cv cb)`.
xa_air_sroa_const_inst(Ins, Ctx, Good, Cs) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    D0 = xa_air_sroa_dst1(Ins),
    Ci = al_nth(0, Cs),
    Cv = al_nth(1, Cs),
    Cb = al_nth(2, Cs),
    R0 = case (is_list(Args) andalso Args =/= []) of
        true -> xa_air_sroa_op_root(al_car(Args), Ctx, Good);
        false -> nil
    end,
    R1 = case ((is_list(Args) andalso Args =/= []) andalso al_pairp(al_cdr(Args))) of
        true -> xa_air_sroa_op_root(al_nth(1, Args), Ctx, Good);
        false -> nil
    end,
    case ((D0 =:= nil orelse D0 =:= []) orelse
        maps:is_key(D0, Ci) orelse
        maps:is_key(D0, Cv) orelse
        maps:is_key(D0, Cb)) of
        true -> Cs;
        false -> case (Op =:= "h.const") of
            true -> C = xa_air_sroa_cv_of(al_car(Args), Cv),
            case (C =:= nil orelse C =:= []) of
                true -> Cs;
                false -> [Ci, al_put(Cv, D0, C), Cb]
            end;
            false -> case ((not (R1 =:= nil orelse R1 =:= [])) andalso
                (Op =:= "l.load") andalso
                al_truthy(xa_air_sroa_hdr_load_p(R1, Args))) of
                true -> [al_put(Ci, D0, xa_air_sroa_r_hdr(R1)), Cv, Cb];
                false -> case ((not (R1 =:= nil orelse R1 =:= [])) andalso (Op =:= "l.load")) of
                    true -> F = xa_air_sroa_field_op(R1, Op, Args, Ci, Cv),
                    Ty = xa_air_sroa_imm_type(al_nth(0, Args)),
                    case (F =:= nil orelse F =:= []) of
                        true -> Cs;
                        false -> case (Ty =:= "i64") of
                            true -> K = xa_air_sroa_ci_of(F, Ci),
                            case (K =:= nil orelse K =:= []) of
                                true -> Cs;
                                false -> [al_put(Ci, D0, K), Cv, Cb]
                            end;
                            false -> case (Ty =:= "val") of
                                true -> C_1 = xa_air_sroa_cv_of(F, Cv),
                                case (C_1 =:= nil orelse C_1 =:= []) of
                                    true -> Cs;
                                    false -> [Ci, al_put(Cv, D0, C_1), Cb]
                                end;
                                false -> Cs
                            end
                        end
                    end;
                    false -> case ((not (R1 =:= nil orelse R1 =:= [])) andalso
                        (Op =:= "h.is") andalso
                        (xa_air_v_op_tag(al_car(Args)) =:= 'imm-kind')) of
                        true -> K_1 = xa_air_sroa_kind_test(R1, al_str(al_nth(1, al_car(Args)))),
                        case (K_1 =:= nil orelse K_1 =:= []) of
                            true -> Cs;
                            false ->
                                [
                                    Ci,
                                    Cv,
                                    al_put(Cb, D0, case (K_1 =:= yes) of
                                        true -> '$alien:sym:true';
                                        false -> '$alien:sym:false'
                                    end)
                                ]
                        end;
                        false -> case ((not (R0 =:= nil orelse R0 =:= [])) andalso (Op =:= "h.null?")) of
                            true -> [Ci, Cv, al_put(Cb, D0, '$alien:sym:false')];
                            false -> case ((not (R0 =:= nil orelse R0 =:= [])) andalso (Op =:= "h.vec.len")) of
                                true -> N = xa_air_sroa_vec_len(R0),
                                case (N =:= nil orelse N =:= []) of
                                    true -> Cs;
                                    false -> [Ci, al_put(Cv, D0, al_cons(i, N)), Cb]
                                end;
                                false -> case ((not (R0 =:= nil orelse R0 =:= [])) andalso
                                    ((Op =:= "h.car") orelse (Op =:= "h.cdr") orelse (Op =:= "h.vec.ref"))) of
                                    true -> F_1 = xa_air_sroa_field_op(R0, Op, Args, Ci, Cv),
                                    C_2 = case (F_1 =:= nil orelse F_1 =:= []) of
                                        true -> nil;
                                        false -> xa_air_sroa_cv_of(F_1, Cv)
                                    end,
                                    case (C_2 =:= nil orelse C_2 =:= []) of
                                        true -> Cs;
                                        false -> [Ci, al_put(Cv, D0, C_2), Cb]
                                    end;
                                    false -> case ((Op =:= "l.shr") orelse (Op =:= "l.and")) of
                                        true -> K_2 = xa_air_sroa_fold_i64(Op, Args, Ci),
                                        case (K_2 =:= nil orelse K_2 =:= []) of
                                            true -> Cs;
                                            false -> [al_put(Ci, D0, K_2), Cv, Cb]
                                        end;
                                        false -> case ((al_len(Op) > 2) andalso (al_sub(Op, 0, 2) =:= "l.") andalso (xa_list_len(Args) =:= 2)) of
                                            true -> T1 = xa_air_sroa_fold_cmp(Op, Args, Ci),
                                            case (T1 =:= nil orelse T1 =:= []) of
                                                true -> Cs;
                                                false -> [Ci, Cv, al_put(Cb, D0, T1)]
                                            end;
                                            false -> case ((al_len(Op) > 2) andalso (al_sub(Op, 0, 2) =:= "h.") andalso (xa_list_len(Args) =:= 2)) of
                                                true -> T1_1 = xa_air_sroa_fold_vcmp(Op, Args, Cv),
                                                case (T1_1 =:= nil orelse T1_1 =:= []) of
                                                    true -> Cs;
                                                    false -> [Ci, Cv, al_put(Cb, D0, T1_1)]
                                                end;
                                                false -> Cs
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

%% Constant sweep over one block's instructions.
xa_air_sroa_const_insts(Insts, I, N, Ctx, Good, Cs) ->
    case (I >= N) of
        true -> Cs;
        false ->
            xa_air_sroa_const_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Ctx,
                Good,
                xa_air_sroa_const_inst(al_at(Insts, I), Ctx, Good, Cs)
            )
    end.

%% Constant sweeps over all blocks, repeated (bounded by `fuel`) until no new fact appears. Returns `(ci cv cb)`.
% -spec xa_air_sroa_consts(any(), any(), any(), any(), any(), any(), integer(), integer()) -> any().
xa_air_sroa_consts(Blocks, B, Nb, Ctx, Good, Cs, Fuel, N0) ->
    case (B >= Nb) of
        true ->
            N1 = al_wrap((al_len(al_nth(0, Cs)) + al_wrap((al_len(al_nth(1, Cs)) + al_len(al_nth(2, Cs)))))),
            case ((Fuel > 0) andalso (not (N1 =:= N0))) of
                true -> xa_air_sroa_consts(Blocks, 0, Nb, Ctx, Good, Cs, al_wrap((Fuel - 1)), N1);
                false -> Cs
            end;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            xa_air_sroa_consts(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Ctx,
                Good,
                xa_air_sroa_const_insts(Insts, 0, al_len(Insts), Ctx, Good, Cs),
                Fuel,
                N0
            )
    end.

%% Successor block names of one block under the decided branches of `cb` (instruction-level targets included).
xa_air_sroa_succ_names(Blk, Cb) ->
    Term = xa_air_opt_cfold_term(xa_air_blk_term(Blk), Cb),
    Insts = xa_air_blk_insts(Blk),
    xa_air_sroa_inst_succs(Insts, 0, al_len(Insts), xa_air_sroa_edge_names(xa_air_term_args(Term), nil)).

%% Appends the instruction-level block-reference targets of `insts` to `acc`.
xa_air_sroa_inst_succs(Insts, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_air_sroa_inst_succs(
                Insts,
                al_wrap((I + 1)),
                N,
                xa_air_sroa_edge_names(xa_air_inst_args(al_at(Insts, I)), Acc)
            )
    end.

%% Prepends the block-reference target names of `ops` to `acc`.
xa_air_sroa_edge_names(Ops, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Acc;
        false ->
            Op = al_car(Ops),
            Tag = case (is_list(Op) andalso Op =/= []) of
                true -> al_car(Op);
                false -> nil
            end,
            case (Tag =:= 'blk-ref') of
                true -> xa_air_sroa_edge_names(al_cdr(Ops), al_cons(al_nth(1, Op), Acc));
                false -> case (Tag =:= 'sw-arm') of
                    true -> xa_air_sroa_edge_names(al_cons(al_nth(2, Op), al_cdr(Ops)), Acc);
                    false -> xa_air_sroa_edge_names(al_cdr(Ops), Acc)
                end
            end
    end.

%% Worklist reachability from the entry block over decided edges. Returns the set of reachable block names.
xa_air_sroa_reach(Work, Blocks, Blkidx, Cb, Seen) ->
    case (Work =:= nil orelse Work =:= []) of
        true -> Seen;
        false ->
            Nm = al_car(Work),
            case maps:is_key(Nm, Seen) of
                true -> xa_air_sroa_reach(al_cdr(Work), Blocks, Blkidx, Cb, Seen);
                false ->
                    Bi = maps:get(Nm, Blkidx, nil),
                    case (Bi =:= nil orelse Bi =:= []) of
                        true -> xa_air_sroa_reach(al_cdr(Work), Blocks, Blkidx, Cb, Seen);
                        false ->
                            xa_air_sroa_reach(
                                xa_append_fast(xa_air_sroa_succ_names(al_at(Blocks, Bi), Cb), al_cdr(Work)),
                                Blocks,
                                Blkidx,
                                Cb,
                                al_put(Seen, Nm, true)
                            )
                    end
            end
    end.

%% Positions of the operands of `args` that alias an active root, as a list of `(pos . root-name)`. An alias nested in
%% a `blk-ref` or `sw-arm` operand (an `h.case` target argument) gets position -1, which no use action accepts.
xa_air_sroa_alias_args(Args, J, Ctx, Good, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Acc;
        false ->
            Op = al_car(Args),
            Tag = case (is_list(Op) andalso Op =/= []) of
                true -> al_car(Op);
                false -> nil
            end,
            Nm = xa_air_sroa_vname(Op),
            Rn = case (Nm =:= nil orelse Nm =:= []) of
                true -> nil;
                false -> maps:get(Nm, al_nth(1, Ctx), nil)
            end,
            xa_air_sroa_alias_args(
                al_cdr(Args),
                al_wrap((J + 1)),
                Ctx,
                Good,
                case ((Tag =:= 'blk-ref') orelse (Tag =:= 'sw-arm')) of
                    true -> xa_air_sroa_alias_nested([Op], Ctx, Good, Acc);
                    false -> case ((not (Rn =:= nil orelse Rn =:= [])) andalso maps:is_key(Rn, Good)) of
                        true -> al_cons(al_cons(J, Rn), Acc);
                        false -> Acc
                    end
                end
            )
    end.

%% Worklist walk of nested `blk-ref` / `sw-arm` operands: every active alias found is recorded at position -1.
xa_air_sroa_alias_nested(Ops, Ctx, Good, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Acc;
        false ->
            Op = al_car(Ops),
            Tag = case (is_list(Op) andalso Op =/= []) of
                true -> al_car(Op);
                false -> nil
            end,
            Nm = xa_air_sroa_vname(Op),
            Rn = case (Nm =:= nil orelse Nm =:= []) of
                true -> nil;
                false -> maps:get(Nm, al_nth(1, Ctx), nil)
            end,
            case (Tag =:= 'blk-ref') of
                true -> xa_air_sroa_alias_nested(xa_append_fast(al_nth(2, Op), al_cdr(Ops)), Ctx, Good, Acc);
                false -> case (Tag =:= 'sw-arm') of
                    true -> xa_air_sroa_alias_nested(al_cons(al_nth(2, Op), al_cdr(Ops)), Ctx, Good, Acc);
                    false -> case ((not (Rn =:= nil orelse Rn =:= [])) andalso maps:is_key(Rn, Good)) of
                        true -> xa_air_sroa_alias_nested(al_cdr(Ops), Ctx, Good, al_cons(al_cons(-1, Rn), Acc));
                        false -> xa_air_sroa_alias_nested(al_cdr(Ops), Ctx, Good, Acc)
                    end
                end
            end
    end.

%% Marks every root of a `(pos . root)` list bad.
xa_air_sroa_mark_bad(Hits, Bad) ->
    case (Hits =:= nil orelse Hits =:= []) of
        true -> Bad;
        false -> xa_air_sroa_mark_bad(al_cdr(Hits), al_put(Bad, al_cdr(al_car(Hits)), true))
    end.

%% Rewrite action for one use of root `r` at operand `pos` of instruction `ins`, or nil when the use escapes:
%% 'del (a decided forwarding check whose result `alias` maps to the same root `rn`), `(rep inst)` or
%% `(val dst type operand)` for a field read.
xa_air_sroa_use_action(R, Rn, Pos, Ins, Cs, Alias) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    Dsts = xa_air_inst_dsts(Ins),
    Src = xa_air_inst_src(Ins),
    Ci = al_nth(0, Cs),
    Cv = al_nth(1, Cs),
    case (Pos < 0) of
        true -> nil;
        false -> case (not ((is_list(Dsts) andalso Dsts =/= []) andalso al_null(al_cdr(Dsts)))) of
            true -> nil;
            false -> case (((Op =:= "h.refine") orelse (Op =:= "h.check")) andalso
                (not (maps:get(xa_air_v_dst_name(al_car(Dsts)), Alias, nil) =:= Rn))) of
                true -> nil;
                false -> case ((Op =:= "h.refine") andalso
                    (Pos =:= 0) andalso
                    (xa_air_v_op_tag(al_nth(1, Args)) =:= 'imm-fact')) of
                    true -> case (xa_air_sroa_fact_test(R, al_nth(1, al_nth(1, Args))) =:= yes) of
                        true -> del;
                        false -> nil
                    end;
                    false -> case ((Op =:= "h.check") andalso (Pos =:= 1) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-kind')) of
                        true -> case (xa_air_sroa_kind_test(R, al_str(al_nth(1, al_car(Args)))) =:= yes) of
                            true -> del;
                            false -> nil
                        end;
                        false -> case ((Op =:= "h.is") andalso (Pos =:= 1) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-kind')) of
                            true -> K = xa_air_sroa_kind_test(R, al_str(al_nth(1, al_car(Args)))),
                            case (K =:= nil orelse K =:= []) of
                                true -> nil;
                                false -> [rep, xa_air_opt_h_b1_fold_inst(Dsts, Src, nil, (K =:= yes))]
                            end;
                            false -> case ((Op =:= "h.null?") andalso (Pos =:= 0)) of
                                true -> [rep, xa_air_opt_h_b1_fold_inst(Dsts, Src, nil, nil)];
                                false -> case ((Op =:= "l.load") andalso (Pos =:= 1) andalso al_truthy(xa_air_sroa_hdr_load_p(R, Args))) of
                                    true -> [rep, xa_air_mk_inst(Dsts, "l.add", [['imm-i', xa_air_sroa_r_hdr(R)], ['imm-i', 0]], nil, Src, nil)];
                                    false -> case ((Op =:= "h.vec.len") andalso (Pos =:= 0) andalso (not al_null(xa_air_sroa_vec_len(R)))) of
                                        true -> C = ['imm-i', xa_air_sroa_vec_len(R)],
                                        [rep, xa_air_mk_inst(Dsts, "h.const", [C], ["fix"], Src, nil)];
                                        false -> case (((Op =:= "l.load") andalso (Pos =:= 1)) orelse
                                            ((Pos =:= 0) andalso ((Op =:= "h.car") orelse (Op =:= "h.cdr") orelse (Op =:= "h.vec.ref")))) of
                                            true -> F = xa_air_sroa_field_op(R, Op, Args, Ci, Cv),
                                            Ty = case (Op =:= "l.load") of
                                                true -> xa_air_sroa_imm_type(al_nth(0, Args));
                                                false -> "val"
                                            end,
                                            case (F =:= nil orelse F =:= []) of
                                                true -> nil;
                                                false -> [val, xa_air_v_dst_name(al_car(Dsts)), Ty, F]
                                            end;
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
    end.

%% Classifies the instructions of one reachable block. Returns `(bad acts)`, `acts` mapping a root name to its list of
%% `(key . action)`.
xa_air_sroa_classify_insts(Insts, I, N, B, Ctx, Good, Cs, Bad, Acts) ->
    case (I >= N) of
        true -> [Bad, Acts];
        false ->
            Ins = al_at(Insts, I),
            Hits = xa_air_sroa_alias_args(xa_air_inst_args(Ins), 0, Ctx, Good, nil),
            case (Hits =:= nil orelse Hits =:= []) of
                true -> xa_air_sroa_classify_insts(Insts, al_wrap((I + 1)), N, B, Ctx, Good, Cs, Bad, Acts);
                false -> case al_pairp(al_cdr(Hits)) of
                    true -> xa_air_sroa_classify_insts(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        B,
                        Ctx,
                        Good,
                        Cs,
                        xa_air_sroa_mark_bad(Hits, Bad),
                        Acts
                    );
                    false -> Rn = al_cdr(al_car(Hits)),
                    A = xa_air_sroa_use_action(
                        maps:get(Rn, al_nth(0, Ctx), nil),
                        Rn,
                        al_car(al_car(Hits)),
                        Ins,
                        Cs,
                        al_nth(1, Ctx)
                    ),
                    case (A =:= nil orelse A =:= []) of
                        true ->
                            xa_air_sroa_classify_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                B,
                                Ctx,
                                Good,
                                Cs,
                                al_put(Bad, Rn, true),
                                Acts
                            );
                        false ->
                            xa_air_sroa_classify_insts(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                B,
                                Ctx,
                                Good,
                                Cs,
                                Bad,
                                al_put(Acts, Rn, al_cons(al_cons(xa_air_sroa_key(B, I), A), maps:get(Rn, Acts, nil)))
                            )
                    end
                end
            end
    end.

%% Checks the block-reference arguments of a reachable terminator: an active alias may only flow into a parameter that
%% aliases the same root. Returns the updated bad set.
xa_air_sroa_classify_edge(Bname, Args, J, Ctx, Good, Bad) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> Bad;
        false ->
            Nm = xa_air_sroa_vname(al_car(Args)),
            Rn = case (Nm =:= nil orelse Nm =:= []) of
                true -> nil;
                false -> maps:get(Nm, al_nth(1, Ctx), nil)
            end,
            Pn = xa_air_sroa_param_name_at(Ctx, Bname, J),
            Ok = ((Rn =:= nil orelse Rn =:= []) orelse
                (not maps:is_key(Rn, Good)) orelse
                ((not (Pn =:= nil orelse Pn =:= [])) andalso
                    maps:is_key(Pn, al_nth(4, Ctx)) andalso
                    (maps:get(Pn, al_nth(1, Ctx), nil) =:= Rn))),
            xa_air_sroa_classify_edge(
                Bname,
                al_cdr(Args),
                al_wrap((J + 1)),
                Ctx,
                Good,
                case al_truthy(Ok) of
                    true -> Bad;
                    false -> al_put(Bad, Rn, true)
                end
            )
    end.

%% Name of parameter `j` of block `bname`, or nil.
xa_air_sroa_param_name_at(Ctx, Bname, J) ->
    Bi = maps:get(Bname, al_nth(3, Ctx), nil),
    case (Bi =:= nil orelse Bi =:= []) of
        true -> nil;
        false ->
            P = al_nth(J, xa_air_blk_params(al_at(al_nth(2, Ctx), Bi))),
            case (P =:= nil orelse P =:= []) of
                true -> nil;
                false -> xa_air_v_param_name(P)
            end
    end.

%% Checks all operands of a reachable terminator (decided branches folded first): a direct alias operand escapes.
xa_air_sroa_classify_term(Ops, Ctx, Good, Bad) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Bad;
        false ->
            Op = al_car(Ops),
            Tag = case (is_list(Op) andalso Op =/= []) of
                true -> al_car(Op);
                false -> nil
            end,
            case (Tag =:= 'blk-ref') of
                true -> xa_air_sroa_classify_term(
                    al_cdr(Ops),
                    Ctx,
                    Good,
                    xa_air_sroa_classify_edge(al_nth(1, Op), al_nth(2, Op), 0, Ctx, Good, Bad)
                );
                false -> case (Tag =:= 'sw-arm') of
                    true -> xa_air_sroa_classify_term(al_cons(al_nth(2, Op), al_cdr(Ops)), Ctx, Good, Bad);
                    false -> xa_air_sroa_classify_term(
                        al_cdr(Ops),
                        Ctx,
                        Good,
                        xa_air_sroa_mark_bad(xa_air_sroa_alias_args([Op], 0, Ctx, Good, nil), Bad)
                    )
                end
            end
    end.

%% Classifies every reachable block. Returns `(bad acts)`.
xa_air_sroa_classify(Blocks, B, Nb, Ctx, Good, Cs, Reach, Bad, Acts) ->
    case (B >= Nb) of
        true -> [Bad, Acts];
        false ->
            Blk = al_at(Blocks, B),
            case (not maps:is_key(xa_air_blk_name(Blk), Reach)) of
                true -> xa_air_sroa_classify(Blocks, al_wrap((B + 1)), Nb, Ctx, Good, Cs, Reach, Bad, Acts);
                false ->
                    Insts = xa_air_blk_insts(Blk),
                    R = xa_air_sroa_classify_insts(Insts, 0, al_len(Insts), B, Ctx, Good, Cs, Bad, Acts),
                    Term = xa_air_opt_cfold_term(xa_air_blk_term(Blk), al_nth(2, Cs)),
                    Bad2 = xa_air_sroa_classify_term(xa_air_term_args(Term), Ctx, Good, al_nth(0, R)),
                    xa_air_sroa_classify(Blocks, al_wrap((B + 1)), Nb, Ctx, Good, Cs, Reach, Bad2, al_nth(1, R))
            end
    end.

%% Removes the roots of `names` that `bad` holds from the active set. Returns `(good . removed-any)`.
xa_air_sroa_drop_bad(Names, Bad, Good, Chg) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(Good, Chg);
        false -> case (maps:is_key(al_car(Names), Bad) andalso maps:is_key(al_car(Names), Good)) of
            true -> xa_air_sroa_drop_bad(al_cdr(Names), Bad, maps:remove(al_car(Names), Good), true);
            false -> xa_air_sroa_drop_bad(al_cdr(Names), Bad, Good, Chg)
        end
    end.

%% Shrinks the active root set to a fixed point: constant facts and reachability come from the active roots only, and a
%% root with an escaping use in a reachable block leaves the set. Returns `(good cs reach acts)`.
% -spec xa_air_sroa_solve(any(), any(), integer()) -> any().
xa_air_sroa_solve(Ctx, Good, Fuel) ->
    Blocks = al_nth(2, Ctx),
    Nb = al_len(Blocks),
    Cs = xa_air_sroa_consts(Blocks, 0, Nb, Ctx, Good, [#{}, #{}, #{}], 6, 0),
    Reach = xa_air_sroa_reach([xa_air_blk_name(al_at(Blocks, 0))], Blocks, al_nth(3, Ctx), al_nth(2, Cs), #{}),
    Cr = xa_air_sroa_classify(Blocks, 0, Nb, Ctx, Good, Cs, Reach, #{}, #{}),
    Dr = xa_air_sroa_drop_bad(al_nth(5, Ctx), al_nth(0, Cr), Good, nil),
    case (al_truthy(al_cdr(Dr)) andalso (Fuel > 0) andalso (al_len(al_car(Dr)) > 0)) of
        true -> xa_air_sroa_solve(Ctx, al_car(Dr), al_wrap((Fuel - 1)));
        false ->
            [
                case al_truthy(al_cdr(Dr)) of
                    true -> #{};
                    false -> Good
                end,
                Cs,
                Reach,
                al_nth(1, Cr)
            ]
    end.

%% Builds the rewrite tables of the surviving roots: `(act subst dead drop)` with `act` (key -> action), `subst`
%% (field read dst -> variable), `dead` (alias names) and `drop` (block name -> dropped parameter indices).
xa_air_sroa_plan(Names, Ctx, Good, Acts, Tbl) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Tbl;
        false ->
            Rn = al_car(Names),
            case (not maps:is_key(Rn, Good)) of
                true -> xa_air_sroa_plan(al_cdr(Names), Ctx, Good, Acts, Tbl);
                false ->
                    R = maps:get(Rn, al_nth(0, Ctx), nil),
                    Act0 = xa_air_sroa_plan_dels(al_cons(al_nth(6, R), al_nth(7, R)), al_nth(0, Tbl)),
                    St = xa_air_sroa_plan_acts(maps:get(Rn, Acts, nil), Act0, al_nth(1, Tbl)),
                    xa_air_sroa_plan(
                        al_cdr(Names),
                        Ctx,
                        Good,
                        Acts,
                        [al_car(St), al_cdr(St), al_nth(2, Tbl), al_nth(3, Tbl)]
                    )
            end
    end.

%% Marks the defining, allocation and store instruction keys of a surviving root for deletion.
xa_air_sroa_plan_dels(Keys, Act) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Act;
        false -> xa_air_sroa_plan_dels(al_cdr(Keys), al_put(Act, al_car(Keys), del))
    end.

%% Adds one root's use actions to `act`, routing variable field reads into `subst`. Returns `(act . subst)`.
xa_air_sroa_plan_acts(As, Act, Subst) ->
    case (As =:= nil orelse As =:= []) of
        true -> al_cons(Act, Subst);
        false ->
            K = al_car(al_car(As)),
            A = al_cdr(al_car(As)),
            case ((is_list(A) andalso A =/= []) andalso
                (al_car(A) =:= val) andalso
                (xa_air_v_op_tag(al_nth(3, A)) =:= var)) of
                true -> xa_air_sroa_plan_acts(al_cdr(As), al_put(Act, K, del), al_put(Subst, al_nth(1, A), al_nth(3, A)));
                false -> xa_air_sroa_plan_acts(al_cdr(As), al_put(Act, K, A), Subst)
            end
    end.

%% Collects the dead alias names and dropped block parameters of the surviving roots by walking the alias names.
xa_air_sroa_plan_aliases(Anames, Ctx, Good, Dead, Drop) ->
    case (Anames =:= nil orelse Anames =:= []) of
        true -> al_cons(Dead, Drop);
        false ->
            Nm = al_car(Anames),
            Rn = maps:get(Nm, al_nth(1, Ctx), nil),
            Pp = maps:get(Nm, al_nth(4, Ctx), nil),
            case (not maps:is_key(Rn, Good)) of
                true -> xa_air_sroa_plan_aliases(al_cdr(Anames), Ctx, Good, Dead, Drop);
                false ->
                    xa_air_sroa_plan_aliases(
                        al_cdr(Anames),
                        Ctx,
                        Good,
                        al_put(Dead, Nm, true),
                        case (Pp =:= nil orelse Pp =:= []) of
                            true -> Drop;
                            false -> al_put(Drop, al_car(Pp), al_cons(al_cdr(Pp), maps:get(al_car(Pp), Drop, nil)))
                        end
                    )
            end
    end.

%% Resolves an operand through the substitution map (bounded chain walk).
% -spec xa_air_sroa_resolve(any(), any(), integer()) -> any().
xa_air_sroa_resolve(Op, Subst, Fuel) ->
    Nm = xa_air_sroa_vname(Op),
    Rep = case (Nm =:= nil orelse Nm =:= []) of
        true -> nil;
        false -> maps:get(Nm, Subst, nil)
    end,
    case ((Rep =:= nil orelse Rep =:= []) orelse (Fuel =< 0)) of
        true -> Op;
        false -> xa_air_sroa_resolve(Rep, Subst, al_wrap((Fuel - 1)))
    end.

%% True when integer `j` occurs in list `xs`.
xa_air_sroa_int_in_p(J, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= J) of
            true -> true;
            false -> xa_air_sroa_int_in_p(J, al_cdr(Xs))
        end
    end.

%% Substitutes operands, dropping the arguments of removed parameters inside block references.
xa_air_sroa_subst_ops(Ops, Subst, Drop, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Op = al_car(Ops),
            Tag = case (is_list(Op) andalso Op =/= []) of
                true -> al_car(Op);
                false -> nil
            end,
            xa_air_sroa_subst_ops(
                al_cdr(Ops),
                Subst,
                Drop,
                al_cons(case (Tag =:= var) of
                    true -> xa_air_sroa_resolve(Op, Subst, 64);
                    false -> case (Tag =:= 'blk-ref') of
                        true -> xa_air_sroa_subst_blk_ref(Op, Subst, Drop);
                        false -> case ((Tag =:= 'sw-arm') andalso (xa_air_v_op_tag(al_nth(2, Op)) =:= 'blk-ref')) of
                            true -> ['sw-arm', al_nth(1, Op), xa_air_sroa_subst_blk_ref(al_nth(2, Op), Subst, Drop)];
                            false -> Op
                        end
                    end
                end, Acc)
            )
    end.

%% Block reference with the arguments of its target's removed parameters dropped and the rest substituted.
xa_air_sroa_subst_blk_ref(Op, Subst, Drop) ->
    [
        'blk-ref',
        al_nth(1, Op),
        xa_air_sroa_drop_args(al_nth(2, Op), 0, maps:get(al_nth(1, Op), Drop, nil), Subst, nil)
    ].

%% Block-reference argument list without the dropped indices, the rest substituted.
xa_air_sroa_drop_args(Args, J, Dj, Subst, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xa_air_sroa_int_in_p(J, Dj)) of
            true -> xa_air_sroa_drop_args(al_cdr(Args), al_wrap((J + 1)), Dj, Subst, Acc);
            false -> xa_air_sroa_drop_args(
                al_cdr(Args),
                al_wrap((J + 1)),
                Dj,
                Subst,
                al_cons(xa_air_sroa_resolve(al_car(Args), Subst, 64), Acc)
            )
        end
    end.

%% Facts with `len-of` references renamed through `subst` and dropped when they name a dead alias or a non-variable.
xa_air_sroa_facts(Facts, Subst, Dead, Acc) ->
    case (Facts =:= nil orelse Facts =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Facts),
            case ((is_list(F) andalso F =/= []) andalso (al_car(F) =:= "len-of") andalso al_pairp(al_cdr(F))) of
                true ->
                    Rep = xa_air_sroa_resolve([var, al_nth(1, F)], Subst, 64),
                    xa_air_sroa_facts(
                        al_cdr(Facts),
                        Subst,
                        Dead,
                        case ((not (al_car(Rep) =:= var)) orelse maps:is_key(al_nth(1, Rep), Dead)) of
                            true -> Acc;
                            false -> al_cons(["len-of", al_nth(1, Rep)], Acc)
                        end
                    );
                false -> xa_air_sroa_facts(al_cdr(Facts), Subst, Dead, al_cons(F, Acc))
            end
    end.

%% Materializes a non-variable field operand read into `dst` of type `ty` (`h.const` or `l.add k 0`).
xa_air_sroa_remat(Dst, Ty, Op, Src) ->
    case (Ty =:= "i64") of
        true -> xa_air_mk_inst([[Dst, "i64"]], "l.add", [Op, ['imm-i', 0]], nil, Src, nil);
        false -> xa_air_mk_inst([[Dst, "val"]], "h.const", [Op], nil, Src, nil)
    end.

%% Rewrites one block's instructions under the plan. Returns the new instruction list (reversed in `acc`).
xa_air_sroa_rw_insts(Insts, I, N, B, Tbl, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_at(Insts, I),
            A = maps:get(xa_air_sroa_key(B, I), al_nth(0, Tbl), nil),
            Subst = al_nth(1, Tbl),
            case (A =:= del) of
                true -> xa_air_sroa_rw_insts(Insts, al_wrap((I + 1)), N, B, Tbl, Acc);
                false -> case ((is_list(A) andalso A =/= []) andalso (al_car(A) =:= rep)) of
                    true -> xa_air_sroa_rw_insts(Insts, al_wrap((I + 1)), N, B, Tbl, al_cons(al_nth(1, A), Acc));
                    false -> case ((is_list(A) andalso A =/= []) andalso (al_car(A) =:= val)) of
                        true -> xa_air_sroa_rw_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            B,
                            Tbl,
                            al_cons(xa_air_sroa_remat(
                                al_nth(1, A),
                                al_nth(2, A),
                                xa_air_sroa_resolve(al_nth(3, A), Subst, 64),
                                xa_air_inst_src(Ins)
                            ), Acc)
                        );
                        false -> xa_air_sroa_rw_insts(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            B,
                            Tbl,
                            al_cons(xa_air_mk_inst(
                                xa_air_inst_dsts(Ins),
                                xa_air_inst_op(Ins),
                                xa_air_sroa_subst_ops(xa_air_inst_args(Ins), Subst, al_nth(3, Tbl), nil),
                                xa_air_sroa_facts(xa_air_inst_facts(Ins), Subst, al_nth(2, Tbl), nil),
                                xa_air_inst_src(Ins),
                                xa_air_inst_attrs(Ins)
                            ), Acc)
                        )
                    end
                end
            end
    end.

%% Block parameters without the dropped indices, the `len-of` facts of the rest renamed like instruction facts.
xa_air_sroa_rw_params(Ps, J, Dj, Tbl, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(xa_air_sroa_int_in_p(J, Dj)) of
            true -> xa_air_sroa_rw_params(al_cdr(Ps), al_wrap((J + 1)), Dj, Tbl, Acc);
            false -> P = al_car(Ps),
            xa_air_sroa_rw_params(
                al_cdr(Ps),
                al_wrap((J + 1)),
                Dj,
                Tbl,
                al_cons(case (al_pairp(al_cdr(P)) andalso al_pairp(al_cdr(al_cdr(P)))) of
                    true -> [al_nth(0, P), al_nth(1, P), xa_air_sroa_facts(al_nth(2, P), al_nth(1, Tbl), al_nth(2, Tbl), nil)];
                    false -> P
                end, Acc)
            )
        end
    end.

%% Rewrites every reachable block (decided branches become jumps) and drops the unreachable ones.
xa_air_sroa_rw_blocks(Blocks, B, Nb, Reach, Cb, Tbl, Acc) ->
    case (B >= Nb) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            Blk = al_at(Blocks, B),
            Bname = xa_air_blk_name(Blk),
            case (not maps:is_key(Bname, Reach)) of
                true -> xa_air_sroa_rw_blocks(Blocks, al_wrap((B + 1)), Nb, Reach, Cb, Tbl, Acc);
                false ->
                    Insts = xa_air_blk_insts(Blk),
                    Term = xa_air_opt_cfold_term(xa_air_blk_term(Blk), Cb),
                    Nterm = xa_air_mk_term(
                        xa_air_term_op(Term),
                        xa_air_sroa_subst_ops(xa_air_term_args(Term), al_nth(1, Tbl), al_nth(3, Tbl), nil),
                        xa_air_term_src(Term),
                        xa_air_term_attrs(Term)
                    ),
                    Nblk = xa_air_mk_blk(
                        xa_air_blk_id(Blk),
                        Bname,
                        xa_air_sroa_rw_params(xa_air_blk_params(Blk), 0, maps:get(Bname, al_nth(3, Tbl), nil), Tbl, nil),
                        xa_air_list_to_vec(xa_air_sroa_rw_insts(Insts, 0, al_len(Insts), B, Tbl, nil)),
                        Nterm,
                        xa_air_blk_attrs(Blk)
                    ),
                    xa_air_sroa_rw_blocks(Blocks, al_wrap((B + 1)), Nb, Reach, Cb, Tbl, al_cons(Nblk, Acc))
            end
    end.

%% Block-name index of a block vector, rebuilt here because an inliner may leave the function's own index stale.
xa_air_sroa_blkidx(Blocks, B, Nb, Idx) ->
    case (B >= Nb) of
        true -> Idx;
        false -> xa_air_sroa_blkidx(Blocks, al_wrap((B + 1)), Nb, al_put(Idx, xa_air_blk_name(al_at(Blocks, B)), B))
    end.

%% Initial active set: every discovered root.
xa_air_sroa_all_good(Names, Good) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Good;
        false -> xa_air_sroa_all_good(al_cdr(Names), al_put(Good, al_car(Names), true))
    end.

%% One SROA round over a function: discovery, aliasing, the escape fixed point and the rewrite. Returns `fn` itself when
%% no root survives.
xa_air_sroa_round(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    Disc = xa_air_sroa_discover(Blocks, Nb),
    Names = al_nth(1, Disc),
    case (Names =:= nil orelse Names =:= []) of
        true -> Fn;
        false ->
            Cfg = xa_air_sroa_cfg_loop(Blocks, 0, Nb, #{}, #{}),
            Af = xa_air_sroa_alias_fix(
                Blocks,
                al_car(Cfg),
                al_cdr(Cfg),
                al_nth(2, Disc),
                xa_air_sroa_seed_alias(Names, #{}),
                #{},
                8
            ),
            Blkidx = xa_air_sroa_blkidx(Blocks, 0, Nb, #{}),
            Ctx = [al_nth(0, Disc), al_car(Af), Blocks, Blkidx, al_cdr(Af), Names],
            Sv = xa_air_sroa_solve(Ctx, xa_air_sroa_all_good(Names, #{}), al_wrap((xa_list_len(Names) + 1))),
            Good = al_nth(0, Sv),
            case (al_len(Good) =:= 0) of
                true -> Fn;
                false ->
                    T0 = xa_air_sroa_plan(Names, Ctx, Good, al_nth(3, Sv), [#{}, #{}, #{}, #{}]),
                    Dd = xa_air_sroa_plan_aliases(maps:keys(al_car(Af)), Ctx, Good, #{}, #{}),
                    Tbl = [al_nth(0, T0), al_nth(1, T0), al_car(Dd), al_cdr(Dd)],
                    xa_air_opt_rebuild_fn(
                        Fn,
                        xa_air_sroa_rw_blocks(Blocks, 0, Nb, al_nth(2, Sv), al_nth(2, al_nth(1, Sv)), Tbl, nil)
                    )
            end
    end.

%% Repeats SROA rounds (bounded by `fuel`) so a record that only escaped into another record's fields (`Point` inside
%% `Rect`) is replaced once its container is gone.
% -spec xa_air_sroa_fn_loop(any(), integer()) -> any().
xa_air_sroa_fn_loop(Fn, Fuel) ->
    case (Fuel =< 0) of
        true -> Fn;
        false ->
            R = xa_air_sroa_round(Fn),
            case (R =:= Fn) of
                true -> Fn;
                false -> xa_air_sroa_fn_loop(R, al_wrap((Fuel - 1)))
            end
    end.

%% Public per-function entry: scalar-replaces non-escaping fresh records of `-O2` (`loop-opt`) functions, returning
%% other functions (the runtime, `-O1` code) unchanged.
xa_air_opt_sroa_fn(Fn) ->
    case al_truthy(xa_air_opt_licm_tag_p(xa_air_fn_attrs(Fn), "loop-opt")) of
        true -> xa_air_sroa_fn_loop(Fn, 4);
        false -> Fn
    end.

%% Data-kind table for a multi-block inline candidate. An `-O2` (`loop-opt`) user callee is marked `rt-ok`, admitting
%% the boxing and checked-read slow paths of its inlined struct reads (`xa-air-opt-sroa-inl-rt-p`). It is also marked
%% `trap-ok`, so the AIR-H inliner clones its `trap` exits as the x86-64 M4b inliner does, when those exits are all
%% `cold` (typed-parameter unboxing), the callee returns a record it allocates (a constructor or wrapper whose record
%% SROA can then replace in the caller), or it is tiny (at most 40 instructions: a guarded struct consumer such as a
%% point sum). Larger callees with error exits stay out of line, so hot callers keep their inline budget. Generated
%% struct accessors and updaters (`__xa_sv` first parameter) keep their out-of-line cold error path, and runtime
%% routines (no `loop-opt`) keep the stricter rule.
xa_air_opt_sroa_inl_kinds(Fn, DataKinds) ->
    P0 = al_car(xa_air_fn_params(Fn)),
    Blocks = xa_air_fn_blocks(Fn),
    Nb = al_len(Blocks),
    case ((not al_truthy(xa_air_opt_licm_tag_p(xa_air_fn_attrs(Fn), "loop-opt"))) orelse
        ((is_list(P0) andalso P0 =/= []) andalso (al_str(xa_air_v_param_name(P0)) =:= "__xa_sv"))) of
        true -> DataKinds;
        false -> case (al_truthy(xa_air_sroa_traps_cold_p(Blocks, 0, Nb)) orelse
            al_truthy(xa_air_sroa_returns_fresh_p(Blocks, 0, Nb)) orelse
            (xa_air_sroa_n_insts(Blocks, 0, Nb, 0) =< 40)) of
            true -> al_put(al_put(DataKinds, 'rt-ok', true), 'trap-ok', true);
            false -> al_put(DataKinds, 'rt-ok', true)
        end
    end.

%% Total instruction count of a block vector.
xa_air_sroa_n_insts(Blocks, B, Nb, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            xa_air_sroa_n_insts(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                al_wrap((Acc + al_len(xa_air_blk_insts(al_at(Blocks, B)))))
            )
    end.

%% True when every block ending in `trap` is marked `cold`.
xa_air_sroa_traps_cold_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> true;
        false ->
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            case ((not (Term =:= nil orelse Term =:= [])) andalso
                (al_str(xa_air_term_op(Term)) =:= "trap") andalso
                (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "cold")))) of
                true -> nil;
                false -> xa_air_sroa_traps_cold_p(Blocks, al_wrap((B + 1)), Nb)
            end
    end.

%% True when some block returns a record it allocates itself (`l.tag`, `h.vec.new` or `h.cons` result).
xa_air_sroa_returns_fresh_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false ->
            Blk = al_at(Blocks, B),
            Term = xa_air_blk_term(Blk),
            V = case ((not (Term =:= nil orelse Term =:= [])) andalso (al_str(xa_air_term_op(Term)) =:= "ret")) of
                true -> xa_air_sroa_vname(al_car(xa_air_term_args(Term)));
                false -> nil
            end,
            Insts = xa_air_blk_insts(Blk),
            case ((not (V =:= nil orelse V =:= [])) andalso
                al_truthy(xa_air_sroa_defined_fresh_p(Insts, 0, al_len(Insts), V))) of
                true -> true;
                false -> xa_air_sroa_returns_fresh_p(Blocks, al_wrap((B + 1)), Nb)
            end
    end.

%% True when `insts` define `v` by a fresh-record instruction.
xa_air_sroa_defined_fresh_p(Insts, I, N, V) ->
    case (I >= N) of
        true -> nil;
        false -> case (xa_air_sroa_dst1(al_at(Insts, I)) =:= V) of
            true -> Op = al_str(xa_air_inst_op(al_at(Insts, I))),
            ((Op =:= "l.tag") orelse (Op =:= "h.vec.new") orelse (Op =:= "h.cons"));
            false -> xa_air_sroa_defined_fresh_p(Insts, al_wrap((I + 1)), N, V)
        end
    end.

%% Runtime routines an AIR-H inline candidate may call: the leaf FFI whitelist, plus, for an `-O2` callee (`rt-ok`),
%% the scalar boxing/unboxing and checked-read slow paths of typed struct constructors and accessors.
xa_air_opt_sroa_inl_rt_p(RtName, DataKinds) ->
    case xa_air_opt_h_inline_leaf_rt_p(RtName) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((not al_null(maps:get('rt-ok', DataKinds, nil))) andalso
                ((RtName =:= "rt_val_to_raw_i64") orelse
                    (RtName =:= "rt_i64_to_val") orelse
                    (RtName =:= "rt_b_vec_ref")))
    end.

%% Self-test fixture functions, part 1: a raw struct read through a join, its cold slow path and its header check (all
%% replaced), the same struct returned (kept), the same struct in a function without `loop-opt` (untouched), and a
%% `vec` kind test on a raw struct (true, as H-to-L lowers it).
xa_air_sroa_st_src_a() ->
    Alloc = ("      (= (s val) (h.const (sym __struct_pt)))\n      (= (p ptr) (l.alloc (i 32) (i 8344)))\n" ++ "      (l.store (type val) p (i 8) s)\n      (l.store (type i64) p (i 16) a)\n" ++ "      (l.store (type i64) p (i 24) b)\n      (= (r val) (l.tag p (i 5)))\n"),
    Reads = ("    (block j ((q val))\n      (= (k b1) (h.is (kind raw-i64-struct) q))\n      (br k ok slow))\n" ++ "    (block ok ()\n      (= (q2 val) (h.refine q (fact (kind raw-i64-struct))))\n" ++ "      (= (h i64) (l.load (type i64) q2 (i -5)))\n      (= (sz i64) (l.shr h (i 8)))\n" ++ "      (= (big b1) (l.uge sz (i 32)))\n      (br big rd slow))\n" ++ "    (block rd ()\n      (= (x i64) (l.load (type i64) q2 (i 11)))\n" ++ "      (= (y i64) (l.load (type i64) q2 (i 19)))\n      (= (z i64) (l.add x y))\n" ++ "      (= (zv val) (l.fix.word z))\n      (ret zv))\n" ++ "    (block slow ()\n      (= (one val) (h.const (i 1)))\n" ++ "      (= (e val) (call.rt (sym rt_b_vec_ref) q one))\n      (ret e)))\n"),
    ("  (func sroa_raw ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n" ++ "    (block entry ((a i64) (b i64))\n" ++ Alloc ++ "      (jump j r))\n" ++ Reads ++ "  (func sroa_noattr ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div))\n" ++ "    (block entry ((a i64) (b i64))\n" ++ Alloc ++ "      (jump j r))\n" ++ Reads ++ "  (func sroa_ret ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n" ++ "    (block entry ((a i64) (b i64))\n" ++ Alloc ++ "      (ret r)))\n" ++ "  (func sroa_vecp ((a i64) (b i64) (y val) (n val)) -> (val)\n" ++ "    (attrs (effects read write alloc move hp trap div) loop-opt)\n" ++ "    (block entry ((a i64) (b i64) (y val) (n val))\n" ++ Alloc ++ "      (= (kv b1) (h.is (kind vec) r))\n      (br kv yes no))\n" ++ "    (block yes ()\n      (ret y))\n    (block no ()\n      (ret n)))\n").

%% Self-test fixture functions, part 2: a pair forwarded through a block parameter (replaced), two pairs merged at a join
%% (kept), a pair compared by identity (kept), and a tuple read by constant index and length (replaced).
xa_air_sroa_st_src_b() ->
    ("  (func sroa_pair ((a val) (b val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n" ++ "    (block entry ((a val) (b val))\n      (= (c val) (h.cons a b))\n      (jump j c))\n" ++ "    (block j ((d val))\n      (= (x val) (h.cdr d))\n      (ret x)))\n" ++ "  (func sroa_merge ((a val) (b val) (f b1)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n" ++ "    (block entry ((a val) (b val) (f b1))\n      (br f l r))\n" ++ "    (block l ()\n      (= (c1 val) (h.cons a b))\n      (jump j c1))\n" ++ "    (block r ()\n      (= (c2 val) (h.cons b a))\n      (jump j c2))\n" ++ "    (block j ((d val))\n      (= (x val) (h.car d))\n      (ret x)))\n" ++ "  (func sroa_eq ((a val) (b val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n" ++ "    (block entry ((a val) (b val))\n      (= (c val) (h.cons a b))\n      (= (e b1) (h.eq c c))\n" ++ "      (br e y n))\n    (block y ()\n      (= (x val) (h.car c))\n      (ret x))\n" ++ "    (block n ()\n      (ret b)))\n" ++ "  (func sroa_vec ((a val) (b val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n" ++ "    (block entry ((a val) (b val))\n      (= (s val) (h.const (sym __struct_gp)))\n" ++ "      (= (v val) (h.vec.new s a b))\n      (= (n val) (h.vec.len v))\n      (= (k val) (h.const (i 3)))\n" ++ "      (= (ok b1) (h.fx.eq n k))\n      (br ok rd bad))\n" ++ "    (block rd ()\n      (= (i2 val) (h.const (i 2)))\n      (= (x val) (h.vec.ref v i2))\n      (ret x))\n" ++ "    (block bad ()\n      (ret v)))\n").

%% Self-test fixture functions, part 3: a pair passed as an `h.case` target argument (kept: the nested block reference
%% is an escape) and a raw struct holding a non-fixnum 64-bit literal compared by `l.eq` (replaced, never folded).
xa_air_sroa_st_src_c() ->
    ("  (func sroa_case ((a val) (b val) (x val)) -> (val)\n    (attrs (effects read alloc move hp trap div) loop-opt)\n" ++ "    (block entry ((a val) (b val) (x val))\n      (= (c val) (h.cons a b))\n" ++ "      (h.case x (((i 1) (t1 c))) (default (t1 c)))\n      (jump (t1 c)))\n" ++ "    (block t1 ((p val))\n      (= (y val) (h.car p))\n      (ret y)))\n" ++ "  (func sroa_big ((a i64) (b i64)) -> (val)\n    (attrs (effects read write alloc move hp trap div) loop-opt)\n" ++ "    (block entry ((a i64) (b i64))\n      (= (s val) (h.const (sym __struct_pt)))\n" ++ "      (= (p ptr) (l.alloc (i 32) (i 8344)))\n      (l.store (type val) p (i 8) s)\n" ++ "      (l.store (type i64) p (i 16) (i 4611686018427387904))\n      (l.store (type i64) p (i 24) b)\n" ++ "      (= (r val) (l.tag p (i 5)))\n      (= (x i64) (l.load (type i64) r (i 11)))\n" ++ "      (= (e b1) (l.eq x (i 4611686018427387904)))\n      (br e y n))\n" ++ "    (block y ()\n      (= (av val) (l.fix.word a))\n      (ret av))\n" ++ "    (block n ()\n      (= (bv val) (l.fix.word b))\n      (ret bv))))\n").

%% Number of instructions with opcode `op` over all blocks of a function.
xa_air_sroa_st_count(Blocks, B, Nb, Op, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            xa_air_sroa_st_count(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Op,
                xa_air_sroa_st_count_insts(Insts, 0, al_len(Insts), Op, Acc)
            )
    end.

%% Instruction walk of `xa-air-sroa-st-count`.
xa_air_sroa_st_count_insts(Insts, I, N, Op, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_air_sroa_st_count_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Op,
                case (al_str(xa_air_inst_op(al_at(Insts, I))) =:= Op) of
                    true -> al_wrap((Acc + 1));
                    false -> Acc
                end
            )
    end.

%% Count of opcode `op` in function `fname` of module `m` (-1 when the function is missing).
xa_air_sroa_st_n(M, Fname, Op) ->
    Fn = xa_air_opt_licm_st_find_fn(M, Fname),
    case (Fn =:= nil orelse Fn =:= []) of
        true -> -1;
        false ->
            Bs = xa_air_fn_blocks(Fn),
            xa_air_sroa_st_count(Bs, 0, al_len(Bs), Op, 0)
    end.

%% True when function `fname` of module `m` has a block named `bname`.
xa_air_sroa_st_blk_p(M, Fname, Bname) ->
    Fn = xa_air_opt_licm_st_find_fn(M, Fname),
    ((not (Fn =:= nil orelse Fn =:= [])) andalso
        maps:is_key(Bname, xa_air_sroa_blkidx(xa_air_fn_blocks(Fn), 0, al_len(xa_air_fn_blocks(Fn)), #{}))).

%% Applies `xa-air-opt-sroa-fn` to every function of a module.
xa_air_sroa_st_map(Fns, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_air_sroa_st_map(al_cdr(Fns), al_cons(xa_air_opt_sroa_fn(al_car(Fns)), Acc))
    end.

%% Runs the SROA self-test: replaced fixtures lose their allocations and dead slow paths, escaping ones keep them, a
%% function without `loop-opt` is untouched, and the rewritten module passes the AIR verifier. Returns nil on success or
%% the failing check names.
xa_air_sroa_selftest() ->
    Pr = xa_air_parse_str(("(air-module st_sroa\n" ++ (xa_air_sroa_st_src_a() ++ (xa_air_sroa_st_src_b() ++ xa_air_sroa_st_src_c())))),
    case al_truthy(xa_air_err_p(Pr)) of
        true -> [("sroa-parse: " ++ al_str(al_cdr(Pr)))];
        false ->
            M0 = al_cdr(Pr),
            Fns = xa_air_sroa_st_map(xa_air_mod_funcs(M0), nil),
            M = xa_air_mk_mod(xa_air_mod_name(M0), xa_air_mod_data(M0), Fns, xa_air_mod_attrs(M0)),
            V0 = xa_air_verify_mod(M0),
            V1 = xa_air_verify_mod(M),
            xa_air_opt_licm_st_fails(
                [
                    xa_air_opt_licm_st_check((not al_null(al_car(V0))), "sroa-fixture-verify"),
                    xa_air_opt_licm_st_check((not al_null(al_car(V1))), "sroa-out-verify"),
                    xa_air_opt_licm_st_check((xa_air_sroa_st_n(M, "sroa_raw", "l.alloc") =:= 0), "sroa-raw-alloc-gone"),
                    xa_air_opt_licm_st_check((xa_air_sroa_st_n(M, "sroa_raw", "l.store") =:= 0), "sroa-raw-stores-gone"),
                    xa_air_opt_licm_st_check(
                        (xa_air_sroa_st_n(M, "sroa_raw", "call.rt") =:= 0),
                        "sroa-raw-slow-path-gone"
                    ),
                    xa_air_opt_licm_st_check((xa_air_sroa_st_n(M, "sroa_raw", "l.load") =:= 0), "sroa-raw-loads-gone"),
                    xa_air_opt_licm_st_check(
                        (xa_air_opt_licm_st_find_fn(M, "sroa_noattr") =:= xa_air_opt_licm_st_find_fn(M0, "sroa_noattr")),
                        "sroa-no-attr-untouched"
                    ),
                    xa_air_opt_licm_st_check((xa_air_sroa_st_n(M, "sroa_ret", "l.alloc") =:= 1), "sroa-returned-kept"),
                    xa_air_opt_licm_st_check(
                        case (xa_air_sroa_st_n(M, "sroa_vecp", "l.alloc") =:= 0) of
                            true ->
                                case al_truthy(xa_air_sroa_st_blk_p(M, "sroa_vecp", "yes")) of
                                    true ->
                                        (not al_truthy(xa_air_sroa_st_blk_p(M, "sroa_vecp", "no")));
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        "sroa-raw-struct-is-vec"
                    ),
                    xa_air_opt_licm_st_check(
                        (xa_air_sroa_st_n(M, "sroa_pair", "h.cons") =:= 0),
                        "sroa-pair-param-replaced"
                    ),
                    xa_air_opt_licm_st_check(
                        (xa_air_sroa_st_n(M, "sroa_merge", "h.cons") =:= 2),
                        "sroa-merged-pairs-kept"
                    ),
                    xa_air_opt_licm_st_check((xa_air_sroa_st_n(M, "sroa_eq", "h.cons") =:= 1), "sroa-identity-kept"),
                    xa_air_opt_licm_st_check(
                        (xa_air_sroa_st_n(M, "sroa_vec", "h.vec.new") =:= 0),
                        "sroa-tuple-replaced"
                    ),
                    xa_air_opt_licm_st_check((xa_air_sroa_st_n(M, "sroa_case", "h.cons") =:= 1), "sroa-hcase-arg-kept"),
                    xa_air_opt_licm_st_check(
                        case (xa_air_sroa_st_n(M, "sroa_big", "l.alloc") =:= 0) of
                            true ->
                                case (xa_air_sroa_st_n(M, "sroa_big", "l.eq") =:= 1) of
                                    true ->
                                        case al_truthy(xa_air_sroa_st_blk_p(M, "sroa_big", "y")) of
                                            true ->
                                                xa_air_sroa_st_blk_p(M, "sroa_big", "n");
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        "sroa-big-imm-not-folded"
                    )
                ],
                nil
            )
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

