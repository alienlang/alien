% [Alien pure view (erlang) | 128 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_ra_fast_mark_ecs/2, xa_air_ra_fast_mark_ec_pairs/2, xa_air_ra_fast_scan_uses/13, xa_air_ra_fast_scan_defs/13, xa_air_ra_fast_scan_insts/25, xa_air_ra_fast_scan_params/12, xa_air_ra_fast_scan_blks/21, xa_air_ra_fast_pick_local/4, xa_air_ra_fast_assign_safe/19, xa_air_ra_allocate_fast_opts/3, xa_air_ra_allocate_fast/2, xa_air_ra_chk_loc_allowed_p/6, xa_air_ra_chk_saved_roots_set/3, xa_air_ra_chk_all_present/4, xa_air_ra_chk_loc_vec/6, xa_air_ra_chk_ivs_loop/13, xa_air_ra_chk_bucket_sorted/6, xa_air_ra_chk_adj_pairs/2, xa_air_ra_chk_adj_blks/4, xa_air_ra_chk_adj_ecs/2, xa_air_ra_chk_all_buckets/5, xa_air_ra_chk_saved_root_slots_order/3, xa_air_ra_chk_moves_flags/3, xa_air_ra_chk_flag_clobs/2, xa_air_ra_chk_index_moves/2, xa_air_ra_chk_inst_uses_con/5, xa_air_ra_chk_inst_defs_con/6, xa_air_ra_chk_constraints_insts/7, xa_air_ra_chk_constraints_blks/6, xa_air_ra_chk_ae_find/2, xa_air_ra_chk_ae_missing/4, xa_air_ra_chk_ae_live/4, xa_air_ra_chk_arena_h_edges/5, xa_air_ra_chk_arena_succ_edges/6, xa_air_ra_chk_arena_cfg_blks/7, xa_air_ra_chk_arena_exits/7, xa_air_ra_chk_parcopy_movs/2, xa_air_ra_chk_parcopies/2, xa_air_ra_chk_sum_raw_sizes/4, xa_air_ra_chk_plan_has_p/3, xa_air_ra_chk_precise_vids/13, xa_air_ra_chk_live_kill/2, xa_air_ra_chk_cc_count_opnds/2, xa_air_ra_chk_cc_count_vids/2, xa_air_ra_chk_cc_count_insts/4, xa_air_ra_chk_cc_count/3, xa_air_ra_chk_cc_src_insts/5, xa_air_ra_chk_cc_src/4, xa_air_ra_chk_cc_follow/4, xa_air_ra_chk_cc_roots_loop/3, xa_air_ra_chk_cc_roots/2, xa_air_ra_chk_cls/2, xa_air_ra_chk_occ_foe/6, xa_air_ra_chk_live_count/3, xa_air_ra_chk_def_interf/9, xa_air_ra_chk_early_uses/6, xa_air_ra_chk_early_interf/5, xa_air_ra_chk_occ_kill/3, xa_air_ra_chk_occ_gen/7, xa_air_ra_chk_param_interf/8, xa_air_ra_chk_coloc/6, xa_air_ra_chk_plan_ents/8, xa_air_ra_chk_ae_live_locs_map/4, xa_air_ra_chk_precise_insts/15, xa_air_ra_chk_precise_blks/14, xa_air_ra_chk_csp_insts/5, xa_air_ra_chk_csp_map/4, xa_air_ra_chk_gc_csp_p/2, xa_air_ra_chk_save_plan/8, xa_air_ra_chk_save_slots/9, xa_air_ra_chk_plan_raw_sizes/2, xa_air_ra_chk_pairs_raw_sizes/2, xa_air_ra_chk_owned_slots/5, xa_air_ra_chk_gc_floor/5, xa_air_ra_check_result/3, xa_air_ra_check_result_core/4, xa_air_ra_chk_a64_csp_blks/6, xa_air_ra_chk_a64_csp_insts/4, xa_air_ra_chk_plan_has_gc_p/1, xa_air_ra_chk_ents_have_gc_p/1, xa_air_ra_lx_recoal_loop/5, xa_air_ra_compute_weights_impl/4, xa_air_opt_u8_tree_unbox_fn/1, xa_air_opt_lv_try_u8_mred/4]).

%% Marks all vregs participating in a block's edge copies as cross-block so the fast allocator assigns them slots.
xa_air_ra_fast_mark_ecs(Ecs, CrossM) ->
    case (Ecs =:= nil orelse Ecs =:= []) of
        true -> CrossM;
        false ->
            Pairs = al_nth(1, al_car(Ecs)),
            xa_air_ra_fast_mark_ecs(al_cdr(Ecs), xa_air_ra_fast_mark_ec_pairs(Pairs, CrossM))
    end.

%% Adds both destination and source vregs of edge-copy pairs into the cross-block spill map.
xa_air_ra_fast_mark_ec_pairs(Pairs, CrossM) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> CrossM;
        false ->
            P = al_car(Pairs),
            Cm1 = al_put(al_put(CrossM, al_cdr(P), true), al_car(P), true),
            xa_air_ra_fast_mark_ec_pairs(al_cdr(Pairs), Cm1)
    end.

%% Single-pass O(N) use scanner detecting cross-block, safepoint-crossing, and call-crossing vregs without liveness fixpoint.
xa_air_ra_fast_scan_uses(Uses, Ipos, Bid, SpCnt, CallCnt, DefBlk, CrossM, SpCrossM, CallCrossM, DefSpM, DefCallM, FixedM, Spans) ->
    case (Uses =:= nil orelse Uses =:= []) of
        true -> [CrossM, SpCrossM, CallCrossM, FixedM, Spans];
        false ->
            U = al_car(Uses),
            Vid = al_at(U, 1),
            Con = al_at(U, 2),
            Db = maps:get(Vid, DefBlk, nil),
            CrossP = ((Db =:= nil orelse Db =:= []) orelse (not (Db =:= Bid))),
            Cm1 = case al_truthy(CrossP) of
                true -> al_put(CrossM, Vid, true);
                false -> CrossM
            end,
            Dsp = maps:get(Vid, DefSpM, nil),
            Dc = maps:get(Vid, DefCallM, nil),
            Spm1 = case ((not (Dsp =:= nil orelse Dsp =:= [])) andalso (SpCnt > Dsp)) of
                true -> al_put(SpCrossM, Vid, true);
                false -> SpCrossM
            end,
            Clm1 = case ((not (Dc =:= nil orelse Dc =:= [])) andalso (CallCnt > Dc)) of
                true -> al_put(CallCrossM, Vid, true);
                false -> CallCrossM
            end,
            Fm1 = case ((is_list(Con) andalso Con =/= []) andalso
                (al_car(Con) =:= fixed) andalso
                (not maps:is_key(Vid, FixedM))) of
                true -> al_put(FixedM, Vid, al_nth(1, Con));
                false -> FixedM
            end,
            Sp1 = xa_air_ra_iv_extend_span(Vid, Ipos, Spans),
            xa_air_ra_fast_scan_uses(
                al_cdr(Uses),
                Ipos,
                Bid,
                SpCnt,
                CallCnt,
                DefBlk,
                Cm1,
                Spm1,
                Clm1,
                DefSpM,
                DefCallM,
                Fm1,
                Sp1
            )
    end.

%% Single-pass O(N) def scanner recording defining block, safepoint/call counters, arena region, and non-SSA redefinitions.
xa_air_ra_fast_scan_defs(Defs, Ipos, Bid, SpCnt, CallCnt, CurRid, DefBlk, CrossM, DefSpM, DefCallM, ArenaM, FixedM, Spans) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> [DefBlk, CrossM, DefSpM, DefCallM, ArenaM, FixedM, Spans];
        false ->
            D = al_car(Defs),
            Vid = al_at(D, 1),
            Con = al_at(D, 2),
            Dpos = case (Con =:= early) of
                true -> Ipos;
                false -> al_wrap((Ipos + 1))
            end,
            Cm1 = case maps:is_key(Vid, DefBlk) of
                true -> al_put(CrossM, Vid, true);
                false -> CrossM
            end,
            Db1 = al_put(DefBlk, Vid, Bid),
            Dsp1 = al_put(DefSpM, Vid, SpCnt),
            Dc1 = al_put(DefCallM, Vid, CallCnt),
            Am1 = case (not (CurRid =:= nil orelse CurRid =:= [])) of
                true -> al_put(ArenaM, Vid, CurRid);
                false -> ArenaM
            end,
            Fm1 = case ((is_list(Con) andalso Con =/= []) andalso
                (al_car(Con) =:= fixed) andalso
                (not maps:is_key(Vid, FixedM))) of
                true -> al_put(FixedM, Vid, al_nth(1, Con));
                false -> FixedM
            end,
            Sp1 = xa_air_ra_iv_extend_span(Vid, Dpos, Spans),
            xa_air_ra_fast_scan_defs(
                al_cdr(Defs),
                Ipos,
                Bid,
                SpCnt,
                CallCnt,
                CurRid,
                Db1,
                Cm1,
                Dsp1,
                Dc1,
                Am1,
                Fm1,
                Sp1
            )
    end.

%% Scans one block's instructions in O(N) to gather spans, crossing flags, flag ranges, safepoints, calls, and arena exits.
xa_air_ra_fast_scan_insts(Minsts, I, N, BlkStart, Bid, IdMap, SpCnt, CallCnt, Astk, FlagOpen, DefBlk, CrossM, SpCrossM, CallCrossM, DefSpM, DefCallM, ArenaM, FixedM, Spans, FrAcc, SpAcc, CallAcc, ClobAcc, AeAcc, FclobAcc) ->
    case (I >= N) of
        true ->
            BlkEnd = al_wrap((BlkStart + al_wrap((2 * al_wrap((N + 1)))))),
            FrAcc1 = case (FlagOpen =:= nil orelse FlagOpen =:= []) of
                true -> FrAcc;
                false -> al_cons(al_cons(FlagOpen, BlkEnd), FrAcc)
            end,
            [
                BlkEnd,
                DefBlk,
                CrossM,
                SpCrossM,
                CallCrossM,
                DefSpM,
                DefCallM,
                ArenaM,
                FixedM,
                Spans,
                FrAcc1,
                SpAcc,
                CallAcc,
                ClobAcc,
                AeAcc,
                FclobAcc
            ];
        false ->
            Ipos = al_wrap((BlkStart + al_wrap((2 * al_wrap((I + 1)))))),
            Mi = al_at(Minsts, I),
            Uses = al_at(Mi, 1),
            Defs = al_at(Mi, 2),
            Clobs = al_at(Mi, 3),
            Fl = al_at(Mi, 4),
            TcallP = case ((Fl band 3) =:= 0) of
                true -> nil;
                false -> xa_air_v_tailcall_op_p(al_at(Mi, 0))
            end,
            SpP = ((not al_truthy(TcallP)) andalso (not ((Fl band 1) =:= 0))),
            CallP = ((not al_truthy(TcallP)) andalso (not ((Fl band 2) =:= 0))),
            FdefP = (not ((Fl band 4) =:= 0)),
            FuseP = (not ((Fl band 8) =:= 0)),
            AenterP = (not ((Fl band 16) =:= 0)),
            AexitP = (not ((Fl band 32) =:= 0)),
            FclobAcc1 = case ((not (FlagOpen =:= nil orelse FlagOpen =:= [])) andalso
                (not al_truthy(FuseP)) andalso
                (al_truthy(FdefP) orelse al_truthy(CallP) orelse al_truthy(xa_air_ra_in_list_p("flags", Clobs)))) of
                true -> al_cons(Ipos, FclobAcc);
                false -> FclobAcc
            end,
            FrAcc1_1 = case (al_truthy(FuseP) andalso (not (FlagOpen =:= nil orelse FlagOpen =:= []))) of
                true -> al_cons(al_cons(FlagOpen, Ipos), FrAcc);
                false -> FrAcc
            end,
            FlagOpen1 = case al_truthy(FdefP) of
                true -> Ipos;
                false -> case al_truthy(FuseP) of
                    true -> nil;
                    false -> FlagOpen
                end
            end,
            Ur = xa_air_ra_fast_scan_uses(
                Uses,
                Ipos,
                Bid,
                SpCnt,
                CallCnt,
                DefBlk,
                CrossM,
                SpCrossM,
                CallCrossM,
                DefSpM,
                DefCallM,
                FixedM,
                Spans
            ),
            Cross1 = al_nth(0, Ur),
            SpCross1 = al_nth(1, Ur),
            CallCross1 = al_nth(2, Ur),
            Fixed1 = al_nth(3, Ur),
            Spans1 = al_nth(4, Ur),
            SpCnt1 = case al_truthy(SpP) of
                true -> al_wrap((SpCnt + 1));
                false -> SpCnt
            end,
            CallCnt1 = case al_truthy(CallP) of
                true -> al_wrap((CallCnt + 1));
                false -> CallCnt
            end,
            ClosingRid = case (al_truthy(AexitP) andalso (is_list(Astk) andalso Astk =/= [])) of
                true -> al_car(Astk);
                false -> nil
            end,
            AstkAfterExit = case (al_truthy(AexitP) andalso (is_list(Astk) andalso Astk =/= [])) of
                true -> al_cdr(Astk);
                false -> Astk
            end,
            DefRid = case (is_list(AstkAfterExit) andalso AstkAfterExit =/= []) of
                true -> al_car(AstkAfterExit);
                false -> nil
            end,
            Dr = xa_air_ra_fast_scan_defs(
                Defs,
                Ipos,
                Bid,
                SpCnt1,
                CallCnt1,
                DefRid,
                DefBlk,
                Cross1,
                DefSpM,
                DefCallM,
                ArenaM,
                Fixed1,
                Spans1
            ),
            DefBlk1 = al_nth(0, Dr),
            Cross2 = al_nth(1, Dr),
            DefSp1 = al_nth(2, Dr),
            DefCall1 = al_nth(3, Dr),
            Arena1 = al_nth(4, Dr),
            Fixed2 = al_nth(5, Dr),
            Spans2 = al_nth(6, Dr),
            AstkNext = case al_truthy(AenterP) of
                true ->
                    Rid0 = maps:get(xa_air_ra_arena_id_key(Bid, I), IdMap, nil),
                    al_cons(case (Rid0 =:= nil orelse Rid0 =:= []) of
    true -> 1;
    false -> Rid0
end, AstkAfterExit);
                false -> AstkAfterExit
            end,
            SpAcc1 = case al_truthy(SpP) of
                true -> al_cons(Ipos, SpAcc);
                false -> SpAcc
            end,
            CallAcc1 = case al_truthy(CallP) of
                true -> al_cons(Ipos, CallAcc);
                false -> CallAcc
            end,
            ClobAcc1 = case (Clobs =:= nil orelse Clobs =:= []) of
                true -> ClobAcc;
                false -> al_cons(al_cons(Ipos, Clobs), ClobAcc)
            end,
            AeAcc1 = case al_truthy(AexitP) of
                true -> al_cons([Ipos, xa_air_ra_liv_opnds_vids(Defs, nil), ClosingRid], AeAcc);
                false -> AeAcc
            end,
            xa_air_ra_fast_scan_insts(
                Minsts,
                al_wrap((I + 1)),
                N,
                BlkStart,
                Bid,
                IdMap,
                SpCnt1,
                CallCnt1,
                AstkNext,
                FlagOpen1,
                DefBlk1,
                Cross2,
                SpCross1,
                CallCross1,
                DefSp1,
                DefCall1,
                Arena1,
                Fixed2,
                Spans2,
                FrAcc1_1,
                SpAcc1,
                CallAcc1,
                ClobAcc1,
                AeAcc1,
                FclobAcc1
            )
    end.

%% Marks block parameters as cross-block (forcing dedicated slots) and records their entry spans and arena region.
xa_air_ra_fast_scan_params(Params, Bid, SpCnt, CallCnt, BlkStart, InRid, DefBlk, CrossM, DefSpM, DefCallM, ArenaM, Spans) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> [DefBlk, CrossM, DefSpM, DefCallM, ArenaM, Spans];
        false ->
            Vid = al_car(Params),
            Sp1 = xa_air_ra_iv_extend_span(
                Vid,
                BlkStart,
                xa_air_ra_iv_extend_span(Vid, al_wrap((BlkStart + 1)), Spans)
            ),
            xa_air_ra_fast_scan_params(
                al_cdr(Params),
                Bid,
                SpCnt,
                CallCnt,
                BlkStart,
                InRid,
                al_put(DefBlk, Vid, Bid),
                al_put(CrossM, Vid, true),
                al_put(DefSpM, Vid, SpCnt),
                al_put(DefCallM, Vid, CallCnt),
                case (not (InRid =:= nil orelse InRid =:= [])) of
                    true -> al_put(ArenaM, Vid, InRid);
                    false -> ArenaM
                end,
                Sp1
            )
    end.

%% Walks blocks in RPO order to collect all single-pass metadata needed by the O(N) fast allocator.
xa_air_ra_fast_scan_blks(Blks, Ord, IdMap, ArenaIn, CurPos, DefBlk, CrossM, SpCrossM, CallCrossM, DefSpM, DefCallM, ArenaM, FixedM, Spans, FrAcc, SpAcc, CallAcc, ClobAcc, AeAcc, FclobAcc, BlkSpans) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true ->
            [
                DefBlk,
                CrossM,
                SpCrossM,
                CallCrossM,
                ArenaM,
                FixedM,
                Spans,
                lists:reverse(FrAcc),
                lists:reverse(SpAcc),
                lists:reverse(CallAcc),
                lists:reverse(ClobAcc),
                lists:reverse(AeAcc),
                lists:reverse(FclobAcc),
                BlkSpans
            ];
        false ->
            Bid = al_car(Ord),
            Blk = al_at(Blks, Bid),
            BlkStart = CurPos,
            Astk = maps:get(Bid, ArenaIn, nil),
            InRid = case (is_list(Astk) andalso Astk =/= []) of
                true -> al_car(Astk);
                false -> nil
            end,
            Pr = xa_air_ra_fast_scan_params(
                al_at(Blk, 3),
                Bid,
                0,
                0,
                BlkStart,
                InRid,
                DefBlk,
                CrossM,
                DefSpM,
                DefCallM,
                ArenaM,
                Spans
            ),
            Cm1 = xa_air_ra_fast_mark_ecs(al_at(Blk, 6), al_nth(1, Pr)),
            Minsts = al_at(Blk, 4),
            Ir = xa_air_ra_fast_scan_insts(
                Minsts,
                0,
                al_len(Minsts),
                BlkStart,
                Bid,
                IdMap,
                0,
                0,
                Astk,
                nil,
                al_nth(0, Pr),
                Cm1,
                SpCrossM,
                CallCrossM,
                al_nth(2, Pr),
                al_nth(3, Pr),
                al_nth(4, Pr),
                FixedM,
                al_nth(5, Pr),
                FrAcc,
                SpAcc,
                CallAcc,
                ClobAcc,
                AeAcc,
                FclobAcc
            ),
            BlkEnd = al_nth(0, Ir),
            Bs1 = al_put(BlkSpans, Bid, al_cons(BlkStart, BlkEnd)),
            xa_air_ra_fast_scan_blks(
                Blks,
                al_cdr(Ord),
                IdMap,
                ArenaIn,
                BlkEnd,
                al_nth(1, Ir),
                al_nth(2, Ir),
                al_nth(3, Ir),
                al_nth(4, Ir),
                al_nth(5, Ir),
                al_nth(6, Ir),
                al_nth(7, Ir),
                al_nth(8, Ir),
                al_nth(9, Ir),
                al_nth(10, Ir),
                al_nth(11, Ir),
                al_nth(12, Ir),
                al_nth(13, Ir),
                al_nth(14, Ir),
                al_nth(15, Ir),
                Bs1
            )
    end.

%% Pops the next unclobbered local scratch/FP register from a block's per-block register pool.
xa_air_ra_fast_pick_local(Pool, S, E, ClobMap) ->
    case (Pool =:= nil orelse Pool =:= []) of
        true -> nil;
        false ->
            R = al_car(Pool),
            case al_truthy(xa_air_ra_reg_clobbered_p(R, S, E, ClobMap)) of
                true -> xa_air_ra_fast_pick_local(al_cdr(Pool), S, E, ClobMap);
                false -> al_cons(R, al_cdr(Pool))
            end
    end.

%% Assigns dedicated spill slots to cross-block/safepoint/call vregs and unique per-block scratch/FP regs to block-local vregs.
xa_air_ra_fast_assign_safe(Vregs, I, N, Target, CrossM, SpCrossM, CallCrossM, ArenaM, FixedM, Spans, DefBlk, ClobMap, AllowGcP, LocMap, GcNext, RawNext, RawSizes, IvAcc, BlkPools) ->
    case (I >= N) of
        true -> [LocMap, GcNext, RawNext, RawSizes, lists:reverse(IvAcc)];
        false ->
            Vr = al_at(Vregs, I),
            Vid = al_at(Vr, 0),
            Rep = al_at(Vr, 2),
            Rk = xa_air_ra_rep_kind(Rep),
            Sph = maps:get(Vid, Spans, nil),
            S = case (Sph =:= nil orelse Sph =:= []) of
                true -> -1;
                false -> al_car(Sph)
            end,
            E = case (Sph =:= nil orelse Sph =:= []) of
                true -> -1;
                false -> al_cdr(Sph)
            end,
            CrossBlkP = maps:is_key(Vid, CrossM),
            CrossSpP = case CrossBlkP of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    maps:is_key(Vid, SpCrossM)
            end,
            CrossCallP = case CrossBlkP of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    maps:is_key(Vid, CallCrossM)
            end,
            AbRid = maps:get(Vid, ArenaM, nil),
            Fixed = maps:get(Vid, FixedM, nil),
            Iv = al_vec([Vid, Rep, S, E, CrossSpP, CrossCallP, Fixed, nil, AbRid, CrossBlkP, nil, span]),
            MyBlk0 = maps:get(Vid, DefBlk, nil),
            MyBlk = case (MyBlk0 =:= nil orelse MyBlk0 =:= []) of
                true -> -1;
                false -> MyBlk0
            end,
            Ph = maps:get(MyBlk, BlkPools, nil),
            Lscr = case (Ph =:= nil orelse Ph =:= []) of
                true -> xa_air_ra_tgt_scratch(Target);
                false -> al_car(Ph)
            end,
            Lfp = case (Ph =:= nil orelse Ph =:= []) of
                true -> xa_air_ra_tgt_fp(Target);
                false -> al_cdr(Ph)
            end,
            case (al_truthy(CrossBlkP) orelse al_truthy(CrossSpP) orelse al_truthy(CrossCallP) orelse (S < 0)) of
                true -> case (al_truthy(AllowGcP) andalso (Rk =:= val)) of
                    true ->
                        xa_air_ra_fast_assign_safe(
                            Vregs,
                            al_wrap((I + 1)),
                            N,
                            Target,
                            CrossM,
                            SpCrossM,
                            CallCrossM,
                            ArenaM,
                            FixedM,
                            Spans,
                            DefBlk,
                            ClobMap,
                            AllowGcP,
                            al_put(LocMap, Vid, ['gc-slot', GcNext]),
                            al_wrap((GcNext + 1)),
                            RawNext,
                            RawSizes,
                            al_cons(Iv, IvAcc),
                            BlkPools
                        );
                    false ->
                        Sz = case (Rk =:= simd) of
                            true -> 16;
                            false -> 8
                        end,
                        xa_air_ra_fast_assign_safe(
                            Vregs,
                            al_wrap((I + 1)),
                            N,
                            Target,
                            CrossM,
                            SpCrossM,
                            CallCrossM,
                            ArenaM,
                            FixedM,
                            Spans,
                            DefBlk,
                            ClobMap,
                            AllowGcP,
                            al_put(LocMap, Vid, ['raw-slot', RawNext]),
                            GcNext,
                            al_wrap((RawNext + 1)),
                            al_put(RawSizes, RawNext, Sz),
                            al_cons(Iv, IvAcc),
                            BlkPools
                        )
                end;
                false -> case ((Rk =:= fp) orelse (Rk =:= simd)) of
                    true -> Pick = xa_air_ra_fast_pick_local(Lfp, S, E, ClobMap),
                    case (not (Pick =:= nil orelse Pick =:= [])) of
                        true ->
                            xa_air_ra_fast_assign_safe(
                                Vregs,
                                al_wrap((I + 1)),
                                N,
                                Target,
                                CrossM,
                                SpCrossM,
                                CallCrossM,
                                ArenaM,
                                FixedM,
                                Spans,
                                DefBlk,
                                ClobMap,
                                AllowGcP,
                                al_put(LocMap, Vid, al_car(Pick)),
                                GcNext,
                                RawNext,
                                RawSizes,
                                al_cons(Iv, IvAcc),
                                al_put(BlkPools, MyBlk, al_cons(Lscr, al_cdr(Pick)))
                            );
                        false ->
                            Sz_1 = case (Rk =:= simd) of
                                true -> 16;
                                false -> 8
                            end,
                            xa_air_ra_fast_assign_safe(
                                Vregs,
                                al_wrap((I + 1)),
                                N,
                                Target,
                                CrossM,
                                SpCrossM,
                                CallCrossM,
                                ArenaM,
                                FixedM,
                                Spans,
                                DefBlk,
                                ClobMap,
                                AllowGcP,
                                al_put(LocMap, Vid, ['raw-slot', RawNext]),
                                GcNext,
                                al_wrap((RawNext + 1)),
                                al_put(RawSizes, RawNext, Sz_1),
                                al_cons(Iv, IvAcc),
                                BlkPools
                            )
                    end;
                    false -> Pick_1 = xa_air_ra_fast_pick_local(Lscr, S, E, ClobMap),
                    case (not (Pick_1 =:= nil orelse Pick_1 =:= [])) of
                        true -> xa_air_ra_fast_assign_safe(
                            Vregs,
                            al_wrap((I + 1)),
                            N,
                            Target,
                            CrossM,
                            SpCrossM,
                            CallCrossM,
                            ArenaM,
                            FixedM,
                            Spans,
                            DefBlk,
                            ClobMap,
                            AllowGcP,
                            al_put(LocMap, Vid, al_car(Pick_1)),
                            GcNext,
                            RawNext,
                            RawSizes,
                            al_cons(Iv, IvAcc),
                            al_put(BlkPools, MyBlk, al_cons(al_cdr(Pick_1), Lfp))
                        );
                        false -> case (al_truthy(AllowGcP) andalso (Rk =:= val)) of
                            true -> xa_air_ra_fast_assign_safe(
                                Vregs,
                                al_wrap((I + 1)),
                                N,
                                Target,
                                CrossM,
                                SpCrossM,
                                CallCrossM,
                                ArenaM,
                                FixedM,
                                Spans,
                                DefBlk,
                                ClobMap,
                                AllowGcP,
                                al_put(LocMap, Vid, ['gc-slot', GcNext]),
                                al_wrap((GcNext + 1)),
                                RawNext,
                                RawSizes,
                                al_cons(Iv, IvAcc),
                                BlkPools
                            );
                            false -> xa_air_ra_fast_assign_safe(
                                Vregs,
                                al_wrap((I + 1)),
                                N,
                                Target,
                                CrossM,
                                SpCrossM,
                                CallCrossM,
                                ArenaM,
                                FixedM,
                                Spans,
                                DefBlk,
                                ClobMap,
                                AllowGcP,
                                al_put(LocMap, Vid, ['raw-slot', RawNext]),
                                GcNext,
                                al_wrap((RawNext + 1)),
                                al_put(RawSizes, RawNext, 8),
                                al_cons(Iv, IvAcc),
                                BlkPools
                            )
                        end
                    end
                end
            end
    end.

