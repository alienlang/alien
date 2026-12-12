% [Alien pure view (erlang) | 63 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_be_a64_parcopy_mixed_selftest/0, xa_be_a64_cmp0_tst_case/1, xa_be_a64_shcmp_reuse_selftest/0, xa_be_a64_cmp0_tst_selftest/0, xa_be_a64_r11_nil_bump/3, xa_be_a64_r11_nil_mark/3, xa_be_a64_r11_nil_walk/4, xa_be_a64_r11_nil_once_p/3, xa_be_a64_r11_nil_exact_p/2, xa_be_a64_r11_nil_sweep/2, xa_be_a64_r11_nops/2, xa_be_a64_r11_select_edge_p/0, xa_be_a64_r11_rotate_edge_p/0, xa_be_a64_r11_addr_edge_p/0, xa_be_a64_r11_reload_edge_p/0, xa_be_a64_r11_peep_edge_selftest/0, xa_be_a64_r6_codegen_selftest/0, xa_be_a64_pad_reloads_roots_scan/2, xa_be_a64_pad_reloads_roots_p/2, xa_be_a64_r12_selftest/0, xa_be_a64_ccsw_ec_clobber_selftest/0, xa_be_a64_selftest/0, xa_be_a64_raw_mv_peep_selftest/0, xa_be_a64_rotate_selftest/0, xa_be_a64_mmio_selftest/0, xa_be_a64_w13a_fn_src/3, xa_be_a64_w13a_fn/3, xa_be_a64_w13a_op_flags/3, xa_be_a64_w13a_op_flags_insts/3, xa_be_a64_w13a_call_flags/3, xa_be_a64_w13a_csp_is_p/4, xa_be_a64_w13a_mir_checks/0, xa_be_a64_w13a_compile/2, xa_be_a64_w13a_emit_checks/0, xa_be_a64_w13a_ev_fixture/0, xa_be_a64_w13a_ev_checks/0, xa_be_a64_w13a_csp_selftest/0, xa_be_a64_w256_selftest/0, xa_be_a64_scalar_dens_selftest/0, xa_be_a64_opt_codegen_selftest/0]).

