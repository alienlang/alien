% [Alien pure view (erlang) | 164 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_air_ra_fast_mark_ecs/2, xa_air_ra_fast_mark_ec_pairs/2, xa_air_ra_fast_scan_uses/13, xa_air_ra_fast_scan_defs/13, xa_air_ra_fast_scan_insts/25, xa_air_ra_fast_scan_params/12, xa_air_ra_fast_scan_blks/21, xa_air_ra_fast_pick_local/4, xa_air_ra_fast_assign_safe/19, xa_air_ra_allocate_fast_opts/3, xa_air_ra_allocate_fast/2, xa_air_ra_chk_loc_allowed_p/6, xa_air_ra_chk_saved_roots_set/3, xa_air_ra_chk_all_present/4, xa_air_ra_chk_loc_vec/6, xa_air_ra_chk_ivs_loop/13, xa_air_ra_chk_bucket_sorted/6, xa_air_ra_chk_adj_pairs/2, xa_air_ra_chk_adj_blks/4, xa_air_ra_chk_adj_ecs/2, xa_air_ra_chk_all_buckets/5, xa_air_ra_chk_saved_root_slots_order/3, xa_air_ra_chk_moves_flags/3, xa_air_ra_chk_flag_clobs/2, xa_air_ra_chk_index_moves/2, xa_air_ra_chk_inst_uses_con/5, xa_air_ra_chk_inst_defs_con/6, xa_air_ra_chk_constraints_insts/7, xa_air_ra_chk_constraints_blks/6, xa_air_ra_chk_ae_find/2, xa_air_ra_chk_ae_missing/4, xa_air_ra_chk_ae_live/4, xa_air_ra_chk_arena_h_edges/5, xa_air_ra_chk_arena_succ_edges/6, xa_air_ra_chk_arena_cfg_blks/7, xa_air_ra_chk_arena_exits/7, xa_air_ra_chk_parcopy_movs/2, xa_air_ra_chk_parcopies/2, xa_air_ra_chk_sum_raw_sizes/4, xa_air_ra_chk_plan_has_p/3, xa_air_ra_chk_precise_vids/13, xa_air_ra_chk_live_kill/2, xa_air_ra_chk_live_gen/2, xa_air_ra_chk_cc_count_opnds/2, xa_air_ra_chk_cc_count_vids/2, xa_air_ra_chk_cc_count_insts/4, xa_air_ra_chk_cc_count/3, xa_air_ra_chk_cc_src_insts/5, xa_air_ra_chk_cc_src/4, xa_air_ra_chk_cc_follow/4, xa_air_ra_chk_cc_roots_loop/3, xa_air_ra_chk_cc_roots/2, xa_air_ra_chk_cls/2, xa_air_ra_chk_occ_foe/6, xa_air_ra_chk_live_count/3, xa_air_ra_chk_def_interf/9, xa_air_ra_chk_early_uses/6, xa_air_ra_chk_early_interf/5, xa_air_ra_chk_list_drop/3, xa_air_ra_chk_occ_kill/3, xa_air_ra_chk_occ_gen/7, xa_air_ra_chk_opnd_vids/2, xa_air_ra_chk_param_interf/8, xa_air_ra_chk_coloc/6, xa_air_ra_chk_plan_ents/8, xa_air_ra_chk_ae_live_locs/5, xa_air_ra_chk_precise_insts/15, xa_air_ra_chk_precise_blks/14, xa_air_ra_chk_csp_insts/5, xa_air_ra_chk_csp_map/4, xa_air_ra_chk_gc_csp_p/2, xa_air_ra_chk_save_plan/8, xa_air_ra_chk_save_slots/9, xa_air_ra_chk_plan_raw_sizes/2, xa_air_ra_chk_pairs_raw_sizes/2, xa_air_ra_chk_owned_slots/5, xa_air_ra_chk_gc_floor/5, xa_air_ra_chk_plan_map/2, xa_air_ra_check_result/3, xa_air_ra_check_result_core/4, xa_air_ra_chk_a64_csp_blks/6, xa_air_ra_chk_a64_csp_insts/4, xa_air_ra_chk_plan_has_gc_p/1, xa_air_ra_chk_ents_have_gc_p/1, xa_air_ra_gen_rep_for/1, xa_air_ra_gen_blk_vregs/4, xa_air_ra_gen_blk_insts/8, xa_air_ra_gen_vid_list/3, xa_air_ra_gen_stress_loop/10, xa_air_ra_gen_stress_mfn/2, xa_air_ra_count_parcopy_movs/2, xa_air_ra_cc_chain_insts/3, xa_air_ra_cc_chain_vregs/3, xa_air_ra_cc_chain_mfn/1, xa_air_ra_cc_chain_ok_p/2, xa_air_ra_bench_run/2, xa_air_ra_sim_parcopy_apply/2, xa_air_ra_sim_init_env/2, xa_air_ra_sim_verify_copies/3, xa_air_ra_sim_no_mem2mem/1, xa_air_ra_sim_parcopy_check_p/2, xa_air_ra_spill_homes_test/0, xa_air_ra_mk_liv_test_vregs/3, xa_air_ra_liv_multi_ok_p/1, xa_air_ra_compact_crossing_test/1, xa_air_ra_ae_with_rid/2, xa_air_ra_ae_scrubs_p/3, xa_air_ra_ae_scrubs_locs_p/3, xa_air_ra_arena_edge_hnd/2, xa_air_ra_arena_edge_ret/1, xa_air_ra_arena_edge_mfn/3, xa_air_ra_arena_edge_fixture/1, xa_air_ra_arena_edge_air/1, xa_air_ra_arena_edge_refusal/1, xa_air_ra_arena_edge_air_blame/2, xa_air_ra_arena_edge_refused_p/2, xa_air_ra_arena_audit_tests/2, xa_air_ra_bs_remat_src/0, xa_air_ra_bs_remat_ok_p/4, xa_air_ra_bs_remat_src2/0, xa_air_ra_bs_remat_run/2, xa_air_ra_bs_remat/2, xa_air_ra_bench_suite/0, xa_air_ra_lx_recoal_loop/5, xa_air_ra_compute_weights_impl/4]).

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

%% Checks the vregs live across one checker-visited instruction (independent of the interval builder): across a call
%% or safepoint they need a location legal there (R1/R2 rules with both crossing flags set); across a cold safepoint a
%% caller-saved register must be saved by the plan (never a SIMD value); and no clobbered register may hold them.
xa_air_ra_chk_precise_vids(Vids, Defs, SpP, CallP, CspP, Clobs, Ents, LocMap, VrepM, Target, CountedP, Ipos, Errs) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> Errs;
        false ->
            Vid = al_car(Vids),
            Loc = maps:get(Vid, LocMap, nil),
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
            Errs1 = case ((Loc =:= nil orelse Loc =:= []) orelse maps:is_key(Vid, Defs)) of
                true -> Errs;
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
                    true -> al_cons(("live-across violation on vreg " ++ (al_str(Vid) ++ (" loc=" ++ (format_sexp(Loc) ++ (" at pos " ++ al_str(Ipos)))))), Errs);
                    false -> case (is_list(Loc) andalso al_truthy(xa_air_ra_in_list_p(Loc, Clobs))) of
                        true -> al_cons(("live-across clobber of vreg " ++ (al_str(Vid) ++ (" reg=" ++ (Loc ++ (" at pos " ++ al_str(Ipos)))))), Errs);
                        false -> case (al_truthy(CsaveP) andalso
                            ((Rk =:= simd) orelse (not al_truthy(xa_air_ra_chk_plan_has_p(Ents, Loc, Rk))))) of
                            true -> al_cons(("cold-safepoint save missing for vreg " ++ (al_str(Vid) ++ (" reg=" ++ (Loc ++ (" at pos " ++ al_str(Ipos)))))), Errs);
                            false -> Errs
                        end
                    end
                end
            end,
            xa_air_ra_chk_precise_vids(
                al_cdr(Vids),
                Defs,
                SpP,
                CallP,
                CspP,
                Clobs,
                Ents,
                LocMap,
                VrepM,
                Target,
                CountedP,
                Ipos,
                Errs1
            )
    end.

%% Removes the vregs of `opnds` from the live set map.
xa_air_ra_chk_live_kill(Opnds, Live) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> Live;
        false -> xa_air_ra_chk_live_kill(al_cdr(Opnds), maps:remove(al_at(al_car(Opnds), 1), Live))
    end.

%% Adds the vregs of `opnds` to the live set map.
xa_air_ra_chk_live_gen(Opnds, Live) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> Live;
        false -> xa_air_ra_chk_live_gen(al_cdr(Opnds), al_put(Live, al_at(al_car(Opnds), 1), true))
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

%% List `ws` without `v`.
xa_air_ra_chk_list_drop(Ws, V, Acc) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> Acc;
        false -> case (al_car(Ws) =:= V) of
            true -> xa_air_ra_chk_list_drop(al_cdr(Ws), V, Acc);
            false -> xa_air_ra_chk_list_drop(al_cdr(Ws), V, al_cons(al_car(Ws), Acc))
        end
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
                        Ws1 = xa_air_ra_chk_list_drop(Ws, D, nil),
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

%% Use-operand vreg IDs of `opnds`.
xa_air_ra_chk_opnd_vids(Opnds, Acc) ->
    case (Opnds =:= nil orelse Opnds =:= []) of
        true -> Acc;
        false -> xa_air_ra_chk_opnd_vids(al_cdr(Opnds), al_cons(al_at(al_car(Opnds), 1), Acc))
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
%% clobbering instruction, where save plans, scrubs and GC root updates assume one vreg per location.
xa_air_ra_chk_coloc(Vids, Live, Occ, LocMap, Ipos, Errs) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> Errs;
        false ->
            Loc = maps:get(al_car(Vids), LocMap, nil),
            xa_air_ra_chk_coloc(
                al_cdr(Vids),
                Live,
                Occ,
                LocMap,
                Ipos,
                case ((not (Loc =:= nil orelse Loc =:= [])) andalso
                    (xa_air_ra_chk_live_count(maps:get(Loc, Occ, nil), Live, 0) > 1)) of
                    true -> al_cons(("interference: co-located copies live across pos " ++ (al_str(Ipos) ++ (" in " ++ format_sexp(Loc)))), Errs);
                    false -> Errs
                end
            )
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

%% Locations of the `val` vregs among `vids` that are not defined by the instruction (live across an arena exit).
xa_air_ra_chk_ae_live_locs(Vids, Dset, LocMap, VrepM, M) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> M;
        false ->
            V = al_car(Vids),
            Loc = maps:get(V, LocMap, nil),
            xa_air_ra_chk_ae_live_locs(
                al_cdr(Vids),
                Dset,
                LocMap,
                VrepM,
                case ((not (Loc =:= nil orelse Loc =:= [])) andalso
                    (not maps:is_key(V, Dset)) andalso
                    (xa_air_ra_rep_kind(maps:get(V, VrepM, nil)) =:= val)) of
                    true -> al_put(M, Loc, true);
                    false -> M
                end
            )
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
            Dset = xa_air_ra_chk_live_gen(Defs, #{}),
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
                        maps:keys(Live),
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
                false -> xa_air_ra_chk_coloc(maps:keys(Live), xa_air_ra_chk_live_kill(Defs, Live), Occ, LocMap, Ipos, Errs1a)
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
    false -> xa_air_ra_chk_ae_live_locs(maps:keys(Live), Dset, LocMap, VrepM, #{})
end)
            end,
            Live1 = xa_air_ra_chk_live_kill(Defs, Live),
            Live2 = xa_air_ra_chk_live_gen(Uses, Live1),
            Og = xa_air_ra_chk_occ_gen(
                xa_air_ra_chk_opnd_vids(Uses, nil),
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

%% Indexes a save plan by position.
xa_air_ra_chk_plan_map(Plan, M) ->
    case (Plan =:= nil orelse Plan =:= []) of
        true -> M;
        false -> xa_air_ra_chk_plan_map(al_cdr(Plan), al_put(M, al_car(al_car(Plan)), al_cdr(al_car(Plan))))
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
        xa_air_ra_chk_plan_map(Plan, #{}),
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

%% Deterministic 50% `val` / 30% `i64` / 10% `f64` / 10% `simd` rep selector for synthetic stress benchmarks.
xa_air_ra_gen_rep_for(Idx) ->
    M = al_mod(Idx, 10),
    case (M < 5) of
        true -> "val";
        false -> case (M < 8) of
            true -> "i64";
            false -> case (M =:= 8) of
                true -> "f64";
                false -> "simd"
            end
        end
    end.

%% Synthesizes a block's batch of typed virtual register descriptors for stress testing.
xa_air_ra_gen_blk_vregs(Vid, Count, BaseIdx, Acc) ->
    case (Count =< 0) of
        true -> lists:reverse(Acc);
        false ->
            Rep = xa_air_ra_gen_rep_for(al_wrap((BaseIdx + Count))),
            Vr = xa_air_ra_mk_vreg(Vid, ("v" ++ al_str(Vid)), Rep),
            xa_air_ra_gen_blk_vregs(al_wrap((Vid + 1)), al_wrap((Count - 1)), BaseIdx, al_cons(Vr, Acc))
    end.

%% Synthesizes mixed GC, call, arithmetic, flag-def, FP, SIMD, and arena enter/exit instructions for one stress block.
xa_air_ra_gen_blk_insts(Vids, LiveVal, LiveI64, LiveF64, LiveSimd, Bid, InArena, Acc) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Vid = al_car(Vids),
            Rest = al_cdr(Vids),
            Idx = al_wrap((Bid + Vid)),
            Rep = xa_air_ra_gen_rep_for(Vid),
            IsLast = (Rest =:= nil orelse Rest =:= []),
            case (al_truthy(InArena) andalso al_truthy(IsLast) andalso (al_mod(Bid, 10) =:= 7)) of
                true -> xa_air_ra_gen_blk_insts(
                    Rest,
                    Vid,
                    LiveI64,
                    LiveF64,
                    LiveSimd,
                    Bid,
                    nil,
                    al_cons(xa_air_ra_mk_minst(
                        "h.arena.exit",
                        [xa_air_ra_mk_use(LiveVal, any)],
                        [xa_air_ra_mk_def(Vid, any)],
                        nil,
                        33
                    ), Acc)
                );
                false -> case ((not al_truthy(InArena)) andalso
                    (Acc =:= nil orelse Acc =:= []) andalso
                    (al_mod(Bid, 10) =:= 4)) of
                    true -> xa_air_ra_gen_blk_insts(
                        Rest,
                        Vid,
                        LiveI64,
                        LiveF64,
                        LiveSimd,
                        Bid,
                        true,
                        [xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(LiveVal, any)], [xa_air_ra_mk_def(Vid, any)], nil, 1) | al_cons(xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16), Acc)]
                    );
                    false -> case (Rep =:= "val") of
                        true -> IsCall = (al_mod(Idx, 5) =:= 0),
                        IsSp = (al_mod(Idx, 3) =:= 0),
                        xa_air_ra_gen_blk_insts(
                            Rest,
                            Vid,
                            LiveI64,
                            LiveF64,
                            LiveSimd,
                            Bid,
                            InArena,
                            al_cons(xa_air_ra_mk_minst(
                                case al_truthy(IsCall) of
                                    true -> "call";
                                    false -> case al_truthy(IsSp) of
                                        true -> "h.cons";
                                        false -> "h.car"
                                    end
                                end,
                                [xa_air_ra_mk_use(LiveVal, any)],
                                [xa_air_ra_mk_def(Vid, any)],
                                nil,
                                case al_truthy(IsCall) of
                                    true -> 3;
                                    false -> case al_truthy(IsSp) of
                                        true -> 1;
                                        false -> 0
                                    end
                                end
                            ), Acc)
                        );
                        false -> case (Rep =:= "i64") of
                            true -> IsFdef = case al_truthy(IsLast) of true -> (al_mod(Bid, 10) =:= 4); false -> nil end,
                            xa_air_ra_gen_blk_insts(
                                Rest,
                                LiveVal,
                                Vid,
                                LiveF64,
                                LiveSimd,
                                Bid,
                                InArena,
                                al_cons(xa_air_ra_mk_minst(
                                    case al_truthy(IsFdef) of
                                        true -> "l.add.ovf";
                                        false -> "l.add"
                                    end,
                                    [xa_air_ra_mk_use(LiveI64, any)],
                                    [xa_air_ra_mk_def(Vid, any)],
                                    nil,
                                    case al_truthy(IsFdef) of
                                        true -> 4;
                                        false -> 0
                                    end
                                ), Acc)
                            );
                            false -> case (Rep =:= "f64") of
                                true -> xa_air_ra_gen_blk_insts(
                                    Rest,
                                    LiveVal,
                                    LiveI64,
                                    Vid,
                                    LiveSimd,
                                    Bid,
                                    InArena,
                                    al_cons(xa_air_ra_mk_minst("l.fadd", [xa_air_ra_mk_use(LiveF64, fp)], [xa_air_ra_mk_def(Vid, fp)], nil, 0), Acc)
                                );
                                false -> xa_air_ra_gen_blk_insts(
                                    Rest,
                                    LiveVal,
                                    LiveI64,
                                    LiveF64,
                                    Vid,
                                    Bid,
                                    InArena,
                                    al_cons(xa_air_ra_mk_minst("v.add", [xa_air_ra_mk_use(LiveSimd, fp)], [xa_air_ra_mk_def(Vid, fp)], nil, 0), Acc)
                                )
                            end
                        end
                    end
                end
            end
    end.