%% Strict O(N) fallback/sandbox register allocator requiring no backward liveness iteration while preserving all GC/ABI invariants.
xa_air_ra_allocate_fast_opts(Mfn, Target, NeedMovesP) ->
    Blks = al_at(Mfn, 3),
    Vregs = al_at(Mfn, 2),
    Order = xa_air_ra_lin_order(Mfn),
    Acfg = xa_air_ra_compute_arena_cfg(Blks, Order),
    IdMap = al_car(Acfg),
    ArenaIn = al_cdr(Acfg),
    Scan = xa_air_ra_fast_scan_blks(
        Blks,
        Order,
        IdMap,
        ArenaIn,
        0,
        #{},
        #{},
        #{},
        #{},
        #{},
        #{},
        #{},
        #{},
        #{},
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        #{}
    ),
    DefBlk = al_nth(0, Scan),
    CrossM = al_nth(1, Scan),
    SpCrossM = al_nth(2, Scan),
    CallCrossM = al_nth(3, Scan),
    ArenaM = al_nth(4, Scan),
    FixedM = al_nth(5, Scan),
    Spans = al_nth(6, Scan),
    FrList = al_nth(7, Scan),
    SpList = al_nth(8, Scan),
    CallList = al_nth(9, Scan),
    ClobList = al_nth(10, Scan),
    AeList = al_nth(11, Scan),
    FclobList = al_nth(12, Scan),
    BlkSpans = al_nth(13, Scan),
    ClobMap = xa_air_ra_build_clob_map(Target, SpList, CallList, ClobList),
    Csps = xa_air_ra_csp_positions(Order, Blks, BlkSpans, nil),
    AllowGcP = xa_air_ra_allow_gc_spill_p(Mfn, true, SpList),
    Ares = xa_air_ra_fast_assign_safe(
        Vregs,
        0,
        al_len(Vregs),
        Target,
        CrossM,
        SpCrossM,
        CallCrossM,
        ArenaM,
        FixedM,
        Spans,
        DefBlk,
        ClobMap,
        AllowGcP,
        #{},
        0,
        0,
        #{},
        nil,
        #{}
    ),
    Ivs = al_nth(4, Ares),
    Ivinfo = al_vec([
        'ra-ivinfo',
        Ivs,
        FrList,
        SpList,
        CallList,
        ClobList,
        AeList,
        BlkSpans,
        #{},
        FclobList,
        Csps
    ]),
    xa_air_ra_finalize_frame_and_res_opts(
        fast,
        Mfn,
        Target,
        Order,
        Ivinfo,
        Ivs,
        al_nth(0, Ares),
        al_nth(1, Ares),
        al_nth(2, Ares),
        al_nth(3, Ares),
        nil,
        NeedMovesP
    ).

%% Fast O(N) sandbox register allocator entry point with move-list generation enabled.
xa_air_ra_allocate_fast(Mfn, Target) ->
    xa_air_ra_allocate_fast_opts(Mfn, Target, true).

%% Note: val in raw-slot is ONLY permitted when (not counted-p) (leaf/noalloc with zero safepoints & zero catch)
%% Raw values (raw-int/fp/simd) crossing EITHER safepoint OR call may NEVER use scratch or fp!
xa_air_ra_chk_loc_allowed_p(Rk, CrossSp, CrossCall, CountedP, Loc, Target) ->
    case (Rk =:= val) of
        true -> case al_truthy(xa_air_ra_gc_slot_p(Loc)) of
            true -> CountedP;
            false -> case al_truthy(xa_air_ra_raw_slot_p(Loc)) of
                true -> (not al_truthy(CountedP));
                false -> case is_list(Loc) of
                    true -> Cls = xa_air_ra_tgt_reg_class(Target, Loc),
                    case (Cls =:= root) of
                        true -> true;
                        false -> case (Cls =:= scratch) of
                            true -> ((not al_truthy(CrossSp)) andalso (not al_truthy(CrossCall)));
                            false -> nil
                        end
                    end;
                    false -> nil
                end
            end
        end;
        false -> case (Rk =:= 'raw-int') of
            true -> case al_truthy(xa_air_ra_raw_slot_p(Loc)) of
                true -> true;
                false -> case al_truthy(xa_air_ra_gc_slot_p(Loc)) of
                    true -> nil;
                    false -> case is_list(Loc) of
                        true -> Cls_1 = xa_air_ra_tgt_reg_class(Target, Loc),
                        case (Cls_1 =:= rawsave) of
                            true -> true;
                            false -> case (Cls_1 =:= root) of
                                true -> (not al_truthy(CountedP));
                                false -> case (Cls_1 =:= scratch) of
                                    true -> ((not al_truthy(CrossSp)) andalso (not al_truthy(CrossCall)));
                                    false -> nil
                                end
                            end
                        end;
                        false -> nil
                    end
                end
            end;
            false -> case (Rk =:= fp) of
                true -> case al_truthy(xa_air_ra_raw_slot_p(Loc)) of
                    true -> true;
                    false -> case al_truthy(xa_air_ra_gc_slot_p(Loc)) of
                        true -> nil;
                        false -> case is_list(Loc) of
                            true -> Cls_2 = xa_air_ra_tgt_reg_class(Target, Loc),
                            case (Cls_2 =:= fpsave) of
                                true -> true;
                                false -> case (Cls_2 =:= fp) of
                                    true -> ((not al_truthy(CrossSp)) andalso (not al_truthy(CrossCall)));
                                    false -> nil
                                end
                            end;
                            false -> nil
                        end
                    end
                end;
                false -> case (Rk =:= simd) of
                    true -> case al_truthy(xa_air_ra_raw_slot_p(Loc)) of
                        true -> true;
                        false -> case al_truthy(xa_air_ra_gc_slot_p(Loc)) of
                            true -> nil;
                            false -> case is_list(Loc) of
                                true -> Cls_3 = xa_air_ra_tgt_reg_class(Target, Loc),
                                ((Cls_3 =:= fp) andalso (not al_truthy(CrossSp)) andalso (not al_truthy(CrossCall)));
                                false -> nil
                            end
                        end
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Builds a set map of physical register names listed in `saved-roots` (unwrapping `(slot . reg)` pairs when counted).
xa_air_ra_chk_saved_roots_set(SavedRoots, CountedP, M) ->
    case (SavedRoots =:= nil orelse SavedRoots =:= []) of
        true -> M;
        false ->
            It = al_car(SavedRoots),
            R = case (al_truthy(CountedP) andalso (is_list(It) andalso It =/= [])) of
                true -> al_cdr(It);
                false -> It
            end,
            xa_air_ra_chk_saved_roots_set(al_cdr(SavedRoots), CountedP, al_put(M, R, true))
    end.

%% Verifies that every required callee-saved register (e.g. under `has-catch`) is present in the result's saved set.
xa_air_ra_chk_all_present(Regs, SavedM, Label, Errs) ->
    case (Regs =:= nil orelse Regs =:= []) of
        true -> Errs;
        false ->
            R = al_car(Regs),
            case (not maps:is_key(R, SavedM)) of
                true ->
                    xa_air_ra_chk_all_present(
                        al_cdr(Regs),
                        SavedM,
                        Label,
                        al_cons((Label ++ (": missing saved reg " ++ R)), Errs)
                    );
                false -> xa_air_ra_chk_all_present(al_cdr(Regs), SavedM, Label, Errs)
            end
    end.

%% Verifies exact element-by-element agreement between the result's `loc-vec` and `loc-map`.
xa_air_ra_chk_loc_vec(Vregs, I, N, LocVec, LocMap, Errs) ->
    case (I >= N) of
        true -> Errs;
        false ->
            Vid = al_at(al_at(Vregs, I), 0),
            Mloc = maps:get(Vid, LocMap, nil),
            Vloc = al_at(LocVec, I),
            case (Mloc =:= Vloc) of
                true -> xa_air_ra_chk_loc_vec(Vregs, al_wrap((I + 1)), N, LocVec, LocMap, Errs);
                false ->
                    xa_air_ra_chk_loc_vec(
                        Vregs,
                        al_wrap((I + 1)),
                        N,
                        LocVec,
                        LocMap,
                        al_cons(("loc-vec mismatch at index " ++ al_str(I)), Errs)
                    )
            end
    end.

%% Audits every interval for completeness, R1/R2 legality, must-spill, R4 callee-save/GC-slot bounds, clobbers, and overlap buckets.
xa_air_ra_chk_ivs_loop(Ivs, LocMap, Target, CountedP, KRoots, NGcSlots, SavedRootM, SavedRawM, SavedFpM, ClobMap, Buckets, RawSizes, Errs) ->
    case (Ivs =:= nil orelse Ivs =:= []) of
        true -> [Buckets, RawSizes, Errs];
        false ->
            Iv = al_car(Ivs),
            Vid = al_at(Iv, 0),
            Rk = xa_air_ra_rep_kind(al_at(Iv, 1)),
            S = al_at(Iv, 2),
            E = al_at(Iv, 3),
            CrossSp = al_at(Iv, 4),
            CrossCall = al_at(Iv, 5),
            MustSpill = al_at(Iv, 9),
            Loc = maps:get(Vid, LocMap, nil),
            case (Loc =:= nil orelse Loc =:= []) of
                true ->
                    xa_air_ra_chk_ivs_loop(
                        al_cdr(Ivs),
                        LocMap,
                        Target,
                        CountedP,
                        KRoots,
                        NGcSlots,
                        SavedRootM,
                        SavedRawM,
                        SavedFpM,
                        ClobMap,
                        Buckets,
                        RawSizes,
                        al_cons(("missing allocation for vreg " ++ al_str(Vid)), Errs)
                    );
                false ->
                    Errs1 = case (is_list(Loc) andalso
                        (al_truthy(xa_air_ra_tgt_is_pinned_p(Target, Loc)) orelse
                            al_truthy(xa_air_ra_tgt_is_reserved_p(Target, Loc)))) of
                        true -> al_cons(("pinned/reserved reg assigned to vreg " ++ (al_str(Vid) ++ (": " ++ Loc))), Errs);
                        false -> Errs
                    end,
                    Errs2 = case (not al_truthy(xa_air_ra_chk_loc_allowed_p(Rk, CrossSp, CrossCall, CountedP, Loc, Target))) of
                        true -> al_cons(("R1/R2 violation on vreg " ++ (al_str(Vid) ++ (" loc=" ++ format_sexp(Loc)))), Errs1);
                        false -> Errs1
                    end,
                    Errs3 = case (al_truthy(MustSpill) andalso (not al_truthy(xa_air_ra_any_slot_p(Loc)))) of
                        true -> al_cons(("catch handler live-in not spilled for vreg " ++ al_str(Vid)), Errs2);
                        false -> Errs2
                    end,
                    Errs4 = case is_list(Loc) of
                        true ->
                            case (al_truthy(xa_air_ra_tgt_is_root_p(Target, Loc)) andalso (not maps:is_key(Loc, SavedRootM))) of
                                true -> al_cons(("R4 violation: used root reg not in saved-roots: " ++ Loc), Errs3);
                                false -> case (al_truthy(xa_air_ra_tgt_is_rawsave_p(Target, Loc)) andalso (not maps:is_key(Loc, SavedRawM))) of
                                    true -> al_cons(("used rawsave reg not in saved-rawsave: " ++ Loc), Errs3);
                                    false -> case (al_truthy(xa_air_ra_tgt_is_fpsave_p(Target, Loc)) andalso (not maps:is_key(Loc, SavedFpM))) of
                                        true -> al_cons(("used fpsave reg not in saved-fpsave: " ++ Loc), Errs3);
                                        false -> Errs3
                                    end
                                end
                            end;
                        false -> Errs3
                    end,
                    Errs5 = case (al_truthy(xa_air_ra_gc_slot_p(Loc)) andalso
                        ((not al_truthy(CountedP)) orelse (al_nth(1, Loc) < KRoots) orelse (al_nth(1, Loc) >= NGcSlots))) of
                        true -> al_cons(("R4 violation: gc-slot out of range or collides with saved-roots: " ++ format_sexp(Loc)), Errs4);
                        false -> Errs4
                    end,
                    Errs6 = case (is_list(Loc) andalso (S >= 0) andalso al_truthy(xa_air_ra_iv_clobbered_p(Loc, Iv, ClobMap))) of
                        true -> al_cons(("clobber violation on vreg " ++ (al_str(Vid) ++ (" reg=" ++ Loc))), Errs5);
                        false -> Errs5
                    end,
                    RawSizes1 = case al_truthy(xa_air_ra_raw_slot_p(Loc)) of
                        true ->
                            Slot = al_nth(1, Loc),
                            Sz = case (Rk =:= simd) of
                                true -> 16;
                                false -> 8
                            end,
                            PrevSz0 = maps:get(Slot, RawSizes, nil),
                            PrevSz = case (PrevSz0 =:= nil orelse PrevSz0 =:= []) of
                                true -> 0;
                                false -> PrevSz0
                            end,
                            case (Sz > PrevSz) of
                                true -> al_put(RawSizes, Slot, Sz);
                                false -> RawSizes
                            end;
                        false -> RawSizes
                    end,
                    Buckets1 = case ((S >= 0) andalso (not is_list(Loc))) of
                        true ->
                            Cur = maps:get(Loc, Buckets, nil),
                            al_put(Buckets, Loc, al_cons(Iv, Cur));
                        false -> Buckets
                    end,
                    xa_air_ra_chk_ivs_loop(
                        al_cdr(Ivs),
                        LocMap,
                        Target,
                        CountedP,
                        KRoots,
                        NGcSlots,
                        SavedRootM,
                        SavedRawM,
                        SavedFpM,
                        ClobMap,
                        Buckets1,
                        RawSizes1,
                        Errs6
                    )
            end
    end.

%% Filters `act` down to intervals still unexpired at `s` (`end >= s`, order unimportant for set-wise checks).
% local
% -spec xa_air_ra_chk_act_live(any(), integer(), any()) -> any().
xa_air_ra_chk_act_live(Act, S, Acc) ->
    case (Act =:= nil orelse Act =:= []) of
        true -> Acc;
        false -> case (al_at(al_car(Act), 3) >= S) of
            true -> xa_air_ra_chk_act_live(al_cdr(Act), S, al_cons(al_car(Act), Acc));
            false -> xa_air_ra_chk_act_live(al_cdr(Act), S, Acc)
        end
    end.

%% Checks `cur` (ranges `crs`) against every unexpired interval in `act` for exact range overlap on `loc`.
% local
xa_air_ra_chk_act_errs(Act, Cur, Crs, Loc, AdjM, Ccm, Errs) ->
    case (Act =:= nil orelse Act =:= []) of
        true -> Errs;
        false ->
            P = al_car(Act),
            Ov = case al_truthy(xa_air_ra_ranges_meet_p(xa_air_ra_iv_ranges(P), Crs)) of
                true ->
                    ((not ((al_at(Cur, 2) =:= al_at(P, 3)) andalso maps:is_key(al_cons(al_at(Cur, 0), al_at(P, 0)), AdjM))) andalso
                        (not ((not (Ccm =:= nil orelse Ccm =:= [])) andalso
                            (xa_air_ra_chk_cls(al_at(Cur, 0), Ccm) =:= xa_air_ra_chk_cls(al_at(P, 0), Ccm)))));
                false -> nil
            end,
            xa_air_ra_chk_act_errs(
                al_cdr(Act),
                Cur,
                Crs,
                Loc,
                AdjM,
                Ccm,
                case al_truthy(Ov) of
                    true -> al_cons(("overlap at loc " ++ (format_sexp(Loc) ++ (" between vregs " ++ (al_str(al_at(P, 0)) ++ (" and " ++ al_str(al_at(Cur, 0))))))), Errs);
                    false -> Errs
                end
            )
    end.

%% Checks a location's start-sorted interval list for exact live-range overlaps (tolerating edge-copy touches and copy classes).
xa_air_ra_chk_bucket_sorted(SortedIvs, Act, Loc, AdjM, Ccm, Errs) ->
    case (SortedIvs =:= nil orelse SortedIvs =:= []) of
        true -> Errs;
        false ->
            Cur = al_car(SortedIvs),
            Act1 = xa_air_ra_chk_act_live(Act, al_at(Cur, 2), nil),
            Errs1 = xa_air_ra_chk_act_errs(Act1, Cur, xa_air_ra_iv_ranges(Cur), Loc, AdjM, Ccm, Errs),
            xa_air_ra_chk_bucket_sorted(al_cdr(SortedIvs), al_cons(Cur, Act1), Loc, AdjM, Ccm, Errs1)
    end.

%% Collects `(param . source)` pairs of every block's edge copies (self-copies skipped).
xa_air_ra_chk_adj_pairs(Pairs, M) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> M;
        false -> case (al_car(al_car(Pairs)) =:= al_cdr(al_car(Pairs))) of
            true -> xa_air_ra_chk_adj_pairs(al_cdr(Pairs), M);
            false -> xa_air_ra_chk_adj_pairs(
                al_cdr(Pairs),
                al_put(M, al_cons(al_car(al_car(Pairs)), al_cdr(al_car(Pairs))), true)
            )
        end
    end.

%% Builds the `(param . source)` edge-copy pair set over all blocks.
xa_air_ra_chk_adj_blks(Blks, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            xa_air_ra_chk_adj_blks(
                Blks,
                al_wrap((I + 1)),
                N,
                xa_air_ra_chk_adj_ecs(al_at(al_at(Blks, I), 6), M)
            )
    end.

%% Adds one block's edge-copy lists to the pair set.
xa_air_ra_chk_adj_ecs(Ecs, M) ->
    case (Ecs =:= nil orelse Ecs =:= []) of
        true -> M;
        false -> xa_air_ra_chk_adj_ecs(al_cdr(Ecs), xa_air_ra_chk_adj_pairs(al_nth(1, al_car(Ecs)), M))
    end.

%% Runs non-overlap verification across every physical register and stack slot bucket.
xa_air_ra_chk_all_buckets(Keys, Buckets, AdjM, Ccm, Errs) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Errs;
        false ->
            Loc = al_car(Keys),
            Sorted = xa_air_ra_sort(maps:get(Loc, Buckets, nil), 'iv-start'),
            xa_air_ra_chk_all_buckets(
                al_cdr(Keys),
                Buckets,
                AdjM,
                Ccm,
                xa_air_ra_chk_bucket_sorted(Sorted, nil, Loc, AdjM, Ccm, Errs)
            )
    end.

%% Verifies that counted-frame `saved-roots` occupy contiguous GC slot indices `0..k-1` in order.
xa_air_ra_chk_saved_root_slots_order(SavedRoots, Idx, Errs) ->
    case (SavedRoots =:= nil orelse SavedRoots =:= []) of
        true -> Errs;
        false ->
            It = al_car(SavedRoots),
            case ((is_list(It) andalso It =/= []) andalso (al_car(It) =:= Idx)) of
                true -> xa_air_ra_chk_saved_root_slots_order(al_cdr(SavedRoots), al_wrap((Idx + 1)), Errs);
                false ->
                    xa_air_ra_chk_saved_root_slots_order(
                        al_cdr(SavedRoots),
                        al_wrap((Idx + 1)),
                        al_cons(("R4 violation: saved-root slot mismatch at index " ++ al_str(Idx)), Errs)
                    )
            end
    end.

%% Verifies that every pre/post move emitted inside a live hardware condition-flag range is marked `mov-noflags`.
xa_air_ra_chk_moves_flags(Moves, FlagRanges, Errs) ->
    case (Moves =:= nil orelse Moves =:= []) of
        true -> Errs;
        false ->
            Mv = al_car(Moves),
            Pos = al_nth(0, Mv),
            Kind = al_nth(2, Mv),
            InFlFlag = al_nth(5, Mv),
            Flav = al_nth(6, Mv),
            IsPre = ((Kind =:= reload) orelse (Kind =:= 'fixup-in') orelse (Kind =:= 'tied-copy')),
            NeedNoflags = case al_truthy(IsPre) of
                true -> xa_air_ra_in_flag_pre_p(Pos, FlagRanges);
                false -> xa_air_ra_in_flag_post_p(Pos, FlagRanges)
            end,
            case (al_truthy(NeedNoflags) andalso
                ((not al_truthy(InFlFlag)) orelse (not (Flav =:= 'mov-noflags')))) of
                true ->
                    xa_air_ra_chk_moves_flags(
                        al_cdr(Moves),
                        FlagRanges,
                        al_cons(("flag-liveness violation at pos " ++ al_str(Pos)), Errs)
                    );
                false -> xa_air_ra_chk_moves_flags(al_cdr(Moves), FlagRanges, Errs)
            end
    end.

%% Reports any MIR instruction recorded as illegally clobbering hardware flags inside an open flag-live range.
xa_air_ra_chk_flag_clobs(Fclobs, Errs) ->
    case (Fclobs =:= nil orelse Fclobs =:= []) of
        true -> Errs;
        false ->
            xa_air_ra_chk_flag_clobs(
                al_cdr(Fclobs),
                al_cons(("flag-clobbering MIR op inside flag-live range at pos " ++ al_str(al_car(Fclobs))), Errs)
            )
    end.

%% Index moves by (list pos vid kind) for O(1) lookup of fixup-in / fixup-out / tied-copy
xa_air_ra_chk_index_moves(Moves, M) ->
    case (Moves =:= nil orelse Moves =:= []) of
        true -> M;
        false ->
            Mv = al_car(Moves),
            K = [al_nth(0, Mv), al_nth(1, Mv), al_nth(2, Mv)],
            xa_air_ra_chk_index_moves(al_cdr(Moves), al_put(M, K, Mv))
    end.

%% Verifies that every fixed-register use constraint is either directly satisfied or backed by a matching `fixup-in` move.
xa_air_ra_chk_inst_uses_con(Uses, Ipos, LocMap, MvMap, Errs) ->
    case (Uses =:= nil orelse Uses =:= []) of
        true -> Errs;
        false ->
            U = al_car(Uses),
            Vid = al_at(U, 1),
            Con = al_at(U, 2),
            case ((is_list(Con) andalso Con =/= []) andalso (al_car(Con) =:= fixed)) of
                true ->
                    Preg = al_nth(1, Con),
                    Loc = maps:get(Vid, LocMap, nil),
                    case (Loc =:= Preg) of
                        true -> xa_air_ra_chk_inst_uses_con(al_cdr(Uses), Ipos, LocMap, MvMap, Errs);
                        false ->
                            Mv = maps:get([Ipos, Vid, 'fixup-in'], MvMap, nil),
                            case ((not (Mv =:= nil orelse Mv =:= [])) andalso
                                (al_nth(3, Mv) =:= Preg) andalso
                                (al_nth(4, Mv) =:= Loc)) of
                                true -> xa_air_ra_chk_inst_uses_con(al_cdr(Uses), Ipos, LocMap, MvMap, Errs);
                                false ->
                                    xa_air_ra_chk_inst_uses_con(
                                        al_cdr(Uses),
                                        Ipos,
                                        LocMap,
                                        MvMap,
                                        al_cons(("fixed use constraint unlowered for vreg " ++ (al_str(Vid) ++ (" at pos " ++ al_str(Ipos)))), Errs)
                                    )
                            end
                    end;
                false -> xa_air_ra_chk_inst_uses_con(al_cdr(Uses), Ipos, LocMap, MvMap, Errs)
            end
    end.

%% Verifies that every fixed or tied def constraint is either directly satisfied or backed by a matching `fixup-out`/`tied-copy` move.
xa_air_ra_chk_inst_defs_con(Defs, Uses, Ipos, LocMap, MvMap, Errs) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Errs;
        false ->
            D = al_car(Defs),
            Dvid = al_at(D, 1),
            Con = al_at(D, 2),
            Dpos = case (Con =:= early) of
                true -> Ipos;
                false -> al_wrap((Ipos + 1))
            end,
            Dloc = maps:get(Dvid, LocMap, nil),
            case ((is_list(Con) andalso Con =/= []) andalso (al_car(Con) =:= fixed)) of
                true -> Preg = al_nth(1, Con),
                case (Dloc =:= Preg) of
                    true -> xa_air_ra_chk_inst_defs_con(al_cdr(Defs), Uses, Ipos, LocMap, MvMap, Errs);
                    false ->
                        Mv = maps:get([Dpos, Dvid, 'fixup-out'], MvMap, nil),
                        case ((not (Mv =:= nil orelse Mv =:= [])) andalso
                            (al_nth(3, Mv) =:= Dloc) andalso
                            (al_nth(4, Mv) =:= Preg)) of
                            true -> xa_air_ra_chk_inst_defs_con(al_cdr(Defs), Uses, Ipos, LocMap, MvMap, Errs);
                            false ->
                                xa_air_ra_chk_inst_defs_con(
                                    al_cdr(Defs),
                                    Uses,
                                    Ipos,
                                    LocMap,
                                    MvMap,
                                    al_cons(("fixed def constraint unlowered for vreg " ++ (al_str(Dvid) ++ (" at pos " ++ al_str(Dpos)))), Errs)
                                )
                        end
                end;
                false -> case ((is_list(Con) andalso Con =/= []) andalso (al_car(Con) =:= tied) andalso al_pairp(al_cdr(Con))) of
                    true -> Uidx = al_nth(1, Con),
                    case (is_number(Uidx) andalso (Uidx >= 0) andalso (Uidx < xa_list_len(Uses))) of
                        true ->
                            Uvid = al_at(al_nth(Uidx, Uses), 1),
                            Uloc = maps:get(Uvid, LocMap, nil),
                            case (Dloc =:= Uloc) of
                                true -> xa_air_ra_chk_inst_defs_con(al_cdr(Defs), Uses, Ipos, LocMap, MvMap, Errs);
                                false ->
                                    Mv_1 = maps:get([Ipos, Dvid, 'tied-copy'], MvMap, nil),
                                    case ((not (Mv_1 =:= nil orelse Mv_1 =:= [])) andalso
                                        (al_nth(3, Mv_1) =:= Dloc) andalso
                                        (al_nth(4, Mv_1) =:= Uloc)) of
                                        true -> xa_air_ra_chk_inst_defs_con(al_cdr(Defs), Uses, Ipos, LocMap, MvMap, Errs);
                                        false ->
                                            xa_air_ra_chk_inst_defs_con(
                                                al_cdr(Defs),
                                                Uses,
                                                Ipos,
                                                LocMap,
                                                MvMap,
                                                al_cons(("tied def constraint unlowered for vreg " ++ (al_str(Dvid) ++ (" at pos " ++ al_str(Ipos)))), Errs)
                                            )
                                    end
                            end;
                        false -> xa_air_ra_chk_inst_defs_con(al_cdr(Defs), Uses, Ipos, LocMap, MvMap, Errs)
                    end;
                    false -> xa_air_ra_chk_inst_defs_con(al_cdr(Defs), Uses, Ipos, LocMap, MvMap, Errs)
                end
            end
    end.

%% Audits operand constraint satisfaction across every instruction in one basic block.
xa_air_ra_chk_constraints_insts(Minsts, I, N, Bstart, LocMap, MvMap, Errs) ->
    case (I >= N) of
        true -> Errs;
        false ->
            Ipos = al_wrap((Bstart + al_wrap((2 * al_wrap((I + 1)))))),
            Mi = al_at(Minsts, I),
            Uses = al_at(Mi, 1),
            Defs = al_at(Mi, 2),
            _Th1 = Errs,
            _Th2 = xa_air_ra_chk_inst_uses_con(Uses, Ipos, LocMap, MvMap, _Th1),
            _Th3 = xa_air_ra_chk_inst_defs_con(Defs, Uses, Ipos, LocMap, MvMap, _Th2),
            xa_air_ra_chk_constraints_insts(Minsts, al_wrap((I + 1)), N, Bstart, LocMap, MvMap, _Th3)
    end.

%% Audits operand constraint lowering across all blocks in RPO order.
xa_air_ra_chk_constraints_blks(Blks, Ord, BlkSpans, LocMap, MvMap, Errs) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> Errs;
        false ->
            Bid = al_car(Ord),
            Blk = al_at(Blks, Bid),
            Bh = maps:get(Bid, BlkSpans, nil),
            Bstart = case (Bh =:= nil orelse Bh =:= []) of
                true -> 0;
                false -> al_car(Bh)
            end,
            Minsts = al_at(Blk, 4),
            xa_air_ra_chk_constraints_blks(
                Blks,
                al_cdr(Ord),
                BlkSpans,
                LocMap,
                MvMap,
                xa_air_ra_chk_constraints_insts(Minsts, 0, al_len(Minsts), Bstart, LocMap, MvMap, Errs)
            )
    end.

%% Looks up the scrub-plan entry corresponding to an `h.arena.exit` linear position.
xa_air_ra_chk_ae_find(AePos, ScrubPlan) ->
    case (ScrubPlan =:= nil orelse ScrubPlan =:= []) of
        true -> nil;
        false -> case (al_nth(0, al_car(ScrubPlan)) =:= AePos) of
            true -> al_car(ScrubPlan);
            false -> xa_air_ra_chk_ae_find(AePos, al_cdr(ScrubPlan))
        end
    end.

%% Reports any dead arena-born root location omitted from an `h.arena.exit` scrub list.
xa_air_ra_chk_ae_missing(Expected, ScrubM, AePos, Errs) ->
    case (Expected =:= nil orelse Expected =:= []) of
        true -> Errs;
        false ->
            Loc = al_car(Expected),
            case (not maps:is_key(Loc, ScrubM)) of
                true ->
                    xa_air_ra_chk_ae_missing(
                        al_cdr(Expected),
                        ScrubM,
                        AePos,
                        al_cons(("arena-exit scrub missing loc " ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(AePos)))), Errs)
                    );
                false -> xa_air_ra_chk_ae_missing(al_cdr(Expected), ScrubM, AePos, Errs)
            end
    end.