%% Regression: GPR moves to or from the 16-byte FP parcopy temps (`mem-16tmp`/`mem-simd`) lower to 8-byte `ldur`/`stur`
%% instead of being dropped, so mixed GPR/FP cycles closed through shared raw slots deliver every value.
xa_be_a64_parcopy_mixed_selftest() ->
    Fr = al_vec([
        'a64-frame',
        nil,
        nil,
        0,
        0,
        0,
        0,
        nil,
        nil,
        nil,
        nil,
        al_put(al_put(#{}, 0, -96), 1, -104),
        -32,
        -48,
        -64,
        -80,
        112,
        #{},
        nil,
        #{},
        nil,
        nil,
        nil,
        nil,
        nil,
        #{}
    ]),
    S0 = [nil, nil, nil],
    C1 = [["d3" | ['raw-slot', 0]], al_cons(['raw-slot', 0], "x5"), al_cons("x5", "d3")],
    C2 = [["x5" | ['raw-slot', 0]], al_cons(['raw-slot', 0], "d3"), al_cons("d3", "x5")],
    C3 = [
        ["x5" | ['raw-slot', 1]],
        al_cons(['raw-slot', 1], "d2"),
        ["d2" | ['raw-slot', 0]],
        al_cons(['raw-slot', 0], "x5"),
        al_cons("x6", "x7"),
        al_cons("x7", "x6")
    ],
    case (al_car(xa_be_a64_mov_xloc(al_cons(gpr, 5), al_cons('mem-16tmp', -32), Fr, S0)) =:= [['ldur-x', 5, 29, -32]]) of
        true ->
            case (al_car(xa_be_a64_mov_xloc(al_cons('mem-16tmp', -48), al_cons(gpr, 6), Fr, S0)) =:= [['stur-x', 6, 29, -48]]) of
                true ->
                    case (al_car(xa_be_a64_mov_xloc(al_cons(gpr, 7), al_cons('mem-simd', -64), Fr, S0)) =:= [['ldur-x', 7, 29, -64]]) of
                        true ->
                            case (al_car(xa_be_a64_mov_xloc(al_cons('mem-simd', -80), al_cons(gpr, 8), Fr, S0)) =:= [['stur-x', 8, 29, -80]]) of
                                true ->
                                    case al_truthy(xa_be_a64_pcmix_run(C1, Fr)) of
                                        true ->
                                            case al_truthy(xa_be_a64_pcmix_run(C2, Fr)) of
                                                true ->
                                                    xa_be_a64_pcmix_run(C3, Fr);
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

%% Peephole a single `and-bm x9, x10, #1; cmp x9, #0` test followed by `tail` (and a `.Lc0` flag-dead exit).
xa_be_a64_cmp0_tst_case(Tail) ->
    xa_be_a64_peephole(([[lbl, "cmp0_fn"], ['and-bm', 9, 10, 0, 0], ['cmp-i', 9, 0]] ++ Tail)).

%% Regression: the forward pass drops label 34's repeated `cmp x9, x23` (its only edge already set those flags), so
%% the backward pass must keep `lsl + cmp + b.le 34` unfused: a swapped `cmp-r-lsl` would invert what 34's reader sees.
xa_be_a64_shcmp_reuse_selftest() ->
    Out = xa_be_a64_peephole(
        [
            [lbl, "shcmp_reuse"],
            ['ldur-x', 4, 19, 3],
            [ubfm, 9, 4, 61, 60],
            ['cmp-r', 9, 23],
            [bcond, "le", 34],
            [movn, 0, 63, 0],
            [b, 44],
            [lbl, 34],
            ['cmp-r', 9, 23],
            [bcond, "lt", 35],
            [movn, 0, 31, 0],
            [b, 44],
            [lbl, 35],
            [movz, 0, 8, 0],
            [lbl, 44],
            [ret]
        ]
    ),
    case ((not al_truthy(xa_be_a64_ir_has_op_p(Out, 'cmp-r-lsl'))) andalso
        al_truthy(xa_be_a64_ir_has_exact_op_p(Out, ['cmp-r', 9, 23])) andalso
        al_truthy(xa_be_a64_ir_has_exact_op_p(Out, [bcond, "le", 34]))) of
        true -> true;
        false -> error(("a64 shifted-compare flag-reuse selftest failed: " ++ format_sexp(Out)))
    end.

%% Regression: `and-bm d; cmp-i d 0` -> `tst-bm` clears C (cmp #0 leaves C=1), so it must not fire before a
%% carry-dependent reader (b.hi/b.ls/b.hs/b.lo, cset/csel) or a branch whose local target reads the flags.
xa_be_a64_cmp0_tst_selftest() ->
    ExitTail = [[movz, 0, 1, 0], [ret], [lbl, ".Lc0"], [movz, 0, 2, 0], [ret]],
    RHi = xa_be_a64_cmp0_tst_case(al_cons([bcond, "hi", ".Lc0"], ExitTail)),
    RLs = xa_be_a64_cmp0_tst_case(al_cons([bcond, "ls", ".Lc0"], ExitTail)),
    RHs = xa_be_a64_cmp0_tst_case(al_cons([bcond, "hs", ".Lc0"], ExitTail)),
    RLo = xa_be_a64_cmp0_tst_case(al_cons([bcond, "lo", ".Lc0"], ExitTail)),
    RCset = xa_be_a64_cmp0_tst_case([[cset, 0, "hs"], [ret]]),
    RCsel = xa_be_a64_cmp0_tst_case([[csel, 0, 1, 2, "hi"], [ret]]),
    RTgt = xa_be_a64_cmp0_tst_case([[bcond, "gt", ".Lc1"], [movz, 0, 1, 0], [ret], [lbl, ".Lc1"], [cset, 0, "hi"], [ret]]),
    RGt = xa_be_a64_cmp0_tst_case(al_cons([bcond, "gt", ".Lc0"], ExitTail)),
    RCsNe = xa_be_a64_cmp0_tst_case([[cset, 0, "ne"], [ret]]),
    Bad = case al_truthy(xa_be_a64_ir_has_op_p(RHi, 'tst-bm')) of
        true -> hi;
        false -> case al_truthy(xa_be_a64_ir_has_op_p(RLs, 'tst-bm')) of
            true -> ls;
            false -> case al_truthy(xa_be_a64_ir_has_op_p(RHs, 'tst-bm')) of
                true -> hs;
                false -> case al_truthy(xa_be_a64_ir_has_op_p(RLo, 'tst-bm')) of
                    true -> lo;
                    false -> case al_truthy(xa_be_a64_ir_has_op_p(RCset, 'tst-bm')) of
                        true -> 'cset-hs';
                        false -> case al_truthy(xa_be_a64_ir_has_op_p(RCsel, 'tst-bm')) of
                            true -> 'csel-hi';
                            false -> case al_truthy(xa_be_a64_ir_has_op_p(RTgt, 'tst-bm')) of
                                true -> 'target-hi';
                                false -> case (not al_truthy(xa_be_a64_ir_has_exact_op_p(RGt, ['tst-bm', 10, 0, 0]))) of
                                    true -> 'gt-fold';
                                    false -> case (not (RCsNe =:= [[lbl, "cmp0_fn"], ['and-bm', 0, 10, 0, 0], [ret]])) of
                                        true -> 'cset-ne-fold';
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end,
    case (Bad =:= nil orelse Bad =:= []) of
        true -> true;
        false -> error(("a64 cmp0->tst carry selftest failed: " ++ format_sexp([Bad, RHi, RLs, RHs, RLo, RCset, RCsel, RTgt, RGt, RCsNe])))
    end.

%% Add one write to each of `k` consecutive 8-byte frame slots starting at offset `off` in the write-count map `m`.
xa_be_a64_r11_nil_bump(M, Off, K) ->
    case (K =< 0) of
        true -> M;
        false ->
            C = maps:get(Off, M, nil),
            xa_be_a64_r11_nil_bump(
                al_put(M, Off, case (C =:= nil orelse C =:= []) of
                    true -> 1;
                    false -> al_wrap((C + 1))
                end),
                al_wrap((Off + 8)),
                al_wrap((K - 1))
            )
    end.

%% Record the slots one entry nil-init store writes for nil GPR `nreg` and address scratch `areg` (`16`/`17`);
%% returns `(cons m abase)`, or nil for a form, register or out-of-range immediate the prologue must never emit.
% local
xa_be_a64_r11_nil_mark_reg(Ins, M, Abase, Nreg, Areg) ->
    Op = al_car(Ins),
    case ((Op =:= 'stur-x') andalso
        (al_nth(1, Ins) =:= Nreg) andalso
        (al_nth(2, Ins) =:= 29) andalso
        (al_nth(3, Ins) >= -256) andalso
        (al_nth(3, Ins) =< 255)) of
        true -> al_cons(xa_be_a64_r11_nil_bump(M, al_nth(3, Ins), 1), Abase);
        false -> case ((Op =:= 'stp-off') andalso
            (al_nth(1, Ins) =:= Nreg) andalso
            (al_nth(2, Ins) =:= Nreg) andalso
            (al_nth(3, Ins) =:= 29) andalso
            (al_nth(4, Ins) >= -64) andalso
            (al_nth(4, Ins) =< 63)) of
            true -> al_cons(xa_be_a64_r11_nil_bump(M, al_wrap((al_nth(4, Ins) * 8)), 2), Abase);
            false -> case ((Op =:= 'stp-q-off') andalso
                (al_nth(1, Ins) =:= 31) andalso
                (al_nth(2, Ins) =:= 31) andalso
                (al_nth(3, Ins) =:= 29) andalso
                (al_nth(4, Ins) >= -64) andalso
                (al_nth(4, Ins) =< 63)) of
                true -> al_cons(xa_be_a64_r11_nil_bump(M, al_wrap((al_nth(4, Ins) * 16)), 4), Abase);
                false -> case ((Op =:= 'sub-i') andalso (al_nth(1, Ins) =:= Areg) andalso (al_nth(2, Ins) =:= 29)) of
                    true -> al_cons(M, al_wrap((0 - al_nth(3, Ins))));
                    false -> case ((Op =:= 'str-x') andalso
                        (al_nth(1, Ins) =:= Nreg) andalso
                        (al_nth(2, Ins) =:= Areg) andalso
                        (not (Abase =:= nil orelse Abase =:= []))) of
                        true -> al_cons(xa_be_a64_r11_nil_bump(M, al_wrap((Abase + al_nth(3, Ins))), 1), Abase);
                        false -> nil
                    end
                end
            end
        end
    end.

%% Record the slots one entry nil-init store writes, tracking the `x17 = x29 - k` base of large offsets; returns
%% `(cons m x17)`, or nil for a form, register or out-of-range immediate the prologue must never emit.
xa_be_a64_r11_nil_mark(Ins, M, X17) ->
    xa_be_a64_r11_nil_mark_reg(Ins, M, X17, 16, 17).

%% Walk emitted nil-init instructions for nil GPR `nreg` and address scratch `areg`, requiring broadcast before `stp-q`.
% local
xa_be_a64_r11_nil_walk_reg(Xs, M, Abase, Dup, Nreg, Areg) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false -> case (al_car(Xs) =:= ['v-dup-gpr', d2, 31, Nreg]) of
            true -> xa_be_a64_r11_nil_walk_reg(al_cdr(Xs), M, Abase, true, Nreg, Areg);
            false -> case ((al_car(al_car(Xs)) =:= 'stp-q-off') andalso (not al_truthy(Dup))) of
                true -> nil;
                false -> R = xa_be_a64_r11_nil_mark_reg(al_car(Xs), M, Abase, Nreg, Areg),
                case (R =:= nil orelse R =:= []) of
                    true -> nil;
                    false -> xa_be_a64_r11_nil_walk_reg(al_cdr(Xs), al_car(R), al_cdr(R), Dup, Nreg, Areg)
                end
            end
        end
    end.

%% Walk emitted nil-init instructions in order, requiring the nil broadcast before any vector pair store.
%% Returns the slot write-count map, or nil when any instruction is rejected.
xa_be_a64_r11_nil_walk(Xs, M, X17, Dup) ->
    xa_be_a64_r11_nil_walk_reg(Xs, M, X17, Dup, 16, 17).

%% True when counted slots `idx..lim-1` each have exactly one write in `m`.
xa_be_a64_r11_nil_once_p(M, Idx, Lim) ->
    case (Idx >= Lim) of
        true -> true;
        false -> case (maps:get(xa_be_a64_gc_slot_off(Idx), M, nil) =:= 1) of
            true -> xa_be_a64_r11_nil_once_p(M, al_wrap((Idx + 1)), Lim);
            false -> nil
        end
    end.

%% True when nil initialization of slots `idx..lim-1` (both `x16` and `x17` nil-register paths) writes each slot once
%% and nothing else: no `N % 4` tail is missed and no store lands past the counted frame.
xa_be_a64_r11_nil_exact_p(Idx, Lim) ->
    M16 = xa_be_a64_r11_nil_walk_reg(
        lists:reverse(al_nth(0, xa_be_a64_init_nil_slots(Idx, Lim, [nil, nil, nil]))),
        #{},
        nil,
        nil,
        16,
        17
    ),
    M17 = xa_be_a64_r11_nil_walk_reg(
        lists:reverse(al_nth(0, xa_be_a64_init_nil_slots_reg(17, Idx, Lim, [nil, nil, nil]))),
        #{},
        nil,
        nil,
        17,
        16
    ),
    case (not (M16 =:= nil orelse M16 =:= [])) of
        true ->
            case (al_len(M16) =:= al_wrap((Lim - Idx))) of
                true ->
                    case al_truthy(xa_be_a64_r11_nil_once_p(M16, Idx, Lim)) of
                        true ->
                            case (not (M17 =:= nil orelse M17 =:= [])) of
                                true ->
                                    case (al_len(M17) =:= al_wrap((Lim - Idx))) of
                                        true ->
                                            xa_be_a64_r11_nil_once_p(M17, Idx, Lim);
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

%% Check every root-slot start `idx..9` against every frame size from `lim` through 140 (past the 127-slot imm7 edge).
xa_be_a64_r11_nil_sweep(Idx, Lim) ->
    case (Idx > 9) of
        true -> true;
        false -> case (Lim > 140) of
            true -> xa_be_a64_r11_nil_sweep(al_wrap((Idx + 1)), al_wrap((Idx + 1)));
            false -> case al_truthy(xa_be_a64_r11_nil_exact_p(Idx, Lim)) of
                true -> xa_be_a64_r11_nil_sweep(Idx, al_wrap((Lim + 1)));
                false -> nil
            end
        end
    end.

%% Build `n` placeholder instructions so latch-search bounds can be exercised.
xa_be_a64_r11_nops(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> xa_be_a64_r11_nops(al_wrap((N - 1)), al_cons([nop], Acc))
    end.

%% Exercise branch-to-select acceptance for every arm form and each rejection guard (al/nv, cbz, non-unit or SP
%% adds, shifted or wide constants, SP destinations and arms longer than one instruction).
xa_be_a64_r11_select_edge_p() ->
    J = [[lbl, 12]],
    ((xa_be_a64_peep_branch_select([bcond, "lt", 12], al_cons(['mov-rr', 3, 4], J), 12) =:= [csel, 3, 3, 4, "lt"]) andalso
        (xa_be_a64_peep_branch_select([bcond, "hi", 12], al_cons(['neg-r', 3, 4], J), 12) =:= [csneg, 3, 3, 4, "hi"]) andalso
        (xa_be_a64_peep_branch_select([bcond, "vs", 12], al_cons(['mvn-r', 3, 3], J), 12) =:= [csinv, 3, 3, 3, "vs"]) andalso
        (xa_be_a64_peep_branch_select([bcond, "mi", 12], al_cons([movz, 5, 0, 0], J), 12) =:= [csel, 5, 5, 31, "mi"]) andalso
        (xa_be_a64_peep_branch_select([bcond, "pl", 12], al_cons([movz, 5, 1, 0], J), 12) =:= [csinc, 5, 5, 31, "pl"]) andalso
        (xa_be_a64_peep_branch_select([bcond, "ne", 12], [['mov-rr', 3, 4], [lbl, 13], [lbl, 12]], 12) =:= [csel, 3, 3, 4, "ne"]) andalso
        al_null(xa_be_a64_peep_branch_select([bcond, "al", 12], al_cons(['mov-rr', 3, 4], J), 12)) andalso
        al_null(xa_be_a64_peep_branch_select([bcond, "nv", 12], al_cons(['mov-rr', 3, 4], J), 12)) andalso
        al_null(xa_be_a64_peep_branch_select([cbz, 3, 12], al_cons(['mov-rr', 3, 4], J), 12)) andalso
        al_null(xa_be_a64_peep_branch_select([bcond, "eq", 12], al_cons(['add-i', 3, 4, 2], J), 12)) andalso
        al_null(xa_be_a64_peep_branch_select([bcond, "eq", 12], al_cons(['add-i', 3, 31, 1], J), 12)) andalso
        al_null(xa_be_a64_peep_branch_select([bcond, "eq", 12], al_cons(['mov-rr', 31, 4], J), 12)) andalso
        al_null(xa_be_a64_peep_branch_select([bcond, "eq", 12], al_cons([movz, 3, 1, 1], J), 12)) andalso
        al_null(xa_be_a64_peep_branch_select([bcond, "eq", 12], al_cons([movz, 3, 2, 0], J), 12)) andalso
        al_null(xa_be_a64_peep_branch_select([bcond, "eq", 12], al_cons([movn, 3, 1, 0], J), 12)) andalso
        al_null(xa_be_a64_peep_branch_select([bcond, "eq", 12], al_cons(['sub-i', 3, 4, 1], J), 12)) andalso
        al_null(xa_be_a64_peep_branch_select(
            [bcond, "eq", 12],
            [['mov-rr', 3, 4], ['add-i', 3, 3, 1], [lbl, 12]],
            12
        ))).

%% Exercise loop rotation for cbz tests and terminator predecessors, and its al, compare-fuel, foreign-label,
%% latch-adjacency and latch-distance guards.
xa_be_a64_r11_rotate_edge_p() ->
    CbzIr = [
        [lbl, "f"],
        [movz, 0, 3, 0],
        [lbl, 10],
        [cbz, 0, 12],
        [lbl, 11],
        ['sub-i', 0, 0, 1],
        [b, 10],
        [lbl, 12],
        [ret]
    ],
    CbzOut = [
        [lbl, "f"],
        [movz, 0, 3, 0],
        [b, 10],
        [lbl, 11],
        ['sub-i', 0, 0, 1],
        [lbl, 10],
        [cbnz, 0, 11],
        [lbl, 12],
        [ret]
    ],
    RetIr = [
        [lbl, "f"],
        [ret],
        [lbl, 10],
        ['cmp-i', 0, 3],
        [bcond, "ge", 12],
        [lbl, 11],
        ['add-i', 0, 0, 1],
        [b, 10],
        [lbl, 12],
        [ret]
    ],
    RetOut = [
        [lbl, "f"],
        [ret],
        [lbl, 11],
        ['add-i', 0, 0, 1],
        [lbl, 10],
        ['cmp-i', 0, 3],
        [bcond, "lt", 11],
        [lbl, 12],
        [ret]
    ],
    AlIr = [
        [lbl, "f"],
        [lbl, 10],
        ['cmp-i', 0, 3],
        [bcond, "al", 12],
        [lbl, 11],
        ['add-i', 0, 0, 1],
        [b, 10],
        [lbl, 12],
        [ret]
    ],
    FuelIr = [
        [lbl, "f"],
        [lbl, 10],
        ['cmp-i', 0, 3],
        ['cmp-i', 1, 3],
        ['tst-r', 0, 1],
        [bcond, "ge", 12],
        [lbl, 11],
        [b, 10],
        [lbl, 12],
        [ret]
    ],
    ExtIr = [
        [lbl, "f"],
        [lbl, 10],
        ['cmp-i', 0, 3],
        [bcond, "ge", 12],
        [lbl, 11],
        [lbl, "g"],
        [b, 10],
        [lbl, 12],
        [ret]
    ],
    GapIr = [
        [lbl, "f"],
        [lbl, 10],
        ['cmp-i', 0, 3],
        [bcond, "ge", 12],
        [lbl, 11],
        [b, 10],
        [nop],
        [lbl, 12],
        [ret]
    ],
    FarIr = [[lbl, "f"] | [[lbl, 10] | [[cbz, 0, 12] | al_cons([lbl, 11], xa_be_a64_r11_nops(96, [[b, 10], [lbl, 12], [ret]]))]]],
    ((xa_be_a64_peep_rotate_loops(CbzIr, nil) =:= CbzOut) andalso
        (xa_be_a64_peep_rotate_loops(RetIr, nil) =:= RetOut) andalso
        (xa_be_a64_peep_rotate_loops(AlIr, nil) =:= AlIr) andalso
        (xa_be_a64_peep_rotate_loops(FuelIr, nil) =:= FuelIr) andalso
        (xa_be_a64_peep_rotate_loops(ExtIr, nil) =:= ExtIr) andalso
        (xa_be_a64_peep_rotate_loops(GapIr, nil) =:= GapIr) andalso
        (xa_be_a64_peep_rotate_loops(FarIr, nil) =:= FarIr)).

%% Exercise address folding across an independent load against aliasing middles (writes to an address component,
%% index reads of the temporary, stores), a stored address, nonzero displacements and a shift/width mismatch.
xa_be_a64_r11_addr_edge_p() ->
    Adr = ['add-r', 13, 8, 12],
    Mem = ['ldur-x', 15, 13, 0],
    ((xa_be_a64_peep_bwd_fold_addr_middle(Adr, ['ldur-x', 14, 9, 8], Mem, 0) =:= ['ldr-rx', 15, 8, 12, 0]) andalso
        al_null(xa_be_a64_peep_bwd_fold_addr_middle(Adr, ['ldur-x', 12, 9, 8], Mem, 0)) andalso
        al_null(xa_be_a64_peep_bwd_fold_addr_middle(Adr, ['ldur-x', 13, 9, 8], Mem, 0)) andalso
        al_null(xa_be_a64_peep_bwd_fold_addr_middle(Adr, ['ldr-rx', 14, 9, 13, 1], Mem, 0)) andalso
        al_null(xa_be_a64_peep_bwd_fold_addr_middle(Adr, ['str-x', 14, 9, 8], Mem, 0)) andalso
        al_null(xa_be_a64_peep_bwd_fold_addr_middle(Adr, ['ldur-x', 14, 9, 8], ['stur-x', 13, 13, 0], 0)) andalso
        al_null(xa_be_a64_peep_bwd_fold_addr_middle(Adr, ['ldur-x', 14, 9, 8], ['ldur-x', 15, 13, 8], 0)) andalso
        al_null(xa_be_a64_peep_bwd_fold_addr_middle(['add-r-lsl', 13, 8, 12, 2], ['ldur-x', 14, 9, 8], Mem, 0))).

%% Exercise adjacent frame reload removal against register, width, pair-slot, header-word and alloca-floor mismatches.
xa_be_a64_r11_reload_edge_p() ->
    Keep = [
        ['stur-x', 0, 29, -24],
        ['ldur-x', 1, 29, -24],
        ['stur-w', 2, 29, -32],
        ['ldur-x', 2, 29, -32],
        ['stp-off', 3, 4, 29, -6],
        ['ldur-x', 3, 29, -40],
        ['stur-x', 5, 29, -8],
        ['ldur-x', 5, 29, -8],
        ['stur-x', 6, 29, -72],
        ['ldur-x', 6, 29, -72],
        [ret]
    ],
    Drop = [['stp-off', 3, 3, 29, -6], ['ldur-x', 3, 29, -40], ['ldur-x', 3, 29, -48], [ret]],
    ((xa_be_a64_peep_final_reloads(Keep, -64, nil) =:= Keep) andalso
        (xa_be_a64_peep_final_reloads(Drop, -64, nil) =:= [['stp-off', 3, 3, 29, -6], [ret]])).

%% Exhaustive and edge-case checks for the R5 late peepholes; returns the name of the first failing family, or nil.
xa_be_a64_r11_peep_edge_selftest() ->
    case (not al_truthy(xa_be_a64_r11_nil_sweep(0, 0))) of
        true -> "nil-init sweep";
        false -> case (not (al_truthy(xa_be_a64_r11_nil_exact_p(0, 257)) andalso
            al_truthy(xa_be_a64_r11_nil_exact_p(3, 300)) andalso
            al_truthy(xa_be_a64_r11_nil_exact_p(119, 127)) andalso
            al_truthy(xa_be_a64_r11_nil_exact_p(122, 140)) andalso
            al_truthy(xa_be_a64_r11_nil_exact_p(126, 131)) andalso
            al_truthy(xa_be_a64_r11_nil_exact_p(127, 135)))) of
            true -> "nil-init edges";
            false -> case (not al_truthy(xa_be_a64_r11_select_edge_p())) of
                true -> "branch-select";
                false -> case (not al_truthy(xa_be_a64_r11_rotate_edge_p())) of
                    true -> "loop rotation";
                    false -> case (not al_truthy(xa_be_a64_r11_addr_edge_p())) of
                        true -> "address folding";
                        false -> case (not al_truthy(xa_be_a64_r11_reload_edge_p())) of
                            true -> "frame reloads";
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Round 6 AArch64 selftest covering branch-sensitive const/tag propagation, signed range-check fusion,
%% 3-insn mul+pure+add -> madd, movz sinking, CFG [x28+224] MV-clear DSE, sibling TCO, and cold-call shrink-wrapping.
xa_be_a64_r6_codegen_selftest() ->
    _BranchSensitiveConstTagVals = xa_be_a64_r6_codegen_selftest_branch_sensitive_const_tag(),
    KtOut = al_car(_BranchSensitiveConstTagVals),
    TagOut = al_nth(1, _BranchSensitiveConstTagVals),
    RngOut = al_nth(2, _BranchSensitiveConstTagVals),
    Rng2Out = al_nth(3, _BranchSensitiveConstTagVals),
    RngBadOut = al_nth(4, _BranchSensitiveConstTagVals),
    MaddOut = al_nth(5, _BranchSensitiveConstTagVals),
    SinkOut = al_nth(6, _BranchSensitiveConstTagVals),
    MvFwdOut = al_nth(7, _BranchSensitiveConstTagVals),
    MvBwdOut = al_nth(8, _BranchSensitiveConstTagVals),
    MvKeepOut = al_nth(9, _BranchSensitiveConstTagVals),
    FrTco = al_nth(10, _BranchSensitiveConstTagVals),
    TcoOut = al_nth(11, _BranchSensitiveConstTagVals),
    TcoEscOut = xa_be_a64_r6_codegen_selftest_tco_esc_out(FrTco),
    _ColdCallShrinkWrapVals = xa_be_a64_r6_codegen_selftest_cold_call_shrink_wrap(
        KtOut,
        TagOut,
        RngOut,
        Rng2Out,
        RngBadOut,
        MaddOut,
        SinkOut,
        MvFwdOut,
        MvBwdOut,
        MvKeepOut,
        FrTco,
        TcoOut,
        TcoEscOut
    ),
    OkKt = al_car(_ColdCallShrinkWrapVals),
    OkTag = al_nth(1, _ColdCallShrinkWrapVals),
    OkRng = al_nth(2, _ColdCallShrinkWrapVals),
    OkRng2 = al_nth(3, _ColdCallShrinkWrapVals),
    OkRngBad = al_nth(4, _ColdCallShrinkWrapVals),
    OkMadd = al_nth(5, _ColdCallShrinkWrapVals),
    OkSink = al_nth(6, _ColdCallShrinkWrapVals),
    OkMv = al_nth(7, _ColdCallShrinkWrapVals),
    OkTco = al_nth(8, _ColdCallShrinkWrapVals),
    OkCc = al_nth(9, _ColdCallShrinkWrapVals),
    OkAdv = al_nth(10, _ColdCallShrinkWrapVals),
    case (al_truthy(OkKt) andalso
        al_truthy(OkTag) andalso
        al_truthy(OkRng) andalso
        al_truthy(OkRng2) andalso
        al_truthy(OkRngBad) andalso
        al_truthy(OkMadd) andalso
        al_truthy(OkSink) andalso
        al_truthy(OkMv) andalso
        al_truthy(OkTco) andalso
        al_truthy(OkCc) andalso
        al_truthy(OkAdv)) of
        true -> true;
        false ->
            error(("a64 R6 codegen selftest failed: " ++ format_sexp(
    [
        kt,
        OkKt,
        tag,
        OkTag,
        rng,
        OkRng,
        rng2,
        OkRng2,
        rbad,
        OkRngBad,
        madd,
        OkMadd,
        sink,
        OkSink,
        mv,
        OkMv,
        tco,
        OkTco,
        cc,
        OkCc,
        adv,
        OkAdv
    ]
)))
    end.

%% Check segment of `xa-be-a64-r6-codegen-selftest`: Branch-sensitive const/tag folding + negative back-edge check
%% Evaluates bindings `kt-ir` through `tco-out` in order and returns the list (kt-out tag-out rng-out rng2-out rng-bad-out madd-out sink-out mv-fwd-out mv-bwd-out mv-keep-out fr-tco tco-out) consumed by later checks.
% local
xa_be_a64_r6_codegen_selftest_branch_sensitive_const_tag() ->
    KtIr = [
        [lbl, "r6_kt"],
        [cbz, 0, 10],
        ['cmp-i', 0, 0],
        [bcond, "eq", 20],
        [ret],
        [lbl, 10],
        [movz, 0, 0, 0],
        [cbz, 0, 20],
        [movz, 0, 9, 0],
        [lbl, 20],
        [ret]
    ],
    KtOut = xa_be_a64_peephole(KtIr),
    TagIr = [
        [lbl, "r6_tag"],
        ['and-bm', 1, 19, 0, 2],
        ['cmp-i', 1, 1],
        [bcond, "ne", 10],
        [bl, "rt_b_cons"],
        ['cmp-i', 19, 7],
        [bcond, "eq", 10],
        [movz, 0, 1, 0],
        [ret],
        [lbl, 10],
        [movz, 0, 7, 0],
        [ret]
    ],
    TagOut = xa_be_a64_peephole(TagIr),
    RngIr = [
        [lbl, "r6_rng"],
        ['cmp-i', 0, 384],
        [bcond, "lt", 20],
        ['cmp-i', 0, 456],
        [bcond, "le", 30],
        [lbl, 20],
        [movz, 0, 7, 0],
        [ret],
        [lbl, 30],
        [movz, 0, 8, 0],
        [ret]
    ],
    RngOut = xa_be_a64_peephole(RngIr),
    Rng2Ir = [
        [lbl, "r6_rng2"],
        ['cmp-i', 2, 776],
        [bcond, "ge", 10],
        [b, 20],
        [lbl, 10],
        ['cmp-i', 2, 976],
        [bcond, "le", 30],
        [lbl, 20],
        [movz, 0, 7, 0],
        [ret],
        [lbl, 30],
        [movz, 0, 8, 0],
        [ret]
    ],
    Rng2Out = xa_be_a64_peephole(Rng2Ir),
    RngBadIr = [
        [lbl, "r6_rng_bad"],
        [movz, 16, 99, 0],
        ['cmp-i', 0, 384],
        [bcond, "lt", 20],
        ['cmp-i', 0, 456],
        [bcond, "le", 30],
        [lbl, 20],
        ['mov-rr', 0, 16],
        [ret],
        [lbl, 30],
        ['mov-rr', 0, 16],
        [ret]
    ],
    RngBadOut = xa_be_a64_peephole(RngBadIr),
    MaddIr = [
        [lbl, "r6_madd"],
        [mul, 9, 2, 3],
        ['sub-i', 10, 10, 384],
        ['add-r', 0, 9, 10],
        ['str-x', 31, 28, 224],
        [ret]
    ],
    MaddOut = xa_be_a64_peephole(MaddIr),
    SinkIr = [
        [lbl, "r6_sink"],
        [movz, 0, 16, 0],
        [cbz, 1, 10],
        ['mov-rr', 0, 2],
        [ret],
        [lbl, 10],
        ['mov-rr', 1, 0],
        ['mov-rr', 0, 2],
        [bl, "rt_b_vec_ref"],
        [ret]
    ],
    SinkOut = xa_be_a64_peephole(SinkIr),
    MvFwdIr = [
        [lbl, "r6_mvf"],
        [cbz, 0, 10],
        ['str-x', 31, 28, 224],
        [b, 20],
        [lbl, 10],
        [bl, "rt_b_cons"],
        [lbl, 20],
        ['str-x', 31, 28, 224],
        [ret]
    ],
    MvFwdOut = xa_be_a64_peep_mvclr_opt(MvFwdIr, nil),
    MvBwdIr = [
        [lbl, "r6_mvb"],
        [bl, "xfn_foo"],
        ['str-x', 31, 28, 224],
        [bl, "xfn_bar"],
        ['str-x', 31, 28, 224],
        [ret]
    ],
    MvBwdOut = xa_be_a64_peep_mvclr_opt(MvBwdIr, nil),
    MvKeepIr = [[lbl, "r6_mvk"], ['str-x', 31, 28, 224], [bl, "xfn_mv"], ['ldr-x', 16, 28, 224], [ret]],
    MvKeepOut = xa_be_a64_peep_mvclr_opt(MvKeepIr, nil),
    FrTco = al_vec([
        fr,
        true,
        nil,
        1,
        0,
        1,
        0,
        nil,
        [["x19" | -16]],
        nil,
        nil,
        nil,
        0,
        0,
        0,
        0,
        16,
        nil,
        nil,
        nil,
        nil,
        0,
        0,
        nil,
        0,
        nil
    ]),
    TcoIr = [
        [lbl, "r6_tco"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        [bl, "rt_b_cons"],
        ['str-x', 31, 28, 224],
        ['ldur-x', 19, 29, -16],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    TcoOut = xa_be_a64_peep_sibling_tco(TcoIr, FrTco, nil, nil),
    [
        KtOut,
        TagOut,
        RngOut,
        Rng2Out,
        RngBadOut,
        MaddOut,
        SinkOut,
        MvFwdOut,
        MvBwdOut,
        MvKeepOut,
        FrTco,
        TcoOut
    ].

%% Runs `tco-esc-ir` (an escaping `x29`) and `tco-raise-ir` (a runtime callee that can raise, whose backtrace needs the
%% caller's frame) through the sibling TCO for `xa-be-a64-r6-codegen-selftest`, returning both outputs appended.
% local
xa_be_a64_r6_codegen_selftest_tco_esc_out(FrTco) ->
    TcoEscIr = [
        [lbl, "r6_tco_esc"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['add-i', 0, 29, 16],
        [bl, "rt_b_cons"],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    TcoRaiseIr = [
        [lbl, "r6_tco_raise"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        [bl, "rt_b_vec_ref"],
        ['str-x', 31, 28, 224],
        ['ldur-x', 19, 29, -16],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    TcoEscOut = xa_be_a64_peep_sibling_tco(TcoEscIr, FrTco, nil, nil),
    xa_append_fast(TcoEscOut, xa_be_a64_peep_sibling_tco(TcoRaiseIr, FrTco, nil, nil)).

%% Check segment of `xa-be-a64-r6-codegen-selftest`: Cold-call shrink-wrap (positive frameless hot path + negative cold-setup cs-write guard)
%% Evaluates bindings `cc-ok-ir` through `ok-adv` in order and returns the list (ok-kt ok-tag ok-rng ok-rng2 ok-rng-bad ok-madd ok-sink ok-mv ok-tco ok-cc ok-adv) consumed by later checks.
% local
xa_be_a64_r6_codegen_selftest_cold_call_shrink_wrap(KtOut, TagOut, RngOut, Rng2Out, RngBadOut, MaddOut, SinkOut, MvFwdOut, MvBwdOut, MvKeepOut, FrTco, TcoOut, TcoEscOut) ->
    CcOkIr = [
        [lbl, "r6_cc_ok"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 16],
        [movz, 16, 1, 0],
        ['stur-x', 16, 29, -8],
        ['stur-x', 19, 29, -16],
        ['mov-rr', 19, 0],
        [cbz, 1, 10],
        ['mov-rr', 0, 19],
        ['str-x', 31, 28, 224],
        ['ldur-x', 19, 29, -16],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret],
        [lbl, 10],
        ['mov-rr', 0, 19],
        [bl, "rt_b_char_code_at"],
        ['add-r', 0, 0, 19],
        ['str-x', 31, 28, 224],
        ['ldur-x', 19, 29, -16],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    CcOkOut = xa_be_a64_cold_call_sw(CcOkIr, FrTco, nil, nil, nil, xa_cmod_new()),
    CcBadIr = [
        [lbl, "r6_cc_bad"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 16],
        [movz, 16, 1, 0],
        ['stur-x', 16, 29, -8],
        ['stur-x', 19, 29, -16],
        ['mov-rr', 19, 0],
        [cbz, 1, 10],
        ['mov-rr', 0, 19],
        ['ldur-x', 19, 29, -16],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret],
        [lbl, 10],
        ['add-i', 19, 19, 8],
        ['mov-rr', 0, 19],
        [bl, "rt_b_char_code_at"],
        ['mov-rr', 0, 19],
        ['ldur-x', 19, 29, -16],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    CcBadOut = xa_be_a64_cold_call_sw(CcBadIr, FrTco, nil, nil, nil, xa_cmod_new()),
    X16EdgeIr = [
        [lbl, "r6_x16e"],
        [movz, 16, 7, 0],
        [cbz, 0, 10],
        [ret],
        [lbl, 10],
        [movz, 16, 7, 0],
        ['mov-rr', 0, 16],
        [ret]
    ],
    X16EdgeOut = xa_be_a64_peephole(X16EdgeIr),
    CcX16Ir = [
        [lbl, "r6_cc_x16"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 16],
        [movz, 16, 7, 0],
        ['stur-x', 16, 29, -8],
        [mul, 0, 0, 16],
        [cbz, 1, 10],
        ['str-x', 31, 28, 224],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret],
        [lbl, 10],
        [bl, "rt_b_char_code_at"],
        ['str-x', 31, 28, 224],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    CcX16Out = xa_be_a64_cold_call_sw(CcX16Ir, FrTco, nil, nil, nil, xa_cmod_new()),
    InvFlagM = al_put(#{}, 20, [ret, nil, nil, true, nil]),
    InvFlagBad = xa_be_a64_sw_parse_inv_split(
        10,
        [[bcond, "le", 20], ['cmp-i', 0, 5], [bcond, "eq", 20]],
        0,
        nil,
        nil,
        0,
        InvFlagM
    ),
    MvFtIr = [[lbl, "r6_mvft"], [cbz, 0, 10], [bl, "xfn_maybe_mv"], [lbl, 10], ['str-x', 31, 28, 224], [ret]],
    MvFtOut = xa_be_a64_peep_mvclr_opt(MvFtIr, nil),
    Ren0 = al_put(al_put(#{}, 0, 10), 3, 11),
    StRet = xa_be_a64_sw_build_direct_stub([ret, nil, nil, true, nil], #{}, Ren0, 0, nil),
    StTail = xa_be_a64_sw_build_direct_stub([tail, nil, "xfn_g", nil, nil], #{}, Ren0, 0, nil),
    OkKt = case (not al_truthy(xa_be_a64_ir_has_exact_op_p(KtOut, ['cmp-i', 0, 0]))) of
        true ->
            case (not al_truthy(xa_be_a64_ir_has_exact_op_p(KtOut, [movz, 0, 0, 0]))) of
                true ->
                    xa_be_a64_ir_has_exact_op_p(KtOut, [b, 20]);
                false -> nil
            end;
        false -> nil
    end,
    OkTag = (not al_truthy(xa_be_a64_ir_has_exact_op_p(TagOut, ['cmp-i', 19, 7]))),
    OkRng = case al_truthy(xa_be_a64_ir_has_exact_op_p(RngOut, ['sub-i', 16, 0, 384])) of
        true ->
            xa_be_a64_ir_has_exact_op_p(RngOut, ['cmp-i', 16, 72]);
        false -> nil
    end,
    OkRng2 = case al_truthy(xa_be_a64_ir_has_exact_op_p(Rng2Out, ['sub-i', 16, 2, 776])) of
        true ->
            xa_be_a64_ir_has_exact_op_p(Rng2Out, ['cmp-i', 16, 200]);
        false -> nil
    end,
    OkRngBad = (not al_truthy(xa_be_a64_ir_has_exact_op_p(RngBadOut, ['sub-i', 16, 0, 384]))),
    OkMadd = xa_be_a64_ir_has_exact_op_p(MaddOut, [madd, 0, 2, 3, 10]),
    OkSink = case al_truthy(xa_be_a64_ir_has_exact_op_p(SinkOut, [movz, 1, 16, 0])) of
        true ->
            (not al_truthy(xa_be_a64_ir_has_exact_op_p(SinkOut, [movz, 0, 16, 0])));
        false -> nil
    end,
    OkMv = ((xa_be_a64_ir_count_op_loop(MvFwdOut, 'str-x', 0) =:= 1) andalso
        (xa_be_a64_ir_count_op_loop(MvBwdOut, 'str-x', 0) =:= 1) andalso
        (xa_be_a64_ir_count_op_loop(MvKeepOut, 'str-x', 0) =:= 1)),
    OkTco = case al_truthy(xa_be_a64_ir_has_exact_op_p(TcoOut, [b, "rt_b_cons"])) of
        true ->
            case (not al_truthy(xa_be_a64_ir_has_op_p(TcoOut, bl))) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_exact_op_p(TcoEscOut, [bl, "rt_b_cons"])) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_exact_op_p(TcoEscOut, [bl, "rt_b_vec_ref"])) of
                                true ->
                                    (not al_truthy(xa_be_a64_ir_has_exact_op_p(TcoEscOut, [b, "rt_b_vec_ref"])));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    OkCc = case (not (al_nth(1, CcOkOut) =:= ['stp-pre', 29, 30, 31, -2])) of
        true ->
            case al_truthy(xa_be_a64_ir_has_op_p(CcOkOut, 'stp-pre')) of
                true ->
                    (CcBadOut =:= CcBadIr);
                false -> nil
            end;
        false -> nil
    end,
    OkAdv = case al_truthy(xa_be_a64_ir_has_exact_op_p(X16EdgeOut, [movz, 0, 7, 0])) of
        true ->
            case (CcX16Out =:= CcX16Ir) of
                true ->
                    case (InvFlagBad =:= nil orelse InvFlagBad =:= []) of
                        true ->
                            case (xa_be_a64_ir_count_op_loop(MvFtOut, 'str-x', 0) =:= 1) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(StRet, ['mov-rr', 0, 10])) of
                                        true ->
                                            case (not al_truthy(xa_be_a64_ir_has_exact_op_p(StRet, ['mov-rr', 3, 11]))) of
                                                true ->
                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(StTail, ['mov-rr', 0, 10])) of
                                                        true ->
                                                            xa_be_a64_ir_has_exact_op_p(StTail, ['mov-rr', 3, 11]);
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
    [OkKt, OkTag, OkRng, OkRng2, OkRngBad, OkMadd, OkSink, OkMv, OkTco, OkCc, OkAdv].

%% Scan instructions after an AArch64 unwind landing pad to confirm `x19..x22` are reloaded from
%% `[x29, -16..-40]` before the first `bl` call.
xa_be_a64_pad_reloads_roots_scan(Xs, Mask) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> (Mask =:= 15);
        false -> case (al_car(al_car(Xs)) =:= bl) of
            true -> (Mask =:= 15);
            false -> case (al_car(Xs) =:= ['ldur-x', 19, 29, -16]) of
                true -> xa_be_a64_pad_reloads_roots_scan(al_cdr(Xs), (Mask bor 1));
                false -> case (al_car(Xs) =:= ['ldur-x', 20, 29, -24]) of
                    true -> xa_be_a64_pad_reloads_roots_scan(al_cdr(Xs), (Mask bor 2));
                    false -> case (al_car(Xs) =:= ['ldur-x', 21, 29, -32]) of
                        true -> xa_be_a64_pad_reloads_roots_scan(al_cdr(Xs), (Mask bor 4));
                        false -> case (al_car(Xs) =:= ['ldur-x', 22, 29, -40]) of
                            true -> xa_be_a64_pad_reloads_roots_scan(al_cdr(Xs), (Mask bor 8));
                            false -> xa_be_a64_pad_reloads_roots_scan(al_cdr(Xs), Mask)
                        end
                    end
                end
            end
        end
    end.

%% Locate unwind landing pad `lbl` in trampoline IR and verify `x19..x22` reload before any `bl`.
xa_be_a64_pad_reloads_roots_p(Ir, Lbl) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> nil;
        false -> case (al_car(Ir) =:= [lbl, Lbl]) of
            true -> xa_be_a64_pad_reloads_roots_scan(al_cdr(Ir), 0);
            false -> xa_be_a64_pad_reloads_roots_p(al_cdr(Ir), Lbl)
        end
    end.

%% Verify Round-12 AArch64 codegen wins (`ccmp-i` encoding/checker, monotonic `ccmp-i`/`csel` MV receive,
%% non-faulting diamond-to-`csel` folding with RAW/`x16`/NZCV/refcount guards, and known-condition jump threading).
xa_be_a64_r12_selftest() ->
    WCcmpEq = xa_be_a64_inst_word(['ccmp-i', 17, 1, 4, "eq"], 0, #{}),
    WCcmpGt = xa_be_a64_inst_word(['ccmp-i', 17, 2, 4, "gt"], 0, #{}),
    ChkOk = al_car(xa_be_a64_check_ir_full([[lbl, "f"], ['ccmp-i', 17, 1, 4, "eq"], [ret]], nil, 0, true, 0)),
    ChkBadImm = al_null(al_car(xa_be_a64_check_ir_full([[lbl, "f"], ['ccmp-i', 17, 32, 4, "eq"], [ret]], nil, 0, true, 0))),
    ChkBadNzcv = al_null(al_car(xa_be_a64_check_ir_full([[lbl, "f"], ['ccmp-i', 17, 1, 16, "eq"], [ret]], nil, 0, true, 0))),
    FrMv = al_vec([
        'a64-frame',
        true,
        nil,
        2,
        0,
        3,
        2,
        ["x19", "x20"],
        nil,
        nil,
        nil,
        #{},
        -48,
        -64,
        -80,
        -96,
        96,
        #{},
        nil,
        #{},
        nil,
        0,
        0,
        #{},
        32,
        #{}
    ]),
    Mv3Ir = lists:reverse(al_nth(0, xa_be_a64_emit_mv_gpr_recv_core(
    ["x0", "x1", "x2"],
    [al_cons(gpr, 0), al_cons(gpr, 1), al_cons(gpr, 2)],
    [true, true, true],
    FrMv,
    nil,
    [nil, nil, xa_cmod_new()]
))),
    Mv4sIr = lists:reverse(al_nth(0, xa_be_a64_emit_mv_gpr_recv_core(
    ["x0", "x1", "x2", "x3"],
    [al_cons(gpr, 0), al_cons(gpr, 1), al_cons(gpr, 2), al_cons(gpr, 3)],
    [true, nil, true, true],
    FrMv,
    nil,
    [nil, nil, xa_cmod_new()]
))),
    Mv3Ok = case al_truthy(xa_be_a64_ir_has_exact_op_p(Mv3Ir, ['ldp-off', 17, 16, 28, 27])) of
        true ->
            case al_truthy(xa_be_a64_ir_has_exact_op_p(Mv3Ir, ['ccmp-i', 17, 1, 4, "eq"])) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_exact_op_p(Mv3Ir, ['ccmp-i', 17, 2, 4, "gt"])) of
                        true ->
                            case (xa_be_a64_ir_count_op_loop(Mv3Ir, csel, 0) =:= 2) of
                                true ->
                                    case (not al_truthy(xa_be_a64_ir_has_op_p(Mv3Ir, bcond))) of
                                        true ->
                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(Mv4sIr, ['ldp-off', 17, 16, 28, 27])) of
                                                true ->
                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(Mv4sIr, ['ccmp-i', 17, 2, 4, "eq"])) of
                                                        true ->
                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(Mv4sIr, ['ccmp-i', 17, 3, 4, "gt"])) of
                                                                true ->
                                                                    ((xa_be_a64_ir_count_op_loop(Mv4sIr, csel, 0) =:= 2) andalso
                                                                        (not al_truthy(xa_be_a64_ir_has_op_p(Mv4sIr, bcond))));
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
    DiaBool = xa_be_a64_peephole(
        [
            ['cmp-r', 1, 2],
            [bcond, "eq", 10],
            [movz, 0, 7, 0],
            [b, 11],
            [lbl, 10],
            ['adr-ldr-x', 0, "xsym_t"],
            [lbl, 11],
            [ret]
        ]
    ),
    DiaAlu = xa_be_a64_peephole(
        [
            ['cmp-i', 1, 0],
            [bcond, "gt", 10],
            ['add-i', 0, 0, 8],
            [b, 11],
            [lbl, 10],
            ['sub-i', 0, 0, 8],
            [lbl, 11],
            [ret]
        ]
    ),
    DiaCbz = xa_be_a64_peephole([[cbz, 1, 10], ['mov-rr', 0, 2], [b, 11], [lbl, 10], ['mov-rr', 0, 3], [lbl, 11], [ret]]),
    DiaHeapNo = xa_be_a64_peephole(
        [
            ['cmp-i', 1, 0],
            [bcond, "eq", 10],
            [movz, 0, 7, 0],
            [b, 11],
            [lbl, 10],
            ['ldur-x', 0, 2, 7],
            [lbl, 11],
            [ret]
        ]
    ),
    DiaNzcvNo = xa_be_a64_peephole(
        [
            ['cmp-i', 4, 5],
            [cbz, 1, 10],
            ['mov-rr', 0, 2],
            [b, 11],
            [lbl, 10],
            ['mov-rr', 0, 3],
            [lbl, 11],
            [csel, 0, 0, 4, "eq"],
            [ret]
        ]
    ),
    DiaOk = case al_truthy(xa_be_a64_ir_has_op_p(DiaBool, csel)) of
        true ->
            case (not al_truthy(xa_be_a64_ir_has_op_p(DiaBool, bcond))) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_op_p(DiaAlu, csel)) of
                        true ->
                            case (not al_truthy(xa_be_a64_ir_has_op_p(DiaAlu, bcond))) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(DiaCbz, [csel, 0, 3, 2, "eq"])) of
                                        true ->
                                            case (not al_truthy(xa_be_a64_ir_has_op_p(DiaCbz, cbz))) of
                                                true ->
                                                    case (not al_truthy(xa_be_a64_ir_has_op_p(DiaHeapNo, csel))) of
                                                        true ->
                                                            case al_truthy(xa_be_a64_ir_has_op_p(DiaHeapNo, cbz)) of
                                                                true ->
                                                                    xa_be_a64_ir_has_op_p(DiaNzcvNo, cbz);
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
    ThrIr = xa_be_a64_peep_thread_jmps(
        [
            [cbnz, 0, 10],
            [cbz, 0, 10],
            [ret],
            [lbl, 10],
            [cbz, 0, 20],
            [lbl, 11],
            [movz, 0, 1, 0],
            [ret],
            [lbl, 20],
            [movz, 0, 2, 0],
            [ret]
        ]
    ),
    ThrBpIr = xa_be_a64_peep_thread_jmps_bp(
        [
            [tbnz, 23, 63, 10],
            [tbnz, 23, 63, 30],
            [tbnz, 23, 63, 40],
            [ret],
            [lbl, 10],
            [tbnz, 23, 63, 20],
            [ret],
            [lbl, 30],
            [tbnz, 23, 63, 20],
            [ret],
            [lbl, 40],
            [tbnz, 23, 63, 10],
            [ret],
            [lbl, 20],
            [ret]
        ],
        al_put(#{}, 10, true)
    ),
    ThrOk = case al_truthy(xa_be_a64_ir_has_exact_op_p(ThrIr, [cbnz, 0, 11])) of
        true ->
            case al_truthy(xa_be_a64_ir_has_exact_op_p(ThrIr, [cbz, 0, 20])) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_exact_op_p(ThrBpIr, [tbnz, 23, 63, 10])) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_exact_op_p(ThrBpIr, [tbnz, 23, 63, 20])) of
                                true ->
                                    xa_be_a64_ir_has_exact_op_p(ThrBpIr, [tbnz, 23, 63, 40]);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    SmOut = xa_be_a64_peephole(
        [
            [movz, 5, 7, 0],
            [cbnz, 9, 11],
            ['and-r', 5, 8, 19],
            [b, 12],
            [lbl, 13],
            ['sub-i', 5, 0, 1],
            [lbl, 11],
            [lbl, 12],
            [ret]
        ]
    ),
    SmRev = xa_be_a64_peephole(
        [
            [movz, 5, 7, 0],
            [cbnz, 9, 11],
            ['and-r', 5, 8, 19],
            [b, 12],
            [lbl, 13],
            ['sub-i', 5, 0, 1],
            [lbl, 12],
            [lbl, 11],
            [ret]
        ]
    ),
    SmEnt = xa_be_a64_peephole(
        [
            [lbl, 11],
            ['add-r', 0, 0, 5],
            [cbz, 0, 12],
            [movz, 5, 7, 0],
            [cbnz, 9, 11],
            [movz, 5, 9, 0],
            [lbl, 12],
            [ret]
        ]
    ),
    SmOk = ((xa_be_a64_ir_index_exact(SmOut, [movz, 5, 7, 0], 0) >= 0) andalso
        (xa_be_a64_ir_index_exact(SmOut, [movz, 5, 7, 0], 0) < xa_be_a64_ir_index_exact(SmOut, [cbnz, 9, 12], 0)) andalso
        (xa_be_a64_ir_index_exact(SmRev, [movz, 5, 7, 0], 0) >= 0) andalso
        (xa_be_a64_ir_index_exact(SmRev, [movz, 5, 7, 0], 0) < xa_be_a64_ir_index_exact(SmRev, [cbnz, 9, 11], 0)) andalso
        (xa_be_a64_ir_index_exact(SmEnt, [movz, 5, 7, 0], 0) > xa_be_a64_ir_index_exact(SmEnt, ['add-r', 0, 0, 5], 0))),
    case ((WCcmpEq =:= 4198566436) andalso
        (WCcmpGt =:= 4198681124) andalso
        al_truthy(ChkOk) andalso
        al_truthy(ChkBadImm) andalso
        al_truthy(ChkBadNzcv) andalso
        al_truthy(Mv3Ok) andalso
        al_truthy(DiaOk) andalso
        al_truthy(ThrOk) andalso
        al_truthy(SmOk)) of
        true -> true;
        false ->
            error(("a64 r12 selftest failed: " ++ format_sexp(
    [
        weq,
        WCcmpEq,
        wgt,
        WCcmpGt,
        chk,
        ChkOk,
        bimm,
        ChkBadImm,
        bnzcv,
        ChkBadNzcv,
        mv3,
        Mv3Ok,
        dia,
        DiaOk,
        thr,
        ThrOk,
        sm,
        SmOk,
        dbool,
        DiaBool,
        dalu,
        DiaAlu,
        dcbz,
        DiaCbz,
        dheap,
        DiaHeapNo,
        dnzcv,
        DiaNzcvNo,
        smout,
        SmOut,
        smrev,
        SmRev,
        sment,
        SmEnt
    ]
)))
    end.

%% Decode the low word of a small ELF fixture's 64-bit header field using the Stage-0 reader primitives.
% local
xa_be_a64_test_read_u32(S, I) ->
    (al_at(S, I) bor (al_wrap((al_at(S, al_wrap((I + 1))) bsl 8)) bor (al_wrap((al_at(S, al_wrap((I + 2))) bsl 16)) bor al_wrap((al_at(S, al_wrap((I + 3))) bsl 24))))).

%% Exercise file/memory sizes and a data relocation to a moved standalone buffer.
% local
xa_be_a64_acr_bss_selftest() ->
    Forms = [[lbl, "_start"]],
    Ch = xa_be_a64_stream_finish_chunk(xa_be_a64_stream_add_fn_ir(Forms, 0, xa_be_a64_stream_new(0, nil))),
    RtData = [[lbl, "rt_unix_fd_tab"], [zeros, 32768]],
    UserData = [[lbl, "ptr"], [addr, "rt_unix_fd_tab"]],
    Elf = xa_be_a64_link_acr_packed([Ch], RtData, UserData),
    S = xa_chunks_to_bytes(al_cdr(Elf)),
    DataOff = xa_be_a64_test_read_u32(S, 128),
    DataVa = xa_be_a64_test_read_u32(S, 136),
    ((xa_be_a64_test_read_u32(S, 152) =:= 8) andalso
        (xa_be_a64_test_read_u32(S, 160) =:= 32784) andalso
        (al_len(S) =:= al_wrap((DataOff + 8))) andalso
        (xa_be_a64_test_read_u32(S, DataOff) =:= al_wrap((DataVa + 16)))).

%% Exercise a split pair, both GPR dependencies, and the signed scaled offset limits.
% local
xa_be_a64_r16_pair_selftest() ->
    Split = [['ldur-x', 1, 29, -16], ['add-i', 5, 2, 1], ['add-i', 6, 1, 2], ['ldur-x', 2, 29, -8]],
    Blocked = [['ldur-x', 1, 29, -16], ['add-i', 5, 1, 1], ['add-i', 6, 2, 2], ['ldur-x', 2, 29, -8]],
    OutOfRange = [['ldr-x', 1, 0, 512], [movz, 4, 1, 0], [movz, 5, 1, 0], ['ldr-x', 2, 0, 520]],
    BaseChanged = [['str-x', 1, 3, 0], ['add-i', 3, 3, 8], [movz, 4, 1, 0], ['str-x', 2, 3, 8]],
    ((xa_be_a64_peep_pair_ldst(Split, nil) =:= [['add-i', 5, 2, 1], ['ldp-off', 1, 2, 29, -2], ['add-i', 6, 1, 2]]) andalso
        (xa_be_a64_peep_pair_ldst(Blocked, nil) =:= Blocked) andalso
        (xa_be_a64_peep_pair_ldst(BaseChanged, nil) =:= BaseChanged) andalso
        (xa_be_a64_peep_pair_ldst(OutOfRange, nil) =:= OutOfRange) andalso
        (xa_be_a64_peep_pair_ldst(
            [['ldr-x', 1, 0, 512], [movz, 4, 1, 0], [movz, 5, 1, 0], ['ldr-x', 2, 0, 504]],
            nil
        ) =:= [[movz, 4, 1, 0], [movz, 5, 1, 0], ['ldp-off', 2, 1, 0, 63]])).

%% Place one branch at an exact signed displacement and check both streaming and non-streaming layout.
% local
xa_be_a64_r16_branch_limit(Op, FarOp, Limit, Delta) ->
    BitP = (Op =:= tbz),
    Br = case al_truthy(BitP) of
        true -> [Op, 0, 63, 2];
        false -> [Op, 0, 2]
    end,
    Forms = case (Delta < 0) of
        true -> [[lbl, 2], [ret], [zeros, al_wrap((al_wrap((0 - Delta)) - 4))], Br, [ret]];
        false -> [Br, [zeros, al_wrap((Delta - 4))], [lbl, 2], [ret]]
    end,
    Layout = xa_be_a64_fn_layout_fixpoint(Forms, 0, 4194304, #{}, nil),
    Raw = xa_be_a64_layout_code_fixpoint(Forms, 0, 4194304),
    Expected = case ((Delta >= al_wrap((0 - Limit))) andalso (Delta < Limit)) of
        true -> Op;
        false -> FarOp
    end,
    Pos = case (Delta < 0) of
        true -> 3;
        false -> 0
    end,
    ((al_car(al_nth(Pos, al_nth(4, Layout))) =:= Expected) andalso
        (al_car(al_nth(Pos, al_nth(2, Raw))) =:= Expected)).

%% Check both endpoints, and require a second layout round when a long CBZ pushes TBZ out of range.
% local
xa_be_a64_r16_branch_selftest() ->
    Cascade = [[tbz, 0, 63, 1], [cbnz, 1, 2], [zeros, 32756], [lbl, 1], [ret], [zeros, 1048576], [lbl, 2], [ret]],
    Wide = al_nth(4, xa_be_a64_fn_layout_fixpoint(Cascade, 0, 4194304, #{}, nil)),
    WideRaw = al_nth(2, xa_be_a64_layout_code_fixpoint(Cascade, 0, 4194304)),
    case al_truthy(xa_be_a64_r16_branch_limit(tbz, 'tbz-far', 32768, 32764)) of
        true ->
            case al_truthy(xa_be_a64_r16_branch_limit(tbz, 'tbz-far', 32768, 32768)) of
                true ->
                    case al_truthy(xa_be_a64_r16_branch_limit(tbz, 'tbz-far', 32768, -32768)) of
                        true ->
                            case al_truthy(xa_be_a64_r16_branch_limit(tbz, 'tbz-far', 32768, -32772)) of
                                true ->
                                    case al_truthy(xa_be_a64_r16_branch_limit(cbnz, 'cbnz-far', 1048576, 1048572)) of
                                        true ->
                                            case al_truthy(xa_be_a64_r16_branch_limit(cbnz, 'cbnz-far', 1048576, 1048576)) of
                                                true ->
                                                    case al_truthy(xa_be_a64_r16_branch_limit(cbnz, 'cbnz-far', 1048576, -1048576)) of
                                                        true ->
                                                            case al_truthy(xa_be_a64_r16_branch_limit(cbnz, 'cbnz-far', 1048576, -1048580)) of
                                                                true ->
                                                                    ((al_car(Wide) =:= ['tbz-far', 0, 63, 1]) andalso
                                                                        (al_car(al_cdr(Wide)) =:= ['cbnz-far', 1, 2]) andalso
                                                                        (WideRaw =:= Wide));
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

%% Verify `xa-be-a64-cold-call-sw` never clobbers a later entry-copy source register (`x1..x7`)
%% when remapping an earlier callee-saved register (e.g. `(mov-rr 19 0) (mov-rr 20 7)`).
xa_be_a64_ccsw_ec_clobber_selftest() ->
    Fr2 = al_vec([
        'a64-frame',
        nil,
        nil,
        0,
        0,
        0,
        0,
        nil,
        [["x19" | -16], ["x20" | -24]],
        nil,
        nil,
        nil,
        -48,
        -64,
        -80,
        -96,
        32,
        nil,
        nil,
        nil,
        nil,
        0,
        0,
        nil,
        24,
        nil,
        0,
        nil
    ]),
    Fr3 = al_vec([
        'a64-frame',
        nil,
        nil,
        0,
        0,
        0,
        0,
        nil,
        [["x19" | -16], ["x20" | -24], ["x21" | -32]],
        nil,
        nil,
        nil,
        -48,
        -64,
        -80,
        -96,
        32,
        nil,
        nil,
        nil,
        nil,
        0,
        0,
        nil,
        32,
        nil,
        0,
        nil
    ]),
    Body = [
        ['add-i', 8, 1, 1],
        ['add-i', 9, 2, 1],
        ['add-i', 10, 3, 1],
        ['add-i', 11, 4, 1],
        ['add-i', 12, 4, 2],
        ['add-r', 13, 8, 9],
        ['add-r', 14, 10, 11],
        ['add-r', 15, 12, 13],
        ['add-r', 0, 14, 15],
        [cbnz, 1, 99]
    ],
    Ir2 = xa_append_fast(
        [
            [lbl, "ccsw_ec2"],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['sub-i', 31, 31, 32],
            ['stur-x', 31, 29, -8],
            ['stur-x', 19, 29, -16],
            ['stur-x', 20, 29, -24],
            ['mov-rr', 19, 0],
            ['mov-rr', 20, 7]
        ],
        xa_append_fast(
            Body,
            [
                ['add-r', 0, 19, 20],
                ['str-x', 31, 28, 224],
                ['ldur-x', 19, 29, -16],
                ['ldur-x', 20, 29, -24],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret],
                [lbl, 99],
                ['mov-rr', 0, 19],
                ['mov-rr', 1, 20],
                [bl, "rt_add2"],
                ['add-r', 0, 0, 19],
                ['add-r', 0, 0, 20],
                ['str-x', 31, 28, 224],
                ['ldur-x', 19, 29, -16],
                ['ldur-x', 20, 29, -24],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]
        )
    ),
    Out2 = xa_be_a64_cold_call_sw(Ir2, Fr2, nil, nil, nil, xa_cmod_new()),
    Ok2 = case al_truthy(xa_be_a64_ir_has_exact_op_p(Out2, ['mov-rr', 6, 0])) of
        true ->
            case (not al_truthy(xa_be_a64_ir_has_exact_op_p(Out2, ['mov-rr', 7, 0]))) of
                true ->
                    case (not al_truthy(xa_be_a64_ir_has_exact_op_p(Out2, ['mov-rr', 6, 7]))) of
                        true ->
                            xa_be_a64_ir_has_exact_op_p(Out2, ['add-r', 0, 6, 7]);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Ir3 = xa_append_fast(
        [
            [lbl, "ccsw_ec3"],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['sub-i', 31, 31, 32],
            ['stur-x', 31, 29, -8],
            ['stur-x', 19, 29, -16],
            ['stur-x', 20, 29, -24],
            ['stur-x', 21, 29, -32],
            ['mov-rr', 19, 0],
            ['mov-rr', 20, 7],
            ['mov-rr', 21, 7]
        ],
        xa_append_fast(
            Body,
            [
                ['add-r', 0, 19, 20],
                ['add-r', 0, 0, 21],
                ['str-x', 31, 28, 224],
                ['ldur-x', 19, 29, -16],
                ['ldur-x', 20, 29, -24],
                ['ldur-x', 21, 29, -32],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret],
                [lbl, 99],
                ['mov-rr', 0, 19],
                ['mov-rr', 1, 20],
                [bl, "rt_add2"],
                ['add-r', 0, 0, 21],
                ['str-x', 31, 28, 224],
                ['ldur-x', 19, 29, -16],
                ['ldur-x', 20, 29, -24],
                ['ldur-x', 21, 29, -32],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]
        )
    ),
    Out3 = xa_be_a64_cold_call_sw(Ir3, Fr3, nil, nil, nil, xa_cmod_new()),
    Ok3 = case (not al_truthy(xa_be_a64_ir_has_exact_op_p(Out3, ['mov-rr', 7, 0]))) of
        true ->
            case al_truthy(xa_be_a64_ir_has_exact_op_p(Out3, ['mov-rr', 6, 0])) of
                true ->
                    xa_be_a64_ir_has_exact_op_p(Out3, ['mov-rr', 5, 7]);
                false -> nil
            end;
        false -> nil
    end,
    case al_truthy(Ok2) of true -> Ok3; false -> nil end.

%% Comprehensive AArch64 backend self-test covering ARMv8 word encodings, 2-segment & packed ELF64,
%% full/fast RA, peephole, bitmask N=0, branch widening/fusion, atomics, trampolines, and runtime shaker.
xa_be_a64_selftest() ->
    _EncoderBitPatternSpotVals = xa_be_a64_selftest_encoder_bit_pattern_spot(),
    Lmod = al_car(_EncoderBitPatternSpotVals),
    Cmod0 = al_nth(1, _EncoderBitPatternSpotVals),
    Fmap = al_nth(2, _EncoderBitPatternSpotVals),
    Irs = al_nth(3, _EncoderBitPatternSpotVals),
    IrArith = al_nth(4, _EncoderBitPatternSpotVals),
    IrReg = al_nth(5, _EncoderBitPatternSpotVals),
    Mfr = al_nth(6, _EncoderBitPatternSpotVals),
    Mfn = al_nth(7, _EncoderBitPatternSpotVals),
    CasIr = al_nth(8, _EncoderBitPatternSpotVals),
    _RawStringDataRecordsVals = xa_be_a64_selftest_raw_string_data_records(Cmod0, Fmap, CasIr),
    BadChk = al_car(_RawStringDataRecordsVals),
    BadBig = al_nth(1, _RawStringDataRecordsVals),
    BadStl = al_nth(2, _RawStringDataRecordsVals),
    BadOrd = al_nth(3, _RawStringDataRecordsVals),
    M4bSysOk = al_nth(4, _RawStringDataRecordsVals),
    IrAl = al_nth(5, _RawStringDataRecordsVals),
    IrFl = al_nth(6, _RawStringDataRecordsVals),
    IrSy = al_nth(7, _RawStringDataRecordsVals),
    TrIr = al_nth(8, _RawStringDataRecordsVals),
    TrStubs = al_nth(9, _RawStringDataRecordsVals),
    _AuditBackstopsRootGatingVals = xa_be_a64_selftest_audit_backstops_root_gating(
        Cmod0,
        Fmap,
        Mfr,
        M4bSysOk,
        IrAl,
        IrFl,
        IrSy,
        TrIr,
        TrStubs
    ),
    ShkU = al_car(_AuditBackstopsRootGatingVals),
    M4bOk = al_nth(1, _AuditBackstopsRootGatingVals),
    LimOk = al_nth(2, _AuditBackstopsRootGatingVals),
    ErNojit = al_nth(3, _AuditBackstopsRootGatingVals),
    GateOk = al_nth(4, _AuditBackstopsRootGatingVals),
    RxVm = al_nth(5, _AuditBackstopsRootGatingVals),
    RxLm = al_nth(6, _AuditBackstopsRootGatingVals),
    RxL64 = al_nth(7, _AuditBackstopsRootGatingVals),
    RxL32 = al_nth(8, _AuditBackstopsRootGatingVals),
    RxL1 = al_nth(9, _AuditBackstopsRootGatingVals),
    RxLf64 = al_nth(10, _AuditBackstopsRootGatingVals),
    RxS64 = al_nth(11, _AuditBackstopsRootGatingVals),
    RxS32 = al_nth(12, _AuditBackstopsRootGatingVals),
    RxD16 = al_nth(13, _AuditBackstopsRootGatingVals),
    RxSc3 = al_nth(14, _AuditBackstopsRootGatingVals),
    ShiftOk = al_nth(15, _AuditBackstopsRootGatingVals),
    _R3ChecksCombinedRtVals = xa_be_a64_selftest_r3_checks_combined_rt(
        ShkU,
        RxL64,
        RxL32,
        RxL1,
        RxLf64,
        RxS64,
        RxS32,
        RxD16,
        RxSc3
    ),
    RxOk = al_car(_R3ChecksCombinedRtVals),
    CbzLbls = al_nth(1, _R3ChecksCombinedRtVals),
    WCbz = al_nth(2, _R3ChecksCombinedRtVals),
    WCbnz = al_nth(3, _R3ChecksCombinedRtVals),
    WCbzFar = al_nth(4, _R3ChecksCombinedRtVals),
    BadCbz = al_nth(5, _R3ChecksCombinedRtVals),
    WidenCbz = al_nth(6, _R3ChecksCombinedRtVals),
    RtFullPr = al_nth(7, _R3ChecksCombinedRtVals),
    RtShkPr = al_nth(8, _R3ChecksCombinedRtVals),
    R3Mod = al_nth(9, _R3ChecksCombinedRtVals),
    _R4PerfCodegenChecksVals = xa_be_a64_selftest_r4_perf_codegen_checks(
        Lmod,
        Cmod0,
        Fmap,
        Irs,
        IrArith,
        IrReg,
        Mfn,
        TrIr,
        CbzLbls,
        WCbz,
        WCbnz,
        WCbzFar,
        BadCbz,
        WidenCbz,
        RtFullPr,
        RtShkPr,
        R3Mod
    ),
    IrLeafOk = al_car(_R4PerfCodegenChecksVals),
    IrLeafFr = al_nth(1, _R4PerfCodegenChecksVals),
    IrMem = al_nth(2, _R4PerfCodegenChecksVals),
    LfId2p = al_nth(3, _R4PerfCodegenChecksVals),
    R4Ok = al_nth(4, _R4PerfCodegenChecksVals),
    R3Ok = al_nth(5, _R4PerfCodegenChecksVals),
    SbTrIr = al_nth(6, _R4PerfCodegenChecksVals),
    IrClo = al_nth(4, Irs),
    AbiF64str = xa_be_a64_rt_abi("rt_f64_to_str_raw"),
    Bm0 = xa_be_a64_encode_bitmask(6148914691236517205),
    ImmBm0 = lists:reverse(xa_be_a64_emit_imm64_onto(0, 6148914691236517205, nil)),
    _R5IrsVals = xa_be_a64_selftest_r5_irs(Cmod0, Mfr, RxVm, RxLm),
    PeepOut = al_car(_R5IrsVals),
    Sd16Ir = al_nth(1, _R5IrsVals),
    OvfAddR = al_nth(2, _R5IrsVals),
    AddcNegR = al_nth(3, _R5IrsVals),
    FmaIr = al_nth(4, _R5IrsVals),
    R5Mod = al_nth(5, _R5IrsVals),
    R5Irs = al_nth(6, _R5IrsVals),
    IrR5Tst = al_nth(0, R5Irs),
    R5Ok = xa_be_a64_selftest_r5_ok(
        Cmod0,
        ErNojit,
        SbTrIr,
        IrClo,
        AbiF64str,
        Bm0,
        ImmBm0,
        PeepOut,
        Sd16Ir,
        OvfAddR,
        AddcNegR,
        FmaIr,
        R5Mod,
        R5Irs,
        IrR5Tst
    ),
    _AdversarialAuditRegressionsBjoinVals = xa_be_a64_selftest_adversarial_audit_regressions_bjoin(Cmod0, SbTrIr),
    R15Ok = al_car(_AdversarialAuditRegressionsBjoinVals),
    AdvOk = al_nth(1, _AdversarialAuditRegressionsBjoinVals),
    case (al_truthy(xa_be_a64_far_unconditional_selftest()) andalso
        al_truthy(xa_be_a64_neon_selftest()) andalso
        al_truthy(xa_be_a64_w256_selftest()) andalso
        al_truthy(xa_be_a64_scalar_dens_selftest()) andalso
        al_truthy(xa_be_a64_opt_codegen_selftest()) andalso
        al_truthy(xa_be_a64_p4_codegen_selftest()) andalso
        al_truthy(xa_be_a64_r2_codegen_selftest()) andalso
        al_truthy(xa_be_a64_r3_codegen_selftest()) andalso
        al_truthy(xa_be_a64_cmp0_tst_selftest()) andalso
        al_truthy(xa_be_a64_shcmp_reuse_selftest()) andalso
        al_truthy(xa_be_a64_r12_selftest()) andalso
        al_truthy(xa_be_a64_ccsw_ec_clobber_selftest()) andalso
        is_list(xa_be_a64_leaf_selftest()) andalso
        al_null(al_car(BadChk)) andalso
        al_null(al_car(BadBig)) andalso
        al_null(al_car(BadStl)) andalso
        al_null(al_car(BadOrd)) andalso
        al_truthy(M4bOk) andalso
        al_truthy(LimOk) andalso
        al_truthy(GateOk) andalso
        al_truthy(RxOk) andalso
        al_truthy(ShiftOk) andalso
        al_truthy(R3Ok) andalso
        al_truthy(R4Ok) andalso
        al_truthy(R5Ok) andalso
        al_truthy(AdvOk)) of
        true -> true;
        false ->
            error(("a64 selftest failed: " ++ format_sexp(
    [
        m4b,
        M4bOk,
        lim,
        LimOk,
        gate,
        GateOk,
        rx,
        RxOk,
        shift,
        ShiftOk,
        r3,
        R3Ok,
        r4,
        R4Ok,
        r5,
        R5Ok,
        r15,
        R15Ok,
        wcbz,
        WCbz,
        wcbnz,
        WCbnz,
        wcfar,
        WCbzFar,
        badcbz,
        al_car(BadCbz),
        widen,
        xa_be_a64_ir_has_op_p(al_nth(2, WidenCbz), 'cbz-far'),
        'reg-stp',
        xa_be_a64_ir_has_op_p(IrReg, 'stp-pre'),
        'leaf-stp',
        xa_be_a64_ir_has_op_p(IrLeafOk, 'stp-pre'),
        'lfr-stp',
        xa_be_a64_ir_has_op_p(IrLeafFr, 'stp-pre'),
        lfid,
        LfId2p,
        c0id,
        xa_cmod_xcmid(Cmod0),
        'arith-csel',
        xa_be_a64_ir_has_op_p(IrArith, csel),
        'leaf-csel',
        xa_be_a64_ir_has_op_p(IrLeafOk, csel),
        'leaf-ir',
        IrLeafOk,
        'mem-ir',
        IrMem,
        w64,
        xa_be_a64_inst_word(['ldr-rx', 0, 1, 2, 1], 0, #{}),
        w32,
        xa_be_a64_inst_word(['ldrsw-rx', 0, 1, 2, 1], 0, #{}),
        ws64,
        xa_be_a64_inst_word(['str-rx', 0, 1, 2, 0], 0, #{}),
        l64,
        RxL64,
        l32,
        RxL32,
        l1,
        RxL1,
        lf64,
        RxLf64,
        s64,
        RxS64,
        s32,
        RxS32,
        d16,
        RxD16,
        sc3,
        RxSc3
    ]
)))
    end.

%% Verify AArch64 `raw-mv` peephole/liveness/RCS invariants: `(str-x 31 28 224)` after an unknown call must NEVER kill
%% live `x1..x7` return lanes, enable `ret1-m` `fold-mov-cmp-br`, or narrow the RCS/peephole `ret` exit-live masks.
%% Every case also runs the legacy (`raw-mv-p = nil`) path and requires it to differ, so no check passes vacuously.
xa_be_a64_raw_mv_peep_selftest() ->
    DceIr = [
        [lbl, "rmv_dce"],
        [bl, "xfn_rmv_callee"],
        ['str-x', 31, 28, 224],
        [movz, 1, 5, 0],
        [movz, 2, 7, 0],
        [ret]
    ],
    DceRmv = xa_be_a64_peephole_core_sv_ex(DceIr, -1000000000, true, nil, nil, true),
    DceSv = xa_be_a64_peephole_core_sv_ex(DceIr, -1000000000, true, nil, nil, nil),
    R1Ir = [
        [lbl, "rmv_ret1"],
        ['mov-rr', 1, 0],
        ['cmp-i', 1, 0],
        [bcond, "eq", 10],
        [movz, 1, 9, 0],
        [ret],
        [lbl, 10],
        ['str-x', 31, 28, 224],
        [ret]
    ],
    R1Rmv = xa_be_a64_peephole_core_sv_ex(R1Ir, -1000000000, true, nil, nil, true),
    R1Sv = xa_be_a64_peephole_core_sv_ex(R1Ir, -1000000000, true, nil, nil, nil),
    ExIr = [[lbl, "rmv_ex"], [bl, "xfn_rmv_callee"], ['str-x', 31, 28, 224], [ret]],
    PbRmv = al_car(al_nth(0, xa_be_a64_peep_split_blks_ex(
    ExIr,
    0,
    nil,
    nil,
    nil,
    0,
    0,
    477630463,
    477626369,
    nil,
    true,
    nil,
    #{},
    nil
))),
    PbSv = al_car(al_nth(0, xa_be_a64_peep_split_blks_ex(
    ExIr,
    0,
    nil,
    nil,
    nil,
    0,
    0,
    477630463,
    477626369,
    nil,
    nil,
    nil,
    #{},
    nil
))),
    RbRmv = al_car(al_car(xa_be_a64_rcs_split_blks_ex(ExIr, 0, nil, nil, nil, 0, 0, 0, nil, true, #{}, nil))),
    RbSv = al_car(al_car(xa_be_a64_rcs_split_blks_ex(ExIr, 0, nil, nil, nil, 0, 0, 0, nil, nil, #{}, nil))),
    case al_truthy(xa_be_a64_ir_has_exact_op_p(DceRmv, [movz, 1, 5, 0])) of
        true ->
            case al_truthy(xa_be_a64_ir_has_exact_op_p(DceRmv, [movz, 2, 7, 0])) of
                true ->
                    case (not al_truthy(xa_be_a64_ir_has_exact_op_p(DceSv, [movz, 1, 5, 0]))) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_exact_op_p(R1Rmv, ['mov-rr', 1, 0])) of
                                true ->
                                    ((not al_truthy(xa_be_a64_ir_has_exact_op_p(R1Sv, ['mov-rr', 1, 0]))) andalso
                                        (al_nth(5, PbRmv) =:= 536346879) andalso
                                        (al_nth(5, PbSv) =:= 536346625) andalso
                                        (al_nth(5, RbRmv) =:= 536346879) andalso
                                        (al_nth(5, RbSv) =:= 536346625));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Check segment of `xa-be-a64-selftest`: Encoder bit-pattern spot checks
%% Evaluates bindings `_r16-pair` through `_e4d` in order and returns the list (lmod cmod0 fmap irs ir-arith ir-reg mfr mfn cas-ir) consumed by later checks.
% local
xa_be_a64_selftest_encoder_bit_pattern_spot() ->
    _R16Pair = case al_truthy(xa_be_a64_r16_pair_selftest()) of
        true -> true;
        false -> error("a64 R16 pairing selftest failed")
    end,
    _R16Branch = case al_truthy(xa_be_a64_r16_branch_selftest()) of
        true -> true;
        false -> error("a64 R16 branch range selftest failed")
    end,
    _RawMvPeep = case al_truthy(xa_be_a64_raw_mv_peep_selftest()) of
        true -> true;
        false -> error("a64 raw-mv peephole selftest failed")
    end,
    _AcrBssCheck = case al_truthy(xa_be_a64_acr_bss_selftest()) of
        true -> true;
        false -> error("a64 ACR BSS layout selftest failed")
    end,
    _TailFrameCheck = xa_be_x64_tail_frame_selftest(true),
    _LocalPeepCheck = case al_truthy(xa_be_a64_r5_local_peep_selftest()) of
        true -> true;
        false -> error("a64 R5 local peephole selftest failed")
    end,
    _PcMixedCheck = case al_truthy(xa_be_a64_parcopy_mixed_selftest()) of
        true -> true;
        false -> error("a64 mixed GPR/FP parcopy selftest failed")
    end,
    _Cmp0TstCheck = xa_be_a64_cmp0_tst_selftest(),
    _P9PeepCheck = xa_be_a64_p9_peep_selftest(),
    _RotateCheck = xa_be_a64_rotate_selftest(),
    _MmioCheck = xa_be_a64_mmio_selftest(),
    _R11PeepFail = xa_be_a64_r11_peep_edge_selftest(),
    _R11PeepCheck = case (_R11PeepFail =:= nil orelse _R11PeepFail =:= []) of
        true -> true;
        false -> error(("a64 R11 peephole edge selftest failed: " ++ _R11PeepFail))
    end,
    _R6Check = case al_truthy(xa_be_a64_r6_codegen_selftest()) of
        true -> true;
        false -> error("a64 R6 codegen selftest failed")
    end,
    WRet = xa_be_a64_inst_word([ret], 4194480, nil),
    WSvc = xa_be_a64_inst_word([svc, 0], 4194480, nil),
    WCmpAsr63 = xa_be_a64_inst_word(['cmp-r-asr63', 16, 0], 4194480, nil),
    WCmpsp = xa_be_a64_inst_word(['cmp-sp', 31, 16], 4194480, nil),
    WCnt = xa_be_a64_inst_word(['cnt-8b', 31, 31], 4194480, nil),
    WAddext = xa_be_a64_inst_word(['add-ext', 31, 31, 16], 4194480, nil),
    WSubext = xa_be_a64_inst_word(['sub-ext', 31, 31, 16], 4194480, nil),
    WBrk = xa_be_a64_inst_word([brk, 1], 4194480, nil),
    WDccvau = xa_be_a64_inst_word(['dc-cvau', 16], 4194480, nil),
    WIcivau = xa_be_a64_inst_word(['ic-ivau', 16], 4194480, nil),
    WCtr = xa_be_a64_inst_word(['mrs-ctr-el0', 11], 4194480, nil),
    LblsT = al_put(#{}, "t", [4259840]),
    WAdrp = xa_be_a64_adrp_words(0, "t", 4194480, LblsT),
    EncOk = ((WRet == 3596551104) andalso
        (WSvc == 3556769793) andalso
        (WCmpAsr63 == 3951099423) andalso
        (WCmpsp == 3945817087) andalso
        (WCnt == 237001727) andalso
        (WAddext == 2335204351) andalso
        (WSubext == 3408946175) andalso
        (WBrk == 3558866976) andalso
        (WDccvau == 3574299440) andalso
        (WIcivau == 3574297904) andalso
        (WCtr == 3577413675) andalso
        (al_car(WAdrp) == 2415919232) andalso
        (al_cdr(WAdrp) == 2432696320)),
    _E1 = case al_truthy(EncOk) of
        true -> nil;
        false -> error(("enc-ok failed: cmp-asr63=" ++ al_str(WCmpAsr63)))
    end,
    RawElf = xa_be_a64_emit_raw_elf([[label, "_start"], [movz, 0, 42, 0], [movz, 8, 93, 0], [svc, 0], [ret]]),
    Seg2Elf = xa_be_a64_emit_elf(
        [[lbl, "_start"], ['adr-lbl', 0, "msg"], [movz, 0, 0, 0], [movz, 8, 94, 0], [svc, 0]],
        [[lbl, "msg"], [bytes, "ok"], [zeros, 6]],
        0
    ),
    _E2 = case ((al_car(RawElf) > 120) andalso
        (al_car(Seg2Elf) > 176) andalso
        (al_car(Seg2Elf) < 65536) andalso
        (xa_be_a64_data_seg_layout(290001, 4194304) =:= al_cons(290016, 4549856)) andalso
        (xa_be_a64_data_seg_layout(65536, 4194304) =:= al_cons(65536, 4259840))) of
        true -> nil;
        false -> error("elf size check failed")
    end,
    Pr = xa_air_parse_str(xa_be_a64_selftest_src()),
    Hmod = case al_truthy(al_car(Pr)) of
        true -> al_cdr(Pr);
        false -> error(("selftest parse error: " ++ al_cdr(Pr)))
    end,
    Lr = xa_air_h2l_mod(Hmod),
    Lmod = case al_truthy(xa_air_err_p(Lr)) of
        true -> error(al_cdr(Lr));
        false -> al_cdr(Lr)
    end,
    Cmod0 = xa_cmod_new(),
    Fmap = al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(#{}, "reg_fixes", ["xfn_reg_fixes", "xclo_reg_fixes", 3]), "m3_features", ["xfn_m3_features", "xclo_m3_features", 2]), "tail_fp_swap", ["xfn_tail_fp_swap", "xclo_tail_fp_swap", 2]), "tail_fp_target", ["xfn_tail_fp_target", "xclo_tail_fp_target", 2]), "sys_demo", ["xfn_sys_demo", "xclo_sys_demo", 3]), "arena_catch_mv", ["xfn_arena_catch_mv", "xclo_arena_catch_mv", 2]), "simd_mem", ["xfn_simd_mem", "xclo_simd_mem", 2]), "fp10_mix", ["xfn_fp10_mix", "xclo_fp10_mix", 11]), "arith_ops", ["xfn_arith_ops", "xclo_arith_ops", 4]), "helper", ["xfn_helper", "xclo_helper", 7]),
    CrFull = xa_be_a64_compile_mod_opts(Lmod, Fmap, Cmod0, nil, nil),
    CrFast = xa_be_a64_compile_mod_opts(Lmod, Fmap, Cmod0, true, nil),
    _FullChk = case al_truthy(xa_air_err_p(CrFull)) of
        true -> error(al_cdr(CrFull));
        false -> nil
    end,
    _FastChk = case al_truthy(xa_air_err_p(CrFast)) of
        true -> error(al_cdr(CrFast));
        false -> nil
    end,
    PrPriv = xa_air_parse_str(xa_be_a64_selftest_priv_src()),
    PrivMod = case al_truthy(al_car(PrPriv)) of
        true -> al_cdr(PrPriv);
        false -> error(("priv parse error: " ++ al_cdr(PrPriv)))
    end,
    CrPriv = xa_be_a64_compile_mod_opts(PrivMod, Fmap, Cmod0, nil, true),
    _PrivChk = case al_truthy(xa_air_err_p(CrPriv)) of
        true -> error(al_cdr(CrPriv));
        false -> nil
    end,
    Irs = al_nth(0, al_cdr(CrFull)),
    Pirs = al_nth(0, al_cdr(CrPriv)),
    IrArith = al_nth(1, Irs),
    IrReg = al_nth(8, Irs),
    IrSys = al_nth(0, Pirs),
    IrOk = case al_truthy(xa_be_a64_ir_has_op_p(IrArith, smulh)) of
        true ->
            case al_truthy(xa_be_a64_ir_has_op_p(IrArith, 'cmp-r-asr63')) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_lbl_ref_p(IrArith, "rt_sb_stack_err")) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_op_p(IrArith, 'fadd-d')) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_op_p(IrArith, 'fcvtzs-xd')) of
                                        true ->
                                            case al_truthy(xa_be_a64_ir_has_op_p(IrSys, svc)) of
                                                true ->
                                                    case al_truthy(xa_be_a64_ir_has_lbl_def_p(IrSys, "my_sys_alias")) of
                                                        true ->
                                                            case (not al_truthy(xa_be_a64_ir_has_lbl_ref_p(IrSys, "rt_sb_stack_err"))) of
                                                                true ->
                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(IrReg, ['fmov-dx', 30, 17])) of
                                                                        true ->
                                                                            ((not al_truthy(xa_be_a64_ir_has_exact_op_p(IrReg, ['fmov-dx', 30, 16]))) andalso
                                                                                (xa_be_a64_ir_count_op_loop(IrReg, 'fcvt-ds', 0) =:= 1));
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
    _E3 = case al_truthy(IrOk) of
        true -> nil;
        false -> error("ir-ok check failed")
    end,
    Mfr = al_vec([
        'a64-frame',
        nil,
        nil,
        0,
        0,
        0,
        0,
        nil,
        nil,
        nil,
        nil,
        al_put(#{}, 0, -32),
        -48,
        -64,
        -80,
        -96,
        96,
        #{},
        nil,
        #{},
        nil,
        0,
        0,
        #{},
        nil,
        #{}
    ]),
    Mfn = xa_air_mk_fn("m", nil, nil, nil, nil, nil, #{}, nil, #{}, nil),
    CvtVm = al_put(al_put(#{}, "fx", 1), "d", 0),
    CvtLm = al_put(al_put(#{}, 1, "d0"), 0, ['raw-slot', 0]),
    CvtCtx = al_vec([Fmap, #{}, CvtLm, CvtVm, Mfr, nil, #{}, #{}, #{}, nil]),
    CvtIns = xa_air_mk_inst([["d", "i64"]], "l.cvt.i64.f64", [[var, "fx"]], nil, nil, nil),
    CvtIr = lists:reverse(al_nth(0, xa_be_a64_lower_inst(CvtIns, 0, Mfn, CvtCtx, [nil, nil, Cmod0]))),
    CvtOk = case al_truthy(xa_be_a64_ir_has_exact_op_p(CvtIr, ['adds-i', 31, 17, 1])) of
        true ->
            (not al_truthy(xa_be_a64_ir_has_exact_op_p(CvtIr, ['adds-i', 17, 17, 1])));
        false -> nil
    end,
    _E4a = case al_truthy(CvtOk) of
        true -> nil;
        false -> error("l.cvt.i64.f64 spilled dst check failed")
    end,
    CasVm = al_put(al_put(al_put(al_put(al_put(#{}, "n", 4), "o", 3), "p", 2), "ok", 1), "d", 0),
    CasLm = al_put(al_put(al_put(al_put(al_put(#{}, 4, "x3"), 3, "x2"), 2, "x11"), 1, "x1"), 0, "x0"),
    CasIr = lists:reverse(al_nth(0, xa_be_a64_emit_atomic(
    "cas",
    "i64",
    [["d", "i64"], ["ok", "b1"]],
    [[var, "p"], [i, 0], [var, "o"], [var, "n"]],
    CasLm,
    CasVm,
    Mfr,
    #{},
    [nil, nil, Cmod0]
))),
    CasOk = ((not al_truthy(xa_be_a64_ir_has_exact_op_p(CasIr, ['stur-x', 11, 29, -48]))) andalso
        (not al_truthy(xa_be_a64_ir_has_exact_op_p(CasIr, ['stur-x', 11, 29, -64]))) andalso
        (not al_truthy(xa_be_a64_ir_has_exact_op_p(CasIr, ['stur-x', 11, 29, -80]))) andalso
        (not al_truthy(xa_be_a64_ir_has_exact_op_p(CasIr, ['str-x', 11, 31, 0])))),
    _E4b = case al_truthy(CasOk) of
        true -> nil;
        false -> error("l.cas x11 preservation check failed")
    end,
    LepSt = xa_be_a64_load_extra_params(true, nil, Mfr, [nil, nil, Cmod0]),
    _E4c = case al_truthy(xa_be_a64_ir_has_exact_op_p(al_nth(0, LepSt), ['str-x', 31, 28, 200])) of
        true -> nil;
        false -> error("load-extra-params stale [x28+200] check failed")
    end,
    QfR = xa_be_a64_init_qval(al_f64(1.5), 0, 0, Cmod0, nil),
    QvR = xa_be_a64_init_qval(xa_be_a64_norm_qval(al_vec([10, al_vec([20, 30])])), 0, 0, Cmod0, nil),
    _E4d = case (al_pairp(al_nth(2, QfR)) andalso
        al_truthy(begin
            Qfi = al_car(al_nth(2, QfR)),
            ((al_car(Qfi) =:= 'adr-lbl-add') andalso (al_nth(1, Qfi) =:= 0) andalso (al_nth(3, Qfi) =:= 5))
        end) andalso
        (al_nth(0, QvR) >= 4)) of
        true -> nil;
        false -> error("init-qval f64/nested-vec check failed")
    end,
    [Lmod, Cmod0, Fmap, Irs, IrArith, IrReg, Mfr, Mfn, CasIr].

%% Check segment of `xa-be-a64-selftest`: Raw string .data records (rt_d_w2p_proc_task "/proc/self/task/" is 16 bytes) must end 8...
%% Evaluates bindings `sg17-ir` through `tr-stubs` in order and returns the list (bad-chk bad-big bad-stl bad-ord m4b-sys-ok ir-al ir-fl ir-sy tr-ir tr-stubs) consumed by later checks.
% local
xa_be_a64_selftest_raw_string_data_records(Cmod0, Fmap, CasIr) ->
    Sg17Ir = lists:reverse(al_nth(0, xa_be_a64_store_gpr(al_cons(mem, -300), 17, [nil, nil, Cmod0]))),
    _E4e = case (al_truthy(xa_be_a64_ir_has_exact_op_p(Sg17Ir, ['str-x', 16, 31, 0])) andalso
        al_truthy(xa_be_a64_ir_has_exact_op_p(Sg17Ir, ['ldr-x', 16, 31, 0])) andalso
        al_truthy(xa_be_a64_ir_has_exact_op_p(Sg17Ir, ['str-x', 17, 16, 0]))) of
        true -> nil;
        false -> error("store-gpr x17 deep-slot x16 save/restore check failed")
    end,
    _E4f = case (al_truthy(xa_be_a64_ir_has_exact_op_p(CasIr, ['stp-pre', 14, 15, 31, -2])) andalso
        al_truthy(xa_be_a64_ir_has_exact_op_p(CasIr, ['ldp-post', 14, 15, 31, 2])) andalso
        (not al_truthy(xa_be_a64_ir_has_exact_op_p(CasIr, ['stur-x', 14, 29, -80])))) of
        true -> nil;
        false -> error("emit-atomic t2/t3 stack save check failed")
    end,
    SpOffIr = lists:reverse(xa_be_a64_emit_store_off_onto(x, 17, 31, -300, 31, nil)),
    _E4g = case al_truthy(xa_be_a64_ir_has_exact_op_p(SpOffIr, ['sub-i', 15, 31, 284])) of
        true -> nil;
        false -> error("emit-store-off-onto rn=31 offset adjust check failed")
    end,
    _E4h = case (al_truthy(xa_be_a64_raw_str_align_ok_p(24)) andalso al_truthy(xa_be_a64_bclo_align_ok_p())) of
        true -> nil;
        false -> error("raw string / static closure .data 8-byte alignment check failed")
    end,
    BadChk = xa_be_a64_check_ir_opts([[lbl, "f"], [ret]], nil, 0, nil),
    BadBig = xa_be_a64_check_ir_opts([[lbl, "f"], [movz, 0, 184467440737095516160, 0], [ret]], nil, 0, true),
    BadStl = xa_be_a64_check_ir_opts([[lbl, "f"], ['stlxr-x', 8, 8, 9], [ret]], nil, 0, true),
    BadOrd = xa_be_a64_check_ir_opts(
        [[lbl, "f"], ['mov-rr', 29, 31], ['stp-pre', 29, 30, 31, -2], [ret]],
        true,
        0,
        true
    ),
    M4bSysOk = ((xa_be_a64_sys_num("fchmod") =:= 52) andalso
        (xa_be_a64_sys_num("fchmodat") =:= 53) andalso
        (xa_be_a64_sys_num("prctl") =:= 167) andalso
        (xa_be_a64_sys_num("accept4") =:= 242) andalso
        (xa_be_a64_sys_num("prlimit64") =:= 261) andalso
        (xa_be_a64_sys_num("seccomp") =:= 277) andalso
        (xa_be_a64_sys_num("statx") =:= 291) andalso
        (xa_be_a64_sys_num("close_range") =:= 436)),
    M4bSrc = "(air-module m4b_a64_mod (attrs privileged)\n              (func m4b_alloca_fn ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 9))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_fn ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys_fn ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))",
    M4bPr = xa_air_parse_str(M4bSrc),
    M4bMod = case al_truthy(al_car(M4bPr)) of
        true -> al_cdr(M4bPr);
        false -> error(("m4b a64 parse: " ++ al_cdr(M4bPr)))
    end,
    M4bCr = xa_be_a64_compile_mod_opts(M4bMod, Fmap, Cmod0, nil, true),
    _M4bChk = case al_truthy(xa_air_err_p(M4bCr)) of
        true -> error(al_cdr(M4bCr));
        false -> nil
    end,
    M4bIrs = al_nth(0, al_cdr(M4bCr)),
    IrAl = al_nth(0, M4bIrs),
    IrFl = al_nth(1, M4bIrs),
    IrSy = al_nth(2, M4bIrs),
    TrIr = xa_be_a64_trampoline_ir(),
    TrStubs = [
        [lbl, "rt_sigaction_ign_pipe"],
        [ret],
        [lbl, "rt_init_main_stk"],
        [ret],
        [lbl, "rt_w1s_init_heap"],
        [ret],
        [lbl, "rt_intern_buf"],
        [ret],
        [lbl, "xa_init_program"],
        [ret],
        [lbl, "rt_freeze_const_globals"],
        [ret],
        [lbl, "rt_w1s_str_from_cstr"],
        [ret],
        [lbl, "rt_b_cons"],
        [ret],
        [lbl, "rt_sandbox_worker_main"],
        [ret],
        [lbl, "rt_find_export"],
        [ret],
        [lbl, "rt_b_string_to_number"],
        [ret],
        [lbl, "rt_b_parse_lisp"],
        [ret],
        [lbl, "rt_cli_args_list"],
        [ret],
        [lbl, "rt_b_car"],
        [ret],
        [lbl, "rt_b_cdr"],
        [ret],
        [lbl, "rt_b_reverse"],
        [ret],
        [lbl, "rt_apply_list"],
        [ret],
        [lbl, "rt_b_format_sexp"],
        [ret],
        [lbl, "rt_write_cstr"],
        [ret],
        [lbl, "rt_gc_run"],
        [ret],
        [lbl, "rt_err_notfn"],
        [ret],
        [lbl, "rt_err_arity"],
        [ret],
        [lbl, "rt_err_arity_clo"],
        [ret],
        [lbl, "rt_err_type"],
        [ret],
        [lbl, "rt_err_i64_val"],
        [ret],
        [lbl, "rt_err_not_vec"],
        [ret],
        [lbl, "rt_sb_stack_err"],
        [ret],
        [lbl, "rt_err_catch_depth"],
        [ret],
        [lbl, "rt_arena_unwind_to"],
        [ret],
        [lbl, "rt_arena_unwind_to_depth"],
        [ret],
        [lbl, "rt_b_vec"],
        [ret],
        [lbl, "rt_fatal_str"],
        [ret],
        [lbl, "rt_cli_file_arg"],
        [ret],
        [lbl, "rt_cli_aln_file_arg"],
        [ret],
        [lbl, "rt_cli_aln_manifest"],
        [ret],
        [lbl, "rt_cli_env_telemetry"],
        [ret],
        [lbl, "rt_cli_validate_flags"],
        [ret],
        [lbl, "rt_cli_run_repl"],
        [ret],
        [lbl, "rt_cli_run_comp_daemon"],
        [ret],
        [lbl, "rt_cli_emit_result"],
        [ret],
        [lbl, "rt_print_profile"],
        [ret],
        [lbl, "rt_w2s_jit_cli_exec"],
        [ret],
        [lbl, "rt_w2s_jit_cli_cleanup"],
        [ret]
    ],
    [BadChk, BadBig, BadStl, BadOrd, M4bSysOk, IrAl, IrFl, IrSy, TrIr, TrStubs].

%% Check segment of `xa-be-a64-selftest`: Audit backstops, root gating, and reg-offset loadx/storex checks
%% Evaluates bindings `tr-elf` through `shift-ok` in order and returns the list (shk-u m4b-ok lim-ok er-nojit gate-ok rx-vm rx-lm rx-l64 rx-l32 rx-l1 rx-lf64 rx-s64 rx-s32 rx-d16 rx-sc3 shift-ok) consumed by later checks.
% local
xa_be_a64_selftest_audit_backstops_root_gating(Cmod0, Fmap, Mfr, M4bSysOk, IrAl, IrFl, IrSy, TrIr, TrStubs) ->
    TrElf = xa_be_a64_emit_elf(
        xa_append_fast(TrIr, TrStubs),
        xa_append_fast(
            xa_be_a64_rt_data_for(nil),
            [[lbl, "xa_exports_table"], [u64, 0], [u64, 0], [u64, 0], [lbl, "xa_prof_table"], [u64, 0]]
        ),
        0
    ),
    ShkUPr = xa_air_parse_str("(air-module shk_u (func f ((a val) (b val)) -> (val) (attrs (effects read write alloc) (caps)) (block entry ((a val) (b val)) (= (p val) (call.rt (sym rt_b_cons) a b)) (ret p))))"),
    ShkU = case al_truthy(al_car(ShkUPr)) of
        true -> al_cdr(ShkUPr);
        false -> error("shk_u parse")
    end,
    ShkRt = xa_be_a64_shake_rt_fns(ShkU, xa_air_rt_core_mod("aarch64"), nil),
    ShkFns = xa_air_mod_funcs(ShkRt),
    M4bOk = case al_truthy(M4bSysOk) of
        true ->
            case al_truthy(xa_be_a64_ir_has_op_p(IrAl, 'stp-pre')) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_op_p(IrAl, 'sub-i')) of
                        true ->
                            case al_truthy(al_car(xa_be_a64_check_ir_opts(IrAl, nil, 0, nil))) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_op_p(IrFl, 'mrs-ctr-el0')) of
                                        true ->
                                            case al_truthy(xa_be_a64_ir_has_op_p(IrFl, 'dc-cvau')) of
                                                true ->
                                                    case al_truthy(xa_be_a64_ir_has_op_p(IrFl, 'dsb-ish')) of
                                                        true ->
                                                            case al_truthy(xa_be_a64_ir_has_op_p(IrFl, 'ic-ivau')) of
                                                                true ->
                                                                    case al_truthy(xa_be_a64_ir_has_op_p(IrFl, isb)) of
                                                                        true ->
                                                                            case al_truthy(al_car(xa_be_a64_check_ir_opts(IrFl, nil, 0, nil))) of
                                                                                true ->
                                                                                    case al_truthy(xa_be_a64_ir_has_op_p(IrSy, svc)) of
                                                                                        true ->
                                                                                            case al_truthy(al_car(xa_be_a64_check_ir_opts(IrSy, nil, 0, nil))) of
                                                                                                true ->
                                                                                                    case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_call_clo")) of
                                                                                                        true ->
                                                                                                            case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_tail_guard")) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_tail_guard_chk")) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_call_clo_vec")) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_clone_thread")) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_jit_invoke_tramp")) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_sb_longjmp")) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_b_xa_try")) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_try_catch")) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, "rt_unwind_return")) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case (al_car(TrElf) > 176) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(al_nth(3, xa_be_a64_rt_abi("rt_b_i64_vec_ref"))) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case (al_nth(1, xa_be_a64_rt_abi("rt_call_clo_vec")) =:= 2) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case (al_nth(1, xa_be_a64_rt_abi("rt_clone_thread")) =:= 4) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case (al_nth(1, xa_be_a64_rt_abi("rt_jit_invoke_tramp")) =:= 7) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case (al_nth(1, xa_be_a64_rt_abi("rt_sb_longjmp")) =:= 1) of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case (not al_null(xa_air_rt_find_fn(ShkFns, "rt_b_cons"))) of
                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                            case (not al_null(xa_air_rt_find_fn(ShkFns, "rt_gc_run"))) of
                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                    case al_null(xa_air_rt_find_fn(ShkFns, "rt_b_reverse")) of
                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(TrIr, [movz, 17, 65520, 0])) of
                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(TrIr, [movk, 17, 253, 1])) of
                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(TrIr, ['str-x', 17, 16, 4040])) of
                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(TrIr, ['mov-rr', 17, 31])) of
                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(TrIr, ['cmp-r', 16, 17])) of
                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                    case (not al_truthy(xa_be_a64_ir_has_exact_op_p(TrIr, ['cmp-r', 16, 31]))) of
                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, ".La_ccv_nomv")) of
                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, ".La_ccv_stk_ok")) of
                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_lbl_def_p(TrIr, ".La_cli_chk_raw")) of
                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_lbl_def_p(xa_be_a64_rt_data_for(nil), "rt_opt_sbworker")) of
                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                            xa_be_a64_ir_has_exact_op_p(
                                                                                                                                                                                                                                                                                                                                                al_cdr(xa_be_a64_init_program_ir(Cmod0, "helper", Fmap)),
                                                                                                                                                                                                                                                                                                                                                [bcond, "ne", ".La_skip_top"]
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
            end;
        false -> nil
    end,
    LimOk = case al_truthy(xa_be_a64_mv_off_ok_p(11)) of
        true ->
            case (not al_truthy(xa_be_a64_mv_off_ok_p(12))) of
                true ->
                    case al_truthy(xa_be_a64_fp_ret_count_ok_p(8)) of
                        true ->
                            case (not al_truthy(xa_be_a64_fp_ret_count_ok_p(9))) of
                                true ->
                                    case al_truthy(xa_be_a64_extra_arg_slot_ok_p(1023, gpr)) of
                                        true ->
                                            case (not al_truthy(xa_be_a64_extra_arg_slot_ok_p(1024, gpr))) of
                                                true ->
                                                    case al_truthy(xa_be_a64_extra_arg_slot_ok_p(1022, simd)) of
                                                        true ->
                                                            (not al_truthy(xa_be_a64_extra_arg_slot_ok_p(1023, simd)));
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
    ErNojit = xa_be_a64_extra_roots(Cmod0, nil, nil),
    ErJit = xa_be_a64_extra_roots(Cmod0, nil, true),
    StubsNj = xa_be_a64_unused_jit_cli_stubs(ShkRt),
    GateOk = case (not al_truthy(xa_be_a64_in_list_p("rt_sandbox_worker_main", ErNojit))) of
        true ->
            case (not al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_exec", ErNojit))) of
                true ->
                    case (not al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_cleanup", ErNojit))) of
                        true ->
                            case al_truthy(xa_be_a64_in_list_p("rt_cli_file_arg", ErNojit)) of
                                true ->
                                    case al_truthy(xa_be_a64_in_list_p("rt_cli_aln_file_arg", ErNojit)) of
                                        true ->
                                            case al_truthy(xa_be_a64_in_list_p("rt_cli_emit_result", ErNojit)) of
                                                true ->
                                                    case al_truthy(xa_be_a64_in_list_p("rt_b_format_sexp", ErNojit)) of
                                                        true ->
                                                            case al_truthy(xa_be_a64_in_list_p("rt_b_parse_lisp", ErNojit)) of
                                                                true ->
                                                                    case al_truthy(xa_be_a64_in_list_p("rt_cli_args_list", ErNojit)) of
                                                                        true ->
                                                                            case al_truthy(xa_be_a64_in_list_p("rt_sandbox_worker_main", ErJit)) of
                                                                                true ->
                                                                                    case al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_exec", ErJit)) of
                                                                                        true ->
                                                                                            case al_truthy(xa_be_a64_in_list_p("rt_w2s_jit_cli_cleanup", ErJit)) of
                                                                                                true ->
                                                                                                    case al_truthy(xa_be_a64_ir_has_lbl_def_p(StubsNj, "rt_sandbox_worker_main")) of
                                                                                                        true ->
                                                                                                            case al_truthy(xa_be_a64_ir_has_lbl_def_p(StubsNj, "rt_w2s_jit_cli_exec")) of
                                                                                                                true ->
                                                                                                                    xa_be_a64_ir_has_lbl_def_p(StubsNj, "rt_w2s_jit_cli_cleanup");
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
    RxVm = al_put(al_put(al_put(#{}, "v", 2), "i", 1), "b", 0),
    RxLm = al_put(al_put(al_put(#{}, 2, "x2"), 1, "x1"), 0, "x0"),
    RxL64 = lists:reverse(al_nth(0, xa_be_a64_emit_loadx(
    al_cons(gpr, 2),
    [['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 8], ['imm-i', 0]],
    "i64",
    RxLm,
    RxVm,
    Mfr,
    #{},
    [nil, nil, Cmod0]
))),
    RxL32 = lists:reverse(al_nth(0, xa_be_a64_emit_loadx(
    al_cons(gpr, 2),
    [['imm-type', "i32"], [var, "b"], [var, "i"], ['imm-i', 4], ['imm-i', 0]],
    "i32",
    RxLm,
    RxVm,
    Mfr,
    #{},
    [nil, nil, Cmod0]
))),
    RxL1 = lists:reverse(al_nth(0, xa_be_a64_emit_loadx(
    al_cons(gpr, 2),
    [['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 1], ['imm-i', 0]],
    "i64",
    RxLm,
    RxVm,
    Mfr,
    #{},
    [nil, nil, Cmod0]
))),
    RxLf64 = lists:reverse(al_nth(0, xa_be_a64_emit_loadx(
    al_cons(fpr, 0),
    [['imm-type', "f64"], [var, "b"], [var, "i"], ['imm-i', 8], ['imm-i', 0]],
    "f64",
    RxLm,
    RxVm,
    Mfr,
    #{},
    [nil, nil, Cmod0]
))),
    RxS64 = lists:reverse(al_nth(0, xa_be_a64_emit_storex(
    [['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 8], ['imm-i', 0], [var, "v"]],
    #{},
    RxLm,
    RxVm,
    Mfr,
    #{},
    [nil, nil, Cmod0]
))),
    RxS32 = lists:reverse(al_nth(0, xa_be_a64_emit_storex(
    [['imm-type', "i32"], [var, "b"], [var, "i"], ['imm-i', 4], ['imm-i', 0], [var, "v"]],
    #{},
    RxLm,
    RxVm,
    Mfr,
    #{},
    [nil, nil, Cmod0]
))),
    RxD16 = lists:reverse(al_nth(0, xa_be_a64_emit_loadx(
    al_cons(gpr, 2),
    [['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 8], ['imm-i', 16]],
    "i64",
    RxLm,
    RxVm,
    Mfr,
    #{},
    [nil, nil, Cmod0]
))),
    RxSc3 = lists:reverse(al_nth(0, xa_be_a64_emit_loadx(
    al_cons(gpr, 2),
    [['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 3], ['imm-i', 0]],
    "i64",
    RxLm,
    RxVm,
    Mfr,
    #{},
    [nil, nil, Cmod0]
))),
    ShiftB = [var, "b"],
    ShiftD = al_cons(gpr, 2),
    Shift5 = ['imm-i', 5],
    ShiftSt = [nil, nil, Cmod0],
    ShiftOk = ((al_car(xa_be_a64_emit_shift("shl", "i64", ShiftD, ShiftB, Shift5, RxLm, RxVm, Mfr, #{}, ShiftSt)) =:= [[ubfm, 2, 0, 59, 58]]) andalso
        (al_car(xa_be_a64_emit_shift("shr", "i64", ShiftD, ShiftB, Shift5, RxLm, RxVm, Mfr, #{}, ShiftSt)) =:= [[ubfm, 2, 0, 5, 63]]) andalso
        (al_car(xa_be_a64_emit_shift("sar", "i64", ShiftD, ShiftB, Shift5, RxLm, RxVm, Mfr, #{}, ShiftSt)) =:= [[sbfm, 2, 0, 5, 63]]) andalso
        (al_car(xa_be_a64_emit_shift("sar", "i8", ShiftD, ShiftB, Shift5, RxLm, RxVm, Mfr, #{}, ShiftSt)) =:= [[sbfm, 2, 2, 0, 7], [sbfm, 2, 2, 5, 63], [sbfm, 2, 2, 0, 7], ['mov-rr', 2, 0]]) andalso
        (al_car(xa_be_a64_emit_shift("shl", "i64", ShiftD, ShiftB, ['imm-i', 64], RxLm, RxVm, Mfr, #{}, ShiftSt)) =:= [['mov-rr', 2, 0]])),
    [
        ShkU,
        M4bOk,
        LimOk,
        ErNojit,
        GateOk,
        RxVm,
        RxLm,
        RxL64,
        RxL32,
        RxL1,
        RxLf64,
        RxS64,
        RxS32,
        RxD16,
        RxSc3,
        ShiftOk
    ].

%% Check segment of `xa-be-a64-selftest`: R3 checks: combined rt APIs, 2-pass frameless leaf, cbz/cbnz + far, csel, 8B memcpy/mem...
%% Evaluates bindings `rx-ok` through `r3-mod` in order and returns the list (rx-ok cbz-lbls w-cbz w-cbnz w-cbz-far bad-cbz widen-cbz rt-full-pr rt-shk-pr r3-mod) consumed by later checks.
% local
xa_be_a64_selftest_r3_checks_combined_rt(ShkU, RxL64, RxL32, RxL1, RxLf64, RxS64, RxS32, RxD16, RxSc3) ->
    RxOk = case (xa_be_a64_inst_word(['ldr-rx', 0, 1, 2, 1], 0, #{}) =:= 4167202848) of
        true ->
            case (xa_be_a64_inst_word(['ldrsw-rx', 0, 1, 2, 1], 0, #{}) =:= 3097655328) of
                true ->
                    case (xa_be_a64_inst_word(['str-rx', 0, 1, 2, 0], 0, #{}) =:= 4163004448) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RxL64, ['ldr-rx', 2, 0, 1, 1])) of
                                true ->
                                    case (xa_list_len(RxL64) =:= 1) of
                                        true ->
                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RxL32, ['ldrsw-rx', 2, 0, 1, 1])) of
                                                true ->
                                                    case (xa_be_a64_ir_count_op_loop(RxL32, sbfm, 0) =:= 0) of
                                                        true ->
                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RxL1, ['ldr-rx', 2, 0, 1, 0])) of
                                                                true ->
                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(RxLf64, ['ldr-rd', 0, 0, 1, 1])) of
                                                                        true ->
                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RxS64, ['str-rx', 2, 0, 1, 1])) of
                                                                                true ->
                                                                                    case (xa_list_len(RxS64) =:= 1) of
                                                                                        true ->
                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RxS32, ['str-rw', 2, 0, 1, 1])) of
                                                                                                true ->
                                                                                                    case (xa_list_len(RxS32) =:= 1) of
                                                                                                        true ->
                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(RxD16, ['add-i', 16, 0, 16])) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(RxD16, ['ldr-rx', 2, 16, 1, 1])) of
                                                                                                                        true ->
                                                                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(RxSc3, 'ldr-rx'))) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(al_car(xa_be_a64_check_ir_opts(al_cons([lbl, "f"], xa_append_fast(RxL64, [[ret]])), nil, 0, true))) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(al_car(xa_be_a64_check_ir_opts(al_cons([lbl, "f"], xa_append_fast(RxL32, [[ret]])), nil, 0, true))) of
                                                                                                                                                true ->
                                                                                                                                                    al_car(xa_be_a64_check_ir_opts(al_cons([lbl, "f"], xa_append_fast(RxS64, [[ret]])), nil, 0, true));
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
    CbzLbls = al_put(#{}, "t", al_cons(4194488, true)),
    WCbz = xa_be_a64_inst_word([cbz, 0, "t"], 4194480, CbzLbls),
    WCbnz = xa_be_a64_inst_word([cbnz, 1, "t"], 4194480, CbzLbls),
    WCbzFar = xa_be_a64_cbz_far_words(nil, 0, "t", 4194480, CbzLbls),
    BadCbz = xa_be_a64_check_ir_opts([[lbl, "f"], [cbz, 31, "f"], [ret]], nil, 0, true),
    WidenCbz = xa_be_a64_layout_code_fixpoint(
        [[lbl, "s"], [cbz, 0, "far"], [zeros, 1048580], [lbl, "far"], [ret]],
        0,
        0
    ),
    RtFullPr = xa_air_rt_full_mod_and_lbl_map("aarch64"),
    RtShkPr = xa_air_rt_shaken_mod_and_lbl_map_opts("aarch64", ShkU, nil, nil),
    R3Src = "(air-module r3_test (attrs privileged)\n              (func leaf_ok ((x i64) (y i64) (flag b1)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64) (flag b1))\n                  (br flag (bt) (bf)))\n                (block bt ()\n                  (= (z i64) (l.add x y))\n                  (= (c b1) (l.eq z (i 0)))\n                  (br c (bz) (bnz)))\n                (block bf ()\n                  (= (s i64) (l.select flag (i 42) (i 0)))\n                  (ret s))\n                (block bz ()\n                  (ret (i 1)))\n                (block bnz ()\n                  (ret z)))\n              (func leaf_need_frame ((x ptr) (y i64)) -> (i64)\n                (attrs (effects read) (caps))\n                (block entry ((x ptr) (y i64))\n                  (= (h i64) (l.loadx (type i64) x y (i 3) (i 0)))\n                  (= (c b1) (l.eq h (i 0)))\n                  (br c (bt) (bf)))\n                (block bt ()\n                  (ret (i 7)))\n                (block bf ()\n                  (ret h)))\n              (func leaf_mulh ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (h0 i64) (l.mulh x y))\n                  (= (h1 i64) (l.umulh x y))\n                  (= (s i64) (l.add h0 h1))\n                  (ret s)))\n              (func tbz_demo ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (m0 i64) (l.and x (i 8)))\n                  (= (c0 b1) (l.ne m0 (i 0)))\n                  (br c0 (bset) (bclr)))\n                (block bset ()\n                  (= (m1 i64) (l.and y (i 16)))\n                  (= (c1 b1) (l.eq m1 (i 0)))\n                  (br c1 (b1set) (b1clr)))\n                (block bclr ()\n                  (ret (i 0)))\n                (block b1set ()\n                  (ret (i 1)))\n                (block b1clr ()\n                  (ret (i 2))))\n              (func mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memcpy d s n)\n                  (l.memset d (i 65) n)\n                  (ret n))))",
    R3Pr = xa_air_parse_str(R3Src),
    R3Mod = case al_truthy(al_car(R3Pr)) of
        true -> al_cdr(R3Pr);
        false -> error(("r3 parse: " ++ al_cdr(R3Pr)))
    end,
    [RxOk, CbzLbls, WCbz, WCbnz, WCbzFar, BadCbz, WidenCbz, RtFullPr, RtShkPr, R3Mod].

%% Check segment of `xa-be-a64-selftest`: R4 perf & codegen checks:
%% Evaluates bindings `r3-fmap` through `sb-tr-ir` in order and returns the list (ir-leaf-ok ir-leaf-fr ir-mem lf-id-2p r4-ok r3-ok sb-tr-ir) consumed by later checks.
% local
xa_be_a64_selftest_r4_perf_codegen_checks(Lmod, Cmod0, Fmap, Irs, IrArith, IrReg, Mfn, TrIr, CbzLbls, WCbz, WCbnz, WCbzFar, BadCbz, WidenCbz, RtFullPr, RtShkPr, R3Mod) ->
    R3Fmap = al_put(al_put(al_put(al_put(al_put(#{}, "mem_ops", ["xfn_mem_ops", "xclo_mem_ops", 3]), "tbz_demo", ["xfn_tbz_demo", "xclo_tbz_demo", 2]), "leaf_mulh", ["xfn_leaf_mulh", "xclo_leaf_mulh", 2]), "leaf_need_frame", ["xfn_leaf_need_frame", "xclo_leaf_need_frame", 2]), "leaf_ok", ["xfn_leaf_ok", "xclo_leaf_ok", 3]),
    R3Cr = xa_be_a64_compile_mod_opts(R3Mod, R3Fmap, Cmod0, nil, true),
    _R3Chk = case al_truthy(xa_air_err_p(R3Cr)) of
        true -> error(al_cdr(R3Cr));
        false -> nil
    end,
    R3Irs = al_nth(0, al_cdr(R3Cr)),
    IrLeafOk = al_nth(0, R3Irs),
    IrLeafFr = al_nth(1, R3Irs),
    IrLeafMulh = al_nth(2, R3Irs),
    IrTbz = al_nth(3, R3Irs),
    IrMem = al_nth(4, R3Irs),
    LfFn = al_nth(1, xa_air_mod_funcs(R3Mod)),
    Lf2p = xa_be_a64_compile_fn_opts(LfFn, R3Fmap, #{}, Cmod0, nil, true),
    LfId2p = xa_cmod_xcmid(al_nth(1, al_cdr(Lf2p))),
    IrHelper = al_nth(0, Irs),
    SkipForms = [[lbl, "s"], [bcond, "eq", "e"], [zeros, 4096], [lbl, "e"], [ret]],
    SkipLay = xa_be_a64_layout_code_fixpoint(SkipForms, 0, 0),
    WTbz = xa_be_a64_inst_word([tbz, 0, 3, "t"], 4194480, CbzLbls),
    WTbnz = xa_be_a64_inst_word([tbnz, 1, 35, "t"], 4194480, CbzLbls),
    WTbzFar = xa_be_a64_tbz_far_words(nil, 0, 3, "t", 4194480, CbzLbls),
    BadTbz = xa_be_a64_check_ir_opts([[lbl, "f"], [tbz, 0, 64, "f"], [ret]], nil, 0, true),
    BadNumlbl = xa_be_a64_check_ir_opts([[lbl, "f"], [b, 999999], [ret]], nil, 0, true),
    WidenTbz = xa_be_a64_layout_code_fixpoint(
        [[lbl, "s"], [tbz, 0, 3, "far"], [zeros, 32772], [lbl, "far"], [ret]],
        0,
        0
    ),
    LblNewR = xa_be_a64_new_lbl(".Ltst_", [nil, nil, Cmod0]),
    BlkLblR = xa_be_a64_alloc_blk_lbls(0, 2, #{}, Cmod0),
    XaoTbzLoc = xa_be_a64_enc_text_xao([[lbl, "fn_t"], [lbl, 12345], [tbz, 0, 3, 12345], [ret]]),
    XaoTbzExt = xa_be_a64_enc_text_xao([[lbl, "fn_e"], [tbnz, 1, 33, "ext_tgt"], [ret]]),
    MhVm = al_put(al_put(al_put(#{}, "b", 2), "a", 1), "d", 0),
    MhLm = al_put(al_put(al_put(#{}, 2, ['raw-slot', 2]), 1, ['raw-slot', 1]), 0, ['raw-slot', 0]),
    MhFr = al_vec([
        'a64-frame',
        nil,
        nil,
        0,
        0,
        0,
        0,
        nil,
        nil,
        nil,
        nil,
        al_put(al_put(al_put(#{}, 2, -32), 1, -24), 0, -16),
        -48,
        -64,
        -80,
        -96,
        96,
        #{},
        nil,
        #{},
        nil,
        0,
        0,
        #{},
        nil,
        #{}
    ]),
    MhCtx = al_vec([Fmap, #{}, MhLm, MhVm, MhFr, nil, #{}, #{}, #{}, nil]),
    MhIns = xa_air_mk_inst([["d", "i64"]], "l.umulh", [[var, "a"], [var, "b"]], nil, nil, nil),
    MhIr = lists:reverse(al_nth(0, xa_be_a64_lower_inst(MhIns, 0, Mfn, MhCtx, [nil, nil, Cmod0]))),
    MirNoHnd = xa_be_a64_build_mir(al_nth(0, xa_air_mod_funcs(R3Mod)), xa_air_ra_target_a64()),
    MirWHnd = xa_be_a64_build_mir(al_nth(4, xa_air_mod_funcs(Lmod)), xa_air_ra_target_a64()),
    R4Ok = case (al_nth(2, SkipLay) =:= SkipForms) of
        true ->
            case is_number(al_car(LblNewR)) of
                true ->
                    case is_number(maps:get(0, al_car(BlkLblR), nil)) of
                        true ->
                            case is_number(maps:get(1, al_car(BlkLblR), nil)) of
                                true ->
                                    case (al_nth(2, XaoTbzLoc) =:= [al_cons("fn_t", 0)]) of
                                        true ->
                                            case al_null(al_nth(3, XaoTbzLoc)) of
                                                true ->
                                                    case (al_nth(3, XaoTbzExt) =:= [["TEXT_REL_A64_JUMP26", 4, "ext_tgt"]]) of
                                                        true ->
                                                            case al_null(al_car(BadTbz)) of
                                                                true ->
                                                                    case al_null(al_car(BadNumlbl)) of
                                                                        true ->
                                                                            case (WTbz == 907542592) of
                                                                                true ->
                                                                                    case (WTbnz == 3071803457) of
                                                                                        true ->
                                                                                            case (al_car(WTbzFar) == 924319808) of
                                                                                                true ->
                                                                                                    case (al_cdr(WTbzFar) == 335544321) of
                                                                                                        true ->
                                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(al_nth(2, WidenTbz), 'tbz-far')) of
                                                                                                                true ->
                                                                                                                    case (not al_truthy(xa_be_a64_ir_has_op_p(IrLeafMulh, 'stp-pre'))) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(IrLeafMulh, smulh)) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xa_be_a64_ir_has_op_p(IrLeafMulh, umulh)) of
                                                                                                                                        true ->
                                                                                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(IrLeafMulh, 'stur-x'))) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(MhIr, ['ldur-x', 16, 29, -24])) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(MhIr, ['ldur-x', 17, 29, -32])) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(MhIr, [umulh, 16, 16, 17])) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(MhIr, ['stur-x', 16, 29, -16])) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case (xa_list_len(MhIr) =:= 4) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case (not al_truthy(xa_be_a64_ir_has_exact_op_p(MhIr, ['stur-x', 11, 29, -48]))) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(IrLeafOk, ['str-x', 31, 28, 224])) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(IrHelper, ['str-x', 16, 28, 224])) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_op_p(IrHelper, 'stp-off')) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(IrHelper, 'ldp-off')) of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case (not al_truthy(xa_be_a64_ir_has_op_p(IrTbz, 'and-bm'))) of
                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(IrTbz, tbnz)) of
                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_op_p(IrTbz, tbz)) of
                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(TrIr, [movz, 21, 64, 1])) of
                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                    ((not al_null(al_nth(0, MirNoHnd))) andalso (not al_null(al_nth(0, MirWHnd))));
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
    R3Ok = case (WCbz == 3019898944) of
        true ->
            case (WCbnz == 3036676161) of
                true ->
                    case (al_car(WCbzFar) == 3036676160) of
                        true ->
                            case (al_cdr(WCbzFar) == 335544321) of
                                true ->
                                    case al_null(al_car(BadCbz)) of
                                        true ->
                                            case al_truthy(xa_be_a64_ir_has_op_p(al_nth(2, WidenCbz), 'cbz-far')) of
                                                true ->
                                                    case maps:is_key("rt_call_clo_vec", al_cdr(RtFullPr)) of
                                                        true ->
                                                            case (not al_null(xa_air_rt_find_fn(xa_air_mod_funcs(al_car(RtShkPr)), "rt_b_cons"))) of
                                                                true ->
                                                                    case maps:is_key("rt_gc_entry", al_cdr(RtShkPr)) of
                                                                        true ->
                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(IrReg, 'stp-pre'))) of
                                                                                true ->
                                                                                    case (not al_truthy(xa_be_a64_ir_has_op_p(IrLeafOk, 'stp-pre'))) of
                                                                                        true ->
                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(IrLeafFr, 'stp-pre')) of
                                                                                                true ->
                                                                                                    case (LfId2p =:= (xa_cmod_xcmid(Cmod0) + 3)) of
                                                                                                        true ->
                                                                                                            case (al_truthy(xa_be_a64_ir_has_op_p(IrLeafOk, cbz)) orelse
                                                                                                                al_truthy(xa_be_a64_ir_has_op_p(IrLeafOk, cbnz))) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xa_be_a64_ir_has_op_p(IrArith, csel)) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(IrLeafOk, csel)) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(IrLeafOk, [csel, 0, 16, 31, "ne"])) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(IrMem, 'ldr-x')) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_op_p(IrMem, 'str-x')) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(IrMem, cbz)) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_op_p(IrMem, 'subs-i')) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(IrMem, 'ldr-b')) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_op_p(IrMem, 'str-b')) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(xa_be_a64_rt_nogc_p("rt_b_lt")) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case al_truthy(xa_be_a64_rt_nogc_p("rt_b_gt")) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case al_truthy(xa_be_a64_rt_nogc_p("rt_b_le")) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case al_truthy(xa_be_a64_rt_nogc_p("rt_b_ge")) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case al_truthy(xa_be_a64_rt_nogc_p("rt_b_num_eq")) of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_rt_nogc_p("rt_b_nth")) of
                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_rt_nogc_p("rt_f64_both")) of
                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_rt_nogc_p("rt_big_cmp_abs")) of
                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_rt_nogc_p("rt_el_core")) of
                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_rt_nogc_p("rt_ryu_ent_mv")) of
                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_rt_nogc_p("rt_ffi_read_i64_fx")) of
                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_rt_nogc_p("rt_ffi_read_leb128_to")) of
                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_rt_nogc_p("rt_b_f64_vec_dot_u")) of
                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_rt_nogc_p("rt_b_f64_vec_sum_u")) of
                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                            ((not al_truthy(xa_be_a64_rt_nogc_p("rt_fbip_f64_vec_axpy_u"))) andalso
                                                                                                                                                                                                                                                                                                                (not al_truthy(xa_be_a64_rt_nogc_p("rt_b_int"))) andalso
                                                                                                                                                                                                                                                                                                                (not al_truthy(xa_be_a64_rt_nogc_p("rt_b_f64_to_int"))) andalso
                                                                                                                                                                                                                                                                                                                (not al_truthy(xa_be_a64_rt_nogc_p("rt_b_string_to_number"))) andalso
                                                                                                                                                                                                                                                                                                                (not al_truthy(xa_be_a64_rt_nogc_p("rt_b_string_ref"))) andalso
                                                                                                                                                                                                                                                                                                                (not al_truthy(xa_be_a64_rt_nogc_p("rt_b_elt"))));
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
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    SbTrIr = xa_be_a64_tramp_sb_ir(),
    [IrLeafOk, IrLeafFr, IrMem, LfId2p, R4Ok, R3Ok, SbTrIr].

%% Runs bindings `peep-in` through `r5-irs` of `xa-be-a64-selftest` in order and returns the list (peep-out sd16-ir ovf-add-r addc-neg-r fma-ir r5-mod r5-irs) consumed by later checks.
% local
xa_be_a64_selftest_r5_irs(Cmod0, Mfr, RxVm, RxLm) ->
    PeepIn = [
        [lbl, "fn"],
        ['mov-rr', 0, 0],
        ['add-i', 1, 1, 0],
        ['sub-i', 2, 2, 0],
        [b, 10],
        [lbl, 10],
        ['stur-x', 2, 29, -16],
        ['ldur-x', 3, 29, -16],
        ['mov-rr', 3, 2],
        ['mov-rr', 2, 3],
        ['stur-x', 4, 29, -24],
        ['ldur-x', 4, 29, -24],
        ['stur-x', 31, 29, -16],
        ['ldur-x', 0, 29, -16],
        [ret]
    ],
    PeepOut = xa_be_a64_peephole(PeepIn),
    Sd16Ir = lists:reverse(al_nth(0, xa_be_a64_emit_storex(
    [['imm-type', "i64"], [var, "b"], [var, "i"], ['imm-i', 8], ['imm-i', 16], [var, "v"]],
    #{},
    RxLm,
    RxVm,
    Mfr,
    #{},
    [nil, nil, Cmod0]
))),
    OvfAddR = xa_be_a64_emit_alu_ovf_core(
        'add-ovf',
        al_cons(gpr, 0),
        nil,
        nil,
        [var, "b"],
        ['imm-i', 42],
        RxLm,
        RxVm,
        Mfr,
        #{},
        [nil, nil, Cmod0]
    ),
    AddcNegR = xa_be_a64_emit_alu_ovf_core(
        'add-c',
        al_cons(gpr, 0),
        nil,
        nil,
        [var, "b"],
        ['imm-i', -1],
        RxLm,
        RxVm,
        Mfr,
        #{},
        [nil, nil, Cmod0]
    ),
    FmaVm = al_put(al_put(al_put(al_put(#{}, "c", 3), "b", 2), "a", 1), "d", 0),
    FmaLm = al_put(al_put(al_put(al_put(#{}, 3, ['raw-slot', 0]), 2, "d2"), 1, "d1"), 0, "d0"),
    FmaIr = lists:reverse(al_nth(0, xa_be_a64_emit_fma(
    al_cons(gpr, -1),
    "f64",
    [var, "a"],
    [var, "b"],
    [var, "c"],
    FmaLm,
    FmaVm,
    Mfr,
    #{},
    [nil, nil, Cmod0]
))),
    R5Src = "(air-module r5_mod (attrs privileged)\n              (func r5_tst ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (m i64) (l.and x (i 255)))\n                  (= (c b1) (l.eq m (i 0)))\n                  (br c (bz) (bnz)))\n                (block bz () (ret (i 1)))\n                (block bnz () (ret (i 2))))\n              (func r5_mcp24 ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 24))\n                  (ret (i 24))))\n              (func r5_mcp_big ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 1152921504606846976))\n                  (ret (i 0))))\n              (func r5_f64str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_trap_leaf ((x val)) -> (val)\n                (attrs (effects trap noreturn) (caps))\n                (block entry ((x val))\n                  (= (ok b1) (l.eq (i 1) (i 0)))\n                  (br ok (bok) (btp)))\n                (block bok () (ret x))\n                (block btp () (attrs cold) (trap (sym i64) x))))",
    R5Pr = xa_air_parse_str(R5Src),
    R5Mod = case al_truthy(al_car(R5Pr)) of
        true -> al_cdr(R5Pr);
        false -> error(("r5 parse: " ++ al_cdr(R5Pr)))
    end,
    R5Fmap = al_put(al_put(al_put(al_put(al_put(#{}, "r5_trap_leaf", ["xfn_r5_trap_leaf", "xclo_r5_trap_leaf", 1]), "r5_f64str", ["xfn_r5_f64str", "xclo_r5_f64str", 1]), "r5_mcp_big", ["xfn_r5_mcp_big", "xclo_r5_mcp_big", 2]), "r5_mcp24", ["xfn_r5_mcp24", "xclo_r5_mcp24", 2]), "r5_tst", ["xfn_r5_tst", "xclo_r5_tst", 1]),
    R5Cr = xa_be_a64_compile_mod_opts(R5Mod, R5Fmap, Cmod0, nil, true),
    _R5Chk = case al_truthy(xa_air_err_p(R5Cr)) of
        true -> error(al_cdr(R5Cr));
        false -> nil
    end,
    R5Irs = al_nth(0, al_cdr(R5Cr)),
    [PeepOut, Sd16Ir, OvfAddR, AddcNegR, FmaIr, R5Mod, R5Irs].

%% Check segment of `xa-be-a64-selftest`: The packed writer leaves no zero padding between the code and data segments.
%% Evaluates bindings `ir-r5-mcp` through `r5-ok` in order and returns `r5-ok`.
% local
xa_be_a64_selftest_r5_ok(Cmod0, ErNojit, SbTrIr, IrClo, AbiF64str, Bm0, ImmBm0, PeepOut, Sd16Ir, OvfAddR, AddcNegR, FmaIr, R5Mod, R5Irs, IrR5Tst) ->
    IrR5Mcp = al_nth(1, R5Irs),
    IrR5McpBig = al_nth(2, R5Irs),
    IrR5F64 = al_nth(3, R5Irs),
    IrR5Trap = al_nth(4, R5Irs),
    ShkF64 = xa_be_a64_shake_rt_fns(R5Mod, xa_air_rt_full_mod("aarch64"), nil),
    R1Src = "(air-module a64_r1_fixes\n              (func r1_cret ((a0 val) (a1 val)) -> (val)\n                (attrs (effects read write move hp trap noreturn) (caps))\n                (block entry ((a0 val) (a1 val))\n                  (h.catch-ret a0 a1)))\n              (func r1_udiv8 ((a i8) (b i8)) -> (i8)\n                (attrs (effects trap) (caps))\n                (block entry ((a i8) (b i8))\n                  (= (q i8) (l.udiv a b))\n                  (ret q)))\n              (func r1_urem16 ((a i16) (b i16)) -> (i16)\n                (attrs (effects trap) (caps))\n                (block entry ((a i16) (b i16))\n                  (= (r i16) (l.urem a b))\n                  (ret r)))\n              (func r1_udiv32 ((a i32) (b i32)) -> (i32)\n                (attrs (effects trap) (caps))\n                (block entry ((a i32) (b i32))\n                  (= (q i32) (l.udiv a b))\n                  (ret q))))",
    R1Pr = xa_air_parse_str(R1Src),
    R1Mod = case al_truthy(al_car(R1Pr)) of
        true -> al_cdr(R1Pr);
        false -> error(("r1 parse: " ++ al_cdr(R1Pr)))
    end,
    R1Fmap = al_put(al_put(al_put(al_put(#{}, "r1_udiv32", ["xfn_r1_udiv32", "xclo_r1_udiv32", 2]), "r1_urem16", ["xfn_r1_urem16", "xclo_r1_urem16", 2]), "r1_udiv8", ["xfn_r1_udiv8", "xclo_r1_udiv8", 2]), "r1_cret", ["xfn_r1_cret", "xclo_r1_cret", 2]),
    R1Cr = xa_be_a64_compile_mod_opts(R1Mod, R1Fmap, Cmod0, nil, true),
    _R1Chk = case al_truthy(xa_air_err_p(R1Cr)) of
        true -> error(al_cdr(R1Cr));
        false -> nil
    end,
    R1Irs = al_nth(0, al_cdr(R1Cr)),
    IrR1Cr = al_nth(0, R1Irs),
    IrR1U8 = al_nth(1, R1Irs),
    IrR1R16 = al_nth(2, R1Irs),
    IrR1U32 = al_nth(3, R1Irs),
    R1AuwIdx = xa_be_a64_ir_index_exact(IrR1Cr, [bl, "rt_arena_unwind_to"], 0),
    R1MvcIdx = xa_be_a64_ir_index_exact(IrR1Cr, ['str-x', 16, 28, 216], 0),
    R1MvmIdx = xa_be_a64_ir_index_exact(IrR1Cr, ['str-x', 16, 28, 224], 0),
    WbOnlyPr = xa_air_parse_str("(air-module wb_only_a64\n                (func wb ((p val) (v val)) -> (val)\n                  (attrs (effects write) (caps))\n                  (block entry ((p val) (v val))\n                    (l.store.wb (type val) p (i 7) v)\n                    (ret p))))"),
    WbOnlyMod = case al_truthy(al_car(WbOnlyPr)) of
        true -> al_cdr(WbOnlyPr);
        false -> error(("wb parse: " ++ al_cdr(WbOnlyPr)))
    end,
    WbOnlyRefs = xa_be_a64_shake_scan_mod_fns(xa_air_mod_funcs(WbOnlyMod), nil),
    R1Ok = case (R1AuwIdx >= 0) of
        true ->
            case (R1AuwIdx < R1MvcIdx) of
                true ->
                    case (R1AuwIdx < R1MvmIdx) of
                        true ->
                            case al_truthy(xa_be_a64_in_list_p("rt_rem_slot", WbOnlyRefs)) of
                                true ->
                                    ((xa_be_a64_ir_index_op(IrR1U8, udiv, 0) >= 0) andalso
                                        (xa_be_a64_ir_index_op(IrR1U8, udiv, 0) < xa_be_a64_ir_index_op(IrR1U8, sbfm, 0)) andalso
                                        (xa_be_a64_ir_index_op(IrR1R16, msub, 0) >= 0) andalso
                                        (xa_be_a64_ir_index_op(IrR1R16, msub, 0) < xa_be_a64_ir_index_op(IrR1R16, sbfm, 0)) andalso
                                        (xa_be_a64_ir_index_op(IrR1U32, udiv, 0) >= 0) andalso
                                        (xa_be_a64_ir_index_op(IrR1U32, udiv, 0) < xa_be_a64_ir_index_op(IrR1U32, sbfm, 0)));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    BtblA64 = xa_be_a64_x86data_to_a64_loop([[0, "xa_exports_table"], [46, 0], [46, 1112817986], [46, 0]], nil),
    PkSst = xa_be_a64_stream_add_fn_ir(
        [
            [lbl, "_start"],
            [lbl, 1],
            ['adr-lbl', 0, "msg"],
            [cbz, 0, 1],
            [bcond, "eq", "ext_miss"],
            [movz, 8, 93, 0],
            [svc, 0]
        ],
        0,
        xa_be_a64_stream_new(0, nil)
    ),
    PkCh0 = xa_be_a64_stream_finish_chunk(PkSst),
    PkCh1 = xa_be_a64_stream_finish_chunk(xa_be_a64_stream_add_fn_ir([[lbl, "ext_miss"], [ret]], 0, xa_be_a64_stream_new(0, nil))),
    PkElf = xa_be_a64_par_merge_packed([PkCh0, PkCh1], [[lbl, "msg"], [bytes, "ok"], [zeros, 6]], 0),
    R5Ok = case al_truthy(xa_be_a64_packed_far_unconditional_selftest()) of
        true ->
            case al_truthy(xa_be_a64_ir_has_exact_op_p(SbTrIr, ['ldur-x', 0, 29, -240])) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_exact_op_p(SbTrIr, [bl, "rt_arena_unwind_to_depth"])) of
                        true ->
                            case (not al_truthy(xa_be_a64_ir_has_exact_op_p(SbTrIr, [bl, "rt_arena_unwind_to"]))) of
                                true ->
                                    case al_truthy(xa_be_a64_in_list_p("rt_arena_unwind_to_depth", ErNojit)) of
                                        true ->
                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(IrClo, [blr, 16])) of
                                                true ->
                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(IrClo, [bl, "rt_call_clo"])) of
                                                        true ->
                                                            case (al_nth(1, AbiF64str) =:= 1) of
                                                                true ->
                                                                    case al_null(al_nth(2, AbiF64str)) of
                                                                        true ->
                                                                            case (al_nth(3, AbiF64str) =:= true) of
                                                                                true ->
                                                                                    case (not al_null(xa_air_rt_find_fn(xa_air_mod_funcs(ShkF64), "rt_f64_to_str_raw"))) of
                                                                                        true ->
                                                                                            case (not al_null(xa_air_rt_find_fn(xa_air_mod_funcs(ShkF64), "rt_ryu_format"))) of
                                                                                                true ->
                                                                                                    case (xa_be_a64_inst_word([madd, 0, 1, 2, 3], 0, #{}) =:= 2600602656) of
                                                                                                        true ->
                                                                                                            case (not (Bm0 =:= nil orelse Bm0 =:= [])) of
                                                                                                                true ->
                                                                                                                    case (al_nth(0, Bm0) =:= 0) of
                                                                                                                        true ->
                                                                                                                            case (xa_list_len(ImmBm0) =:= 1) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xa_be_a64_ir_has_op_p(ImmBm0, 'orr-bm0')) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, ['mov-rr', 3, 2])) of
                                                                                                                                                true ->
                                                                                                                                                    case (not al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, ['mov-rr', 0, 0]))) of
                                                                                                                                                        true ->
                                                                                                                                                            case (not al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, ['mov-rr', 2, 3]))) of
                                                                                                                                                                true ->
                                                                                                                                                                    case (not al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, ['add-i', 1, 1, 0]))) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case (not al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, [b, 10]))) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case (not al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, ['ldur-x', 4, 29, -24]))) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, ['stur-x', 31, 29, -16])) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(PeepOut, ['ldur-x', 0, 29, -16])) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(Sd16Ir, ['add-i', 16, 0, 16])) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(Sd16Ir, ['str-rx', 2, 16, 1, 1])) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(lists:reverse(al_nth(0, al_cdr(OvfAddR))), 'adds-i')) of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case (not al_truthy(xa_be_a64_ir_has_op_p(lists:reverse(al_nth(0, al_cdr(AddcNegR))), 'subs-i'))) of
                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(FmaIr, 'stur-d'))) of
                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(FmaIr, ['fmadd-d', 30, 1, 2, 30])) of
                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(IrR5Tst, 'tst-bm')) of
                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                    case (not al_truthy(xa_be_a64_ir_has_op_p(IrR5Tst, 'and-bm'))) of
                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(IrR5Mcp, 'ldp-off')) of
                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_op_p(IrR5Mcp, 'stp-off')) of
                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(IrR5Mcp, 'ldr-x')) of
                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_op_p(IrR5Mcp, 'str-x')) of
                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(IrR5Mcp, 'cmp-i'))) of
                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_op_p(IrR5McpBig, 'cmp-i')) of
                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(IrR5F64, [bl, "rt_f64_to_str_raw"])) of
                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(IrR5Trap, ['stp-pre', 29, 30, 31, -2])) of
                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(IrR5Trap, ['mov-rr', 29, 31])) of
                                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(IrR5Trap, [bl, "rt_err_i64_val"])) of
                                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(IrR5Trap, [brk, 0])) of
                                                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                                                    case (not al_null(xa_air_rt_find_fn(xa_air_mod_funcs(ShkF64), "rt_print_backtrace"))) of
                                                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                                                            case (not al_null(xa_air_rt_find_fn(xa_air_mod_funcs(ShkF64), "rt_bt_scan_any"))) of
                                                                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                                                                    case (not al_null(xa_air_rt_find_fn(xa_air_mod_funcs(ShkF64), "rt_bt_scan_tbl"))) of
                                                                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                                                                            case (al_nth(2, BtblA64) =:= [u64, 1112817986]) of
                                                                                                                                                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                                                                                                                                                    case (al_car(PkElf) > 176) of
                                                                                                                                                                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                                                                                                                                                                            case (al_car(PkElf) < 65536) of true -> R1Ok; false -> nil end;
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
    R5Ok.

