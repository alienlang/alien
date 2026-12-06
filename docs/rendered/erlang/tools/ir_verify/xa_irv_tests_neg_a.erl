% [Alien pure view (erlang) | 24 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_amir_cat_segs/2, xav_amir_catch_enter_seq/3, xav_amir_catch_exit_seq/0, xav_amir_catch_ret_tail_seq/1, xav_amir_catch_arena_seq/0]).

%% Helper for AIR negative MIR cases: wraps insts in (xa-air-mir-dump "neg" nil nil ((fn-lbl meta-ngc 80 t insts)))
% @macro
xav_amir_neg(Name, FnLbl, MetaNgc, Noguard, Insts) ->
    [cons, Name, [list, [quote, 'xa-air-mir-dump'], "neg", nil, nil, [list, [list, FnLbl, MetaNgc, 80, Noguard, ([list] ++ Insts)]]]].

%% Helper for AIR negative MIR cases carrying explicit 6th-element jump-table target metadata.
% @macro
xav_amir_neg_jtbl(Name, FnLbl, MetaNgc, Noguard, Jtbls, Insts) ->
    [cons, Name, [list, [quote, 'xa-air-mir-dump'], "neg", nil, nil, [list, [list, FnLbl, MetaNgc, 80, Noguard, ([list] ++ Insts), Jtbls]]]].

%% Helper for AIR negative MIR cases assembled from instruction segments (lists of instructions, such as
%% xav-amir-catch-enter-seq), concatenated in order into one function like xav-amir-neg.
% @macro
xav_amir_neg_segs(Name, FnLbl, MetaNgc, Noguard, Segs) ->
    [cons, Name, [list, [quote, 'xa-air-mir-dump'], "neg", nil, nil, [list, [list, FnLbl, MetaNgc, 80, Noguard, ['xav-amir-cat-segs', ([list] ++ Segs), nil]]]]].

%% Concatenate the instruction lists `segs` in order (onto the reversed prefix `acc`).
% -spec xav_amir_cat_segs(list(), list()) -> list().
xav_amir_cat_segs(Segs, Acc) ->
    case (Segs =:= nil orelse Segs =:= []) of
        true -> lists:reverse(Acc);
        false -> xav_amir_cat_segs(al_cdr(Segs), xav_rev_append(al_car(Segs), Acc))
    end.

%% The compiled h.catch.enter sequence through rax/rcx/rdx: test gs:[208], take `ctop + 32` on a non-empty chain
%% (depth-checked against gs:[0] + 63392) or gs:[0] + 8704 on an empty one, fill the record with the handler local
%% label `h` and install it; `l1` and `l2` name its two internal local labels.
% -spec xav_amir_catch_enter_seq(any(), any(), any()) -> list().
xav_amir_catch_enter_seq(H, L1, L2) ->
    [
        [70, 1, 208],
        [10, 1, 0],
        [5, "e", L1],
        [14, 2, 1, 32],
        [70, 0, 0],
        [11, 0, 63392],
        [22, 2, 0],
        [5, "ae", "rt_err_catch_depth"],
        [7, L2],
        [0, L1],
        [70, 2, 0],
        [11, 2, 8704],
        [0, L2],
        [3, 2, 0, 1],
        [3, 2, 8, 5],
        [3, 2, 16, 4],
        [15, 0, H],
        [3, 2, 24, 0],
        [71, 208, 2]
    ].

%% The compiled h.catch.exit sequence: gs:[208] := the innermost record's prev link.
% -spec xav_amir_catch_exit_seq() -> list().
xav_amir_catch_exit_seq() ->
    [[70, 11, 208], [2, 11, 11, 0], [71, 208, 11]].

%% The compiled multi-value h.catch-ret unwind tail delivering `k` values (xav-amir-catch-ret-tail-p).
% -spec xav_amir_catch_ret_tail_seq(any()) -> list().
xav_amir_catch_ret_tail_seq(K) ->
    [
        [4, 11, K],
        [71, 216, 11],
        [2, 10, 9, 16],
        [71, 224, 10],
        [2, 10, 9, 0],
        [71, 208, 10],
        [2, 5, 9, 8],
        [2, 4, 9, 16],
        [2, 11, 9, 24],
        [1, 0, 7],
        [60, 11]
    ].

%% The compiled multi-value h.catch-ret arena-unwind block (xav-amir-catch-arena-unwind-p).
% -spec xav_amir_catch_arena_seq() -> list().
xav_amir_catch_arena_seq() ->
    [
        [18, 7],
        [18, 2],
        [18, 1],
        [18, 8],
        [18, 9],
        [1, 10, 4],
        [31, 4, -16],
        [18, 10],
        [12, 4, 8],
        [2, 7, 9, 8],
        [1, 6, 9],
        [9, "rt_arena_unwind_to"],
        [11, 4, 8],
        [19, 10],
        [1, 4, 10],
        [19, 9],
        [19, 8],
        [19, 1],
        [19, 2],
        [19, 7]
    ].

%% Negative suite group 01, suite entries 1-13 (section A: AIR-H/AIR-L CFG, SSA dominance and Rule P1 fault injections), in original order.
% local
% -spec xav_air_neg_group_01() -> list().
xav_air_neg_group_01() ->
    [
        al_cons("air-neg-missing-term", [
            'air-module',
            m,
            [func, f, [[x, val]], '->', [val], [block, entry, [[x, val]], ['=', [v0, i64], ['l.val.bits', x]]]]
        ]),
        al_cons("air-neg-mid-block-term", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], [ret, x], ['=', [v0, i64], ['l.val.bits', x]], [ret, x]]
            ]
        ]),
        al_cons("air-neg-bad-jump-target", [
            'air-module',
            m,
            [func, f, [[x, val]], '->', [val], [block, entry, [[x, val]], [jump, nonexistent_blk]]]
        ]),
        al_cons("air-neg-bad-br-target", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [c, b1], ['l.eq', [i, 1], [i, 1]]], [br, c, ok_blk, missing_else]],
                [block, ok_blk, nil, [ret, x]]
            ]
        ]),
        al_cons("air-neg-bad-block-arity", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], [jump, join, x, x]],
                [block, join, [[y, val]], [ret, y]]
            ]
        ]),
        al_cons("air-neg-dup-ssa-def", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [v0, i64], ['l.val.bits', x]],
                    ['=', [v0, i64], ['l.add', v0, [i, 1]]],
                    [ret, x]
                ]
            ]
        ]),
        al_cons("air-neg-undef-ssa-use", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [v0, i64], ['l.add', ghost_var, [i, 1]]], [ret, x]]
            ]
        ]),
        al_cons("air-neg-non-dom-use", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [c, b1], ['l.eq', [i, 1], [i, 1]]], [br, c, left, right]],
                [block, left, nil, ['=', [lv, i64], ['l.val.bits', x]], [jump, merge]],
                [block, right, nil, [jump, merge]],
                [block, merge, nil, ['=', [bad, i64], ['l.add', lv, [i, 1]]], [ret, x]]
            ]
        ]),
        al_cons("air-neg-p1-ptr-across-safepoint", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [w, i64], ['l.load', [type, i64], p, [i, 0]]],
                    [ret, r]
                ]
            ]
        ]),
        al_cons("air-neg-p1-untagged-alloc", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.alloc', [i, 24], [i, 0]]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    [ret, r]
                ]
            ]
        ]),
        al_cons("air-neg-p1-ptr-passed-to-call", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_print], p]],
                    [ret, r]
                ]
            ]
        ]),
        al_cons("air-neg-p1-ptr-tailcall", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [p, ptr], ['l.addr', x]], ['tailcall.rt', [sym, rt_b_print], p]]
            ]
        ]),
        al_cons("air-neg-p1-lying-callee-attrs", [
            'air-module',
            m,
            [
                func,
                g,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [c, val], ['h.cons', x, x]], [ret, c]]
            ],
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['=', [r, val], [call, [sym, g], x]],
                    ['=', [w, i64], ['l.load', [type, i64], p, [i, 0]]],
                    [ret, r]
                ]
            ]
        ])
    ].