%% Reports any `h.arena.exit` scrub entry that would erroneously overwrite a value still live across the exit.
xa_air_ra_chk_ae_live(ScrubLocs, LiveLocs, AePos, Errs) ->
    case (ScrubLocs =:= nil orelse ScrubLocs =:= []) of
        true -> Errs;
        false ->
            Loc = al_car(ScrubLocs),
            case maps:is_key(Loc, LiveLocs) of
                true ->
                    xa_air_ra_chk_ae_live(
                        al_cdr(ScrubLocs),
                        LiveLocs,
                        AePos,
                        al_cons(("arena-exit scrub overwrites live loc " ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(AePos)))), Errs)
                    );
                false -> xa_air_ra_chk_ae_live(al_cdr(ScrubLocs), LiveLocs, AePos, Errs)
            end
    end.

%% Verifies each `h.catch.enter` handler edge from `bid` agrees with the handler block's entry arena stack.
xa_air_ra_chk_arena_h_edges(HEdges, Bid, Nblks, ArenaIn, Errs) ->
    case (HEdges =:= nil orelse HEdges =:= []) of
        true -> Errs;
        false ->
            He = al_car(HEdges),
            Hid = al_nth(0, He),
            HStk = al_nth(1, He),
            case ((Hid >= 0) andalso
                (Hid < Nblks) andalso
                ((not maps:is_key(Hid, ArenaIn)) orelse (not (maps:get(Hid, ArenaIn, nil) =:= HStk)))) of
                true ->
                    xa_air_ra_chk_arena_h_edges(
                        al_cdr(HEdges),
                        Bid,
                        Nblks,
                        ArenaIn,
                        al_cons(("arena-cfg handler stack mismatch from block " ++ (al_str(Bid) ++ (" to " ++ al_str(Hid)))), Errs)
                    );
                false -> xa_air_ra_chk_arena_h_edges(al_cdr(HEdges), Bid, Nblks, ArenaIn, Errs)
            end
    end.

%% Verifies every normal successor edge from `bid` (xa-air-ra-mblk-norm-succs) agrees with `out-stk` on its target's
%% entry arena stack, a jump into a handler included; abnormal catch edges are left to xa-air-ra-chk-arena-h-edges.
xa_air_ra_chk_arena_succ_edges(Succs, Bid, OutStk, Nblks, ArenaIn, Errs) ->
    case (Succs =:= nil orelse Succs =:= []) of
        true -> Errs;
        false ->
            S = al_car(Succs),
            case ((S >= 0) andalso
                (S < Nblks) andalso
                ((not maps:is_key(S, ArenaIn)) orelse (not (maps:get(S, ArenaIn, nil) =:= OutStk)))) of
                true ->
                    xa_air_ra_chk_arena_succ_edges(
                        al_cdr(Succs),
                        Bid,
                        OutStk,
                        Nblks,
                        ArenaIn,
                        al_cons(("arena-cfg edge stack mismatch from block " ++ (al_str(Bid) ++ (" to " ++ al_str(S)))), Errs)
                    );
                false -> xa_air_ra_chk_arena_succ_edges(al_cdr(Succs), Bid, OutStk, Nblks, ArenaIn, Errs)
            end
    end.

%% Walks reachable blocks in `ord` to confirm every normal and `h.catch.enter` edge agrees on arena-region stacks.
xa_air_ra_chk_arena_cfg_blks(Ord, Blks, Nblks, IdMap, ArenaIn, CstkIn, Errs) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> Errs;
        false ->
            Bid = al_car(Ord),
            case (not maps:is_key(Bid, ArenaIn)) of
                true -> xa_air_ra_chk_arena_cfg_blks(al_cdr(Ord), Blks, Nblks, IdMap, ArenaIn, CstkIn, Errs);
                false ->
                    Blk = al_at(Blks, Bid),
                    Minsts = xa_air_ra_mblk_minsts(Blk),
                    Step = xa_air_ra_arena_blk_step(
                        Minsts,
                        0,
                        al_len(Minsts),
                        Bid,
                        IdMap,
                        maps:get(Bid, ArenaIn, nil),
                        maps:get(Bid, CstkIn, nil),
                        xa_air_ra_mblk_catch_enters(Blk),
                        nil
                    ),
                    _Th1 = Errs,
                    _Th2 = xa_air_ra_chk_arena_h_edges(al_at(Step, 2), Bid, Nblks, ArenaIn, _Th1),
                    _Th3 = xa_air_ra_chk_arena_succ_edges(
                        xa_air_ra_mblk_norm_succs(Blk),
                        Bid,
                        al_at(Step, 0),
                        Nblks,
                        ArenaIn,
                        _Th2
                    ),
                    xa_air_ra_chk_arena_cfg_blks(al_cdr(Ord), Blks, Nblks, IdMap, ArenaIn, CstkIn, _Th3)
            end
    end.

%% Independent region-based scrub verification
%% Recomputes expected arena-exit scrub sets from the checker's precise live locations (`ae-m`: ae-pos -> locations of
%% val vregs live across it) and checks every exit for missing scrubs and live-value clobbers.
xa_air_ra_chk_arena_exits(AeList, ScrubPlan, Ivs, LocMap, Target, AeM, Errs) ->
    case (AeList =:= nil orelse AeList =:= []) of
        true -> Errs;
        false ->
            Ae = al_car(AeList),
            AePos = al_nth(0, Ae),
            ResVids = al_nth(1, Ae),
            ClosingRid = al_nth(2, Ae),
            Lm0 = maps:get(AePos, AeM, nil),
            LiveLocs = case (Lm0 =:= nil orelse Lm0 =:= []) of
                true -> #{};
                false -> Lm0
            end,
            Expected = xa_air_ra_scrub_locs_for_ae(Ivs, ClosingRid, ResVids, LiveLocs, LocMap, Target, #{}, nil),
            Entry = xa_air_ra_chk_ae_find(AePos, ScrubPlan),
            case (Entry =:= nil orelse Entry =:= []) of
                true ->
                    xa_air_ra_chk_arena_exits(
                        al_cdr(AeList),
                        ScrubPlan,
                        Ivs,
                        LocMap,
                        Target,
                        AeM,
                        al_cons(("missing scrub-plan entry for arena-exit at pos " ++ al_str(AePos)), Errs)
                    );
                false ->
                    Slocs = al_nth(1, Entry),
                    Sm = xa_air_ra_wl_set_loop(Slocs, #{}),
                    _Th1 = Errs,
                    _Th2 = xa_air_ra_chk_ae_missing(Expected, Sm, AePos, _Th1),
                    _Th3 = xa_air_ra_chk_ae_live(Slocs, LiveLocs, AePos, _Th2),
                    xa_air_ra_chk_arena_exits(al_cdr(AeList), ScrubPlan, Ivs, LocMap, Target, AeM, _Th3)
            end
    end.

%% Verifies that a sequentialized parallel-copy move list contains zero illegal memory-to-memory moves.
xa_air_ra_chk_parcopy_movs(Movs, Errs) ->
    case (Movs =:= nil orelse Movs =:= []) of
        true -> Errs;
        false ->
            M = al_car(Movs),
            case ((is_list(M) andalso M =/= []) andalso
                (al_car(M) =:= mov) andalso
                al_truthy(xa_air_ra_parcopy_slot_p(al_nth(1, M))) andalso
                al_truthy(xa_air_ra_parcopy_slot_p(al_nth(2, M)))) of
                true -> xa_air_ra_chk_parcopy_movs(al_cdr(Movs), al_cons("parcopy emitted illegal mem-to-mem mov", Errs));
                false -> xa_air_ra_chk_parcopy_movs(al_cdr(Movs), Errs)
            end
    end.

%% Audits all resolved edge parallel copies for resolver errors and forbidden memory-to-memory moves.
xa_air_ra_chk_parcopies(Pcs, Errs) ->
    case (Pcs =:= nil orelse Pcs =:= []) of
        true -> Errs;
        false ->
            Movs = al_nth(2, al_car(Pcs)),
            case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
                true -> xa_air_ra_chk_parcopies(al_cdr(Pcs), al_cons(("parcopy error: " ++ al_nth(1, Movs)), Errs));
                false -> xa_air_ra_chk_parcopies(al_cdr(Pcs), xa_air_ra_chk_parcopy_movs(Movs, Errs))
            end
    end.

%% Tallies 16-byte SIMD vs 8-byte scalar raw slots observed by the checker to independently validate `raw-bytes`.
% -spec xa_air_ra_chk_sum_raw_sizes(xa_air_ra_iset(), xa_air_ra_int_map(), integer(), integer()) -> xa_air_ra_int_pair().
xa_air_ra_chk_sum_raw_sizes(Keys, RawSizes, N16, N8) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> al_cons(N16, N8);
        false ->
            Sz = maps:get(al_car(Keys), RawSizes, nil),
            case (Sz > 8) of
                true -> xa_air_ra_chk_sum_raw_sizes(al_cdr(Keys), RawSizes, al_wrap((N16 + 1)), N8);
                false -> xa_air_ra_chk_sum_raw_sizes(al_cdr(Keys), RawSizes, N16, al_wrap((N8 + 1)))
            end
    end.

%% True when save-plan entries `ents` hold a `(loc save-loc rk)` pair saving register `loc` with kind `rk`.
xa_air_ra_chk_plan_has_p(Ents, Loc, Rk) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> nil;
        false -> case ((al_nth(0, al_car(Ents)) =:= Loc) andalso (al_nth(2, al_car(Ents)) =:= Rk)) of
            true -> true;
            false -> xa_air_ra_chk_plan_has_p(al_cdr(Ents), Loc, Rk)
        end
    end.

%% Checks the vregs live across one checker-visited instruction via unordered `map-fold` (zero `map-keys` sort):
%% across a call or safepoint they need a location legal there (R1/R2 rules with both crossing flags set); across a
%% cold safepoint a caller-saved register must be saved by the plan (never a SIMD value); and no clobbered register
%% may hold them.
xa_air_ra_chk_precise_vids(Live, Defs, SpP, CallP, CspP, Clobs, Ents, LocMap, VrepM, Target, CountedP, Ipos, Errs) ->
    case ((Live =:= nil orelse Live =:= []) orelse (al_len(Live) =:= 0)) of
        true -> Errs;
        false ->
            al_map_fold(fun(Es, Vid, _V) -> Loc = maps:get(Vid, LocMap, nil),
    Rk = xa_air_ra_rep_kind(maps:get(Vid, VrepM, nil)),
    CsaveP = case al_truthy(CspP) of
        true ->
            case is_list(Loc) of
                true ->
                    case xa_air_ra_tgt_is_scratch_p(Target, Loc) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_air_ra_tgt_is_fp_p(Target, Loc)
                    end;
                false -> nil
            end;
        false -> nil
    end,
    case ((Loc =:= nil orelse Loc =:= []) orelse maps:is_key(Vid, Defs)) of
        true -> Es;
        false -> case ((al_truthy(SpP) orelse
                al_truthy(CallP) orelse
                (al_truthy(CspP) andalso (not al_truthy(CsaveP)))) andalso
            (not al_truthy(xa_air_ra_chk_loc_allowed_p(
                Rk,
                case SpP of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> CspP end,
                CallP,
                CountedP,
                Loc,
                Target
            )))) of
            true -> al_cons(("live-across violation on vreg " ++ (al_str(Vid) ++ (" loc=" ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(Ipos)))))), Es);
            false -> case (is_list(Loc) andalso al_truthy(xa_air_ra_in_list_p(Loc, Clobs))) of
                true -> al_cons(("live-across clobber of vreg " ++ (al_str(Vid) ++ (" reg=" ++ (Loc ++ (" at pos " ++ al_str(Ipos)))))), Es);
                false -> case (al_truthy(CsaveP) andalso
                    ((Rk =:= simd) orelse (not al_truthy(xa_air_ra_chk_plan_has_p(Ents, Loc, Rk))))) of
                    true -> al_cons(("cold-safepoint save missing for vreg " ++ (al_str(Vid) ++ (" reg=" ++ (Loc ++ (" at pos " ++ al_str(Ipos)))))), Es);
                    false -> Es
                end
            end
        end
    end end, Errs, Live)
    end.

%% Removes the vregs of `opnds` from the live set map.
xa_air_ra_chk_live_kill(Opnds, Live) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> Live;
        false -> xa_air_ra_chk_live_kill(al_cdr(Opnds), maps:remove(al_at(al_car(Opnds), 1), Live))
    end.

%% Checker definition counts: adds one definition to the count of every operand vreg in `opnds`.
xa_air_ra_chk_cc_count_opnds(Opnds, M) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> M;
        false ->
            V = al_at(al_car(Opnds), 1),
            C = maps:get(V, M, nil),
            xa_air_ra_chk_cc_count_opnds(
                al_cdr(Opnds),
                al_put(M, V, case (C =:= nil orelse C =:= []) of
                    true -> 1;
                    false -> al_wrap((C + 1))
                end)
            )
    end.

%% Adds one definition to the count of every vreg in `vids` (block parameters).
xa_air_ra_chk_cc_count_vids(Vids, M) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> M;
        false ->
            C = maps:get(al_car(Vids), M, nil),
            xa_air_ra_chk_cc_count_vids(
                al_cdr(Vids),
                al_put(M, al_car(Vids), case (C =:= nil orelse C =:= []) of
                    true -> 1;
                    false -> al_wrap((C + 1))
                end)
            )
    end.

%% Definition counts of minsts[i..n).
xa_air_ra_chk_cc_count_insts(Minsts, I, N, M) ->
    case (I >= N) of
        true -> M;
        false ->
            xa_air_ra_chk_cc_count_insts(
                Minsts,
                al_wrap((I + 1)),
                N,
                xa_air_ra_chk_cc_count_opnds(al_at(al_at(Minsts, I), 2), M)
            )
    end.

%% Checker copy classes, computed independently of the allocator: definition counts over the blocks of the linear
%% order `ord` (the blocks the allocator numbers).
xa_air_ra_chk_cc_count(Ord, Blks, M) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> M;
        false ->
            Blk = al_at(Blks, al_car(Ord)),
            xa_air_ra_chk_cc_count(
                al_cdr(Ord),
                Blks,
                xa_air_ra_chk_cc_count_insts(
                    al_at(Blk, 4),
                    0,
                    al_len(al_at(Blk, 4)),
                    xa_air_ra_chk_cc_count_vids(al_at(Blk, 3), M)
                )
            )
    end.

%% Direct sources `d -> u` of the pure copies (one def, one use, both vregs defined exactly once) in minsts[i..n).
xa_air_ra_chk_cc_src_insts(Minsts, I, N, Cnt, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Mi = al_at(Minsts, I),
            Defs = al_at(Mi, 2),
            Uses = al_at(Mi, 1),
            D = case ((is_list(Defs) andalso Defs =/= []) andalso al_null(al_cdr(Defs))) of
                true -> al_at(al_car(Defs), 1);
                false -> nil
            end,
            U = case ((is_list(Uses) andalso Uses =/= []) andalso al_null(al_cdr(Uses))) of
                true -> al_at(al_car(Uses), 1);
                false -> nil
            end,
            xa_air_ra_chk_cc_src_insts(
                Minsts,
                al_wrap((I + 1)),
                N,
                Cnt,
                case ((not (D =:= nil orelse D =:= [])) andalso
                    (not (U =:= nil orelse U =:= [])) andalso
                    (not (D =:= U)) andalso
                    (maps:get(D, Cnt, nil) =:= 1) andalso
                    (maps:get(U, Cnt, nil) =:= 1) andalso
                    al_truthy(xa_air_ra_copy_op_p(al_at(Mi, 0)))) of
                    true -> al_put(M, D, U);
                    false -> M
                end
            )
    end.

%% Direct copy sources over the blocks of `ord`.
xa_air_ra_chk_cc_src(Ord, Blks, Cnt, M) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> M;
        false ->
            Minsts = al_at(al_at(Blks, al_car(Ord)), 4),
            xa_air_ra_chk_cc_src(
                al_cdr(Ord),
                Blks,
                Cnt,
                xa_air_ra_chk_cc_src_insts(Minsts, 0, al_len(Minsts), Cnt, M)
            )
    end.

%% Follows copy sources from `v` to the class root (at most `k` hops; past that the copy `v0` is its own class).
xa_air_ra_chk_cc_follow(V0, V, Src, K) ->
    U = maps:get(V, Src, nil),
    case (U =:= nil orelse U =:= []) of
        true -> V;
        false -> case (K =< 0) of
            true -> V0;
            false -> xa_air_ra_chk_cc_follow(V0, U, Src, al_wrap((K - 1)))
        end
    end.

%% Root map `vid -> root` for every copy in `ds`.
xa_air_ra_chk_cc_roots_loop(Ds, Src, M) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> M;
        false ->
            xa_air_ra_chk_cc_roots_loop(
                al_cdr(Ds),
                Src,
                al_put(M, al_car(Ds), xa_air_ra_chk_cc_follow(al_car(Ds), al_car(Ds), Src, 64))
            )
    end.

%% The checker's copy-class root map of `mfn` over its linear block order `ord`.
xa_air_ra_chk_cc_roots(Mfn, Ord) ->
    Blks = al_at(Mfn, 3),
    Src = xa_air_ra_chk_cc_src(Ord, Blks, xa_air_ra_chk_cc_count(Ord, Blks, #{}), #{}),
    xa_air_ra_chk_cc_roots_loop(maps:keys(Src), Src, #{}).

%% Copy class of `v` (its root, or itself).
xa_air_ra_chk_cls(V, Ccm) ->
    R = maps:get(V, Ccm, nil),
    case (R =:= nil orelse R =:= []) of
        true -> V;
        false -> R
    end.

%% A vreg among `ws` other than `v` that is live, not defined by the instruction and of another copy class, or nil.
xa_air_ra_chk_occ_foe(Ws, V, Cls, Live, Dset, Ccm) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> nil;
        false -> case ((not (al_car(Ws) =:= V)) andalso
            maps:is_key(al_car(Ws), Live) andalso
            (not maps:is_key(al_car(Ws), Dset)) andalso
            (not (xa_air_ra_chk_cls(al_car(Ws), Ccm) =:= Cls))) of
            true -> al_car(Ws);
            false -> xa_air_ra_chk_occ_foe(al_cdr(Ws), V, Cls, Live, Dset, Ccm)
        end
    end.

%% Number of live vregs among `ws`.
xa_air_ra_chk_live_count(Ws, Live, K) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> K;
        false -> case maps:is_key(al_car(Ws), Live) of
            true -> xa_air_ra_chk_live_count(al_cdr(Ws), Live, al_wrap((K + 1)));
            false -> xa_air_ra_chk_live_count(al_cdr(Ws), Live, K)
        end
    end.

%% Reports defs whose location holds another vreg (of another copy class) live after the instruction, or another def's
%% location.
xa_air_ra_chk_def_interf(Defs, Dset, Live, Occ, LocMap, Ccm, Seen, Ipos, Errs) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Errs;
        false ->
            D = al_at(al_car(Defs), 1),
            Loc = maps:get(D, LocMap, nil),
            W = case (Loc =:= nil orelse Loc =:= []) of
                true -> nil;
                false -> xa_air_ra_chk_occ_foe(maps:get(Loc, Occ, nil), D, xa_air_ra_chk_cls(D, Ccm), Live, Dset, Ccm)
            end,
            Errs1 = case (Loc =:= nil orelse Loc =:= []) of
                true -> Errs;
                false -> case maps:is_key(Loc, Seen) of
                    true -> al_cons(("interference: two defs share " ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(Ipos)))), Errs);
                    false -> case (not (W =:= nil orelse W =:= [])) of
                        true -> al_cons(("interference: def of vreg " ++ (al_str(D) ++ (" overwrites live vreg " ++ (al_str(W) ++ (" in " ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(Ipos)))))))), Errs);
                        false -> Errs
                    end
                end
            end,
            xa_air_ra_chk_def_interf(
                al_cdr(Defs),
                Dset,
                Live,
                Occ,
                LocMap,
                Ccm,
                case (Loc =:= nil orelse Loc =:= []) of
                    true -> Seen;
                    false -> al_put(Seen, Loc, true)
                end,
                Ipos,
                Errs1
            )
    end.

%% Reports an early-clobber def sharing the location of another vreg the same instruction reads.
xa_air_ra_chk_early_uses(D, Dloc, Uses, LocMap, Ipos, Errs) ->
    case (Uses =:= nil orelse Uses =:= []) of
        true -> Errs;
        false -> case ((not (al_at(al_car(Uses), 1) =:= D)) andalso
            (maps:get(al_at(al_car(Uses), 1), LocMap, nil) =:= Dloc)) of
            true -> xa_air_ra_chk_early_uses(
                D,
                Dloc,
                al_cdr(Uses),
                LocMap,
                Ipos,
                al_cons(("interference: early-clobber def of vreg " ++ (al_str(D) ++ (" shares a use location at pos " ++ al_str(Ipos)))), Errs)
            );
            false -> xa_air_ra_chk_early_uses(D, Dloc, al_cdr(Uses), LocMap, Ipos, Errs)
        end
    end.

%% Applies xa-air-ra-chk-early-uses to every early-clobber def.
xa_air_ra_chk_early_interf(Defs, Uses, LocMap, Ipos, Errs) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Errs;
        false ->
            xa_air_ra_chk_early_interf(
                al_cdr(Defs),
                Uses,
                LocMap,
                Ipos,
                case ((al_at(al_car(Defs), 2) =:= early) andalso
                    (not al_null(maps:get(al_at(al_car(Defs), 1), LocMap, nil)))) of
                    true ->
                        xa_air_ra_chk_early_uses(
                            al_at(al_car(Defs), 1),
                            maps:get(al_at(al_car(Defs), 1), LocMap, nil),
                            Uses,
                            LocMap,
                            Ipos,
                            Errs
                        );
                    false -> Errs
                end
            )
    end.