%% Check segment of `xa-be-a64-selftest`: Adversarial audit regressions (bjoin live-edge fusion, cmp-i 0 flag lookahead)
%% Evaluates bindings `bj-pr` through `adv-ok` in order and returns the list (r15-ok adv-ok) consumed by later checks.
% local
xa_be_a64_selftest_adversarial_audit_regressions_bjoin(Cmod0, SbTrIr) ->
    BjPr = xa_air_parse_str("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))"),
    BjMod = case al_truthy(al_car(BjPr)) of
        true -> al_cdr(BjPr);
        false -> error(("a64 bj parse: " ++ al_cdr(BjPr)))
    end,
    BjFmap = al_put(#{}, "bj_bug", ["xfn_bj_bug", "xclo_bj_bug", 2]),
    BjCr = xa_be_a64_compile_mod_opts(BjMod, BjFmap, Cmod0, nil, true),
    BjIr = case al_truthy(xa_air_err_p(BjCr)) of
        true -> nil;
        false -> al_nth(0, al_nth(0, al_cdr(BjCr)))
    end,
    FlPeep = xa_be_a64_peephole([['cmp-i', 0, 0], [bcond, "eq", 10], ['mov-rr', 2, 3], [csel, 2, 1, 0, "eq"], [lbl, 10]]),
    BigfPr = xa_air_parse_str("(air-module bigf_mod (attrs privileged)\n                       (func bigf_alloca ((x i64)) -> (i64)\n                         (attrs (effects read write) (caps))\n                         (block entry ((x i64))\n                           (= (buf ptr) (l.alloca (i 8192)))\n                           (l.store (type i64) buf (i 0) x)\n                           (= (v i64) (l.load (type i64) buf (i 0)))\n                           (ret v))))"),
    BigfMod = case al_truthy(al_car(BigfPr)) of
        true -> al_cdr(BigfPr);
        false -> error(("a64 bigf parse: " ++ al_cdr(BigfPr)))
    end,
    BigfFmap = al_put(#{}, "bigf_alloca", ["xfn_bigf_alloca", "xclo_bigf_alloca", 1]),
    BigfCr = xa_be_a64_compile_mod_opts(BigfMod, BigfFmap, Cmod0, nil, true),
    BigfIr = case al_truthy(xa_air_err_p(BigfCr)) of
        true -> nil;
        false -> al_nth(0, al_nth(0, al_cdr(BigfCr)))
    end,
    TryTrIr = xa_be_a64_tramp_try_ir(),
    BadSgFast = xa_be_a64_check_ir_full(
        [[lbl, "f"], ['ldr-x', 16, 28, 504], ['cmp-sp', 31, 16], [bcond, "ls", "rt_sb_stack_err"], [ret]],
        nil,
        0,
        nil,
        8208
    ),
    BadSgSmall = xa_be_a64_check_ir_full(
        [
            [lbl, "f"],
            ['ldr-x', 16, 28, 504],
            [cbz, 16, ".Lsg_0"],
            [movz, 17, 4112, 0],
            ['adds-r', 16, 16, 17],
            [bcond, "cs", "rt_sb_stack_err"],
            ['cmp-sp', 31, 16],
            [bcond, "ls", "rt_sb_stack_err"],
            [lbl, ".Lsg_0"],
            [ret]
        ],
        nil,
        0,
        nil,
        8208
    ),
    BadSgSkip = xa_be_a64_check_ir_full(
        [
            [lbl, "f"],
            ['ldr-x', 16, 28, 504],
            [cbz, 16, ".Lwrong"],
            [movz, 17, 8208, 0],
            ['adds-r', 16, 16, 17],
            [bcond, "cs", "rt_sb_stack_err"],
            ['cmp-sp', 31, 16],
            [bcond, "ls", "rt_sb_stack_err"],
            [lbl, ".Lsg_0"],
            [ret]
        ],
        nil,
        0,
        nil,
        8208
    ),
    OkSgBig = xa_be_a64_check_ir_full(
        [
            [lbl, "f"],
            ['ldr-x', 16, 28, 504],
            [cbz, 16, ".Lsg_0"],
            [movz, 17, 8208, 0],
            ['adds-r', 16, 16, 17],
            [bcond, "cs", "rt_sb_stack_err"],
            ['cmp-sp', 31, 16],
            [bcond, "ls", "rt_sb_stack_err"],
            [lbl, ".Lsg_0"],
            [ret]
        ],
        nil,
        0,
        nil,
        8208
    ),
    R15Ok = case al_truthy(xa_be_a64_pad_reloads_roots_p(TryTrIr, "rt_try_catch")) of
        true ->
            case al_truthy(xa_be_a64_pad_reloads_roots_p(SbTrIr, "rt_sb_catch_a64")) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_exact_op_p(SbTrIr, ['add-i12', 10, 28, 16])) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_exact_op_p(SbTrIr, ['add-i', 10, 10, 1088])) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(SbTrIr, ['add-i12', 11, 28, 17])) of
                                        true ->
                                            case (not al_truthy(xa_air_err_p(BigfCr))) of
                                                true ->
                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(BigfIr, ['adds-r', 16, 16, 17])) of
                                                        true ->
                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(BigfIr, [bcond, "cs", "rt_sb_stack_err"])) of
                                                                true ->
                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(BigfIr, ['cmp-sp', 31, 16])) of
                                                                        true ->
                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(BigfIr, [bcond, "ls", "rt_sb_stack_err"])) of
                                                                                true ->
                                                                                    case al_null(al_car(BadSgFast)) of
                                                                                        true ->
                                                                                            case al_null(al_car(BadSgSmall)) of
                                                                                                true ->
                                                                                                    case al_null(al_car(BadSgSkip)) of true -> al_car(OkSgBig); false -> nil end;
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
    AdvOk = case (not al_truthy(xa_air_err_p(BjCr))) of
        true ->
            case al_truthy(xa_be_a64_ir_has_op_p(BjIr, cset)) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_exact_op_p(FlPeep, ['cmp-i', 0, 0])) of
                        true ->
                            R15Ok;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    [R15Ok, AdvOk].

