% [Alien pure view (erlang) | 9 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xav_run_v1_policy_tests/1]).

%% Build a 6-element MIR dump fixture with explicit jump-table metadata `jtbls`.
% local
% -spec xav_pol_jtbl_dump(string(), integer(), list(), list()) -> list().
xav_pol_jtbl_dump(Fname, Ngc, Insts, Jtbls) ->
    ['xa-air-mir-dump', "v1pol", nil, nil, [[Fname, Ngc, 80, true, Insts, Jtbls]]].

%% Build a 5-element MIR dump fixture (no jump-table metadata).
% local
% -spec xav_pol_dump(string(), integer(), list()) -> list().
xav_pol_dump(Fname, Ngc, Insts) ->
    ['xa-air-mir-dump', "v1pol", nil, nil, [[Fname, Ngc, 80, true, Insts]]].

%% Positive Phase V1 policy fixtures: every case MUST pass Tier A (and those marked strict MUST pass Tier B too).
% local
% -spec xav_pol_pos_cases() -> list().
xav_pol_pos_cases() ->
    [
        [
            "v1-pos-jtbl-cmp-jae",
            true,
            xav_pol_jtbl_dump(
                "xfn_v1p1",
                0,
                [
                    [0, "xfn_v1p1"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [10, 0, 2],
                    [5, "ae", "xjtd_v1p1"],
                    [15, 11, "xjtbl_v1p1"],
                    [44, 11, 11, 0],
                    [60, 11],
                    [0, "xjta_v1p1"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21],
                    [0, "xjtd_v1p1"],
                    [4, 0, 15],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                [["xjtbl_v1p1", "xjta_v1p1", "xjtd_v1p1"]]
            )
        ],
        [
            "v1-pos-jtbl-and-mask",
            true,
            xav_pol_jtbl_dump(
                "xfn_v1p2",
                0,
                [
                    [0, "xfn_v1p2"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [31, 0, 3],
                    [15, 11, "xjtbl_v1p2"],
                    [44, 11, 11, 0],
                    [60, 11],
                    [0, "xjta_v1p2"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21],
                    [0, "xjtd_v1p2"],
                    [4, 0, 15],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                [["xjtbl_v1p2", "xjta_v1p2", "xjtd_v1p2", "xjtd_v1p2", "xjtd_v1p2"]]
            )
        ],
        [
            "v1-pos-jtbl-shr-63",
            true,
            xav_pol_jtbl_dump(
                "xfn_v1p3",
                0,
                [
                    [0, "xfn_v1p3"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [35, 0, 63],
                    [15, 11, "xjtbl_v1p3"],
                    [44, 11, 11, 0],
                    [60, 11],
                    [0, "xjta_v1p3"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21],
                    [0, "xjtd_v1p3"],
                    [4, 0, 15],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                [["xjtbl_v1p3", "xjta_v1p3", "xjtd_v1p3"]]
            )
        ],
        [
            "v1-pos-staged-vec-window",
            true,
            xav_pol_dump(
                "xfn_v1p4",
                2,
                [
                    [0, "xfn_v1p4"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 2],
                    [12, 4, 16],
                    [142, 5, -16, 7],
                    [142, 5, -24, 7],
                    [4, 7, 2],
                    [14, 6, 5, -24],
                    [9, "rt_b_vec"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            )
        ],
        [
            "v1-pos-strict-pure-clo",
            true,
            xav_pol_dump(
                "xfn_v1p5",
                0,
                [
                    [0, "xfn_v1p5"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [15, 0, "rt_clo_car"],
                    [11, 0, 4],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            )
        ],
        [
            "v1-pos-tierA-ffi",
            nil,
            xav_pol_dump(
                "xfn_v1p6",
                0,
                [
                    [0, "xfn_v1p6"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [4, 7, 0],
                    [4, 6, 0],
                    [9, "rt_ffi_read_u8"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            )
        ]
    ].

%% Negative Phase V1.1 jump-table bounds fixtures: `(name strict-only-p dump expected-substr)`.
% local
% -spec xav_pol_neg_jtbl_cases() -> list().
xav_pol_neg_jtbl_cases() ->
    [
        [
            "v1-neg-jtbl-test-ri",
            nil,
            xav_pol_jtbl_dump(
                "xfn_v1n1",
                0,
                [
                    [0, "xfn_v1n1"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [13, 0, 1],
                    [15, 11, "xjtbl_v1n1"],
                    [44, 11, 11, 0],
                    [60, 11],
                    [0, "xjta_v1n1"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21],
                    [0, "xjtd_v1n1"],
                    [4, 0, 15],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                [["xjtbl_v1n1", "xjta_v1n1", "xjtd_v1n1"]]
            ),
            "not proven in [0, 2)"
        ],
        [
            "v1-neg-jtbl-sar-ri",
            nil,
            xav_pol_jtbl_dump(
                "xfn_v1n2",
                0,
                [
                    [0, "xfn_v1n2"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [36, 0, 63],
                    [15, 11, "xjtbl_v1n2"],
                    [44, 11, 11, 0],
                    [60, 11],
                    [0, "xjta_v1n2"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21],
                    [0, "xjtd_v1n2"],
                    [4, 0, 15],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                [["xjtbl_v1n2", "xjta_v1n2", "xjtd_v1n2"]]
            ),
            "not proven in [0, 2)"
        ],
        [
            "v1-neg-jtbl-signed-jge",
            nil,
            xav_pol_jtbl_dump(
                "xfn_v1n3",
                0,
                [
                    [0, "xfn_v1n3"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [10, 0, 2],
                    [5, "ge", "xjtd_v1n3"],
                    [15, 11, "xjtbl_v1n3"],
                    [44, 11, 11, 0],
                    [60, 11],
                    [0, "xjta_v1n3"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21],
                    [0, "xjtd_v1n3"],
                    [4, 0, 15],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                [["xjtbl_v1n3", "xjta_v1n3", "xjtd_v1n3"]]
            ),
            "not proven in [0, 2)"
        ],
        [
            "v1-neg-jtbl-oob-span",
            nil,
            xav_pol_jtbl_dump(
                "xfn_v1n4",
                0,
                [
                    [0, "xfn_v1n4"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [10, 0, 3],
                    [5, "ae", "xjtd_v1n4"],
                    [15, 11, "xjtbl_v1n4"],
                    [44, 11, 11, 0],
                    [60, 11],
                    [0, "xjta_v1n4"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21],
                    [0, "xjtd_v1n4"],
                    [4, 0, 15],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                [["xjtbl_v1n4", "xjta_v1n4", "xjtd_v1n4"]]
            ),
            "exceeds table span 2"
        ],
        [
            "v1-neg-jtbl-nonadj-cmp",
            nil,
            xav_pol_jtbl_dump(
                "xfn_v1n5",
                0,
                [
                    [0, "xfn_v1n5"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [10, 0, 2],
                    [1, 0, 3],
                    [5, "ae", "xjtd_v1n5"],
                    [15, 11, "xjtbl_v1n5"],
                    [44, 11, 11, 0],
                    [60, 11],
                    [0, "xjta_v1n5"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21],
                    [0, "xjtd_v1n5"],
                    [4, 0, 15],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                [["xjtbl_v1n5", "xjta_v1n5", "xjtd_v1n5"]]
            ),
            "not proven in [0, 2)"
        ],
        [
            "v1-neg-jtbl-and-too-wide",
            nil,
            xav_pol_jtbl_dump(
                "xfn_v1n6",
                0,
                [
                    [0, "xfn_v1n6"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [31, 0, 3],
                    [15, 11, "xjtbl_v1n6"],
                    [44, 11, 11, 0],
                    [60, 11],
                    [0, "xjta_v1n6"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21],
                    [0, "xjtd_v1n6"],
                    [4, 0, 15],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                [["xjtbl_v1n6", "xjta_v1n6", "xjtd_v1n6"]]
            ),
            "exceeds table span 2"
        ],
        [
            "v1-neg-jtbl-nometa-failclosed",
            nil,
            xav_pol_dump(
                "xfn_v1n7",
                0,
                [
                    [0, "xfn_v1n7"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [4, 0, 0],
                    [15, 11, "xjtbl_v1n7"],
                    [44, 11, 11, 0],
                    [60, 11],
                    [0, "xjta_v1n7"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "missing jump-table metadata"
        ]
    ].

%% Negative Phase V1.2 call.rt allowlist, --strict-unpriv, and argument provenance fixtures.
% local
% -spec xav_pol_neg_call_cases() -> list().
xav_pol_neg_call_cases() ->
    [
        [
            "v1-neg-call-rt-pal-mprotect",
            nil,
            xav_pol_dump(
                "xfn_v1n8",
                0,
                [
                    [0, "xfn_v1n8"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [4, 7, 0],
                    [4, 6, 4096],
                    [4, 2, 7],
                    [9, "rt_pal_mprotect"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "non-user-callable runtime routine: rt_pal_mprotect"
        ],
        [
            "v1-neg-call-rt-gc-run",
            nil,
            xav_pol_dump(
                "xfn_v1n9",
                0,
                [[0, "xfn_v1n9"], [18, 5], [1, 5, 4], [20, 0], [9, "rt_gc_run"], [1, 4, 5], [19, 5], [21]]
            ),
            "non-user-callable runtime routine: rt_gc_run"
        ],
        [
            "v1-neg-call-rt-acr-reactor",
            nil,
            xav_pol_dump(
                "xfn_v1n10",
                0,
                [
                    [0, "xfn_v1n10"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [9, "rt_acr_reactor_poll"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "non-user-callable runtime routine: rt_acr_reactor_poll"
        ],
        [
            "v1-neg-strict-ffi",
            true,
            xav_pol_dump(
                "xfn_v1n11",
                0,
                [
                    [0, "xfn_v1n11"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [4, 7, 0],
                    [4, 6, 0],
                    [9, "rt_ffi_read_u8"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "forbidden effectful runtime routine under --strict-unpriv: rt_ffi_read_u8"
        ],
        [
            "v1-neg-strict-write-file",
            true,
            xav_pol_dump(
                "xfn_v1n12",
                0,
                [
                    [0, "xfn_v1n12"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [4, 7, 7],
                    [4, 6, 7],
                    [9, "rt_b_write_file"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "forbidden effectful runtime routine under --strict-unpriv: rt_b_write_file"
        ],
        [
            "v1-neg-strict-clo-write-file",
            true,
            xav_pol_dump(
                "xfn_v1n13",
                0,
                [
                    [0, "xfn_v1n13"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [15, 0, "rt_clo_write_file"],
                    [11, 0, 4],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "forbidden lea-rip of effectful builtin closure under --strict-unpriv: rt_clo_write_file"
        ],
        [
            "v1-neg-prov-tc-to-cons",
            nil,
            xav_pol_dump(
                "xfn_v1n14",
                0,
                [
                    [0, "xfn_v1n14"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [70, 7, 0],
                    [4, 6, 7],
                    [9, "rt_b_cons"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "thread-context pointer passed in rdi to rt_b_cons"
        ],
        [
            "v1-neg-prov-frame-to-cons",
            nil,
            xav_pol_dump(
                "xfn_v1n15",
                1,
                [
                    [0, "xfn_v1n15"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 1],
                    [12, 4, 8],
                    [142, 5, -16, 7],
                    [14, 7, 5, -16],
                    [4, 6, 7],
                    [9, "rt_b_cons"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "frame pointer passed in rdi to rt_b_cons"
        ],
        [
            "v1-neg-prov-staged-overrun",
            nil,
            xav_pol_dump(
                "xfn_v1n16",
                1,
                [
                    [0, "xfn_v1n16"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 1],
                    [12, 4, 8],
                    [142, 5, -16, 7],
                    [4, 7, 2],
                    [14, 6, 5, -16],
                    [9, "rt_b_vec"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "overlaps protected frame header for rt_b_vec"
        ],
        [
            "v1-neg-prov-tc-callr",
            nil,
            xav_pol_dump(
                "xfn_v1n17",
                0,
                [[0, "xfn_v1n17"], [18, 5], [1, 5, 4], [20, 0], [70, 11, 0], [59, 11], [1, 4, 5], [19, 5], [21]]
            ),
            "forbidden indirect transfer to thread-context pointer in r11"
        ],
        [
            "v1-neg-prov-frame-callr",
            nil,
            xav_pol_dump(
                "xfn_v1n17b",
                0,
                [
                    [0, "xfn_v1n17b"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [14, 11, 5, -16],
                    [59, 11],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "forbidden indirect transfer to frame pointer in r11"
        ],
        [
            "v1-neg-prov-llbl-r10-callclo",
            nil,
            xav_pol_dump(
                "xfn_v1n18",
                0,
                [
                    [0, "xfn_v1n18"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [4, 7, 7],
                    [4, 6, 0],
                    [4, 2, 0],
                    [15, 10, 12],
                    [9, "rt_call_clo"],
                    [1, 4, 5],
                    [19, 5],
                    [21],
                    [0, 12],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "local code label passed in r10 to rt_call_clo"
        ],
        [
            "v1-neg-prov-staged-unbounded-cnt",
            nil,
            xav_pol_dump(
                "xfn_v1n19",
                1,
                [
                    [0, "xfn_v1n19"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 1],
                    [12, 4, 8],
                    [142, 5, -16, 7],
                    [4, 7, 2147483647],
                    [14, 6, 5, -16],
                    [9, "rt_b_vec"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "has no proven upper bound for rt_b_vec"
        ],
        [
            "v1-neg-prov-staged-forged-base",
            nil,
            xav_pol_dump(
                "xfn_v1n20",
                1,
                [
                    [0, "xfn_v1n20"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 1],
                    [12, 4, 8],
                    [142, 5, -16, 7],
                    [4, 7, 4],
                    [4, 6, 4096],
                    [9, "rt_b_vec"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "is not a counted frame pointer for rt_b_vec"
        ],
        [
            "v1-neg-call-rt-arena-unwind",
            nil,
            xav_pol_dump(
                "xfn_v1n21",
                0,
                [
                    [0, "xfn_v1n21"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [1, 7, 5],
                    [70, 6, 0],
                    [9, "rt_arena_unwind_to"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "forbidden standalone call to rt_arena_unwind_to"
        ],
        [
            "v1-neg-strict-par-run",
            true,
            xav_pol_dump(
                "xfn_v1n22",
                0,
                [
                    [0, "xfn_v1n22"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [4, 7, 7],
                    [9, "rt_b_par_run"],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ]
            ),
            "forbidden effectful runtime routine under --strict-unpriv: rt_b_par_run"
        ],
        [
            "v1-neg-strict-cross-unit",
            true,
            xav_pol_dump(
                "xfn_v1n23",
                0,
                [[0, "xfn_v1n23"], [18, 5], [1, 5, 4], [20, 0], [9, "std_xfn:print_line"], [1, 4, 5], [19, 5], [21]]
            ),
            "forbidden cross-unit call/jump under --strict-unpriv: std_xfn:print_line"
        ],
        [
            "v1-neg-strict-cross-unit-quad",
            true,
            xav_pol_dump(
                "xfn_v1n24",
                0,
                [[0, "xfn_v1n24"], [18, 5], [1, 5, 4], [20, 0], [1, 4, 5], [19, 5], [21], [47, "xfn_other_unit"]]
            ),
            "quad-label data word names a non-entry code label or forbidden runtime label: xfn_other_unit"
        ],
        [
            "v1-neg-ubnd-post-call",
            nil,
            xav_pol_jtbl_dump(
                "xfn_v1n25",
                0,
                [
                    [0, "xfn_v1n25"],
                    [18, 5],
                    [1, 5, 4],
                    [20, 0],
                    [4, 0, 0],
                    [4, 7, 7],
                    [9, "rt_b_car"],
                    [15, 11, "xjtbl_v1n25"],
                    [44, 11, 11, 0],
                    [60, 11],
                    [0, "xjta_v1n25"],
                    [4, 0, 7],
                    [1, 4, 5],
                    [19, 5],
                    [21],
                    [0, "xjtd_v1n25"],
                    [4, 0, 15],
                    [1, 4, 5],
                    [19, 5],
                    [21]
                ],
                [["xjtbl_v1n25", "xjta_v1n25", "xjtd_v1n25"]]
            ),
            "not proven in [0, 2)"
        ],
        [
            "v1-neg-escape-xchg-rbp",
            nil,
            xav_pol_dump(
                "xfn_v1n26",
                0,
                [[0, "xfn_v1n26"], [18, 5], [1, 5, 4], [20, 0], [73, 7, 0, 5], [1, 4, 5], [19, 5], [21]]
            ),
            "frame-derived address escapes through a memory store"
        ]
    ].

%% Unit checks for 19-lane bit-packed rslots (slots 18, 19, 37, 38, 39, unknown tag overflow, ov-merge)
%% and standalone `xav-amir-step-inst` call ubnd clearing.
% local
% -spec xav_run_rslots_ubnd_unit_tests(list()) -> any().
xav_run_rslots_ubnd_unit_tests(RtA) ->
    A18 = xav_rs_put(0, -160, alloc),
    A19 = xav_rs_put(0, -168, alloc),
    F19 = xav_rs_put(0, -168, fx),
    A37 = xav_rs_put(0, -312, alloc),
    A38 = xav_rs_put(0, -320, alloc),
    A39 = xav_rs_put(0, -328, alloc),
    F39 = xav_rs_put(0, -328, fx),
    C0 = xav_rs_put(0, -16, custom),
    C39 = xav_rs_put(0, -328, custom),
    StPre = xav_amir_mk_st(-16, 0, 3, 4096, 0, 1515543125, 0, nil, 0, 0, #{}, al_put(#{}, 0, 2), 1),
    {values, Okc, StPost, _Errc} = xav_amir_step_inst(
        [9, "rt_b_car"],
        nil,
        1515543125,
        0,
        0,
        StPre,
        "u_call",
        0,
        0,
        nil,
        #{},
        RtA,
        #{}
    ),
    case (not ((xav_rs_get(xav_rslots_merge(A18, 0), -160) =:= true) andalso
        (xav_rs_get(xav_rslots_merge(A19, 0), -168) =:= true) andalso
        (xav_rs_get(xav_rslots_merge(A19, F19), -168) =:= true) andalso
        (xav_rs_get(xav_rslots_merge(A19, A19), -168) =:= alloc) andalso
        (xav_rs_get(xav_rslots_merge(A37, 0), -312) =:= true) andalso
        (xav_rs_get(xav_rslots_merge(A38, 0), -320) =:= true) andalso
        (xav_rs_get(xav_rslots_merge(A39, 0), -328) =:= true) andalso
        (xav_rs_get(xav_rslots_merge(A39, F39), -328) =:= true) andalso
        (xav_rs_get(xav_rslots_merge(A39, A39), -328) =:= alloc))) of
        true -> {values, nil, "rslots unit failed: slot 18/19/39 'alloc merge mismatch"};
        false -> case (not ((xav_rs_get(C0, -16) =:= custom) andalso
            al_truthy(xav_amir_rslots_has_gc_p(C0, true, true, 1)) andalso
            al_null(xav_rs_get(xav_rslots_merge(F39, C39), -328)) andalso
            al_null(xav_rs_get(xav_rslots_drop_fx(F19), -168)))) of
            true -> {values, nil, "rslots unit failed: unknown tag overflow or drop-fx mismatch"};
            false -> case (not (al_truthy(Okc) andalso (al_at(StPost, 12) =:= 0) andalso (al_len(al_at(StPost, 11)) =:= 0))) of
                true -> {values, nil, "ubnd unit failed: standalone xav-amir-step-inst did not clear rax ubnd on call"};
                false -> {values, true, nil}
            end
        end
    end.

%% Run all positive Phase V1 policy checks against Tier A and (where marked) Tier B tables.
% local
% -spec xav_run_pol_pos_loop(list(), list(), list(), integer()) -> any().
xav_run_pol_pos_loop(Cases, RtA, RtB, Cnt) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> {values, true, Cnt, nil};
        false ->
            C = al_car(Cases),
            Nm = al_nth(0, C),
            AlsoB = al_nth(1, C),
            Dump = al_nth(2, C),
            {values, Ok1, M1, _A1, _F1, _I1} = xav_verify_air_form_rt(Dump, RtA),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, nil, Cnt, ("V1 policy positive failed (Tier A): " ++ Nm ++ " -> " ++ M1)};
                false -> case al_truthy(AlsoB) of
                    true -> {values, Ok2, M2, _A2, _F2, _I2} = xav_verify_air_form_rt(Dump, RtB),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> {values, nil, Cnt, ("V1 policy positive failed (Tier B): " ++ Nm ++ " -> " ++ M2)};
                        false -> xav_run_pol_pos_loop(al_cdr(Cases), RtA, RtB, al_wrap((Cnt + 1)))
                    end;
                    false -> xav_run_pol_pos_loop(al_cdr(Cases), RtA, RtB, al_wrap((Cnt + 1)))
                end
            end
    end.

%% Run all negative Phase V1 policy checks, verifying every PoC fails with its pinned diagnostic substring.
% local
% -spec xav_run_pol_neg_loop(list(), list(), list(), integer()) -> any().
xav_run_pol_neg_loop(Cases, RtA, RtB, Cnt) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> {values, true, Cnt, nil};
        false ->
            C = al_car(Cases),
            Nm = al_nth(0, C),
            StrictOnly = al_nth(1, C),
            Dump = al_nth(2, C),
            Want = al_nth(3, C),
            Tbls = case al_truthy(StrictOnly) of
                true -> RtB;
                false -> RtA
            end,
            {values, Ok, Msg, _A, _F, _I} = xav_verify_air_form_rt(Dump, Tbls),
            case al_truthy(Ok) of
                true -> {values, nil, Cnt, ("V1 policy negative unexpectedly passed: " ++ Nm)};
                false -> case (not al_truthy(xav_str_contains_p(Msg, Want))) of
                    true -> {values, nil, Cnt, ("V1 policy negative wrong reason: " ++ Nm ++ " (want \"" ++ Want ++ "\", got \"" ++ Msg ++ "\")")};
                    false -> xav_run_pol_neg_loop(al_cdr(Cases), RtA, RtB, al_wrap((Cnt + 1)))
                end
            end
    end.

%% Execute the complete Phase V1 MIR soundness policy self-test suite (positives + negatives + rslots/ubnd units).
% -spec xav_run_v1_policy_tests(list()) -> any().
xav_run_v1_policy_tests(RtA) ->
    RtB = xav_make_rt_tables_opts(true),
    Negs = (xav_pol_neg_jtbl_cases() ++ xav_pol_neg_call_cases()),
    {values, Oku, Erru} = xav_run_rslots_ubnd_unit_tests(RtA),
    case (Oku =:= nil orelse Oku =:= []) of
        true -> {values, nil, 0, 0, Erru};
        false ->
            {values, Okp, Np, Errp} = xav_run_pol_pos_loop(xav_pol_pos_cases(), RtA, RtB, 0),
            case (Okp =:= nil orelse Okp =:= []) of
                true -> {values, nil, 0, 0, Errp};
                false ->
                    {values, Okn, Nn, Errn} = xav_run_pol_neg_loop(Negs, RtA, RtB, 0),
                    case (Okn =:= nil orelse Okn =:= []) of
                        true -> {values, nil, Np, Nn, Errn};
                        false -> {values, true, Np, Nn, nil}
                    end
            end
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

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