%% Removes defs from the location occupancy map (going backward a def ends its vreg's liveness).
xa_air_ra_chk_occ_kill(Defs, Occ, LocMap) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Occ;
        false ->
            D = al_at(al_car(Defs), 1),
            Loc = maps:get(D, LocMap, nil),
            Ws = case (Loc =:= nil orelse Loc =:= []) of
                true -> nil;
                false -> maps:get(Loc, Occ, nil)
            end,
            xa_air_ra_chk_occ_kill(
                al_cdr(Defs),
                case (Ws =:= nil orelse Ws =:= []) of
                    true -> Occ;
                    false ->
                        Ws1 = xa_air_opt_l_dp_back_preds(Ws, D, nil),
                        case (Ws1 =:= nil orelse Ws1 =:= []) of
                            true -> maps:remove(Loc, Occ);
                            false -> al_put(Occ, Loc, Ws1)
                        end
                end,
                LocMap
            )
    end.

%% Adds the vregs of `vids` (now live) to the occupancy map, reporting a location already held by a live vreg of another
%% copy class; returns `(occ . errs)`.
xa_air_ra_chk_occ_gen(Vids, Live, Occ, LocMap, Ccm, Ipos, Errs) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> al_cons(Occ, Errs);
        false ->
            V = al_car(Vids),
            Loc = maps:get(V, LocMap, nil),
            case (Loc =:= nil orelse Loc =:= []) of
                true -> xa_air_ra_chk_occ_gen(al_cdr(Vids), Live, Occ, LocMap, Ccm, Ipos, Errs);
                false ->
                    Ws = maps:get(Loc, Occ, nil),
                    W = xa_air_ra_chk_occ_foe(Ws, V, xa_air_ra_chk_cls(V, Ccm), Live, #{}, Ccm),
                    Occ1 = case al_truthy(xa_air_ra_in_list_p(V, Ws)) of
                        true -> Occ;
                        false -> al_put(Occ, Loc, al_cons(V, Ws))
                    end,
                    xa_air_ra_chk_occ_gen(
                        al_cdr(Vids),
                        Live,
                        Occ1,
                        LocMap,
                        Ccm,
                        Ipos,
                        case (W =:= nil orelse W =:= []) of
                            true -> Errs;
                            false -> al_cons(("interference: live vregs " ++ (al_str(W) ++ (" and " ++ (al_str(V) ++ (" share " ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(Ipos)))))))), Errs)
                        end
                    )
            end
    end.

%% Reports block parameters sharing a location with each other or with another vreg live at the block start.
xa_air_ra_chk_param_interf(Params, Live, Occ, LocMap, Ccm, Seen, Bstart, Errs) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> Errs;
        false ->
            P = al_car(Params),
            Loc = maps:get(P, LocMap, nil),
            W = case (Loc =:= nil orelse Loc =:= []) of
                true -> nil;
                false -> xa_air_ra_chk_occ_foe(maps:get(Loc, Occ, nil), P, -1, Live, #{}, Ccm)
            end,
            Errs1 = case (Loc =:= nil orelse Loc =:= []) of
                true -> Errs;
                false -> case maps:is_key(Loc, Seen) of
                    true -> al_cons(("interference: two block parameters share " ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(Bstart)))), Errs);
                    false -> case (not (W =:= nil orelse W =:= [])) of
                        true -> al_cons(("interference: block parameter " ++ (al_str(P) ++ (" overwrites live vreg " ++ (al_str(W) ++ (" in " ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(Bstart)))))))), Errs);
                        false -> Errs
                    end
                end
            end,
            xa_air_ra_chk_param_interf(
                al_cdr(Params),
                Live,
                Occ,
                LocMap,
                Ccm,
                case (Loc =:= nil orelse Loc =:= []) of
                    true -> Seen;
                    false -> al_put(Seen, Loc, true)
                end,
                Bstart,
                Errs1
            )
    end.

%% Reports locations holding two live vregs (pure copies of one value) across a call, safepoint, cold safepoint or
%% clobbering instruction via unordered `map-fold` (zero `map-keys` sort), where save plans, scrubs and GC root
%% updates assume one vreg per location.
xa_air_ra_chk_coloc(Live, LiveAfter, Occ, LocMap, Ipos, Errs) ->
    case ((Live =:= nil orelse Live =:= []) orelse (al_len(Live) =:= 0)) of
        true -> Errs;
        false ->
            al_map_fold(fun(Es, Vid, _V) -> Loc = maps:get(Vid, LocMap, nil),
    case ((not (Loc =:= nil orelse Loc =:= [])) andalso
        (xa_air_ra_chk_live_count(maps:get(Loc, Occ, nil), LiveAfter, 0) > 1)) of
        true -> al_cons(("interference: co-located copies live across pos " ++ (al_str(Ipos) ++ (" in " ++ format_sexp(Loc)))), Es);
        false -> Es
    end end, Errs, Live)
    end.

%% Checks one cold safepoint's save entries `((reg save-loc rk) ...)`: each register saved once and holding exactly one
%% vreg live across the instruction (live after, not defined by it), of kind `rk`, so no save slot gets a stale value.
xa_air_ra_chk_plan_ents(Ents, Dset, Live, Occ, VrepM, Seen, Ipos, Errs) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> Errs;
        false ->
            Reg = al_nth(0, al_car(Ents)),
            Rk = al_nth(2, al_car(Ents)),
            Ws = maps:get(Reg, Occ, nil),
            W = case (is_list(Ws) andalso Ws =/= []) of
                true -> al_car(Ws);
                false -> nil
            end,
            Bad = case maps:is_key(Reg, Seen) of
                true -> "register saved twice";
                false -> case ((W =:= nil orelse W =:= []) orelse
                    (not al_null(al_cdr(Ws))) orelse
                    (not maps:is_key(W, Live)) orelse
                    maps:is_key(W, Dset)) of
                    true -> "saved register holds no single live-across vreg";
                    false -> case (not (xa_air_ra_rep_kind(maps:get(W, VrepM, nil)) =:= Rk)) of
                        true -> "save kind differs from the live vreg's";
                        false -> nil
                    end
                end
            end,
            xa_air_ra_chk_plan_ents(
                al_cdr(Ents),
                Dset,
                Live,
                Occ,
                VrepM,
                al_put(Seen, Reg, true),
                Ipos,
                case (Bad =:= nil orelse Bad =:= []) of
                    true -> Errs;
                    false -> al_cons(("cold-safepoint plan: " ++ (Bad ++ (" (" ++ (al_str(Reg) ++ (") at pos " ++ al_str(Ipos)))))), Errs)
                end
            )
    end.