%% Counts of the 64-bit rotates `(ror-i64 rd rn k)` in an AArch64 IR list, in order.
% local
xa_be_a64_st_ror64_cnts(Ir, Acc) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_pairp(al_car(Ir)) andalso (al_car(al_car(Ir)) =:= 'ror-i64')) of
            true -> xa_be_a64_st_ror64_cnts(al_cdr(Ir), al_cons(al_nth(3, al_car(Ir)), Acc));
            false -> xa_be_a64_st_ror64_cnts(al_cdr(Ir), Acc)
        end
    end.

%% The rotate idiom of `xa-be-x64-rot-selftest-src` lowers to one `ror xd, xn, #(64-k)` (EXTR, full and fast RA)
%% and the near misses (BigInt shift counts included, Neon 98cef53d MEDIUM-1) get none; the EXTR words match GNU
%% objdump and clang for sample registers and counts.
xa_be_a64_rotate_selftest() ->
    Pr = xa_air_parse_str(xa_be_x64_rot_selftest_src()),
    Full = case al_truthy(al_car(Pr)) of
        true -> xa_be_a64_compile_mod_opts(al_cdr(Pr), #{}, xa_cmod_new(), nil, true);
        false -> xa_air_err("rot parse")
    end,
    Fast = case al_truthy(al_car(Pr)) of
        true -> xa_be_a64_compile_mod_opts(al_cdr(Pr), #{}, xa_cmod_new(), true, true);
        false -> xa_air_err("rot parse")
    end,
    Fi = case al_truthy(xa_air_err_p(Full)) of
        true -> nil;
        false -> al_nth(0, al_cdr(Full))
    end,
    Ai = case al_truthy(xa_air_err_p(Fast)) of
        true -> nil;
        false -> al_nth(0, al_cdr(Fast))
    end,
    case ((not al_truthy(xa_air_err_p(Full))) andalso
        (not al_truthy(xa_air_err_p(Fast))) andalso
        (xa_be_a64_st_ror64_cnts(al_nth(0, Fi), nil) =:= [33]) andalso
        (xa_be_a64_st_ror64_cnts(al_nth(1, Fi), nil) =:= [1]) andalso
        (xa_be_a64_st_ror64_cnts(al_nth(2, Fi), nil) =:= [57]) andalso
        (xa_be_a64_st_ror64_cnts(al_nth(0, Ai), nil) =:= [33]) andalso
        (xa_be_a64_st_ror64_cnts(al_nth(2, Ai), nil) =:= [57]) andalso
        al_null(xa_be_a64_st_ror64_cnts(al_nth(3, Fi), nil)) andalso
        al_null(xa_be_a64_st_ror64_cnts(al_nth(4, Fi), nil)) andalso
        al_null(xa_be_a64_st_ror64_cnts(al_nth(5, Fi), nil)) andalso
        al_null(xa_be_a64_st_ror64_cnts(al_nth(6, Fi), nil)) andalso
        al_null(xa_be_a64_st_ror64_cnts(al_nth(7, Fi), nil)) andalso
        al_null(xa_be_a64_st_ror64_cnts(al_nth(8, Fi), nil)) andalso
        al_null(xa_be_a64_st_ror64_cnts(al_nth(9, Fi), nil)) andalso
        al_null(xa_be_a64_st_ror64_cnts(al_nth(8, Ai), nil)) andalso
        al_null(xa_be_a64_st_ror64_cnts(al_nth(9, Ai), nil)) andalso
        (xa_be_a64_inst_word(['ror-i64', 0, 1, 33], 0, nil) == 2478933024) andalso
        (xa_be_a64_inst_word(['ror-i64', 28, 28, 1], 0, nil) == 2480670620) andalso
        (xa_be_a64_inst_word(['ror-i64', 5, 30, 63], 0, nil) == 2480865221) andalso
        (xa_be_a64_inst_word(['ror-i64', 17, 16, 32], 0, nil) == 2479915537)) of
        true -> true;
        false -> error("a64 selftest: 64-bit rotate idiom (ror/EXTR) regression")
    end.

%% Count non-x29/non-x28 64-bit loads (`ldr-x`/`ldur-x`) or stores (`str-x`/`stur-x`) in an AArch64 IR list.
% local
xa_be_a64_st_nonfp_mem_cnt(Ir, StoreP, N) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> N;
        false ->
            Ins = al_car(Ir),
            Op = al_car(Ins),
            Rn = case (al_pairp(al_cdr(Ins)) andalso al_pairp(al_cdr(al_cdr(Ins)))) of
                true -> al_nth(2, Ins);
                false -> -1
            end,
            Hit = case al_truthy(case al_truthy(StoreP) of
                true -> ((Op =:= 'str-x') orelse (Op =:= 'stur-x'));
                false -> ((Op =:= 'ldr-x') orelse (Op =:= 'ldur-x'))
            end) of
                true ->
                    ((not (Rn =:= 29)) andalso (not (Rn =:= 28)));
                false -> nil
            end,
            xa_be_a64_st_nonfp_mem_cnt(
                al_cdr(Ir),
                StoreP,
                case al_truthy(Hit) of
                    true -> al_wrap((N + 1));
                    false -> N
                end
            )
    end.

%% Verify AArch64 lowering, non-pairing volatile guard, and barrier encodings for MMIO ops and hardware I/O fences.
xa_be_a64_mmio_selftest() ->
    Pr = xa_air_parse_str(xa_be_x64_mmio_selftest_src()),
    Full = case al_truthy(al_car(Pr)) of
        true -> xa_be_a64_compile_mod_opts(al_cdr(Pr), #{}, xa_cmod_new(), nil, true);
        false -> xa_air_err("mmio parse")
    end,
    Fast = case al_truthy(al_car(Pr)) of
        true -> xa_be_a64_compile_mod_opts(al_cdr(Pr), #{}, xa_cmod_new(), true, true);
        false -> xa_air_err("mmio parse")
    end,
    Fi = case al_truthy(xa_air_err_p(Full)) of
        true -> nil;
        false -> al_nth(0, al_cdr(Full))
    end,
    Ai = case al_truthy(xa_air_err_p(Fast)) of
        true -> nil;
        false -> al_nth(0, al_cdr(Fast))
    end,
    Rw32 = case (Fi =:= nil orelse Fi =:= []) of
        true -> nil;
        false -> al_nth(0, Fi)
    end,
    Rw64 = case (Fi =:= nil orelse Fi =:= []) of
        true -> nil;
        false -> al_nth(1, Fi)
    end,
    Pair64 = case (Fi =:= nil orelse Fi =:= []) of
        true -> nil;
        false -> al_nth(2, Fi)
    end,
    Leg = case (Fi =:= nil orelse Fi =:= []) of
        true -> nil;
        false -> al_nth(3, Fi)
    end,
    Rw32F = case (Ai =:= nil orelse Ai =:= []) of
        true -> nil;
        false -> al_nth(0, Ai)
    end,
    Rw64F = case (Ai =:= nil orelse Ai =:= []) of
        true -> nil;
        false -> al_nth(1, Ai)
    end,
    case ((not al_truthy(xa_air_err_p(Full))) andalso
        (not al_truthy(xa_air_err_p(Fast))) andalso
        (al_truthy(xa_be_a64_ir_has_op_p(Rw32, 'str-w')) orelse
            al_truthy(xa_be_a64_ir_has_op_p(Rw32, 'stur-w'))) andalso
        (al_truthy(xa_be_a64_ir_has_op_p(Rw32, 'ldr-w')) orelse
            al_truthy(xa_be_a64_ir_has_op_p(Rw32, 'ldur-w'))) andalso
        al_truthy(xa_be_a64_ir_has_op_p(Rw32, 'dmb-osh')) andalso
        al_truthy(xa_be_a64_ir_has_op_p(Rw32, 'dmb-oshld')) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Rw32, 'dmb-ish'))) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Rw32, 'dmb-ishld'))) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Rw32, 'dsb-sy'))) andalso
        al_truthy(xa_be_a64_ir_has_op_p(Rw32F, 'dmb-osh')) andalso
        al_truthy(xa_be_a64_ir_has_op_p(Rw32F, 'dmb-oshld')) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Rw32F, 'dmb-ish'))) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Rw32F, 'dmb-ishld'))) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Rw32F, 'dsb-sy'))) andalso
        al_truthy(xa_be_a64_ir_has_op_p(Rw64, 'dsb-sy')) andalso
        al_truthy(xa_be_a64_ir_has_op_p(Rw64F, 'dsb-sy')) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Rw64, 'dmb-osh'))) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Rw64, 'dmb-oshld'))) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Rw64, 'dmb-ish'))) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Rw64, 'dmb-ishld'))) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Rw64, 'stp-off'))) andalso
        (xa_be_a64_st_nonfp_mem_cnt(Rw64, true, 0) =:= 2) andalso
        (xa_be_a64_st_nonfp_mem_cnt(Rw64, nil, 0) =:= 2) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Pair64, 'ldp-off'))) andalso
        (xa_be_a64_st_nonfp_mem_cnt(Pair64, nil, 0) =:= 2) andalso
        al_truthy(xa_be_a64_ir_has_op_p(Leg, 'dmb-ish')) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Leg, 'dmb-osh'))) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Leg, 'dmb-oshld'))) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Leg, 'dmb-ishld'))) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(Leg, 'dsb-sy'))) andalso
        al_truthy(xa_be_a64_rcs_known_op_p('dmb-oshld')) andalso
        al_truthy(xa_be_a64_rcs_known_op_p('dmb-osh')) andalso
        al_null(xa_be_a64_chk_one_inst(['dmb-oshld'], 0, nil)) andalso
        al_null(xa_be_a64_chk_one_inst(['dmb-osh'], 0, nil)) andalso
        al_null(xa_be_a64_chk_one_inst(['dsb-sy'], 0, nil)) andalso
        (xa_be_a64_inst_word(['dmb-oshld'], 0, nil) == 3573756351) andalso
        (xa_be_a64_inst_word(['dmb-osh'], 0, nil) == 3573756863) andalso
        (xa_be_a64_inst_word(['dmb-ishld'], 0, nil) == 3573758399) andalso
        (xa_be_a64_inst_word(['dmb-ish'], 0, nil) == 3573758911) andalso
        (xa_be_a64_inst_word(['dsb-sy'], 0, nil) == 3573759903)) of
        true -> true;
        false -> error("a64 selftest: MMIO volatile load/store and hardware I/O fence regression")
    end.