%% Generates a contiguous list of sequential vreg IDs for stress-block parameters or body defs.
% -spec xa_air_ra_gen_vid_list(integer(), integer(), xa_air_ra_iset()) -> xa_air_ra_iset().
xa_air_ra_gen_vid_list(Start, Cnt, Acc) ->
    case (Cnt =< 0) of
        true -> lists:reverse(Acc);
        false -> xa_air_ra_gen_vid_list(al_wrap((Start + 1)), al_wrap((Cnt - 1)), al_cons(Start, Acc))
    end.

%% Constructs a cyclic CFG with loops, diamonds, cold blocks, arena regions, and swapping edge copies for stress testing.
xa_air_ra_gen_stress_loop(Bid, NBlks, Vpb, NextVid, LiveVal, LiveI64, LiveF64, LiveSimd, VregAcc, BlkAcc) ->
    case (Bid >= NBlks) of
        true ->
            xa_air_ra_mk_mfn(
                "stress_fn",
                xa_air_list_to_vec(lists:reverse(VregAcc)),
                xa_air_list_to_vec(lists:reverse(BlkAcc)),
                true,
                nil,
                nil
            );
        false ->
            IsEntry = (Bid =:= 0),
            RemBlks = al_wrap((NBlks - Bid)),
            Mod10 = al_mod(Bid, 10),
            IsLoopHdr = ((not al_truthy(IsEntry)) andalso (Mod10 =:= 2) andalso (RemBlks >= 3)),
            IsLoopBody = ((not al_truthy(IsEntry)) andalso (Mod10 =:= 3) andalso (Bid >= 3)),
            IsDiamondSplit = ((not al_truthy(IsEntry)) andalso (Mod10 =:= 4) andalso (RemBlks >= 4)),
            IsDiamondJoin = ((not al_truthy(IsEntry)) andalso (Mod10 =:= 7)),
            IsCold = ((not al_truthy(IsEntry)) andalso (Mod10 =:= 9) andalso (al_wrap((Bid + 1)) < NBlks)),
            NParams = case al_truthy(IsEntry) of
                true -> 4;
                false -> case (al_truthy(IsLoopHdr) orelse al_truthy(IsDiamondJoin)) of
                    true -> 2;
                    false -> 0
                end
            end,
            NBody = xa_air_ra_max2(2, al_wrap((Vpb - NParams))),
            Pvids = xa_air_ra_gen_vid_list(NextVid, NParams, nil),
            Bvids = xa_air_ra_gen_vid_list(al_wrap((NextVid + NParams)), NBody, nil),
            PVregs = case al_truthy(IsEntry) of
                true -> [
                    xa_air_ra_mk_vreg(al_nth(0, Pvids), "p_val", "val"),
                    xa_air_ra_mk_vreg(al_nth(1, Pvids), "p_i64", "i64"),
                    xa_air_ra_mk_vreg(al_nth(2, Pvids), "p_f64", "f64"),
                    xa_air_ra_mk_vreg(al_nth(3, Pvids), "p_simd", "simd")
                ];
                false -> case (NParams =:= 2) of
                    true -> [
                        xa_air_ra_mk_vreg(al_nth(0, Pvids), ("p" ++ al_str(al_nth(0, Pvids))), "val"),
                        xa_air_ra_mk_vreg(al_nth(1, Pvids), ("p" ++ al_str(al_nth(1, Pvids))), "val")
                    ];
                    false -> nil
                end
            end,
            BVregs = xa_air_ra_gen_blk_vregs(al_wrap((NextVid + NParams)), NBody, Bid, nil),
            Lv0 = case al_truthy(IsEntry) of
                true -> al_nth(0, Pvids);
                false -> case (NParams =:= 2) of
                    true -> al_nth(0, Pvids);
                    false -> LiveVal
                end
            end,
            Li0 = case al_truthy(IsEntry) of
                true -> al_nth(1, Pvids);
                false -> LiveI64
            end,
            Lf0 = case al_truthy(IsEntry) of
                true -> al_nth(2, Pvids);
                false -> LiveF64
            end,
            Ls0 = case al_truthy(IsEntry) of
                true -> al_nth(3, Pvids);
                false -> LiveSimd
            end,
            InArena0 = (Mod10 =:= 7),
            BodyInsts = xa_air_ra_gen_blk_insts(Bvids, Lv0, Li0, Lf0, Ls0, Bid, InArena0, nil),
            LastBvid = al_nth(al_wrap((NBody - 1)), Bvids),
            RetInst = case (al_wrap((Bid + 1)) =:= NBlks) of
                true -> [xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(Lv0, any)], nil, nil, 0)];
                false ->
                    [
                        xa_air_ra_mk_minst(
                            case al_truthy(IsDiamondSplit) of
                                true -> "br";
                                false -> "jump"
                            end,
                            [xa_air_ra_mk_use(LastBvid, any)],
                            nil,
                            nil,
                            case al_truthy(IsDiamondSplit) of
                                true -> 8;
                                false -> 0
                            end
                        )
                    ]
            end,
            Minsts = xa_append_fast(BodyInsts, RetInst),
            NextBid = al_wrap((Bid + 1)),
            Succs = case (NextBid =:= NBlks) of
                true -> nil;
                false -> case al_truthy(IsLoopBody) of
                    true -> [al_wrap((Bid - 1)), NextBid];
                    false -> case al_truthy(IsDiamondSplit) of
                        true -> [NextBid, al_wrap((Bid + 2))];
                        false -> case ((Mod10 =:= 5) andalso (al_wrap((Bid + 2)) < NBlks)) of
                            true -> [al_wrap((Bid + 2))];
                            false -> [NextBid]
                        end
                    end
                end
            end,
            Ecs = case al_truthy(IsLoopBody) of
                true -> HdrP0 = al_wrap((NextVid - Vpb)),
                HdrP1 = al_wrap((HdrP0 + 1)),
                [[al_wrap((Bid - 1)), [al_cons(HdrP0, HdrP1), al_cons(HdrP1, HdrP0)]]];
                false -> case ((al_mod(NextBid, 10) =:= 2) andalso (al_wrap((NextBid + 3)) =< NBlks)) of
                    true -> Np0 = al_wrap((NextVid + al_wrap((NParams + NBody)))),
                    Np1 = al_wrap((Np0 + 1)),
                    [[NextBid, [al_cons(Np0, Lv0), al_cons(Np1, Lv0)]]];
                    false -> case ((al_mod(NextBid, 10) =:= 7) andalso (NextBid < NBlks)) of
                        true -> Np0_1 = al_wrap((NextVid + al_wrap((NParams + NBody)))),
                        Np1_1 = al_wrap((Np0_1 + 1)),
                        [[NextBid, [al_cons(Np0_1, Lv0), al_cons(Np1_1, Lv0)]]];
                        false -> case ((Mod10 =:= 5) andalso
                            (al_wrap((Bid + 2)) < NBlks) andalso
                            (al_mod(al_wrap((Bid + 2)), 10) =:= 7)) of
                            true -> Np0_2 = al_wrap((NextVid + al_wrap((NParams + al_wrap((NBody + Vpb)))))),
                            Np1_2 = al_wrap((Np0_2 + 1)),
                            [[al_wrap((Bid + 2)), [al_cons(Np0_2, Lv0), al_cons(Np1_2, Lv0)]]];
                            false -> nil
                        end
                    end
                end
            end,
            Blk = xa_air_ra_mk_mblk(Bid, ("b" ++ al_str(Bid)), IsCold, Pvids, Minsts, Succs, Ecs),
            VregAcc1 = xa_rev_prepend(BVregs, xa_rev_prepend(PVregs, VregAcc)),
            xa_air_ra_gen_stress_loop(
                al_wrap((Bid + 1)),
                NBlks,
                Vpb,
                al_wrap((NextVid + al_wrap((NParams + NBody)))),
                Lv0,
                Li0,
                Lf0,
                Ls0,
                VregAcc1,
                al_cons(Blk, BlkAcc)
            )
    end.

%% Builds a parameterized synthetic MIR stress function (minimum 6 blocks, 4 vregs/block) for benchmarking and verification.
xa_air_ra_gen_stress_mfn(NBlks, VregsPerBlk) ->
    Nb = xa_air_ra_max2(6, NBlks),
    Vpb = xa_air_ra_max2(4, VregsPerBlk),
    xa_air_ra_gen_stress_loop(0, Nb, Vpb, 0, 0, 1, 2, 3, nil, nil).

%% Pure benchmark runner & self-test suite (covers all 12 audit fixes!)
%% Sums the total sequentialized moves emitted across all resolved CFG edge parallel copies for benchmark stats.
xa_air_ra_count_parcopy_movs(Pcs, Acc) ->
    case (Pcs =:= nil orelse Pcs =:= []) of
        true -> Acc;
        false -> xa_air_ra_count_parcopy_movs(al_cdr(Pcs), al_wrap((Acc + xa_list_len(al_nth(2, al_car(Pcs))))))
    end.

%% `v[i] = l.val.bits v[i-1]` for i in [i, n] (the copy chain of xa-air-ra-cc-chain-mfn), in order.
xa_air_ra_cc_chain_insts(I, N, Acc) ->
    case (I > N) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ra_cc_chain_insts(
                al_wrap((I + 1)),
                N,
                al_cons(xa_air_ra_mk_minst(
                    "l.val.bits",
                    [xa_air_ra_mk_use(al_wrap((I - 1)), any)],
                    [xa_air_ra_mk_def(I, any)],
                    nil,
                    0
                ), Acc)
            )
    end.

%% Vregs `0..n` of the copy-chain test function.
xa_air_ra_cc_chain_vregs(I, N, Acc) ->
    case (I > N) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ra_cc_chain_vregs(
                al_wrap((I + 1)),
                N,
                al_cons(xa_air_ra_mk_vreg(I, ("c" ++ al_str(I)), "i64"), Acc)
            )
    end.

%% Two-block function whose entry chains `n` pure copies off parameter 0 (each copy's class root lies one hop further
%% away), the exit returning the last copy and the parameter: copy classes deeper than 64 hops must fall back to
%% singletons in both the allocator and the checker.
xa_air_ra_cc_chain_mfn(N) ->
    xa_air_ra_mk_mfn(
        "cc_chain",
        xa_air_list_to_vec(xa_air_ra_cc_chain_vregs(0, N, nil)),
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk(
                    0,
                    "entry",
                    nil,
                    [0],
                    xa_air_list_to_vec(xa_append_fast(xa_air_ra_cc_chain_insts(1, N, nil), [xa_air_ra_mk_minst("jump", nil, nil, nil, 0)])),
                    [1],
                    nil
                ),
                xa_air_ra_mk_mblk(
                    1,
                    "exit",
                    nil,
                    nil,
                    xa_air_list_to_vec([xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(N, any), xa_air_ra_mk_use(0, any)], nil, nil, 0)]),
                    nil,
                    nil
                )
            ]
        ),
        nil,
        nil,
        nil
    ).

%% True when the full allocation of the `n`-copy chain passes the checker on `target`.
xa_air_ra_cc_chain_ok_p(N, Target) ->
    Mfn = xa_air_ra_cc_chain_mfn(N),
    (not al_null(al_nth(0, xa_air_ra_check_result(Mfn, Target, xa_air_ra_allocate(Mfn, Target))))).