%% Negative suite group 02, suite entries 14-34 (section B: lowered x86-64 MIR CFG and R1-R4 fault injections), in original order.
% local
% -spec xav_air_neg_group_02() -> list().
xav_air_neg_group_02() ->
    [
        xav_amir_neg("air-mir-neg-fallthrough-eof", "xfn_aneg12", 0, true, [[0, "xfn_aneg12"], [4, 0, 8]]),
        xav_amir_neg(
            "air-mir-neg-bad-jmp-target",
            "xfn_aneg13",
            0,
            true,
            [[0, "xfn_aneg13"], [7, 9999], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-missing-guard",
            "xfn_aneg14",
            0,
            nil,
            [[0, "xfn_aneg14"], [4, 0, 8], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-stack-merge",
            "xfn_aneg15",
            0,
            true,
            [[0, "xfn_aneg15"], [10, 7, 0], [5, "e", 1], [18, 0], [0, 1], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r1-raw-gc-slot",
            "xfn_aneg16",
            2,
            true,
            [[0, "xfn_aneg16"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [92, 0, 7], [93, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r1-raw-root-reg",
            "xfn_aneg17",
            1,
            true,
            [[0, "xfn_aneg17"], [18, 5], [1, 5, 4], [20, 1], [18, 3], [12, 4, 64], [140, "e", 3], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r2-float-in-gc",
            "xfn_aneg18",
            2,
            true,
            [[0, "xfn_aneg18"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [92, 0, 7], [96, 5, -24, 0], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r3-dirty-rbx",
            "xfn_aneg19",
            1,
            true,
            [[0, "xfn_aneg19"], [18, 5], [1, 5, 4], [20, 1], [18, 3], [12, 4, 64], [4, 3, 16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r3-write-retaddr",
            "xfn_aneg20",
            1,
            true,
            [[0, "xfn_aneg20"], [18, 5], [1, 5, 4], [20, 1], [18, 3], [12, 4, 64], [4, 0, 0], [3, 5, 8, 0], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r4-unframed-gc",
            "xfn_aneg21",
            0,
            true,
            [[0, "xfn_aneg21"], [12, 4, 8], [9, "rt_b_cons"], [11, 4, 8], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r4-nslots-oob",
            "xfn_aneg22",
            40,
            true,
            [[0, "xfn_aneg22"], [18, 5], [1, 5, 4], [20, 40], [18, 3], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-launder-shr8-sub8",
            "xfn_aneg23",
            2,
            true,
            [[0, "xfn_aneg23"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 7, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-launder-nil-imul",
            "xfn_aneg24",
            2,
            true,
            [[0, "xfn_aneg24"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [4, 11, 2], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-launder-or-fx-nil",
            "xfn_aneg24b",
            2,
            true,
            [[0, "xfn_aneg24b"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 8], [4, 1, 7], [25, 0, 1], [4, 11, 1], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-launder-lea-fx-disp",
            "xfn_aneg24c",
            2,
            true,
            [[0, "xfn_aneg24c"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 8], [14, 0, 0, 3], [4, 11, 1], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg_jtbl(
            "air-mir-neg-jtbl-clobber-spoof",
            "xfn_aneg25",
            1,
            true,
            [["xjtbl_0", "xjta_0"]],
            [[0, "xfn_aneg25"], [18, 5], [1, 5, 4], [20, 1], [18, 3], [12, 4, 64], [4, 0, 0], [15, 11, "xjtbl_0"], [44, 11, 11, 0], [4, 11, 12345], [60, 11], [0, "xjta_0"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-guard-self-fallthrough",
            "xfn_aneg26",
            2,
            true,
            [[0, "xfn_aneg26"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [1, 11, 0], [31, 11, 7], [28, 11, 11], [5, "ne", 1], [0, 1], [4, 11, 2], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r1-atomic-gc-slot",
            "xfn_aneg27",
            2,
            true,
            [[0, "xfn_aneg27"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 1], [72, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-hdr-mask-rbp-launder",
            "xfn_aneg28",
            2,
            true,
            [[0, "xfn_aneg28"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 5, -1], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-nongc-call-clobbers-r12b",
            "xfn_aneg29",
            2,
            true,
            [[0, "xfn_aneg29"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [14, 10, 12, 16], [9, "rt_b_equal"], [1, 12, 10], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-nongc-call-clobbers-amask",
            "xfn_aneg30",
            2,
            true,
            [[0, "xfn_aneg30"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 10, 12], [9, "rt_b_equal"], [11, 10, 1], [3, 5, -24, 10], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        )
    ].

%% Negative suite group 03, suite entries 35-53 (section B: lowered x86-64 MIR CFG and R1-R4 fault injections), in original order.
% local
% -spec xav_air_neg_group_03() -> list().
xav_air_neg_group_03() ->
    [
        xav_amir_neg(
            "air-mir-neg-call-clobbered-rcx-gc-slot",
            "xfn_aneg31",
            2,
            true,
            [[0, "xfn_aneg31"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [9, "rt_b_cons"], [3, 5, -24, 1], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-lea-neg-r12-rewind",
            "xfn_aneg32",
            2,
            true,
            [[0, "xfn_aneg32"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [14, 10, 12, -4096], [14, 12, 10, 8], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r5-8-add-rsp-smash",
            "xfn_aneg33",
            2,
            true,
            [[0, "xfn_aneg33"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [11, 4, 88], [20, 999999], [12, 4, 80], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r5-9-corrupt-gc-ptr",
            "xfn_aneg34",
            2,
            true,
            [[0, "xfn_aneg34"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 0], [11, 0, 1], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r5-9-codeptr-gc",
            "xfn_aneg35",
            2,
            true,
            [[0, "xfn_aneg35"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [15, 0, "xfn_aneg35"], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-rev-h1-epilogue-add-rsp-rbp",
            "xfn_aneg36",
            1,
            true,
            [[0, "xfn_aneg36"], [18, 5], [1, 5, 4], [20, 1], [18, 3], [12, 4, 64], [2, 3, 5, -16], [1, 4, 5], [11, 4, 8], [18, 0], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-rev-h1-preframe-pop-rbp",
            "xfn_aneg37",
            0,
            true,
            [[0, "xfn_aneg37"], [18, 5], [19, 0], [18, 0], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-rev-h3-and-ri-tag-forge",
            "xfn_aneg38",
            2,
            true,
            [[0, "xfn_aneg38"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [31, 0, 1], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-rev-h3-not-r-tag-forge",
            "xfn_aneg39",
            2,
            true,
            [[0, "xfn_aneg39"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 8], [62, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-rev-h3-neg-nil-tag-forge",
            "xfn_aneg40",
            2,
            true,
            [[0, "xfn_aneg40"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [61, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-rev-h3-lea-sib-nil-forge",
            "xfn_aneg41",
            2,
            true,
            [[0, "xfn_aneg41"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [148, 0, 0, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-rev-m2-xstr-code-lbl",
            "xfn_aneg42",
            2,
            true,
            [[0, "xfn_aneg42"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [0, "xstr_mir_code"], [15, 0, "xstr_mir_code"], [11, 0, 2], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-count-covers-uninit",
            "xfn_aneg43",
            4,
            true,
            [[0, "xfn_aneg43"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [142, 5, -8, 4], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-count-covers-stale",
            "xfn_aneg44",
            4,
            true,
            [[0, "xfn_aneg44"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 0, 8], [3, 5, -40, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [142, 5, -8, 4], [9, "rt_b_cons"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-count-below-roots",
            "xfn_aneg45",
            4,
            true,
            [[0, "xfn_aneg45"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [142, 5, -8, 2], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-live-slot-uncounted",
            "xfn_aneg46",
            4,
            true,
            [[0, "xfn_aneg46"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [3, 5, -40, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [2, 0, 5, -40], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-read-never-written",
            "xfn_aneg47",
            4,
            true,
            [[0, "xfn_aneg47"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [2, 0, 5, -40], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-merge-raw-in-scanned-slot",
            "xfn_aneg48",
            4,
            true,
            [[0, "xfn_aneg48"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [142, 5, -40, 7], [10, 7, 0], [5, "e", 1], [142, 5, -8, 4], [0, 1], [4, 0, 1], [3, 5, -40, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-staged-outside-window",
            "xfn_aneg49",
            4,
            true,
            [[0, "xfn_aneg49"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [142, 5, -40, 7], [14, 6, 5, -40], [4, 7, 1], [9, "rt_b_list"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        )
    ].

%% Negative suite group 04, suite entries 54-68 (section B: lowered x86-64 MIR CFG and R1-R4 fault injections), in original order.
% local
% -spec xav_air_neg_group_04() -> list().
xav_air_neg_group_04() ->
    [
        xav_amir_neg(
            "air-mir-neg-gcd-count-above-limit",
            "xfn_aneg50",
            60,
            true,
            [[0, "xfn_aneg50"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 512], [142, 5, -8, 55], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-stale-movss-launder",
            "xfn_aneg51",
            4,
            true,
            [[0, "xfn_aneg51"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [3, 5, -40, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [92, 0, 0], [115, 5, -40, 0], [2, 0, 5, -40], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-unaligned-movsd-stale",
            "xfn_aneg52",
            5,
            true,
            [[0, "xfn_aneg52"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [3, 5, -48, 0], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [92, 0, 0], [96, 5, -44, 0], [2, 0, 5, -48], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-partial-gpr-below-window",
            "xfn_aneg53",
            5,
            true,
            [[0, "xfn_aneg53"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 0, 8], [3, 5, -40, 0], [3, 5, -48, 0], [142, 5, -8, 4], [4, 1, 12345], [136, 5, -48, 1], [142, 5, -8, 5], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [4, 0, 7], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        al_cons("air-neg-catch-nonhandler", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['h.catch.enter', [blk, hnd]], ['h.catch.exit'], [ret, x]],
                [block, hnd, [[y, val]], [ret, y]]
            ]
        ]),
        al_cons("air-neg-catch-ptr-param", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['h.catch.enter', [blk, hnd]], ['h.catch.exit'], [ret, x]],
                [block, hnd, [[p, ptr]], [attrs, handler], [ret, x]]
            ]
        ]),
        xav_amir_neg(
            "air-mir-neg-untag-rbp-launder",
            "xfn_aneg55",
            2,
            true,
            [[0, "xfn_aneg55"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [14, 11, 5, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-untag-raw-launder",
            "xfn_aneg56",
            2,
            true,
            [[0, "xfn_aneg56"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 11, 12345], [11, 11, -5], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-untag-fx-launder",
            "xfn_aneg57",
            2,
            true,
            [[0, "xfn_aneg57"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 11, 16], [11, 11, -5], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-untag-rbp-copy",
            "xfn_aneg58",
            2,
            true,
            [[0, "xfn_aneg58"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 11, 5], [14, 11, 11, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-untag-r13-copy",
            "xfn_aneg59",
            2,
            true,
            [[0, "xfn_aneg59"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 11, 13], [11, 11, -5], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-rbp-write-fallthrough",
            "xfn_aneg60",
            3,
            true,
            [[0, "xfn_aneg60"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [70, 9, 208], [10, 9, 0], [5, "e", "rt_unwind_return"], [2, 5, 9, 8], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-rbp-write-no-catch-prov",
            "xfn_aneg61",
            3,
            true,
            [[0, "xfn_aneg61"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [4, 9, 0], [4, 11, 2], [71, 216, 11], [2, 10, 9, 16], [71, 224, 10], [2, 10, 9, 0], [71, 208, 10], [2, 5, 9, 8], [2, 4, 9, 16], [2, 11, 9, 24], [1, 0, 7], [60, 11]]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-rbp-write-r9-clobbered",
            "xfn_aneg62",
            3,
            true,
            [[0, "xfn_aneg62"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [70, 9, 208], [10, 9, 0], [5, "e", "rt_unwind_return"], [4, 9, 123], [4, 11, 2], [71, 216, 11], [2, 10, 9, 16], [71, 224, 10], [2, 10, 9, 0], [71, 208, 10], [2, 5, 9, 8], [2, 4, 9, 16], [2, 11, 9, 24], [1, 0, 7], [60, 11]]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-rbp-write-bad-merge",
            "xfn_aneg63",
            3,
            true,
            [[0, "xfn_aneg63"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [10, 7, 0], [5, "e", ".Ln22_bad"], [70, 9, 208], [10, 9, 0], [5, "e", "rt_unwind_return"], [7, ".Ln22_join"], [0, ".Ln22_bad"], [4, 9, 0], [0, ".Ln22_join"], [4, 11, 2], [71, 216, 11], [2, 10, 9, 16], [71, 224, 10], [2, 10, 9, 0], [71, 208, 10], [2, 5, 9, 8], [2, 4, 9, 16], [2, 11, 9, 24], [1, 0, 7], [60, 11]]
        )
    ].

%% Negative suite group 05, suite entries 69-80 (section B: lowered x86-64 MIR CFG and R1-R4 fault injections), in original order.
% local
% -spec xav_air_neg_group_05() -> list().
xav_air_neg_group_05() ->
    [
        xav_amir_neg(
            "air-mir-neg-n22-tail-missing-jmp",
            "xfn_aneg64",
            3,
            true,
            [[0, "xfn_aneg64"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [70, 9, 208], [10, 9, 0], [5, "e", "rt_unwind_return"], [4, 11, 2], [71, 216, 11], [2, 10, 9, 16], [71, 224, 10], [2, 10, 9, 0], [71, 208, 10], [2, 5, 9, 8], [2, 4, 9, 16], [2, 11, 9, 24], [1, 0, 7], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-arena-and-rsp-no-prov",
            "xfn_aneg65",
            3,
            true,
            [[0, "xfn_aneg65"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [4, 9, 0], [18, 7], [18, 2], [18, 1], [18, 8], [18, 9], [1, 10, 4], [31, 4, -16], [18, 10], [12, 4, 8], [2, 7, 9, 8], [1, 6, 9], [9, "rt_arena_unwind_to"], [11, 4, 8], [19, 10], [1, 4, 10], [19, 9], [19, 8], [19, 1], [19, 2], [19, 7], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-arena-wrong-callee",
            "xfn_aneg66",
            3,
            true,
            [[0, "xfn_aneg66"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [70, 9, 208], [10, 9, 0], [5, "e", "rt_unwind_return"], [18, 7], [18, 2], [18, 1], [18, 8], [18, 9], [1, 10, 4], [31, 4, -16], [18, 10], [12, 4, 8], [2, 7, 9, 8], [1, 6, 9], [9, "rt_b_cons"], [11, 4, 8], [19, 10], [1, 4, 10], [19, 9], [19, 8], [19, 1], [19, 2], [19, 7], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-mv-recv-unguarded-rdx",
            "xfn_aneg67",
            3,
            true,
            [[0, "xfn_aneg67"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [70, 1, 208], [10, 1, 0], [5, "e", ".Lc58"], [14, 2, 1, 32], [70, 0, 0], [11, 0, 63392], [22, 2, 0], [5, "ae", "rt_err_catch_depth"], [7, ".Ld58"], [0, ".Lc58"], [70, 2, 0], [11, 2, 8704], [0, ".Ld58"], [3, 2, 0, 1], [3, 2, 8, 5], [3, 2, 16, 4], [15, 0, ".Lh58"], [3, 2, 24, 0], [71, 208, 2], [9, "rt_b_cons"], [70, 11, 208], [2, 11, 11, 0], [71, 208, 11], [7, ".Lend58"], [0, ".Lh58"], [1, 3, 2], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [0, ".Lend58"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-n22-mv-cmov-raw-launder",
            "xfn_aneg68",
            3,
            true,
            [[0, "xfn_aneg68"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [70, 1, 208], [10, 1, 0], [5, "e", ".Lc59"], [14, 2, 1, 32], [70, 0, 0], [11, 0, 63392], [22, 2, 0], [5, "ae", "rt_err_catch_depth"], [7, ".Ld59"], [0, ".Lc59"], [70, 2, 0], [11, 2, 8704], [0, ".Ld59"], [3, 2, 0, 1], [3, 2, 8, 5], [3, 2, 16, 4], [15, 0, ".Lh59"], [3, 2, 24, 0], [71, 208, 2], [9, "rt_b_cons"], [70, 11, 208], [2, 11, 11, 0], [71, 208, 11], [7, ".Lend59"], [0, ".Lh59"], [70, 11, 224], [22, 11, 4], [5, "ne", ".Lend59"], [70, 11, 216], [4, 2, 1], [4, 0, 7], [10, 11, 1], [76, "le", 2, 0], [1, 3, 2], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [0, ".Lend59"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg_jtbl(
            "air-mir-neg-jtbl-own-arm-raw",
            "xfn_aneg69",
            2,
            true,
            [["xjtbl_3", "xjtd_1", "xjta_2"], ["xjtbl_6", "xjtd_4", "xjta_5"]],
            [[0, "xfn_aneg69"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 0], [15, 11, "xjtbl_3"], [44, 11, 11, 0], [60, 11], [0, "xjtd_1"], [7, ".Lj69"], [0, "xjta_2"], [7, ".Lj69"], [0, ".Lj69"], [4, 0, 13], [4, 1, 0], [15, 11, "xjtbl_6"], [44, 11, 11, 1], [60, 11], [0, "xjtd_4"], [7, ".Le69"], [0, "xjta_5"], [3, 5, -24, 0], [9, "rt_b_cons"], [7, ".Le69"], [0, ".Le69"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg_jtbl(
            "air-mir-neg-jtbl-alias-raw",
            "xfn_aneg70",
            2,
            true,
            [["xjtbl_4", "xjtd_2", "xjta_3", "xjta_b_1"]],
            [[0, "xfn_aneg70"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 0], [15, 11, "xjtbl_4"], [44, 11, 11, 0], [4, 0, 13], [60, 11], [0, "xjtd_2"], [7, ".Le70"], [0, "xjta_3"], [7, ".Le70"], [0, "xjta_b_1"], [3, 5, -24, 0], [9, "rt_b_cons"], [7, ".Le70"], [0, ".Le70"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        ["air-mir-neg-cond-tail-framed" | [
            'xa-air-mir-dump',
            "neg",
            nil,
            nil,
            [
                ["xfn_actgt71", 0, 80, true, [[0, "xfn_actgt71"], [4, 0, 8], [21]]],
                [
                    "xfn_aneg71",
                    3,
                    80,
                    true,
                    [
                        [0, "xfn_aneg71"],
                        [18, 5],
                        [1, 5, 4],
                        [20, 3],
                        [18, 3],
                        [18, 14],
                        [18, 15],
                        [13, 7, 7],
                        [5, "e", "xfn_actgt71"],
                        [2, 15, 5, -32],
                        [2, 14, 5, -24],
                        [2, 3, 5, -16],
                        [1, 4, 5],
                        [19, 5],
                        [21]
                    ]
                ]
            ]
        ]],
        ["air-mir-neg-cond-tail-rbp-saved" | [
            'xa-air-mir-dump',
            "neg",
            nil,
            nil,
            [
                ["xfn_actgt72", 0, 80, true, [[0, "xfn_actgt72"], [4, 0, 8], [21]]],
                [
                    "xfn_aneg72",
                    0,
                    80,
                    true,
                    [[0, "xfn_aneg72"], [18, 5], [13, 7, 7], [5, "e", "xfn_actgt72"], [19, 5], [4, 0, 8], [21]]
                ]
            ]
        ]],
        ["air-mir-neg-cond-tail-dirty-rbx" | [
            'xa-air-mir-dump',
            "neg",
            nil,
            nil,
            [
                ["xfn_actgt73", 0, 80, true, [[0, "xfn_actgt73"], [4, 0, 8], [21]]],
                [
                    "xfn_aneg73",
                    1,
                    80,
                    true,
                    [
                        [0, "xfn_aneg73"],
                        [18, 5],
                        [1, 5, 4],
                        [20, 1],
                        [18, 3],
                        [12, 4, 64],
                        [4, 3, 16],
                        [1, 4, 5],
                        [19, 5],
                        [13, 7, 7],
                        [5, "e", "xfn_actgt73"],
                        [4, 0, 8],
                        [21]
                    ]
                ]
            ]
        ]],
        xav_amir_neg(
            "air-mir-neg-cond-tail-not-entry",
            "xfn_aneg74",
            0,
            true,
            [[0, "xfn_aneg74"], [13, 7, 7], [5, "e", "xfn_nowhere74"], [4, 0, 8], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-funcall-mv-unclamped-rdx",
            "xfn_aneg75",
            4,
            true,
            [[0, "xfn_aneg75"], [18, 5], [1, 5, 4], [20, 4], [18, 3], [18, 14], [18, 15], [20, 7], [4, 7, 1], [14, 6, 5, -40], [9, "rt_b_funcall"], [3, 5, -40, 2], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        )
    ].

%% Negative suite group 06, suite entries 81-97 (section B: lowered x86-64 MIR CFG and R1-R4 fault injections), in original order.
% local
% -spec xav_air_neg_group_06() -> list().
xav_air_neg_group_06() ->
    [
        xav_amir_neg(
            "air-mir-neg-r203-rbp0-launder",
            "xfn_aneg76",
            2,
            true,
            [[0, "xfn_aneg76"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 11, 5, 0], [14, 11, 11, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-tls16-launder",
            "xfn_aneg77",
            2,
            true,
            [[0, "xfn_aneg77"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [70, 11, 16], [14, 11, 11, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-uninit-launder",
            "xfn_aneg78",
            2,
            true,
            [[0, "xfn_aneg78"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 11, 5, -40], [14, 11, 11, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-hdr-word-launder",
            "xfn_aneg79",
            2,
            true,
            [[0, "xfn_aneg79"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 7, -5], [14, 11, 0, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-retaddr-gc-slot",
            "xfn_aneg80",
            2,
            true,
            [[0, "xfn_aneg80"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 5, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-sib-frame-retaddr",
            "xfn_aneg81",
            2,
            true,
            [[0, "xfn_aneg81"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 1, 1], [44, 0, 5, 1], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-hdr-gc-slot",
            "xfn_aneg82",
            2,
            true,
            [[0, "xfn_aneg82"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 7, -5], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-pop-uninit",
            "xfn_aneg83",
            2,
            true,
            [[0, "xfn_aneg83"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [19, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-shape-bigint-opcode",
            "xfn_aneg84",
            0,
            true,
            [[0, "xfn_aneg84"], [99999999999999999999999999999999, 1], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-shape-bigint-meta-ngc",
            "xfn_aneg85",
            99999999999999999999999999999999,
            true,
            [[0, "xfn_aneg85"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 7, 8], [4, 6, 7], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-jtbl-nometa-unnumbered-arm",
            "xfn_aneg86",
            2,
            true,
            [[0, "xfn_aneg86"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 13], [15, 11, "xjtbl_3"], [44, 11, 11, 0], [60, 11], [0, "xjta_2"], [7, ".Le86"], [0, "xjta_5"], [3, 5, -24, 0], [9, "rt_b_cons"], [7, ".Le86"], [0, ".Le86"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-jtbl-nometa-cross-table",
            "xfn_aneg87",
            2,
            true,
            [[0, "xfn_aneg87"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 13], [15, 11, "xjtbl_3"], [44, 11, 11, 0], [60, 11], [0, "xjta_2"], [7, ".Lj87"], [0, ".Lj87"], [4, 0, 8], [15, 11, "xjtbl_6"], [44, 11, 11, 0], [60, 11], [0, "xjta_5"], [3, 5, -24, 0], [9, "rt_b_cons"], [7, ".Le87"], [0, ".Le87"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg_jtbl(
            "air-mir-neg-jtbl-meta-unaccounted-arm",
            "xfn_aneg88",
            2,
            true,
            [["xjtbl_3", "xjta_2"]],
            [[0, "xfn_aneg88"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 13], [15, 11, "xjtbl_3"], [44, 11, 11, 0], [60, 11], [0, "xjta_2"], [7, ".Le88"], [0, "xjta_5"], [3, 5, -24, 0], [9, "rt_b_cons"], [7, ".Le88"], [0, ".Le88"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg_jtbl(
            "air-mir-neg-jtbl-meta-missing-table",
            "xfn_aneg89",
            2,
            true,
            nil,
            [[0, "xfn_aneg89"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 8], [15, 11, "xjtbl_3"], [44, 11, 11, 0], [60, 11], [0, "xjta_2"], [7, ".Le89"], [0, ".Le89"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg_jtbl(
            "air-mir-neg-jtbl-meta-unreached-table",
            "xfn_aneg90",
            2,
            true,
            [["xjtbl_3", "xjta_2"], ["xjtbl_99", "xjta_5"]],
            [[0, "xfn_aneg90"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 13], [15, 11, "xjtbl_3"], [44, 11, 11, 0], [60, 11], [0, "xjta_2"], [7, ".Le90"], [0, "xjta_5"], [3, 5, -24, 0], [9, "rt_b_cons"], [7, ".Le90"], [0, ".Le90"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg_jtbl(
            "air-mir-neg-jtbl-meta-unknown-target",
            "xfn_aneg91",
            2,
            true,
            [["xjtbl_3", "xjta_2", "xjta_999"]],
            [[0, "xfn_aneg91"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 8], [15, 11, "xjtbl_3"], [44, 11, 11, 0], [60, 11], [0, "xjta_2"], [7, ".Le91"], [0, ".Le91"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-imul-mov-imm-param",
            "xfn_aneg92",
            2,
            true,
            [[0, "xfn_aneg92"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 1, 3], [37, 7, 1], [3, 5, -24, 7], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        )
    ].

%% Negative suite group 07, suite entries 98-116 (section B: lowered x86-64 MIR CFG and R1-R4 fault injections), in original order.
% local
% -spec xav_air_neg_group_07() -> list().
xav_air_neg_group_07() ->
    [
        xav_amir_neg(
            "air-mir-neg-imul-mov-imm-any",
            "xfn_aneg93b",
            2,
            true,
            [[0, "xfn_aneg93b"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 7, 6, 0], [4, 1, 3], [37, 7, 1], [3, 5, -24, 7], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-imul-mov-imm-bigint-odd",
            "xfn_aneg93",
            2,
            true,
            [[0, "xfn_aneg93"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 1, 4611686018427387905], [37, 7, 1], [3, 5, -24, 7], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-tc-unaligned-233",
            "xfn_aneg94",
            2,
            true,
            [[0, "xfn_aneg94"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [70, 0, 233], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-tc-unaligned-260-launder",
            "xfn_aneg95",
            2,
            true,
            [[0, "xfn_aneg95"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [70, 11, 260], [14, 11, 11, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-unframed-rsp-overlap-launder",
            "xfn_aneg96",
            2,
            true,
            [[0, "xfn_aneg96"], [18, 0], [2, 11, 4, 1], [14, 11, 11, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [19, 1], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-unframed-rsp-overlap-direct",
            "xfn_aneg97",
            2,
            true,
            [[0, "xfn_aneg97"], [18, 0], [2, 0, 4, 1], [19, 1], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-rbp-copy-retaddr",
            "xfn_aneg98",
            2,
            true,
            [[0, "xfn_aneg98"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [2, 0, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-rbp-lea-retaddr",
            "xfn_aneg99",
            2,
            true,
            [[0, "xfn_aneg99"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [14, 0, 5, 8], [2, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-rbp-add-retaddr",
            "xfn_aneg100",
            2,
            true,
            [[0, "xfn_aneg100"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [11, 0, 8], [2, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-rbp-sub-retaddr",
            "xfn_aneg101",
            2,
            true,
            [[0, "xfn_aneg101"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [12, 0, -8], [2, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-unframed-rsp-copy",
            "xfn_aneg102",
            2,
            true,
            [[0, "xfn_aneg102"], [1, 0, 4], [2, 0, 0, 0], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-rbp-copy-launder",
            "xfn_aneg103",
            2,
            true,
            [[0, "xfn_aneg103"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 11, 5], [2, 11, 11, 8], [14, 11, 11, -1], [2, 0, 11, 0], [35, 0, 8], [12, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-rsp-copy-across-frame",
            "xfn_aneg104",
            2,
            true,
            [[0, "xfn_aneg104"], [1, 0, 4], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-rbp-chain-saved-rbp",
            "xfn_aneg105",
            2,
            true,
            [[0, "xfn_aneg105"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [1, 1, 0], [2, 0, 1, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-rbp-cmov-copy",
            "xfn_aneg106",
            2,
            true,
            [[0, "xfn_aneg106"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [13, 7, 7], [76, "e", 0, 5], [2, 0, 0, 8], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-rbp-add-rr",
            "xfn_aneg107",
            2,
            true,
            [[0, "xfn_aneg107"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [23, 0, 7], [2, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-rbp-and-raw",
            "xfn_aneg108",
            2,
            true,
            [[0, "xfn_aneg108"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [31, 0, -8], [2, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-rbp-lea-sib",
            "xfn_aneg109",
            2,
            true,
            [[0, "xfn_aneg109"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [148, 0, 5, 7, 3, 0], [2, 0, 0, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-r203-unframed-rsp-unaligned",
            "xfn_aneg110",
            2,
            true,
            [[0, "xfn_aneg110"], [18, 0], [18, 0], [2, 0, 4, 1], [19, 1], [19, 1], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        )
    ].

%% Negative suite group 08, suite entries 117-134 (section B: lowered x86-64 MIR CFG and R1-R4 fault injections), in original order.
% local
% -spec xav_air_neg_group_08() -> list().
xav_air_neg_group_08() ->
    [
        xav_amir_neg(
            "air-mir-neg-deep-movsd-reload",
            "xfn_aneg112",
            2,
            true,
            [[0, "xfn_aneg112"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 512], [4, 0, 8], [3, 5, -424, 0], [92, 0, 0], [96, 5, -424, 0], [2, 0, 5, -424], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-deep-partial-reload",
            "xfn_aneg113",
            2,
            true,
            [[0, "xfn_aneg113"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 512], [4, 0, 8], [3, 5, -424, 0], [4, 1, 12345], [136, 5, -424, 1], [2, 0, 5, -424], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-misaligned-load-launder",
            "xfn_aneg114",
            2,
            true,
            [[0, "xfn_aneg114"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 1, 12345], [3, 5, -56, 1], [3, 5, -64, 1], [2, 0, 5, -60], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-xchg-dest-launder",
            "xfn_aneg115",
            2,
            true,
            [[0, "xfn_aneg115"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 1, 12345], [3, 5, -56, 1], [4, 2, 8], [73, 5, -56, 2], [3, 5, -24, 2], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-xadd-dest-launder",
            "xfn_aneg116",
            2,
            true,
            [[0, "xfn_aneg116"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 1, 12345], [3, 5, -56, 1], [4, 2, 8], [72, 5, -56, 2], [3, 5, -24, 2], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-cmpxchg-dest-launder",
            "xfn_aneg117",
            2,
            true,
            [[0, "xfn_aneg117"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 1, 12345], [3, 5, -56, 1], [4, 0, 8], [4, 2, 16], [74, 5, -56, 2], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-xchg-read-never-written",
            "xfn_aneg118",
            4,
            true,
            [[0, "xfn_aneg118"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 1, 8], [73, 5, -40, 1], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-xchg-read-partial-uninit",
            "xfn_aneg119",
            4,
            true,
            [[0, "xfn_aneg119"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 1, 12345], [136, 5, -40, 1], [4, 1, 8], [73, 5, -40, 1], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-count-word-launder",
            "xfn_aneg120",
            2,
            true,
            [[0, "xfn_aneg120"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 2, 5, -8], [3, 5, -24, 2], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-uninit-gc-load-launder",
            "xfn_aneg121",
            3,
            true,
            [[0, "xfn_aneg121"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [20, 7], [12, 4, 64], [2, 2, 5, -32], [4, 0, 7], [3, 5, -32, 0], [3, 5, -24, 2], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-uninit-gc-xchg-launder",
            "xfn_aneg122",
            3,
            true,
            [[0, "xfn_aneg122"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [20, 7], [12, 4, 64], [4, 1, 8], [73, 5, -32, 1], [4, 0, 7], [3, 5, -32, 0], [3, 5, -24, 1], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-unframed-saved-rbp-launder",
            "xfn_aneg126",
            2,
            true,
            [[0, "xfn_aneg126"], [18, 5], [2, 10, 4, 0], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 10], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-unframed-stack-launder",
            "xfn_aneg127",
            2,
            true,
            [[0, "xfn_aneg127"], [12, 4, 16], [4, 1, 12345], [3, 4, 0, 1], [2, 10, 4, 0], [11, 4, 16], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 10], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-unframed-push-pop-raw",
            "xfn_aneg128",
            2,
            true,
            [[0, "xfn_aneg128"], [4, 1, 12345], [18, 1], [19, 2], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 2], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-pop-uninit",
            "xfn_aneg129",
            4,
            true,
            [[0, "xfn_aneg129"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 8], [19, 2], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-gcd-lea-rsp-outside-window",
            "xfn_aneg130",
            4,
            true,
            [[0, "xfn_aneg130"], [18, 5], [1, 5, 4], [20, 3], [18, 3], [18, 14], [18, 15], [12, 4, 16], [4, 0, 7], [3, 5, -40, 0], [14, 7, 4, 8], [2, 15, 5, -32], [2, 14, 5, -24], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-xgetbv-launder",
            "xfn_aneg131",
            2,
            true,
            [[0, "xfn_aneg131"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [104], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-cpuid-launder",
            "xfn_aneg132",
            2,
            true,
            [[0, "xfn_aneg132"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 0], [103], [3, 5, -24, 2], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        )
    ].

%% Negative suite group 09, suite entries 135-152 (section B: lowered x86-64 MIR CFG and R1-R4 fault injections), in original order.
% local
% -spec xav_air_neg_group_09() -> list().
xav_air_neg_group_09() ->
    [
        xav_amir_neg(
            "air-mir-neg-rdtsc-launder",
            "xfn_aneg133",
            2,
            true,
            [[0, "xfn_aneg133"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [68], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-pop-rbp-launder",
            "xfn_aneg134",
            2,
            true,
            [[0, "xfn_aneg134"], [18, 5], [1, 5, 4], [1, 4, 5], [19, 5], [1, 10, 5], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 10], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-unframed-caller-arg-launder",
            "xfn_aneg135",
            2,
            true,
            [[0, "xfn_aneg135"], [2, 10, 4, 8], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -24, 10], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-guard-vk-other-reg",
            "xfn_aneg123",
            2,
            true,
            [[0, "xfn_aneg123"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 7], [4, 11, 3], [37, 0, 11], [13, 1, 7], [5, "ne", 9], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-lea-rip-base-overwritten",
            "xfn_aneg124",
            2,
            true,
            [[0, "xfn_aneg124"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [15, 1, "xstr_pos2"], [4, 1, 328], [14, 6, 1, 2], [3, 5, -24, 6], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-copy-eq-one-pred",
            "xfn_aneg125",
            2,
            true,
            [[0, "xfn_aneg125"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 2, 7], [4, 11, 3], [37, 2, 11], [10, 6, 0], [5, "e", 1], [1, 0, 2], [7, 2], [0, 1], [1, 0, 1], [0, 2], [13, 2, 7], [5, "ne", 9], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-slot-overwritten-raw",
            "xfn_aneg136",
            2,
            true,
            [[0, "xfn_aneg136"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 2, 7], [4, 11, 3], [37, 2, 11], [13, 2, 7], [5, "ne", 9], [3, 5, -56, 2], [1, 1, 7], [4, 11, 3], [37, 1, 11], [3, 5, -56, 1], [9, "rt_b_cons"], [2, 0, 5, -56], [4, 11, 4], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-slot-merge-tagged",
            "xfn_aneg137",
            2,
            true,
            [[0, "xfn_aneg137"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 2, 7], [4, 11, 3], [37, 2, 11], [13, 2, 7], [5, "ne", 9], [10, 6, 0], [5, "e", 1], [3, 5, -56, 2], [7, 2], [0, 1], [3, 5, -56, 7], [0, 2], [2, 0, 5, -56], [4, 11, 4], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-guard-slot-other-slot",
            "xfn_aneg138",
            2,
            true,
            [[0, "xfn_aneg138"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [3, 5, -56, 7], [2, 1, 5, -64], [13, 1, 7], [5, "ne", 9], [2, 0, 5, -56], [4, 11, 4], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-flag-polarity",
            "xfn_aneg139",
            2,
            true,
            [[0, "xfn_aneg139"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 7], [1, 1, 0], [31, 1, 7], [140, "e", 2], [141, 2], [10, 6, 0], [5, "e", 1], [4, 1, 5], [7, 2], [0, 1], [4, 8, 9], [0, 2], [28, 2, 2], [5, "ne", 9], [4, 11, 3], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-flag-witness-killed",
            "xfn_aneg140",
            2,
            true,
            [[0, "xfn_aneg140"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 7], [1, 1, 0], [31, 1, 7], [140, "e", 2], [141, 2], [10, 6, 0], [5, "e", 1], [4, 1, 5], [7, 2], [0, 1], [1, 0, 6], [0, 2], [28, 2, 2], [5, "e", 9], [4, 11, 3], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-flag-sete-ne",
            "xfn_aneg141",
            2,
            true,
            [[0, "xfn_aneg141"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 7], [1, 1, 0], [31, 1, 7], [140, "ne", 2], [141, 2], [10, 6, 0], [5, "e", 1], [4, 1, 5], [7, 2], [0, 1], [4, 8, 9], [0, 2], [28, 2, 2], [5, "e", 9], [4, 11, 3], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-flag-redefined",
            "xfn_aneg142",
            2,
            true,
            [[0, "xfn_aneg142"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 7], [1, 1, 0], [31, 1, 7], [140, "e", 2], [141, 2], [10, 6, 0], [5, "e", 1], [4, 1, 5], [7, 2], [0, 1], [4, 2, 1], [0, 2], [28, 2, 2], [5, "e", 9], [4, 11, 3], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        ["air-mir-neg-empty-air-with-mir" | [
            'xa-air-mir-dump',
            "neg",
            ['air-module', m],
            nil,
            [
                [
                    "xfn_aneg143",
                    2,
                    80,
                    true,
                    [
                        [0, "xfn_aneg143"],
                        [18, 5],
                        [1, 5, 4],
                        [20, 2],
                        [18, 3],
                        [20, 7],
                        [12, 4, 64],
                        [9, "rt_b_cons"],
                        [2, 3, 5, -16],
                        [1, 4, 5],
                        [19, 5],
                        [21]
                    ]
                ]
            ]
        ]],
        xav_amir_neg(
            "air-mir-neg-fx-guard-rbp-copy",
            "xfn_aneg144",
            2,
            true,
            [[0, "xfn_aneg144"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [13, 0, 7], [5, "ne", 9], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [4, 0, 7], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-guard-alloc-copy",
            "xfn_aneg145",
            2,
            true,
            [[0, "xfn_aneg145"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 12], [13, 0, 7], [5, "ne", 9], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-slot-rbp-copy",
            "xfn_aneg146",
            2,
            true,
            [[0, "xfn_aneg146"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [13, 0, 7], [5, "ne", 9], [3, 5, -56, 0], [2, 1, 5, -56], [3, 5, -24, 1], [9, "rt_b_cons"], [0, 9], [4, 0, 7], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-guard-slot-raw-slot",
            "xfn_aneg147",
            2,
            true,
            [[0, "xfn_aneg147"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 1, 7], [4, 11, 3], [37, 1, 11], [3, 5, -56, 1], [2, 1, 5, -56], [13, 1, 7], [5, "ne", 9], [2, 0, 5, -56], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        )
    ].

%% Negative suite group 10, suite entries 153-167 (section B: lowered x86-64 MIR CFG and R1-R4 fault injections), in original order.
% local
% -spec xav_air_neg_group_10() -> list().
xav_air_neg_group_10() ->
    [
        xav_amir_neg(
            "air-mir-neg-copy-eq-handler-path",
            "xfn_aneg148",
            2,
            true,
            [[0, "xfn_aneg148"], [18, 5], [1, 5, 4], [20, 4], [18, 3], [18, 14], [18, 15], [20, 7], [12, 4, 48], [1, 2, 7], [4, 11, 3], [37, 2, 11], [70, 8, 208], [10, 8, 0], [5, "e", 9001], [14, 9, 8, 32], [70, 10, 0], [11, 10, 63392], [22, 9, 10], [5, "ae", "rt_err_catch_depth"], [7, 9002], [0, 9001], [70, 9, 0], [11, 9, 8704], [0, 9002], [3, 9, 0, 8], [3, 9, 8, 5], [3, 9, 16, 4], [15, 10, 77], [3, 9, 24, 10], [71, 208, 9], [5, "o", "rt_fx_ovf"], [70, 11, 208], [2, 11, 11, 0], [71, 208, 11], [1, 0, 2], [7, 2], [0, 77], [4, 11, 3], [37, 0, 11], [7, 2], [0, 2], [13, 2, 7], [5, "ne", 9], [3, 5, -40, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [2, 14, 5, -24], [2, 15, 5, -32], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-flag-handler-path",
            "xfn_aneg149",
            2,
            true,
            [[0, "xfn_aneg149"], [18, 5], [1, 5, 4], [20, 4], [18, 3], [18, 14], [18, 15], [20, 7], [12, 4, 48], [1, 0, 7], [1, 1, 0], [31, 1, 7], [140, "e", 2], [141, 2], [70, 8, 208], [10, 8, 0], [5, "e", 9001], [14, 9, 8, 32], [70, 10, 0], [11, 10, 63392], [22, 9, 10], [5, "ae", "rt_err_catch_depth"], [7, 9002], [0, 9001], [70, 9, 0], [11, 9, 8704], [0, 9002], [3, 9, 0, 8], [3, 9, 8, 5], [3, 9, 16, 4], [15, 10, 77], [3, 9, 24, 10], [71, 208, 9], [5, "o", "rt_fx_ovf"], [70, 11, 208], [2, 11, 11, 0], [71, 208, 11], [7, 2], [0, 77], [4, 11, 3], [37, 0, 11], [7, 2], [0, 2], [28, 2, 2], [5, "e", 9], [4, 11, 3], [37, 0, 11], [3, 5, -40, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [2, 14, 5, -24], [2, 15, 5, -32], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-slot-stale-at-handler",
            "xfn_aneg150",
            2,
            true,
            [[0, "xfn_aneg150"], [18, 5], [1, 5, 4], [20, 4], [18, 3], [18, 14], [18, 15], [20, 7], [12, 4, 48], [1, 2, 7], [4, 11, 3], [37, 2, 11], [13, 2, 7], [5, "ne", 9], [3, 5, -56, 2], [70, 8, 208], [10, 8, 0], [5, "e", 9001], [14, 9, 8, 32], [70, 10, 0], [11, 10, 63392], [22, 9, 10], [5, "ae", "rt_err_catch_depth"], [7, 9002], [0, 9001], [70, 9, 0], [11, 9, 8704], [0, 9002], [3, 9, 0, 8], [3, 9, 8, 5], [3, 9, 16, 4], [15, 10, 77], [3, 9, 24, 10], [71, 208, 9], [3, 5, -56, 7], [9, "rt_b_cons"], [70, 11, 208], [2, 11, 11, 0], [71, 208, 11], [7, 9], [0, 77], [2, 0, 5, -56], [4, 11, 4], [37, 0, 11], [3, 5, -40, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [2, 14, 5, -24], [2, 15, 5, -32], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-guard-rbp-imul-launder",
            "xfn_aneg151",
            2,
            true,
            [[0, "xfn_aneg151"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [13, 0, 7], [5, "ne", 9], [4, 11, 1], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [4, 0, 7], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-guard-alloc-imul-launder",
            "xfn_aneg152",
            2,
            true,
            [[0, "xfn_aneg152"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 12], [13, 0, 7], [5, "ne", 9], [4, 11, 1], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-slot-rbp-imul-launder",
            "xfn_aneg153",
            2,
            true,
            [[0, "xfn_aneg153"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [13, 0, 7], [5, "ne", 9], [4, 11, 1], [37, 0, 11], [3, 5, -56, 0], [2, 1, 5, -56], [3, 5, -24, 1], [9, "rt_b_cons"], [0, 9], [4, 0, 7], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-zero-guard-polarity",
            "xfn_aneg154",
            2,
            true,
            [[0, "xfn_aneg154"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [10, 7, 7], [140, "e", 0], [141, 0], [28, 0, 0], [5, "e", 9], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-zero-guard-rbp-copy",
            "xfn_aneg155",
            2,
            true,
            [[0, "xfn_aneg155"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 5], [28, 0, 0], [5, "ne", 9], [4, 11, 1], [37, 0, 11], [3, 5, -24, 0], [9, "rt_b_cons"], [0, 9], [4, 0, 7], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fixconst-guard-nontag0",
            "xfn_aneg146",
            2,
            true,
            [[0, "xfn_aneg146"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [10, 0, 7], [5, "ne", 9], [148, 1, 0, 0, 0, 0], [3, 5, -24, 1], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fixconst-guard-polarity",
            "xfn_aneg147",
            2,
            true,
            [[0, "xfn_aneg147"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 7], [10, 0, 64], [5, "e", 9], [148, 1, 0, 0, 0, 0], [3, 5, -24, 1], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-zero-guard-copy-clobbered",
            "xfn_aneg148",
            2,
            true,
            [[0, "xfn_aneg148"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 0, 7], [4, 0, 7], [28, 7, 7], [5, "ne", 9], [148, 1, 0, 7, 0, 0], [3, 5, -24, 1], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-guard-untag-ptr",
            "xfn_aneg149",
            2,
            true,
            [[0, "xfn_aneg149"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 5, -24], [14, 1, 0, -1], [13, 1, 7], [5, "ne", 9], [3, 5, -24, 1], [9, "rt_b_cons"], [2, 1, 5, -24], [2, 2, 1, 8], [3, 5, -24, 2], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-fx-guard-untag-imul-launder",
            "xfn_aneg150",
            2,
            true,
            [[0, "xfn_aneg150"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [2, 0, 5, -24], [14, 1, 0, -1], [13, 1, 7], [5, "ne", 9], [4, 11, 1], [37, 1, 11], [3, 5, -24, 1], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-rdgsbase-launder",
            "xfn_aneg151",
            2,
            true,
            [[0, "xfn_aneg151"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [4, 0, 0], [177, 0], [3, 5, -24, 0], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-wrgsbase-bad-reg",
            "xfn_aneg152",
            2,
            true,
            [[0, "xfn_aneg152"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [178, 99], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        )
    ].

%% Negative suite group 11, suite entries 168-182 (section C: AIR type discipline behind Rule P1), in original order.
% local
% -spec xav_air_neg_group_11() -> list().
xav_air_neg_group_11() ->
    [
        al_cons("air-neg-r16-addr-dst-i64", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, i64], ['l.addr', x]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [w, i64], ['l.load', [type, i64], p, [i, 0]]],
                    [ret, r]
                ]
            ]
        ]),
        al_cons("air-neg-r16-addr-dst-val", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, val], ['l.addr', x]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [w, i64], ['l.load', [type, i64], p, [i, 0]]],
                    [ret, r]
                ]
            ]
        ]),
        al_cons("air-neg-r16-unknown-op", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['=', [r, val], ['h.bogus.alloc', x, x]],
                    ['=', [w, i64], ['l.load', [type, i64], p, [i, 0]]],
                    [ret, r]
                ]
            ]
        ]),
        al_cons("air-neg-r16-priv-ptr-launder", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['=', [q, i64], ['l.ptr.to.i64', p]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [p2, ptr], ['l.i64.to.ptr', q]],
                    ['=', [w, i64], ['l.load', [type, i64], p2, [i, 0]]],
                    [ret, r]
                ]
            ]
        ]),
        al_cons("air-neg-r16-priv-val-from-bits", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [q, i64], ['l.val.bits', x]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [x2, val], ['l.val.from.i64', q]],
                    [ret, x2]
                ]
            ]
        ]),
        al_cons("air-neg-r16-edge-ptr-to-i64", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [p, ptr], ['l.addr', x]], [jump, nxt, p]],
                [
                    block,
                    nxt,
                    [[p2, i64]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [w, i64], ['l.load', [type, i64], p2, [i, 0]]],
                    [ret, r]
                ]
            ]
        ]),
        al_cons("air-neg-r16-ret-raw-bits", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [q, i64], ['l.val.bits', x]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    [ret, q]
                ]
            ]
        ]),
        al_cons("air-neg-r16-call-arg-type", [
            'air-module',
            m,
            [func, g, [[y, val]], '->', [val], [block, entry, [[y, val]], [ret, y]]],
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [q, i64], ['l.val.bits', x]],
                    ['=', [r, val], [call, [sym, g], q]],
                    [ret, r]
                ]
            ]
        ]),
        al_cons("air-neg-r16-br-val-cond", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], [br, x, yes, no]],
                [block, yes, nil, [ret, x]],
                [block, no, nil, [ret, x]]
            ]
        ]),
        al_cons("air-neg-r16-entry-extra-param", [
            'air-module',
            m,
            [func, f, [[x, val]], '->', [val], [block, entry, [[x, val], [y, val]], [ret, y]]]
        ]),
        al_cons("air-neg-r16-tag-non-ptr", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [q, i64], ['l.val.bits', x]],
                    ['=', [v, val], ['l.tag', q, [i, 1]]],
                    [ret, v]
                ]
            ]
        ]),
        al_cons("air-neg-r16-const-ptr-dst", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['h.const', [i, 8]]],
                    ['=', [v, val], ['l.tag', p, [i, 1]]],
                    [ret, v]
                ]
            ]
        ]),
        al_cons("air-neg-r16-op-arity", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [s, val], ['h.add', x, x, x]], [ret, s]]
            ]
        ]),
        al_cons("air-neg-r16-empty-dump", ['xa-air-mir-dump', "neg", nil, nil, nil]),
        al_cons("air-neg-r16-unknown-item", [
            'air-module',
            m,
            [junk, 1],
            [func, f, [[x, val]], '->', [val], [block, entry, [[x, val]], [ret, x]]]
        ])
    ].

%% Negative suite group 12, suite entries 183-184 (section C: AIR type discipline behind Rule P1), in original order.
% local
% -spec xav_air_neg_group_12() -> list().
xav_air_neg_group_12() ->
    [
        xav_amir_neg(
            "air-mir-neg-r16-bigint-imm64",
            "xfn_aneg171",
            0,
            true,
            [[0, "xfn_aneg171"], [4, 11, -9223372036854775808], [18, 3], [4, 0, 8], [4, 0, 8], [4, 0, 8], [4, 0, 8], [4, 0, 8], [4, 0, 8], [4, 0, 8], [4, 0, 8], [21]]
        ),
        al_cons("air-neg-r16-ptr-through-memory", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['l.store', [type, ptr], x, [i, 8], p],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [p2, ptr], ['l.load', [type, ptr], x, [i, 8]]],
                    ['=', [w, i64], ['l.load', [type, i64], p2, [i, 0]]],
                    [ret, r]
                ]
            ]
        ])
    ].

%% Negative suite group 13, suite entries 185-197 (section D: rev-1 R26 and follow-up type-discipline holes), in original order.
% local
% -spec xav_air_neg_group_13() -> list().
xav_air_neg_group_13() ->
    [
        al_cons("air-neg-r26-h1-ptr-via-i64-memory", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['l.store', [type, i64], x, [i, 8], p],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [p2, ptr], ['l.load', [type, i64], x, [i, 8]]],
                    ['=', [w, i64], ['l.load', [type, i64], p2, [i, 0]]],
                    [ret, r]
                ]
            ]
        ]),
        al_cons("air-neg-r26-h1-load-ptr-dst", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p2, ptr], ['l.load', [type, i64], x, [i, 8]]],
                    ['=', [v, val], ['l.tag', p2, [i, 1]]],
                    [ret, v]
                ]
            ]
        ]),
        al_cons("air-neg-r26-h1-xchg-ptr", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['=', [o, i64], ['l.xchg', [type, i64], x, [i, 8], p], [ord, sc]],
                    [ret, x]
                ]
            ]
        ]),
        al_cons("air-neg-r26-h2-tc-ptr-launder", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['l.tc.store', [i, 0], p],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [p2, ptr], ['l.tc.load', [i, 0]]],
                    ['=', [w, i64], ['l.load', [type, i64], p2, [i, 0]]],
                    [ret, r]
                ]
            ]
        ]),
        al_cons("air-neg-r26-h2-tc-public-slot-ptr", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['l.tc.store', [sym, 'mv-count'], p],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [p2, ptr], ['l.tc.load', [sym, 'mv-count']]],
                    ['=', [w, i64], ['l.load', [type, i64], p2, [i, 0]]],
                    [ret, r]
                ]
            ]
        ]),
        al_cons("air-neg-r26-h2-tc-ptr-dst", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p2, ptr], ['l.tc.load', [sym, 'mv-count']]],
                    ['=', [v, val], ['l.tag', p2, [i, 1]]],
                    [ret, v]
                ]
            ]
        ]),
        al_cons("air-neg-r26-h2-tc-scanned-raw", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [q, i64], ['l.val.bits', x]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['l.tc.store', [sym, 'extra-args'], [i, 0], q],
                    ['=', [x2, val], ['l.tc.load', [sym, 'extra-args'], [i, 0]]],
                    [ret, x2]
                ]
            ]
        ]),
        al_cons("air-neg-r26-h2-tc-privileged-slot", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [h, i64], ['l.tc.load', [sym, 'nursery-start']]], [ret, x]]
            ]
        ]),
        al_cons("air-neg-r26-h3-bitcast-val", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [q, i64], ['l.val.bits', x]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [x2, val], ['l.bitcast', q]],
                    [ret, x2]
                ]
            ]
        ]),
        al_cons("air-neg-r26-h3-raw-int-ptr", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['=', [q, i64], ['l.add', p, [i, 0]]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [x2, val], ['l.add', q, [i, 0]]],
                    [ret, x2]
                ]
            ]
        ]),
        al_cons("air-neg-r26-h3-raw-int-val-dst", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [q, i64], ['l.val.bits', x]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [x2, val], ['l.add', q, [i, 0]]],
                    [ret, x2]
                ]
            ]
        ]),
        al_cons("air-neg-r26-h3-select-val", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [q, i64], ['l.val.bits', x]],
                    ['=', [c, b1], ['l.eq', q, q]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [x2, val], ['l.select', c, q, q]],
                    [ret, x2]
                ]
            ]
        ]),
        al_cons("air-neg-r26-m1-tailcall-ret-type", [
            'air-module',
            m,
            [
                func,
                g,
                [[y, val]],
                '->',
                [i64],
                [block, entry, [[y, val]], ['=', [q, i64], ['l.val.bits', y]], [ret, q]]
            ],
            [func, f, [[x, val]], '->', [val], [block, entry, [[x, val]], [tailcall, [sym, g], x]]]
        ])
    ].

%% Negative suite group 14, suite entries 198-211 (section D: rev-1 R26 and follow-up type-discipline holes), in original order.
% local
% -spec xav_air_neg_group_14() -> list().
xav_air_neg_group_14() ->
    [
        al_cons("air-neg-r26-l1-call-rt-ptr-dst", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['call.rt', [sym, rt_b_car], x]],
                    ['=', [v, val], ['l.tag', p, [i, 1]]],
                    [ret, v]
                ]
            ]
        ]),
        al_cons("air-neg-r26-l1-call-clo-ptr-dst", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['call.clo', x, x]],
                    ['=', [v, val], ['l.tag', p, [i, 1]]],
                    [ret, v]
                ]
            ]
        ]),
        al_cons("air-neg-r26-nogc-call-rt", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x], [attr, nogc, true]],
                    ['=', [w, i64], ['l.load', [type, i64], p, [i, 0]]],
                    [ret, r]
                ]
            ]
        ]),
        al_cons("air-neg-r26-nogc-tailcall-rt", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['tailcall.rt', [sym, rt_b_cons], x, p, [attr, nogc, true]]
                ]
            ]
        ]),
        al_cons("air-neg-r26-privileged-module", [
            'air-module',
            m,
            [attrs, privileged],
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['=', [q, i64], ['l.ptr.to.i64', p]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [p2, ptr], ['l.i64.to.ptr', q]],
                    ['=', [w, i64], ['l.load', [type, i64], p2, [i, 0]]],
                    [ret, r]
                ]
            ]
        ]),
        al_cons("air-neg-r26-catch-ret-ptr", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [p, ptr], ['l.addr', x]], ['h.catch-ret', p]]
            ]
        ]),
        al_cons("air-neg-r26-switch-ptr", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [p, ptr], ['l.addr', x]], [switch, p, [[1, a]], [default, b]]],
                [block, a, nil, [ret, x]],
                [block, b, nil, [ret, x]]
            ]
        ]),
        al_cons("air-neg-r26-zext-val-dst", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [q, i64], ['l.val.bits', x]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [x2, val], ['l.zext', q]],
                    [ret, x2]
                ]
            ]
        ]),
        al_cons("air-neg-r26-fadd-val-dst", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [q, i64], ['l.val.bits', x]],
                    ['=', [d, f64], ['l.bitcast', q]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [x2, val], ['l.fadd', d, d]],
                    [ret, x2]
                ]
            ]
        ]),
        al_cons("air-neg-r26-closure-capture-ptr", [
            'air-module',
            m,
            [func, g, [[y, val]], '->', [val], [block, entry, [[y, val]], [ret, y]]],
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['=', [c, val], ['h.clo.new', [sym, g], p]],
                    [ret, c]
                ]
            ]
        ]),
        al_cons("air-neg-r26-closure-raw-sig", [
            'air-module',
            m,
            [
                func,
                g,
                [[y, val]],
                '->',
                [i64],
                [block, entry, [[y, val]], ['=', [q, i64], ['l.val.bits', y]], [ret, q]]
            ],
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [c, val], ['h.clo.new', [sym, g]]],
                    ['=', [r, val], ['call.clo', c, x]],
                    [ret, r]
                ]
            ]
        ]),
        al_cons("air-neg-r26-ptr-result-sig", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [ptr],
                [block, entry, [[x, val]], ['=', [p, ptr], ['l.addr', x]], [ret, p]]
            ]
        ]),
        al_cons("air-neg-r26-call-unknown-fn", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], [call, [sym, ext_fn], x]],
                    ['=', [v, val], ['l.tag', p, [i, 1]]],
                    [ret, v]
                ]
            ]
        ]),
        al_cons("air-neg-r26-tailcall-unknown-fn", [
            'air-module',
            m,
            [func, f, [[x, val]], '->', [val], [block, entry, [[x, val]], [tailcall, [sym, ext_fn], x]]]
        ])
    ].

%% Negative suite group 15, suite entries 212-221 (section D: rev-1 R26 and follow-up type-discipline holes), in original order.
% local
% -spec xav_air_neg_group_15() -> list().
xav_air_neg_group_15() ->
    [
        al_cons("air-neg-r26-cycles-val-dst", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [v, val], ['l.cycles']], [ret, v]]
            ]
        ]),
        al_cons("air-neg-r26-term-as-inst", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [v, val], [unreachable]], [ret, v]]
            ]
        ]),
        al_cons("air-neg-r26-invalid-dst-type", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [p, pointer], ['call.rt', [sym, rt_b_car], x]], [ret, x]]
            ]
        ]),
        al_cons("air-neg-r26-var-results-raw", [
            'air-module',
            m,
            [func, f, [[x, val]], '->', [i64], [attrs, 'var-results'], [block, entry, [[x, val]], [ret]]]
        ]),
        al_cons("air-neg-r26-ret-guard-raw-target", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['tailcall.rt', [sym, rt_raw_word], x, [attr, 'ret-guard', "any"]]]
            ]
        ]),
        al_cons("air-neg-r26-catch-enter-non-blk", [
            'air-module',
            m,
            [func, f, [[x, val]], '->', [val], [block, entry, [[x, val]], ['h.catch.enter', x], [ret, x]]]
        ]),
        al_cons("air-neg-r26-cas-ptr", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['=', [o, i64], ['l.cas', [type, i64], x, [i, 8], [i, 0], p], [ord, sc]],
                    [ret, x]
                ]
            ]
        ]),
        al_cons("air-neg-r26-store-wb-raw", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [q, i64], ['l.val.bits', x]],
                    ['l.store.wb', x, [i, 8], q],
                    [ret, x]
                ]
            ]
        ]),
        al_cons("air-neg-r26-h-op-ptr-arg", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['=', [c, val], ['h.cons', p, x]],
                    [ret, c]
                ]
            ]
        ]),
        al_cons("air-neg-r26-handler-ptr-param", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [
                    block,
                    entry,
                    [[x, val]],
                    ['=', [p, ptr], ['l.addr', x]],
                    ['h.catch.enter', [blk, hnd, p]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['h.catch.exit'],
                    [ret, r]
                ],
                [
                    block,
                    hnd,
                    [[q, ptr]],
                    [attrs, handler],
                    ['=', [w, i64], ['l.load', [type, i64], q, [i, 0]]],
                    [ret, x]
                ]
            ]
        ])
    ].

%% Negative suite group 16, suite entries 222-237 (section E: rev-1 R29 unreachable-block, closure, arena-exit and struct/case typing findings), in original order.
% local
% -spec xav_air_neg_group_16() -> list().
xav_air_neg_group_16() ->
    [
        al_cons("air-neg-r29-h1-dead-priv-op", [
            'air-module',
            test,
            [
                func,
                f,
                [[x, i64]],
                '->',
                [i64],
                [attrs, [effects, 127]],
                [block, entry, [[x, i64]], [ret, x]],
                [block, dead, nil, ['l.hp.set', x], [ret, x]]
            ]
        ]),
        al_cons("air-neg-r29-h1-dead-type-err", [
            'air-module',
            test,
            [
                func,
                f,
                [[x, i64]],
                '->',
                [i64],
                [block, entry, [[x, i64]], [ret, x]],
                [block, dead, nil, ['=', [v, val], ['l.add', x, [i, 1]]], [ret, x]]
            ]
        ]),
        al_cons("air-neg-r29-h1-dead-unknown-op", [
            'air-module',
            test,
            [
                func,
                f,
                [[x, i64]],
                '->',
                [i64],
                [block, entry, [[x, i64]], [ret, x]],
                [block, dead, nil, ['=', [y, i64], ['l.bogus.dead', x]], [ret, y]]
            ]
        ]),
        al_cons("air-neg-r29-h2-clo-new-raw-cap", [
            'air-module',
            m,
            [func, target, [[y, val]], '->', [val], [block, entry, [[y, val]], [ret, y]]],
            [
                func,
                f,
                [[raw, i64]],
                '->',
                [val],
                [block, entry, [[raw, i64]], ['=', [c, val], ['h.clo.new', [sym, target], raw]], [ret, c]]
            ]
        ]),
        al_cons("air-neg-r29-h2-clo-new-unknown-fn", [
            'air-module',
            m,
            [
                func,
                f,
                nil,
                '->',
                [val],
                [block, entry, nil, ['=', [c, val], ['h.clo.new', [sym, nonexistent_rt_fn]]], [ret, c]]
            ]
        ]),
        al_cons("air-neg-r29-h2-clo-new-builtin-cap", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [c, val], ['h.clo.new', [sym, car], x]], [ret, c]]
            ]
        ]),
        al_cons("air-neg-r29-h2-call-clo-raw-dst", [
            'air-module',
            m,
            [
                func,
                f,
                [[c, val]],
                '->',
                [i64],
                [block, entry, [[c, val]], ['=', [r, i64], ['call.clo', c]], [ret, r]]
            ]
        ]),
        al_cons("air-neg-r29-h2-call-clo-raw-arg", [
            'air-module',
            m,
            [
                func,
                f,
                [[c, val], [x, i64]],
                '->',
                [val],
                [block, entry, [[c, val], [x, i64]], ['=', [r, val], ['call.clo', c, x]], [ret, r]]
            ]
        ]),
        al_cons("air-neg-r29-h2-call-clo-raw-callee", [
            'air-module',
            m,
            [
                func,
                f,
                [[c, i64]],
                '->',
                [val],
                [block, entry, [[c, i64]], ['=', [r, val], ['call.clo', c]], [ret, r]]
            ]
        ]),
        al_cons("air-neg-r29-h2-tailcall-clo-raw-ret", [
            'air-module',
            m,
            [func, f, [[c, val]], '->', [i64], [block, entry, [[c, val]], ['tailcall.clo', c]]]
        ]),
        al_cons("air-neg-r29-h2-tailcall-clo-raw-arg", [
            'air-module',
            m,
            [
                func,
                f,
                [[c, val], [x, i64]],
                '->',
                [val],
                [block, entry, [[c, val], [x, i64]], ['tailcall.clo', c, x]]
            ]
        ]),
        al_cons("air-neg-r29-h2-mv-call-raw-dst", [
            'air-module',
            m,
            [
                func,
                f,
                [[c, val]],
                '->',
                [i64],
                [block, entry, [[c, val]], ['=', [r, i64], ['h.mv.call', c]], [ret, r]]
            ]
        ]),
        al_cons("air-neg-r29-h2-mv-call-raw-arg", [
            'air-module',
            m,
            [
                func,
                f,
                [[c, val], [x, i64]],
                '->',
                [val],
                [block, entry, [[c, val], [x, i64]], ['=', [r, val], ['h.mv.call', c, x]], [ret, r]]
            ]
        ]),
        al_cons("air-neg-r29-h2-arena-exit-raw-dst", [
            'air-module',
            m,
            [
                func,
                f,
                [[v, val]],
                '->',
                [i64],
                [block, entry, [[v, val]], ['=', [r, i64], ['h.arena.exit', v]], [ret, r]]
            ]
        ]),
        al_cons("air-neg-r29-l1-struct-get-raw-dst", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [i64],
                [block, entry, [[x, val]], ['=', [r, i64], ['h.struct.get', x, [i, 0]]], [ret, r]]
            ]
        ]),
        al_cons("air-neg-r29-l1-case-raw-scrut", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val], [q, i64]],
                '->',
                [val],
                [block, entry, [[x, val], [q, i64]], ['h.case', q, [[1, [b1]]], [default, [b2]]], [ret, x]],
                [block, b1, nil, [ret, x]],
                [block, b2, nil, [ret, x]]
            ]
        ])
    ].

%% Negative suite group 17, suite entry 238 (section E: rev-1 R29 unreachable-block, closure, arena-exit and struct/case typing findings), in original order.
% local
% -spec xav_air_neg_group_17() -> list().
xav_air_neg_group_17() ->
    [
        al_cons("air-neg-r29-l1-case-raw-dst", [
            'air-module',
            m,
            [
                func,
                f,
                [[x, val]],
                '->',
                [val],
                [block, entry, [[x, val]], ['=', [r, i64], ['h.case', x, [[1, [b1]]], [default, [b2]]]], [ret, x]],
                [block, b1, nil, [ret, x]],
                [block, b2, nil, [ret, x]]
            ]
        ])
    ].

%% Negative suite group 18, suite entries 239-260 (section F: frame-pointer aliasing (P2) and later lowered-MIR fault injections), in original order.
% local
% -spec xav_air_neg_group_18() -> list().
xav_air_neg_group_18() ->
    [
        xav_amir_neg(
            "air-mir-neg-frame-copy-sib-base",
            "xfn_frame_sib_base",
            0,
            true,
            [[0, "xfn_frame_sib_base"], [18, 5], [1, 5, 4], [20, 0], [12, 4, 56], [1, 1, 5], [45, 1, 2, 7], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-copy-sib-index",
            "xfn_frame_sib_index",
            0,
            true,
            [[0, "xfn_frame_sib_index"], [18, 5], [1, 5, 4], [20, 0], [12, 4, 56], [1, 2, 5], [41, 1, 2, 7], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-address-spill",
            "xfn_frame_addr_spill",
            0,
            true,
            [[0, "xfn_frame_addr_spill"], [18, 5], [1, 5, 4], [20, 0], [12, 4, 56], [14, 1, 5, -56], [3, 5, -64, 1], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-address-push",
            "xfn_frame_addr_push",
            0,
            true,
            [[0, "xfn_frame_addr_push"], [18, 5], [1, 5, 4], [20, 0], [14, 1, 4, 0], [18, 1], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-copy-ambiguous-base",
            "xfn_frame_ambiguous",
            0,
            true,
            [[0, "xfn_frame_ambiguous"], [18, 5], [1, 5, 4], [20, 0], [12, 4, 56], [28, 7, 7], [5, "e", ".Lalt"], [14, 1, 5, -56], [7, ".Ljoin"], [0, ".Lalt"], [14, 1, 5, -64], [0, ".Ljoin"], [3, 1, 0, 7], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-copy-retaddr",
            "xfn_frame_retaddr_copy",
            0,
            true,
            [[0, "xfn_frame_retaddr_copy"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [1, 1, 5], [3, 1, 8, 7], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-copy-saved-cs",
            "xfn_frame_saved_cs_copy",
            0,
            true,
            [[0, "xfn_frame_saved_cs_copy"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [1, 1, 5], [3, 1, -16, 7], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-copy-r2-float",
            "xfn_frame_r2_float_copy",
            0,
            true,
            [[0, "xfn_frame_r2_float_copy"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [1, 1, 5], [96, 1, -16, 0], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-copy-unframed-retaddr",
            "xfn_frame_unframed_retaddr",
            0,
            true,
            [[0, "xfn_frame_unframed_retaddr"], [1, 1, 4], [3, 1, 0, 7], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-copy-count-hdr",
            "xfn_frame_count_hdr_copy",
            2,
            true,
            [[0, "xfn_frame_count_hdr_copy"], [18, 5], [1, 5, 4], [20, 0], [12, 4, 16], [1, 1, 5], [142, 1, -8, 9999], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-spill-heap",
            "xfn_frame_spill_heap",
            2,
            true,
            [[0, "xfn_frame_spill_heap"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [14, 1, 5, -16], [3, 7, 0, 1], [2, 2, 7, 0], [4, 11, 1], [3, 2, 0, 11], [9, "rt_b_cons"], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-spill-gs",
            "xfn_frame_spill_gs",
            2,
            true,
            [[0, "xfn_frame_spill_gs"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [14, 1, 5, -16], [71, 0, 1], [70, 2, 0], [4, 11, 1], [3, 2, 0, 11], [9, "rt_b_cons"], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-spill-partial",
            "xfn_frame_spill_partial",
            2,
            true,
            [[0, "xfn_frame_spill_partial"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [12, 4, 16], [14, 1, 5, -16], [136, 5, -32, 1], [35, 1, 32], [136, 5, -28, 1], [2, 2, 5, -32], [4, 11, 1], [3, 2, 0, 11], [9, "rt_b_cons"], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-xmm-cvt",
            "xfn_frame_xmm_cvt",
            2,
            true,
            [[0, "xfn_frame_xmm_cvt"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [14, 1, 5, -16], [92, 0, 1], [93, 2, 0], [4, 11, 1], [3, 2, 0, 11], [9, "rt_b_cons"], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-xmm-movq",
            "xfn_frame_xmm_movq",
            2,
            true,
            [[0, "xfn_frame_xmm_movq"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [14, 1, 5, -16], [79, 0, 1], [80, 2, 0], [4, 11, 1], [3, 2, 0, 11], [9, "rt_b_cons"], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-xor-sib",
            "xfn_frame_xor_sib",
            0,
            true,
            [[0, "xfn_frame_xor_sib"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [27, 1, 1], [27, 1, 5], [45, 1, 2, 7], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-xor-gc",
            "xfn_frame_xor_gc",
            2,
            true,
            [[0, "xfn_frame_xor_gc"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [27, 1, 1], [27, 1, 5], [4, 11, 1], [3, 1, -16, 11], [9, "rt_b_cons"], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-or-sib",
            "xfn_frame_or_sib",
            0,
            true,
            [[0, "xfn_frame_or_sib"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [27, 1, 1], [25, 1, 5], [45, 1, 2, 7], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-imul-gc",
            "xfn_frame_imul_gc",
            2,
            true,
            [[0, "xfn_frame_imul_gc"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [1, 1, 5], [4, 11, 1], [37, 1, 11], [3, 1, -16, 11], [9, "rt_b_cons"], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-shift-sib",
            "xfn_frame_shift_sib",
            0,
            true,
            [[0, "xfn_frame_shift_sib"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [1, 1, 5], [34, 1, 0], [45, 1, 2, 7], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-halves-sib",
            "xfn_frame_halves_sib",
            0,
            true,
            [[0, "xfn_frame_halves_sib"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [1, 2, 5], [35, 2, 32], [34, 2, 32], [56, 1, 5], [25, 1, 2], [45, 1, 0, 7], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-neg-sib",
            "xfn_frame_neg_sib",
            0,
            true,
            [[0, "xfn_frame_neg_sib"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [1, 1, 5], [61, 1], [61, 1], [45, 1, 2, 7], [1, 4, 5], [19, 5], [21]]
        )
    ].

%% Negative suite group 19, suite entries 261-283 (section F: frame-pointer aliasing (P2) and later lowered-MIR fault injections), in original order.
% local
% -spec xav_air_neg_group_19() -> list().
xav_air_neg_group_19() ->
    [
        xav_amir_neg(
            "air-mir-neg-frame-lea-raw-base",
            "xfn_frame_lea_raw_base",
            0,
            true,
            [[0, "xfn_frame_lea_raw_base"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [27, 1, 1], [27, 1, 5], [14, 2, 1, 0], [3, 2, 0, 7], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-spill-rip",
            "xfn_frame_spill_rip",
            0,
            true,
            [[0, "xfn_frame_spill_rip"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [14, 1, 5, -16], [17, "xpc_frame_spill", 1], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-spill-word",
            "xfn_frame_spill_word",
            0,
            true,
            [[0, "xfn_frame_spill_word"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [14, 1, 5, -16], [144, 7, 0, 1], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-spill-byte",
            "xfn_frame_spill_byte",
            0,
            true,
            [[0, "xfn_frame_spill_byte"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [14, 1, 5, -16], [39, 7, 0, 1], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-spill-sib-data",
            "xfn_frame_spill_sib_data",
            0,
            true,
            [[0, "xfn_frame_spill_sib_data"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [14, 1, 5, -16], [45, 7, 2, 1], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-spill-xchg",
            "xfn_frame_spill_xchg",
            0,
            true,
            [[0, "xfn_frame_spill_xchg"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [14, 1, 5, -16], [73, 7, 0, 1], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-push-rsp",
            "xfn_frame_push_rsp",
            0,
            true,
            [[0, "xfn_frame_push_rsp"], [18, 4], [19, 1], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-catch-save-other-base",
            "xfn_frame_catch_other",
            0,
            true,
            [[0, "xfn_frame_catch_other"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [3, 7, 8, 5], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-catch-save-wrong-off",
            "xfn_frame_catch_wrong_off",
            0,
            true,
            [[0, "xfn_frame_catch_wrong_off"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [70, 2, 0], [11, 2, 8704], [3, 2, 24, 5], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-catch-save-copy",
            "xfn_frame_catch_copy",
            0,
            true,
            [[0, "xfn_frame_catch_copy"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [70, 2, 0], [11, 2, 8704], [1, 1, 5], [3, 2, 8, 1], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-catch-save-fake-slot",
            "xfn_frame_catch_fake",
            0,
            true,
            [[0, "xfn_frame_catch_fake"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [70, 2, 8], [11, 2, 8704], [3, 2, 8, 5], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-mv-marker-wrong-off",
            "xfn_frame_mv_wrong_off",
            0,
            true,
            [[0, "xfn_frame_mv_wrong_off"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [14, 11, 5, 8], [71, 224, 11], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-mv-marker-wrong-slot",
            "xfn_frame_mv_wrong_slot",
            0,
            true,
            [[0, "xfn_frame_mv_wrong_slot"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [14, 11, 5, 16], [71, 216, 11], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-rep-movs",
            "xfn_frame_rep_movs",
            0,
            true,
            [[0, "xfn_frame_rep_movs"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [14, 7, 5, -16], [4, 1, 2], [55], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-syscall-arg",
            "xfn_frame_syscall_arg",
            0,
            true,
            [[0, "xfn_frame_syscall_arg"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [4, 0, 0], [4, 7, 0], [14, 6, 5, -16], [4, 2, 8], [53], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-tc-stack-word",
            "xfn_frame_tc_stack_word",
            0,
            true,
            [[0, "xfn_frame_tc_stack_word"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [70, 1, 224], [3, 1, 0, 7], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-stale-copy",
            "xfn_frame_stale_copy",
            0,
            true,
            [[0, "xfn_frame_stale_copy"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [1, 1, 5], [1, 4, 5], [19, 5], [3, 1, 8, 7], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-pop-rbp-rbx",
            "xfn_frame_pop_rbp_rbx",
            2,
            true,
            [[0, "xfn_frame_pop_rbp_rbx"], [18, 5], [1, 5, 4], [1, 4, 5], [19, 5], [1, 10, 5], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 3, 10], [9, "rt_b_cons"], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-guard-rbx",
            "xfn_frame_guard_rbx",
            2,
            true,
            [[0, "xfn_frame_guard_rbx"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 3, 5], [13, 3, 7], [5, "ne", 9], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-guard-imul-rbx",
            "xfn_frame_guard_imul_rbx",
            2,
            true,
            [[0, "xfn_frame_guard_imul_rbx"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 3, 5], [13, 3, 7], [5, "ne", 9], [4, 11, 1], [37, 3, 11], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-zero-guard-rbx",
            "xfn_frame_zero_guard_rbx",
            2,
            true,
            [[0, "xfn_frame_zero_guard_rbx"], [18, 5], [1, 5, 4], [20, 2], [18, 3], [20, 7], [12, 4, 64], [1, 3, 5], [28, 3, 3], [5, "ne", 9], [4, 11, 1], [37, 3, 11], [9, "rt_b_cons"], [0, 9], [2, 3, 5, -16], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-catch-chain-forged",
            "xfn_frame_chain_forged",
            0,
            true,
            [[0, "xfn_frame_chain_forged"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [71, 208, 7], [70, 1, 208], [14, 2, 1, 32], [3, 2, 8, 5], [1, 4, 5], [19, 5], [21]]
        ),
        xav_amir_neg(
            "air-mir-neg-frame-catch-chain-imm",
            "xfn_frame_chain_imm",
            0,
            true,
            [[0, "xfn_frame_chain_imm"], [18, 5], [1, 5, 4], [20, 2], [20, 7], [20, 7], [150, 208, 64], [1, 4, 5], [19, 5], [21]]
        )
    ].

%% Alien semantics helpers

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