%% AIR-L fixture of one function `nm` whose cold block holds the call instruction text `call` (defining `r`), with
%% `x` and `y` live across it; `blk-attr` is the cold block's attribute text (`cold`, or `handler` for the negative).
xa_be_a64_w13a_fn_src(Nm, Call, BlkAttr) ->
    ("(func " ++ (Nm ++ (" ((x val) (y val) (n i64)) -> (val) (attrs (effects read write alloc move hp trap div)) " ++ ("(block entry ((x val) (y val) (n i64)) (= (c b1) (l.eq n (i 0))) (br c slow fast)) " ++ ("(block slow () (attrs " ++ (BlkAttr ++ (") " ++ (Call ++ (" (jump j r)) " ++ ("(block fast () (jump j y)) " ++ "(block j ((p val)) (= (lp i64) (l.val.bits p)) (= (s i64) (l.add lp n)) (= (q val) (l.fix.word s)) (ret x)))")))))))))).

%% Parsed AIR-L function of xa-be-a64-w13a-fn-src.
xa_be_a64_w13a_fn(Nm, Call, BlkAttr) ->
    al_cdr(xa_air_parse_func(al_car(xa_std_parse_lisp(xa_be_a64_w13a_fn_src(Nm, Call, BlkAttr))))).

%% MIR flags of the first instruction named `op` across the MIR blocks `blks` from block `i`, or -1.
xa_be_a64_w13a_op_flags(Blks, I, Op) ->
    case (I >= al_len(Blks)) of
        true -> -1;
        false ->
            R = xa_be_a64_w13a_op_flags_insts(al_at(al_at(Blks, I), 4), 0, Op),
            case (R >= 0) of
                true -> R;
                false -> xa_be_a64_w13a_op_flags(Blks, al_wrap((I + 1)), Op)
            end
    end.