%% Compare both root walkers directly so the test cannot take the sparse dispatch in both arms.
% local
xa_air_ra_ccd_parity_p(Cand, Ds, Defs, N, Expected) ->
    Dense = xa_air_ra_sort_car(xa_air_ra_ccd_dense_roots(Cand, Ds, Defs, N)),
    SparseCnt = xa_air_ra_cc_count_list(Defs, xa_air_ra_cc_want(Ds, Cand, #{})),
    Sparse = xa_air_ra_sort_car(xa_air_ra_cc_roots_loop(Ds, Cand, SparseCnt, nil)),
    ((Dense =:= Sparse) andalso (Dense =:= Expected)).

%% Build a chain rooted at 0. The 64th copy qualifies and the 65th must not get a root event.
% local
% -spec xa_air_ra_ccd_test_chain(integer(), any(), any(), any()) -> any().
xa_air_ra_ccd_test_chain(D, Cand, Ds, Expected) ->
    case (D =:= 0) of
        true -> xa_air_ra_ccd_parity_p(Cand, Ds, al_cons(0, Ds), 66, Expected);
        false ->
            xa_air_ra_ccd_test_chain(
                al_wrap((D - 1)),
                al_put(Cand, D, al_wrap((D - 1))),
                al_cons(D, Ds),
                case (D =< 64) of
                    true -> al_cons(al_cons(D, 0), Expected);
                    false -> Expected
                end
            )
    end.

%% Exercise the hop boundary, a cycle, and links with redefined or missing sources.
% local
xa_air_ra_ccd_test_p() ->
    case al_truthy(xa_air_ra_ccd_test_chain(65, #{}, nil, nil)) of
        true ->
            xa_air_ra_ccd_parity_p(
                #{0 => 1, 1 => 2, 2 => 3, 3 => 4, 4 => 5, 6 => 7, 7 => 6, 8 => 9},
                [0, 1, 2, 3, 4, 6, 7, 8],
                [0, 1, 2, 3, 4, 5, 5, 6, 7, 8],
                10,
                [[0 | 4], [1 | 4], [2 | 4], [3 | 4]]
            );
        false -> nil
    end.

%% Runs and verifies both `allocate` and `allocate-fast` on a MIR function and returns pass flags and frame metrics.
xa_air_ra_bench_run(Mfn, Target) ->
    RFull = xa_air_ra_allocate(Mfn, Target),
    CFull = xa_air_ra_check_result(Mfn, Target, RFull),
    RFast = xa_air_ra_allocate_fast(Mfn, Target),
    CFast = xa_air_ra_check_result(Mfn, Target, RFast),
    [
        al_nth(0, CFull),
        al_nth(0, CFast),
        al_len(al_at(Mfn, 2)),
        al_len(al_at(Mfn, 3)),
        xa_air_ra_res_n_gc_slots(RFull),
        xa_air_ra_res_n_gc_slots(RFast),
        xa_air_ra_res_raw_bytes(RFull),
        xa_air_ra_count_parcopy_movs(xa_air_ra_res_parcopies(RFull), 0),
        al_nth(1, CFull),
        al_nth(1, CFast)
    ].

%% Executes a resolved sequential move list against a symbolic register/slot environment for parallel-copy testing.
xa_air_ra_sim_parcopy_apply(Movs, Env) ->
    case (Movs =:= nil orelse Movs =:= []) of
        true -> Env;
        false ->
            M = al_car(Movs),
            Dst = al_nth(1, M),
            Src = al_nth(2, M),
            Val = case maps:is_key(Src, Env) of
                true -> maps:get(Src, Env, nil);
                false -> Src
            end,
            xa_air_ra_sim_parcopy_apply(al_cdr(Movs), al_put(Env, Dst, Val))
    end.

%% Populates distinct symbolic initial values for every location referenced by a parallel-copy test case.
xa_air_ra_sim_init_env(Copies, Env) ->
    case (Copies =:= nil orelse Copies =:= []) of
        true -> Env;
        false ->
            P = al_car(Copies),
            D = al_car(P),
            S = al_cdr(P),
            E1 = case maps:is_key(D, Env) of
                true -> Env;
                false -> al_put(Env, D, ("V_" ++ format_sexp(D)))
            end,
            E2 = case maps:is_key(S, E1) of
                true -> E1;
                false -> al_put(E1, S, ("V_" ++ format_sexp(S)))
            end,
            xa_air_ra_sim_init_env(al_cdr(Copies), E2)
    end.

%% Checks that each parallel-copy destination ends up holding the exact initial symbolic value of its source.
xa_air_ra_sim_verify_copies(Copies, InitEnv, EndEnv) ->
    case (Copies =:= nil orelse Copies =:= []) of
        true -> true;
        false ->
            P = al_car(Copies),
            D = al_car(P),
            S = al_cdr(P),
            Want = maps:get(S, InitEnv, nil),
            Got = maps:get(D, EndEnv, nil),
            case (Want =:= Got) of
                true -> xa_air_ra_sim_verify_copies(al_cdr(Copies), InitEnv, EndEnv);
                false -> nil
            end
    end.

%% Predicate asserting that a simulated parallel-copy move sequence contains no direct slot-to-slot moves.
xa_air_ra_sim_no_mem2mem(Movs) ->
    case (Movs =:= nil orelse Movs =:= []) of
        true -> true;
        false -> case (al_pairp(al_car(Movs)) andalso
            (al_car(al_car(Movs)) =:= mov) andalso
            al_truthy(xa_air_ra_parcopy_slot_p(al_nth(1, al_car(Movs)))) andalso
            al_truthy(xa_air_ra_parcopy_slot_p(al_nth(2, al_car(Movs))))) of
            true -> nil;
            false -> xa_air_ra_sim_no_mem2mem(al_cdr(Movs))
        end
    end.

%% End-to-end oracle testing `xa-air-ra-resolve-parcopy` for error-free, mem-to-mem-free semantic equivalence.
xa_air_ra_sim_parcopy_check_p(Copies, TmpReg) ->
    Movs = xa_air_ra_resolve_parcopy(Copies, TmpReg),
    case ((is_list(Movs) andalso Movs =/= []) andalso (al_car(Movs) =:= err)) of
        true -> nil;
        false ->
            InitEnv = xa_air_ra_sim_init_env(Copies, #{}),
            EndEnv = xa_air_ra_sim_parcopy_apply(Movs, InitEnv),
            case al_truthy(xa_air_ra_sim_no_mem2mem(Movs)) of
                true ->
                    xa_air_ra_sim_verify_copies(Copies, InitEnv, EndEnv);
                false -> nil
            end
    end.

%% Reuses a spill home for disjoint intervals but not for a touching interval; traced and raw homes never alias.
xa_air_ra_spill_homes_test() ->
    Gc0 = al_vec([0, "val", 0, 2]),
    Raw0 = al_vec([1, "i64", 1, 2]),
    Gc1 = al_vec([2, "val", 2, 4]),
    Gc2 = al_vec([3, "val", 3, 4]),
    Simd0 = al_vec([4, "simd", 3, 4]),
    St = al_vec([#{}, nil, [Gc1, Simd0, Gc2, Raw0, Gc0], nil, 0]),
    Homes = xa_air_ra_lx_spill_homes(St, true),
    Locs = al_at(Homes, 0),
    ((al_at(Homes, 1) =:= 2) andalso
        (al_at(Homes, 2) =:= 1) andalso
        (maps:get(0, al_at(Homes, 3), nil) =:= 16) andalso
        (maps:get(0, Locs, nil) =:= maps:get(3, Locs, nil)) andalso
        (not (maps:get(0, Locs, nil) =:= maps:get(2, Locs, nil))) andalso
        (maps:get(1, Locs, nil) =:= maps:get(4, Locs, nil)) andalso
        (not (maps:get(0, Locs, nil) =:= maps:get(1, Locs, nil)))).

%% Builds a synthetic `nv`-vreg 3-block diamond/loop MIR function to verify multi-word bitmask liveness equals general.
xa_air_ra_mk_liv_test_vregs(I, Nv, Acc) ->
    case (I >= Nv) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_ra_mk_liv_test_vregs(
                al_wrap((I + 1)),
                Nv,
                al_cons(xa_air_ra_mk_vreg(I, ("v" ++ al_str(I)), "i64"), Acc)
            )
    end.

%% Verifies `xa-air-ra-liveness` matches `xa-air-ra-liveness-general` identically for `nv` vregs (covering 120- and 240-bit paths).
xa_air_ra_liv_multi_ok_p(Nv) ->
    Hi = al_wrap((Nv - 1)),
    Mid = al_wrap(al_div(Nv, 2)),
    B0 = xa_air_ra_mk_mblk(
        0,
        "entry",
        nil,
        [0],
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_minst("l.add", [xa_air_ra_mk_use(0, any)], [xa_air_ra_mk_def(Mid, any)], nil, 0),
                xa_air_ra_mk_minst("br", [xa_air_ra_mk_use(Mid, any)], nil, nil, 0)
            ]
        ),
        [1, 2],
        nil
    ),
    B1 = xa_air_ra_mk_mblk(
        1,
        "loop",
        nil,
        [1],
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_minst(
                    "l.add",
                    [xa_air_ra_mk_use(1, any), xa_air_ra_mk_use(Mid, any)],
                    [xa_air_ra_mk_def(Hi, any)],
                    nil,
                    0
                ),
                xa_air_ra_mk_minst("br", [xa_air_ra_mk_use(Hi, any)], nil, nil, 0)
            ]
        ),
        [1, 2],
        [[1, [al_cons(1, Hi)]]]
    ),
    B2 = xa_air_ra_mk_mblk(
        2,
        "done",
        nil,
        nil,
        xa_air_list_to_vec([xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, any), xa_air_ra_mk_use(Hi, any)], nil, nil, 0)]),
        nil,
        nil
    ),
    Mfn = xa_air_ra_mk_mfn(
        "liv_multi",
        xa_air_ra_mk_liv_test_vregs(0, Nv, nil),
        al_vec([B0, B1, B2]),
        nil,
        nil,
        nil
    ),
    Ord = [0, 1, 2],
    Lbm = xa_air_ra_liveness(Mfn, Ord, 0),
    Lgn = xa_air_ra_liveness_general(Mfn, Ord, 0),
    ((al_nth(0, Lbm) =:= al_nth(0, Lgn)) andalso (al_nth(1, Lbm) =:= al_nth(1, Lgn))).

%% A clobber-only point inside a range is still interesting even when it clobbers only a reserved register.
xa_air_ra_compact_crossing_test(Target) ->
    Clobs = [al_cons(2, xa_air_ra_tgt_reserved(Target))],
    Xpc = xa_air_ra_xp_context(nil, nil, Clobs, nil),
    Xq = xa_air_ra_xq_context(Xpc, xa_air_ra_build_clob_map(Target, nil, nil, Clobs), Target, 4),
    Next = al_at(Xq, 5),
    Kinds = al_at(Xq, 2),
    Masks = al_at(Xq, 3),
    ((xa_air_ra_xq_ranges([al_cons(0, 4)], Next, Kinds, Masks, 0, 0) =:= al_cons(8, 0)) andalso
        al_null(xa_air_ra_xq_ranges([al_cons(2, 4)], Next, Kinds, Masks, 0, 0))).

%% The `(ae-pos res-vids closing-rid)` descriptor of the arena exit that closes region `rid`, for self-tests.
xa_air_ra_ae_with_rid(Aes, Rid) ->
    case (Aes =:= nil orelse Aes =:= []) of
        true -> nil;
        false -> case (al_nth(2, al_car(Aes)) =:= Rid) of
            true -> al_car(Aes);
            false -> xa_air_ra_ae_with_rid(al_cdr(Aes), Rid)
        end
    end.

%% True when the scrub plan of arena exit `ae` covers the allocated location of every vreg id in `vids`, which is
%% how a self-test asserts that a dead arena-born root is actually zeroed before the region is rewound.
xa_air_ra_ae_scrubs_p(Res, Ae, Vids) ->
    Entry = xa_air_ra_chk_ae_find(al_nth(0, Ae), xa_air_ra_res_scrub_plan(Res)),
    case (Entry =:= nil orelse Entry =:= []) of
        true -> nil;
        false -> xa_air_ra_ae_scrubs_locs_p(xa_air_ra_res_loc_map(Res), al_nth(1, Entry), Vids)
    end.

%% Tail-recursive membership half of the arena-exit scrub assertion over a vreg id list.
xa_air_ra_ae_scrubs_locs_p(LocMap, Locs, Vids) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> true;
        false -> case al_null(maps:get(al_car(Vids), LocMap, nil)) of
            true -> nil;
            false -> case (not al_truthy(xa_air_ra_in_list_p(maps:get(al_car(Vids), LocMap, nil), Locs))) of
                true -> nil;
                false -> xa_air_ra_ae_scrubs_locs_p(LocMap, Locs, al_cdr(Vids))
            end
        end
    end.

%% The cold handler block `hnd` (id `bid`) of the arena-edge fixtures, jumping to block `succ`.
xa_air_ra_arena_edge_hnd(Bid, Succ) ->
    xa_air_ra_mk_mblk_h(
        Bid,
        "hnd",
        true,
        true,
        nil,
        [xa_air_ra_mk_minst("jump", nil, nil, nil, 0)],
        [Succ],
        nil
    ).

%% The returning exit block (id `bid`) of the arena-edge fixtures.
xa_air_ra_arena_edge_ret(Bid) ->
    xa_air_ra_mk_mblk(Bid, "exit", nil, nil, [xa_air_ra_mk_minst("ret", nil, nil, nil, 0)], nil, nil).

%% An arena-edge fixture `(mfn . blamed-block)` over `blocks`, with two spare val vregs.
xa_air_ra_arena_edge_mfn(Nm, Blocks, Blame) ->
    al_cons(xa_air_ra_mk_mfn(
    Nm,
    xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "ev0", "val"), xa_air_ra_mk_vreg(1, "ev1", "val")]),
    xa_air_list_to_vec(Blocks),
    true,
    true,
    nil
), Blame).