%% Collects live `val` locations directly from `live` map via O(K) unordered `map-fold` (zero `map-keys` sort).
xa_air_ra_chk_ae_live_locs_map(Live, Dset, LocMap, VrepM) ->
    case ((Live =:= nil orelse Live =:= []) orelse (al_len(Live) =:= 0)) of
        true -> #{};
        false ->
            al_map_fold(fun(M, V, _Val) -> Loc = maps:get(V, LocMap, nil),
    case ((not (Loc =:= nil orelse Loc =:= [])) andalso
        (not maps:is_key(V, Dset)) andalso
        (xa_air_ra_rep_kind(maps:get(V, VrepM, nil)) =:= val)) of
        true -> al_put(M, Loc, true);
        false -> M
    end end, #{}, Live)
    end.

%% Backward per-instruction liveness over one block from its live-out set, checking every vreg live across each
%% non-tail call, safepoint, cold safepoint or clobbering instruction (calls and default safepoints clobber every
%% caller-saved register; `plan-m` maps cold-safepoint positions to their save entries), precise interference, the
%% save entries, and recording `ae-pos -> live val locations` at arena exits (using `abn-ctx` for exact suffix
%% liveness when the block carries abnormal catch edges). Returns `(vec errs live occ ae-m)`.
xa_air_ra_chk_precise_insts(Minsts, I, BlkStart, Live, Occ, LocMap, VrepM, Target, CountedP, AllCaller, PlanM, Ccm, AeM, AbnCtx, Errs) ->
    case (I < 0) of
        true -> al_vec([Errs, Live, Occ, AeM]);
        false ->
            Mi = al_at(Minsts, I),
            Ipos = al_wrap((BlkStart + al_wrap((2 * al_wrap((I + 1)))))),
            Fl = al_at(Mi, 4),
            TcallP = case ((Fl band 3) =:= 0) of
                true -> nil;
                false -> xa_air_v_tailcall_op_p(al_at(Mi, 0))
            end,
            CspP = (not ((Fl band 256) =:= 0)),
            SpP = ((not al_truthy(TcallP)) andalso (not al_truthy(CspP)) andalso (not ((Fl band 1) =:= 0))),
            CallP = ((not al_truthy(TcallP)) andalso (not al_truthy(CspP)) andalso (not ((Fl band 2) =:= 0))),
            Clobs0 = al_at(Mi, 3),
            Clobs = case (al_truthy(CallP) orelse (al_truthy(SpP) andalso (Clobs0 =:= nil orelse Clobs0 =:= []))) of
                true -> AllCaller;
                false -> Clobs0
            end,
            Defs = al_at(Mi, 2),
            Uses = al_at(Mi, 1),
            Dset = xa_air_ra_opnds_add_defs(Defs, #{}),
            Live1 = xa_air_ra_chk_live_kill(Defs, Live),
            SpecialP = case (not (Clobs =:= nil orelse Clobs =:= [])) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case SpP of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case CallP of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case CspP of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            (not ((Fl band 32) =:= 0))
                                    end
                            end
                    end
            end,
            ColocP = case SpP of
                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                _ ->
                    case CspP of
                        AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                        _ ->
                            (not ((Fl band 32) =:= 0))
                    end
            end,
            Errs1a = case (not al_truthy(SpecialP)) of
                true -> Errs;
                false ->
                    xa_air_ra_chk_precise_vids(
                        Live,
                        Dset,
                        SpP,
                        CallP,
                        CspP,
                        Clobs,
                        case al_truthy(CspP) of
                            true -> maps:get(Ipos, PlanM, nil);
                            false -> nil
                        end,
                        LocMap,
                        VrepM,
                        Target,
                        CountedP,
                        Ipos,
                        Errs
                    )
            end,
            Errs1 = case (not al_truthy(ColocP)) of
                true -> Errs1a;
                false -> xa_air_ra_chk_coloc(Live, Live1, Occ, LocMap, Ipos, Errs1a)
            end,
            Errs2 = begin
                _Th1 = Errs1,
                _Th2 = xa_air_ra_chk_def_interf(Defs, Dset, Live, Occ, LocMap, Ccm, #{}, Ipos, _Th1),
                xa_air_ra_chk_early_interf(Defs, Uses, LocMap, Ipos, _Th2)
            end,
            Errs3 = case al_truthy(CspP) of
                true -> xa_air_ra_chk_plan_ents(maps:get(Ipos, PlanM, nil), Dset, Live, Occ, VrepM, #{}, Ipos, Errs2);
                false -> Errs2
            end,
            AeM1 = case ((Fl band 32) =:= 0) of
                true -> AeM;
                false ->
                    al_put(AeM, Ipos, case (not (AbnCtx =:= nil orelse AbnCtx =:= [])) of
    true ->
        xa_air_ra_ae_exact_live_locs(
            al_nth(0, AbnCtx),
            al_nth(1, AbnCtx),
            I,
            al_nth(2, AbnCtx),
            al_nth(3, AbnCtx),
            LocMap,
            VrepM
        );
    false -> xa_air_ra_chk_ae_live_locs_map(Live, Dset, LocMap, VrepM)
end)
            end,
            Live2 = xa_air_ra_opnds_add_defs(Uses, Live1),
            Og = xa_air_ra_chk_occ_gen(
                xa_air_ra_liv_opnds_vids(Uses, nil),
                Live2,
                xa_air_ra_chk_occ_kill(Defs, Occ, LocMap),
                LocMap,
                Ccm,
                Ipos,
                Errs3
            ),
            xa_air_ra_chk_precise_insts(
                Minsts,
                al_wrap((I - 1)),
                BlkStart,
                Live2,
                al_car(Og),
                LocMap,
                VrepM,
                Target,
                CountedP,
                AllCaller,
                PlanM,
                Ccm,
                AeM1,
                AbnCtx,
                al_cdr(Og)
            )
    end.

%% Independent hole-aware crossing and interference check over every block (live-in/live-out sets from the shared
%% liveness solver and `cstk-in` for exact post-arena-exit suffix liveness); returns `(errs . ae-m)`.
xa_air_ra_chk_precise_blks(Ord, Blks, BlkSpans, LiveIn, LiveOut, CstkIn, LocMap, VrepM, Target, CountedP, PlanM, Ccm, AeM, Errs) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> al_cons(Errs, AeM);
        false ->
            Bid = al_car(Ord),
            Bs = maps:get(Bid, BlkSpans, nil),
            Blk = al_at(Blks, Bid),
            Minsts = al_at(Blk, 4),
            Lo = case (Bid < al_len(LiveOut)) of
                true -> al_at(LiveOut, Bid);
                false -> nil
            end,
            case (Bs =:= nil orelse Bs =:= []) of
                true ->
                    xa_air_ra_chk_precise_blks(
                        al_cdr(Ord),
                        Blks,
                        BlkSpans,
                        LiveIn,
                        LiveOut,
                        CstkIn,
                        LocMap,
                        VrepM,
                        Target,
                        CountedP,
                        PlanM,
                        Ccm,
                        AeM,
                        Errs
                    );
                false ->
                    Live0 = xa_air_ra_wl_set_loop(Lo, #{}),
                    Og = xa_air_ra_chk_occ_gen(Lo, Live0, #{}, LocMap, Ccm, al_cdr(Bs), Errs),
                    AbnCtx = case al_truthy(xa_air_ra_mblk_has_norm_succs_p(Blk)) of
                        true -> [Blks, Bid, LiveIn, CstkIn];
                        false -> nil
                    end,
                    R = xa_air_ra_chk_precise_insts(
                        Minsts,
                        al_wrap((al_len(Minsts) - 1)),
                        al_car(Bs),
                        Live0,
                        al_car(Og),
                        LocMap,
                        VrepM,
                        Target,
                        CountedP,
                        xa_air_ra_tgt_all_caller(Target),
                        PlanM,
                        Ccm,
                        AeM,
                        AbnCtx,
                        al_cdr(Og)
                    ),
                    Errs1 = xa_air_ra_chk_param_interf(
                        al_at(Blk, 3),
                        al_at(R, 1),
                        al_at(R, 2),
                        LocMap,
                        Ccm,
                        #{},
                        al_car(Bs),
                        al_at(R, 0)
                    ),
                    xa_air_ra_chk_precise_blks(
                        al_cdr(Ord),
                        Blks,
                        BlkSpans,
                        LiveIn,
                        LiveOut,
                        CstkIn,
                        LocMap,
                        VrepM,
                        Target,
                        CountedP,
                        PlanM,
                        Ccm,
                        al_at(R, 3),
                        Errs1
                    )
            end
    end.

%% Map each cold-safepoint instruction position in block `minsts` to `t` if GC-capable (bit 1 set) or `nil` if nogc.
xa_air_ra_chk_csp_insts(Minsts, I, N, BlkStart, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Fl = al_at(al_at(Minsts, I), 4),
            xa_air_ra_chk_csp_insts(
                Minsts,
                al_wrap((I + 1)),
                N,
                BlkStart,
                case ((Fl band 256) =:= 0) of
                    true -> M;
                    false -> al_put(M, al_wrap((BlkStart + al_wrap((2 * al_wrap((I + 1)))))), (not ((Fl band 1) =:= 0)))
                end
            )
    end.

%% Build `pos -> gc-capable-p` map over all cold-safepoint instructions of `mfn`.
xa_air_ra_chk_csp_map(Ord, Blks, BlkSpans, M) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> M;
        false ->
            Bid = al_car(Ord),
            Bs = maps:get(Bid, BlkSpans, nil),
            Minsts = al_at(al_at(Blks, Bid), 4),
            xa_air_ra_chk_csp_map(
                al_cdr(Ord),
                Blks,
                BlkSpans,
                case (Bs =:= nil orelse Bs =:= []) of
                    true -> M;
                    false -> xa_air_ra_chk_csp_insts(Minsts, 0, al_len(Minsts), al_car(Bs), M)
                end
            )
    end.

%% True when a cold safepoint at a position of `ps` may GC (`csp-m`, see xa-air-ra-chk-csp-map): it needs a counted
%% frame even when the MIR summary (mfn slot 4) misses it; a nogc one (flag 256 alone) does not.
xa_air_ra_chk_gc_csp_p(Ps, CspM) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false -> case al_truthy(maps:get(al_car(Ps), CspM, nil)) of
            true -> true;
            false -> xa_air_ra_chk_gc_csp_p(al_cdr(Ps), CspM)
        end
    end.

%% Save plan sanity: positions ascending, unique and cold safepoints (`csp-m`), every save slot a dedicated location
%% (a GC slot at or above `gc-floor` and below `n-gc-slots`, or a non-negative raw slot no vreg owns) never shared by
%% two saves of one position, every saved register caller-saved.
xa_air_ra_chk_save_plan(Plan, Prev, CspM, GcFloor, NGcSlots, OwnedM, Target, Errs) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> Errs;
        false ->
            Ent = al_car(Plan),
            Pos = al_car(Ent),
            GcCapP = maps:get(Pos, CspM, nil),
            _Th1 = case (Pos =< Prev) of
                true -> al_cons(("save plan position out of order: " ++ al_str(Pos)), Errs);
                false -> case (not maps:is_key(Pos, CspM)) of
                    true -> al_cons(("save plan position is no cold safepoint: " ++ al_str(Pos)), Errs);
                    false -> Errs
                end
            end,
            _Th2 = xa_air_ra_chk_save_slots(al_cdr(Ent), GcFloor, NGcSlots, GcCapP, OwnedM, Target, #{}, Pos, _Th1),
            xa_air_ra_chk_save_plan(al_cdr(Plan), Pos, CspM, GcFloor, NGcSlots, OwnedM, Target, _Th2)
    end.

%% Checks one position's `(reg save-loc rk)` pairs (see xa-air-ra-chk-save-plan).
xa_air_ra_chk_save_slots(Pairs, GcFloor, NGcSlots, GcCapP, OwnedM, Target, Seen, Pos, Errs) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> Errs;
        false ->
            Reg = al_nth(0, al_car(Pairs)),
            Sl = al_nth(1, al_car(Pairs)),
            Rk = al_nth(2, al_car(Pairs)),
            Bad = case (not (is_list(Reg) andalso
                (al_truthy(xa_air_ra_tgt_is_scratch_p(Target, Reg)) orelse
                    al_truthy(xa_air_ra_tgt_is_fp_p(Target, Reg))))) of
                true -> "saved register not caller-saved";
                false -> case maps:is_key(Sl, Seen) of
                    true -> "shared save slot";
                    false -> case maps:is_key(Sl, OwnedM) of
                        true -> "save slot owned by a vreg";
                        false -> case ((Rk =:= val) andalso (al_truthy(GcCapP) orelse (NGcSlots > 0))) of
                            true -> case (al_truthy(xa_air_ra_gc_slot_p(Sl)) andalso
                                (al_nth(1, Sl) >= GcFloor) andalso
                                (al_nth(1, Sl) < NGcSlots)) of
                                true -> nil;
                                false -> "val save outside the GC save area"
                            end;
                            false -> case (al_truthy(xa_air_ra_raw_slot_p(Sl)) andalso (al_nth(1, Sl) >= 0)) of
                                true -> nil;
                                false -> "raw save not in a raw slot"
                            end
                        end
                    end
                end
            end,
            xa_air_ra_chk_save_slots(
                al_cdr(Pairs),
                GcFloor,
                NGcSlots,
                GcCapP,
                OwnedM,
                Target,
                al_put(Seen, Sl, true),
                Pos,
                case (Bad =:= nil orelse Bad =:= []) of
                    true -> Errs;
                    false -> al_cons((Bad ++ (" at pos " ++ al_str(Pos))), Errs)
                end
            )
    end.

%% Adds the raw save slots of a save plan (8 bytes each) to the checker's raw slot size map so the raw area must
%% cover them too.
xa_air_ra_chk_plan_raw_sizes(Plan, M) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> M;
        false -> xa_air_ra_chk_plan_raw_sizes(al_cdr(Plan), xa_air_ra_chk_pairs_raw_sizes(al_cdr(al_car(Plan)), M))
    end.

%% Adds one position's raw save slots to the raw slot size map (see xa-air-ra-chk-plan-raw-sizes).
xa_air_ra_chk_pairs_raw_sizes(Pairs, M) ->
    case (Pairs =:= nil orelse Pairs =:= []) of
        true -> M;
        false -> case (al_truthy(xa_air_ra_raw_slot_p(al_nth(1, al_car(Pairs)))) andalso
            (not maps:is_key(al_nth(1, al_nth(1, al_car(Pairs))), M))) of
            true -> xa_air_ra_chk_pairs_raw_sizes(al_cdr(Pairs), al_put(M, al_nth(1, al_nth(1, al_car(Pairs))), 8));
            false -> xa_air_ra_chk_pairs_raw_sizes(al_cdr(Pairs), M)
        end
    end.

%% Collects every stack slot location assigned to a vreg.
xa_air_ra_chk_owned_slots(Vregs, I, N, LocMap, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Loc = maps:get(al_at(al_at(Vregs, I), 0), LocMap, nil),
            xa_air_ra_chk_owned_slots(
                Vregs,
                al_wrap((I + 1)),
                N,
                LocMap,
                case al_truthy(xa_air_ra_any_slot_p(Loc)) of
                    true -> al_put(M, Loc, true);
                    false -> M
                end
            )
    end.

%% One past the highest GC slot index any vreg owns, and at least `floor` (the first free GC save slot index).
xa_air_ra_chk_gc_floor(Vregs, I, N, LocMap, Floor) ->
    case (I >= N) of
        true -> Floor;
        false ->
            Loc = maps:get(al_at(al_at(Vregs, I), 0), LocMap, nil),
            xa_air_ra_chk_gc_floor(
                Vregs,
                al_wrap((I + 1)),
                N,
                LocMap,
                case (al_truthy(xa_air_ra_gc_slot_p(Loc)) andalso (al_nth(1, Loc) >= Floor)) of
                    true -> al_wrap((al_nth(1, Loc) + 1));
                    false -> Floor
                end
            )
    end.

%% Independent post-allocation soundness verifier checking liveness, R1/R2/R4 invariants, overlaps, alignment, constraints, flags, parcopies, and scrubs.
%% Post-RA soundness checker entry point. The arena region pass refuses an ambiguous function by raising, which
%% must not escape a verifier whose contract is `(ok-p errs)`, so that case is reported here as an ordinary error.
xa_air_ra_check_result(Mfn, Target, Res) ->
    Pr = xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(Mfn)),
    Bid = al_nth(2, Pr),
    case (Bid =:= nil orelse Bid =:= []) of
        true -> xa_air_ra_check_result_core(Mfn, Target, Res, Pr);
        false -> [nil, [("arena-cfg ambiguous region stack at block " ++ al_str(Bid))]]
    end.

%% Full post-RA soundness check of one allocation, reached once the arena region CFG probe `pr` is unambiguous.
xa_air_ra_check_result_core(Mfn, Target, Res, Pr) ->
    Order = xa_air_ra_lin_order(Mfn),
    Liv = xa_air_ra_liveness(Mfn, Order, 0),
    Errs0 = case (not al_null(al_nth(3, Liv))) of
        true -> ["liveness worklist truncated before fixpoint"];
        false -> nil
    end,
    Ivinfo = xa_air_ra_build_intervals(Mfn, Order, al_nth(0, Liv), al_nth(1, Liv)),
    Ivs = xa_air_ra_ivinfo_ivs(Ivinfo),
    ClobMap = xa_air_ra_build_clob_map(
        Target,
        xa_air_ra_ivinfo_safepoints(Ivinfo),
        xa_air_ra_ivinfo_calls(Ivinfo),
        xa_air_ra_ivinfo_clobbers(Ivinfo)
    ),
    Vregs = al_at(Mfn, 2),
    Nv = al_len(Vregs),
    LocMap = xa_air_ra_res_loc_map(Res),
    LocVec = xa_air_ra_res_loc_vec(Res),
    CountedP = xa_air_ra_res_counted_p(Res),
    NGcSlots = xa_air_ra_res_n_gc_slots(Res),
    SavedRoots = xa_air_ra_res_saved_roots(Res),
    SavedRawsave = xa_air_ra_res_saved_rawsave(Res),
    SavedFpsave = xa_air_ra_res_saved_fpsave(Res),
    KRoots = xa_list_len(SavedRoots),
    SavedRootM = xa_air_ra_chk_saved_roots_set(SavedRoots, CountedP, #{}),
    SavedRawM = xa_air_ra_wl_set_loop(SavedRawsave, #{}),
    SavedFpM = xa_air_ra_wl_set_loop(SavedFpsave, #{}),
    RawBytes = xa_air_ra_res_raw_bytes(Res),
    TotBytes = xa_air_ra_res_total_frame_bytes(Res),
    Align = xa_air_ra_tgt_stack_align(Target),
    HasCatch = (not al_null(al_at(Mfn, 5))),
    CspM = xa_air_ra_chk_csp_map(Order, al_at(Mfn, 3), xa_air_ra_ivinfo_blk_spans(Ivinfo), #{}),
    HasSp = case (not al_null(al_at(Mfn, 4))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not al_null(xa_air_ra_ivinfo_safepoints(Ivinfo))) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case HasCatch of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            xa_air_ra_chk_gc_csp_p(maps:keys(CspM), CspM)
                    end
            end
    end,
    Errs1 = case al_truthy(CountedP) of
        true -> xa_air_ra_chk_saved_root_slots_order(SavedRoots, 0, Errs0);
        false -> case (not (NGcSlots =:= 0)) of
            true -> al_cons("uncounted frame must have n-gc-slots = 0", Errs0);
            false -> Errs0
        end
    end,
    Errs2 = case (al_truthy(HasSp) andalso (not al_truthy(CountedP))) of
        true -> al_cons("safepointing/catch function must have counted frame", Errs1);
        false -> Errs1
    end,
    Errs3 = case al_truthy(HasCatch) of
        true ->
            _Th1 = Errs2,
            _Th2 = xa_air_ra_chk_all_present(xa_air_ra_tgt_root(Target), SavedRootM, "has-catch root", _Th1),
            _Th3 = xa_air_ra_chk_all_present(xa_air_ra_tgt_rawsave(Target), SavedRawM, "has-catch rawsave", _Th2),
            xa_air_ra_chk_all_present(xa_air_ra_tgt_fpsave(Target), SavedFpM, "has-catch fpsave", _Th3);
        false -> Errs2
    end,
    Errs4 = case ((not (is_tuple(LocVec) andalso element(1, LocVec) =:= al_vec)) orelse
        (not (al_len(LocVec) =:= Nv))) of
        true -> al_cons("loc-vec length mismatch", Errs3);
        false -> xa_air_ra_chk_loc_vec(Vregs, 0, Nv, LocVec, LocMap, Errs3)
    end,
    Chk = xa_air_ra_chk_ivs_loop(
        Ivs,
        LocMap,
        Target,
        CountedP,
        KRoots,
        NGcSlots,
        SavedRootM,
        SavedRawM,
        SavedFpM,
        ClobMap,
        #{},
        #{},
        Errs4
    ),
    Buckets = al_nth(0, Chk),
    RawSizes = xa_air_ra_chk_plan_raw_sizes(xa_air_ra_res_save_plan(Res), al_nth(1, Chk)),
    Errs5 = al_nth(2, Chk),
    Rstats = xa_air_ra_chk_sum_raw_sizes(maps:keys(RawSizes), RawSizes, 0, 0),
    N16 = al_car(Rstats),
    N8 = al_cdr(Rstats),
    EffAlign = case (N16 > 0) of
        true -> xa_air_ra_max2(16, Align);
        false -> Align
    end,
    SaveRawBytes = al_wrap((8 * al_wrap((case al_truthy(CountedP) of
    true -> 0;
    false -> KRoots
end + al_wrap((xa_list_len(SavedRawsave) + xa_list_len(SavedFpsave))))))),
    ReqRaw = xa_air_ra_align_up(
        al_wrap((al_wrap((16 * N16)) + al_wrap((al_wrap((8 * N8)) + SaveRawBytes)))),
        EffAlign
    ),
    HdrGcBytes = case al_truthy(CountedP) of
        true -> al_wrap((8 * al_wrap((1 + NGcSlots))));
        false -> 0
    end,
    Errs6 = case (not (al_mod(RawBytes, EffAlign) =:= 0)) of
        true -> al_cons(("raw-bytes not aligned to " ++ al_str(EffAlign)), Errs5);
        false -> Errs5
    end,
    Errs7 = case (RawBytes < ReqRaw) of
        true -> al_cons(("raw-bytes too small: " ++ (al_str(RawBytes) ++ (" < " ++ al_str(ReqRaw)))), Errs6);
        false -> Errs6
    end,
    Errs8 = case (TotBytes < al_wrap((HdrGcBytes + RawBytes))) of
        true -> al_cons("total-frame-bytes smaller than hdr+gc+raw", Errs7);
        false -> Errs7
    end,
    Errs9 = case ((Align =:= 16) andalso (not (al_mod(TotBytes, 16) =:= 0))) of
        true -> al_cons("A64 total frame bytes not 16-byte aligned", Errs8);
        false -> Errs8
    end,
    Errs10 = case ((Align =:= 16) andalso al_truthy(CountedP) andalso (not (al_mod(HdrGcBytes, 16) =:= 0))) of
        true -> al_cons("A64 counted GC area not 16-byte aligned", Errs9);
        false -> Errs9
    end,
    Errs11 = xa_air_ra_chk_all_buckets(
        maps:keys(Buckets),
        Buckets,
        xa_air_ra_chk_adj_blks(al_at(Mfn, 3), 0, al_len(al_at(Mfn, 3)), #{}),
        xa_air_ra_chk_cc_roots(Mfn, Order),
        Errs10
    ),
    Errs12 = xa_air_ra_chk_moves_flags(xa_air_ra_res_moves(Res), xa_air_ra_ivinfo_flag_ranges(Ivinfo), Errs11),
    Errs13 = xa_air_ra_chk_flag_clobs(xa_air_ra_ivinfo_flag_clobs(Ivinfo), Errs12),
    MvMap = xa_air_ra_chk_index_moves(xa_air_ra_res_moves(Res), #{}),
    Errs14 = xa_air_ra_chk_constraints_blks(
        al_at(Mfn, 3),
        Order,
        xa_air_ra_ivinfo_blk_spans(Ivinfo),
        LocMap,
        MvMap,
        Errs13
    ),
    Errs15 = xa_air_ra_chk_parcopies(xa_air_ra_res_parcopies(Res), Errs14),
    Plan = xa_air_ra_res_save_plan(Res),
    OwnedM = xa_air_ra_chk_owned_slots(Vregs, 0, Nv, LocMap, #{}),
    GcFloor = xa_air_ra_chk_gc_floor(Vregs, 0, Nv, LocMap, KRoots),
    AcfgIdMap = al_nth(0, Pr),
    AcfgArenaIn = al_nth(1, Pr),
    AcfgCstkIn = al_nth(3, Pr),
    Prec = xa_air_ra_chk_precise_blks(
        Order,
        al_at(Mfn, 3),
        xa_air_ra_ivinfo_blk_spans(Ivinfo),
        al_nth(0, Liv),
        al_nth(1, Liv),
        AcfgCstkIn,
        LocMap,
        xa_air_ra_build_vrep_map(Vregs, 0, Nv, #{}),
        Target,
        CountedP,
        xa_be_leaf_ut_al_map(Plan, #{}),
        xa_air_ra_chk_cc_roots(Mfn, Order),
        #{},
        Errs15
    ),
    Errs16a = xa_air_ra_chk_arena_exits(
        xa_air_ra_ivinfo_arena_exits(Ivinfo),
        xa_air_ra_res_scrub_plan(Res),
        Ivs,
        LocMap,
        Target,
        al_cdr(Prec),
        al_car(Prec)
    ),
    Errs16 = case (al_len(AcfgIdMap) =:= 0) of
        true -> Errs16a;
        false ->
            xa_air_ra_chk_arena_cfg_blks(
                Order,
                xa_air_ra_mfn_blks(Mfn),
                al_len(xa_air_ra_mfn_blks(Mfn)),
                AcfgIdMap,
                AcfgArenaIn,
                AcfgCstkIn,
                Errs16a
            )
    end,
    Errs18 = xa_air_ra_chk_save_plan(Plan, -1, CspM, GcFloor, NGcSlots, OwnedM, Target, Errs16),
    Errs19 = case (xa_air_ra_tgt_name(Target) =:= "aarch64") of
        true -> xa_air_ra_chk_a64_csp_blks(al_at(Mfn, 3), 0, al_len(al_at(Mfn, 3)), CountedP, Plan, Errs18);
        false -> Errs18
    end,
    FinalErrs = lists:reverse(Errs19),
    [(FinalErrs =:= nil orelse FinalErrs =:= []), FinalErrs].

%% AArch64 cold-safepoint kinds (W13-A): every MIR flag-256 instruction of blocks [i, n) is a flag-257 `l.alloc` or a
%% clobber-free `call` / `call.u` / `call.rt` that kept its safepoint and call bits (never `call.clo`, `call.ext*`, a
%% `nogc` or NHR-demoted call), and a plan holding a GC save slot needs a counted frame.
xa_air_ra_chk_a64_csp_blks(Blks, I, N, CountedP, Plan, Errs) ->
    case (I >= N) of
        true ->
            case ((not al_truthy(CountedP)) andalso al_truthy(xa_air_ra_chk_plan_has_gc_p(Plan))) of
                true -> al_cons("A64 cold-safepoint save plan holds a GC save slot in an uncounted frame", Errs);
                false -> Errs
            end;
        false ->
            Ms = al_at(al_at(Blks, I), 4),
            xa_air_ra_chk_a64_csp_blks(
                Blks,
                al_wrap((I + 1)),
                N,
                CountedP,
                Plan,
                xa_air_ra_chk_a64_csp_insts(Ms, 0, al_len(Ms), Errs)
            )
    end.

%% Per-instruction body of xa-air-ra-chk-a64-csp-blks over minsts[i, n).
xa_air_ra_chk_a64_csp_insts(Ms, I, N, Errs) ->
    case (I >= N) of
        true -> Errs;
        false ->
            Mi = al_at(Ms, I),
            Op = al_at(Mi, 0),
            Fl = al_at(Mi, 4),
            Bad = ((not ((Fl band 256) =:= 0)) andalso
                (not al_truthy(case (Op =:= "l.alloc") of
                    true -> ((Fl band 259) =:= 257);
                    false ->
                        (((Op =:= "call") orelse (Op =:= "call.u") orelse (Op =:= "call.rt")) andalso
                            ((Fl band 3) =:= 3) andalso
                            al_null(al_at(Mi, 3)))
                end))),
            xa_air_ra_chk_a64_csp_insts(
                Ms,
                al_wrap((I + 1)),
                N,
                case al_truthy(Bad) of
                    true -> al_cons(("A64 cold safepoint on an ineligible instruction: " ++ al_str(Op)), Errs);
                    false -> Errs
                end
            )
    end.

%% True when a save plan `((pos (reg save-loc rk) ...) ...)` uses a GC save slot.
xa_air_ra_chk_plan_has_gc_p(Plan) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_ra_chk_ents_have_gc_p(al_cdr(al_car(Plan)))) of
            true -> true;
            false -> xa_air_ra_chk_plan_has_gc_p(al_cdr(Plan))
        end
    end.

%% True when one position's save entries use a GC save slot.
xa_air_ra_chk_ents_have_gc_p(Ents) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> nil;
        false -> case al_truthy(xa_air_ra_gc_slot_p(al_nth(1, al_car(Ents)))) of
            true -> true;
            false -> xa_air_ra_chk_ents_have_gc_p(al_cdr(Ents))
        end
    end.

%% Removes the occupancy entry for `vid` from `occ`.
% local
% -spec xa_air_ra_occ_drop_vid(any(), integer(), any()) -> any().
xa_air_ra_occ_drop_vid(Occ, Vid, Acc) ->
    case (Occ =:= nil orelse Occ =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_at(al_cdr(al_cdr(al_car(Occ))), 0) =:= Vid) of
            true -> xa_rev_prepend(Acc, al_cdr(Occ));
            false -> xa_air_ra_occ_drop_vid(al_cdr(Occ), Vid, al_cons(al_car(Occ), Acc))
        end
    end.

%% True when any vreg in `ps` is currently assigned register name `reg-s` in `loc-map`.
% local
xa_air_ra_recoal_has_reg_p(Ps, RegS, LocMap) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false -> case (maps:get(al_car(Ps), LocMap, nil) =:= RegS) of
            true -> true;
            false -> xa_air_ra_recoal_has_reg_p(al_cdr(Ps), RegS, LocMap)
        end
    end.

%% Looks up total edge weight of register index `r` in `(idx . w)` list `ws` (0 if absent).
% local
% -spec xa_air_ra_recoal_reg_w(any(), integer()) -> integer().
xa_air_ra_recoal_reg_w(Ws, R) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> 0;
        false -> case (al_car(al_car(Ws)) =:= R) of
            true -> al_cdr(al_car(Ws));
            false -> xa_air_ra_recoal_reg_w(al_cdr(Ws), R)
        end
    end.

%% Picks the heaviest register `r != cur` from `(idx . w)` list `ws` beating `best-w` that fits `rs` without soft hit.
% local
% -spec xa_air_ra_recoal_best(any(), integer(), any(), any(), any(), integer(), integer(), integer()) -> integer().
xa_air_ra_recoal_best(Ws, Cur, Occ, Rs, Softv, Vid, Best, BestW) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> Best;
        false ->
            R = al_car(al_car(Ws)),
            W = al_cdr(al_car(Ws)),
            case ((not (R =:= Cur)) andalso
                (W > BestW) andalso
                al_truthy(xa_air_ra_lx_fits_all_p(al_at(Occ, R), Rs)) andalso
                ((Softv =:= nil orelse Softv =:= []) orelse
                    al_null(al_at(Softv, R)) orelse
                    (not al_truthy(xa_air_ra_soft_hit_p(al_at(Softv, R), Vid, Rs))))) of
                true -> xa_air_ra_recoal_best(al_cdr(Ws), Cur, Occ, Rs, Softv, Vid, R, W);
                false -> xa_air_ra_recoal_best(al_cdr(Ws), Cur, Occ, Rs, Softv, Vid, Best, BestW)
            end
    end.

%% Post-scan weighted edge-copy re-coalescing: moves non-fixed intervals (whose tie hints are unsatisfied and have no
%% coalesced tie-child) into an already-used `ein`/`eout` partner register strictly increasing total coalesced edge weight.
% -spec xa_air_ra_lx_recoal_loop(any(), any(), any(), any(), integer()) -> any().
xa_air_ra_lx_recoal_loop(Ivs, Cx, LocMap, Occ, Used) ->
    case (Ivs =:= nil orelse Ivs =:= []) of
        true -> LocMap;
        false ->
            Iv = al_car(Ivs),
            Vid = al_at(Iv, 0),
            Ein = xa_air_ra_iv_ein(Iv),
            Eout = xa_air_ra_iv_eout(Iv),
            Ecw = case (al_len(Cx) > 14) of
                true -> al_at(Cx, 14);
                false -> nil
            end,
            CurS = case ((not (Ecw =:= nil orelse Ecw =:= [])) andalso
                ((not (Ein =:= nil orelse Ein =:= [])) orelse (not (Eout =:= nil orelse Eout =:= []))) andalso
                (al_at(Iv, 2) >= 0) andalso
                al_null(al_at(Iv, 6)) andalso
                al_null(xa_air_ra_iv_croot(Iv))) of
                true -> maps:get(Vid, LocMap, nil);
                false -> nil
            end,
            T0 = al_at(Iv, 7),
            T2 = xa_air_ra_iv_tied2(Iv),
            case ((not is_list(CurS)) orelse
                ((not (T0 =:= nil orelse T0 =:= [])) andalso (maps:get(T0, LocMap, nil) =:= CurS)) orelse
                ((not (T2 =:= nil orelse T2 =:= [])) andalso (maps:get(T2, LocMap, nil) =:= CurS)) orelse
                ((al_len(Cx) > 16) andalso
                    al_truthy(xa_air_ra_recoal_has_reg_p(maps:get(Vid, al_at(Cx, 16), nil), CurS, LocMap)))) of
                true -> xa_air_ra_lx_recoal_loop(al_cdr(Ivs), Cx, LocMap, Occ, Used);
                false ->
                    Code = xa_air_ra_lx_cand_code(Iv, al_at(Cx, 3)),
                    Cur = maps:get(CurS, al_at(Cx, 5), nil),
                    Pmask = al_at(Cx, 7),
                    Cmask = case (Code =:= nil orelse Code =:= []) of
                        true -> 0;
                        false -> case ((Code =:= 1) andalso maps:is_key(xa_air_ra_iv_class(Iv), al_at(Cx, 13))) of
                            true -> xa_air_ra_bm_andnot(al_at(Pmask, 1), al_at(Pmask, 0));
                            false -> al_at(Pmask, Code)
                        end
                    end,
                    Elig = case ((Code =:= nil orelse Code =:= []) orelse (Cur =:= nil orelse Cur =:= [])) of
                        true -> 0;
                        false -> (xa_air_ra_bm_andnot(Cmask, xa_air_ra_lx_clob_mask(Iv, Cx)) band Used)
                    end,
                    Rs = xa_air_ra_iv_ranges(Iv),
                    Wmask = case (Elig =:= 0) of
                        true -> 0;
                        false -> (Elig bor al_wrap((1 bsl (Cur band 63))))
                    end,
                    Ws = case (Elig =:= 0) of
                        true -> nil;
                        false ->
                            xa_air_ra_pw_add(
                                Eout,
                                Vid,
                                nil,
                                LocMap,
                                al_at(Cx, 5),
                                Ecw,
                                Wmask,
                                xa_air_ra_pw_add(Ein, Vid, true, LocMap, al_at(Cx, 5), Ecw, Wmask, nil)
                            )
                    end,
                    Cw = case (Ws =:= nil orelse Ws =:= []) of
                        true -> 0;
                        false -> xa_air_ra_recoal_reg_w(Ws, Cur)
                    end,
                    R = case (Ws =:= nil orelse Ws =:= []) of
                        true -> -1;
                        false -> xa_air_ra_recoal_best(Ws, Cur, Occ, Rs, al_at(Cx, 11), Vid, -1, Cw)
                    end,
                    case (R < 0) of
                        true -> xa_air_ra_lx_recoal_loop(al_cdr(Ivs), Cx, LocMap, Occ, Used);
                        false ->
                            Occ1 = vec_set(Occ, Cur, xa_air_ra_occ_drop_vid(al_at(Occ, Cur), Vid, nil)),
                            Occ2 = vec_set(Occ1, R, al_cons([al_at(Iv, 3) | al_cons(Rs, Iv)], al_at(Occ1, R))),
                            xa_air_ra_lx_recoal_loop(al_cdr(Ivs), Cx, al_put(LocMap, Vid, al_at(al_at(Cx, 4), R)), Occ2, Used)
                    end
            end
    end.

%% True when MIR instruction `mi` defines `cv` as a branch-fusible compare, fcmp, or overflow/carry flag.
% local
% -spec xa_air_ra_fused_cmp_def_p(any(), integer()) -> boolean().
xa_air_ra_fused_cmp_def_p(Mi, Cv) ->
    Op = al_at(Mi, 0),
    Ds = al_at(Mi, 2),
    case ((is_list(Ds) andalso Ds =/= []) andalso
        al_null(al_cdr(Ds)) andalso
        (al_at(al_car(Ds), 1) =:= Cv)) of
        true -> ((Op =:= "l.ult") orelse
            (Op =:= "l.lt") orelse
            (Op =:= "l.eq") orelse
            (Op =:= "l.ne") orelse
            (Op =:= "l.gt") orelse
            (Op =:= "l.ge") orelse
            (Op =:= "l.le") orelse
            (Op =:= "l.ule") orelse
            (Op =:= "l.ugt") orelse
            (Op =:= "l.uge") orelse
            (Op =:= "l.fcmp"));
        false -> case ((is_list(Ds) andalso Ds =/= []) andalso
            al_pairp(al_cdr(Ds)) andalso
            (al_at(al_car(al_cdr(Ds)), 1) =:= Cv)) of
            true -> ((Op =:= "l.add.ovf") orelse
                (Op =:= "l.sub.ovf") orelse
                (Op =:= "l.mul.ovf") orelse
                (Op =:= "l.add.c") orelse
                (Op =:= "l.sub.c"));
            false -> nil
        end
    end.

%% Discounts pure-immediate x86-64 `l.add` constants (`uses == nil`, weight <= 450) so live loop values beat remat constants.
% local
% !unique: Wm: !i64-vec, -> !i64-vec
% -spec xa_air_ra_wv_const_insts(any(), integer(), integer(), list(integer())) -> list(integer()).
xa_air_ra_wv_const_insts(Minsts, I, N, Wm) ->
    case (I >= N) of
        true -> Wm;
        false ->
            Mi = al_at(Minsts, I),
            Ds = al_at(Mi, 2),
            V = case (al_null(al_at(Mi, 1)) andalso
                (is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                (al_at(Mi, 0) =:= "l.add")) of
                true -> al_at(al_car(Ds), 1);
                false -> -1
            end,
            C = case (is_number(V) andalso (V >= 0) andalso (V < al_len(Wm))) of
                true -> al_at(Wm, V);
                false -> 0
            end,
            xa_air_ra_wv_const_insts(
                Minsts,
                al_wrap((I + 1)),
                N,
                case ((C > 0) andalso (C =< 450)) of
                    true -> i64_vec_set(Wm, V, xa_air_ra_max2(1, (C bsr 4)));
                    false -> Wm
                end
            )
    end.

%% Zeros spill weight for single-use branch-fused `b1` flags (`cmp/fcmp/ovf + br`) and discounts x86-64 `l.add` constants.
% local
% !unique: Wm: !i64-vec, -> !i64-vec
% -spec xa_air_ra_wv_post_blks(any(), any(), any(), any(), list(integer())) -> list(integer()).
xa_air_ra_wv_post_blks(Ord, Blks, Dv, X64P, Wm) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> Wm;
        false ->
            Bid = al_car(Ord),
            Blk = al_at(Blks, Bid),
            Ms = al_at(Blk, 4),
            Nm = al_len(Ms),
            Bw = xa_air_ra_w_blk_bw(Blk, Bid, Dv),
            W1 = case al_truthy(X64P) of
                true -> xa_air_ra_wv_const_insts(Ms, 0, Nm, Wm);
                false -> Wm
            end,
            Tm = case (Nm >= 2) of
                true -> al_at(Ms, al_wrap((Nm - 1)));
                false -> nil
            end,
            Tus = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_at(Tm, 0) =:= "br")) of
                true -> al_at(Tm, 1);
                false -> nil
            end,
            Cv = case ((is_list(Tus) andalso Tus =/= []) andalso al_null(al_cdr(Tus))) of
                true -> al_at(al_car(Tus), 1);
                false -> -1
            end,
            ZeroP = case is_number(Cv) of
                true ->
                    case (Cv >= 0) of
                        true ->
                            case (Cv < al_len(W1)) of
                                true ->
                                    case (al_at(W1, Cv) =:= al_wrap((Bw * 2))) of
                                        true ->
                                            xa_air_ra_fused_cmp_def_p(al_at(Ms, al_wrap((Nm - 2))), Cv);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xa_air_ra_wv_post_blks(
                al_cdr(Ord),
                Blks,
                Dv,
                X64P,
                case al_truthy(ZeroP) of
                    true -> i64_vec_set(W1, Cv, 0);
                    false -> W1
                end
            )
    end.

%% Computes target-aware loop-depth spill weights (fused-`b1` zeroing and x86-64 const decay before `pwf_` downweight).
xa_air_ra_compute_weights_impl(Order, Blks, Vregs, Target) ->
    Dv = xa_air_ra_loop_depths(Order, Blks),
    N = case (is_tuple(Vregs) andalso element(1, Vregs) =:= al_vec) of
        true -> xa_air_ra_w_dense_len(Vregs, 0, al_len(Vregs), 0);
        false -> -1
    end,
    case (N < 0) of
        true -> xa_air_ra_w_blks(Order, Blks, Dv, #{});
        false ->
            xa_air_ra_wv_depri_pwf(
                Vregs,
                0,
                al_len(Vregs),
                xa_air_ra_wv_post_blks(
                    Order,
                    Blks,
                    Dv,
                    ((not (Target =:= nil orelse Target =:= [])) andalso (xa_air_ra_tgt_name(Target) =:= "x86-64")),
                    xa_air_ra_wv_blks(Order, Blks, Dv, al_vec(lists:duplicate(N, 0)))
                )
            )
    end.

%% Signed bit-width `w` (`1..64`) of fixnum `n` (`-2^(w-1) <= n <= 2^(w-1)-1`), or 64 if non-fixnum.
% local
xa_air_u8t_sw(N) ->
    case (not al_truthy(xa_air_s3_fixnum_p(N))) of
        true -> 64;
        false ->
            xa_air_u8t_sw_l(
                case (N < 0) of
                    true -> al_wrap((-1 - N));
                    false -> N
                end,
                1
            )
    end.

%% Bit-counting loop for `xa-air-u8t-sw`.
% local
xa_air_u8t_sw_l(M, W) ->
    case ((M =< 0) orelse (W >= 64)) of
        true -> W;
        false -> xa_air_u8t_sw_l((M bsr 1), al_wrap((W + 1)))
    end.

%% Fast O(N) pre-check: bit0=has `(l.zext i64 i8)`, bit1=has `l.shl`, bit2=some block has `>= 6` `(l.loadx (type i8))`.
% local
xa_air_u8t_cand(Blks, B, Nb, Vt, Fl) ->
    case ((B >= Nb) orelse (Fl =:= 7)) of
        true -> Fl;
        false ->
            Iv = xa_air_blk_insts(al_at(Blks, B)),
            R = xa_air_u8t_cand_iv(Iv, 0, al_len(Iv), Vt, Fl, 0),
            xa_air_u8t_cand(
                Blks,
                al_wrap((B + 1)),
                Nb,
                Vt,
                case (al_cdr(R) >= 6) of
                    true -> (al_car(R) bor 4);
                    false -> al_car(R)
                end
            )
    end.

%% Per-block scan for `xa-air-u8t-cand`.
% local
xa_air_u8t_cand_iv(Iv, I, N, Vt, Fl, Lc) ->
    case (I >= N) of
        true -> al_cons(Fl, Lc);
        false ->
            Ins = al_at(Iv, I),
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            F1 = case ((Op =:= "l.zext") andalso
                (is_list(As) andalso As =/= []) andalso
                al_pairp(al_cdr(As)) andalso
                (al_str(xa_air_v_op_type(al_nth(1, As), Vt)) =:= "i8")) of
                true -> (Fl bor 1);
                false -> case (Op =:= "l.shl") of
                    true -> (Fl bor 2);
                    false -> Fl
                end
            end,
            Lc1 = case ((Op =:= "l.loadx") andalso
                (is_list(As) andalso As =/= []) andalso
                (al_str(xa_air_v_op_arg1(al_car(As))) =:= "i8")) of
                true -> al_wrap((Lc + 1));
                false -> Lc
            end,
            xa_air_u8t_cand_iv(Iv, al_wrap((I + 1)), N, Vt, F1, Lc1)
    end.

%% Raw signed bit-width of operand `o` from `sw-m` or immediate, defaulting to 64.
% local
xa_air_u8t_rsw(O, SwM) ->
    case (xa_air_v_op_tag(O) =:= 'imm-i') of
        true -> xa_air_u8t_sw(xa_air_v_op_arg1(O));
        false -> case (xa_air_v_op_tag(O) =:= var) of
            true -> W = maps:get(xa_air_v_op_arg1(O), SwM, nil),
            case (W =:= nil orelse W =:= []) of
                true -> 64;
                false -> W
            end;
            false -> 64
        end
    end.

%% Resolve operand `o` as untagged `(uvar v)` or `(imm-i (c>>3))` when proven `sw <= 58`, else nil.
% local
xa_air_u8t_uop(O, UswM) ->
    case (xa_air_v_op_tag(O) =:= var) of
        true -> W = maps:get(xa_air_v_op_arg1(O), UswM, nil),
        case ((not (W =:= nil orelse W =:= [])) andalso (W =< 58)) of
            true -> al_cons([uvar, xa_air_v_op_arg1(O)], W);
            false -> nil
        end;
        false -> case (xa_air_v_op_tag(O) =:= 'imm-i') of
            true -> C = xa_air_v_op_arg1(O),
            case (al_truthy(xa_air_s3_fixnum_p(C)) andalso ((C band 7) =:= 0)) of
                true ->
                    W_1 = xa_air_u8t_sw((C bsr 3)),
                    case (W_1 =< 58) of
                        true -> al_cons(['imm-i', (C bsr 3)], W_1);
                        false -> nil
                    end;
                false -> nil
            end;
            false -> nil
        end
    end.

%% True when `attrs` contains only `k0`/`k1` `"fix"` metadata (safe to strip when untagging `l.cmp`).
% local
xa_air_u8t_cmp_attrs_ok_p(Attrs) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> true;
        false -> case (al_pairp(al_car(Attrs)) andalso
            ((al_str(al_car(al_car(Attrs))) =:= "k0") orelse (al_str(al_car(al_car(Attrs))) =:= "k1")) andalso
            (al_cdr(al_car(Attrs)) =:= "fix")) of
            true -> xa_air_u8t_cmp_attrs_ok_p(al_cdr(Attrs));
            false -> nil
        end
    end.

%% Match one single-result `i64` instruction as a tagged `u8-vec-ref` fixnum tree (`usw <= 58`): returns `(ut . usw)` or nil.
% local
xa_air_u8t_match(Op, As, SwM, UswM, SarM) ->
    N = xa_list_len(As),
    case ((Op =:= "l.shl") andalso
        (N =:= 2) andalso
        (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
        (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') andalso
        al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, As))))) of
        true -> X = xa_air_v_op_arg1(al_nth(0, As)),
        K = xa_air_v_op_arg1(al_nth(1, As)),
        Ux = maps:get(X, UswM, nil),
        Sx = maps:get(X, SarM, nil),
        Wx = xa_air_u8t_rsw(al_nth(0, As), SwM),
        case ((Ux =:= nil orelse Ux =:= []) andalso (K =:= 3) andalso (Wx =< 58)) of
            true -> al_cons([leaf, X], Wx);
            false -> case ((not (Ux =:= nil orelse Ux =:= [])) andalso
                (K >= 1) andalso
                (K =< 24) andalso
                (al_wrap((Ux + K)) =< 58)) of
                true -> al_cons(['shl-u', X, K], al_wrap((Ux + K)));
                false -> case ((is_list(Sx) andalso Sx =/= []) andalso
                    (al_cdr(Sx) =:= 3) andalso
                    (K >= 4) andalso
                    (K =< 24) andalso
                    maps:is_key(al_car(Sx), UswM) andalso
                    (al_wrap((maps:get(al_car(Sx), UswM, nil) + al_wrap((K - 3)))) =< 58)) of
                    true -> al_cons(['shl-u', al_car(Sx), al_wrap((K - 3))], al_wrap((maps:get(al_car(Sx), UswM, nil) + al_wrap((K - 3)))));
                    false -> case ((Ux =:= nil orelse Ux =:= []) andalso
                        (K >= 4) andalso
                        (K =< 24) andalso
                        (al_wrap((Wx + al_wrap((K - 3)))) =< 58)) of
                        true -> al_cons(['shl-r', X, al_wrap((K - 3))], al_wrap((Wx + al_wrap((K - 3)))));
                        false -> nil
                    end
                end
            end
        end;
        false -> case ((Op =:= "l.mul") andalso (N =:= 2)) of
            true -> A0 = al_nth(0, As),
            A1 = al_nth(1, As),
            T0 = xa_air_v_op_tag(A0),
            T1 = xa_air_v_op_tag(A1),
            Vo = case ((T0 =:= var) andalso (T1 =:= 'imm-i')) of
                true -> A0;
                false -> case ((T1 =:= var) andalso (T0 =:= 'imm-i')) of
                    true -> A1;
                    false -> nil
                end
            end,
            Co = case ((T0 =:= var) andalso (T1 =:= 'imm-i')) of
                true -> A1;
                false -> case ((T1 =:= var) andalso (T0 =:= 'imm-i')) of
                    true -> A0;
                    false -> nil
                end
            end,
            case ((not (Vo =:= nil orelse Vo =:= [])) andalso
                al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(Co)))) of
                true -> V = xa_air_v_op_arg1(Vo),
                C = xa_air_v_op_arg1(Co),
                Uv = maps:get(V, UswM, nil),
                Wv = xa_air_u8t_rsw(Vo, SwM),
                case ((not (Uv =:= nil orelse Uv =:= [])) andalso (al_wrap((Uv + xa_air_u8t_sw(C))) =< 58)) of
                    true -> al_cons(['mul-u', V, C], al_wrap((Uv + xa_air_u8t_sw(C))));
                    false -> case ((Uv =:= nil orelse Uv =:= []) andalso
                        ((C band 7) =:= 0) andalso
                        (al_wrap((Wv + xa_air_u8t_sw((C bsr 3)))) =< 58)) of
                        true -> al_cons(['mul-r', V, (C bsr 3)], al_wrap((Wv + xa_air_u8t_sw((C bsr 3)))));
                        false -> nil
                    end
                end;
                false -> case ((T0 =:= var) andalso (T1 =:= var)) of
                    true -> V0 = xa_air_v_op_arg1(A0),
                    V1 = xa_air_v_op_arg1(A1),
                    U0 = maps:get(V0, UswM, nil),
                    U1 = maps:get(V1, UswM, nil),
                    W0 = xa_air_u8t_rsw(A0, SwM),
                    W1 = xa_air_u8t_rsw(A1, SwM),
                    case ((not (U0 =:= nil orelse U0 =:= [])) andalso
                        (U1 =:= nil orelse U1 =:= []) andalso
                        (al_wrap((U0 + W1)) =< 58)) of
                        true -> al_cons(['mul-ur', V0, V1], al_wrap((U0 + W1)));
                        false -> case ((not (U1 =:= nil orelse U1 =:= [])) andalso
                            (U0 =:= nil orelse U0 =:= []) andalso
                            (al_wrap((U1 + W0)) =< 58)) of
                            true -> al_cons(['mul-ur', V1, V0], al_wrap((U1 + W0)));
                            false -> nil
                        end
                    end;
                    false -> nil
                end
            end;
            false -> case ((Op =:= "l.and") andalso
                (N =:= 2) andalso
                al_truthy(begin
                    Sv = case ((xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso (al_nth(1, As) =:= ['imm-i', -8])) of
                        true -> xa_air_v_op_arg1(al_nth(0, As));
                        false -> case ((xa_air_v_op_tag(al_nth(1, As)) =:= var) andalso (al_nth(0, As) =:= ['imm-i', -8])) of
                            true -> xa_air_v_op_arg1(al_nth(1, As));
                            false -> nil
                        end
                    end,
                    ((not (Sv =:= nil orelse Sv =:= [])) andalso
                        al_pairp(maps:get(Sv, SarM, nil)) andalso
                        maps:is_key(al_car(maps:get(Sv, SarM, nil)), UswM))
                end)) of
                true -> Se = maps:get(case (xa_air_v_op_tag(al_nth(0, As)) =:= var) of
    true -> xa_air_v_op_arg1(al_nth(0, As));
    false -> xa_air_v_op_arg1(al_nth(1, As))
end, SarM, nil),
                al_cons(['sar-u', al_car(Se), al_cdr(Se)], xa_air_ra_max2(1, al_wrap((maps:get(al_car(Se), UswM, nil) - al_cdr(Se)))));
                false -> case (((Op =:= "l.add") orelse
                        (Op =:= "l.sub") orelse
                        (Op =:= "l.and") orelse
                        (Op =:= "l.or") orelse
                        (Op =:= "l.xor")) andalso
                    (N =:= 2)) of
                    true -> U0_1 = xa_air_u8t_uop(al_nth(0, As), UswM),
                    U1_1 = xa_air_u8t_uop(al_nth(1, As), UswM),
                    case ((not (U0_1 =:= nil orelse U0_1 =:= [])) andalso (not (U1_1 =:= nil orelse U1_1 =:= []))) of
                        true ->
                            Nw = al_wrap((xa_air_ra_max2(al_cdr(U0_1), al_cdr(U1_1)) + case ((Op =:= "l.add") orelse (Op =:= "l.sub")) of
    true -> 1;
    false -> 0
end)),
                            case (Nw =< 58) of
                                true -> al_cons([bin, Op, al_car(U0_1), al_car(U1_1)], Nw);
                                false -> nil
                            end;
                        false -> nil
                    end;
                    false -> case ((Op =:= "l.select") andalso (N =:= 3)) of
                        true -> U1_2 = xa_air_u8t_uop(al_nth(1, As), UswM),
                        U2 = xa_air_u8t_uop(al_nth(2, As), UswM),
                        case ((not (U1_2 =:= nil orelse U1_2 =:= [])) andalso (not (U2 =:= nil orelse U2 =:= []))) of
                            true -> al_cons([sel, al_nth(0, As), al_car(U1_2), al_car(U2)], xa_air_ra_max2(al_cdr(U1_2), al_cdr(U2)));
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Forward RPO scan of `i8` narrow-load bit-widths (`sw-m`) and pure untaggable fixnum trees (`ut-m`/`usw-m`), tracking key lists in scan order.
% local
xa_air_u8t_scan_iv(Iv, I, N, Vt, SwM, UtM, UswM, SarM, Uks, Sks) ->
    case (I >= N) of
        true -> [SwM, UtM, UswM, SarM, Uks, Sks];
        false ->
            Ins = al_at(Iv, I),
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            Ds = xa_air_inst_dsts(Ins),
            case (not ((is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                (al_str(xa_air_v_param_type(al_car(Ds))) =:= "i64"))) of
                true -> xa_air_u8t_scan_iv(Iv, al_wrap((I + 1)), N, Vt, SwM, UtM, UswM, SarM, Uks, Sks);
                false ->
                    D = xa_air_v_dst_name(al_car(Ds)),
                    W = case ((Op =:= "l.zext") andalso
                        al_pairp(al_cdr(As)) andalso
                        (al_str(xa_air_v_op_type(al_nth(1, As), Vt)) =:= "i8")) of
                        true -> 9;
                        false -> case ((Op =:= "l.sext") andalso
                            al_pairp(al_cdr(As)) andalso
                            (al_str(xa_air_v_op_type(al_nth(1, As), Vt)) =:= "i8")) of
                            true -> 8;
                            false -> case (((Op =:= "l.add") orelse (Op =:= "l.sub")) andalso (xa_list_len(As) =:= 2)) of
                                true -> xa_air_ra_min2(
                                    64,
                                    al_wrap((xa_air_ra_max2(xa_air_u8t_rsw(al_nth(0, As), SwM), xa_air_u8t_rsw(al_nth(1, As), SwM)) + 1))
                                );
                                false -> case ((Op =:= "l.mul") andalso (xa_list_len(As) =:= 2)) of
                                    true -> xa_air_ra_min2(
                                        64,
                                        al_wrap((xa_air_u8t_rsw(al_nth(0, As), SwM) + xa_air_u8t_rsw(al_nth(1, As), SwM)))
                                    );
                                    false -> case ((Op =:= "l.sar") andalso
                                        (xa_list_len(As) =:= 2) andalso
                                        (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') andalso
                                        al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, As)))) andalso
                                        (xa_air_v_op_arg1(al_nth(1, As)) >= 1) andalso
                                        (xa_air_v_op_arg1(al_nth(1, As)) =< 63)) of
                                        true -> xa_air_ra_max2(1, al_wrap((xa_air_u8t_rsw(al_nth(0, As), SwM) - xa_air_v_op_arg1(al_nth(1, As)))));
                                        false -> 64
                                    end
                                end
                            end
                        end
                    end,
                    Sw1 = case (W < 64) of
                        true -> al_put(SwM, D, W);
                        false -> SwM
                    end,
                    PlainP = (al_null(xa_air_inst_facts(Ins)) andalso al_null(xa_air_inst_attrs(Ins))),
                    SarHit = case al_truthy(PlainP) of
                        true ->
                            case (Op =:= "l.sar") of
                                true ->
                                    case (xa_list_len(As) =:= 2) of
                                        true ->
                                            case (xa_air_v_op_tag(al_nth(0, As)) =:= var) of
                                                true ->
                                                    case (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') of
                                                        true ->
                                                            case al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, As)))) of
                                                                true ->
                                                                    ((xa_air_v_op_arg1(al_nth(1, As)) >= 1) andalso
                                                                        (xa_air_v_op_arg1(al_nth(1, As)) =< 57) andalso
                                                                        maps:is_key(xa_air_v_op_arg1(al_nth(0, As)), UswM));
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
                    Sar1 = case al_truthy(SarHit) of
                        true -> al_put(SarM, D, al_cons(xa_air_v_op_arg1(al_nth(0, As)), xa_air_v_op_arg1(al_nth(1, As))));
                        false -> SarM
                    end,
                    Sks1 = case al_truthy(SarHit) of
                        true -> al_cons(D, Sks);
                        false -> Sks
                    end,
                    Mu = case al_truthy(PlainP) of
                        true -> xa_air_u8t_match(Op, As, Sw1, UswM, Sar1);
                        false -> nil
                    end,
                    xa_air_u8t_scan_iv(
                        Iv,
                        al_wrap((I + 1)),
                        N,
                        Vt,
                        Sw1,
                        case (Mu =:= nil orelse Mu =:= []) of
                            true -> UtM;
                            false -> al_put(UtM, D, al_car(Mu))
                        end,
                        case (Mu =:= nil orelse Mu =:= []) of
                            true -> UswM;
                            false -> al_put(UswM, D, al_cdr(Mu))
                        end,
                        Sar1,
                        case (Mu =:= nil orelse Mu =:= []) of
                            true -> Uks;
                            false -> al_cons(D, Uks)
                        end,
                        Sks1
                    )
            end
    end.

%% Run `xa-air-u8t-scan-iv` across blocks in RPO order.
% local
xa_air_u8t_scan_rpo(Rpo, Blks, Vt, St) ->
    case (Rpo =:= nil orelse Rpo =:= []) of
        true -> St;
        false ->
            Iv = xa_air_blk_insts(al_at(Blks, al_car(Rpo))),
            xa_air_u8t_scan_rpo(
                al_cdr(Rpo),
                Blks,
                Vt,
                xa_air_u8t_scan_iv(
                    Iv,
                    0,
                    al_len(Iv),
                    Vt,
                    al_nth(0, St),
                    al_nth(1, St),
                    al_nth(2, St),
                    al_nth(3, St),
                    al_nth(4, St),
                    al_nth(5, St)
                )
            )
    end.

%% Mark escaping tagged uses in `esc-m` for operand list `ops`.
% local
xa_air_u8t_esc_ops(Ops, UtM, SarM, EscM) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> EscM;
        false ->
            O = al_car(Ops),
            Tg = xa_air_v_op_tag(O),
            case (Tg =:= var) of
                true -> V = xa_air_v_op_arg1(O),
                xa_air_u8t_esc_ops(
                    al_cdr(Ops),
                    UtM,
                    SarM,
                    case (maps:is_key(V, UtM) orelse maps:is_key(V, SarM)) of
                        true -> al_put(EscM, V, true);
                        false -> EscM
                    end
                );
                false -> case (Tg =:= 'blk-ref') of
                    true -> xa_air_u8t_esc_ops(xa_append_fast(xa_air_v_op_arg2(O), al_cdr(Ops)), UtM, SarM, EscM);
                    false -> case (Tg =:= 'sw-arm') of
                        true -> xa_air_u8t_esc_ops(al_cons(xa_air_v_op_arg2(O), al_cdr(Ops)), UtM, SarM, EscM);
                        false -> xa_air_u8t_esc_ops(al_cdr(Ops), UtM, SarM, EscM)
                    end
                end
            end
    end.

%% Collect escaping tagged uses (`esc-m`), untagged-consumed keys (`uu-m`), and sink count (`sc`) across all blocks.
% local
xa_air_u8t_esc(Blks, B, Nb, UtM, UswM, SarM, EscM, UuM, Sc) ->
    case (B >= Nb) of
        true -> [EscM, UuM, Sc];
        false ->
            Blk = al_at(Blks, B),
            Iv = xa_air_blk_insts(Blk),
            Tm = xa_air_blk_term(Blk),
            R = xa_air_u8t_esc_iv(Iv, 0, al_len(Iv), UtM, UswM, SarM, EscM, UuM, Sc),
            E1 = case (Tm =:= nil orelse Tm =:= []) of
                true -> al_nth(0, R);
                false -> xa_air_u8t_esc_ops(xa_air_term_args(Tm), UtM, SarM, al_nth(0, R))
            end,
            xa_air_u8t_esc(Blks, al_wrap((B + 1)), Nb, UtM, UswM, SarM, E1, al_nth(1, R), al_nth(2, R))
    end.

%% Per-block escape/use scan for `xa-air-u8t-esc`.
% local
xa_air_u8t_esc_iv(Iv, I, N, UtM, UswM, SarM, EscM, UuM, Sc) ->
    case (I >= N) of
        true -> [EscM, UuM, Sc];
        false ->
            Ins = al_at(Iv, I),
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            Ds = xa_air_inst_dsts(Ins),
            D = case ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> nil
            end,
            case ((not (D =:= nil orelse D =:= [])) andalso maps:is_key(D, UtM)) of
                true -> U = maps:get(D, UtM, nil),
                Tg = al_car(U),
                E0 = case (Tg =:= sel) of
                    true -> xa_air_u8t_esc_ops([al_nth(1, U)], UtM, SarM, EscM);
                    false -> EscM
                end,
                Rv = case ((Tg =:= leaf) orelse (Tg =:= 'shl-r') orelse (Tg =:= 'mul-r')) of
                    true -> al_nth(1, U);
                    false -> case (Tg =:= 'mul-ur') of
                        true -> al_nth(2, U);
                        false -> nil
                    end
                end,
                E1 = case ((not (Rv =:= nil orelse Rv =:= [])) andalso
                    (maps:is_key(Rv, UtM) orelse maps:is_key(Rv, SarM))) of
                    true -> al_put(E0, Rv, true);
                    false -> E0
                end,
                U1 = case ((Tg =:= 'shl-u') orelse (Tg =:= 'mul-u') orelse (Tg =:= 'mul-ur') orelse (Tg =:= 'sar-u')) of
                    true -> al_put(UuM, al_nth(1, U), true);
                    false -> case ((Tg =:= bin) orelse (Tg =:= sel)) of
                        true -> A = al_nth(2, U),
                        B = al_nth(3, U),
                        Ua = case (al_car(A) =:= uvar) of
                            true -> al_put(UuM, al_nth(1, A), true);
                            false -> UuM
                        end,
                        case (al_car(B) =:= uvar) of
                            true -> al_put(Ua, al_nth(1, B), true);
                            false -> Ua
                        end;
                        false -> UuM
                    end
                end,
                xa_air_u8t_esc_iv(
                    Iv,
                    al_wrap((I + 1)),
                    N,
                    UtM,
                    UswM,
                    SarM,
                    E1,
                    U1,
                    case (Tg =:= 'sar-u') of
                        true -> al_wrap((Sc + 1));
                        false -> Sc
                    end
                );
                false -> case ((Op =:= "l.sar") andalso
                    (xa_list_len(As) =:= 2) andalso
                    (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
                    (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') andalso
                    al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, As)))) andalso
                    maps:is_key(xa_air_v_op_arg1(al_nth(0, As)), UswM)) of
                    true -> K = xa_air_v_op_arg1(al_nth(1, As)),
                    Vn = xa_air_v_op_arg1(al_nth(0, As)),
                    case ((K >= 3) andalso
                        (K =< 60) andalso
                        al_null(xa_air_inst_facts(Ins)) andalso
                        al_null(xa_air_inst_attrs(Ins))) of
                        true -> xa_air_u8t_esc_iv(
                            Iv,
                            al_wrap((I + 1)),
                            N,
                            UtM,
                            UswM,
                            SarM,
                            EscM,
                            al_put(UuM, Vn, true),
                            al_wrap((Sc + 1))
                        );
                        false -> case ((not (D =:= nil orelse D =:= [])) andalso maps:is_key(D, SarM) andalso (K < 3)) of
                            true -> xa_air_u8t_esc_iv(Iv, al_wrap((I + 1)), N, UtM, UswM, SarM, EscM, UuM, Sc);
                            false -> xa_air_u8t_esc_iv(
                                Iv,
                                al_wrap((I + 1)),
                                N,
                                UtM,
                                UswM,
                                SarM,
                                xa_air_u8t_esc_ops(As, UtM, SarM, EscM),
                                UuM,
                                Sc
                            )
                        end
                    end;
                    false -> case (al_truthy(xa_air_s3_cmp_op_p(Op)) andalso
                        (xa_list_len(As) =:= 2) andalso
                        (not (D =:= nil orelse D =:= [])) andalso
                        al_null(xa_air_inst_facts(Ins)) andalso
                        al_truthy(xa_air_u8t_cmp_attrs_ok_p(xa_air_inst_attrs(Ins))) andalso
                        (not al_null(xa_air_u8t_uop(al_nth(0, As), UswM))) andalso
                        (not al_null(xa_air_u8t_uop(al_nth(1, As), UswM)))) of
                        true -> U0 = al_car(xa_air_u8t_uop(al_nth(0, As), UswM)),
                        U1_1 = al_car(xa_air_u8t_uop(al_nth(1, As), UswM)),
                        Ua_1 = case (al_car(U0) =:= uvar) of
                            true -> al_put(UuM, al_nth(1, U0), true);
                            false -> UuM
                        end,
                        Ub = case (al_car(U1_1) =:= uvar) of
                            true -> al_put(Ua_1, al_nth(1, U1_1), true);
                            false -> Ua_1
                        end,
                        xa_air_u8t_esc_iv(Iv, al_wrap((I + 1)), N, UtM, UswM, SarM, EscM, Ub, al_wrap((Sc + 1)));
                        false -> xa_air_u8t_esc_iv(
                            Iv,
                            al_wrap((I + 1)),
                            N,
                            UtM,
                            UswM,
                            SarM,
                            xa_air_u8t_esc_ops(As, UtM, SarM, EscM),
                            UuM,
                            Sc
                        )
                    end
                end
            end
    end.

%% Find next free `_u8u_<k>` name starting at `k`, returning `(name . next-k)` in amortized O(1).
% local
xa_air_u8t_fresh(K, Vt, Taken) ->
    Nm = ("_u8u_" ++ al_str(K)),
    case (maps:is_key(Nm, Vt) orelse maps:is_key(Nm, Taken)) of
        true -> xa_air_u8t_fresh(al_wrap((K + 1)), Vt, Taken);
        false -> al_cons(Nm, al_wrap((K + 1)))
    end.

%% Allocate untagged SSA names (`'leaf x -> x`) while pruning escaped single-op `shl-r`/`mul-r` nodes with zero untagged uses.
% local
xa_air_u8t_prep(Ks, UtM, UswM, EscM, UuM, Vt, Taken, Unm, Dl, Nxt) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> [UtM, UswM, Unm, Dl];
        false ->
            V = al_car(Ks),
            U = maps:get(V, UtM, nil),
            Tg = al_car(U),
            case (maps:is_key(V, EscM) andalso
                (not maps:is_key(V, UuM)) andalso
                ((Tg =:= 'shl-r') orelse (Tg =:= 'mul-r'))) of
                true -> xa_air_u8t_prep(
                    al_cdr(Ks),
                    maps:remove(V, UtM),
                    maps:remove(V, UswM),
                    EscM,
                    UuM,
                    Vt,
                    Taken,
                    Unm,
                    Dl,
                    Nxt
                );
                false -> case (Tg =:= leaf) of
                    true -> xa_air_u8t_prep(
                        al_cdr(Ks),
                        UtM,
                        UswM,
                        EscM,
                        UuM,
                        Vt,
                        Taken,
                        al_put(Unm, V, al_nth(1, U)),
                        case maps:is_key(V, EscM) of
                            true -> Dl;
                            false -> al_wrap((Dl + 1))
                        end,
                        Nxt
                    );
                    false -> Fr = xa_air_u8t_fresh(Nxt, Vt, Taken),
                    xa_air_u8t_prep(
                        al_cdr(Ks),
                        UtM,
                        UswM,
                        EscM,
                        UuM,
                        Vt,
                        al_put(Taken, al_car(Fr), true),
                        al_put(Unm, V, al_car(Fr)),
                        Dl,
                        al_cdr(Fr)
                    )
                end
            end
    end.

%% Rewrite instructions of one block using untagged `unm` for `u8-vec-ref` fixnum trees.
% local
xa_air_u8t_rw_iv(Iv, I, N, UtM, UswM, EscM, Unm, SubM, Acc, Chg) ->
    case (I >= N) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Iv
                end,
                SubM,
                Chg
            ];
        false ->
            Ins = al_at(Iv, I),
            Op = al_str(xa_air_inst_op(Ins)),
            As = xa_air_inst_args(Ins),
            Ds = xa_air_inst_dsts(Ins),
            D = case ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))) of
                true -> xa_air_v_dst_name(al_car(Ds));
                false -> nil
            end,
            case ((not (D =:= nil orelse D =:= [])) andalso maps:is_key(D, UtM)) of
                true -> U = maps:get(D, UtM, nil),
                Tg = al_car(U),
                case (Tg =:= leaf) of
                    true ->
                        xa_air_u8t_rw_iv(
                            Iv,
                            al_wrap((I + 1)),
                            N,
                            UtM,
                            UswM,
                            EscM,
                            Unm,
                            SubM,
                            case maps:is_key(D, EscM) of
                                true -> al_cons(Ins, Acc);
                                false -> Acc
                            end,
                            case Chg of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    (not maps:is_key(D, EscM))
                            end
                        );
                    false ->
                        Nm = maps:get(D, Unm, nil),
                        Src = xa_air_inst_src(Ins),
                        T2 = case ((Tg =:= bin) orelse (Tg =:= sel)) of
                            true ->
                                case (al_car(al_nth(2, U)) =:= uvar) of
                                    true -> [var, maps:get(al_nth(1, al_nth(2, U)), Unm, nil)];
                                    false -> al_nth(2, U)
                                end;
                            false -> nil
                        end,
                        T3 = case ((Tg =:= bin) orelse (Tg =:= sel)) of
                            true ->
                                case (al_car(al_nth(3, U)) =:= uvar) of
                                    true -> [var, maps:get(al_nth(1, al_nth(3, U)), Unm, nil)];
                                    false -> al_nth(3, U)
                                end;
                            false -> nil
                        end,
                        Ui = case (Tg =:= 'shl-r') of
                            true -> xa_air_mk_inst(
                                [[Nm, "i64"]],
                                "l.shl",
                                [[var, al_nth(1, U)], ['imm-i', al_nth(2, U)]],
                                nil,
                                Src,
                                nil
                            );
                            false -> case (Tg =:= 'shl-u') of
                                true -> xa_air_mk_inst(
                                    [[Nm, "i64"]],
                                    "l.shl",
                                    [[var, maps:get(al_nth(1, U), Unm, nil)], ['imm-i', al_nth(2, U)]],
                                    nil,
                                    Src,
                                    nil
                                );
                                false -> case (Tg =:= 'mul-r') of
                                    true -> xa_air_mk_inst(
                                        [[Nm, "i64"]],
                                        "l.mul",
                                        [[var, al_nth(1, U)], ['imm-i', al_nth(2, U)]],
                                        nil,
                                        Src,
                                        nil
                                    );
                                    false -> case (Tg =:= 'mul-u') of
                                        true -> xa_air_mk_inst(
                                            [[Nm, "i64"]],
                                            "l.mul",
                                            [[var, maps:get(al_nth(1, U), Unm, nil)], ['imm-i', al_nth(2, U)]],
                                            nil,
                                            Src,
                                            nil
                                        );
                                        false -> case (Tg =:= 'mul-ur') of
                                            true -> xa_air_mk_inst(
                                                [[Nm, "i64"]],
                                                "l.mul",
                                                [[var, maps:get(al_nth(1, U), Unm, nil)], [var, al_nth(2, U)]],
                                                nil,
                                                Src,
                                                nil
                                            );
                                            false -> case (Tg =:= 'sar-u') of
                                                true -> xa_air_mk_inst(
                                                    [[Nm, "i64"]],
                                                    "l.sar",
                                                    [[var, maps:get(al_nth(1, U), Unm, nil)], ['imm-i', al_nth(2, U)]],
                                                    nil,
                                                    Src,
                                                    nil
                                                );
                                                false -> case (Tg =:= bin) of
                                                    true -> xa_air_mk_inst([[Nm, "i64"]], al_nth(1, U), [T2, T3], nil, Src, nil);
                                                    false -> xa_air_mk_inst([[Nm, "i64"]], "l.select", [al_nth(1, U), T2, T3], nil, Src, nil)
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end,
                        A1 = case maps:is_key(D, EscM) of
                            true -> [xa_air_mk_inst(Ds, "l.shl", [[var, Nm], ['imm-i', 3]], nil, Src, nil) | al_cons(Ui, Acc)];
                            false -> al_cons(Ui, Acc)
                        end,
                        xa_air_u8t_rw_iv(Iv, al_wrap((I + 1)), N, UtM, UswM, EscM, Unm, SubM, A1, true)
                end;
                false -> case ((Op =:= "l.sar") andalso
                    (not (D =:= nil orelse D =:= [])) andalso
                    al_null(xa_air_inst_facts(Ins)) andalso
                    al_null(xa_air_inst_attrs(Ins)) andalso
                    (xa_list_len(As) =:= 2) andalso
                    (xa_air_v_op_tag(al_nth(0, As)) =:= var) andalso
                    (xa_air_v_op_tag(al_nth(1, As)) =:= 'imm-i') andalso
                    al_truthy(xa_air_s3_fixnum_p(xa_air_v_op_arg1(al_nth(1, As)))) andalso
                    maps:is_key(xa_air_v_op_arg1(al_nth(0, As)), UtM) andalso
                    (xa_air_v_op_arg1(al_nth(1, As)) >= 3) andalso
                    (xa_air_v_op_arg1(al_nth(1, As)) =< 60)) of
                    true -> Uv = maps:get(xa_air_v_op_arg1(al_nth(0, As)), Unm, nil),
                    K = xa_air_v_op_arg1(al_nth(1, As)),
                    case (K =:= 3) of
                        true ->
                            xa_air_u8t_rw_iv(
                                Iv,
                                al_wrap((I + 1)),
                                N,
                                UtM,
                                UswM,
                                EscM,
                                Unm,
                                al_put(SubM, D, [var, Uv]),
                                Acc,
                                true
                            );
                        false ->
                            xa_air_u8t_rw_iv(
                                Iv,
                                al_wrap((I + 1)),
                                N,
                                UtM,
                                UswM,
                                EscM,
                                Unm,
                                SubM,
                                al_cons(xa_air_mk_inst(
                                    Ds,
                                    "l.sar",
                                    [[var, Uv], ['imm-i', al_wrap((K - 3))]],
                                    nil,
                                    xa_air_inst_src(Ins),
                                    nil
                                ), Acc),
                                true
                            )
                    end;
                    false -> case (al_truthy(xa_air_s3_cmp_op_p(Op)) andalso
                        (not (D =:= nil orelse D =:= [])) andalso
                        al_null(xa_air_inst_facts(Ins)) andalso
                        al_truthy(xa_air_u8t_cmp_attrs_ok_p(xa_air_inst_attrs(Ins))) andalso
                        (xa_list_len(As) =:= 2)) of
                        true -> U0 = xa_air_u8t_uop(al_nth(0, As), UswM),
                        U1 = xa_air_u8t_uop(al_nth(1, As), UswM),
                        case ((not (U0 =:= nil orelse U0 =:= [])) andalso
                            (not (U1 =:= nil orelse U1 =:= [])) andalso
                            ((al_car(al_car(U0)) =:= uvar) orelse (al_car(al_car(U1)) =:= uvar))) of
                            true ->
                                R0 = case (al_car(al_car(U0)) =:= uvar) of
                                    true -> [var, maps:get(al_nth(1, al_car(U0)), Unm, nil)];
                                    false -> al_car(U0)
                                end,
                                R1 = case (al_car(al_car(U1)) =:= uvar) of
                                    true -> [var, maps:get(al_nth(1, al_car(U1)), Unm, nil)];
                                    false -> al_car(U1)
                                end,
                                xa_air_u8t_rw_iv(
                                    Iv,
                                    al_wrap((I + 1)),
                                    N,
                                    UtM,
                                    UswM,
                                    EscM,
                                    Unm,
                                    SubM,
                                    al_cons(xa_air_mk_inst(Ds, Op, [R0, R1], nil, xa_air_inst_src(Ins), nil), Acc),
                                    true
                                );
                            false -> xa_air_u8t_rw_iv(Iv, al_wrap((I + 1)), N, UtM, UswM, EscM, Unm, SubM, al_cons(Ins, Acc), Chg)
                        end;
                        false -> xa_air_u8t_rw_iv(Iv, al_wrap((I + 1)), N, UtM, UswM, EscM, Unm, SubM, al_cons(Ins, Acc), Chg)
                    end
                end
            end
    end.

%% Rewrite all blocks for `xa-air-opt-u8-tree-unbox-fn`.
% local
xa_air_u8t_rw_blks(Blks, B, Nb, UtM, UswM, EscM, Unm, SubM, Acc, Chg) ->
    case (B >= Nb) of
        true -> [xa_air_list_to_vec(lists:reverse(Acc)), SubM, Chg];
        false ->
            Blk = al_at(Blks, B),
            Iv = xa_air_blk_insts(Blk),
            R = xa_air_u8t_rw_iv(Iv, 0, al_len(Iv), UtM, UswM, EscM, Unm, SubM, nil, nil),
            Nbk = case al_truthy(al_nth(2, R)) of
                true ->
                    xa_air_mk_blk(
                        B,
                        xa_air_blk_name(Blk),
                        xa_air_blk_params(Blk),
                        al_nth(0, R),
                        xa_air_blk_term(Blk),
                        xa_air_blk_attrs(Blk)
                    );
                false -> Blk
            end,
            xa_air_u8t_rw_blks(
                Blks,
                al_wrap((B + 1)),
                Nb,
                UtM,
                UswM,
                EscM,
                Unm,
                al_nth(1, R),
                al_cons(Nbk, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(2, R) end
            )
    end.

%% Propagate escaping intermediate `sar < 3` uses back to their source in `esc-m`.
% local
xa_air_u8t_sar_esc(Ks, SarM, EscM) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> EscM;
        false ->
            Se = maps:get(al_car(Ks), SarM, nil),
            xa_air_u8t_sar_esc(
                al_cdr(Ks),
                SarM,
                case (maps:is_key(al_car(Ks), EscM) andalso (al_cdr(Se) < 3)) of
                    true -> al_put(EscM, al_car(Se), true);
                    false -> EscM
                end
            )
    end.

%% Pure-segment predicate for intra-block `i8` `l.loadx` live-range shrinking.
% local
xa_air_u8t_pure_p(Ins) ->
    case al_null(xa_air_inst_attrs(Ins)) of
        true ->
            case al_null(xa_air_inst_facts(Ins)) of
                true ->
                    xa_set_has(
                        al_str(xa_air_inst_op(Ins)),
                        " l.loadx l.zext l.sext l.trunc l.add l.sub l.mul l.and l.or l.xor l.shl l.shr l.sar l.neg l.not l.select l.eq l.ne l.lt l.le l.gt l.ge l.ult l.ule l.ugt l.uge "
                    );
                false -> nil
            end;
        false -> nil
    end.

%% Sink plain `(l.loadx (type i8) ...)` (+ single-use `(l.zext (type i64) ...)`) before first use in wide pure segments (`>= 6` `i8` loads).
% local
xa_air_u8t_sink_iv(Iv, I, N, UsesM, Acc, Chg) ->
    case (I >= N) of
        true ->
            al_cons(case al_truthy(Chg) of
    true -> xa_air_list_to_vec(lists:reverse(Acc));
    false -> Iv
end, Chg);
        false ->
            Hi = xa_air_u8t_seg_end(Iv, I, N, 0),
            case (al_car(Hi) =:= I) of
                true -> xa_air_u8t_sink_iv(Iv, al_wrap((I + 1)), N, UsesM, al_cons(al_at(Iv, I), Acc), Chg);
                false -> case (al_cdr(Hi) < 6) of
                    true -> xa_air_u8t_sink_iv(
                        Iv,
                        al_car(Hi),
                        N,
                        UsesM,
                        xa_air_u8t_emit_seg(Iv, I, al_car(Hi), #{}, #{}, Acc),
                        Chg
                    );
                    false -> Fm = xa_air_u8t_fpos(Iv, I, al_car(Hi), #{}),
                    Pl = xa_air_u8t_plan(Iv, I, al_car(Hi), Fm, UsesM, #{}, #{}, nil),
                    xa_air_u8t_sink_iv(
                        Iv,
                        al_car(Hi),
                        N,
                        UsesM,
                        xa_air_u8t_emit_seg(
                            Iv,
                            I,
                            al_car(Hi),
                            case al_truthy(al_nth(2, Pl)) of
                                true -> al_nth(0, Pl);
                                false -> #{}
                            end,
                            case al_truthy(al_nth(2, Pl)) of
                                true -> al_nth(1, Pl);
                                false -> #{}
                            end,
                            Acc
                        ),
                        case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_nth(2, Pl) end
                    )
                end
            end
    end.

%% Scan contiguous pure segment starting at `j`, returning `(end-idx . i8-loadx-count)`.
% local
xa_air_u8t_seg_end(Iv, J, N, Lc) ->
    case ((J >= N) orelse (not al_truthy(xa_air_u8t_pure_p(al_at(Iv, J))))) of
        true -> al_cons(J, Lc);
        false ->
            Ins = al_at(Iv, J),
            As = xa_air_inst_args(Ins),
            IsI8 = ((al_str(xa_air_inst_op(Ins)) =:= "l.loadx") andalso
                (is_list(As) andalso As =/= []) andalso
                (al_str(xa_air_v_op_arg1(al_car(As))) =:= "i8")),
            xa_air_u8t_seg_end(
                Iv,
                al_wrap((J + 1)),
                N,
                case al_truthy(IsI8) of
                    true -> al_wrap((Lc + 1));
                    false -> Lc
                end
            )
    end.

%% Record first-use index in `iv[i..hi)` for every variable operand.
% local
xa_air_u8t_fpos(Iv, I, Hi, Fm) ->
    case (I >= Hi) of
        true -> Fm;
        false ->
            xa_air_u8t_fpos(
                Iv,
                al_wrap((I + 1)),
                Hi,
                xa_air_u8t_fpos_ops(xa_air_inst_args(al_at(Iv, I)), I, Fm)
            )
    end.

%% Helper for `xa-air-u8t-fpos`.
% local
xa_air_u8t_fpos_ops(Ops, Pos, Fm) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Fm;
        false ->
            O = al_car(Ops),
            xa_air_u8t_fpos_ops(
                al_cdr(Ops),
                Pos,
                case ((xa_air_v_op_tag(O) =:= var) andalso (not maps:is_key(xa_air_v_op_arg1(O), Fm))) of
                    true -> al_put(Fm, xa_air_v_op_arg1(O), Pos);
                    false -> Fm
                end
            )
    end.

%% Plan forward sinking of plain `i8` `l.loadx` (+ single-use `l.zext i64`) units inside `iv[k..hi)`.
% local
xa_air_u8t_plan(Iv, K, Hi, Fm, UsesM, Dm, Im, Chg) ->
    case (K >= Hi) of
        true -> [Dm, Im, Chg];
        false ->
            Ins = al_at(Iv, K),
            As = xa_air_inst_args(Ins),
            Ds = xa_air_inst_dsts(Ins),
            Ok = ((al_str(xa_air_inst_op(Ins)) =:= "l.loadx") andalso
                (is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                (is_list(As) andalso As =/= []) andalso
                (al_str(xa_air_v_op_arg1(al_car(As))) =:= "i8")),
            case (not al_truthy(Ok)) of
                true -> xa_air_u8t_plan(Iv, al_wrap((K + 1)), Hi, Fm, UsesM, Dm, Im, Chg);
                false ->
                    B = xa_air_v_dst_name(al_car(Ds)),
                    Nx = case (al_wrap((K + 1)) < Hi) of
                        true -> al_at(Iv, al_wrap((K + 1)));
                        false -> nil
                    end,
                    Pp = ((not (Nx =:= nil orelse Nx =:= [])) andalso
                        (maps:get(B, UsesM, nil) =:= 1) andalso
                        (al_str(xa_air_inst_op(Nx)) =:= "l.zext") andalso
                        al_pairp(xa_air_inst_dsts(Nx)) andalso
                        al_null(al_cdr(xa_air_inst_dsts(Nx))) andalso
                        (al_str(xa_air_v_param_type(al_car(xa_air_inst_dsts(Nx)))) =:= "i64") andalso
                        (xa_list_len(xa_air_inst_args(Nx)) =:= 2) andalso
                        (xa_air_v_op_tag(al_nth(1, xa_air_inst_args(Nx))) =:= var) andalso
                        (xa_air_v_op_arg1(al_nth(1, xa_air_inst_args(Nx))) =:= B)),
                    V = case al_truthy(Pp) of
                        true -> xa_air_v_dst_name(al_car(xa_air_inst_dsts(Nx)));
                        false -> B
                    end,
                    Ek = case al_truthy(Pp) of
                        true -> al_wrap((K + 2));
                        false -> al_wrap((K + 1))
                    end,
                    Pos = maps:get(V, Fm, nil),
                    case ((not (Pos =:= nil orelse Pos =:= [])) andalso (Pos > Ek)) of
                        true ->
                            xa_air_u8t_plan(
                                Iv,
                                Ek,
                                Hi,
                                Fm,
                                UsesM,
                                case al_truthy(Pp) of
                                    true -> al_put(al_put(Dm, K, true), al_wrap((K + 1)), true);
                                    false -> al_put(Dm, K, true)
                                end,
                                al_put(Im, Pos, al_cons(case al_truthy(Pp) of
                                    true -> [Ins, Nx];
                                    false -> [Ins]
                                end, maps:get(Pos, Im, nil))),
                                true
                            );
                        false -> xa_air_u8t_plan(Iv, Ek, Hi, Fm, UsesM, Dm, Im, Chg)
                    end
            end
    end.

%% Materialize pure segment `iv[k..hi)` inserting sunk units before their first uses.
% local
xa_air_u8t_emit_seg(Iv, K, Hi, Dm, Im, Acc) ->
    case (K >= Hi) of
        true -> Acc;
        false ->
            A1 = case maps:is_key(K, Im) of
                true -> xa_air_u8t_push_u(lists:reverse(maps:get(K, Im, nil)), Acc);
                false -> Acc
            end,
            A2 = case maps:is_key(K, Dm) of
                true -> A1;
                false -> al_cons(al_at(Iv, K), A1)
            end,
            xa_air_u8t_emit_seg(Iv, al_wrap((K + 1)), Hi, Dm, Im, A2)
    end.

%% Push sunk load units onto reversed instruction accumulator `acc`.
% local
xa_air_u8t_push_u(Us, Acc) ->
    case (Us =:= nil orelse Us =:= []) of
        true -> Acc;
        false ->
            U = al_car(Us),
            xa_air_u8t_push_u(
                al_cdr(Us),
                case al_pairp(al_cdr(U)) of
                    true -> [al_nth(1, U) | al_cons(al_nth(0, U), Acc)];
                    false -> al_cons(al_nth(0, U), Acc)
                end
            )
    end.

%% Apply `xa-air-u8t-sink-iv` across blocks `b..nb-1`.
% local
xa_air_u8t_sink_blks(Blks, B, Nb, UsesM, Acc, Chg) ->
    case (B >= Nb) of
        true ->
            al_cons(case al_truthy(Chg) of
    true -> xa_air_list_to_vec(lists:reverse(Acc));
    false -> Blks
end, Chg);
        false ->
            Blk = al_at(Blks, B),
            Iv = xa_air_blk_insts(Blk),
            R = case (al_len(Iv) >= 8) of
                true -> xa_air_u8t_sink_iv(Iv, 0, al_len(Iv), UsesM, nil, nil);
                false -> [Iv]
            end,
            Nbk = case al_truthy(al_cdr(R)) of
                true ->
                    xa_air_mk_blk(
                        B,
                        xa_air_blk_name(Blk),
                        xa_air_blk_params(Blk),
                        al_car(R),
                        xa_air_blk_term(Blk),
                        xa_air_blk_attrs(Blk)
                    );
                false -> Blk
            end,
            xa_air_u8t_sink_blks(
                Blks,
                al_wrap((B + 1)),
                Nb,
                UsesM,
                al_cons(Nbk, Acc),
                case Chg of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_cdr(R) end
            )
    end.

%% `-O2` AIR-L pass eliminating dual untagged+tagged spills on wide `u8-vec-ref` (`i8`) pure fixnum arithmetic trees.
xa_air_opt_u8_tree_unbox_fn(Fn) ->
    case (not al_truthy(xa_air_opt_loop_enabled_p(Fn))) of
        true -> Fn;
        false ->
            Blks = xa_air_fn_blocks(Fn),
            Nb = al_len(Blks),
            Vt = xa_air_fn_valtbl(Fn),
            Fl = xa_air_u8t_cand(Blks, 0, Nb, Vt, 0),
            case (Fl =:= 0) of
                true -> Fn;
                false ->
                    F1 = case (not ((Fl band 3) =:= 3)) of
                        true -> Fn;
                        false ->
                            Pri = case (Nb =< 1) of
                                true -> [#{}, [0], al_put(#{}, 0, 0)];
                                false -> xa_air_opt_blks_pri(Blks, xa_air_fn_blkidx(Fn))
                            end,
                            Sc = xa_air_u8t_scan_rpo(al_nth(1, Pri), Blks, Vt, [#{}, #{}, #{}, #{}, nil, nil]),
                            Ut0 = al_nth(1, Sc),
                            Usw0 = al_nth(2, Sc),
                            Sarm = al_nth(3, Sc),
                            Uks = lists:reverse(al_nth(4, Sc)),
                            Sks = al_nth(5, Sc),
                            case (al_len(Ut0) < 2) of
                                true -> Fn;
                                false ->
                                    Er = xa_air_u8t_esc(Blks, 0, Nb, Ut0, Usw0, Sarm, #{}, #{}, 0),
                                    Em = xa_air_u8t_sar_esc(Sks, Sarm, al_nth(0, Er)),
                                    Pr = xa_air_u8t_prep(Uks, Ut0, Usw0, Em, al_nth(1, Er), Vt, #{}, #{}, 0, 0),
                                    case ((al_nth(3, Pr) =:= 0) andalso (al_nth(2, Er) =:= 0)) of
                                        true -> Fn;
                                        false ->
                                            Rr = xa_air_u8t_rw_blks(Blks, 0, Nb, al_nth(0, Pr), al_nth(1, Pr), Em, al_nth(2, Pr), #{}, nil, nil),
                                            case (not al_truthy(al_nth(2, Rr))) of
                                                true -> Fn;
                                                false ->
                                                    B1 = al_nth(0, Rr),
                                                    Sm = al_nth(1, Rr),
                                                    B2 = case (al_len(Sm) =:= 0) of
                                                        true -> B1;
                                                        false -> xa_air_opt_apply_subst_blks(B1, 0, Nb, Sm, nil)
                                                    end,
                                                    xa_air_opt_dce_fn(xa_air_opt_rebuild_fn(Fn, B2))
                                            end
                                    end
                            end
                    end,
                    B1_1 = xa_air_fn_blocks(F1),
                    Nb1 = al_len(B1_1),
                    case ((Fl band 4) =:= 0) of
                        true -> F1;
                        false ->
                            Sr = xa_air_u8t_sink_blks(B1_1, 0, Nb1, xa_air_opt_count_uses_blks(B1_1, 0, Nb1, #{}), nil, nil),
                            case (not al_truthy(al_cdr(Sr))) of
                                true -> F1;
                                false -> xa_air_opt_rebuild_fn(F1, al_car(Sr))
                            end
                    end
            end
    end.

%% Intern load descriptor `ld = (base . off)` into `srcs` (cap 2), returning `(idx . srcs1)` or nil.
% local
xa_air_opt_lv_u8m_src(Ld, Srcs) ->
    case ((is_list(Srcs) andalso Srcs =/= []) andalso (Ld =:= al_nth(0, Srcs))) of
        true -> al_cons(0, Srcs);
        false -> case ((is_list(Srcs) andalso Srcs =/= []) andalso
            al_pairp(al_cdr(Srcs)) andalso
            (Ld =:= al_nth(1, Srcs))) of
            true -> al_cons(1, Srcs);
            false -> case (xa_list_len(Srcs) >= 2) of
                true -> nil;
                false -> al_cons(xa_list_len(Srcs), xa_append_fast(Srcs, [Ld]))
            end
        end
    end.

%% Scan header parameters `hps` and latch arguments `las` in lockstep O(P), matching 1..5 `u8-vec` accumulators over 1..2 sources.
% local
xa_air_opt_lv_u8m_params(Hps, Las, K, Cnt, Lp, Iv, Fx, Srcs, Items) ->
    case ((Hps =:= nil orelse Hps =:= []) orelse (Las =:= nil orelse Las =:= [])) of
        true ->
            case ((Cnt > 0) andalso (is_list(Srcs) andalso Srcs =/= [])) of
                true -> [Srcs, lists:reverse(Items)];
                false -> nil
            end;
        false ->
            P = al_car(Hps),
            Pn = al_nth(0, P),
            Pty = al_nth(1, P),
            La = al_car(Las),
            case ((K =:= al_at(Iv, 0)) orelse (La =:= [var, Pn])) of
                true -> xa_air_opt_lv_u8m_params(al_cdr(Hps), al_cdr(Las), al_wrap((K + 1)), Cnt, Lp, Iv, Fx, Srcs, Items);
                false -> case (Cnt >= 5) of
                    true -> nil;
                    false -> Aval = (Pty =:= "val"),
                    W = case (al_truthy(Aval) andalso (xa_air_opt_loop_def_op(La, Fx) =:= "l.fix.word")) of
                        true -> al_car(xa_air_opt_loop_def_args(La, Fx));
                        false -> case (Pty =:= "i64") of
                            true -> La;
                            false -> nil
                        end
                    end,
                    Wa = case ((not (W =:= nil orelse W =:= [])) andalso (xa_air_opt_loop_def_op(W, Fx) =:= "l.add")) of
                        true -> xa_air_opt_loop_def_args(W, Fx);
                        false -> nil
                    end,
                    Eop = case ((not (Wa =:= nil orelse Wa =:= [])) andalso
                        (xa_list_len(Wa) =:= 2) andalso
                        ((not al_truthy(Aval)) orelse al_truthy(xa_air_opt_loop_fix_param_p(Pn, Lp, Fx)))) of
                        true ->
                            case al_truthy(xa_air_opt_loop_x_p(al_nth(0, Wa), Pn, Aval, Fx)) of
                                true -> al_nth(1, Wa);
                                false -> case al_truthy(xa_air_opt_loop_x_p(al_nth(1, Wa), Pn, Aval, Fx)) of
                                    true -> al_nth(0, Wa);
                                    false -> nil
                                end
                            end;
                        false -> nil
                    end,
                    Sl = case (Eop =:= nil orelse Eop =:= []) of
                        true -> nil;
                        false -> xa_air_opt_lv_u8_zext_off(Eop, Aval, Lp, Iv, Fx)
                    end,
                    Mp = case ((not (Eop =:= nil orelse Eop =:= [])) andalso (Sl =:= nil orelse Sl =:= [])) of
                        true ->
                            Op = xa_air_opt_loop_def_op(Eop, Fx),
                            As = xa_air_opt_loop_def_args(Eop, Fx),
                            Unw = case (al_truthy(Aval) andalso
                                (Op =:= "l.shl") andalso
                                (xa_list_len(As) =:= 2) andalso
                                (xa_air_opt_loop_imm(al_nth(1, As)) =:= 3)) of
                                true -> al_nth(0, As);
                                false -> nil
                            end,
                            Mop = case (Unw =:= nil orelse Unw =:= []) of
                                true -> Op;
                                false -> xa_air_opt_loop_def_op(Unw, Fx)
                            end,
                            Mas = case (Unw =:= nil orelse Unw =:= []) of
                                true -> As;
                                false -> xa_air_opt_loop_def_args(Unw, Fx)
                            end,
                            Tm = case al_truthy(Aval) of true -> (Unw =:= nil orelse Unw =:= []); false -> nil end,
                            case (not ((Mop =:= "l.mul") andalso (xa_list_len(Mas) =:= 2))) of
                                true -> nil;
                                false ->
                                    A0 = xa_air_opt_lv_u8_zext_off(al_nth(0, Mas), nil, Lp, Iv, Fx),
                                    B0 = case (A0 =:= nil orelse A0 =:= []) of
                                        true -> nil;
                                        false -> xa_air_opt_lv_u8_zext_off(al_nth(1, Mas), Tm, Lp, Iv, Fx)
                                    end,
                                    A1 = case (al_truthy(Tm) andalso ((A0 =:= nil orelse A0 =:= []) orelse (B0 =:= nil orelse B0 =:= []))) of
                                        true -> xa_air_opt_lv_u8_zext_off(al_nth(0, Mas), true, Lp, Iv, Fx);
                                        false -> nil
                                    end,
                                    B1 = case (A1 =:= nil orelse A1 =:= []) of
                                        true -> nil;
                                        false -> xa_air_opt_lv_u8_zext_off(al_nth(1, Mas), nil, Lp, Iv, Fx)
                                    end,
                                    case ((not (A0 =:= nil orelse A0 =:= [])) andalso (not (B0 =:= nil orelse B0 =:= []))) of
                                        true -> al_cons(A0, B0);
                                        false -> case ((not (A1 =:= nil orelse A1 =:= [])) andalso (not (B1 =:= nil orelse B1 =:= []))) of
                                            true -> al_cons(A1, B1);
                                            false -> nil
                                        end
                                    end
                            end;
                        false -> nil
                    end,
                    case (not (Sl =:= nil orelse Sl =:= [])) of
                        true -> R = xa_air_opt_lv_u8m_src(Sl, Srcs),
                        case (R =:= nil orelse R =:= []) of
                            true -> nil;
                            false ->
                                xa_air_opt_lv_u8m_params(
                                    al_cdr(Hps),
                                    al_cdr(Las),
                                    al_wrap((K + 1)),
                                    al_wrap((Cnt + 1)),
                                    Lp,
                                    Iv,
                                    Fx,
                                    al_cdr(R),
                                    al_cons([
                                        case (al_car(R) =:= 0) of
                                            true -> sum0;
                                            false -> sum1
                                        end,
                                        K,
                                        Aval
                                    ], Items)
                                )
                        end;
                        false -> case (not (Mp =:= nil orelse Mp =:= [])) of
                            true -> R0 = xa_air_opt_lv_u8m_src(al_car(Mp), Srcs),
                            R1 = case (R0 =:= nil orelse R0 =:= []) of
                                true -> nil;
                                false -> xa_air_opt_lv_u8m_src(al_cdr(Mp), al_cdr(R0))
                            end,
                            case (R1 =:= nil orelse R1 =:= []) of
                                true -> nil;
                                false ->
                                    Kd = case ((al_car(R0) =:= 0) andalso (al_car(R1) =:= 0)) of
                                        true -> p00;
                                        false -> case ((al_car(R0) =:= 1) andalso (al_car(R1) =:= 1)) of
                                            true -> p11;
                                            false -> p01
                                        end
                                    end,
                                    xa_air_opt_lv_u8m_params(
                                        al_cdr(Hps),
                                        al_cdr(Las),
                                        al_wrap((K + 1)),
                                        al_wrap((Cnt + 1)),
                                        Lp,
                                        Iv,
                                        Fx,
                                        al_cdr(R1),
                                        al_cons([Kd, K, Aval], Items)
                                    )
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Allocate `(vec i32 4)` param names for active bits `0..4` of `mask` (`bit0=s0, bit1=s1, bit2=p00, bit3=p11, bit4=p01`).
% local
xa_air_opt_lv_u8m_eps(Mask, Bit, Vty, Pfx, Fx, Taken, Sm, Eps) ->
    case (Bit >= 5) of
        true -> [Sm, lists:reverse(Eps), Taken];
        false -> case ((Mask band al_wrap((1 bsl (Bit band 63)))) =:= 0) of
            true -> xa_air_opt_lv_u8m_eps(Mask, al_wrap((Bit + 1)), Vty, Pfx, Fx, Taken, Sm, Eps);
            false -> Vn = xa_air_opt_licm_fresh((Pfx ++ al_str(Bit)), "_", 0, al_at(Fx, 2), Taken),
            xa_air_opt_lv_u8m_eps(
                Mask,
                al_wrap((Bit + 1)),
                Vty,
                Pfx,
                Fx,
                al_put(Taken, Vn, true),
                al_put(Sm, Bit, Vn),
                al_cons([Vn, Vty], Eps)
            )
        end
    end.

%% Emit active `v.sdot` updates (`bit = 0..4`) in `vbody`: returns `(new-vars . ms)`.
% local
xa_air_opt_lv_u8m_dots(Mask, Bit, Sm, Xa, Xb, V1, Vty, Ms, Fx, Acc) ->
    case (Bit >= 5) of
        true -> al_cons(lists:reverse(Acc), Ms);
        false -> case ((Mask band al_wrap((1 bsl (Bit band 63)))) =:= 0) of
            true -> xa_air_opt_lv_u8m_dots(Mask, al_wrap((Bit + 1)), Sm, Xa, Xb, V1, Vty, Ms, Fx, Acc);
            false -> A = case ((Bit =:= 0) orelse (Bit =:= 2) orelse (Bit =:= 4)) of
                true -> Xa;
                false -> Xb
            end,
            B = case ((Bit =:= 0) orelse (Bit =:= 1)) of
                true -> V1;
                false -> case (Bit =:= 2) of
                    true -> Xa;
                    false -> Xb
                end
            end,
            Nd = xa_air_opt_loop_emit(Ms, "lv_ud", Vty, "v.sdot", [[var, maps:get(Bit, Sm, nil)], A, B], Fx),
            xa_air_opt_lv_u8m_dots(
                Mask,
                al_wrap((Bit + 1)),
                Sm,
                Xa,
                Xb,
                V1,
                Vty,
                al_cdr(Nd),
                Fx,
                al_cons(al_car(Nd), Acc)
            )
        end
    end.

%% Horizontally reduce active `(vec i32 4)` exit params `0..4` into `rmap` (`bit -> i64`).
% local
xa_air_opt_lv_u8m_red(Mask, Bit, Esm, Ms, Fx, Rm) ->
    case (Bit >= 5) of
        true -> al_cons(Rm, Ms);
        false -> case ((Mask band al_wrap((1 bsl (Bit band 63)))) =:= 0) of
            true -> xa_air_opt_lv_u8m_red(Mask, al_wrap((Bit + 1)), Esm, Ms, Fx, Rm);
            false -> R = xa_air_opt_lv_red4_i32([var, maps:get(Bit, Esm, nil)], "l.add", Ms, Fx),
            xa_air_opt_lv_u8m_red(Mask, al_wrap((Bit + 1)), Esm, al_cdr(R), Fx, al_put(Rm, Bit, al_car(R)))
        end
    end.

%% Apply centered-byte (`x = x'+128`) bias correction and fold each user accumulator into `hvs`.
% local
xa_air_opt_lv_u8m_fold(Items, Rm, N128, N16k, Hvs, Ms, Fx) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> al_cons(Hvs, Ms);
        false ->
            It = al_car(Items),
            Kd = al_nth(0, It),
            Aidx = al_nth(1, It),
            Aval = al_nth(2, It),
            Dr = case ((Kd =:= sum0) orelse (Kd =:= sum1)) of
                true -> xa_air_opt_loop_emit(
                    Ms,
                    "lv_s",
                    "i64",
                    "l.add",
                    [
                        maps:get(case (Kd =:= sum0) of
                            true -> 0;
                            false -> 1
                        end, Rm, nil),
                        N128
                    ],
                    Fx
                );
                false -> case ((Kd =:= p00) orelse (Kd =:= p11)) of
                    true -> Si = case (Kd =:= p00) of
                        true -> 0;
                        false -> 1
                    end,
                    Pi = case (Kd =:= p00) of
                        true -> 2;
                        false -> 3
                    end,
                    B = xa_air_opt_loop_emit(Ms, "lv_b", "i64", "l.shl", [maps:get(Si, Rm, nil), ['imm-i', 8]], Fx),
                    T1 = xa_air_opt_loop_emit(al_cdr(B), "lv_t", "i64", "l.add", [maps:get(Pi, Rm, nil), al_car(B)], Fx),
                    xa_air_opt_loop_emit(al_cdr(T1), "lv_p", "i64", "l.add", [al_car(T1), N16k], Fx);
                    false -> Ss = xa_air_opt_loop_emit(Ms, "lv_ss", "i64", "l.add", [maps:get(0, Rm, nil), maps:get(1, Rm, nil)], Fx),
                    B_1 = xa_air_opt_loop_emit(al_cdr(Ss), "lv_b", "i64", "l.shl", [al_car(Ss), ['imm-i', 7]], Fx),
                    T1_1 = xa_air_opt_loop_emit(al_cdr(B_1), "lv_t", "i64", "l.add", [maps:get(4, Rm, nil), al_car(B_1)], Fx),
                    xa_air_opt_loop_emit(al_cdr(T1_1), "lv_p", "i64", "l.add", [al_car(T1_1), N16k], Fx)
                end
            end,
            Comb = xa_air_opt_lv_add_acc(al_car(Dr), al_nth(Aidx, Hvs), Aval, al_cdr(Dr), Fx),
            xa_air_opt_lv_u8m_fold(
                al_cdr(Items),
                Rm,
                N128,
                N16k,
                xa_air_opt_l_fmm_put(Hvs, Aidx, al_car(Comb), 0, nil),
                al_cdr(Comb),
                Fx
            )
    end.

%% Compute 5-bit vector-accumulator mask across matched reduction items.
% local
xa_air_opt_lv_u8m_mask(Items, M) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> M;
        false ->
            Kd = al_nth(0, al_car(Items)),
            xa_air_opt_lv_u8m_mask(
                al_cdr(Items),
                (M bor case (Kd =:= sum0) of
                    true -> 1;
                    false -> case (Kd =:= sum1) of
                        true -> 2;
                        false -> case (Kd =:= p00) of
                            true -> 5;
                            false -> case (Kd =:= p11) of
                                true -> 10;
                                false -> 19
                            end
                        end
                    end
                end)
            )
    end.

%% Build strip-mined chunk header, 16-wide `v.sdot` body, and chunk exit blocks for multi-acc `u8-vec` reduction.
% local
xa_air_opt_lv_u8m_blocks(Lp, Iv, Fx, Items, Mask, Ta, Tb, SameOff, Vb, V1, Vz, LimV, VchNm, VhNm, VbNm, VeNm, Tk1) ->
    Pval = al_at(Iv, 2),
    Vbty = [vec, "i8", 16],
    Vty = [vec, "i32", 4],
    Hps = xa_air_blk_params(al_at(al_at(Fx, 0), al_at(Lp, 0))),
    Ep = xa_air_opt_lv_u8m_eps(Mask, 0, Vty, "lv_va", Fx, Tk1, #{}, nil),
    Rc = xa_air_opt_loop_name_vals(Hps, Fx, #{}, al_nth(2, Ep)),
    Cps = xa_air_opt_loop_ren_params(Hps, al_car(Rc), nil),
    Cvs = xa_air_sroa_param_vars(Cps, nil),
    Msc0 = xa_air_opt_loop_ms(al_cdr(Rc)),
    Iv0 = case al_truthy(Pval) of
        true -> xa_air_opt_loop_emit(Msc0, "lv_c0", "i64", "l.val.bits", [al_nth(al_at(Iv, 0), Cvs)], Fx);
        false -> al_cons(al_nth(al_at(Iv, 0), Cvs), Msc0)
    end,
    Rem = xa_air_opt_loop_emit(al_cdr(Iv0), "lv_rm", "i64", "l.sub", [LimV, al_car(Iv0)], Fx),
    Msp = [
        'imm-i',
        case al_truthy(Pval) of
            true -> 4194048;
            false -> 524256
        end
    ],
    Cc = xa_air_opt_loop_emit(al_cdr(Rem), "lv_cp", "b1", "l.gt", [al_car(Rem), Msp], Fx),
    Sp = xa_air_opt_loop_emit(al_cdr(Cc), "lv_sp", "i64", "l.select", [al_car(Cc), Msp, al_car(Rem)], Fx),
    Cl = xa_air_opt_loop_emit(al_cdr(Sp), "lv_cl", "i64", "l.add", [al_car(Iv0), al_car(Sp)], Fx),
    ChBlk = xa_air_mk_blk(
        -1,
        VchNm,
        Cps,
        xa_air_list_to_vec(lists:reverse(al_at(al_cdr(Cl), 0))),
        xa_air_opt_loop_jump(['blk-ref', VhNm, (Cvs ++ xa_air_opt_h_mkbs(xa_list_len(al_nth(1, Ep)), Vz, nil))]),
        ["loop-header"]
    ),
    Vh = xa_air_opt_lv_mk_vhdr(Lp, Iv, Fx, al_car(Cl), al_nth(1, Ep), VbNm, VeNm, al_at(al_cdr(Cl), 1)),
    VhBlk = xa_air_mk_blk(
        -1,
        VhNm,
        xa_air_blk_params(al_nth(0, Vh)),
        xa_air_blk_insts(al_nth(0, Vh)),
        xa_air_blk_term(al_nth(0, Vh)),
        xa_air_blk_attrs(al_nth(0, Vh))
    ),
    Msb0 = xa_air_opt_loop_ms(al_nth(5, Vh)),
    Xv = al_nth(4, Vh),
    U = case al_truthy(Pval) of
        true -> xa_air_opt_loop_emit(Msb0, "lv_vu", "i64", "l.sar", [Xv, ['imm-i', 3]], Fx);
        false -> al_cons(Xv, Msb0)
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
    La = xa_air_opt_loop_emit(
        al_cdr(Oa),
        "lv_la",
        Vbty,
        "v.load",
        [['imm-type', Vbty], al_nth(0, Ta), al_car(Oa)],
        Fx
    ),
    Xa = xa_air_opt_loop_emit(al_cdr(La), "lv_xa", Vbty, "v.xor", [al_car(La), Vb], Fx),
    Xb = case (Tb =:= nil orelse Tb =:= []) of
        true -> al_cons(nil, al_cdr(Xa));
        false ->
            Ob = case al_truthy(SameOff) of
                true -> al_cons(al_car(Oa), al_cdr(Xa));
                false ->
                    xa_air_opt_loop_emit(
                        al_cdr(Xa),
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
            Lb = xa_air_opt_loop_emit(
                al_cdr(Ob),
                "lv_lb",
                Vbty,
                "v.load",
                [['imm-type', Vbty], al_nth(0, Tb), al_car(Ob)],
                Fx
            ),
            xa_air_opt_loop_emit(al_cdr(Lb), "lv_xb", Vbty, "v.xor", [al_car(Lb), Vb], Fx)
    end,
    Ds = xa_air_opt_lv_u8m_dots(Mask, 0, al_nth(0, Ep), al_car(Xa), al_car(Xb), V1, Vty, al_cdr(Xb), Fx, nil),
    In = xa_air_opt_lv_step_iv(Xv, Iv, 16, al_cdr(Ds), Fx),
    VbBlk = xa_air_mk_blk(
        -1,
        VbNm,
        nil,
        xa_air_list_to_vec(lists:reverse(al_at(al_cdr(In), 0))),
        xa_air_opt_loop_jump(
            [
                'blk-ref',
                VhNm,
                (xa_air_opt_l_fmm_put(al_nth(2, Vh), al_at(Iv, 0), al_car(In), 0, nil) ++ al_car(Ds))
            ]
        ),
        nil
    ),
    Re = xa_air_opt_loop_name_vals(Hps, Fx, #{}, al_at(al_cdr(In), 1)),
    Eps0 = xa_air_opt_loop_ren_params(Hps, al_car(Re), nil),
    Hvs = xa_air_sroa_param_vars(Eps0, nil),
    Epe = xa_air_opt_lv_u8m_eps(Mask, 0, Vty, "lv_ea", Fx, al_cdr(Re), #{}, nil),
    Mse0 = xa_air_opt_loop_ms(al_nth(2, Epe)),
    Xve = case al_truthy(Pval) of
        true -> xa_air_opt_loop_emit(Mse0, "lv_xe", "i64", "l.val.bits", [al_nth(al_at(Iv, 0), Hvs)], Fx);
        false -> al_cons(al_nth(al_at(Iv, 0), Hvs), Mse0)
    end,
    Dx = xa_air_opt_loop_emit(al_cdr(Xve), "lv_dx", "i64", "l.sub", [al_car(Xve), al_car(Iv0)], Fx),
    Nch = case al_truthy(Pval) of
        true -> xa_air_opt_loop_emit(al_cdr(Dx), "lv_nc", "i64", "l.sar", [al_car(Dx), ['imm-i', 3]], Fx);
        false -> Dx
    end,
    N128 = case (not ((Mask band 3) =:= 0)) of
        true -> xa_air_opt_loop_emit(al_cdr(Nch), "lv_n7", "i64", "l.shl", [al_car(Nch), ['imm-i', 7]], Fx);
        false -> al_cons(nil, al_cdr(Nch))
    end,
    N16k = case (not ((Mask band 28) =:= 0)) of
        true -> xa_air_opt_loop_emit(al_cdr(N128), "lv_n14", "i64", "l.shl", [al_car(Nch), ['imm-i', 14]], Fx);
        false -> al_cons(nil, al_cdr(N128))
    end,
    Rr = xa_air_opt_lv_u8m_red(Mask, 0, al_nth(0, Epe), al_cdr(N16k), Fx, #{}),
    Fr = xa_air_opt_lv_u8m_fold(Items, al_car(Rr), al_car(N128), al_car(N16k), Hvs, al_cdr(Rr), Fx),
    Mr = xa_air_opt_loop_emit(al_cdr(Fr), "lv_mr", "b1", "l.le", [al_car(Xve), LimV], Fx),
    VeBlk = xa_air_mk_blk(
        -1,
        VeNm,
        (Eps0 ++ al_nth(1, Epe)),
        xa_air_list_to_vec(lists:reverse(al_at(al_cdr(Mr), 0))),
        xa_air_mk_term(
            "br",
            [al_car(Mr), ['blk-ref', VchNm, al_car(Fr)], ['blk-ref', al_at(Lp, 5), al_car(Fr)]],
            nil,
            nil
        ),
        nil
    ),
    [ChBlk, VhBlk, VbBlk, VeBlk].

%% Try 16-wide `v.sdot` vectorization of 1..5 unsigned `u8-vec` sum/square/dot accumulators over 1..2 sources.
xa_air_opt_lv_try_u8_mred(Fn, Fx, Lp, Iv) ->
    Blocks = al_at(Fx, 0),
    Tbid = maps:get(al_nth(1, al_at(Iv, 6)), al_at(Fx, 1), nil),
    Tblk = case is_number(Tbid) of
        true -> al_at(Blocks, Tbid);
        false -> nil
    end,
    Mc = case (Tblk =:= nil orelse Tblk =:= []) of
        true -> nil;
        false -> xa_air_opt_lv_mem_counts(xa_air_blk_insts(Tblk), 0, al_len(xa_air_blk_insts(Tblk)), 0, 0)
    end,
    M = case ((xa_list_len(al_at(Lp, 2)) =:= 2) andalso
        is_number(Tbid) andalso
        (Tbid =:= al_at(Lp, 3)) andalso
        al_truthy(xa_air_opt_lv_pure_blk_p(Tblk)) andalso
        (is_list(Mc) andalso Mc =/= []) andalso
        (al_car(Mc) >= 1) andalso
        (al_car(Mc) =< 2) andalso
        (al_cdr(Mc) =:= 0)) of
        true ->
            xa_air_opt_lv_u8m_params(
                xa_air_blk_params(al_at(Blocks, al_at(Lp, 0))),
                al_at(Lp, 6),
                0,
                0,
                Lp,
                Iv,
                Fx,
                nil,
                nil
            );
        false -> nil
    end,
    case (M =:= nil orelse M =:= []) of
        true -> nil;
        false ->
            Srcs = al_nth(0, M),
            Items = al_nth(1, M),
            Mask = xa_air_opt_lv_u8m_mask(Items, 0),
            Dk = xa_air_opt_loop_disp(Lp, Fx, #{}),
            Am = al_at(Dk, 2),
            Pr = xa_air_opt_lv_pre_range(Lp, Iv, Fx, Dk, 16),
            LimC = case (Pr =:= nil orelse Pr =:= []) of
                true -> nil;
                false -> xa_air_opt_loop_imm(al_at(Pr, 2))
            end,
            LeafSkip = case is_number(LimC) of
                true ->
                    case (LimC =< case al_truthy(al_at(Iv, 2)) of
                        true -> 16384;
                        false -> 2048
                    end) of
                        true ->
                            xa_air_v_has_attr_p(xa_air_fn_attrs(Fn), "ffi-lib");
                        false -> nil
                    end;
                false -> nil
            end,
            B0 = case ((Pr =:= nil orelse Pr =:= []) orelse al_truthy(LeafSkip)) of
                true -> nil;
                false -> xa_air_opt_loop_b0(Iv, Dk, al_at(Pr, 4), Fx)
            end,
            Lm1 = case (B0 =:= nil orelse B0 =:= []) of
                true -> nil;
                false -> xa_air_opt_loop_emit(al_cdr(B0), "lv_lm", "i64", "l.sub", [al_at(Pr, 2), ['imm-i', 1]], Fx)
            end,
            CAl = case (Lm1 =:= nil orelse Lm1 =:= []) of
                true -> nil;
                false -> case al_truthy(al_at(Iv, 2)) of
                    true -> Ba = xa_air_opt_loop_emit(al_cdr(Lm1), "lv_ba", "i64", "l.and", [al_car(B0), ['imm-i', 7]], Fx),
                    xa_air_opt_loop_emit(al_cdr(Ba), "lv_bc", "b1", "l.eq", [al_car(Ba), ['imm-i', 0]], Fx);
                    false -> al_cons(nil, al_cdr(Lm1))
                end
            end,
            S0 = al_nth(0, Srcs),
            S1 = case al_pairp(al_cdr(Srcs)) of
                true -> al_nth(1, Srcs);
                false -> nil
            end,
            Ta = case (CAl =:= nil orelse CAl =:= []) of
                true -> nil;
                false ->
                    xa_air_opt_lv_u8_chk_term(
                        [u8, al_car(S0), al_cdr(S0), nil],
                        Pr,
                        al_car(B0),
                        al_car(Lm1),
                        Iv,
                        Lp,
                        Fx,
                        Am,
                        al_cdr(CAl)
                    )
            end,
            Tb = case (Ta =:= nil orelse Ta =:= []) of
                true -> nil;
                false -> case (S1 =:= nil orelse S1 =:= []) of
                    true -> [nil, nil, nil, nil, al_nth(4, Ta)];
                    false -> xa_air_opt_lv_u8_chk_term(
                        [u8, al_car(S1), al_cdr(S1), nil],
                        Pr,
                        al_car(B0),
                        al_car(Lm1),
                        Iv,
                        Lp,
                        Fx,
                        Am,
                        al_nth(4, Ta)
                    )
                end
            end,
            case (Tb =:= nil orelse Tb =:= []) of
                true -> nil;
                false ->
                    Vbty = [vec, "i8", 16],
                    Vty = [vec, "i32", 4],
                    Vb = xa_air_opt_loop_emit(
                        al_nth(4, Tb),
                        "lv_vb",
                        Vbty,
                        "v.broadcast",
                        [['imm-type', Vbty], ['imm-i', -128]],
                        Fx
                    ),
                    V1 = xa_air_opt_loop_emit(
                        al_cdr(Vb),
                        "lv_v1",
                        Vbty,
                        "v.broadcast",
                        [['imm-type', Vbty], ['imm-i', 1]],
                        Fx
                    ),
                    Vz = xa_air_opt_loop_emit(al_cdr(V1), "lv_vz", Vty, "v.broadcast", [['imm-type', Vty], ['imm-i', 0]], Fx),
                    Cs0 = (al_nth(3, Ta) ++ (al_nth(3, Tb) ++ al_at(Pr, 0))),
                    All = xa_air_opt_loop_all(
                        case al_null(al_car(CAl)) of
                            true -> Cs0;
                            false -> al_cons(al_car(CAl), Cs0)
                        end,
                        al_cdr(Vz),
                        Fx
                    ),
                    Tk0 = al_at(al_cdr(All), 1),
                    Hn = al_at(Lp, 5),
                    VchNm = xa_air_opt_loop_fresh_blk(Hn, "_vc", 0, al_at(Fx, 1), Tk0),
                    VbNm = xa_air_opt_loop_fresh_blk(Hn, "_vb", 0, al_at(Fx, 1), al_put(Tk0, VchNm, true)),
                    VeNm = xa_air_opt_loop_fresh_blk(Hn, "_ve", 0, al_at(Fx, 1), al_put(al_put(Tk0, VchNm, true), VbNm, true)),
                    Tk1 = al_put(al_put(al_put(Tk0, VchNm, true), VbNm, true), VeNm, true),
                    VhNm = xa_air_opt_loop_fresh_blk(Hn, "_vec", 0, al_at(Fx, 1), Tk1),
                    Bs = xa_air_opt_lv_u8m_blocks(
                        Lp,
                        Iv,
                        Fx,
                        Items,
                        Mask,
                        Ta,
                        case (S1 =:= nil orelse S1 =:= []) of
                            true -> nil;
                            false -> Tb
                        end,
                        ((not (S1 =:= nil orelse S1 =:= [])) andalso (al_cdr(S0) =:= al_cdr(S1))),
                        al_car(Vb),
                        al_car(V1),
                        al_car(Vz),
                        al_at(Pr, 1),
                        VchNm,
                        VhNm,
                        VbNm,
                        VeNm,
                        al_put(Tk1, VhNm, true)
                    ),
                    Dps = xa_air_sroa_param_vars(al_at(Dk, 1), nil),
                    Dterm = xa_air_mk_term("br", [al_car(All), ['blk-ref', VchNm, Dps], ['blk-ref', Hn, Dps]], nil, nil),
                    [xa_air_opt_loop_assemble(
    Fn,
    Fx,
    Lp,
    #{},
    al_cons(xa_air_opt_loop_disp_blk(Dk, al_cdr(All), Dterm), Bs),
    al_at(Dk, 0)
) | [VchNm, VhNm]]
            end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