%% MIR flags of the first instruction named `op` in minsts from `j`, or -1.
xa_be_a64_w13a_op_flags_insts(Ms, J, Op) ->
    case (J >= al_len(Ms)) of
        true -> -1;
        false -> case (al_at(al_at(Ms, J), 0) =:= Op) of
            true -> al_at(al_at(Ms, J), 4);
            false -> xa_be_a64_w13a_op_flags_insts(Ms, al_wrap((J + 1)), Op)
        end
    end.

%% MIR flags of the call `op` of fixture function `f` built with NHR callee map `nhr-m`.
xa_be_a64_w13a_call_flags(F, Op, NhrM) ->
    Mir = xa_be_a64_build_mir_with_scan_nhr(F, xa_air_ra_target_a64(), #{}, NhrM),
    xa_be_a64_w13a_op_flags(al_at(al_nth(0, Mir), 3), 0, Op).

%% True when the call `op` of `f` is (`want-p`) or is not a MIR cold safepoint (flag 256).
xa_be_a64_w13a_csp_is_p(F, Op, NhrM, WantP) ->
    Fl = xa_be_a64_w13a_call_flags(F, Op, NhrM),
    case (Fl >= 0) of
        true ->
            case al_truthy(WantP) of
                true -> ((Fl band 259) =:= 259);
                false -> ((Fl band 256) =:= 0)
            end;
        false -> nil
    end.

%% MIR conversion checks: a safepoint `call.rt` / `call` in a cold block becomes a cold safepoint; a `nogc` runtime
%% call, a `call.clo`, an NHR-demoted call, a hot-block call and any call of a function with a handler block stay
%% ordinary. Returns nil or the first failing label.
xa_be_a64_w13a_mir_checks() ->
    Rt = xa_be_a64_w13a_fn("f_rt", "(= (r val) (call.rt (sym rt_add2) x y))", "cold"),
    Ng = xa_be_a64_w13a_fn("f_ng", "(= (r val) (call.rt (sym rt_b_ge) x y))", "cold"),
    Cl = xa_be_a64_w13a_fn("f_cl", "(= (r val) (call.clo y x))", "cold"),
    Us = xa_be_a64_w13a_fn("f_us", "(= (r val) (call (sym g) x y))", "cold"),
    Hd = xa_be_a64_w13a_fn("f_hd", "(= (r val) (call.rt (sym rt_add2) x y))", "handler"),
    Ht = xa_be_a64_w13a_fn("f_ht", "(= (r val) (call.rt (sym rt_add2) x y))", "loop-header"),
    case (not al_truthy(xa_be_a64_w13a_csp_is_p(Rt, "call.rt", nil, true))) of
        true -> "cold call.rt is not a cold safepoint";
        false -> case (not al_truthy(xa_be_a64_w13a_csp_is_p(Us, "call", nil, true))) of
            true -> "cold call is not a cold safepoint";
            false -> case (not al_truthy(xa_be_a64_w13a_csp_is_p(Ng, "call.rt", nil, nil))) of
                true -> "nogc call.rt became a cold safepoint";
                false -> case (not al_truthy(xa_be_a64_w13a_csp_is_p(Cl, "call.clo", nil, nil))) of
                    true -> "call.clo became a cold safepoint";
                    false -> case (not al_truthy(xa_be_a64_w13a_csp_is_p(Us, "call", al_put(#{}, "g", true), nil))) of
                        true -> "NHR-demoted call became a cold safepoint";
                        false -> case al_truthy(xa_be_a64_cold_csp_ok_p(Hd)) of
                            true -> "handler function admitted cold safepoints";
                            false -> case (not al_truthy(xa_be_a64_w13a_csp_is_p(Ht, "call.rt", nil, nil))) of
                                true -> "hot-block call became a cold safepoint";
                                false -> case (not (al_truthy(xa_air_ra_tgt_cold_calls_p(xa_air_ra_target_a64())) andalso
                                    al_truthy(xa_air_ra_tgt_cold_calls_p(xa_air_ra_target_x64())) andalso
                                    (not al_truthy(xa_air_ra_tgt_cold_calls_p(xa_air_ra_target_x64_nhr()))))) of
                                    true -> "loop-exit cold-call target predicate";
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Instruction list of the compiled fixture function `f` (checked; `fast-p` selects the O(N) allocator), or nil on a
%% compile error.
xa_be_a64_w13a_compile(F, FastP) ->
    R = xa_be_a64_compile_fn_with_tgt(F, #{}, #{}, xa_cmod_new(), FastP, true, xa_air_ra_target_a64()),
    case al_truthy(xa_air_err_p(R)) of
        true -> nil;
        false -> al_nth(0, al_cdr(R))
    end.

%% Emission and evidence checks on the compiled `f_rt` fixture: the cold block saves every value live across the call,
%% reloads it after the result capture and scrubs its GC slot, and the `csp-v1` evidence records the frame, every call
%% and the site. Returns nil or the first failing label.
xa_be_a64_w13a_emit_checks() ->
    FRt = xa_be_a64_w13a_fn("f_rt", "(= (r val) (call.rt (sym rt_add2) x y))", "cold"),
    Ir = xa_be_a64_w13a_compile(FRt, nil),
    IrFast = xa_be_a64_w13a_compile(FRt, true),
    V = case (Ir =:= nil orelse Ir =:= []) of
        true -> al_vec([]);
        false -> xa_air_list_to_vec(Ir)
    end,
    Ev = case (Ir =:= nil orelse Ir =:= []) of
        true -> "";
        false -> xa_be_a64_csp_ev_text(V)
    end,
    Pr = xa_std_parse_lisp(Ev),
    case (Ir =:= nil orelse Ir =:= []) of
        true -> "f_rt fixture failed to compile";
        false -> case (IrFast =:= nil orelse IrFast =:= []) of
            true -> "f_rt fixture failed to compile (and pass the post-RA check) with the O(N) allocator";
            false -> case (string_find(Ev, "(site ", 0) < 0) of
                true -> ("no site record in the evidence: " ++ Ev);
                false -> case (string_find(Ev, "(call \"rt_add2\") 1)", 0) < 0) of
                    true -> ("rt_add2 call record missing: " ++ Ev);
                    false -> case (not ((is_list(Pr) andalso Pr =/= []) andalso (xa_list_len(al_car(Pr)) >= 7))) of
                        true -> ("evidence does not parse: " ++ Ev);
                        false -> case (string_find(xa_be_a64_mir_dump_ev(nil, Ir), " (ev 1 (csp-v1 ", 0) < 0) of
                            true -> "dump evidence element shape";
                            false -> case (not (xa_be_a64_mir_dump_root() =:= "xa-air-a64-mir-dump-v2")) of
                                true -> "dump root is not -v2";
                                false -> case (string_find(
                                    xa_be_a64_mir_dump_head("a64-alien-s", nil, nil),
                                    "(xa-air-a64-mir-dump-v2 \"a64-alien-s\" nil nil",
                                    0
                                ) < 0) of
                                    true -> "Typed Alien-S dump head";
                                    false -> case al_truthy(xa_be_a64_csp_mode_ok_p(xa_cmod_new(), true, nil)) of
                                        true -> "fast-RA / sandbox compile admitted cold safepoints";
                                        false -> case al_truthy(xa_be_a64_csp_mode_ok_p(
                                            xa_cmod_new(),
                                            nil,
                                            xa_sb_put("__acr_b_self", ["rt_acr_self", "rt_acr_clo_self", 0], #{})
                                        )) of
                                            true -> "ACR compile admitted cold safepoints";
                                            false -> case (not al_truthy(xa_be_a64_csp_mode_ok_p(xa_cmod_new(), nil, nil))) of
                                                true -> "stock compile refused cold safepoints";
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
    end.

%% Evidence fixture: a counted frame (N = 3), a saved x1 around `bl rt_add2` with reload and scrub, and a noreturn trap.
xa_be_a64_w13a_ev_fixture() ->
    [
        [lbl, "f"],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 32],
        [movz, 16, 3, 0],
        ['stp-off', 19, 16, 29, -2],
        [movz, 16, 7, 0],
        ['stp-off', 16, 16, 29, -4],
        [cbz, 0, 9],
        ['stur-x', 1, 29, -32],
        ['mov-rr', 0, 19],
        [bl, "rt_add2"],
        ['mov-rr', 2, 0],
        ['ldur-x', 1, 29, -32],
        [movz, 16, 7, 0],
        ['stur-x', 16, 29, -32],
        ['mov-rr', 0, 1],
        ['ldur-x', 19, 29, -16],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret],
        [lbl, 9],
        [bl, "rt_err_type"],
        [brk, 0]
    ].

%% Producer checks on the hand fixture: frame `(N . PEND)`, call origins and the recognized `val` site.
xa_be_a64_w13a_ev_checks() ->
    V = xa_air_list_to_vec(xa_be_a64_w13a_ev_fixture()),
    Ev = xa_be_a64_csp_ev_text(V),
    Want = ("(csp-v1 3 7 (imap) (def) (use) (calls (11 (call \"rt_add2\") 1) (22 (rt trap) 0))" ++ " (site 11 (plan (\"x1\" val -32))))"),
    case (Ev =:= Want) of
        true -> nil;
        false -> ("fixture evidence " ++ Ev ++ " != " ++ Want)
    end.

%% W13-A selftest: MIR conversion, emission, producer evidence and the AArch64 RA cold-safepoint group; t on success,
%% else an error naming the first failing check.
xa_be_a64_w13a_csp_selftest() ->
    E1 = xa_be_a64_w13a_mir_checks(),
    case (not (E1 =:= nil orelse E1 =:= [])) of
        true -> error(("w13a csp selftest (MIR): " ++ E1));
        false ->
            E2 = xa_be_a64_w13a_emit_checks(),
            case (not (E2 =:= nil orelse E2 =:= [])) of
                true -> error(("w13a csp selftest (emit): " ++ E2));
                false ->
                    E3 = xa_be_a64_w13a_ev_checks(),
                    case (not (E3 =:= nil orelse E3 =:= [])) of
                        true -> error(("w13a csp selftest (evidence): " ++ E3));
                        false -> true
                    end
            end
    end.

%% Minimal dual-width `lv-avx2` AIR-L module (`f64` add map) for `xa-be-a64-w256-selftest`.
% local
xa_be_a64_w256_selftest_src() ->
    ("(air-module a64_w256\n" ++ "  (func w256_add ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n" ++ "    (attrs (effects read write div sync) loop-opt)\n" ++ "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n" ++ "      (= (l4 i64) (l.sub n (i 4)))\n      (= (l2 i64) (l.sub n (i 2)))\n      (jump sel))\n" ++ "    (block sel () (attrs lv-avx2)\n      (= (hx b1) (l.cpu.has (sym avx2-fma)))\n      (br hx (h4 (i 0)) (h2 (i 0))))\n" ++ "    (block h4 ((i4 i64)) (attrs loop-header)\n      (= (c4 b1) (l.le i4 l4))\n      (br c4 b4 vz))\n" ++ "    (block b4 ()\n      (= (s4 i64) (l.shl i4 (i 3)))\n      (= (o4 i64) (l.add s4 (i 11)))\n" ++ "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4))\n      (= (vb (vec f64 4)) (v.load (type (vec f64 4)) b o4))\n" ++ "      (= (vr (vec f64 4)) (v.add va vb))\n      (v.store (type (vec f64 4)) d o4 vr)\n" ++ "      (= (n4 i64) (l.add i4 (i 4)))\n      (jump h4 n4))\n" ++ "    (block vz ()\n      (v.zeroupper)\n      (jump done i4))\n" ++ "    (block h2 ((i2 i64)) (attrs loop-header)\n      (= (c2 b1) (l.le i2 l2))\n      (br c2 b2 (done i2)))\n" ++ "    (block b2 ()\n      (= (s2 i64) (l.shl i2 (i 3)))\n      (= (o2 i64) (l.add s2 (i 11)))\n" ++ "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2))\n      (= (vb2 (vec f64 2)) (v.load (type (vec f64 2)) b o2))\n" ++ "      (= (vr2 (vec f64 2)) (v.add va2 vb2))\n      (v.store (type (vec f64 2)) d o2 vr2)\n" ++ "      (= (n2 i64) (l.add i2 (i 2)))\n      (jump h2 n2))\n" ++ "    (block done ((ix i64))\n      (ret d))))\n").

%% Mismatched-exit `lv-avx2` fixture (vz exits to `done`, h2 exits to `done2`): must fail closed to 128-bit strip.
% local
xa_be_a64_w256_bad_exit_src() ->
    ("(air-module a64_w256_bad\n" ++ "  (func w256_bad ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n" ++ "    (attrs (effects read write div sync) loop-opt)\n" ++ "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n" ++ "      (= (l4 i64) (l.sub n (i 4)))\n      (= (l2 i64) (l.sub n (i 2)))\n      (jump sel))\n" ++ "    (block sel () (attrs lv-avx2)\n      (= (hx b1) (l.cpu.has (sym avx2-fma)))\n      (br hx (h4 (i 0)) (h2 (i 0))))\n" ++ "    (block h4 ((i4 i64)) (attrs loop-header)\n      (= (c4 b1) (l.le i4 l4))\n      (br c4 b4 vz))\n" ++ "    (block b4 ()\n      (= (s4 i64) (l.shl i4 (i 3)))\n      (= (o4 i64) (l.add s4 (i 11)))\n" ++ "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4))\n" ++ "      (v.store (type (vec f64 4)) d o4 va)\n      (= (n4 i64) (l.add i4 (i 4)))\n      (jump h4 n4))\n" ++ "    (block vz ()\n      (v.zeroupper)\n      (jump done i4))\n" ++ "    (block h2 ((i2 i64)) (attrs loop-header)\n      (= (c2 b1) (l.le i2 l2))\n      (br c2 b2 (done2 i2)))\n" ++ "    (block b2 ()\n      (= (s2 i64) (l.shl i2 (i 3)))\n      (= (o2 i64) (l.add s2 (i 11)))\n" ++ "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2))\n" ++ "      (v.store (type (vec f64 2)) d o2 va2)\n      (= (n2 i64) (l.add i2 (i 2)))\n      (jump h2 n2))\n" ++ "    (block done ((ix i64))\n      (ret d))\n" ++ "    (block done2 ((iy i64))\n      (ret a))))\n").

%% Preheader-chained `lv-avx2` fixture with intra-header `(len-of d2)` param fact and `v.div` f32 fixture.
% local
xa_be_a64_w256_lenof_src() ->
    ("(air-module a64_w256_lf\n" ++ "  (func w256_lf ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n" ++ "    (attrs (effects read write div sync) loop-opt)\n" ++ "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n" ++ "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n" ++ "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx p4 p2))\n" ++ "    (block p4 () (jump (h4 (i 0) d)))\n" ++ "    (block h4 ((i4 i64 ((len-of d4))) (d4 val ((kind f64-vec)))) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n" ++ "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11))) (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (v.store (type (vec f64 4)) d4 o4 va) (= (n4 i64) (l.add i4 (i 4))) (jump (h4 n4 d4)))\n" ++ "    (block vz () (v.zeroupper) (jump (done i4)))\n" ++ "    (block p2 () (jump (h2 (i 0) d)))\n" ++ "    (block h2 ((i2 i64 ((len-of d2))) (d2 val ((kind f64-vec)))) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done i2)))\n" ++ "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11))) (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (v.store (type (vec f64 2)) d2 o2 va2) (= (n2 i64) (l.add i2 (i 2))) (jump (h2 n2 d2)))\n" ++ "    (block done ((ix i64)) (ret d)))\n" ++ "  (func f32_vdiv ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec)))) -> (val)\n" ++ "    (attrs (effects read write) loop-opt)\n" ++ "    (block entry ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec))))\n" ++ "      (= (va (vec f32 4)) (v.load (type (vec f32 4)) a (i 11))) (= (vb (vec f32 4)) (v.load (type (vec f32 4)) b (i 11)))\n" ++ "      (= (vr (vec f32 4)) (v.div va vb)) (v.store (type (vec f32 4)) d (i 11) vr) (ret d))))\n").

%% Self-test for AArch64 dual-128-bit NEON legalization (`xa-be-a64-neon-w256-fn`), `f32` quieting, and `ldp`/`stp q`.
xa_be_a64_w256_selftest() ->
    Fwd = xa_be_a64_peep_pair_ldst_ex(
        [['add-i', 2, 1, 16], ['ldr-rq', 0, 20, 1, 0], ['ldr-rq', 1, 20, 2, 0]],
        nil,
        nil
    ),
    Rev = xa_be_a64_peep_pair_ldst_ex(
        [['add-i', 2, 1, 16], ['ldr-rq', 0, 20, 2, 0], ['ldr-rq', 1, 20, 1, 0]],
        nil,
        nil
    ),
    DupLd = xa_be_a64_peep_pair_ldst_ex(
        [['add-i', 2, 1, 16], ['ldr-rq', 0, 20, 1, 0], ['ldr-rq', 0, 20, 2, 0]],
        nil,
        nil
    ),
    DupSt = xa_be_a64_peep_pair_ldst_ex(
        [['add-i', 2, 1, 16], ['str-rq', 0, 19, 1, 0], ['str-rq', 0, 19, 2, 0]],
        nil,
        nil
    ),
    Clob = xa_be_a64_peep_pair_ldst_ex(
        [['add-i', 2, 1, 16], ['add-i', 1, 1, 8], ['ldr-rq', 0, 20, 1, 0], ['ldr-rq', 1, 20, 2, 0]],
        nil,
        nil
    ),
    ClobLdp = xa_be_a64_peep_pair_ldst_ex(
        [['add-i', 2, 1, 16], ['ldp-post', 5, 6, 1, 16], ['ldr-rq', 0, 20, 1, 0], ['ldr-rq', 1, 20, 2, 0]],
        nil,
        nil
    ),
    ClobStp = xa_be_a64_peep_pair_ldst_ex(
        [['add-i', 2, 1, 16], ['stp-pre', 5, 6, 1, -16], ['ldr-rq', 0, 20, 1, 0], ['ldr-rq', 1, 20, 2, 0]],
        nil,
        nil
    ),
    Vol = xa_be_a64_peep_pair_ldst_ex(
        [['add-i', 2, 1, 16], ['ldr-rq', 0, 20, 1, 0], ['ldr-rq', 1, 20, 2, 0]],
        nil,
        true
    ),
    Live16 = xa_be_a64_peep_pair_ldst_ex(
        [
            ['add-i', 2, 1, 16],
            [movz, 16, 42, 0],
            ['ldr-rq', 0, 20, 1, 0],
            ['ldr-rq', 1, 20, 2, 0],
            ['add-r', 0, 0, 16],
            [ret]
        ],
        nil,
        nil
    ),
    Live16Br = xa_be_a64_peep_pair_ldst_ex(
        [
            ['add-i', 2, 1, 16],
            [movz, 16, 42, 0],
            ['ldr-rq', 0, 20, 1, 0],
            ['ldr-rq', 1, 20, 2, 0],
            [b, ".Luse16"],
            [lbl, ".Luse16"],
            ['add-r', 0, 0, 16],
            [ret]
        ],
        nil,
        nil
    ),
    Dead16Ok = xa_be_a64_peep_pair_ldst_ex(
        [
            ['add-i', 2, 1, 16],
            [movz, 16, 42, 0],
            ['ldr-rq', 0, 20, 1, 0],
            ['ldr-rq', 1, 20, 2, 0],
            [movz, 16, 99, 0],
            ['add-r', 0, 0, 16],
            [ret]
        ],
        nil,
        nil
    ),
    Pr = xa_air_parse_str(xa_be_a64_w256_selftest_src()),
    Fn0 = case al_truthy(al_car(Pr)) of
        true -> al_car(xa_air_mod_funcs(al_cdr(Pr)));
        false -> nil
    end,
    Fn1 = case (Fn0 =:= nil orelse Fn0 =:= []) of
        true -> nil;
        false -> xa_be_a64_neon_w256_fn(Fn0)
    end,
    Bpr = xa_air_parse_str(xa_be_a64_w256_bad_exit_src()),
    Bfn0 = case al_truthy(al_car(Bpr)) of
        true -> al_car(xa_air_mod_funcs(al_cdr(Bpr)));
        false -> nil
    end,
    Bfn1 = case (Bfn0 =:= nil orelse Bfn0 =:= []) of
        true -> nil;
        false -> xa_be_a64_neon_w256_fn(Bfn0)
    end,
    BStrip = case (Bfn1 =:= nil orelse Bfn1 =:= []) of
        true -> nil;
        false -> (xa_air_blk_name(al_at(xa_air_fn_blocks(Bfn1), 1)) =:= "sel")
    end,
    BNoH4 = case (Bfn1 =:= nil orelse Bfn1 =:= []) of
        true -> nil;
        false -> al_null(maps:get("h4", xa_air_fn_blkidx(Bfn1), nil))
    end,
    Lpr = xa_air_parse_str(xa_be_a64_w256_lenof_src()),
    Lf0 = case al_truthy(al_car(Lpr)) of
        true -> al_nth(0, xa_air_mod_funcs(al_cdr(Lpr)));
        false -> nil
    end,
    Lf1 = case (Lf0 =:= nil orelse Lf0 =:= []) of
        true -> nil;
        false -> xa_be_a64_neon_w256_fn(Lf0)
    end,
    Lp2 = case (Lf1 =:= nil orelse Lf1 =:= []) of
        true -> nil;
        false ->
            Pi = maps:get("p2", xa_air_fn_blkidx(Lf1), nil),
            case is_number(Pi) of
                true -> al_at(xa_air_fn_blocks(Lf1), Pi);
                false -> nil
            end
    end,
    LfOk = ((not (Lp2 =:= nil orelse Lp2 =:= [])) andalso
        (xa_air_v_param_facts(al_car(xa_air_blk_params(Lp2))) =:= [["len-of", xa_air_v_param_name(al_nth(1, xa_air_blk_params(Lp2)))]])),
    Dv0 = case al_truthy(al_car(Lpr)) of
        true -> al_nth(1, xa_air_mod_funcs(al_cdr(Lpr)));
        false -> nil
    end,
    Dv1 = case (Dv0 =:= nil orelse Dv0 =:= []) of
        true -> nil;
        false -> xa_be_a64_neon_f32_quiet_fn(Dv0)
    end,
    DvOk = ((not (Dv1 =:= nil orelse Dv1 =:= [])) andalso
        (al_len(xa_air_blk_insts(al_at(xa_air_fn_blocks(Dv1), 0))) > al_len(xa_air_blk_insts(al_at(xa_air_fn_blocks(Dv0), 0))))),
    Cr = case (Fn0 =:= nil orelse Fn0 =:= []) of
        true -> xa_air_err("parse");
        false -> xa_be_a64_compile_mod_opts(al_cdr(Pr), #{}, xa_cmod_new(), nil, true)
    end,
    Ir = case al_truthy(xa_air_err_p(Cr)) of
        true -> nil;
        false -> al_car(al_nth(0, al_cdr(Cr)))
    end,
    Ok = case (Fwd =:= [['add-i', 2, 1, 16], ['add-r', 16, 20, 1], ['ldp-q-off', 0, 1, 16, 0]]) of
        true ->
            case (Rev =:= [['add-i', 2, 1, 16], ['add-r', 16, 20, 1], ['ldp-q-off', 1, 0, 16, 0]]) of
                true ->
                    case (DupLd =:= [['add-i', 2, 1, 16], ['ldr-rq', 0, 20, 1, 0], ['ldr-rq', 0, 20, 2, 0]]) of
                        true ->
                            case (DupSt =:= [['add-i', 2, 1, 16], ['add-r', 16, 19, 1], ['stp-q-off', 0, 0, 16, 0]]) of
                                true ->
                                    case (Clob =:= [['add-i', 2, 1, 16], ['add-i', 1, 1, 8], ['ldr-rq', 0, 20, 1, 0], ['ldr-rq', 1, 20, 2, 0]]) of
                                        true ->
                                            case (ClobLdp =:= [['add-i', 2, 1, 16], ['ldp-post', 5, 6, 1, 16], ['ldr-rq', 0, 20, 1, 0], ['ldr-rq', 1, 20, 2, 0]]) of
                                                true ->
                                                    case (ClobStp =:= [['add-i', 2, 1, 16], ['stp-pre', 5, 6, 1, -16], ['ldr-rq', 0, 20, 1, 0], ['ldr-rq', 1, 20, 2, 0]]) of
                                                        true ->
                                                            case (Vol =:= [['add-i', 2, 1, 16], ['ldr-rq', 0, 20, 1, 0], ['ldr-rq', 1, 20, 2, 0]]) of
                                                                true ->
                                                                    case (Live16 =:= [
                                                                        ['add-i', 2, 1, 16],
                                                                        [movz, 16, 42, 0],
                                                                        ['ldr-rq', 0, 20, 1, 0],
                                                                        ['ldr-rq', 1, 20, 2, 0],
                                                                        ['add-r', 0, 0, 16],
                                                                        [ret]
                                                                    ]) of
                                                                        true ->
                                                                            case (Live16Br =:= [
                                                                                ['add-i', 2, 1, 16],
                                                                                [movz, 16, 42, 0],
                                                                                ['ldr-rq', 0, 20, 1, 0],
                                                                                ['ldr-rq', 1, 20, 2, 0],
                                                                                [b, ".Luse16"],
                                                                                [lbl, ".Luse16"],
                                                                                ['add-r', 0, 0, 16],
                                                                                [ret]
                                                                            ]) of
                                                                                true ->
                                                                                    case (Dead16Ok =:= [
                                                                                        ['add-i', 2, 1, 16],
                                                                                        [movz, 16, 42, 0],
                                                                                        ['add-r', 16, 20, 1],
                                                                                        ['ldp-q-off', 0, 1, 16, 0],
                                                                                        [movz, 16, 99, 0],
                                                                                        ['add-r', 0, 0, 16],
                                                                                        [ret]
                                                                                    ]) of
                                                                                        true ->
                                                                                            case (not (Fn1 =:= nil orelse Fn1 =:= [])) of
                                                                                                true ->
                                                                                                    case (not al_truthy(xa_air_opt_lv_avx2_p(Fn1))) of
                                                                                                        true ->
                                                                                                            case (not (Bfn1 =:= nil orelse Bfn1 =:= [])) of
                                                                                                                true ->
                                                                                                                    case (not al_truthy(xa_air_opt_lv_avx2_p(Bfn1))) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(BStrip) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(BNoH4) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(LfOk) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(DvOk) of
                                                                                                                                                        true ->
                                                                                                                                                            case (not (Ir =:= nil orelse Ir =:= [])) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_op_p(Ir, 'ldp-q-off')) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(Ir, 'stp-q-off')) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    xa_be_a64_ir_has_op_p(Ir, 'v-fadd');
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
    case al_truthy(Ok) of
        true -> true;
        false ->
            error(("w256 selftest: " ++ format_sexp(
    [
        pr,
        al_car(Pr),
        fn1,
        (not (Fn1 =:= nil orelse Fn1 =:= [])),
        avx2,
        case al_truthy(Fn1) of
            true -> xa_air_opt_lv_avx2_p(Fn1);
            false -> no
        end,
        bpr,
        al_car(Bpr),
        'b-no-h4',
        BNoH4,
        'lf-ok',
        LfOk,
        'dv-ok',
        DvOk,
        'clob-ldp',
        ClobLdp,
        'clob-stp',
        ClobStp,
        cr,
        case al_truthy(xa_air_err_p(Cr)) of
            true -> Cr;
            false -> ok
        end,
        ldp,
        case al_truthy(Ir) of
            true -> xa_be_a64_ir_has_op_p(Ir, 'ldp-q-off');
            false -> nil
        end,
        stp,
        case al_truthy(Ir) of
            true -> xa_be_a64_ir_has_op_p(Ir, 'stp-q-off');
            false -> nil
        end,
        fadd,
        case al_truthy(Ir) of
            true -> xa_be_a64_ir_has_op_p(Ir, 'v-fadd');
            false -> nil
        end
    ]
)))
    end.

%% Self-test for branchless boolean/select compaction, tail-diamond hoisting, suffix-aware epilogue merging,
%% dual-imm/x17 store pairing, 1-bit compare merging, narrow-load mask unscaling, and multi-array idx11 sharing.
xa_be_a64_scalar_dens_selftest() ->
    CsetOrr = xa_be_a64_peep_post(
        [
            [lbl, "f1"],
            ['cmp-i', 0, 1],
            [cset, 23, "eq"],
            ['adds-r', 2, 0, 1],
            [cset, 9, "vs"],
            ['orr-r', 23, 23, 9],
            ['mov-rr', 0, 23],
            [ret]
        ]
    ),
    CsetAndNeg = xa_be_a64_peep_post([[lbl, "f2"], ['cmp-i', 0, 1], [cset, 9, "eq"], ['and-r', 1, 1, 9], ['mov-rr', 0, 1], [ret]]),
    CsetTst = xa_be_a64_peep_post(
        [
            [lbl, "f3"],
            ['cmp-i', 0, 1],
            [cset, 4, "eq"],
            ['cmp-i', 2, 3],
            [cset, 9, "lt"],
            ['tst-r', 4, 9],
            [bcond, "eq", 10],
            [movz, 0, 1, 0],
            [ret],
            [lbl, 10],
            [movz, 0, 2, 0],
            [ret]
        ]
    ),
    CsetSink = xa_be_a64_peep_post(
        [
            [lbl, "f4"],
            ['cmp-r', 2, 3],
            [cset, 9, "cc"],
            [ubfm, 2, 2, 61, 60],
            [cbnz, 9, 10],
            [bl, "rt_prim_oob"],
            [brk, 0],
            [lbl, 10],
            ['mov-rr', 0, 2],
            [ret]
        ]
    ),
    Cmp1b = xa_be_a64_peep_post(
        [
            [lbl, "f5"],
            ['cmp-i', 0, 65],
            [bcond, "eq", 10],
            ['cmp-i', 0, 97],
            [bcond, "eq", 10],
            [movz, 0, 0, 0],
            [ret],
            [lbl, 10],
            [movz, 0, 1, 0],
            [ret]
        ]
    ),
    Cmp1bNeg = xa_be_a64_peep_post(
        [
            [lbl, "f6"],
            ['cmp-i', 0, 65],
            [bcond, "eq", 10],
            ['cmp-i', 0, 68],
            [bcond, "eq", 10],
            [movz, 0, 0, 0],
            [ret],
            [lbl, 10],
            [movz, 0, 1, 0],
            [ret]
        ]
    ),
    Td = xa_be_a64_peep_post(
        [
            [lbl, "f7"],
            [cbz, 0, 10],
            ['mov-rr', 1, 2],
            [b, 11],
            [lbl, 10],
            ['neg-r', 2, 2],
            ['mov-rr', 1, 2],
            [lbl, 11],
            ['mov-rr', 0, 1],
            [ret]
        ]
    ),
    EpiMix = xa_be_a64_peep_pair_ldst(
        [
            [lbl, "xfn_em"],
            [cbz, 0, 10],
            ['str-x', 31, 28, 224],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret],
            [lbl, 10],
            [movz, 0, 7, 0],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ],
        nil
    ),
    St2Ok = xa_be_a64_peep_pair_ldst(
        [
            [lbl, "f8"],
            [movz, 16, 1, 0],
            ['stur-x', 16, 0, 0],
            [movz, 16, 2, 0],
            ['stur-x', 16, 0, 8],
            [movz, 17, 0, 0],
            [ret]
        ],
        nil
    ),
    St2TcNeg = xa_be_a64_peep_pair_ldst(
        [
            [lbl, "f9"],
            [movz, 16, 1, 0],
            ['str-x', 16, 28, 216],
            [movz, 16, 2, 0],
            ['str-x', 16, 28, 224],
            [movz, 17, 0, 0],
            [ret]
        ],
        nil
    ),
    Idx11 = xa_be_a64_peep_post(
        [
            [lbl, "f10"],
            ['add-i', 16, 20, 11],
            ['ldr-rd', 0, 16, 0, 0],
            ['add-i', 16, 21, 11],
            ['ldr-rd', 1, 16, 0, 0],
            ['fadd-d', 0, 0, 1],
            ['add-i', 16, 22, 11],
            ['str-rd', 0, 16, 0, 0],
            [movz, 16, 0, 0],
            [ret]
        ]
    ),
    UnscBm = xa_be_a64_peep_post(
        [
            [lbl, "f11"],
            ['ldr-rb', 9, 2, 3, 0],
            [ubfm, 9, 9, 61, 60],
            ['and-bm', 9, 9, 55, 1],
            ['cmp-i', 9, 1024],
            [bcond, "ne", 10],
            [movz, 0, 1, 0],
            [ret],
            [lbl, 10],
            [movz, 0, 0, 0],
            [ret]
        ]
    ),
    UnscB63Neg = xa_be_a64_peep_post(
        [
            [lbl, "f11b"],
            ['ldrsw-x', 9, 2, 0],
            [ubfm, 9, 9, 61, 60],
            ['tst-bm', 9, 1, 0],
            [bcond, "mi", 10],
            [movz, 0, 1, 0],
            [ret],
            [lbl, 10],
            [movz, 0, 0, 0],
            [ret]
        ]
    ),
    Mul3 = xa_be_a64_peep_post([[lbl, "f12"], [ubfm, 9, 0, 62, 61], ['sub-r', 9, 9, 0], ['mov-rr', 0, 9], [movz, 9, 0, 0], [ret]]),
    CsId = xa_be_a64_peep_post([[lbl, "f13"], [csel, 0, 2, 2, "eq"], ['orr-r', 0, 0, 0], [ret]]),
    MovkNeg = xa_be_a64_peep_post(
        [
            [lbl, "f14"],
            [movz, 13, 1, 0],
            [movk, 13, 1, 1],
            ['cmp-i', 1, 2],
            [cset, 14, "lt"],
            ['and-r', 9, 13, 14],
            ['mov-rr', 0, 9],
            [ret]
        ]
    ),
    UnkNeg = xa_be_a64_peep_post(
        [
            [lbl, "f15"],
            [movz, 13, 1, 0],
            [crc32cx, 13, 13, 1],
            ['cmp-i', 1, 2],
            [cset, 14, "lt"],
            ['and-r', 9, 13, 14],
            ['mov-rr', 0, 9],
            [ret]
        ]
    ),
    MsrNeg = xa_be_a64_peep_post(
        [
            [lbl, "f16"],
            ['cmp-r', 2, 3],
            [cset, 9, "cc"],
            ['msr-sysreg', 2, 0],
            [cbnz, 9, 10],
            [bl, "rt_prim_oob"],
            [brk, 0],
            [lbl, 10],
            ['mov-rr', 0, 2],
            [ret]
        ]
    ),
    X30SinkNeg = xa_be_a64_peep_post(
        [
            [lbl, "f17"],
            ['and-bm', 9, 30, 0, 0],
            ['mov-rr', 30, 0],
            [cbnz, 9, 10],
            [movz, 0, 1, 0],
            [ret],
            [lbl, 10],
            [movz, 0, 2, 0],
            [ret]
        ]
    ),
    X29SinkNeg = xa_be_a64_peep_post(
        [
            [lbl, "f18"],
            ['and-bm', 9, 29, 0, 0],
            ['ldp-post', 29, 30, 31, 2],
            [cbnz, 9, 10],
            [movz, 0, 1, 0],
            [ret],
            [lbl, 10],
            [movz, 0, 2, 0],
            [ret]
        ]
    ),
    StppreB1Neg = xa_be_a64_peep_post(
        [
            [lbl, "f19"],
            [movz, 1, 1, 0],
            ['stp-pre', 5, 6, 1, -16],
            ['cmp-i', 2, 3],
            [cset, 9, "eq"],
            ['orr-r', 0, 1, 9],
            [ret]
        ]
    ),
    StppreAndNeg = xa_be_a64_peep_post(
        [
            [lbl, "f20"],
            ['and-bm', 9, 1, 0, 0],
            ['stp-pre', 5, 6, 1, -16],
            [cbnz, 9, 10],
            [movz, 0, 1, 0],
            [ret],
            [lbl, 10],
            [movz, 0, 2, 0],
            [ret]
        ]
    ),
    StppreIdxNeg = xa_be_a64_peep_post(
        [
            [lbl, "f21"],
            ['add-i', 16, 20, 11],
            ['ldr-rd', 0, 16, 1, 0],
            ['stp-pre', 5, 6, 1, -16],
            ['add-i', 16, 21, 11],
            ['ldr-rd', 1, 16, 1, 0],
            ['fadd-d', 0, 0, 1],
            [movz, 16, 0, 0],
            [ret]
        ]
    ),
    C16HdrNeg = xa_be_a64_peep_pair_ldst(
        [
            [lbl, "f22"],
            ['ldur-x', 16, 29, -40],
            ['stur-x', 16, 29, -16],
            ['ldur-x', 16, 29, -32],
            ['stur-x', 16, 29, -8],
            [movz, 16, 0, 0],
            [movz, 17, 0, 0],
            [ret]
        ],
        nil
    ),
    X18BlNeg = xa_be_a64_peep_post(
        [
            [lbl, "f23"],
            [movz, 18, 1, 0],
            [bl, "foo"],
            ['cmp-i', 2, 3],
            [cset, 9, "eq"],
            ['orr-r', 0, 18, 9],
            [ret]
        ]
    ),
    Ok = case al_truthy(xa_be_a64_ir_has_exact_op_p(CsetOrr, [csinc, 23, 23, 31, "vc"])) of
        true ->
            case (not al_truthy(xa_be_a64_ir_has_op_p(CsetAndNeg, csel))) of
                true ->
                    case al_truthy(xa_be_a64_ir_has_exact_op_p(CsetTst, ['ccmp-i', 4, 0, 4, "lt"])) of
                        true ->
                            case (not al_truthy(xa_be_a64_ir_has_op_p(CsetSink, cset))) of
                                true ->
                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(CsetSink, [bcond, "cc", 10])) of
                                        true ->
                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(Cmp1b, ['orr-bm', 16, 0, 59, 0])) of
                                                true ->
                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(Cmp1b, ['cmp-i', 16, 97])) of
                                                        true ->
                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(Cmp1bNeg, 'orr-bm'))) of
                                                                true ->
                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(Td, [cbnz, 0, 10])) of
                                                                        true ->
                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(Td, b))) of
                                                                                true ->
                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(EpiMix, [lbl, ".Ltm_xfn_em_0"])) of
                                                                                        true ->
                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(EpiMix, [b, ".Ltm_xfn_em_0"])) of
                                                                                                true ->
                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(St2Ok, ['stp-off', 17, 16, 0, 0])) of
                                                                                                        true ->
                                                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(St2TcNeg, 'stp-off'))) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(Idx11, ['add-i', 16, 0, 11])) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(Idx11, ['ldr-rd', 1, 21, 16, 0])) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(Idx11, ['str-rd', 0, 22, 16, 0])) of
                                                                                                                                        true ->
                                                                                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(UnscBm, ubfm))) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(UnscBm, ['and-bm', 9, 9, 58, 1])) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(UnscBm, ['cmp-i', 9, 128])) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(UnscB63Neg, ['tst-bm', 9, 1, 0])) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(Mul3, ['add-r-lsl', 0, 0, 0, 1])) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case (CsId =:= [[lbl, "f13"], ['mov-rr', 0, 2], [ret]]) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(MovkNeg, csel))) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case (not al_truthy(xa_be_a64_ir_has_op_p(UnkNeg, csel))) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(MsrNeg, cset)) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    ((not al_truthy(xa_be_a64_ir_has_op_p(X30SinkNeg, tbnz))) andalso
                                                                                                                                                                                                                        (not al_truthy(xa_be_a64_ir_has_op_p(X29SinkNeg, tbnz))) andalso
                                                                                                                                                                                                                        (not al_truthy(xa_be_a64_ir_has_op_p(StppreB1Neg, csinc))) andalso
                                                                                                                                                                                                                        (not al_truthy(xa_be_a64_ir_has_op_p(StppreAndNeg, tbnz))) andalso
                                                                                                                                                                                                                        (not al_truthy(xa_be_a64_ir_has_exact_op_p(StppreIdxNeg, ['add-i', 16, 1, 11]))) andalso
                                                                                                                                                                                                                        (not al_truthy(xa_be_a64_ir_has_op_p(C16HdrNeg, 'stp-off'))) andalso
                                                                                                                                                                                                                        (not al_truthy(xa_be_a64_ir_has_op_p(X18BlNeg, csinc))));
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
    case al_truthy(Ok) of
        true -> true;
        false ->
            error(("a64 scalar-dens selftest failed: " ++ format_sexp(
    [
        orr,
        CsetOrr,
        'and-neg',
        CsetAndNeg,
        tst,
        CsetTst,
        sink,
        CsetSink,
        c1b,
        Cmp1b,
        'c1b-neg',
        Cmp1bNeg,
        td,
        Td,
        epi,
        EpiMix,
        st2,
        St2Ok,
        'st2-neg',
        St2TcNeg,
        idx11,
        Idx11,
        unsc,
        UnscBm,
        mul3,
        Mul3,
        'cs-id',
        CsId
    ]
)))
    end.