%% Hand-built MIR functions probing which edges into a snapshot-seeded handler `hnd` the region checks compare, as
%% `(mfn . blamed-block)` (nil: accepted); each block lists its normal successors, the rest of its successors being
%% abnormal catch edges. `"diamond"` and `"loop"` jump into `hnd` normally (one arm, one back edge) after its frame
%% closed, `"open"` jumps in from inside the frame from a block with no call, `"reenter"` unwinds to `hnd` and then
%% jumps there after closing the frame and opening a region, `"unreached"` merges two stacks into a handler only an
%% unreachable `h.catch.enter` names, and `"m3"` / `"m4"` jump into `hnd` from inside its own open frame after
%% opening a region (with and without a call). Accepted: `"closed"` unwinds from a block that closes the frame with
%% the handler's stack restored, `"m1"` opens a region around the whole frame in one block, and `"m2"` opens a region
%% after closing the frame, so each unwind edge's block exit stack differs from the handler's snapshot.
xa_air_ra_arena_edge_fixture(Which) ->
    Ce = xa_air_ra_mk_minst("h.catch.enter", nil, nil, nil, 65),
    Cx = xa_air_ra_mk_minst("h.catch.exit", nil, nil, nil, 129),
    Ae = xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
    Ax = xa_air_ra_mk_minst("h.arena.exit", nil, nil, nil, 33),
    Call = xa_air_ra_mk_minst("call", nil, nil, nil, 3),
    Jmp = xa_air_ra_mk_minst("jump", nil, nil, nil, 0),
    Br = xa_air_ra_mk_minst("br", nil, nil, nil, 0),
    case (Which =:= "diamond") of
        true -> xa_air_ra_arena_edge_mfn(
            "arena_edge_diamond",
            [
                xa_air_ra_mk_mblk_hn(
                    0,
                    "entry",
                    nil,
                    nil,
                    nil,
                    [Ce, Call, Cx, Br],
                    [1, 2, 3],
                    [1, 2],
                    nil,
                    [al_cons(0, 3)]
                ),
                xa_air_ra_mk_mblk(1, "left", nil, nil, [Ae, Jmp], [3], nil),
                xa_air_ra_mk_mblk(2, "right", nil, nil, [Jmp], [4], nil),
                xa_air_ra_arena_edge_hnd(3, 4),
                xa_air_ra_arena_edge_ret(4)
            ],
            3
        );
        false -> case (Which =:= "loop") of
            true -> xa_air_ra_arena_edge_mfn(
                "arena_edge_loop",
                [
                    xa_air_ra_mk_mblk_hn(
                        0,
                        "entry",
                        nil,
                        nil,
                        nil,
                        [Ce, Call, Cx, Jmp],
                        [1, 2],
                        [2],
                        nil,
                        [al_cons(0, 1)]
                    ),
                    xa_air_ra_arena_edge_hnd(1, 2),
                    xa_air_ra_mk_mblk(2, "body", nil, nil, [Ae, Call, Br], [1, 3], nil),
                    xa_air_ra_arena_edge_ret(3)
                ],
                1
            );
            false -> case (Which =:= "open") of
                true -> xa_air_ra_arena_edge_mfn(
                    "arena_edge_open",
                    [
                        xa_air_ra_mk_mblk_hn(0, "entry", nil, nil, nil, [Ce, Br], [1, 2, 3], [1, 2], nil, [al_cons(0, 3)]),
                        xa_air_ra_mk_mblk(1, "left", nil, nil, [Ae, Jmp], [3], nil),
                        xa_air_ra_mk_mblk(2, "right", nil, nil, [Cx, Jmp], [4], nil),
                        xa_air_ra_arena_edge_hnd(3, 4),
                        xa_air_ra_arena_edge_ret(4)
                    ],
                    3
                );
                false -> case (Which =:= "reenter") of
                    true -> xa_air_ra_arena_edge_mfn(
                        "arena_edge_reenter",
                        [
                            xa_air_ra_mk_mblk_hn(
                                0,
                                "entry",
                                nil,
                                nil,
                                nil,
                                [Ce, Call, Cx, Ae, Jmp],
                                [1],
                                [1],
                                nil,
                                [al_cons(0, 1)]
                            ),
                            xa_air_ra_arena_edge_hnd(1, 2),
                            xa_air_ra_arena_edge_ret(2)
                        ],
                        1
                    );
                    false -> case (Which =:= "unreached") of
                        true -> xa_air_ra_arena_edge_mfn(
                            "arena_edge_unreached",
                            [
                                xa_air_ra_mk_mblk(0, "entry", nil, nil, [Br], [1, 2], nil),
                                xa_air_ra_mk_mblk(1, "left", nil, nil, [Ae, Jmp], [3], nil),
                                xa_air_ra_mk_mblk(2, "right", nil, nil, [Jmp], [3], nil),
                                xa_air_ra_mk_mblk_h(
                                    3,
                                    "hnd",
                                    true,
                                    true,
                                    nil,
                                    [xa_air_ra_mk_minst("ret", nil, nil, nil, 0)],
                                    nil,
                                    nil
                                ),
                                xa_air_ra_mk_mblk_hn(4, "dead", nil, nil, nil, [Ce, Jmp], [3], [3], nil, [al_cons(0, 3)])
                            ],
                            3
                        );
                        false -> case (Which =:= "m3") of
                            true -> xa_air_ra_arena_edge_mfn(
                                "arena_edge_m3",
                                [
                                    xa_air_ra_mk_mblk_hn(0, "entry", nil, nil, nil, [Ce, Ae, Call, Jmp], [1], [1], nil, [al_cons(0, 1)]),
                                    xa_air_ra_arena_edge_hnd(1, 2),
                                    xa_air_ra_arena_edge_ret(2)
                                ],
                                1
                            );
                            false -> case (Which =:= "m4") of
                                true -> xa_air_ra_arena_edge_mfn(
                                    "arena_edge_m4",
                                    [
                                        xa_air_ra_mk_mblk_hn(0, "entry", nil, nil, nil, [Ce, Ae, Jmp], [1], [1], nil, [al_cons(0, 1)]),
                                        xa_air_ra_arena_edge_hnd(1, 2),
                                        xa_air_ra_arena_edge_ret(2)
                                    ],
                                    1
                                );
                                false -> case (Which =:= "m1") of
                                    true -> xa_air_ra_arena_edge_mfn(
                                        "arena_edge_m1",
                                        [
                                            xa_air_ra_mk_mblk_hn(
                                                0,
                                                "entry",
                                                nil,
                                                nil,
                                                nil,
                                                [Ae, Ce, Call, Cx, Ax, Jmp],
                                                [1, 2],
                                                [2],
                                                nil,
                                                [al_cons(1, 1)]
                                            ),
                                            xa_air_ra_mk_mblk_h(1, "hnd", true, true, nil, [Ax, Jmp], [2], nil),
                                            xa_air_ra_arena_edge_ret(2)
                                        ],
                                        nil
                                    );
                                    false -> case (Which =:= "m2") of
                                        true -> xa_air_ra_arena_edge_mfn(
                                            "arena_edge_m2",
                                            [
                                                xa_air_ra_mk_mblk_hn(
                                                    0,
                                                    "entry",
                                                    nil,
                                                    nil,
                                                    nil,
                                                    [Ce, Call, Cx, Ae, Jmp],
                                                    [1, 2],
                                                    [2],
                                                    nil,
                                                    [al_cons(0, 1)]
                                                ),
                                                xa_air_ra_arena_edge_hnd(1, 3),
                                                xa_air_ra_mk_mblk(2, "b1", nil, nil, [Ax, Jmp], [3], nil),
                                                xa_air_ra_arena_edge_ret(3)
                                            ],
                                            nil
                                        );
                                        false -> xa_air_ra_arena_edge_mfn(
                                            "arena_edge_closed",
                                            [
                                                xa_air_ra_mk_mblk_hn(
                                                    0,
                                                    "entry",
                                                    nil,
                                                    nil,
                                                    nil,
                                                    [
                                                        Ce,
                                                        Ae,
                                                        xa_air_ra_mk_minst("call", nil, [xa_air_ra_mk_def(0, any)], nil, 3),
                                                        xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(0, any)], [xa_air_ra_mk_def(1, any)], nil, 33),
                                                        Cx,
                                                        Jmp
                                                    ],
                                                    [1, 2],
                                                    [2],
                                                    nil,
                                                    [al_cons(0, 1)]
                                                ),
                                                xa_air_ra_arena_edge_hnd(1, 2),
                                                xa_air_ra_mk_mblk(2, "join", nil, nil, [xa_air_ra_mk_minst("ret", nil, nil, nil, 0)], nil, nil)
                                            ],
                                            nil
                                        )
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% AIR source of arena-edge shape `which` (`"m1"` .. `"m4"` of xa-air-ra-arena-edge-fixture, and `"m5"`: a block
%% inside the handler's open frame, with no catch edge of its own, opening a region and jumping into the handler) for
%% the AIR-to-MIR bridge and the backend MIR builders, which derive each block's exact normal successors themselves.
xa_air_ra_arena_edge_air(Which) ->
    Hd = "(func f ((x val)) -> (val) (attrs (effects alloc move hp trap) (caps)) (block entry ((x val)) ",
    Tl = " (block hnd () (attrs handler) (jump join)) (block join () (ret x)))",
    case (Which =:= "m1") of
        true -> (Hd ++ "(h.arena.enter) (h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit)" ++ " (= (z val) (h.arena.exit y)) (jump join))" ++ " (block hnd () (attrs handler) (= (w val) (h.arena.exit x)) (jump join)) (block join () (ret x)))");
        false -> case (Which =:= "m2") of
            true -> (Hd ++ "(h.catch.enter (blk hnd)) (= (y val) (call.clo x)) (h.catch.exit) (h.arena.enter) (jump b1))" ++ " (block b1 () (= (z val) (h.arena.exit x)) (jump join))" ++ Tl);
            false -> case (Which =:= "m3") of
                true -> (Hd ++ "(h.catch.enter (blk hnd)) (h.arena.enter) (= (y val) (call.clo x)) (jump hnd))" ++ Tl);
                false -> case (Which =:= "m5") of
                    true -> (Hd ++ "(h.catch.enter (blk hnd)) (jump b1)) (block b1 () (h.arena.enter) (jump hnd))" ++ Tl);
                    false -> (Hd ++ "(h.catch.enter (blk hnd)) (h.arena.enter) (jump hnd))" ++ Tl)
                end
            end
        end
    end.

%% Allocates fixture `which` of xa-air-ra-arena-edge-fixture (prefix `fast-`: the fast allocator, `a64-`: AArch64,
%% `air-`: the AIR form of xa-air-ra-arena-edge-air through the AIR-to-MIR bridge, else linear scan for x86-64) and
%% returns the post-RA checker's `(ok-p errs)`; a fixture whose regions disagree raises the allocator's ambiguous
%% arena-CFG refusal instead, which a regression test observes through `--call`.
xa_air_ra_arena_edge_refusal(Which) ->
    FastP = case (al_len(Which) > 5) of true -> string_eq_at(Which, 0, "fast-"); false -> nil end,
    A64P = case (al_len(Which) > 4) of true -> string_eq_at(Which, 0, "a64-"); false -> nil end,
    N0 = case al_truthy(FastP) of
        true -> al_sub(Which, 5, al_len(Which));
        false -> case al_truthy(A64P) of
            true -> al_sub(Which, 4, al_len(Which));
            false -> Which
        end
    end,
    AirP = case (al_len(N0) > 4) of true -> string_eq_at(N0, 0, "air-"); false -> nil end,
    Name = case al_truthy(AirP) of
        true -> al_sub(N0, 4, al_len(N0));
        false -> N0
    end,
    Tgt = case al_truthy(A64P) of
        true -> xa_air_ra_target_a64();
        false -> xa_air_ra_target_x64()
    end,
    Mfn = case al_truthy(AirP) of
        true ->
            xa_air_ra_from_air_fn(
                al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(xa_air_ra_arena_edge_air(Name))))),
                Tgt
            );
        false -> al_car(xa_air_ra_arena_edge_fixture(Name))
    end,
    Res = case al_truthy(FastP) of
        true -> xa_air_ra_allocate_fast(Mfn, Tgt);
        false -> xa_air_ra_allocate(Mfn, Tgt)
    end,
    xa_air_ra_check_result(Mfn, Tgt, Res).

%% The block the region probe blames for AIR arena-edge shape `which` (xa-air-ra-arena-edge-air) built by the
%% AIR-to-MIR bridge for `target`, or nil when every edge agrees on its target's region stack.
xa_air_ra_arena_edge_air_blame(Which, Target) ->
    al_nth(2, xa_air_ra_arena_cfg_probe(
    xa_air_ra_mfn_blks(
        xa_air_ra_from_air_fn(
            al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(xa_air_ra_arena_edge_air(Which))))),
            Target
        )
    )
)).

%% True when the region probe blames fixture `which`'s handler and the post-RA checker reports that ambiguity as an
%% ordinary error; the allocator raises on the probe's verdict (xa-air-ra-compute-arena-cfg).
xa_air_ra_arena_edge_refused_p(Which, Target) ->
    Fx = xa_air_ra_arena_edge_fixture(Which),
    Chk = xa_air_ra_check_result(al_car(Fx), Target, nil),
    ((not al_null(al_cdr(Fx))) andalso
        (al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(al_car(Fx)))) =:= al_cdr(Fx)) andalso
        al_null(al_nth(0, Chk)) andalso
        (al_nth(1, Chk) =:= [("arena-cfg ambiguous region stack at block " ++ al_str(al_cdr(Fx)))])).

%% Test helper converting a list of integer vreg IDs into `'any`-constrained MIR use or def operands.
% local
xa_air_ra_t_opnds(Kind, Vids, Acc) ->
    case (Vids =:= nil orelse Vids =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ra_t_opnds(
                Kind,
                al_cdr(Vids),
                al_cons(case (Kind =:= use) of
                    true -> xa_air_ra_mk_use(al_car(Vids), any);
                    false -> xa_air_ra_mk_def(al_car(Vids), any)
                end, Acc)
            )
    end.

%% Test helper building a MIR instruction with `'any`-constrained use/def vid lists and zero clobbers.
% local
xa_air_ra_t_mi(Op, Uses, Defs, Flags) ->
    xa_air_ra_mk_minst(
        Op,
        xa_air_ra_t_opnds(use, Uses, nil),
        xa_air_ra_t_opnds(def, Defs, nil),
        nil,
        Flags
    ).

%% Test helper building a dense vreg vector from a list of `(name . rep)` pairs numbered from `i`.
% local
xa_air_ra_t_vregs(Specs, I, Acc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_ra_t_vregs(
                al_cdr(Specs),
                al_wrap((I + 1)),
                al_cons(xa_air_ra_mk_vreg(I, al_car(al_car(Specs)), al_cdr(al_car(Specs))), Acc)
            )
    end.

%% Test helper copying an `ra-result` vector with slot `idx` replaced by `val` for negative-checker tests.
% local
xa_air_ra_t_res_set_loop(R, Idx, Val, I, N, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false ->
            xa_air_ra_t_res_set_loop(
                R,
                Idx,
                Val,
                al_wrap((I + 1)),
                N,
                al_cons(case (I =:= Idx) of
                    true -> Val;
                    false -> al_at(R, I)
                end, Acc)
            )
    end.

%% Returns a copy of `ra-result` with slot `idx` replaced by `val` (preserving optional slot 17).
% local
xa_air_ra_t_res_with(R, Idx, Val) ->
    xa_air_ra_t_res_set_loop(R, Idx, Val, 0, al_len(R), nil).

%% Self-test suite verifying arena-CFG conflict detection (unreachable catch-enter, normal edge to snapshotted
%% handler in both BFS orders, same-block catch+branch into handler, exact target block reporting) and post-`h.catch.exit`
%% arena-exit root scrubbing across x86-64 and AArch64 (both full and fast allocators).
xa_air_ra_arena_audit_tests(Tx64, Ta64) ->
    Vregs = xa_air_ra_t_vregs(
        [al_cons("av0", "val"), al_cons("av1", "val"), al_cons("av2", "val"), al_cons("av3", "val")],
        0,
        nil
    ),
    Br = xa_air_ra_t_mi("br", nil, nil, 0),
    AeJmp = [xa_air_ra_t_mi("h.arena.enter", nil, nil, 16), xa_air_ra_t_mi("jump", nil, nil, 0)],
    MDeadCe = xa_air_ra_mk_mfn(
        "audit_dead_ce",
        Vregs,
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk(0, "entry", nil, nil, [Br], [1, 2], nil),
                xa_air_ra_mk_mblk(1, "left", nil, nil, AeJmp, [3], nil),
                xa_air_ra_mk_mblk(2, "right", nil, nil, AeJmp, [3], nil),
                xa_air_ra_mk_mblk_h(
                    3,
                    "hjoin",
                    nil,
                    true,
                    nil,
                    [xa_air_ra_t_mi("h.arena.exit", [0], [1], 33), xa_air_ra_t_mi("ret", [1], nil, 0)],
                    nil,
                    nil
                ),
                xa_air_ra_mk_mblk_hn(
                    4,
                    "dead_ce",
                    nil,
                    nil,
                    nil,
                    [xa_air_ra_t_mi("h.catch.enter", nil, nil, 64), xa_air_ra_t_mi("ret", nil, nil, 0)],
                    [3],
                    nil,
                    nil,
                    [al_cons(0, 3)]
                )
            ]
        ),
        true,
        true,
        nil
    ),
    DeadCeBid = al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(MDeadCe))),
    BCe = xa_air_ra_mk_mblk_hn(
        1,
        "ce_blk",
        nil,
        nil,
        nil,
        [
            xa_air_ra_t_mi("h.catch.enter", nil, nil, 64),
            xa_air_ra_t_mi("call", nil, [0], 3),
            xa_air_ra_t_mi("h.catch.exit", nil, nil, 128),
            xa_air_ra_t_mi("ret", [0], nil, 0)
        ],
        [3],
        nil,
        nil,
        [al_cons(0, 3)]
    ),
    BBad = xa_air_ra_mk_mblk(2, "bad_norm", nil, nil, AeJmp, [3], nil),
    BHnd = xa_air_ra_mk_mblk_h(3, "hblk", nil, true, nil, [xa_air_ra_t_mi("ret", nil, nil, 0)], nil, nil),
    MOrd12 = xa_air_ra_mk_mfn(
        "audit_ord12",
        Vregs,
        xa_air_list_to_vec([xa_air_ra_mk_mblk(0, "entry", nil, nil, [Br], [1, 2], nil), BCe, BBad, BHnd]),
        true,
        true,
        nil
    ),
    MOrd21 = xa_air_ra_mk_mfn(
        "audit_ord21",
        Vregs,
        xa_air_list_to_vec([xa_air_ra_mk_mblk(0, "entry", nil, nil, [Br], [2, 1], nil), BCe, BBad, BHnd]),
        true,
        true,
        nil
    ),
    Ord12Bid = al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(MOrd12))),
    Ord21Bid = al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(MOrd21))),
    AirNorm = "(func audit_inner_norm ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (h.catch.enter (blk hblk))\n                        (h.arena.enter)\n                        (br c nout hblk))\n                      (block nout ()\n                        (= x (h.const (i 1)))\n                        (= ev (h.arena.exit x))\n                        (h.catch.exit)\n                        (ret ev))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 2)))\n                        (ret r)))",
    AirJump = "(func audit_jump_to_h ((c b1)) -> (val)\n                      (attrs (effects alloc trap) (caps))\n                      (block entry ((c b1))\n                        (br c ce_blk bad_jmp))\n                      (block ce_blk ()\n                        (h.catch.enter (blk hblk))\n                        (= x (h.const (i 1)))\n                        (h.catch.exit)\n                        (ret x))\n                      (block bad_jmp ()\n                        (h.arena.enter)\n                        (= y (h.const (i 2)))\n                        (jump hblk))\n                      (block hblk () (attrs handler)\n                        (= r (h.const (i 3)))\n                        (ret r)))",
    MNorm = xa_air_ra_from_air_fn(al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(AirNorm)))), Tx64),
    MJump = xa_air_ra_from_air_fn(al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(AirJump)))), Tx64),
    NormBid = al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(MNorm))),
    JumpBid = al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(MJump))),
    ChkNorm = xa_air_ra_check_result(MNorm, Tx64, nil),
    ChkJump = xa_air_ra_check_result(MJump, Tx64, nil),
    AirCeAe = "(func audit_ce_then_ae ((x val)) -> (val)\n                       (attrs (effects read write alloc move hp trap div sync) (caps dyn))\n                       (block entry ((x val))\n                         (h.arena.enter)\n                         (= (p0 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p0 (i 8) x)\n                         (l.store (type val) p0 (i 16) x)\n                         (= (v0 val) (l.tag p0 (i 1)))\n                         (h.catch.enter (blk hblk))\n                         (= (v1 val) (call.clo x v0))\n                         (h.catch.exit)\n                         (= (v2 val) (h.arena.exit v1))\n                         (= (p3 ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) p3 (i 8) v2)\n                         (l.store (type val) p3 (i 16) v2)\n                         (= (v3 val) (l.tag p3 (i 1)))\n                         (ret v3))\n                       (block hblk () (attrs handler)\n                         (= (pr ptr) (l.alloc (i 24) (i 6152)))\n                         (l.store (type val) pr (i 8) v0)\n                         (l.store (type val) pr (i 16) v0)\n                         (= (r0 val) (l.tag pr (i 1)))\n                         (= (r1 val) (h.arena.exit r0))\n                         (ret r1)))",
    AfCa = al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(AirCeAe)))),
    MxCa = xa_air_ra_from_air_fn(AfCa, Tx64),
    MaCa = xa_air_ra_from_air_fn(AfCa, Ta64),
    RxF = xa_air_ra_allocate(MxCa, Tx64),
    RxQ = xa_air_ra_allocate_fast(MxCa, Tx64),
    RaF = xa_air_ra_allocate(MaCa, Ta64),
    RaQ = xa_air_ra_allocate_fast(MaCa, Ta64),
    AexF = al_car(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(RxF))),
    AexQ = al_car(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(RxQ))),
    AeaF = al_car(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(RaF))),
    AeaQ = al_car(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(RaQ))),
    Sp0 = xa_air_ra_res_scrub_plan(RxF),
    BadRx = xa_air_ra_t_res_with(RxF, 12, al_cons([al_nth(0, al_car(Sp0)), nil], al_cdr(Sp0))),
    case (DeadCeBid =:= 3) of
        true ->
            case (Ord12Bid =:= 3) of
                true ->
                    case (Ord21Bid =:= 3) of
                        true ->
                            case (NormBid =:= 2) of
                                true ->
                                    case (JumpBid =:= 3) of
                                        true ->
                                            case al_null(al_nth(0, ChkNorm)) of
                                                true ->
                                                    case al_null(al_nth(0, ChkJump)) of
                                                        true ->
                                                            case al_truthy(al_car(xa_air_verify_fn(AfCa, nil, #{}))) of
                                                                true ->
                                                                    case al_truthy(al_nth(0, xa_air_ra_check_result(MxCa, Tx64, RxF))) of
                                                                        true ->
                                                                            case al_truthy(al_nth(0, xa_air_ra_check_result(MxCa, Tx64, RxQ))) of
                                                                                true ->
                                                                                    case al_truthy(al_nth(0, xa_air_ra_check_result(MaCa, Ta64, RaF))) of
                                                                                        true ->
                                                                                            case al_truthy(al_nth(0, xa_air_ra_check_result(MaCa, Ta64, RaQ))) of
                                                                                                true ->
                                                                                                    case al_null(al_nth(0, xa_air_ra_check_result(MxCa, Tx64, BadRx))) of
                                                                                                        true ->
                                                                                                            case al_truthy(xa_air_ra_ae_scrubs_p(RxF, AexF, [2, 3])) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xa_air_ra_ae_scrubs_p(RxQ, AexQ, [2, 3])) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xa_air_ra_ae_scrubs_p(RaF, AeaF, [2, 3])) of
                                                                                                                                true ->
                                                                                                                                    xa_air_ra_ae_scrubs_p(RaQ, AeaQ, [2, 3]);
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

%% Bench-suite group 1: hardened parallel-copy resolution (cycles, slot swaps, SIMD/FP partitioning, rejected
%% inputs); returns the six pass flags `(pc1 pc2 pc3 simd-fp tmp-err dup-err)`.
% local
xa_air_ra_bs_parcopy() ->
    Pc1 = xa_air_ra_sim_parcopy_check_p(
        [al_cons("rax", "rbx"), al_cons("rbx", "rax"), al_cons("rcx", "rax"), al_cons("rdx", "rdx")],
        "r11"
    ),
    Pc2 = xa_air_ra_sim_parcopy_check_p(
        [
            al_cons("x0", "x1"),
            al_cons("x1", "x2"),
            al_cons("x2", "x0"),
            [['gc-slot', 0] | ['gc-slot', 1]],
            [['gc-slot', 1] | ['gc-slot', 0]]
        ],
        "x16"
    ),
    Pc3 = xa_air_ra_sim_parcopy_check_p(
        [
            [['gc-slot', 0] | ['gc-slot', 1]],
            [['gc-slot', 1] | ['gc-slot', 0]],
            al_cons("xmm0", "xmm1"),
            al_cons("xmm1", "xmm0"),
            [['simd-slot', 0] | ['simd-slot', 1]],
            [['simd-slot', 1] | ['simd-slot', 0]]
        ],
        "r11"
    ),
    PcA64SimdFpMovs = xa_air_ra_resolve_parcopy([al_cons(['simd-slot', 0], "d0"), al_cons("d0", "d1")], "x16"),
    PcA64SimdFpOk = case (PcA64SimdFpMovs =:= [[mov, ['simd-slot', 0], "d0"], [mov, "d0", "d1"]]) of
        true ->
            case al_truthy(xa_air_ra_sim_parcopy_check_p(
                [al_cons(['simd-slot', 0], "d0"), al_cons("d0", "d1"), al_cons("d1", "d0")],
                "x16"
            )) of
                true ->
                    case al_truthy(xa_air_ra_sim_parcopy_check_p(
                        [["d0" | ['raw-slot', 0]], [['raw-slot', 0] | ['raw-slot', 1]]],
                        "x16"
                    )) of
                        true ->
                            (xa_air_ra_resolve_parcopy([al_cons(['simd-slot', 0], "xmm0"), al_cons("xmm0", "xmm1")], "r11") =:= [[mov, ['simd-slot', 0], "xmm0"], [mov, "xmm0", "xmm1"]]);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    PcErrTmp = (al_car(xa_air_ra_resolve_parcopy([al_cons("rax", "r11")], "r11")) =:= err),
    PcErrDup = (al_car(xa_air_ra_resolve_parcopy([al_cons("rax", "rbx"), al_cons("rax", "rcx")], "r11")) =:= err),
    [Pc1, Pc2, Pc3, PcA64SimdFpOk, PcErrTmp, PcErrDup].

%% Bench-suite groups 2 and 7: allocates the AIR-bridged `sum_loop` on both targets and checks that a forged R1
%% violation is caught; returns `(bench-x64 bench-a64 neg-check)`.
% local
xa_air_ra_bs_air_bridge(Tx64, Ta64) ->
    AirSrc = "(func sum_loop ((xs val) (acc val)) -> (val)\n                     (attrs (effects alloc trap) (caps))\n                     (block entry ((xs val) (acc val))\n                       (= c (h.null? xs))\n                       (br c (done) (step)))\n                     (block done ()\n                       (ret acc))\n                     (block step ()\n                       (= hd (h.car xs))\n                       (= tl (h.cdr xs))\n                       (= s (h.add acc hd))\n                       (jump entry tl s)))",
    AirFn = al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(AirSrc)))),
    MfnX64 = xa_air_ra_from_air_fn(AirFn, Tx64),
    MfnA64 = xa_air_ra_from_air_fn(AirFn, Ta64),
    BAirX64 = xa_air_ra_bench_run(MfnX64, Tx64),
    BAirA64 = xa_air_ra_bench_run(MfnA64, Ta64),
    RX64 = xa_air_ra_allocate(MfnX64, Tx64),
    _Th1 = xa_air_ra_t_res_with(RX64, 3, al_put(xa_air_ra_res_loc_map(RX64), 1, "rax")),
    _Th2 = xa_air_ra_check_result(MfnX64, Tx64, _Th1),
    [BAirX64, BAirA64, _Th2].

%% Bench-suite group 3: nested arenas with a cold inner block must scrub only the inner-arena value at the first
%% exit, under both the full and the fast allocator.
% local
xa_air_ra_bs_arena_nested(Tx64) ->
    Avregs = xa_air_ra_t_vregs(
        [
            al_cons("v_outer", "val"),
            al_cons("v_a1", "val"),
            al_cons("v_a2_cold", "val"),
            al_cons("v_res2", "val"),
            al_cons("v_res1", "val")
        ],
        0,
        nil
    ),
    Ab0 = xa_air_ra_mk_mblk(
        0,
        "entry",
        nil,
        [0],
        [
            xa_air_ra_t_mi("h.arena.enter", nil, nil, 16),
            xa_air_ra_t_mi("h.cons", [0], [1], 1),
            xa_air_ra_t_mi("h.arena.enter", nil, nil, 16),
            xa_air_ra_t_mi("br", [1], nil, 0)
        ],
        [2, 1],
        nil
    ),
    Ab1 = xa_air_ra_mk_mblk(
        1,
        "inner_cold",
        true,
        nil,
        [
            xa_air_ra_t_mi("h.cons", [1], [2], 1),
            xa_air_ra_t_mi("call", nil, nil, 3),
            xa_air_ra_t_mi("h.car", [2], nil, 0),
            xa_air_ra_t_mi("jump", nil, nil, 0)
        ],
        [2],
        nil
    ),
    Ab2 = xa_air_ra_mk_mblk(
        2,
        "exits",
        nil,
        nil,
        [
            xa_air_ra_t_mi("h.arena.exit", [1], [3], 33),
            xa_air_ra_t_mi("h.arena.exit", [3], [4], 33),
            xa_air_ra_t_mi("h.cons", [0, 4], [4], 1),
            xa_air_ra_t_mi("ret", [0, 4], nil, 0)
        ],
        nil,
        nil
    ),
    Amfn = xa_air_ra_mk_mfn("nested_arena_cold", Avregs, xa_air_list_to_vec([Ab0, Ab1, Ab2]), true, nil, nil),
    ArX64 = xa_air_ra_allocate(Amfn, Tx64),
    AcX64 = xa_air_ra_check_result(Amfn, Tx64, ArX64),
    ArFast = xa_air_ra_allocate_fast(Amfn, Tx64),
    AcFast = xa_air_ra_check_result(Amfn, Tx64, ArFast),
    V2Loc = maps:get(2, xa_air_ra_res_loc_map(ArX64), nil),
    V0Loc = maps:get(0, xa_air_ra_res_loc_map(ArX64), nil),
    V1Loc = maps:get(1, xa_air_ra_res_loc_map(ArX64), nil),
    Ae0Scrubs = al_nth(1, al_nth(0, xa_air_ra_res_scrub_plan(ArX64))),
    ArenaNestedOk = case al_truthy(al_nth(0, AcX64)) of
        true ->
            case al_truthy(al_nth(0, AcFast)) of
                true ->
                    case al_truthy(xa_air_ra_in_list_p(V2Loc, Ae0Scrubs)) of
                        true ->
                            ((not al_truthy(xa_air_ra_in_list_p(V0Loc, Ae0Scrubs))) andalso
                                (not al_truthy(xa_air_ra_in_list_p(V1Loc, Ae0Scrubs))));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    ArenaNestedOk.

%% Bench-suite group 3b: arena-born values defined in a catch handler are scrubbed at the outer exit (with and
%% without a catch-enter snapshot), and a region-stack mismatch at a join is refused.
% local
xa_air_ra_bs_arena_handler(Tx64, Ta64) ->
    Hvregs = xa_air_ra_t_vregs(
        [
            al_cons("hv0", "val"),
            al_cons("hv_in", "val"),
            al_cons("hvd", "val"),
            al_cons("hv_t", "val"),
            al_cons("hv_h", "val"),
            al_cons("hv_c", "val"),
            al_cons("hv_e", "val")
        ],
        0,
        nil
    ),
    Hb0Insts = [
        xa_air_ra_t_mi("h.arena.enter", nil, nil, 16),
        xa_air_ra_t_mi("call", nil, [0], 3),
        xa_air_ra_t_mi("h.catch.enter", nil, nil, 64),
        xa_air_ra_t_mi("call", nil, [5], 3),
        xa_air_ra_t_mi("call", [0, 5], [1], 3),
        xa_air_ra_t_mi("br", [1], nil, 0)
    ],
    Hb1 = xa_air_ra_mk_mblk_h(
        1,
        "hblk",
        nil,
        true,
        [4],
        [
            xa_air_ra_t_mi("call", nil, [2], 3),
            xa_air_ra_t_mi("call", [4], [3], 3),
            xa_air_ra_t_mi("call", [2, 3], [1], 3),
            xa_air_ra_t_mi("jump", [1], nil, 0)
        ],
        [2],
        nil
    ),
    Hb2 = xa_air_ra_mk_mblk(
        2,
        "join",
        nil,
        [1],
        [xa_air_ra_t_mi("h.arena.exit", [1], [6], 33), xa_air_ra_t_mi("ret", [6], nil, 0)],
        nil,
        nil
    ),
    HmfnCe = xa_air_ra_mk_mfn(
        "arena_handler_def_ce",
        Hvregs,
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk_hn(0, "entry", nil, nil, nil, Hb0Insts, [1, 2], [2], nil, [al_cons(2, 1)]),
                Hb1,
                Hb2
            ]
        ),
        true,
        true,
        nil
    ),
    HmfnNo = xa_air_ra_mk_mfn(
        "arena_handler_def_no_ce",
        Hvregs,
        xa_air_list_to_vec([xa_air_ra_mk_mblk_h(0, "entry", nil, nil, nil, Hb0Insts, [1, 2], nil), Hb1, Hb2]),
        true,
        true,
        nil
    ),
    HrCe = xa_air_ra_allocate(HmfnCe, Tx64),
    HrNo = xa_air_ra_allocate(HmfnNo, Tx64),
    HaeCe = xa_air_ra_ae_with_rid(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(HrCe)), 1),
    HaeNo = xa_air_ra_ae_with_rid(xa_air_ra_ivinfo_arena_exits(xa_air_ra_res_ivinfo(HrNo)), 1),
    ArenaHandlerOk = case al_truthy(al_nth(0, xa_air_ra_check_result(HmfnCe, Tx64, HrCe))) of
        true ->
            case al_truthy(al_nth(0, xa_air_ra_check_result(HmfnNo, Tx64, HrNo))) of
                true ->
                    case (not (HaeCe =:= nil orelse HaeCe =:= [])) of
                        true ->
                            case (not (HaeNo =:= nil orelse HaeNo =:= [])) of
                                true ->
                                    case al_truthy(xa_air_ra_ae_scrubs_p(HrCe, HaeCe, [0, 2])) of
                                        true ->
                                            case al_truthy(xa_air_ra_ae_scrubs_p(HrNo, HaeNo, [0, 2])) of
                                                true ->
                                                    case al_null(al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(HmfnCe)))) of
                                                        true ->
                                                            case al_null(al_nth(2, xa_air_ra_arena_cfg_probe(xa_air_ra_mfn_blks(HmfnNo)))) of
                                                                true ->
                                                                    case (al_nth(2, xa_air_ra_arena_cfg_probe(
                                                                        xa_air_list_to_vec(
                                                                            [
                                                                                xa_air_ra_mk_mblk(0, "entry", nil, nil, [xa_air_ra_mk_minst("br", nil, nil, nil, 0)], [1, 2], nil),
                                                                                xa_air_ra_mk_mblk(
                                                                                    1,
                                                                                    "left",
                                                                                    nil,
                                                                                    nil,
                                                                                    [
                                                                                        xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
                                                                                        xa_air_ra_mk_minst("jump", nil, nil, nil, 0)
                                                                                    ],
                                                                                    [3],
                                                                                    nil
                                                                                ),
                                                                                xa_air_ra_mk_mblk(
                                                                                    2,
                                                                                    "right",
                                                                                    nil,
                                                                                    nil,
                                                                                    [
                                                                                        xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
                                                                                        xa_air_ra_mk_minst("jump", nil, nil, nil, 0)
                                                                                    ],
                                                                                    [3],
                                                                                    nil
                                                                                ),
                                                                                xa_air_ra_mk_mblk(
                                                                                    3,
                                                                                    "join",
                                                                                    nil,
                                                                                    [1],
                                                                                    [
                                                                                        xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(1, any)], [xa_air_ra_mk_def(6, any)], nil, 33),
                                                                                        xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(6, any)], nil, nil, 0)
                                                                                    ],
                                                                                    nil,
                                                                                    nil
                                                                                )
                                                                            ]
                                                                        )
                                                                    )) =:= 3) of
                                                                        true ->
                                                                            xa_air_ra_arena_audit_tests(Tx64, Ta64);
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
    ArenaHandlerOk.