%% Unit & adversarial tests for AArch64 mul.ovf strength reduction, tbz/cbz loop rotation, chunk-local external
%% branch veneer reuse, ubfiz/cset-csel/cset-cbz/and-cmp0/tail-merge peepholes, and NEON i64x2/f64x2 reduce.
xa_be_a64_opt_codegen_selftest() ->
    Src = "(air-module opt_cg\n                (func mul8_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 8)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mulm1_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i -1)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i 0)))\n                  (block bok () (ret p)))\n                (func mul0_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 0)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mul1_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 1)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i -1)))\n                  (block bok () (ret p)))\n                (func mul3_ovf ((x i64)) -> (i64)\n                  (attrs (effects) (caps))\n                  (block entry ((x i64))\n                    (= ((p i64) (ov b1)) (l.mul.ovf x (i 3)))\n                    (br ov (bov) (bok)))\n                  (block bov () (ret (i 0)))\n                  (block bok () (ret p)))\n                (func red_v2 ((a (vec i64 2)) (b (vec f64 2))) -> (f64)\n                  (attrs (effects) (caps))\n                  (block entry ((a (vec i64 2)) (b (vec f64 2)))\n                    (= (m i64) (v.reduce (sym mul) (type (vec i64 2)) a))\n                    (= (d f64) (v.reduce (sym mul) (type (vec f64 2)) b))\n                    (= (fm f64) (l.cvt.f64.i64 m))\n                    (= (r f64) (l.fadd fm d))\n                    (ret r))))",
    Pr = xa_air_parse_str(Src),
    M = case al_truthy(al_car(Pr)) of
        true -> al_cdr(Pr);
        false -> error(("opt-cg parse: " ++ al_cdr(Pr)))
    end,
    Fm = al_put(al_put(al_put(al_put(al_put(al_put(#{}, "red_v2", ["xfn_red_v2", "xclo_red_v2", 2]), "mul3_ovf", ["xfn_mul3_ovf", "xclo_mul3_ovf", 1]), "mul1_ovf", ["xfn_mul1_ovf", "xclo_mul1_ovf", 1]), "mul0_ovf", ["xfn_mul0_ovf", "xclo_mul0_ovf", 1]), "mulm1_ovf", ["xfn_mulm1_ovf", "xclo_mulm1_ovf", 1]), "mul8_ovf", ["xfn_mul8_ovf", "xclo_mul8_ovf", 1]),
    Cr = xa_be_a64_compile_mod_opts(M, Fm, xa_cmod_new(), nil, true),
    _Chk = case al_truthy(xa_air_err_p(Cr)) of
        true -> error(al_cdr(Cr));
        false -> nil
    end,
    Irs = al_nth(0, al_cdr(Cr)),
    IrM8 = al_nth(0, Irs),
    IrMm1 = al_nth(1, Irs),
    IrM0 = al_nth(2, Irs),
    IrM1 = al_nth(3, Irs),
    IrM3 = al_nth(4, Irs),
    IrRv = al_nth(5, Irs),
    Vfn1 = [[lbl, "f1"], [bcond, "ls", "rt_sb_stack_err"], [ret]],
    Vfn2 = [[lbl, "f2"], [bcond, "ls", "rt_sb_stack_err"], [ret]],
    S0 = xa_be_a64_stream_new(0, #{}),
    S1 = xa_be_a64_stream_add_fn_ir(Vfn1, 4194304, S0),
    S2 = xa_be_a64_stream_add_fn_ir(Vfn2, 4194304, S1),
    SFar0 = [950000, al_nth(1, S1), nil, nil, 0, nil],
    SFar1 = xa_be_a64_stream_add_fn_ir(Vfn2, 4194304, SFar0),
    VenOk = ((al_nth(0, S1) =:= 12) andalso
        (al_nth(0, S2) =:= 20) andalso
        (al_nth(0, SFar1) =:= 950012) andalso
        maps:is_key(".L_a64ven_rt_sb_stack_err", al_nth(1, S1)) andalso
        (not al_truthy(xa_be_a64_ir_has_op_p(al_nth(5, S1), ".L_a64ven_rt_sb_stack_err")))),
    RotIr = xa_be_a64_rot_run(
        [
            [lbl, "rf"],
            [movz, 0, 0, 0],
            [lbl, 10],
            [tbz, 1, 63, 20],
            ['add-i', 1, 1, 1],
            [b, 10],
            [lbl, 20],
            [ret]
        ]
    ),
    PUbf = xa_be_a64_peephole([[lbl, "pu"], [ubfm, 0, 0, 61, 60], ['and-bm', 0, 0, 0, 7], [ret]]),
    PM17 = xa_be_a64_peephole([[lbl, "pm"], ['mov-rr', 17, 16], ['stur-x', 17, 29, -16], [ret]]),
    PEpi = xa_be_a64_peephole(
        [
            [lbl, "pe"],
            [cbz, 0, 10],
            ['adr-ldr-x', 0, "xsym_a"],
            [ret],
            [lbl, 10],
            ['adr-ldr-x', 0, "xsym_a"],
            [ret]
        ]
    ),
    PXq = xa_be_a64_peephole(
        [
            [lbl, "px"],
            [cbz, 0, 10],
            ['adr-ldr-x', 0, "xq_0"],
            [ret],
            [lbl, 10],
            ['adr-ldr-x', 0, "xq_0"],
            [ret]
        ]
    ),
    PpCneg = xa_be_a64_post_peep(
        [
            [lbl, "pc"],
            ['cmp-i', 1, 0],
            ['neg-r', 4, 1],
            [cset, 3, "lt"],
            ['cmp-i', 3, 0],
            [csel, 1, 4, 1, "ne"],
            ['mov-rr', 0, 1],
            ['str-x', 31, 28, 224],
            [ret]
        ],
        #{},
        nil,
        nil
    ),
    PpUbw = xa_be_a64_post_peep(
        [[lbl, "pw"], [ubfm, 2, 0, 0, 31], ['stur-w', 2, 1, 32], ['str-x', 31, 28, 224], [ret]],
        #{},
        nil,
        nil
    ),
    PpUbwMv = xa_be_a64_post_peep(
        [[lbl, "pw2"], [ubfm, 2, 0, 0, 31], ['stur-w', 2, 1, 32], ['str-x', 31, 28, 224], [ret]],
        #{},
        nil,
        true
    ),
    Ok = case al_truthy(xa_be_a64_ir_has_exact_op_p(IrM8, ['cmp-r-asr', 0, 16, 3])) of
        true ->
            case (not al_truthy(xa_be_a64_ir_has_op_p(IrM8, smulh))) of
                true ->
                    case (not al_truthy(xa_be_a64_ir_has_op_p(IrM8, 'stp-pre'))) of
                        true ->
                            case al_truthy(xa_be_a64_ir_has_exact_op_p(IrMm1, ['subs-r', 0, 31, 0])) of
                                true ->
                                    case (not al_truthy(xa_be_a64_ir_has_op_p(IrMm1, smulh))) of
                                        true ->
                                            case (not al_truthy(xa_be_a64_ir_has_op_p(IrM0, 'cmp-r'))) of
                                                true ->
                                                    case (not al_truthy(xa_be_a64_ir_has_op_p(IrM0, smulh))) of
                                                        true ->
                                                            case (xa_be_a64_ir_count_op_loop(IrM0, bcond, 0) =:= 1) of
                                                                true ->
                                                                    case (not al_truthy(xa_be_a64_ir_has_op_p(IrM1, 'cmp-r'))) of
                                                                        true ->
                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(IrM1, smulh))) of
                                                                                true ->
                                                                                    case (xa_be_a64_ir_count_op_loop(IrM1, bcond, 0) =:= 1) of
                                                                                        true ->
                                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(IrM3, 'stp-pre'))) of
                                                                                                true ->
                                                                                                    case al_truthy(xa_be_a64_ir_has_op_p(IrRv, 'v-umov-d')) of
                                                                                                        true ->
                                                                                                            case al_truthy(xa_be_a64_ir_has_op_p(IrRv, 'v-dup-d')) of
                                                                                                                true ->
                                                                                                                    case (not al_truthy(xa_be_a64_ir_has_op_p(IrRv, 'stur-q'))) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(VenOk) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(RotIr, [tbnz, 1, 63, 10])) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(PUbf, [ubfm, 0, 0, 61, 4])) of
                                                                                                                                                true ->
                                                                                                                                                    case (not al_truthy(xa_be_a64_ir_has_op_p(PUbf, 'and-bm'))) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xa_be_a64_ir_has_exact_op_p(PM17, ['stur-x', 16, 29, -16])) of
                                                                                                                                                                true ->
                                                                                                                                                                    case (xa_be_a64_ir_count_op_loop(PEpi, 'adr-ldr-x', 0) =:= 1) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case (xa_be_a64_ir_count_op_loop(PXq, 'adr-ldr-x', 0) =:= 2) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(PpCneg, [csneg, 1, 1, 1, "ge"])) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(PpCneg, cset))) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case al_truthy(xa_be_a64_ir_has_exact_op_p(PpUbw, ['stur-w', 0, 1, 32])) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case (not al_truthy(xa_be_a64_ir_has_op_p(PpUbw, ubfm))) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    xa_be_a64_ir_has_op_p(PpUbwMv, ubfm);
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
    case al_truthy(Ok) of
        true -> true;
        false ->
            error(("a64 opt-codegen selftest failed: " ++ format_sexp(
    [
        m8,
        IrM8,
        mm1,
        IrMm1,
        m3,
        IrM3,
        rv,
        IrRv,
        ven,
        VenOk,
        rot,
        RotIr,
        ubf,
        PUbf,
        m17,
        PM17,
        epi,
        PEpi,
        xq,
        PXq,
        cneg,
        PpCneg,
        ubw,
        PpUbw,
        mv,
        PpUbwMv
    ]
)))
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