%% Bench-suite group 3c: normal edges into a snapshot-seeded handler are refused while unwind edges are accepted.
% local
xa_air_ra_bs_arena_edge(Tx64, Ta64) ->
    ArenaEdgeOk = case al_truthy(xa_air_ra_arena_edge_refused_p("diamond", Tx64)) of
        true ->
            case al_truthy(xa_air_ra_arena_edge_refused_p("loop", Tx64)) of
                true ->
                    case al_truthy(xa_air_ra_arena_edge_refused_p("open", Ta64)) of
                        true ->
                            case al_truthy(xa_air_ra_arena_edge_refused_p("reenter", Tx64)) of
                                true ->
                                    case al_truthy(xa_air_ra_arena_edge_refused_p("unreached", Ta64)) of
                                        true ->
                                            case al_truthy(xa_air_ra_arena_edge_refused_p("m3", Tx64)) of
                                                true ->
                                                    case al_truthy(xa_air_ra_arena_edge_refused_p("m4", Ta64)) of
                                                        true ->
                                                            ((xa_air_ra_arena_edge_air_blame("m5", Tx64) =:= 2) andalso
                                                                (xa_air_ra_arena_edge_air_blame("m5", Ta64) =:= 2) andalso
                                                                al_null(xa_air_ra_arena_edge_air_blame("m2", Tx64)) andalso
                                                                (xa_air_ra_arena_edge_refusal("closed") =:= [true, nil]) andalso
                                                                (xa_air_ra_arena_edge_refusal("fast-closed") =:= [true, nil]) andalso
                                                                (xa_air_ra_arena_edge_refusal("a64-closed") =:= [true, nil]) andalso
                                                                (xa_air_ra_arena_edge_refusal("m1") =:= [true, nil]) andalso
                                                                (xa_air_ra_arena_edge_refusal("fast-m2") =:= [true, nil]) andalso
                                                                (xa_air_ra_arena_edge_refusal("air-m1") =:= [true, nil]) andalso
                                                                (xa_air_ra_arena_edge_refusal("a64-air-m2") =:= [true, nil]));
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
    ArenaEdgeOk.

%% Bench-suite group 4: a catch handler with non-parameter live-ins saves every callee-saved register and spills
%% the handler live-in, on both targets and the fast allocator.
% local
xa_air_ra_bs_catch(Tx64, Ta64) ->
    AirCatch = "(func catch_test ((x val) (n i64)) -> (val)\n                       (attrs (effects alloc trap) (caps))\n                       (block entry ((x val) (n i64))\n                         (h.catch.enter (blk hblk))\n                         (= (sh i64) (l.shl (i 1) n))\n                         (= y (call.clo x sh))\n                         (h.catch.exit)\n                         (ret y))\n                       (block hblk () (attrs handler)\n                         (= r (h.cons x x))\n                         (ret r)))",
    AfCatch = al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(AirCatch)))),
    McX64 = xa_air_ra_from_air_fn(AfCatch, Tx64),
    McA64 = xa_air_ra_from_air_fn(AfCatch, Ta64),
    RcX64 = xa_air_ra_allocate(McX64, Tx64),
    RcA64 = xa_air_ra_allocate(McA64, Ta64),
    RcFast = xa_air_ra_allocate_fast(McX64, Tx64),
    CcX64 = xa_air_ra_check_result(McX64, Tx64, RcX64),
    CcA64 = xa_air_ra_check_result(McA64, Ta64, RcA64),
    CcFast = xa_air_ra_check_result(McX64, Tx64, RcFast),
    CatchOk = case al_truthy(al_nth(0, CcX64)) of
        true ->
            case al_truthy(al_nth(0, CcA64)) of
                true ->
                    case al_truthy(al_nth(0, CcFast)) of
                        true ->
                            case al_truthy(xa_air_ra_res_counted_p(RcX64)) of
                                true ->
                                    case (xa_list_len(xa_air_ra_res_saved_roots(RcA64)) =:= 4) of
                                        true ->
                                            case (xa_list_len(xa_air_ra_res_saved_rawsave(RcA64)) =:= 3) of
                                                true ->
                                                    case (xa_list_len(xa_air_ra_res_saved_fpsave(RcA64)) =:= 8) of
                                                        true ->
                                                            xa_air_ra_gc_slot_p(maps:get(0, xa_air_ra_res_loc_map(RcX64), nil));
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
    CatchOk.

%% Bench-suite group 5: raw values live across a non-call safepoint spill to raw slots on x86-64.
% local
xa_air_ra_bs_raw_sp(Tx64, Ta64) ->
    Lvregs = xa_air_list_to_vec(
        [
            xa_air_ra_mk_vreg(0, "a", "val"),
            xa_air_ra_mk_vreg(1, "b", "i64"),
            xa_air_ra_mk_vreg(2, "c", "f64")
        ]
    ),
    Linsts = xa_air_list_to_vec(
        [
            xa_air_ra_mk_minst("h.cons", [xa_air_ra_mk_use(0, any)], [xa_air_ra_mk_def(0, any)], nil, 1),
            xa_air_ra_mk_minst(
                "ret",
                [xa_air_ra_mk_use(0, any), xa_air_ra_mk_use(1, any), xa_air_ra_mk_use(2, fp)],
                nil,
                nil,
                0
            )
        ]
    ),
    RawSpMfn = xa_air_ra_mk_mfn(
        "raw_across_sp",
        Lvregs,
        xa_air_list_to_vec([xa_air_ra_mk_mblk(0, "entry", nil, [0, 1, 2], Linsts, nil, nil)]),
        true,
        nil,
        nil
    ),
    RspX64 = xa_air_ra_allocate(RawSpMfn, Tx64),
    RspA64 = xa_air_ra_allocate(RawSpMfn, Ta64),
    RawSpOk = case al_truthy(al_nth(0, xa_air_ra_check_result(RawSpMfn, Tx64, RspX64))) of
        true ->
            case al_truthy(al_nth(0, xa_air_ra_check_result(RawSpMfn, Ta64, RspA64))) of
                true ->
                    case al_truthy(xa_air_ra_raw_slot_p(maps:get(1, xa_air_ra_res_loc_map(RspX64), nil))) of
                        true ->
                            xa_air_ra_raw_slot_p(maps:get(2, xa_air_ra_res_loc_map(RspX64), nil));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    RawSpOk.

%% Bench-suite group 6: RPO linearization keeps entry first and appends the unreachable block.
% local
xa_air_ra_bs_rpo() ->
    UnrMfn = xa_air_ra_mk_mfn(
        "unreach",
        xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "v0", "val")]),
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk(0, "entry", nil, [0], [xa_air_ra_mk_minst("jump", nil, nil, nil, 0)], [2], nil),
                xa_air_ra_mk_mblk(1, "dead", nil, nil, [xa_air_ra_mk_minst("ret", nil, nil, nil, 0)], nil, nil),
                xa_air_ra_mk_mblk(
                    2,
                    "exit",
                    nil,
                    nil,
                    [xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, any)], nil, nil, 0)],
                    nil,
                    nil
                )
            ]
        ),
        nil,
        nil,
        nil
    ),
    UnrOrd = xa_air_ra_rpo_order(UnrMfn),
    RpoOk = (UnrOrd =:= [0, 2, 1]),
    RpoOk.

%% Bench-suite group 8: l.alloca frame scan offsets plus allocation of the alloca function on both targets.
% local
xa_air_ra_bs_alloca(Tx64, Ta64) ->
    AirAlloca = "(func alloca_test ((n i64)) -> (i64)\n                        (attrs (effects sync) (caps))\n                        (block entry ((n i64))\n                          (= (b0 ptr) (l.alloca (i 24)))\n                          (= (b1 ptr) (l.alloca (i 8)))\n                          (= (a0 i64) (l.ptr.to.i64 b0))\n                          (l.icache.flush a0 n)\n                          (ret a0)))",
    AfAlloca = al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(AirAlloca)))),
    AlScan = xa_air_ra_scan_allocas(AfAlloca),
    AlTot = al_car(AlScan),
    AlM = al_cdr(AlScan),
    MaX64 = xa_air_ra_from_air_fn(AfAlloca, Tx64),
    MaA64 = xa_air_ra_from_air_fn(AfAlloca, Ta64),
    BaX64 = xa_air_ra_bench_run(MaX64, Tx64),
    BaA64 = xa_air_ra_bench_run(MaA64, Ta64),
    AllocaOk = case (AlTot =:= 48) of
        true ->
            case maps:is_key("b0", AlM) of
                true ->
                    case (maps:get("b0", AlM, nil) =:= 0) of
                        true ->
                            case maps:is_key("b1", AlM) of
                                true ->
                                    case (maps:get("b1", AlM, nil) =:= 32) of
                                        true ->
                                            case al_truthy(al_nth(0, BaX64)) of
                                                true ->
                                                    case al_truthy(al_nth(1, BaX64)) of
                                                        true ->
                                                            case al_truthy(al_nth(0, BaA64)) of true -> al_nth(1, BaA64); false -> nil end;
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
    AllocaOk.

%% Bench-suite groups 10 and 12: cold tailcall ordering without call-crossing poisoning, then bitmask liveness
%% parity with general liveness; returns `(tailcall-ok liveness-ok)`.
% local
xa_air_ra_bs_tailcall(Tx64) ->
    AirTcall = "(func tcall_fast ((x i64) (y i64) (cond b1)) -> (i64)\n                       (attrs (effects) (caps))\n                       (block entry ((x i64) (y i64) (cond b1))\n                         (br cond slow fast))\n                       (block slow ()\n                         (tailcall \"rt_slow\" x))\n                       (block fast ()\n                         (= (s i64) (l.add x y))\n                         (ret s)))",
    AfTc = al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(AirTcall)))),
    MtcX64 = xa_air_ra_from_air_fn(AfTc, Tx64),
    RtcX64 = xa_air_ra_allocate(MtcX64, Tx64),
    CtcX64 = xa_air_ra_check_result(MtcX64, Tx64, RtcX64),
    TcOrd = xa_air_ra_res_order(RtcX64),
    TcIvs = xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(RtcX64)),
    TcOk = case al_truthy(al_nth(0, CtcX64)) of
        true ->
            ((TcOrd =:= [0, 2, 1]) andalso
                al_null(xa_air_ra_ivinfo_calls(xa_air_ra_res_ivinfo(RtcX64))) andalso
                al_null(al_at(al_nth(1, TcIvs), 5)));
        false -> nil
    end,
    LivBm = xa_air_ra_liveness(MtcX64, TcOrd, 0),
    LivGen = xa_air_ra_liveness_general(MtcX64, TcOrd, 0),
    LivEqOk = case (al_nth(0, LivBm) =:= al_nth(0, LivGen)) of
        true ->
            case (al_nth(1, LivBm) =:= al_nth(1, LivGen)) of
                true ->
                    case al_truthy(xa_air_ra_liv_multi_ok_p(90)) of
                        true ->
                            xa_air_ra_liv_multi_ok_p(180);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    [TcOk, LivEqOk].

%% Bench-suite group 11: a nogc call-crossing raw int gets a callee-saved root register, and the checker rejects
%% the same plan when the frame is counted.
% local
xa_air_ra_bs_raw_root(Tx64) ->
    NgVregs = xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "a", "i64"), xa_air_ra_mk_vreg(1, "b", "i64")]),
    NgInsts = xa_air_list_to_vec(
        [
            xa_air_ra_mk_minst(
                "call.rt",
                [xa_air_ra_mk_use(0, [fixed, "rdi"])],
                [xa_air_ra_mk_def(0, [fixed, "rax"])],
                xa_air_ra_tgt_all_caller(Tx64),
                2
            ),
            xa_air_ra_mk_minst(
                "l.add",
                [xa_air_ra_mk_use(0, any), xa_air_ra_mk_use(1, any)],
                [xa_air_ra_mk_def(0, any)],
                nil,
                0
            ),
            xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, [fixed, "rax"])], nil, nil, 0)
        ]
    ),
    NgMfn = xa_air_ra_mk_mfn(
        "nogc_raw_root",
        NgVregs,
        xa_air_list_to_vec([xa_air_ra_mk_mblk(0, "entry", nil, [0, 1], NgInsts, nil, nil)]),
        nil,
        nil,
        nil
    ),
    RngX64 = xa_air_ra_allocate(NgMfn, Tx64),
    CngX64 = xa_air_ra_check_result(NgMfn, Tx64, RngX64),
    LocB = maps:get(1, xa_air_ra_res_loc_map(RngX64), nil),
    BadNgRes = al_vec([
        'ra-result',
        full,
        "x86-64",
        xa_air_ra_res_loc_map(RngX64),
        xa_air_ra_res_loc_vec(RngX64),
        true,
        1,
        [al_cons(0, LocB)],
        nil,
        nil,
        0,
        16,
        nil,
        nil,
        nil,
        xa_air_ra_res_order(RngX64),
        xa_air_ra_res_ivinfo(RngX64)
    ]),
    NegRawRoot = xa_air_ra_check_result(NgMfn, Tx64, BadNgRes),
    RawRootOk = case al_truthy(al_nth(0, CngX64)) of
        true ->
            case (not al_truthy(xa_air_ra_res_counted_p(RngX64))) of
                true ->
                    case is_list(LocB) of
                        true ->
                            case al_truthy(xa_air_ra_tgt_is_root_p(Tx64, LocB)) of
                                true ->
                                    case al_truthy(xa_air_ra_in_list_p(LocB, xa_air_ra_res_saved_roots(RngX64))) of
                                        true ->
                                            al_null(al_nth(0, NegRawRoot));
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
    RawRootOk.

%% AArch64 cold-safepoint call fixture (W13-A): a `val`, an `i64` and an `f64` live across one MIR instruction `op`
%% with flags `fl` and clobbers `clobs`, all three consumed after it.
% local
xa_air_ra_bs_csp_a64_mfn(Op, Fl, Clobs) ->
    xa_air_ra_mk_mfn(
        "csp_a64",
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_vreg(0, "v", "val"),
                xa_air_ra_mk_vreg(1, "n", "i64"),
                xa_air_ra_mk_vreg(2, "d", "f64"),
                xa_air_ra_mk_vreg(3, "r", "val"),
                xa_air_ra_mk_vreg(4, "s", "i64")
            ]
        ),
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk(
                    0,
                    "entry",
                    true,
                    [0, 1, 2],
                    xa_air_list_to_vec(
                        [
                            xa_air_ra_mk_minst(Op, nil, [xa_air_ra_mk_def(3, [fixed, "x0"])], Clobs, Fl),
                            xa_air_ra_mk_minst(
                                "l.add",
                                [
                                    xa_air_ra_mk_use(0, any),
                                    xa_air_ra_mk_use(1, any),
                                    xa_air_ra_mk_use(2, any),
                                    xa_air_ra_mk_use(3, any)
                                ],
                                [xa_air_ra_mk_def(4, any)],
                                nil,
                                0
                            ),
                            xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(4, [fixed, "x0"])], nil, nil, 0)
                        ]
                    ),
                    nil,
                    nil
                )
            ]
        ),
        true,
        nil,
        nil
    ).

%% True when the post-RA checker rejects the allocation of the fixture with MIR instruction `op` / `fl` / `clobs`.
% local
xa_air_ra_bs_csp_a64_rej_p(Op, Fl, Clobs, Ta64) ->
    M = xa_air_ra_bs_csp_a64_mfn(Op, Fl, Clobs),
    al_null(al_nth(0, xa_air_ra_check_result(M, Ta64, xa_air_ra_allocate(M, Ta64)))).

%% Bench-suite group (W13-A): an AArch64 cold-safepoint `call` (flags 259, no clobbers) keeps its three crossing values
%% in caller-saved registers with GC (`val`) and raw (`i64`, `f64`) save slots in a counted frame and passes the
%% post-RA checker, which rejects the flag on `call.clo`, on a call without its safepoint bit, on a call with clobbers
%% and a GC save slot in a forged uncounted result.
% local
xa_air_ra_bs_csp_a64(Ta64) ->
    Mfn = xa_air_ra_bs_csp_a64_mfn("call", 259, nil),
    Res = xa_air_ra_allocate(Mfn, Ta64),
    Plan = xa_air_ra_res_save_plan(Res),
    Ents = case (is_list(Plan) andalso Plan =/= []) of
        true -> al_cdr(al_car(Plan));
        false -> nil
    end,
    case al_truthy(al_nth(0, xa_air_ra_check_result(Mfn, Ta64, Res))) of
        true ->
            case al_truthy(xa_air_ra_res_counted_p(Res)) of
                true ->
                    case (xa_list_len(Ents) =:= 3) of
                        true ->
                            case al_truthy(xa_air_ra_chk_ents_have_gc_p(Ents)) of
                                true ->
                                    case al_truthy(xa_air_ra_bs_csp_a64_rej_p("call.clo", 259, nil, Ta64)) of
                                        true ->
                                            case al_truthy(xa_air_ra_bs_csp_a64_rej_p("call", 258, nil, Ta64)) of
                                                true ->
                                                    case al_truthy(xa_air_ra_bs_csp_a64_rej_p("call", 259, ["x0"], Ta64)) of
                                                        true ->
                                                            al_null(al_nth(0, xa_air_ra_check_result(Mfn, Ta64, xa_air_ra_t_res_with(Res, 5, nil))));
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

%% Bench-suite group 13: cold-safepoint plan checker accepts real plans and rejects forged raw-save plans; a nogc cold
%% safepoint (flag 256 alone) keeps its frame uncounted, and a GC-capable one (flag 257) needs a counted frame.
% local
xa_air_ra_bs_csp(Tx64) ->
    CsMfn = xa_air_ra_mk_mfn(
        "csp_neg",
        xa_air_list_to_vec([xa_air_ra_mk_vreg(0, "x", "i64"), xa_air_ra_mk_vreg(1, "p", "ptr")]),
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk(
                    0,
                    "entry",
                    nil,
                    [0],
                    xa_air_list_to_vec(
                        [
                            xa_air_ra_mk_minst("l.alloc", nil, [xa_air_ra_mk_def(1, any)], ["rax", "rcx"], 257),
                            xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, any)], nil, nil, 0)
                        ]
                    ),
                    nil,
                    nil
                )
            ]
        ),
        true,
        nil,
        nil
    ),
    CsRes = xa_air_ra_allocate(CsMfn, Tx64),
    CsReg = maps:get(0, xa_air_ra_res_loc_map(CsRes), nil),
    CsBad = xa_air_ra_t_res_with(
        xa_air_ra_t_res_with(CsRes, 10, 0),
        17,
        [[2 | [[CsReg, ['raw-slot', -5], 'raw-int']]]]
    ),
    BsMfn = xa_air_ra_bs_csp_bare_mfn(256),
    BsRes = xa_air_ra_allocate(BsMfn, Tx64),
    BsBad = al_vec([
        'ra-result',
        full,
        "x86-64",
        al_put(al_put(al_put(#{}, 0, ['raw-slot', 0]), 1, "rbx"), 2, "rax"),
        al_vec([['raw-slot', 0], "rbx", "rax"]),
        nil,
        0,
        ["rbx"],
        nil,
        nil,
        16,
        16,
        nil,
        nil,
        nil,
        [0],
        xa_air_ra_build_intervals_core(BsMfn, [0], al_vec([nil]), al_vec([nil]), true),
        nil
    ]),
    CspOk = case al_truthy(al_nth(0, xa_air_ra_check_result(CsMfn, Tx64, CsRes))) of
        true ->
            case is_list(CsReg) of
                true ->
                    case al_null(al_nth(0, xa_air_ra_check_result(CsMfn, Tx64, CsBad))) of
                        true ->
                            case al_truthy(al_nth(0, xa_air_ra_check_result(BsMfn, Tx64, BsRes))) of
                                true ->
                                    case (not al_truthy(xa_air_ra_res_counted_p(BsRes))) of
                                        true ->
                                            case al_truthy(al_nth(0, xa_air_ra_check_result(BsMfn, Tx64, BsBad))) of
                                                true ->
                                                    case al_null(al_nth(0, xa_air_ra_check_result(xa_air_ra_bs_csp_bare_mfn(257), Tx64, BsBad))) of
                                                        true ->
                                                            case al_truthy(xa_air_ra_bs_csp_uncounted_p(xa_air_ra_bs_csp_press_mfn(16, nil), xa_air_ra_target_x64_nhr())) of
                                                                true ->
                                                                    xa_air_ra_bs_csp_uncounted_p(xa_air_ra_bs_csp_press_mfn(16, true), xa_air_ra_target_x64_nhr());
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
    CspOk.

%% One-block function `v`, `n` live across an `l.alloc` cold safepoint with MIR flags `fl` and slot 4 clear.
% local
xa_air_ra_bs_csp_bare_mfn(Fl) ->
    xa_air_ra_mk_mfn(
        "csp_bare",
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_vreg(0, "v", "val"),
                xa_air_ra_mk_vreg(1, "n", "i64"),
                xa_air_ra_mk_vreg(2, "p", "ptr")
            ]
        ),
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk(
                    0,
                    "entry",
                    nil,
                    [0, 1],
                    xa_air_list_to_vec(
                        [
                            xa_air_ra_mk_minst("l.alloc", nil, [xa_air_ra_mk_def(2, any)], ["rax", "rcx"], Fl),
                            xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(0, any), xa_air_ra_mk_use(1, any)], nil, nil, 0)
                        ]
                    ),
                    nil,
                    nil
                )
            ]
        ),
        nil,
        nil,
        nil
    ).

%% Vals `v0..v{n-1}` defined in order, then a nogc cold-block call (MIR flags 258) they all cross before `ret` reads
%% them; `two-p` puts the `ret` in a second block. With more vals than GPRs some spill.
% local
xa_air_ra_bs_csp_press_mfn(N, TwoP) ->
    Defs = xa_air_ra_bs_csp_insts(0, N, def, nil),
    Csp = xa_air_ra_mk_minst("call.rt", nil, nil, nil, 258),
    Ret = xa_air_ra_mk_minst("ret", xa_air_ra_bs_csp_insts(0, N, use, nil), nil, nil, 0),
    xa_air_ra_mk_mfn(
        "csp_press",
        xa_air_list_to_vec(xa_air_ra_bs_csp_insts(0, N, vreg, nil)),
        xa_air_list_to_vec(
            case al_truthy(TwoP) of
                true ->
                    [
                        xa_air_ra_mk_mblk(
                            0,
                            "entry",
                            nil,
                            nil,
                            xa_air_list_to_vec(xa_append_fast(Defs, [Csp, xa_air_ra_mk_minst("jump", nil, nil, nil, 0)])),
                            [1],
                            nil
                        ),
                        xa_air_ra_mk_mblk(1, "exit", nil, nil, xa_air_list_to_vec([Ret]), nil, nil)
                    ];
                false ->
                    [
                        xa_air_ra_mk_mblk(
                            0,
                            "entry",
                            nil,
                            nil,
                            xa_air_list_to_vec(xa_append_fast(Defs, [Csp, Ret])),
                            nil,
                            nil
                        )
                    ]
            end
        ),
        nil,
        nil,
        nil
    ).

%% Per val `i` in [i, n): its vreg, defining `h.const` or use operand (`kind` `'vreg`, `'def` or `'use`), in order.
% local
xa_air_ra_bs_csp_insts(I, N, Kind, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            xa_air_ra_bs_csp_insts(
                al_wrap((I + 1)),
                N,
                Kind,
                al_cons(case (Kind =:= vreg) of
                    true -> xa_air_ra_mk_vreg(I, ("v" ++ al_str(I)), "val");
                    false -> case (Kind =:= def) of
                        true -> xa_air_ra_mk_minst("h.const", nil, [xa_air_ra_mk_def(I, any)], nil, 0);
                        false -> xa_air_ra_mk_use(I, any)
                    end
                end, Acc)
            )
    end.

%% Both allocators keep `mfn` (nogc cold safepoints only) uncounted with no GC slot although vals spill, so the x86-64
%% no-heap-regs target may keep `r12`/`r13` (a counted frame would need them pinned), and the checker accepts both.
% local
xa_air_ra_bs_csp_uncounted_p(Mfn, Tgt) ->
    Full = xa_air_ra_allocate(Mfn, Tgt),
    Fast = xa_air_ra_allocate_fast(Mfn, Tgt),
    case (not al_truthy(xa_air_ra_res_counted_p(Full))) of
        true ->
            case (xa_air_ra_res_n_gc_slots(Full) =:= 0) of
                true ->
                    case al_truthy(xa_air_ra_bs_csp_raw_val_p(0, al_len(al_at(Mfn, 2)), xa_air_ra_res_loc_map(Full))) of
                        true ->
                            case al_truthy(al_nth(0, xa_air_ra_check_result(Mfn, Tgt, Full))) of
                                true ->
                                    case (not al_truthy(xa_air_ra_res_counted_p(Fast))) of
                                        true ->
                                            case (xa_air_ra_res_n_gc_slots(Fast) =:= 0) of
                                                true ->
                                                    al_nth(0, xa_air_ra_check_result(Mfn, Tgt, Fast));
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

%% True when some vreg in [i, n) has a raw stack slot in `loc-map` (the pressure spilled a val).
% local
xa_air_ra_bs_csp_raw_val_p(I, N, LocMap) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(xa_air_ra_raw_slot_p(maps:get(I, LocMap, nil))) of
            true -> true;
            false -> xa_air_ra_bs_csp_raw_val_p(al_wrap((I + 1)), N, LocMap)
        end
    end.

%% Bench-suite fast-RA arena-exit scrubbing fixture (cold sibling laid out last); returns
%% `(ok check-x64 check-a64)`.
% local
xa_air_ra_bs_fast_ae(Tx64, Ta64) ->
    FastAeMfn = xa_air_ra_mk_mfn(
        "fast_ae_cold",
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_vreg(0, "a", "val"),
                xa_air_ra_mk_vreg(1, "b", "val"),
                xa_air_ra_mk_vreg(2, "r", "val")
            ]
        ),
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk(
                    0,
                    "entry",
                    nil,
                    nil,
                    xa_air_list_to_vec(
                        [
                            xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
                            xa_air_ra_mk_minst("l.alloc", nil, [xa_air_ra_mk_def(0, any)], nil, 257),
                            xa_air_ra_mk_minst("l.alloc", nil, [xa_air_ra_mk_def(1, any)], nil, 257),
                            xa_air_ra_mk_minst("br", [xa_air_ra_mk_use(0, any)], nil, nil, 0)
                        ]
                    ),
                    [1, 2],
                    nil
                ),
                xa_air_ra_mk_mblk(
                    1,
                    "mid",
                    nil,
                    nil,
                    xa_air_list_to_vec(
                        [
                            xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(0, any)], [xa_air_ra_mk_def(2, any)], nil, 33),
                            xa_air_ra_mk_minst("jmp", nil, nil, nil, 0)
                        ]
                    ),
                    [3],
                    nil
                ),
                xa_air_ra_mk_mblk(
                    2,
                    "cold",
                    true,
                    nil,
                    xa_air_list_to_vec([xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(1, any)], nil, nil, 0)]),
                    nil,
                    nil
                ),
                xa_air_ra_mk_mblk(
                    3,
                    "exit",
                    nil,
                    nil,
                    xa_air_list_to_vec([xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(2, any)], nil, nil, 0)]),
                    nil,
                    nil
                )
            ]
        ),
        true,
        nil,
        nil
    ),
    FastAeX64 = xa_air_ra_allocate_fast(FastAeMfn, Tx64),
    FastAeA64 = xa_air_ra_allocate_fast(FastAeMfn, Ta64),
    FastAeChkX64 = xa_air_ra_check_result(FastAeMfn, Tx64, FastAeX64),
    FastAeChkA64 = xa_air_ra_check_result(FastAeMfn, Ta64, FastAeA64),
    FastAeIv = xa_air_ra_res_ivinfo(FastAeX64),
    FastAeLinPlan = xa_air_ra_build_scrub_plan(
        xa_air_ra_ivinfo_arena_exits(FastAeIv),
        xa_air_ra_ivinfo_ivs(FastAeIv),
        xa_air_ra_res_loc_map(FastAeX64),
        Tx64,
        nil
    ),
    FastAeB0Plan = xa_air_ra_build_scrub_plan_fast(
        xa_air_ra_ivinfo_arena_exits(FastAeIv),
        al_at(FastAeMfn, 3),
        xa_air_ra_res_order(FastAeX64),
        xa_air_ra_ivinfo_blk_spans(FastAeIv),
        xa_air_ra_ivinfo_ivs(FastAeIv),
        xa_air_ra_res_loc_map(FastAeX64),
        Tx64,
        0,
        0,
        nil
    ),
    FastAeOk = case (xa_air_ra_res_order(FastAeX64) =:= [0, 1, 3, 2]) of
        true ->
            case (xa_air_ra_res_order(FastAeA64) =:= [0, 1, 3, 2]) of
                true ->
                    case al_truthy(al_nth(0, FastAeChkX64)) of
                        true ->
                            case al_truthy(al_nth(0, FastAeChkA64)) of
                                true ->
                                    ((FastAeB0Plan =:= FastAeLinPlan) andalso
                                        (not (xa_air_ra_res_scrub_plan(FastAeX64) =:= FastAeLinPlan)));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    [FastAeOk, FastAeChkX64, FastAeChkA64].

%% Bench-suite arena-CFG catch-handler snapshot fixture: the handler gets the outer region stack and the outer exit
%% scrubs the dead outer-arena value on both allocators and targets.
% local
xa_air_ra_bs_catch_arena_snap(Tx64, Ta64) ->
    CeArMfn = xa_air_ra_mk_mfn(
        "catch_arena_snap",
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_vreg(0, "d0", "val"),
                xa_air_ra_mk_vreg(1, "in_r", "val"),
                xa_air_ra_mk_vreg(2, "out_r", "val")
            ]
        ),
        xa_air_list_to_vec(
            [
                xa_air_ra_mk_mblk_hn(
                    0,
                    "entry",
                    nil,
                    nil,
                    nil,
                    [
                        xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
                        xa_air_ra_mk_minst("l.alloc", nil, [xa_air_ra_mk_def(0, any)], nil, 257),
                        xa_air_ra_mk_minst("h.catch.enter", nil, nil, nil, 65),
                        xa_air_ra_mk_minst("h.arena.enter", nil, nil, nil, 16),
                        xa_air_ra_mk_minst("jump", nil, nil, nil, 0)
                    ],
                    [1, 4],
                    [1],
                    nil,
                    [al_cons(2, 4)]
                ),
                xa_air_ra_mk_mblk_hn(
                    1,
                    "inner_a",
                    nil,
                    nil,
                    nil,
                    [xa_air_ra_mk_minst("call", nil, nil, nil, 3), xa_air_ra_mk_minst("jump", nil, nil, nil, 0)],
                    [2, 4],
                    [2],
                    nil,
                    nil
                ),
                xa_air_ra_mk_mblk_hn(
                    2,
                    "inner_b",
                    nil,
                    nil,
                    nil,
                    [
                        xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(0, any)], [xa_air_ra_mk_def(1, any)], nil, 33),
                        xa_air_ra_mk_minst("h.catch.exit", nil, nil, nil, 129),
                        xa_air_ra_mk_minst("jump", nil, nil, nil, 0)
                    ],
                    [3],
                    [3],
                    nil,
                    nil
                ),
                xa_air_ra_mk_mblk_hn(
                    3,
                    "join_exit",
                    nil,
                    nil,
                    nil,
                    [
                        xa_air_ra_mk_minst("h.arena.exit", [xa_air_ra_mk_use(1, any)], [xa_air_ra_mk_def(2, any)], nil, 33),
                        xa_air_ra_mk_minst("ret", [xa_air_ra_mk_use(2, any)], nil, nil, 0)
                    ],
                    nil,
                    nil,
                    nil,
                    nil
                ),
                xa_air_ra_mk_mblk_hn(
                    4,
                    "catch_h",
                    true,
                    true,
                    nil,
                    [xa_air_ra_mk_minst("jump", nil, nil, nil, 0)],
                    [3],
                    [3],
                    nil,
                    nil
                )
            ]
        ),
        true,
        true,
        nil
    ),
    CeArCfg = xa_air_ra_compute_arena_cfg(xa_air_ra_mfn_blks(CeArMfn), xa_air_ra_lin_order(CeArMfn)),
    CeArX64 = xa_air_ra_allocate(CeArMfn, Tx64),
    CeArA64 = xa_air_ra_allocate(CeArMfn, Ta64),
    CeArFx64 = xa_air_ra_allocate_fast(CeArMfn, Tx64),
    CeArFa64 = xa_air_ra_allocate_fast(CeArMfn, Ta64),
    CeArOk = case (maps:get(4, al_cdr(CeArCfg), nil) =:= [1]) of
        true ->
            case (maps:get(3, al_cdr(CeArCfg), nil) =:= [1]) of
                true ->
                    case al_truthy(al_nth(0, xa_air_ra_check_result(CeArMfn, Tx64, CeArX64))) of
                        true ->
                            case al_truthy(al_nth(0, xa_air_ra_check_result(CeArMfn, Ta64, CeArA64))) of
                                true ->
                                    case al_truthy(al_nth(0, xa_air_ra_check_result(CeArMfn, Tx64, CeArFx64))) of
                                        true ->
                                            case al_truthy(al_nth(0, xa_air_ra_check_result(CeArMfn, Ta64, CeArFa64))) of
                                                true ->
                                                    case al_truthy(xa_air_ra_in_list_p(
                                                        maps:get(0, xa_air_ra_res_loc_map(CeArX64), nil),
                                                        al_nth(1, al_nth(1, xa_air_ra_res_scrub_plan(CeArX64)))
                                                    )) of
                                                        true ->
                                                            xa_air_ra_in_list_p(
                                                                maps:get(0, xa_air_ra_res_loc_map(CeArA64), nil),
                                                                al_nth(1, al_nth(1, xa_air_ra_res_scrub_plan(CeArA64)))
                                                            );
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
    CeArOk.

%% AIR-L fixture for the remat group: six fixnum, a nil and a negative constant all live across two calls.
xa_air_ra_bs_remat_src() ->
    ("(func rm_hp ((x val)) -> (val) (attrs (effects read write alloc move hp trap div)) (block entry ((x val)) " ++ "(= (c1 val) (h.const (i 101)) (facts fix)) (= (c2 val) (h.const (i 102)) (facts fix)) " ++ "(= (c3 val) (h.const (i 103)) (facts fix)) (= (c4 val) (h.const (i 104)) (facts fix)) " ++ "(= (c5 val) (h.const (i 105)) (facts fix)) (= (c6 val) (h.const (i 106)) (facts fix)) " ++ "(= (c7 val) (h.const nil)) (= (c8 val) (h.const (i -7))) " ++ "(= (r1 val) (call g x)) (= (r2 val) (call g r1)) " ++ "(= (s1 val) (call g6 c1 c2 c3 c4 c5 c6)) (= (s2 val) (call g6 c7 c8 c1 c2 c3 r2)) " ++ "(= (s3 val) (call g6 c4 c5 c6 c7 c8 s1)) (= (s4 val) (call g6 s2 s3 c1 c2 c3 c4)) (ret s4)))").

%% One target's remat check: the chosen allocation is the split function, its frame is strictly smaller than the
%% spilling allocation's, the post-RA checker accepts it, and no surviving `h.const` vreg lives in a stack slot.
xa_air_ra_bs_remat_ok_p(AirFn, Mir0, Rm, Target) ->
    Ra0 = xa_air_ra_allocate(al_nth(0, Mir0), Target),
    Fn1 = al_nth(0, Rm),
    Mfn1 = al_nth(0, al_nth(1, Rm)),
    Ra1 = al_nth(2, Rm),
    Sc = xa_air_ra_remat_scan_blks(
        xa_air_fn_blocks(Fn1),
        0,
        al_len(xa_air_fn_blocks(Fn1)),
        xa_air_ra_tgt_name(Target),
        #{},
        #{}
    ),
    Left = xa_air_ra_remat_spilled(
        al_at(Mfn1, 2),
        0,
        al_len(al_at(Mfn1, 2)),
        xa_air_ra_res_loc_map(Ra1),
        al_nth(0, Sc),
        #{},
        #{}
    ),
    ((not (Fn1 =:= AirFn)) andalso
        (xa_air_ra_res_total_frame_bytes(Ra1) < xa_air_ra_res_total_frame_bytes(Ra0)) andalso
        (xa_air_ra_res_n_gc_slots(Ra1) < xa_air_ra_res_n_gc_slots(Ra0)) andalso
        (not al_null(al_car(xa_air_ra_check_result(Mfn1, Target, Ra1)))) andalso
        (al_len(Left) =:= 0)).

%% AIR-L fixture whose six constants cross calls only in an intermediate block, so the pre-allocation split leaves
%% them and the allocator's spills drive the rematerializing retry.
xa_air_ra_bs_remat_src2() ->
    ("(func rm_mid ((x val)) -> (val) (attrs (effects read write alloc move hp trap div)) (block entry ((x val)) " ++ "(= (c1 val) (h.const (i 11)) (facts fix)) (= (c2 val) (h.const (i 12)) (facts fix)) " ++ "(= (c3 val) (h.const (i 13)) (facts fix)) (= (c4 val) (h.const (i 14)) (facts fix)) " ++ "(= (c5 val) (h.const nil)) (= (c6 val) (h.const (i -3))) (jump (mid))) " ++ "(block mid () (= (r1 val) (call g x)) (= (r2 val) (call g r1)) (jump (use r2))) " ++ "(block use ((p val)) (= (s1 val) (call g6 c1 c2 c3 c4 c5 c6)) (= (s2 val) (call g2 p s1)) (ret s2)))").

%% The backends' rematerializing allocation (xa-be-x64-ra-remat / xa-be-a64-ra-remat) over the generic AIR -> MIR
%% bridge: pre-allocation split, allocation, then one spill-driven retry kept when the frame is no larger.
xa_air_ra_bs_remat_run(AirFn0, Target) ->
    AirFn = xa_air_ra_remat_presplit(AirFn0, Target),
    Mfn0 = xa_air_ra_from_air_fn(AirFn, Target),
    Ra0 = xa_air_ra_allocate(Mfn0, Target),
    Fn1 = xa_air_ra_remat_fn(AirFn, Mfn0, Ra0, Target),
    case (Fn1 =:= nil orelse Fn1 =:= []) of
        true -> [AirFn, [Mfn0], Ra0];
        false ->
            Mfn1 = xa_air_ra_from_air_fn(Fn1, Target),
            Ra1 = xa_air_ra_allocate(Mfn1, Target),
            case al_truthy(xa_air_ra_remat_better_p(Ra0, Ra1)) of
                true -> [Fn1, [Mfn1], Ra1];
                false -> [AirFn, [Mfn0], Ra0]
            end
    end.

%% Bench-suite group: constants live across calls on x86-64 and AArch64 are rematerialized at their uses, by the
%% pre-allocation split (fixture 1) and by the spill-driven retry (fixture 2), removing GC slots with a clean post-RA
%% check.
xa_air_ra_bs_remat(Tx64, Ta64) ->
    F1 = al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(xa_air_ra_bs_remat_src())))),
    F2 = al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(xa_air_ra_bs_remat_src2())))),
    case al_truthy(xa_air_ra_bs_remat_ok_p(
        F1,
        [xa_air_ra_from_air_fn(F1, Tx64)],
        xa_air_ra_bs_remat_run(F1, Tx64),
        Tx64
    )) of
        true ->
            case al_truthy(xa_air_ra_bs_remat_ok_p(
                F1,
                [xa_air_ra_from_air_fn(F1, Ta64)],
                xa_air_ra_bs_remat_run(F1, Ta64),
                Ta64
            )) of
                true ->
                    case (xa_air_ra_remat_presplit(F2, Tx64) =:= F2) of
                        true ->
                            case (xa_air_ra_remat_presplit(F2, Ta64) =:= F2) of
                                true ->
                                    case al_truthy(xa_air_ra_bs_remat_ok_p(
                                        F2,
                                        [xa_air_ra_from_air_fn(F2, Tx64)],
                                        xa_air_ra_bs_remat_run(F2, Tx64),
                                        Tx64
                                    )) of
                                        true ->
                                            xa_air_ra_bs_remat_ok_p(
                                                F2,
                                                [xa_air_ra_from_air_fn(F2, Ta64)],
                                                xa_air_ra_bs_remat_run(F2, Ta64),
                                                Ta64
                                            );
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

%% Self-test and benchmark suite covering parallel copies, AIR bridging, nested arenas, catch handlers, raw safepoints, RPO, allocas, tailcalls, copy chains, and 100-block stress.
xa_air_ra_bench_suite() ->
    Tx64 = xa_air_ra_target_x64(),
    Ta64 = xa_air_ra_target_a64(),
    Pcs = xa_air_ra_bs_parcopy(),
    Pc1 = al_nth(0, Pcs),
    Pc2 = al_nth(1, Pcs),
    Pc3 = al_nth(2, Pcs),
    PcA64SimdFpOk = al_nth(3, Pcs),
    PcErrTmp = al_nth(4, Pcs),
    PcErrDup = al_nth(5, Pcs),
    Bridge = xa_air_ra_bs_air_bridge(Tx64, Ta64),
    BAirX64 = al_nth(0, Bridge),
    BAirA64 = al_nth(1, Bridge),
    NegChk = al_nth(2, Bridge),
    ArenaNestedOk = xa_air_ra_bs_arena_nested(Tx64),
    ArenaHandlerOk = xa_air_ra_bs_arena_handler(Tx64, Ta64),
    ArenaEdgeOk = xa_air_ra_bs_arena_edge(Tx64, Ta64),
    CatchOk = xa_air_ra_bs_catch(Tx64, Ta64),
    RawSpOk = xa_air_ra_bs_raw_sp(Tx64, Ta64),
    RpoOk = xa_air_ra_bs_rpo(),
    AllocaOk = xa_air_ra_bs_alloca(Tx64, Ta64),
    Stress = xa_air_ra_gen_stress_mfn(100, 10),
    BStressX64 = xa_air_ra_bench_run(Stress, Tx64),
    BStressA64 = xa_air_ra_bench_run(Stress, Ta64),
    Tcl = xa_air_ra_bs_tailcall(Tx64),
    TcOk = al_nth(0, Tcl),
    LivEqOk = al_nth(1, Tcl),
    RawRootOk = xa_air_ra_bs_raw_root(Tx64),
    CspOk = xa_air_ra_bs_csp(Tx64),
    CspA64Ok = xa_air_ra_bs_csp_a64(Ta64),
    CcChainOk = case al_truthy(xa_air_ra_ccd_test_p()) of
        true ->
            case al_truthy(xa_air_ra_cc_chain_ok_p(64, Tx64)) of
                true ->
                    case al_truthy(xa_air_ra_cc_chain_ok_p(65, Tx64)) of
                        true ->
                            case al_truthy(xa_air_ra_cc_chain_ok_p(64, Ta64)) of
                                true ->
                                    xa_air_ra_cc_chain_ok_p(65, Ta64);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Fae = xa_air_ra_bs_fast_ae(Tx64, Ta64),
    FastAeOk = al_nth(0, Fae),
    FastAeChkX64 = al_nth(1, Fae),
    FastAeChkA64 = al_nth(2, Fae),
    CeArOk = xa_air_ra_bs_catch_arena_snap(Tx64, Ta64),
    RematOk = xa_air_ra_bs_remat(Tx64, Ta64),
    RematF64Ok = xa_air_ra_bs_remat_f64(Tx64, Ta64),
    LoopCoOk = xa_air_ra_bs_loop_coalesce(Tx64, Ta64),
    [
        case al_truthy(Pc1) of
            true ->
                case al_truthy(Pc2) of
                    true ->
                        case al_truthy(Pc3) of
                            true ->
                                case al_truthy(PcA64SimdFpOk) of
                                    true ->
                                        case al_truthy(PcErrTmp) of
                                            true ->
                                                case al_truthy(PcErrDup) of
                                                    true ->
                                                        case al_truthy(al_nth(0, BAirX64)) of
                                                            true ->
                                                                case al_truthy(al_nth(1, BAirX64)) of
                                                                    true ->
                                                                        case al_truthy(al_nth(0, BAirA64)) of
                                                                            true ->
                                                                                case al_truthy(al_nth(1, BAirA64)) of
                                                                                    true ->
                                                                                        case al_truthy(ArenaNestedOk) of
                                                                                            true ->
                                                                                                case al_truthy(ArenaHandlerOk) of
                                                                                                    true ->
                                                                                                        case al_truthy(ArenaEdgeOk) of
                                                                                                            true ->
                                                                                                                case al_truthy(CatchOk) of
                                                                                                                    true ->
                                                                                                                        case al_truthy(RawSpOk) of
                                                                                                                            true ->
                                                                                                                                case al_truthy(RpoOk) of
                                                                                                                                    true ->
                                                                                                                                        case al_truthy(AllocaOk) of
                                                                                                                                            true ->
                                                                                                                                                case al_truthy(TcOk) of
                                                                                                                                                    true ->
                                                                                                                                                        case al_truthy(RawRootOk) of
                                                                                                                                                            true ->
                                                                                                                                                                case al_truthy(LivEqOk) of
                                                                                                                                                                    true ->
                                                                                                                                                                        case al_truthy(CspOk) of
                                                                                                                                                                            true ->
                                                                                                                                                                                case al_truthy(CspA64Ok) of
                                                                                                                                                                                    true ->
                                                                                                                                                                                        case al_truthy(CcChainOk) of
                                                                                                                                                                                            true ->
                                                                                                                                                                                                case al_truthy(FastAeOk) of
                                                                                                                                                                                                    true ->
                                                                                                                                                                                                        case al_truthy(CeArOk) of
                                                                                                                                                                                                            true ->
                                                                                                                                                                                                                case al_truthy(RematOk) of
                                                                                                                                                                                                                    true ->
                                                                                                                                                                                                                        case al_truthy(RematF64Ok) of
                                                                                                                                                                                                                            true ->
                                                                                                                                                                                                                                case al_truthy(LoopCoOk) of
                                                                                                                                                                                                                                    true ->
                                                                                                                                                                                                                                        case al_truthy(xa_air_ra_spill_homes_test()) of
                                                                                                                                                                                                                                            true ->
                                                                                                                                                                                                                                                case al_truthy(xa_air_ra_compact_crossing_test(Tx64)) of
                                                                                                                                                                                                                                                    true ->
                                                                                                                                                                                                                                                        case al_truthy(xa_air_ra_compact_crossing_test(Ta64)) of
                                                                                                                                                                                                                                                            true ->
                                                                                                                                                                                                                                                                case al_null(al_nth(0, NegChk)) of
                                                                                                                                                                                                                                                                    true ->
                                                                                                                                                                                                                                                                        case al_truthy(al_nth(0, BStressX64)) of
                                                                                                                                                                                                                                                                            true ->
                                                                                                                                                                                                                                                                                case al_truthy(al_nth(1, BStressX64)) of
                                                                                                                                                                                                                                                                                    true ->
                                                                                                                                                                                                                                                                                        case al_truthy(al_nth(0, BStressA64)) of true -> al_nth(1, BStressA64); false -> nil end;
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
                                end;
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end,
        [parcopy, Pc1, Pc2, Pc3, PcA64SimdFpOk, PcErrTmp, PcErrDup],
        ['air-x64', al_nth(0, BAirX64), al_nth(1, BAirX64), al_nth(4, BAirX64)],
        ['air-a64', al_nth(0, BAirA64), al_nth(1, BAirA64), al_nth(4, BAirA64)],
        ['nested-arena', ArenaNestedOk],
        ['arena-handler', ArenaHandlerOk],
        ['arena-edge', ArenaEdgeOk],
        ['catch', CatchOk],
        ['raw-sp', RawSpOk],
        [rpo, RpoOk],
        [alloca, AllocaOk],
        ['tailcall-rpo', TcOk],
        ['raw-root', RawRootOk],
        ['liv-bm-eq', LivEqOk],
        ['cc-chain', CcChainOk],
        ['fast-ae', FastAeOk, FastAeChkX64, FastAeChkA64],
        ['catch-arena-snap', CeArOk],
        [remat, RematOk],
        ['remat-f64', RematF64Ok],
        ['loop-coalesce', LoopCoOk],
        ['csp-a64', CspA64Ok],
        ['neg-caught', al_null(al_nth(0, NegChk))],
        ['stress-x64', BStressX64],
        ['stress-a64', BStressA64]
    ].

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

